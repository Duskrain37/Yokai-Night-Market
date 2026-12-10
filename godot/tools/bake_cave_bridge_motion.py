"""Bake the cave bridge's two independent transitions with its existing painted deck and splinters."""

from math import sin, pi

from PIL import Image, ImageDraw

from bake_cave_gate_motion import ART, bake_atlas


FRAME = (208, 152)
ANCHOR = (104, 82)
BRIDGE_WIDTH = 145


def ease(value):
    t = min(1.0, max(0.0, value))
    return t * t * (3.0 - 2.0 * t)


def with_opacity(image, opacity):
    altered = image.copy()
    altered.putalpha(image.getchannel("A").point(lambda alpha: round(alpha * opacity)))
    return altered


def dust(frame, origin, strength):
    draw = ImageDraw.Draw(frame)
    for i in range(5):
        r = 1.2 + i % 2
        x = origin[0] + (i - 2) * 7
        y = origin[1] - abs(i - 2) * 3
        draw.ellipse((x-r, y-r, x+r, y+r), fill=(127, 108, 79, round(98 * strength)))


def collapse_pose(deck, splinter, elapsed):
    frame = Image.new("RGBA", FRAME)
    x, y = ANCHOR
    width, height = deck.size
    if elapsed == 0.0:
        frame.alpha_composite(deck, (x - width // 2, y - height))
        return frame
    fall = ease(elapsed)
    for side, lo, hi in [(-1,0,width//2), (1,width//2,width)]:
        slab = deck.crop((lo, 0, hi, height))
        slab = slab.rotate(side * fall * 31, Image.Resampling.BICUBIC, expand=True)
        slab = with_opacity(slab, 1.0 - ease((elapsed - .40) / .6))
        center = x - width // 2 + (lo + hi) / 2
        frame.alpha_composite(slab, (round(center - slab.width / 2 + side * 17 * fall),
                                    round(y - height / 2 - slab.height / 2 + 45.0 * elapsed ** 2)))
    for i in range(7):
        chip = splinter.resize((11+i%3*4, 6+i%3*2), Image.Resampling.LANCZOS)
        chip = chip.rotate((i-3)*118.0*elapsed, Image.Resampling.BICUBIC, expand=True)
        chip = with_opacity(chip, 1.0 - elapsed)
        dx = (i-3) * (7.0 + 18.0*elapsed)
        dy = (i%3 - 2) * 10 + 46 * elapsed * elapsed - sin(elapsed*pi) * (12+i*2)
        frame.alpha_composite(chip, (round(x+dx-chip.width/2), round(y+dy-chip.height/2)))
    dust(frame, (x, y - 6), sin(elapsed*pi) * .85)
    return frame


def repair_pose(deck, elapsed):
    frame = Image.new("RGBA", FRAME)
    x, y = ANCHOR
    width, height = deck.size
    if elapsed == 1.0:
        frame.alpha_composite(deck, (x - width // 2, y - height))
        return frame
    for i in range(4):
        lo, hi = round(width*i/4), round(width*(i+1)/4)
        board_t = ease((elapsed - .072*i) / .78)
        section = deck.crop((lo, 0, hi, height))
        if board_t == 0.0:
            continue
        section = with_opacity(section, ease(board_t * 2.4))
        dx = (1.0-board_t) * (17 + i*5)
        dy = (1.0-board_t) * (-13.0-i*1.5)
        at = (round(x - width//2 + lo + dx), round(y - height + dy))
        frame.alpha_composite(section, at)
        dust(frame, (at[0]+(hi-lo)//2, y), sin(board_t*pi) * board_t * .51)
    dust(frame, (x, y + 4), .49 * sin(elapsed*pi) ** .7)
    return frame


def main():
    with Image.open(ART / "cave-deck.webp") as source:
        height = round(BRIDGE_WIDTH * source.height / source.width * .53)
        deck = source.convert("RGBA").resize((BRIDGE_WIDTH, height), Image.Resampling.LANCZOS)
    with Image.open(ART / "cave-splinter.webp") as source:
        chip = source.convert("RGBA")
    bake_atlas("cave-bridge-break", FRAME, lambda time: collapse_pose(deck, chip, time))
    bake_atlas("cave-bridge-repair", FRAME, lambda time: repair_pose(deck, time))


if __name__ == "__main__":
    main()
