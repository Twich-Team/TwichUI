#!/usr/bin/env python3
"""The Living Forge's glowing borders (design/Illumination.lua): the approved action button trims in other colors.

Each picture is the trim itself, the same shape, thickness and light-to-dark grain, recolored; the game crossfades to
it, so the metal seems to glow. The originals (media/design-v1/Gameplay/icon_socket_*.tga) are not touched.
"warm" and "bright" are the owner's choice of 2026-12-25 (aged bronze to champagne); "forged" is checked.

Slim is the approved trim. The broader weights (design/Illumination.lua, C.TRIM_WEIGHTS) are their own pictures: the
slim trim is mostly clear inside, so stretching it only widened the dark band under it. These are metal all the way in.
    python3 tools/make_living_forge_art.py
"""
import random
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
CUT = 2.0      # pixels of 64: the clear margin the game cuts off
BASE = 4.0     # how far in the metal reaches at weight 1, of the 60 pixels that are drawn (Look.lua's INSET)
WEIGHTS = {"_m": 1.35, "_b": 1.7}   # file suffix -> how much wider than the slim trim
HAIR = 1.0     # the dark line between metal and icon
LINE = (12, 11, 10)
# light falls from above: the face of each side, and its inner chamfer, as factors of the trim's own brightest metal
FACE = {"top": (1.75, 1.3), "left": (1.45, 1.15), "right": (1.05, 0.9), "bottom": (0.95, 0.8)}
CHAMFER = {"top": 0.65, "left": 0.75, "right": 1.45, "bottom": 1.7}


def forge(art, grow, seed):
    """A broad border in the trim's own metal: bevelled across its whole width, with grain, mitred at the corners and
    closed by a hairline against the icon. Drawn four times as large and scaled down."""
    peak = max((art.getpixel((x, 32))[:3] for x in range(2, 6)), key=sum)
    scale, width = 4, BASE * grow
    big = art.width * scale
    noise = random.Random(seed)
    grain = {side: [noise.uniform(-1, 1) for _ in range(art.width + 2)] for side in FACE}
    speck = [[noise.uniform(-1, 1) for _ in range(art.width // 2 + 1)] for _ in range(art.width // 2 + 1)]
    out = Image.new("RGBA", (big, big))
    put = out.load()
    for y in range(big):
        v = (y + 0.5) / scale
        for x in range(big):
            u = (x + 0.5) / scale
            sides = (("top", v), ("left", u), ("right", art.width - u), ("bottom", art.width - v))
            side, edge = min(sides, key=lambda item: item[1])
            d = edge - CUT
            if d > width + HAIR:
                continue
            if d > width:
                put[x, y] = LINE + (235,)
                continue
            if d < 0.9:
                k = 0.55
            elif d > width - 1.3:
                k = CHAMFER[side]
            else:
                outer, inner = FACE[side]
                k = outer + (inner - outer) * (d - 0.9) / max(0.1, width - 2.2)
            along = u if side in ("top", "bottom") else v
            k *= 1 + 0.09 * grain[side][int(along / 1.6)] + 0.08 * speck[int(v / 2)][int(u / 2)]
            put[x, y] = tuple(min(255, round(c * k)) for c in peak) + (255,)
    return out.resize(art.size, Image.BOX)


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
    for seed, (kind, art) in enumerate(originals.items()):
        for suffix, grow in {"": 1.0, **WEIGHTS}.items():
            drawn = forge(art, grow, seed) if suffix else art
            if suffix:
                drawn.save(OUT / f"trim_{kind}{suffix}.tga")
            if kind not in TRIMS:
                continue
            for tone, (ramp, boost) in TONES.items():
                glow = recolor(drawn, ramp, boost)
                if suffix:
                    line = Image.new("L", drawn.size)
                    line.putdata([255 if p[3] and sum(p[:3]) < 60 else 0
                                  for p in (drawn.getpixel((x, y)) for y in range(drawn.height) for x in range(drawn.width))])
                    glow.paste(drawn, (0, 0), line)   # the hairline stays dark while the metal warms
                glow.save(OUT / f"glow_{kind}_{tone}{suffix}.tga")
    print("wrote", OUT)
