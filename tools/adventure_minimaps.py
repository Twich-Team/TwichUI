#!/usr/bin/env python3
"""Read exact Forever dungeon WDT minimap tile IDs. No game art is exported."""
from argparse import ArgumentParser
import csv
import json
import math
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent / "navbake"))
import casc
import wowfiles

BUILDS = ("1.60.1.71346", "1.60.1.71427")
DUNGEON_MAPS = (43, 2959, 2970, 2974, 2981, 2994, 2998, 2999, 3001, 3039, 3052, 3065)
# Keep the authentic nonblank region in these two WDT mosaics. These rectangles
# were inspected against the original BLP pixels in this build.
CROP = {2998: (33, 37, 39, 41), 3065: (31, 30, 32, 32)}
# Hall's non-background bounds are (136, 216, 386, 566) at the logical tile size.
# Keep a 28-pixel margin around the complete authentic scene.
PIXEL_CROP = {3065: (108, 188, 414, 594)}
TILE = 256
ENTRY = struct.Struct("<8I")
# Build 71346 WMOAreaTable 20740 -> AreaTable 17046, Ataal'Byzal in map 2970.
# Group index, native minimap FileDataID, tile dimensions, and inspected alpha bounds.
DROWNED_GROUPS = (
    (0, 8112751, (128, 128), (1, 59, 70, 127)),
    (1, 8112755, (64, 256), (0, 84, 53, 256)),
    (2, 8112758, (256, 128), (0, 1, 132, 128)),
    (3, 8112763, (256, 256), (0, 60, 171, 256)),
    (4, 8112768, (64, 128), (0, 47, 63, 128)),
    (7, 8112772, (128, 128), (0, 29, 101, 128)),
    (8, 8112777, (32, 32), (0, 29, 4, 31)),
    (9, 8112781, (32, 32), (0, 29, 4, 31)),
    (10, 8112785, (32, 32), (0, 27, 2, 32)),
)
WMO_GROUP = struct.Struct("<I6fi")
# Wailing Caverns WDT 791429 places WMO file 7952328 (ID 21066).
# Indexed by model group, then tile Y and X using the native WMO minimap filename coordinates.
# Zero omits a tile inspected as fully transparent. Positions come from the WMO, not an addon map.
WAILING_GROUPS = (
    ((8111274, 8111279),), ((8111283, 8111286), (8111290, 0)),
    ((8111298, 8111301), (8111305, 8111310)), ((8111314, 8111318, 8111323), (8111328, 8111332, 8111336)),
    ((8111342,), (8111345,)), ((8111350,),), ((8111356,),), ((8111360, 8111365),), ((8111370,),),
    ((8111374,), (8111378,)), ((8111382,), (8111387,)), ((8111391,), (8111396,)), ((8111399,),),
    ((8111404,), (8111408,)), ((8111412, 8111416), (8111420, 8111425)), ((8111428,),), ((8111432,),),
    ((8111436,),), ((8111441, 8111446), (8111451, 0)), ((8111460, 8111464), (8111470, 0)),
    ((8111478,),), ((8111481,),), ((8111485,),),
)


