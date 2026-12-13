"""Bake the desktop fox's reclining body, animated tails, and attacking avatar."""

import argparse
from pathlib import Path

import numpy as np
from PIL import Image

from prepare_siming_art import SPRITES, prepare_actor, smooth
from prepare_ultimate_duo_art import coordinates, pigment

SOURCES = Path(__file__).with_name("art_sources") / "ultimate_fox"
TAIL_CELL = (88, 196)
TAIL_PIVOT = .948
TAIL_ATLAS = SPRITES / "animation/ultimate-cat-tail-pc.webp"
RECLINING_SCALE = .57
RECLINING_HIP = (-.270, -.235)
RECLINING_PIVOT = .51


def reclining_pose(pixels, bounds, clip, phase):
    x, y, u, v = coordinates(pixels, bounds)
    beat = phase * 2 * np.pi
    head = np.exp(-((u - .79) / .24) ** 2 - ((v - .33) / .40) ** 2)
    ears = smooth(.55, .70, u) * (1.0 - smooth(.09, .33, v))
    chest = np.exp(-((u - .62) / .21) ** 2 - ((v - .61) / .19) ** 2)
    charm = np.exp(-((u - .76) / .18) ** 2 - ((v - .64) / .21) ** 2)
    anchored = 1.0 - smooth(.74, .97, v)
    lift = 0.0
    gather = 0.0
    if clip != "idle":
        gather = np.exp(-((phase - .22) / .15) ** 2)
        lift = np.exp(-((phase - .51) / .19) ** 2) * (1.40 if clip == "skill" else 1.0)
    dx = head * (1.4 * np.sin(beat) + 4.4 * lift - 2.3 * gather)
    dx += ears * (2.6 * np.sin(beat + 2.3 * u) + 1.9 * lift)
    dy = head * (-2.1 * np.cos(beat) - 4.1 * lift + 1.6 * gather)
    dy += chest * (2.7 * np.sin(beat - .33) - 2.0 * lift)
    glow = charm * (.10 + .06 * np.sin(beat - .34) + .32 * lift)
    return pigment(pixels, x, y, dx * anchored, dy * anchored, glow, (.82, .44, .27))


def cropped_art(path, cutoff=45):
    art = Image.open(path).convert("RGBA")
    bounds = art.getchannel("A").point(lambda value: 255 if value >= cutoff else 0).getbbox()
    if bounds is None:
        raise ValueError(f"No visible cutout in {path}")
    return art.crop(bounds)


