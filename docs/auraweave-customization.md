# Auraweave shared appearance and media

The shared skin uses the same configured materials, geometry and typography for
native initialization and Studio. The signature remains compact: an 18px row,
2px icon gap, charcoal track at 35% opacity, ivory type, restrained fill and an
optional 1px bronze edge. Reference 06 establishes the supplied static materials;
01 and 02 establish the luminous depth and movement direction. The six approved
references were visually inspected. The owner's current screenshot is absent;
initial owner-observed native tracking is not comprehensive qualification.

## Configuration inventory

The lead owns validation, defaults, migration, undo and imports in Config v2.
This skin reads resolved snapshots without saving, repairing or normalizing them.
Every appearance field below supports All / Helpful / Harmful inheritance.
Independent text settings use the prefix `name`, `duration` or `stacks`.

| Component | Exact fields | Behavior |
| --- | --- | --- |
| Row | `height`, `opacity`, `spacing`, `groupSpacing` | Height 14–48, row opacity 0–100%. Native layout/preview own row and group spacing. |
| Track | `track`, `backgroundColor`, `backgroundOpacity` | Charcoal, graphite, warm leather, brushed metal. Tint alpha and independent 0–100% opacity multiply. Never follows remaining fill. |
| Fill | `fillTexture`, `palette`, `fillColor`, `helpfulColor`, `harmfulColor`, `brightness`, `fillOpacity`, `fillDirection` | Builtin and compatible registered statusbars; fixed artistic palette, configured helpful/harmful or custom color. Brightness multiplies RGB; color alpha and opacity multiply. `normal` / `reverse` uses actual StatusBar reverse fill. |
| Icon | `icon`, `iconSide`, `iconSize`, `iconGap`, `iconInset` | Independent visibility, left/right, square size (0 matches row), 0–16px gap, 0–20% crop on each side. Small icons center vertically. |
| Icon frame | `iconBorder`, `iconBorderColor`, `iconBorderThickness` | Four restrained inner edges, independently colored and 1–3px thick (capped to the effective icon size). Uses the selected border material. |
| Bar border | `border`, `borderMaterial`, `borderColor`, `borderThickness` | Optional bronze material or solid color, 1–3px inner edges; default off. Bronze uses restrained lit upper/left and shaded lower/right rails, following existing TwichUI bevel composition without a frame dependency. |
| Shared text | `fontFamily`, `fontSize`, `fontColor`, `fontOutline`, `fontShadow`, `fontShadowColor`, `fontAlign` | Registered fonts, 6–32 requested pixels, color, none/outline/thick, independent shadow color and on/off, left/center/right name alignment. Duration and stacks retain right alignment when inheriting. |
| Text visibility | `name`, `duration`, `stacks` | Independent native name, duration and applications slots, all above fill. Hidden slots release space. Native formatters supply actual content. |
| Independent text | `<prefix>Style`, `<prefix>FontFamily`, `<prefix>FontSize`, `<prefix>FontColor`, `<prefix>FontOutline`, `<prefix>FontShadow`, `<prefix>FontShadowColor`, `<prefix>FontAlign` | Style off inherits shared settings. Style on uses that region's own full typography, including alignment. Duration region is called `time` in the render API. |
| Static FX material | `fxTheme`, `edgeGlow`, `wisps`, `motes` | Effects supplies original composites for builtins. Artistic group or explicitly chosen theme; no aura-derived school inference. External statusbar media stays selected. Minimal has no baked extra FX. |
| Native motion | `motion`, `motionIntensity`, `reducedMotion`, `assignmentFlash` | Motion owns declarative pre-binding animation setup. Fill-only shown Alpha; no text, icon or track dimming. Static, reduced and zero intensity create no decorative groups. Assignment cue requires source-supported isolation; it is not a refresh detector. |
| Native duration | `durationFormat`, `lowTimeColorEnabled`, `warningSeconds`, `lowTimeColor` | Motion owns native / twoUnits / seconds / decimal options and the native remaining-time color curve. No Lua countdown, measured timer or formatted-text readback. |

