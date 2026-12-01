"""Join review.py's two views of each piece into review/<id>.png and all of them into review/sheet.png."""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
R = os.path.join(HERE, "review")
IDS = ["stereo_set", "aquarium", "dome_lamp", "desk_globe", "espresso_machine",
       "bar_cart", "boucle_chair", "arch_bookcase", "record_stand", "arc_lamp_brass",
       "chess_set", "aroma_diffuser", "knit_basket", "retro_speaker"]
W = 480
for pid in IDS:
    a, s = os.path.join(R, "_%s_a.png" % pid), os.path.join(R, "_%s_s.png" % pid)
    if os.path.exists(a) and os.path.exists(s):
        im = Image.new("RGB", (2 * W, W))
        for k, p in enumerate((a, s)):
            im.paste(Image.open(p).convert("RGB"), (k * W, 0))
            os.remove(p)
        ImageDraw.Draw(im).text((8, 8), pid, fill=(0, 0, 0))
        im.save(os.path.join(R, pid + ".png"))
sheet = Image.new("RGB", (5 * 2 * W, 3 * W), (200, 200, 205))
for i, pid in enumerate(IDS):
    p = os.path.join(R, pid + ".png")
    if os.path.exists(p):
        sheet.paste(Image.open(p).convert("RGB"), ((i % 5) * 2 * W, (i // 5) * W))
sheet.resize((sheet.width // 2, sheet.height // 2)).save(os.path.join(R, "sheet.png"))
print("SHEET review/sheet.png")
