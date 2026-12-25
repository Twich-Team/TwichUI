#!/usr/bin/env python3
"""The Living Forge's art for forged button borders (design/Illumination.lua). Candidate, awaiting the owner.

From the approved action button trims (media/design-v1/Gameplay/icon_socket_*.tga, left untouched):
  trim_<kind>_w<weight>.tga   the same metal, its band widened inwards (weight 2 and 3; weight 1 is the original)
  heat_w<weight>.tga          the metal's own shape and grain in white, tinted in game as it heats
  heat_core_w<weight>.tga     the hottest line, along the inner edge of the band (drawn with ADD)
  rim_glow.tga                the faint spill of heat inwards (procedural)
    python3 tools/make_living_forge_art.py
"""
import math
from pathlib import Path
from PIL import Image

SIZE = 64
MEDIA = Path(__file__).resolve().parents[1] / "!!!TwichUI" / "media" / "design-v1"
SOURCE, OUT = MEDIA / "Gameplay", MEDIA / "Light"
TRIMS = {"iron": "icon_socket_dark_iron", "brass": "icon_socket_antique_brass",
         "minimal": "icon_socket_minimal_charcoal", "active": "icon_socket_active"}
CUT, OUTER = 2.0, 6.0                       # pixels: the clear margin the game cuts off, and where the metal ends
WEIGHTS = {1: 1.0, 2: 1.5, 3: 2.0}          # slim (as approved), forged, heavy


def band(weight):
    return CUT + (OUTER - CUT) * WEIGHTS[weight]


def mapping(weight):
    """For each output column (or row): where in the original it is read from."""
    new, half = band(weight), SIZE / 2

    def one(u):
        if u <= CUT:
            return u
        if u <= new:
            return CUT + (u - CUT) * (OUTER - CUT) / (new - CUT)
        return OUTER + (u - new) * (half - OUTER) / (half - new)

    out = []
    for i in range(SIZE):
        u = i + 0.5
        out.append((one(u) if u <= half else SIZE - one(SIZE - u)) - 0.5)
    return out


def widen(image, weight):
    if weight == 1:
        return image
    at, src = mapping(weight), image.load()
    out = Image.new("RGBA", image.size)
    put = out.load()
    for y in range(SIZE):
        y0 = int(math.floor(at[y])); fy = at[y] - y0
        for x in range(SIZE):
            x0 = int(math.floor(at[x])); fx = at[x] - x0
            total = [0.0, 0.0, 0.0, 0.0]
            for dx, dy, w in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
                r, g, b, a = src[min(SIZE - 1, max(0, x0 + dx)), min(SIZE - 1, max(0, y0 + dy))]
                total[0] += r * a * w; total[1] += g * a * w; total[2] += b * a * w; total[3] += a * w
            a = total[3]
            put[x, y] = tuple(round(c / a) if a else 0 for c in total[:3]) + (round(a),)
    return out


def heat(trim):
    """The metal in white: its shape from the alpha, its grain from how light the original is."""
    lum = [(0.3 * r + 0.55 * g + 0.15 * b, a) for r, g, b, a in trim.getdata()]
    solid = sorted(v for v, a in lum if a > 200)
    low, high = solid[len(solid) // 20], solid[-len(solid) // 20 - 1]
    out = Image.new("RGBA", trim.size)
    pixels = []
    for v, a in lum:
        grain = min(1.0, max(0.0, (v - low) / max(1.0, high - low)))
        c = round(255 * (0.68 + 0.32 * grain))
        pixels.append((c, c, c, a))
    out.putdata(pixels)
    return out


def square(alpha):
    image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    for y in range(SIZE):
        for x in range(SIZE):
            d = min(x, y, SIZE - 1 - x, SIZE - 1 - y) + 0.5
            image.putpixel((x, y), (255, 255, 255, round(min(1.0, max(0.0, alpha(d))) * 255)))
    return image


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    originals = {k: Image.open(SOURCE / (v + ".tga")).convert("RGBA") for k, v in TRIMS.items()}
    for weight in WEIGHTS:
        if weight > 1:
            for kind, image in originals.items():
                widen(image, weight).save(OUT / f"trim_{kind}_w{weight}.tga")
        heat(widen(originals["iron"], weight)).save(OUT / f"heat_w{weight}.tga")
        inner = band(weight) - 0.9
        square(lambda d: math.exp(-((d - inner) / 0.9) ** 2)).save(OUT / f"heat_core_w{weight}.tga")
    start = band(2)
    square(lambda d: 0.75 * math.exp(-max(d - start, 0) / 6.0) * min(1.0, max(0.0, d - 2) / 3)).save(OUT / "rim_glow.tga")
    print("wrote", OUT)
