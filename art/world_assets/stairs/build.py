"""Stair plank texture, from Alex's ChatGPT painting (ref/planks_chatgpt.png): six honey-oak boards laid
across, grain running left to right. The painting has nail heads at its ends; they repeat at every seam
when tiled, so the build rolls the picture half a tile (nails to the middle), paints each pair out with
the wood beside it (mirrored, feathered) and rolls it back, then fades a few pixels at the wrap so the
edge matches, and writes a 1024 px colour map and a normal map from its luminance.

    uv run --no-project --with numpy --with pillow python art/world_assets/stairs/build.py

Outputs assets/textures/stairs/stair_planks.png and stair_planks_n.png (then import). One tile is six
boards: scripts/stair_parts.gd lays it 1.2 m along the grain and 0.9 m across (a board 15 cm wide).
"""
import os
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SRC = os.path.join(HERE, "ref", "planks_chatgpt.png")
OUT = os.path.join(ROOT, "assets", "textures", "stairs")
N = 1024

im = Image.open(SRC).convert("RGB")
a = np.array(im).astype(np.float32)
h, w, _ = a.shape
a = np.roll(a, w // 2, axis=1)  # nails to the middle
# find nail pixels: dark, bluish-grey, low saturation, near the middle columns
cx0, cx1 = w // 2 - 70, w // 2 + 70
reg = a[:, cx0:cx1]
mx = reg.max(axis=2)
mn = reg.min(axis=2)
sat = (mx - mn) / np.maximum(mx, 1)
mask = ((sat < 0.45) & (mx < 190)) | (reg[:, :, 2] > reg[:, :, 0] * 0.8)
mask_full = np.zeros((h, w), np.float32)
mask_full[:, cx0:cx1] = mask
m = Image.fromarray((mask_full * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(35)).filter(ImageFilter.GaussianBlur(4))
mask_full = np.array(m).astype(np.float32)[:, :, None] / 255.0
# donor: the wood 160 px to the left, mirrored (keeps the grain's rhythm), rows unchanged
donor = np.roll(a, 160, axis=1)[:, ::-1]
donor = np.roll(donor, -(w - 1 - 2 * (w // 2)) , axis=1)
donor = np.roll(a, 180, axis=1)
a = a * (1 - mask_full) + donor * mask_full
a = np.roll(a, -(w // 2), axis=1)
# make the wrap seamless: cross-fade a band at each edge with the rolled-over copy
band = 48
out = a.copy()
for ax in (0, 1):
    b = np.roll(out, out.shape[ax] // 2, axis=ax)
    k = np.zeros(out.shape[ax], np.float32)
    ramp = np.linspace(0, 1, band, dtype=np.float32)
    k[:band] = 1 - ramp  # at the edge: all rolled-over copy
    k[-band:] = ramp[::-1] * 0 + (1 - ramp[::-1])
    sh = [1, 1, 1]
    sh[ax] = out.shape[ax]
    k = k.reshape(sh)
    # only blend visibly seam-prone edges softly
    out = out * (1 - 0.5 * k) + b * (0.5 * k)
img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).resize((N, N), Image.LANCZOS)
os.makedirs(OUT, exist_ok=True)
img.save(os.path.join(OUT, "stair_planks.png"))

# normal map from luminance (grain and board gaps are dark)
g = np.array(img.convert("L")).astype(np.float32) / 255.0
g = np.array(Image.fromarray((g * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255.0
dx = (np.roll(g, -1, 1) - np.roll(g, 1, 1)) * 2.2
dy = (np.roll(g, -1, 0) - np.roll(g, 1, 0)) * 2.2
nz = np.ones_like(g)
ln = np.sqrt(dx * dx + dy * dy + nz * nz)
nrm = np.stack([(-dx / ln) * 0.5 + 0.5, (dy / ln) * 0.5 + 0.5, (nz / ln) * 0.5 + 0.5], axis=2)
Image.fromarray((nrm * 255).astype(np.uint8)).save(os.path.join(OUT, "stair_planks_n.png"))
img.resize((512, 512)).save(os.path.join(HERE, "out", "tile_preview.png"))
print("wrote", OUT)
