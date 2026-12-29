"""Reproduce the tintable masks supplied in the Living Highlights artwork kit."""
import hashlib
import json
import math
from pathlib import Path
import struct
import zlib


ROOT = Path(__file__).resolve().parents[1]
MEDIA = Path("!!!TwichUI/media/Spellcraft/Highlights")
RUNTIME = ROOT / MEDIA
SOURCE = ROOT / "assets/originals" / MEDIA


def clamp(value):
    return max(0.0, min(1.0, value))


def round_square_distance(x, y, half=50.0, radius=5.0):
    qx, qy = abs(x) - half + radius, abs(y) - half + radius
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - radius


def halo(x, y):
    # The reference socket occupies 100 units of a 128-unit canvas.
    distance = round_square_distance(x, y)
    if distance < -2.25 or distance > 12:
        return 0
    outside = max(0.0, distance)
    fall = math.exp(-((outside - 1.0) / 4.3) ** 2)
    shoulder = math.exp(-((x + 23) / 27) ** 2 - ((y + 49) / 26) ** 2)
    heel = math.exp(-((x - 36) / 24) ** 2 - ((y - 49) / 23) ** 2)
    edge = fall * (.32 + .47 * shoulder + .13 * heel)
    inward = clamp((distance + 2.25) / 2.25)
    falloff = clamp((12 - distance) / 4)
    return edge * inward * falloff


def diamond(x, y):
    distance = (abs(x) + abs(y) - 8.7) / math.sqrt(2)
    if distance < -4.0 or abs(x) + abs(y) >= 14.5:
        return 0
    rim = clamp(1.0 - abs(distance) / 1.45) * .92
    glow = math.exp(-(distance / 2.8) ** 2) * .16
    return clamp(max(rim, glow))


def metal_reflection(x, y):
    # The mask rides the tangent. A short hot leading edge and a longer
    # soft tail light a stretch of the real bevel as it turns the corner.
    spread = 9.5 if x < 0 else 3.4
    hot = math.exp(-((x - 2.0) / spread) ** 2 - ((y - .8) / 6.1) ** 2) * .87
    shoulder = math.exp(-((x + 7.5) / 12.5) ** 2 - (y / 10.0) ** 2) * .32
    padding = clamp((30 - max(abs(x), abs(y))) / 6)
    return clamp(hot + shoulder) * padding


def pixels(size, reference, sample):
    raw = bytearray()
    for y in range(size):
        for x in range(size):
            alpha = 0.0
            for sy in range(4):
                for sx in range(4):
                    px = ((x + (sx + .5) / 4) / size - .5) * reference
                    py = ((y + (sy + .5) / 4) / size - .5) * reference
                    alpha += sample(px, py)
            raw.extend((255, 255, 255, round(clamp(alpha / 16) * 255)))
    return bytes(raw)


def png_chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def png(path, size, raw):
    stride = size * 4
    lines = b"".join(b"\0" + raw[y * stride:(y + 1) * stride] for y in range(size))
    header = struct.pack(">2I5B", size, size, 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
                     + png_chunk(b"IDAT", zlib.compress(lines, 9)) + png_chunk(b"IEND", b""))


def tga(path, size, raw):
    # Uncompressed BGRA, eight alpha bits and a top-left origin.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    bgra = bytearray(raw)
    bgra[0::4], bgra[2::4] = raw[2::4], raw[0::4]
    path.write_bytes(header + bgra)


def main():
    RUNTIME.mkdir(parents=True, exist_ok=True)
    SOURCE.mkdir(parents=True, exist_ok=True)
    masks = [("rim_halo", 128, halo, 1.28, "ADD"), ("reminder_diamond", 32, diamond, 1.0, "BLEND"),
             ("metal_reflection", 64, metal_reflection, .74, "ADD")]
    manifest = []
    for stem, size, sample, scale, blend in masks:
        raw = pixels(size, size, sample)
        alpha = raw[3::4]
        center = alpha[(size // 2) * size + size // 2]
        assert (center > 160 if sample is metal_reflection else center == 0) and max(alpha) > 0
        assert not any(alpha[:size] + alpha[-size:] + alpha[::size] + alpha[size - 1::size])
        output = RUNTIME / f"{stem}.tga"
        tga(output, size, raw)
        png(SOURCE / f"{stem}.png", size * 2, pixels(size * 2, size, sample))
        assert output.stat().st_size == 18 + 4 * size * size
        manifest.append({
            "file": output.relative_to(ROOT).as_posix(),
            "width": size,
            "height": size,
            "blend": blend,
            "tintable": sample is not metal_reflection,
            "reference_scale": scale,
            "format": "32-bit uncompressed BGRA; top-left; straight alpha",
            "sha256": hashlib.sha256(output.read_bytes()).hexdigest(),
        })
    (SOURCE / "asset-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf8")
    print(f"Validated {len(manifest)} candidate masks")


if __name__ == "__main__":
    main()
