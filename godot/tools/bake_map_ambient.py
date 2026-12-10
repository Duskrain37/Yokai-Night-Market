"""Bake aligned, looping 32-frame environment layers from the eight painted maps."""

import argparse
import hashlib
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "assets/scenery/ambient"
MANIFEST = ROOT / "data/map_ambient.json"
WIDTH, HEIGHT = 640, 360
TAU = np.pi * 2.0
SAMPLES = 32
COLUMNS = 4
PALE_WATER = (104, 155, 164)
MIST = (108, 132, 148)


def gaussian(x):
    return np.exp(-x * x)


class Layer:
    def __init__(self, source, rect, phase):
        x, y, w, h = rect
        self.source = source
        self.base = source[y:y + h, x:x + w].astype(np.float32)
        self.x, self.y = np.meshgrid(np.arange(x, x + w, dtype=np.float32),
                                     np.arange(y, y + h, dtype=np.float32))
        self.rgb = np.zeros_like(self.base)
        self.alpha = np.zeros((h, w), dtype=np.float32)
        self.phase = phase

    def paint(self, color, opacity):
        alpha = np.clip(opacity, 0, 1).astype(np.float32)
        self.rgb = np.asarray(color, dtype=np.float32) * alpha[:, :, None] + self.rgb * (1 - alpha[:, :, None])
        self.alpha = alpha + self.alpha * (1 - alpha)

    def sample(self, dx, dy):
        return cv2.remap(self.source, (self.x + dx).astype(np.float32), (self.y + dy).astype(np.float32),
                         cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT_101).astype(np.float32)

    def area(self, coordinates, soft=3.0):
        left, top = int(self.x[0, 0]), int(self.y[0, 0])
        silhouette = np.zeros_like(self.alpha)
        polygon = np.array([(x - left, y - top) for x, y in coordinates], dtype=np.int32)
        cv2.fillPoly(silhouette, [polygon], 1.0)
        if soft:
            silhouette = cv2.GaussianBlur(silhouette, (0, 0), soft)
        return silhouette

    def lamps(self, bulbs):
        for x, y, width, height, seed in bulbs:
            beat = self.phase + seed
            flicker = .54 + .29 * np.sin(beat * 3 + seed) + .17 * np.sin(beat * 7 - seed)
            ellipse = gaussian((self.x - x) / width) * gaussian((self.y - y) / height)
            orange = np.clip((self.base[:, :, 0] - self.base[:, :, 2]) / 57, 0, 1)
            light = ellipse * (.5 + .5 * orange)
            warm = np.clip(self.base + light[:, :, None] * np.array([31, 19, 6]) * (flicker - .38), 0, 255)
            self.paint(warm, ellipse * .90)
            self.paint((232, 137, 58), ellipse * (.032 + .066 * flicker))

    def floor_light(self, pools):
        # A lamp moves only its reflection and the soft edge of its shadow.
        # Pixels from the painted stone and joints never move.
        luma = self.base.mean(axis=2)
        glints = np.clip((luma - 24) / 104, .08, .88)
        for x, y, width, height, seed in pools:
            beat = self.phase + seed
            swing = np.sin(beat)
            across = (self.x - x - 2.1 * swing) / width
            along = (self.y - y) / height
            halo = gaussian(across) * gaussian(along)
            rays = .74 + .26 * np.cos(across * 11 + along * 3 + swing * .42)
            self.paint((201, 130, 66), halo * rays * glints * (.09 + .065 * swing + .019 * np.sin(beat * 3)))
            shadow = gaussian((across - .42 + .15 * swing + .28 * along) / .34) * gaussian((along - .13) / .86)
            self.paint((34, 34, 38), shadow * (.03 + .031 * np.cos(beat + .2)))

    def steam(self, origins, color=MIST):
        for x, y, height, width, seed, strength in origins:
            for i in range(4):
                age = (self.phase / TAU + i / 4 + seed) % 1
                lift = height * age ** .86
                drift = width * age * (1.25 + .8 * np.sin(age * 8 + seed * 4))
                spread = .42 + age * 1.9
                fade = np.sin(np.pi * age) ** 1.7
                gy = self.y - (y - lift)
                gx = self.x - (x + drift) + gy * (.30 * np.sin(age * 8 + seed))
                scroll = np.sin(gx * .29 + gy * .19 - age * 6 + i) * np.sin(gy * .12 - gx * .19 + age * 4)
                fog = gaussian(gx / (width * spread)) * gaussian(gy / (width * spread * .62))
                self.paint(color, fog * fade * strength * (.74 + .26 * scroll))

    def water(self, polygon, direction, weight, shade, strength, surf=False, occlusion=()):
        mask = self.area(polygon, 2.0)
        for foreground in occlusion:
            mask *= 1 - self.area(foreground, .95)
        u, v, t = self.x, self.y, self.phase
        flow = float(direction)
        skew = .017 if surf else .008
        first = u * (skew + .018) + v * .42 - t * flow
        second = u * .043 - v * .27 - t * 2 * flow
        drift = np.sin(first) + .42 * np.sin(second)
        offset_x = weight * (1.7 * drift + .35 * np.sin(v * .69 + t * 3.0))
        offset_y = weight * (.85 * np.cos(first - 1.2) + .45 * np.cos(second + 2.1))
        bent = self.sample(offset_x, offset_y)
        # A narrow crest rides the distorted reflection while the trough keeps the river dark.
        ridge = np.maximum(0, np.sin(first + np.cos(second) * 1.6)) ** 7
        breakup = .35 + .65 * np.maximum(0, np.sin(u * .09 - v * .02 - t * flow))
        deep = np.clip(bent * .91 + np.array(shade, dtype=np.float32) * .09, 0, 255)
        self.paint(deep, mask * strength)
        self.paint(shade, mask * ridge * breakup * (.22 if surf else .14) * weight)

    def drift_foam(self, span, band, sign, count, color, intensity=.38):
        x0, x1 = span
        y0, y1 = band
        progress = self.phase / TAU
        for i in range(count):
            bias = (i * .618034) % 1
            age = (bias + progress * sign) % 1
            center = x0 + (x1 - x0) * age
            across = y0 + (y1 - y0) * ((i * .381966 + .12) % 1)
            rise = np.sin(progress * TAU + i * 1.8) * 2
            extent = 4.1 + (i % 5) * 2.15
            along = (self.x - center) / extent
            across_profile = (self.y - across - rise + gauss_swell(along) * 1.2) / (1 + i % 3 * .39)
            streak = gaussian(along) * gaussian(across_profile)
            self.paint(color, streak * np.sin(np.pi * age) ** .7 * intensity)

    def drips(self, points, color):
        for x, y, height, seed in points:
            age = (self.phase / TAU + seed) % 1
            if age < .46:
                drop_y = y - height * (1 - (age / .46) ** 2)
                self.paint(color, gaussian((self.x - x) / 1.03) * gaussian((self.y - drop_y) / 2.2) * .53)
            else:
                impact = (age - .46) / .54
                radius = np.sqrt(((self.x - x) / (3 + 13 * impact)) ** 2 + ((self.y - y) / (1.8 + 4 * impact)) ** 2)
                self.paint(color, gaussian((radius - 1.0) / .17) * (1 - impact) * .30)

    def clouds(self, polygon, scale, rate, opacity):
        mask = self.area(polygon, 7)
        u, v, t = self.x, self.y, self.phase
        billow = np.sin(t * rate + u * .018 + v * .047)
        swell = np.sin(t * (rate + 1) + u * .051 - v * .093)
        image = self.sample(scale * (billow + swell * .31), .31 * billow + .20 * swell)
        mist = (image * .97 + np.array([77, 105, 126]) * .03) * (1 + swell[:, :, None] * .021)
        self.paint(mist, mask * opacity)

    def curtains(self):
        mask = self.area([(255, 14), (430, 13), (424, 57), (413, 72), (274, 72)], 3.6)
        swing = np.sin(self.phase + self.x * .071 + self.y * .063)
        slack = np.clip((self.y - 16) / 59, 0, 1)
        cloth = self.sample(slack * (swing * 2.7 + np.sin(self.phase * 2 - self.x * .034)),
                            swing * slack * 1.5)
        cloth *= 1.0 + slack[:, :, None] * swing[:, :, None] * .073
        self.paint(cloth, mask * .88)

    def frame(self):
        denominator = np.maximum(self.alpha[:, :, None], 1 / 255)
        rgb = np.clip(self.rgb / denominator, 0, 255)
        return Image.fromarray(np.dstack((rgb, self.alpha * 255)).astype(np.uint8), "RGBA")


