#!/usr/bin/env python3
"""Make the action bars' forged sockets from TwichUI's own border paintings.

A border file holds eight cells in a row (left, right, top, bottom, then the four corners; top and bottom lie on their
side), as the client's backdrops read them. One finished square for each means one texture on a button instead of eight.
Run from the repository root with Pillow; the border files are unchanged.
"""
import struct
from pathlib import Path

from PIL import Image

MEDIA = Path('!!!TwichUI/media')
SOCKETS = {'steel-bronze': 'forged_steel', 'aged-bronze': 'riveted_bronze', 'gilt-bronze': 'gilt_bronze',
           'leather-bronze': 'leather_bronze'}
SIZES = (32, 64)
EDGE = 0.3  # a rim's cell for the button's size


def write_tga(image, path):
    image = image.convert('RGBA')
    width, height = image.size
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    path.write_bytes(header + image.tobytes('raw', 'BGRA'))


for source, name in SOCKETS.items():
    sheet = Image.open(MEDIA / 'borders' / f'{source}.tga').convert('RGBA')
    cell = sheet.height
    clear = cell // 16  # the outer sixteenth of a cell is left out, as the client does
    cells = [sheet.crop((i * cell + clear, clear, (i + 1) * cell - clear, cell - clear)) for i in range(8)]
    left, right, top, bottom = cells[0], cells[1], cells[2].rotate(-90), cells[3].rotate(-90)
    edge = cells[0].width
    whole = round(edge / EDGE)
    span = whole - 2 * edge
    square = Image.new('RGBA', (whole, whole))
    far = whole - edge
    for piece, at in ((left.resize((edge, span)), (0, edge)), (right.resize((edge, span)), (far, edge)),
                      (top.resize((span, edge)), (edge, 0)), (bottom.resize((span, edge)), (edge, far)),
                      (cells[4], (0, 0)), (cells[5], (far, 0)), (cells[6], (0, far)), (cells[7], (far, far))):
        square.paste(piece, at)
    square = square.convert('RGBa')  # premultiplied, so shrinking leaves no dark fringe
    for size in SIZES:
        suffix = '' if size == SIZES[-1] else f'_{size}'
        small = square.resize((size, size), Image.Resampling.LANCZOS).convert('RGBA')
        write_tga(small, MEDIA / 'design-v1/Gameplay' / f'icon_socket_{name}{suffix}.tga')
