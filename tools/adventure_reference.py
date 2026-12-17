#!/usr/bin/env python3
"""Build TwichUI's sourced Forever catalog from pinned reference and observation data.

Reads AllTheThings as text and recorded loot snapshots as JSON. No third-party Lua is executed.
"""
from argparse import ArgumentParser
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
import csv
import hashlib
import json
import re

COMMIT = "f2d18b1e5e57e828424a84f11b074552dae8b9e9"
ATT_SHA256 = "0ff0904275ef3f8748e301fa64a6f1845746140d98e12550bee57fec142df385"
CLIENT_BUILD = "1.60.1.71427"
OBSERVATION_BUILD = "1.60.1.71346"
EG_COMMIT = "cc1a3c7a35079b9d1b5e4fdbbd742d7fbaad036a"
RAID_HOTFIX_COMMIT = "10a59951564df3202e9765eb305c0465c7966eb0"
RAID_HOTFIX_SHA256 = "819e478c39c3f08210f00a8b4d3c7d08e4dcd38a3e358bf2303a1cc37a15b973"
POLESTAR_COMMIT = "1b8267e893b36f49d790893c83a33665fe2ae9de"
POLESTAR_SHA256 = "48e926ae17e8b89ff2743394b619827edce6d8e505e5fcabc2a86532b7c82203"
# Post-launch Forever clients with encounter and roll exports at this revision, newest first.
EG_LIVE_HISTORY = (71309, 71139, 71091, 71037, 70959, 70938, 70888, 70862, 70790)
EG_QUEST_CACHE_HISTORY = (71309, 71139)
DUNGEONS = {
    "shadowfang keep": 33, "the stockade": 34, "the deadmines": 36, "wailing caverns": 43,
    "razorfen kraul": 47, "blackfathom deeps": 48, "uldaman": 70, "gnomeregan": 90,
    "the temple of atal'hakkar": 109, "razorfen downs": 129, "scarlet monastery": 189,
    "zul'farrak": 209, "blackrock spire": 229, "blackrock depths": 230, "scholomance": 289,
    "stratholme": 329, "maraudon": 349, "ragefire chasm": 389, "dire maul": 429,
    "city of dalaran": 2959, "the drowned city": 2970, "blackmaw hold": 2974,
    "alcaz prison": 2994, "excavation site - wetlands": 2998, "ruins of lordaeron": 2999,
    "the shaper's terrace": 3001, "krol'dok stronghold": 3039, "hall of thanes": 3065,
    "1.0 - onyxia's lair": 249, "1.0 - hyjal summit": 2981, "1.0 - barrow deeps": 3052,
}
MAPS = {
    "IRONFORGE": 1455, "DUN_MOROGH": 1426, "STORMWIND_CITY": 1453, "STORMWIND": 1453,
    "ORGRIMMAR": 1454, "THUNDER_BLUFF": 1456, "UNDERCITY": 1458, "DARNASSUS": 1457,
    "DUROTAR": 1411, "MULGORE": 1412, "THE_BARRENS": 1413, "TIRISFAL_GLADES": 1420,
    "SILVERPINE_FOREST": 1421, "WESTFALL": 1436, "WETLANDS": 1437, "DUSKWOOD": 1431,
    "TANARIS": 1446, "FERALAS": 1444, "DESOLACE": 1443, "AZSHARA": 1447,
    "DUSTWALLOW_MARSH": 1445, "HILLSBRAD_FOOTHILLS": 1424, "ALTERAC_MOUNTAINS": 1416,
    "BURNING_STEPPES": 1428, "SEARING_GORGE": 1427, "BADLANDS": 1418,
    "WESTERN_PLAGUELANDS": 1422, "EASTERN_PLAGUELANDS": 1423, "WINTERSPRING": 1452,
    "FELWOOD": 1448, "MOONGLADE": 1450, "SILITHUS": 1451, "UNGORO_CRATER": 1449,
    "STRANGLETHORN_VALE": 1434, "ASHENVALE": 1440, "LOCH_MODAN": 1432,
}
HEAD = re.compile(r"^(\w+)\(([0-9A-Za-z_]+)(?:,\s*\{|\))")
FACTION_QUEST = re.compile(r"^(allianceQuestData|hordeQuestData)\s*=\s*(q\(.+)$")
FIELD = re.compile(r"^(\w+)\s*=\s*(.+?)\s*,?\s*$")
COORD = re.compile(r"\{\s*(\d+(?:\.\d+)?)\s*,\s*(\d+(?:\.\d+)?)\s*,\s*MAP\.(\w+)\s*\}")
LONG_COMMENT = re.compile(r"--\[(=*)\[.*?\]\1\]", re.S)
TAG = re.compile(r"\s+<[^>]+>\s*$")
QUEST_ONLY = re.compile(r"\s*\(P?QI!?\)", re.I)
QUEST_STARTER = re.compile(r"\s*\(QS!?\)", re.I)
COLLECTIBLE = re.compile(r"\s+\([A-Z ]+!\)$")
OBJECT = re.compile(r'\{\s*"o",\s*\d+\s*\}')
ITEM_PROVIDER = re.compile(r'\{\s*"i",\s*([1-9]\d*)\s*\}')
ITEM_COST = re.compile(r'\{\s*"i",\s*([1-9]\d*),\s*([1-9]\d*)\s*\},?')
ENCOUNTER_ROLL = re.compile(r"encounter:(\d+)\|threshold:[2-8]")
QUEST_TITLE_TAGS = re.compile(r"(?:\s+\[(?:A|H|Alliance|Horde)\]|\s+\(\d+/\d+\))+$", re.I)
RECIPE_POOL = re.compile(r"^local ([A-Z_]+_RECIPE_BOSSES) = \{[^\n]*\n(.*?)^\};", re.M | re.S)
POOL_MEMBER = re.compile(r"^\s*(\d+),\s*--\s*(.*?)\s*$", re.M)
RECIPE_PROFESSIONS = {"BLACKSMITHING", "LEATHERWORKING", "TAILORING"}
# The released reference puts these quests under the shared Spire, while their
# NPCs, objects, and exact prerequisites establish the Upper wing.
UPPER_SPIRE_QUESTS = {
    4734, 4735, 4764, 4765, 4766, 4768, 4769, 4974, 5102, 5126, 5127, 5160, 5161,
    6502, 6569, 6602, 7761, 84377, 97883,
}

