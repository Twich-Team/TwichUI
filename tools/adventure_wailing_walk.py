#!/usr/bin/env python3
"""Reproduce the published Wailing Caverns corridor previews from a local Forever installation.

Uses the existing offline navbake tool and client collision assets only. It emits geometry
for the review and leaves everything in the installation untouched.
"""

import argparse
from collections import defaultdict
from functools import cache
from heapq import heappop, heappush
from itertools import product
from math import dist, floor
import os
from pathlib import Path
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parent / "navbake"))
import casc
import extract
import pack
import tnm
import wowfiles


WDT, WMO = 791429, 7952328
VERIFIED_BUILDS = ("1.60.1.71346", "1.60.1.71427")
# Elevations select the documented lower eastern passage or the upper Serpentis chamber.
# The boss XY values match the observed areas. The west end of the southern passage
# is a stopping point before the jump, with no path drawn across it.
STOPS = {
    "Entrance": (-162.67, 132.74, -73.7),
    "Anacondra": (-55.26, 274.70, -92.8),
    "Kresh": (-10.0, 239.34, -106.2),
    "Cobrahn": (-151.14, 414.37, -72.8),
    "East fork": (-25.8, 145.5, -104.9),
    "Pythas": (36.81, -241.06, -79.6),
    "Skum": (-284.98, -313.11, -69.3),
    "Ledge": (-291.9, -2.4, -57.8),
    "Far ledge": (-287.8, 4.0, -63.7),
    "Serpentis": (-119.24, -25.32, -28.6),
    "Verdan": (-81.91, 32.2, -31.1),
    "Mutanus": (136.79, 254.50, -100.4),
}
WALKS = (("Entrance", "Anacondra"), ("Anacondra", "Kresh"), ("Kresh", "Cobrahn"), ("Cobrahn", "East fork"),
         ("East fork", "Pythas"), ("Pythas", "Skum"), ("Skum", "Ledge"), ("Far ledge", "Serpentis"),
         ("Serpentis", "Verdan"), ("East fork", "Entrance"), ("Entrance", "Mutanus"))


def confirm_anchor_levels(root):
    chunks = {tag: root[start:start + size] for tag, start, size in wowfiles.chunks(root)}
    models = [row[0] for row in struct.iter_unpack("<I", chunks["MODI"])]
    placed = defaultdict(list)
    for flags, x, y, z, *_ in struct.iter_unpack("<I8fI", chunks["MODD"]):
        index = flags & 0xFFFFFF
        if index < len(models):
            placed[models[index]].append((-x, -y, z))
    # The instance portal and the raptor, serpent and thunder ritual props distinguish
    # the reviewed encounter levels from overlapping surfaces at the same XY.
    for name, display, radius in (("Entrance", 197007, 9), ("Anacondra", 202800, 22),
                                  ("Cobrahn", 202803, 27), ("Pythas", 202806, 17)):
        x, y, z = STOPS[name]
        if not any(dist((x, y), (px, py)) <= radius and abs(z - pz) <= 6 for px, py, pz in placed[display]):
            raise ValueError(f"The authored landmark for {name} no longer matches the reviewed elevation.")


def bake(game, directory):
    storage = casc.Storage(str(game), "wowf")
    if storage.version not in VERIFIED_BUILDS:
        raise ValueError("This route must be reviewed again against the new collision build.")
    placements = wowfiles.adt_placements(storage.read(WDT))[1]
    if (len(placements) != 1 or placements[0]["fdid"] != WMO or placements[0]["scale"] != 1
            or placements[0]["rot"] != (0, 0, 0) or placements[0]["pos"] != (0, 0, 0)):
        raise ValueError("Wailing Caverns model placement changed.")

    root = storage.read(WMO)
    confirm_anchor_levels(root)
    groups, flags = wowfiles.wmo_root(root)
    if groups != list(range(7953467, 7953490)):
        raise ValueError("Wailing Caverns collision model groups changed.")
    objects = SimpleNamespace(verts=[], tris=[], areas=[])
    volumes = []
    for file in groups:
        points, faces, liquids = wowfiles.wmo_group(storage.read(file), flags)
        base = len(objects.verts) // 3
        for x, y, z in points:
            objects.verts.extend((-x, -y, z))
        for face in faces:
            objects.tris.extend(base + vertex for vertex in face)
            objects.areas.append(extract.AREA_GROUND)
        for kind, quads in liquids:
            if kind == wowfiles.HAZARD:
                raise ValueError("Unexpected hazardous fluid in the reviewed collision mesh.")
            for points, z in quads:
                corners = [(-x, -y) for x, y in points]
                base = len(objects.verts) // 3
                for x, y in corners:
                    objects.verts.extend((x, y, z))
                objects.tris.extend((base, base + 1, base + 2, base, base + 2, base + 3))
                objects.areas.extend((extract.AREA_WATER, extract.AREA_WATER))
                volumes.append((corners, z - 12, z - 1.5, extract.AREA_WATER))

    def tile_indices(values):
        return sorted({floor((tnm.ORIGIN - value) / tnm.TILE) for value in values})

    names = []
    for x, y in product(tile_indices(objects.verts[1::3]), tile_indices(objects.verts[::3])):
        name = f"{x}_{y}"
        extract.write_tile(str(directory / f"{name}.tin"), [], objects, volumes)
        names.append(name)
    env = {k: v for k, v in os.environ.items() if not k.startswith("NAV_")}
    env.update(NAV_CELLS="900", NAV_REGION_MIN="100", NAV_REGION_MERGE="200", NAV_EDGE_ERROR="1")
    builder = Path(__file__).resolve().parent / "navbake/build/navbuild"
    subprocess.run([str(builder), str(directory), str(directory), *names], env=env, check=True, stdout=sys.stderr)
    tiles = [pack.Tile(tnm.load(str(p))) for p in sorted(directory.glob("*.tnm"))]
    return {tile.key: tile for tile in tiles if tile.polys}


