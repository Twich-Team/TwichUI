#!/usr/bin/env python3
"""Generate scale-filtered copies and the transparent status-bar edge from supplied artwork.

Run from the repository root with Pillow. The original TGA files are unchanged.
"""
import struct
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path('!!!TwichUI/media/design-v1')


def write_tga(image, path):
    image = image.convert('RGBA')
    width, height = image.size
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    path.write_bytes(header + image.tobytes('raw', 'BGRA'))


# Premultiplied alpha before Lanczos downsampling prevents dark fringes. These are the same
# engravings, thickness and silhouette as the owner-supplied sources.
for source in sorted((ROOT / 'Loading').glob('*.tga')) + sorted((ROOT / 'Gameplay').glob('icon_socket_*.tga')):
    if source.stem.endswith(('_16', '_32', '_64', '_pressed')):
        continue
    image = Image.open(source).convert('RGBa')
    for size in (16, 32, 64):
        if size < image.width:
            write_tga(image.resize((size, size), Image.Resampling.LANCZOS), source.with_stem(f'{source.stem}_{size}'))

# Original track slices include an opaque charcoal center. Copy their material into a second
# transparent-center edge, preserving the original outer silhouette and masking the fill's
# rectangular ends to a softly rounded interior. The runtime uses the exact same cap geometry.
for side in ('left', 'center', 'right'):
    source = ROOT / 'Gameplay' / f'status_track_{side}.tga'
    image = Image.open(source).convert('RGBA')
    width, height = image.size
    scale = 8
    mask = Image.new('L', (width * scale, height * scale))
    draw = ImageDraw.Draw(mask)
    left = 6 if side == 'left' else -16
    right = width - 6 if side == 'right' else width + 16
    top, bottom = 6, height - 6
    draw.rounded_rectangle((left * scale, top * scale, right * scale - 1, bottom * scale - 1), radius=5 * scale, fill=255)
    mask = mask.resize(image.size, Image.Resampling.LANCZOS)
    pixels = image.load()
    for y in range(height):
        for x in range(width):
            r, g, b, a = pixels[x, y]
            # Where the fill rectangle can appear, fully occlude it outside the interior opening.
            # The exterior remains the exact alpha from the supplied track.
            if left <= x < right and top <= y < bottom:
                a = 255
            pixels[x, y] = r, g, b, round(a * (255 - mask.getpixel((x, y))) / 255)
    write_tga(image, ROOT / 'Gameplay' / f'status_edge_{side}.tga')