# Positive Forever WoWhead Looter observations. Each scope records an exact
# encounter and creature ID with visible observations on that item's page.
# These are acquisition records, independent of DungeonJournal's claims.
PUBLISHED_RECIPE_DROPS = (
    (33, 3914, "Rethilgore", 253904, 253906),
    (33, 4278, "Commander Springvale", 253948),
    (34, 1696, "Targorr the Dread", 253940, 253942, 253944, 253948),
    (34, 1663, "Dextren Ward", 253976, 253982),
    (34, 1666, "Kam Deepfury", 253980),
    (36, 639, "Edwin VanCleef", 253940, 253942, 253944, 253946, 253948),
    (36, 647, "Captain Greenskin", 253902),
    (43, 5775, "Verdan the Everliving", 253940, 253948),
    (47, 4422, "Agathelos the Raging", 253976),
    (48, 4831, "Lady Sarevess", 253940, 253944, 253946, 253948),
    (48, 12902, "Lorgus Jett", 253976),
    (90, 7079, "Viscous Fallout", 7091, 253978, 253980, 253982, 253984, 253986),
    (189, 3974, "Houndmaster Loksey", 253976, 253980, 253984),
    (189, 4543, "Bloodmage Thalnos", 253986),
    (389, 11517, "Oggleflint", 253906),
    (429, 13280, "Hydrospawn", 7091),
)
# Multiple positively recorded non-encounter mobs in the same Forever dungeon.
# Both item identities also appear in the post-launch EG player item cache.
PUBLISHED_ZONE_DROPS = (
    (3001, 287037, "Shaper's Robe"),
    (3001, 287040, "Dinosaur Hide Belt"),
)
# Positive Forever loot records for object 179564, identified by the pinned ATT Dire Maul reference.
PUBLISHED_TRIBUTE_DROPS = (
    (8766, "Morning Glory Dew", "Forever Drop Rate"),
    (8952, "Roasted Quail", "Forever Drop Rate"),
    (13444, "Major Mana Potion", "Wowhead Forever"),
    (13446, "Major Healing Potion", "Forever Drop Rate"),
)
# Optional encounter confirmed by Blizzard. The first recorded kill's three
# acquisitions are reported with server item links by Umbral Market.
PUBLISHED_RAID_DROPS = (
    (3052, 3488, 259913, "Umbrinoth", 278913, "Umbrinoth's Heart"),
    (3052, 3488, 259913, "Umbrinoth", 278946, "Deepburn Mantle"),
    (3052, 3488, 259913, "Umbrinoth", 278988, "Legionmaster's Handgrips"),
)

def number(value):
    return int(value) if value.isascii() and value.isdigit() and 0 < int(value) < 2**31 else None

def split_line(line):
    # ATT's names and factual field labels are placed in trailing comments.
    code, _, comment = line.partition("--")
    return code.strip(), comment.strip()

def item_cost(lines, start, depth):
    items = []
    for index in range(start, len(lines)):
        line = lines[index].expandtabs(4)
        code, _ = split_line(line)
        if not code:
            continue
        if len(line) - len(line.lstrip()) <= depth:
            break
        match = ITEM_COST.fullmatch(code)
        if not match:
            return []
        items.append([int(value) for value in match.groups()])
    return items

def parse(path):
    rows = []
    stack = []
    lines = LONG_COMMENT.sub("", path.read_text(encoding="utf-8-sig")).splitlines()
    for index, line in enumerate(lines):
        code, label = split_line(line)
        if not code:
            continue
        depth = len(line.expandtabs(4)) - len(line.expandtabs(4).lstrip())
        while stack and stack[-1][0] >= depth:
            stack.pop()
        if code == "{" and index + 1 < len(lines) and FACTION_QUEST.match(split_line(lines[index + 1])[0]):
            stack.append((depth, {"call": "quest_pair", "key": str(index), "quests": []}))
            continue
        side = None
        if m := FACTION_QUEST.match(code):
            side, code = ("Alliance" if m[1] == "allianceQuestData" else "Horde"), m[2]
        if m := HEAD.match(code):
            call, key = m.groups()
            record = {"call": call, "key": key, "name": TAG.sub("", label)}
            record["parents"] = tuple(row for _, row in stack)
            if side and (pair := parent(record, "quest_pair")):
                record["questSide"] = side
                pair["quests"].append(record)
            rows.append(record)
            if re.match(r"^\w+\([\w]+,\s*\{\s*$", code):
                stack.append((depth, record))
        elif stack and (m := FIELD.match(code)):
            field, value = m.groups()
            stack[-1][1][field] = (value, label)
            if field == "cost" and value == "{":
                stack[-1][1]["costItems"] = item_cost(lines, index + 1, depth)
    return rows

def parent(row, *calls):
    return next((p for p in reversed(row["parents"]) if p["call"] in calls), None)

def released_reference(row):
    for node in (*row["parents"], row):
        timeline = node.get("timeline", ("", ""))[0]
        if "REMOVED" in timeline or ("CREATED_" in timeline and "ADDED_" not in timeline):
            return False
    return True

