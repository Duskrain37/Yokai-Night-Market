"""Prepare portraits, articulated 8-frame pose sheets, actor_frames entries,
and 32-frame DIS motion atlases for ultimate-ember and ultimate-mortar."""
from __future__ import annotations

import json
import math
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
WORKSPACE = ROOT.parent
FRAMES_PATH = ROOT / "data" / "actor_frames.json"
SPRITES_DIR = ROOT / "assets" / "sprites"
ANIM_DIR = SPRITES_DIR / "animation"
TMP_DIR = WORKSPACE / "tmp" / "v081-ult"

ART_SOURCES = {
    "ultimate-ember": Path(
        r"C:\Users\27402\.gemini\antigravity\brain\adcbabcb-98a4-4548-be13-650846c4b90d\ultimate_ember_master_1797100790104.png"
    ),
    "ultimate-mortar": Path(
        r"C:\Users\27402\.gemini\antigravity\brain\adcbabcb-98a4-4548-be13-650846c4b90d\ultimate_mortar_master_1797100788899.png"
    ),
}

CELL_W = 304
CELL_H = 318
ANCHOR_X = 152
ANCHOR_Y = 287
BODY_PX = 242
PORTRAIT_HEIGHT = 390


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(1e-6, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def crop_tight_rgba(image: Image.Image) -> Image.Image:
    rgba = image.convert("RGBA")
    arr = np.array(rgba)
    mask = arr[:, :, 3] > 6
    ys, xs = np.where(mask)
    if len(xs) == 0:
        return rgba
    return rgba.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))


def resize_premul(image: Image.Image, target_w: int, target_h: int) -> Image.Image:
    """Premultiplied resize avoids dark halos along translucent wing/smoke edges."""
    arr = np.array(image.convert("RGBA"), dtype=np.float32) / 255.0
    a = arr[:, :, 3:4]
    pm = np.concatenate([arr[:, :, :3] * a, a], axis=2)
    channels = []
    for c in range(4):
        ch = Image.fromarray(np.clip(pm[:, :, c] * 255.0, 0, 255).astype(np.uint8))
        ch = ch.resize((target_w, target_h), Image.Resampling.LANCZOS)
        channels.append(np.array(ch, dtype=np.float32) / 255.0)
    out = np.stack(channels, axis=2)
    alpha = out[:, :, 3:4]
    rgb = np.where(alpha > 1e-4, out[:, :, :3] / np.maximum(alpha, 1e-4), 0.0)
    rgba = np.concatenate([np.clip(rgb, 0.0, 1.0), np.clip(alpha, 0.0, 1.0)], axis=2)
    return Image.fromarray((rgba * 255.0).round().astype(np.uint8), "RGBA")


def sample_premul_bilinear(src_rgba: np.ndarray, src_x: np.ndarray, src_y: np.ndarray) -> np.ndarray:
    """Vectorized premultiplied bilinear sampler with transparent out-of-bounds."""
    h, w, _ = src_rgba.shape
    a = src_rgba[:, :, 3:4]
    pm = np.concatenate([src_rgba[:, :, :3] * a, a], axis=2)

    valid = (src_x >= 0.0) & (src_x <= w - 1.0) & (src_y >= 0.0) & (src_y <= h - 1.0)
    sx = np.clip(src_x, 0.0, w - 1.0001)
    sy = np.clip(src_y, 0.0, h - 1.0001)
    x0 = np.floor(sx).astype(np.int32)
    y0 = np.floor(sy).astype(np.int32)
    x1 = np.minimum(x0 + 1, w - 1)
    y1 = np.minimum(y0 + 1, h - 1)
    fx = (sx - x0)[:, :, None]
    fy = (sy - y0)[:, :, None]

    c00 = pm[y0, x0]
    c10 = pm[y0, x1]
    c01 = pm[y1, x0]
    c11 = pm[y1, x1]
    top = c00 * (1.0 - fx) + c10 * fx
    bot = c01 * (1.0 - fx) + c11 * fx
    out = top * (1.0 - fy) + bot * fy
    out = out * valid[:, :, None]

    alpha = out[:, :, 3:4]
    rgb = np.where(alpha > 1e-4, out[:, :, :3] / np.maximum(alpha, 1e-4), 0.0)
    return np.concatenate([np.clip(rgb, 0.0, 1.0), np.clip(alpha, 0.0, 1.0)], axis=2)


