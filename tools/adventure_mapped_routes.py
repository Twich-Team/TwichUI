#!/usr/bin/env python3
"""Compile pinned MIT dungeon routes and readable native texture references for Adventure Center."""

from argparse import ArgumentParser
from hashlib import md5, sha256
from io import BytesIO
import json
import math
from pathlib import Path
import re
import sys
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parent / 'navbake'))
import casc


BUILD = '1.60.1.71427'
ROUTES_SHA = '1a8b0706caaaa3486e7be4912e092199c4b42246e454d6a28f87dd36d0667930'
MINIMAPS_SHA = 'ad808b6235183616425f47ebfc95fa1ecaade6129e0c0ee5ce0422e65bbb0ea4'
TANKER_SHA = 'b2b97f24a0fe5325e298c5c231c60cc703c5493a0b2cadb644fc238ec5e1934a'
WIDTH, HEIGHT = 1002, 668
UNDERBELLY_RITUAL = Path(__file__).resolve().parents[1] / 'assets/adventure-center/cartography/evidence/underbelly-ritual-route.json'
GROUPS = {
    33: ('shadowfang',), 47: ('razorfenkraul',), 48: ('blackfathom',), 70: ('uldaman',),
    90: ('gnomeregan',), 109: ('sunkentemple',), 129: ('razorfendowns',),
    189: ('sm_graveyard', 'sm_library', 'sm_armory', 'sm_cathedral'),
    229: ('lowerblackrock',), 230: ('blackrockdepths',), 289: ('scholomance',),
    329: ('stratholme',), 349: ('maraudon',), 429: ('diremaul_east', 'diremaul_west', 'diremaul_north'),
    1229: ('upperblackrock',), 2959: ('dalaran',), 2970: ('drownedcity',), 2974: ('blackmawhold',),
    2994: ('alcazprison',), 2998: ('excavationsite',), 2999: ('ruinsoflordaeron',),
    3001: ('shapersterrace',), 3039: ('kroldok',), 3065: ('hallofthanes',),
}
# These are presentation names only. A synthetic floor never identifies a native position source.
FLOOR_NAMES = {
    250: 'Tazz’Alor', 251: 'Skitterweb Tunnels', 252: 'Hordemar City', 253: 'Hall of Blackhand',
    254: 'Halycon’s Lair', 255: 'Chamber of Battle', 1002295: 'Dragonspire Hall',
    316: 'The Wall Walk', 1002296: 'Hall of Binding', 1002297: 'Blackrock Stadium',
    1030651: 'Hall of Thanes', 1029991: 'Ruins of Lordaeron', 1029981: 'Wetlands excavation',
    1029591: 'City streets', 1029592: 'The Underbelly', 1029701: 'Drowned City surface', 1029702: 'Ataal’Byzal',
    1030391: 'Krol’dok Stronghold', 1029941: 'Alcaz upper prison', 1029942: 'Maximum Security',
    1029741: 'Blackmaw Grove', 1029742: 'Festering Grotto', 1029743: 'Fallen Grove',
    1029744: 'Depths of the Burrow', 1029745: 'Forbidden Magic', 1029746: 'Hall of the Elders',
    1030011: 'The Shaper’s Terrace',
}
WING_NAMES = {
    'sm_graveyard': 'Graveyard', 'sm_library': 'Library', 'sm_armory': 'Armory', 'sm_cathedral': 'Cathedral',
    'diremaul_east': 'East', 'diremaul_west': 'West', 'diremaul_north': 'North',
}
# Rebuilt instance charts from older clients can omit rooms. Select authentic minimap pieces there.
OVERHEAD_DUNGEONS = frozenset({189, 230, 329, 1229, 2959, 2970, 2974, 2994, 2998, 2999, 3001, 3039, 3065})
# Exact departure points from the pinned routes. Each cue is attached only where the
# selected main route actually reaches that point. The prose is written for TwichUI.
MANEUVERS = {
    228: ((.5117, .6881, 'passage', 'Take the elevator down', 'Wait for the whole party, then ride the elevator down together.'),),
    240: ((.5377, .7873, 'jump', 'Jump to the lower path', 'Check that the path below is clear. Regroup on the landing before pulling.'),),
    280: ((.2133, .6419, 'jump', 'Drop to the lower path', 'Check the landing before descending and wait for the party to catch up.'),),
    301: ((.2445, .3160, 'jump', 'Drop to the trench', 'Make the drop together, clear the landing and continue through the trench.'),),
    1002297: ((.4544, .2794, 'jump', 'Jump into the stadium', 'Confirm the arena below is clear. Regroup after the drop.'),),
}


