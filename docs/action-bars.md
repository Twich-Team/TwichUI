# TwichUI's action bars (2.7)

TwichUI's own bars for the game's action slots, in place of the game's or EllesmereUI's. Code: `!!!TwichUI/actionbars/`.
Off by default. Nothing here has been played yet; see "What only the game can show".

## Milestones

1. **Foundation** (built): secure buttons, the registry, bars 1 to 8, the handover and the way back.
2. **Every bar** (built): stance, pet and two extra pages (9 is page 2, 10 is page 10), visibility and fading, the shared
   renderer with ready-made looks, the Action Bars workspace and its Canvas bar designer.
3. **Bindings** (built, `bindings/`): quick bind, direct spell, item and macro bindings, conflicts, the click-casting contract.
4. **Effects** (built): procs, a cooldown that ends, presses, hover, a lighter global cooldown. Foresight shows through
   the shared glow owners already.
5. Radial menu (built, `radial/`, off by default), measurements (below), tuning from play. The food and drink, camping,
   marker and mage bars keep their own secure buttons and looks: they hold no action slots, and their appearance is approved.

## Contracts

| File | Owns |
| --- | --- |
| `Config.lua` (`R.ActionBars`) | the bars and `SETTINGS` (each with its default, limits and whether it is shared); `Get(bar, key)`, `Set`, `Values(bar)`, `Position`, `Footprint(values)`, `Cell(n, values)`, `Binding(bar, n)`, `ApplyStyle`, `Arrange`; `OnChange(fn(what, bar))` with `config`, `position`, `state` |
| `Registry.lua` (`R.ActionButtons`) | stable names (`bar1.3`), `Get`, `Of(button)`, `Bar`, `Each`, `Slot`, `Action`, `OnChange(fn(what, record))`; `live` says whether the bars are in use |
| `Library.lua` | the only file that knows LibActionButton-1.0. Saved settings never mention it |
| `Look.lua` (`R.ActionBarLook`) | `Attach(frame)`, `Fit(frame, values)`, `Letters`, `Text(values)`, `Plate`, `Sample(parent, bar, full)` with `SCENES`: one drawing for play and previews |
| `Effects.lua` (`R.ActionBarEffects`) | procs (owner `procs` in `glows/Draw.lua`), the light when a cooldown ends, presses; `Style(values)`, `Pose(cell, what, values)` for previews |
| `Small.lua` (`R.ActionBarSmall`) | stance and pet buttons, on the game's own secure templates |
| `Fade.lua` (`R.ActionBarFade`) | opacity, dimming and mouseover: never whether a bar is there |
| `Bars.lua`, `Takeover.lua` | protected work, out of combat only; `S.Condition(bar)` is the macro condition that shows a bar |
| `Main.lua` | `Choose("twichui" or "game")`, `status`, `StatusText()`, `/tui bars` |

Another feature that decorates buttons uses the registry and `glows/Draw.lua` owners. It never sets a protected attribute.

## Settings

`TwichUIDB.ui.actionBars.all` is the shared look; a bar saves only what differs from it (`A.Default` says what it would have
without). Shape, keys and visibility belong to each bar and are never shared. The workspace edits one bar at a time:
`TwichUI_Settings/pages/ActionBars.lua` registers one row for each setting, on whichever bar `Page.bar` names, and
`center/ActionBars.lua` presents them on the shared Canvas.

## Effects

- One glow for each button. Who shows is fixed by rank: a Reminder or Foresight rule, then Action Bar Glows, then the
  game's own proc. Letting go of one never touches another's request.
- A proc is what `SPELL_ACTIVATION_OVERLAY_GLOW_SHOW` and `C_SpellActivationOverlay.IsSpellOverlayed` say. The proc
  sound plays once for each proc and at most every 1.5 seconds.
- A real cooldown and the global one are told apart by `isActive` and `isOnGCD` of `C_ActionBar.GetActionCooldown`, which
  the client documents as never hidden. Start and length are never read.
- A press and a light move the icon or a frame of TwichUI's over it, never the button. Reduced motion keeps the proc
  (still) and turns the band of light into a flash.
- Client animation groups only, made when first needed. No `OnUpdate`. Stopping the bars releases everything.
- Left out on purpose: icon masks other than the crop, and color gradients on frames (the sockets are finished art, and
  a mask would cut them); a second scale beside the button size, which would blur text; charges lost, and resource or execute hints, because those numbers can be hidden in a fight.
- The trims are the Design Studio's three action button trims, Dark Iron (the default), Antique Brass and Minimal Charcoal,
  or none. Earlier builds' looks read as the closest one (`A.Current`). `tools/make_action_socket_art.py` polishes the brass
  one into `icon_socket_active`, the rim of a button in use. The Design Studio has no text shadow token. The page itself has no painting of its own yet and borrows `reminderShow`: wanted is a 64 and
  32 px forged button in the style of the other settings paintings, distinct from Action Bar Glows' leather strip.

