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
- A named group can be switched off; its bindings stay and give their keys back.
- A closed vocabulary: units, friendly or hostile, alive or dead, combat, form, stealth. The game decides at the press.
- Spell and item keys are override bindings (never saved) that win over the game's and TwichUI's bar keys. The page says
  when a key is taken from the game. Turning them off gives every key back.
- Clicked or Clique loaded: TwichUI's bindings stand aside.
- Click-casting touches only registered frames. The game's party and raid frames only when the player turns it on. A mouse
  binding reaches a frame only when its first target is the unit under the pointer. Bare left and right click stay the
  game's.

## Radial menu

`radial/Radial.lua` (`R.Radial`), page `center/Radial.lua`. Off until turned on; up to eight spells, items or macros the
player picks. Its key clicks a secure button: down shows the ring at the pointer, up reads the pointer in the secure
environment and uses that place. The middle and outside cancel. A key binding on the same key wins. The Design Studio has
no ring or slice art; the places are its item sockets.

Only the game can show: the ring opening at the pointer and a release casting, in and out of combat, with "cast on key
down" either way.

## Not built

- A keyboard map.
- The Design Studio has no multi-line text field or key capture control: macro text is one line.

## What only the game can show

- A bound key casting, with `[@mouseover]` priorities, in and out of combat, with "cast on key down" both ways.
- A specific spell rank written as `Name(Rank 2)` casting that rank.
- Click-casting on the game's party frames without an "action blocked" message (untried, off by default).
- Quick bind: keys and the mouse wheel over the bar buttons, and saving to character and account bindings.

## Checks

`./tests/run.sh development bindings`; `bash tools/simlab/bindings.sh`.