def pinned(path, digest):
    data = path.read_bytes()
    if sha256(data).hexdigest() != digest:
        raise ValueError(f'Unreviewed source {path}; expected SHA-256 {digest}')
    return data


def numbers(text):
    fields = [float(field) for field in text.split(',') if field.strip()]
    if not all(math.isfinite(field) for field in fields):
        raise ValueError('Nonfinite coordinates')
    return fields


def literal(text, key):
    match = re.search(r'(?:^|[ ,{])' + key + r'\s*=\s*("(?:[^"\\]|\\.)*")', text, re.M)
    if match:
        return json.loads(match[1])


def points(values):
    if len(values) < 4 or len(values) % 2 or any(not 0 <= value <= 1 for value in values):
        raise ValueError('Invalid route coordinate bounds')
    return list(zip(values[::2], values[1::2]))


def stratholme_detours(body, main):
    """Splice the documented side streets into the living run and retrace to the junction."""
    branches = {}
    for title, values in re.findall(r'\{kind="side", floor=317, title="([^"\n]+)", pts=\{([^}]+)\}', body):
        if title not in ('The Unforgiven', 'Skul, Ezra Grimm'):
            continue
        side = points(numbers(values))
        index = closest(main, *side[0])
        x, y = main[index]
        if index in branches or math.hypot((x - side[0][0]) * WIDTH, (y - side[0][1]) * HEIGHT) > 8:
            raise ValueError(f'Stratholme detour lost its street junction: {title}')
        # Drop a duplicate junction if the route already has the side-street start as a vertex.
        circuit = side[1:] + side[-2::-1] if side[0] == main[index] else side + side[-2::-1] + [main[index]]
        branches[index] = circuit
    if len(branches) != 2:
        raise ValueError('The reviewed Stratholme side streets are missing')
    return [point for index, anchor in enumerate(main) for point in [anchor, *branches.get(index, ())]]


def underbelly_ritual(path):
    evidence = json.loads(path.read_text())
    floor = evidence['floor']
    if evidence['build'] != BUILD or floor != 1029592 or not 1 <= evidence['corridorPortals'] <= 200:
        raise ValueError('The Underbelly ritual leg is outside its reviewed client floor')
    route = points([value for point in evidence['points'] for value in point])
    if not 3 <= len(route) <= 40:
        raise ValueError('The surveyed Underbelly ritual leg has unexpected geometry')
    encounters = [('boss', floor, *route[0], 'Atrexis the Grave Knight', [3311]),
                  ('optional', floor, *route[-1], 'Lyn the Ignored', [3310])]
    return ('underbelly-ritual', 'Underbelly ritual detour', [(floor, route)], encounters)


def parse_routes(source):
    parsed = {}
    blocks = re.split(r'^DR\.DefaultRoutes\["([a-z_]+)"\] = \{\n', source, flags=re.M)
    wanted = {key for group in GROUPS.values() for key in group}
    for key, block in zip(blocks[1::2], blocks[2::2]):
        if key not in wanted:
            continue
        variants = []
        for variant in re.split(r'^  id = ', block, flags=re.M)[1:]:
            route_id, _, body = variant.partition('\n')
            segments = []
            for floor, data in re.findall(r'\{kind="main", floor=(\d+), t0=[\d.]+, t1=[\d.]+, pts=\{([^}]+)\}', body):
                segments.append((int(floor), points(numbers(data))))
            if not 1 <= len(segments) <= 24:
                raise ValueError(f'Invalid main path: {key}/{route_id}')
            encountered = []
            for kind, floor, x, y, stop in re.findall(
                    r'^    \{kind="(boss|optional|rare)", floor=(\d+), x=([\d.]+), y=([\d.]+), ([^\n]+)', body, re.M):
                name = literal(stop, 'name')
                if not name:
                    raise ValueError(f'Unnamed encounter in {key}')
                encounters = re.search(r'\bencounters=\{([^}]+)\}', stop)
                ids = [int(value) for value in encounters[1].split(',')] if encounters else []
                encountered.append((kind, int(floor), float(x), float(y), name, ids))
            header = body.split('  paths = ', 1)[0]
            ident = json.loads(route_id.strip().removesuffix(','))
            variants.append((ident, literal(header, 'name'), segments, encountered))
            if key == 'stratholme' and ident == 'default:living':
                floor, main = segments[0]
                variants.append(('living-detours', 'Living side with detours',
                    [(floor, stratholme_detours(body, main))], encountered))
            if key == 'drownedcity':
                for floor, data in re.findall(r'\{kind="side", floor=(1029702), title="Primeval Elemental", pts=\{([^}]+)\}', body):
                    variants.append(('primeval', 'Primeval Elemental detour',
                        [(int(floor), points(numbers(data)))], [row for row in encountered if row[1] == int(floor)]))
        if key == 'dalaran':
            variants.append(underbelly_ritual(UNDERBELLY_RITUAL))
        parsed[key] = variants
    if set(parsed) != wanted:
        raise ValueError('Pinned route source does not have the reviewed dungeon inventory')
    return parsed


