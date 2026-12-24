# Settings Center supplementary artwork

Original generated Quiet Forged-inspired, non-textual artwork for V2.5 Settings Center and future module discovery. These are **technical runtime texture candidates**, not proof of in-game visual approval, and not replacements for approved V2.4 controls. Verify the native client accepts the chosen TGA flavor and match the project's actual texture loading/packaging conventions. Use registered semantic keys, with fallback to existing approved art. The current approved real style tokens are authoritative.

## Contents and use
- `source-sheets/`: original generated icon / landscape art sheets, kept as design source. These MUST NOT be installed in the player addon.
- `png/`: individually sliced, alpha-preserving or opaque RGBA/RGB image masters, reduced to runtime ratios.
- `tga/`: uncompressed true-color TGA exports with 32-bit RGBA / 8-bit alpha and power-of-two dimensions. Icons 32×32, 64×64, 128×128; cards 512×256. Only install the needed sizes after native verification. Choose 32 or 64 at compact display sizes based on visual testing, 128 for larger illustrated selectors. Avoid runtime upscaling from small icons.
- `previews/`: contact sheets showing extracted artwork on charcoal and light backdrops, useful for checking edges and legibility, not runtime.
- `asset-manifest.json`: semantic key → files, dimensions, source and intended use; future-only icon/preset art is not authorization to expose future destinations.
- `build_assets.py`: reproducible technical slicing, fitting, resampling and format export. No new runtime dependencies.

Use texture coordinates correctly for individual textures. Transparent icon backgrounds reveal canonical frames/hover art; do not bake a frame or hover/focus state into illustrations. Card art intended to be cropped/anchored with a separate native text scrim if needed; do not stretch, overlay small labels on busy details or bake text into image. Buttons, markers and status glyphs must still use the existing shared canonical controls. Prefer existing feature-specific art for Healer Watch, Adventure Center, AH, Workshop and similar implemented features. No new audio; use the existing approved sound package if enabled.

Every artwork file must be mapped through existing media registry or asset conventions; do not create a second independent registry. Only load as needed. If the current asset pipeline prefers BLP or an existing conversion convention, convert from PNG/TGA using the repo's tooling and verify orientation, alpha/edges, legibility at 16–24 displayed pixels, and native capture. Do not ship source boards, atlas sheets, PNG review masters, or unused future-art candidates in standard addon packaging. These are handoff assets, not an addon ZIP.

Technical checks in this package verify file dimensions, format and alpha channel / transparent gutters; runtime display on target game client is pending. Some tiny icon details will naturally simplify at 16px; choose correct size variant and replace with established semantic glyph if it reads poorly. The design boards' example action icons and unit frames are illustrative and not provided as gameplay widget art.
