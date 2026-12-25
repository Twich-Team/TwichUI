#!/usr/bin/env python3
"""Compare the three native Test Lab atlas contact sheets with the shipped artwork.

Run with: uv run --no-project --with pillow python tools/adventure_cartography_pixels.py PAGE1 PAGE2 PAGE3
Only the image files are read. The Test Lab capture order and client origin are checked by live_review.py.
"""

import argparse
import json
import math
from pathlib import Path
import re
import subprocess


ROOT = Path(__file__).resolve().parents[1]
ATLAS = ROOT / '!!!TwichUI/adventure/data/Cartography.lua'
TEXTURES = ROOT / 'assets/originals/!!!TwichUI/media/adventure/cartography'
CELL_W, CELL_H = 160, 114
BOARD_W, BOARD_H = CELL_W * 4, CELL_H * 3
PAGE_SIZE = 12
MARKERS = ((255, 0, 255), (0, 255, 0), (0, 96, 255), (255, 255, 0))


def marker_centers(mask, width):
    """Extract centers of nearly square, filled, connected marker cores."""
    if mask.count(b'\xff') > len(mask) // 5:
        raise ValueError('A fiducial colour covers too much of the screenshot to identify reliably')
    remaining = {match.start() for match in re.finditer(b'\xff', mask)}
    markers = []
    while remaining:
        origin = remaining.pop()
        top, left = divmod(origin, width)
        right, bottom = left, top
        area = 0
        queue = [origin]
        while queue:
            pixel = queue.pop()
            y, x = divmod(pixel, width)
            left, right = min(left, x), max(right, x)
            top, bottom = min(top, y), max(bottom, y)
            area += 1
            neighbours = (pixel - width, pixel + width,
                          pixel - 1 if x else pixel, pixel + 1 if x < width - 1 else pixel)
            for adjacent in neighbours:
                if adjacent in remaining:
                    remaining.remove(adjacent)
                    queue.append(adjacent)
        w, h = right - left + 1, bottom - top + 1
        if 4 <= w <= 120 and 4 <= h <= 120 and .7 <= w / h <= 1.45 and area >= w * h * .65:
            markers.append((left + w / 2, top + h / 2, (w + h) / 2, area))
    return sorted(markers, key=lambda item: -item[3])[:24]


def board_bounds(masks, width):
    """Recover the logical board from the four colored corners at any client scale."""
    tl, tr, bl, br = [marker_centers(mask, width) for mask in masks]
    matches = []
    for x, y, size, _ in tl:
        for right, top, tr_size, _ in tr:
            scale = (right - x) / BOARD_W
            if scale < .35 or abs(y - top) > max(2, scale * 2):
                continue
            tolerance = max(2, scale * 2)
            height = scale * BOARD_H
            for left, bottom, bl_size, _ in bl:
                if abs(left - x) > tolerance or abs(bottom - y - height) > tolerance:
                    continue
                for right2, bottom2, br_size, _ in br:
                    if abs(right2 - right) > tolerance or abs(bottom2 - bottom) > tolerance:
                        continue
                    if not all(scale * 7 <= side <= scale * 15 for side in (size, tr_size, bl_size, br_size)):
                        continue
                    bounds = ((x + left) / 2, (y + top) / 2, (right + right2) / 2, (bottom + bottom2) / 2)
                    matches.append(bounds)
    if len(matches) != 1:
        raise ValueError(f'Expected one complete native atlas board, found {len(matches)}')
    return matches[0]


def cell_art_box(index, width, height, board):
    left, top, right, bottom = board
    sx, sy = (right - left) / BOARD_W, (bottom - top) / BOARD_H
    factor = min(144 / width, 90 / height)
    w, h = width * factor, height * factor
    x = index % 4 * CELL_W + (CELL_W - w) / 2
    y = index // 4 * CELL_H + 8 + (90 - h) / 2
    return (round(left + x * sx), round(top + y * sy), round(left + (x + w) * sx), round(top + (y + h) * sy))