def parse_maps(source):
    table = source.split('DR.MinimapArt = {\n', 1)[1].split('\n}\n', 1)[0]
    rows = {}
    names = dict(FLOOR_NAMES)
    for floor, label, rules in re.findall(r'^\t\[(\d+)\] = \{ -- ([^\n]+)\n(.*?)(?=^\t\},)', table, re.M | re.S):
        floor = int(floor)
        fields = []
        for row in re.findall(r'^\s*\{\s*([ 0-9.,-]+)\s*\},', rules, re.M):
            data = numbers(row)
            if len(data) != 14 or not all(-16 <= value <= 16 for value in data[5:13]):
                raise ValueError(f'Invalid tile template {floor}')
            fields.append(data)
        title = label.partition(': ')[2].partition(' (')[0]
        if title:
            names.setdefault(floor, title)
        rows[floor] = fields
    return rows, names


def parse_tanker(archive):
    with ZipFile(BytesIO(archive)) as tanker:
        source = tanker.read('YaneodooTanker/Data/Routes.lua').decode()
    maps = {}
    for floor, data in re.findall(r'\[(\d+)\]=\{name=".*?", tiles=\{([^}]*)\}\}', source):
        tiles = [int(value) for value in data.split(',') if value.strip()]
        maps[int(floor)] = tiles
    return maps


def provenance_floor(map_tiles, pieces, use_overhead, readable):
    if use_overhead and pieces and all(readable(int(row[0])) for row in pieces):
        return 'overhead', sorted(pieces, key=lambda row: row[-1])
    if not use_overhead and len(map_tiles) == 12 and all(readable(tile) for tile in map_tiles):
        return 'chart', map_tiles
    return 'unavailable', []


def closest(shape, x, y):
    # Attach an encounter only to an already sampled position on its own floor.
    # The marker itself can stay separate from the walking line in a large room.
    return min(range(len(shape)), key=lambda i: (WIDTH * (shape[i][0] - x)) ** 2 + (HEIGHT * (shape[i][1] - y)) ** 2)


def visible_spans(shape, covers):
    """Keep original bends and clip discontinuities to readable native pixels."""
    spans = []
    run = []
    for index, point in enumerate(shape):
        if index == 0:
            if covers(*point):
                run.append(point)
            continue
        x, y = shape[index - 1]
        dx, dy = point[0] - x, point[1] - y
        samples = max(1, math.ceil(math.hypot(dx * WIDTH, dy * HEIGHT) / 4))
        for sample in range(1, samples + 1):
            candidate = point if sample == samples else (x + dx * sample / samples, y + dy * sample / samples)
            if covers(*candidate):
                if not run or sample == samples:
                    run.append(candidate)
            elif run:
                # Record the last visible sample before the gap even if an original bend is farther away.
                edge = (x + dx * (sample - 1) / samples, y + dy * (sample - 1) / samples)
                if edge != run[-1]:
                    run.append(edge)
                if len(run) > 1:
                    spans.append(run)
                run = []
    if len(run) > 1:
        spans.append(run)
    return spans


def shaped_legs(legs, art, coverage, surveyed_atlas=None):
    result = []
    for floor, shape in legs:
        mode, pieces = art[floor]
        if (mode == 'unavailable') or (mode == 'atlas' and floor != surveyed_atlas):
            result.append((floor, [], True))
            continue
        spans = visible_spans(shape, coverage(floor, pieces)) if mode == 'overhead' else [shape]
        if not spans:
            result.append((floor, [], True))
            continue
        changed = len(spans) > 1 or spans[0][0] != shape[0] or spans[-1][-1] != shape[-1]
        for index, span in enumerate(spans):
            result.append((floor, span, changed and (index > 0 or len(spans) == 1)))
    return result


