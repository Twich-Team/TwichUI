# Visual acceptance register

This register records the visual and experience state of every Settings Center page, secondary view, editor and dialog. It is separate from the [coverage matrix](settings-experience-coverage.md), which records what was migrated. Migration is not acceptance.

Latest native evidence: the full `acceptance` capture of `be5eeaec` (revision `22d252578457`, 120 of 120 screens,
121 of 121 cases, no new Lua errors or blocked actions). Fixes made after it have not been seen in the client.

Owner review of `46561e0a` (2026-12-23): 141 of 141 cases, 140 screenshots, overall Quiet Forged design direction
approved. Individual rows below keep their state until the owner marks them. What is left before release:
[V2.5 release readiness](v2.5-release-readiness.md).

## Rules

- **Approved** may be set only when the owner has said so explicitly. Claude may recommend approval in a report but never records it from its own inspection.
- States: `Not reviewed`, `Redesign required`, `Refinement required`, `Awaiting owner acceptance`, `Approved`. A qualifier in brackets limits what was approved.
- A material change to an approved experience is noted in its defects column so the owner can look again.
- Evidence numbers are screenshot numbers in the native qolsettings package of revision `217b835473e0` (68 shots, 69 of 69 diagnostics, no new Lua errors). Rows marked "old design" or "before fix" were changed afterwards, so those shots do not show the current page.
- The Sleeping Bag screen button tab was blank in the revision `3f9621128b15` package and has been repaired since.
- New evidence: `/tuilab migration capture acceptance` captures changed, unreviewed and defect views. It runs as one set; `/reload` once at the end. An error on one screen is recorded with its stack against that screen and the run carries on. The `qolsettings` and other area selections remain for full packages.

Owner approval is required for every row that is not `Approved`.