def add_glow(canvas: np.ndarray, u: np.ndarray, v: np.ndarray, cu: float, cv: float,
             rx: float, ry: float, color_rgb: tuple[float, float, float], strength: float) -> np.ndarray:
    if strength <= 0.005:
        return canvas
    dist2 = ((u - cu) / rx) ** 2 + ((v - cv) / ry) ** 2
    g = np.exp(-dist2 * 2.4) * strength
    alpha_mask = smoothstep(0.08, 0.55, canvas[:, :, 3])
    glow = g * alpha_mask
    out = canvas.copy()
    out[:, :, 0] = np.clip(out[:, :, 0] + color_rgb[0] * glow, 0.0, 1.0)
    out[:, :, 1] = np.clip(out[:, :, 1] + color_rgb[1] * glow, 0.0, 1.0)
    out[:, :, 2] = np.clip(out[:, :, 2] + color_rgb[2] * glow, 0.0, 1.0)
    return out


def prepare_canvas_sprite(master: Image.Image) -> np.ndarray:
    """Scale master cutout cleanly to fit BODY_PX above ANCHOR_Y inside CELL_W x CELL_H."""
    tight = crop_tight_rgba(master)
    scale = min((BODY_PX * 1.0) / tight.height, (CELL_W - 44) / tight.width)
    w = max(1, round(tight.width * scale))
    h = max(1, round(tight.height * scale))
    resized = resize_premul(tight, w, h)
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    px = ANCHOR_X - w // 2
    py = ANCHOR_Y - h
    cell.alpha_composite(resized, (px, py))
    return np.array(cell, dtype=np.float32) / 255.0


