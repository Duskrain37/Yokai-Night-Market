"""Bake the individual projectile models and shared battle accents to one texture."""

import argparse
import math
import random
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageFilter


CELL = (112, 80)
COLUMNS = 8
SCALE = 3
RGB = ImageColor.getrgb


class Tile:
    def __init__(self):
        self.image = Image.new("RGBA", (CELL[0] * SCALE, CELL[1] * SCALE))
        self.brush = ImageDraw.Draw(self.image)

    @staticmethod
    def coords(points):
        return [tuple(round(axis * SCALE) for axis in point) for point in points]

    def line(self, points, color, width=1):
        self.brush.line(self.coords(points), fill=color, width=round(width * SCALE), joint="curve")

    def polygon(self, points, color):
        self.brush.polygon(self.coords(points), fill=color)

    def ellipse(self, left, top, right, bottom, color):
        self.brush.ellipse(tuple(round(n * SCALE) for n in (left, top, right, bottom)), fill=color)

    def material(self, points, light, middle, shade, border, noise=0.0):
        outline = self.coords(points)
        mask = Image.new("L", self.image.size)
        ImageDraw.Draw(mask).polygon(outline, fill=255)
        left, top, right, bottom = mask.getbbox()
        highlight, body, shadow = [RGB(color) for color in (light, middle, shade)]
        material = Image.new("RGB", self.image.size)
        pixels = material.load()
        rng = random.Random(left * 1000 + top * 100 + bottom)
        for y in range(top, bottom):
            t = (y - top) / max(1, bottom - top - 1)
            fraction = min(1.0, t * 2.2) if t < .45 else (t - .45) / .55
            a, b = (highlight, body) if t < .45 else (body, shadow)
            for x in range(left, right):
                grain = rng.uniform(-noise, noise) + 3.8 * math.sin(x * .31 + y * .17)
                pixels[x, y] = tuple(min(255, max(0, int(u * (1 - fraction) + v * fraction + grain))) for u, v in zip(a, b))
        self.image.paste(material, (0, 0), mask)
        self.line([*points, points[0]], border, 1.5)

    def glow(self, at, spread, color, alpha):
        layer = Image.new("RGBA", self.image.size)
        ink = ImageDraw.Draw(layer)
        x, y = at
        rx, ry = spread
        ink.ellipse(tuple(round(n * SCALE) for n in (x - rx, y - ry, x + rx, y + ry)), fill=(*RGB(color), alpha))
        self.image.alpha_composite(layer.filter(ImageFilter.GaussianBlur(5 * SCALE)))

    def star(self, at, span, color):
        x, y = at
        self.polygon([(x - span, y), (x - span / 5, y - span / 5), (x, y - span * 1.25),
                      (x + span / 5, y - span / 5), (x + span, y),
                      (x + span / 5, y + span / 5), (x, y + span * 1.25), (x - span / 5, y + span / 5)], color)

    def draw(self):
        return self.image.resize(CELL, Image.Resampling.LANCZOS)


def wooden_sign(ink, style):
    cold = style == "frost-sign"
    downpour = style == "sign-rain"
    ink.material([(16, 43), (27, 31), (84, 29), (103, 35), (99, 45), (30, 48)],
                 "#c9f5e7" if cold else "#fbe6ad", "#42898e" if cold else "#986134", "#303c4b" if cold else "#45281a", "#302727", 5)
    ink.line([(35, 35), (83, 33), (95, 36)], "#b8f8fe" if cold else "#fbe6a5", 2.6)
    for i in range(3):
        x = 63 + i * 8
        ink.line([(x, 35 + i % 2 * 4), (x + 4, 38), (x + 1, 43)], "#27646c" if cold else "#a23821", 2)
    ink.polygon([(28, 32), (36, 32), (34, 47), (26, 48)], "#5cafdd" if cold else "#ac472d")
    if cold:
        ink.star((96, 35), 9, "#b9effa")
    elif downpour:
        ink.polygon([(13, 36), (41, 37), (51, 30), (28, 27)], "#85d2a3")
        ink.line([(29, 47), (33, 55), (15, 53), (7, 60)], "#bb6339", 3)