def compile_variant(variant, art, coverage):
    ident, title, segments, encounters = variant
    # The independent mesh walk is tied to the illustrated rectangle. The older
    # imported approach remains unavailable because it has a different projection.
    surveyed_atlas = 1029592 if ident == 'underbelly-ritual' else None
    segments = shaped_legs(segments, art, coverage, surveyed_atlas)
    marker_rows = [[] for _ in segments]
    unused = []
    for kind, floor, x, y, name, ids in encounters:
        candidates = []
        for leg, (candidate, shape, _) in enumerate(segments):
            if candidate == floor and shape:
                index = closest(shape, x, y)
                dx, dy = (shape[index][0] - x) * WIDTH, (shape[index][1] - y) * HEIGHT
                candidates.append((math.hypot(dx, dy), leg, index + 1))
        if candidates and min(candidates)[0] <= 30:
            _, leg, index = min(candidates)
            mode, pieces = art[floor]
            painted = mode != 'overhead' or coverage(floor, pieces)(x, y)
            marker_rows[leg].append((index, x if painted else False, y if painted else False, name, ids, kind != 'boss'))
        else:
            unused.append((floor, x, y, name, ids, kind != 'boss'))
    if not (ident.startswith('default:tribute') or ident.startswith('default:skip')):
        used_maneuvers = set()
        for leg, (floor, shape, _) in enumerate(segments):
            if not shape:
                continue
            for x, y, kind, name, note in MANEUVERS.get(floor, ()):
                if (floor, x, y) in used_maneuvers:
                    continue
                index = closest(shape, x, y)
                if math.hypot(WIDTH * (shape[index][0] - x), HEIGHT * (shape[index][1] - y)) <= 15:
                    marker_rows[leg].append((index + 1, x, y, name, [], False, kind, note))
                    used_maneuvers.add((floor, x, y))
    route = []
    for (floor, shape, gap), markers in zip(segments, marker_rows):
        if not shape:
            # A published itinerary survives. An unavailable floor has no drawable coordinates.
            for marker in markers:
                unused.append((floor, *marker[1:]))
            route.append((floor, False, [], [], gap))
            continue
        route.append((floor, True, [v for point in shape for v in point], sorted(markers), gap))
    return [ident, title or 'Main route', route, unused]


def lua(value):
    if value is False or value is True:
        return 'true' if value else 'false'
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, (list, tuple)):
        return '{ ' + ', '.join(lua(child) for child in value) + ' }'
    if isinstance(value, (int, float)):
        return format(value, '.9g')
    raise TypeError(value)


def render(routes, maps, names, readable, coverage):
    charts, pieces = maps
    used = {}
    by_instance = {}
    for instance, groups in GROUPS.items():
        rows = []
        for key in groups:
            for variant in routes[key]:
                for floor, _ in variant[2]:
                    if floor not in used:
                        used[floor] = ('atlas', []) if floor == 1029592 else provenance_floor(
                            charts.get(floor, []), pieces.get(floor, []), instance in OVERHEAD_DUNGEONS, readable)
                rows.append((key, compile_variant(variant, used, coverage)))
        by_instance[instance] = rows
    source = ['-- Generated by tools/adventure_mapped_routes.py from pinned MIT route data.',
        '-- Drawable routes require authenticated textures or an independently surveyed atlas rectangle.',
        'local Ref = TwichUI.Adventure.Reference',
        'Ref.mappedRouteBuild = ' + lua(BUILD), 'Ref.mappedRouteFloors = {']
    for floor, (mode, files) in sorted(used.items()):
        title = names.get(floor)
        if not title:
            raise ValueError(f'Missing English floor title {floor}')
        source.append(f'    [{floor}] = {{ {lua(title)}, {lua(mode)},')
        if mode == 'overhead':
            source.append('        {')
            for row in files:
                source.append('            ' + lua(row) + ',')
            source.append('        },')
        else:
            source.append('        ' + lua(files) + ',')
        source.append('    },')
    source.extend(('}', 'Ref.mappedDungeonRoutes = {'))
    for instance, rows in by_instance.items():
        source.append(f'    [{instance}] = {{')
        for key, (ident, title, route, markers) in rows:
            wing = WING_NAMES.get(key)
            label = wing if wing and title == 'Main route' else (wing + ' · ' + title if wing else title)
            source.append('        { ' + lua(key + ':' + ident) + ', ' + lua(label) + ', {')
            for floor, available, shape, stops, gap in route:
                source.append('            { ' + lua(floor) + ', ' + lua(available) + ', ' + lua(shape) + ', {')
                for stop in stops:
                    source.append('                ' + lua(stop) + ',')
                source.append('            }, ' + lua(gap) + ' },')
            source.append('        }, {')
            for marker in markers:
                source.append('            ' + lua(marker) + ',')
            source.append('        } },')
        source.append('    },')
    source.extend(('}', ''))
    return '\n'.join(source), used


