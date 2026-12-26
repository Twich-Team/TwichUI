#!/usr/bin/env python3
"""Rebuild the refined Spellcraft metal and icon contact shadow with Pillow.

The previous candidate supplies the exact masks at runtime and source sizes.
All tones use the same bevel and grain so the native swipe can reveal the warm
metal without shifting the silhouette or the dark metal where it meets the icon.
"""

from bisect import bisect_right
from math import cos, floor, sqrt
from pathlib import Path
from struct import pack

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
MEDIA = Path("!!!TwichUI/media/design-v1/Light/Spellcraft")
RUNTIME = ROOT / MEDIA
ORIGINALS = ROOT / "assets/originals" / MEDIA
SQRT_2 = sqrt(2)
SUBPIXELS = (0.125, 0.375, 0.625, 0.875)
WEIGHTS = {"slim": 1.0, "medium": 1.35, "broad": 1.7}
WIDTHS = {"iron": 4.0, "brass": 4.0, "minimal": 2.55}
PALETTES = {
    "iron": {
        "neutral": ("131518", "3D4141", "929089"),
        "warm": ("211B17", "806B51", "C5AC83"),
        "bright": ("261D16", "A28760", "E5CCA3"),
        "cold": ("10171B", "39454B", "919DA0"),
        "forged": ("131E24", "415967", "94ACB6"),
    },
    "brass": {
        "neutral": ("201911", "6B5135", "B5996A"),
        "warm": ("2A1F15", "90734C", "CBB083"),
        "bright": ("2D2118", "AF9063", "EAD0A0"),
    },
    "minimal": {
        "neutral": ("141618", "303235", "6B6964"),
        "warm": ("1D1A17", "605039", "A68D68"),
        "bright": ("241C16", "806849", "C5AB82"),
        "cold": ("101518", "303B41", "6C787D"),
        "forged": ("151C22", "354956", "718993"),
    },
}

# The six bands are the outside wall, shoulder, bevel, face, inner bevel and
# deepest lip. Their strongest reflections face opposite directions on the
# outer and inner bevels. The lip stays in shade throughout the warm reveal.
PROFILE_AT = (0.0, 0.12, 0.30, 0.53, 0.76, 0.92, 1.0)
RELIEF = (0.14, 0.42, 0.71, 0.53, 0.51, 0.15, 0.04)
LIGHTING = (0.06, 0.23, 0.24, 0.13, -0.18, -0.05, 0.0)
BRUSH = (0.07, 0.55, 0.75, 1.0, 0.67, 0.14, 0.0)


def lerp(low, high, fraction):
    return low + (high - low) * fraction


