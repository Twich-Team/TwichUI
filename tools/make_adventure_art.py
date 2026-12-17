#!/usr/bin/env python3
"""Build runtime Adventure Center textures from the published artwork sources.

Adventure Center uses separate scene and icon sources. Landscape masters feed the 2:1
banners. Legacy icon cells yield border-free thumbnails for a shared Lua frame.

    python3 tools/make_adventure_art.py [--out DIR] [--contact-sheet PNG]
    python3 tools/make_adventure_art.py --group-finder-roles [--out DIR] [--contact-sheet PNG]
"""
import argparse
import math
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
OUT = ROOT / "!!!TwichUI/media/adventure"
ESPRESSO = (22, 16, 12)

CLASSIC = [
    ["maraudon", "zul-farrak", "uldaman", "deadmines"],
    ["wailing-caverns", "ragefire-chasm", "shadowfang-keep", "blackfathom-deeps"],
    ["stockade", "gnomeregan", "razorfen-kraul", "razorfen-downs"],
    ["scarlet-monastery", "sunken-temple", "dire-maul", "stratholme"],
    ["lower-blackrock-spire", "upper-blackrock-spire", "ancient-zul-gurub", "dungeon-entrance"],
]
SHEETS = [
    ("groupfinder-classic-dungeons-source.png", CLASSIC),
    ("groupfinder-dungeons-source.png", [["blackrock-depths", "scholomance"]]),
    ("groupfinder-forever-dungeons-source.png",
     [["alcaz-prison", "blackmaw-hold"], ["city-of-dalaran", "excavation-site-wetlands"]]),
]
PREMIUM = ASSETS / "adventure-center"
DUNGEONS = [
    ("dungeon-scenes", [["ragefire-chasm", "deadmines"], ["wailing-caverns", "shadowfang-keep"]]),
    ("campaign-scenes", [["blackfathom-deeps", "blackrock-depths"], ["scholomance", "scene-camp"]]),
    ("support-scenes", [["scene-alliance", "scene-players"], ["scene-reputation", "onyxia"]]),
    ("more-dungeons", [["zul-farrak", "stockade"], ["scarlet-monastery", "ancient-zul-gurub"]]),
    ("raids", [["molten-core", "blackwing-lair"], ["naxxramas", "ahnqiraj"]]),
    ("faction-scenes", [["scene-hydraxian", "scene-argent"], ["scene-thorium", "scene-cenarion"]]),
    ("forever-journeys", [["hall-of-thanes", "ruins-of-lordaeron"], ["drowned-city", "kroldok-stronghold"]]),
    ("forever-endgame", [["shapers-terrace", "barrow-deeps"], ["hyjal-summit", "alcaz-prison"]]),
]
EMBLEMS = [["wayfinder", "company", "journal"], ["treasure", "hourglass", "traveler"],
           ["milestone", "pennant", "scroll"]]
BOSSES = [
    ("bosses", [["oggleflint", "taragaman"], ["jergosh", "bazzalan"]]),
    ("blackrock-bosses", [["thaurissan", "angerforge"], ["gerstahn", "incendius"]]),
]
THUMBNAILS = {"onyxia", "molten-core", "blackwing-lair", "naxxramas", "ahnqiraj", "barrow-deeps", "hyjal-summit",
              "hall-of-thanes", "ruins-of-lordaeron", "drowned-city", "kroldok-stronghold", "shapers-terrace"}
