# TwichUI add-on audit

A working list of optimizations, likely bugs, memory growth and hardening. Tick items off here as they are done.

- **Audited:** 2026-12-24, combined 2.6 work (`claude/project-thread-hu0frg`, `4bad392`).
- **Method:** pattern searches over the whole add-on (addon messages, events, timers, per-frame scripts, saved data, hooks, secure buttons), then reading the code behind each hit that looked risky. This was not a line-by-line review.
- **Not done:** no in-game run, no profiling and no simulator run. Performance impact below is reasoned from the code, not measured.
- **Skipped on purpose:** the Support Center Performance tab and its timing engine (audited separately), third-party libraries, and the Test Lab, Developer Lab and load-test tools.
- **Second pass:** 2026-12-24, after `0caebd2`. Covered Workshop events and caches, Settings Center page listeners, and the 2.6 code (unlock, support, Timeflow, Auraweave, Echoes, rule builders), looking for per-frame and per-event work, growing memory and hidden pages that keep working. Findings are A20 to A22.
- **Not covered:** Layouts and Layout Wizard (being removed).

**Status:** `[ ]` open, `[x]` done, `[-]` rejected.
**Evidence:** **Confirmed** means the behavior was read in the code (or a test showed it). **Suspected** means it depends on the game client or on load that was not measured.
**Effort:** S is under an hour, M is a few hours, L is a day or more.

Paths are relative to the repository root. `T/` means `!!!TwichUI/`.

## Summary, highest priority first

| Status | ID | Area | Finding | Evidence | Effort |
|---|---|---|---|---|---|
| [x] | A01 | Hardening | Any player's whisper is unpacked before any switch, rate or size-after-unpack check | Confirmed | M |
| [x] | A02 | Hardening | An accepted setup transfer has no size limit | Confirmed | M |
| [x] | A03 | Memory | Every player who offers a setup is remembered for the whole session | Confirmed | S |
| [x] | A04 | Memory | The error recorder's lookup table grows without limit | Confirmed | S |
| [x] | A05 | Tests | Two tests fail on the combined branch | Confirmed | S |
| [x] | A06 | Performance | Fishing throws away its price cache on every item-info event | Confirmed (cost suspected) | S |
| [x] | A07 | Saved data | Received setups pile up in saved data with no cap | Confirmed | M |
| [x] | A08 | Hardening | Setup sharing does not guard against restricted ("secret") values | Confirmed gap, effect suspected | S |
| [x] | A09 | Bug | A malformed setup offer is stored and can raise errors later | Confirmed | S |
| [ ] | A10 | Performance | Download and install size: 112 MB of the add-on is uncompressed dungeon maps | Confirmed | M |
| [x] | A11 | Performance | Action bar glows listen to every unit's auras while in a group | Confirmed (cost suspected) | S |
| [x] | A12 | Performance | Echoes of Faith slot display allocates a log row on every aura event | Confirmed | S |
| [x] | A13 | Bug | A failing navigation ticker reports an error every frame | Confirmed | S |
| [x] | A14 | Cleanup | Eight messenger textures appear unused | Suspected | S |
| [-] | A15 | Repository | 37 MB of generated test output is committed | Confirmed | S |
| [ ] | A16 | Maintainability | Several files are over 2,000 lines | Confirmed | L |
| [ ] | A17 | Hardening | Multi-part addon messages are buffered before TwichUI can check them | Suspected | M |
| [ ] | A18 | Memory | Large map textures may stay loaded after their window closes | Suspected | S |
| [x] | A19 | Hardening | Two places write the global `_` | Confirmed | S |
| [x] | A20 | Performance | Junk marking rescans all bags on every item-info event | Confirmed (cost suspected) | M |
| [x] | A21 | Performance | Echoes of Faith trackers allocate a closure on every aura event | Confirmed | S |
| [x] | A22 | Performance | Timeflow rereads the spellbook once per changed action slot | Confirmed (cost suspected) | S |
| [x] | A23 | Memory | A refused Echoes slot build leaves a new container behind on every group change | Confirmed (simulator) | S |

Suggested order: A01 to A04 together (they are small), then A19, A05, A06 and A07.

## Details

