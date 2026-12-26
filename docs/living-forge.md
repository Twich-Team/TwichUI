# The Living Forge (2.8)

Artwork and measurements: [handoff](living-forge-handoff.md).

One shared layer for motion, light, context, sound, anchors and effects. The 2.7 action bars are its first consumer.
Built and checked offline and in the simulator. **Nothing has been played in the game, and no look or sound is
approved yet.**

## Where things are

| Part | File | Use |
| --- | --- | --- |
| Preferences and presets | `experience/Config.lua` | `R.Experience.Get/Set`, `Resolve(module)`, `OnChange` |
| Presentation events | `experience/Events.lua` | `R.Experience.Events.On/Off/Emit` (names and payloads are a fixed list) |
| Motion | `experience/Motion.lua` | `Play(owner, channel, spec)`, `Sequence`, `Cancel`, `Finish` |
| Context | `experience/Context.lua` | `Listen(owner, fn)`, `State`, `Facts`, `Resolve(facts)` |
| Presence (opacity) | `experience/Presence.lua` | `Alpha(policy, live)` |
| Audio | `experience/Audio.lua` | `Play(category, sound, module)` |
| Visual anchors | `experience/Anchors.lua` | `Register`, `Resolve(id)`, `First({ids})`, `Release(owner)` |
| Effects (pool) | `experience/Effects.lua` | `Cancel`, `CancelAll`, `Stats` |
| Recipes | `experience/Recipes.lua` | `Define`, `Play`, `Sequence`, `Highlight`, `CancelOwner`, `Export` ([list](living-forge-effects.md)) |
| Art | `experience/Assets.lua` | `Define`, `Get` ([list](living-forge-assets.md)) |
| Glowing border (design element) | `design/Illumination.lua` | `C.Illumination(frame, face, options)` |
| Action bar adapter | `actionbars/Light.lua` | hover, press, checked, ready, anchors |
| Observatory gauges | `experience/Observe.lua` | `experience.*` gauges |

Paths are under `!!!TwichUI/`. Each file's header states its contract.

## Rules that hold everywhere

- **Precedence**, weakest first: preset, the player's global choices, a module's switches, context, accessibility.
  Reduced motion and "no decorative effects" always win.
- **One tween per owner and channel.** A new one replaces it unless it ranks lower (decorative, environment,
  interaction, functional, warning). One `OnUpdate`, and only while something moves.
- **Effects are decorative.** Nothing the player needs is drawn by them. They are pooled (96 textures at most), capped
  by the preset, click-through, on TwichUI's own layer, and cancelled when a preference changes.
- **Sound** is on or off per category (the client has no per-sound volume). Categories have gaps and ranks. Quiet
  moments silence them. Competitive keeps only proc, warning and notification.
- **Events describe, they do not prove.** `interaction.pressed` is a press, never a successful cast.
- **Safety.** Opacity and textures only; no attribute, position, size or visibility change from context. No restricted
  value is read or guessed. A fact the game has not given is unknown.

| | Competitive | Refined (default) | Cinematic |
| --- | --- | --- | --- |
| Time | 0.6x | 1x | 1.25x |
| Illumination | 75% | 100% | 120% |
| Decorative effects, particles | none, 0 | 24, 24 | 48, 64 |
| Travelling effects, loops | 0, 1 | 4, 6 | 8, 12 |
| Sounds | essential | standard | rich |

## Context and resting bars

States: Sanctuary (resting), Adventure, Delve (dungeon, raid or other instance), Battle. Entering combat counts at once;
leaving it waits 2 s and a new place 0.5 s. A bar set to fade as **Living** reads ordinary reminder conditions in order:
combat or instance shows it whole, resting gives the quiet opacity, exploring sits between (main bar stays whole). A
target, the pointer or a held key also shows it whole. Living fade is opt-in; the default is unchanged (never).

## Using it from a later module

1. Register anchors on start, `Release(owner)` on stop.
2. Emit events for what happened; do not call another module to draw.
3. Ease with `Motion.Play`; use `rank`, and `moves = true` for anything that travels.
4. Light with `C.Illumination`. Do not ease a whole screen of components at once: change the material in one step.
5. Read `Resolve(module)` for what is allowed, and re-read it in `OnChange`.

## Reviewing it

- **Design Studio**, `/tui dev design`, page **Living Forge**: Highlights, States, Movement, Surroundings, Sound,
  Presets; the Stage tab comes first. The Developer Lab holds no design samples.
