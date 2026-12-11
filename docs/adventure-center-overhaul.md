# Adventure Center overhaul (2026-12)

This records the redesign of the Adventure Center into a first-party TwichUI feature: what the brief asked for, where
each requirement is met, how it was checked, what the data and artwork cover, and what is still open. The feature
itself is described in [adventure-center.md](adventure-center.md).

**Design authority.** The six mockups (Overview, Group Finder, Adventure Journal, Loot Index, Readiness, Player Journal
with Run History) set layout and hierarchy. TwichUI's design system (`R.CraftLook`: walnut, espresso, bronze, aged-gold
selection sheets, CraftLook fonts and controls) decides materials and components. Where they differ, CraftLook wins:
no bright gold borders, no glow, no green selection fills, no flat rectangles. Mockup content (names, ratings, counts,
prices, loot) is illustrative and was **not** imported as data.

## Requirements traceability

Status: **Done** (implemented and checked as stated), **Partial** (implemented with a stated gap), **Not done**.
Evidence: **U** unit test (`tests/test_adventure.lua`, `tests/test_adventure_overhaul.lua`), **S** simulator pose with
handler/state checks and a structural screenshot (`tools/simlab/scenarios/adventure.lua`), **R** code review only,
**C** needs the real client (see the checklist below).

| # | Requirement | Where | Status | Evidence |
|---|---|---|---|---|
| 1 | Nine pages with full labels: Overview, Group Finder, Adventure Journal, Loot Index, Readiness, Player Journal, Run History, Progression, Reputation | `Window.lua` (`W.ORDER`, rail) | Done | S (every page pose) |
| 2 | Global search: instances, bosses, items, quests, players | `Search.lua`, header in `Window.lua` | Done | U (search tests), S (`fresh`) |
| 3 | A search result opens the right page at the right place | `Search.Target`, `Journal.Shown {tab, boss}`, `LootIndex.Shown {text}` | Done | U, S |
| 4 | Active filters always visible, each removable, plus clear all | `UI.ChipRow`; Loot Index and Run History | Done | S (`lootboss`, `history`) |
| 5 | Retained hidden boss filter in the Loot Index (bug) | `LootIndex.lua`: the boss filter shows as a chip; **Clear all** and the chip's × clear it | Done | S (`lootboss`: chip shown, removing it clears the filter) |
| 6 | Brand-new character gets immediate value | Overview recommendations from level and side, suggested readiness profile, populated Journal and Loot Index | Done | U (level-20 Horde druid), S (`fresh`) |
| 7 | Every recommendation has an understandable reason; none without evidence | `Recommend.For` reasons; `Top` drops entries with no value | Done | U |
| 8 | Designed, actionable empty states | `UI.Empty` on Overview, Run History, Journal map, Player Journal, Loot Index | Done | S |
| 9 | Overview: personalised dashboard (welcome, character, tiles, recommendations, current run, quests, readiness, wishlist) | `Overview.lua` | Done | S (`overview`, `fresh`) |
| 10 | Group Finder: native actions only, no simulated joining | `Finder.lua` narrows activities only; Search, apply and list stay Blizzard's | Done | R, S (`finder`) |
| 11 | Group Finder: class-coloured names, ratings private | `groupfinder/Window.lua` (class colour in player mode); badge tooltip "Never shared" | Done | S (`finder`) |
| 12 | Journal tabs: Overview, Bosses, Loot, Quests, Map, Preparation, History | `Journal.lua` | Done | S (`journal`, `bosses`, `map`, `loot`) |
| 13 | Journal map uses real art | Forever's dungeon map tiles (`MapExploreData`), by floor; designed empty state when none | Done | S (layout), C (art) |
| 14 | Loot Index refine panel: source, instance, boss, slot, armour, quality, usable, level, wishlist | `LootIndex.lua` | Done | U (slot and armour from reference), S |
| 15 | Upgrade logic not item level alone; never recommend unusable gear | `LootRow.Upgrade` (`GearHints` stat weights), `Loot.UsableBy` | Done | U (usable filter), R (GearHints) |
| 16 | Readiness: suggested starting profile with no setup | `Readiness.Suggest`, `Current`, `KeepSuggestion`; Prep "Keep as my profile" | Done | U |
| 17 | Readiness: unknown checks never count as passed | `Readiness.Evaluate` (`unknownRequired` leaves the denominator; never adds to met) | Done | U |
| 18 | Readiness shopping and withdrawal lists; no invented Market prices | `Prep.lua` lists; prices only from Workshop Market data when open | Done | U (existing) |
| 19 | Player Journal: current party, private data | `People.lua` defaults to Current group in a group; no addon messages | Done | U (no sending), S (`players`) |
| 20 | Dungeon tracker with progress | `Tracker.lua` progress bar; medallions as before | Done | S (`tracker`) |
| 21 | Run summary and review prompt | `Tracker.lua` summary card, optional reminder line | Done | S (`summary`) |
| 22 | Run History: filters, details, group with private ratings, actions | `History.lua` | Done | S (`history`) |
| 23 | Progression: level, coming up, completed, wishlist goals, quests, keys | `Progress.lua` | Done | S (`progression`) |
| 24 | Reputation: standing, how to earn, where, rewards | `Progress.lua`; standing from `C_Reputation.GetFactionDataByID`, else Unknown | Partial: rewards only for one faction (see data audit) | S (`reputation`), C (standing) |
| 25 | Provenance on every fact: Forever / Seen / Reference / Unknown | `UI.PROVENANCE`, Journal banner, Loot rows, Reputation | Done | S, R |
| 26 | Shared state between pages | One wishlist, profile, run, Player Journal; `W.Open(page, arg)` | Done | S (cross-page buttons) |
| 27 | Preserve SavedVariables; safe migrations | Schema unchanged (`Store.VERSION` 1); new data is computed, not stored. `KeepSuggestion` writes an ordinary profile | Done (no migration needed) | U (existing load and migration tests) |
| 28 | Fixtures deterministic and never shown to users | Fixtures live only in `tools/simlab/scenarios/adventure.lua` | Done | R |
| 29 | Real artwork, not geometric stand-ins | Painted banners from the Group Finder art; registry icons; Forever map tiles | Partial: see artwork inventory | S (layout), C (look) |
| 30 | Interactive text is native UI text | All labels are FontStrings; no text baked into art | Done | R |
| 31 | Turning the feature off leaves nothing running | unchanged `A.Stop` path | Done | U, S (`disabled`) |
| 32 | Reduced scale fits without clipping | Window scales to the screen | Done | S (`small`, 1280×800 at 0.72) |
| 33 | Visual verification in the simulator | Every page posed and reviewed | Done (structural) | S; colours, fonts and art need C |

