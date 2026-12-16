#!/usr/bin/env python3
"""Resolve Adventure Center's creature portraits to observed Forever display IDs."""
from argparse import ArgumentParser
import csv
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
PIN = "cc1a3c7a35079b9d1b5e4fdbbd742d7fbaad036a"
DUMP = r'''
TwichUI = {}
for _, module in ipairs({"Content", "data/Dungeons1", "data/Dungeons2", "data/Raids", "data/Forever",
                         "data/Availability", "data/ForeverCatalog", "data/Factions"}) do
    dofile("!!!TwichUI/adventure/" .. module .. ".lua")
end
local C = TwichUI.Adventure.Content
for _, inst in ipairs(C.Available()) do
    for _, boss in ipairs(inst.bosses) do
        print(inst.id, inst.instance, boss.name, boss.npc or 0, boss.referenceEncounter or 0)
    end
end
'''
# Journal encounter records sometimes omit the creature ID. These joins pair the
# exact instance and Journal encounter with the Forever creature name and ID.
JOURNAL_IDENTITIES = {
    (48, 2914, "geilhast"): (6243, "gelihast"),
    (109, 3583, "avatarofhakkar"): (8443, "avatarofhakkar"),
    (109, 3585, "hazzas"): (5722, "hazzas"),
    (230, 2789, "princessmoirabronzebeard"): (8929, "princessmoirabronzebeard"),
}

# Native encounter names differ from observed NPC names. Scope each relationship to the exact encounter and NPC.
ALIASES = {
    (3065, 3495, 261316, "infurnus"): "magmatus",
    (109, 463, 5709, "shadeoferankikus"): "shadeoferanikus",
    (2959, 3301, 246016, "manaelemental"): "arcanicenigma",
    (2999, 3355, 250660, "butcher"): "baron",
    (3039, 3451, 258968, "overseermugg"): "overlordmugg",
    (3039, 3453, 259281, "handlerashka"): "warhandlerashka",
    (329, 0, 11058, "frassiabiezragrimm"): "ezragrimm",
}
# Group labels identify an encounter, while a single portrait depicts one
# verified member. Carry the depicted name through to the hover text.
# ATT's Forever Sunken Temple and Shaper's Terrace records at
# 04c4527d3300b894cf1c71bce1e5c0d4c9b07c57 document Gasher, Weaver and Tor'Rel.
GROUP_PORTRAITS = {
    (33, 0, "felsteedshadowcharger"): (3864, "Fel Steed"),
    (70, 548, "lostdwarves"): (6906, "Baelog"),
    (109, 459, "wardensofthedream"): (5720, "Weaver"),
    (109, 2954, "atal'aidefenders"): (5713, "Gasher"),
    (109, 2955, "dreamscytheandweaver"): (5721, "Dreamscythe"),
    (109, 2957, "jammal'anandogom"): (5710, "Jammal'an the Prophet"),
    (109, 2958, "morphazandhazzas"): (5719, "Morphaz"),
    (209, 487, "nekrumsezzi'ziz"): (7275, "Shadowpriest Sezz'ziz"),
    # The Ring of Law can feature Gorosh. The journal uses its announcer,
    # High Justice Grimstone, as the encounter's NPC instead.
    (230, 230, "ringoflaw"): (9027, "Gorosh the Dervish", 10096),
    (230, 243, "seven"): (9039, "Doom'rel"),
    (230, 2791, "vault"): (9476, "Watchman Doomgrip"),
    (230, 0, "princessmoirabronzebeardprincessofironforgethaurissanhighpriest"): (8929, "Princess Moira Bronzebeard"),
    (329, 3760, "jarienandsothos"): (16102, "Sothos"),
    # The live Deathless Guardians event is defeated by killing its central Deathless Marrow.
    (2970, 3478, "deathlessguardians"): (260202, "Deathless Marrow"),
    (3001, 3499, "ravasaurhunters"): (261811, "Tor'Rel"),
}
NAMED_MODELS = {(249, 1084, 10184, "onyxia"): "creature/dragon/dragononyxia.m2"}
# The exact NPC and display pair also appears in CMaNGOS ClassicDB's
# creature_template at f6cd2ad306688865d44aaf9a9ca539ccc6a7c2e8. That
# corroboration only applies to a display already observed in Forever.
CORROBORATED_DISPLAYS = {(429, 2792, 14354, "pusillin"): 7552}