- Settings Center, **Appearance > Living Forge** (preset, reduced motion, light, particles, sounds, context).
- Settings Center, **Action Bars**: Glowing border, Living fade, resting opacity, ready sound.
- Simulator: set `DEVLAB_EXTRA=TwichUI_TestLab` and open the page from `DEVLAB_RUN` with `tools/simlab/devlab.sh`;
  `bash tools/simlab/actionbars.sh play perf` (set `SIMLAB_RUN` to a folder inside the lab to get the screenshot).
- Observatory: **Diagnostic** or **Deep** recordings include the `experience.*` gauges; Passive does not.

## Glowing borders

The owner chose "aged bronze to champagne" from pictures (2026-12-25), after rejecting a lit rim laid over the metal's
edge as a direction and a thick, saturated heating border. The button's own trim changes color: the same art, shape and
thickness, recolored (`media/design-v1/Light/glow_<trim>_<tone>.tga`) and crossfaded in. Warm under the pointer,
brighter on a press and when a cooldown ends, muted Forged Blue while checked. Procs and Action Bar Glows keep their
existing styles. Not yet approved in game.

The slim trim proved too thin to see the change at real size (about 2 px of metal on a 39 px button). **Settings >
Action Bars > Border thickness** offers Slim (the approved trim), Medium (default, 1.35 times as wide) and Broad (1.7).
Stretching the slim art only widened the clear part that shows the dark bed, so Medium and Broad are their own pictures
(`trim_<trim>_m|_b.tga`, glow pictures to match): the trim's own metal, bevelled and grained across the whole width,
with a hairline against the icon. The choice switches live, and the Design Studio's Highlights page shows the three.

### Cold on cooldown

Asked for by the owner (2026-12-25). **Settings > Action Bars > Cold on cooldown** (on by default): while a spell's own
cooldown runs the metal goes cold and dark, over the last 2.5 s it warms back, and it flashes once when ready. The
global cooldown is left out (`isActive` and `isOnGCD`, which the game keeps readable). The time left is hidden in a
fight, so it is never read: `C_ActionBar.GetActionCooldownDuration` gives a duration object, a curve turns it into an
opacity, and that goes straight to the warm trim's `SetAlpha` (`AllowedWhenTainted` in the API documentation). The
warm-up is **not yet seen in game**; if the client refuses, the metal stays cold until ready. A tick ten times a second
runs only while something is cooling. After a page change at rest, a button already cooling turns cold at the next
cooldown event.

### Recipes, ready accents and the Stage

`experience/Recipes.lua` composes effects from layers of pooled sprites on one tween: `F.Define(id, recipe)` and
`F.Play(id, opts)` with start, life, path (stay, perimeter, burst, rise, travel), size, fade, spin, flip and trail per
layer; `chain` carries a travelling recipe to the next anchor, a `key` lets a new one interrupt the old, `F.Pause`,
`F.Rate` and `F.Cancel` control one. Particle counts thin out to stay inside the preset's number, reduced motion drops
every layer that moves, and Competitive throws no particles.

| Level asked for | How it is done |
| --- | --- |
| One component | the glowing border (`design/Illumination.lua`) and Motion tweens |
| Composed, layered | a recipe's layers, side by side or delayed, with callbacks |
| Travelling between components | travel paths between Visual Anchors, arrival callback, chaining |

**Settings > Action Bars > Ready accent** plays `ready.flare`, `ready.sparks` or `ready.mist` around a button as its
cooldown ends (default: just the flash). **Design Studio > Living Forge > Stage** (the first tab; Glows, States, Movement, Places, Sound and Presets follow) plays these and the coin, holy orb,
ability, progression and surroundings demonstrations with play, pause, restart, loop, speed, intensity, duration,
scale, color, background, export and a live count of sprites and budget refusals.

The effect pictures are the owner's art (status `candidate` until approved in game): originals in
`assets/originals/!!!TwichUI/media/living-forge/`, cut to size by `tools/make_drop_art.py`.

Measured offline (plain Lua on the cloud machine, twenty recipes asked for at once): Refined played 2 (27 sprites,
0.025 ms mean and 0.11 ms worst frame of engine work), Cinematic 5 (71 sprites, 0.058 and 0.12 ms), Competitive none;
nothing was left in use. These are not game frame times. For real ones, record with `/tui dev obs start diagnostic`
while the Stage's stress button runs: the `experience.*` gauges and `experience.motion` cost are in the report.