def millstone(ink):
    ink.glow((36, 45), (21, 7), "#d2b079", 68)
    ink.material([(19, 42), (37, 24), (61, 18), (79, 24), (95, 39), (85, 52), (58, 61), (35, 56)],
                 "#e8dcb8", "#8d8774", "#423f37", "#33342d", 13)
    ink.polygon([(21, 42), (39, 28), (64, 23), (82, 28), (67, 39), (46, 48)], "#aba58f")
    ink.polygon([(82, 28), (93, 39), (83, 52), (60, 57), (67, 39)], "#696151")
    ink.line([(49, 24), (42, 37), (51, 40), (45, 53)], "#474136", 2.1)
    ink.line([(65, 24), (69, 31), (65, 38)], "#ded2ac", 1.8)
    ink.line([(37, 30), (33, 37), (29, 40)], "#f2deb0", 2)
    for x, y, size in [(23, 52, 3), (15, 39, 4), (30, 21, 2), (13, 52, 2), (29, 62, 2)]:
        ink.polygon([(x - size, y), (x + 1, y - size), (x + size, y + 2), (x, y + size)], "#ad9878")


def lamp_cinder(ink):
    ink.glow((61, 41), (29, 14), "#f8792d", 148)
    ink.material([(11, 48), (35, 37), (47, 25), (69, 23), (89, 33), (98, 41), (86, 52), (68, 56), (51, 50)],
                 "#ffc274", "#d45221", "#7f2516", "#8a381c")
    ink.ellipse(49, 29, 84, 51, "#ffcf70")
    ink.ellipse(58, 32, 85, 48, "#fff5ac")
    for slope in [-1, 0, 1]:
        ink.line([(49, 40 + slope * 6), (65, 40 + slope * 11), (89, 41)], "#bb6524", 1.5)
    ink.star((88, 40), 8, "#fff5be")


def bone(ink):
    outline = [(23, 40), (18, 33), (25, 28), (33, 31), (37, 36), (77, 35), (82, 30),
               (92, 30), (99, 35), (94, 41), (98, 48), (91, 53), (83, 49), (77, 44),
               (41, 47), (34, 51), (25, 52), (21, 46)]
    ink.material(outline, "#fff0bf", "#b8ad8d", "#696453", "#635443", 4)
    ink.line([(36, 39), (56, 38), (79, 38), (86, 34)], "#fff5dc", 2.6)
    for x in [51, 54, 57]:
        ink.line([(x, 36), (x + 4, 46)], "#af5d46", 1.6)


def spirit_flame(ink):
    ink.glow((56, 43), (35, 15), "#df5892", 152)
    ink.material([(11, 41), (34, 43), (26, 32), (60, 34), (69, 24), (91, 34), (103, 43),
                  (89, 56), (75, 56), (81, 65), (63, 61), (49, 52), (33, 50)],
                 "#f5b9d5", "#ba4482", "#6a2866", "#9c3e69")
    ink.line([(42, 46), (62, 45), (74, 36), (92, 43)], "#ffe7df", 3.2)
    ink.star((80, 43), 8, "#fff0c1")


def dumpling(ink):
    ink.material([(24, 51), (32, 33), (44, 22), (62, 17), (76, 23), (88, 35), (94, 51),
                  (83, 62), (62, 66), (44, 64), (31, 60)], "#ffffe5", "#e6c99a", "#a57e52", "#736449", 3)
    for x, y in [(40, 33), (50, 28), (62, 25), (75, 28), (81, 34)]:
        ink.line([(x, y), (x - 6, y + 9), (x - 8, y + 19)], "#cbb286", 2)
        ink.line([(x + 2, y + 1), (x - 2, y + 7)], "#fff4d8", 2)
    ink.glow((56, 23), (23, 8), "#fff7d4", 88)


def star_seed(ink):
    at = (61, 40)
    ink.glow(at, (20, 20), "#ffc96d", 155)
    points = []
    for i in range(10):
        angle = i * math.pi / 5 - math.pi / 2
        radius = 28 if i % 2 == 0 else 12
        points.append((at[0] + radius * math.cos(angle), at[1] + radius * math.sin(angle)))
    ink.material(points, "#fff7bc", "#dba34b", "#81532c", "#925421", 3)
    for i in range(5):
        edge = points[i * 2]
        ink.polygon([at, edge, points[(i * 2 + 1) % 10]], "#ffe1a0")
    ink.ellipse(57, 36, 65, 44, "#fffbe1")


def needle(ink):
    ink.material([(12, 47), (26, 34), (84, 35), (107, 38), (88, 43), (31, 46)],
                 "#cdf3ae", "#4e9863", "#276a5b", "#254d43", 4)
    ink.line([(27, 41), (80, 38), (105, 38)], "#ebffce", 1.8)
    ink.polygon([(29, 39), (24, 21), (39, 32), (52, 37)], "#6aa978")
    ink.polygon([(31, 43), (20, 57), (42, 49), (53, 40)], "#408363")


