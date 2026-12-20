# Auraweave development guide

Auraweave adds optional, compact target aura bars and a visual editor inside
TwichUI's existing Settings window. The owner observed initial native tracking
in the earlier prototype. The refinement still needs comprehensive native-client
and visual acceptance; source support and cloud tests do not establish those.
The owner's current in-game screenshot is missing and remains requested.

## Open Studio

Use `/tui auraweave` or `/tui auraweave preview`. Auraweave defaults off; opening
Studio does not enable it. The four pages share TwichUI's navigation, search,
fonts, controls and profile protections.

| Page | What you can edit |
| --- | --- |
| Design | A substantial simulated canvas, explicit All / Helpful / Harmful scope, material/font galleries and nine component inspectors. On wide layouts the inspector sits beside the canvas; narrower layouts place it below. |
| Auras | Helpful/harmful groups, ownership, timed/permanent policy, maximum original duration, independent limits and native sorting. Advanced exact spell-ID exclusions have native matching restrictions. |
| Position | Target-relative schematic, anchor choice, match width or custom width, growth, offsets and scale. The established mover is also available through `/tui auraweave move`. |
| Profiles | Living Ink, Static Spell Ink, Minimal and Fine Bronze appearance cards, plus module import/export with a review before applying. Whole-addon profiles remain in TwichUI's shared Profiles page. |

The nine Design inspectors are **Bars, Background, Fill, Icon, Name, Duration,
Stacks, Border and Motion**. Click the corresponding sample part or use the
full-size component buttons and keyboard alternatives. Hidden components remain
recoverable. Selection does not silently change editing scope. Helpful and
Harmful overrides inherit unspecified values from All.

The configuration contains **92 fields**, including filters and position, rather
than 92 simultaneously visible controls. Advanced and conditional controls appear
where relevant. Shared typography lives under Name; name, duration and stack
text can each use an independent style. See the
[customization inventory](auraweave-customization.md) for exact fields, bounds,
registered media, locale fallbacks and effective size limits.

Default styling uses 18px rows, 2px row spacing, a 4px group gap, a charcoal track
at 35% opacity, ivory text and no bar border. Fill and background opacity are
independent of foreground text. Colors are fixed artistic choices or configured
group/custom colors; Auraweave does not infer protected spell schools.

## Preview and gameplay have different jobs

Studio uses known simulated examples: Friendly, Enemy and Mixed, application,
refresh, stacks and expiration, play/pause/replay, scrubbing, actual size, fit
and zoom. Mixed examples form harmful then helpful bands in the selected growth
direction, with one configured group gap. The six-row sample limit is a preview
bound; native limits are independent and can reach twelve per group.

Preview and native display share material, geometry and typography definitions.
The full Living Ink preview also demonstrates intended movement beyond the
currently supported native composition. Its sample countdown is never a live
aura timer. Actual gameplay fill, text, stacks, filtering and sorting remain
owned by the public native aura container and button binders.

| Feature | Native gameplay implementation | Studio simulation |
| --- | --- | --- |
| Rich ink, material gradient and optional edge/wisp/mote detail | Precomposed pixels in the actual StatusBar fill; the engine clips the artwork with remaining fill. | Same base artwork and configured appearance. |
| Static | Static material, no decorative animation group. | Static material, no decorative updates. |
| Subtle / Enhanced | Native shown Alpha animation on the fill texture; Enhanced permits a stronger bounded breath. Text, icon and track remain independent. | Layered ink, motes and shimmer, with controlled intensity. |
| Moving wisps, motes, flipbooks and tip glints | Separate animated overlays are not enabled; active-fill and zero-fill behavior need a native probe. | Up to three reused decorative layers, clipped using known sample fractions. |
| Duration display | Native default, two units, whole seconds or decimal seconds through native formatter options. | Known sample formatting illustrates the choice; locale rendering needs client review. |
| Low-time duration color | Native remaining-duration linear color curve, base at the configured threshold and warning color at zero; default threshold three seconds. | Same linear RGBA blend from known sample remaining time. |
| Application, refresh, stacks and expiration flashes | No generic live flash is claimed. Native assignment is not a refresh signal; assignment color composition remains unqualified. | Enhanced lifecycle glints and a simulated expiring cue. |

These native capabilities are **source-supported, not client-qualified**. The
[motion research](auraweave-motion-research.md) explains the public APIs, exact
restrictions and further probe candidates. Optional motion/formatter/color
setup failures retain the working static/native-default path and report a
capability fallback through existing diagnostics.

