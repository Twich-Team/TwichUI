# Living Forge art

Written by `lua5.1 tools/living_forge_catalog.lua` from `experience/Assets.lua`; do not edit by hand.

## What to draw

PNG or TGA with a real alpha channel (transparent background), square unless it is a sheet, power-of-two sides.
For a tinted asset draw it white to grey: the effect supplies the color. `ADD` pictures glow (black is
invisible); `BLEND` pictures cover what is behind them.

| Asset | State | Draw | Size | Colored by | Blend | Sheet | Used by |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `ember` | provisional (`media\echoes\VFXEmber_64.tga`) | one spark or ember: a hot core with a short soft falloff | 64 x 64 | the effect | ADD | none | spark, ready.sparks, ability, coins, orb, progress |
| `glow` | provisional (`media\echoes\VFXInnerRadiance_128.tga`) | a soft round light, brightest at the middle, fading to nothing | 128 x 128 | the effect | ADD | none | highlight, spark, ready.flare, ability, coins, orb, progress |
| `ring` | provisional (`media\echoes\VFXHalo_128.tga`) | a thin ring with a soft outer edge and an empty middle | 128 x 128 | the effect | ADD | none | ready.flare, ready.sparks, ability, orb |
| `smoke` | provisional (`media\echoes\VFXDustCluster_128.tga`) | a soft puff of steam or smoke, no hard edges | 128 x 128 | the effect | BLEND | none | ready.mist |
| `coin` | provisional (`Interface\MoneyFrame\UI-GoldIcon`) | a gold coin seen face on; with a sheet, one full turn | 64 x 64, or an 8-frame sheet of 64 x 64 (512 x 64) for a real flip | its own colors | BLEND | none | coins |
| `orb` | missing, draws `glow` | a bright orb with structure inside, for travelling energy | 128 x 128 | the effect | ADD | none | orb |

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
