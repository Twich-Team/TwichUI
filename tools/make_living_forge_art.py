#!/usr/bin/env python3
"""The Living Forge's glowing borders (design/Illumination.lua): the approved action button trims in other colors.

Each picture is the trim itself, the same shape, thickness and light-to-dark grain, recolored; the game crossfades to
it, so the metal seems to glow. The originals (media/design-v1/Gameplay/icon_socket_*.tga) are not touched.
"warm" and "bright" are the owner's choice of 2026-12-25 (aged bronze to champagne); "forged" is checked.

The owner also asked for a border between the slim trim and the thick one he tried: the metal band of each trim is
widened (design/Illumination.lua, C.TRIM_WEIGHTS), with its own resting picture for every weight above slim.
    python3 tools/make_living_forge_art.py
"""
import math
from pathlib import Path
from PIL import Image

MEDIA = Path(__file__).resolve().parents[1] / "!!!TwichUI" / "media" / "design-v1"
SOURCE, OUT = MEDIA / "Gameplay", MEDIA / "Light"
TRIMS = {"iron": "icon_socket_dark_iron", "brass": "icon_socket_antique_brass", "minimal": "icon_socket_minimal_charcoal"}
CHAMPAGNE = ("#4A3820", "#B08A55", "#EBD29C")
TONES = {   # shadow, body, highlight of the metal; then how much brighter
    "warm": (CHAMPAGNE, 1.0),
    "bright": (CHAMPAGNE, 1.22),
    "forged": (("#1E333D", "#5E8698", "#B7D3DE"), 1.0),
    "jade": (("#1F3326", "#6F917A", "#BCD6C2"), 1.0),
    "ember": (("#3E1C13", "#A65B42", "#E3A57C"), 1.0),
}
CUT, OUTER = 2.0, 6.0   # pixels of 64: the clear margin the game cuts off, and where the metal of a trim ends
WEIGHTS = {"": 1.0, "_m": 1.35, "_b": 1.7}   # file suffix -> how much wider the metal is


def widen(art, grow):
    """The same trim with a wider metal band: the band is stretched and the clear inside gives the room."""
    if grow == 1:
        return art
    size, half = art.width, art.width / 2
    new = CUT + (OUTER - CUT) * grow

    def one(u):
        if u <= CUT:
            return u
        if u <= new:
            return CUT + (u - CUT) * (OUTER - CUT) / (new - CUT)
        return OUTER + (u - new) * (half - OUTER) / (half - new)

    at = [(one(i + 0.5) if i + 0.5 <= half else size - one(size - i - 0.5)) - 0.5 for i in range(size)]
    src, out = art.load(), Image.new("RGBA", art.size)
    put = out.load()
    for y in range(size):
        y0 = int(math.floor(at[y]))
        fy = at[y] - y0
        for x in range(size):
            x0 = int(math.floor(at[x]))
            fx = at[x] - x0
            total = [0.0, 0.0, 0.0, 0.0]
            for dx, dy, w in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
                r, g, b, a = src[min(size - 1, max(0, x0 + dx)), min(size - 1, max(0, y0 + dy))]
                total[0] += r * a * w
                total[1] += g * a * w
                total[2] += b * a * w
                total[3] += a * w
            a = total[3]
            put[x, y] = tuple(round(c / a) if a else 0 for c in total[:3]) + (round(a),)
    return out


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (1, 3, 5))


def recolor(art, ramp, boost):
    pixels = [art.getpixel((x, y)) for y in range(art.height) for x in range(art.width)]
    lum = [0.3 * r + 0.55 * g + 0.15 * b for r, g, b, _ in pixels]
    solid = sorted(v for v, p in zip(lum, pixels) if p[3] > 200)
    low, high = solid[len(solid) // 25], solid[-len(solid) // 25 - 1]
    shadow, body, light = map(rgb, ramp)
    out = []
    for v, p in zip(lum, pixels):
        t = min(1.0, max(0.0, (v - low) / max(1.0, high - low)))
        a, b, k = (shadow, body, t / 0.55) if t < 0.55 else (body, light, (t - 0.55) / 0.45)
        out.append(tuple(min(255, round((a[i] + (b[i] - a[i]) * k) * boost)) for i in range(3)) + (p[3],))
    image = Image.new("RGBA", art.size)
    image.putdata(out)
    return image


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    originals = {kind: Image.open(SOURCE / (name + ".tga")).convert("RGBA") for kind, name in TRIMS.items()}
    originals["active"] = Image.open(SOURCE / "icon_socket_active.tga").convert("RGBA")   # the checked frame
    for suffix, grow in WEIGHTS.items():
        for kind, art in originals.items():
            wide = widen(art, grow)
            if suffix:
                wide.save(OUT / f"trim_{kind}{suffix}.tga")
            if kind in TRIMS:
                for tone, (ramp, boost) in TONES.items():
                    recolor(wide, ramp, boost).save(OUT / f"glow_{kind}_{tone}{suffix}.tga")
    print("wrote", OUT)
