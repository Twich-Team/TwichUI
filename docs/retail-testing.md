# Retail follower dungeon testing (development only)

Retail is a test bench for the shared action bar code. It is not supported, and passing there does not prove Forever.
Forever stays the final check. Nothing here has been run in a game yet.

## Deploy

From the WSL checkout: `python3 tools/deploy_dev.py --retail --dry-run`, then without `--dry-run` (`--forever`, `--all`
likewise; `--wow-root` if the game is not found). Retail has its own `WTF` folder, so settings and captures never mix with
Forever's. Restart the game after the first deploy. Retail's build has the action bars, key bindings, radial menu, settings,
Diagnostics and the Developer Lab, with every switch off. Turn the bars on with `/tui bars on`. If an older TwichUI copy
left settings in Retail, the switches on in the current profile are turned off once, and their old values are kept.
Older leftover folders (TwichUI_Layouts, TwichUI_LayoutWizard, TwichUI_NavData) load only on request, and nothing in this
build asks for them; disable them in the addon list if you like.

What differs between the clients: [compat/SUMMARY.md](compat/SUMMARY.md).

## Before anything

1. `/tui dev probe` on each client. It lists the names TwichUI uses that this client does not have.
2. `/tui dev obs key CTRL-F9` (or any free key) for bookmarks.
3. `/tui dev obs start diagnostic <dungeon and role>` before you queue. Bookmark whatever looks wrong and keep playing.
4. After the run: `/tui dev obs stop`, `/reload`, `python3 tools/diagnostics_export.py`.

## Out of combat

Tick each on Retail, and again on Forever where it applies.

- [ ] Addon loads with no Lua error; settings open; Action Bars page shows.
- [ ] Bars sit where placed, at the chosen size; buttons look right; the game's own bars are gone.
- [ ] Keys cast from the right buttons; key text is right.
- [ ] Shift paging, stance or form pages, and the mouse wheel page change.
- [ ] Drag a spell on, off and between slots; drag a macro and an item.
- [ ] Cooldown swipes, charges and item counts.
- [ ] `/reload`, log out and in, and a specialization change keep the layout.
- [ ] `/tui bars off` brings the game's bars back.

## In combat (an ordinary mob first)

- [ ] Click and key both cast.
- [ ] Cooldowns and charge recovery move; usable, out of power and out of range colors change.
- [ ] Proc glow appears and clears.
- [ ] Forms, stealth, vehicle or override bars page correctly.
- [ ] No "action blocked" message and no Lua error. Bars recover after combat.
- [ ] `/tui dev probe` once during a fight, to record the restrictions in force.

## Follower dungeon

- [ ] Enter and leave the instance; fight many packs; leave and enter combat repeatedly.
- [ ] One long boss fight and one pull of many enemies.
- [ ] Casts and channels; a healing role casting on party members if you have one.
- [ ] A cooldown-heavy burst.
- [ ] Die and be resurrected or run back.
- [ ] Finish the dungeon.
- [ ] `/tui dev probe` inside a boss fight: whether follower dungeons restrict addons like normal dungeons is unknown.

TwichUI never moves, casts or targets for you; every action above is your own.