def upper_spire_wing(row, instance):
    if instance == 229 and any(p["key"] == "UPPER_BLACKROCK_SPIRE" for p in row["parents"]):
        return 1229

def quest_record(row, objectives, rewards, wing=None):
    row = {**(parent(row, "quest_pair") or {}), **row}
    name = row["name"]
    qg, giver = row.get("qg", ("", ""))
    objective = " · ".join(dict.fromkeys(objectives)) or None
    prereq = [number(match) for match in re.findall(r"\d+", row.get("sourceQuest", row.get("sourceQuests", ("", "")))[0])]
    location = None
    if m := COORD.fullmatch(row.get("coord", ("", ""))[0]):
        x, y, area = m.groups()
        if area in MAPS and 0 < float(x) < 100 and 0 < float(y) < 100:
            location = [MAPS[area], round(float(x) / 100, 5), round(float(y) / 100, 5)]
    return {"id": number(row["key"]), "name": name, "giver": number(qg), "start": TAG.sub("", giver) or None,
            "startPoint": location, "min": number(row.get("lvl", ("", ""))[0]),
            "side": row.get("questSide") or {"ALLIANCE_ONLY": "Alliance", "HORDE_ONLY": "Horde"}.get(row.get("races", ("", ""))[0]),
            "goal": objective, "requires": sorted({p for p in prereq if p}), "rewards": sorted(set(rewards)), "wing": wing}

def drop_location(source, row):
    key, call, name = source["key"], source["call"], source["name"]
    if key == "ZONE_DROPS":
        return "trash", ""
    if key == "COMMON_BOSS_DROPS":
        return "shared", ""
    if key == "ATALAI_DEFENDERS":
        return "shared", "Atal'ai Defenders"
    if call == "o" and number(key) and name:
        return "treasure", name
    if key in {"TREASURES", "LOWER_BLACKROCK_SPIRE", "UPPER_BLACKROCK_SPIRE"}:
        provider, label = row.get("provider", ("", ""))
        if OBJECT.fullmatch(provider):
            return "treasure", label
    if call in {"e", "n"} and number(key) and name:
        return "boss", ""
    return None, ""

def quest_drop_candidate(row, quest):
    provider = ITEM_PROVIDER.fullmatch(row.get("provider", ("", ""))[0])
    if not provider:
        return None
    ident = number(provider[1])
    quest_id = number(quest["key"]) if quest else number(row.get("questID", ("", ""))[0])
    npc, name = row.get("cr", ("", ""))
    if not npc and not quest and (encounter := parent(row, "e", "n")):
        npc = encounter.get("creatureID", ("", ""))[0] if encounter["call"] == "e" else encounter["key"]
        name = encounter["name"]
    npc = number(npc)
    if ident and quest_id and npc and name:
        return ident, quest_id, npc, TAG.sub("", name)
    return None

def catalog(folder):
    data = {}
    for stem, instance in DUNGEONS.items():
        rows = parse(folder / (stem + ".lua"))
        roots = [row for row in rows if row["call"] == "instanceroot"]
        if len(roots) != 1:
            raise ValueError(f"{stem}: expected one instance header")
        bosses, drops, quests = {}, set(), {}
        starters, assemblies, loot_details, quest_drops = set(), {}, {}, set()
        goals, rewards = defaultdict(list), defaultdict(list)
        for row in rows:
            call, name = row["call"], row["name"]
            ident = number(row["key"])
            ancestors = row["parents"]
            if not ident or not ancestors or ancestors[0]["call"] != "instanceroot":
                continue
            if not released_reference(row):
                continue
            wing = upper_spire_wing(row, instance)
            quest = parent(row, "q")
            pair = parent(row, "quest_pair")
            if call == "q" and name and not quest:
                quests[ident] = row
            elif call == "objective":
                if quest and name:
                    goals[quest["key"]].append(name)
                elif pair and name:
                    for variant in pair["quests"]:
                        goals[variant["key"]].append(name)
                if candidate := quest_drop_candidate(row, quest):
                    quest_drops.add(candidate)
            elif call == "i" and name and not QUEST_ONLY.search(name):
                if quest or pair:
                    closest = parent(row, "q", "quest_pair", "objective", "o", "n", "e")
                    if (closest is quest or closest is pair) and not any(row.get(field) for field in ("cost", "cr", "crs")):
                        for recipient in ([quest] if quest else pair["quests"]):
                            rewards[recipient["key"]].append((ident, COLLECTIBLE.sub("", name)))
                    continue
                if any(p["key"] in {"VENDORS", "FACTIONS", "ACHIEVEMENTS", "QUESTS", "PROFESSIONS"} for p in ancestors):
                    continue
                source = parent(row, "e", "n", "o")
                if not source:
                    continue
                kind, label = drop_location(source, row)
                begins_quest = QUEST_STARTER.search(name)
                name = QUEST_STARTER.sub("", name)
                name = COLLECTIBLE.sub("", name)
                if begins_quest and kind:
                    starters.add(ident)
                if source["key"] == "SPECIAL" and "combine" in row.get("description", ("", ""))[0].lower():
                    components = row.get("costItems", [])
                    if len(components) == 2 and components[0][0] != components[1][0]:
                        assemblies[ident] = (name, wing or 0, components)
                if kind == "boss":
                    boss_name = source["name"]
                    encounter = int(source["key"]) if source["call"] == "e" else None
                    npc = number(source.get("creatureID", ("", ""))[0]) if encounter else int(source["key"])
                    bosses[boss_name] = {"name": boss_name, "encounter": encounter, "npc": npc, "wing": wing}
                    drops.add((ident, name, boss_name, kind, label, wing or 0))
                elif kind:
                    drops.add((ident, name, "", kind, label, wing or 0))
        # Keep declared encounter IDs even where ATT has a heading and no loot yet.
        for row in rows:
            if (row["call"] == "e" and number(row["key"]) and row["name"] and row["parents"]
                    and row["parents"][0]["call"] == "instanceroot" and released_reference(row)):
                name = row["name"]
                bosses.setdefault(name, {"name": name, "encounter": int(row["key"]),
                                         "npc": number(row.get("creatureID", ("", ""))[0]), "wing": upper_spire_wing(row, instance)})
        if not drops:
            raise ValueError(f"{stem}: empty drop extraction")
        starter_quests = defaultdict(list)
        for quest in quests.values():
            item = number(quest.get("qs", ("", ""))[0])
            if item in starters:
                starter_quests[item].append(int(quest["key"]))
        for item in sorted(starters):
            authored = starter_quests[item]
            loot_details[item] = {"startsQuest": authored[0] if len(authored) == 1 else 0}
        scoped_drops = {(row[0], row[5]) for row in drops}
        for item, (name, wing, components) in sorted(assemblies.items()):
            if all((part[0], wing) in scoped_drops for part in components):
                drops.add((item, name, "", "assembly", "Assemble from drops", wing))
                loot_details[item] = {"components": components}
        data[instance] = {"journalMap": number(roots[0]["key"]), "encounters": list(bosses.values()),
                          "drops": sorted(drops), "lootDetails": loot_details, "questDropCandidates": sorted(quest_drops),
                          "quests": [quest_record(q, goals[q["key"]], rewards[q["key"]],
                                                  upper_spire_wing(q, instance) or
                                                  (1229 if instance == 229 and int(q["key"]) in UPPER_SPIRE_QUESTS else None))
                                     for q in quests.values()]}
    return data

