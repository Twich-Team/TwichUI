# Living Forge effects

Written by `lua5.1 tools/living_forge_catalog.lua`; do not edit by hand.

Play one with `R.Experience.Effects.Play(id, opts)`; chain them with `F.Sequence`. Never draw a copy of one.
`candidate` = offered to players, waiting on the owner's approval of its look; `experimental` = Design Studio only.
Nothing is `approved` while its art is provisional.

Every recipe takes `color, scale, intensity, duration, alpha, unit, key, owner, module, without, art, silent`;
a travelling one takes `from, to, fallback, chain, follow` too, the others `at`.

Accessibility and presets, for every recipe: reduced motion leaves out layers that move and all particles;
Competitive and "decorative effects off" play none (a travelling one still lights its destination where the
preset lights anything, and calls `onArrive`); the preset caps effects, particles and travellers at once.

| Id | Name | Status | What it is | Sprites (particles) | Seconds | Art | Sound cues |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `highlight` | Highlight | experimental | one soft light on a place | 1 (0) | 0.45 | glow | none |
| `spark` | Travelling spark | experimental | a spark and its trail between two anchors | 6 (5) | 1.15 | ember, glow | none |
| `ready.flare` | Flare of light | candidate | two rings and a light as a button comes ready | 3 (0) | 0.48 | ring, glow | none |
| `ready.sparks` | Forge sparks | candidate | sparks off a button as it comes ready | 11 (10) | 0.71 | ember, ring | none |
| `ready.mist` | Cooling steam | candidate | steam lifting from a button as it comes ready | 4 (4) | 1.22 | smoke | none |
| `ability` | Ability: forge burst | experimental | light, ring, a sweep of the border, then sparks | 19 (17) | 1.14 | glow, ring, ember | none |
| `coins` | Flying coins | experimental | coins flip from a source to the gold display | 15 (14) | 1.45 | coin, ember, glow | confirm at arrive |
| `orb` | Holy orb | experimental | an orb crosses between anchors and bursts where it lands | 11 (9) | 1.34 | orb, ember, ring, glow | none |
| `progress` | Progression energy | experimental | a stream of embers into a progress bar | 15 (14) | 1.50 | ember, glow | none |

Particle emitters a layer can take with `use`: `spark.burst`, `steam.rise`, `trail.follow`.
