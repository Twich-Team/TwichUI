#!/usr/bin/env python3
"""Derive the R3 fitted end slices: the health and power wells run into the socket diamond and the gem bezel.

Each well keeps the center slice's own rows up to a clean boundary. Left: the socket, drawn above, clips the fills.
Right: a straight line parallel to the cap's outer chevron, stopped by the gem bezel. The kit files stay in the Test Lab as the R3 control; the fitted slices ship in the core."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
HOUSING = ROOT / "TwichUI_TestLab/media/HeartForge/r3/housing"
SHIPPED = ROOT / "!!!TwichUI/media/vitals"
left = Image.open(HOUSING / "vitals-left.tga").convert("RGBA")
center = Image.open(SHIPPED / "housing/vitals-center.tga").convert("RGBA")
for py in range(left.height):
    y = (py + 0.5) * 56 / left.height
    for px in range(left.width):
        x = (px + 0.5) * 72 / left.width
        # 23.8, a little inside the socket's 24.5 radius, so no seam shows between the two.
        if x > 36 and abs(x - 36) + abs(y - 28) > 23.8:
            left.putpixel((px, py), center.getpixel((0, py)))

def save(image, name):
    """Write beside the kit slice with the same header and row order."""
    source = (HOUSING / (name + ".tga")).read_bytes()
    bottom_up = not source[17] & 0x20
    rows = image.transpose(Image.FLIP_TOP_BOTTOM) if bottom_up else image
    r, g, b, a = rows.split()
    (SHIPPED / "housing" / (name + "-fit.tga")).write_bytes(source[:18] + Image.merge("RGBA", (b, g, r, a)).tobytes())


save(left, "vitals-left")

right = Image.open(HOUSING / "vitals-right.tga").convert("RGBA")
kit = right.copy()
STEPS = (0.125, 0.375, 0.625, 0.875)
for py in range(right.height):
    for px in range(right.width):
        original = kit.getpixel((px, py))
        # Averaged over sub-pixel samples, so the slanted cuts are not stair-stepped.
        samples = []
        for sy in STEPS:
            y = (py + sy) * 56 / right.height
            # The cut runs at the same slant as a full fill's leading edge, so every row fills together and 99% leaves an
            # even sliver open. It stays inside the cap's outer edge, from (329, 4) to (343.75, 28).
            boundary = min(313.8 + 28 - abs(y - 28), 332)
            for sx in STEPS:
                x = 320 + (px + sx) * 24 / right.width
                # Only the two wells and their inner shadows change, and never the gem bezel.
                if not 8.5 < y < 47.5 or abs(x - 332) + abs(y - 28) <= 9.6:
                    samples.append(original)
                elif x < boundary:
                    samples.append(center.getpixel((center.width - 1, py)))
                else:
                    # The cut is edged with the well's own top rail, turned along the slant, so it reads as one frame.
                    depth = (x - boundary) * 0.707
                    inside = x < 328.5 + 0.615 * (24 - abs(y - 28))
                    if depth < 4 and inside:
                        row = int((9 - depth) * center.height / 56)
                        samples.append(center.getpixel((center.width - 1, row)))
                    else:
                        samples.append(original)
        alpha = sum(c[3] for c in samples)
        if alpha:
            color = tuple(round(sum(c[i] * c[3] for c in samples) / alpha) for i in range(3))
        else:
            color = original[:3]
        right.putpixel((px, py), color + (round(alpha / len(samples)),))
save(right, "vitals-right")

# The rogue's hood edge and dagger, lifted a little. Dark pixels (the face) stay as they are.
SIGILS = HOUSING.parent / "sigils"
rogue = Image.open(SIGILS / "rogue.tga").convert("RGBA")
for py in range(rogue.height):
    for px in range(rogue.width):
        r, g, b, a = rogue.getpixel((px, py))
        light = 0.299 * r + 0.587 * g + 0.114 * b
        t = min(max((light - 30) / 50, 0), 1)
        gain = 1 + 0.4 * t * t * (3 - 2 * t)
        rogue.putpixel((px, py), (min(round(r * gain), 255), min(round(g * gain), 255), min(round(b * gain), 255), a))
source = (SIGILS / "rogue.tga").read_bytes()
rows = rogue if source[17] & 0x20 else rogue.transpose(Image.FLIP_TOP_BOTTOM)
r, g, b, a = rows.split()
(SHIPPED / "sigils/rogue-lift.tga").write_bytes(source[:18] + Image.merge("RGBA", (b, g, r, a)).tobytes())