Position fields `anchor`, `matchWidth`, `width`, `x`, `y`, `grow`, `scale` remain
global and lead-owned. Width 100–700 is passed to the skin; position, aura filters
and group limits are not changed by appearance rendering. Motion capabilities,
formatter details and native-client acceptance are documented in
[auraweave-motion-research.md](auraweave-motion-research.md).

**All saved colors use exactly eight ARGB hex digits, alpha first**, matching
MenuStyle, Widgets and TwichConfig. `80402010` becomes numeric RGBA
`64/255, 32/255, 16/255, 128/255`. Never decode these strings as RGBA. Font default
is `FFF5F0E0`, shadow `DD000000`, helpful `FFE4C482`, harmful `FFB366E8`, borders
`FF70513B`, warning `FFE8C88F`. White fill/track tint is `FFFFFFFF`.

## Media adapter contract

`R.AuraweaveMedia` loads after MenuStyle and before Appearance. It does not depend
on Settings or saved data and does not register a second media system.

| Method / catalog | Result |
| --- | --- |
| `Color(argb, fallback)` | Numeric `r,g,b,a`; invalid inputs use validated fallback or opaque white. |
| `Font(id)` | `path, state, gameFallback`; uses MenuStyle.Fonts. `readable` uses registered Alegreya Sans Medium on Western clients, the global game face on Korean/Chinese/Russian clients. Explicit registered choices use the shared resolver and its usability check; failed SetFont reverts to the game face. |
| `FontChoices(current)` | Existing widget `{id,label}` tuples, readable and game first, then existing registered/LSM catalog; missing choice remains marked. |
| `Fill(id, style, polarity, context)` | `path, state, builtinKey`; auto preserves preset/palette selection. Builtins use Effects.NativeTexture when present. Registered names go through MenuStyle.StatusBars. Missing choices fall back to the authored auto material with state `missing`. |
| `FillChoices(current)` | Auto, nine supplied builtin choices, then compatible shared statusbars, retaining an unavailable current name. |
| `Track(id)` / `TrackChoices(current)` | `path,state` / four supplied track tuples; missing track falls back to charcoal and remains marked. |
| `Palette(style, polarity)` / `PaletteChoices()` | Numeric `r,g,b,a` / fixed artistic and configured group/custom choices. |
| `Subscribe(fn)` | Delegates font and statusbar registration invalidation to existing shared infrastructure. Consumers subscribe once and invalidate their own visible previews. |
| `MEDIA`, `FILLS`, `TRACKS` | Runtime root and builtin key-to-relative-path catalogs for galleries. |

Catalogs and lookup methods expose enough information for Studio to render real
font and material samples. Catalog construction belongs to UI setup/invalidation,
not an animation loop. Native snapshots and saved names remain untouched when
media disappears. A missing font or statusbar can return when its provider loads;
the consumer invalidates the preview on the shared media notification. Existing
native rows retain the initializer's material until the supported reload path.
Explicit candidate fill lookup uses a temporary configuration copy with the candidate id, so a Minimal preset does not turn every texture gallery tile into Minimal; the original style is unchanged. Ordinary rendering uses its already-matching configuration. Explicit font selection cannot guarantee glyph coverage; non-Western readable
mode and native fallback must be checked in the actual locale.

## Skin and geometry contract

`Style(scope)`, `Layout(width,style)`, `Resolve(style,polarity,context)`,
`Create(parent,width,style,polarity,context)` and
`Apply(regions,width,style,polarity)` remain available on
`R.AuraweaveAppearance`. `TextStyle(style,region)` additionally exposes resolved
font, outline, alignment and colors for samples. Keys are `name`, `time`, `stacks`;
`duration` is accepted as an alias for `time` in TextStyle.

Returned regions remain `parent`, `bar`, `track`, `icon`, `name`, `time`, `stacks`,
`edges`, `geometry`; `paint` exposes resolved configuration channels and media paths, and `iconEdges` adds four reusable textures, and Effects may own
`fx`. Geometry retains `width`, `height`, `barX`, `barWidth`, `fontSize`, `zones`,
and adds `fontSizes={name,time,stacks}` plus `zones.border`. Zones expose
`x,y,w,h,shown`; the icon zone reflects its effective square geometry and centered
y, rather than always filling the row height. Context is explicit: the lead native initializer passes fifth argument `"native"`; omitted defaults to `"preview"` for existing preview/mover consumers. Regions preserve `context` and its derived `preview` boolean, with no object type inspection. The native caller discards every
region after binding; subsequent Apply is only for simulation.