# Exact client facts independently checked against the current raid roster and
# CreatureDisplayInfo/CreatureModelData. The WoWBocho export is a reference for
# the join only. No external models, portraits, or renderer are shipped.
REVIEWED_BUILD = "1.60.1.71427"
REVIEWED_EXPORT_HASH = "a4b9be8aae0ac1e70de2895c5723cea9a911b4aeb1aed1dc3289731a70c2a86f"
REVIEWED_CLIENT_DISPLAYS = {
    # (instance, encounter, tracking NPC, normalized encounter): (portrait NPC, display, M2 FileDataID, optional member)
    (2981, 3337, 249790, "bandalarsummitguardian"): (249790, 136071, 7581813),
    (2981, 3338, 250070, "oldgloomlurker"): (250070, 140148, 586057),
    (2981, 3339, 0, "timelostbattalion"): (250081, 136165, 974343, "Vaelorian"),
    (2981, 3340, 257638, "sylvestrisandstormwraith"): (257638, 140306, 921844, "Sylvestris Dusksong"),
    (2981, 3341, 249787, "priestessoftheeclipse"): (249787, 136065, 921844, "Anara Chillwind"),
    (2981, 3342, 253861, "restorationofala'ro"): (253861, 138023, 974343, "Elder Minderel"),
    (2981, 3343, 250074, "trackerstillwind"): (250074, 136167, 974343),
    (2981, 3344, 250076, "ancientofdecay"): (250076, 137771, 122895),
    (2981, 3345, 250075, "gharalistheabyssal"): (250075, 138177, 7579699),
    (2981, 3346, 250077, "kathristhehaunted"): (250077, 136184, 1252028),
    (2981, 3347, 0, "councilofthorns"): (250082, 136168, 974343, "Elder Sendariel"),
    (2981, 3348, 250078, "nythusthedreambound"): (250078, 137726, 7581805),
    (2981, 3349, 250079, "wildking"): (250079, 136172, 974343, "Valdrus Blackthorne"),
    (3052, 3483, 259866, "wellofsorrow"): (259866, 144287, 7579236),
}

# WoWHead Forever identifies these members and their exact display IDs. The
# public raid recordings corroborate membership and the native model table
# validates that each display still resolves to the reviewed model.
RAID_PUBLISHED_MODELS = {
    (3052, 3485, 0, "tormentofthesayaad"): (259906, 2834, 126081, "Darlissa"),
    (3052, 3487, 0, "del'lynarsongwood"): (259911, 142070, 974343),
    (3052, 3490, 0, "sonyadarkhallow"): (259912, 142071, 7581814),
}

def norm(value):
    return re.sub(r"[^a-z0-9']+", "", value.lower().replace("’", "'").removeprefix("the "))


def identity(value):
    return norm(re.sub(r"\s*<[^>]+>|\s*\(Rare\)$", "", value, flags=re.I))


def build_key(value):
    return tuple(map(int, value.split(".")))


def dataset(path, name, collection):
    data = json.loads(path.read_text(encoding="utf-8"))
    meta = data.get("meta", {})
    if (meta.get("product"), meta.get("dataset"), meta.get("clientBuild"), meta.get("license")) != (
        "wowf", name, path.parent.name, "CC BY 4.0"
    ):
        raise ValueError(f"unexpected source metadata in {path}")
    return data[collection]


def unique_display(record):
    displays = {d.get("displayId") for d in record.get("displays", []) if d.get("probability", 0) > 0}
    if len(displays) != 1:
        return None
    ident = next(iter(displays))
    if type(ident) is int and 0 < ident < 2**31:
        return ident
    return None


