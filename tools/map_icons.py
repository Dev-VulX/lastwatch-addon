# Draws the map icons that have nothing behind them: Anvil, MapSheet, Dragon and Note (.tga, 64 x 64) in LastWatch-Guild/Media.
# Same way as dungeon_key.py: a shape, a dark edge around it so it reads on any map, and clear everywhere else.
import os, struct
from PIL import Image, ImageDraw, ImageFilter, ImageChops
S = 1024
EDGE = (14, 16, 24)
def poly(*pts):
    m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).polygon(pts, fill=255); return m
def fade(a, b, top=0, bottom=S):
    g = Image.new("RGB", (S, S)); d = ImageDraw.Draw(g)
    for y in range(S):
        t = min(1, max(0, (y - top) / (bottom - top))); d.line((0, y, S, y), fill=tuple(int(p + (q - p) * t) for p, q in zip(a, b)))
    return g
def build(name, parts, details=None, edge=44):
    img = Image.new("RGBA", (S, S), EDGE + (0,)); whole = Image.new("L", (S, S), 0)
    for m, _ in parts: whole = ImageChops.lighter(whole, m)
    # the dark edge: everything within `edge` of the shape
    big = whole.resize((256, 256), Image.LANCZOS).filter(ImageFilter.MaxFilter(2 * (edge // 4) + 1)).filter(ImageFilter.GaussianBlur(2)).resize((S, S), Image.BICUBIC).point(lambda v: min(255, max(0, (v - 100) * 5)))
    img.paste(EDGE + (255,), (0, 0), big)
    for m, col in parts: img.paste(col if isinstance(col, Image.Image) else Image.new("RGB", (S, S), col), (0, 0), m)
    if details: details(ImageDraw.Draw(img))
    img = img.resize((64, 64), Image.LANCZOS)
    px = b"".join(bytes((b, g, r, a)) for r, g, b, a in (img.getpixel((x, y)) for y in range(63, -1, -1) for x in range(64)))
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LastWatch-Guild", "Media", name + ".tga")
    open(out, "wb").write(bytes((0, 0, 2)) + bytes(9) + struct.pack("<HHBB", 64, 64, 32, 8) + px)

# anvil: horn to the left, waist, wide foot, light along the top face
build("Anvil", [
    (poly((330, 420), (930, 420), (930, 540), (760, 590), (700, 680), (720, 760), (850, 800), (850, 890), (250, 890), (250, 800), (380, 760), (420, 680), (390, 610), (230, 560), (70, 440), (330, 440)), fade((176, 186, 200), (84, 92, 108), 420, 890)),
    (poly((70, 440), (330, 330), (930, 330), (930, 450), (330, 450)), fade((248, 251, 255), (206, 215, 226), 330, 450)),
], lambda d: d.rectangle((760, 330, 815, 390), fill=(70, 78, 94)))

# map sheet: three folds and a red cross
def marks(d):
    for x, y in ((190, 640), (270, 560), (360, 520), (450, 560), (530, 600)): d.ellipse((x - 26, y - 26, x + 26, y + 26), fill=(110, 70, 34))
    for a in (((640, 380), (820, 580)), ((820, 380), (640, 580))): d.line(a, fill=(196, 28, 28), width=72)
build("MapSheet", [
    (poly((90, 260), (370, 170), (370, 770), (90, 860)), fade((246, 226, 176), (214, 182, 122), 170, 860)),
    (poly((370, 170), (650, 260), (650, 860), (370, 770)), fade((214, 186, 130), (178, 144, 88), 170, 860)),
    (poly((650, 260), (930, 170), (930, 770), (650, 860)), fade((246, 226, 176), (214, 182, 122), 170, 860)),
], marks)

# dragon's head, facing left: horns, brow, snout, jaw
def face(d):
    d.polygon(((400, 440), (520, 400), (500, 480)), fill=(255, 214, 70))
    d.ellipse((130, 505, 180, 545), fill=(60, 10, 10))
    for x in (190, 270, 350): d.polygon(((x, 640), (x + 56, 640), (x + 28, 720)), fill=(250, 244, 226))
build("Dragon", [
    (poly((560, 340), (700, 230), (930, 120), (830, 290), (700, 420)), fade((250, 238, 206), (206, 178, 128), 120, 420)),
    (poly((660, 440), (800, 380), (960, 360), (850, 480), (720, 560)), fade((250, 238, 206), (190, 160, 112), 360, 560)),
    (poly((250, 700), (520, 690), (640, 760), (460, 850), (270, 800)), fade((176, 34, 26), (112, 16, 14), 690, 850)),
    (poly((80, 540), (130, 470), (330, 420), (420, 320), (580, 280), (740, 400), (800, 580), (860, 900), (620, 900), (580, 740), (400, 650), (110, 650)), fade((232, 74, 46), (142, 22, 18), 280, 900)),
], face)

# note: a sheet with a turned corner and writing
def lines(d):
    d.polygon(((640, 130), (800, 290), (640, 290)), fill=(196, 164, 104))
    for y, x in ((390, 700), (500, 700), (610, 700), (720, 560)): d.rounded_rectangle((320, y, x, y + 44), 20, fill=(104, 70, 38))
build("Note", [(poly((220, 130), (640, 130), (800, 290), (800, 890), (220, 890)), fade((255, 244, 208), (226, 198, 142), 130, 890))], lines)