def firework(ink):
    ink.glow((29, 42), (18, 11), "#e37329", 147)
    ink.material([(26, 40), (45, 30), (77, 31), (91, 37), (103, 38), (92, 46), (73, 49), (39, 48)],
                 "#f8a356", "#c93e2a", "#74221d", "#5b211c", 7)
    ink.line([(36, 39), (26, 46), (19, 41), (11, 43)], "#e9ba73", 3)
    ink.polygon([(76, 31), (87, 28), (103, 38), (90, 44), (79, 45)], "#d2a052")
    ink.line([(76, 33), (89, 33), (100, 37)], "#ffdc91", 2)
    for x in [43, 53, 63]:
        ink.line([(x, 32), (x - 3, 46)], "#f89450", 2)
    ink.star((16, 43), 9.0, "#ffd177")


def dragon_shot(ink, tier):
    ink.glow((58, 40), (33, 13), ["#d3843b", "#337f64", "#d62d29"][tier - 1], 127)
    ink.material([(10, 44), (37, 36), (51, 26), (68, 28), (75, 18), (82, 33), (96, 36),
                  (105, 44), (89, 50), (72, 48), (58, 60), (41, 53)],
                 ["#ffde8a", "#c4f58f", "#ffd1a0"][tier-1], ["#bb6227", "#478858", "#bd3b2d"][tier-1],
                 ["#552f21", "#174a47", "#652638"][tier-1], "#633d26", 5)
    for x in [44, 53, 62, 70]:
        ink.line([(x - 3, 49), (x + 4, 42), (x - 2, 34)], "#dfaa60", 1.6)
    ink.line([(77, 43), (90, 42), (100, 44)], "#ffcf8b", 2)
    ink.ellipse(80, 35, 86, 40, "#fff6cd")


def kite(ink):
    ink.material([(29, 40), (60, 14), (99, 35), (72, 64)], "#d9edaa", "#7c9b62", "#486743", "#385142", 4)
    ink.line([(60, 14), (70, 61)], "#d6b371", 2.2)
    ink.line([(32, 41), (68, 37), (98, 35)], "#fff0b1", 1.7)
    ink.line([(30, 42), (24, 53), (13, 55), (19, 61), (8, 68)], "#d38d64", 3.4)
    ink.line([(34, 44), (38, 50), (33, 55), (23, 56)], "#a24d35", 2.6)


def coin(ink, toad):
    center = (61, 40)
    ink.glow(center, (23, 17), "#d8af56" if not toad else "#83b9a0", 92)
    ink.ellipse(34, 18, 89, 64, "#614d37" if not toad else "#405b43")
    ink.ellipse(36, 19, 85, 60, "#ebbb62" if not toad else "#a8cc96")
    ink.ellipse(40, 22, 81, 58, "#a47d35" if not toad else "#638e69")
    ink.ellipse(43, 25, 79, 55, "#d8ad57" if not toad else "#87a577")
    hole = [(54, 34), (65, 33), (69, 44), (57, 48)]
    ink.polygon(hole, "#4d3825" if not toad else "#384841")
    ink.line([hole[3], hole[2], hole[1]], "#f6cf88", 1.8)
    ink.line([ (39, 46), (30, 50), (22, 43), (10, 46)], "#a77e39" if not toad else "#8b6da6", 3.2)
    ink.star((77, 26), 7, "#f8e5ab")


def clay_ember(ink):
    ink.glow((56, 40), (29, 17), "#ff5128", 177)
    ink.material([(25, 42), (42, 23), (67, 17), (86, 26), (94, 43), (84, 52), (62, 62), (41, 56)],
                 "#ffc36f", "#bc482d", "#642617", "#573028", 12)
    ink.line([(43, 27), (55, 35), (54, 55)], "#e8a66e", 3.3)
    ink.line([(68, 25), (69, 41), (81, 48)], "#f0ad6b", 2.8)
    ink.line([(74, 27), (77, 36), (84, 35)], "#fff5bf", 2)
    ink.star((85, 41), 6.5, "#ffd984")


def seed_pod(ink):
    ink.material([(28, 45), (33, 34), (53, 28), (80, 29), (96, 40), (84, 53), (68, 59), (45, 54)],
                 "#e3db94", "#9a9b58", "#485632", "#4a5030", 8)
    ink.line([(46, 43), (63, 39), (88, 40)], "#eedb91", 2)
    ink.line([(50, 37), (40, 28), (31, 25)], "#7ec19b", 2.9)
    ink.polygon([(38, 30), (23, 28), (16, 20), (34, 21)], "#769d5d")
    ink.polygon([(51, 35), (53, 18), (63, 11), (60, 28)], "#9dbb70")