def single_zero_weight_display(record, available):
    rows = record.get("displays", [])
    if len(rows) == 1 and rows[0].get("probability") == 0:
        display = rows[0].get("displayId")
        if type(display) is int and display in available:
            return display


def portraits(bosses, inputs, available_displays=frozenset(), model_paths=None):
    result = {}
    for instance, game_map, name, npc, encounter in bosses:
        key = norm(name)
        unweighted, variant_set = None, None
        journal = JOURNAL_IDENTITIES.get((instance, encounter, key))
        member = GROUP_PORTRAITS.get((instance, encounter, key))
        anchor = member[2] if member and len(member) == 3 else None
        if (anchor and npc != anchor) or (member and not anchor and npc and member[0] != npc):
            continue
        for build, creatures, encounters in inputs:
            ident = member[0] if member else npc or (journal and journal[0])
            if not ident:
                context = encounters.get(str(encounter), {})
                candidates = context.get("bosses", [])
                if context.get("map") == game_map and len(candidates) == 1:
                    ident = candidates[0]
            observed = creatures.get(str(ident)) if ident else None
            if not observed:
                continue
            names = {identity(name), ALIASES.get((instance, encounter, ident, key))}
            if journal and ident == journal[0]:
                names.add(journal[1])
            if member:
                names.add(norm(member[1]))
            if norm(observed.get("name", "")) not in names:
                continue
            display = unique_display(observed)
            variants = {d["displayId"]: d["probability"] for d in observed.get("displays", [])
                        if type(d.get("displayId")) is int and d.get("probability", 0) > 0}
            if len(variants) > 1 or variant_set:
                # A named NPC can legitimately have multiple appearances. Both snapshots must
                # agree on the current client IDs before selecting a representative appearance.
                if not npc or len(variants) < 2 or not variants.keys() <= available_displays:
                    break
                if variant_set:
                    if variants == variant_set:
                        chosen = min(variants, key=lambda value: (-variants[value], value))
                        result.setdefault(instance, {})[key] = (chosen, ident, variant_build)
                    break
                variant_set, variant_build = variants, build
                continue
            if display and not unweighted and (not available_displays or display in available_displays):
                result.setdefault(instance, {})[key] = (display, ident, build)
                break
            # Some builds report a populated single display with a zero model
            # weight. Require a second matching build and a current client ID.
            candidate = display if display in available_displays else single_zero_weight_display(observed, available_displays)
            if not candidate:
                break
            expected_path = NAMED_MODELS.get((instance, encounter, ident, key))
            corroborated = CORROBORATED_DISPLAYS.get((instance, encounter, ident, key))
            if corroborated == candidate or (expected_path and model_paths and model_paths.get(candidate) == expected_path):
                result.setdefault(instance, {})[key] = (candidate, ident, build)
                break
            if unweighted:
                if unweighted[:2] == (candidate, ident):
                    result.setdefault(instance, {})[key] = unweighted
                break
            unweighted = (candidate, ident, build)
        if member and key in result.get(instance, {}):
            result[instance][key] = (*result[instance][key], *member[1:])
    return result


def add_reviewed_portraits(result, bosses, display_files, published=None):
    count = 0
    for instance, game_map, name, npc, encounter in bosses:
        key = norm(name)
        identity = (instance, encounter, npc, key)
        reviewed = REVIEWED_CLIENT_DISPLAYS.get(identity) or RAID_PUBLISHED_MODELS.get(identity)
        if not reviewed or game_map != instance:
            continue
        actor, display, model_file, *member = reviewed
        if display_files.get(display) != model_file:
            continue
        if identity in REVIEWED_CLIENT_DISPLAYS and published is not None and published.get(str(actor)) != [display]:
            continue
        result.setdefault(instance, {})[key] = (display, actor, REVIEWED_BUILD, *member)
        count += 1
    return count


