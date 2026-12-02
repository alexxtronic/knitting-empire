"""Projects shape.py through the reference camera and measures it against ref/stump_matte.png.
Plain Python: uv run --no-project --with numpy --with pillow python fit.py [--matte] [--scan] [--out overlay.png]
  --matte  writes ref/stump_matte.png (the stump cut out of ref/stump.png, its ground shadow left out)
  --scan   tries elevations and lenses and prints the IoU of each
The camera is review_render.py's: it looks at the bounding box's centre from (az 0, EL) and backs off
until the box fits a 1536 x 1024 frame with a 1.15 margin. IoU is measured two ways: as
compose_review.py does it (both silhouettes cropped to their boxes, brought to one height, centred),
and with the render scaled by its box width only (so a wrong height shows)."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
import shape

HERE = os.path.dirname(os.path.abspath(__file__))
W, HH, MARGIN = 1536, 1024, 1.15


def make_matte():
    im = np.asarray(Image.open(os.path.join(HERE, "ref", "stump.png")).convert("RGB")).astype(float)
    mx, mn = im.max(2), im.min(2)
    m = (mx - mn) / np.maximum(mx, 1) > 0.25          # the stump is saturated orange; shadow and paper are grey
    from PIL import ImageFilter
    mask = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5))
    # fill holes: flood the outside, everything not reached is stump
    pad = Image.new("L", (mask.width + 2, mask.height + 2), 0)
    pad.paste(mask, (1, 1))
    ImageDraw.floodfill(pad, (0, 0), 128)
    full = pad.point(lambda v: 0 if v == 128 else 255).crop((1, 1, mask.width + 1, mask.height + 1))
    rgba = Image.open(os.path.join(HERE, "ref", "stump.png")).convert("RGBA")
    rgba.putalpha(full)
    rgba.save(os.path.join(HERE, "ref", "stump_matte.png"))
    print("matte bbox", full.getbbox())


def project(P, el, lens):
    pts = P.reshape(-1, 3)
    lo, hi = pts.min(0), pts.max(0)
    centre = (lo + hi) / 2
    e = math.radians(el)
    d = np.array([0.0, -math.cos(e), math.sin(e)])
    xa = np.array([1.0, 0.0, 0.0])
    ya = np.cross(d, xa)
    corners = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]) - centre
    th = math.atan(36.0 / (2 * lens))
    tv = math.atan((36.0 / (W / HH)) / (2 * lens))
    dist = max(max(c @ d + abs(c @ xa) * MARGIN / math.tan(th), c @ d + abs(c @ ya) * MARGIN / math.tan(tv)) for c in corners)
    q = pts - centre
    depth = dist - q @ d
    f = (W / 2) / math.tan(th)
    sx = W / 2 + f * (q @ xa) / depth
    sy = HH / 2 - f * (q @ ya) / depth
    return np.stack([sx, sy], 1).reshape(P.shape[0], P.shape[1], 2)


def raster(S, ss=2):
    im = Image.new("L", (W * ss, HH * ss), 0)
    dr = ImageDraw.Draw(im)
    R, N = S.shape[:2]
    for i in range(R - 1):
        for j in range(N):
            k = (j + 1) % N
            dr.polygon([tuple(S[i, j] * ss), tuple(S[i, k] * ss), tuple(S[i + 1, k] * ss), tuple(S[i + 1, j] * ss)], fill=255)
    return im.resize((W, HH), Image.LANCZOS).point(lambda v: 255 if v > 127 else 0)


def _norm(mask, h=384, by="height"):
    m = mask.crop(mask.getbbox())
    s = h / m.height
    return m.resize((max(1, int(m.width * s)), h), Image.NEAREST)


def iou_compose(a, b):
    a, b = _norm(a), _norm(b)
    w = max(a.width, b.width)
    A = np.zeros((384, w), bool); B = np.zeros((384, w), bool)
    A[:, (w - a.width) // 2:(w - a.width) // 2 + a.width] = np.asarray(a) > 127
    B[:, (w - b.width) // 2:(w - b.width) // 2 + b.width] = np.asarray(b) > 127
    return (A & B).sum() / (A | B).sum()


def iou_width(ref, ren):
    """Render scaled so its box is as wide as the reference's, box centres and ground lines together."""
    rb, nb = ref.getbbox(), ren.getbbox()
    s = (rb[2] - rb[0]) / (nb[2] - nb[0])
    n = ren.crop(nb).resize((rb[2] - rb[0], max(1, round((nb[3] - nb[1]) * s))), Image.NEAREST)
    canvas = Image.new("L", ref.size, 0)
    canvas.paste(n, (rb[0], rb[3] - n.height))
    A, B = np.asarray(ref) > 127, np.asarray(canvas) > 127
    return (A & B).sum() / (A | B).sum(), canvas, (nb[3] - nb[1]) * s / (rb[3] - rb[1])


def run(el, lens, out=None, quiet=False):
    rows = [r for r in shape.rows_high(nf=3, nr=4, ns=70, nk=1) if r[0] != "skirt"]   # the skirt is under the ground
    P = shape.surface(360, rows)
    ren = raster(project(P, el, lens))
    ref = Image.open(os.path.join(HERE, "ref", "stump_matte.png")).getchannel("A").point(lambda v: 255 if v > 127 else 0)
    a = iou_compose(ref, ren)
    b, placed, hr = iou_width(ref, ren)
    if not quiet:
        pts = P.reshape(-1, 3)
        print("el %.1f lens %.0f  IoU(compose) %.4f  IoU(width-registered) %.4f  height ratio %.3f  size %.3f x %.3f x %.3f"
              % (el, lens, a, b, hr, *(pts.max(0) - pts.min(0))))
    if out:
        base = Image.open(os.path.join(HERE, "ref", "stump.png")).convert("RGB")
        A, B = np.asarray(ref) > 127, np.asarray(placed) > 127
        o = np.asarray(base).astype(float)
        o[A & ~B] = o[A & ~B] * 0.4 + np.array([0, 90, 255]) * 0.6     # reference only: blue
        o[B & ~A] = o[B & ~A] * 0.4 + np.array([255, 0, 0]) * 0.6      # model only: red
        edge = np.asarray(placed.filter(__import__("PIL.ImageFilter", fromlist=["x"]).FIND_EDGES)) > 60
        o[edge] = (0, 255, 0)
        Image.fromarray(o.astype(np.uint8)).save(out)
    return a, b


