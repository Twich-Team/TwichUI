# Auraweave runtime media

The 13 selected TGAs are copied byte-for-byte from the owner-approved
TwichUI-Auraweave-v1.0 kit: four opaque tracks and nine opaque static fills.
The source kit describes its two original generated grayscale/material atlases,
ImageMagick extraction/resizing and precomposed fallback fills. No third-party
icons, fonts, screenshot pixels or addon code are included. Treat these as
owner-supplied project art; this record grants no additional license.

`manifest.json` records each source path, SHA-256, header dimensions, orientation
and byte length, plus source manifest/validation hashes. The selected source
files were checked against the kit validation SHA before copying. All selected
files are uncompressed type-2 RGBA32 TGA, 512 × 64, eight alpha bits, top-left
origin, full alpha. The fills remain grayscale and receive authored fixed tint; tracks retain their
original near-neutral or warm material colors.

References 01–05 were inspected for intent. Reference 06 was inspected as the
actual exported QA swatch: luminous edge and wisps remain within the statusbar
fill, with a dark unfilled track. Neither reference pixels nor QA fonts ship.
Native spell icons and TwichUI's existing registered Alegreya Sans Medium body
font are used through MenuStyle.Fonts.Resolve; non-Western locales and missing
media retain the locale-aware GameFontHighlightSmall base. Fonts are not added or globally changed.

Static precomposed fills are the native fallback for every motion selection.
Only a native StatusBar carries remaining duration; no overlays, animation,
polling, protected data access or geometry readback is added by Appearance.
`group` uses the shared Living Ink texture with Radiant (helpful) or Violet
(harmful) tint; explicit palette names select their precomposed static fill and are
manual artistic colors and do not classify actual spells.

## Binder interface for A and C

`TwichUI.AuraweaveAppearance.Create(parent, width, style, polarity)` returns
`bar` (StatusBar), `icon` (Texture), `name`, `time`, `stacks` (FontStrings),
`track` (Texture), and local `edges`, `parent`, `geometry`. `style` is the
resolved Config snapshot; polarity is `helpful` or `harmful`. Every object
is anonymous. No instance is retained globally, registered for updates or
placed on its native parent by a Lua field.

A binds native SetDurationBar/SetIcon/SetSpellName/SetDurationText/
SetApplicationCount to the returned regions during initialization, then drops
references. Do not call Apply on native regions after binding. Do not bind a
disabled display element (icon/name/duration/stacks): native binders may manage
visibility. The configured geometry already reserves only enabled slots.

C can use `Apply(regions,width,style,polarity)` on simulated rows, then set
simulated bar value, icon, name, time and stacks. Apply changes appearance, not
text/value/sample data. `Layout(width,style)` is pure config geometry and
`regions.geometry` is its latest result. All zone coordinates are local top-left
logical pixels `{x,y,w,h,shown}`; zones are `icon`, `name`, `time`, `stacks`,
`fill` and `track` (fill/track share the fixed bar rectangle). Hidden zones
remain addressable through inspector selectors, not overlay hit targets.
`Resolve(style,polarity)` returns only selected media, fixed color and alpha.
`Style(scope)` forwards Config.Snapshot. `MEDIA` is the runtime root.

## Verification limits

Offline tests cover byte identity/header/payload/alpha and config-only geometry,
font bounds, disabled-region reflow, text separation, icon sides and reuse.
They do not prove native combat safety or actual in-game texture loading,
contrast, typography, clipping, native binder visibility or EllesmereUI anchors.
Confirm these at 18px/2px and other supported sizes/scales on the candidate.
