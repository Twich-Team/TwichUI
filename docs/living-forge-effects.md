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
| `databars.awakening` | Forged Awakening | candidate | Paired shoulder light and an inward seam reveal on a wide instrument surface | 8 (0) | 0.85 | databars.awakening.kindle_point, databars.awakening.rim_sweep_gradient, databars.awakening.reveal_veil, databars.awakening.filament_long, databars.awakening.micro_glint | none |
| `databars.obsidian.awakening2` | Forged Awakening II | candidate | Paired pulses travel through the recessed Obsidian Forge channels | 6 (0) | 0.85 | databars.obsidian.shoulder_left_pulse_100, databars.obsidian.shoulder_left_pulse_170, databars.obsidian.shoulder_left_pulse_230, databars.obsidian.shoulder_left_pulse_290, databars.obsidian.shoulder_left_pulse_345, databars.obsidian.shoulder_left_pulse_560, databars.obsidian.shoulder_left_pulse_680, databars.obsidian.center_pulse_170, databars.obsidian.center_pulse_230, databars.obsidian.center_pulse_290, databars.obsidian.center_pulse_345, databars.obsidian.center_pulse_420, databars.obsidian.center_pulse_560, databars.obsidian.center_pulse_680, databars.obsidian.shoulder_right_pulse_100, databars.obsidian.shoulder_right_pulse_170, databars.obsidian.shoulder_right_pulse_230, databars.obsidian.shoulder_right_pulse_290, databars.obsidian.shoulder_right_pulse_345, databars.obsidian.shoulder_right_pulse_560, databars.obsidian.shoulder_right_pulse_680 | none |
| `spellcraft.holy` | Holy Filament | candidate | An ivory glint releases rising gold dust | 7 (3) | 0.62 | spellcraft.effects.corner_bloom, spellcraft.effects.micro_glint, spellcraft.effects.mist_cloud, spellcraft.effects.light_dust | none |
| `spellcraft.shadow` | Shadow Wisp | candidate | Two violet wisps drift apart at different speeds | 7 (2) | 0.78 | spellcraft.effects.corner_bloom, spellcraft.effects.smoke_wisp_a, spellcraft.effects.smoke_wisp_b, spellcraft.effects.mist_cloud, spellcraft.effects.light_dust | none |
| `spellcraft.fire` | Ember Burst | candidate | A hot jet scatters embers above a cooling orange plume | 7 (3) | 0.50 | spellcraft.effects.corner_bloom, spellcraft.effects.flame_plume, spellcraft.effects.light_core, spellcraft.effects.ember_streak, spellcraft.effects.ember_head | none |
| `spellcraft.frost` | Frost Glint | candidate | A split flash scatters ice above and below the rim | 7 (3) | 0.52 | spellcraft.effects.corner_bloom, spellcraft.effects.micro_glint, spellcraft.effects.frost_fleck, spellcraft.effects.light_dust, spellcraft.effects.mist_cloud | none |
| `spellcraft.nature` | Verdant Curl | candidate | Pollen floats up through green mist | 7 (3) | 0.72 | spellcraft.effects.corner_bloom, spellcraft.effects.smoke_wisp_a, spellcraft.effects.pollen_mote, spellcraft.effects.light_dust, spellcraft.effects.mist_cloud | none |
| `spellcraft.arcane` | Arcane Trace | candidate | Staggered violet glints arc along the top and side | 7 (3) | 0.60 | spellcraft.effects.corner_bloom, spellcraft.effects.micro_glint, spellcraft.effects.light_dust, spellcraft.effects.mist_cloud | none |
| `spellcraft.blood` | Crimson Pulse | candidate | Opposing ruby pulses shed red mist and motes | 6 (2) | 0.54 | spellcraft.effects.corner_bloom, spellcraft.effects.light_core, spellcraft.effects.vapor_cloud, spellcraft.effects.light_dust | none |
| `spellcraft.poison` | Venom Dissolve | candidate | Heavy yellow-green vapor sheds two descending drops | 7 (3) | 0.78 | spellcraft.effects.corner_bloom, spellcraft.effects.vapor_cloud, spellcraft.effects.smoke_wisp_b, spellcraft.effects.venom_droplet, spellcraft.effects.light_dust | none |

Particle emitters a layer can take with `use`: `spark.burst`, `steam.rise`, `trail.follow`.
