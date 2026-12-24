# Auraweave runtime media and effects provenance

All source artwork is from the owner-supplied TwichUI-Auraweave-v1.0 kit. The
original nine opaque fills and four tracks remain byte-for-byte unchanged.
All thirteen transparent FX masks and both eight-cell flipbooks are now copied
byte-for-byte as well. No mockup/reference pixels, portraits, spell icons,
fonts, external addon code or third-party media are included. This record
adds no license grant; the supplied kit remains read-only.

`manifest.json` v2 records 84 runtime files (12,731,880 uncompressed bytes),
source SHA-256, dimensions, orientation and purpose. Original thirteen records
are retained; each new original has its source hash, and each derived file has
source hashes and a reproducible composition recipe. `derive_fx.py KIT_PATH`
recreates the additions with Pillow; it is development tooling only, excluded
with assets by existing packaging. It writes explicit type-2 RGBA32 top-left
TGA headers and validates pixel round trips. Runtime ships TGAs only.

## Composition and bounded variants

56 opaque 512×64 fills combine seven artistic themes with eight component
masks. Base: the supplied Minimal material at 24% RGB, soft_gradient at 22%
BLEND and base_gradient at 72% BLEND. Bit 1 adds edge_line at65% and
edge_shimmer at24%; bit 2 adds the theme's thread/ray/ember/vein/crystal/sheen
mask at48%; bit 4 adds sparse_motes at24%. All masks use supplied white RGB
and grayscale alpha. Output alpha is always255; native StatusBar clipping
therefore clips every material and FX pixel as part of the actual fill.
Disabled components are absent rather than hidden under pre-baked wisps.

`AuraweaveEffects.NativeTexture(style,polarity,baseKey)` returns this path for
builtin fills. `living` follows Helpful→Holy / Harmful→Shadow; explicit school
fill keys choose their theme. Explicit `fxTheme` overrides that artistic theme.
`minimal` returns the original Minimal fill without extra ink. Unknown or
registered/LSM fills return nil so the selected media survives unchanged.
The original precomposed fills are retained as fallbacks. This is fixed user
styling, never school inference from an aura. Numeric color channels are RGBA;
saved colors use TwichUI's ARGB convention.

## Simulated motion / native boundary

Effects creates zero regions on a native row. It neither stores native
references nor creates scripts, callbacks, groups, anchors or timers. C's
Motion module owns declarative native actual-fill Alpha and initializer-only
adoption. Actual native overlay clipping remains an unqualified client probe;
these fills provide rich static pixels without claiming that probe passed.

`regions.context="preview"` (or legacy explicit preview flag with no context)
enables a fixed three-texture pool per simulated row. Native context always
excludes all Effects operations, even with a stale preview flag:
1. themed ink with low amplitude alpha breathing and a bounded UV crop drift;
2. the supplied sparse_motes flipbook (8 cells, 4×2, no seam wrapping);
3. the supplied edge_shimmer flipbook, switching to tip_glint for application,
   refresh, stack and expiring cues. Glints fit entirely inside remaining fill.

UV/rectangle clipping uses only simulated fraction and config-derived geometry.
Every layer is below foreground text; depleted track, labels and icon stay
independent of fill. Zero remaining hides every effect. Reverse fill is
explicitly supported. Static/reduced/zero-intensity never call decorative
updates, paused samples freeze, and hiding removes the only preview updater
and hides the reusable textures. Native has no Lua updater from this module.
The complete intended preview does not imply native refresh/expiration flashes.
Native low-time duration text coloring/formatting is owned by Motion separately.

All six approved reference images were visually inspected. Reference06 is the
actual source-art baseline; references01/02 establish luminous detail entirely
inside the bar. The new neutral gradient composition preserves the compact,
almost frameless silhouette and original native icons. Native fonts, texture
loader, tint/alpha orientation, clipping, UI scales and combat lifecycle require
actual client qualification; simulator captures establish no such proof.
The owner's initial baseline functionality is encouraging but not comprehensive
qualification. The owner's current in-game screenshot remains absent/requested.

2.6: only the shadow copy of a derived fill ships where the theme draws nothing (no flowing ink), so 32 derived
files ship, not 56. The three gradient and mote masks used only to compose them are in `assets/archive/auraweave/`.
