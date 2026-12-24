# Echoes of Faith (Phase 1: the tracking engine)

Echoes of Faith follows a Priest's **own** Prayer of Mending and tells a renderer who has it, how many charges are left,
how long it lasts, when it can be cast again and what just happened to it. Phase 1 is the engine plus a plain, temporary
debug tracker. The final artwork (artistic layouts, compact layouts, Priest unit frame integration, animations, raid frame
indicators) is a later phase and is meant to be written against the contract below without touching the engine.

Off by default (`modules.echoesOfFaith`). It does nothing on a character that is not a Priest, except the previews
in settings. It only reads and shows: it never casts, targets or sends anything.

## Files

| File | Job |
| --- | --- |
| `echoes/Config.lua` | Saved settings (`TwichUIDB.ui.echoes`), validation, change notification. No frames, no units. |
| `echoes/Spell.lua` | Which spell: candidate IDs, name and icon, `Matches(id, name)`. |
| `echoes/Model.lua` | **Pure** state machine. Takes what was seen and the time; returns events. No game access. |
| `echoes/Engine.lua` | `R.Echoes`: the live model, the simulated model, `GetState`, `Subscribe`. The renderer contract. |
| `echoes/Tracker.lua` | Reads the game (events, auras, cooldown, roster) and feeds the live model. `/tui eof probe`. |
| `echoes/Simulate.lua` | A fake world driving a second model through the same `Model` code, for the settings preview. |
| `echoes/Display.lua` | The temporary debug tracker. A renderer like any other. |
| `TwichUI_Settings/pages/EchoesOfFaith.lua` | The settings page (Addons). |

```
 game events / auras / cooldown          made-up actions (settings page)
            |                                        |
        Tracker.lua                              Simulate.lua
            |   Model.Cast / Observe / Gone /        |
            |   Cooldown / Tick                      |
            v                                        v
        live model  ---------- Engine.lua ----------  sim model
                                   |
                       E.GetState() / E.Subscribe()
                                   |
              Display.lua (debug tracker)  |  future renderers
```

The tracker and the simulation hand the model the **same observation shape** (`Model.Observe`), so the preview exercises
the real decision code, not a copy of it.

## State model (`E.GetState()`, a fresh copy each call)

