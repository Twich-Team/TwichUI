# Auraweave runtime media and effects provenance

All source artwork is from the owner-supplied TwichUI-Auraweave-v1.0 kit. The
original nine opaque fills and four tracks remain byte-for-byte unchanged.
No mockup/reference pixels, portraits, spell icons, fonts, external addon code or third-party media are included.
This record adds no license grant; the supplied kit remains read-only.

The kit's thirteen FX masks and two flipbooks are kept byte for byte in `assets/archive/auraweave/` and are not
shipped.

## Living Ink layers (2.6)

`derive_ink.py` (development only; numpy and Pillow) makes the generated runtime art, all neutral or white so the
bar color tints it:

- `fill/ink_base.tga`: a dark-to-bright gradient with a bright bottom line, with the structure of the kit's living ink fill.
- `ink/wisps_<theme>.tga`: each theme mask made to repeat left to right, with its alpha strengthened.
- `ink/motes.tga`: seeded soft dots, repeating left to right.
- `ink/tip.tga`, `ink/glow.tga`, `ink/spark.tga`: the light and shed sparks at the moving edge.
- `ink/mask_edge.tga`, `ink/mask_edge_rev.tga`, `ink/mask_bar.tga`: masks that dissolve the fill at its edge.

The kit's `fx/edge_shimmer.tga` ships unchanged and rides the bottom of the moving edge.

`manifest.json` records every runtime file with its SHA-256 and dimensions.