Auraweave's own reduced-motion setting suppresses native decorative groups when
prepared. TwichUI's global Settings reduced-motion preference additionally
suppresses Studio decoration; it is not a live Auraweave motion switch. Static,
reduced motion and zero intensity create no native decorative groups. Duration
color remains a nonmoving information cue. A playing preview may still drain
its simulated countdown; pause freezes it and hiding removes its updater.

## When changes reach native bars

Studio updates immediately. Most appearance, typography, duration and motion
settings, and a changed resolved width, are captured when native pools are first
prepared. After that, the status reports **Saved · reload to apply live** when
those settings differ. Use `/reload`; disable/re-enable does not rebuild their
appearance. This preserves the native ownership boundary.

Supported filter, sort, limit, row/group spacing and placement changes use the
existing public runtime setters. Structural edits made in combat wait until
combat ends. Position or scale changes that alter resolved width can also need
reload. `/tui auraweave status` reports capability, anchor, pending work, reload
and fallback information without inspecting native aura state.

Harmful and helpful effects are sorted within their own bands. Only my auras
uses native `PLAYER` semantics, including pet/vehicle behavior. Timed-only caps
**original duration**, default 3600 seconds; turning it off admits permanent
effects without inventing countdowns. Advanced hidden-spell lists accept up to
twelve unique exact IDs per group. Native matching is conditional, particularly
helpful effects on hostile targets and harmful effects on friendly targets.
There is no include-only list or arbitrary per-spell priority control. See the
[per-spell findings](auraweave-motion-research.md#per-spell-candidate-filters-implemented-conditional-exclusions).

## Saved settings and sharing

Current configuration and module export use **schema 2**, with header
`TUI-AURAWEAVE:2`. Reads resolve defaults without writing saved data. Existing
version-1 settings keep their effective values and sparse scope overrides;
actual mutations stamp schema 2. A complete legacy version-1 import is validated
against its original contract and receives defaults for the added fields.
Current imports are validated before review/apply. Unsupported future schemas,
unknown/duplicate/invalid fields and executable data are rejected without
applying them. Saved colors use eight-digit **ARGB**, matching TwichUI pickers.

Appearance presets change appearance only, preserving filters and placement.
A complete module import includes those settings, so review its scope before
applying. Module exports omit the enable switch and transient preview state.
Undo/redo, reset and import review retain profile-generation and held/newer-profile
protections. No aura history, native regions or timing cache is saved.

Normal TwichUI profiles retain the complete Studio configuration. Whole-setup
sharing keeps Auraweave's original basic appearance/filter inventory within its
existing 1,000-value inspection limit. New Studio controls, group overrides,
placement and exact spell exclusions stay local to that channel. Use Auraweave's
module export to transfer the complete design; it includes all 92 fields and
sparse group overrides. Expanding the whole-setup payload to every new field
would reject otherwise valid unrelated settings as oversized.

## Artwork and verification

The runtime inventory is **84 TGA files**: the original nine fills and four
tracks, thirteen supplied FX masks, two supplied flipbooks and 56 derived
compositions covering seven themes and eight edge/wisp/mote combinations.
Original source bytes are retained. Each file's SHA-256, source identity,
dimensions and derivation recipe are recorded in the
[art manifest](../assets/auraweave/manifest.json); the
[provenance record](../assets/auraweave/PROVENANCE.md) explains ownership and
composition. No reference-image pixels, icons, fonts or external addon code
were copied into these additions. Spell examples use native game icons.

Start with the [refinement review packet](auraweave-refinement-review.md),
[verification workflow](testing.md), [test plan](auraweave-refinement-test-plan.md)
and [native checklist](auraweave-native-checklist.md). The lead supplies final
integrated reports and candidate identity; this guide does not certify an
unrun gate. The owner starts the opt-in development
[Test Lab review](testlab.md), following the native checklist, and approves
actual gameplay and visual quality separately.

Core configuration, media, appearance and native support load with TwichUI;
Settings is an existing load-on-demand companion whose editor frames are built
lazily. The 84 runtime TGAs ship with the addon. Docs, source-art provenance,
generators, tests, Test Lab and the reference kit are development/review material,
excluded by the existing packaging policy. See [release engineering](../RELEASING.md).

No protected aura/text/value/geometry readback, hidden aura polling, combat-log
reconstruction, private native hooks or EllesmereUI changes are used to create
this appearance. Native fonts/material rendering, zero-fill behavior, motion
lifecycle, combat, anchors and CPU/memory still need actual-client evidence.
The owner approves the candidate before release; this work authorizes no merge,
tag or publication.
