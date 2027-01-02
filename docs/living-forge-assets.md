# Living Forge art

Written by `lua5.1 tools/living_forge_catalog.lua` from `experience/Assets.lua`; do not edit by hand.

## What to draw

PNG or TGA with a real alpha channel (transparent background), square unless it is a sheet, power-of-two sides.
For a tinted asset draw it white to grey: the effect supplies the color. `ADD` pictures glow (black is
invisible); `BLEND` pictures cover what is behind them.

| Asset | State | Draw | Size | Colored by | Blend | Sheet | Used by |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `ember` | candidate (`media\living-forge\ember.tga`) | one spark or ember: a hot core with a short soft falloff | 64 x 64 | the effect | ADD | none | spark, ready.sparks, ability, coins, orb, progress |
| `glow` | candidate (`media\living-forge\glow.tga`) | a soft round light, brightest at the middle, fading to nothing | 128 x 128 | the effect | ADD | none | highlight, spark, ready.flare, ability, coins, orb, progress |
| `ring` | candidate (`media\living-forge\ring.tga`) | a thin ring with a soft outer edge and an empty middle | 128 x 128 | the effect | ADD | none | ready.flare, ready.sparks, ability, orb |
| `smoke` | candidate (`media\living-forge\smoke.tga`) | a soft puff of steam or smoke, no hard edges | 128 x 128 | the effect | BLEND | none | ready.mist |
| `coin` | candidate (`media\living-forge\coin.tga`) | a gold coin making one full turn | 8 frames of 64 x 64 (512 x 64) | its own colors | BLEND | 8 x 1, 8 frames | coins |
| `undermineRealStill` | candidate (`media\living-forge\UndermineReal_Static.tga`) |  |  | its own colors | BLEND | none | nothing yet |
| `undermineRealTurn` | candidate (`media\living-forge\UndermineReal_Spin.tga`) |  |  | its own colors | BLEND | 8 x 4, 32 frames | nothing yet |
| `orb` | candidate (`media\living-forge\orb.tga`) | a bright orb with structure inside, for travelling energy | 128 x 128 | the effect | ADD | none | orb |
| `databars.awakening.kindle_point` | candidate (`media\design-v1\Gameplay\Databars\Supplemental\Awakening\kindle_point.tga`) |  |  | the effect | ADD | none | databars.awakening |
| `databars.awakening.rim_sweep_gradient` | candidate (`media\design-v1\Gameplay\Databars\Supplemental\Awakening\rim_sweep_gradient.tga`) |  |  | the effect | ADD | none | databars.awakening |
| `databars.awakening.filament_long` | candidate (`media\design-v1\Gameplay\Databars\Supplemental\Awakening\filament_long.tga`) |  |  | the effect | ADD | none | databars.awakening |
| `databars.awakening.reveal_veil` | candidate (`media\design-v1\Gameplay\Databars\Supplemental\Awakening\reveal_veil.tga`) |  |  | the effect | ADD | none | databars.awakening |
| `databars.awakening.micro_glint` | candidate (`media\design-v1\Gameplay\Databars\Supplemental\Awakening\micro_glint.tga`) |  |  | the effect | ADD | none | databars.awakening |
| `databars.obsidian.shoulder_left_pulse_100` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_left_pulse_100.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_right_pulse_100` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_right_pulse_100.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_left_pulse_170` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_left_pulse_170.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_right_pulse_170` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_right_pulse_170.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.center_pulse_170` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\center_pulse_170.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_left_pulse_230` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_left_pulse_230.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_right_pulse_230` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_right_pulse_230.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.center_pulse_230` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\center_pulse_230.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_left_pulse_290` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_left_pulse_290.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_right_pulse_290` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_right_pulse_290.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.center_pulse_290` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\center_pulse_290.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_left_pulse_345` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_left_pulse_345.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_right_pulse_345` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_right_pulse_345.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.center_pulse_345` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\center_pulse_345.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.center_pulse_420` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\center_pulse_420.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_left_pulse_560` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_left_pulse_560.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_right_pulse_560` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_right_pulse_560.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.center_pulse_560` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\center_pulse_560.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_left_pulse_680` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_left_pulse_680.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.shoulder_right_pulse_680` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\shoulder_right_pulse_680.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.obsidian.center_pulse_680` | candidate (`media\design-v1\Gameplay\Databars\ObsidianForge\center_pulse_680.tga`) |  |  | the effect | ADD | none | databars.obsidian.awakening2 |
| `databars.living-ember.shoulder_left_heat_120` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_120.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_120` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_120.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_120` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_120.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_heat_180` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_180.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_magic_180` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_magic_180.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_180` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_180.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_magic_180` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_magic_180.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_180` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_180.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_magic_180` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_magic_180.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_heat_300` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_300.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_magic_300` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_magic_300.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_300` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_300.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_magic_300` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_magic_300.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_300` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_300.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_magic_300` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_magic_300.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_heat_420` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_420.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_magic_420` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_magic_420.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_420` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_420.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_magic_420` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_magic_420.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_420` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_420.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_magic_420` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_magic_420.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_heat_500` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_500.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_magic_500` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_magic_500.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_500` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_500.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_magic_500` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_magic_500.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_500` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_500.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_magic_500` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_magic_500.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_heat_650` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_650.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_magic_650` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_magic_650.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_650` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_650.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_magic_650` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_magic_650.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_650` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_650.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_magic_650` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_magic_650.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_heat_850` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_850.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_850` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_850.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_magic_850` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_magic_850.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_850` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_850.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_left_heat_1020` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_left_heat_1020.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.center_heat_1020` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\center_heat_1020.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.shoulder_right_heat_1020` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\shoulder_right_heat_1020.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.ember_mote_01` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\ember_mote_01.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.ember_mote_02` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\ember_mote_02.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.ember_mote_03` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\ember_mote_03.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.ember_mote_04` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\ember_mote_04.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.forge_core_glint` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\forge_core_glint.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.forge_shoulder_glint` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\forge_shoulder_glint.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.forge_wisp_left` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\forge_wisp_left.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.living-ember.forge_wisp_right` | candidate (`media\design-v1\Gameplay\Databars\LivingEmber\forge_wisp_right.tga`) |  |  | its own colors | ADD | none | databars.living-ember.v1 |
| `databars.tempered-awakening.shoulder_left_heat_120` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_left_heat_120.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.center_heat_120` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\center_heat_120.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_right_heat_120` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_right_heat_120.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_left_heat_260` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_left_heat_260.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.center_heat_260` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\center_heat_260.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_right_heat_260` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_right_heat_260.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_left_heat_420` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_left_heat_420.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.center_heat_420` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\center_heat_420.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_right_heat_420` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_right_heat_420.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_left_heat_560` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_left_heat_560.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.center_heat_560` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\center_heat_560.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_right_heat_560` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_right_heat_560.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_left_heat_780` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_left_heat_780.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.center_heat_780` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\center_heat_780.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_right_heat_780` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_right_heat_780.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_left_heat_980` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_left_heat_980.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.center_heat_980` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\center_heat_980.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `databars.tempered-awakening.shoulder_right_heat_980` | candidate (`media\design-v1\Gameplay\Databars\TemperedAwakening\shoulder_right_heat_980.tga`) |  |  | its own colors | BLEND | none | databars.tempered-awakening.v1 |
| `spellcraft.highlights.rim` | candidate (`media\Spellcraft\Highlights\rim_halo.tga`) | restrained outer light for a square Spellcraft rim | 128 x 128 | the effect | ADD | none | nothing yet |
| `spellcraft.highlights.signal` | candidate (`media\Spellcraft\Highlights\reminder_diamond.tga`) | clear-corner marker for Forged Signal | 32 x 32 | the effect | BLEND | none | nothing yet |
| `spellcraft.highlights.metal_reflection` | candidate (`media\Spellcraft\Highlights\metal_reflection.tga`) | asymmetric traveling specular mask clipped to the authored metal bevel | 64 x 64 | its own colors | ADD | none | nothing yet |
| `spellcraft.highlights.metal_ribbon` | approved (`media\Spellcraft\Highlights\metal_ribbon.blp`) | traveling light along the metal bevel |  | the effect | ADD | 8 x 8, 64 frames | nothing yet |
| `spellcraft.highlights.metal_wake` | approved (`media\Spellcraft\Highlights\metal_wake.blp`) | soft trail following the metal ribbon |  | the effect | ADD | 8 x 8, 64 frames | nothing yet |
| `spellcraft.effects.corner_bloom` | candidate (`media\Spellcraft\Imbuement\corner_bloom.tga`) | broad feathered neutral socket illumination | 64 x 64 | the effect | ADD | none | spellcraft.holy, spellcraft.shadow, spellcraft.fire, spellcraft.frost, spellcraft.nature, spellcraft.arcane, spellcraft.blood, spellcraft.poison |
| `spellcraft.effects.light_core` | candidate (`media\Spellcraft\Imbuement\light_core.tga`) | short hot point and halo | 32 x 32 | the effect | ADD | none | spellcraft.fire, spellcraft.blood |
| `spellcraft.effects.micro_glint` | candidate (`media\Spellcraft\Imbuement\micro_glint.tga`) | fine transient star highlight | 64 x 64 | the effect | ADD | none | spellcraft.holy, spellcraft.frost, spellcraft.arcane |
| `spellcraft.effects.light_dust` | candidate (`media\Spellcraft\Imbuement\light_dust.tga`) | small round luminous motes | 32 x 32 | the effect | ADD | none | spellcraft.holy, spellcraft.shadow, spellcraft.frost, spellcraft.nature, spellcraft.arcane, spellcraft.blood, spellcraft.poison |
| `spellcraft.effects.ember_head` | candidate (`media\Spellcraft\Imbuement\ember_head.tga`) | hot irregular ember and short tail | 32 x 32 | the effect | ADD | none | spellcraft.fire |
| `spellcraft.effects.ember_streak` | candidate (`media\Spellcraft\Imbuement\ember_streak.tga`) | directional individual spark with tapered tail | 64 x 64 | the effect | ADD | none | spellcraft.fire |
| `spellcraft.effects.flame_plume` | candidate (`media\Spellcraft\Imbuement\flame_plume.tga`) | soft irregular heat plume | 128 x 128 | the effect | ADD | none | spellcraft.fire |
| `spellcraft.effects.smoke_wisp_a` | candidate (`media\Spellcraft\Imbuement\smoke_wisp_a.tga`) | feathered translucent advected smoke | 128 x 128 | the effect | BLEND | none | spellcraft.shadow, spellcraft.nature |
| `spellcraft.effects.smoke_wisp_b` | candidate (`media\Spellcraft\Imbuement\smoke_wisp_b.tga`) | different density silhouette for organic motion | 128 x 128 | the effect | BLEND | none | spellcraft.shadow, spellcraft.poison |
| `spellcraft.effects.vapor_cloud` | candidate (`media\Spellcraft\Imbuement\vapor_cloud.tga`) | diffuse broken vapor cloud | 128 x 128 | the effect | BLEND | none | spellcraft.blood, spellcraft.poison |
| `spellcraft.effects.mist_cloud` | candidate (`media\Spellcraft\Imbuement\mist_cloud.tga`) | soft scattered magical illumination | 128 x 128 | the effect | ADD | none | spellcraft.holy, spellcraft.shadow, spellcraft.frost, spellcraft.nature, spellcraft.arcane |
| `spellcraft.effects.frost_fleck` | candidate (`media\Spellcraft\Imbuement\frost_fleck.tga`) | tiny faceted translucent ice shard | 64 x 64 | the effect | ADD | none | spellcraft.frost |
| `spellcraft.effects.pollen_mote` | candidate (`media\Spellcraft\Imbuement\pollen_mote.tga`) | organic softly elliptical dust mote | 32 x 32 | the effect | ADD | none | spellcraft.nature |
| `spellcraft.effects.venom_droplet` | candidate (`media\Spellcraft\Imbuement\venom_droplet.tga`) | tiny translucent specular magical droplet | 64 x 64 | the effect | BLEND | none | spellcraft.poison |

Already final and not on this list: the button trims and their lit versions (approved).

## Putting new art in

1. Keep the original outside the addon; export a TGA (32-bit) at the size above into
   `!!!TwichUI/media/living-forge/<asset>.tga` ([asset rules](asset-rules.md)).
2. In `!!!TwichUI/experience/Assets.lua` change that one entry: `file`, `width`, `height`, `status`, and for a
   sheet `sheet = { columns = 8, rows = 1, fps = 16 }` (`once = true` to stop on the last frame). `mask = file`
   holds an alpha mask over it. No recipe changes.
3. `lua5.1 tools/living_forge_catalog.lua`, deploy, `/reload`.
4. Look at it in Design Studio > Living Forge > Layers: each layer's art can be swapped there to compare.

To compare two versions side by side, define the second under its own id (`coin_b`) and pick it on the Layers tab.
