#!/usr/bin/env python3
"""Make the rim of an action button in use from the Design Studio's Antique Brass trim, polished.

Run from the repository root; needs Pillow. The trims themselves are the Design Studio's and are not touched.
"""
import struct
from pathlib import Path

from PIL import Image

MEDIA = Path('!!!TwichUI/media')

def write_tga(image, path):
    image = image.convert('RGBA')
    width, height = image.size
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    path.write_bytes(header + image.tobytes('raw', 'BGRA'))


def lit(rim):
    """The brass rim polished to the palette's aged brass, antique gold and ivory: what marks a button in use on any look."""
    ramp = ((0, (0x2A, 0x1E, 0x10)), (60, (0x8E, 0x74, 0x50)), (110, (0xC3, 0xA1, 0x6A)), (255, (0xEA, 0xE3, 0xD5)))
    out = rim.copy()
    pixels = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = pixels[x, y]
            light = max(r, g, b)
            for (low, dark), (high, bright) in zip(ramp, ramp[1:]):
                if light <= high:
                    part = (light - low) / (high - low)
                    pixels[x, y] = (*(round(d + (c - d) * part) for d, c in zip(dark, bright)), a)
                    break
    return out


for suffix in ('', '_32'):
    folder = MEDIA / 'design-v1/Gameplay'
    write_tga(lit(Image.open(folder / f'icon_socket_antique_brass{suffix}.tga').convert('RGBA')), folder / f'icon_socket_active{suffix}.tga')
