# TwichUI Utility Icons v1.0 — Quiet Forged

34 purpose-built editor and action glyphs for Canvas and the wider TwichUI interface. These are original geometric silhouettes with a restrained aged-brass gradient, not miniature painted game illustrations. The gradient is derived from the approved Quiet Forged palette and slightly lightened for small-size clarity.

## Deliverables

- `Textures/Utility/`: 204 runtime textures, 34 glyphs × 3 sizes × 2 variants.
- `PNG/Utility/`: matching pixel-identical PNGs for review.
- `Source/`: original editable vector glyph geometry; source uses a neutral white silhouette so it can be recolored consistently.
- `manifest.json`: semantic names, labels, categories, relative paths, size, alpha bounds and file hashes.
- `QA/Utility-Icon-Reference.png`: visual contact sheet and raster-size samples.
- `QA/verify.py`, `QA/verification.txt`: offline format and round-trip verification.
- `Implementation-Prompt.md`: Claude integration instructions.

Every runtime file is an uncompressed 32-bit truecolor TGA with straight alpha, 8-bit alpha channel, top-left origin (descriptor 0x28), square power-of-two dimensions of 16, 32 or 64 pixels. Each PNG is the exact same RGBA pixel payload. All have a transparent outer pixel and no baked button surface.

## Runtime guidelines

- Integrate via the existing theme asset registry, using semantic keys (e.g. utility.undo, utility.redo). Locate the repository's authoritative media directory rather than inventing another registry.
- Brass is the pre-colored default. Neutral is white with the same silhouette and alpha, meant for tinting with shared style colors, e.g. selected, danger, accessibility or player themes. SetVertexColor(1,1,1) when using pre-colored brass; do not multiply it by a second brass tint.
- Default to the 32-pixel source texture for small/medium toolbar controls, 64 for enlarged/high-scale uses. The 16-pixel exports are available for genuinely compact native pixel sizes, not the default for every control.
- Preserve aspect ratio and the entire UV canvas. Do not stretch, crop or bake extra border artwork into the glyph. Use a 22–24 logical unit glyph box and a larger 28–32 logical unit hit surface as a starting point, verify at effective UI scale. Physical pixel size differs with scale.
- Hover, pressed, focus, disabled, selected and destructive states belong to the shared icon-button renderer. Keep availability visible and tooltip text accessible; disabled commands must not fire. Use neutral + the current semantic danger token for destructive affordances rather than precolored red art. Restore tint and alpha when pooling/reusing buttons.
- Do not introduce an eyedropper feature merely because the color glyph is available: use it as an icon for an existing color selector unless an actual supported sampling interaction exists. Likewise only show actions supported by the feature adapter.
- Texture files are original art; do not ship reference sheets, SVGs, PNG duplicates, QA tools or docs with the normal addon.

## Quality and limitations

The raster exports are validated offline for headers, alpha, exact decoded RGBA equality, clean padding and file hashes. Review both brass and neutral in Design Studio and at least one real Canvas consumer at 1080p and ultrawide. Actual WoW Forever loading, scaling and tooltip/pointer behavior have not been verified here; use the existing native capture flow and genuine pointer confirmation before declaring integrated visual approval. No changes to the repository or runtime were made by this art delivery.
