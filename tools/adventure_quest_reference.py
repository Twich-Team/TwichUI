#!/usr/bin/env python3
"""Build Adventure Journal planning details from licensed, exact-ID source data."""
from argparse import ArgumentParser
from collections import defaultdict
import csv
from hashlib import sha256
import json
from math import isfinite
from pathlib import Path
import re
from statistics import median

from adventure_reference import catalog, lua

EG_PIN = "cc1a3c7a35079b9d1b5e4fdbbd742d7fbaad036a"
EG_QUEST_SUPPLEMENT = "10a59951564df3202e9765eb305c0465c7966eb0"
EG_QUEST_SUPPLEMENT_SHA = "e6e7afa95ac5818f2320f9ba9f86ee2753a8b5d56d9a78491c5f4c022071c56a"
# Forever quest text corroborates the NPCs. Farsen and the Maraudon hand-ins
# use the pinned ATT NPC locations where EG lacks a clear turn-in point.
HAND_INS = {
    96391: ("Earthseer Farsen", [1426, .648, .584]), 96393: ("King Magni Bronzebeard", None),
    865: ("Mebok Mizzyrix", [1413, .6237, .3732]),
    870: ("Tonga Runetotem", [1413, .5226, .3192]),
    877: ("Tonga Runetotem", [1413, .5226, .3192]),
    880: ("Tonga Runetotem", [1413, .5226, .3192]),
    886: ("Tonga Runetotem", [1413, .5226, .3192]),
    914: ("Nara Wildmane", [1456, .7572, .3117]),
    959: ("Crane Operator Bigglefuzz", [1413, .631, .376]),
    962: ("Apothecary Zamah", [1456, .2303, .2087]),
    1486: ("Nalpak", [1413, .46, .357]),
    1487: ("Ebru", [1413, .46, .357]),
    1491: ("Mebok Mizzyrix", [1413, .624, .376]),
    6981: ("Falla Sagewind", [1413, .482, .328]),
    7029: ("Vark Battlescar", [1443, .232, .703]),
    7041: ("Talendria", [1443, .684, .088]),
    7064: ("Selendra", [1443, .269, .777]),
    7065: ("Keeper Marandis", [1443, .638, .106]),
    7068: ("Uthel'nay", [1454, .392, .863]),
    7070: ("Archmage Tervosh", [1445, .664, .493]),
}
PICKUPS = {
    5727: ("Thrall", [1454, .32, .378]), 96391: (None, [1426, .774, .614]),
    865: ("Mebok Mizzyrix", [1413, .6237, .3732]),
    870: ("Tonga Runetotem", [1413, .5226, .3192]),
    877: ("Tonga Runetotem", [1413, .5226, .3192]),
    880: ("Tonga Runetotem", [1413, .5226, .3192]),
    886: ("Arch Druid Hamuul Runetotem", [1456, .7863, .2856]),
    959: ("Crane Operator Bigglefuzz", [1413, .631, .376]),
}
START_ITEMS = {6981: "Glowing Shard", 96391: "Dark Iron Map"}
# These items are quest materials rather than the source of the quest offer.
GIVER_QUESTS = {877, 3369, 3370, 5727, 7029, 7041, 7067}
STEPS = {5726: 1, 5727: 2, 5728: 3, 5729: 4, 5730: 5}
FACTION = {5726: "Horde", 5727: "Horde", 5728: "Horde", 5729: "Horde", 5730: "Horde",
           544: "Horde", 96391: "Alliance", 96393: "Alliance",
           870: "Horde", 877: "Horde", 880: "Horde", 886: "Horde"}
# Blizzard's New Dungeons briefing names Prison Break In as a City of Dalaran
# attunement start. The NPC's recorded quest log provides its ID.
EXTRA_QUESTS = {544: 2959, 886: 43, 959: 43}
# Exact sourceQuest relationships in the ATT Orgrimmar and Barrens references.
KNOWN_REQUIRES = {5727: [5726], 880: [877], 877: [870]}
# ATT marks The Barrens Oases as a breadcrumb. Player observations confirm the
# next quest has been offered without completing it.
KNOWN_FOLLOWUPS = {886: 870}



