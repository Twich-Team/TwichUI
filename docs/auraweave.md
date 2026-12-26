# Auraweave development guide

Auraweave adds optional target and player aura bars. For the current tabs, native review steps and appearance controls, see the [Living Interface guide](living-interface-qualification.md#painted-bars).

Open `/tui auraweave` and select **Appearance → Bar fill → Painted edge**. Living Edge is the default on painted bars. Contained Energy and Ethereal are also available. Older profiles that use a legacy fill can opt in by selecting **Follow appearance** for the fill texture and **By spell and aura type** for the painted material. Explicit spell overrides still take priority.

The sections below describe the earlier settings layout and Living Ink renderer.

## Settings (2.6)

Open `/tui auraweave`, or Combat > Auraweave. It is one Settings Center page with five tabs. The 2.5 workspace,
shared Canvas and standard rows replace the earlier four-page Studio, which was removed. Where the rest of this
guide says "Studio", read it as these settings; its playback, scrub and zoom controls no longer exist.

| Tab | What you can do |
| --- | --- |
| Overview | Enable, live status, which style you are editing (all, helpful or harmful bars), presets |
| Design | The shared Canvas: click a part of the sample bars to edit it; show or hide icon, name, time and stacks |
| Effects | Which effects show, limits, order, hidden spell IDs |
| Player bar | Turn the bars above your frame on, add an effect (search, drag, or pick one on you now), remove with × or right-click, bring a removed one back |
| Position | Attach point, width, growth, offsets, scale, and the on-screen mover |

Settings rows live in `TwichUI_Settings/pages/Auraweave.lua`; the workspace and canvas adapter are in
`TwichUI_Settings/center/Auraweave.lua`. The page's Share button sends Auraweave to another player. Auraweave has
no user-written conditions, so it does not use the rule builder.

## Preview and gameplay have different jobs

Studio uses known simulated examples: Friendly, Enemy and Mixed, application,
refresh, stacks and expiration, play/pause/replay, scrubbing, actual size, fit
and zoom. Mixed examples form harmful then helpful bands in the selected growth
direction, with one configured group gap. The six-row sample limit is a preview
bound; native limits are independent and can reach twelve per group.

The preview and the live bars build the same Living Ink layers and animation groups
(`!!!TwichUI/auraweave/Effects.lua`). Layers are anchored to the bar's fill texture when built, so the game moves them
with the fill and nothing reads a value back. The preview's countdown is a sample; gameplay fill, text, stacks,
filtering and sorting remain owned by the native aura container.

| Layer | Live bars |
| --- | --- |
| Glowing body, bright along the bottom | A texture cut to the fill by a soft mask anchored to the fill's edge. |
| Dark backing behind the glow | Its own layer under the same mask; **Fill background** sets its opacity and color. |
| Two sets of filaments drifting opposite ways, two depths of motes | Additive textures under the same mask; native shown-animation translation. |
| Under-glow spilling below the bar | Additive, pulsing. |
| Light at the moving edge and sparks shed from it | Anchored to the fill texture's edge, not masked, so they spill past the bar. |
| Flash when applied | Native assigned animation. It also plays when the button is given another aura, such as on a target change. |
| Warm glow near the end | A native pandemic region: the game shows it in the refresh window (about the last 30%). |
| Text background | A soft plate behind each piece of text. Plates follow the words. A long name is cut at the time while its plate is on, and centred or right-aligned names keep a slot-wide plate. |
| Expired | The native button is removed; nothing remains. |

Effects are purple (harmful) or green (helpful), except the spells listed in `SPELL_COLORS` in
`!!!TwichUI/auraweave/Media.lua`: Holy Fire, Immolate and Flame Shock are orange, Serpent Sting and Insect Swarm are
green, and Power Word: Shield is gold. Live bars do this with one extra native group per color, filtered by spell ID;
the game applies it to debuffs on enemies and buffs on friends, and elsewhere the aura shows in the plain group. A
color the player chose, a single fill color, the Minimal look or turning off **Color by spell** removes the extra
groups. Each color group has its own limit and sort order, so bars of one kind are grouped by color.
These are **source-supported, not client-qualified**: clipping, anchoring to the fill, motion and the ending glow
need a check on a live Forever client. The [motion research](auraweave-motion-research.md) explains the public APIs
and restrictions. A layer or binder that fails leaves the still bar and reports through diagnostics.

Auraweave's own reduced-motion setting suppresses native decorative groups when
prepared. TwichUI's global Settings reduced-motion preference additionally
suppresses Studio decoration; it is not a live Auraweave motion switch. Static,
reduced motion and zero intensity create no native decorative groups. Duration
color remains a nonmoving information cue. A playing preview may still drain
its simulated countdown; pause freezes it and hiding removes its updater.

## When changes reach native bars

Style changes reach live bars on their own, without a reload. A live button takes its look once, while the game
creates it, so Auraweave switches the old container off and builds a new one about half a second after the last
edit. In combat the change waits until combat ends. Frames cannot be destroyed in this client, so each new look keeps
a little memory until the next `/reload`. Going back to a look already used that session reuses its bars.

Filter, sort, limit, spacing and placement changes use the public runtime setters on the current container.
`/tui auraweave status` reports capability, anchor, pending work and fallback information without inspecting native aura state.

Harmful and helpful effects are sorted within their own bands. Only my auras
uses native `PLAYER` semantics, including pet/vehicle behavior. Timed-only caps
**original duration**, default 3600 seconds; turning it off admits permanent
effects without inventing countdowns. Advanced hidden-spell lists accept up to
twelve unique exact IDs per group. Native matching is conditional, particularly
helpful effects on hostile targets and harmful effects on friendly targets.
There is no include-only list or arbitrary per-spell priority control. See the
[per-spell findings](auraweave-motion-research.md#per-spell-candidate-filters-implemented-conditional-exclusions).

## Saved settings and sharing

Current configuration uses **schema 2**. Reads resolve defaults without writing saved data. Existing
version-1 settings keep their effective values and sparse scope overrides;
actual mutations stamp schema 2. Unsupported future schemas are held rather than
overwritten. Saved colors use eight-digit **ARGB**, matching TwichUI pickers.

Appearance presets change appearance only, preserving filters and placement.
Undo/redo and reset retain profile-generation and held/newer-profile
protections. No aura history, native regions or timing cache is saved.

Normal TwichUI profiles retain the complete Studio configuration. Whole-setup
sharing (2.6) sends it too: the original basic inventory in the `auraweave`
group, the other Studio fields, hidden auras, spell colors and player bar
settings in `auraweaveStudio`, and buff, debuff and player bar overrides in
`auraweaveLooks` (merged). Placement and scale stay local. TwichUI 2.5 receives
only the groups it knows. See `twichui-sharing.md`.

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

## Default ignores

`auraweave/Ignores.lua` lists long, out-of-combat buffs left off helpful bars (class buffs by class, food and drink buffs,
flasks, elixirs and potions, scrolls, world buffs, mounts), with IDs from client build 1.60.1.71427. The player
turns a group back on under Effects; `defaultsShown` saves those choices. The game applies spell exclusions
only where it allows identity filtering, such as buffs on friendly players.

## Spell colors

`customSpells` holds up to 8 spells with their own theme or color (Spell colors tab: drag from the spellbook
or search). Each gets its own native aura group, matched by spell ID; spellbook ranks with the same name join
at build time. A colored spell shows even if a default ignore covers it; the player's hidden IDs still win.

## Player bars

An optional second set above the player frame (`playerEnabled`, off by default), a second instance of the same
native and position code for unit `player`, on EllesmereUIUnitFrames_Player or PlayerFrame. It has its own
filters, limits and placement, shares hidden spells, default ignores and spell colors, and draws the target
bars' style unless the "Player bars" style scope changes something.

## Finishing flash

`endFlash` (on by default). Addons are not told when a live aura ends and the button hides at once, so the
flare is anchored to the bar's draining edge and masked to the empty end: it shows only in the last few
percent of the duration, and never on a dispel or target change. It is hidden with motion off.

## Effects on the player bar

The player bar has two lists of its own, `playerAddedSpells` and `playerRemovedSpells`; the target bars' lists are
not touched. An added buff passes every filter and ignore list and gets its own group. A removed one never shows.
Choosing by spell works for buffs on you only: the game does not let addons filter debuffs on you by name. On the
Design tab with "Player bars" chosen, right-clicking a sample bar offers to remove that effect.
