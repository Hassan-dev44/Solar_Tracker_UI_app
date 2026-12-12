from PIL import Image, ImageDraw, ImageFilter
import math, os

S = 1024
img = Image.new("RGB", (S, S), (7, 16, 28))
d = ImageDraw.Draw(img)
for y in range(S):
    d.line([(0, y), (S, y)], fill=(7, 16 + int(34 * y / S), 28 + int(46 * y / S)))

glow = Image.new("RGB", (S, S), (0, 0, 0))
g = ImageDraw.Draw(glow)
teal = (45, 212, 191)
yellow = (253, 224, 71)

# circuit traces
traces = [
    [(60, 880), (260, 880), (330, 810)],
    [(964, 880), (764, 880), (694, 810)],
    [(60, 700), (170, 700), (230, 640)],
    [(964, 700), (854, 700), (794, 640)],
]
for t in traces:
    g.line(t, fill=teal, width=14)
    x, y = t[0]
    g.ellipse([x - 18, y - 18, x + 18, y + 18], fill=teal)

# sun + rays
cx, cy, r = 740, 250, 105
g.ellipse([cx - r, cy - r, cx + r, cy + r], fill=yellow)
for i in range(12):
    a = math.radians(i * 30)
    g.line([(cx + math.cos(a) * (r + 25), cy + math.sin(a) * (r + 25)),
            (cx + math.cos(a) * (r + 85), cy + math.sin(a) * (r + 85))],
           fill=yellow, width=16)

# solar panel
p = [(220, 800), (804, 800), (720, 440), (304, 440)]
g.polygon(p, fill=(30, 100, 200))
for i in range(1, 4):
    t = i / 4
    a = (p[3][0] + (p[2][0] - p[3][0]) * t, p[3][1])
    b = (p[0][0] + (p[1][0] - p[0][0]) * t, p[0][1])
    g.line([a, b], fill=(160, 220, 255), width=10)
for i in range(1, 3):
    t = i / 3
    y = p[3][1] + (p[0][1] - p[3][1]) * t
    xl = p[3][0] + (p[0][0] - p[3][0]) * t
    xr = p[2][0] + (p[1][0] - p[2][0]) * t
    g.line([(xl, y), (xr, y)], fill=(160, 220, 255), width=10)
g.polygon(p, outline=(200, 240, 255), width=12)

blur = glow.filter(ImageFilter.GaussianBlur(28))
img = Image.blend(img, Image.composite(blur, img, blur.convert("L")), 0.9)
img.paste(glow, (0, 0), glow.convert("L").point(lambda v: 255 if v > 10 else 0))

os.makedirs("assets/icon", exist_ok=True)
img.save("assets/icon/icon.png")
print("icon done")
