"""Draws the school building as game pixel art (192x256, scaled x4)."""
import random
from PIL import Image, ImageDraw

W, H, SCALE = 192, 256, 4
random.seed(7)
im = Image.new("RGB", (W, H))
d = ImageDraw.Draw(im)

OUT = (43, 34, 56)
SKY = [(74, 150, 235), (96, 168, 242), (122, 186, 247), (150, 204, 251), (178, 220, 253)]
CLOUD, CLOUD_S = (244, 250, 255), (208, 228, 247)
G0, G1, G2, G3 = (236, 206, 134), (206, 170, 94), (168, 132, 66), (118, 90, 44)
GLASS, GLASS_L = (34, 44, 70), (74, 102, 150)
B1, B2, B3 = (224, 216, 198), (192, 182, 162), (150, 140, 122)
C1, C2, C3 = (214, 212, 206), (168, 166, 162), (112, 112, 116)
RECESS = (52, 50, 62)
S1, S2 = (204, 200, 192), (176, 172, 164)
T1, T2, T3, TRUNK = (132, 186, 76), (88, 138, 54), (52, 92, 42), (96, 72, 52)

def r(x0, y0, x1, y1, c): d.rectangle([x0, y0, x1, y1], fill=c)
def box(x0, y0, x1, y1, c): d.rectangle([x0, y0, x1, y1], fill=c, outline=OUT)
def blob(cx, cy, rad, c): d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=c)

# sky: hard colour bands like old games
band = 190 // len(SKY)
for i, c in enumerate(SKY):
    r(0, i * band, W, (i + 1) * band + 1, c)
r(0, len(SKY) * band, W, H, SKY[-1])
for x in range(0, 70, 2):                      # contrail
    d.point((x, 70 - x), fill=CLOUD)
for cx, cy in [(14, 26), (36, 44)]:            # clouds
    r(cx - 8, cy, cx + 10, cy + 4, CLOUD_S); r(cx - 6, cy - 3, cx + 6, cy + 2, CLOUD); r(cx - 2, cy - 6, cx + 3, cy, CLOUD)

# side tower (behind)
box(20, 62, 62, 222, B1)
r(56, 63, 61, 221, B2)
for y in range(72, 220, 10):
    r(21, y, 55, y, B2)
    for x in range(26, 52, 8):
        r(x, y + 3, x + 2, y + 6, B3)
r(36, 50, 37, 62, C3)                          # antenna

# main building - roof railing
r(52, 20, 186, 20, C3)
for x in range(52, 187, 4):
    r(x, 17, x, 20, C3)
box(52, 22, 186, 178, G1)
r(53, 23, 62, 177, G0)                         # lit side face
r(62, 23, 62, 177, G2)

FLOORS = 6
fh = (178 - 24) // FLOORS
for k in range(FLOORS):
    y0 = 24 + k * fh
    y1 = y0 + fh - 3
    # windows behind the lamellae
    wins = [(70, 96)] if k % 2 else [(70, 110)]
    if k in (3, 4):
        wins.append((140, 160))
    for wx0, wx1 in wins:
        r(wx0, y0 + 3, wx1, y1 - 1, GLASS)
        r(wx0, y0 + 3, wx1, y0 + 5, GLASS_L)
    # vertical lamellae
    for x in range(64, 186, 3):
        r(x, y0, x, y1, G2)
        r(x + 1, y0, x + 1, y1, G0)
    # ledge between floors
    r(53, y1 + 1, 185, y1 + 1, G0)
    r(53, y1 + 2, 185, y1 + 3, G3)

# banner (stylised, no real QR code)
box(106, 146, 130, 168, (250, 250, 252))
for i in range(3):
    r(110, 149 + i * 2, 126, 149 + i * 2, (90, 110, 170))
for _ in range(14):
    x, y = random.randint(113, 122), random.randint(156, 164)
    r(x, y, x + 1, y + 1, (40, 60, 120))

# underside of the overhang
r(40, 179, 187, 184, G3)
r(40, 185, 187, 185, OUT)

# ground floor
r(40, 186, 186, 222, RECESS)
for x in range(44, 186, 12):
    r(x, 190, x + 8, 218, (66, 70, 88))
    r(x, 190, x + 8, 192, (96, 104, 130))
for cx in (84, 120):                           # columns
    box(cx, 186, cx + 8, 222, C1)
    r(cx + 6, 187, cx + 7, 221, C2)
box(136, 186, 140, 222, C1); box(178, 186, 182, 222, C1)
d.line([(140, 188), (178, 220)], fill=C1, width=4)   # X brace
d.line([(178, 188), (140, 220)], fill=C1, width=4)
d.line([(140, 190), (178, 222)], fill=C2, width=1)
d.line([(178, 190), (140, 222)], fill=C2, width=1)

# low wing on the left
box(0, 198, 40, 222, C2)
r(1, 204, 39, 210, RECESS)

# sidewalk
r(0, 223, W, H, S1)
r(0, 223, W, 224, C3)
for y in (234, 246):
    r(0, y, W, y, S2)
for row, y in enumerate((224, 235, 247)):
    for x in range(row * 8 % 16, W, 16):
        r(x, y, x, y + 10, S2)

# lamp post
r(8, 150, 9, 236, (70, 74, 84))
box(5, 145, 12, 151, (255, 226, 140))

# tree
d.line([(32, 236), (34, 190), (30, 160)], fill=TRUNK, width=3)
d.line([(33, 196), (50, 170)], fill=TRUNK, width=2)
d.line([(31, 180), (16, 162)], fill=TRUNK, width=2)
for cx, cy, rad in [(30, 140, 16), (12, 154, 12), (50, 160, 12), (44, 132, 12), (18, 128, 11)]:
    blob(cx, cy, rad, T3)
for cx, cy, rad in [(27, 136, 12), (10, 150, 8), (47, 156, 8), (41, 128, 9), (16, 124, 8)]:
    blob(cx, cy, rad, T2)
for cx, cy, rad in [(23, 131, 5), (8, 146, 3), (44, 152, 3), (38, 124, 4), (14, 120, 3)]:
    blob(cx, cy, rad, T1)

# a student with a backpack
def student(x, y, hoodie):
    r(x + 1, y - 16, x + 5, y - 13, (40, 30, 30))        # hair
    r(x + 1, y - 13, x + 5, y - 11, (240, 200, 160))     # face
    r(x + 4, y - 12, x + 4, y - 12, OUT)                 # eye
    r(x, y - 10, x + 6, y - 5, hoodie)                   # hoodie
    r(x - 2, y - 10, x - 1, y - 5, (60, 100, 70))        # backpack
    r(x + 1, y - 4, x + 2, y - 1, (60, 80, 140))         # legs
    r(x + 4, y - 4, x + 5, y - 1, (60, 80, 140))
    r(x, y, x + 2, y, OUT); r(x + 4, y, x + 6, y, OUT)   # shoes
student(150, 238, (220, 90, 70))
student(66, 232, (90, 120, 220))

im = im.resize((W * SCALE, H * SCALE), Image.NEAREST)
im.save(__file__.replace("draw_schule.py", "schule-pixel.png"))
print("ok", im.size)