### A01. Unpacking happens before any gate
- **Where:** `T/setup/Share.lua:1196-1215` (`OnControl`), `:84-90` (`Decode`), `:36` (`MAX_CONTROL = 65536`).
- **Why it matters:** the message is decompressed and deserialized first, and only then are the sharing switches, message type and addressee checked. So it happens even with sharing turned off, and for senders who are strangers. There is no per-sender rate limit, unlike Pins, Pings, Vendors and Guild Locations. DEFLATE can expand about 1000 to 1, so one 64 KB message could unpack to tens of MB in a single frame and freeze the game.
- **Fix:** add a per-sender token bucket before `Decode` (copy the `Take` pattern in `T/pins/Sync.lua`). Drop whispers outright when sharing, group check and report receiving are all off. Consider a much smaller size cap for senders who are not in your group, guild or trusted list. LibDeflate has no output limit, so the input cap and rate limit are the real defenses.

### A02. Setup transfers have no size limit
- **Where:** `T/setup/Share.lua:1237` (`OnLane`), `:168` (`DecodeBig`), `:1272` (limits passed only for layout packages).
- **Why it matters:** layout packages are bounded while arriving and while unpacking. Ordinary setup transfers are not: after Accept, or automatically from a trusted sender, the lanes and the unpacked result can be any size.
- **Fix:** reuse the layout path's `laneBytes` cap and `limits` table for setup transfers, with a generous maximum based on the largest real setup. Keep the 2.5 compatibility rule for whole-setup sharing.

### A03. Incoming offers are never removed
- **Where:** `T/setup/Share.lua:946` and `:1087` add to `SH.incoming`; nothing ever removes an entry.
- **Why it matters:** each entry keeps the whole offer table. Many senders, or one sender with a huge offer, grow memory until reload. Each new offer also opens a prompt or card.
- **Fix:** drop entries some minutes after they reach `done`, `failed` or `declined`, cap how many are held, and rate-limit offers per sender.

### A04. Error recorder lookup grows without limit
- **Where:** `T/support/Capture.lua:34` and `:398` (`recent[key] = inc`).
- **Why it matters:** the key is the whole message plus stack (up to about 8 KB). An error whose text changes each time (a time, a count, an address) adds a new key every time. The incident list is pruned, but `recent` is only cleared by Clear or Remove. The burst limit still allows about 9,000 new keys an hour.
- **Fix:** cap `recent` (wipe it when it passes a few hundred entries), or key it by the fingerprint.

### A05. Failing tests
Full offline run on `0ea7bd3`: 446 passed, 5 failed (569 s). The branch then moved to `4bad392`; the five failures were rerun there and three now pass. The other 446 were not rerun.
- [x] `tests/test_gear_window.lua`: `TwichUI_Settings/center/Materials.lua:13` indexes `R.DesignTheme`, which the test's mock never loads. Likely a test fix (load the design files), not a game bug.
- [x] `tests/test_layout_wizard_ui.lua:231`: the check "title, a short description and traits" fails. Not yet investigated, so it could be a stale expectation or a real regression.
- **Done:** both were stale tests. The gear window mock now loads the design tokens. The wizard check still expected "centre" after the text was respelled "center", so there was no regression.

### A06. Fishing price cache reset on every item-info event
- **Where:** `TwichUI_Fishing/Economy.lua:199` registers `E.Invalidate` (`:26`) for `GET_ITEM_INFO_RECEIVED`.
- **Why it matters:** the game fires this once per item as data arrives, often hundreds in a burst (bags, auction house, tooltips from any add-on). Each one empties the cache and queue and repaints listeners, even for items Fishing does not care about.
- **Fix:** react only to item IDs that are actually waiting, or coalesce into one invalidation per second, and do nothing while Fishing is not shown.
- **Done:** an item is read again only when its own details arrive, and a burst repaints once.

### A07. Received setups are kept forever
- **Where:** `T/setup/Share.lua:925` (`ST.db.received[key] = pack`); only a manual delete removes one (`T/setup/Setups.lua:790`).
- **Why it matters:** each is a full copy of another player's settings, one per sender and feature scope. Saved data grows, which slows login, logout and reload.
- **Fix:** keep the newest N (for example 10) or show the size and offer to clear old ones. This deletes user data, so Rich should choose the rule first.

### A08. No restricted-value guard in setup sharing
- **Where:** `T/setup/Share.lua:1196`, `:1237`, `:1346` (`CHAT_MSG_ADDON`).
- **Why it matters:** Pins, Pings, Vendors and error sharing all check `issecretvalue` on `text` and `sender` first. These three do not. If the client hands over restricted values during an instance restriction, indexing `LANE_SET[prefix]` or calling string methods raises an error on every message.
- **Fix:** add the same early return the other modules use.

