#!/usr/bin/env python3
"""Lightweight audit of the artwork shipped in the addon folders.

Reports size per folder, files no code appears to reference, literal media paths that do not exist, exact
duplicates, and development or source files inside a shipped folder. `--check` fails (exit 1) on missing
references, duplicates, source files or a new large TGA; unreferenced candidates are only reported, because many textures are
named at run time and must be judged by a person before they are moved to assets/archive/.

    python3 tools/asset_audit.py [--check] [--manifest docs/asset-manifest.md]
"""
import argparse, collections, hashlib, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHIPPED = ["!!!TwichUI", "TwichUI_Settings", "TwichUI_Workshop", "TwichUI_Fishing",
           "TwichUI_NavData", "TwichUI_Diagnostics", "TwichUI_Places"]
GAME = (".tga", ".blp", ".ogg", ".mp3", ".ttf", ".otf")
SOURCE = (".png", ".jpg", ".jpeg", ".psd", ".svg", ".webp", ".xcf", ".kra", ".ai")
SIZE_SUFFIX = re.compile(r"(-small|-tiny|-large|_((brass|neutral)_)?(16|20|24|32|40|48|64|128|256|512|1024))$")
# Named at run time, checked by hand: the code builds the file name from parts.
RUNTIME_NAMED = {
    "media/auraweave/ink/": "auraweave/Effects.lua: ink layers, wisps by theme",
    "media/npcs/prof-": "npcs/Kinds.lua: NK.PROFESSIONS, one per profession",
    "media/living-interface-v2/": "experience/LivingInterface.lua: painted bodies, flipbooks, accents and currents",
    "media/living-interface/": "experience/LivingInterface.lua: material roles and neutral tint variants",
    "media/guildbank/frame-": "FrameLook.lua: FRAME_DIR .. part",
    "media/sounds/timeflow/": "modules/Media.lua: TIMEFLOW baked levels",
    "media/sounds/quiet-forged/": "modules/Media.lua: family .. variant",
    "media/style-v2/craft/": "CraftLook.lua: skin .. state",
    "media/textures/maptool-": "pins/MapTools.lua: tool name",
    "media/textures/place-": "map place icons by kind",
    "media/textures/twichui-broker": "SettingsBroker.lua: TEX .. state",
}
# No reference found, kept until someone confirms.
UNSURE = {
    "media/auction/list-bookmark-": "likely superseded by the design-v1 bookmark art; a test still reads them",
    "media/auction/vendor-warning.tga": "64 px copy of the -small file the game uses",
}
# Large art ships compressed (tools/encode_blp.py). The baseline lists existing art
# and the exceptions documented alongside their paths.
BASELINE = os.path.join(ROOT, "tools", "art_baseline.txt")
LARGE = 256 * 256


def large_tga(path):
    if not path.lower().endswith(".tga"):
        return False
    with open(path, "rb") as handle:
        head = handle.read(18)
    return int.from_bytes(head[12:14], "little") * int.from_bytes(head[14:16], "little") >= LARGE


MEDIA_PATH = re.compile(r"(?:addons(?:\\\\|\\|/)([A-Za-z0-9_!]+)(?:\\\\|\\|/))?(media(?:\\\\|\\|/)[A-Za-z0-9_\-\\/]+?\.(?:tga|blp|ogg|ttf))", re.I)