def gauss_swell(along):
    return gaussian(along) * np.sin(along * 2.2)


def street_top(layer):
    layer.lamps([(149, 54, 24, 23, .1), (216, 54, 27, 29, 1.6), (282, 59, 27, 22, 5),
                 (398, 51, 17, 26, .8), (457, 65, 24, 20, 3.2), (542, 76, 22, 29, 5.4)])
    layer.steam([(177, 75, 57, 11, .19, .19), (274, 69, 43, 9, .46, .16),
                 (438, 75, 39, 7, .83, .14)], (136, 133, 123))


def street_near(layer):
    layer.lamps([(37, 143, 16, 32, .5), (51, 109, 19, 25, 2.8), (38, 178, 13, 28, 4.7),
                 (79, 237, 15, 22, 2.1), (125, 291, 11, 16, .3), (255, 318, 12, 23, 5.1),
                 (330, 337, 14, 19, 2.0), (450, 346, 14, 22, 4.2), (557, 317, 17, 25, 3.0)])
    layer.steam([(41, 277, 58, 13, .21, .19), (171, 358, 52, 8.2, .59, .14)], (133, 128, 121))
    layer.floor_light([(61, 160, 23, 66, .2), (111, 107, 15, 37, 3.0),
                       (483, 138, 11, 32, .8), (446, 286, 23, 43, 4.1),
                       (101, 217, 29, 57, 5.4), (275, 324, 35, 37, 2.3)])


