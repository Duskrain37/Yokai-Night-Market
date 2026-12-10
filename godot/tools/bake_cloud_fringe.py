"""Bake the platform fringe with a fixed attachment and a swaying lower edge."""

import math
from pathlib import Path

from PIL import Image

ART = Path(__file__).resolve().parents[1] / "assets/scenery"
FRAME = (416, 72)
COUNT = 32


def main():
    source = Image.open(ART / "cloud-platform.png").convert("RGBA")
    w, h = FRAME
    fringe = source.crop((0, round(source.height * .665), source.width, source.height))
    fringe = fringe.resize(FRAME, Image.Resampling.LANCZOS)
    atlas = Image.new("RGBA", (w * 8, h * 4))
    columns = [0, 48, 128, 232, 328, 384, w]
    for frame in range(COUNT):
        phase = frame * math.tau / COUNT
        def point(x, y):
            t = y / h
            wind = math.sin(phase + x * .012)
            twist = math.sin(2 * phase + x * .019)
            return x + t**1.8 * (wind * 3.1 + twist * .75), y + t**1.6 * twist * 1.2
        mesh = []
        for x0, x1 in zip(columns, columns[1:]):
            for y0 in range(0, h, 6):
                y1 = min(y0 + 6, h)
                contour = [point(x, y) for x, y in [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]]
                mesh.append(((x0, y0, x1, y1), tuple(axis for p in contour for axis in p)))
        image = fringe.transform(FRAME, Image.Transform.MESH, mesh, Image.Resampling.BICUBIC)
        atlas.paste(image, (w * (frame % 8), h * (frame // 8)))
    atlas.save(ART / "cloud-platform-fringe.webp", lossless=True, method=5)


if __name__ == "__main__":
    main()