def render_ember_frame(base: np.ndarray, clip: str, idx: int, total: int) -> np.ndarray:
    h, w, _ = base.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xs / float(w)
    v = ys / float(h)
    theta = (idx / float(total)) * math.tau
    half = math.sin((idx / float(total)) * math.pi)

    # Region weights in normalized cell coords (sloped smoothly above branch & sundial)
    perch = smoothstep(0.58, 0.76, v + 0.08 * (0.5 - u))
    upper_body = 1.0 - perch
    wing = smoothstep(0.56, 0.28, u) * smoothstep(0.58, 0.34, v) * (1.0 - smoothstep(0.52, 0.60, v)) * upper_body
    antenna = smoothstep(0.56, 0.68, u) * smoothstep(0.40, 0.14, v) * upper_body

    # Default transforms
    body_dx = 0.0
    body_dy = 0.0
    body_sx = 1.0
    body_sy = 1.0
    wing_rot = 0.0
    wing_sy = 1.0
    ant_dx = 0.0
    ant_dy = 0.0
    furnace_glow = 0.0
    wing_glow = 0.0
    ant_glow = 0.0

    if clip == "idle":
        wing_rot = 0.085 * math.sin(theta) + 0.032 * math.sin(2.0 * theta)
        wing_sy = 1.0 + 0.045 * math.cos(theta)
        body_dy = 3.2 * math.sin(theta)
        body_dx = 1.4 * math.cos(theta)
        body_sx = 1.0 + 0.014 * math.sin(theta)
        body_sy = 1.0 - 0.014 * math.sin(theta)
        ant_dx = 3.6 * math.sin(theta + 1.0)
        ant_dy = 2.0 * math.cos(theta)
        furnace_glow = 0.08 + 0.06 * math.sin(theta)
    elif clip == "action":
        # Snap-forward double-wing firing stroke + recoil
        wing_curve = [-0.14, -0.22, -0.05, 0.22, 0.16, 0.04, -0.04, -0.09][idx]
        lunge_x = [-3.0, -5.5, 2.0, 9.5, 7.5, 3.0, 0.0, -1.5][idx]
        lunge_y = [2.5, 4.5, -2.0, -5.5, -3.5, 0.5, 1.5, 2.0][idx]
        stretch = [0.97, 0.94, 1.02, 1.07, 1.05, 1.01, 0.99, 0.98][idx]
        wing_rot = wing_curve
        wing_sy = 1.0 + 0.08 * (wing_curve / 0.22)
        body_dx = lunge_x
        body_dy = lunge_y
        body_sx = stretch
        body_sy = 2.0 - stretch
        ant_dx = lunge_x * 0.45 + 3.0 * math.sin(theta)
        ant_dy = -4.0 * max(0.0, lunge_x / 9.5)
        furnace_glow = [0.10, 0.16, 0.24, 0.36, 0.28, 0.16, 0.10, 0.08][idx]
        ant_glow = [0.05, 0.10, 0.26, 0.42, 0.30, 0.14, 0.06, 0.04][idx]
        wing_glow = [0.02, 0.06, 0.18, 0.28, 0.20, 0.08, 0.03, 0.02][idx]
    elif clip == "skill":
        wing_rot = 0.23 * math.sin(theta)
        wing_sy = 1.07 + 0.06 * math.cos(theta)
        body_dy = -7.5 * half + 2.0 * math.sin(2.0 * theta)
        body_dx = 3.5 * math.sin(theta)
        body_sx = 1.04 + 0.03 * math.sin(theta)
        body_sy = 0.98 - 0.03 * math.sin(theta)
        ant_dx = 5.5 * math.sin(theta + 0.6)
        ant_dy = -5.5 * half
        furnace_glow = 0.25 + 0.20 * abs(math.sin(theta))
        wing_glow = 0.18 + 0.16 * half
        ant_glow = 0.24 + 0.22 * abs(math.sin(theta))
    elif clip == "reload":
        # Golden wing-fold shell: wings sweep down/inward cleanly, carapace settles compactly
        fold = 0.85 + 0.15 * math.sin(theta)
        wing_rot = -0.22 * fold
        wing_sy = 0.78 - 0.04 * math.sin(theta)
        body_dy = 4.0 + 1.5 * math.sin(theta)
        body_dx = -1.5 * fold
        body_sx = 1.03 + 0.015 * math.cos(theta)
        body_sy = 0.94 - 0.015 * math.cos(theta)
        ant_dx = -2.5 * fold + 1.5 * math.sin(theta)
        ant_dy = 3.5 * fold
        furnace_glow = 0.16 + 0.18 * (0.5 + 0.5 * math.sin(theta))

    # Inverse warp centered around thorax anchor
    cx, cy = 0.50 * w, 0.58 * h
    dx = (xs - cx) / body_sx + cx - body_dx
    dy = (ys - cy) / body_sy + cy - body_dy
    src_x = xs + (dx - xs) * upper_body
    src_y = ys + (dy - ys) * upper_body

    # Wing hinge rotation around shoulder joint
    wx, wy = 0.45 * w, 0.43 * h
    rx = xs - wx
    ry = (ys - wy) / max(0.65, wing_sy)
    ca, sa = math.cos(-wing_rot), math.sin(-wing_rot)
    rot_x = wx + rx * ca - ry * sa
    rot_y = wy + rx * sa + ry * ca
    src_x = src_x * (1.0 - wing) + rot_x * wing
    src_y = src_y * (1.0 - wing) + rot_y * wing

    # Antenna secondary motion
    src_x -= ant_dx * antenna
    src_y -= ant_dy * antenna

    out = sample_premul_bilinear(base, src_x, src_y)
    out = add_glow(out, u, v, 0.54, 0.30, 0.18, 0.14, (1.0, 0.66, 0.18), furnace_glow)
    out = add_glow(out, u, v, 0.72, 0.18, 0.12, 0.10, (1.0, 0.78, 0.28), ant_glow)
    out = add_glow(out, u, v, 0.32, 0.32, 0.22, 0.18, (1.0, 0.62, 0.22), wing_glow)
    return out


