#!/usr/bin/env python3
"""Draws the source for the Personal Vitals navigation icon (assets/settings-icons-8-source.png): the shipped bronze
diamond with a green health channel and a blue power channel. No class emblem: it stands for the page, not a class.
make_settings_icons.py cuts it into media/icons like every other sheet icon. Needs Pillow."""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SIZE, SCALE = 1254, 2
BRONZE, BRASS, DARK = (126, 82, 44, 255), (222, 170, 96, 255), (24, 18, 14, 255)
HEALTH, POWER = ((88, 139, 53), (154, 205, 104)), ((23, 108, 170), (96, 178, 232))


def S(points):
    return [(x * SCALE, y * SCALE) for x, y in points]


def channel(draw, top, height, right, lean, colors):
    left = 500
    outer = [(left, top), (right, top), (right + lean, top + height / 2), (right, top + height), (left, top + height)]
    draw.polygon(S(outer), fill=DARK)
    draw.line(S(outer + outer[:1]), fill=BRONZE, width=34 * SCALE, joint="curve")
    inner = [(left, top + 30), (right - 16, top + 30), (right + lean - 36, top + height / 2),
             (right - 16, top + height - 30), (left, top + height - 30)]
    draw.polygon(S(inner), fill=colors[0] + (255,))
    draw.line(S([(left, top + 52), (right - 24, top + 52)]), fill=colors[1] + (255,), width=22 * SCALE)


def main():
    sheet = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(sheet)
    channel(draw, 397, 220, 1070, 100, HEALTH)
    channel(draw, 637, 220, 1000, 100, POWER)
    centre, half = (412, 627), 372
    diamond = [(centre[0], centre[1] - half), (centre[0] + half, centre[1]), (centre[0], centre[1] + half),
               (centre[0] - half, centre[1])]
    draw.polygon(S(diamond), fill=DARK)
    draw.line(S(diamond + diamond[:2]), fill=BRONZE, width=76 * SCALE, joint="curve")
    draw.line(S(diamond + diamond[:2]), fill=BRASS, width=22 * SCALE, joint="curve")
    small = half * .46
    gem = [(centre[0], centre[1] - small), (centre[0] + small, centre[1]), (centre[0], centre[1] + small),
           (centre[0] - small, centre[1])]
    draw.polygon(S(gem), fill=BRONZE)
    draw.polygon(S([gem[0], gem[1], centre]), fill=BRASS)
    draw.polygon(S([gem[3], gem[0], centre]), fill=(244, 206, 134, 255))
    sheet.resize((SIZE, SIZE), Image.LANCZOS).save(ROOT / "assets" / "settings-icons-8-source.png")


if __name__ == "__main__":
    main()
