#!/usr/bin/env python3
"""The owner's 2.8 artwork, cut to game size from assets/originals: nine feature cards, the Living Forge effect
pictures and the Timeflow art. Effect originals are white on black; their brightness becomes the alpha of a white
picture, which the game tints. Needs numpy, Pillow and what tools/encode_blp.py needs.

Usage: python3 tools/make_drop_art.py
"""
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

import encode_blp

ROOT = Path(__file__).resolve().parent.parent
MEDIA = ROOT / "!!!TwichUI/media"
ORIGINALS = ROOT / "assets/originals/!!!TwichUI/media"
FLOOR = 4  # black in the originals is not quite black

# page key -> pixels cut from the top before the 2:1 crop (None: already 2:1)
CARDS = {"actionBars": 128, "interfaceOwnership": 128, "livingForge": 128, "radial": 40, "support": 22,
         "timeflow": 70, "auraweave": 30, "bindings": None, "layoutStudio": None}


def cards():
    with tempfile.TemporaryDirectory() as folder:
        lib = encode_blp.library(folder)
        for key, top in CARDS.items():
            image = Image.open(ORIGINALS / "design-v1/Cards" / (key + ".png")).convert("RGB")
            if top is not None:
                image = image.crop((0, top, image.width, top + image.width // 2))
            small = Path(folder) / (key + ".png")
            image.resize((512, 256), Image.LANCZOS).save(small)
            encode_blp.encode(lib, str(small), str(MEDIA / "design-v1/Cards" / (key + ".blp")))


def light(path):
    a = np.asarray(Image.open(path).convert("L"), np.float32)
    return Image.fromarray((np.clip((a - FLOOR) / (255 - FLOOR), 0, 1) * 255 + .5).astype(np.uint8), "L")


def save(path, alpha, size, peak=False):
    """alpha: an L picture. White everywhere, so filtering never pulls a dark fringe in."""
    a = np.asarray(alpha.resize(size, Image.LANCZOS), np.float32)
    if peak:
        a *= 255 / max(1, a.max())
    out = Image.new("RGBA", size, (255, 255, 255, 0))
    out.putalpha(Image.fromarray(np.clip(a + .5, 0, 255).astype(np.uint8), "L"))
    path.parent.mkdir(parents=True, exist_ok=True)
    out.save(path)


def square(folder, name, side):
    """The middle `side` source pixels: how much of the sprite the art fills, matched to what it replaced."""
    a = light(ORIGINALS / folder / (name + ".png"))
    left = (a.width - side) // 2
    return a.crop((left, left, left + side, left + side))


def effects():
    out = MEDIA / "living-forge"
    for name, side, pixels, peak in (("ember", 600, 64, False), ("glow", 752, 128, False), ("ring", 910, 128, True),
                                     ("smoke", 963, 128, False), ("orb", 990, 128, False)):
        save(out / (name + ".tga"), square("living-forge", name, side), (pixels, pixels), peak)


def coin():
    """4 x 2 poses, row by row, into one row of eight 64 px frames. Sized by height, so the edge-on poses stay thin."""
    sheet = Image.open(ORIGINALS / "living-forge/coin.png").convert("RGBA")
    a = np.array(sheet)
    a[a[..., 3] < 16] = 0
    sheet = Image.fromarray(a, "RGBA")
    w, h = sheet.width / 4, sheet.height / 2
    strip = Image.new("RGBA", (512, 64))
    for i in range(8):
        x, y = i % 4, i // 4
        cell = sheet.crop((round(x * w), round(y * h), round((x + 1) * w), round((y + 1) * h)))
        cell = cell.crop(cell.getchannel("A").point(lambda v: 255 if v > 64 else 0).getbbox())
        width = max(1, round(cell.width * 58 / cell.height))
        # premultiplied while resampling, so clear pixels give the rim no colour of their own
        frame = cell.convert("RGBa").resize((width, 58), Image.LANCZOS).convert("RGBA")
        strip.alpha_composite(frame, (i * 64 + (64 - width) // 2, 3))
    strip.save(MEDIA / "living-forge/coin.tga")


def timeflow():
    out = MEDIA / "timeflow"
    save(out / "glow.tga", square("living-forge", "glow", 800), (64, 64))
    save(out / "mote.tga", square("living-forge", "ember", 300), (32, 32))
    save(out / "burst.tga", square("timeflow", "burst", 710), (128, 128), True)

    now = light(ORIGINALS / "timeflow/now.png")
    cross = int(np.asarray(now, np.float32).sum(1).argmax())  # the cross flare sits on the icon's centre
    half = max(cross, now.height - cross)
    padded = Image.new("L", (half, half * 2), 0)
    padded.paste(now, ((half - now.width) // 2, half - cross))
    save(out / "now.tga", padded, (64, 128))

    # NOW is the right edge: gathered end there, the trail fading out to the left
    wisp = light(ORIGINALS / "timeflow/wisp.png")
    box = wisp.point(lambda v: 255 if v > 8 else 0).getbbox()
    middle = (box[1] + box[3]) // 2
    half = round((box[3] - box[1]) * .85)
    save(out / "wisp.tga", wisp.crop((box[0], middle - half, box[2], middle + half)), (256, 64), True)

    strand = light(ORIGINALS / "timeflow/strand.png")
    box = strand.point(lambda v: 255 if v > 24 else 0).getbbox()
    middle, band = (box[1] + box[3]) // 2, round((box[3] - box[1]) / .6)
    strip = strand.crop((0, middle - band // 2, strand.width, middle - band // 2 + band))
    a = np.asarray(strip.resize((560, 32), Image.LANCZOS), np.float32)
    # the last 48 columns cross into the first, so the thread repeats without a seam
    t = np.linspace(0, 1, 48)[None, :]
    body = a[:, :512].copy()
    body[:, :48] = a[:, 512:] * (1 - t) + a[:, :48] * t
    body = 255 * (np.clip(body, 0, 255) / 255) ** .85
    save(out / "strand.tga", Image.fromarray((body + .5).astype(np.uint8), "L"), (512, 32))

    marks = light(ORIGINALS / "timeflow/lane-marks.png")
    for i, (name, longest) in enumerate((("lane-core", 27), ("lane-defensive", 26), ("lane-utility", 23))):
        cell = marks.crop((i * marks.width // 3, 0, (i + 1) * marks.width // 3, marks.height))
        cell = cell.crop(cell.point(lambda v: 255 if v > 32 else 0).getbbox())
        k = longest / max(cell.size)
        small = cell.resize((max(1, round(cell.width * k)), max(1, round(cell.height * k))), Image.LANCZOS)
        canvas = Image.new("L", (32, 32), 0)
        canvas.paste(small, ((32 - small.width) // 2, (32 - small.height) // 2))
        save(out / (name + ".tga"), canvas, (32, 32))


if __name__ == "__main__":
    cards(); effects(); coin(); timeflow()
