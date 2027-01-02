#!/usr/bin/env python3
"""Centres each map icon in the round pin backing (media/npcs/marker-ring).

A picture centred by its bounding box can sit visibly off inside a disc, so each shipped icon is moved until the middle of
its outline is in the middle of the texture. Run after adding or re-cutting an icon; running it again
changes nothing. Masters in assets/originals/ are never touched.
"""
import glob
import os

from PIL import Image

DIR = os.path.join(os.path.dirname(__file__), "..", "!!!TwichUI", "media", "npcs")
SKIP = ("marker-", "map-stack", "menu-")   # the backing, the stack marker and the menu glyphs are not pins


def opaque_corners(image):
    alpha = image.getchannel("A").load()
    width, height = image.size
    return [(x + dx, y + dy) for y in range(height) for x in range(width) if alpha[x, y] > 96
            for dx in (0, 1) for dy in (0, 1)]


def optical_centre(points):
    """The middle of the picture's outline: the area centroid of the convex hull round its opaque pixels. It weighs what
    the eye sees as the shape (a shield beside a sword, a curved blade), not how far its longest tip reaches."""
    points = sorted(set(points))

    def turn(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    def chain(ordered):
        hull = []
        for p in ordered:
            while len(hull) > 1 and turn(hull[-2], hull[-1], p) <= 0:
                hull.pop()
            hull.append(p)
        return hull[:-1]

    hull = chain(points) + chain(points[::-1])
    area = x = y = 0
    for i in range(len(hull)):
        (x0, y0), (x1, y1) = hull[i - 1], hull[i]
        cross = x0 * y1 - x1 * y0
        area += cross
        x += (x0 + x1) * cross
        y += (y0 + y1) * cross
    return x / (3 * area), y / (3 * area)


def centre(path):
    image = Image.open(path).convert("RGBA")
    points = opaque_corners(image)
    x, y = optical_centre(points)
    dx, dy = round(image.width / 2 - x), round(image.height / 2 - y)
    # never move a picture over the edge of its texture
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    dx = max(-min(xs), min(image.width - max(xs), dx))
    dy = max(-min(ys), min(image.height - max(ys), dy))
    if not dx and not dy:
        return False
    moved = Image.new("RGBA", image.size, (0, 0, 0, 0))
    moved.paste(image, (dx, dy))
    moved.save(path)
    return True


def main():
    moved = [os.path.basename(path) for path in sorted(glob.glob(os.path.join(DIR, "*.tga")))
             if not os.path.basename(path).startswith(SKIP) and centre(path)]
    print("moved %d: %s" % (len(moved), ", ".join(moved)))


if __name__ == "__main__":
    main()
