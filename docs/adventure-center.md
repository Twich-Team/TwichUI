# Adventure Center

One TwichUI window for planning, finding and remembering dungeon and raid runs on WoW Forever. It extends
TwichUI's Group Finder; it is not a separate addon. Open it with `/tui adventure`
(or `/tui adventure finder|journal|loot|readiness|players|history|progress|reputation`), from the run chip, or from the
settings page **Adventure Center**.

The loop it serves: **discover → plan → prepare → find a group → adventure → review → progress**. A brand-new
character gets useful content at once: recommendations from its level and side, a suggested readiness profile, and
populated journal and loot pages, all with no setup.

The [December 12 premium pass](adventure-center-premium.md) records the current experience, source inventory, captures
and live-client acceptance checks. The earlier implementation is documented in [adventure-center-overhaul.md](adventure-center-overhaul.md).
The [Forever API audit](adventure-center-api-audit.md) documents client behavior and fallbacks.
The [gameplay acceptance tracker](adventure-center-acceptance.md) records live checks, defects and their verification status.

## Window

1240×800 at scale 1, scaled down to fit smaller screens. Materials and controls come from `R.CraftLook` (walnut rail,
espresso content, bronze rims, aged-gold selection sheets); there are no flat green selections and no glow.

- **Header.** Title, a global search box, the character chip (class-coloured name, level, race and class), the run chip
  ("In a run · 2/5" or "Run paused · 2/5"; click for the tracker), settings and close.
- **Search** covers instances, bosses, items, quests and players in your Player Journal (2 letters or more, up to five of each kind,
  prefix matches first). A result opens the right page at the right place: a boss opens the Journal's Bosses tab on that boss,
  an item the Loot Index searched for it, a player their journal entry. **Enter** opens the first result.
- **Rail.** Nine pages with full labels and registry icons: Overview, Group Finder, Adventure Journal, Loot Index,
  Readiness, Player Journal, Run History, Progression, Reputation.
- **Shared state.** One wishlist, one active readiness profile, one run and one Player Journal feed every page;
  pages hand each other an argument (`W.Open(page, arg)`) rather than copying state.

## What each page does

| Page | What it does | Never does |
|---|---|---|
| Overview | "Welcome, name", the character line, four stat tiles (wishlist, readiness, runs, players met), up to four recommendation cards with artwork and their reasons, your adventure (current or last run, earlier runs), dungeon quests, readiness and the wishlist. Every empty panel says what to do next and has a button for it. | Recommend without a checkable reason; show a number it cannot back. |
| Group Finder | A "Suggested for you" strip (can be hidden) above TwichUI's embedded Group Finder. **Find group** on a card narrows the activity selection; **Search** stays a click. **Blizzard Group Finder** opens the native one. | Search on a timer, join, apply, list or delist for you. Those stay in Blizzard's own flow. |
| Adventure Journal | A catalogue (search, All/Dungeons/Raids, Around my level) and per instance a painted banner, level range, provenance and actions, with tabs **Overview · Bosses · Loot · Quests · Map · Preparation · History**. Bosses carry their note and role tips; Map shows Forever's own dungeon map art by floor; Preparation is the suggested kit for that instance. | Show a boss as defeated unless this character's current run saw it. |
| Loot Index | A Refine panel (source, instance, boss, slot, armour type, quality; usable by me, around my level, wishlist only) and a chip row that shows every active filter, each with its own ×, plus **Clear all**. Rows show source, type, provenance and an upgrade hint from your stat weights. | Hide a filter; recommend gear you cannot use; call something an upgrade from item level alone. |
| Readiness | A profile suggested for your level and class, with bandages based on First Aid rank and ammunition matched to the equipped ranged weapon when available. **Keep as my profile** saves the suggestion. Select a saved profile or return to **Automatic for this character**. Preparation opened from an instance shows a preview. | Count an unknown check as passed; buy, withdraw, move or sell anything. |
| Player Journal | Your private ratings (1–5), tags, notes and shared runs. **Current group** includes teammates with no saved review. **Run History** opens the corresponding records. **Forget player** removes the journal entry. | Share, publish, aggregate, rank, kick, decline or invite. |
| Run History | Illustrated, searchable runs with instance, character, content and outcome filters. The selected run has **Summary**, **Loot**, **Party** and **Quests** tabs. Party review opens the Player Journal on that run, and recorded loot can be wishlisted. | Invent kills or loot it did not see. |
| Progression | Level and experience, dungeons coming up and completed (from your own runs), wishlist goals (have it / wanted / unknown), dungeon quests, and keys and attunements. | Mark a key or attunement as done when the client cannot tell; it says Unknown. |
| Reputation | Factions tied to dungeons and raids: your standing when the client reports it, else "Unknown", how to earn it, where (Journal buttons), and rewards with whether your standing reaches them. | Guess a standing. |