LANDSCAPES = {
    "banner-ragefire-chasm": "ragefire-landscape-source.png",
    "banner-waygate": "waygate-landscape-source.png",
    "banner-gnomeregan": "gnomeregan-landscape-source.png",
    "banner-uldaman": "uldaman-landscape-source.png",
    "banner-maraudon": "maraudon-landscape-source.png",
    "banner-razorfen-kraul": "razorfen-kraul-landscape-source.png",
    "banner-razorfen-downs": "razorfen-downs-landscape-source.png",
    "banner-sunken-temple": "sunken-temple-landscape-source.png",
    "banner-dire-maul": "dire-maul-landscape-source.png",
    "banner-stratholme": "stratholme-landscape-source.png",
    "banner-blackrock-spire": "blackrock-spire-landscape-source.png",
    "banner-city-of-dalaran": "dalaran-ruins-landscape-source.png",
    "banner-blackmaw-hold": "blackmaw-landscape-source.png",
    "banner-barrow-deeps": "barrow-landscape-source.png",
}
FEATURE_ART = {
    "scene-raid-gear": ("raid-gear-source.png", (512, 256)),
    "scene-potential-upgrades": ("potential-upgrades-source.png", (512, 256)),
    "scene-progression": ("progression-landscape-source.png", (1024, 256)),
    "scene-timbermaw": ("faction-timbermaw-source.png", (1024, 512)),
    "scene-brood": ("faction-brood-source.png", (1024, 512)),
    "scene-zandalar": ("faction-zandalar-source.png", (1024, 512)),
    "scene-watchers": ("faction-winterspring-watchers-source.png", (1024, 512)),
    "scene-hyjal": ("faction-hyjal-source.png", (1024, 512)),
    "scene-barkskin": ("faction-barkskin-source.png", (1024, 512)),
}


def cells(sheet, grid, mode="RGB"):
    img = Image.open(ASSETS / sheet).convert(mode)
    rows, cols = len(grid), len(grid[0])
    for r, row in enumerate(grid):
        for c, name in enumerate(row):
            box = (round(img.width * c / cols), round(img.height * r / rows),
                   round(img.width * (c + 1) / cols), round(img.height * (r + 1) / rows))
            yield name, img.crop(box)


def medallion_inner(cell):
    # Keep the square field inside the original octagonal bronze surround.
    side = round(min(cell.size) * .64)
    left = (cell.width - side) // 2
    top = (cell.height - side) // 2
    return cell.crop((left, top, left + side, top + side)).resize((64, 64), Image.Resampling.LANCZOS)


