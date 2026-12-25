#!/usr/bin/env python3
"""The Living Forge's glowing borders (design/Illumination.lua): the approved action button trims in other colors.

Each picture is the trim itself, the same shape, thickness and light-to-dark grain, recolored; the game crossfades to
it, so the metal seems to glow. The originals (media/design-v1/Gameplay/icon_socket_*.tga) are not touched.
"warm" and "bright" are the owner's choice of 2026-12-25 (aged bronze to champagne); "forged" is checked.
    python3 tools/make_living_forge_art.py
"""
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
    for kind, name in TRIMS.items():
        art = Image.open(SOURCE / (name + ".tga")).convert("RGBA")
        for tone, (ramp, boost) in TONES.items():
            recolor(art, ramp, boost).save(OUT / f"glow_{kind}_{tone}.tga")
    print("wrote", OUT)