Item names load lazily (`C_Item` callbacks). A row shows **(loading)**, then the client's name; if the client's
name differs from the reference name the row says **(reference said …)** and is left out of recommendations.

### Quest planning

**Map** opens the known destination's world map. **Pin** marks the location while keeping active guidance. The main quest action says **Switch route** if starting guidance would replace the current TwichUI destination.

Select a quest in Adventure Journal → Quests, then open **Quest tree** to see its linked steps and branches. The
legend distinguishes requirements from reference follow-ups. Select any named card to read its objectives, rewards,
pickup and turn-in details alongside the tree. **Quest list** returns to search with the current quest selected.
Progress comes from your character's client and reads **Status unknown** when the client can't report it.

### Recommendations

`Recommend.For` scores each instance from evidence only and keeps the reasons it used: level fit ("Suits level 20
(13–18)", "Opens up soon"), side (the entrance and quests favour the other faction: lower), wishlist drops, quests in
your log, reference quests for your level, reputation rewards not yet reached, "Not run yet on this account", and a
penalty while you are saved there. A card shows up to three reasons; one with no reason is not shown.

### Upgrade hints

The Loot Index and Journal use `R.GearHints.Judge` (your stat weights against what you wear): **Likely upgrade**,
**Possible upgrade** or **Fills an empty slot**, with a tooltip naming the stat changes. Item level alone never makes an
upgrade, and an item the client marks as unusable for you (red text) or whose armour class you cannot wear is never
called one.

## Readiness and bank supplies

An explicitly selected profile belongs to the current character. Other characters start with automatic suggestions until they choose a profile. A contextual preview has its own **Return to my profile** action.

The score measures checkable required gear, space and supplies. Optional items and unreadable checks are listed separately. A supply counts as ready when enough is in your bags. The bank reading is saved per character when you open the bank. An incomplete reading shows observed stock, and its shopping list marks possible purchases as upper bounds. Open the bank again to update an old or partial reading. The Auction House action fills the native search field when it is open. Market estimates come from Workshop data when available.

## Run tracker and summary

The Tracker (`TwichUIAdventureTracker`) appears in party dungeons and raids when **Show the run tracker in dungeons and raids** is on. Compact mode places the dungeon name and progress, up to five boss portraits, and icon-and-value statistics on one row. Defeated encounters keep their portraits with a red X. Expanded mode shows the larger dungeon art, numbered portraits, and labeled statistics. Hover an encounter for its status or select the overflow count to open the full Bosses tab.

Open **Settings → Adventure Center → Tracker** to arrange the floating display. Drag a component from the library or use **Add component**. Drag its handle to reorder, select its row to configure it, or use the inspector’s move buttons. Choose Horizontal or Multiple rows in Appearance. Minimal, Compact, Tank, Questing and Detailed are starting layouts. Custom restores the last edited composition for the selected surface. The demonstration run stays in Settings.

Background opacity defaults to 40%. At 0%, text, icons, encounter portraits and Dungeon Routes instructions remain visible over the game. Position, scale and appearance carry over from the previous settings. An existing tracker keeps its compact or expanded presentation until its layout is edited. Its gear opens the quick appearance panel before editing, then opens the Layout Designer once a layout has been saved. Drag the floating tracker to move it unless locked. Right-click for Run Summary, Tracker settings and Dungeon Routes commands.

- **Identity.** A run is the character plus instance plus difficulty plus an inferred lockout window. `/reload` and
  re-entering continue the same run (`TwichUIAdventureDB.active`). A reset message from the system, a kill of an already-killed boss, or
  the lockout expiry starts a new one. A run you leave with some, but not all, required bosses dead ends as a
  **partial clear** when it is replaced or expires. A run outside the instance can still be **paused** while it is eligible to resume. The displayed duration pauses at departure and stops at the last required kill once a clear is recorded.
- **Late joins.** Party members who join after the first kill are marked as late joins in the summary. If you join a group
  that is already under way, the bosses killed before you arrived show as "Not yet". Forever has no API that reports
  the instance's earlier kills to a newcomer, and TwichUI never claims a kill it did not see.
- **Kills.** `BOSS_KILL` and a successful `ENCOUNTER_END` are combined and de-duplicated by encounter, then matched by
  observed encounter ID or by name. A wipe records nothing. A kill that matches no listed boss counts as "+N other".
- **Gold.** Only `PLAYER_MONEY` increases backed by a loot-money chat line count. Changes while a merchant, the
  auction house, mail, trade, the bank or the guild bank is open (`PLAYER_INTERACTION_MANAGER_FRAME_SHOW` types 1, 5,
  8, 17, 21, 67) are excluded, and so is any decrease.
- **Loot.** `ENCOUNTER_LOOT_RECEIVED` (who got what from which boss) and your own `CHAT_MSG_LOOT` lines. Each item is
  counted once. Secret chat values are ignored.
- **Deaths.** `PLAYER_DEAD`, yours only. Other players' deaths need the combat log, which Forever does not expose.
- **Summary.** An illustrated snapshot appears when you leave a run with a recorded kill or loot, and when you finish every required encounter. **Run summary so far** opens it during tracking. The snapshot includes time, encounters, gold, deaths, quest progress, loot and the party. **Rate group…** opens the private review, and **Run History** opens the full record. The optional reminder changes the party heading to **Rate your teammates**.

## Group Finder row indicators (opt-in)

With recruitment notices enabled, **Review new recruits** on the result list opens the next unread role match. A listing must still match the current filters. Opening it acknowledges the notice and leaves contact as a separate action. A single-dungeon selection shows its artwork and Journal and Readiness links even before searching.


Both are off by default. They only add a small marker to TwichUI's own rows; they never change Blizzard's buttons.

- **Wishlist count** (**Mark listings with your wishlist drops**): the number of wishlist items that drop in that listing's dungeon. Shown only when the listing
  names exactly one activity that maps to a known instance; an unknown activity shows nothing.
- **Your rating** (**Mark leaders you have met**): your own stars, or "Met ×N", for a leader or solo player in your Player Journal. A name that matches
  more than one record says **Name match?** rather than guessing. The tooltip ends "From your private Adventure Center records. Never shared."

## Saved data

| Where | What | Version |
|---|---|---|
| `TwichUIAdventureDB` (account-wide) | wishlist, players, runs, `active`, observed encounters and drops, per-character bank readings, readiness profiles | `version = 1` (`Store.VERSION`) |
| `TwichUIDB.ui.adventure` (profile) | preferences: what the tracker shows, summary and reminder, badges, tooltips, tracker place, size and lock | follows `TwichUIDB.schema` |

- **Load.** `Store.Load` validates every record; damaged ones are dropped one by one, never the whole file. Data from a
  newer version, or data that fails to load, is held: kept as it was, never written. The session uses a private
  copy, and the window footer says so.
- **Retention** (`Store.LIMITS`): 300 runs or 400 days (the active run is always kept), 120 loot lines and 40 party entries
  a run, 30 shared runs a player, 600 wishlist items, 24 profiles of 40 items, 2,500 observed drops, 600 encounters.
  Everyone you finish a run with gets an unrated record holding your runs together. Ratings, tags and notes are only
  ever yours to add. At 3,000 records nobody new is added, and the page says it is full rather than forgetting anyone for you.
- **Privacy.** The name starts with `TwichUI`, so configuration sharing, setups and own-settings backups never read it.
  Nothing in the Adventure Center sends an addon message. Preferences in `TwichUIDB.ui.adventure` are shared like other
  settings, except the tracker's place and size (`TC.LOCAL`).
- **Names.** Forever's `UnitName` second return is a surname, not a realm. Records are keyed by the full name as the client
  gives it, plus GUID when available. Names are never split.

## Provenance

Every fact carries one of four marks, and the window says which (`UI.PROVENANCE`).

- **Forever**: the instance ID and name appear in TwichUI's Forever-generated map inventory (`map/Data.lua`, build 1.60.1.70450).
- **Reference** (shown as "Unverified" in tooltips): long-standing vanilla facts such as boss order, levels, keys and
  drops, written for TwichUI as plain item IDs and names. These are **not** copied from another addon's tables, routes,
  datasets or artwork. Each one is checked at runtime against the client's item name.
- **Seen**: learned in play by this account. Encounter IDs come from `ENCOUNTER_END`, drops from loot after a kill.
- **Unknown**: the client cannot tell (a standing it does not report, a key it cannot see, a count it cannot read).
  Unknown is shown as such, never counted as passed or done.

Reference data lives in `adventure/data/` (`Dungeons1.lua`, `Dungeons2.lua`, `Raids.lua`, `Factions.lua`,
`Supplies.lua`) and is merged into the Forever-backed catalogue by `Content.Merge` at build time: an instance the
Forever inventory does not name is added only when the reference gives it a name and an order. The mockups used for the
redesign were illustrative; none of their content (names, ratings, counts, prices) was imported.

**Credits and licences.** The reference data is original TwichUI data; nothing came from Forever Dungeon Routes
(GPL, with separate terms for its map art), AtlasLoot, or any other addon. The dungeon art is TwichUI's own
Group Finder paintings, cut into 2:1 banners by `tools/make_adventure_art.py`; raids without their own painting use a
darkened neutral one (see the artwork inventory in [adventure-center-overhaul.md](adventure-center-overhaul.md)).

## Settings

The Tracker tab hosts independent in-game and Data Broker designers. Drag between components to reorder or drop onto a numbered row to move directly there. Selecting a component also makes the row buttons clickable. The preview can show the start of a run, a partial clear or a completed run. Layouts and custom presets are saved locally. Preview choices use sample data and leave the actual run alone.

## DataBroker (optional)

When LibDataBroker is loaded, the **TwichUI Readiness** feed shows the active or automatic profile's status, for example "83% ready · bank 2 · short 1". The tooltip names the profile, lists shortages and shows the bank reading's age. Click the painted shield to open Readiness.

**TwichUI Dungeon Tracker** displays the active dungeon or raid from the same recorded run as the floating tracker. Standard hosts get text, one icon and a detailed tooltip. An idle feed publishes blank text by default and advertises a `hidden` hint. The host decides whether the slot collapses. Enable **Show idle status outside runs** for a visible idle label. Data Broker settings are independent of the floating layout.

The Data Broker designer previews the painted layout, standard text, and inline icons. Hosts that integrate with the feed can render `richText` with static encounter status icons and a compact progress indicator. A host can also call `CreateTrackerView(parent)` and refresh the returned frame on broker attribute updates with `frame:RefreshTracker()`. Hosts that filter update attributes should include `viewRevision` for changes to the painted view, including opacity, scale and layout. The custom frame supports native encounter textures, full bars and multiple rows. The host controls its own slot and determines whether it accepts the painted frame. [LibDataBroker data specification](https://github.com/tekkub/libdatabroker-1-1/wiki/Data-Specifications)

## Performance

All work is driven by events. Bursts (`BAG_UPDATE_DELAYED`, roster changes, loot lines) are debounced. The tracker's
one-second clock runs while the tracker and its time metric are visible. Diagnostics ops: `adventure.tracker`, `adventure.trackerTick`,
`adventure.bank`, `adventure.render`. Gauges: listeners, pending items, runs (`docs/diagnostics.md`).

## Evidence

| What | Evidence |
|---|---|
| Identity, de-duplication, wipes, resets, re-entry, reload resume, late joins, loot, money exclusions, deaths, wishlist, recommendations, badges, ambiguity, ratings, forget, readiness (bags, bank, deficit, stale bank, no Market), migrations, held data, retention, disabled path, no sending | **unit-tested** (`tests/test_adventure.lua`) |
| Reference merge, recommendations for a new character, suggested readiness profile and unknown checks, global search, Loot Index filters from reference slots and armour | **unit-tested** (`tests/test_adventure_overhaul.lua`) |
| The full path (wishlist → find group in the embedded Group Finder → boss kill → tracker → summary → rate → rating shown on a later listing), readiness with bags, bank, deficit and stale bank, every page drawn (including a new character, Journal bosses and map, the Loot Index boss-filter chip, Run History, Progression, Reputation), reduced scale, the disabled path | **simulator-tested** (`bash tools/simlab/run.sh adventure`, synthetic data) and **screenshot-reviewed** (simulated, no game assets) |
| Settings page, switch, sharing group | **unit-tested** (settings contract, defaults, design, share tests) |
| Real client: Forever's real item, loot and encounter events; combat lockdown while the window or tracker is open; `/reload` with a live run; bank tabs; Market prices | **not tested** |

### Real-client check list

The overhaul's acceptance checklist is in [adventure-center-overhaul.md](adventure-center-overhaul.md#real-client-acceptance-checklist).
The checks below still apply.


1. First run: `/tui adventure`. The Overview has no recommendations and explains why; the Journal lists instances; the footer names the reference data.
2. Star two items in the Loot Index. The Overview recommends their dungeon and says why.
3. Group Finder tab: click the card, then **Search**. With **Mark listings with your wishlist drops** on, rows for that dungeon show the count.
4. Enter the dungeon and kill a boss. Its medallion is checked and struck through; time and gold change; looting a vendor or the AH does not change gold.
5. `/reload` inside. The same run continues with no duplicate kill.
6. Start a fight and open or close the window and the tracker. No `ADDON_ACTION_BLOCKED`; Group Finder says it will open after combat if refused.
7. Leave. The summary appears; **Rate group…** opens Players; give 4 stars. A later listing by that leader shows 4/5 (with that badge on).
8. Readiness: make a profile with an item in the bank. Before opening the bank it says "bank unknown"; after opening, "Withdraw N"; after 3 days, "old".
9. Turn the Adventure Center off. The Group Finder opens standalone; nothing else changes.