## Data audit

Reference data is original TwichUI data written from general knowledge of the 1.12 game. It is **Reference
(unverified on Forever)** until the client confirms it. Counts at the time of writing:

| Set | Count | Notes |
|---|---|---|
| Instances with reference data | 26 (20 dungeons, 6 raids) | Blackwing Lair (469) and Naxxramas (533) are added by the merge because the Forever map inventory does not list them; everything else extends a Forever instance |
| Bosses with notes | 210 | 99 also have role tips (tank, healer or damage) |
| Loot rows | 366 | with slot, quality and armour or weapon type |
| Quests | 141 | only 21 carry a quest ID; the rest match the quest log by name |
| Wings | 5 instances | Scarlet Monastery, Maraudon, Dire Maul, Stratholme, Naxxramas |
| Factions | 7 | only Hydraxian Waterlords lists item rewards; the others describe rewards in words |
| Supplies | 66 consumables, 24 class reagents | used by the suggested readiness profile |

Known gaps and corrections:

- **Corrected:** Hand of Justice was attributed to a single Blackrock Depths boss; it is a trash drop and now has no boss.
- **Sparse:** Onyxia (1 boss, 19 rows) and Ruins of Ahn'Qiraj (509: 1 loot row, 1 quest) are thin; the Stockade (34),
  Blackfathom Deeps (47) and Shadowfang Keep (43) have few loot rows.
- **No role tips:** Stockade (34) and Dire Maul (429).
- **Quest IDs:** 120 of 141 quests have no ID, so "Completed" can only be known for the 21 that do; the others say
  "Not started" or "In your log" from the log, and "Unknown" otherwise.
- **Faction rewards:** six of seven factions have no itemised rewards.
- **Not verified on Forever:** every reference fact. The window says so, and a client item name that differs from the
  reference name drops the item from recommendations.

## Artwork inventory

| Art | Source | Where used | Status |
|---|---|---|---|
| 25 dungeon banners, 512×256 TGA | TwichUI's own Group Finder paintings (`assets/groupfinder-*-source.png`, documented in `assets/groupfinder-art.md`), cut by `tools/make_adventure_art.py` | Journal banner, recommendation cards, Group Finder strip | Done |
| 4 Forever dungeon banners (Alcaz Prison, Blackmaw Hold, City of Dalaran, Excavation Site) | same tool, Forever dungeon sheet | as above | Done |
| `banner-dungeon-entrance` | neutral painting from the same sheet | any dungeon without its own | Done |
| `banner-raid` | the neutral painting, darkened | every raid but Zul'Gurub | **Stand-in**: no dedicated painting for Molten Core, Onyxia, Blackwing Lair, AQ20, AQ40 or Naxxramas |
| Dungeon maps | Forever's own map tiles via `R.MapExploreData` | Journal Map tab | Done where Forever has a map; designed empty state otherwise |
| Navigation and card icons | TwichUI icon registry (`R.Icons`) | rail, cards, empty states | Done |
| Boss portraits | none | Bosses tab uses a numbered medallion | **Missing**: Forever has no Encounter Journal art to draw on, and none was painted |
| Faction crests | none | Reputation uses the registry icon | **Missing** |