def walk():
    for addon in SHIPPED:
        for folder, _, names in os.walk(os.path.join(ROOT, addon)):
            for name in names:
                yield addon, os.path.join(folder, name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--manifest")
    args = parser.parse_args()

    code, art, sources, total = [], [], [], 0
    for addon, path in walk():
        total += os.path.getsize(path)
        low = path.lower()
        if low.endswith((".lua", ".xml", ".toc")):
            with open(path, errors="ignore") as handle:
                code.append((addon, handle.read()))
        elif low.endswith(GAME):
            art.append((addon, path))
        elif low.endswith(SOURCE):
            sources.append(os.path.relpath(path, ROOT))
    text = "\n".join(body for _, body in code).lower()
    words = set(re.findall(r"[a-z0-9_\-]+", text))
    prefixes = set(re.findall(r"([a-z]+[-_])[\"'\]]\s*\]?\s*\.\.", text))

    def referenced(path):
        stem = os.path.splitext(os.path.basename(path))[0].lower()
        base = SIZE_SUFFIX.sub("", stem)
        names = {stem, base} | {base[len(p):] for p in prefixes if base.startswith(p)}
        return bool(names & words)

    def listed(path, table):
        rel = path.replace(os.sep, "/")
        return any("/" + key in rel for key in table)

    unnamed = [os.path.relpath(p, ROOT) for _, p in art if not referenced(p)]
    unsure = [p for p in unnamed if listed(p, UNSURE)]
    unused = [p for p in unnamed if not listed(p, UNSURE) and not listed(p, RUNTIME_NAMED)]
    existing = {os.path.relpath(p, os.path.join(ROOT, a)).replace(os.sep, "/").lower() for a, p in walk()}
    missing = set()
    for addon, body in code:
        for owner, match in MEDIA_PATH.findall(body):
            if owner and owner.lower() not in {a.lower() for a in SHIPPED}:
                continue   # another addon's file
            rel = re.sub(r"\\+", "/", match).lower()
            if not any(rel == e or e.endswith("/" + rel) for e in existing):
                missing.add(f"{addon}: {rel}")
    digests = collections.defaultdict(list)
    for _, path in art:
        with open(path, "rb") as handle:
            digests[hashlib.sha256(handle.read()).hexdigest()].append(os.path.relpath(path, ROOT))
    duplicates = [group for group in digests.values() if len(group) > 1]

    folders = collections.defaultdict(lambda: [0, 0])
    for _, path in art:
        key = os.path.dirname(os.path.relpath(path, ROOT)).replace(os.sep, "/")
        folders[key][0] += 1
        folders[key][1] += os.path.getsize(path)
    art_bytes = sum(size for _, size in folders.values())
    mb = lambda n: f"{n / 1e6:.1f} MB"
    lines = [f"Shipped addon folders: {mb(total)}; artwork, sound and fonts: {mb(art_bytes)} in {len(art)} files.",
             f"Unreferenced candidates: {len(unused)}; kept but unsure: {len(unsure)}. Missing literal references: {len(missing)}. "
             f"Duplicate groups: {len(duplicates)}. Source files in shipped folders: {len(sources)}."]
    print("\n".join(lines))
    for title, items in (("Unreferenced candidates", sorted(unused)), ("Kept but unsure", sorted(unsure)), ("Missing", sorted(missing)),
                         ("Duplicates", [" = ".join(g) for g in duplicates]), ("Source files", sorted(sources))):
        if items:
            print(f"\n{title}:")
            print("\n".join("  " + i for i in items[:60]))
    with open(BASELINE) as handle:
        allowed = set(handle.read().split("\n"))
    oversized = sorted(rel for rel in (os.path.relpath(p, ROOT).replace(os.sep, "/") for _, p in art if large_tga(p))
                       if rel not in allowed)
    if oversized:
        print("\nNew large TGA files (ship them compressed, see docs/asset-rules.md):")
        print("\n".join("  " + i for i in oversized))
    if args.manifest:
        with open(os.path.join(ROOT, args.manifest), "w") as out:
            out.write("# Production asset manifest\n\nGenerated by `python3 tools/asset_audit.py --manifest "
                      "docs/asset-manifest.md`. Every file under these folders ships.\n\n")
            out.write("\n".join(lines) + "\n\n| Folder | Files | Size |\n| --- | ---: | ---: |\n")
            for key in sorted(folders, key=lambda k: -folders[k][1]):
                out.write(f"| `{key}` | {folders[key][0]} | {mb(folders[key][1])} |\n")
            for title, table in (("Named at run time", RUNTIME_NAMED), ("Kept but unsure", UNSURE)):
                out.write(f"\n## {title}\n\n" + "".join(f"- `{k}`: {v}\n" for k, v in table.items()))
    if args.check and (missing or duplicates or sources or oversized):
        sys.exit(1)


if __name__ == "__main__":
    main()