def world_tiles(wdt):
    matrix = wowfiles.first(wowfiles.chunks(wdt), "MAID") if wdt else None
    if not matrix or matrix[2] != ENTRY.size * 64 * 64:
        return {}
    offset = matrix[1]
    return {
        (index % 64, index // 64): tile
        for index in range(64 * 64)
        if (tile := ENTRY.unpack_from(wdt, offset + index * ENTRY.size)[7])
    }


def grid(tiles, crop, has):
    if not tiles:
        return None
    xs, ys = zip(*tiles)
    x0, y0, x1, y1 = crop or (min(xs), min(ys), max(xs), max(ys))
    if not (min(xs) <= x0 <= x1 <= max(xs) and min(ys) <= y0 <= y1 <= max(ys)):
        return None
    cols, rows = x1 - x0 + 1, y1 - y0 + 1
    if cols * rows > 144:
        return None
    files = [tiles.get((x, y), 0) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]
    if not any(files) or any(file and not has(file) for file in files):
        return None
    return cols, rows, files


def model_groups(root, wmo_id):
    if not root:
        return None
    chunks = list(wowfiles.chunks(root))
    header = wowfiles.first(chunks, "MOHD")
    placements = wowfiles.first(chunks, "MOGI")
    if (not header or header[2] != 64 or not placements or header[1] + header[2] > len(root)
            or placements[1] + placements[2] > len(root)):
        return None
    group_count = struct.unpack_from("<I", root, header[1] + 4)[0]
    if struct.unpack_from("<I", root, header[1] + 32)[0] != wmo_id or placements[2] != group_count * WMO_GROUP.size:
        return None
    return [WMO_GROUP.unpack_from(root, placements[1] + group * WMO_GROUP.size) for group in range(group_count)]


def model_excerpt(read, root_file, wmo_id, groups):
    model = model_groups(read(root_file), wmo_id)
    if not model:
        return None
    parts = []
    for group, file, dimensions, crop in groups:
        tile = read(file)
        if not tile or len(tile) < 20 or tile[:4] != b"BLP2" or struct.unpack_from("<II", tile, 12) != dimensions:
            return None
        if not 0 <= group < len(model):
            return None
        _, x, y, _, right, top, _, _ = model[group]
        tw, th = dimensions
        u0, v0, u1, v1 = crop
        w, h = u1 - u0, v1 - v0
        # The tile pixels follow model-local XY at two pixels per world unit.
        # Fail closed if either the crop or its expected spatial scale changes.
        if not (0 <= u0 < u1 <= tw and 0 <= v0 < v1 <= th and all(math.isfinite(v) for v in (x, y, right, top))
                and abs((right - x) * 2 - w) < 3 and abs((top - y) * 2 - h) < 3):
            return None
        parts.append((file, round(x * 2), -round(top * 2), w, h, u0 / tw, u1 / tw, v0 / th, v1 / th))
    if not parts:
        return None
    left, top = min(p[1] for p in parts), min(p[2] for p in parts)
    right, bottom = max(p[1] + p[3] for p in parts), max(p[2] + p[4] for p in parts)
    margin = 12
    return right - left + 2 * margin, bottom - top + 2 * margin, [
        (file, x - left + margin, y - top + margin, *rest) for file, x, y, *rest in parts
    ]


def model_minimap(read, wdt, root_file, wmo_id, groups):
    worlds = wowfiles.adt_placements(wdt)[1] if wdt else []
    if len(worlds) != 1 or worlds[0]["fdid"] != root_file or worlds[0]["rot"] != (0, 0, 0):
        return None
    model = model_groups(read(root_file), wmo_id)
    if not model or len(model) != len(groups):
        return None

    parts = []
    for coordinates, tiles in sorted(zip(model, groups), key=lambda group: group[0][6]):
        _, left, bottom, _, right, top, _, _ = coordinates
        if not all(math.isfinite(value) for value in (left, bottom, right, top)) or right <= left or top <= bottom:
            return None
        group_width = math.ceil((right - left) * 2)
        group_height = math.ceil((top - bottom) * 2)
        if len(tiles) != math.ceil(group_height / TILE) or any(len(row) > math.ceil(group_width / TILE) for row in tiles):
            return None
        for row, files in enumerate(tiles):
            for col, file in enumerate(files):
                if not file:
                    continue
                data = read(file)
                if not data or len(data) < 20 or data[:4] != b"BLP2":
                    return None
                tw, th = struct.unpack_from("<II", data, 12)
                crop_width = min(TILE, group_width - col * TILE)
                crop_height = min(TILE, group_height - row * TILE)
                if not (1 <= crop_width <= tw <= TILE and 1 <= crop_height <= th <= TILE):
                    return None
                # Native tile files start at +X and stack up from the model's bottom edge.
                # Turn the resulting image clockwise to align the eastern wing with the planner.
                x = round(bottom * 2) + row * TILE
                y = round(left * 2) + col * TILE
                parts.append((file, x, y, crop_height, crop_width, 0., crop_width / tw, 1 - crop_height / th, 1., 1))
    if not parts:
        return None
    left, top = min(p[1] for p in parts), min(p[2] for p in parts)
    right, bottom = max(p[1] + p[3] for p in parts), max(p[2] + p[4] for p in parts)
    margin = 12
    return right - left + 2 * margin, bottom - top + 2 * margin, [
        (file, x - left + margin, y - top + margin, *rest) for file, x, y, *rest in parts
    ]


def render(data, excerpts=None):
    rows = [
        "-- Generated by tools/adventure_minimaps.py from local WoW Forever map metadata.",
        "-- Numeric references to assets already in the client. No textures are packaged.",
        "local A = TwichUI.Adventure.Reference",
        "A.instanceMinimapBuilds = { " + ", ".join(f'["{build}"] = true' for build in BUILDS) + " }",
        "A.instanceMinimaps = {",
    ]
    excerpts = excerpts or {}
    for game_map in sorted(data.keys() | excerpts.keys()):
        if game_map in excerpts:
            name, width, height, parts = excerpts[game_map]
            files = ", ".join(str(part[0]) for part in parts)
            rows.append(f"    [{game_map}] = {{ {game_map}, {json.dumps(name)}, {{ {files} }}, {width}, {height}, pieces = {{")
            for _, *part in parts:
                fields = ", ".join(str(value) if isinstance(value, int) else f"{value:.6f}" for value in part)
                rows.append(f"        {{ {fields} }},")
            rows.append("    } },")
            continue
        name, cols, rows_count, files = data[game_map]
        rows.append(f"    [{game_map}] = {{ {game_map}, {json.dumps(name, ensure_ascii=False)}, {{")
        for offset in range(0, len(files), cols):
            rows.append("        " + ", ".join(str(file) for file in files[offset:offset + cols]) + ",")
        width, height = cols * TILE, rows_count * TILE
        crop = PIXEL_CROP.get(game_map)
        if crop and not (0 <= crop[0] < crop[2] <= width and 0 <= crop[1] < crop[3] <= height):
            raise ValueError(f"Reviewed pixel crop no longer fits map {game_map}")
        bounds = ", { " + ", ".join(map(str, crop)) + " }" if crop else ""
        rows.append(f"    }}, {width}, {height}, {TILE}, {TILE}{bounds} }},")
    return "\n".join([*rows, "}", ""])


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--wow", type=Path, required=True, help="World of Warcraft installation root")
    parser.add_argument("--map-csv", type=Path, required=True, help="Map table export for the installed Forever build")
    parser.add_argument("--out", type=Path, default=Path("!!!TwichUI/adventure/data/InstanceMinimaps.lua"))
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    storage = casc.Storage(str(args.wow), "wowf")
    if storage.version not in BUILDS:
        parser.exit(1, f"Unreviewed installed build {storage.version}. Revalidate reviewed crops before updating.\n")
    with args.map_csv.open(encoding="utf-8-sig", newline="") as source:
        records = {int(row["ID"]): row for row in csv.DictReader(source)}
    data, excerpts = {}, {}
    for ident in DUNGEON_MAPS:
        source = records[ident]
        if int(source["InstanceType"]) not in (1, 2):
            parser.exit(1, f"{ident} is no longer a dungeon or raid in the map table.\n")
        wdt_id = int(source["WdtFileDataID"])
        wdt = storage.read(wdt_id)
        mini = grid(world_tiles(wdt), CROP.get(ident), storage.has)
        name = source["MapName_lang"]
        if mini:
            data[ident] = (name, *mini)
            print(f"{name}: {sum(bool(file) for file in mini[2])} owned tile references")
        elif ident == 43 and (model := model_minimap(storage.read, wdt, 7952328, 21066, WAILING_GROUPS)):
            excerpts[ident] = (name, *model)
            print(f"{name}: native overhead from {len(model[2])} owned tile references")
        elif ident == 2970 and (excerpt := model_excerpt(storage.read, 7748971, 20740, DROWNED_GROUPS)):
            excerpts[ident] = ("Ataal'Byzal", *excerpt)
            print(f"{name}: Ataal'Byzal overhead excerpt from {len(excerpt[2])} owned tile references")
        else:
            print(f"{name}: no complete local tile set")
    result = render(data, excerpts)
    if args.check:
        if args.out.read_text(encoding="utf-8") != result:
            parser.exit(1, f"{args.out} is stale.\n")
    else:
        args.out.write_text(result, encoding="utf-8")


if __name__ == "__main__":
    main()