### A09. Setup offers are not validated on arrival
- **Where:** `T/setup/Share.lua:935-952` (`handlers.offer`) stores the offer after only checking `tables` is a table. `WantList` (`:810`) later indexes each entry; `T/setup/Window.lua:2428` formats `offer.addons` with `%d` on the fallback prompt.
- **Why it matters:** a damaged or hostile offer causes an error and the red "Something went wrong" chat message instead of being dropped. Layout offers are already checked field by field.
- **Fix:** run `Validate(msg.tables)` and type-check `id`, `label`, `addons` and `bytes` before storing; drop the offer otherwise.

### A10. Art size
- **Where:** `T/media/adventure/cartography/` (112 MB; single files up to 12 MB). Shipped folders total about 360 MB, of which about 330 MB is art, sound and fonts (`python3 tools/asset_audit.py`). 1,727 of 1,729 TGA files are uncompressed.
- **Why it matters:** large installed size and slow updates, and each map shown loads 6 to 12 MB of texture memory. The download is zipped, so it is smaller than installed (one sample map zipped to 65%).
- **Fix:** convert the maps and other large art to a compressed texture format the client accepts, then compare in game. Test a few files first, since quality and support need a real-client check.

### A11. Unfiltered aura events for group glows
- **Where:** `T/glows/Controller.lua:349` (`groupFrame:RegisterEvent("UNIT_AURA")`), `:523`.
- **Why it matters:** while out of combat in a group this runs for every unit, including nameplates, then filters by name. Each party or raid change schedules a full (coalesced) evaluation.
- **Fix:** register party units with `RegisterUnitEvent` on a few small frames, and measure before doing more for raids. It is already off in combat and when group buffs are off.
- **Done:** one frame per party or raid unit, so nameplate and other auras never reach the add-on. Needs an in-game check in a group.

### A12. Allocation per aura event in the Echoes slot display
- **Where:** `T/echoes/Slots.lua:101-107` (`Record`), called at `:176`.
- **Why it matters:** two new tables per aura event to keep a 20-row diagnostic log, including in combat. Only when the slot display option is on.
- **Fix:** record only while diagnostics tracing is on, or reuse the 20 rows.
- **Done:** the 20 log rows are reused.

### A13. Navigation ticker error flood
- **Where:** `T/nav/Nav.lua:813-815`.
- **Why it matters:** a ticker that fails is called and reported again every frame while a destination is set. That floods the error window and allocates constantly.
- **Fix:** report once and remove the ticker, as `T/npcs/Minimap.lua` and `T/timeflow/Main.lua` already do.
- **Done:** each failing ticker is reported once. It keeps being called, so a passing fault recovers.

### A14. Possibly unused art
- **Where:** `T/media/echoes/messenger/Messenger{Comet,Dissolve,Ember,Trail}_{128,256}.tga` (about 1.3 MB).
- **Why it matters:** the asset audit finds no reference. The paths could be built at run time, so check the messenger code before removing.
- **Fix:** confirm, then move them to `assets/archive/`. The audit also lists five auction textures as "kept but unsure".
- **Done:** nothing draws these four (`MessengerArt.lua` only builds Core, Halo, Wisps, Dust and Arrival). Moved to `assets/archive/`.

### A15. Generated test output in git
- **Where:** `test-output/` (340 tracked files, 37 MB). `docs/` is 239 MB and `.git` 783 MB.
- **Why it matters:** slower clones and noisy searches (old copies of settings pages show up beside the real ones). It does not ship, because `.pkgmeta` ignores it.
- **Fix:** `git rm -r --cached test-output` and add it to `.gitignore`. Do not rewrite history.
- **Rejected:** this finding was wrong. `test-output/` is already ignored and CI refuses new files there. The 340 tracked files are history kept on purpose by `docs/audits/repository-evidence-cleanup.md`, and docs link to them.

### A16. Very large files
- **Where:** `T/adventure/Journal.lua` (3,402 lines), `T/setup/TwichConfig.lua` (3,218), `T/setup/Window.lua` (2,751), `T/modules/RestedXPSkin.lua` (2,693), `TwichUI_Settings/Window.lua` (2,658).
- **Why it matters:** harder to review and change safely.
- **Fix:** split only when a file is being worked on anyway.

### A17. AceComm reassembly is unbounded
- **Where:** `T/libs/AceComm-3.0` joins multi-part messages before any TwichUI size check runs.
- **Why it matters:** a sender could stream parts and never finish, or send one very large message. The game's own message throttle limits the rate, so the practical risk looks low.
- **Fix:** none without wrapping or patching the library. Revisit if A01's limits are not enough.

