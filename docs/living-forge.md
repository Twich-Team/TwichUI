# The Living Forge (2.8)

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
| Effects | `experience/Effects.lua` | `Travel(spec)`, `Highlight(place, color)`, `CancelAll`, `Stats` |
| Heating border (design element, candidate) | `design/Illumination.lua` | `C.Illumination(frame, face, options)`, `C.TrimArt(kind, weight)` |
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

- **Design Studio**, `/tui dev design`, page **Living Forge**: Borders (thickness against heat, at bar size), States,
  Movement, Surroundings, Sound, Presets, Travelling. The Developer Lab holds no design samples.
- Settings Center, **Appearance > Living Forge** (preset, reduced motion, light, particles, sounds, context).
- Settings Center, **Action Bars**: Border thickness, Heating border, Heat, Living fade, resting opacity, ready sound.
- Simulator: `DEVLAB_EXTRA=TwichUI_TestLab DEVLAB_RUN='...DesignStudio.Page("Living Forge")' bash tools/simlab/devlab.sh
  studio:scenarios`; `bash tools/simlab/actionbars.sh play perf` (set `SIMLAB_RUN` to a folder inside the lab to get
  the screenshot).
- Observatory: **Diagnostic** or **Deep** recordings include the `experience.*` gauges; Passive does not.

## Heating borders

The border of a button is the metal itself heating: steel, then red hot under the pointer and on a press, blue hot
while checked, gold when a cooldown ends; it cools more slowly than it heats. **Border thickness** is Slim (the 2.7
trim), Forged (1.5x, default) or Heavy (2x); **Heat** is Forged steel (default), Deep ember or White hot. The thicker
trims and the heat layers are generated from the approved trim art (`tools/make_living_forge_art.py`); the originals
are unchanged. All of it awaits the owner's approval.

In game, please judge: border thickness; which heat; whether blue hot reads as checked rather than available; ready and proc feedback in a busy fight; Sanctuary dimming in a city; Living fade leaving and re-entering
combat; the three presets; reduced motion; a `/reload` in combat.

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

The thicker trims and heat layers (`media/design-v1/Light/`) are generated stand-ins. If the direction is approved,
painted art can replace them:

- **Thicker trims:** the three button trims and the active trim, 64x64, with the metal band about 6 px (Forged) painted
  natively rather than stretched.
- **Heat:** 64x64 white on transparent, the trim's shape with forge scale and hammer marks showing as cooler patches.
- **Mote:** 32x32 ember with a soft halo, for travelling effects.

Sound prompts (ElevenLabs sound effects; mono, dry, no music, no voice):

- Ready: "a single small bronze chime struck once, warm, muted, 0.4 seconds".
- Proc: "a short rising shimmer of struck metal with a soft ember crackle, 0.5 seconds".
- Warning: "two low muted iron taps, serious, 0.4 seconds".
- Reward: "a few old coins settling into a leather pouch, soft, 0.7 seconds".