def harbor_water(layer):
    mask = [(421, 54), (466, 51), (528, 51), (577, 54), (640, 66), (640, 314),
            (632, 271), (626, 238), (618, 203), (610, 170), (601, 137), (575, 115),
            (566, 93), (554, 81), (526, 78), (478, 74), (421, 76)]
    bollards_and_rope = [
        [(431, 67), (443, 60), (450, 61), (455, 78), (436, 78)],
        [(459, 75), (464, 47), (479, 46), (481, 77)],
        [(496, 77), (524, 59), (529, 49), (544, 49), (546, 92), (525, 94),
         (525, 71), (501, 78)],
        [(549, 84), (565, 84), (575, 122), (554, 132)],
        [(581, 133), (601, 134), (609, 173), (584, 172)],
    ]
    layer.water(mask, -1, .63, (101, 155, 182), .76, occlusion=bollards_and_rope)
    layer.drift_foam((613, 639), (96, 186), -1, 6, (167, 182, 187), .12)


def harbor_lamps(layer):
    layer.lamps([(78, 90, 19, 29, 1.3), (91, 51, 17, 22, 2.1), (192, 49, 33, 26, .1),
                 (332, 51, 24, 25, 3.3), (476, 64, 18, 24, 4.8), (576, 75, 15, 22, 3.1)])
    layer.steam([(131, 68, 53, 11, .34, .14), (262, 71, 42, 9, .60, .17)], (126, 135, 142))


