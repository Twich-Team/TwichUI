# TwichUI key bindings (2.7)

A key for a spell, item or macro that needs no bar slot, quick bind on TwichUI's bars, and click-casting on registered
unit frames. Code: `!!!TwichUI/bindings/`, page `TwichUI_Settings/center/Bindings.lua`. Nothing has been played yet.

Quick bind also covers the camping eat button and the mage conjure buttons while they are on screen (they have key
bindings of their own). Food and drink and the Camping bar offer the action bars' sockets as a border choice
("Action bar look" in the border list, modules/Borders.lua); nothing changes until it is picked.

## Contracts

| File | Owns |
| --- | --- |
| `Config.lua` (`R.Bindings`) | the saved bindings (`TwichUIDB.ui.bindings`), `List`, `Put`, `Delete`, `Move`, `Undo`, `Key`, `Loads` |
| `Compile.lua` (`R.BindingCompiler`) | bindings to secure macro clauses, what can never happen, the sentence shown |
| `Engine.lua` (`R.BindingEngine`) | one secure button per key and its override binding; out of combat only |
| `Clicks.lua` (`R.BindingClicks`) | `Register(frame)` / `Unregister(frame)` for secure unit frames (2.8 uses this) |
| `Share.lua` (`R.BindingShare`) | what sharing carries, the conflict review, apply and undo |
| `Quick.lua` (`R.QuickBind`) | `/tui bind`: a draft over the bar buttons, saved to the game's own bindings on Save |

## Rules it keeps

- Sharing is opt-in and carries spell and item bindings only; arriving ones never replace yours.
- Bindings sharing a key are merged target by target (all mouseover steps, then target, and so on; yourself and the ground
  last). On one target the narrower condition goes first, then list order; unconditional clauses go at the very end.
  "Who is: Dead" skips Self. "Only on" and "Who is" apply with or
  without a target list. A binding with no step left that could happen is reported.
- Auto Shot and a wand's Shoot (75, 5019) keep firing only at your target, so a binding that aims them elsewhere first
  targets that enemy (`/target`, enemies only) and casts with `!`, which another press doesn't switch off.
- A named group can be switched off; its bindings stay and give their keys back.
- A closed vocabulary: units, friendly or hostile, alive or dead, combat, form, stealth. The game decides at the press.
- Spell and item keys are override bindings (never saved) that win over the game's and TwichUI's bar keys. The page says
  when a key is taken from the game. Turning them off gives every key back.
- Clicked or Clique loaded: TwichUI's bindings and radial menu stand aside until the player ticks "Use TwichUI's
  anyway". Unit frames stay with the other add-on either way. Which one answers a key both use is not promised.
- The key map lists each key TwichUI is set to use and what else wants it (the game's action, a paged first bar, the
  other add-on where it could be seen, the game's click casting on unit frames).
- Click-casting touches only registered frames. The game's party and raid frames take only the mouse bindings that ask
  for them (each binding's `frames`), aimed at the frame's unit first and then at the binding's other targets. Bare left
  and right click stay the game's. The old global switch is moved onto the bindings it applied to when first read.
- The page's Targets tab is the Design Studio's reorder list: rows drag into order, unused targets drag (or click) in, and
  each row can be taken out.
- A target that has another after it, or another binding after it on the same key, must exist (`[@target,exists]`; `help` or `harm` when the game says the spell or
  item goes only one way and "Only on" is Anyone). Yourself and the ground always apply, so nothing after them is tried.
- Who a binding is for ("Used by" on the Conditions tab): everyone, one character, a talent group, a class, or a class with a specialization (the talent
  tree with strictly the most points, as gear hints and reminders read it; tied or unread means none).

## Unit frames (the contract for 2.8)

`R.BindingClicks.Register(frame)` / `Unregister(frame)`, out of combat only (both return false in it).

- `frame` is a protected unit button with a `unit` attribute, registered for the clicks it wants (`AnyUp`, as
  `SecureUnitButton_OnLoad` does). A button registered for left and right only never receives the others.
- It gets `[mods-]type<n>` and `macro`/`macrotext<n>` for each mouse binding whose first target is the unit under the
  pointer, and is rewritten when bindings change. Bare left and right click are never set.
- Unregistering puts back what was there, except where something else has written over TwichUI's value since.
- The game's party and raid frames (portrait party, raid-style party, raid flat or in groups): only for bindings with `frames` set. `SecureUnitButton_OnClick` asks the game's own
  click casting (`C_ClickBindings`) first, so its bindings win there. Each binding starts with it off.
- EllesmereUI's frames are not registered: their names and click setup were not checked. Keys and the wheel with
  `@mouseover` priorities are override bindings and work over any frame; a mouse button clicked on their frames goes to
  the frame.

## Radial menu

`radial/Radial.lua` (`R.Radial`), page `center/Radial.lua`. Off until turned on; up to eight spells, items or macros the
player picks. Its key clicks a secure button: down shows the ring at the pointer, up reads the pointer in the secure
environment and uses that place. The middle and outside cancel. A key binding on the same key wins. The Design Studio has
no ring or slice art; the places are its item sockets.

Only the game can show: the ring opening at the pointer and a release casting, in and out of combat, with "cast on key
down" either way.

## Not built

- A drawn keyboard. The key map is a list.
- The Design Studio has no multi-line text field or key capture control: macro text is one line.

## What only the game can show

- A bound key casting, with `[@mouseover]` priorities, in and out of combat, with "cast on key down" both ways.
- A specific spell rank written as `Name(Rank 2)` casting that rank.
- Click-casting on the game's party frames without an "action blocked" message.
- A class and specialization binding loading and unloading as talents change.
- Quick bind: keys and the mouse wheel over the bar buttons, and saving to character and account bindings.

## Checks

`./tests/run.sh development bindings`; `bash tools/simlab/bindings.sh`.