## Shell, Home and search

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Sidebar and navigation (all pages) | Shell | all | Built | Approved | None recorded | None |
| Quiet Forged visual language | Shell | all | Built | Approved | None recorded | None |
| TwichUI Canvas concept (shared) | Canvas | 38-65 | Built | Approved | Per-page Canvas editors are tracked separately | None |
| Shared Canvas visual foundation: panels, grid, toolbars, overflow | Canvas | native review of `ead3a4dc` | Built | Approved (foundation, 2026-12-22) | None recorded | None |
| Feature Workspace selectors (shared) | Shell | native review of `ead3a4dc` | Built | Approved (foundation, 2026-12-22) | None recorded | None |
| Home (`overview`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Attention cards with real conditions |
| Explore (`explore`) | Standard | none | Cards rebuilt | Awaiting owner acceptance | None recorded | None recorded |
| Feature cards: every category directory and Explore | Standard | none yet | Rebuilt with the card collection | Approved (illustrated cards: art, hierarchy, styling; 2026-12-23) | Explore filtering and the New & Updated grid changed afterwards | Hover, new and updated marks, narrow width |
| What's New (`whatsNew`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | New and Updated marks after an upgrade |
| Search and search results | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Focus of a result inside a lazily built tab |
| Unlock & Layout (shell button, `skins` layouts) | Workflow | none | Built | Not reviewed | Legacy layout window still owns layout packages | Move and lock elements in game |

## Interface

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Chat cleaning (`chatClean`) | Standard | none | Built | Awaiting owner acceptance | Channel tile cut off a long filter list in be5eeaec; fixed afterwards, not yet seen in the client | None recorded |
| Chat cleaning rules (`chatCleanRules`) | Rule Studio | 40 | Built | Awaiting owner acceptance | None recorded | Filters against live chat |
| Chat cleaning channels (`chatCleanChannels`) | Standard | 41 | Built | Awaiting owner acceptance | Column help added; not yet seen in the client | Channel joins |
| Chat cleaning live view (`chatCleanLive`) | Standard | 42 | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Live hidden messages |
| Tooltips, general tab (`tooltips`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | None recorded |
| Tooltip Designer tab (`tooltips`) | Canvas | none | Rebuilt this batch | Awaiting owner acceptance | Line and text states reviewed in the simulator; background and border stay the game's | Designed lines on real item tooltips |
| Map Toolbar (`mapToolbar`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Toolbar on the map |
| World Map and map places (`worldMap`, `worldMapPlaces`) | Standard | none | Built | Awaiting owner acceptance | Zoom "+" button drawn as a dot in be5eeaec; fixed afterwards, not yet seen in the client | Pins on the real map |
| Target and player portraits (`targetArt`, `classPortrait`) | Standard | none | Built | Awaiting owner acceptance | Sample label fixed; reviewed in simulator renders with game art, not yet seen in the client | Portraits on real units |
| Skins (`skins`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Skinned Blizzard frames |

## Combat

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Healer Watch (`healerWatch`) | Canvas | none in 217b835473e0 | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Secure casting and combat behavior |
| Return the Favor (`buffBack`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Buff return in a group |
| Markers: target cycle (`markersTarget`) | Standard | 38 | Built | Approved (ordering) | None recorded | Keybind marking |
| Markers: marker bar (`markersBar`) | Canvas | 39, 57 | Adjusted this batch | Approved (editing) | Popover placement changed since approval | Secure markers in a group |
| Markers: world markers and overview (`markersWorld`, `markers`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | World markers in a raid |
| Class Resources (`classBars`, `classBarsLayout`, `classBarsLook`, `classBarsEffects`) | Canvas | none | Built | Awaiting owner acceptance | Sample magnified and says when off; reviewed in simulator renders, not yet seen in the client | Live resources per class |
| Action Bar Glows (`barGlows`, `barGlowsSpells`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Glows in combat |
| Execute Range (`executeRange`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Threshold in combat |
| Echoes of Faith (`echoesOfFaith`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Spell IDs not confirmed in game |
| Auraweave (`auraweave`) | Tracking, Appearance (Canvas), Spells, Placement | none | Four-tab settings candidate | Awaiting owner acceptance | Simulator at 1920×1080 and 3440×1440. Nine review views exercised. | `/tuilab migration capture auraweave` then `/reload`. Verify spellbook drops, combat deferral and both unit-frame anchors in game. |

## Alerts

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Notifications (`notifications`) | Standard | 46 | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Cards during play |
| Notification appearance (`notificationsLook`) | Canvas | 47, 61 | Adjusted this batch | Awaiting owner acceptance | None recorded | Cards on screen |
| Foresight rules (`reminders`) | Rule Studio | none | Rebuilt for Rule Studio V2 (2.6) | Awaiting owner acceptance | Palette drag ghost shows only once over the rule; verdicts and preview are simulated | Editing, drag, save/cancel, test scenarios and preview in game (`/tuilab migration capture foresight`) |
| Foresight appearance, artwork and templates (secondary views) | Canvas | none in 217b835473e0 | Built | Awaiting owner acceptance | Reviewed in the simulator without game art | Reminder display in game |
| Known ammunition (`ammoCustom`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Hunter ammunition |
| Hazard alerts (`hazard`) | Standard | 48 | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Sounds in combat |
| Hazard rules (`hazardRules`) | Rule Studio | 49 | Built | Awaiting owner acceptance | Says what you will hear under the condition; the one condition editor stays sparse until Rule Studio 2 | Aura matching |

## Adventure

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Adventure Center overview (`adventure`) | Standard | 30 | Built | Awaiting owner acceptance | None recorded | Group finder and run summary |
| Adventure Center: Group Finder and Recruitment tabs | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Listing workflow |
| Adventure Center: Tank Assist tab | Standard | 31 | Built | Awaiting owner acceptance | Map window can be sized by dragging; dragging not yet tried in the client | Route following in a dungeon |
| Dungeon Tracker (`adventureTracker`, `adventureTrackerLook`) | Canvas | 16-29 | Adjusted this batch | Approved (reference editor) | Menu and popover placement changed since approval | Tracker during a run |
| Camping bar (`camping`) | Canvas | 43, 58 | Adjusted this batch | Approved (editing) | Popover placement changed since approval | Secure camping actions |
| Camping rest reminder (`campingRest`) | Canvas | 44 | Built | Awaiting owner acceptance | None recorded | Rest behavior |
| Fishing overview, assistance, presentation (`fishing`) | Standard | 32 (HUD tab) | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Fishing flow |
| Fishing HUD (`fishingHud`) | Canvas | 32, 62 | Rebuilt this batch | Awaiting owner acceptance | Elements have fixed artwork, so no font or color tools | HUD while fishing |
| Journey Chronicle (`chronicle`, `chronicleLook`) | Standard | 36 | Built | Awaiting owner acceptance | Appearance tab unreviewed | Entries over time |
| Pins and Pings (`pins`, `pings`, `pinsLook`) | Standard | 37 | Built | Awaiting owner acceptance | Appearance tab and empty state unreviewed | Party pins with a second client |
| Navigation (`navigation`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Routing in the world |
| Navigation appearance (`navigationLook`) | Canvas | 35, 63 | Rebuilt this batch | Awaiting owner acceptance | None recorded | Trail on the real map |
| NPC Knowledge list and records (`npcs`, `npcsKnowledge`, `npcsList`) | Standard | 33 | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Sending records |
| Guild Locations (`guildLocations`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Guild members |
| Cozy Sleeping Bag: quest guide, screen button, notice (`cozyBag`) | Canvas | 51, 64 (old design) | Rebuilt this batch | Awaiting owner acceptance | None recorded | Quest progress on a real character |
| RestedXP (`restedxp`) | Standard | 34 | Built | Awaiting owner acceptance | Only the not installed state was seen | With RestedXP installed |

## Inventory & Economy

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Gear comparison (`gear`) | Standard | 52 | Built | Awaiting owner acceptance | None recorded | Upgrade hints on real items |
| Stat weights (`statWeights`) | Standard | 53, 65 (old design) | Rebuilt this batch | Awaiting owner acceptance | Class icons appear only for the current character | Weights against real gear |
| Loot rolls: cards, countdown, victory (`lootRolls`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Real rolls |
| Loot roll rules (`lootRules`) | Rule Studio | 10-12 | Built | Awaiting owner acceptance | Sample card is small | Automatic rolls |
| Restock purchases (`restock`) | Canvas | 04, 05, 55, 56 | Adjusted this batch | Awaiting owner acceptance | Fill and border samples render in simulator renders with game art; not yet seen in the client | Vendor purchase confirmation |
| Restock supply list (`restockItems`) | Standard | 01-03 | Built | Awaiting owner acceptance | Same blank page limitation | Purchases at a vendor |
| Junk marking (`junkMarking`) | Rule Studio | 07-09 | Built | Awaiting owner acceptance | None recorded | Selling marked items |
| Workshop (`workshop`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Saved market data |
| Magic Inventory (`magicInventory`) | Rule Studio | 13-15 | Built | Awaiting owner acceptance | Destinations, safeguards, guild bank and sharing tabs unreviewed | Mail and bank transfers |
| Auction House (`auction`) | Standard | 06 | Built | Awaiting owner acceptance | Sample is a crop of the selling tab built from its own lists, columns and button; not yet seen in the client | Listing at an auctioneer |

## Quality of Life

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Quality of life (`qol`) | Standard | 45, 54 | Built | Awaiting owner acceptance | Category page now shows each feature's sample and switches; not yet seen in the client | Automation behavior |
| Food and drink (`food`) | Canvas | 50, 60 | Adjusted this batch | Awaiting owner acceptance | Large empty stage around two small buttons | Secure item use |

## Appearance, Profiles, Sharing, System

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Appearance: theme (`globalAppearance`) | Standard | 68 (old design) | Rebuilt this batch | Awaiting owner acceptance | Only one theme exists (Quiet Forged, four finishes); frame color is not editable | Finish applied across the game UI |
| Appearance: customize, feature looks, motion and sound tabs | Standard | none | Rebuilt this batch | Awaiting owner acceptance | No marker for features that override the theme | Sounds and reduced motion |
| Profiles (`profiles`) | Standard | 66 (old design) | Rebuilt this batch | Awaiting owner acceptance | Class icons only for the current character | Switching across characters |
| Profiles: default profile for new characters | Standard | none | Built | Awaiting owner acceptance | "Use for new characters" button on a selected profile that isn't the default | Choose it, then log in on a character with no profile |
| Profiles: recovery snapshots and backups | Standard | none | Rebuilt this batch | Awaiting owner acceptance | None recorded | Restore on a real profile |
| Sharing Center home and tabs: inbox, saved setups, activity, trusted players, compatibility, preferences (`sharing`) | Standard | `sharing-home`, `-saved`, `-activity`, `-trusted`, `-compat`, `-preferences` | Reorganized after owner feedback | Awaiting owner acceptance | None found in the native review of be5eeaec | Inbox with a real offer |
| Sharing: guided send (what, contents and addons, recipient, review, transfer) | Workflow | `sharing-send-what`, `-contents`, `-features`, `-who`, `-review`, `sharing-transfer` | Rebuilt on the guided workflow | Awaiting owner acceptance | No recipient portraits beyond target and group; no automatic retry or resume. Finishing pass: unconfirmed, failed and cancelled are told apart; typing a name or searching no longer errors (simulator only) | Two client transfer (owner task) |
| Sharing: guided receive (invitation, contents, download, choose, apply, done) | Workflow | `sharing-receive-invite` to `-done` | Rebuilt on the guided workflow | Awaiting owner acceptance | No profile name choice; layout packages are stored and opened from the layout window. Finishing pass: each step says what leaving does; interruptions checked in the simulator only | Apply with reload and Undo on a real profile |
| Sharing: invitation card | Standard | none | Built | Not reviewed | Reminder offers still use the older popup | Offer during combat |
| Local backups (`profiles`) | Standard | `profiles-backups` | Rebuilt inside Profiles | Awaiting owner acceptance | None found in the native review of be5eeaec | Export, import and restore with a reload |
| Sharing: layout packages and tracker, junk or loot items | Workflow | none | Partly built | Not reviewed | Layout packages are sent from the layout window; single list items have no serializer | None until built |
| Troubleshooting and diagnostics (`troubleshooting`) | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Report contents |

## Shared editors, dialogs and states

| Feature or page | Experience | Evidence | Implementation | Visual acceptance | Known UX defects | Functional verification outstanding |
|---|---|---|---|---|---|---|
| Canvas formatting popovers and menus | Canvas | 55-61 (before fix) | Adjusted this batch | Awaiting owner acceptance | None recorded | Placement at 1080p and ultrawide |
| Canvas empty selection and element library | Canvas | 59 (before fix) | Adjusted this batch | Awaiting owner acceptance | None recorded | None recorded |
| Rule Studio (shared rule editor, condition library, drag) | Rule Studio | 07-15, 40 | Built | Awaiting owner acceptance | Version 2 is deferred | Rules against live data |
| Item and Spell Selector | Standard | none | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Lookup of uncached items |
| Confirmation, color picker, font and sound pickers | Dialog | none | Built | Awaiting owner acceptance | Confirmation and color picker reviewed in the simulator; font and sound lists not rendered | Sound playback |
| Guided workflows: profile recovery guide, first run setup, layout wizard | Workflow | none | Built | Not reviewed | Separate windows | Full run on a new character |
| Compact layout (1920x1080) | Shell | 54 | Built | Awaiting owner acceptance | None found in the native review of be5eeaec | Native 1080p check |

## Recommended order of redesign work

1. Auction House, Quality of life, Notifications and Hazard alerts (`Redesign required` or `Refinement required`).
2. NPC Knowledge, Tank Assist map sizing, chat live view, RestedXP empty state.
3. Review the `Not reviewed` pages from the acceptance capture and move each to a state above.

## 2.5 premium experience audit (2026-12-22)

The owner approved the shared Canvas and Feature Workspace foundations and asked for every destination to be audited and refined. Do not restyle those foundations. Audit evidence is the 83 native screenshots of revision `07897b969d77`; pages outside that set are audited from source and marked so.

Shared causes, fixed first:

| Finding | Where | State |
|---|---|---|
| Inspector is a blank column when nothing or the whole design is selected | every Canvas editor | Batch 1: shows the whole design's settings, its parts, or tracker-wide choices |
| Inspector says "Format it with the tools above" and holds nothing | notification card, food, navigation look, marker bar | Batch 1: a small set of settings is shown in the inspector itself |
| A second "Behavior" view beside a Behavior workspace | navigation appearance, notification appearance | Batch 1: removed |
| Action buttons stretched across the form | most standard pages | Batch 1: sized to their words |
| The same destination offered twice | world map places | Batch 1: the banner is removed, the tab stays |
| Recovery snapshot table overlaps the backup line | profiles | Batch 1: fixed |

Batch 2 (audit of the remaining pages used the 68 native screenshots of `217b835473e0`):

- Quality of life, notification cards, hazard alerts: each card has a picture and its master switch in the heading.
- Notifications: Cards and Appearance are now workspaces of one feature.
- Auction House: two cards with master switches and a sample mail line; the fixed pricing table is a tooltip. A preview of the Sell from Bags tab is still missing.

Open per-page findings, in batch order:

Batch 3, first part: Appearance Customize drew no sample in the native capture because the client had not placed frames shown after the page was built; a shared repair (`Components.Settle`) now runs after a page or appearance view opens. Unverified in the client, and it may also be the cause of the earlier blank Restock capture. Loot roll and class resource bar placement actions sit under their samples (a shared `actions` option of the combat workspace). Execute Range's restriction text is one short line. Sharing's addon search is labeled.

1. Adventure and economy: Guild Locations and World Map are plain forms; loot roll card settings are still a long slider list; Cozy Bag quest guide and notice are mostly empty.
2. Combat: Class Resources opens on a screen of disabled switches with a very small preview; Healer and Echoes preview controls are unlabeled icons.
3. Interface and system: Skins and Troubleshooting are text-heavy.
4. Not in the capture, to audit from source: Adventure Center tabs, camping, rest reminder, chronicle, pins and pings, NPC knowledge, RestedXP, gear comparison, junk marking, restock purchases and list, Magic Inventory, Auction House, quality of life, notifications list, hazard alerts, Mage tools, action bar glow spells.

Native evidence for this audit: `/tuilab migration capture acceptance`, then `/reload`. The group now ends with one `audit-*` pose for every destination not otherwise photographed.

Batch 4 (unverified in the client): loot roll card settings split into Roll Cards and Card Details tabs; Troubleshooting leads with its tools and keeps full status on request (warnings still shown first); Addon skins is one card per addon; RestedXP without its addon shows what it would add; World Knowledge keeps bulk send and delete behind a button; Auction House shows an example of what you see before posting (made-up items, the real vendor comparison; it is not a picture of the game's selling tab). These supersede the matching findings above.

Not reviewed from any native screenshot yet: Mage tools and Refreshment Shares (not available on the capture character), the custom ammunition list, World Map places, the NPC list and chat cleaning rules (the last four are now in the capture).

Quality of Life card headings use the owner's nine custom icons (`assets/qol-icons/`); not yet seen in the client. The addon skins, Auction House and RestedXP cards use existing TwichUI icons.

Notifications and Hazard Alerts card headings use the owner's second icon pack (`assets/notification-hazard-icons/`); not yet seen in the client. The hazard cards are graded by severity, so the pack's fire, electricity and shadow art sit on Urgent danger, Warning and Failed mechanic (the art each replaces), and the general hazard icon heads the page.

Refinement after the interrupted capture of `fed11dd8599e` (unverified in the client):

- The Navigation trail error came from re-anchoring line regions; fixed.
- The three selector failures were the capture looking for a popup where the settings are now shown in the inspector; the capture checks the inspector instead. The Food and Drink border popup opens in the simulator once the feature is on.
- Fishing HUD: the sample cast bar and catch list were drawn behind the window; they now show, with casting and caught states and a quieter backdrop.
- Tooltip Designer: larger preview, shorter instructions, the shared color picker.
- Explore: one row of filters; New & updated is one grid.
- New and Updated marks: cached cards refresh after dismissal, and workspaces carry their own page's mark.
- Capture: a problem on one screen is reported there and the run carries on.

Open findings from the 19 screenshots of that interrupted capture, not yet addressed: the Tooltip Designer page scrolls slightly at the default window size (check again after this round's change), and the Restock question preview sits small in a mostly empty canvas (screenshots 01, 02).

Addressed after that build (not part of the four capture batches, unverified in the client): the Tooltip Designer page loses an empty 42-unit band under its toolbar, the Restock question preview fits closer, and the Sleeping Bag Notice tab shows the unlock card itself. The Healer and Echoes preview buttons do carry hover names, so the older "unlabeled icons" finding is closed.

Batch 1 of the capture from `4a5e56b8` (28 of 30 screens, no new Lua errors), acted on afterwards and unverified in the client:

- The two missing Restock Canvas screens were a capture fault: the check looked for the inspector's fields on the wrong frame. The page showed them.
- Profiles: the snapshot table's result count overlapped the backup line; the line now sits lower.
- A closed sidebar category now carries the New or Updated mark for what is inside it.
- Tooltip Designer wording uses "color".

## Full acceptance review of `de20f0ca` (revision `224c1bf19afa`)

117 of 119 screens, no new Lua errors. Every screen was reviewed against the approved references. Rows above now read `Awaiting owner acceptance` where no concrete defect was found; this is a recommendation, not approval. Fixed afterwards and not yet recaptured: blank General card in the sharing feature picker, oversized target sample label, duplicate Preview row on navigation appearance, cut-off ammunition picker hint, dashes for unbound fishing keys. The two missing Restock screens were a capture fault fixed in `1a8971f2`. Not captured: Mage tools and Refreshment Shares (not available on the capture character). The two-client sharing test is still outstanding.

