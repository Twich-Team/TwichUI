#!/usr/bin/env python3
"""Writes TwichUI_Places/Data.lua from ForeverDB's API (https://foreverdb.net), standard library only.

    python3 tools/fetch_places.py [--out TwichUI_Places/Data.lua] [--strict]

The key comes from FOREVERDB_API_KEY, or from a proxy that adds it. The file already there is the fallback: when the
fetch fails or the answer looks wrong it is left exactly as it was and the exit code is 0 (1 with --strict), so a release
never breaks or ships a bad list because of ForeverDB. A key still marked for personal use is refused, since its data may
not be bundled. Data is GPL-3.0 (TwichUI_Places/LICENSE); the key is never printed.
"""
import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

API = "https://api.foreverdb.net/api/v1/"
AGENT = "addon-data-fetch/1.0"
MIN_VENDORS, MIN_TRAINERS = 800, 200     # well under what it held on 2027-01-02 (1109 and 315)
KEEP = 0.9                               # a new copy must have at least this share of the rows already shipped
PAGE = 100
SIDES = {"Alliance": "A", "Horde": "H", "Both": "N", "Neutral": "N"}
# NPCs that stand in the world only during an event are left out. One mark per event, never a list of NPCs.
EVENT_FACTIONS = {909}                          # Darkmoon Faire
EVENT_TITLES = ("hallow's end",)
EVENT_GOODS = {17194, 17402,                    # Winter Veil: Holiday Spices, Greatfather's Winter Ale
               21557, 21747}                    # Lunar Festival: Small Red Rocket, Festival Firecracker
# A real title is words. ForeverDB passes on some as codes such as 'B!4' or '?33C@'; those are blanked, the NPC stays.
TITLE = re.compile(r"(?=.*[A-Za-z]{2})[A-Za-z][A-Za-z '\-.,&()/]*")


class Refused(Exception):
    pass


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):   # the key must not follow to another host
        return None


def get(path, opener=urllib.request.build_opener(NoRedirect)):
    headers = {"User-Agent": AGENT}
    key = os.environ.get("FOREVERDB_API_KEY")
    if key:
        headers["Authorization"] = "Bearer " + key
    for attempt in range(4):
        try:
            with opener.open(urllib.request.Request(API + path, headers=headers), timeout=60) as answer:
                if int(answer.headers.get("X-RateLimit-Remaining") or 9) < 2:
                    time.sleep(60)
                return json.load(answer)
        except urllib.error.HTTPError as error:
            if error.code != 429 or attempt == 3:
                raise Refused(f"{path.split('?')[0]} answered {error.code}") from None
            time.sleep(min(int(error.headers.get("Retry-After") or 60), 120))


def text(value, limit=64):
    value = "".join(c for c in (value or "") if c.isprintable())
    return value.strip()[:limit]


def side(row):
    reaction = row.get("reaction") or {}
    a, h = reaction.get("alliance"), reaction.get("horde")
    if a == "friendly" and h == "friendly":
        return "N"
    if a == "friendly" and h == "hostile":
        return "A"
    if h == "friendly" and a == "hostile":
        return "H"
    return SIDES.get(row.get("side") or row.get("faction"))


def title(value):
    value = text(value, 48)
    return value if TITLE.fullmatch(value) else ""


def seasonal(row):
    """True for a vendor who is only there during an event."""
    if (row.get("reputationFaction") or {}).get("id") in EVENT_FACTIONS:
        return True
    if any(mark in text(row.get("title")).lower() for mark in EVENT_TITLES):
        return True
    return any(line.get("itemId") in EVENT_GOODS for line in row.get("sells") or [])


def place(row, key):
    """The shared fields of one NPC, or None when the row can't be used."""
    ident, name, m, x, y = row.get(key), text(row.get("name"), 48), row.get("mapId"), row.get("x"), row.get("y")
    if not (isinstance(ident, int) and 0 < ident < 2 ** 31 and name and isinstance(m, int) and 0 < m < 2 ** 31):
        return None
    if not all(isinstance(v, (int, float)) and 0 <= v <= 100 for v in (x, y)):
        return None
    return {"id": ident, "name": name, "title": title(row.get("title")), "side": side(row), "map": m, "x": x, "y": y}


