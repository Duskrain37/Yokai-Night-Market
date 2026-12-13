"""Bake the desktop ultimate spell ornaments from antialiased ink shapes."""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

CELL = 256
SUPERSAMPLE = 3
SHEET = Path(__file__).resolve().parents[1] / "assets/sprites/animation/ultimate-rites-pc.webp"


def rotate(x, y, angle):
    c, s = math.cos(angle), math.sin(angle)
    return (128 + x * c - y * s, 128 + x * s + y * c)


def points(radius, count, turn=0.0):
    return [rotate(radius, 0, turn + math.tau * i / count) for i in range(count)]


def polygon(canvas, vertices, fill):
    ImageDraw.Draw(canvas).polygon([(round(x * SUPERSAMPLE), round(y * SUPERSAMPLE)) for x, y in vertices], fill)


def line(canvas, vertices, fill, width=1, closed=False):
    scaled = [(round(x * SUPERSAMPLE), round(y * SUPERSAMPLE)) for x, y in vertices]
    if closed:
        scaled.append(scaled[0])
    ImageDraw.Draw(canvas).line(scaled, fill=fill, width=max(1, round(width * SUPERSAMPLE)), joint="curve")


def arc(canvas, radius, begin, end, fill, width=1):
    verts = [rotate(radius, 0, begin + (end - begin) * t / 64) for t in range(65)]
    line(canvas, verts, fill, width)


def rhombus(canvas, x, y, width, height, angle, fill):
    center = rotate(x, y, angle)
    contour = [rotate(x + dx, y + dy, angle) for dx, dy in [(width, 0), (0, -height),
        (-width, 0), (0, height)]]
    polygon(canvas, contour, fill)
    if width >= 4:
        line(canvas, [center, contour[1]], (255, 245, 203, 229), .7)


def texture(paint, glow):
    layer = Image.new("RGBA", (CELL * SUPERSAMPLE, CELL * SUPERSAMPLE))
    paint(layer)
    alpha = layer.getchannel("A")
    mist = Image.new("RGBA", layer.size, (*glow, 0))
    mist.putalpha(alpha.filter(ImageFilter.GaussianBlur(6 * SUPERSAMPLE)).point(lambda a: round(a * .88)))
    aura = Image.new("RGBA", layer.size, (*glow, 0))
    aura.putalpha(alpha.filter(ImageFilter.GaussianBlur(2.25 * SUPERSAMPLE)).point(lambda a: round(a * .91)))
    mist.alpha_composite(aura)
    mist.alpha_composite(layer)
    return mist.resize((CELL, CELL), Image.Resampling.LANCZOS)


def siming_ring(canvas):
    gold, ink = (255, 200, 87, 214), (229, 100, 42, 196)
    for rad, shade in [(110, gold), (99, ink), (79, gold), (68, ink), (49, gold)]:
        arc(canvas, rad, 0, math.tau, shade, 1.6)
    for i in range(12):
        a = math.tau * i / 12
        rhombus(canvas, 110, 0, 6, 3.6, a, (255, 242, 175, 246))
        line(canvas, [rotate(101, 0, a), rotate(80, 0, a)], ink, .95)
        for stroke in range(3):
            y = -7 + 6 * stroke
            line(canvas, [rotate(93, y, a), rotate(86, y, a), rotate(83, y + 2.8, a)], gold, 1.05)
    line(canvas, points(72, 8, math.pi / 8), gold, .85, closed=True)
    line(canvas, points(54, 4, math.pi / 4), ink, 1.45, closed=True)


def fox_ring(canvas):
    ruby, rose, white = (218, 50, 79, 201), (250, 116, 157, 224), (255, 215, 176, 250)
    arc(canvas, 76, 0, math.tau, ruby)
    arc(canvas, 68, 0, math.tau, rose, 1.4)
    for i in range(9):
        turn = math.tau * i / 9
        outer = [rotate(80 + 34 * math.sin(math.pi * t / 32),
                        24 * (t / 32 - .34) if t > 10 else (t - 10) * 1.18, turn) for t in range(33)]
        inner = [rotate(79 + 23 * math.sin(math.pi * t / 25), 13 * (t / 25 - .39), turn) for t in range(26)]
        line(canvas, outer, ruby, 3.3)
        line(canvas, outer[4:30], rose, 1.4)
        line(canvas, inner, white, 1)
        rhombus(canvas, 68, 0, 4.5, 2.1, turn, white)
    line(canvas, points(42, 9, math.pi / 18), ruby, 1.2, closed=True)


def lantern_ring(canvas):
    gold, bright = (255, 182, 56, 219), (255, 245, 181, 245)
    for rad, shade, width in [(112, bright, 2.0), (104, gold, 1.25), (85, bright, 1.0), (73, gold, 1.0)]:
        line(canvas, points(rad, 8, math.pi / 8), shade, width, closed=True)
    for i in range(8):
        a = math.tau * i / 8
        line(canvas, [rotate(x, y, a) for x, y in [(83, 0), (89, -13), (100, -10), (108, 0),
             (100, 10), (89, 13), (83, 0)]], bright, 1.2)
        rhombus(canvas, 92, 0, 4, 3, a, gold)
        for j in [-1, 1]:
            line(canvas, [rotate(77, 20 * j, a), rotate(86, 24 * j, a), rotate(91, 18 * j, a)], gold, 1.2)
    for i in range(16):
        a = math.tau * i / 16
        line(canvas, [rotate(54, 0, a), rotate(67, 0, a)], gold, 1.1)


