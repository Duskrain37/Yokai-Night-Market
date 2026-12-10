"""Pose 焚夜九尾 and 不夜灯尊 for the shared night-market DIS baker."""

import argparse
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

from prepare_siming_art import SPRITES, prepare_actor, smooth

TAU = np.pi * 2


def coordinates(pixels, bounds):
    height, width = pixels.shape[:2]
    x, y = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    left, top, art_width, art_height = bounds
    return x, y, (x - left) / art_width, (y - top) / art_height


def pigment(pixels, x, y, dx, dy, glow, warmth):
    pose = cv2.remap(pixels, (x - dx).astype(np.float32), (y - dy).astype(np.float32),
                     cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT)
    pose = np.clip(pose, 0, 1)
    alpha = pose[:, :, 3:]
    rgb = np.divide(pose[:, :, :3], np.maximum(alpha, 1 / 255))
    flame = np.clip((rgb[:, :, 0] - rgb[:, :, 2]) * 1.3, 0, 1)
    rgb += (flame * glow)[:, :, None] * np.array(warmth, dtype=np.float32)
    return Image.fromarray(np.uint8(np.clip(np.concatenate((rgb, alpha), axis=2), 0, 1) * 255 + .5), "RGBA")


def fox_pose(pixels, bounds, clip, phase):
    x, y, u, v = coordinates(pixels, bounds)
    beat = phase * TAU
    shoulder = np.exp(-((u - .49) / .27) ** 2 - ((v - .42) / .22) ** 2)
    muzzle = np.exp(-((u - .83) / .17) ** 2 - ((v - .48) / .21) ** 2)
    ears = smooth(.48, .67, u) * (1 - smooth(.10, .29, v))
    bell = np.exp(-((u - .67) / .085) ** 2 - ((v - .74) / .15) ** 2)
    dx = ears * 3.5 * np.sin(beat + u * 9.0) + bell * 3.1 * np.sin(beat * 2 + .2)
    dy = shoulder * 3.2 * np.sin(beat - .7) + muzzle * 1.5 * np.sin(beat + .5)
    heat = .13 + .08 * np.sin(beat + .56)
    if clip == "action":
        gather = np.exp(-((phase - .17) / .15) ** 2)
        snap = np.exp(-((phase - .50) / .16) ** 2)
        dx += muzzle * (-12.0 * gather + 15.0 * snap) + shoulder * 5.0 * snap - ears * 5.5 * snap
        dy += shoulder * (6.9 * gather - 5.2 * snap) + muzzle * (6.0 * gather - 8.0 * snap)
        heat += .36 * snap
    elif clip == "skill":
        sweep = .5 + .5 * np.cos(beat - 1.4)
        dx += muzzle * (5.3 - 6.7 * np.sin(beat)) + ears * (3.0 + 5.1 * sweep)
        dy -= shoulder * (4.0 + sweep * 5.0) + muzzle * 11.2 * sweep + ears * 7.7 * sweep
        heat += .22 + .22 * sweep
    return pigment(pixels, x, y, dx, dy, (bell * .82 + muzzle * .42) * heat, (.75, .43, .15))


def prepare_fox_tail(path):
    tail = Image.open(path).convert("RGBA")
    # Trim only unused margin. The glow and transparent silhouette are part of the painting.
    tail = tail.crop((87, 12, 908, 1518))
    tail.thumbnail((108, 196), Image.Resampling.LANCZOS)
    tail.save(SPRITES / "animation/ultimate-cat-tail.webp", "WEBP", method=6, lossless=True)


def lantern_pose(pixels, bounds, clip, phase):
    x, y, u, v = coordinates(pixels, bounds)
    beat = phase * TAU
    edge = 1 - smooth(.185, .25, np.minimum(u, 1 - u))
    satin = edge * smooth(.39, .69, v) * (1 - smooth(.845, .95, v))
    wick = np.exp(-((u - .50) / .108) ** 2 - ((v - .565) / .094) ** 2)
    paper = np.exp(-((u - .52) / .255) ** 2 - ((v - .516) / .169) ** 2)
    vents = np.exp(-((u - .49) / .29) ** 2 - ((v - .758) / .034) ** 2)
    sway = np.sin(beat - v * 11.0 + np.where(u < .5, .7, 2.3))
    dx = satin * 7.9 * sway + wick * 1.9 * np.sin(beat * 2 + v * 8)
    dy = satin * 3.1 * np.cos(beat - v * 9.0) + wick * 1.9 * np.sin(beat * 3.0)
    pulse = .16 + .11 * np.sin(beat * 2.0 + .9)
    if clip == "action":
        glow = np.exp(-((phase - .44) / .178) ** 2)
        dx += paper * (u - .5) * 10.0 * glow
        dy -= wick * 13.0 * glow + satin * 6.6 * glow
        pulse += .55 * glow
    elif clip == "skill":
        surge = .55 + .45 * np.sin(beat - .5)
        lift = (1 - smooth(.16, .48, v)) * np.exp(-((u - .51) / .35) ** 2)
        dx += satin * np.sign(u - .5) * (7.9 + surge * 8.3)
        dy -= (wick * 18.0 + lift * 4.2 + satin * 8.6) * surge
        pulse += .28 + .42 * surge
    return pigment(pixels, x, y, dx, dy, (wick * .54 + paper * .77 + vents * .3) * pulse, (.85, .58, .25))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fox", type=Path)
    parser.add_argument("lantern", type=Path, nargs="?")
    parser.add_argument("--fox-tail", type=Path)
    args = parser.parse_args()
    prepare_actor(args.fox, "ultimate-cat", fox_pose, pivot=.54)
    if args.lantern:
        prepare_actor(args.lantern, "ultimate-lantern", lantern_pose)
    if args.fox_tail:
        prepare_fox_tail(args.fox_tail)


if __name__ == "__main__":
    main()
