"""Remove the alpha haze behind the signed Baghest sprites, without repainting them."""

import argparse
import hashlib
from collections import deque
from pathlib import Path

from PIL import Image


CANONICAL_SHA256 = "548aeef929132c061d9e91aeafb390a2281368d900c718f35cc0bfbcd9df230d"
CELL = 256
EDGE_NEIGHBOURS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def dematte(cell):
    # The artefact is a rectangular veil with alpha below 48. Flood only
    # from the outside; keep translucent detail enclosed by the silhouette.
    pixels = cell.load()
    seen = bytearray(CELL * CELL)
    pending = deque()

    def visit(x, y):
        index = y * CELL + x
        if not seen[index] and pixels[x, y][3] <= 48:
            seen[index] = 1
            pending.append((x, y))

    for i in range(CELL):
        visit(i, 0)
        visit(i, CELL - 1)
        visit(0, i)
        visit(CELL - 1, i)

    while pending:
        x, y = pending.popleft()
        # Red strands at the soft silhouette edge are not neutral haze.
        r, g, b, a = pixels[x, y]
        if a and r - g <= 34 and r - b <= 34:
            pixels[x, y] = (r, g, b, 0)
        for dx, dy in EDGE_NEIGHBOURS:
            nx, ny = x + dx, y + dy
            if 0 <= nx < CELL and 0 <= ny < CELL:
                visit(nx, ny)
    return cell


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    if args.source.resolve() == args.destination.resolve():
        parser.error("the canonical source must not be overwritten")
    if hashlib.sha256(args.source.read_bytes()).hexdigest() != CANONICAL_SHA256:
        parser.error("source checksum does not match the signed Baghest atlas")
    with Image.open(args.source) as image:
        atlas = image.convert("RGBA")
    if atlas.size != (4 * CELL, 2 * CELL):
        parser.error("expected eight 256 px cels in a 4 x 2 atlas")
    for direction in range(8):
        x, y = direction % 4 * CELL, direction // 4 * CELL
        cell = atlas.crop((x, y, x + CELL, y + CELL))
        atlas.paste(dematte(cell), (x, y))
    atlas.save(args.destination, format="PNG", optimize=True)
    print(hashlib.sha256(args.destination.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()