Fading: a bar set to dim "out of combat" now waits after a fight as long as it waits after the pointer leaves
("Waits before dimming"), and a new fight cancels the wait. A living bar stays whole while it shows a vehicle's or an
override's actions.

In game, please judge: how warm the trim gets on hover, press and checked; whether Forged Blue reads as selected rather than
available; ready and proc feedback in a busy fight; Sanctuary dimming in a city; Living fade leaving and re-entering
combat; the three presets; reduced motion; a `/reload` in combat.

### Spellcraft Elemental Release

The eight existing assignments use the same public IDs, names and trigger choices. Two soft lights briefly illuminate different sections of the socket. Independent motes leave the top, side or bottom lip, keeping the center and the default right-side text clear. The [effect catalog](living-forge-effects.md) lists each recipe's layers and Refined duration. See the [native review procedure](design-system/native-review.md#elemental-release) for the comparison and evidence requirements.

| Responsibility | Code path |
| --- | --- |
| Identity and eligibility | `actionbars/Registry.lua` supplies `Slot`, `DirectSpell` and `Refreshed`. `SpellcraftConfig.lua` reads sparse profile assignments. `Imbuement.lua` checks the visible button, direct spell, selected trigger, effective alpha, intensity and illumination. |
| Verified transitions | `actionbars/Effects.lua` uses `Glow` and `Light` on native overlay edges, `OnCooldowns` and `OnSwept` for confirmed own completions, and `UpdateCharge` with `ChargeEmbers.Observe` for readable increases on the same spell, slot and capacity. A press only invokes tactile feedback. Unknown state or a covering GCD cannot prove completion. |
| Functional feedback | `actionbars/Light.lua` registers stable button anchors in `Hook`, emits presentation events in `Press`, `Ready` and `Proc`, and keeps the native duration swipe or whole-rim fallback in `Cooling`. Charge pips and the native count are independent. No secure attributes, bindings, layouts or presence rules change. |
| Assets and recipes | `experience/Spellcraft.lua` registers 14 tintable straight-alpha textures through `Assets.Define` and eight candidate recipes through `Effects.Define`. The supplied filenames map to `spellcraft.effects.<stem>`. All 14 are used. Original double-size PNGs mirror the runtime directory under `assets/originals/`. Existing Living Forge art remains available to its consumers. Only Test Lab keeps the old accent textures and reference recipes from `2b6dab761811`. |
| Playback and ownership | `Imbuement.Cue` uses one live handle per button. Duplicate notifications share that burst until completion. `Preview` uses a separate, temporary anchor per owner. `experience/Recipes.lua` resolves art and anchors, calls `Effects.Take`, and draws every layer through one decorative `Motion.Play` on the handle's recipe channel. `Effects.lua` owns both click-through layers, the common pool, reset and recycling. A held preview uses the same Draw function without a running tween. |
| Cleanup | `Effects.Reset` handles hide, content changes and teardown. Bar refresh, position changes, registry invalidation, restriction transitions and settings changes cancel affected handles. Completion and cancellation release live references. `StopPreview` unregisters the anchor and cancels its handle on hide, replacement or reset. The gallery replay control uses the existing `Motion.Clock` only while looping. `experience/Motion.lua` owns the single active driver, timing, easing and rank replacement. `experience/Config.lua` resolves preset and module limits. `Effects.CancelAll` clears the shared pool on policy changes. |
| Preview and observation | `TwichUI_Settings/center/SpellcraftWorkshop.lua` and `TwichUI_TestLab/SpellcraftEffectsReview.lua` call the same preview function on isolated `ActionBarLook.Sample` cells. `SpellcraftProbe.lua` watches ready and proc presentation events for the selected button, checks the active keyed recipe at ready, and unsubscribes on stop. A proc event alone establishes only the native proc state. `experience/Observe.lua` exposes shared gauges. The Observatory measures `actionbars.imbuement` setup separately from `experience.motion` updates. |

**Mapping from the supplied design.** The recipes use seconds, upward-positive offsets, radians, shared sinusoidal or fast-decay fades, and small eased arcs for pollen and orbiting glints. The first two layers stretch the existing feathered bloom along the lip. Reduced motion keeps only those fixed light changes for up to 120 ms. The first native pass washed out several schools against ivory. The revised recipes use BLEND for every corner bloom and for the Holy, Frost and Nature mist, along with the flame plume, flecks and pollen. Holy uses the warmer gold from its dust palette under an additive ivory glint. Small highlights remain additive. The 46% review pose samples all schools at the same fraction of their lifetime. Animated arcs have the engine's normal variation. Held samples use the shared deterministic seed values.