def dark_channels(layer, flow):
    upper = [(83, 122), (578, 122), (591, 159), (77, 159)]
    lower = [(71, 209), (608, 209), (624, 256), (57, 256)]
    layer.water(upper, flow or 1, .84 if flow else .34, PALE_WATER, .84)
    layer.water(lower, -flow or -1, .62 if flow else .28, (94, 134, 110), .82)
    if flow:
        layer.drift_foam((83, 586), (127, 153), flow, 13, (178, 199, 196), .24)
        layer.drift_foam((68, 611), (218, 249), -flow, 15, (131, 167, 121), .20)
    else:
        layer.drips([(455, 143, 9, .42), (302, 243, 8, .64)], (130, 174, 163))


def dark_reflections(layer):
    layer.water([(109, 53), (260, 40), (369, 39), (501, 55), (499, 74), (117, 74)],
                -1, .86, (100, 157, 181), .62)
    layer.steam([(368, 68, 49, 19, .41, .20), (391, 69, 46, 12, .68, .13)])
    layer.drips([(293, 68, 22, .22), (454, 71, 24, .48)], (148, 180, 194))


def island_breakers(layer):
    surf = [(127, 314), (168, 330), (244, 341), (308, 340), (365, 345),
            (438, 337), (470, 322), (528, 309), (551, 319), (522, 346),
            (477, 359), (385, 359), (306, 359), (241, 352), (154, 345)]
    mask = layer.area(surf, 3.5)
    # The foreground surf belongs to its painted rock shelf. Let its short
    # white ridges catch the moon, with no movement of the rocks or foam banks.
    blue = np.maximum(0, layer.base[:, :, 2] - layer.base[:, :, 0])
    pale = np.clip((layer.base[:, :, 2] - 53) / 148, 0, .67)
    phase = layer.x * .060 + layer.y * .37 - layer.phase
    pulse = (.5 + .5 * np.sin(phase)) ** 4
    layer.paint((147, 182, 188), mask * pale * pulse * np.clip(blue / 25, 0, 1) * .28)
    layer.paint((42, 87, 101), mask * pale * (1 - pulse) * .057)


def island_headland(layer):
    layer.lamps([(118, 33, 18, 22, 3.3), (213, 12, 20, 18, .3), (274, 22, 26, 17, 2.1),
                 (462, 30, 15, 17, 5.2), (555, 47, 15, 18, 1.4)])
    layer.steam([(475, 46, 26, 13, .31, .070), (583, 53, 23, 18, .62, .056)], (120, 143, 156))


def cavern_water(layer):
    lower = [(84, 301), (116, 294), (170, 300), (194, 234), (306, 201), (323, 224), (411, 231),
             (493, 228), (579, 225), (590, 256), (580, 294), (483, 316), (459, 358), (114, 360)]
    upper = [(137, 79), (164, 88), (176, 108), (196, 112), (224, 125), (248, 142), (245, 155),
             (302, 156), (309, 181), (285, 196), (204, 199), (195, 186), (134, 184)]
    layer.water(lower, -1, .62, (94, 142, 130), .80)
    layer.water(upper, 1, .46, (94, 139, 123), .75)
    layer.drips([(162, 142, 21, .34), (238, 190, 19, .70), (399, 266, 22, .51),
                 (551, 249, 26, .09), (268, 319, 23, .91)], (153, 185, 164))
    layer.drift_foam((201, 565), (250, 281), -1, 9, (92, 151, 126), .15)


def cavern_candles(layer):
    layer.lamps([(31, 174, 22, 17, .3), (49, 324, 21, 21, 1.7), (72, 53, 25, 20, 2.2),
                 (336, 47, 20, 23, 2.9), (432, 48, 18, 21, 4.2), (601, 130, 26, 19, 5.1)])
    layer.steam([(21, 180, 58, 9, .34, .22), (585, 164, 54, 9, .79, .15),
                 (377, 72, 40, 9, .59, .22)], (146, 134, 112))


