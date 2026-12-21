# TwichUI_Settings parity matrix (read-only inventory)

Sources: TwichUI_Settings/pages/*.lua (K.Page headers), docs/settings-modernization-inventory.md (control counts, "ctrl" column: inventory rows excluding headers; `~n` = grep count of control constructors in the page's segment, approximate; `host` = page content is a hosted frame, count not meaningful).
Parent tabs are listed under their parent. Group column is the current nav group. V2.5 categories are proposals.

## Page table

key | name | group | parent | file | hosted/specialized | ctrl | archetype | V2.5 cat | notes
--- | --- | --- | --- | --- | --- | --- | --- | --- | ---
overview | TwichUI (Home) | home | - | Overview.lua:8 | n | 6 | directory | System | Home tiles; opens every page; Explore/Adjust/Review
adventure | Adventure Center | journey | - | Adventure.lua:7 | n | ~8 | directory | Adventure | Tracker, loot index, wishlist, journal
adventureTracker | Dungeon Tracker | - | adventure | AdventureTracker.lua:764 | y (D.Frame layout designer) | host | visual-editor | Adventure | compact, hidePageReset
adventureTrackerLook | Dungeon Tracker appearance | - | adventure | AdventureTrackerLook.lua:7 | n | ~10 | simple-form | Appearance | look tab
ammoCustom | Known ammunition | - | reminders | AmmoItems.lua:473 | y (P.Frame list editor) | host | collection-rule-editor | Quality of Life | materialHeader, designReference=false
auction | Auction House | everyday | - | Auction.lua:6 | n | 2 | simple-form | Inventory & Economy | Sell-from-bags tab + mail gold summary
barGlows | Action bar glows | class | - | BarGlows.lua:49 | n | 41 | directory | Combat | Kinds of glow; links to spells page
barGlowsSpells | Action bar glow spells and looks | - | barGlows | BarGlowsSpells.lua:672 | y (P.Frame) | host | collection-rule-editor | Combat | per-spell rows, hostHeight varies by task
camping | Camping bar | everyday | - | Camping.lua:35 | y (placement; drag bar) | 80 | visual-editor | Adventure | "You click; nothing placed for you"; bar layout/placement
campingRest | Sleeping bag bar | - | camping | CampingRest.lua:8 | n | 31 | simple-form | Adventure | progress bar, notches
chatClean | Chat cleaning | everyday | - | ChatClean.lua:52 | n (hub) | 12 | directory | Quality of Life | sub-tabs: channels, rules, live
chatCleanChannels | Chat cleaning channels | - | chatClean | ChatCleanChannels.lua:300 | y (P.Frame) | host | collection-rule-editor | Quality of Life | built-in filter per channel
chatCleanLive | Chat cleaning live view | - | chatClean | ChatCleanLive.lua:304 | y (P.Frame) | host | management-workspace | Quality of Life | live log + tester; runtime-only
chatCleanRules | Chat cleaning rules | - | chatClean | ChatCleanRules.lua:435 | y (P.Frame) | host | collection-rule-editor | Quality of Life | word/pattern list (regex/lua-like patterns)
chronicle | Journey Chronicle | journey | - | Chronicle.lua:7 | y (Chronicle preview beside window) | 14 | simple-form | Adventure | private journal, not synced/backed up
chronicleLook | Chronicle appearance | - | chronicle | Chronicle.lua:58 | y (preview) | 38 | simple-form | Appearance | look tab
classBars | Class resource bars | class | - | ClassBars.lua:12 | n | 13 | directory | Combat | off until enabled; preview in layout
classBarsLayout | Class resource bar layout | - | classBars | ClassBars.lua:106 | y (placement; preview 13 refs) | 7 | visual-editor | Combat | size, secondary bar placement
classBarsLook | Class resource bar appearance | - | classBars | ClassBars.lua:165 | y (preview) | 28 | simple-form | Appearance | look tab
classBarsEffects | Class resource bar effects | - | classBars | ClassBars.lua:306 | n | 8 | simple-form | Combat | optional pulse effects, reduced-motion aware
classPortrait | Class Portrait Decorations | addons | - | ClassPortrait.lua:10 | n | ~9 | simple-form | Appearance | EllesmereUI addon; artwork
cozyBag | Cozy Sleeping Bag | journey | - | CozyBag.lua:27 | n | 14 | directory | Adventure | quest-chain guide
echoesOfFaith | Echoes of Faith | addons | - | EchoesOfFaith.lua:21 | n | ~25 | simple-form | Combat | priest Prayer of Mending tracker
executeRange | Execute Range | addons | - | ExecuteRange.lua:53 | y (Preview host, hostAfter) | ~9 | simple-form | Combat | EllesmereUI target/nameplates; live preview
fishing | Fishing | everyday | - | Fishing.lua:248 | y (Fishing Mode immersive view, preview, catch record) | ~47 | management-workspace | Adventure | key binding + own frame; opens from fishing timeout/player stop
food | Food and drink | everyday | - | FoodDrink.lua:17 | n | 22 | simple-form | Quality of Life | two click buttons, edit-mode unlock
gear | Gear comparison | class | - | Gear.lua:7 | n | 10 | simple-form | Combat | tooltip/bag upgrade hints; "Stat weights" child
statWeights | Stat weights | - | gear | Gear.lua:116 | y (GearWindow.Frame talent-tree cards, drag ranking) | host | collection-rule-editor | Combat | hostHeight via GearWindow.Height()
guildLocations | Guild Locations | map | - | GuildLocations.lua:43 | n | 4 | simple-form | Interface | privacy-sensitive share toggle
hazard | Hazard alerts | everyday | - | Hazard.lua:21 | n | 14 | simple-form | Combat | sound on listed auras; rules child
hazardRules | Hazard alert rules | - | hazard | HazardRules.lua:435 | y (P.Frame editor) | host | collection-rule-editor | Combat | spell IDs + category
healerWatch | Healer Watch | everyday | - | HealerWatch.lua:475 | y (P.Frame preview, 40 preview refs) | 68 | visual-editor | Combat | biggest preview page; hostAfter "Appearance and testing"
junkMarking | Junk marking | everyday | - | JunkMarking.lua:23 | y (launcher to Workshop junk builder) | ~4 | collection-rule-editor | Inventory & Economy | when = WorkshopLauncher present; rules live in Workshop
lootRolls | Loot Rolls | everyday | - | LootRolls.lua:63 | y (loot-card preview, 13 refs) | ~23 | visual-editor | Quality of Life | tab "Loot cards"; card preview
lootRules | Loot rules | - | lootRolls | LootRules.lua:900 | y (P.Frame rule editor, 53 editor refs) | host | collection-rule-editor | Quality of Life | Expanded/Collapsed card display
mage | Mage | class | - | Mage.lua:7 | n | 36 | directory | Quality of Life | teleports/portals, conjure, sell; refreshmentShares child
refreshmentShares | Refreshment shares | - | mage | Mage.lua:192 | y (RefreshmentShares.Frame) | host | simple-form | Quality of Life | Mage-only; not in inventory doc
magicInventory | Magic Inventory | everyday | - | MagicInventory.lua:2194 | y (own workspace, ghosts, drag) | host | management-workspace | Inventory & Economy | compact, hidePageReset; nothing moves until reviewed
mapToolbar | Map Toolbar | map | - | MapToolbar.lua:7 | n | 3 | simple-form | Interface | world map title-row buttons
markers | Markers | everyday | - | Markers.lua:583 | n (hub) | 6 | directory | Combat | children: target, world, bar
markersTarget | Target markers | - | markers | Markers.lua:619 | y (P.Frame "target") | host | visual-editor | Combat | marker order picker
markersWorld | World markers | - | markers | Markers.lua:650 | y (P.Frame "world") | host | visual-editor | Combat | ground marker order
markersBar | Marker bar | - | markers | MarkerBar.lua:117 | y (P.Frame, hostAfter) | host | visual-editor | Combat | hold-key bar preview
navigation | Navigation | map | - | Navigation.lua:108 | n | 17 | directory | Interface | route to a chosen place
navigationLook | Navigation appearance | - | navigation | Navigation.lua:207 | y (route strip preview, 7 refs) | 30 | simple-form | Appearance | "The trail" strip
notifications | Notifications | everyday | - | Notifications.lua:7 | y (preview cards, 33 refs) | 21 | simple-form | Interface | preview-heavy; appearance child
notificationsLook | Notification appearance | - | notifications | Notifications.lua:143 | y (preview, 15 refs) | 23 | simple-form | Appearance | look tab
npcsKnowledge | World Knowledge | - | npcs | NpcKnowledge.lua:570 | y (P.Frame, bulk clear) | host | management-workspace | Inventory & Economy | not in inventory doc; hostHeight 494/628
npcs | Vendors and trainers | map | - | Npcs.lua:32 | n | 28 | directory | Inventory & Economy | "On the map" tab
npcsList | Vendors and trainers: your list | - | npcs | Npcs.lua:98 | n | 13 | management-workspace | Inventory & Economy | share/receive lists
pins | Pins and Pings | map | - | Pins.lua:12 | n | 20 | directory | Interface | local vs party pins
pings | Map pings | - | pins | Pins.lua:145 | n | 17 | simple-form | Interface | ping gesture + test
pinsLook | Pin appearance | - | pins | Pins.lua:239 | y (pin window preview) | 36 | simple-form | Appearance | look tab
profiles | Profiles | config | - | Profiles.lua:127 | y (own workspace, recovery deferral) | 7 | management-workspace | Profiles | opened by SettingsLauncher on recovery
qol | Quality of life | everyday | - | QoL.lua:9 | y (9 sample previews) | 18 | simple-form | Quality of Life | each toggle has preview; WelcomeAutomation links here
reminders | Reminders | everyday | - | Reminders.lua:586 | y (editor, designer, preview; hostAfter) | host | visual-editor | Quality of Life | compact, materialHeader; 10 Reminders*.lua files in pages/ (Editor, Designer, Plain, Catalog, Preview, Placement, RuleDrag, ImagePicker, BuilderRail)
restedxp | RestedXP | addons | - | RestedXP.lua:68 | y (guide window + timer bar previews) | 67 | directory | Quality of Life | external addon; inventory's largest after barGlows/camping
restock | Vendor restocking | everyday | - | Restock.lua:51 | n | 16 | simple-form | Inventory & Economy | child restockItems
restockItems | Restock items | - | restock | RestockItems.lua:608 | y (list editor, drag/drop) | host | collection-rule-editor | Inventory & Economy | not in inventory doc table
buffBack | Return the Favor | everyday | - | ReturnTheFavor.lua:26 | y (list preview buffBack.list) | 40 | simple-form | Quality of Life | key "buffBack", name differs from key
sharing | Configuration sharing | config | - | Sharing.lua:7 | y (work in its own windows) | 7 | management-workspace | Profiles | backups, saved data
skins | Addon skins | addons | - | Skins.lua:41 | y (K.Card look samples) | 6 | directory | Appearance | RestedXP guide look inside
targetArt | Target Portrait Decorations | addons | - | TargetArt.lua:234 | y (artwork picker, hostAfter) | host | visual-editor | Appearance | art gallery; HOST_H-100 when not legacy
troubleshooting | Troubleshooting | config | - | Troubleshooting.lua:7 | n (report view) | 33 | management-workspace | System | copy-able support report; tracing toggle
workshop | Workshop | everyday | - | Workshop.lua:51 | y (WorkshopWorth designer frame) | host | management-workspace | Inventory & Economy | experimental; junkMarking launches from here
worldMap | World map | map | - | WorldMap.lua:45 | n | 11 | directory | Interface | "Map exploration" button; child places
worldMapPlaces | World map places | - | worldMap | WorldMap.lua:105 | n | 8 | simple-form | Interface | dungeon/cave/dock click behavior

Total pages: 67 K.Page keys (all rows above; matches the grep of K.Page headers in TwichUI_Settings/pages/).

## Accepted R:OpenSettings keys (deep links)

Accepted: every K.Page key whose `when` passes in the session (K.Describe, TwichUI_Settings/Kit.lua:645-690; a child whose parent is absent is dropped). Unknown or nil key opens `overview` (Window.lua:1982). The second argument is a setting name or row id (Window.lua:1964). Keys (67):
overview adventure adventureTracker adventureTrackerLook ammoCustom auction barGlows barGlowsSpells camping campingRest chatClean chatCleanChannels chatCleanLive chatCleanRules chronicle chronicleLook classBars classBarsLayout classBarsLook classBarsEffects classPortrait cozyBag echoesOfFaith executeRange fishing food gear statWeights guildLocations hazard hazardRules healerWatch junkMarking lootRolls lootRules mage refreshmentShares magicInventory mapToolbar markers markersTarget markersWorld markersBar navigation navigationLook notifications notificationsLook npcsKnowledge npcs npcsList pins pings pinsLook profiles qol reminders restedxp restock restockItems buffBack sharing skins targetArt troubleshooting workshop worldMap worldMapPlaces
Gaps: the "Pages" block in docs/settings.md lists only 33 of the 67 keys (missing e.g. adventure*, camping*, hazard*, markers*, lootRolls, lootRules, junkMarking, pings, navigation*, npcs*, worldMap*, barGlows*, fishing, buffBack, workshop, healerWatch, executeRange, echoesOfFaith, classPortrait). Keys missing from the settings-modernization-inventory.md sections: adventure, adventureTracker, adventureTrackerLook, classPortrait, echoesOfFaith, executeRange, fishing, junkMarking, lootRolls, lootRules.

## Callers (file:line)

R:OpenSettings() no page (start page or last page):
- !!!TwichUI/Core.lua:429 right-click on minimap/launcher; :450 "/tui options" (aliases in :597-598: settings, config); :636-637 slash SLASH_TWICHUI1 /twichui, SLASH_TWICHUI2 /tui
- !!!TwichUI/SettingsBroker.lua:89,92; !!!TwichUI/modules/SettingsBrokerMenu.lua:100
- !!!TwichUI/qol/TwichUISettingsButton.lua:24
- !!!TwichUI/SettingsLauncher.lua:197 (game options button)

- TwichUI_Settings/... none without a page

R:OpenSettings(key) callers in !!!TwichUI:
- Core.lua:482 "classBars" (/tui bars, hidden); modules/RefreshmentsBroker.lua:109 mage; modules/RefreshmentsShares.lua:161 refreshmentShares; modules/SettingsBrokerMenu.lua:161 guildLocations
- modules/SpellMenu.lua:713 spec.page (mage/travel specs; MageTravel.lua:128 and MageConjure.lua:117 page="mage")
- modules/Welcome.lua:101,182,365 (page from link, else overview); WelcomeAutomation.lua page fields (qol, mage, restock, sharing, pins, overview)
- reminders/ShareUI.lua:261 reminders; pins/Window.lua:292 and pins/Broker.lua:137 pins
- adventure/Broker.lua:252, Tracker.lua:162,172 adventureTracker; adventure/Window.lua:138 adventure
- gear/Window.lua:972 (PAGE=statWeights, gear/Window.lua:28)
- inventory/GuildPanel.lua:190,199 and inventory/Window.lua:665 magicInventory
- npcs/Share.lua:548 npcs; chronicle/Window.lua:826 chronicle
- !!!TwichUI/SettingsLauncher.lua:92 profiles (recovery)

Other repo callers:
- TwichUI_LayoutWizard/Window.lua:292 overview
- TwichUI_Settings/Kit.lua:455 row.click = R:OpenSettings(target) (all Kit link rows)
- TwichUI_Settings/pages: cross-links (R:OpenSettings in pages) Gear.lua:72 statWeights, BarGlows.lua:123 barGlowsSpells, WorldMap.lua:134 worldMap, ChatClean.lua:93,115,119 (chatCleanChannels/Rules/Live), Mage.lua:76 refreshmentShares, Restock.lua:119 restockItems, Fishing.lua:477 fishing, Chronicle.lua:50 chronicleLook, Pins.lua:138 pinsLook, Notifications.lua:136 notificationsLook, Markers.lua:604,608,613 (markersTarget/World/Bar), Skins.lua:98 restedxp
- TwichUI_TestLab/Adventure.lua:1575,1761 adventureTracker; TwichUI_TestLab/MigrationReview.lua:66 (variable page)
- tools/simlab/open_settings.lua, tools/simlab/scenarios/{adventure,reminders,lib,notify_look,guild_bank_preview}.lua; tools/memory_probe.lua
- Tests stub or assert keys: tests/test_settings_contract.lua, test_settings_window.lua, test_settings_lod.lua (launcher attempts), test_profile_recovery_ui.lua, test_settings_defaults.lua, test_settings_broker.lua, test_magic_inventory_ui.lua, test_refreshments.lua, test_layout_wizard_ui.lua

SettingsLauncher / launcher API used elsewhere (not OpenSettings):
- L.Closed / Snapshot / closers / DeferProfileRecovery: TwichUI_Settings/Window.lua:1895; TwichUI_Settings/pages/Profiles.lua:280; TwichUI_Diagnostics/Gauges.lua:347 (closers count); !!!TwichUI/diag/Status.lua:12 (Snapshot)
- R:CloseSettings / R:ToggleSettings: SettingsLauncher.lua:130,134 (no non-test callers found in the grep)
- Test-only: tests/test_restock_prompt.lua, test_artwork_picker.lua, test_notify_look.lua, test_reminders_settings.lua, test_class_bars(_settings).lua, test_healer_watch.lua, test_target_art.lua, test_cozy_bag_offer.lua, test_workshop_junk_settings.lua, test_status.lua

## Notes and risks

- Stale inventory entry: docs/settings-modernization-inventory.md has a "SpeakStone speech frame (speakstone)" section (line 1446, 37 rows) but no K.Page with that key exists in TwichUI_Settings/pages (only tests/fixtures/saved_v3.0.12.lua mentions it).
- Inventory doc gaps: see the Gaps line above. Ctrl counts for those pages and for reminders (1 row), magicInventory (1 row) and workshop (2 rows) are grep-based or understated.
- Tab-heavy feature groups (Chronicle, Pins, Navigation, Notifications, Class bars, Dungeon Tracker, Chat cleaning, Markers, Hazard, Loot, Mage, Vendors, World map) would need parent-level tab design in V2.5; look tabs are 6 separate pages (adventureTrackerLook, chronicleLook, classBarsLook, navigationLook, notificationsLook, pinsLook); skins and targetArt are top-level addon pages.
- Hosted, non-trivial frames to keep working: MagicInventory, Reminders (editor/designer/rule drag), LootRules, HazardRules, ChatClean*, Workshop (WorkshopWorth), Gear (GearWindow), Mage (RefreshmentShares), TargetArt picker, NpcKnowledge, RestockItems, AdventureTracker designer.
- Previews: QoL (9 ids), ReturnTheFavor (buffBack.list), HealerWatch (40 refs), Notifications (33), LootRolls (13), ClassBars (13), Navigation (7), Fishing (7), Reminders (19). Preview ids live in TwichUI_Settings/previews/ (settings.md "Sample previews").
- Dynamic visibility: `when` gates (statWeights needs GearWindow; junkMarking needs WorkshopLauncher; markers* need R.Markers; refreshmentShares needs R.RefreshmentShares). A V2.5 nav must handle absent pages.
- Special-case placement workspace: class bar layout, camping bar and pins use the placement suspend flow (Window.lua UI.SuspendForPlacement).
- Privacy: guildLocations and npcsList/sharing send data to other users; keep consent copy.
- Category proposals are guesses from page descriptions, not from any approved V2.5 map. Look tabs were proposed as Appearance; the alternative is folding them into their parent category.

## V2.5 status
- Stage A: `TwichUI_Settings/Directory.lua` assigns every top-level page one category; the sidebar now lists Home, Quick access, then the categories (Interface, Combat, Adventure, Inventory & Economy, Quality of Life, Appearance, Profiles, System). Deep links, search, tabs and page content are unchanged.
- Category assignments are proposals from this matrix; review before Stage E.
