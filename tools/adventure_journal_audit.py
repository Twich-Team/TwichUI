#!/usr/bin/env python3
"""Compare TwichUI's loaded catalog with a local Exehn DungeonJournal installation.

Exports aggregate coverage only. The comparison reads static tables as text and never executes
the compared addon. Runtime additions, alternate tables and external map assets are outside this audit.
"""
from argparse import ArgumentParser
from collections import defaultdict
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
DUMP = r'''
TwichUI = {}
for _, module in ipairs({ "Content", "data/Dungeons1", "data/Dungeons2", "data/Raids", "data/Forever",
    "data/Availability", "data/ForeverCatalog", "data/DropTableObservations", "data/Factions" }) do
    dofile("!!!TwichUI/adventure/" .. module .. ".lua")
end
local C = TwichUI.Adventure.Content
for _, inst in ipairs(C.All()) do
    print("instance", inst.id, inst.name, inst.availability)
    for _, boss in ipairs(inst.bosses) do print("boss", inst.id, boss.name) end
    for _, q in ipairs(inst.quests or {}) do if q.id then print("quest", inst.id, q.id) end end
end
for id, item in pairs(C.Items()) do
    for _, source in ipairs(item.sources) do
        if source.instance then
            local category = source.kind == "quest" and "reward"
                or source.dropType == "assembly" and "assembly" or source.dropType == "recipepool" and "pool" or "drop"
            print(category, source.instance, id)
        elseif source.faction then print("rep", source.faction, id) end
    end
end
'''
HEADER = re.compile(r'(?m)^(?: {4}|(?:FDJ\.)?DB)\["([^"]+)"\]\s*=\s*\{')
TOKEN = re.compile(r'--\[(=*)\[.*?\]\1\]|--[^\n]*|"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'|[{}]', re.S)
FIELDS = re.compile(r'\b(quests|bosses|loot|trash|trashLoot|rewardItems)\s*=\s*\{')

def norm(value):
    return re.sub(r"[^a-z0-9]+", "", value.lower().removeprefix("the "))

def table_end(text, start):
    level = 0
    for match in TOKEN.finditer(text, start):
        if match[0] == "{":
            level += 1
        elif match[0] == "}":
            level -= 1
            if level == 0:
                return match.end()
    raise ValueError("unterminated comparison table")

def installed(path):
    text = (path / "Data" / "Dungeons.lua").read_text(encoding="utf-8-sig")
    for m in HEADER.finditer(text):
        start = m.end() - 1
        body = text[start:table_end(text, start)]
        result = defaultdict(set)
        for f in FIELDS.finditer(body):
            pos = f.end() - 1
            block = body[pos:table_end(body, pos)]
            key = f[1]
            if key == "quests":
                result["quest"].update(map(int, re.findall(r'\bid\s*=\s*(\d+)', block)))
            elif key == "bosses":
                result["boss"].update(norm(x) for x in re.findall(r'\bname\s*=\s*"([^"]+)"', block))
            else:
                result["reward" if key == "rewardItems" else "drop"].update(map(int, re.findall(r'\{\s*(\d+)\s*,', block)))
        yield m[1], result

def compare(path):
    output = subprocess.run(["lua5.1", "-"], input=DUMP, cwd=ROOT, text=True, capture_output=True, check=True).stdout
    native, by_name, names = defaultdict(lambda: defaultdict(set)), {}, {}
    for line in output.splitlines():
        kind, ident, value, *status = line.split("\t")
        ident = int(ident)
        if kind == "instance":
            by_name[norm(value)] = ident
            names[ident] = value
        else:
            native[ident][kind].add(norm(value) if kind == "boss" else int(value))
    wing_alias = {"scarletmonastery": 189, "diremaul": 429, "stratholme": 329,
                 "stockade": 34, "shapersterrace": 3001, "hallofthanes": 3065}
    combined, unmatched = defaultdict(lambda: defaultdict(set)), []
    for name, data in installed(path):
        ident = by_name.get(norm(name)) or wing_alias.get(norm(name.split(":")[0]))
        if not ident:
            unmatched.append(name)
        else:
            for kind, values in data.items():
                combined[ident][kind].update(values)
    lines = ["# Local DungeonJournal comparison", "",
             "Evidence compares static base tables from the installed DungeonJournal 3.0.8 format with TwichUI's loaded catalog.",
             "Columns count unique boss names or IDs within an instance. The numerator is shared with TwichUI.",
             "Wing lists are combined by instance. Alias differences, conditional Lua overlays, shared-loot tables, and vendor inventories require separate verification.",
             "The comparison is a gap indicator. Its data stays local, and TwichUI ships the independently licensed Forever reference.", "",
             "| Instance | Boss names | Specific drop or access IDs | Additional shared recipe IDs | Quest IDs | Reward IDs |",
             "|---|---:|---:|---:|---:|---:|"]
    pool_matches = {}
    for ident, result in sorted(combined.items()):
        cells = [f"{len(result[k] & native[ident][k])}/{len(result[k])}" for k in ("boss", "drop", "quest", "reward")]
        pool_matches[ident] = (result["drop"] - native[ident]["drop"]) & native[ident]["pool"]
        cells.insert(2, str(len(pool_matches[ident])))
        lines.append("| " + " | ".join([names[ident], *cells]) + " |")
    totals = [(sum(len(r[k] & native[i][k]) for i, r in combined.items()), sum(len(r[k]) for r in combined.values()))
              for k in ("boss", "drop", "quest", "reward")]
    cells = [f"{found}/{seen}" for found, seen in totals]
    shared_pools = sum(map(len, pool_matches.values()))
    cells.insert(2, str(shared_pools))
    lines.append("| **Total** | " + " | ".join(cells) + " |")
    all_drops = set().union(*(data["drop"] | data["pool"] for data in native.values()))
    as_reward, as_assembly, in_other_instance, without_source = 0, 0, 0, 0
    for ident, result in combined.items():
        missing = result["drop"] - native[ident]["drop"] - pool_matches[ident]
        rewards = missing & native[ident]["reward"]
        assembled = (missing - rewards) & native[ident]["assembly"]
        other = (missing - rewards - assembled) & all_drops
        as_reward += len(rewards)
        as_assembly += len(assembled)
        in_other_instance += len(other)
        without_source += len(missing - rewards - assembled - other)
    lines += ["", f"Matched {len(combined)} instance groups. Unmapped headings: " + (", ".join(unmatched) or "none") + ".",
              f"TwichUI's loaded catalog has {len(by_name)} instance records. Its raid and reputation coverage is outside this DungeonJournal base-table comparison.",
              "", f"Shared recipe pools account for {shared_pools} additional same-instance claims. These entries identify groups of "
              "bosses sharing recipes and leave individual boss placement open.",
              f"Of the {totals[1][1] - totals[1][0] - shared_pools} remaining claims, {as_reward} are cataloged as quest rewards for that instance, "
              f"{as_assembly} are assembled from drops at that instance, {in_other_instance} have a drop or access source at a different instance, "
              f"and {without_source} have no instance drop or access source. "
              "Verifying these locations requires evidence for the specific instance."]
    return "\n".join(lines) + "\n"

def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("journal", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    args.out.write_text(compare(args.journal), encoding="utf-8")

if __name__ == "__main__":
    main()
