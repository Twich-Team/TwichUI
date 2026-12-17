#!/usr/bin/env python3
"""Align reviewed ImageGen artwork to an exact Adventure Center chart frame.

Requires Pillow, NumPy and SciPy. A complete local invocation is:
    uv run --no-project --with pillow --with numpy --with scipy python \
        tools/adventure_cartography_align.py --out test-output/cartography/aligned

Original paint and small geometric masks live in the source asset directory.
The application loads the independently generated runtime texture and navigation data.
"""

from argparse import ArgumentParser
from hashlib import sha256
import json
from math import isfinite
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets/adventure-center/cartography'
DEFAULT_CONTROLS = SOURCE / 'calibrations.json'
MAX_RESIDUAL = .01


def read_rows(rows, minimum, frame, label):
    if not isinstance(rows, list) or len(rows) < minimum:
        raise ValueError(f'{label} needs at least {minimum} identified points')
    names = set()
    pairs = []
    for row in rows:
        if not isinstance(row, list) or len(row) != 3:
            raise ValueError(f'Invalid {label} row')
        name, native, paint = row
        if not isinstance(name, str) or not name.strip() or name in names:
            raise ValueError(f'{label} landmark names must be unique and nonempty')
        for point in (native, paint):
            if not isinstance(point, list) or len(point) != 2 or not all(
                type(v) in (float, int) and 0 <= v <= limit and isfinite(v)
                for v, limit in zip(point, frame)
            ):
                raise ValueError(f'{label} point {name} is outside the frame')
        names.add(name)
        pairs.append((name, tuple(native), tuple(paint)))
    return pairs


def intersections(rows, other):
    return bool(({name for name, _, _ in rows} & {name for name, _, _ in other})
                or ({native for _, native, _ in rows} & {native for _, native, _ in other})
                or ({paint for _, _, paint in rows} & {paint for _, _, paint in other}))


def read_landmarks(record, frame):
    controls = read_rows(record.get('controls'), 3, frame, 'Control')
    validation = read_rows(record.get('validation'), 2, frame, 'Validation')
    if intersections(controls, validation):
        raise ValueError('Validation points must be independent of the fitted controls')
    for rows in (controls, validation):
        if any(len({row[i] for row in rows}) != len(rows) for i in (1, 2)):
            raise ValueError('A landmark coordinate appears more than once')
    return controls, validation


def move(numpy, query, partition, destination):
    cell = partition.find_simplex(query)
    if numpy.any(cell < 0):
        raise ValueError('A point escaped the registered chart frame')
    transforms = partition.transform[cell]
    barycentric = numpy.einsum('ijk,ik->ij', transforms[:, :2], query - transforms[:, 2])
    weights = numpy.c_[barycentric, 1 - barycentric.sum(axis=1)]
    return numpy.einsum('ij,ijk->ik', weights, destination[partition.simplices[cell]])


def align(floor, record, frame, source, output):
    import numpy
    from PIL import Image
    from scipy.ndimage import map_coordinates
    from scipy.spatial import Delaunay

    controls, validation = read_landmarks(record, frame)
    w, h = frame
    edges = [(0, 0), (w / 2, 0), (w, 0), (w, h / 2),
             (w, h), (w / 2, h), (0, h), (0, h / 2)]
    native = numpy.array([row[1] for row in controls] + edges)
    paint = numpy.array([row[2] for row in controls] + edges)
    if len(set(map(tuple, native))) < len(native) or len(set(map(tuple, paint))) < len(paint):
        raise ValueError('A control duplicates an automatic frame-edge anchor')
    mesh = Delaunay(native)
    ids = mesh.simplices
    for vertices in (native, paint):
        a, b, c = (vertices[ids[:, i]] for i in range(3))
        cross = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        if numpy.any(cross <= 0):
            raise ValueError(f'{floor} point order introduces a collapsed or reflected chart region')
    base = source / record['artwork']
    actual_hash = sha256(base.read_bytes()).hexdigest()
    if actual_hash != record['sha256']:
        raise ValueError(f'{floor} source illustration changed; recheck the landmarks')
    with Image.open(base) as image:
        image = image.convert('RGB')
    data = numpy.asarray(image)
    iw, ih = image.size
    logical = numpy.array([row[1] for row in validation])
    measured = numpy.array([row[2] for row in validation])
    error = move(numpy, logical, mesh, paint) - measured
    distance = numpy.linalg.norm(error / [w, h], axis=1)
    if numpy.any(distance > MAX_RESIDUAL):
        raise ValueError(f'{floor} independent residual {max(distance):.3%} exceeds {MAX_RESIDUAL:.0%}')
    mask = paper = None
    if 'mask' in record:
        path = source / record['mask']
        if sha256(path.read_bytes()).hexdigest() != record['mask_sha256']:
            raise ValueError(f'{floor} source footprint changed; recheck the geometry')
        mask = Image.open(path).convert('L')
        if mask.size != tuple(frame):
            raise ValueError(f'{floor} footprint uses a different frame')
        x1, y1, x2, y2 = record['parchment_crop']
        if not 0 <= x1 < x2 <= iw or not 0 <= y1 < y2 <= ih:
            raise ValueError(f'{floor} parchment crop lies outside the source')
        paper = image.crop((x1, y1, x2, y2))
    for label, width, height in [('illustrated', w, h), ('hires', w * 3 // 2, h * 3 // 2)]:
        row, col = numpy.mgrid[:height, :width]
        native_pixels = numpy.c_[(col.ravel() + .5) * w / width, (row.ravel() + .5) * h / height]
        aligned = move(numpy, native_pixels, mesh, paint)
        xs = aligned[:, 0] * iw / w - .5
        ys = aligned[:, 1] * ih / h - .5
        target = numpy.stack([
            map_coordinates(data[:, :, band], [ys, xs], output=numpy.uint8, order=1, mode='nearest')
            for band in range(3)
        ], axis=1).reshape((height, width, 3))
        chart = Image.fromarray(target)
        if mask is not None:
            size = width, height
            chart = Image.composite(chart, paper.resize(size, Image.Resampling.BICUBIC),
                                    mask.resize(size, Image.Resampling.BILINEAR))
        chart.save(output / f'{floor}-{label}.png')
    report = {
        'geometry_frame': list(frame),
        'source_art_pixels': list(image.size),
        'source_art_sha256': actual_hash,
        'largest_normalized_residual_percent': round(float(max(distance)) * 100, 3),
        'validation': [
            [point[0], [round(value, 2) for value in residual], round(float(normalized) * 100, 3)]
            for point, residual, normalized in zip(validation, error, distance)
        ],
    }
    (output / f'{floor}-calibration.json').write_text(json.dumps(report, indent=2) + '\n')
    return max(distance)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--controls', type=Path, default=DEFAULT_CONTROLS)
    parser.add_argument('--source', type=Path, default=SOURCE)
    parser.add_argument('floors', nargs='*')
    opts = parser.parse_args()
    manifest = json.loads(opts.controls.read_text())
    frame = manifest['frame']
    if frame != [1002, 668]:
        parser.error('Coordinate controls must use Adventure Center’s 1002 × 668 chart frame')
    maps = manifest['maps']
    floors = opts.floors or maps
    unknown = set(floors) - maps.keys()
    if unknown:
        parser.error('No reviewed coordinates for ' + ', '.join(sorted(unknown)))
    opts.out.mkdir(parents=True, exist_ok=True)
    for floor in floors:
        error = align(floor, maps[floor], frame, opts.source, opts.out)
        print(f'{floor} · largest independent residual {error:.3%}')


if __name__ == '__main__':
    main()
