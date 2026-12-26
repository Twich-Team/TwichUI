# Living Forge art

Written by `lua5.1 tools/living_forge_catalog.lua` from `experience/Assets.lua`; do not edit by hand.

## What to draw

PNG or TGA with a real alpha channel (transparent background), square unless it is a sheet, power-of-two sides.
For a tinted asset draw it white to grey: the effect supplies the color. `ADD` pictures glow (black is
invisible); `BLEND` pictures cover what is behind them.

| Asset | State | Draw | Size | Colored by | Blend | Sheet | Used by |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `ember` | candidate (`media\living-forge\ember.tga`) | one spark or ember: a hot core with a short soft falloff | 64 x 64 | the effect | ADD | none | spark, ready.sparks, ability, coins, orb, progress, spellcraft.holy, spellcraft.fire, spellcraft.frost, spellcraft.nature, spellcraft.poison |
| `glow` | candidate (`media\living-forge\glow.tga`) | a soft round light, brightest at the middle, fading to nothing | 128 x 128 | the effect | ADD | none | highlight, spark, ready.flare, ability, coins, orb, progress, spellcraft.arcane, spellcraft.blood |
| `ring` | candidate (`media\living-forge\ring.tga`) | a thin ring with a soft outer edge and an empty middle | 128 x 128 | the effect | ADD | none | ready.flare, ready.sparks, ability, orb |
| `smoke` | candidate (`media\living-forge\smoke.tga`) | a soft puff of steam or smoke, no hard edges | 128 x 128 | the effect | BLEND | none | ready.mist, spellcraft.shadow |
| `coin` | candidate (`media\living-forge\coin.tga`) | a gold coin making one full turn | 8 frames of 64 x 64 (512 x 64) | its own colors | BLEND | 8 x 1, 8 frames | coins |
| `orb` | candidate (`media\living-forge\orb.tga`) | a bright orb with structure inside, for travelling energy | 128 x 128 | the effect | ADD | none | orb |
| `spellcraft.accent.holy` | candidate (`media\Spellcraft\Imbuement\holy_accent.tga`) | Holy Filament socket accent | 128 x 128 | the effect | ADD | none | spellcraft.holy |
| `spellcraft.accent.shadow` | candidate (`media\Spellcraft\Imbuement\shadow_accent.tga`) | Shadow Wisp socket accent | 128 x 128 | the effect | ADD | none | spellcraft.shadow |
| `spellcraft.accent.fire` | candidate (`media\Spellcraft\Imbuement\fire_accent.tga`) | Ember Burst socket accent | 128 x 128 | the effect | ADD | none | spellcraft.fire |
| `spellcraft.accent.frost` | candidate (`media\Spellcraft\Imbuement\frost_accent.tga`) | Frost Glint socket accent | 128 x 128 | the effect | ADD | none | spellcraft.frost |
| `spellcraft.accent.nature` | candidate (`media\Spellcraft\Imbuement\nature_accent.tga`) | Verdant Curl socket accent | 128 x 128 | the effect | ADD | none | spellcraft.nature |
| `spellcraft.accent.arcane` | candidate (`media\Spellcraft\Imbuement\arcane_accent.tga`) | Arcane Trace socket accent | 128 x 128 | the effect | ADD | none | spellcraft.arcane |
| `spellcraft.accent.blood` | candidate (`media\Spellcraft\Imbuement\blood_accent.tga`) | Crimson Pulse socket accent | 128 x 128 | the effect | ADD | none | spellcraft.blood |
| `spellcraft.accent.poison` | candidate (`media\Spellcraft\Imbuement\poison_accent.tga`) | Venom Dissolve socket accent | 128 x 128 | the effect | ADD | none | spellcraft.poison |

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