def prepare_tail(path):
    art = cropped_art(path, cutoff=35)
    art.thumbnail((64, 178), Image.Resampling.LANCZOS)
    left = (TAIL_CELL[0] - art.width) // 2
    top = round(TAIL_CELL[1] * TAIL_PIVOT) - art.height
    bounds = (left, top, art.width, art.height)
    cutout = Image.new("RGBA", TAIL_CELL)
    cutout.paste(art, bounds[:2])
    pixels = np.asarray(cutout, dtype=np.float32) / 255
    pixels[:, :, :3] *= pixels[:, :, 3:]
    x, y, u, v = coordinates(pixels, bounds)
    soft = 1.0 - smooth(.12, .91, v)
    sheen = (1.0 - smooth(.01, .38, v)) * (.35 + .65 * smooth(.43, .64, u))
    atlas = Image.new("RGBA", (TAIL_CELL[0] * 8, TAIL_CELL[1] * 4))
    for index in range(32):
        phase = index * np.pi / 16
        dx = soft * (6.0 * np.sin(phase + v * 6.0) + 2.1 * np.sin(phase * 2 + v * 8.0))
        dy = soft * (2.2 * np.cos(phase + v * 7.0) + (u - .45) * 3.4 * np.sin(phase))
        light = sheen * (.09 + .07 * np.cos(phase + v * 4.7))
        pose = pigment(pixels, x, y, dx, dy, light, (.56, .91, .68))
        atlas.paste(pose, (index % 8 * TAIL_CELL[0], index // 8 * TAIL_CELL[1]))
    atlas.save(TAIL_ATLAS, "WEBP", quality=91, alpha_quality=100, method=6)
    return atlas.crop((0, 0, *TAIL_CELL))


def prepare_spirit(path):
    art = cropped_art(path)
    art.thumbnail((184, 72), Image.Resampling.LANCZOS)
    cell = (200, 88)
    bounds = ((cell[0] - art.width) // 2, (cell[1] - art.height) // 2, art.width, art.height)
    cutout = Image.new("RGBA", cell)
    cutout.paste(art, bounds[:2])
    pixels = np.asarray(cutout, dtype=np.float32) / 255
    pixels[:, :, :3] *= pixels[:, :, 3:]
    x, y, u, v = coordinates(pixels, bounds)
    flame = (1 - smooth(.18, .71, u)) * (1 - smooth(.16, .53, abs(v - .50)))
    paws = smooth(.47, .69, u) * smooth(.49, .82, v)
    atlas = Image.new("RGBA", (cell[0] * 8, cell[1] * 4))
    for i in range(32):
        t = i * np.pi / 16
        dx = 2.8 * flame * np.sin(t + u * 5.5) + 3.5 * paws * np.sin(t + u * 7)
        dy = 8.2 * flame * np.sin(t + u * 10) + 2.5 * paws * np.sin(t + u * 13)
        pose = pigment(pixels, x, y, dx, dy, flame * (0.09 + 0.07 * np.sin(t)), (.78, .53, .39))
        atlas.paste(pose, (i % 8 * cell[0], i // 8 * cell[1]))
    atlas.save(SPRITES / "animation/ultimate-cat-spirit-pc.webp", "WEBP", quality=91, alpha_quality=100, method=6)


def prepare_almanac(path, plume):
    body = cropped_art(path, cutoff=90)
    body.thumbnail((440, 228), Image.Resampling.LANCZOS)
    portrait = Image.new("RGBA", (820, 690))
    foot = np.array([470, 580])
    height = body.height / RECLINING_SCALE
    for i in range(9):
        slot = i / 8
        angle = np.interp(slot, [0, 1], [-1.83, 1.39])
        length = height * (.62 + .44 * np.sin(slot * np.pi) + .04 * (i % 2))
        width = length * .32
        root = foot + np.array([(RECLINING_HIP[0] + slot * .060) * height, RECLINING_HIP[1] * height])
        tail = plume.resize((round(width), round(length)), Image.Resampling.LANCZOS)
        rim = tail.height * 2 + 10
        pivot = Image.new("RGBA", (rim, rim))
        pivot.alpha_composite(tail, (round((rim - tail.width) / 2), round(rim / 2 - tail.height * TAIL_PIVOT)))
        turned = pivot.rotate(-np.degrees(angle), Image.Resampling.BICUBIC, expand=True)
        portrait.alpha_composite(turned, (round(root[0] - turned.width / 2), round(root[1] - turned.height / 2)))
    portrait.alpha_composite(body, (round(foot[0] - body.width * RECLINING_PIVOT), foot[1] - body.height))
    portrait = portrait.crop(portrait.getchannel("A").getbbox())
    portrait.thumbnail((480, 460), Image.Resampling.LANCZOS)
    portrait.save(SPRITES / "ultimate-cat-portrait.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("body", type=Path, nargs="?", default=SOURCES / "body_reclining_vixen.png")
    parser.add_argument("fire_spirit", type=Path, nargs="?", default=SOURCES / "spirit_vermilion.png")
    parser.add_argument("tail", type=Path, nargs="?", default=SOURCES / "tail_vermilion.png")
    parser.add_argument("--body-only", action="store_true", help="Keep the current tail and spirit atlases")
    args = parser.parse_args()
    prepare_actor(args.body, "ultimate-cat-stand", reclining_pose,
                  pivot=RECLINING_PIVOT, include_mobile=False, body_height=164)
    if args.body_only:
        with Image.open(TAIL_ATLAS) as atlas:
            plume = atlas.crop((0, 0, *TAIL_CELL)).convert("RGBA")
    else:
        plume = prepare_tail(args.tail)
        prepare_spirit(args.fire_spirit)
    prepare_almanac(args.body, plume)