VENDOR_FILES = ("eastern plaguelands", "western plaguelands", "searing gorge", "stranglethorn vale",
                "azshara", "felwood", "silithus", "tanaris", "winterspring", "mount hyjal")
FACTIONS = {
    "FACTION_FOREVER_THE_WATCHERS": (2819, "The Watchers"),
    "FACTION_FOREVER_GUARDIANS_OF_HYJAL": (2765, "Guardians of Hyjal"),
    "FACTION_BARKSKIN_BURROW": (2747, "Barkskin Burrow"),
    "FACTION_ARGENT_DAWN": (529, "Argent Dawn"),
    "FACTION_THORIUM_BROTHERHOOD": (59, "Thorium Brotherhood"),
    "FACTION_TIMBERMAW_HOLD": (576, "Timbermaw Hold"),
    "FACTION_CENARION_CIRCLE": (609, "Cenarion Circle"),
    "FACTION_HYDRAXIAN_WATERLORDS": (749, "Hydraxian Waterlords"),
    "FACTION_BROOD_OF_NOZDORMU": (910, "Brood of Nozdormu"),
    "FACTION_ZANDALAR_TRIBE": (270, "Zandalar Tribe"),
}
STANDING = {"NEUTRAL": 4, "FRIENDLY": 5, "HONORED": 6, "REVERED": 7, "EXALTED": 8}

def reputation(folder):
    out = {}
    for zone in VENDOR_FILES:
        for row in parse(folder / (zone + ".lua")):
            if row["call"] != "i" or not row["name"] or not number(row["key"]) or not released_reference(row):
                continue
            req = re.fullmatch(r"\{\s*(\w+),\s*(\w+)\s*\}", row.get("minReputation", ("", ""))[0])
            vendor = parent(row, "n")
            if not req or not vendor or not number(vendor["key"]) or not any(p["key"] == "VENDORS" for p in row["parents"]):
                continue
            faction, standing = req.groups()
            if faction not in FACTIONS or standing not in STANDING:
                continue
            ident, name = FACTIONS[faction]
            record = out.setdefault(ident, {"name": name, "rewards": {}})
            item = int(row["key"])
            name = re.sub(r"\s+\([A-Z ]+!\)$", "", row["name"])
            record["rewards"][item] = {"item": item, "name": name, "standing": STANDING[standing],
                "kind": "Vendor", "why": vendor["name"], "provenance": "foreverreference"}
    for record in out.values():
        record["rewards"] = list(record["rewards"].values())
    return out


def lua(value, indent=0):
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False).replace("\\u000", "\\00")
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, dict):
        pairs = []
        for key, item in value.items():
            if item is not None and item != [] and item != {}:
                name = f"[{key}]" if isinstance(key, int) else key
                pairs.append(f"{name} = {lua(item, indent + 1)}")
    else:
        pairs = [lua(item, indent + 1) for item in value]
    short = "{ " + ", ".join(pairs) + " }"
    if "\n" not in short and len(short) < 125:
        return short
    pad = "    " * (indent + 1)
    return "{\n" + "".join(pad + p + ",\n" for p in pairs) + "    " * indent + "}"

def client_metadata(folder):
    """Use pinned client-table facts for encounter identities and cached item metadata."""
    maps = set(DUNGEONS.values())
    encounters = defaultdict(dict)
    with (folder / "DungeonEncounter.csv").open(encoding="utf-8-sig", newline="") as source:
        for row in csv.DictReader(source):
            ident, map_id = int(row["ID"]), int(row["MapID"])
            if map_id in maps and row["Name_lang"]:
                encounters[map_id][ident] = row["Name_lang"]
    items = {}
    with (folder / "ItemSparse.csv").open(encoding="utf-8-sig", newline="") as source:
        for row in csv.DictReader(source):
            ident = int(row["ID"])
            if row["Display_lang"] and row["OverallQualityID"].isdigit():
                items[ident] = [row["Display_lang"], int(row["OverallQualityID"])]
    return encounters, items


