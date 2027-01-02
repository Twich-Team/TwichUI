#!/usr/bin/env python3
"""Writes TwichUI_Places/Loot.lua (dungeon and raid loot, drop chances, entrances) from ForeverDB's API, standard
library only.

    python3 tools/fetch_dungeons.py [--out TwichUI_Places/Loot.lua] [--strict]

Same key, license and fallback rule as tools/fetch_places.py: a failed or odd fetch leaves the shipped copy as it was.
Kept with names: boss drops of Uncommon quality or better seen in Forever, trash drops of Rare or better, and Rare or better
Classic rows Forever players have not seen yet. Every other drop is listed by id only.
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # the workflow runs this with -I
from fetch_places import Refused, get, lua_string, text  # noqa: E402

QUALITY = {"Uncommon": 2, "Rare": 3, "Epic": 4, "Legendary": 5}
MIN_INSTANCES, MIN_DROPS, MIN_ENTRANCES = 30, 2500, 30    # well under what it held on 2027-01-02
KEEP = 0.9


def num(value, low, high):
    return value if type(value) in (int, float) and low <= value <= high else None


def drop(row, trash):
    """(item id, name, quality or 0, chance or None, kills; 0 marks a Classic figure). Quality 0 marks a drop that is
    only named by id: the addon uses it to keep (or move) an item its own reference already has, never to add one."""
    ident, name, quality = row.get("itemId"), text(row.get("name"), 80), QUALITY.get(row.get("quality"), 0)
    if not (type(ident) is int and 0 < ident < 2 ** 31 and name):
        return None
    seen = row.get("seenInForever") is True
    if quality < 3 and (trash or not seen):
        quality = 0
    if seen:
        chance, kills = num(row.get("dropChancePercent"), 0, 100), num(row.get("dropChanceKills"), 1, 10 ** 7)
        if chance is None or kills is None:
            chance, kills = None, None
    else:
        chance, kills = num(row.get("classicDropChancePercent"), 0, 100), 0
    return ident, name, quality, chance, kills


def entrance(row):
    m, x, y = row.get("uiMapId"), num(row.get("x"), 0, 100), num(row.get("y"), 0, 100)
    return (m, x, y) if type(m) is int and 0 < m < 2 ** 31 and x is not None and y is not None else None


def instance(data):
    ident, name = data.get("id"), text(data.get("name"), 64)
    if not (type(ident) is int and 0 < ident < 2 ** 31 and name):
        return None
    out = {"id": ident, "name": name, "raid": data.get("kind") == "raid", "bosses": [],
           "entrances": [e for e in map(entrance, data.get("entrances") or []) if e]}
    for boss in data.get("bosses") or []:
        drops = [d for d in (drop(r, False) for r in boss.get("loot") or []) if d]
        encounter = boss.get("encounterId")
        out["bosses"].append({"name": text(boss.get("name"), 64), "encounter": encounter if type(encounter) is int else 0,
                              "drops": [d for d in drops if d[2]], "also": [d for d in drops if not d[2]]})
    trash = [d for d in (drop(r, True) for r in data.get("trashLoot") or []) if d]
    out["trash"], out["trashAlso"] = [d for d in trash if d[2]], [d for d in trash if not d[2]]
    return out if out["bosses"] else None


def fetch():
    listed, offset = [], 0
    while True:
        answer = get(f"dungeons?limit=100&offset={offset}")
        if "nobody else sees" in answer["meta"].get("attribution", ""):
            raise Refused("the key is marked for personal use; change its use on foreverdb.net before bundling")
        listed += answer["data"]
        offset += len(answer["data"])
        if offset >= answer["meta"]["total"] or not answer["data"]:
            break
    instances, build = [], ""
    for row in listed:
        if type(row.get("id")) is not int or not (row.get("announced") or row.get("entrances")):
            continue
        answer = get(f"dungeons/{row['id']}?loot=full")
        build = text(answer["meta"].get("build"), 24)
        entry = instance(answer["data"])
        if entry:
            instances.append(entry)
    return {"build": build, "instances": sorted(instances, key=lambda e: e["id"])}


def drop_lua(d):
    ident, _, _, chance, kills = d
    if chance is None:
        return str(ident)
    return "{%d,%g,%d}" % (ident, chance, kills)


def render(data):
    items = {}
    for inst in data["instances"]:
        for drops in [b["drops"] for b in inst["bosses"]] + [inst["trash"]]:
            for d in drops:
                items[d[0]] = (d[1], d[2])
    lines = ["-- SPDX-License-Identifier: GPL-3.0-only",
             "-- Data from ForeverDB.net (https://foreverdb.net). Written by tools/fetch_dungeons.py; do not edit by hand.",
             f"-- Game build {data['build']}.",
             "-- boss: { name, encounter id, drops, other item ids it drops }. items: [id] = { name, quality }. A drop is an item id, or { id, chance in percent, kills counted }; kills 0 marks a",
             "-- Classic figure Forever players have not confirmed. entrances: { instance id, map, x, y, name, dungeon or raid } in percent.",
             "if TwichUI then", "    TwichUI.ForeverLootData = { items = {"]
    lines += ["        [%d]={%s,%d}," % (i, lua_string(n), q) for i, (n, q) in sorted(items.items())]
    lines += ["    }, instances = {"]
    for inst in data["instances"]:
        lines.append("        { id = %d, name = %s, raid = %s, bosses = {" %
                     (inst["id"], lua_string(inst["name"]), "true" if inst["raid"] else "false"))
        for b in inst["bosses"]:
            lines.append("            { %s, %d, {%s}, {%s} }," %
                         (lua_string(b["name"]), b["encounter"], ",".join(map(drop_lua, b["drops"])),
                          ",".join(str(d[0]) for d in b["also"])))
        lines.append("        }, trash = {%s}, trashAlso = {%s} }," %
                     (",".join(map(drop_lua, inst["trash"])), ",".join(str(d[0]) for d in inst["trashAlso"])))
    lines += ["    }, entrances = {"]
    for inst in data["instances"]:
        kind = "raid" if inst["raid"] else "dungeon"
        lines += ["        { %d, %d, %g, %g, %s, %s }," % (inst["id"], m, x, y, lua_string(inst["name"]), lua_string(kind))
                  for m, x, y in inst["entrances"]]
    lines += ["    } }", "end", ""]
    return "\n".join(lines)


def counts(data):
    return (len(data["instances"]),
            sum(len(b["drops"]) for i in data["instances"] for b in i["bosses"]),
            sum(len(i["entrances"]) for i in data["instances"]))


def check(data, old):
    body = old.split("instances = {", 1)[-1]
    loot, _, places = body.partition("entrances = {")
    have = (loot.count("        { id = "), 0, places.count("        { "))
    for label, got, floor, had in zip(("instances", "boss drops", "entrances"), counts(data),
                                      (MIN_INSTANCES, MIN_DROPS, MIN_ENTRANCES), have):
        need = max(floor, int(had * KEEP))
        if got < need:
            raise Refused(f"only {got} {label}; expected at least {need}")


def main(argv=None, fetcher=fetch):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "TwichUI_Places", "Loot.lua"))
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args(argv)
    try:
        with open(args.out, encoding="utf-8") as f:
            old = f.read()
    except FileNotFoundError:
        old = ""
    try:
        data = fetcher()
        check(data, old)
    except Exception as error:     # anything wrong keeps the shipped copy
        print(f"::warning::ForeverDB loot not refreshed, keeping the shipped copy: {error}")
        return 1 if args.strict else 0
    with open(args.out + ".tmp", "w", encoding="utf-8", newline="\n") as f:
        f.write(render(data))
    os.replace(args.out + ".tmp", args.out)
    print("ForeverDB loot written: %d instances, %d boss drops, %d entrances, build %s" % (*counts(data), data["build"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
