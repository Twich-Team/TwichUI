#!/usr/bin/env python3
"""Build the two aligned, alpha-only atlases for the Illuminated Metal."""
import math
from pathlib import Path
import tempfile

from PIL import Image, ImageChops

import encode_blp


ROOT = Path(__file__).resolve().parents[1]
MEDIA = Path("!!!TwichUI/media/Spellcraft/Highlights")
CELL, GRID, CANVAS = 64, 8, 1.42
HALF, RADIUS = .481, .094
CORNER = HALF - RADIUS
ARC = math.pi * RADIUS / 2
QUADRANT = 2 * CORNER + ARC


def bevel(x, y):
    """Arc-length phase and signed distance from the centerline of the bevel."""
    ax, ay = abs(x), abs(y)
    if ax <= CORNER:
        along, across = ax, ay - HALF
    elif ay <= CORNER:
        along, across = QUADRANT - ay, ax - HALF
    else:
        dx, dy = ax - CORNER, ay - CORNER
        along, across = CORNER + RADIUS * math.atan2(dx, dy), math.hypot(dx, dy) - RADIUS
    if y < 0:
        along = 2 * QUADRANT - along if x >= 0 else 2 * QUADRANT + along
    elif x < 0:
        along = 4 * QUADRANT - along
    return along / (4 * QUADRANT), across


def band(value, center, width):
    return math.exp(-((value - center) / width) ** 2)


def smoothstep(low, high, value):
    t = max(0, min(1, (value - low) / (high - low)))
    return t * t * (3 - 2 * t)


def alpha(behind, distance, phase):
    # Feather both ends to zero before the phase wraps. The shoulder and
    # filament melt into the same wake over the following length of bevel.
    tip = smoothstep(-.22, -.09, behind)
    tail = 1 - smoothstep(.32, .69, behind)
    head = band(behind, .018, .137 if behind >= .018 else .071)
    sweep = band(behind, .151, .216 if behind >= .151 else .107)
    angle = phase * math.tau
    ripple = math.sin(behind * 23 + .36 * math.sin(3 * angle))
    grain = .94 + .04 * math.sin(7 * angle + .37 * math.sin(3 * angle)) + .02 * math.sin(11 * angle)
    hot = .92 * head * band(distance, .003 + .004 * ripple, .019)
    molten = .54 * sweep * band(distance, .013 + .006 * ripple, .028)
    filament = .26 * sweep * band(distance, .037 + .010 * ripple, .013)
    ribbon = tip * tail * grain * (1 - (1 - hot) * (1 - molten) * (1 - filament))

    # Diffuse spill stays outside the icon, even where it rounds a corner.
    wake = band(behind, .148, .284 if behind >= .148 else .114)
    outer = wake * band(distance, .048 + .011 * ripple, .056)
    feather = smoothstep(-.026, .039, distance) * (1 - smoothstep(.121, .174, distance))
    return ribbon, tip * tail * feather * (.86 * outer + .19 * head * band(distance, .035, .042))


def atlases():
    side = CELL * GRID
    ribbon, wake = (Image.new("L", (side, side)) for _ in range(2))
    # Four subpixel samples preserve the head and filaments at small sizes.
    positions = [
        [bevel(((x + sx) / CELL - .5) * CANVAS, (.5 - (y + sy) / CELL) * CANVAS)
         for sx, sy in ((.25, .25), (.75, .25), (.25, .75), (.75, .75))]
        for y in range(CELL) for x in range(CELL)
    ]
    for frame in range(GRID * GRID):
        levels = [bytearray(), bytearray()]
        for index, samples in enumerate(positions):
            x, y = index % CELL, index // CELL
            guard = min(1, x / 2, y / 2, (CELL - 1 - x) / 2, (CELL - 1 - y) / 2)
            a = b = 0
            for phase, distance in samples:
                behind = (frame / (GRID * GRID) - phase + .25) % 1 - .25
                hot, soft = alpha(behind, distance, phase)
                a += hot
                b += soft
            levels[0].append(round(a * guard * 255 / 4))
            levels[1].append(round(b * guard * 255 / 4))
        origin = frame % GRID * CELL, frame // GRID * CELL
        for sheet, data in zip((ribbon, wake), levels):
            sheet.paste(Image.frombytes("L", (CELL, CELL), bytes(data)), origin)
    return {"ribbon": ribbon, "wake": wake}


def main():
    source = ROOT / "assets/originals" / MEDIA
    runtime = ROOT / MEDIA
    source.mkdir(parents=True, exist_ok=True)
    runtime.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        lib = encode_blp.library(tmp)
        for name, alpha_channel in atlases().items():
            master, target = source / f"metal_{name}.png", runtime / f"metal_{name}.blp"
            image = Image.new("RGBA", alpha_channel.size, "white")
            image.putalpha(alpha_channel)
            image.save(master)
            encode_blp.encode(lib, master, target)
            decoded = Image.open(target).convert("RGBA").getchannel("A")
            histogram = ImageChops.difference(alpha_channel, decoded).histogram()
            assert sum(i * count for i, count in enumerate(histogram)) / (CELL * GRID) ** 2 < 3
            print(f"{target.relative_to(ROOT)} ({target.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