def use_client_facts(data, metadata):
    encounters, items = metadata
    for map_id, instance in data.items():
        native = encounters[map_id]
        known_by_name = {identity_text(row["name"]): row for row in instance["encounters"]}
        known_by_id = {row["encounter"]: row for row in instance["encounters"] if row.get("encounter")}
        native_names = {identity_text(name) for name in native.values()}
        for encounter_id, name in sorted(native.items()):
            row = known_by_name.get(identity_text(name))
            legacy = known_by_id.get(encounter_id)
            if row is None and legacy and identity_text(legacy["name"]) not in native_names:
                row = legacy
            if row:
                row["clientName"] = name
                row["encounter"] = encounter_id
            else:
                instance["encounters"].append({"name": name, "clientName": name, "encounter": encounter_id})
        instance["drops"] = [(ident, items[ident][0] if ident in items else name, boss, kind,
                              items[ident][1] if ident in items else -1,
                              *((label, "foreverreference", wing) if wing else (label,) if label else ()))
                             for ident, name, boss, kind, label, wing in instance["drops"]]


def add_published_drops(data, metadata, hotfixes):
    native, items = metadata
    rows = []
    for instance, npc, name, *ids in PUBLISHED_RECIPE_DROPS:
        records = data[instance]["encounters"]
        if not any(row.get("npc") == npc and row["name"] == name
                   and identity_text(native.get(instance, {}).get(row.get("encounter"), "")) == identity_text(name)
                   for row in records):
            raise ValueError(f"published drop no longer matches the native encounter {instance}/{npc}: {name}")
        for item in ids:
            item_name, quality = current_item(item, hotfixes, items)
            if not item_name or not item_name.startswith("Pattern: "):
                raise ValueError(f"published recipe identity no longer matches: {item}")
            rows.append((instance, item, item_name, name, "boss", quality))
    for instance, item, name in PUBLISHED_ZONE_DROPS:
        known_name, quality = current_item(item, hotfixes, items)
        if known_name != name:
            raise ValueError(f"published zone item identity no longer matches: {item}")
        rows.append((instance, item, name, "", "trash", quality))
    for instance, item, name, boss, kind, quality in sorted(rows):
        existing = data[instance]["drops"]
        if not any(row[0] == item and row[2] == boss and row[3] == kind for row in existing):
            existing.append((item, name, boss, kind, quality, "", "communityobserved", 0, False,
                             {"observer": "Wowhead Forever"}))
    return len(rows)


def add_published_tribute_drops(data, folder, items, hotfixes):
    chest_id, chest_name = 179564, "Gordok Tribute Chest"
    if not any(row["call"] == "o" and number(row["key"]) == chest_id and row["name"] == chest_name
               and (root := parent(row, "instanceroot")) and root["key"] == "230" and released_reference(row)
               for row in parse(folder / "dire maul.lua")):
        raise ValueError(f"published tribute no longer matches the Dire Maul chest: {chest_id}")
    rows = data[DUNGEONS["dire maul"]]["drops"]
    for item, expected_name, observer in PUBLISHED_TRIBUTE_DROPS:
        name, quality = current_item(item, hotfixes, items)
        if name != expected_name:
            raise ValueError(f"published tribute item identity no longer matches: {item}")
        if not any(row[0] == item and row[3] == "treasure" and len(row) > 5 and row[5] == chest_name
                   for row in rows):
            rows.append((item, name, "", "treasure", quality, chest_name, "communityobserved", 0, False,
                         {"observer": observer}))
    return len(PUBLISHED_TRIBUTE_DROPS)


def add_published_raid_drops(data, metadata, hotfixes):
    native, items = metadata
    for instance, encounter, creature, boss, item, expected_name in PUBLISHED_RAID_DROPS:
        known_name, _ = current_item(item, hotfixes, items)
        if known_name != expected_name or hotfixes.get(str(item), {}).get("status") != "valid":
            raise ValueError(f"published raid item no longer matches build {CLIENT_BUILD}: {item}")
        if native.get(instance, {}).get(encounter) != boss:
            raise ValueError(f"published raid encounter no longer matches build {CLIENT_BUILD}: {encounter}")
        record = next((row for row in data[instance]["encounters"] if row.get("encounter") == encounter), None)
        if record is None or record.get("npc", creature) != creature:
            raise ValueError(f"published raid creature does not match encounter {encounter}: {creature}")
        record["npc"] = creature
        rows = data[instance]["drops"]
        if not any(row[0] == item and row[2] == boss and row[3] == "boss" for row in rows):
            rows.append((item, expected_name, boss, "boss", 4, "", "communityobserved", 0, False,
                         {"observer": "Recorded first kill · Umbral Market"}))
    return len(PUBLISHED_RAID_DROPS)


def observation_dataset(folder, dataset, locale=None, build=OBSERVATION_BUILD):
    filename = ".".join(filter(None, (dataset, locale, "json")))
    data = json.loads((folder / filename).read_text(encoding="utf-8"))
    expected = {"clientBuild": build, "dataset": dataset, "license": "CC BY 4.0",
                "product": "wowf", "schemaVersion": 1}
    if locale:
        expected["locale"] = locale
    if any(data.get("meta", {}).get(key) != value for key, value in expected.items()):
        raise ValueError(f"{filename}: unexpected Efficient Games build, schema or license")
    return data


def loot_rolls(folder, build):
    rolls = observation_dataset(folder, "loot", build=build)
    if rolls.get("format") != 3:
        raise ValueError("loot.json: unexpected Efficient Games loot format")
    return rolls["rolls"]


def identity_text(value):
    return value.casefold().replace("’", "'").strip()


def current_item(ident, hotfixes, sparse):
    hotfix = hotfixes.get(str(ident))
    client_name, quality = sparse.get(ident, ("", -1))
    if hotfix and hotfix.get("status") != "valid":
        return None, quality
    name = (hotfix and hotfix.get("name")) or client_name
    return (name if name and identity_text(name) not in {"unknown", "unknown item"} else None), quality