def render_mortar_frame(base: np.ndarray, clip: str, idx: int, total: int) -> np.ndarray:
    h, w, _ = base.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xs / float(w)
    v = ys / float(h)
    theta = (idx / float(total)) * math.tau
    half = math.sin((idx / float(total)) * math.pi)

    # Trunnion / barrel region vs grounded wheel base vs hanging bells & red ribbons
    carriage_ground = smoothstep(0.67, 0.80, v)
    barrel = 1.0 - carriage_ground
    tassel = (
        (smoothstep(0.38, 0.18, u) * smoothstep(0.28, 0.42, v) * (1.0 - smoothstep(0.68, 0.78, v)))
        + (smoothstep(0.32, 0.44, u) * (1.0 - smoothstep(0.48, 0.58, u)) * smoothstep(0.50, 0.58, v) * (1.0 - smoothstep(0.68, 0.76, v)))
        + (smoothstep(0.66, 0.76, u) * smoothstep(0.46, 0.56, v) * (1.0 - smoothstep(0.68, 0.76, v)))
    )
    tassel = np.clip(tassel, 0.0, 1.0)

    barrel_rot = 0.0
    kick_dist = 0.0
    base_dx = 0.0
    base_sy = 1.0
    tassel_dx = 0.0
    tassel_dy = 0.0
    muzzle_glow = 0.0
    jade_glow = 0.0

    if clip == "idle":
        barrel_rot = 0.028 * math.sin(theta)
        tassel_dx = 3.2 * math.sin(theta - 0.9)
        tassel_dy = 1.4 * math.cos(theta - 0.5)
        muzzle_glow = 0.07 + 0.05 * math.sin(theta)
        jade_glow = 0.06 + 0.05 * math.cos(theta)
    elif clip == "action":
        # Heavy triple-barrel kick along barrel axis (~ -34 deg) + double salvo echo
        kicks = [0.0, 11.5, 7.5, 2.5, 0.5, 7.0, 3.5, 0.5][idx]
        rots = [0.035, -0.095, -0.055, -0.015, 0.025, -0.065, -0.025, 0.015][idx]
        kick_dist = kicks
        barrel_rot = rots
        base_dx = -0.35 * kicks
        base_sy = 1.0 - 0.035 * (kicks / 11.5)
        tassel_dx = [-2.0, -9.0, 4.5, 6.0, -1.0, -7.0, 3.5, 2.0][idx]
        tassel_dy = [0.5, -2.5, 2.0, 2.5, 0.0, -1.8, 1.5, 0.5][idx]
        muzzle_glow = [0.10, 0.48, 0.30, 0.12, 0.14, 0.40, 0.22, 0.08][idx]
        jade_glow = [0.08, 0.22, 0.18, 0.10, 0.10, 0.20, 0.14, 0.06][idx]
    elif clip == "skill":
        # Nine-heaven thunder salvo: barrels pitch up, rapid dual recoil cadence, surging jade lightning
        barrel_rot = -0.105 + 0.045 * math.sin(2.0 * theta)
        kick_dist = 8.5 * max(0.0, math.sin(2.0 * theta))
        base_dx = -0.32 * kick_dist
        base_sy = 1.0 - 0.03 * (kick_dist / 8.5)
        tassel_dx = 7.5 * math.sin(theta * 2.0 - 0.7)
        tassel_dy = -3.0 * half + 2.0 * math.cos(theta * 2.0)
        muzzle_glow = 0.24 + 0.28 * abs(math.sin(2.0 * theta))
        jade_glow = 0.20 + 0.20 * abs(math.cos(theta))

    # Barrel pivot around trunnion
    px, py = 0.44 * w, 0.54 * h
    axis_x, axis_y = -0.82, 0.57  # kickback down-left along barrel bore
    bx_s = xs - kick_dist * axis_x
    by_s = ys - kick_dist * axis_y
    rx = bx_s - px
    ry = by_s - py
    ca, sa = math.cos(-barrel_rot), math.sin(-barrel_rot)
    rot_x = px + rx * ca - ry * sa
    rot_y = py + rx * sa + ry * ca

    # Ground carriage brace anchored at wheels bottom ANCHOR_Y
    gx = xs - base_dx
    gy = ANCHOR_Y - (ANCHOR_Y - ys) / max(0.85, base_sy)

    src_x = gx * carriage_ground + rot_x * barrel
    src_y = gy * carriage_ground + rot_y * barrel

    # Secondary ribbon/bell lag
    src_x -= tassel_dx * tassel
    src_y -= tassel_dy * tassel

    out = sample_premul_bilinear(base, src_x, src_y)
    out = add_glow(out, u, v, 0.73, 0.22, 0.17, 0.14, (1.0, 0.70, 0.22), muzzle_glow)
    out = add_glow(out, u, v, 0.45, 0.36, 0.22, 0.22, (0.58, 0.94, 0.78), jade_glow)
    return out


