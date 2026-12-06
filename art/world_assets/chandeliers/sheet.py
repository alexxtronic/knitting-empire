"""Stacks the reference sheet above the Cycles lineup: review/sheet.png."""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
a = Image.open(os.path.join(HERE, "ref", "chandeliers_chatgpt.png")).convert("RGB")
b = Image.open(os.path.join(HERE, "review", "lineup.png")).convert("RGB")
b = b.resize((a.width, int(b.height * a.width / b.width)))
s = Image.new("RGB", (a.width, a.height + b.height), (255, 255, 255))
s.paste(a, (0, 0))
s.paste(b, (0, a.height))
s.save(os.path.join(HERE, "review", "sheet.png"))
