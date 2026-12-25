# TwichUI's action bars (2.7)

TwichUI's own bars for the game's action slots, in place of the game's or EllesmereUI's. Code: `!!!TwichUI/actionbars/`.
Off by default. Nothing here has been played yet; see "What only the game can show".

## Milestones

1. **Foundation** (built): secure buttons, the registry, bars 1 to 8, the handover and the way back.
2. Every bar (stance, pet, extra pages), visibility and fading, the shared renderer and themes, the Action Bars workspace
   and Canvas bar designer.
3. Bindings: quick bind, direct spell, item and macro bindings, conflicts, the click-casting contract.
4. Effects and animation through the shared glow owners; Foresight and class resources.
5. Utility bars on the same renderer, an optional radial menu, tuning from play.

## Contracts

| File | Owns |
| --- | --- |
| `Config.lua` (`R.ActionBars`) | the bars, `Get(bar, key)`, `Set`, `Position`, `Footprint(values)`, `Cell(n, values)`, `OnChange(fn(what, bar))` with `config`, `position`, `state` |
| `Registry.lua` (`R.ActionButtons`) | stable names (`bar1.3`), `Get`, `Of(button)`, `Bar`, `Each`, `Slot`, `Action`, `OnChange(fn(what, record))`; `live` says whether the bars are in use |
| `Library.lua` | the only file that knows LibActionButton-1.0. Saved settings never mention it |
| `Look.lua` (`R.ActionBarLook`) | `Attach(frame)`, `Fit(frame, size)`, `Text(size)`, `Sample(parent, bar)`: one drawing for play and previews |
| `Bars.lua`, `Takeover.lua` | protected work, out of combat only |
| `Main.lua` | `Choose("twichui" or "game")`, `status`, `StatusText()`, `/tui bars` |

Another feature that decorates buttons uses the registry and `glows/Draw.lua` owners. It never sets a protected attribute.

## Rules it keeps

- Slots and key bindings stay the game's. Keys are redirected with override bindings, which are never saved.
- One provider at a time. Another bar addon that is loaded always wins. EllesmereUI's bars are a separate addon
  (`EllesmereUIActionBars`): choosing TwichUI offers to disable that one for this character and reload, and choosing the
  game offers to enable it again. Its saved settings are never read or written. That addon also draws an experience bar, micro
  menu, bag bar and stance and pet bars; the game's own return in their place.
- Our bars are built and verified before the game's are put away. On any failure the game's bars and keys return.
- Ways back: Interface ownership, its Suspend switch, or `/tui bars off`. The bars return at once; a reload clears the rest.
- Stance, pet, possess, vehicle and totem bars, the micro menu, bags and experience bars are never touched.

## The library

LibActionButton-1.0 minor 171, commit `4fd370a`, BSD, unmodified. Chosen because it names this client (16001 to 19999),
handles hidden cooldown values with duration objects, and needs only LibStub and CallbackHandler. It reads actions through
global functions that this client defines only with `loadDeprecationFallbacks` on; `Library.lua` answers from `C_ActionBar`
where one is missing. LibButtonGlow is not bundled, so proc glows are milestone 4's.

## What only the game can show

- No "action blocked" message after changing stance, entering a vehicle or being possessed in combat. The library calls
  back into ordinary Lua from the page change; the client isolates that (`RestrictedFrames.lua`, `CallMethod`).
- A held key repeating a cast (press and hold) through a redirected key.
- Dragging spells on and off, flyouts, items and macros, with the action bar lock on and off.
- The game's bars staying away after Edit Mode, a cinematic, and a change of zone.

## Checks

`./tests/run.sh development action-bars`; `bash tools/simlab/actionbars.sh` (the real library over Blizzard's action bars,
with stand-ins it lists for what the simulator lacks).
