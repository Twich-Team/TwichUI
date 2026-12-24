# Timeflow (cooldown timeline, v2.6)

Display only. Timeflow shows when tracked abilities come back; it never casts, chooses or queues anything.

**State:** Milestone A (native combat proof) is built in the development Test Lab and has **not** been run in the game.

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

## 3. File plan

| Stage | Files | Content |
|---|---|---|
| A (built) | `TwichUI_TestLab/TimeflowProvider.lua`, `TimeflowRail.lua` | Provider rules, one rail, adaptive/linear curve, countdowns, completion at NOW |
| B | `!!!TwichUI/timeflow/Config.lua`, `Catalog.lua`, `Provider.lua`, `Rail.lua`, `Effects.lua`; a feature switch; `TwichUI_Settings/pages/Timeflow.lua` | Move the proven code into the addon; profiles; spellbook catalog; pooling; essential settings; Unlock Mode |
| C | `timeflow/Appearance.lua`, `timeflow/Media.lua`, `TwichUI_Settings/center/Timeflow.lua` | Precision and Minimal presets; Quiet Forged art; Design tab on Canvas |
| D | `timeflow/Lanes.lua`, `Dock.lua`, `Themes.lua` | Command preset, ready dock, per-spell rules, Priest and Druid |
| E | `timeflow/ProviderItems.lua` | Charges, racials, items and trinkets, each only after an in-game test |
| F | tests, performance, native review, register | Release checks |

Developer Lab: the proof and native probe live in Test Lab now; the simulated scenarios (section 12 of the brief) come with stage B, against the real renderer.

## 4. In-game walkthrough (Milestone A)

Restart the game fully (new files). Out of combat:

1. `/tuilab timeflow` turns the proof on. It picks up to 12 spells with a base cooldown of 3s or more.
2. `/tuilab timeflow list`. Add what is missing with `/tuilab timeflow add <spell name>`; add one instant spell with no cooldown (for example Smite) to check the global cooldown never appears.
3. `/tuilab timeflow move` to drag the rail, then run it again to lock.

Then, on a training dummy or a safe mob:

| Check | Expected |
|---|---|
| First cast of an ability in combat | Icon appears to the right and slides left, countdown counts down |
| Cast before the pull, then engage | Keeps moving through combat start and end |
| Instant with no cooldown | Never appears |
| Let one finish | One pulse at NOW, then it fades leftward |
| Two or more cooling at once | Each moves on its own |
| A reset or reduction, if you have one | Icon jumps to the new time |
| `/reload` with a cooldown running | Icon comes back in the right place, no pulse on load |
| Icon against the countdown near NOW | Both reach zero together |

Finish with `/tuilab timeflow report` and screenshot it. `errors` and `blocked actions` should be 0.

## 5. Art still needed

The proof uses flat placeholder lines and game spell icons. For stage C: the flowing time-rail strand (seamless horizontal), the NOW marker and its flare, the completion burst, the history wisp, a small brass icon border, lane marks (Core, Defensive, Utility), Priest motes and Druid leaves, a Timeflow navigation icon and feature-card art.
