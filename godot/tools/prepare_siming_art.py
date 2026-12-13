"""Rig the 万应司命 cutout and register key poses for the DIS motion baker."""

import argparse
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

from bake_motion_frames import ASSETS, bake_actor

ROOT = Path(__file__).resolve().parents[1]
ACTOR = "ultimate-shooter"
SPRITES = ROOT / "assets/sprites"
WIDTH, HEIGHT = 264, 318
BODY_HEIGHT = 242
ANCHOR = (132, 287)
KEYS_PER_CLIP = 8


def smooth(start, end, value):
    t = np.clip((value - start) / (end - start), 0, 1)
    return t * t * (3 - 2 * t)


def rig_pose(pixels, bounds, clip, phase):
    """Deform fortune slips, edict ribbons and the lit vents around the fixed plinth."""
    height, width = pixels.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    left, top, art_width, art_height = bounds
    u = (gx - left) / art_width
    v = (gy - top) / art_height
    ribs = smooth(.39, .54, v) * (1 - smooth(.86, .94, v))
    edge = 1 - smooth(.12, .24, np.minimum(u, 1 - u))
    ribbon = ribs * edge
    sticks = 1 - smooth(.04, .36, v)
    shoulder = smooth(.89, .42, v) * (1 - smooth(.8, .97, v))

    beat = phase * np.pi * 2
    ribbon_left = np.sin(beat - v * 10.0)
    ribbon_right = np.sin(beat + 1.6 - v * 10.0)
    ripple = np.where(u < .5, ribbon_left, ribbon_right)
    drift = np.sin(beat - u * 7.0)
    vent = .50 + .50 * np.sin(beat * 2 + .8)
    dx = 5.5 * ripple * ribbon + sticks * drift * 3.7
    dy = 3.2 * ripple * ribbon + sticks * np.sin(beat + u * 8.0) * 4.0

    if clip == "action":
        windup = np.exp(-((phase - .18) / .17) ** 2)
        snap = np.exp(-((phase - .53) / .18) ** 2)
        recoil = np.exp(-((phase - .73) / .15) ** 2)
        dx += shoulder * (-4.0 * windup + 7.2 * snap - 4.8 * recoil)
        dx += sticks * (6.0 * snap + (u - .5) * 26.0 * snap)
        dy += sticks * (10.0 * windup - 16.0 * snap)
        dy += ribbon * np.sign(u - .5) * (11.5 * snap - 6.0 * recoil)
        vent = max(vent * .45, snap)
    elif clip == "skill":
        surge = .5 + .5 * np.sin(beat * 2 - .6)
        dx += sticks * ((u - .5) * (18.0 + 16.0 * surge) + np.sin(beat - u * 12.0) * 7.0)
        dy += sticks * (-14.0 - surge * 6.0 + np.cos(beat - u * 12.0) * 6.0)
        dx += ribbon * (np.sign(u - .5) * (5.5 + 3.2 * surge) + ripple * 2.0)
        dy -= ribbon * (4.0 + surge * 7.0)
        vent = .6 + .4 * surge

    # Work in premultiplied color so stretching transparent edges adds no dark fringe.
    pose = cv2.remap(pixels, gx - dx, gy - dy, cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT)
    pose = np.clip(pose, 0, 1)
    visible = pose[:, :, 3:]
    rgb = np.divide(pose[:, :, :3], np.maximum(visible, 1 / 255))
    cavity = np.exp(-((u - .51) / .25) ** 2 - ((v - .323) / .055) ** 2)
    vents = np.exp(-((u - .51) / .27) ** 2 - ((v - .806) / .034) ** 2)
    intensity = (cavity * .27 + vents * .32) * vent * np.maximum(rgb[:, :, 0] - rgb[:, :, 2], 0)
    rgb += intensity[:, :, None] * np.array([.98, .52, .12])
    return Image.fromarray(np.uint8(np.clip(np.concatenate((rgb, visible), axis=2), 0, 1) * 255 + .5), "RGBA")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("master", type=Path, help="Original transparent full-size portrait")
    args = parser.parse_args()
    prepare_actor(args.master, ACTOR, rig_pose)


def prepare_actor(master, actor, rig, pivot=.5, include_mobile=True, body_height=BODY_HEIGHT):
    source = Image.open(master).convert("RGBA")
    bounds = source.getchannel("A").point(lambda p: 255 if p >= 90 else 0).getbbox()
    if not bounds:
        raise ValueError("Portrait has no visible body")
    source = source.crop(bounds)
    portrait = source.copy()
    portrait.thumbnail((350, 390), Image.Resampling.LANCZOS)
    portrait.save(SPRITES / f"{actor}.png", optimize=True)

    art_width = round(source.width * body_height / source.height)
    cutout = source.resize((art_width, body_height), Image.Resampling.LANCZOS)
    width = max(WIDTH, art_width + 74)
    height = HEIGHT - BODY_HEIGHT + body_height
    left = width // 2 - art_width // 2
    top = ANCHOR[1] - BODY_HEIGHT
    anchor = (left + round(art_width * pivot), top + body_height)
    neutral = Image.new("RGBA", (width, height))
    neutral.paste(cutout, (left, top))
    pixels = np.asarray(neutral, dtype=np.float32) / 255
    pixels[:, :, :3] *= pixels[:, :, 3:]

    clips = {}
    sheet = Image.new("RGBA", (width * KEYS_PER_CLIP, height * 3))
    for row, clip in enumerate(("idle", "action", "skill")):
        frames = []
        for i in range(KEYS_PER_CLIP):
            pose = rig(pixels, (left, top, art_width, body_height), clip, i / KEYS_PER_CLIP)
            sheet.paste(pose, (i * width, row * height))
            frames.append({"rect": [i * width, row * height, width, height], "anchor": list(anchor)})
        clips[clip] = frames

    path = SPRITES / "animation" / f"{actor}-poses.png"
    sheet.save(path, optimize=True)
    original = {"file": path.relative_to(ROOT).as_posix(), "body_px": body_height,
                "facing": "right", "clips": clips}
    write_actor("actor_frames.json", actor, original, indent="\t")
    ASSETS.mkdir(parents=True, exist_ok=True)
    _, motion = bake_actor((actor, original))
    with Image.open(ROOT / motion["file"]) as atlas:
        if max(atlas.size) > 4096:
            raise ValueError("Split the motion atlas before registering it for mobile")
    write_actor("actor_motion.json", actor, motion)
    if include_mobile:
        write_actor("actor_motion_mobile.json", actor, motion)


def write_actor(filename, actor, entry, indent=None):
    manifest = ROOT / "data" / filename
    catalog = json.loads(manifest.read_text(encoding="utf-8"))
    catalog[actor] = entry
    separators = (",", ":") if indent is None else None
    manifest.write_text(json.dumps(catalog, ensure_ascii=False, indent=indent, separators=separators) + "\n",
                        encoding="utf-8")


if __name__ == "__main__":
    main()
