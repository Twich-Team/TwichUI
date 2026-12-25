# TwichUI — Dawnweaver: Divine Messenger 1.0

Approved visual direction: E (Radiant Soul) at rest, F (Living Prayer) for orbiting ribbons, A (Divine Wisp) in transit. Original generated game VFX artwork for a small Prayer of Mending recipient indicator.

## Runtime textures
Load only the TGA files from Textures/. Each has 128 and 256 px variants, uncompressed 32-bit BGRA true-color TGA with opaque alpha. Black is deliberately the neutral color for ADDITIVE blending, not an alpha matte. **Every sprite must use SetBlendMode("ADD")**. Normal BLEND would render black squares; do not use it with these textures. Keep file names and casing. Source/ contains the original atlas and lossless individual 418 x 418 crops. Reference/ contains the approved art direction. Source assets are not game runtime dependencies.

All sprite canvases are square. The trail is a horizontal ribbon inside a square; do not stretch it vertically to fill a frame. The comet head is toward the lower left and the tail toward the upper right. Rotate around its authored head anchor when using flight; inspect in live client and correct geometry. All metadata is provisional placement guidance. Use static additive core alone when unsupported features are unavailable.

## Layering at normal UI scale
Start with attachment at recipient frame's left center, offset outside frame, no click interception. Keep core visible footprint roughly 14–20 UI units, overall aura display roughly 24–34 units, configurable. Sizes below refer to the full square texture including internal padding. Scale proportionally, preserving aspect. Avoid health/name/debuff overlap. No permanent orbs on inactive units.

| Layer | Canvas size | Alpha | Animation |
|---|---:|---:|---|
| Core | 24 | 0.9–1.0 | Stable readable core; slow 0.97–1.04 scale breathing |
| Halo | 36 | 0.12–0.25 | Smooth 3–5s breathing, offset phase |
| Wisps | 34 | 0.22–0.45 | Very slow rotation (12–18s revolution) and subtle alpha drift |
| Dust | 33 | 0.10–0.25 | Very subtle slow rotation and alpha drift, optional |
| Arrival | 36 | 0–0.65 | Brief 0.18s rise, 0.35s fall, mild 0.8→1.2 scale |
| Comet | 38 | 0.8–1.0 | Only when confirmed transition permits movement |
| Trail | 38 | 0.2–0.5 | Optional tapering texture behind comet, no primitive lines |
| Dissolve | 34 | 0–0.5 | Optional verified departure, 0.35–0.5s fade |
| Ember | 16 | 0.2–0.5 | Optional very sparse accent; prefer dust sheet |

Use restrained composite brightness, asynchronous motion and real layered texture assets. No flashing, giant glows, drawn lines, dots, vector rings or procedural geometric particle substitutes. The core stays legible even if every optional effect is disabled. No fake movement or recipient changes when information is unknown. Reduced motion: static core, faint static halo only.

## Implementation order
1. First verify actual native AuraContainer recipient display in Forever: first cast in combat, true bounces, final charge, expiration, recast, and two priests. Current TwichUI Slots.lua contains a stale-in-combat aura note; resolve or document this before acceptance. Spell.lua confirms buff 1240848; verify ranks separately rather than using an indiscriminate filter. Preserve the current Dawnweaver player frame.
2. Use per-unit AuraContainer slots with HELPFUL|PLAYER and verified buff IDs. Let Blizzard control visibility, not insecure reads of secret aura data. Build/anchor native overlays outside combat; runtime restrictions may forbid changing them later. Pre-create child textures and animations. Guard actual client capabilities; test AddAuraAssignedAnimation and AddAuraShownAnimation separately. Never infer secret recipient from frame visibility, animation play/progress, alpha or callbacks. No combat log workaround or fabricated recipient.
3. Integrate additive core, then halo and wisps. Native animation groups only if tested; static orb if not. Assignment flash only if native semantics confirmed and no stale duplicate. Full cross-frame flight is optional and only on legitimately known old/new recipient transitions. No synthetic flight to guessed destinations.
4. Expose enabled, size, side/offset, intensity, reduced motion, preview and optional charge count (native fontstring, not baked into art). Start with normal party, then raid/pets if frame coverage and performance proven.
5. Validate real game at multiple UI scales/resolutions: compare 128 vs 256 assets, no black rectangle/halo clipping, no hard pixel edges or oversharpening, no obscured health/debuff/name, no blocked actions or taint. Inspect at actual 1:1 scale as well as cropped screenshot. Use existing texture filtering/scale handling; avoid forcing nearest-neighbor.
6. Test disable, zoning, reload, group roster/frame provider changes and combat start/end. Simulated previews must be separate from real tracker and not imply unavailable information.

## Scope and validation
These are discrete layered sprites, NOT a prerecorded animated flipbook. Animations are intentionally implemented with supported native texture animation methods. This package contains artwork and guidance, not Lua feature implementation. Texture dimensions and uncompressed 32-bit TGA headers are locally validated; WoW rendering, frame placement, native combat behavior and final VFX tuning require client tests. The original concept frames are illustrative, not exact TwichUI frames.

Comet, Trail, Dissolve and Ember are not drawn by the addon yet, so their runtime TGAs are in `assets/archive/addon-media/echoes/messenger/` and do not ship. Move them back to `!!!TwichUI/media/echoes/messenger/` when the code uses them.
