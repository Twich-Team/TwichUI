# TwichUI Input State Textures v1.4

Supplement to the existing Quiet Forged Design System v1.0; other artwork and components are unchanged.

## What is supplied

- 16 standard new textures (hover, focus, invalid, disabled; whole field and left/center/right pieces).
- 20 optional compact textures (normal, hover, focus, invalid, disabled; whole field and left/center/right pieces).
- Pixel-identical PNG companions, owner-approved design board, actual texture QA preview, manifest, checksums and reproducible derivation source.

The standard normal field is **not replaced**; continue using the original `Controls/text_field*` assets. The standard colored states are derived from the original specular rim pixels only. The source alpha and recessed fill remain unchanged, including the antialiased corner silhouette. The focus edge is desaturated moonlight blue, invalid muted red, hover slightly brighter iron, disabled reduced contrast. Disabled text contrast is handled by the shared typography state; material opacity remains high over bright game scenes. These are complete state surfaces, not transparent edge masks and not additive glow overlays.

## Runtime paths

Register the new TGA files beneath the existing theme's Controls runtime directory (follow actual repository media registration conventions). Do not ship PNG, QA, Source or Reference folders to the game.

| State | Standard stem | Optional compact stem |
|---|---|---|
| normal | text_field | text_field_compact |
| hover | text_field_hover | text_field_compact_hover |
| focused | text_field_focus | text_field_compact_focus |
| invalid | text_field_invalid | text_field_compact_invalid |
| disabled | text_field_disabled | text_field_compact_disabled |

Append `_left`, `_center`, `_right` to each stem for the three-slice assets. The unsuffixed whole sprite is for fixed-aspect usage only. Standard source dimensions: 256×64 whole/center, 32×64 caps. Compact dimensions: 128×32 whole/center, 16×32 caps. All are type-2 32-bit straight-alpha BGRA TGA with top-left origin.

Use height-relative cap width (half the actual control height per cap) and horizontally stretch only the center. All three surfaces must share exactly the same height and meet without gaps/overlap. Protect narrow fields with a sensible minimum width. Snap consistently to effective pixel geometry where appropriate. Use the standard family by default; evaluate the prefiltered matched compact family at roughly 16–24 physical px if native filtering makes the standard art too soft. The compact size choice is a native review decision, not a hardcoded universal policy. Never mix pieces from families or states.

## Interaction contract

State precedence: disabled > invalid > focused > hover > normal. Invalid while focused preserves the red edge plus visible caret; communicate the error with meaningful text, not color alone. Disabled should not receive keyboard or hover activation. Focus must follow actual EditBox focus/blur (mouse and keyboard), including escape, modal dismissal, hidden/reused fields. Maintain existing text, padding, input validation and focus navigation. Standard and compact share behavior.

Select pre-baked textures as the complete surface, including caps and center. Remove old focus rectangles, shadow/glow layers and whole-input vertex tinting for these text fields. Do not globally remove other approved focus treatments (e.g. action/choice controls) that still need them. Update the shared input factory/style adapter used by both Design Studio and production surfaces. Existing frame geometry and hit bounds must not change on state change. State changes should be immediate; optional short, roughly 80–100 ms shared transition with reduced-motion respect is acceptable only if it does not introduce a double edge, halo, or idle work.

## Targeted acceptance

- Demonstrate normal/hover/focus/invalid/disabled in Design Studio for search, standard numeric and compact numeric controls. Focus/blur through physical mouse and Tab/Shift-Tab, not just forced visual states.
- Demonstrate real Auction House search and Sell price/quantity fields; verify no visible blue shadow, rectangular overlay, clipped corner, doubled border or altered input fill.
- Inspect physical 1080p and ultrawide at the user's UI scales when possible. Capture only affected controls. Verify that hidden/disabled/reused fields clear transient states.
- Basic load/format checks and focused component regressions only during visual iteration. No full suite, no unrelated fixture maintenance. Deploy via existing local tools/deploy.sh. Revisit full suites at PR/pre-release gates.
- No auction transaction needed for this artwork change. Do not interrupt a running task; integrate when the active candidate is ready.

## Offline verification and limits

All 36 TGA/PNG pairs passed power-of-two dimensions and byte-for-byte RGBA equivalence; standard colored variants preserve source alpha and protected interior pixel bytes. Compact variants are prefiltered at half source dimensions, so they intentionally resample the original material and alpha. Actual QA preview shows the rendered new texture files rather than the approved prototype's drawn edge. WoW Forever client sampling, interaction behavior and resolution qualification are pending. No production Lua changes in this package.

Reproduce with Node.js and sharp: `node Source/build-input-states.cjs /path/to/Design-System-v1.0/Artwork/PNG/Controls /path/to/output`.
