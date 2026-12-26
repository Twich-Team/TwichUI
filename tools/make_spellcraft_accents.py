#!/usr/bin/env -S uv run --script
# /// script
# dependencies = ["Pillow==13.0.0"]
# ///
"""Bake high-contrast socket accents from the original Imbuement line art."""

from pathlib import Path

from PIL import Image, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
MEDIA = Path("!!!TwichUI/media/Spellcraft/Imbuement")
SOURCE = ROOT / "assets/originals" / MEDIA
RUNTIME = ROOT / "TwichUI_TestLab/media/Spellcraft/Before"

# Allow a brighter or darker icon to sit behind the same fine line. The wider
# body carries the shape at gameplay size and the mapped core stays luminous.
for original in sorted(SOURCE.glob("*_accent.png")):
    with Image.open(original) as art:
        alpha = art.convert("RGBA").getchannel("A").resize((128, 128), Image.Resampling.LANCZOS)
    core = alpha.filter(ImageFilter.MaxFilter(3))
    edge = core.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(.8))
    footing = Image.new("RGBA", alpha.size, (21, 23, 27))
    footing.putalpha(edge.point(lambda v: min(205, round(v * .92))))
    filament = Image.new("RGBA", alpha.size, (255, 248, 237))
    filament.putalpha(core.point(lambda v: min(255, round(v * 1.23))))
    Image.alpha_composite(footing, filament).save(RUNTIME / (original.stem + ".tga"))
