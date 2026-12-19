#!/usr/bin/env python3
"""Builds the Auction House "Save to list" bookmark textures from the supplied 256x256 RGBA masters
(assets/auction-list-bookmark/): media/auction/list-bookmark-{unsaved,saved}[-small].tga, 64 px and 32 px.

Standard library only. The PNG reader, premultiplied-alpha resampler and colour bleed are the repo's shared ones
(make_map_tool_icons.read_png, make_layout_wizard_art.fit, make_settings_icons.write_tga). The masters are scaled whole:
the canvas is not trimmed and both states use the identical box, so padding and alignment match exactly.

    python3 tools/make_auction_bookmark_art.py [--out '!!!TwichUI/media/auction']
"""
import argparse
import os
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_map_tool_icons import read_png  # noqa: E402
from make_layout_wizard_art import fit  # noqa: E402
import make_settings_icons as SI  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/auction-list-bookmark"
STATES = ("unsaved", "saved")
SIZES = (("", 64), ("-small", 32))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / "!!!TwichUI/media/auction")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for state in STATES:
        w, h, pixels, alpha = read_png(SOURCE / ("auction-list-bookmark-%s.png" % state))
        if (w, h) != (256, 256) or not alpha:
            raise ValueError("%s master must be 256x256 RGBA" % state)
        for suffix, side in SIZES:
            canvas, _ = fit(pixels, w, h, (0, 0, w, h), side, side, 0)
            SI.write_tga(args.out / ("list-bookmark-%s%s.tga" % (state, suffix)), canvas, side)
            print("list-bookmark-%s%s.tga" % (state, suffix))


if __name__ == "__main__":
    main()
