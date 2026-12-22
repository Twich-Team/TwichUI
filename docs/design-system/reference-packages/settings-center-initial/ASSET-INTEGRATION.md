# Visual Editor & Layout Toolkit — art implementation contract

Only standalone utility glyphs are exported as textures. Layout thumbnails, states, selection rectangles, resize handles and alignment guides should be composed from shared controls or scale-aware geometry, not baked screenshots or stretched rectangles. No external game or third-party art, fonts or sounds included. The reference board's size comparison is illustrative. New vectors are independently constructed to match its silhouettes.

## Runtime integration
- Suggested install location: !!!TwichUI/media/design-v1/Editor/. Adapt to actual canonical media registry names, keep one owner. Register only missing glyphs after inventory audit. Do not replace existing shared drag/undo/redo; evaluate existing !!!TwichUI/media/guildloc/eye-open*.tga and eye-hidden*.tga. No duplication of approved controls/icons. 
- TGA: type 2, uncompressed BGRA, 32 bits/pixel, 8 alpha bits, bottom-left origin, straight alpha; power-of-two dimensions.
- Nominal physical sizes: 12, 16, 24, 32 pixels; storage dimensions respectively 16, 16, 32, 32. For 12/24 use SetTexCoord(0.125, 0.875, 0.125, 0.875); 16/32 use full texture. Manifest is authoritative; reset UV when pooled region is rebound.
- Select closest nominal size to requested logical size × effective UI scale (ties favor larger); preserve intended visual size and sample near native pixels. Keep canonical pixel snapping and filtering, not globally forced nearest neighbor. Nominal glyph region must not include unused POT padding.
- Texture is white/grayscale with restrained gradient, tinted with existing semantic palette. Normal warm ivory (#EAE3D5), selected accent (#C3A16A) or appropriate warm ivory on slate, disabled (#817F79). Existing canonical standard button hover/focus/pressed/disabled background and art border; no independent rectangle shadow. Use localized labels/tooltips and appropriate hit targets; visual glyph sizes are not hit sizes.
- Actual layout previews must depict configured rows/columns, button count, orientation, spacing and growth. No static incorrect 12-button diagram. Procedural geometry for inactive dashed outline, subtle neutral hover, muted slate selection, tiny corner/side handles. Handles/hit-test regions separate. Align all edges and guides to pixel grid, no shape bleed. Reuse regions and stop when editor closed. Use actual down/up/left/right growth and both distribution axes.
- Use text/visual state in addition to color. Keep glyphs consistent across Settings, preview inspector, Design Studio and later Unlock Mode.
- Keep Reference, Source, QA and other development materials out of shipping addon. Do not ship PNG duplicates; use TGA runtime only. Maintain manifest/provenance in existing design-system docs and asset source location.

## Rebuild and verify
Run python3 Source/build_glyphs.py with Inkscape and Pillow installed to generate SVG/PNG/TGA and manifest (renderer versions may influence antialiasing). Run python3 QA/verify_assets.py. Per-file SHA-256 ensures no substitutions. Source masters are illustrative vector recipes for utility artwork, not third-party assets.

## Native acceptance
Display 12/16/24/32 physical pixels with correct UV, effective scale and semantic tint; sample on dark and bright backdrop. Use genuine pointer to hover, focus, activate, disable; inspect sharp corners, no hard-edge bleed; compare selected/hovered and inactive outlines, guide intersections, popup layering, actual geometry and accessible hit targets. Verify pooled rows reset texture coordinates and state. Offline asset results cannot establish native appearance, motion, or protected combat behavior.

The offline reference sheet shows dense inheritance/recovery/linked-state glyphs are most legible at >=16 physical pixels. Prefer 16–24 px with a textual label, reserve 12 px for simple marks/arrows or secondary indicators. The actual game renderer and filtering still determine final sharpness. Selection outlines are geometry; the resize glyph is an optional toolbar/legend symbol rather than texture art required for the actual handle.
