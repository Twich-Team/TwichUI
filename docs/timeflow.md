# Timeflow (cooldown timeline, v2.6)

Display only. Timeflow shows when tracked abilities come back; it never casts, chooses or queues anything.

**State:** built in the addon (off by default) and seen in the cloud simulator. **Nothing has been run in the game**, so combat behavior is unproven.

## 1. Repository reconciliation

- No Timeflow code existed. It appears only in the roadmap (`road-to-v3.md`, v2.6).
- Base: `claude/project-thread-mmv7xk` (2.5 plus Auraweave).
- Reuse: Auraweave's duration formatter settings and anchor resolution (`auraweave/Position.lua`), its Ellesmere Unlock Mode pattern, the Settings Center's Canvas workspace and `S.VisualEditor` adapters, the spell selector (`design/EntitySelector.lua`), profiles/sharing contracts, `TwichUI_Diagnostics` gauges.
- There is no shared cooldown service yet. `glows/State.lua` and `echoes/` each read their own data. Timeflow's provider is the candidate to become the shared one.

## 2. Client findings

Source: `Gethe/wow-ui-source`, `forever`, build 1.60.1.71619 (`Blizzard_APIDocumentationGenerated`), checked 2026-12-24. "Probed" means CDTL3's recorded in-game runs on Forever 1.60.1.70862 (`docs/probe-results/` in `Nelnamara/cdtl3-dev`), not anything run for TwichUI.

| API | What the source says | Probed |
|---|---|---|
| `C_Spell.GetSpellCooldownDuration(id, ignoreGCD)` | Returns a duration object; may return nothing | Works in combat; values hidden there |
| `C_Spell.GetSpellChargeDuration(id)` | Same, for recharge | Not probed (no charge spell) |
| `C_Spell.GetSpellCooldown(id)` | Fields hidden under restrictions, except `isActive`, `isEnabled`, `isOnGCD` (never secret). `isOnGCD` only trusted during `SPELL_UPDATE_COOLDOWN` | `isActive`/`isOnGCD` readable in combat |
| `C_Spell.GetSpellCharges(id)` | `maxCharges`, `isActive` never secret; `currentCharges` can be | No |
| `C_Spell.GetSpellDisplayCount(id)` | Returns a string, hidden under restrictions; can be set on a FontString | No |
| `StatusBar:SetValue(secret)` | Allowed from addon code | Works, including a curve result |
| `duration:EvaluateRemainingDuration(curve)` | Curve runs natively | Works; result hidden in combat |
| `C_DurationUtil.CreateDurationTextBinding()` | Keeps a FontString counting down | Works |
| Position of an icon anchored to the fill | Becomes hidden | Confirmed: never read it |
| `C_ActionBar.GetActionCooldownDuration(slot, ignoreGCD)` | Exists for action slots | No |

Consequences:

- One renderer serves readable and hidden values. There is no out-of-combat/in-combat switch.
- Positions are never known to addon code, so icons cannot be sorted, grouped or de-overlapped by time. Overlap is handled by fixed layering or lanes.
- Completion comes from `isActive` turning false (or the global cooldown taking over), never from a time.
- The durations are the client's own, so talent reductions and resets are expected to be right. Unverified.

Open questions for the proof: exactness of the completion moment; whether `isOnGCD` behaves as assumed near the end of a real cooldown; whether a `Cooldown` widget's `OnCooldownDone` is a better completion signal (the report counts both); ranks and overrides in the Forever spellbook.

Compatibility notes: `GetSpellBaseCooldown` is not in the generated docs (used only to pick which spells to track); item and trinket timing is unqualified and not offered.

References read: CDTL3 `CombatTimers.lua` and `docs/secret-timers-scope.md` for behaviour only (the repository has no license file; no code copied). The other listed references have not been studied yet.

## 3. What is built

| File (`!!!TwichUI/timeflow/`) | Content |
|---|---|
| `Config.lua` | `db.ui.timeflow`: settings, three presets, per-ability rules (kept by spell name) |
| `Style.lua` | Adaptive/linear time scale, ticks, class themes |
| `Catalog.lua` | Tracked spells from the spellbook (ranks and base ids); items on action slots (not yet confirmed in game) |
| `Provider.lua` | Cooldown states from never-hidden fields and the client's duration objects |
| `View.lua` | One pooled renderer: rail or lanes, ready dock, effects |
| `Sample.lua` | Made-up scenarios for previews and the Developer Lab |
| `Unlock.lua` | EllesmereUI Unlock Mode mover (public API only) |
| `Main.lua` | Switch, events, one update loop that runs only while something moves, `/tui timeflow` |

Settings Center: Combat > Timeflow (`pages/Timeflow.lua`, `center/Timeflow.lua`). Art: the owner's, cut by `tools/make_drop_art.py`; `tools/make_timeflow_art.py` draws only the leaf, panel and diamond. Tests: `tests/test_timeflow_engine.lua`.

## 4. Known limits