def measure_render(path, out=None):
    """A review_render.py picture (transparent ground) against the matte, both ways, plus band widths."""
    ren = Image.open(path).convert("RGBA").getchannel("A").point(lambda v: 255 if v > 16 else 0)
    ref = Image.open(os.path.join(HERE, "ref", "stump_matte.png")).getchannel("A").point(lambda v: 255 if v > 127 else 0)
    a = iou_compose(ref, ren)
    b, placed, hr = iou_width(ref, ren)
    A, B = np.asarray(ref) > 127, np.asarray(placed) > 127
    rb = ref.getbbox()
    worst = 0.0
    bands = []
    for i in range(10):
        y = int(rb[1] + (i + 0.5) * (rb[3] - rb[1]) / 10)
        wa, wb = A[y].sum(), B[y].sum()
        bands.append(round(float(wb - wa) / (rb[3] - rb[1]), 4))
        worst = max(worst, abs(bands[-1]))
    res = {"render": os.path.relpath(path, HERE), "iou_compose_style": round(float(a), 4),
           "iou_width_registered": round(float(b), 4), "height_ratio_model_over_ref": round(float(hr), 4),
           "band_width_error_over_height_top_to_bottom": bands, "worst_band": round(worst, 4)}
    print(res)
    if out:
        import json
        json.dump(res, open(out, "w"), indent=2)
    return res


BOXES = {  # the same places in ref/stump.png and in a render from the fitted camera (x0, y0, x1, y1)
    "face centre": (700, 220, 860, 290), "face front": (560, 300, 700, 340), "bark front": (760, 450, 900, 560),
    "bark right": (1020, 420, 1100, 560), "root front": (880, 760, 980, 860), "crease front": (690, 650, 740, 800),
    "knot": (470, 510, 500, 550),
    "moss": (975, 690, 1010, 740),
}


def colours(path):
    """Median sRGB of the same boxes in the reference and in the render laid over it (width-registered)."""
    ren = Image.open(path).convert("RGBA")
    refm = Image.open(os.path.join(HERE, "ref", "stump_matte.png"))
    rb, nb = refm.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox(), ren.getchannel("A").point(lambda v: 255 if v > 16 else 0).getbbox()
    s = (rb[2] - rb[0]) / (nb[2] - nb[0])
    n = ren.crop(nb).resize((rb[2] - rb[0], max(1, round((nb[3] - nb[1]) * s))), Image.LANCZOS)
    canvas = Image.new("RGBA", refm.size, (0, 0, 0, 0))
    canvas.paste(n, (rb[0], rb[3] - n.height))
    A, B = np.asarray(refm.convert("RGB")).astype(float), np.asarray(canvas.convert("RGB")).astype(float)
    out = {}
    for name, (x0, y0, x1, y1) in BOXES.items():
        a = np.median(A[y0:y1, x0:x1].reshape(-1, 3), 0)
        b = np.median(B[y0:y1, x0:x1].reshape(-1, 3), 0)
        out[name] = {"ref": [int(v) for v in a], "render": [int(v) for v in b], "diff": [int(v) for v in b - a]}
        print("%-13s ref %s  render %s  diff %s" % (name, out[name]["ref"], out[name]["render"], out[name]["diff"]))
    import json
    json.dump(out, open(os.path.join(os.path.dirname(path), "colour_compare.json"), "w"), indent=2)


def small(src, dst):
    """Scales a game-camera render so the stump is 90 px tall, on the game's grass green."""
    im = Image.open(src).convert("RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 16 else 0).getbbox())
    im = im.resize((max(1, round(im.width * 90 / im.height)), 90), Image.LANCZOS)
    bg = Image.new("RGBA", (im.width + 40, 130), (104, 142, 72, 255))
    bg.alpha_composite(im, (20, 20))
    row = Image.new("RGBA", (bg.width * 2 + bg.width * 3, bg.height * 3), (40, 40, 40, 255))
    row.paste(bg, (10, bg.height))
    row.paste(bg.convert("L").convert("RGBA"), (bg.width + 20, bg.height))
    row.paste(bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST), (bg.width * 2 + 30 - 30, 0))
    row.save(dst)
    print("stump %d x 90 px at the game camera ->" % im.width, dst)


if __name__ == "__main__":
    if "--colours" in sys.argv:
        colours(sys.argv[sys.argv.index("--colours") + 1]); sys.exit(0)
    if "--small" in sys.argv:
        i = sys.argv.index("--small"); small(sys.argv[i + 1], sys.argv[i + 2]); sys.exit(0)
    if "--render" in sys.argv:
        measure_render(sys.argv[sys.argv.index("--render") + 1], sys.argv[sys.argv.index("--json") + 1] if "--json" in sys.argv else None)
        sys.exit(0)
    if "--matte" in sys.argv:
        make_matte()
    if "--scan" in sys.argv:
        for el in (16, 18, 20, 22, 24, 26):
            for lens in (35, 50, 85, 135):
                run(el, lens)
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    run(shape.EL, shape.LENS, out)
