"""The turf's detail map (Alex, 2026-12-11: "add texture to the grass without hurting performance much").

One seamless 512 px tile of lawn seen from above, about 0.9 m across in the game: tufts of short blade
strokes radiating from their crowns, lying every which way, with darker soil showing in the gaps
between them. It isn't a colour picture: the shaders tint it with the ground's own colours.

    R, G   the surface's slope (a normal map's x and y, 0.5 = flat), from the strokes' height
    B      how light the turf is here (0.5 = the ground's own colour; strokes lighter, gaps darker)
    A      height (1 = a blade on top, 0 = the soil between tufts), for the gaps' shadow

The ground shaders read it twice, at two sizes and turned against each other, so it doesn't tile
(ground.gdshader, region_ground.gdshader: turf()). Mipmapped, so far away it fades to flat by itself.
Drawn from noise and strokes, no photographs, tiling on both axes.

    uv run --no-project --with numpy --with pillow python art/world_assets/turf/build.py

Writes assets/textures/turf/turf.png and sand.png (sand(): the beach's and dunes' wind ripples) and\ntheir previews in art/world_assets/turf/review/ (then import).
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "assets", "textures", "turf")
REVIEW = os.path.join(HERE, "review")
N = 512
TILE_M = 0.9  # metres the tile covers in the game (the shader's turf_scale)
PX_M = TILE_M / N  # metres a pixel


def noise(n, beta, seed):
    """Seamless 1/f^beta noise in 0..1 (FFT, so it wraps)."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    r = np.sqrt(fx * fx + fy * fy)
    r[0, 0] = 1.0
    spec = (rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n))) / r ** (beta * 0.5)
    spec[0, 0] = 0
    out = np.real(np.fft.ifft2(spec))
    out -= out.min()
    return out / out.max()


def blur(a, passes=1):
    """A small wrap-round box blur."""
    for _ in range(passes):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5.0
    return a


def strokes(rng, count, crowns):
    """Blade strokes as sample points: x, y, height along the blade, brightness, half-width."""
    xs, ys, hs, bs, ws = [], [], [], [], []
    for _ in range(count):
        if rng.random() < 0.82:  # most blades fan out from a tuft's crown
            cx, cy = crowns[rng.integers(len(crowns))]
            r0 = rng.random() ** 0.7 * 14.0
            a0 = rng.random() * 2 * np.pi
            x0, y0 = cx + np.cos(a0) * r0, cy + np.sin(a0) * r0
            ang = a0 + rng.normal(0, 0.55)
        else:  # strays lying anywhere
            x0, y0 = rng.random() * N, rng.random() * N
            ang = rng.random() * 2 * np.pi
        length = rng.uniform(0.018, 0.055) / PX_M  # 1.8 to 5.5 cm seen from above
        curve = rng.normal(0, 0.018)
        width = rng.uniform(0.75, 1.35)
        bright = rng.uniform(0.55, 1.0)
        steps = int(length * 2) + 2
        t = np.linspace(0.0, 1.0, steps)
        a = ang + curve * t * length
        dx = np.cos(a) * (length / (steps - 1))
        dy = np.sin(a) * (length / (steps - 1))
        px = x0 + np.concatenate([[0.0], np.cumsum(dx[:-1])])
        py = y0 + np.concatenate([[0.0], np.cumsum(dy[:-1])])
        xs.append(px)
        ys.append(py)
        # a blade lies over its neighbours toward its tip, and pales a little toward it
        hs.append(0.45 + 0.55 * t * rng.uniform(0.6, 1.0))
        bs.append(bright * (0.85 + 0.25 * t))
        ws.append(width * (1.0 - 0.55 * t))
    return (np.concatenate(xs), np.concatenate(ys), np.concatenate(hs), np.concatenate(bs), np.concatenate(ws))


def splat(xs, ys, hs, bs, ws):
    """Draws the points into a height map and a brightness map, the higher blade winning each pixel."""
    height = np.zeros((N, N))
    light = np.zeros((N, N))
    order = np.argsort(hs)  # low first, so a higher blade overwrites
    xs, ys, hs, bs, ws = xs[order], ys[order], hs[order], bs[order], ws[order]
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            d = np.hypot(dx - (xs - np.floor(xs) - 0.5), dy - (ys - np.floor(ys) - 0.5))
            fall = np.clip(1.0 - d / (ws + 0.5), 0.0, 1.0)
            h = hs * (0.55 + 0.45 * fall)
            keep = fall > 0.05
            ix = (np.floor(xs).astype(int) + dx) % N
            iy = (np.floor(ys).astype(int) + dy) % N
            flat = iy[keep] * N + ix[keep]
            hv = h[keep]
            bv = bs[keep] * (0.75 + 0.25 * fall[keep])
            # the highest blade at each pixel: sort so the last write is the highest
            o = np.argsort(hv)
            hf = height.reshape(-1)
            lf = light.reshape(-1)
            higher = hv[o] > hf[flat[o]]
            sel = o[higher]
            hf[flat[sel]] = hv[sel]
            lf[flat[sel]] = bv[sel]
    return height, light


