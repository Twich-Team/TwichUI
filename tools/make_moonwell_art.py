#!/usr/bin/env python3
"""Cuts the owner's moonwell painting into media/npcs/moonwell.tga and moonwell-small.tga, standard library only.

The original (assets/originals/!!!TwichUI/media/npcs/moonwell.png, never shipped) has faint marks in the empty area around
the well, so only the largest solid shape is kept, cleaned as tools/make_npc_art.py cleans its sheet, and trimmed to the
well before it is sized: 64 px for the settings tile and 32 px for the world map and minimap markers.

    python3 tools/make_moonwell_art.py [--out '!!!TwichUI/media/npcs']
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_map_tool_icons import read_png  # noqa: E402
import make_settings_icons as SI  # noqa: E402
from make_npc_art import SIZES  # noqa: E402


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(root, "assets", "originals", "!!!TwichUI", "media", "npcs", "moonwell.png"))
    ap.add_argument("--out", default=os.path.join(root, "!!!TwichUI", "media", "npcs"))
    args = ap.parse_args()
    w, h, pixels, has_alpha = read_png(args.src)
    if not has_alpha:
        raise SystemExit("%s: no alpha channel" % args.src)
    alpha = [[row[x * 4 + 3] for x in range(w)] for row in pixels]
    lab, parts = SI.solid_parts(w, h, alpha)
    well = max(parts, key=lambda p: p[1])
    rows, (cw, ch), _ = SI.clean_icon(pixels, alpha, lab, {well[0]}, well[4])
    cbox, _ = SI.content_and_area(rows, cw, ch)
    longest = max(cbox[2] - cbox[0], cbox[3] - cbox[1])
    for suffix, side, fit in SIZES:
        canvas, (ow, oh) = SI.place(rows, cbox, fit / float(longest), side)
        SI.write_tga(os.path.join(args.out, "moonwell" + suffix + ".tga"), canvas, side)
        print("moonwell%s %dx%d on %d" % (suffix, ow, oh, side))


if __name__ == "__main__":
    main()