def quest_cache_build(creatures, npc, actor, ident):
    name = identity_text(actor)
    latest, *history = creatures
    # A present newer entry takes priority, including a removed quest item.
    relevant = [latest] if str(npc) in latest[1] else history
    if not relevant:
        return None
    for _, rows in relevant:
        record = rows.get(str(npc), {})
        if identity_text(record.get("name", "")) != name or ident not in record.get("questItems", ()):
            return None
    return relevant[0][0]


def quest_objective_items(quest):
    return {row.get("objectId") for row in quest.get("objectives", ()) if row.get("type") == "item"}


def add_quest_objective_drops(data, sparse, hotfixes, quests, creatures):
    """Cross-check quest-only creature cache drops against exact dungeon encounter identities."""
    added = 0
    for inst in data.values():
        exact_names = defaultdict(set)
        for encounter in inst["encounters"]:
            if encounter.get("clientName"):
                exact_names[identity_text(encounter["name"])].add((encounter["name"], encounter.get("npc"), encounter.get("wing")))
        related = defaultdict(dict)
        for ident, quest_id, npc, actor in inst.pop("questDropCandidates"):
            owners = {(name, wing) for name, known_npc, wing in exact_names[identity_text(actor)]
                      if known_npc in (None, npc)}
            quest = quests.get(str(quest_id), {})
            title = quest.get("title")
            if len(owners) != 1 or not title or ident not in quest_objective_items(quest):
                continue
            build = quest_cache_build(creatures, npc, actor, ident)
            name, quality = current_item(ident, hotfixes, sparse)
            if not build or not name:
                continue
            boss, wing = owners.pop()
            related[(ident, name, quality, boss, wing or 0, build)][quest_id] = title

        own_quests = defaultdict(dict)
        for quest in inst.get("quests", ()):
            exact = quests.get(str(quest["id"]), {})
            for ident in quest_objective_items(exact):
                own_quests[ident][quest["id"]] = exact["title"]
        for encounter in inst["encounters"]:
            npc, boss = encounter.get("npc"), encounter["name"]
            if not npc or identity_text(encounter.get("clientName", "")) != identity_text(boss):
                continue
            latest = next((rows[str(npc)] for _, rows in creatures if str(npc) in rows), {})
            for ident in latest.get("questItems", ()):
                build = quest_cache_build(creatures, npc, boss, ident)
                name, quality = current_item(ident, hotfixes, sparse)
                if name and build:
                    key = (ident, name, quality, boss, encounter.get("wing") or 0, build)
                    related[key].update(own_quests[ident])

        existing = {(row[0], row[2]): index for index, row in enumerate(inst["drops"]) if row[2]}
        for (ident, name, quality, boss, wing, build), quest_names in sorted(related.items()):
            details = {"questObjectives": sorted(quest_names.items())}
            result = (ident, name, boss, "questobjective", quality, "", "foreverreference", wing, build, details)
            if (ident, boss) in existing:
                inst["drops"][existing[(ident, boss)]] = result
            else:
                inst["drops"].append(result)
                added += 1
    return added


def add_world_recipe_pools(data, world_drops, sparse, hotfixes):
    """Place authored shared recipe pools at instances with an exact pool NPC identity."""
    by_npc = defaultdict(set)
    for instance, records in data.items():
        for encounter in records["encounters"]:
            if npc := encounter.get("npc"):
                key = npc, identity_text(encounter["name"])
                by_npc[key].add((instance, encounter.get("wing") or 0))

    pools = {}
    text = LONG_COMMENT.sub("", world_drops.read_text(encoding="utf-8-sig"))
    for pool, block in RECIPE_POOL.findall(text):
        owners = set()
        for npc, label in POOL_MEMBER.findall(block):
            candidates = by_npc[int(npc), identity_text(TAG.sub("", label))]
            if len(candidates) == 1:
                owners.update(candidates)
        pools[pool] = sorted(owners)
    if not pools:
        raise ValueError("World Drops contains no authored recipe pools")

    added = set()
    for row in parse(world_drops):
        if row["call"] != "i" or not (ident := number(row["key"])) or not released_reference(row):
            continue
        profession = parent(row, "prof")
        if not profession or profession["key"] not in RECIPE_PROFESSIONS:
            continue
        pool = row.get("crs", ("", ""))[0]
        if pool not in pools:
            continue
        name, quality = current_item(ident, hotfixes, sparse)
        if not name:
            continue
        for instance, wing in pools[pool]:
            key = instance, wing, ident
            if key in added:
                continue
            result = (ident, name, "", "recipepool", quality, "Shared recipe pool")
            if wing:
                result += ("foreverreference", wing)
            data[instance]["drops"].append(result)
            added.add(key)
    if not added:
        raise ValueError("World Drops recipe pools have no verified instance items")
    return len(added)


def att_snapshot_sha256(dungeons, vendors, world_drops):
    paths = [*(dungeons / (name + ".lua") for name in sorted(DUNGEONS)),
             *(vendors / (name + ".lua") for name in sorted(VENDOR_FILES)), world_drops]
    return hashlib.sha256(b"".join(hashlib.sha256(path.read_bytes()).digest() for path in paths)).hexdigest()


def polestar_snapshot(path):
    payload = path.read_bytes()
    if hashlib.sha256(payload).hexdigest() != POLESTAR_SHA256:
        raise ValueError("Polestar recording snapshot differs from the pinned source")
    return json.loads(payload)