def mortar(ink, heavy):
    ink.glow((45, 43), (26, 13), "#dc582f", 154 if heavy else 105)
    ink.material([(19, 42), (36, 29), (64, 25), (91, 31), (103, 40), (95, 50), (72, 56), (47, 54)],
                 "#f4b36c" if heavy else "#dbc294", "#8c5533", "#3f3637", "#372f31", 8)
    ink.line([(39, 30), (51, 36), (52, 48), (46, 54)], "#f5c289", 3.5)
    ink.line([(67, 27), (78, 34), (78, 46), (71, 54)], "#b18b61", 3.5)
    ink.line([(77, 32), (89, 34), (99, 40)], "#f5d19e", 2)
    ink.line([(30, 39), (22, 38), (17, 30), (8, 31)], "#d27e45", 2.8)
    ink.star((14, 33), 10 if heavy else 7, "#ffdf82")


def shard(ink):
    ink.material([(25, 48), (41, 30), (73, 23), (94, 35), (76, 55), (52, 58)],
                 "#efad73", "#a76646", "#5c3834", "#523533", 9)
    ink.line([(40, 47), (54, 34), (84, 31)], "#edbe88", 2.3)
    ink.polygon([(31, 48), (50, 42), (53, 56)], "#754a43")


def orchid(ink):
    ink.glow((59, 45), (23, 13), "#9bbcac", 63)
    ink.material([(15, 49), (39, 32), (65, 23), (84, 26), (102, 35), (81, 44),
                  (60, 51), (38, 54)], "#d5e9c6", "#6caa9b", "#315d58", "#315148", 5)
    ink.line([(24, 49), (54, 40), (87, 32), (99, 35)], "#e7ebca", 2.2)
    ink.line([(62, 27), (59, 38), (77, 43)], "#306f68", 2)
    ink.ellipse(77, 30, 86, 38, "#c9ced6")


def relay(ink):
    ink.glow((61, 41), (28, 16), "#7ac5b6", 116)
    ink.material([(14, 42), (45, 33), (49, 25), (75, 24), (98, 39), (80, 54), (48, 55), (40, 50)],
                 "#bcf3cb", "#49978c", "#20565b", "#254b40", 4)
    ink.polygon([(48, 39), (62, 30), (81, 39), (62, 48)], "#78ced1")
    ink.line([(48, 39), (62, 30), (81, 39)], "#daffec", 2.5)
    ink.star((62, 38), 7, "#c7fff0")


def tarot(ink, model):
    heavy = model == "siming-heavy"
    chasing = model == "siming-homing"
    red = "#9d3428" if not chasing else "#b65350"
    ink.glow((62, 40), (33, 11 if not heavy else 19), "#f38243", 169 if heavy else 132)
    ink.line([(7, 44), (25, 41), (46, 39), (62, 40)], (188, 53, 29, 126), 5.5)
    ink.line([(1, 42), (32, 39), (56, 39)], (255, 176, 89, 172), 2.8)
    ink.material([(27, 39), (46, 29), (74, 28), (88, 32), (107, 39), (97, 46),
                  (77, 50), (46, 49)], "#fff3be", "#c98c42", "#784528", "#62381f", 4)
    if chasing:
        ink.polygon([(40, 35), (31, 18), (56, 24), (69, 34)], red)
        ink.polygon([(44, 47), (28, 62), (52, 59), (68, 47)], red)
    elif heavy:
        ink.material([(48, 29), (62, 19), (83, 22), (99, 37), (82, 54), (59, 58), (46, 49)],
                     "#fff1b5", "#dca249", "#a34d2b", "#833731", 5)
        ink.polygon([(48, 29), (30, 25), (38, 38), (22, 45), (42, 52), (49, 48)], red)
    else:
        ink.polygon([(51, 35), (43, 27), (32, 28), (21, 20), (25, 34), (39, 41)], red)
        ink.line([(42, 46), (33, 50), (30, 54), (20, 53)], "#cf6435", 2)
    ink.polygon([(54, 33), (72, 31), (87, 37), (80, 44), (64, 46), (54, 43)], "#f6db91")
    ink.line([(59, 37), (68, 34), (73, 36), (69, 39), (77, 41), (66, 44)], "#ac5533", 1.9)
    ink.star((97, 38), 9 if heavy else 6.5, "#fff3b6")