def build_actor(actor: str) -> dict:
    src_path = ART_SOURCES[actor]
    if not src_path.exists():
        raise FileNotFoundError(f"Missing master art: {src_path}")
    master = Image.open(src_path).convert("RGBA")
    TMP_DIR.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src_path, TMP_DIR / f"{actor}-master.png")

    # Save tight portrait for almanac/card (matching ~390px tall portraits)
    tight = crop_tight_rgba(master)
    p_scale = PORTRAIT_HEIGHT / float(tight.height)
    portrait = resize_premul(tight, max(1, round(tight.width * p_scale)), PORTRAIT_HEIGHT)
    portrait.save(SPRITES_DIR / f"{actor}.png")

    base = prepare_canvas_sprite(master)
    clips_order = ["idle", "action", "skill", "reload"] if actor == "ultimate-ember" else ["idle", "action", "skill"]
    renderer = render_ember_frame if actor == "ultimate-ember" else render_mortar_frame
    cols = 8
    rows = len(clips_order)
    sheet = Image.new("RGBA", (CELL_W * cols, CELL_H * rows), (0, 0, 0, 0))
    clips_meta = {}
    for row, clip in enumerate(clips_order):
        frames_meta = []
        for col in range(cols):
            arr = renderer(base, clip, col, cols)
            frame_img = Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0).round().astype(np.uint8), "RGBA")
            sheet.paste(frame_img, (col * CELL_W, row * CELL_H))
            frames_meta.append({
                "rect": [col * CELL_W, row * CELL_H, CELL_W, CELL_H],
                "anchor": [ANCHOR_X, ANCHOR_Y],
            })
        clips_meta[clip] = frames_meta

    ANIM_DIR.mkdir(parents=True, exist_ok=True)
    pose_rel = f"assets/sprites/animation/{actor}-poses.png"
    sheet.save(ROOT / pose_rel)
    print(f"Prepared {actor}: portrait={portrait.size}, poses={sheet.size}, clips={clips_order}")
    return {
        "file": pose_rel,
        "body_px": BODY_PX,
        "facing": "right",
        "clips": clips_meta,
    }


def main() -> None:
    catalog = json.loads(FRAMES_PATH.read_text(encoding="utf-8"))
    for actor in ("ultimate-ember", "ultimate-mortar"):
        catalog[actor] = build_actor(actor)
    FRAMES_PATH.write_text(
        json.dumps(catalog, indent="\t", ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print("Updated actor_frames.json; baking 32-frame DIS motion atlases...")
    subprocess.run(
        [
            sys.executable,
            str(ROOT / "tools" / "bake_motion_frames.py"),
            "--actor",
            "ultimate-ember",
            "--actor",
            "ultimate-mortar",
        ],
        check=True,
    )
    print("Refreshing mobile motion catalog...")
    subprocess.run([sys.executable, str(ROOT / "tools" / "prepare_mobile_motion.py")], check=True)
    motion = json.loads((ROOT / "data" / "actor_motion.json").read_text(encoding="utf-8"))
    for actor in ("ultimate-ember", "ultimate-mortar"):
        info = motion[actor]
        atlas_path = ROOT / info["file"]
        im = Image.open(atlas_path)
        clip_counts = {c: len(v) for c, v in info["clips"].items()}
        print(f"Motion atlas {actor}: {im.size}, file={atlas_path}, clips={clip_counts}")


if __name__ == "__main__":
    main()
