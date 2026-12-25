# Draws LastWatch-Guild/Media/Key.tga, the dungeon icon on the map: a silver key with nothing behind it.
import os, struct
from PIL import Image, ImageDraw
S = 1024
def shape(grow):
    m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m); g = grow
    d.ellipse((70-g, 312-g, 470+g, 712+g), fill=255)                     # bow
    d.rounded_rectangle((430-g, 462-g, 950+g, 562+g), 30, fill=255)      # shaft
    d.rounded_rectangle((690-g, 520-g, 770+g, 720+g), 20, fill=255)      # teeth
    d.rounded_rectangle((850-g, 520-g, 935+g, 770+g), 20, fill=255)
    d.rounded_rectangle((500-g, 425-g, 560+g, 599+g), 20, fill=255)      # collar
    d.ellipse((180+g, 422+g, 360-g, 602-g), fill=0)                      # hole
    return m.rotate(45, resample=Image.BICUBIC)
grad = Image.new("RGB", (S, S)); gd = ImageDraw.Draw(grad)
for y in range(S):
    t = min(1, max(0, (y - 120) / 780)); gd.line((0, y, S, y), fill=tuple(int(a+(b-a)*t) for a, b in zip((246, 252, 255), (112, 168, 205))))
img = Image.new("RGBA", (S, S), (14, 20, 34, 0))
img.paste((14, 20, 34, 255), (0, 0), shape(42)); img.paste(grad, (0, 0), shape(0))
img = img.resize((64, 64), Image.LANCZOS)
out = os.path.join(os.path.dirname(__file__), "..", "LastWatch-Guild", "Media", "Key.tga")
px = b"".join(bytes((b, g, r, a)) for r, g, b, a in (img.getpixel((x, y)) for y in range(63, -1, -1) for x in range(64)))
open(out, "wb").write(bytes((0, 0, 2)) + bytes(9) + struct.pack("<HHBB", 64, 64, 32, 8) + px)
