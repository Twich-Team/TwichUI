#!/usr/bin/env python3
"""Derive the R3 fitted left slice: the health and power wells run up to the socket diamond.

Right of the diamond's center, every pixel outside the diamond becomes the center slice's first column, so the two rails
reach the socket with the same trim as the rest of the well. The socket is drawn above and clips the fills."""
from pathlib import Path

from PIL import Image

HOUSING = Path(__file__).resolve().parents[1] / "TwichUI_TestLab/media/HeartForge/r3/housing"
left = Image.open(HOUSING / "vitals-left.tga").convert("RGBA")
center = Image.open(HOUSING / "vitals-center.tga").convert("RGBA")
for py in range(left.height):
    y = (py + 0.5) * 56 / left.height
    for px in range(left.width):
        x = (px + 0.5) * 72 / left.width
        # 23.8, a little inside the socket's 24.5 radius, so no seam shows between the two.
        if x > 36 and abs(x - 36) + abs(y - 28) > 23.8:
            left.putpixel((px, py), center.getpixel((0, py)))

source = (HOUSING / "vitals-left.tga").read_bytes()
bottom_up = not source[17] & 0x20
rows = left.transpose(Image.FLIP_TOP_BOTTOM) if bottom_up else left
r, g, b, a = rows.split()
pixels = Image.merge("RGBA", (b, g, r, a)).tobytes()
(HOUSING / "vitals-left-fit.tga").write_bytes(source[:18] + pixels)
