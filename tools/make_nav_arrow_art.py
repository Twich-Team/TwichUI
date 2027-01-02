#!/usr/bin/env python3
"""Builds the navigation arrow's artwork (media/textures/nav-arrow-bronze.tga, 128 x 128, pointing up) from
assets/nav-arrow-source.png, standard library only like the other make_*.py tools.

The source (1254 x 1254, 8-bit RGBA) is one arrowhead on transparency. Cleaned by shape as the other tools do
(make_settings_icons.clean_icon), cut to its content and scaled into a square canvas by its longer side, centred, with a
margin of about 3 %. Dungeon route and tank arrows draw this one.

Navigation's own arrow (the centerpiece step and the frame) is nav-arrow-forged.tga (128 px), -small (64) and -tiny (32),
from assets/originals/.../nav-arrow-forged.png: already clean, so
only scaled and framed with room to turn (content 80 % of the canvas, as the delivered texture was). The centerpiece's Stop navigation X is nav-stop-gold (64, 32 and 16 px) from nav-stop-gold.png beside that master,
with the artist's own padding, and its city gate (city-gate, the same sizes) from city-gate.png. The RestedXP skin's arrow is a different file (arrow-bronze.tga) and is not touched.

    python3 tools/make_nav_arrow_art.py [--src assets/nav-arrow-source.png] [--out '!!!TwichUI/media/textures'] [--check]
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_map_tool_icons import read_png  # noqa: E402
import make_settings_icons as SI  # noqa: E402

MIN_AREA = 20000
SIDE, FILL = 128, 120    # canvas side, content's longer side
FORGED = os.path.join("assets", "originals", "!!!TwichUI", "media", "textures", "nav-arrow-forged.png")
FORGED_OUT = (("nav-arrow-forged.tga", 128), ("nav-arrow-forged-small.tga", 64), ("nav-arrow-forged-tiny.tga", 32))
FORGED_FILL = 0.8        # room for the corners as the texture turns
STOP = os.path.join("assets", "originals", "!!!TwichUI", "media", "textures", "nav-stop-gold.png")
STOP_OUT = (("nav-stop-gold.tga", 64), ("nav-stop-gold-small.tga", 32), ("nav-stop-gold-tiny.tga", 16))
CITY = os.path.join("assets", "originals", "!!!TwichUI", "media", "textures", "city-gate.png")
CITY_OUT = (("city-gate.tga", 64), ("city-gate-small.tga", 32), ("city-gate-tiny.tga", 16))


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(root, "assets", "nav-arrow-source.png"))
    ap.add_argument("--out", default=os.path.join(root, "!!!TwichUI", "media", "textures"))
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    w, h, pixels, has_alpha = read_png(args.src)
    if not has_alpha:
        raise SystemExit("%s: no alpha channel" % args.src)
    alpha = [[pixels[y][x * 4 + 3] for x in range(w)] for y in range(h)]
    lab, parts = SI.solid_parts(w, h, alpha)
    big = [p for p in parts if p[1] >= MIN_AREA]
    if len(big) != 1:
        raise SystemExit("%s: expected one arrowhead, found %d" % (args.src, len(big)))
    part = big[0]
    print("source %dx%d, %d specks cleared with the haze" % (w, h, len(parts) - 1))
    rows, (W, H), _holes = SI.clean_icon(pixels, alpha, lab, {part[0]}, part[4])
    c, _area = SI.content_and_area(rows, W, H)
    cw, ch = c[2] - c[0], c[3] - c[1]
    canvas, (ow, oh) = SI.place(rows, c, FILL / float(max(cw, ch)), SIDE)
    print("nav-arrow-bronze %d px: content %dx%d" % (SIDE, ow, oh))
    if not args.check:
        os.makedirs(args.out, exist_ok=True)
        SI.write_tga(os.path.join(args.out, "nav-arrow-bronze.tga"), canvas, SIDE)
    w, h, pixels, has_alpha = read_png(os.path.join(root, FORGED))
    if not has_alpha:
        raise SystemExit("%s: no alpha channel" % FORGED)
    c, _area = SI.content_and_area(pixels, w, h)
    for name, side in FORGED_OUT:
        canvas, (ow, oh) = SI.place(pixels, c, side * FORGED_FILL / max(c[2] - c[0], c[3] - c[1]), side)
        print("%s %d px: content %dx%d" % (name, side, ow, oh))
        if not args.check:
            SI.write_tga(os.path.join(args.out, name), canvas, side)
    for source, outputs in ((STOP, STOP_OUT), (CITY, CITY_OUT)):
        w, h, pixels, has_alpha = read_png(os.path.join(root, source))
        if not has_alpha or w != h:
            raise SystemExit("%s: expected a square picture with an alpha channel" % source)
        for name, side in outputs:
            canvas, _size = SI.place(pixels, (0, 0, w, h), side / float(w), side)
            print("%s %d px" % (name, side))
            if not args.check:
                SI.write_tga(os.path.join(args.out, name), canvas, side)
    return 0


if __name__ == "__main__":
    sys.exit(main())
