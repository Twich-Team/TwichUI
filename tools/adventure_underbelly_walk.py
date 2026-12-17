#!/usr/bin/env python3
"""Verify the Dalaran Underbelly ritual corridor against the offline client mesh."""

import argparse
from itertools import product
import json
from math import cos, floor, radians, sin
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from types import SimpleNamespace

from adventure_wailing_walk import casc, corridor_paths, extract, pack, tnm, wowfiles


BUILD = "1.60.1.71427"
WDT, WMO, PLACEMENT = 6982267, 7116370, 69298959
GROUPS = (7118359, 7118360, 7118372, 7118376, 7118380, 7118384, 7118388, 7118389, 7118390, 7118422, 7118426)
WIDTH, HEIGHT = 1002, 668
# These independently observed encounter areas occupy different floors at the same XY.
ATREXIS = (241.95, 318.02, 58.114)
LYN = (227.4, 186.81, 60.214)
LYN_OTHER_LEVELS = (43.464, 76.364)
SOURCES = (
    "https://github.com/JIVESCORP/eg-link-output-wowf/tree/d74e924305bd6b602a99ee6973e0d3b0c6b6ea89/data/wowf/1.60.1.71346",
    "https://www.wowhead.com/forever/guide/city-of-dalaran-dungeon-overview-location-rewards",
    "https://mobalytics.gg/wow-forever/profile/rampagewow-1zhvs5/dungeons/city-of-dalaran-dungeon-guide",
)
OUTPUT = Path(__file__).resolve().parents[1] / "assets/adventure-center/cartography/evidence/underbelly-ritual-route.json"


def model(storage):
    _, object_file = wowfiles.wdt_tiles(storage.read(WDT))[(31, 31)]
    _, models = wowfiles.adt_placements(storage.read(object_file))
    placements = [row for row in models if row["fdid"] == WMO and row["uid"] == PLACEMENT]
    if len(placements) != 1 or placements[0]["scale"] != 1:
        raise ValueError("Dalaran's reviewed model placement changed")
    placement = placements[0]
    matrix, offset = wowfiles.placement_matrix(placement["pos"], placement["rot"], placement["scale"])
    all_groups, flags = wowfiles.wmo_root(storage.read(WMO))
    if not set(GROUPS).issubset(all_groups):
        raise ValueError("Dalaran's reviewed sewer groups changed")
    objects = SimpleNamespace(verts=[], tris=[], areas=[])
    extent = []
    angle = radians(-75)

    def rotated(x, y):
        return x * cos(angle) - y * sin(angle), x * sin(angle) + y * cos(angle)

    for group in GROUPS:
        points, faces, _ = wowfiles.wmo_group(storage.read(group), flags)
        base = len(objects.verts) // 3
        for point in wowfiles.transform(points, matrix, offset):
            objects.verts.extend(point)
        for face in faces:
            objects.tris.extend(base + vertex for vertex in face)
            objects.areas.append(extract.AREA_GROUND)
            p, q, r = (points[i] for i in face)
            xy = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
            xz = (q[0] - p[0]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[0] - p[0])
            yz = (q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1])
            if xy > .05 and abs(xz) + abs(yz) <= 3 * xy:
                extent.extend(rotated(x, y) for x, y, _ in (p, q, r))

    # Register to the same fixed rectangle as the reviewed illustrated chart.
    xs, ys = zip(*extent)
    left, right, bottom, top = min(xs), max(xs), min(ys), max(ys)
    scale = min((WIDTH - 56) / (right - left), (HEIGHT - 56) / (top - bottom))

    def project(point):
        x, y, _ = point
        dx, dy = x - offset[0], y - offset[1]
        rx, ry = rotated(dx * matrix[0][0] + dy * matrix[1][0], dx * matrix[0][1] + dy * matrix[1][1])
        return [round(.5 + (rx - (left + right) / 2) * scale / WIDTH, 7),
                round(.5 + ((top + bottom) / 2 - ry) * scale / HEIGHT, 7)]

    return objects, project


def bake(objects, output):
    def indexes(values):
        return sorted({floor((tnm.ORIGIN - value) / tnm.TILE) for value in values})

    names = []
    for tx, ty in product(indexes(objects.verts[1::3]), indexes(objects.verts[::3])):
        name = f"{tx}_{ty}"
        extract.write_tile(str(output / f"{name}.tin"), [], objects, [])
        names.append(name)
    env = {key: value for key, value in os.environ.items() if not key.startswith("NAV_")}
    env.update(NAV_CELLS="1800", NAV_REGION_MIN="100", NAV_REGION_MERGE="200", NAV_EDGE_ERROR="1")
    builder = Path(__file__).resolve().parent / "navbake/build/navbuild"
    subprocess.run([str(builder), str(output), str(output), *names], env=env, check=True)
    tiles = [pack.Tile(tnm.load(str(path))) for path in sorted(output.glob("*.tnm"))]
    return {tile.key: tile for tile in tiles if tile.polys}


def review(tiles, project):
    alternatives = {f"different elevation {z}": (*LYN[:2], z) for z in LYN_OTHER_LEVELS}
    stops = {"Atrexis": ATREXIS, "Lyn": LYN, **alternatives}
    for label in alternatives:
        try:
            list(corridor_paths(tiles, stops, [("Atrexis", label)]))
        except ValueError as error:
            if str(error) != "The reviewed corridor endpoints are disconnected.":
                raise
        else:
            raise ValueError(f"A different floor is now reachable at {label}")
    _, _, crossings, points = next(corridor_paths(tiles, stops, [("Atrexis", "Lyn")]))
    return {"build": BUILD, "floor": 1029592, "corridorPortals": crossings,
            "points": [project(point) for point in points], "sources": SOURCES,
            "knownLimitation": "This corridor connects observed fight areas. Dungeon arrival, route to the city, and any exact portal triggers are unverified."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("wow", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    storage = casc.Storage(str(args.wow), "wowf")
    if storage.version != BUILD:
        parser.error("the sewer corridor must be reviewed again for the installed build")
    objects, project = model(storage)
    with TemporaryDirectory(prefix="twichui-underbelly-") as scratch:
        result = json.dumps(review(bake(objects, Path(scratch)), project), ensure_ascii=False, indent=2) + "\n"
    if args.check:
        if OUTPUT.read_text() != result:
            parser.error("the measured corridor differs from the reviewed data")
    else:
        OUTPUT.write_text(result)


if __name__ == "__main__":
    main()
