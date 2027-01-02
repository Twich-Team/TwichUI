#!/usr/bin/env python3
"""Size the Tempered Bronze art for how it is drawn.

The supplied PNGs (assets/originals/vitals/tempered/) are three to four times the instrument's size on screen, and a
TGA has no smaller copies for the client to pick, so drawing them that far down breaks their fine lines up. Each one is
resampled here to at most twice its normal size, with its colours weighted by alpha so no dark fringe appears."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/originals/vitals/tempered"
SHIPPED = ROOT / "!!!TwichUI/media/vitals/tempered"
SIZES = {"left": (128, 128), "rail": (512, 128), "right": (128, 128), "well": (512, 32), "fill-end": (512, 32),
         "ward-inlay": (32, 32)}


def main():
    for name, size in SIZES.items():
        art = Image.open(SOURCE / (name + ".png")).convert("RGBA")
        small = art.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
        # the same header as the supplied files: uncompressed 32 bit, bottom row first
        header = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0]) + size[0].to_bytes(2, "little") \
            + size[1].to_bytes(2, "little") + bytes([32, 8])
        r, g, b, a = small.transpose(Image.FLIP_TOP_BOTTOM).split()
        (SHIPPED / (name + ".tga")).write_bytes(header + Image.merge("RGBA", (b, g, r, a)).tobytes())


if __name__ == "__main__":
    main()
