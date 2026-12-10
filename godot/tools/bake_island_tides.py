"""Author the two complete island plates and bake their four water sequences."""

import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PROJECT = Path(__file__).resolve().parents[2]
SHORE = PROJECT / "godot/assets/scenery/shore"
ISLAND = PROJECT / "godot/assets/bg/map-day4.png"
WATER_PAINT = PROJECT / "tmp/v074/water-paint.png"
VIEW = (1600, 900)
SIZE = (400, 508)
CROP = (1025, 70, 1600, 839)
COUNT = 32
# Geo.STAGES.day4, at its 1600×900 authoring scale.
FAR_Y, NEAR_Y, RIGHT_X, COLUMN_W = 134.0, 746.0, 1410.0, 136.0
EBB = np.array([7, 8, 9, 9, 8, 7], dtype=np.float32)


def smooth(lo, hi, value):
    t = np.clip((value - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def pack(path, size, frames, alpha=False):
    w, h = size
    sheet = Image.new("RGBA" if alpha else "RGB", (8 * w, math.ceil(COUNT / 8) * h))
    for i, image in enumerate(frames):
        sheet.paste(image, (w * (i % 8), h * (i // 8)))
    sheet.save(path, quality=90, method=5, exact=alpha)


def bake_tides():
    x0, y0, x1, y1 = CROP
    base = Image.open(ISLAND).convert("RGB").resize(VIEW, Image.Resampling.LANCZOS)
    source = np.asarray(base, dtype=np.float32)
    stone = source[y0:y1, x0:x1]
    broad = cv2.GaussianBlur(stone, (0, 0), 9)
    y, x = np.mgrid[y0:y1, x0:x1].astype(np.float32)

    # The stone shelf is real geometry. Trace where it joins the sea and mask
    # the lower-right roof and upper moorings so fixed scenery stays in front.
    foreground = np.zeros(stone.shape[:2], dtype=np.float32)
    rock_and_roof = [
        [(1319, 839), (1390, 819), (1429, 792), (1469, 757), (1505, 733),
         (1541, 711), (1571, 673), (1599, 648), (1599, 839)],
        [(1360, 70), (1415, 74), (1446, 86), (1505, 75), (1599, 92),
         (1599, 70)],
    ]
    for silhouette in rock_and_roof:
        cv2.fillPoly(foreground, [np.int32(silhouette) - (x0, y0)], 1)
    foreground = cv2.GaussianBlur(foreground, (0, 0), 2.6)
    offshore = np.asarray(Image.open(WATER_PAINT).convert("RGB").resize((1152, 864)), dtype=np.float32)
    # Low-pass the painted open sea: its breaking whitecaps are much larger
    # than the ripples that can fit between slabs on a shallow, sheltered shelf.
    offshore = cv2.GaussianBlur(offshore, (0, 0), 11)

    depth = np.clip((y - FAR_Y) * 6 / (NEAR_Y - FAR_Y), 0, 5.9999)
    row = np.floor(depth).astype(int)
    part = depth - row
    # Smooth bends where the rows meet, while preserving the six exact edges
    # where plants and guests touch the board.
    cols = EBB[row] + .5 * (EBB[np.maximum(row - 1, 0)] - EBB[row]) * (1 - smooth(0, .32, part))
    cols += .5 * (EBB[np.minimum(row + 1, 5)] - EBB[row]) * smooth(.68, 1, part)
    low_edge = RIGHT_X - (9.0 - cols) * COLUMN_W
    bank_relief = (7.5 * np.sin(y * .031 + 1.4) + 5.4 * np.sin(y * .077 + .4))
    between_feet = (1 - np.exp(-((part - .5) / .144) ** 2))
    high_edge = RIGHT_X - 2 * COLUMN_W + bank_relief * between_feet
    top_cove = 31 * smooth(136, 73, y)
    bottom_cove = 21 * smooth(737, 820, y)
    coast_limit = smooth(74, 160, y) * (1 - smooth(732, 835, y)) * (1 - foreground)
    compression = np.clip(stone.mean(axis=2) - broad.mean(axis=2), -35, 35) / 35

    def frame(tide, phase, trailing):
        angle = math.tau * phase
        edge = low_edge + (high_edge - low_edge) * tide + top_cove - bottom_cove
        scallop = 2.3 * np.sin(y * .091 + angle) + 1.4 * np.sin(y * .051 - 2 * angle)
        coast = x - edge + scallop + 2.5 * compression
        water = smooth(-3.0, 15.0, coast)
        depth_blend = smooth(0, 175, coast)
        # Refract the original dark flagstones beneath the lit surface instead
        # of replacing them with an open-ocean tile. The shore gets deeper
        # away from the leading edge and the surrounding surf remains visible.
        ripple = (x * .070 + y * .089 - angle) + .58 * np.sin(y * .047 + angle)
        refract_x = x + 1.15 * np.sin(ripple) * water
        refract_y = y + .63 * np.cos(ripple + y * .022 - angle) * water
        submerged = cv2.remap(source, refract_x.astype(np.float32), refract_y.astype(np.float32),
                              cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT_101)
        submerged = submerged * np.array([.46, .67, .76]) + np.array([7, 18, 24])
        sample_x = (x - x0) * 1.72 + 2.0 * np.sin(y * .059 + angle) + 19
        sample_y = (y - y0) * .99 + 1.5 * np.sin(x * .056 - angle) + 21
        open_water = cv2.remap(offshore, sample_x.astype(np.float32), sample_y.astype(np.float32),
                               cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT_101)
        open_water = open_water * np.array([.65, .83, .95]) + np.array([8, 12, 13])
        mix_ = ((.22 + depth_blend * .30) * water)[..., None]
        sea = submerged * (1 - mix_) + open_water * mix_

        # Small glints ride across the ripples. Their envelope follows the
        # lighting painted in the backdrop, including the distant amber ship.
        stripe = np.maximum(0, np.sin(ripple)) ** 6
        breakup = (.23 + .77 * np.sin(y * .141 + x * .039 - angle) ** 4)
        cool = stripe * breakup * water * (.105 + depth_blend * .116)
        shelf_ripples = np.maximum(0, np.sin(coast * .139 + .48 * np.sin(y * .117) - angle)) ** 12
        silver = shelf_ripples * (1 - smooth(55, 155, coast)) * smooth(9, 20, coast)
        silver *= (.08 + .44 * breakup) * water * (.45 + .55 * depth_blend)
        reflected_ship = np.exp(-((x - 1442 - 2.8 * np.sin(ripple)) / (23 + .13 * (y - 70))) ** 2)
        reflected_ship *= np.exp(-np.maximum(0, y - 112) / 191)
        warm = stripe * reflected_ship * water * .22
        sea += (cool + silver)[..., None] * np.array([61, 91, 92]) + warm[..., None] * np.array([115, 78, 27])

        # Break the lip into lace and leave a darker wet apron behind the
        # receding tide. Dark mortar and rocks still show through the film.
        lace = np.exp(-((coast - 5.4) / 6.8) ** 2) * (.19 + .81 * breakup)
        lace *= .69 + .31 * np.sin(y * .172 + angle) ** 2
        secondary = np.exp(-((coast - 24.0) / 9.4) ** 2) * breakup * stripe
        wash = (1 - smooth(0, 25 + 31 * trailing, -coast)) * (1 - water)
        saturated_stone = stone * np.array([.76, .83, .85]) + np.array([4, 6, 8])
        wet_stone = stone * (1 - wash[..., None] * .71) + saturated_stone * wash[..., None] * .71
        sea = sea * (1 - water[..., None]) + wet_stone * water[..., None] * .12 + sea * water[..., None] * .88
        rgb = wet_stone * (1 - water[..., None]) + sea * water[..., None]
        rgb += (lace * .49 + secondary * .23)[..., None] * np.array([83, 117, 113])
        rgb = stone * (1 - coast_limit[..., None]) + rgb * coast_limit[..., None]
        return np.clip(rgb, 0, 255).astype(np.uint8)

    # Complete, independently usable maps. The stable and transition loops
    # only carry the moving shelf; identical painted buildings stay in one
    # still per state and the foreground sits behind the same occlusion matte.
    for name, tide in (("ebb", 0), ("flood", 1)):
        plate = base.copy()
        plate.paste(Image.fromarray(frame(tide, 0, 1 - tide)), (x0, y0))
        plate.save(SHORE / f"island-{name}-base.webp", quality=94, method=5)

    patch_edge = smooth(x0, x0 + 40, x) * smooth(y0, y0 + 15, y) * (1 - smooth(y1 - 17, y1, y))
    alpha = np.uint8(patch_edge * coast_limit * smooth(55, 0, low_edge - (low_edge - high_edge) - x) * 255)

    def baked(tide, angle, trail):
        rgb = frame(tide, angle, trail)
        return Image.fromarray(np.dstack((rgb, alpha))).resize(SIZE, Image.Resampling.LANCZOS)

    for name, bake in {
        "island-ebb": lambda i: baked(0, i / COUNT, 1),
        "island-flood": lambda i: baked(1, i / COUNT, 0),
        "island-turn": lambda i: baked(smooth(0, 1, i / 31), i / 31, 1 - i / 31),
        "island-recede": lambda i: baked(1 - smooth(0, 1, i / 31), i / 31, i / 31),
    }.items():
        pack(SHORE / f"{name}.webp", SIZE, (bake(i) for i in range(COUNT)), True)
        print(name, COUNT, flush=True)


def bake_ripples():
    size = (164, 74)
    def ripple(i):
        image = Image.new("RGBA", (size[0] * 2, size[1] * 2))
        draw = ImageDraw.Draw(image)
        for ring in range(3):
            t = (i / COUNT + ring / 3) % 1.0
            alpha = math.sin(math.pi * t) * (1.0 - t * .45)
            rx, ry = 42 + 100 * t, 10 + 34 * t
            for arc in range(8):
                phase = arc * 45 + 3 * math.sin(t * math.tau + arc * 1.3)
                length = 13 + 23 * (.5 + .5 * math.sin(arc * 2.5 + t * math.tau))
                draw.arc((164 - rx, 74 - ry, 164 + rx, 74 + ry), phase, phase + length,
                         fill=(158, 204, 193, round(170 * alpha)), width=2 + ring % 2)
            for part in range(7):
                a = part * .738 + math.tau * t
                dx, dy = math.cos(a) * rx + 6 * math.sin(a * 2), math.sin(a) * ry
                radius = (1.3 + part % 2) * alpha
                draw.ellipse((164 + dx - radius, 74 + dy - radius, 164 + dx + radius,
                              74 + dy + radius), fill=(191, 224, 211, round(150 * alpha)))
        return image.filter(ImageFilter.GaussianBlur(.5)).resize(size, Image.Resampling.LANCZOS)

    pack(SHORE / "water-contact.webp", size, (ripple(i) for i in range(COUNT)), True)


if __name__ == "__main__":
    cv2.setNumThreads(1)
    bake_tides()
    bake_ripples()