### A18. Map textures after closing
- **Where:** `T/adventure/Cartography.lua:41` sets the map textures; no `SetTexture(nil)` was found in the map windows.
- **Why it matters:** the last map viewed may stay in texture memory. This is at most a few textures, not a growing leak.
- **Fix:** measure in game first; if it matters, clear the textures on hide.

### A19. Accidental global `_`
- **Where:** `T/npcs/FilterMenu.lua:312`, `TwichUI_Settings/pages/Fishing.lua:58`.
- **Why it matters:** writing a global from add-on code can spread taint to game code that reads `_`, which shows up as hard-to-trace blocked actions.
- **Fix:** declare `local _` in each place.
- **Done:** both places now avoid the global.

### A20. Junk marking rescans on every item-info event
- **Where:** `TwichUI_Workshop/Junk.lua`, the `OnEvent` in `J.Start` and `J.Request`.
- **Why it matters:** with vendor junk marking on, every `GET_ITEM_INFO_RECEIVED` (tooltips, chat links, Auction House browsing) queues a full bag scan half a second later and cancels one already running. A steady stream repeats the work and can keep a scan from finishing.
- **Done:** batched. The scan waits for half a second without new item records, and at most two and a half seconds, then runs as before. What gets marked is unchanged, and nothing is sold while it is waiting. A stream that never pauses can still cancel the scan while it runs, as it did before.

### A21. Closure per aura event in the Echoes trackers
- **Where:** `T/echoes/Slots.lua`, `T/echoes/Native.lua`, the event handlers.
- **Why it matters:** `UNIT_AURA` fires for every unit, nameplates included, and each one built a new function before the unit was checked. That is steady garbage in raid combat.
- **Done:** each uses one named handler.

### A22. Timeflow rereads once per changed slot
- **Where:** `T/timeflow/Main.lua`, `OnEvent`.
- **Why it matters:** `SPELLS_CHANGED` and, with item tracking on, `ACTIONBAR_SLOT_CHANGED` arrive in bursts (a stance change moves many slots), and each one reread the spellbook and action bars.
- **Done:** a burst is now one reread on the next frame.

### A23. Refused slot build is retried forever
- **Where:** `T/echoes/Slots.lua`, `BuildAll`.
- **Why it matters:** when the client refuses the build, the container already made cannot be destroyed, and every group change, loading screen and end of combat made another.
- **Done:** a refused build is tried once more when a fight ends, reusing the same container, and not again until a reload. Nothing is built during a fight.

## Checked and looked sound
- Saved-data loading, repair and newer-version protection (`T/Persist.lua`).
- The event bus: errors are isolated and listeners can unregister safely while an event is delivered.
- Pins, map pings and Vendors messages: group checks, rate limits and size caps. Guild Locations was only skimmed.
- Retention limits on Chronicle, gold ledger, Adventure Center runs and players, vendor list, price history and error incidents.
- Backup-string import: piece and total size limits.
- Syntax: every Lua file compiles with `luac5.1`. No missing files in any `.toc`.
- No `loadstring` of received data. The only unintended global writes found are in A19.

Second pass: Settings Center pages and editors drop their listeners and tickers, or check visibility, when hidden. Workshop page listeners are removed on hide, and its item, price and strategy caches are capped. Unlock Mode's per-frame scripts run only while it is open. The Support Center's error, breadcrumb and incident lists are capped.

## Load measurement, 2.6 features (simulator only)

2026-12-24, offline simulator, `os.clock` and Lua heap rise around each call. These are simulator numbers: not the game client, not its C++ aura containers, and not budgets. The timing engine's named scopes don't cover most of these handlers, so each handler was timed directly. The character had no cooldowns, so Timeflow's per-event reads were not measured.

| Job | Time per call | Allocated per call |
|---|---|---|
| Echoes tracker, spell cooldown event | 0.07 ms | 2.4 KB |
| TwichUI event dispatcher, raid aura event | 0.05 ms | under 0.1 KB |
| Timeflow rail, one frame (sample scenes) | 0.005 to 0.03 ms | under 0.1 KB |
| Timeflow rail, arrange (10 a second) | 0.02 to 0.03 ms | 0.1 to 0.2 KB |

No TwichUI handler stood out. The large costs in the same scene (tens of milliseconds on a roster change, a millisecond or more on aura and cooldown events) were in the simulator's copy of Blizzard's frames. The one outlier found was A23. The simulator refuses the Echoes slot and Auraweave aura buttons, so their drawing cost still needs an in-game check.