- Icons cannot be spread apart by time. Precision uses two fixed rows per ability (countdown under the lower, over the raised); Three rows puts the countdown on the icon over a dark plate; Command uses one row per lane with the countdown underneath. Two abilities in the same row with near-equal times still overlap.
- At most 24 abilities are shown at once.
- Items, trinkets and charges are written from the API documentation only and are not to be advertised yet.
- A whole shared setup carries Timeflow's settings (`timeflow`) and ability choices (`timeflowSpells`, merged by spell name). Where it sits and its scale stay local. TwichUI 2.5 skips both groups.
- No "what's new" entry yet; add one when the 2.6 release entries are written. Its art is now the owner's (not yet approved in game).

### Cost

`lua5.1 tools/timeflow_bench.lua` times the addon's own Lua with a stand-in client. It leaves out the client's drawing and API cost, so it is a floor; measure in the game with `/tuidiag` (operation `timeflow.update`).

| Abilities cooling | Per frame, shown | Per frame, hidden | Per cooldown event | Lua memory |
|---|---|---|---|---|
| 5 | 0.002 ms | 0.001 ms | 0.03 ms | 18 KB |
| 10 | 0.003 ms | 0.001 ms | 0.06 ms | 35 KB |
| 20 | 0.006 ms | 0.002 ms | 0.11 ms | 69 KB |
| 40 | 0.013 ms | 0.003 ms | 0.22 ms | 139 KB |

Switched off: no events registered and no update script. Idle (nothing cooling): no update script.

## 5. In-game walkthrough

Deploy the branch head and restart the game fully (new files and artwork). Out of combat:

1. Settings Center > Combat > Timeflow: turn it on. On Abilities, check your spells are listed, add any missing, and pick a row to see its panel.
2. On Overview try Precision, Minimal and Command. On Design, click parts of the preview (including the ready dock) and use the playback bar.
3. `/tui timeflow move` (or EllesmereUI Unlock Mode) to place it, right-click to save.

Then while fighting an ordinary mob:

| Check | Expected |
|---|---|
| First cast of an ability in combat | Icon appears to the right and slides left; countdown in seconds, readable |
| Cast before the pull, then engage | Keeps moving through combat start and end |
| Instant with no cooldown | Never appears |
| Let one finish | One pulse at NOW (or a move to the ready dock), then a short trail |
| Icon against the countdown near NOW | Both reach zero together |
| Several cooling at once | Rows (or lanes) stay put; countdowns stay readable |
| A cooldown longer than 2 minutes | Shows minutes and seconds |
| A reset or reduction, if you have one | Icon jumps to the new time |
| A spell with charges | Count shown, recharge moves |
| `/reload` with a cooldown running | Icon comes back in place, no pulse on load |
| Set one to "Ready dock" | Waits beside NOW, not cut off, until used again |
| A trinket (with "Show items" on) | Note whether it appears and times correctly |

Finish with `/tui timeflow report` and `/tuidiag` (operation `timeflow.update`), and screenshot both. `errors` should be 0.

## Round of December 24 (after the concept comparison)

- Added: a diamond on the rail under each travelling icon, "READY" under each docked icon with a short arrival, a per-ability "Ready sound" switch, and the 2.6 "what's new" entry.
- A side dock that would leave the screen moves above the rail (below it at the top edge). Check this in game by dragging the rail to each side edge.
- A recharge counts as a real completion at once, because the global cooldown never applies to it.
- Equipped trinkets are only shown when they are on an action bar; the client offers addons no other duration object for items.
- The owner's rail, NOW, glow, particle and lane art is in, not yet approved in game. The "what's new" page is headed 2.6 and still lists the 2.5 entries; trim them at release time if wanted.

## Confirmed in game (December 24, client 1.60.1.71619, Priest)

- Second real fight, on the build with the re-check fix (hu0frg 0c8790bb): 7 starts, 5 completed, 2 still running, none ended silently, none picked up as already running, no unknown reads and no errors. The owner saw no icon flashing.
- Durations are hidden in combat as expected (179 hidden, 6 readable) and icons still travel.
- This character has no abilities with charges, so charge behavior is still unproven.
- Not yet confirmed: ready alert timing, resets, trinkets, visibility options, suggested spell names (potions: see below).

- Potion fight (hu0frg b5c97ddf): 3 items added with the button and followed by item ID, no item cooldown read was hidden, 9 of 11 starts completed, 2 still running, none silent, no errors. The owner reported that it worked. The 2 counted as already running ended or continued normally, so they were real cooldowns found by a second look, not the global cooldown.
- A trinket cooldown and items found on action bars have not been separately confirmed.
- Stacking guesses in combat use the real length of a cooldown once the client has let it be read (out of combat, or from an item), instead of the listed one. Kept until the next reload.
- Simulator pass at 1080p and 3440x1440 over every Timeflow tab and toolbar panel found nothing to fix.

## Wanding put every icon at NOW (December 25)

In a fight a wand shot marks every spell as cooling down and does not call it the global cooldown, so Timeflow drew them all, at the NOW marker. Cooldown lengths are hidden then, so there a spell now starts only after your own cast of it (any rank, or a spell the client says shares its cooldown). A readable length under 2 seconds never counts. If the client hides casts too, everything starts as before. Known loss: a school lockout from an interrupt no longer shows in a fight. Not yet confirmed in game.
