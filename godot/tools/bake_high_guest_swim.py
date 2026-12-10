"""Author water poses from the guests' existing continuous motion rigs."""

import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

GODOT = Path(__file__).resolve().parents[1]
DATA = GODOT / "data"
DEST = GODOT / "assets/sprites/motion/water"

# Keep the original swim poses where available. The oar barge retains its
# rowing crew on the water, and the ferry uses the ghost model after landing.
GUESTS = {
    "mountain": (.32, .085, .10),
    "sedan": (.29, .058, .07),
    "sedan-empty": (.22, .055, .07),
    "sedan-loaded": (.22, .062, .07),
    "matchmaker": (.24, .037, .13),
    "dreambell": (.28, .035, .11),
    "artisan": (.27, .049, .09),
    "ironjudge": (.31, .042, .055),
    "reef-haunter": (.26, .062, .09),
    "curtain-effigy": (.29, .038, .12),
    "lantern-judge": (.26, .038, .085),
    "shield-envoy": (.24, .045, .08),
}
COUNT = 32


def warp(source, anchor, body, tick, profile, biting):
    depth, heave, paddle = profile
    theta = tick * math.tau / COUNT
    w, h = source.size
    ax, ay = anchor
    near = min(2.8, body * .02) * math.sin(theta * 2)
    base = ay - body * depth
    def offset(y, side):
        fraction = min(1.0, max(0.0, (base - y) / body))
        shoulder = math.sin(math.pi * fraction)
        return (
            shoulder * body * (.04 * math.cos(theta) + paddle * .20 * side * math.cos(theta + side)),
            body * (-heave * math.sin(theta + .2) * fraction
                    + .07 * shoulder * math.sin(theta * (2 if biting else 1) + side * .9)),
        )
    mesh = []
    xs = [0, ax, w]
    for x0, x1 in zip(xs, xs[1:]):
        if x1 <= x0:
            continue
        for y0 in range(0, h, 10):
            y1 = min(y0 + 10, h)
            points = []
            for x, y in [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]:
                side = (x - ax) / max(ax, w - ax, 1)
                dx, dy = offset(y, side)
                points.extend((x + dx, y + dy))
            mesh.append(((x0, y0, x1, y1), tuple(points)))
    image = source.transform((w, h), Image.Transform.MESH, mesh, Image.Resampling.BICUBIC)
    pixels = np.asarray(image).copy()
    ys, xs = np.mgrid[:h, :w]
    waterline = base + near + 1.8 * np.sin((xs - ax) * .105 + theta)
    fade = np.clip((waterline - ys) * .73 + .40, 0, 1)
    reflection = np.exp(-np.maximum(0, waterline - ys) / 9.0) * fade
    pixels[..., :3] = (pixels[..., :3] * (1 - reflection[..., None] * .20) +
                       reflection[..., None] * [9, 23, 23]).clip(0, 255)
    pixels[..., 3] = pixels[..., 3] * fade
    return Image.fromarray(pixels), [ax, round(base)]


def bake():
    DEST.mkdir(parents=True, exist_ok=True)
    original = json.loads((DATA / "actor_motion.json").read_text("utf8"))
    manifest = {}
    for name, profile in GUESTS.items():
        spec = original[name]
        native_water = "swim" in spec["clips"] and "swim_bite" in spec["clips"]
        sources = {}
        entry = {"facing": spec["facing"], "clips": {}}
        body = spec["body_px"]
        # Keep the water pages small enough to use the same resource on Android.
        scale = min(1, 178.0 / body)
        tile_w = tile_h = 0
        baked = []
        for clip, land in (("swim", "walk"), ("swim_bite", "attack")):
            incoming = clip if native_water else land
            rel = spec.get("clip_files", {}).get(incoming, spec["file"])
            if rel not in sources:
                sources[rel] = Image.open(GODOT / rel).convert("RGBA")
            source = sources[rel]
            frames = []
            for i, frame in enumerate(spec["clips"][incoming]):
                x, y, w, h = frame["rect"]
                image = source.crop((x, y, x + w, y + h))
                anchor = frame["anchor"]
                if not native_water:
                    image, anchor = warp(image, anchor, body, i, profile, clip == "swim_bite")
                if scale < 1:
                    image = image.resize((round(w * scale), round(h * scale)), Image.Resampling.LANCZOS)
                anchor = [round(v * scale) for v in anchor]
                tile_w = max(tile_w, image.width)
                tile_h = max(tile_h, image.height)
                frames.append((image, anchor))
            assert len(frames) == COUNT, name
            baked.append((clip, frames))
        target = DEST / f"{name}.webp"
        sheet = Image.new("RGBA", (8 * tile_w, 8 * tile_h))
        for group, (clip, frames) in enumerate(baked):
            registration = []
            for i, (frame, anchor) in enumerate(frames):
                x, y = (i % 8) * tile_w, (i // 8 + group * 4) * tile_h
                sheet.paste(frame, (x, y))
                registration.append({"rect": [x, y, frame.width, frame.height], "anchor": anchor})
            entry["clips"][clip] = registration
        sheet.save(target, quality=91, method=5, exact=True)
        entry["body_px"] = round(body * scale)
        entry["file"] = target.relative_to(GODOT).as_posix()
        manifest[name] = entry
        print(name, sheet.size, flush=True)
    (DATA / "water_motion.json").write_text(json.dumps(manifest, separators=(",", ":")) + "\n", encoding="utf8")


if __name__ == "__main__":
    bake()