def metrics(expected, captured):
    """Report how closely brightness, colour and spatial detail match."""
    size = len(expected)
    if not size or size != len(captured):
        raise ValueError('Paired samples must have equal nonzero dimensions')
    expected_luma, captured_luma, rgb_difference = [], [], 0
    for a, b in zip(expected, captured):
        expected_luma.append((54 * a[0] + 183 * a[1] + 19 * a[2]) / 256)
        captured_luma.append((54 * b[0] + 183 * b[1] + 19 * b[2]) / 256)
        rgb_difference += sum(abs(x - y) for x, y in zip(a, b))
    a_mean, b_mean = sum(expected_luma) / size, sum(captured_luma) / size
    a_variance = b_variance = cross = 0
    for a, b in zip(expected_luma, captured_luma):
        a, b = a - a_mean, b - b_mean
        a_variance += a * a
        b_variance += b * b
        cross += a * b
    spread_a, spread_b = math.sqrt(a_variance / size), math.sqrt(b_variance / size)
    correlation = cross / math.sqrt(a_variance * b_variance) if a_variance and b_variance else 0
    return {'colour_error': rgb_difference / (size * 3), 'detail_match': correlation,
            'expected_spread': spread_a, 'captured_spread': spread_b}


def visible_art(result):
    return (result['colour_error'] <= 33 and result['detail_match'] >= .68
            and result['captured_spread'] >= max(5, result['expected_spread'] * .35))


def read_floors():
    lua = '''
    TwichUI = { Adventure = { Reference = {} } }
    dofile(arg[1])
    for instance, floors in pairs(TwichUI.Adventure.Reference.cartography) do
        for id, art in pairs(floors) do
            print(instance,id,art.art,art.width,art.height,art.pixelsWide or art.width,art.pixelsHigh or art.height,
                unpack(art.footprint))
        end
    end
    '''
    text = subprocess.run(['lua5.1', '-', str(ATLAS)], input=lua, text=True, capture_output=True, check=True).stdout
    floors = []
    for line in text.splitlines():
        instance, floor, art, width, height, aw, ah, *footprint = line.split()
        floors.append((int(instance), int(floor), art, int(width), int(height), int(aw), int(ah), tuple(map(int, footprint))))
    return sorted(floors)


def colour_masks(image, ImageChops):
    channels = image.split()
    for shade in MARKERS:
        bands = [band.point([255 if abs(value - target) <= 40 else 0 for value in range(256)])
                 for band, target in zip(channels, shade)]
        yield ImageChops.multiply(ImageChops.multiply(bands[0], bands[1]), bands[2]).tobytes()


def rgb_samples(image):
    data = image.tobytes()
    return list(zip(data[0::3], data[1::3], data[2::3]))


def read_board(path, Image, ImageChops):
    with Image.open(path) as src:
        image = src.convert('RGB')
    return image, board_bounds(colour_masks(image, ImageChops), image.width)


def match_cell(image, board, index, dimensions, footprint, texture, Image):
    width, height, aw, ah = dimensions
    box = cell_art_box(index, width, height, board)
    if not (0 <= box[0] < box[2] <= image.width and 0 <= box[1] < box[3] <= image.height):
        raise ValueError(f'Atlas cell {texture.stem} falls outside the screenshot')
    w, h = box[2] - box[0], box[3] - box[1]
    with Image.open(texture) as src:
        expected = src.convert('RGB').crop((0, 0, aw, ah)).resize((w, h), Image.Resampling.BILINEAR)
    # The reviewed footprint carries distinct spatial detail that a plain parchment rectangle does not.
    region = tuple(round(p * ratio) for p, ratio in zip(footprint, (w / width, h / height, w / width, h / height)))
    compare_size = (min(64, region[2] - region[0]), min(48, region[3] - region[1]))
    if min(compare_size) < 6:
        raise ValueError(f'Atlas cell {texture.stem} is too small to certify its artwork')
    expected_samples = rgb_samples(expected.crop(region).resize(compare_size, Image.Resampling.BOX))
    trials = []
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            shift = box[0] + dx, box[1] + dy, box[2] + dx, box[3] + dy
            captured = image.crop(shift).crop(region).resize(compare_size, Image.Resampling.BOX)
            trials.append(metrics(expected_samples, rgb_samples(captured)))
    result = min(trials, key=lambda trial: (not visible_art(trial), -trial['detail_match'], trial['colour_error']))
    return {'visible': visible_art(result), **result}


