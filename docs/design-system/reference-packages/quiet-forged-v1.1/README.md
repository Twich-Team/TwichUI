# TwichUI — Component Refinement Textures v1.1

Supplemental, owner-approved visual direction for the TwichUI Design Studio.
Requires the original **TwichUI Design System v1.0**. Do not replace the original texture library or fonts wholesale.

## Package inventory

| Family | Files | Runtime dimensions | Purpose |
|---|---:|---|---|
| Forged ring | 2 | 128 × 128 | Default indeterminate loading indicator |
| Arcane ring | 2 | 128 × 128 | Optional magical loading indicator |
| Turning hourglass | 1 | 128 × 128 | Optional illustrated loading indicator |
| Action-button sockets | 3 | 64 × 64 | Default dark iron, optional antique brass and minimal charcoal |
| Scrollbar track | 3 | 16 × 8 caps, 16 × 64 center | Seam-matched three-slice |
| Scrollbar thumb | 3 | 16 × 8 caps, 16 × 64 center | Seam-matched three-slice |

All 14 runtime assets use power-of-two, uncompressed 32-bit TGA with 8-bit alpha.
The generated artwork is raster art, not baked UI text or procedural vector ornament. The transparent PNGs are editable equivalents, while Source contains original art sheets. Reference contains the approved boards. QA contains the build and verification scripts and offline proofs. Only **Textures/** belongs in the runtime addon; retain the rest in design/development materials. See manifest.json for exact paths, dimensions and hashes.

## Integration direction

### Loading

Use the Forged Ring by default on conventional windows and tables. Layer `forged_ring_track.tga` beneath `forged_ring_arc.tga`, with both textures the same size and identical central pivot. Rotate **only the highlight arc** clockwise, roughly once per second, using a single reusable animation/controller and the existing shared reduced-motion policy. Keep the track static. Start at 24–32 logical pixels for contained table states, 16–20 for compact inline states (verify at native client scale). Center over the vacant content area beside/below a short meaningful loading label, not at the footer. For refreshes of existing results, keep the data visible when appropriate and use an inline indicator.

Arcane Ring follows the same two-layer contract, but is an optional magic-specific variant. The hourglass is a single transparent illustration; a restrained half-turn at intervals is optional. Do not use additive neon blending on ordinary interfaces. Do not continuously animate invisible galleries, hidden pages or inactive data states. Reduced motion should show a static highlight and readable loading text. Confirm the animation API in the actual Forever client; do not introduce secure/gameplay actions.

Determinate progress uses the existing v1.0 `Gameplay/status_fill_neutral.tga` and `status_track_{left,center,right}.tga`, with a quiet bronze tint for ordinary progress. Indeterminate operations must not pretend to know their percentage. Preserve meaningful empty and error states.

### Scrollbars

For each track and thumb, compose three textures:
- `scrollbar_*_top.tga` — fixed-height top cap
- `scrollbar_*_center.tga` — vertically scalable middle
- `scrollbar_*_bottom.tga` — fixed-height bottom cap

Do not stretch the entire texture to the available vertical height. Caps remain proportional to scrollbar width: at an 8-logical-pixel scrollbar width, use approximately 4 logical pixels per cap. Derive both caps' rendered sizes consistently after pixel snapping. The center fills exactly the intervening space, without gaps or overlap. Clamp thumb size to a practical minimum (e.g. 12–16 logical pixels, subject to available room); hide or disable when content fits. Preserve the actual scroll range, wheel, track clicks and thumb dragging. Apply a subtle tint/highlight on hover or drag using the existing shared state helpers. Check joins at UI scale and at short, tall and fractional-size layouts.

### Action buttons

Default: `icon_socket_dark_iron.tga`. Alternative: `icon_socket_antique_brass.tga` and `icon_socket_minimal_charcoal.tga`. All share the same 64 × 64 transparent socket canvas. The original game icon remains a separate underlying texture; align its crop slightly inside the socket's outer perimeter so the frame overlaps its edge. Do not add a baked icon, a second permanent gold frame, or a decorative rivet. Preserve cooldowns, usability desaturation, counts, keybindings, proc feedback and range state as separate existing layers where relevant.

Use the same socket in normal/hover/pressed states and drive the feedback with the shared theme state system. Avoid layering the original bronze pressed border over Dark Iron. Reuse v1.0 `Accents/focus_border.tga` or a shared focus treatment for visible focus/selection. The player should be able to compare all three sockets side by side in the Design Studio with the same icon, size and interaction states. Default Dark Iron is a design recommendation pending owner review in-game.

### Dropdown menus

No separate new artwork is necessary. Build with the original panel material, text-field slices, divider, navigation selection and chevron. Extend the shared dropdown data model to support optional icon artwork (texture path/icon provided by the caller), entry colors, explicit disabled state, selection marker and an optional search field. Preserve existing text-only defaults. Long menus should use the new scrollbar and keep selected/hovered rows clear. Search and keyboard navigation should operate on filtered entries, including clear/empty states; ensure the menu fits the available screen and closes predictably. Item-quality color should remain recognizable, with neutral typography for ordinary listings. Use native item/feature artwork, not baked menu images.

## Approval / verification

- Run `node QA/verify-textures.js` (Node and ImageMagick required); run `bash QA/rebuild-textures.sh` to rebuild the raster derivatives if necessary.
- View QA contact sheet, spinner phases, scrollbar assemblies, and socket comparison. These demonstrate export properties, not actual client rendering.
- Implement only in the shared style engine and developer-only Design Studio first, on the existing style branch. Retain the original textures as compatibility fallbacks while migrating the gallery.
- Review spinner motion/states, menu opening/filtering, scrollbar heights and action-button comparisons at 1920 × 1080 and 3440 × 1440 in the native client. Use existing Test Lab automation to collect screenshots, geometry, texture assignments and animation state. Ensure no ongoing animation callbacks on hidden/closed views and pooled frames remain reusable.
- Native client validation and owner approval are required before changing production feature UIs. The package contains artwork and integration guidance, not executable Lua or an approved production migration.