def cloud_deck(layer, near, raised):
    # The right-hand terrace is projected separately. Keep sampled cloud paint on the unchanged left of its mesh.
    if near:
        silhouette = [(46, 172), (146, 161), (282, 166), (331, 184), (330, 267),
                      (321, 329), (306, 358), (116, 358), (52, 316), (58, 260)]
        if raised:
            layer.clouds(silhouette, 1.75, 1, .79)
            layer.steam([(151, 310, 24, 23, .38, .052), (289, 338, 22, 20, .65, .065)])
        else:
            layer.clouds(silhouette, 2.45, 1, .86)
            layer.steam([(118, 305, 41, 20, .20, .093), (208, 328, 38, 27, .41, .112),
                         (284, 300, 40, 18, .72, .088)], (128, 157, 176))
    else:
        silhouette = [(51, 83), (117, 70), (224, 61), (325, 71), (329, 102),
                      (333, 156), (319, 198), (70, 198), (52, 172), (59, 135)]
        if raised:
            layer.clouds(silhouette, 1.23, 1, .76)
            layer.steam([(180, 183, 21, 15, .13, .060), (281, 162, 18, 16, .67, .050)])
        else:
            layer.clouds(silhouette, 1.85, 1, .83)
            layer.steam([(126, 182, 29, 16, .33, .084), (199, 197, 36, 20, .54, .097),
                         (280, 179, 31, 19, .69, .075)], (123, 151, 175))


def cloud_lanterns(layer):
    layer.lamps([(29, 55, 19, 28, .4), (105, 52, 17, 25, 1.1), (361, 54, 20, 28, 2.1),
                 (425, 54, 15, 21, 3.0), (511, 67, 19, 23, 4.8), (591, 55, 22, 27, 5.8)])


def echo_stage(layer):
    layer.curtains()
    layer.lamps([(39, 33, 18, 16, .9), (247, 72, 18, 14, 1.0), (448, 74, 14, 14, 3.5),
                 (519, 45, 20, 19, 4.7), (626, 54, 18, 27, 5.1)])
    layer.steam([(137, 71, 42, 9, .55, .17), (530, 65, 38, 10, .17, .14)], (134, 119, 101))


def echo_footlights(layer):
    layer.lamps([(46, 315, 23, 31, 3.4), (492, 305, 20, 28, .8), (622, 266, 16, 24, 4.4)])
    layer.steam([(50, 334, 46, 11, .20, .17), (575, 350, 42, 15, .47, .20)], (140, 125, 101))
    layer.floor_light([(123, 319, 32, 34, .2), (377, 280, 37, 35, 1.9), (552, 308, 31, 41, 4.5)])


def lantern_district(layer):
    layer.lamps([(69, 57, 18, 24, .7), (112, 52, 19, 24, 3.9), (194, 50, 25, 22, 4.4),
                 (293, 47, 18, 26, 1.5), (332, 56, 21, 24, 5.1), (380, 49, 21, 28, 3.5),
                 (503, 48, 23, 25, 2.7), (575, 42, 24, 28, .8)])
    layer.steam([(57, 108, 74, 10, .56, .28), (168, 91, 57, 13, .27, .18),
                 (252, 77, 55, 11, .64, .14), (410, 69, 52, 8, .18, .15),
                 (533, 70, 46, 10, .76, .15)], (124, 134, 128))


def lantern_candles(layer):
    layer.lamps([(557, 327, 26, 19, 3.3), (602, 289, 20, 17, 4.1), (29, 295, 20, 23, 5.6),
                 (66, 345, 22, 24, 2.4)])
    layer.steam([(78, 350, 63, 13, .25, .17), (559, 348, 40, 16, .63, .19)], (152, 122, 93))