def point(npc):
    """Use one outdoor location only when all exported points agree to 2%."""
    points = npc.get("positions", [])
    if not points or any(p.get("instance") not in (0, 1) for p in points):
        return None
    maps = {p.get("uiMap") for p in points}
    if len(maps) != 1:
        return None
    map_id = maps.pop()
    xy = [(p.get("mapX"), p.get("mapY")) for p in points]
    if not isinstance(map_id, int) or map_id < 1 or not all(
        isinstance(v, (int, float)) and isfinite(v) and 0 < v < 1 for pos in xy for v in pos
    ):
        return None
    x, y = zip(*xy)
    if max(x) - min(x) <= .02 and max(y) - min(y) <= .02:
        return [map_id, round(median(x), 4), round(median(y), 4)]
    return None


def objectives(quest):
    value = quest.get("objectivesText")
    if not value:
        return None
    amounts = {index + 1: obj["amount"] for index, obj in enumerate(quest.get("objectives", [])) if obj.get("amount")}
    value = re.sub(r"\$(\d+)oa\b", lambda match: str(amounts.get(int(match[1]), match[0])), value).replace("$B", "\n")
    return value if "$" not in value and value.strip() else None


def reward_rows(rows):
    return [[r["itemId"], r.get("count", 1)] for r in rows if r.get("itemId", 0) > 0 and r.get("count", 1) > 0]


def portrait_index(creatures):
    """Bind exact, unique NPC names to a single recorded native display."""
    matches = defaultdict(list)
    for key, row in creatures.items():
        if name := row.get("name"):
            displays = {entry.get("displayId") for entry in row.get("displays", [])}
            display = next(iter(displays)) if len(displays) == 1 else None
            matches[name.casefold()].append([int(key), display] if isinstance(display, int) and display > 0 else None)
    return {name: rows[0] for name, rows in matches.items() if len(rows) == 1 and rows[0]}