def add_polestar_recipes(data, metadata, hotfixes, records, encounter_exports):
    """Add recipe drops with independent witnesses and an exact in-instance NPC join."""
    native, sparse = metadata
    encounters = defaultdict(list)
    for map_id, instance in data.items():
        for boss in instance["encounters"]:
            if npc := boss.get("npc"):
                encounters[npc].append((map_id, boss))

    seen_bosses = {(int(ident), encounter["map"], identity_text(encounter["name"]), npc)
                   for export in encounter_exports for ident, encounter in export.items()
                   for npc in encounter.get("bosses", ())}
    minimum = max(3, records["meta"]["minVoters"])
    through = datetime.fromtimestamp(records["meta"]["through"], timezone.utc).date().isoformat()
    known = {map_id: {(row[0], row[2]) for row in instance["drops"]} for map_id, instance in data.items()}
    recipe = re.compile(r"^(?:Blueprint|Pattern|Recipe|Plans|Schematic|Design|Formula): ")
    added = 0
    for key, source in records["drops"].items():
        npc = number(key)
        candidates = encounters.get(npc, ())
        if len(candidates) != 1 or source.get("windows", 0) < minimum:
            continue
        map_id, boss = candidates[0]
        encounter = boss.get("encounter")
        boss_name = boss["name"]
        if (encounter, map_id, identity_text(boss_name), npc) not in seen_bosses:
            continue
        if identity_text(native.get(map_id, {}).get(encounter, "")) != identity_text(boss_name):
            continue
        for item, record in source.get("items", {}).items():
            ident = number(item)
            if not ident or (ident, boss_name) in known[map_id] or record.get("trusted") is not True:
                continue
            voters = record.get("voters", 0)
            if voters < minimum:
                continue
            name, quality = current_item(ident, hotfixes, sparse)
            if not name or quality < 2 or not recipe.match(name):
                continue
            details = {"polestarThrough": through, "polestarVoters": voters}
            data[map_id]["drops"].append((ident, name, boss_name, "boss", quality, "", "historicalobserved",
                                          boss.get("wing") or 0, False, details))
            known[map_id].add((ident, boss_name))
            added += 1
    return added


def recorded_drops(rolls, by_encounter, hotfixes, sparse, history=None):
    """Yield exact encounter drops with a resolved identity in the target client."""
    if history:
        observed_build, older_encounters, older_items = history
    for key, roll in sorted(rolls.items()):
        match = ENCOUNTER_ROLL.fullmatch(key)
        if not match or roll.get("kills", 0) < 1:
            continue
        candidates = by_encounter.get(int(match[1]), ())
        if len(candidates) != 1:
            continue
        map_id, boss, encounter_name = candidates[0]
        if history:
            prior = older_encounters.get(match[1], {})
            if prior.get("map") != map_id or identity_text(prior.get("name", "")) != identity_text(encounter_name):
                continue
        for key, source in sorted(roll.get("items", {}).items()):
            ident = number(key)
            if not ident or source.get("drops", 0) < 1 or source.get("quest") or source.get("shared"):
                continue
            name, quality = current_item(ident, hotfixes, sparse)
            if not name:
                continue
            if history:
                prior = older_items.get(key, {})
                if prior.get("status") != "valid" or identity_text(prior.get("name", "")) != identity_text(name):
                    continue
                loot = (ident, name, boss, "boss", quality, "", "historicalobserved", 0, observed_build)
            else:
                loot = (ident, name, boss, "boss", quality, "", "communityobserved", 0,
                        int(OBSERVATION_BUILD.rsplit(".", 1)[1]))
            yield map_id, loot


def add_recorded_drops(data, metadata, folder, history_root=None):
    """Prefer released reference rows, then current and newest eligible earlier player records."""
    native, sparse = metadata
    hotfixes = observation_dataset(folder, "item_hotfixes", "enUS")["items"]
    by_encounter = defaultdict(list)
    known = {}
    for map_id, instance in data.items():
        known[map_id] = {(row[0], row[2]) for row in instance["drops"]}
        for boss in instance["encounters"]:
            ident = boss.get("encounter")
            if ident in native[map_id]:
                by_encounter[ident].append((map_id, boss["name"], native[map_id][ident]))

    def ingest(rolls, history=None):
        count = 0
        for map_id, row in recorded_drops(rolls, by_encounter, hotfixes, sparse, history):
            key = (row[0], row[2])
            if key in known[map_id]:
                continue
            known[map_id].add(key)
            data[map_id]["drops"].append(row)
            count += 1
        return count

    current = ingest(loot_rolls(folder, OBSERVATION_BUILD))
    historical = 0
    if history_root:
        for version in EG_LIVE_HISTORY:
            build = f"1.60.1.{version}"
            folder = history_root / build
            encounters = observation_dataset(folder, "encounters", build=build)["encounters"]
            items = observation_dataset(folder, "item_hotfixes", "enUS", build)["items"]
            historical += ingest(loot_rolls(folder, build), (version, encounters, items))
    for instance in data.values():
        instance["drops"].sort()
    return current, historical


def add_observed_quest_rewards(data, sparse, hotfixes, quests):
    added = 0
    for instance in data.values():
        for quest in instance["quests"]:
            exact = quests.get(str(quest["id"]), {})
            title = QUEST_TITLE_TAGS.sub("", quest["name"])
            if identity_text(exact.get("title", "")) != identity_text(title):
                continue
            sources = exact.get("rewards", {})
            known = {row[0] for row in quest["rewards"]}
            rewards = {}
            for row in (*sources.get("items", ()), *sources.get("choices", ())):
                ident = row.get("itemId", 0)
                if not isinstance(ident, int) or ident < 1 or ident in known or row.get("count", 1) < 1:
                    continue
                name, _ = current_item(ident, hotfixes, sparse)
                if name:
                    rewards[ident] = name
            if rewards:
                quest["observedRewards"] = sorted(rewards.items())
                added += len(rewards)
    return added