def enemy_reed(ink):
    ink.material([(10, 47), (27, 34), (72, 39), (97, 36), (105, 42), (91, 48), (42, 45)],
                 "#dae0a0", "#899e5b", "#5d6542", "#535d37", 4)
    for x in [38, 60, 82]:
        ink.line([(x, 38), (x - 1, 45)], "#d7d5a2", 2.0)
    ink.polygon([(25, 39), (14, 27), (33, 34), (48, 41)], "#a7bd72")


def _ring(ink, center, rx, ry, color, width=1.6, segments=60):
    points = [(center[0] + math.cos(i * math.tau / segments) * rx,
               center[1] + math.sin(i * math.tau / segments) * ry) for i in range(segments + 1)]
    ink.line(points, color, width)


def mandala(ink):
    center = (56, 40)
    ink.glow(center, (40, 14), "#a32b23", 123)
    for radius, ratio, pigment in [(47, .29, (173, 50, 26, 193)), (43, .28, (255, 199, 99, 227)),
                                    (38, .27, (214, 112, 49, 191)), (29, .27, (238, 157, 76, 166))]:
        _ring(ink, center, radius, radius * ratio, pigment)
    for index in range(12):
        angle = math.tau * index / 12
        x, y = 56 + math.cos(angle) * 39, 40 + math.sin(angle) * 11
        ink.star((x, y), 2.1, "#ffe8aa")
        if index % 3 == 0:
            ink.line([(x - 3, y - 4), (x + 1, y - 2), (x - 2, y + 1), (x + 3, y + 4)], "#fff0b3", 1.2)


def muzzle(ink):
    center = (53, 40)
    ink.glow(center, (24, 17), "#ff7f35", 182)
    for angle in [-1.1, -.78, -.45, -.15, .19, .45, .80, 1.08]:
        end = (56 + 42 * math.cos(angle), 40 + 31 * math.sin(angle))
        ink.line([center, (end[0] - 8, end[1]), end], (220, 68, 37, 189), 2.1)
        ink.star(end, 2.6, "#ffbc68")
    for radius, color in [(21, (234, 98, 45, 196)), (17, (255, 205, 126, 223)), (8, "#fff4bf")]:
        _ring(ink, center, radius, radius * .94, color, 2)
    ink.star((55, 40), 11, "#fff1b7")


def ember_burst(ink):
    center = (56, 43)
    ink.glow(center, (25, 18), "#f76e37", 174)
    ink.glow(center, (10, 12), "#ffe27a", 154)
    for index in range(13):
        theta = index * math.tau / 13.0
        reach = 20 + 5 * (index % 4)
        x = 56 + math.cos(theta) * reach
        y = 43 + math.sin(theta) * reach * .76
        ink.line([(56 + math.cos(theta) * 11, 43 + math.sin(theta) * 8), (x, y)], "#b84825", 1.6)
        ink.star((x, y), 2.2 + .4 * (index % 3), "#ffb35a")
    ink.star(center, 12, "#ffe198")


def spirit_bead(ink):
    center = (56, 40)
    ink.glow(center, (24, 21), "#e8732b", 169)
    ink.ellipse(43, 26, 70, 54, "#9c4b2f")
    ink.ellipse(45, 27, 68, 52, "#efae4c")
    ink.ellipse(48, 28, 65, 50, "#fadb77")
    ink.ellipse(50, 30, 63, 46, "#fff2b3")
    ink.ellipse(51, 30, 57, 37, "#fff7e2")
    _ring(ink, center, 21, 8, (255, 227, 157, 181), 1.5)
    ink.star((63, 31), 7, "#fff5c2")


def ember_ult(ink):
    ink.glow((56, 40), (34, 17), "#ff7e2e", 184)
    ink.line([(8, 41), (32, 39), (52, 40)], (255, 168, 72, 175), 3.6)
    ink.polygon([(26, 36), (11, 20), (38, 28), (58, 36)], "#ef8c3b")
    ink.polygon([(26, 44), (11, 60), (38, 52), (58, 44)], "#ef8c3b")
    ink.material([(28, 40), (45, 24), (72, 20), (96, 33), (105, 40), (94, 49), (70, 58), (44, 54)],
                 "#fff4b8", "#e8702e", "#742616", "#58281c", 7)
    ink.ellipse(54, 28, 86, 51, "#ffc865")
    ink.ellipse(63, 32, 87, 47, "#fff4ba")
    ink.star((92, 40), 9.5, "#fff7cf")


