"""The review sheet of every design's front: the part of each colour map that shows on her front (the
torso's columns 67 +- 24, rows 9 to 58; see patterns_more.py), stretched to a stitch's real shape
(9 x 7.5 mm), labelled and grouped by tier. No Blender needed:

    uv run --no-project --with numpy --with pillow python art/world_assets/sweater/review_fronts.py

writes review/fronts_sheet.jpg.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import patterns as PT  # noqa: E402

NAMES = {"common": "Common", "rare": "Rare", "ultra_rare": "Ultra Rare", "legendary": "Legendary", "mythic": "Mythic", "fabled": "Fabled"}
COLS, CW, CH, PAD = 10, 150, 172, 22


def font(size):
    for p in ("/System/Library/Fonts/Supplemental/Arial.ttf", "/System/Library/Fonts/Helvetica.ttc"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def front(sw, parts, marks):
    gs = sw["draw"](parts, marks)
    g = gs["torso"]
    pal = np.array(PT.palette(sw))
    for k, a in gs.items():
        assert 0 <= a.min() and a.max() < len(pal), (sw["id"], k, int(a.max()), len(pal))
    W = g.shape[1]
    crop = g[2:66, W // 2 - 30:W // 2 + 31]
    rgb = (pal[crop] * 255).astype("uint8")
    return Image.fromarray(rgb).resize((int(crop.shape[1] * 9 / 7.5 * 2), crop.shape[0] * 2), Image.NEAREST)


def main():
    lay = json.load(open(os.path.join(HERE, "layout.json")))
    parts = {k: (v["h"], v["w"]) for k, v in lay["regions"].items()}
    marks = lay["marks"]
    groups = [(t, [s for s in PT.SWEATERS if s["tier"] == t]) for t in PT.TIERS]
    rows = sum(1 + (len(d) + COLS - 1) // COLS for _, d in groups)
    sheet = Image.new("RGB", (COLS * CW, rows * CH), (240, 236, 228))
    dr = ImageDraw.Draw(sheet)
    y = 0
    for t, ds in groups:
        dr.text((10, y + 60), "%s (%d)" % (NAMES[t], len(ds)), fill=(40, 30, 20), font=font(40))
        y += CH
        for i, sw in enumerate(ds):
            im = front(sw, parts, marks)
            im.thumbnail((CW - 8, CH - PAD - 4))
            x0, y0 = (i % COLS) * CW, y + (i // COLS) * CH
            sheet.paste(im, (x0 + (CW - im.width) // 2, y0 + 2))
            dr.text((x0 + 4, y0 + CH - PAD), sw["name"][:24], fill=(30, 30, 30), font=font(13))
        y += ((len(ds) + COLS - 1) // COLS) * CH
    os.makedirs(os.path.join(HERE, "review"), exist_ok=True)
    out = os.path.join(HERE, "review", "fronts_sheet.jpg")
    sheet.save(out, quality=85)
    if len(sys.argv) > 1:   # also each tier alone, larger, to look at
        for t, ds in groups:
            n = len(ds)
            s2 = Image.new("RGB", (5 * 260, ((n + 4) // 5) * 300), (240, 236, 228))
            d2 = ImageDraw.Draw(s2)
            for i, sw in enumerate(ds):
                im = front(sw, parts, marks)
                im.thumbnail((250, 270))
                s2.paste(im, ((i % 5) * 260 + 5, (i // 5) * 300 + 2))
                d2.text(((i % 5) * 260 + 5, (i // 5) * 300 + 278), sw["name"], fill=(0, 0, 0), font=font(15))
            s2.save(os.path.join(sys.argv[1], "tier_%s.png" % t))
    print(out)


if __name__ == "__main__":
    main()