# Rectangles are in the same 640×360 coordinates as the authoring contact sheet.
# Water masks and edge light sit on the original terrain, including each state's static tile boundary.
MAPS = {
    "day1": [("stall-firelight", (115, 0, 470, 123), 6.7, street_top),
             ("foreground-firelight", (5, 69, 598, 291), 8.6, street_near)],
    "day2": [("harbor-currents", (393, 23, 247, 302), 6.6, harbor_water),
             ("dock-firelight", (56, 10, 550, 126), 6.2, harbor_lamps)],
    "day3": [("canals-calm", (49, 115, 586, 150), 5.8, lambda layer: dark_channels(layer, 0)),
             ("canals-forward", (49, 115, 586, 150), 6.4, lambda layer: dark_channels(layer, 1)),
             ("canals-reverse", (49, 115, 586, 150), 6.4, lambda layer: dark_channels(layer, -1)),
             ("cave-waterfall", (97, 0, 424, 87), 5.4, dark_reflections)],
    "day4": [("headland-lamps", (89, 0, 551, 95), 6.9, island_headland),
             ("seaward-breakers", (111, 298, 464, 62), 8.8, island_breakers)],
    "day5": [("cavern-canals", (76, 69, 521, 291), 6.8, cavern_water),
             ("cavern-candles", (4, 17, 632, 343), 6.1, cavern_candles)],
    "day6": [("cloud-far-raised", (24, 44, 332, 180), 14.2, lambda layer: cloud_deck(layer, False, True)),
             ("cloud-far-low", (24, 44, 332, 180), 13.5, lambda layer: cloud_deck(layer, False, False)),
             ("cloud-near-raised", (22, 147, 334, 213), 14.9, lambda layer: cloud_deck(layer, True, True)),
             ("cloud-near-low", (22, 147, 334, 213), 14.0, lambda layer: cloud_deck(layer, True, False)),
             ("cliff-lanterns", (0, 15, 630, 97), 7.6, cloud_lanterns)],
    "day7": [("stage-curtains", (4, 0, 636, 104), 5.9, echo_stage),
             ("footlights", (13, 233, 627, 127), 7.4, echo_footlights)],
    "day8": [("night-market-lamps", (22, 0, 596, 122), 6.6, lantern_district),
             ("market-foreground-fire", (6, 260, 618, 100), 7.9, lantern_candles)],
}