**Anchor mapping.** `ActionBarLight.Hook` and `Spellcraft.Preview` both register the center. `experience/Anchors.lua` converts the frame center and width to UIParent units. In `experience/Recipes.lua`, `Draw` applies each sprite’s own path and interpolated offsets in those units. The previous recipes placed most origins at (−0.475, +0.475). The shared transformation preserved that concentration. The spatial revision keeps the mapping intact. Holy rises from a broad crown, Shadow separates two wisps, Fire fans sparks from the top and side, and Frost splits above and below. Nature drifts upward from the side, Arcane follows offset arcs, Blood pulses across opposite edges and Poison falls from two heights.

**State priority.** The same `Experience.Resolve("actionbars")` illumination setting controls the release and the underlying material. The established `ActionBarLight.Cooling` and native proc glow retain ownership of their layers. A new own cooldown or proc cancels an existing decorative burst. When either state is present, a verified cue can play the moving layers at half alpha with both rim lights omitted through `Effects.Play` options. Reduced motion then leaves no decorative layers. Studio and Workshop also omit the washes over their staged cooldown or glow. No socket texture, protected action or duration object is modified by the recipes.

**Budget.** A full Refined set uses 8 effects, 55 pooled textures and 22 particles out of 24 effects, 96 textures and 24 particles. The shared allocator now caps the rounded contribution of each particle layer by the remaining allowance. Competitive suppresses decoration. Zero intensity prevents allocation. The original timing, texture pool, cancellation callbacks and preset limits remain in force. Native contrast, adjacency with custom text placement, live secure behavior and motion quality require owner and overseer review before merge.

## Measurements

Simulator Lua on a cloud machine, 133 buttons. These compare 2.7 with 2.8 under the same conditions. They are **not**
game frame times, and runs on the same code vary by up to about 50% on the heavier rows.

| Operation | 2.7 | 2.8 |
| --- | --- | --- |
| Cooldown event | 0.061 ms, 3.85 KB | 0.070 ms, 3.85 KB |
| Press | 0.009 ms, 0.04 KB | 0.041 ms, 0.74 KB |
| Pointer in and out | 0.41 ms, 15.1 KB | 0.47 ms, 15.7 KB |
| Proc on and off | 0.27 ms | 0.24 ms |
| Page change | 4.5 ms | 4.6 ms |
| Every bar laid out | 56 ms | 42 to 57 ms |
| Context change, every bar | (new) | 0.22 ms, 1.2 KB |
| Motion step, one button lighting (in and out) | (new) | 0.65 ms |
| Motion step, stress: 140 borders at once | (new) | 1.5 ms |
| Same, first time ever (makes the textures) | (new) | 82 to 129 ms |
| Tweens left running afterwards | (new) | 0 |

The stress row does not happen in normal play: a fight changes the metal's tint without lighting any rim. No budgets
are set from these numbers; set them from a real Observatory capture.

## Not done or limited

- No new sound files. Ready sound is off by default.
- Peril is a gallery preview only; no fact triggers it.
- No editor for custom visibility rules; bars choose a fade mode and a quiet opacity.
- Experience preferences are saved per profile but are not in the sharing formats.
- Travelling and highlight effects have gallery fixtures only; no gameplay feature sends one yet (that is 2.19 and 2.12).
- Rotation, ripple and texture reveal have no primitive of their own.
- Retail test builds have no reminder conditions, so Living bars stay whole there.

## Artwork and sound requests

The recolored trims are generated from the approved trim art. If painted versions are wanted, they need the same
64x64 shape per trim: champagne, bright champagne, Forged Blue, jade and ember. Also a 32x32 ember mote with a soft
halo for travelling effects.

Sound prompts (ElevenLabs sound effects; mono, dry, no music, no voice):

- Ready: "a single small bronze chime struck once, warm, muted, 0.4 seconds".
- Proc: "a short rising shimmer of struck metal with a soft ember crackle, 0.5 seconds".
- Warning: "two low muted iron taps, serious, 0.4 seconds".
- Reward: "a few old coins settling into a leather pouch, soft, 0.7 seconds".
