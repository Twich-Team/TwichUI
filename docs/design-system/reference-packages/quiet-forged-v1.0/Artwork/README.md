# TwichUI Texture Kit v1.0

The first runtime artwork deliverable of the approved TwichUI Design System. The design direction is represented by two approved boards in Reference/. The textures are derived from newly generated original raster art, not traced Blizzard assets or vector impostors. The technical processing consists of cropping, resampling, alpha cleanup, mirrored tiling, and deriving neutral masks or edge profiles.

## What's inside

- **Textures/**: 49 runtime TGA files; organized into Materials, Frames, Controls, Gameplay and Accents.
- **PNG/**: pixel-identical PNG counterparts convenient for inspecting or editing the art.
- **Source/**: the three original generated source images (frame, materials, control sprites).
- **Reference/**: approved visual design and asset production boards.
- **manifest.json**: individual names, dimensions, alpha ranges, hashes, and assembly and use guidance.
- **QA/**: exact texture validation results, Node.js validator, portable ImageMagick rebuild helper, contact sheet and offline assembly proofs.

## Runtime integration contract

Import only Textures/ into the addon runtime asset directory. PNG/, Source/, Reference/ and QA/ are development material and should not be shipped in the addon. Choose an appropriate repository-native path and register the textures in the centrally owned theme asset registry. Do not copy these assets into each feature. Frames, settings and gameplay UI should consume the shared factory/renderer.

All runtime assets are 32-bit straight-alpha, uncompressed truecolor TGA with power-of-two dimensions, validated by their binary headers and by decoding. Materials are opaque. The four material tiles (256 × 256) are mirrored from the generated material art; their first and last row and column are pixel-identical. Tile material backgrounds, don't stretch a single tile to fill huge windows. Low contrast is intentional.

### Window frames

Use the four 64 × 64 corners and the four matching 64 × 64 edge profiles around a separate material background. This is an eight-piece border plus a central material surface (9-slice construction), not a single pre-rendered window. A logical slice of 32 UI units per corner and rail canvas is a useful initial test size; adjust with effective UI scale and an appropriate pixel-alignment policy. Preserve the original corner aspect ratio. The thin actual rail occupies only a small portion of each 64 × 64 canvas.

Stretch top/bottom rails along X and left/right rails along Y; retain their perpendicular thickness. Anchor every piece flush to the appropriate neighbor. Don't stretch the corners. All eight corner-to-rail joins match exactly in the output TGAs. Because the rails come from identical terminal profiles, they can span large widths without stretching artwork details. Frames can be drawn over tiled panels, with material inset or full frame backing as appropriate. The thin optional inner_keyline is an art source for a manual 9-slice; it is not an opaque filled panel.

### Controls

The four main controls have both whole sprites and three-slice alternatives: button_neutral, button_primary, nav_selected and text_field. The cap textures are 32 × 64 and the middle is 256 × 64. Render left and right at a proportional fixed cap width (e.g. 16 logical units at 32 logical height), stretching the center horizontally to fit. Keep the minimum width large enough for both caps. The same pattern applies to status_track, which has 16 × 32 caps. Use text as actual client font strings—not baked text.

The individual switches, checkbox frame, checkmark, dropdown triangle, slider rail and thumb are intentionally separate art. Build state interactions with runtime alpha/tint or overlays, not a separate drawn window. The initial alpha/color response should be subtle, immediate and configurable. Hover/pressed/disabled states should remain distinguishable with more than color alone. Use focus_border as a thin manually sliced border for larger fields; don't distort the square art by stretching it indiscriminately.

### Gameplay

- icon_socket / icon_socket_pressed: transparent-centered art, overlaid on class/item/spell icon art.
- cooldown_rim: grayscale neutral rim suitable for optional runtime tint; **not** an actual cooldown timer.
- cooldown_mask: opaque neutral white square for an appropriate cooldown mask role; bind only after the actual Forever client API behavior is verified.
- status_fill_neutral: opaque grayscale fill, dynamically tinted for HP, mana, class resources and accessibility choices. It uses the raw fill texture with no pre-baked end caps or colors. Combine with status_track and use the actual WoW status-bar fill behavior.
- highlight_mask: subtle, neutral alpha overlay derived from actual source texture, intended for runtime tint/opacity.

### Approved style principles

The refined Auction House and design board remain canonical: charcoal and subtle slate undertone, warm ivory text, fine aged brass, minimal internal divisions, and color/illustration as meaningful accents. Avoid heavy bevels, bright outlines, gratuitous gold or luminous focus effects. Do not tint all materials strongly by default. Fonts are separately scoped in the larger Design System package (Alegreya and Source Sans 3).

## Validation and limitations

The 49 file exports, alpha and format invariants, exact material tile seams and exact frame corner/edge seams are checked offline with QA/verify-textures.js. The exported TGA pixels were decoded and compared against each corresponding PNG. QA/ contains offline frame and control assembly proofs; inspect those before committing the art.

**No WoW Forever in-client import, actual combat use, UI effective-scale or performance test was performed.** This is game-format-ready artwork, not an addon integration or a signed native-client acceptance. Design Studio should be the first actual consumer. Confirm correct texture orientation, alpha blending, pixel alignment, readability and resizable seams at 1920 × 1080 and ultrawide, and preserve existing settings/feature behaviors before migrating any production component. The generated source art may still require visual refinement after native testing.

The highlight and cooldown masks, pressed socket and matched frame rails are technical derivatives of the original generated artwork. The material tiles deliberately mirror to achieve pixel-perfect boundaries; inspect repeated textures for mirror patterns at runtime. No visual software asset or font from a third party is bundled in this kit.

To revalidate: run `node QA/verify-textures.js`. To rebuild source conversions in a disposable extracted copy using ImageMagick 7, run `bash QA/rebuild-textures.sh`, then `node QA/verify-textures.js --write-manifest`.