## Sharing

`Share.lua` is the `actionBars` group of the shared setup: which bars are on, shape, look and effects. It takes the place of
the receiver's own (undo is exact) and never carries what is on a bar, a key, a place, or whether the bars are in use.

## Cost

`bash tools/simlab/actionbars.sh perf` prints times in the simulator's own Lua with all bars on (133 buttons). They compare
one version with the next and say nothing about the game. In the game, the Support Center's performance tab measures
`actionbars.cooldowns` and `actionbars.layout`. Off, the bars listen to nothing and cost nothing for each event. A bar is only
configured again when something the library draws has changed, which halved the cost of laying one out. A page change redraws
the first bar's twelve buttons inside the button library (about 4.7 ms there); with TwichUI's own effects and glow owners
switched off it costs the same, so there is nothing of TwichUI's to save. A bar out of sight adds nothing measurable to a
cooldown event. `states` draws every state of every look on dark and bright ground.

## Rules it keeps

- Slots and key bindings stay the game's. Keys are redirected with override bindings, which are never saved.
- The key text is a slot's own key while it still reaches the slot. If it has none, or a binding (`bindings/`) took it, the
  text is the key of the binding that casts or uses what the button holds, any rank unless the binding chose one.
- One provider at a time. Another bar addon that is loaded always wins. EllesmereUI's bars are a separate addon
  (`EllesmereUIActionBars`): choosing TwichUI offers to disable that one for this character and reload, and choosing the
  game offers to enable it again.
- No bar is lost in the switch. From the game's bars, 2 to 8 follow the game's own options until the player chooses. From
  EllesmereUI the dialog offers its layout (places, rows, sizes, spacing, opacity, visibility) or TwichUI's with the same bars
  on. `Adopt.lua` reads its active profile, with places from the bars on screen or, once they are off, from what was saved, and
  never writes any of it. "Bring it over again" on the Action Bars page repeats it later. Unreadable, the dialog says so and every bar that holds something is turned on. Not carried over:
  looks, sizes outside 24 to 64, visibility rules with no equal (the bar then always shows), and the button order of upright
  bars with several columns. The keys of its bars 9 and 10 are its own commands, so the dialog says to set those again.
- Our bars are built and verified before the game's are put away. On any failure the game's bars and keys return.
- Who provides the bars is chosen in Interface ownership only; the Action Bars page neither says nor changes it.
- Ways back: Interface ownership, its Suspend switch, or `/tui bars off`. The bars return at once; a reload clears the rest.
- A bar that is away takes no clicks, and its keys still work. A dimmed bar does take the pointer: that is what wakes it.
- Possess, override and totem bars, the extra action and zone ability buttons are the game's own frames and never
  touched. The experience and reputation bars, the micro menu and the bag bar are out of sight while TwichUI provides the bars,
  and back when it doesn't (`EXTRAS` in `Takeover.lua`). The button that leaves a vehicle or lands a flight early is a child of the
  game's main bar: `Takeover.lua` keeps it visible, clickable and above TwichUI's bars.
- TwichUI's buttons answer the self-cast and focus-cast keys and mouseover casting as the game's do (`Library.lua`).
- Only the first bar shows its empty slots unless told otherwise, so a new character sees one tidy row.
- The first bar can show another bar's actions while Shift, Ctrl or Alt is held or with a friendly target: the game's own
  state driver turns the page (`S.Pages`), after a vehicle's bar and before the player's page and stances.

## The library

LibActionButton-1.0 minor 171, commit `4fd370a`, BSD, unmodified. Chosen because it names this client (16001 to 19999),
handles hidden cooldown values with duration objects, and needs only LibStub and CallbackHandler. It reads actions through
global functions that this client defines only with `loadDeprecationFallbacks` on; `Library.lua` answers from `C_ActionBar`
where one is missing. LibButtonGlow is not bundled, so `Effects.lua` draws procs.

## What only the game can show

- No "action blocked" message after changing stance, entering a vehicle or being possessed in combat. The library calls
  back into ordinary Lua from the page change; the client isolates that (`RestrictedFrames.lua`, `CallMethod`).
- A held key repeating a cast (press and hold) through a redirected key.
- Pet attack, autocast by right click and dragging pet actions; stances by click and by key; a new stance learned.
- Bars that show by combat, target or group, changing during a fight.
- Procs of real spells, the light when a cooldown ends and the lighter global cooldown, in a fight.
- Dragging spells on and off, flyouts, items and macros, with the action bar lock on and off.
- The game's bars staying away after Edit Mode, a cinematic, and a change of zone.

## Checks

`./tests/run.sh development action-bars`; the Developer Lab's Action Bars scenarios (pages, glow owners, cooldowns, broken
setups), in the game or with `./tests/run.sh development devlab`; `bash tools/simlab/actionbars.sh` (the real library over Blizzard's action bars,
with stand-ins it lists for what the simulator lacks).
