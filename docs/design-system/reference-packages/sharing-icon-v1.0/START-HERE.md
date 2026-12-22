# TwichUI — Quiet Forged Sharing Icon
Version 1.0 · 22 December 2026

## Assets

| File | Use |
|---|---|
| Art/Utility/ShareConfiguration-64.tga | Recommended production texture for Settings Center sharing actions |
| Art/Utility/ShareConfiguration-32.tga | Optional compact texture variant |
| Art/Utility/ShareConfiguration-128.tga | Optional high-density texture variant |
| Source/ShareConfiguration-source.png | Original transparent artwork, 1254 × 1254 |
| Source/ShareConfiguration-preview.png | Convenient 256 px artwork preview |

All TGA variants are uncompressed 32-bit true-color RGBA with 8-bit alpha, power-of-two square dimensions, and transparent corners. No background tile, frame, or hover treatment is baked in. Use the 64 px asset by default; the alternatives are not three different UI states.

## Visual contract
- Quiet Forged: aged muted brass, recognizable three-node sharing silhouette.
- Render at 16–20 logical UI units in normal toolbar/menu contexts; consider 24 for larger actions. Evaluate at actual client scale rather than assuming these equal physical pixels.
- Use the existing canonical icon-button and tooltip components. Keep their existing hit area, padding, focus ring, hover and pressed states.
- Normal: original artwork, white vertex color and full opacity.
- Hover: existing shared button hover treatment; preserve the brass artwork rather than introducing a glow or square overlay.
- Pressed/focused: use existing common button states; no baked special texture.
- Disabled: shared disabled treatment; if no shared icon rule exists, use reduced alpha (approximately 40–50%) and the existing disabled button semantics. Do not communicate availability by color alone.
- No duplicate hover/disabled TGA textures are needed. Derive states from the design system to keep them consistent and avoid unnecessary assets.
- Tooltip: "Share configuration" or a scope-specific label such as "Share tracker" or "Share rule".
- Maintain transparency, optical alignment and readable silhouette at ultrawide and 1920×1080. Do not stretch or crop the icon.
- Preserve the source separately; ship only the variant needed by the addon.

## Integration
See CLAUDE-PROMPT.txt. Discover existing media registry/path conventions before adding the production texture. The paths in this package are illustrative, not assumed repository locations. Do not invent a parallel icon library.

## Verification
Offline inspection confirmed dimensions, uncompressed 32-bit TGA headers, alpha range 0–255 and transparent corners for all three assets. Native client rendering, shared state behavior and actual sharing transport have not yet been verified. These are Claude implementation/owner acceptance tasks.