def render(data):
    lines = [
        "-- Generated by tools/adventure_portraits.py.",
        "-- Data from Efficient Games (https://efficient.games), adapted under CC BY 4.0.",
        f"-- EG Link snapshots pinned to {PIN}. See licenses/EfficientGames-Forever.txt.",
        f"-- Scoped raid display IDs verified against Forever build {REVIEWED_BUILD}. See docs/adventure-center-reference.md.",
        "TwichUI.Adventure.Reference.portraits = {",
    ]
    for instance, rows in sorted(data.items()):
        lines.append(f"    [{instance}] = {{")
        for key, values in sorted(rows.items()):
            fields = ", ".join(json.dumps(value) for value in values)
            lines.append(f"        [{json.dumps(key)}] = {{ {fields} }},")
        lines.append("    },")
    return "\n".join(lines + ["}", ""])


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--snapshots", required=True, type=Path, help="Directory containing EG Link builds as subdirectories")
    parser.add_argument("--display-table", required=True, type=Path, help="Current Forever CreatureDisplayInfo.csv")
    parser.add_argument("--model-table", required=True, type=Path, help="Current Forever CreatureModelData.csv")
    parser.add_argument("--file-list", required=True, type=Path, help="WoW community listfile, FileDataID;path")
    parser.add_argument("--reviewed-display-export", type=Path, help="Optional pinned WoWBocho export for independent confirmation")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    output = subprocess.run(
        ["lua5.1", "-"], input=DUMP, cwd=ROOT, text=True, capture_output=True, check=True,
    ).stdout
    bosses = [(int(i), int(m), name, int(n), int(e)) for i, m, name, n, e in
              (line.split("\t") for line in output.splitlines())]
    sources = []
    for path in sorted(args.snapshots.glob("*/creature_details.enUS.json"),
                       key=lambda p: build_key(p.parent.name), reverse=True):
        companion = path.with_name("encounters.json")
        sources.append((path.parent.name, dataset(path, "creature_details", "creatures"),
                        dataset(companion, "encounters", "encounters") if companion.is_file() else {}))
    if not sources:
        parser.error("no licensed Forever snapshots were found")
    with args.display_table.open(encoding="utf-8-sig", newline="") as source:
        display_models = {int(row["ID"]): int(row["ModelID"]) for row in csv.DictReader(source)}
    with args.model_table.open(encoding="utf-8-sig", newline="") as source:
        model_files = {int(row["ID"]): int(row["FileDataID"]) for row in csv.DictReader(source)}
    with args.file_list.open(encoding="utf-8-sig") as source:
        file_paths = {int(ident): path.lower() for ident, path in
                      (line.strip().split(";", 1) for line in source if ";" in line)
                      if ident.isdecimal() and path.lower() in NAMED_MODELS.values()}
    display_files = {display: model_files[model] for display, model in display_models.items() if model in model_files}
    model_paths = {display: file_paths[ident] for display, ident in display_files.items() if ident in file_paths}
    published = None
    if args.reviewed_display_export:
        raw = args.reviewed_display_export.read_bytes()
        if sha256(raw).hexdigest() != REVIEWED_EXPORT_HASH:
            parser.error("reviewed display export differs from the pinned recording")
        decoded = json.loads(raw)
        if decoded.get("build") != REVIEWED_BUILD:
            parser.error(f"reviewed display export must be from build {REVIEWED_BUILD}")
        published = decoded["d"]
    data = portraits(bosses, sources, display_models.keys(), model_paths)
    expected = len(REVIEWED_CLIENT_DISPLAYS) + len(RAID_PUBLISHED_MODELS)
    if add_reviewed_portraits(data, bosses, display_files, published) != expected:
        parser.error("the client model table or roster no longer confirms every reviewed raid portrait")
    text = render(data)
    if args.check:
        if args.out.read_text(encoding="utf-8") != text:
            parser.error("portraits differ from the pinned source inputs")
    else:
        args.out.write_text(text, encoding="utf-8")
    matched = sum(len(rows) for rows in data.values())
    print(f"{matched}/{len(bosses)} encounter display mappings across {len(data)} playable instances")


if __name__ == "__main__":
    main()