def hash_noise(x, y):
    value = (x * 1_664_525 + y * 1_013_904_223) & 0xFFFFFFFF
    value = ((value ^ (value >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
    value = ((value ^ (value >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
    return (value ^ (value >> 16)) / 0xFFFFFFFF - 0.5


def grain(along, across):
    """Long, broken traces along each metal face, with fine low-contrast speckle."""
    travel = along / 6.5
    start = floor(travel)
    row = floor(across * 4.2 + 0.16 * cos(along * 0.51))
    brush = lerp(hash_noise(start, row), hash_noise(start + 1, row), travel - start)
    mottle = hash_noise(floor(along / 2.1), floor(across * 2.4))
    pore = hash_noise(floor(along * 2.75), floor(across * 4.8))
    return 0.15 * brush + 0.047 * mottle + 0.032 * pore


def surface(x, y, thickness):
    """Relief at a point in the original 64-pixel chamfer coordinate system."""
    dx, dy = x - 32, y - 32
    ax, ay = abs(dx), abs(dy)
    edge_x, edge_y = 30 - ax, 30 - ay
    edge_cut = (54.8 - ax - ay) / SQRT_2
    distance = min(edge_x, edge_y, edge_cut)
    if distance < 0 or distance > thickness:
        return None
    side, top = -0.60 if dx > 0 else 0.60, -0.86 if dy > 0 else 0.86
    if distance == edge_cut:
        light = (side + top) / SQRT_2
        along = (ax - ay) / SQRT_2
    elif distance == edge_x:
        light, along = side, y
    else:
        light, along = top, x
    fraction = distance / thickness
    band = min(bisect_right(PROFILE_AT, fraction) - 1, len(RELIEF) - 2)
    t = (fraction - PROFILE_AT[band]) / (PROFILE_AT[band + 1] - PROFILE_AT[band])
    return (lerp(RELIEF[band], RELIEF[band + 1], t)
            + light * lerp(LIGHTING[band], LIGHTING[band + 1], t)
            + grain(along, distance) * lerp(BRUSH[band], BRUSH[band + 1], t))


def relief(mask, thickness):
    """Antialias the lighting over opaque samples, independently of coverage."""
    width, height = mask.size
    values = []
    for index, alpha in enumerate(mask.tobytes()):
        if not alpha:
            values.append(0.0)
            continue
        x, y = index % width, index // width
        crossed = []
        for v in SUBPIXELS:
            for u in SUBPIXELS:
                value = surface((x + u) * 64 / width, (y + v) * 64 / height, thickness)
                if value is not None:
                    crossed.append(value)
        if not crossed:
            raise ValueError(f"The authored relief does not cover the previous silhouette at {x}, {y}")
        values.append(max(0.0, min(1.0, sum(crossed) / len(crossed))))
    return values


def colorize(mask, values, palette):
    low, middle, high = (bytes.fromhex(color) for color in palette)
    pixels = []
    for alpha, level in zip(mask.tobytes(), values):
        if not alpha:
            pixels.append((0, 0, 0, 0))
            continue
        if level < 0.52:
            left, right, t = low, middle, level / 0.52
        else:
            left, right, t = middle, high, (level - 0.52) / 0.48
        pixels.append(tuple(round(lerp(a, b, t)) for a, b in zip(left, right)) + (alpha,))
    image = Image.new("RGBA", mask.size)
    image.putdata(pixels)
    return image


def contact_shadow(size):
    """Falloff lies inside the icon. The center and all icon details stay clear."""
    def falloff(distance, reach, strength):
        t = max(0.0, 1.0 - distance / reach)
        return 1.0 - strength * t * t

    pixels = []
    for y in range(size):
        top = (y + 0.5) / size
        side = falloff(top, 0.085, 0.58) * falloff(1 - top, 0.060, 0.30)
        for x in range(size):
            left = (x + 0.5) / size
            shade = 1.0 - side * falloff(left, 0.076, 0.47) * falloff(1 - left, 0.063, 0.33)
            pixels.append((0, 0, 0, round(255 * shade)))
    image = Image.new("RGBA", (size, size))
    image.putdata(pixels)
    return image


def write_tga(path, image):
    width, height = image.size
    header = pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    path.write_bytes(header + image.tobytes("raw", "BGRA"))


def build(base, extension, write):
    destination = base / "Refined"
    destination.mkdir(exist_ok=True)
    for kind, tones in PALETTES.items():
        for weight, scale in WEIGHTS.items():
            prefix = f"{kind}_{weight}_"
            with Image.open(base / f"{prefix}neutral.{extension}") as previous:
                mask = previous.getchannel("A")
            values = relief(mask, WIDTHS[kind] * scale)
            for tone, palette in tones.items():
                name = f"{prefix}{tone}.{extension}"
                with Image.open(base / name) as previous:
                    if previous.getchannel("A").tobytes() != mask.tobytes():
                        raise ValueError(f"Previous artwork has unmatched alpha in {name}")
                write(destination / name, colorize(mask, values, palette))


def main():
    build(RUNTIME, "tga", write_tga)
    build(ORIGINALS, "png", lambda path, image: image.save(path))
    write_tga(RUNTIME / "Refined/contact_shadow.tga", contact_shadow(64))
    contact_shadow(128).save(ORIGINALS / "Refined/contact_shadow.png")


if __name__ == "__main__":
    main()