| Field | Meaning |
| --- | --- |
| `status` | `"active"` a prayer is out, `"idle"` none, `"unknown"` nothing read yet |
| `confidence` | `"verified"` the game's aura data said so just now; `"estimated"` worked out from events or the last reading; `"unknown"` |
| `source` | `"aura"`, `"cast"`, `"last-verified"`, `"events"`, `"none"` |
| `recipient` | `{ guid, name, unit }` or nil (a cast whose target could only be named has no `guid`; when the game hides the target's name the recipient is nil and shown as unknown, never guessed) |
| `charges`, `maxCharges` | numbers or nil. nil charges means not known |
| `expiresAt`, `duration`, `remaining` | clock seconds (`E.Now()`), `remaining` is for the moment of the call |
| `assumed` | which of `charges`, `duration`, `maxCharges` are only assumed defaults |
| `stale` | true while values are the last verified ones and the game now hides auras |
| `others`, `ownCount` | other Priests' prayers seen (a lower bound when auras were hidden); how many of the player's own were found |
| `readable` | whether the last aura scan could be read at all |
| `cooldown` | `{ confidence, ready, start, duration, endsAt }`, `cooldownLeft`, `castable`, `castReason` (`"cooldown"`, `"not-known"`, `"cooldown-unreadable"`) |
| `lastEnd` | `{ type, reason, charges, at, confidence }` of the last prayer that ended |
| `seq` | increases with every event |

### Rules for confidence (never present a guess as a fact)

* **verified**: the prayer, its recipient, charges and end time were all read from the helpful auras under the game's own
  `PLAYER` filter, and nothing was hidden. A verified *absence* needs every group unit to be readable.
* **estimated**: a cast with no aura seen yet (charges and duration are the assumed defaults, flagged in `assumed`), or the
  last verified values while the game hides auras (`stale = true`). An estimate runs out at its estimated end.
* **unknown**: nothing read and nothing cast. Hidden auras are *never* reported as "no prayer".
* The maximum number of charges is **not** given by aura data. It is the assumed 5 (flagged `assumed.maxCharges`) unless a
  higher count has been seen.

### Events (second argument of a subscriber, `{ type, at, ... }`)

`cast`, `replaced` (recast over an active one), `confirmed` (the aura showed up after a cast; `mismatch` if it is on someone
else), `recovered` (found at reload or mid-fight, no cast seen), `jump` (`from`, `to`, `charges`, `missed` = charges lost
that were not seen), `consume`, `refreshed`, `consumed` (the last charge), `expired` (`unused`), `lost`
(`reason` = `died`/`departed`), `ended` (`reason` = `not-seen` for a cast whose aura never appeared, or `unknown`),
`degraded`/`restored` (auras became hidden / readable), `cooldownReady`, `reset`.
Events are for effects (a flash, a sound, an animation). **Never rebuild state from events**; read `GetState()`.

## Renderer contract

```lua
local E = TwichUI.Echoes
local view = E.GetState()              -- copy; safe to keep and change
local off = E.Subscribe(function(view, events) ... end)   -- after every change, also timer refreshes (events = {})
E.Now()            -- the clock (GetTime; includes the preview's skipped time)
E.IsPreview()      -- the view is simulated: say so on screen
E.Available()      -- this character is a Priest
E.Enabled()        -- the feature switch
E.Config           -- settings (TwichUI.EchoesConfig): scale, opacity, visibility, hideIdle, debug, unlocked, point/x/y
```

A renderer must: read only the above; show a countdown from `expiresAt - E.Now()` with its own timer (the engine does not
tick a renderer); present `estimated` and `unknown` differently from `verified` (the debug tracker dims pips and prefixes
`~`); show `assumed` values as assumed; never read a unit, an aura or the combat log itself; not run a timer while hidden.
Renderers can be added without changing `echoes/` (Display.lua is the working example: ~250 lines).

## What the game allows (and what the tracker uses)

* **Combat log**: withheld from addons on Forever, so not used. Jumps and charge use are inferred from aura changes.
* **Own casts**: `UNIT_SPELLCAST_SENT` / `_SUCCEEDED` for `player` are never hidden. They give the cast, the target name and
  the cooldown trigger, including in combat.
* **Auras**: `C_UnitAuras.GetUnitAuras(unit, "HELPFUL|PLAYER")` per group unit tells the player's prayer from another
  Priest's without reading the (possibly hidden) source. Under combat/encounter restrictions the game hides aura data
  (`C_Secrets.ShouldAurasBeSecret`, or secret fields); every field is checked with `issecretvalue` and a hidden read marks
  the scan unreadable. The tracker then degrades to `estimated` and keeps the last reading flagged `stale`.
* **Cooldown**: `C_Spell.GetSpellCooldown`. A hidden cooldown is `unknown`, a global cooldown alone is not a cooldown.
* **Group**: `player`, `pet`, `party1-4`, `partypet1-4`, `raid1-40`, `raidpet1-40`. A recipient's death is read with
  `UnitIsDeadOrGhost`, departure from the roster. A half-second timer runs only while a prayer is out.
* **Scans are cheap**: they are coalesced (at most one per 0.1 s) and skipped entirely while nothing is out and the last
  scan was verified idle.

### Limitations

* **The spell IDs are only partly confirmed.** `1240826` was reported from the game as the spell and `41635` matched the
  aura after combat in a first test; `401859` (GlowingBars) and `1240827` (next trainer rank) are unconfirmed candidates, plus
  a name match. Run `/tui eof probe` on a Priest (below).
* Max charges and base duration are not exposed by aura data: they are assumed (5, 30 s) after a cast until a reading
  replaces them, and always flagged.
* A prayer that starts without a player cast (a proc or another source) is only found when something triggers a scan
  (`UNIT_AURA` while the model is not a verified idle, a roster change, a reload, leaving combat). While verified idle,
  aura changes are deliberately not scanned.
* A jump in combat while auras are hidden cannot be seen: the tracker shows the last reading as stale, not the jump.
* `others` counts other Priests' prayers from the unfiltered list and is a lower bound when units were unreadable.
* If two of the player's own prayers exist at once, the one ending later is followed and `ownCount` says so.

## Sound cues

Optional and off by default (`soundJump`, `soundLast`, `soundExpired`, `soundLost`, any sound in TwichUI's list; `echoes/Sound.lua`). `Model.Cue` decides which moment is heard: a jump, the last charge, running out unused, or the recipient dying or leaving. A jump, a charge or an expiry is only heard when the game confirmed it, so fights that hide auras stay quiet. The simulated preview plays them too. A shared setup carries the cues in their own group (`echoesSounds`), which TwichUI 2.5 skips.

## Settings (Addons > Echoes of Faith)

Enable, visibility (always / only in combat / only out of combat), hide when idle, debug mode (source, auras readable,
other Priests, SIMULATED label), unlock to move (drag; not in combat), scale, opacity, reset position, the four sounds, the panel's text (font, size, alignment, color, outline, shadow; in the Design canvas toolbar,
shared in its own group `echoesTrackerText`), one **on-screen preview** button on the Design canvas (loops a made-up cast,
jumps, spent charges and the cooldown; `/tui eof sim` starts a static one), and a reset. The position and `unlocked` stay local when sharing a TwichUI setup. The preview ends
when the settings window closes.

## Verification

Automated (`./tests/run.sh development echoes-of-faith`; `test_echoes_of_faith.lua`, `test_echoes_of_faith_settings.lua`,
the settings contract fixture) cover: initial cast, successive jumps (including to a pet and a skipped charge), a charge used
on the same unit, the last charge, expiry with unused charges, recast while active, another Priest's prayer, recipient death
and departure, hidden auras (degrade, cast in combat, restore, expiry while hidden), reload with a prayer out and with
auras hidden, hidden spell IDs and charge counts, a missing or erroring aura API, a cast whose aura never shows, other
spells and other players' casts, the cooldown (ready, on cooldown, global cooldown, hidden, not known), non-Priest and
switched-off behaviour, every simulated action, live events staying out of the preview, the debug tracker's words and
visibility rules, and the settings. These check our logic against a fake world; **they do not prove the game behaves the
way the fake world does.**

### Needs the real game (owner steps)

Use a Priest with Prayer of Mending, a group (or a willing partner), and turn Echoes of Faith on with Debug mode.

1. `/tui eof probe` out of combat with no prayer out. Expect the candidate spell names, "known to you: true", aura secrecy
   level, and the cooldown readable. If the name is not Prayer of Mending, report the output: the ID is wrong.
2. Cast on a friend, then `/tui eof probe` again. Expect "YOUR prayer" with charges, duration and end time. This confirms
   the filter, the aura ID and the charge field. Note the number of charges and the duration you see.
3. Watch the tracker while the friend takes damage: the recipient should change (jump) and charges fall, status Verified.
4. Let it run out unused: expect an "expired" last-ended line; let the charges be used up: "all charges used".
5. Recast while one is out: expect the recipient to change at once (estimated) then Verified within about a second.
6. Have a second Priest cast theirs: yours must stay yours; Debug mode shows `others 1`.
7. In combat or an encounter (dungeon boss): does the line stay Verified, or turn "(last read, auras hidden)"? Report which.
   Cast in combat: recipient must still appear immediately as Estimated.
8. `/reload` with a prayer out: expect it found again as Verified (a `recovered` event).
9. Recipient dies / leaves: expect "recipient lost".
10. Pets, if the spell can land on them in Forever.

Tell me the `/tui eof probe` output from steps 1 and 2 and whether 7 stayed Verified: that decides if the candidate IDs and
the `PLAYER` filter hold, and how much the combat estimate has to carry.

## Native display (combat-safe, opt-in)

`echoes/Native.lua`, setting `nativeDisplay` (Addons > Echoes of Faith > Portrait display). A plain icon by the player
portrait. It is independent of the model above and keeps nothing between scans.

* **Which aura**: `C_UnitAuras.GetUnitAuraInstanceIDs(unit, "HELPFUL|PLAYER")` per group unit, then the aura's spell ID if
  the game shows it. If the fields are hidden but this tracker identified that instance earlier (same unit and instance
  ID), it is still the prayer.
* **Timer and charges**: never read into Lua. `GetAuraDuration` goes into the native Cooldown widget and
  `GetAuraApplicationDisplayCount` into a FontString. If the client refuses either, that part is left off.
* **States**: active (icon, timer, charges, holder name when readable), inactive (every unit read, nothing of ours: the
  display clears), unverified (an aura could not be identified or read: dimmed icon with `?`, no timer, no count).
* **Not done on purpose**: no inference from casts, no stale value, no bypass. A bounce to a new unit while the spell ID is
  hidden stays "unverified" until the game shows it.
* `/tui eof native` prints brief diagnostics, `/tui eof preview` toggles a mock layout, and Test Lab category "Echoes of
  Faith" records the same facts. Mock values prove layout only.

Owner steps (solo): enable Echoes of Faith + the portrait display, then `/tui eof native`. 1) Self-cast out of combat:
icon, countdown and a count by the portrait. 2) Enter combat (an ordinary mob), recast on yourself: still shown? 3) Take a hit: count
drops? 4) Let it expire: icon disappears. 5) With an ally, cast on them and let it bounce; note whether it follows or shows
`?`. Paste `/tui eof native` output from steps 1 and 2.

