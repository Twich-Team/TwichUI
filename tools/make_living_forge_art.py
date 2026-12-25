#!/usr/bin/env python3
"""The Living Forge's neutral light layers (design/Illumination.lua). White, tinted in game, drawn with ADD.

Candidate art, made procedurally, awaiting the owner's approval. rim_light follows the metal of an action button's
trim and catches a little more at the corners; rim_glow is the faint spill inwards. 64x64 RGBA TGA.
    python3 tools/make_living_forge_art.py
"""
import math
from pathlib import Path
from PIL import Image

SIZE = 64
OUT = Path(__file__).resolve().parents[1] / "!!!TwichUI" / "media" / "design-v1" / "Light"


def edge(x, y):
    """Distance in pixels inside the square's edge, with slightly softened corners."""
    half, radius = SIZE / 2, 3.0
    qx, qy = abs(x + 0.5 - half) - (half - radius), abs(y + 0.5 - half) - (half - radius)
    outside = math.hypot(max(qx, 0), max(qy, 0))
    return -(outside + min(max(qx, qy), 0) - radius)


def layer(alpha):
    image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    for y in range(SIZE):
        for x in range(SIZE):
            d = edge(x, y)
            if d <= 0:
                continue
            # light from above and a little more where two edges meet
            corner = max(0.0, 1 - math.hypot(min(x, SIZE - 1 - x), min(y, SIZE - 1 - y)) / 20)
            lit = 1.0 - 0.22 * (y / (SIZE - 1))
            a = min(1.0, alpha(d) * lit * (0.82 + 0.45 * corner))
            image.putpixel((x, y), (255, 255, 255, round(a * 255)))
    return image


def rim(d):
    line = math.exp(-((d - 2.2) / 1.25) ** 2)
    skirt = 0.28 * math.exp(-((d - 4.5) / 2.6) ** 2)
    return max(line, skirt)


def glow(d):
    return 0.75 * math.exp(-max(d - 3, 0) / 6.5) * min(1.0, d / 3)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    layer(rim).save(OUT / "rim_light.tga")
    layer(glow).save(OUT / "rim_glow.tga")
    print("wrote", OUT)
