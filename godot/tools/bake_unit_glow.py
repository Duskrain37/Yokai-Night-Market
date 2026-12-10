"""Compose the four translucent battle glow rings without changing their falloff."""

from pathlib import Path

import numpy as np
from PIL import Image


SIDE = 64
ATLAS_COLUMNS = 16
RADIUS = 30.0


def main():
    coords = (np.arange(SIDE) + .5 - SIDE * .5) / RADIUS
    y, x = np.meshgrid(coords, coords, indexing="ij")
    distance = np.hypot(x, y)
    transmission = []
    for layer in range(4):
        step = layer / 4
        edge = 1 - step * .62
        coverage = np.clip((edge - distance) * RADIUS + .5, 0, 1)
        transmission.append(coverage * (.14 + step * .12))
    atlas = np.full((SIDE * ATLAS_COLUMNS, SIDE * ATLAS_COLUMNS, 4), 255, dtype=np.uint8)
    for alpha in range(256):
        opacity = 1 - np.prod([1 - mask * (alpha / 255) for mask in transmission], axis=0)
        y, x = (alpha // ATLAS_COLUMNS) * SIDE, (alpha % ATLAS_COLUMNS) * SIDE
        atlas[y:y + SIDE, x:x + SIDE, 3] = np.rint(opacity * 255)
    out = Path(__file__).resolve().parent.parent / "assets/sprites/animation/unit-glow.webp"
    Image.fromarray(atlas).save(out, lossless=True, method=6)


if __name__ == "__main__":
    main()