def main():
    rng = np.random.default_rng(20261211)
    crowns = [(rng.random() * N, rng.random() * N) for _ in range(230)]
    pts = strokes(rng, 9600, crowns)
    height, light = splat(*pts)
    soil = height < 0.05
    # the gaps: dark soil and shadow, a little varied
    under = noise(N, 2.2, 7)
    height = np.where(soil, 0.08 * under, height)
    light = np.where(soil, 0.34 + 0.1 * under, light)
    # broad drifts so tufts differ a little in shade
    drift = noise(N, 2.6, 11)
    light *= 0.85 + 0.3 * drift
    height_s = blur(height, 1)
    # albedo detail around 0.5: the mean maps to the ground's own colour
    b = light / light.mean() * 0.5
    b = np.clip(b, 0.0, 1.0)
    # the slope from the height (wrap-round differences), as a normal map's x and y
    k = 2.2
    gx = (np.roll(height_s, -1, 1) - np.roll(height_s, 1, 1)) * k
    gy = (np.roll(height_s, -1, 0) - np.roll(height_s, 1, 0)) * k
    nz = 1.0 / np.sqrt(1.0 + gx * gx + gy * gy)
    nx = -gx * nz
    ny = -gy * nz
    rgba = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, b, np.clip(height_s, 0, 1)], axis=-1)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "turf.png"))
    # a review picture: the albedo tinted green, 2 x 2 to show the wrap, beside the normal map
    os.makedirs(REVIEW, exist_ok=True)
    g = np.stack([0.24 + 0.2 * (b - 0.5), 0.38 + 0.3 * (b - 0.5), 0.13 + 0.1 * (b - 0.5)], -1) * (0.6 + 0.8 * b[..., None])
    g = np.clip(g * 1.6, 0, 1)
    tiled = np.tile(g, (2, 2, 1))
    nm = np.tile(rgba[..., :3], (2, 2, 1))
    Image.fromarray((np.concatenate([tiled, nm], axis=1) * 255).astype(np.uint8)).save(os.path.join(REVIEW, "turf_preview.png"))
    print("turf: soil %.0f%% of the tile, brightness mean %.3f, min %.2f max %.2f" % (soil.mean() * 100, b.mean(), b.min(), b.max()))


def sand():
    """The sand's detail (the beach and the dunes): wind ripples about 7 cm apart, crests sharper on
    their lee side, wandering and forking, with a fine grain and the odd darker shell grit. A 1.2 m
    tile, the same channels as the turf's."""
    rng = np.random.default_rng(1211)
    y, x = np.mgrid[0:N, 0:N] / N
    warp = noise(N, 3.0, 21) - 0.5
    warp2 = noise(N, 2.4, 22) - 0.5
    # crests run across the tile; 17 of them (whole, so it wraps), bent by the warp
    phase = (y + 0.09 * warp + 0.025 * warp2) * 17.0 + 0.6 * np.sin(2 * np.pi * x * 2) * 0.15
    f = phase - np.floor(phase)
    # a ripple: a long gentle windward slope up to the crest, a short steep lee face down
    h = np.where(f < 0.72, f / 0.72, 1.0 - (f - 0.72) / 0.28)
    h = h ** 1.4
    # ripples fade in and out in patches, so it isn't a corduroy
    h *= 0.55 + 0.45 * noise(N, 2.8, 23)
    grain = noise(N, 0.6, 24)
    height = blur(h * 0.85 + grain * 0.15, 1)
    light = 0.5 + (h - h.mean()) * 0.18 + (grain - 0.5) * 0.22
    grit = rng.random((N, N)) < 0.004
    light = np.where(grit, light - 0.18, light)
    k = 1.6
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * k * N / 512
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * k * N / 512
    nz = 1.0 / np.sqrt(1.0 + gx * gx + gy * gy)
    b = np.clip(light / light.mean() * 0.5, 0, 1)
    rgba = np.stack([-gx * nz * 0.5 + 0.5, -gy * nz * 0.5 + 0.5, b, np.clip(height, 0, 1)], axis=-1)
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "sand.png"))
    s = np.stack([0.78 + 0.25 * (b - 0.5), 0.68 + 0.25 * (b - 0.5), 0.48 + 0.2 * (b - 0.5)], -1)
    s *= (0.75 + 0.5 * np.clip(rgba[..., 0:1] * 0.5 + rgba[..., 1:2] * 0.5, 0, 1))
    Image.fromarray((np.clip(np.tile(s, (2, 2, 1)), 0, 1) * 255).astype(np.uint8)).save(os.path.join(REVIEW, "sand_preview.png"))
    print("sand: brightness mean %.3f, min %.2f max %.2f" % (b.mean(), b.min(), b.max()))


if __name__ == "__main__":
    main()
    sand()