def icon(source, size, inset=None):
    """Trim transparent canvas, keep a small safety inset, and preserve antialiased alpha."""
    bounds = source.getchannel("A").point(lambda a: 255 if a >= 32 else 0).getbbox()
    if not bounds:
        raise ValueError("rendered icon has no foreground")
    art = source.crop(bounds)
    if inset is None:
        inset = max(1, round(size * .045))
    art.thumbnail((size - 2 * inset, size - 2 * inset), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size))
    canvas.paste(art, ((size - art.width) // 2, (size - art.height) // 2))
    return canvas


def dial_textures():
    """Build neutral, tintable texture pieces for the native readiness progress widget."""
    track = Image.new("RGBA", (256, 256))
    for y in range(256):
        for x in range(256):
            radius = math.hypot(x + .5 - 128, y + .5 - 128)
            if radius <= 117:
                if radius < 75:
                    shade = 25 + round((256 - y) / 30)
                    rgb = shade, shade - 8, shade - 13
                else:
                    inset = abs(radius - 84)
                    shade = 81 - round(inset * 2) + round((256 - y) / 35)
                    rgb = shade, round(shade * .80), round(shade * .64)
                track.putpixel((x, y), (*rgb, 255))

    atlas = Image.new("RGBA", (512, 512))
    step = math.tau / 100
    for i in range(100):
        angle = (i + .5) * step
        left = math.floor(128 + 84 * math.sin(angle) + .5) - 18
        top = math.floor(128 - 84 * math.cos(angle) + .5) - 18
        u, v = i % 10 * 40 + 2, i // 10 * 40 + 2
        for y in range(36):
            for x in range(36):
                dx, dy = left + x + .5 - 128, top + y + .5 - 128
                radius = math.hypot(dx, dy)
                delta = (math.atan2(dx, -dy) - angle + math.pi) % math.tau - math.pi
                edge = min(radius - 75, 94 - radius, .8 + (step / 2 - abs(delta)) * radius)
                if edge > 0:
                    shade = round(169 + 80 * max(0, 1 - abs(radius - 87) / 13))
                    atlas.putpixel((u + x, v + y), (shade, shade, shade, round(min(1, edge) * 255)))
    return {"readiness-dial-track": track, "readiness-dial-fill": atlas}


def premium_art(out):
    made = {}
    for sheet, grid in DUNGEONS:
        for name, art in cells(PREMIUM / f"{sheet}-source.png", grid):
            if name in THUMBNAILS:
                made[f"thumb-{name}"] = ImageOps.fit(art, (64, 64), Image.Resampling.LANCZOS)
            name = name if name.startswith("scene-") else f"banner-{name}"
            made[name] = ImageOps.fit(art, (512, 256), Image.Resampling.LANCZOS)
    welcome = Image.open(PREMIUM / "welcome-source.png").convert("RGB")
    made["scene-welcome"] = ImageOps.fit(welcome, (1024, 256), Image.Resampling.LANCZOS)
    for sheet, grid in BOSSES:
        for name, art in cells(PREMIUM / f"{sheet}-source.png", grid):
            made[f"boss-{name}"] = ImageOps.fit(art, (128, 128), Image.Resampling.LANCZOS)
    for name, filename in LANDSCAPES.items():
        master = Image.open(PREMIUM / filename).convert("RGB")
        if master.width < 1024 or master.height < 512:
            raise ValueError(f"{filename}: requires a landscape master of at least 1024 × 512")
        made[name] = ImageOps.fit(master, (1024, 512), Image.Resampling.LANCZOS)
    for name, (filename, size) in FEATURE_ART.items():
        with Image.open(PREMIUM / filename) as source:
            if source.width < size[0] or source.height < size[1]:
                raise ValueError(f"{filename}: source must cover {size[0]} × {size[1]} without enlargement")
            made[name] = ImageOps.fit(source.convert("RGB"), size, Image.Resampling.LANCZOS)
    emblems = list(cells(PREMIUM / "emblems-source.png", EMBLEMS, "RGBA"))
    for name in ("readiness", "wishlist"):
        emblems.append((name, Image.open(PREMIUM / f"{name}-source.png").convert("RGBA")))
    for name, art in emblems:
        made[f"emblem-{name}"] = icon(art, 128)
        made[f"emblem-{name}-small"] = icon(art, 32)
    shield = emblems[-2][1]
    made["broker-readiness"] = icon(shield, 64)
    bezel = Image.open(PREMIUM / "readiness-bezel-source.png").convert("RGBA")
    made["readiness-dial-bezel"] = icon(bezel, 256)
    defeat = Image.open(PREMIUM / "defeat-mark-source.png").convert("RGBA")
    made["defeated-seal"] = icon(defeat, 64)
    made.update(dial_textures())
    for name, art in made.items():
        art.save(out / f"{name}.tga")
    return made


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path)
    ap.add_argument("--contact-sheet")
    ap.add_argument("--group-finder-roles", action="store_true")
    args = ap.parse_args()
    out = args.out or (OUT.with_name("groupfinder") if args.group_finder_roles else OUT)
    out.mkdir(parents=True, exist_ok=True)
    made = {}
    if args.group_finder_roles:
        for role in ("tank", "healer", "damage"):
            with Image.open(PREMIUM / f"groupfinder-role-{role}-source.png") as source:
                rendered = icon(source.convert("RGBA"), 128, inset=8)
            name = f"role-{role}"
            rendered.save(out / f"{name}.tga")
            made[name] = rendered
    else:
        for sheet, grid in SHEETS:
            for name, cell in cells(sheet, grid):
                img = medallion_inner(cell)
                img.save(out / f"thumb-{name}.tga")
                made[f"thumb-{name}"] = img
        made.update(premium_art(out))
    if args.contact_sheet:
        cols = 4
        rows = (len(made) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * 260, rows * 140), ESPRESSO)
        for i, img in enumerate(made.values()):
            preview = ImageOps.contain(img, (256, 128))
            sheet.paste(preview, ((i % cols) * 260 + (256 - preview.width) // 2, (i // cols) * 140),
                        preview if preview.mode == "RGBA" else None)
        sheet.save(args.contact_sheet)
    print("textures:", len(made))


if __name__ == "__main__":
    main()