def floor_tile(storage, tile, cache):
    raw = storage.read(tile)
    if raw is not None or not cache:
        return raw
    path = cache / str(tile)
    if not path.is_file():
        return None
    raw = path.read_bytes()
    # CASC's content key is an MD5 identifier from the installed build manifest.
    if md5(raw, usedforsecurity=False).digest() != storage.content_key(tile):
        raise ValueError(f"Cached tile {tile} differs from the {storage.version} manifest")
    return raw


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--wow', required=True, type=Path, help='Local WoW installation root')
    parser.add_argument('--routes', required=True, type=Path, help='Pinned Forever Dungeon Routes v1.5.6 DefaultRoutes.lua')
    parser.add_argument('--minimaps', required=True, type=Path, help='Pinned Forever Dungeon Routes v1.5.6 Minimaps.lua')
    parser.add_argument('--tanker', required=True, type=Path, help='Pinned Yaneodoo Tanker 0.10.0 ZIP')
    parser.add_argument('--tile-cache', type=Path, help='Optional published build tiles named by file ID, checked against the client manifest')
    parser.add_argument('--out', type=Path, default=Path('!!!TwichUI/adventure/data/MappedRoutes.lua'))
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    routes = parse_routes(pinned(args.routes, ROUTES_SHA).decode())
    pieces, names = parse_maps(pinned(args.minimaps, MINIMAPS_SHA).decode())
    charts = parse_tanker(pinned(args.tanker, TANKER_SHA))
    storage = casc.Storage(str(args.wow), 'wowf')
    if storage.version != BUILD:
        parser.exit(1, f'Revalidate native tile references in {storage.version} before generating.\n')
    # This imports the offline renderer only for the asset audit. Visual geometry is
    # derived from the verified client's own alpha mask and never exported as addon art.
    from PIL import Image, ImageFilter
    textures, masks = {}, {}

    def readable(tile):
        if tile not in textures:
            raw = floor_tile(storage, tile, args.tile_cache)
            textures[tile] = Image.open(BytesIO(raw)).convert('RGBA') if raw and raw.startswith(b'BLP2') else None
        return textures[tile] is not None

    def coverage(floor, tiles):
        if floor not in masks:
            composed = Image.new('RGBA', (WIDTH, HEIGHT))
            for tile, x, y, w, h, u0, v0, u1, v1, u2, v2, _, _, _ in tiles:
                texture = textures[int(tile)]
                tw, th = texture.size
                corners = ((u2 - u0) * tw / w, (u1 - u0) * tw / h, u0 * tw,
                    (v2 - v0) * th / w, (v1 - v0) * th / h, v0 * th)
                visible = texture.transform((round(w), round(h)), Image.Transform.AFFINE, corners,
                    Image.Resampling.BILINEAR, fillcolor=(0, 0, 0, 0))
                composed.alpha_composite(visible, (round(x), round(y)))
            # Allow a few pixels of raster alignment tolerance around the source artwork.
            masks[floor] = composed.getchannel('A').filter(ImageFilter.MaxFilter(9))
        mask = masks[floor]
        return lambda x, y: mask.getpixel((min(WIDTH - 1, round(x * WIDTH)), min(HEIGHT - 1, round(y * HEIGHT)))) > 60

    result, reviewed = render(routes, (charts, pieces), names, readable, coverage)
    if args.check:
        if args.out.read_text(encoding='utf-8') != result:
            parser.exit(1, 'The generated route data differs from the reviewed copy.\n')
    else:
        args.out.write_text(result, encoding='utf-8')
    for floor, (mode, files) in sorted(reviewed.items()):
        print(f'{floor} · {names[floor]} · {mode} · {len(files)} tiles')


if __name__ == '__main__':
    main()
