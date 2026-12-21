#!/usr/bin/env python3
"""Generate the color editor's four technical, straight-alpha TGA textures."""
import colorsys
import struct
from pathlib import Path

ROOT = Path('!!!TwichUI/media/design-v1/Controls')


def write_tga(name, width, height, sample):
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    pixels = bytearray()
    for y in range(height):
        for x in range(width):
            red, green, blue, alpha = sample(x, y)
            pixels.extend((blue, green, red, alpha))
    (ROOT / (name + '.tga')).write_bytes(header + pixels)


# White at full opacity on the left, transparent white on the right. Reverse U
# coordinates and tint with the selected RGB for the opacity slider.
write_tga('color_white_ramp', 256, 16, lambda x, y: (255, 255, 255, 255 - x))
# Top row transparent, bottom row opaque black; composited above the white ramp.
write_tga('color_black_ramp', 16, 256, lambda x, y: (0, 0, 0, y))
# One full HSV hue revolution from the top to the bottom, including both red ends.
write_tga('color_hue', 16, 256, lambda x, y: (*[round(v * 255) for v in colorsys.hsv_to_rgb(y / 255, 1, 1)], 255))
# Two checks in each direction. The factory sets U/V repeats from the actual
# widget dimensions, keeping the period constant in both axes at any aspect.
write_tga('color_checker', 16, 16, lambda x, y: (169, 170, 171, 255) if (x // 8 + y // 8) % 2 == 0 else (100, 103, 105, 255))
