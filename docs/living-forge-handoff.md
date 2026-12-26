# Living Forge: handoff for the artwork

## What there is

- Every effect and its art: [effects](living-forge-effects.md), [art to draw](living-forge-assets.md). Both are written
  from the code by `lua5.1 tools/living_forge_catalog.lua`.
- The effect pictures are the owner's candidates, not yet approved in game. The button trims are final.

## Using the studio

`/tui dev design` > **Living Forge**.

| Tab | For |
| --- | --- |
| Stage | the demonstrations in a scene: play, pause, loop, speed, intensity, duration, scale, color, light or dark |
| Layers | one effect taken apart: switch a layer off, put other art in a layer, read its cost, export it as text |
| Glows, States, Movement | button highlights, the trim's light states, easing and timing |
| Places, Sound, Presets | how bars fade by place (simulated), sound gaps, the three presets and reduced motion |

Simulator pictures of both are in the project files under `living-forge/review/` (`studio-stage.png`,
`studio-layers-tab.png`).

Nothing on these tabs is saved; Reset to shipped on the Layers tab, or leaving the page, drops it.

## Putting new art in

The steps are at the end of [art to draw](living-forge-assets.md). One entry in `experience/Assets.lua` per picture; no
recipe changes. A sheet (several frames in one picture) animates on its own.

## Measured

Offline (`lua5.1 tools/living_forge_stress.lua`, plain Lua 5.1 on a cloud machine, stand-in textures). This is the
engine's own Lua work, not frame time, and there is no 2.7 figure for it because 2.7 had no effect engine.

| Load | Preset | Held back | Most textures | Mean ms a frame | Worst ms |
| --- | --- | --- | --- | --- | --- |
| 20 at once | Refined | 14 | 35 | 0.014 | 0.06 |
| 50 at once | Refined | 40 | 47 | 0.023 | 0.13 |
| 20 at once | Cinematic | 11 | 80 | 0.040 | 0.13 |
| 50 at once | Cinematic | 37 | 92 | 0.043 | 0.12 |
| 10 a second for a minute, cancelled every 1.5 s | Cinematic | 220 of 600 | 76 | 0.058 | 0.68 |

Nothing was left in use after any of them. Lua memory held at 359 KB over 10,000 plays with cancels and preset changes.
The pool made 92 of its 96 textures and refused none.

In game: `/tui dev obs start diagnostic`, press **Stress: ten at once** on the Stage a few times, `/tui dev obs stop`.
The `experience.*` rows (textures in use and at most, particles, held back, refused at the pool's limit, cancelled) and
the `experience.motion` cost are in the report.

## Limits

- The client plays a sound file and nothing more: no per-sound volume or mixing.
- No shaders and no real rotation in depth: a coin flips by squashing its width until it has a sheet of frames.
- Texture masks are wired (`mask = file` on an asset) but no shipped asset uses one, and none has been seen in game.
- A moving destination is followed while its frame is visible; if it goes away the effect finishes where it last was.
- The Layers tab turns layers on and off and swaps art. It does not edit timings; that is a recipe's text.

## Still needs the real game

Appearance of everything, sheet animation and masks, the frame cost above, the sounds, and fading in a city, a dungeon,
a vehicle and after a fight.