def main():
    args = ArgumentParser(description=__doc__)
    args.add_argument("--att-dungeons", type=Path, required=True, help="ATT .contrib/.db/forever/dungeons & raids directory")
    args.add_argument("--att-vendors", type=Path, required=True, help="Flattened vendor source zones at the same ATT revision")
    args.add_argument("--att-world-drops", type=Path, required=True, help="Pinned ATT Forever world drops.lua")
    args.add_argument("--client-tables", type=Path, required=True, help=f"Forever build {CLIENT_BUILD} DungeonEncounter and ItemSparse CSVs")
    args.add_argument("--eg-datasets", type=Path, required=True, help="Pinned Efficient Games loot and item hotfix JSON directory")
    args.add_argument("--eg-history", type=Path, required=True, help="Pinned Efficient Games releases as build subdirectories")
    args.add_argument("--polestar-recorded", type=Path, required=True, help="Pinned Polestar data/codex/recorded.json snapshot")
    args.add_argument("--raid-hotfixes", type=Path, required=True, help=f"Pinned {CLIENT_BUILD} raid item hotfix snapshot")
    args.add_argument("--out", type=Path, required=True)
    args.add_argument("--check", action="store_true")
    options = args.parse_args()
    if att_snapshot_sha256(options.att_dungeons, options.att_vendors, options.att_world_drops) != ATT_SHA256:
        args.error(f"AllTheThings files differ from the pinned revision {COMMIT}")
    data = catalog(options.att_dungeons)
    metadata = client_metadata(options.client_tables)
    use_client_facts(data, metadata)
    hotfixes = observation_dataset(options.eg_datasets, "item_hotfixes", "enUS")["items"]
    pools = add_world_recipe_pools(data, options.att_world_drops, metadata[1], hotfixes)
    quests = observation_dataset(options.eg_datasets, "quests", "enUS")["quests"]
    creatures = [(int(OBSERVATION_BUILD.rsplit(".", 1)[1]), observation_dataset(options.eg_datasets, "creature_details", "enUS")["creatures"])]
    for version in EG_QUEST_CACHE_HISTORY:
        build = f"1.60.1.{version}"
        source = observation_dataset(options.eg_history / build, "creature_details", "enUS", build)
        creatures.append((version, source["creatures"]))
    objectives = add_quest_objective_drops(data, metadata[1], hotfixes, quests, creatures)
    current, historical = add_recorded_drops(data, metadata, options.eg_datasets, options.eg_history)
    snapshots = [observation_dataset(options.eg_datasets, "encounters")["encounters"]]
    for version in EG_LIVE_HISTORY:
        build = f"1.60.1.{version}"
        snapshots.append(observation_dataset(options.eg_history / build, "encounters", build=build)["encounters"])
    polestar = add_polestar_recipes(data, metadata, hotfixes, polestar_snapshot(options.polestar_recorded), snapshots)
    published = add_published_drops(data, metadata, hotfixes)
    published += add_published_tribute_drops(data, options.att_dungeons, metadata[1], hotfixes)
    if hashlib.sha256(options.raid_hotfixes.read_bytes()).hexdigest() != RAID_HOTFIX_SHA256:
        args.error(f"raid item hotfixes differ from the pinned revision {RAID_HOTFIX_COMMIT}")
    if options.raid_hotfixes.name != "item_hotfixes.enUS.json":
        args.error("raid item hotfixes must be named item_hotfixes.enUS.json")
    raid_items = observation_dataset(options.raid_hotfixes.parent, "item_hotfixes", "enUS", CLIENT_BUILD)["items"]
    published += add_published_raid_drops(data, metadata, raid_items)
    for instance in data.values():
        instance["drops"].sort()
    observed_rewards = add_observed_quest_rewards(data, metadata[1], hotfixes, quests)
    factions = reputation(options.att_vendors)
    rendered = (
        "-- Generated by tools/adventure_reference.py. See licenses/AllTheThings-Forever.txt and licenses/EfficientGames-Forever.txt.\n"
        f"-- AllTheThings Forever (MIT), revision {COMMIT}. Client metadata: Forever build {CLIENT_BUILD}.\n"
        f"-- Efficient Games (CC BY 4.0), revision {EG_COMMIT}. Recorded loot rolls carry current or historical provenance.\n"
        f"-- Polestar Recorder contributors (CC BY 4.0), revision {POLESTAR_COMMIT}. See licenses/Polestar-Recorder-Forever.txt.\n"
        "-- Scoped Wowhead Forever player-observed acquisition facts. See docs/adventure-center-reference.md.\n"
        "-- Forever Drop Rate node 743 contains scoped Gordok Tribute player observations.\n"
        f"-- Published Barrow Deeps drops checked against EG Link raid item revision {RAID_HOTFIX_COMMIT}.\n"
        "TwichUI.Adventure.Reference.foreverCatalog = " + lua(data) + "\n"
        "TwichUI.Adventure.Reference.foreverReputation = " + lua(factions) + "\n"
    )
    if options.check:
        if options.out.read_text(encoding="utf-8") != rendered:
            args.error("catalog differs from the pinned source")
    else:
        options.out.write_text(rendered, encoding="utf-8")
    print(f"{len(data)} instances; {sum(len(r['encounters']) for r in data.values())} encounter sources; "
          f"{sum(len(r['drops']) for r in data.values())} acquisition rows ({pools} shared recipe references, {objectives} quest objectives, "
          f"{current} current and {historical} earlier recorded-roll additions, {polestar} Polestar recipe observations, "
          f"{published} published observations reviewed); "
          f"{sum(len(r['quests']) for r in data.values())} quest rows ({observed_rewards} additional observed rewards); "
          f"{sum(len(f['rewards']) for f in factions.values())} reputation rewards")

if __name__ == "__main__":
    main()