def bake(key, source, layer_def):
    name, rect, seconds, paint = layer_def
    _, _, w, h = rect
    atlas = Image.new("RGBA", (w * COLUMNS, h * SAMPLES // COLUMNS))
    seen = set()
    for i in range(SAMPLES):
        layer = Layer(source, rect, TAU * i / SAMPLES)
        paint(layer)
        frame = layer.frame()
        if not frame.getbbox():
            raise ValueError(f"Empty frame {key} {name} {i}")
        seen.add(hashlib.sha256(frame.tobytes()).digest())
        atlas.paste(frame, (i % COLUMNS * w, i // COLUMNS * h))
    if max(atlas.size) > 4096 or len(seen) != SAMPLES:
        raise ValueError(f"Invalid layer {key} {name}: {atlas.size}, {len(seen)} unique frames")
    path = TARGET / f"{key}-{name}.webp"
    atlas.save(path, "WEBP", quality=84, alpha_quality=100, method=4)
    return {"name": name, "file": path.relative_to(ROOT).as_posix(), "rect": rect,
            "frames": SAMPLES, "columns": COLUMNS, "seconds": seconds}


def bake_dock_wake():
    """Spray stretches from the bow, then divides into ripples before dissolving."""
    width, height = 190, 76
    x, y = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    atlas = Image.new("RGBA", (width * 8, height * 4))
    for index in range(SAMPLES):
        phase = index / SAMPLES
        mass = np.zeros((height, width), dtype=np.float32)
        for crest in range(5):
            age = (phase + crest * .203) % 1.0
            radius = 7.0 + 64.0 * age
            center_x = 49 + age * 45
            center_y = 27 + crest * 3.0
            arc = np.sqrt(((x - center_x) / radius) ** 2 + ((y - center_y) / (4.0 + radius * .25)) ** 2)
            fade = np.sin(np.pi * age) ** 2
            gap = .44 + .56 * np.maximum(0, np.sin(x * .086 + y * .145 + age * 9.0))
            mass += gaussian((arc - 1.0) * (8 + age * 11)) * fade * gap * .37
        spray = gaussian((x - 47 - phase * 28) / 26) * gaussian((y - 34 + np.sin(phase * TAU) * 4) / 12)
        mass += spray * (.20 + .14 * np.sin(phase * TAU * 3 + y * .2))
        ink = np.zeros((height, width, 4), dtype=np.uint8)
        ink[:, :, :3] = [144, 184, 190]
        ink[:, :, 3] = np.uint8(np.clip(mass, 0, .72) * 255)
        atlas.paste(Image.fromarray(ink, "RGBA"), (index % 8 * width, index // 8 * height))
    atlas.save(ROOT / "assets/scenery/shore/dock-wake.webp", "WEBP", quality=84, alpha_quality=100)


def bake_harbor_actor(name, width, height):
    shore = ROOT / "assets/scenery/shore"
    source = Image.open(shore / f"{name}.webp").convert("RGBA").resize((width, height), Image.Resampling.LANCZOS)
    pixels = np.asarray(source, dtype=np.float32) / 255
    pixels[:, :, :3] *= pixels[:, :, 3:]
    x, y = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    u, v = x / width, y / height
    atlas = Image.new("RGBA", (width * 8, height * 4))
    for index in range(SAMPLES):
        t = TAU * index / SAMPLES
        dx = np.sin(t + v * 6 + u * 4)
        dy = np.cos(t * 2 - u * 8)
        if name == "incense-boat":
            sail = gaussian((u - .67) / .23) * gaussian((v - .39) / .27) * (1 - v)
            lantern = gaussian((u - .26) / .105) * gaussian((v - .62) / .115)
            dx = dx * sail * 5.9 + np.sin(t + 1.7) * lantern * 2.8
            dy = dy * sail * 2.6 + np.cos(t + .7) * lantern * .9
        elif name == "freight-boat":
            awning = gaussian((u - .71) / .28) * gaussian((v - .25) / .24)
            rope = gaussian((u - .20) / .12) * gaussian((v - .67) / .24)
            dx *= awning * 2.3 + rope * 1.4
            dy *= awning * 2.0 + rope * 1.9
        else:
            flex = np.sin(np.pi * u)
            dx *= .65
            dy += np.sin(t + u * 7.2)
            dy *= flex * (2.8 + v)
        image = cv2.remap(pixels, (x - dx).astype(np.float32), (y - dy).astype(np.float32),
                          cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)
        alpha = image[:, :, 3:]
        image[:, :, :3] = np.divide(image[:, :, :3], np.maximum(alpha, 1 / 255))
        pose = Image.fromarray(np.uint8(np.clip(image, 0, 1) * 255 + .5), "RGBA")
        atlas.paste(pose, (index % 8 * width, index // 8 * height))
    atlas.save(shore / f"{name}-motion.webp", "WEBP", quality=84, alpha_quality=100)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("maps", metavar="MAP", nargs="*")
    args = parser.parse_args()
    if set(args.maps) - MAPS.keys():
        parser.error(f"Expected a map from {', '.join(MAPS)}")
    TARGET.mkdir(parents=True, exist_ok=True)
    data = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    for key in args.maps or MAPS:
        path = ROOT / f"assets/bg/map-{key}.png"
        source = np.array(Image.open(path).convert("RGB").resize((WIDTH, HEIGHT), Image.Resampling.LANCZOS))
        data[key] = [bake(key, source, spec) for spec in MAPS[key]]
        print(key, len(data[key]), "layers of 32", flush=True)
        if key == "day2":
            bake_dock_wake()
            bake_harbor_actor("incense-boat", 180, 158)
            bake_harbor_actor("freight-boat", 180, 104)
        elif key == "day3":
            bake_harbor_actor("mat", 158, 62)
    MANIFEST.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    cv2.setNumThreads(1)
    main()
