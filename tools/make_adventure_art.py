#!/usr/bin/env python3
"""Build the Adventure Center's wide dungeon banners from the Group Finder paintings.

The Group Finder sources (assets/groupfinder-*-source.png, documented in
assets/groupfinder-art.md) are original painted octagonal medallions. Each banner
crops the painting inside the bronze rim (a 9% inset), scales it to 512x256 with a
bicubic filter, softens it slightly so the upscale reads as paint rather than
pixels, darkens it to sit under ivory text, and fades its left edge into the
espresso panel colour. UI.Banner crops the 2:1 image to each frame's own
proportions (never stretched). Originals are untouched.

    python3 tools/make_adventure_art.py [--out DIR] [--contact-sheet PNG]
"""
import argparse
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
OUT = ROOT / "!!!TwichUI/media/adventure"
ESPRESSO = (22, 16, 12)
W, H = 512, 256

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
# Where the band sits vertically in the square (0 top .. 1 bottom): the doorway is usually a little below centre.
FOCUS = {"maraudon": .55, "deadmines": .52, "stockade": .5, "dire-maul": .45, "stratholme": .45}


def cells(sheet, grid):
    img = Image.open(ASSETS / sheet).convert("RGB")
    rows, cols = len(grid), len(grid[0])
    for r, row in enumerate(grid):
        for c, name in enumerate(row):
            box = (round(img.width * c / cols), round(img.height * r / rows),
                   round(img.width * (c + 1) / cols), round(img.height * (r + 1) / rows))
            yield name, img.crop(box)


def banner(cell, focus=.5, raid=False):
    w, h = cell.size
    inset = .09
    inner = cell.crop((int(w * inset), int(h * inset), int(w * (1 - inset)), int(h * (1 - inset))))
    side = inner.width
    band_h = side // 2
    top = int(max(0, min(inner.height - band_h, inner.height * focus - band_h / 2)))
    band = inner.crop((0, top, side, top + band_h)).resize((W, H), Image.BICUBIC)
    band = band.filter(ImageFilter.GaussianBlur(1.1))
    band = ImageEnhance.Brightness(band).enhance(.78 if raid else .86)
    band = ImageEnhance.Color(band).enhance(.9)
    # Left fade into espresso so titles sit on calm paint; a gentle bottom fade for the tab row.
    px = band.load()
    for x in range(W):
        fx = min(1.0, max(0.0, (x - 40) / 260.0))
        for y in range(H):
            fy = min(1.0, max(0.0, (H - y) / 70.0))
            k = (0.18 + 0.82 * fx) * (0.55 + 0.45 * fy)
            r, g, b = px[x, y]
            px[x, y] = (int(ESPRESSO[0] + (r - ESPRESSO[0]) * k), int(ESPRESSO[1] + (g - ESPRESSO[1]) * k),
                        int(ESPRESSO[2] + (b - ESPRESSO[2]) * k))
    return band  # 24-bit: banners are opaque


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(OUT))
    ap.add_argument("--contact-sheet")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    made = []
    for sheet, grid in SHEETS:
        for name, cell in cells(sheet, grid):
            img = banner(cell, FOCUS.get(name, .5))
            img.save(out / ("banner-%s.tga" % name))
            made.append((name, img))
            if name == "dungeon-entrance":
                raid = banner(cell, .5, raid=True)
                raid.save(out / "banner-raid.tga")
                made.append(("raid", raid))
    if args.contact_sheet:
        cols = 4
        rows = (len(made) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * 260, rows * 140), ESPRESSO)
        for i, (_, img) in enumerate(made):
            sheet.paste(img.resize((256, 128)).convert("RGB"), ((i % cols) * 260, (i // cols) * 140))
        sheet.save(args.contact_sheet)
    print("banners:", len(made))


if __name__ == "__main__":
    main()
