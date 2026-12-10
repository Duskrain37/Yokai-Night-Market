"""Bake independent paper and flame poses without moving any lamp hardware."""

import json
import math
from pathlib import Path
import re

import cv2
import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
LAMPS = {
    "scenery-cloud-lamp": ((145, 116), [(106, 86), (170, 86), (184, 110),
                                       (177, 145), (146, 155), (116, 144)], (119, 176, 159)),
    "scenery-pact-lamp": ((193, 122), [(162, 85), (219, 84), (222, 151),
                                     (206, 164), (171, 158)], (210, 123, 55)),
    "scenery-lotus-lamp": ((112, 116), [(78, 89), (139, 88), (154, 109),
                                      (143, 140), (115, 153), (85, 144), (67, 118)], (205, 139, 151)),
}


def read_catalog(name):
    return json.loads((ROOT / "data" / f"{name}.json").read_text(encoding="utf-8"))


def update_catalog(name, catalog):
    path = ROOT / "data" / f"{name}.json"
    text = path.read_text(encoding="utf-8")
    for actor in LAMPS:
        match = re.search(r'"' + actor + r'":\s*(\{)', text)
        start = match.start(1)
        _, count = json.JSONDecoder().raw_decode(text[start:])
        if text.startswith("{\n\t"):
            replacement = json.dumps(catalog[actor], ensure_ascii=False, indent="\t").replace("\n", "\n\t")
        else:
            replacement = json.dumps(catalog[actor], ensure_ascii=False, separators=(",", ":"))
        text = text[:start] + replacement + text[start + count:]
    path.write_text(text, encoding="utf-8")


def frame_rect(frame):
    x, y, w, h = map(int, frame["rect"])
    return x, y, x + w, y + h


def stage(clip, index, count):
    progress = index / (count - 1)
    blend = progress * progress * (3 - 2 * progress)
    beat = math.tau * index / count
    return {
        "dark": (.10 * index / count) * (.36 + .20 * math.sin(beat)),
        "warning": .16 + .08 * math.sin(beat) + .03 * math.sin(2 * beat + .5),
        "ignite": .20 + .80 * blend,
        "lit": .92 + .07 * math.sin(beat) + .03 * math.sin(2 * beat + .5),
        "extinguish": 1 - blend,
    }[clip]


def model(reference, center, outline, tint):
    pixels = np.asarray(reference, dtype=np.uint8)
    paper = np.zeros(pixels.shape[:2], dtype=np.float32)
    cv2.fillPoly(paper, [np.int32(outline)], 1)
    paper = cv2.GaussianBlur(paper, (0, 0), 3)
    y, x = np.mgrid[:reference.height, :reference.width].astype(np.float32)
    x = (x - center[0]) / 34
    y = (y - center[1]) / 36
    base = pixels[:, :, :3].astype(np.float32)
    # A light silhouette preserves the grain and solder lines in the paper.
    transmission = np.clip((base.mean(axis=2) - 32) / 113, .08, .96)
    face = paper * transmission * (0.5 + .50 * np.exp(-(x * x + y * y) * .75))

    def render(clip, index, count):
        amount = stage(clip, index, count)
        phase = math.tau * index / count
        shimmer = 1 + .071 * np.cos(phase * 2 + y * 6 - x * 3)
        hot = np.exp(-(((x - .17 * math.sin(phase)) * 1.76) ** 2 + ((y - .14) * 1.42) ** 2))
        ember = paper * transmission * hot * amount * amount
        light = np.array(tint, dtype=np.float32)
        rgb = base + (light * face[..., None] * shimmer[..., None] * amount * .74)
        rgb += ember[..., None] * np.array([87, 64, 29], dtype=np.float32)
        data = np.dstack((np.clip(rgb, 0, 255).astype(np.uint8), pixels[:, :, 3]))
        return Image.fromarray(data)

    return render


def build_actor(entry, render):
    path = ROOT / entry["file"]
    sheet = Image.new("RGBA", Image.open(path).size)
    stable = entry["clips"]["dark"][0]
    anchor = stable["anchor"]
    size = tuple(map(int, stable["rect"][2:4]))
    for clip, states in entry["clips"].items():
        for i, frame in enumerate(states):
            pixels = render(clip, i, len(states)).resize(size, Image.Resampling.LANCZOS)
            x, y = map(int, frame["rect"][:2])
            frame["rect"][2:4] = size
            frame["anchor"] = anchor
            sheet.paste(pixels, (x, y))
    if path.suffix == ".webp":
        sheet.save(path, lossless=True, method=4, exact=True)
    else:
        sheet.save(path, optimize=True)


def main():
    cv2.setNumThreads(1)
    keys = read_catalog("actor_frames")
    motion = read_catalog("actor_motion")
    mobile = read_catalog("actor_motion_mobile")
    for actor, (center, outline, tint) in LAMPS.items():
        still = keys[actor]["clips"]["dark"][0]
        art = Image.open(ROOT / keys[actor]["file"]).convert("RGBA").crop(frame_rect(still))
        lamp = model(art, center, outline, tint)
        build_actor(keys[actor], lamp)
        build_actor(motion[actor], lamp)
        mobile[actor] = motion[actor]
        print(actor, "5 states, fixed alpha silhouette", flush=True)
    for name, catalog in (("actor_frames", keys), ("actor_motion", motion), ("actor_motion_mobile", mobile)):
        update_catalog(name, catalog)


if __name__ == "__main__":
    main()
