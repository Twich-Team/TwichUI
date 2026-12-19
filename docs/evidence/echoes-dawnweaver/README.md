# TwichUI — Echoes of Faith: Dawnweaver v1.0
Original layered artwork pack for the selected F/Dawnweaver Holy Priest player frame concept.

## What to implement

Implement an optional Dawnweaver rendering theme for the existing Echoes of Faith tracker. Do not change tracking logic or invent information to satisfy the art. Preserve the existing Priest portrait, bars, health/mana text, scaling, anchor, action buttons and all other frames.

The supplied border has five dormant crystal sockets already painted into it, and a real alpha-transparent portrait opening. Place independent lit-gem overlays inside each socket; do not bake in a charge count. A confirmed three-charge prayer shows the first three lit crystals; 0 shows none. Use the existing tracking-engine state and confidence contract. If charges are unknown, do not imply zero: keep the charge overlays unlit and display a small clearly legible unknown indicator (e.g. "?"), or use TwichUI's existing uncertainty UI. Unknown duration, recipient or cooldown must stay unknown independently. The artwork is for the five-charge layout only; if actual maximum is not five, show the accurate count using the existing compact tracker or a numeric fallback (never show a false five-charge scale).

## Files

- **Textures/**: five runtime TGA files, plus matching padded RGBA PNGs for editing/preview. The runtime textures are 32-bit uncompressed TGA with power-of-two dimensions.
  - `DawnweaverBorder.tga` (1024 x 1024): static ornament and five dormant pips, transparent opening and exterior.
  - `DawnweaverGemLit.tga` (256 x 256): a single golden illuminated crystal, transparent outside. Instantiate up to five.
  - `DawnweaverBloom.tga` (256 x 256): optional soft glow; do not use instead of charge information.
  - `DawnweaverSpark.tga` (128 x 128): optional brief event sparkle.
  - `DawnweaverTrail.tga` (512 x 256): optional flowing gold shimmer/pulse, not an exact crest-shaped mask.
- **placement.json**: measured placement coordinates for the padded textures. The source images do not share this runtime coordinate system.
- **Source/**: full-resolution transparent generated masters, including the effect atlas. Kept for future refinements; do not load these in-game.
- **Reference/**: selected design and composited 3/5 and 5/5 overlay previews. The previews have an empty portrait area to demonstrate the opening; the game supplies the live portrait, bars and text.

## Placement math

All placement coordinates are pixels measured from the TOP LEFT of the 1024x1024 runtime border. Positive y runs downward. The nominal registration square is x=432, y=311, 452x452. It slightly overlaps the interior border bevel so the live portrait fills the opening. Use the existing square portrait as the anchor, not the health bar.

For a square existing portrait of size P in UI units, set s = P / 452. The border texture's size is 1024*s in each dimension, with its TOPLEFT point attached to the portrait TOPLEFT at (-432*s, +311*s) in WoW's y-up anchor coordinates. A pip's CENTER is attached to border TOPLEFT at (x*s, -y*s), with square size 98*s. This maps all five pips consistently. Keep the texture above the portrait but don't cover any resource bar text. If the addon uses a rectangle, preserve aspect ratio and adapt using the actual square visible portrait region; never stretch the ornament to the bars.

Example (adapt to current renderer/naming conventions; not a drop-in patch):
```lua
local s = portrait:GetWidth() / 452
border:SetTexture(assetPath .. "DawnweaverBorder.tga")
border:SetSize(1024*s, 1024*s)
border:SetPoint("TOPLEFT", portrait, "TOPLEFT", -432*s, 311*s)
local points = {{246,376},{250,478},{268,576},{304,669},{361,744}}
for i, point in ipairs(points) do
    local t = gems[i] -- pre-created textures, render above border
    t:SetTexture(assetPath .. "DawnweaverGemLit.tga")
    t:SetSize(98*s, 98*s)
    t:SetPoint("CENTER", border, "TOPLEFT", point[1]*s, -point[2]*s)
end
```
Calibrate offsets visually in a live test: the generated opening has corner bevels and minor organic curvature. The supplied positions are verified against the texture previews, not the installed UI. No hard-coded screen position. Recompute on portrait size changes. Use the addon asset loader and standard draw layers/levels; don't add an independent secure frame or modify protected attributes in combat. Don't enable mouse input over the portrait or bar.

## Optional animation hooks

All glow and animation layers are independently optional; the static five-pip state must be clear without effects. Prefer low alpha, short non-blocking animations and pooled textures. Use the existing engine events, only animate confirmed changes, and stop/release animation on disabling, hiding, switching theme or tracking uncertainty.

- Verified cast: illuminate confirmed charges; optional short staggered glow ripple.
- Confirmed charge consumed: fade its existing light overlay off, briefly spark at the pip that changed.
- Final charge: optional gentle pulsing bloom (does not blink the actual gem off).
- Confirmed cooldown ready: one restrained crest shimmer using the generic trail sprite (start at alpha ~0.25 and tune position/rotation locally); don't confuse readiness with remaining charges.
- Inactive: no VFX and all dormant pips.
- Unknown: do not fabricate glow events, show unknown indication instead.
- Prefer NORMAL for base and gem; test ADD for bloom/trail/spark at low alpha with the in-game compositor; fall back to NORMAL if alpha fringes or excessive glare appear.

Do not make animation drive timer/charge logic. Reuse the current Echoes of Faith data model. No fake particle system, action casting, or resource bar replacements.

## Acceptance checklist for Claude

1. Inspect current Echoes of Faith renderer and actual Priest portrait geometry. Integrate as an optional theme; preserve original Priest artwork and offer easy fallback.
2. Import only the runtime TGA files through existing asset conventions; preserve case and texture paths. Test texture loading in the target Forever client.
3. Test at actual in-game UI scale and multiple frame sizes. Confirm the aperture fits and no ornament covers health, mana, names, action bars or clicks.
4. Use preview/simulation states for 0 through 5, unknown, inactive, cooldown ready, expiration, recast and jump. Confirm no duplicate pips.
5. Validate real out-of-combat and combat behavior without assuming inaccessible API information. Check rendering performance and visibility. Respect existing tracker confidence.
6. Return screenshot of real UI at normal scale and enlarged crop; report any necessary positioning adjustment. Preserve all user settings and existing render modes.

## Validation and limitations

The original AI-rendered art is retained in the transparent masters. The game textures were sliced, resized, alpha-checked and composited in a local preview. The border contains exactly five dormant sockets. Actual game texture loading, anchoring, color/alpha behavior and visual readability are not certified until tested in Forever. This is a production-format art handoff, not a tested addon patch.