The banners total about 11 MB of uncompressed TGA. Rebuild them with:

```bash
python3 tools/make_adventure_art.py
```

## Screenshots

Captures are in [evidence/adventure-center/](evidence/adventure-center/): the simulator's pages after the overhaul next to the
same pages before it. They are **structural**: the simulator runs without game assets, so fonts fall back to Friz
Quadrata and textures, icons and map tiles are missing or flat. They show layout, states and wording, not colours or art.

## Test results (2026-12-11)

| Check | Result |
|---|---|
| `python3 tools/test_runner.py feature adventure --profile cloud` | PASS: 64 tests, 3 simulator suites |
| `python3 tools/test_runner.py fast adventure` and `fast group-finder` | PASS (3 and 4) |
| `SIMLAB_ASSETS=0 bash tools/simlab/run.sh adventure` | 17 of 17 poses PASS, 10 to 32 checks each |
| `SIMLAB_ASSETS=0 bash tools/simlab/run.sh groupfinder` | 7 of 7 poses PASS, 77 to 80 checks each |
| Screenshot review | every page reviewed; fixes made for wrapping, clipping, stretched art, card titles, the Readiness subline and the boss title |
| Real client | **not tested** |

## Limitations

- No Encounter Journal on Forever: boss notes, order and loot are reference data, and boss portraits are missing.
- Reputation standing, quest completion and key ownership depend on what the client reports; anything it cannot report
  says Unknown.
- Other players' deaths need the combat log, which Forever does not expose; only your own deaths count.
- Market prices appear only as estimates from the Workshop's Market data, and only when it is open. Nothing is bought,
  withdrawn, repaired or moved for you.
- On the Group Finder strip, the compact cards show one line of reasons, which the client cuts short with an ellipsis
  when it is long; the full reasons are on the card's tooltip and on the Overview.
- The simulator proves layout and handlers, not the look: colours, fonts, artwork, map tiles and real events still need
  the real-client check below.

## Real-client acceptance checklist

1. **New character.** A level 10–20 character with no saved data: `/tui adventure`. The Overview greets them by name,
   shows four recommendations for their level and side, each with reasons, and a readiness percentage from the
   suggested profile.
2. **Search.** Type "ogg", pick the boss. The Journal opens on Ragefire Chasm's Bosses tab with Oggleflint selected.
   Type an item name and press Enter; the Loot Index opens searched for it.
3. **Loot filters.** In the Journal pick a boss, then **Loot in Loot Index**. A "Boss: …" chip is shown; its × clears
   it. **Clear all** removes every chip and the list fills again.
4. **Upgrades.** With stat weights set, an item marked **Likely upgrade** has a tooltip naming stat changes. A plate
   item on a druid is never marked.
5. **Readiness.** The suggested profile lists items you can use at your level. **Keep as my profile** saves it. An item
   in the bank before the bank was opened shows as unknown and the percentage does not count it as ready.
6. **Art.** Banners show painted art, not stretched, with text readable over them. The Map tab shows the dungeon's map
   tiles and floor buttons where Forever has a map.
7. **Group Finder.** **Find group** narrows activities; nothing searches, applies or lists by itself. Player names are
   class-coloured; a rated leader shows your private stars.
8. **Run.** Kill a boss. The tracker's bar and medallions update; the run chip says "In a run · 1/n". Leave: the summary
   appears; **Review group** opens the Player Journal on that run.
9. **Run History and Progression.** The run is listed with its bosses, loot and group; Progression counts the dungeon
   as completed when every required boss died.
10. **Reputation.** Factions you have met show your standing; others say Unknown.
11. **Combat.** Open and close the window in combat. No `ADDON_ACTION_BLOCKED`.
12. **Off.** Turn the Adventure Center off. The Group Finder opens on its own and nothing else runs.

## Change summary

- New window shell: nine pages, global search, character and run chips, CraftLook materials throughout.
- New pages: Run History, Progression, Reputation. Rebuilt: Overview, Group Finder strip, Adventure Journal (seven
  tabs), Loot Index (refine panel and filter chips).
- Reference data extended to 26 instances, with boss notes and role tips, typed loot, quests, factions and supplies,
  merged at build time with provenance.
- Recommendations by level, side, wishlist, quests, reputation and history, each with its reasons.
- Readiness suggests a profile with no setup and never counts an unknown check as passed.
- Painted banner art for every dungeon, built from TwichUI's own Group Finder paintings.
- Bugs fixed: hidden boss filter kept in the Loot Index; `UnitClass` result truncated by an `and` (class-dependent
  readiness and usable filters saw no class); Hand of Justice attributed to a boss; readiness at 100% while items were
  short.