## Native aura slots (prototype, `echoes/Slots.lua`)

Setting `slotDisplay` ("Use the game's native aura slots", experimental, replaces the scanner display while on).
One game-side `AuraContainer` (`CustomAuraContainerTemplate`) per unit (you, party1-4), each with one slot filtered
`HELPFUL|PLAYER` and `includeSpellIDs` = our candidate IDs. Blizzard's container code documents that spell-ID filtering of
helpful auras on group members is allowed in combat, and the game draws the icon, Cooldown and count itself, so Lua never
reads the aura. Written from Blizzard's documented API only (no third-party addon code). Built out of combat only; raid
units are not covered yet. `/tui eof slots [log]` reports each slot's state (`shown`, `hidden`, `secret`, `refused`) and a
short log recorded on aura events, with the combat flag.

Owner steps: enable slotDisplay, then (a) cast on yourself after combat starts, (b) recast, (c) let it bounce to a party
member. For each, say what the portrait icon showed (icon, countdown, count, name under it) and paste `/tui eof slots log`.

## Dawnweaver theme (opt-in art on the native slots)

Setting `theme` = Dawnweaver (needs `slotDisplay`). Art pack and placement: `docs/evidence/echoes-dawnweaver/` (README,
`placement.json`); runtime textures in `media/echoes/`. The border (five painted dormant sockets) sits on the portrait,
scaled `s = portrait width / 452` as in the pack's placement math. Each lit crystal is a native StatusBar fed the aura's
stack count over the window i-1..i (same mechanism as the plain pips), textured with `DawnweaverGemLit`, so the game lights
the first N crystals and Lua never reads N. Inactive: border only, all sockets dormant. Not tracking (frames not built, or
slots unsupported): a `?` in the portrait and no lit crystals, never a false zero. Plain theme is the default and the
Class Portrait Priest art is untouched; Dawnweaver only stands that Priest art aside while it is on. The art is for the
five-charge scale (5 is what this client reports). Bloom, spark and trail are not used yet: they would need a Lua-known
event, and the native route has none for charge changes. `/tui eof dawn 0-5|off` shows a mock layout (proves placement,
not tracking). Not yet verified in the client: texture loading, socket alignment at the live portrait size, ADD/NORMAL look.

