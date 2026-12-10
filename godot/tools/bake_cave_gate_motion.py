"""Bake the independent stone-gate panel and closing impact to 32-frame atlases."""

from math import cos, pi, sin
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter


ART = Path(__file__).resolve().parents[1] / "assets" / "scenery" / "shore"
FRAMES = 32
ATLAS_COLUMNS = 8
PANEL_FRAME = (208, 320)
IMPACT_FRAME = (256, 128)


def bake_atlas(name, frame_size, draw_frame):
    width, height = frame_size
    atlas = Image.new("RGBA", (width * ATLAS_COLUMNS, height * (FRAMES // ATLAS_COLUMNS)))
    for index in range(FRAMES):
        pose = draw_frame(index / (FRAMES - 1))
        atlas.alpha_composite(pose, (index % ATLAS_COLUMNS * width, index // ATLAS_COLUMNS * height))
    atlas.save(ART / f"{name}.webp", lossless=True, method=6)


def panel_pose(source, drop):
    frame = Image.new("RGBA", PANEL_FRAME)
    width, height = 120, 176
    foot_x, foot_y = PANEL_FRAME[0] // 2, round(318 - 116 * (1 - drop))
    # The closing guide compresses the last traces of slack and the panel settles into the groove.
    settle = sin(drop * pi) * (1 - drop) * 2.4
    panel = source.resize((width, height), Image.Resampling.LANCZOS)
    panel = ImageEnhance.Brightness(panel).enhance(.79 + .18 * drop)
    panel = panel.rotate(settle, Image.Resampling.BICUBIC, expand=True)
    frame.alpha_composite(panel, (foot_x - panel.width // 2, foot_y - panel.height))
    light = Image.new("RGBA", PANEL_FRAME)
    draw = ImageDraw.Draw(light)
    pin_y = foot_y - 138
    draw.line((foot_x + 45, 18, foot_x + 44, pin_y), fill=(101, 85, 59, 161), width=2)
    draw.ellipse((foot_x + 40, pin_y - 4, foot_x + 48, pin_y + 4), fill=(154, 125, 76, 205))
    if drop > .72:
        lock = (drop - .72) / .28
        draw.line((foot_x - 44, foot_y - 3, foot_x + 38, foot_y - 48),
                  fill=(206, 168, 105, round(145 * lock)), width=2)
    frame.alpha_composite(light)
    return frame


def impact_pose(progress):
    frame = Image.new("RGBA", IMPACT_FRAME)
    draw = ImageDraw.Draw(frame)
    x, y = IMPACT_FRAME[0] // 2, IMPACT_FRAME[1] // 2
    decay = (1 - progress) ** 1.55
    radius_x, radius_y = 43 + progress * 76, 15 + progress * 31
    draw.arc((x-radius_x, y-radius_y, x+radius_x, y+radius_y), 0, 360,
             fill=(213, 181, 129, round(187 * decay)), width=3)
    for i in range(13):
        angle = i * 2 * pi / 13
        distance = 23 + progress * (65 + 5 * i)
        px = x + cos(angle) * distance * .76
        py = y + sin(angle) * distance * .27 - sin(progress * pi) * (15 + i % 3 * 5)
        radius = 2 + i % 4 + progress * 3
        draw.ellipse((px-radius, py-radius, px+radius, py+radius),
                     fill=(178 + i % 3 * 11, 147, 105, round((133 + i % 4 * 17) * decay)))
    mist = frame.filter(ImageFilter.GaussianBlur(3.4))
    mist.alpha_composite(frame)
    return mist


def main():
    with Image.open(ART / "cave-gate-grille.webp") as image:
        source = image.convert("RGBA")
        bake_atlas("cave-gate-motion", PANEL_FRAME, lambda drop: panel_pose(source, drop))
    bake_atlas("cave-gate-impact", IMPACT_FRAME, impact_pose)


if __name__ == "__main__":
    main()
