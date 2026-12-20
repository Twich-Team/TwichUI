# TwichUI — Forged Bookmark v1.3

Supplement to Quiet Forged Design System v1.0, refinement v1.1 and expansion v1.2. The approved board is in Reference/. This package supplies an original, illustrated aged-brass list marker; it does not replace earlier assets.

## Runtime

Copy **Textures/Controls/** into the repository's existing shared design asset directory, preserving the filenames and registering them in the existing central asset manifest. Do not introduce a second theme directory or copy these textures into individual features. Only the TGA files are runtime media.

| Base | Meaning |
|---|---|
| `list_marker_outline_{16,32,64}.tga` | Available to add / not currently in a list |
| `list_marker_filled_{16,32,64}.tga` | Currently in one or more lists |

All six are transparent, power-of-two, uncompressed 32-bit straight-alpha truecolor TGA, with eight alpha bits and top-left origin matching the prior kit. Each hollow/filled pair uses matched art bounds and aspect ratio. 16 px is a dedicated downsampled export for compact row markers; 32 px is the recommended source for about 20–32 physical rendered pixels; 64 px is for larger specimens or high effective scale. Pick the appropriately sized source using effective screen pixel size and existing UI-scale conventions. Avoid shrinking the 64 px variant indiscriminately, non-uniform scaling, or point sampling.

## Shared list-marker state model

Membership and interaction are separate axes. Use the two original drawn raster silhouettes as base textures. Drive hover, pressed and disabled appearance through the existing shared interaction-state controller, without changing the membership silhouette. Do not overlay a procedural rectangle or substitute emoji, text glyphs, flat vectors or the old bookmark.

- Resting: aged brass; outline or filled as appropriate.
- Hover / focus: subtle warmer/brighter highlight; focus can also use the approved shared focus treatment. Maintain hit area and shape.
- Pressed: modest darkening, restore on release/cancel.
- Disabled: grayscale / muted alpha; preserve the outline or filled silhouette according to membership and retain any relevant reason tooltip.

Derive exact tint, alpha and motion durations from the existing approved theme, rather than creating an AH-only palette. Do not make the listed marker look like an item-quality indicator or an alert. The brighter hover in the design board is a visual target, not a requirement to add a new texture. If the native texture API cannot increase brightness cleanly, use the existing approved hover treatment rather than a bright glow. No persistent animation.

Use around 16 logical px in dense list rows and 24 in spacious contexts. Distinct from the icon's visible size, the clickable region should be comfortably sized and remain within the row. Keep a stable marker gutter beside the name and avoid collisions with long names or other metadata. Use an appropriate tooltip with list membership/name(s), and preserve existing add/remove/chooser behavior. Do not silently turn a list chooser into an immediate toggle. Reset all state when a virtual row is rebound. In Design Studio, demonstrate both membership states, hover, pressed, focus and disabled, including compact size.

## Development material

- Source/: original transparent generated art sheet.
- PNG/Controls/: cropped masters and final PNG equivalents of each TGA.
- Reference/: approved visual board.
- QA/: reproducible ImageMagick extraction/export script, exact-format verification record, enlarged detail preview. The preview is enlarged for inspecting raster detail, not a native client screenshot.
- manifest.json: paths, sizes, hashes and state mapping.
- Implementation-Prompt.md: complete current Auction House refinement request.

Artwork was generated specifically for TwichUI and then cropped/resampled (not a vector reconstruction). Native WoW Forever rendering and interaction still need review at 1920×1080 and ultrawide. The package does not contain executable addon code.