### Holy Light effects and texture quality (Dawnweaver)

**Pixelation, root cause.** The game draws UI textures with bilinear filtering and no mipmaps. The 1024 px border drawn
about 150 px wide is a 7:1 reduction; each screen pixel samples four texels and skips the rest, so thin ornament lines
break into dotted jaggies and shimmer. The crystals (256 px drawn at ~14 px) were worse (18:1). Fix: `tools/make_dawnweaver_variants.py`
pre-filters smaller power-of-two variants (premultiplied-alpha Lanczos, no dark fringes) into `media/echoes/NAME_<width>.tga`,
and `Dawnweaver.lua` picks the smallest variant at least as large as the on-screen size in physical pixels, with sizes
rounded to whole physical pixels. No global texture setting is touched. An offline simulation of the sampling is in
`docs/evidence/echoes-dawnweaver/texture-sampling-simulation.png` (not an in-game screenshot).

**Where each effect comes from** (the rule: never from a guess):
| Effect | Driven by | In combat |
| --- | --- | --- |
| Crystal radiance and halo (breathing) | native bars on the aura's stack count | yes |
| Cast illumination (crest fade, crystal swell, 75 ms stagger) | the game's "aura assigned" animation | yes (also plays when it bounces onto you or a party member) |
| Spent-charge burst, last-charge pulse, cooldown shimmer, embers | engine events, only while the reading is verified | no: hidden auras make the engine estimate, and an estimate starts nothing |
| Preview of all of the above | simulated events, labelled preview | n/a |

Not done: the slow rotation of the radiance (it is a clipped bar texture) and the travelling metal glint (no mask use;
the README's fallback, a crest pulse, is used). Settings: master switch, intensity (0 = no effects, crystals stay lit),
per-effect toggles, reduced motion, preview, restore defaults. Still to verify in the client: layer alignment at the live
portrait size, ADD blending look, that the "assigned" animation fires only on a new prayer and not on every charge change.