def middle(a, b):
    return tuple((x + y) / 2 for x, y in zip(a, b))


def inside(points, x, y):
    edges = list(zip(points, (*points[1:], points[0])))
    sides = [(r - p) * (y - q) - (s - q) * (x - p) for (p, q, _), (r, s, _) in edges]
    return min(sides) >= -1e-5 or max(sides) <= 1e-5


def signed_cross(ax, ay, bx, by):
    return ax * by - ay * bx


def crosses(a, b, portal, after):
    (lx, ly, _), (rx, ry, _) = portal
    dx, dy = b[0] - a[0], b[1] - a[1]
    ex, ey = rx - lx, ry - ly
    sx, sy = lx - a[0], ly - a[1]
    area = signed_cross(dx, dy, ex, ey)
    if abs(area) < 1e-9:
        return None
    f, g = signed_cross(sx, sy, ex, ey) / area, signed_cross(sx, sy, dx, dy) / area
    return f if after - 1e-6 <= f <= 1 + 1e-6 and -1e-6 <= g <= 1 + 1e-6 else None


def straighten(portals, start, goal):
    # Accept a shortcut only if it crosses every intermediate portal in order.
    points = [start, *(middle(*portal) for portal in portals), goal]
    selected, at = [start], 0
    while at < len(points) - 1:
        for section in range(len(points) - 1, at, -1):
            fraction = -1e-6
            for portal in portals[at:section - 1]:
                fraction = crosses(points[at], points[section], portal, fraction)
                if fraction is None:
                    break
            else:
                selected.append(points[section])
                at = section
                break
    return selected


def corridor_paths(tiles, stops, walks, allow_adjacent=()):
    @cache
    def vertices(node):
        key, i = node
        tile = tiles[key]
        return tuple(tile.m.world(v) for v in tile.polys[i].verts)

    @cache
    def center(node):
        points = vertices(node)
        return tuple(sum(point[i] for point in points) / len(points) for i in range(3))

    adjacency = defaultdict(dict)
    for key, tile in tiles.items():
        for polygon, links in enumerate(tile.adj):
            node = (key, polygon)
            points = vertices(node)
            for edge, neighbor in links:
                adjacency[node][(key, neighbor)] = (points[edge], points[(edge + 1) % len(points)])
    for key, polygon, _, neighbor, other_polygon, _, direction, low, high, z in pack.link_tiles(tiles):
        mesh = tiles[key].m
        if direction == 1:
            portal = ((mesh.wxmin + low * mesh.cs, mesh.wymin, z), (mesh.wxmin + high * mesh.cs, mesh.wymin, z))
        else:
            portal = ((mesh.wxmax, mesh.wymin + low * mesh.cs, z), (mesh.wxmax, mesh.wymin + high * mesh.cs, z))
        first, second = (key, polygon), (neighbor, other_polygon)
        adjacency[first][second] = adjacency[second][first] = portal

    def locate(label):
        x, y, z = stops[label]
        choices = []
        for node in adjacency:
            cx, cy, cz = center(node)
            if abs(cz - z) > 6 or dist((x, y), (cx, cy)) > 36:
                continue
            contained = inside(vertices(node), x, y)
            if contained or label in allow_adjacent and dist((x, y), (cx, cy)) < 3:
                d = abs(cz - z) + .04 * dist((x, y), (cx, cy))
                choices.append((d, node, (x, y, cz) if contained else (cx, cy, cz)))
        if not choices:
            raise ValueError(f"The reviewed location for {label} is absent.")
        _, node, point = min(choices)
        return node, point

    def portals_between(start, goal):
        distances, pending, parents = {start: 0}, [(0, start)], {}
        while pending:
            cost, node = heappop(pending)
            if node == goal:
                break
            if cost > distances[node]:
                continue
            for neighbor, side in adjacency[node].items():
                tile, polygon = neighbor
                point = middle(*side)
                bias = pack.FACTOR[tiles[tile].polys[polygon].area]
                distance = cost + bias * (dist(center(node), point) + dist(point, center(neighbor)))
                if distance < distances.get(neighbor, float("inf")):
                    distances[neighbor], parents[neighbor] = distance, node
                    heappush(pending, (distance, neighbor))
        if goal not in distances:
            raise ValueError("The reviewed corridor endpoints are disconnected.")
        sides = []
        while goal != start:
            first = parents[goal]
            sides.append(adjacency[first][goal])
            goal = first
        return sides[::-1]

    for start, end in walks:
        first, a = locate(start)
        last, b = locate(end)
        sides = portals_between(first, last)
        points = straighten(sides, a, b)
        if not 1 <= len(sides) <= 200 or not 2 <= len(points) <= 40:
            raise ValueError(f"The {start} to {end} corridor has diverged from the reviewed mesh.")
        yield start, end, len(sides), points


def reviewed_walks(tiles):
    for start, end, portals, points in corridor_paths(tiles, STOPS, WALKS, allow_adjacent=("Ledge",)):
        print(f"{start} to {end}: {portals} verified portal crossings")
        print(", ".join(f"{{ {(1089 - 2 * y) / 1841:.6f}, {(387 - 2 * x) / 1177:.6f} }}" for x, y, _ in points))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game", type=Path, help="root of the local WoW installation")
    args = parser.parse_args()
    with TemporaryDirectory(prefix="twichui-wailing-walk-") as directory:
        reviewed_walks(bake(args.game, Path(directory)))


if __name__ == "__main__":
    main()