def build(att_data, quest_rows, npc_rows, creatures=None, supplemental_rows=None):
    quests = {int(qid): q for qid, q in (supplemental_rows or {}).items() if q.get("title")}
    # Keep the paired quest and NPC snapshot authoritative when it has the exact ID.
    quests.update((int(qid), q) for qid, q in quest_rows.items() if q.get("title"))
    authored = {q["id"]: (q.get("wing") or instance, q)
                for instance, records in sorted(att_data.items()) for q in records["quests"]}
    related = {**EXTRA_QUESTS, **{ident: instance for ident, (instance, _) in authored.items()}}
    frontier = sorted(related)
    while frontier:
        ident = frontier.pop()
        original = authored.get(ident, (None, {}))[1]
        next_id = KNOWN_FOLLOWUPS.get(ident) or quests.get(ident, {}).get("nextQuestId")
        for linked in [*original.get("requires", []), *KNOWN_REQUIRES.get(ident, []), next_id]:
            if linked in quests and linked not in related:
                related[linked] = related[ident]
                frontier.append(linked)
    portraits = portrait_index(creatures or {})
    observed = {kind: defaultdict(list) for kind in ("offers", "takes")}
    for npc_id, npc in npc_rows.items():
        if npc.get("name"):
            for kind in observed:
                for key in npc.get(kind, {}):
                    ident = int(key)
                    if ident in related:
                        observed[kind][ident].append((int(npc_id), npc))

    def portrait(name, observed_id):
        record = name and portraits.get(name.casefold())
        return record if record and (observed_id is None or observed_id == record[0]) else None

    out = {}
    for ident, instance in sorted(related.items()):
        native = quests.get(ident)
        if not native:
            continue
        offer, take = observed["offers"][ident], observed["takes"][ident]
        start_item = native.get("startItemId") if ident not in GIVER_QUESTS else None
        giver_id, giver = offer[0] if len(offer) == 1 and not start_item else (None, {})
        receiver_id, receiver = take[0] if len(take) == 1 else (None, {})
        giver_name, giver_point = PICKUPS.get(ident, (None, None))
        receiver_name, receiver_point = HAND_INS.get(ident, (None, None))
        start, finish = giver_name or giver.get("name"), receiver_name or receiver.get("name")
        rewards = native.get("rewards", {})
        next_id = KNOWN_FOLLOWUPS.get(ident) or native.get("nextQuestId")
        out[ident] = {
            "instance": instance if ident not in authored else None, "name": native["title"],
            "step": f"Part {STEPS[ident]} of 5" if ident in STEPS else None,
            "min": native.get("minLevel"), "level": native.get("level"),
            "side": FACTION.get(ident), "goal": objectives(native),
            "startItem": start_item, "startItemName": START_ITEMS.get(ident),
            "start": start, "startPoint": giver_point or point(giver),
            "startPortrait": portrait(start, giver_id) if not start_item else None,
            "turnIn": finish, "endPoint": receiver_point or point(receiver), "turnInPortrait": portrait(finish, receiver_id),
            "requires": KNOWN_REQUIRES.get(ident),
            "next": next_id if next_id in related else None,
            "rewardMoney": rewards.get("money") or None,
            "rewardXP": rewards.get("xpDifficulty") or None,
            "fixed": reward_rows(rewards.get("items", [])),
            "choices": reward_rows(rewards.get("choices", [])),
        }
    return out


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--att-dungeons", type=Path, required=True, help="pinned ATT Forever dungeon source directory")
    parser.add_argument("--efficient-data", type=Path, required=True, help="pinned EG Link Forever data directory")
    parser.add_argument("--additional-quests", type=Path, required=True, help="pinned build 71427 EG Link quests.enUS.json")
    parser.add_argument("--client-displays", type=Path, help="CreatureDisplayInfo CSV from the target build")
    parser.add_argument("--output", type=Path, default=Path("!!!TwichUI/adventure/data/QuestPlanning.lua"))
    parser.add_argument("--check", action="store_true", help="compare instead of writing")
    args = parser.parse_args()
    quests = json.loads((args.efficient_data / "quests.enUS.json").read_text())["quests"]
    npcs = json.loads((args.efficient_data / "npcs.json").read_text())["npcs"]
    creatures = json.loads((args.efficient_data / "creature_details.enUS.json").read_text())["creatures"]
    supplement = args.additional_quests.read_bytes()
    if sha256(supplement).hexdigest() != EG_QUEST_SUPPLEMENT_SHA:
        parser.exit(1, "The supplemental quest file does not match the pinned build 71427 export.\n")
    data = build(catalog(args.att_dungeons), quests, npcs, creatures, json.loads(supplement)["quests"])
    if args.client_displays:
        with args.client_displays.open(encoding="utf-8-sig", newline="") as table:
            installed = {int(row["ID"]) for row in csv.DictReader(table) if int(row["ModelID"]) > 0}
        pairs = {tuple(quest[field]) for quest in data.values() for field in ("startPortrait", "turnInPortrait") if quest[field]}
        missing = sorted((npc, display) for npc, display in pairs if display not in installed)
        if missing:
            parser.exit(1, f"Quest portrait pairs missing from {args.client_displays}: {missing}\n")
        print(f"Client display table contains a model for all {len(pairs)} distinct quest portrait pairs.")
    header = (
        "-- Generated by tools/adventure_quest_reference.py.\n"
        f"-- Efficient Games EG Link {EG_PIN}, build 1.60.1.71346.\n"
        f"-- Missing quest IDs supplemented by EG Link {EG_QUEST_SUPPLEMENT}, build 1.60.1.71427.\n"
        "-- Data from Efficient Games (https://efficient.games), CC BY 4.0. See licenses and docs/adventure-center-reference.md.\n"
        "-- ATT dungeon quest relationships establish the scope. A client follow-up link is guidance, not a hard prerequisite.\n"
        "-- Native quest portraits require an exact unique NPC name and a single recorded display.\n"
    )
    result = header + "TwichUI.Adventure.Reference.questPlanning = " + lua(data) + "\n"
    if args.check:
        if args.output.read_text(encoding="utf-8") != result:
            parser.exit(1, f"{args.output} is stale\n")
    else:
        args.output.write_text(result, encoding="utf-8")
    print(f"Quest planning: {len(data)} exact-ID records, {sum(bool(q['instance']) for q in data.values())} linked steps.")


if __name__ == "__main__":
    main()