def fortune_slip(canvas):
    polygon(canvas, [(91, 42), (162, 39), (167, 207), (93, 215), (85, 163)], (116, 26, 18, 211))
    line(canvas, [(92, 46), (156, 43), (162, 204), (96, 209)], (255, 220, 124, 255), 2.6, closed=True)
    line(canvas, [(100, 57), (146, 55), (153, 191), (103, 197)], (243, 132, 48, 229), 1.2, closed=True)
    shade = (255, 244, 180, 250)
    for stroke in [[(118, 73), (137, 74), (127, 89), (110, 102)], [(140, 90), (121, 110),
                   (138, 112), (116, 135), (130, 138)], [(131, 137), (109, 152), (141, 159)],
                   [(125, 158), (124, 179), (138, 176)]]:
        line(canvas, stroke, shade, 3.3)


def fox_flower(canvas):
    ruby, hot = (221, 49, 87, 223), (255, 190, 155, 253)
    for i in range(9):
        a = math.tau * i / 9
        blade = [rotate(x, y, a) for x, y in [(30, 6), (63, 18), (104, 5),
                 (114, -24), (87, -3), (55, -9), (30, 6)]]
        polygon(canvas, blade, (224, 72, 98, 133))
        line(canvas, blade[1:5], hot, 2.4)
        line(canvas, blade[3:7], ruby, 2.0)
    line(canvas, [(93, 90), (114, 104), (128, 97), (142, 104), (163, 90), (155, 134),
                  (128, 157), (101, 134)], hot, 4.0, closed=True)
    line(canvas, [(110, 126), (128, 143), (146, 126)], hot, 2.6)


def dawn_flower(canvas):
    bright, gold = (255, 251, 200, 251), (255, 180, 61, 215)
    for i in range(16):
        a = math.tau * i / 16
        polygon(canvas, [rotate(x, y, a) for x, y in [(21, -3), (108 if i % 2 == 0 else 84, 0),
                (26, 6), (42, 2)]], (255, 222, 116, 174))
        line(canvas, [rotate(29, 0, a), rotate(89 if i % 2 == 0 else 75, 0, a)], bright, 1.1)
    for r, ink in [(42, gold), (27, bright), (16, bright)]:
        arc(canvas, r, 0, math.tau, ink, 2.2)
    polygon(canvas, points(12, 8), (255, 245, 198, 230))


def guardian_dome(canvas):
    gold, light = (255, 181, 51, 230), (255, 242, 169, 247)
    center = (128, 224)
    for radius, ink, width in [(107, gold, 4.0), (100, light, 2.6), (92, gold, 1.1)]:
        line(canvas, [(center[0] + radius * math.cos(math.pi * t / 64),
             center[1] - 1.77 * radius * math.sin(math.pi * t / 64)) for t in range(65)], ink, width)
    line(canvas, [(21, 224), (38, 235), (68, 240), (128, 244), (188, 240), (218, 235), (235, 224)], light, 2.1)
    for x in [52, 76, 102, 128, 154, 180, 204]:
        tip = 224 - 174 * math.sqrt(max(0.0, 1 - ((x - 128) / 101) ** 2))
        line(canvas, [(x, 232), (x, max(47, tip + 16))], (255, 202, 76, 89), .85)
        diamond = [(x, max(42, tip + 4)), (x + 5, max(52, tip + 15)),
                   (x, max(63, tip + 25)), (x - 5, max(52, tip + 15))]
        line(canvas, diamond, light, 1.2, closed=True)


def spark(canvas):
    polygon(canvas, [(128, 18), (140, 108), (214, 128), (141, 140), (128, 238),
              (115, 141), (42, 128), (114, 113)], (255, 222, 116, 241))
    polygon(canvas, [(128, 51), (132, 120), (181, 128), (131, 132), (128, 204),
              (124, 133), (78, 128), (123, 123)], (255, 250, 218, 255))


def main():
    sheet = Image.new("RGBA", (4 * CELL, 2 * CELL))
    shapes = [
        (siming_ring, (230, 95, 18)), (fox_ring, (233, 48, 83)),
        (lantern_ring, (249, 157, 38)), (fortune_slip, (241, 108, 28)),
        (fox_flower, (245, 50, 73)), (dawn_flower, (255, 178, 40)),
        (guardian_dome, (252, 167, 28)), (spark, (255, 193, 41)),
    ]
    for i, (paint, glow) in enumerate(shapes):
        sheet.paste(texture(paint, glow), (i % 4 * CELL, i // 4 * CELL))
    sheet.save(SHEET, "WEBP", lossless=True, method=6)


if __name__ == "__main__":
    main()