Font and icon preferences are **requested** sizes. Effective dimensions fit the
known row and available slots without changing configuration. At 100px with all
parts enabled, a large icon is capped to reserve readable minimum text slots.
Duration and stacks reserve their minimum font widths before distributing extra
space, preventing mixed independent sizes from overflowing. Long names truncate;
center/right name alignment applies within the remaining name slot. Width 100
cannot display a whole long spell name alongside time, stacks and a large icon.
No text width, aura value, native visibility, fill width or layout is queried.

Create prepares one StatusBar, one track, one icon, four bar edges, four icon
edges and three font strings. Apply reuses all of these. The track stays at
BACKGROUND and typography at OVERLAY. Fill alpha is applied only through
`SetStatusBarColor` vertex alpha. The fill texture's own Alpha stays available
for Motion; `bar:SetAlpha` is never used to animate fill. Overall row opacity
intentionally affects the entire row.

Effects.Create is called after base construction only in preview context; Effects.Apply only after an existing preview fx object is present. Native context never calls either region-decoration method. Both contexts currently share the same composite base material; preview layers are additional known-sample decoration. Media uses D's exact
`Effects.NativeTexture(style,polarity,builtinKey)` interface for original
composites; a nil result retains the supplied base asset. Motion.BindNative is
called by the lead initializer after Appearance.Create and before duration binding.

## Rendering limits and verification

Live rich composition is precomposed into the actual StatusBar fill and therefore
uses native fill clipping. Live breathing is C's native shown-animation path.
Separate moving wisps/motes/shimmer, generic application/refresh/expiration cues
and flipbooks are simulated preview features until their exact native layering
and lifecycle path is qualified. They are not silently enabled on live rows.
External LSM fills preserve their chosen art and tint but do not acquire baked
Auraweave FX. Minimal deliberately omits rich baked FX. Decorative movement
never implies an independently estimated duration.

Unit/behavior checks run with the provided environment activation:

- Lua 5.1 syntax for Appearance.lua and Media.lua.
- E-owned `test_auraweave_appearance.lua`: 18,986 checks passed against these skin/media files and the lead's Config v2 dependency; tests remain E-owned.
- Actual shared skin and Media initialize both native groups in E's strict native-boundary fixture. This is offline binding evidence, not actual-client qualification.
- Strict temporary behavioral fixture: 23,040 style combinations across widths
  100/101/140/240/700, heights 14/18/32/48, shared and mixed independent font sizes,
  icon sides/sizes/gaps, and all visibility combinations. All slot bounds,
  separations and effective font bounds pass; Apply creates no additional region.
  Getter, updater, aura-data and timer APIs are rejected by this fixture.
- Actual D Effects/Media interoperability: 1,280 builtin/theme/scope/mask path resolutions all exist in D's runtime artwork tree; explicit gallery candidates and input immutability pass. This checks paths, not final installation or rendering.
- Targeted checks for ARGB conversion, independent tint/alpha, outlines/shadows,
  alignment, icon crop/size/frame, reverse fill, locale fallback, rejected fonts,
  missing media, registered statusbars and the exact Effects composite interface.

The temporary checker is development evidence in
`test-output/auraweave-appearance/check.lua`; E owns committed regression tests.
Full integrated tests and simulator captures belong to the lead/E checkpoint,
after the Config, Motion, Effects, preview and TOCs are integrated. Simulator
captures cannot establish actual font loading, compositing or native fill
clipping. Current-client screenshots, locale rendering, zero/full/reverse fill,
18px readability, EUI placement, combat lifecycle and actual diagnostics CPU/
memory remain pending owner-started native review.

This skin installs no timer, updater, hook, event, registry of native objects or
animation loop. No new production diagnostics scope is required for the
configuration-only skin; existing Native and Preview scopes and C's bounded
initialization counters cover consumers. The temporary fixture measures region
reuse, not native CPU or memory.