def check_page(path, floors, Image, ImageChops):
    image, board = read_board(path, Image, ImageChops)
    for i, (_, floor, art, *dimensions, footprint) in enumerate(floors):
        result = match_cell(image, board, i, dimensions, footprint, TEXTURES / f'{art}.tga', Image)
        yield {'floor': floor, 'art': art, **result}


def check_controls(path, floors, Image, ImageChops):
    image, board = read_board(path, Image, ImageChops)
    charts = {row[2]: row[3:] for row in floors}
    charts['tank-assist-chart'] = (1024, 512, 1024, 512, (0, 0, 1024, 512))
    matrix = (
        ('known-backdrop', 'tank-assist-chart'),
        ('shaper-rle-single', 'shapers-terrace'), ('shaper-rle-doubled', 'shapers-terrace'),
        ('shaper-raw-single', 'shapers-terrace'),
        ('wailing-rle-single', 'wailing-caverns'), ('wailing-rle-doubled', 'wailing-caverns'),
        ('wailing-raw-single', 'wailing-caverns'), ('shaper-raw-doubled', 'shapers-terrace'),
    )
    for index, (label, art) in enumerate(matrix):
        *dimensions, footprint = charts[art]
        directory = TEXTURES.parent if index == 0 else TEXTURES
        result = match_cell(image, board, index, dimensions, footprint, directory / f'{art}.tga', Image)
        yield {'control': label, **result}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('screenshot', nargs=3, type=Path, metavar='PAGE')
    parser.add_argument('--controls', type=Path, help='Check the fourth screenshot for format and path differences')
    parser.add_argument('--report', type=Path, help='Write individual compatibility results as JSON')
    options = parser.parse_args()
    try:
        from PIL import Image, ImageChops
    except ImportError:
        parser.error('Pillow is required. Run with uv run --no-project --with pillow python.')
    try:
        floors = read_floors()
        if len(floors) != 34:
            raise ValueError(f'Expected 34 registered atlas floors, found {len(floors)}')
        results = [row for i, path in enumerate(options.screenshot)
                   for row in check_page(path, floors[i * PAGE_SIZE:(i + 1) * PAGE_SIZE], Image, ImageChops)]
        controls = list(check_controls(options.controls, floors, Image, ImageChops)) if options.controls else []
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f'Atlas pixel verification failed: {error}\n')
    for row in results:
        verdict = 'PASS' if row['visible'] else 'FAIL'
        print(f"{verdict} {row['art']} · artwork correlation {row['detail_match']:.3f} · colour error {row['colour_error']:.1f}")
    passed = sum(row['visible'] for row in results)
    print(f'{passed}/{len(results)} atlas artwork images visible and correctly matched.')
    for row in controls:
        print(row['control'], 'visible' if row['visible'] else 'absent or different')
    positive = {'known-backdrop', 'shaper-raw-single', 'wailing-raw-single'}
    controls_pass = not controls or all(row['visible'] for row in controls if row['control'] in positive)
    if options.report:
        options.report.write_text(json.dumps({'passed': passed, 'total': len(results), 'textures': results,
                                              'controls': controls, 'positive_controls_pass': controls_pass}, indent=2) + '\n')
    return 0 if passed == len(results) and controls_pass else 1


if __name__ == '__main__':
    raise SystemExit(main())