def mortar_ult(ink, tier):
    heavy = tier >= 1
    mega = tier >= 2
    ink.glow((50, 41), (34 if mega else 28, 22 if mega else 16), "#e85428" if heavy else "#eb8c3a", 190 if mega else 156)
    if mega:
        _ring(ink, (58, 40), 40, 26, (255, 214, 114, 220), 2.2)
    outline = [(14, 41), (32, 24), (62, 18), (93, 27), (106, 40), (93, 53), (62, 62), (32, 56)]
    ink.material(outline, "#ffefb3" if mega else "#f7c275", "#b84a27" if heavy else "#9b5e36", "#3d2224", "#36201f", 6)
    ink.line([(40, 24), (53, 35), (53, 47), (41, 56)], "#ffd68b", 3.4)
    ink.line([(68, 21), (80, 34), (80, 46), (68, 59)], "#eb9a52", 3.2)
    ink.line([(83, 31), (96, 36), (103, 40), (96, 44), (83, 49)], "#fff0ad", 2.2)
    ink.line([(26, 39), (14, 34), (7, 40), (14, 46)], "#f0a452", 3.0)
    ink.star((12, 40), 12 if mega else 9, "#ffe99a")


def mortar_ult_frag(ink):
    ink.glow((58, 40), (27, 15), "#f26b30", 160)
    ink.material([(18, 44), (36, 28), (74, 24), (100, 39), (76, 56), (38, 52)],
                 "#ffebaa", "#cb6233", "#642b23", "#4c2721", 6)
    ink.line([(29, 43), (58, 36), (92, 39)], "#fff2be", 2.4)
    ink.star((91, 39), 7.5, "#ffe49a")


MODELS = [
    ("shooter", lambda tile: wooden_sign(tile, "shooter")), ("wall", millstone),
    ("lantern", lamp_cinder), ("umbrella", bone), ("cat", spirit_flame), ("lobber", dumpling),
    ("star", star_seed), ("needle", needle), ("firework", firework),
    ("dragon_1", lambda tile: dragon_shot(tile, 1)), ("dragon_2", lambda tile: dragon_shot(tile, 2)),
    ("dragon_3", lambda tile: dragon_shot(tile, 3)), ("sky-kite", kite), ("wish-till", lambda tile: coin(tile, False)),
    ("vow-toad", lambda tile: coin(tile, True)), ("ember-cicada", clay_ember), ("year-banyan", seed_pod),
    ("sky-mortar", lambda tile: mortar(tile, False)), ("mortar-heavy", lambda tile: mortar(tile, True)),
    ("mortar-fragment", shard), ("blank-orchid", orchid), ("range-echo", relay),
    ("ultimate-shooter", lambda tile: tarot(tile, "ultimate-shooter")),
    ("siming-homing", lambda tile: tarot(tile, "siming-homing")),
    ("siming-heavy", lambda tile: tarot(tile, "siming-heavy")), ("reed", enemy_reed),
    ("frost-sign", lambda tile: wooden_sign(tile, "frost-sign")),
    ("sign-rain", lambda tile: wooden_sign(tile, "sign-rain")),
    ("seal", mandala), ("muzzle", muzzle), ("burst", ember_burst), ("incense", spirit_bead),
    ("ember-ult", ember_ult),
    ("mortar-ult", lambda tile: mortar_ult(tile, 0)),
    ("mortar-ult-heavy", lambda tile: mortar_ult(tile, 1)),
    ("mortar-ult-mega", lambda tile: mortar_ult(tile, 2)),
    ("mortar-ult-frag", mortar_ult_frag),
]


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1] / "assets/sprites/animation/battle-projectiles.webp")
    out = args.parse_args().out
    atlas = Image.new("RGBA", (CELL[0] * COLUMNS, CELL[1] * ((len(MODELS) + COLUMNS - 1) // COLUMNS)))
    for i, (key, prepare) in enumerate(MODELS):
        cell = Tile()
        prepare(cell)
        sprite = cell.draw()
        if sprite.getbbox() is None:
            raise ValueError(key)
        atlas.paste(sprite, (i % COLUMNS * CELL[0], i // COLUMNS * CELL[1]))
    atlas.save(out, format="WEBP", lossless=True, method=6)
    print(f"{len(MODELS)} battle sprites, {out.stat().st_size:,} bytes: {out}")


if __name__ == "__main__":
    main()