def fetch():
    vendors, offset, build = [], 0, None
    while True:
        answer = get(f"vendors?full=1&limit={PAGE}&offset={offset}")
        meta = answer["meta"]
        if "nobody else sees" in meta.get("attribution", ""):
            raise Refused("the key is marked for personal use; change its use on foreverdb.net before bundling")
        build = meta.get("build")
        for row in answer["data"]:
            entry = None if seasonal(row) else place(row, "id")
            if entry:
                # a Forever-seen vendor lists what was seen in Forever; a Classic-only one has only Classic lines
                seen = row.get("seenInForever") is True
                items = {}
                for line in row.get("sells") or []:
                    item = line.get("itemId")
                    if isinstance(item, int) and item > 0 and (line.get("seenInForever") or not seen):
                        items[item] = max(0, int(line.get("price") or 0))
                entry["items"] = sorted(items.items())[:150]
                entry["seen"] = row.get("seenInForever") is True
                vendors.append(entry)
        offset += PAGE
        if offset >= meta["total"] or not answer["data"]:
            break
    trainers = {}
    for profession in get("professions")["data"]:
        slug, label = profession["slug"], text(profession["name"], 32)
        if not re.fullmatch(r"[a-z-]+", slug):
            raise Refused("unexpected profession name")
        for row in get("professions/" + slug)["data"].get("trainers") or []:
            entry = place(row, "npcId")
            if entry and row.get("seenInForever"):
                entry["profession"] = label
                entry["seen"] = True
                trainers[(entry["id"], entry["map"])] = entry
    return {"build": text(build, 24), "vendors": sorted(vendors, key=lambda e: (e["id"], e["map"])),
            "trainers": [trainers[k] for k in sorted(trainers)]}


def lua_string(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def row_lua(e, last):
    fields = [str(e["id"]), lua_string(e["name"]), lua_string(e["title"]), lua_string(e["side"] or ""),
              str(e["map"]), "%g" % e["x"], "%g" % e["y"], "true" if e["seen"] else "false", last]
    return "        { " + ", ".join(fields) + " },"


def render(data):
    lines = ["-- SPDX-License-Identifier: GPL-3.0-only",
             "-- Data from ForeverDB.net (https://foreverdb.net). Written by tools/fetch_places.py; do not edit by hand.",
             f"-- Game build {data['build']}.",
             "-- vendors: { id, name, title, side, map, x, y, seen in Forever, { item id, price in copper, ... } }; trainers: ending in the profession.",
             "if TwichUI then", "    TwichUI.NpcPlaceData = { vendors = {"]
    lines += [row_lua(e, "{" + ",".join(f"{i},{price}" for i, price in e["items"]) + "}") for e in data["vendors"]]
    lines += ["    }, trainers = {"]
    lines += [row_lua(e, lua_string(e["profession"])) for e in data["trainers"]]
    lines += ["    } }", "end", ""]
    return "\n".join(lines)


def shipped_counts(old):
    parts = old.split("trainers = {", 1)
    return tuple(len(re.findall(r"^        \{ ", part, re.M)) for part in (parts + [""])[:2])


def check(data, old):
    have_v, have_t = shipped_counts(old)
    for label, rows, floor, have in (("vendors", data["vendors"], MIN_VENDORS, have_v),
                                     ("trainers", data["trainers"], MIN_TRAINERS, have_t)):
        need = max(floor, int(have * KEEP))
        if len(rows) < need:
            raise Refused(f"only {len(rows)} {label}; expected at least {need}")


def main(argv=None, fetcher=fetch):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "TwichUI_Places", "Data.lua"))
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
        print(f"::warning::ForeverDB data not refreshed, keeping the shipped copy: {error}")
        return 1 if args.strict else 0
    with open(args.out + ".tmp", "w", encoding="utf-8", newline="\n") as f:
        f.write(render(data))
    os.replace(args.out + ".tmp", args.out)
    print(f"ForeverDB data written: {len(data['vendors'])} vendors, {len(data['trainers'])} trainers, build {data['build']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
