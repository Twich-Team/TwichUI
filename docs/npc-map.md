# Vendors and trainers

**TwichUI settings > Vendors and trainers** (`npcs/`; the switch is `modules.npcMap`, on by default; `/tui npcs`).
Written against the WoW: Forever UI source (`../wow-ui-source`, branch `forever`). **Nothing here has been run in the
game yet**: everything below is source-verified and covered by offline tests with stand-ins for the game
(`tests/test_npcs.lua`, `tests/test_npcs_map.lua`), not seen working in play, alone or in a group.

When you deal with an NPC (buy from it, train, use its bank, inn, auction house, stable or flight master), TwichUI notes
what it offered and where you stood, and the world map shows it by the kinds you choose: reagent vendors, ammunition,
class trainers and so on. The game downloads nothing. Your list grows as you play, other TwichUI users can send you theirs when they choose, and the
built-in places below fill in what you haven't visited.

## Where the facts come from

| Fact | How it is read | Evidence |
|---|---|---|
| A service NPC | `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` (payload `type`): Banker 8, Binder (innkeeper) 20, Auctioneer 21, StableMaster 22, TaxiNode (flight master) 6, SpiritHealer 18, Registrar (guild master) 11 | `PlayerInteractionManagerDocumentation.lua`, `PlayerInteractionManagerConstantsDocumentation.lua` |
| A merchant's stock | `MERCHANT_SHOW`, `MERCHANT_UPDATE`; `GetMerchantNumItems`, `GetMerchantItemID`; each item's class and subclass from `C_Item.GetItemInfoInstant` (no item cache needed) | `MerchantFrameDocumentation.lua`, `ItemDocumentation.lua`; `modules/Restock.lua` reads merchants the same way |
| Repairs | `CanMerchantRepair()` | `Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua` (Forever uses the Mainline merchant frame) |
| Trainer type | `TRAINER_SHOW`; `C_Trainer.GetTrainerType()`: General 0, Tradeskills 2, Pet 3 | `TrainerDocumentation.lua`, `TrainerConstantsDocumentation.lua`, `Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI_Camelot.lua` |
| Profession name | `GetTrainerServiceSkillLine(1)` at a Tradeskills trainer | `Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.lua` |
| Item classes | Consumable 0 (Fooddrink subclass 5), Container 1, Reagent 5, Projectile 6, Tradegoods 7, Recipe 9, Quiver 11 | `ItemConstantsDocumentation.lua` |
| The NPC | the creature id from `UnitGUID("npc")` (`Creature-0-…-<id>-<spawn>`), its name from `UnitName("npc")` | `UnitDocumentation.lua`; `modules/RefreshmentsTrade.lua` reads `UnitGUID("NPC")` |
| The NPC's side | `UnitFactionGroup("npc")` while its window is open: `Alliance`, `Horde`, `Neutral`, or nothing for a creature of neither side (recorded as neutral). A value the game won't give leaves the side unrecorded. Your own side is `UnitFactionGroup("player")`, read each time it is needed | `UnitDocumentation.lua` (documented, not shown to work on NPCs: the probe prints it); `Blizzard_UnitFrame/Shared/UnitFrameUtil.lua` uses the same call and treats `Neutral` as no side |
| The items a merchant sells | the ids from `GetMerchantItemID(i)` (item ids only, up to 150) | `MerchantFrameDocumentation.lua` |
| An item's name, icon, colour, link, tooltip | looked up from the id when shown: `C_Item.GetItemNameByID`, `GetItemIconByID`, `GetItemQualityByID`, `GetItemQualityColor`, `GetItemInfo`; `GameTooltip:SetItemByID`; for an item the client hasn't met `C_Item.RequestLoadItemDataByID` and `GET_ITEM_INFO_RECEIVED` | `ItemDocumentation.lua`; `Blizzard_ItemButton/Mainline/ItemButtonTemplate.lua` (`HandleModifiedItemClick`) |
| Where | `C_Map.GetBestMapForUnit("player")` and `C_Map.GetPlayerMapPosition(map, "player")`: **your** place, not the NPC's | `MapDocumentation.lua` |

`Enum` values are used when the client has them, the documented numbers otherwise.

## Built-in places (moonwells and spirit healers)

`npcs/BuiltIn.lua`, shown on the map, minimap and NPC search with the `builtIn` choice (on) and the kind's own choice
(**Moonwells** on, **Spirit healers** off by default). Never saved, shared, listed in World Knowledge or forgettable.

- **TwichUI's moonwells** (`npcs/Places.lua`, 26): looked up by hand on 2027-01-02 from Method's and wofwforever's Forever
  Mooncloth guides, rankedboost's list, Warcraft Wiki (CC BY-SA 4.0) and two older quest pages. None is checked in game.
  Eight are marked "(unconfirmed)" in game: Darnassus, Starbreeze Village, Shadowglen and a fourth spot west of Dolanaar,
  Feathermoon Stronghold, Dire Maul, Tanaris and Azshara. Left out for want of a position: Whisperwind Grove (Felwood) and
  the Caverns of Time.
- **Dungeon and raid entrances** (kinds `dungeon` and `raid`): rows of `{ instance id, UiMapID, x, y, name, "dungeon" or
  "raid" }` in `TwichUI.ForeverLootData.entrances`, supplied by `TwichUI_Places`. They are not merged when close together.
  The search finds built-in places by name, area or category, singular or plural ("moonwells", "raid").
- **ForeverDB.net vendors and profession trainers** (`TwichUI_Places/`, a separate load-on-demand addon under **GPL-3.0**;
  the rest of TwichUI keeps its license). Vendors carry their stock and prices; a Classic-data-only vendor is labelled. A
  vendor's kinds come from its stock, else its title. The credit and link show in the setting and the stock
  window, as ForeverDB's terms require. An NPC you noted (or were sent) replaces the built-in one near it. No class
  trainers, spirit healers or moonwells there (checked 2027-01-02). `tools/fetch_places.py` writes `Data.lua`; the one-click
  release refreshes it with the `FOREVERDB_API_KEY` repository secret and otherwise ships the committed copy. The key's use
  on foreverdb.net must allow bundling, which the script checks. Coordinates are **not checked in game** by us.
- **Event NPCs and code titles** are handled at every fetch. A vendor is left out when it is Darkmoon Faire faction, has a
  Hallow's End title, or sells a Winter Veil or Lunar Festival signature item (`EVENT_GOODS`). ForeverDB has no event field,
  so a new event needs its own mark. A title that is not words (`B!4`, `?33C@`) is blanked and the NPC stays.
- **Wowhead is not used**: its terms (corp.fanbyte.com/legal/terms) forbid data mining and use of its materials without
  permission.
- **QuestieDB** (optional, only when installed, public API contract 6): spirit healers (creature 6491) and extra moonwells.
  TwichUI ships none of it; its licensing is unsettled and its authors advise against bundling.
- **Graveyards from the game**: `C_DeathInfo.GetGraveyardsForMap` exists, but third parties report it returns nothing on
  Forever, alive or dead. Not checked by us.
- **Nothing here is checked in game.**

## Kinds

`npcs/Kinds.lua` decides, from what was seen only (never a name, a title or what someone said). One NPC can be several.

| Section | Kinds (shown by default unless marked) |
|---|---|
| Vendors | reagent vendors (sold any Reagent-class item), ammunition (Projectile), repairs, trade supplies (Tradegoods), food and drink (Consumable / Fooddrink); recipes, bags and quivers, other merchants (none of the above): off |
| Trainers | class trainers (General trainer type, recorded for the class of the character who saw it), profession trainers (Tradeskills, with the profession's name), pet trainers |
| Services | innkeepers, bankers, auctioneers, moonwells (built-in only); flight masters, stable masters, guild masters, spirit healers: off |

The marker wears the icon of its first **shown** kind in a fixed order (trainers, then services, then vendors), so an
innkeeper who also sells food shows as an innkeeper unless innkeepers are hidden.

## The list

`TwichUIDB.npcs = { v = 1, list = { entry } }`, account-wide (like map pins): not part of a profile, a backup, a restore
or a shared setup (`setup/Restore.lua`'s `OWN_LEFT_OUT`, `setup/TwichConfig.lua`'s `LOCAL`), and protected from the Saved
Data Explorer's cleanup. Entry: `{ id, n (name), m (map), x, y (0..10000), tags, cls, prof, t (title), f (side), s (stock), own, seen, rep, at }`.

- **Side.** `f` is `"A"` (Alliance), `"H"` (Horde) or `"N"` (neutral, deals with both), from `UnitFactionGroup("npc")` at the
  window. An NPC of the other side is never drawn on the map or the minimap and never a search result for a character
  (`NpcStore.Usable`); the World Knowledge tab still lists it, with its side. **An entry with no `f` shows for everyone**:
  that is every NPC noted before sides were recorded, and any sent by a TwichUI that doesn't send one. It gets its side the
  next time you deal with it (a visit never loses a side it knew), or from a report that has one. A report never flips a
  side that is known, and never changes an NPC you saw. If the game gives no side for your own character, nothing is hidden.
  A neutral character (a Pandaren who hasn't chosen) is shown the neutral NPCs only.
- **Stock.** `s` is the merchant's item ids, ascending, at most 150: ids only, no names, prices or counts (names and icons
  are the game's own for each player, and an id is the same in every language). A new visit replaces the list; another read
  in the same visit (the list can arrive in parts) adds to it. A report adds to a reported merchant's stock and never changes
  one you saw. Past 40,000 item ids held in all, what others send adds no more stock (the NPC is still noted); your own
  visits always do.

- **Yours or reported.** `own = true` is an NPC you dealt with yourself. Anything another player sent you is a report
  (`own` absent, `rep` counts the reports). A report never changes an entry of yours (it only counts as one more report);
  the first time you deal with a reported NPC yourself it becomes yours, and what you saw replaces what was reported.
- **Place.** Where you stood when its window opened, a few yards from the NPC. Later visits average it (the last few
  count). The same creature seen more than 4% of the map away is another spawn (another entry), at most four per
  creature.
- **Maps.** Only a map the client knows that is a zone, a dungeon or smaller (`mapType >= Zone`). Nothing is noted inside
  an instance (`IsInInstance`) or where the game gives no position.
- **Checks** are the same for what you saw and what arrived: creature id, map, coordinates, kinds from the list only,
  class tokens from the nine classes only, names and profession as plain text (`Pins.CleanName`: escape sequences,
  links, textures and control characters removed, cut on a character boundary at 48 and 32 bytes).
- **Bounds.** 3000 entries. Making room removes the oldest report first; a report never pushes out one of yours. Reports
  not refreshed for 120 days go at login. An entry that can't be read is skipped, never erased. A list written by a
  newer TwichUI (`v` higher than 1) is read but never written.
- **Removing.** One NPC from its marker (Forget this NPC, asks first); everything others sent you, or your whole list,
  from the settings' second tab (each asks first and states the count).

## On the map

`npcs/Map.lua`: a map data provider, like `pins/Map.lua`, installed only while the switch is on.

- Shown on the map the NPC was noted on and on the maps it is inside down to a zone (a Stormwind NPC on Elwynn Forest),
  never on a continent or the world, and never on a sibling zone. Placed through the game's world-position conversion
  (`PinsMap.Position`), which also handles map exploration's seamless map.
- Painted icons (`media/npcs/<name>-small.tga`, cut by `tools/make_npc_art.py` from `assets/npc-art-source.png`,
  and the moonwell by `tools/make_moonwell_art.py` from the owner's painting in `assets/originals/`; the kind-to-art
  table is `NK.ART` in `npcs/Kinds.lua`) for every kind; the owner's marker kit (2027-01-02: trainer, vendor and service pictures, one per profession, the smoked bronze disc `marker-ring` behind every pin, with each picture centred in it by
  `tools/center_map_icons.py` (run it after adding or re-cutting an icon);
  originals in `assets/originals/`), and the square plaques
  (`media/textures/npc-<kind>.tga`, drawn by `tools/make_npc_icons.py`) remain as the fallback. Pins are diamonds and the map's
  places are round, so they differ by shape. Reports are dimmed and greyed (60% opaque by default; the `reportAlpha` choice sets 20 to 100%, and at 100% they are in colour like your own), and their tooltip says "not seen by you
  yet". At most 300 markers at once (40 on the minimap).
- **Behind the markers** (optional, off by default): a shadow (a dark copy of the icon's shape, offset down and right) or a dark
  plate (a square), on the map and the minimap alike, for reading markers over busy map art.
- **One marker per spot.** Places whose markers would cover each other (nearer than one marker's width) share the owner's
  stack marker (`media/npcs/map-stack`, Design Studio part `C.StackCount`) with how many are there ("99+" past 99), on the
  world map and the minimap. Pointing at it or clicking it lists everyone there with their own pictures (`C.MapCard`,
  eight rows, the wheel for more). The same card is a single pin's tooltip and its actions menu; choosing one opens its actions. Instance entrances head the list, then services and
  trainers, then vendors and moonwells. A place searched for always leads its spot.
- Titles are shown with each word capitalised (`NK.TitleCase`; small joining words stay lower case), and a profession
  trainer noted without a profession takes it from its title (`NK.Profession`: "Artisan Tailor" is Tailoring).
- A click opens the NPC's actions, each with the owner's icon (`media/npcs/menu-*`): **Set waypoint** (replaces yours; named after the NPC through WaypointUI when available,
  otherwise the game's own waypoint, which has no custom name; a missing, failing or refusing WaypointUI API falls back
  to the game), **Pin this place** (the new pin
  window; needs Party pins), **Navigate here** (while Navigation is on), **Forget this NPC**; a merchant also has
  **Show items for sale** (first), greyed with its reason until some stock is noted. Nothing happens until one
  is chosen. Alt, Shift and Ctrl clicks go to the map's own click handlers, so the pin and ping shortcuts work over a
  marker.
- Redrawn when the map, the list or a choice changes; nothing runs per frame.

## What a merchant sells

**Show items for sale** (`npcs/Stock.lua`) opens one small window, reused, over the map: the merchant's name, area and how it
became known (seen by you, or reported), then its items, each with its icon, its full name in its quality colour and the game's own
tooltip on hover. Shift-click links the item in your chat box (the game's usual item click, `HandleModifiedItemClick`). A filter
box narrows a long list. Items are sorted by name; one the client hasn't met yet is asked for from the
game, a few at a time (once each per session), and the list settles as names arrive. It shows what was seen the **last time the
merchant's window was open**, not a promise: a merchant's stock can differ by level, reputation or season. A name the client hasn't loaded shows a spinner until
it arrives (the number only if the game has no such item). **Set waypoint** and **Navigate here** sit under the list.
Prices show where ForeverDB lists
them; nothing is bought or sent. It is built from the Design Studio's window, input, scroll, row and coin parts, as is
the map's filter menu (which follows those parts' type sizes, not the pins' text size choice). It closes with Esc, when the merchant leaves the list, and when the feature goes off.

## Sharing

`npcs/Share.lua`, prefix `TwichUINpc`, protocol 1. Sending is always the player's choice (the second settings tab, or
`/tui npcs send party|guild|<name>`; `send` alone asks for a name, filling in your target if it is a player).

- **What goes.** Only NPCs you dealt with yourself, unless "Also send what others sent you" is on. Each entry is
  `{ i, n, m, x, y, k (kind codes), c (class tokens), p (profession), t (title), f (side), s (item ids) }`: nothing about the
  sender, no dates. `f` and `s` are optional, so protocol 1 is unchanged: an older TwichUI sets them aside, and a list from one
  has neither. The question before sending states the count and the number of items; what is sent is exactly that list.
- **Messages.** `offer { t, k (parts), n (entries) }` then `part { t, i, l }` of at most 150 entries and 1,000 item ids each, at most
  60 parts (an older TwichUI refuses an offer of more than 20 parts, so it never reads a long list wrongly). Serialized, not
  compressed (nothing grows on arrival). Sent at BULK priority through AceComm and ChatThrottleLib, which lets about 800
  characters through a second, so **a list with stock in it takes longer** (a full one, minutes); the question says how long.
  One send every 20 seconds.
- **Receiving** checks, before anything is kept: the switch, the receive choice, readable text, the channel (whisper,
  party, raid, instance, guild), that a group message comes from someone in your group now, a per-sender rate
  (a burst of 25, then one a second), the size (40,000 characters), the version, the offer's numbers, each part once,
  and every entry (`ReadWire`). A transfer is held in memory only, three senders at most, until its parts are in or for
  180 seconds; a partial one is asked about as partial.
- **Receive choice** (`ui.npcMap.receive`): **Ask each time** (default: names the sender and how many are new to you,
  add to reports, or are yours already), **Add from party and guild** (without asking; a whisper still asks; one chat
  line says what was added), **Don't take any**. A list with nothing new is not asked about.
- Sent means the game took the message. Nothing claims anyone received it.

### Live sharing

Same prefix and protocol, one more message: `live { l = { entry, ... } }`, at most 5 entries, with the same entry form as
a list. It lets lists grow without long transfers. Three separate choices, all on by default (as is the feature itself): tell your group, tell your
guild (each its own), and take in what others tell. No question is asked per NPC, so each can be turned off.

- **Sending.** `npcs/Store.lua`'s `OnSeen` fires when you deal with an NPC yourself ("new", or "updated": it offered a
  kind it hadn't). It is queued for 6 seconds (a merchant's list can arrive in parts), then sent as it is then, to your
  party/raid/instance group and/or your guild, never a whisper. Only your own sightings go, never reports. Each NPC goes
  once per channel and session unless what it offers changes; 12 messages a minute at most, 20 waiting, 400 remembered;
  anything over is not sent (your list still has it).
- **Receiving** (`liveReceive`) checks what a list does (switch, readable text, channel, group membership now, size,
  version, every entry through `ReadWire`) and its own rate per sender (a burst of 20 entries, then one every 10
  seconds). Whisper is not accepted. Accepted entries are added through `MergeReported` quietly: reports from others,
  never changing an NPC you saw yourself, nothing printed. A TwichUI without live sharing sets the message aside as an
  unknown op. A live message carries the side and the stock too; an NPC is sent again when either changes.
- The "Lists sent to you" choice is about whole lists only; `Don't take any` there does not stop live messages, and the
  live choice does not stop lists.

## World Knowledge (the third tab)

`npcs/Knowledge.lua` (no frames) and `TwichUI_Settings/pages/NpcKnowledge.lua` (the tab). Browse the list: a search
(name, area, role, title, profession; every word has to match), an area, a role and a source filter, a count ("Showing
28 of 412 records"), and the chosen record's details. The list draws ten row frames however long it is.

- **Source** is only what the entry records: `own` (Seen by you), `rep` (From others, with how many times), or neither
  (Source not recorded, an older entry). The sender and the channel a report came through are not stored, so they are not
  shown, and no first-discovery date is kept: the date shown is the last visit (yours) or the last report.
- **Delete** a record, or **Delete filtered...** (only while a filter is on): the entries are read when the button is
  clicked and the question holds to them, so later arrivals or a changed filter never widen it. **Clear an area** removes
  every entry on exactly that map, whatever the filters show; the same NPC in another area stays, and so do maps inside it
  (a dungeon or district is an area of its own). All go through `NpcStore.ForgetMany`: one pass, one change notice (the map
  and the tab redraw once).
- **Send** a record or the shown results to your group, your guild or one player: `NpcShare.Plan/Offer/AskName` take an
  optional list of entries and a name for it, with the same question, protocol, part size and send gap as the whole list.
  Entries chosen this way are sent even when "Also send what others sent you" is off, and the question says how many of each
  go. No new channel and no schema change.

## Finding one from the map tools bar

With **Show NPC search** on (Map Toolbar, `docs/map-tools.md`), the bar has a field that searches this list and shows a chosen NPC on
the map (`NpcMap.Locate`, `npcs/Search.lua`, `npcs/SearchBar.lua`). A marker the kinds above hide is drawn only while it is
picked out; nothing saved changes and nothing is sent.

The same field finds a **merchant by what it sells**: type an item's name ("acorn") and the merchants that sell it appear like any
other result, nearest first, the row saying "Sells Tough Acorn" in place of the role (`npcs/Items.lua`, `Search.lua`). The words an
item's name lacks are looked for in the NPC's own text, so "acorn goldshire" works; an NPC that matches by its own text is not
also described by items. Searching only matches items whose names this client has, so for the rest the search asks the game for
names while the list is open (at most 20 every half second, 1,500 in a session, nothing once the list closes) and searches again
once when some arrive. An NPC of the other side is never a result.

With **Show NPC filter button** on (the same page), a funnel button on the bar opens a menu of these kinds (`npcs/FilterMenu.lua`): the
same `show.<kind>` choices as the settings, so the two always agree. See `docs/map-tools.md` (NPC filter button).

## Settings

`ui.npcMap` (in the profile): `show.<kind>`, `trainerClass` (`mine` / `all`), `reports`, `reportAlpha` (20 to 100, 60), `backdrop` (`none` / `shadow` / `plate`), `labels`, `iconSize` (60 to
150), `receive` (`ask` / `auto` / `off`), `sendReports`, `liveGroup`, `liveGuild`, `liveReceive`. All stay on this computer when a setup is shared (`network`).

## The probe

`/tui npcs probe` (or the Probe button) prints, for this session only, what the game reported at each merchant, trainer
or service window: the interaction type, the NPC's creature id and name, your map and place, whether the client gives
the NPC's own position (`UnitPosition("npc")`), the merchant's items by class and subclass, repairs, the trainer type and
skill line, the NPC's side, how many item ids were kept, and what would be noted. Nothing is saved or sent. With the switch off it only prints.

## Still to check in the game

1. `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` fires with the types above for bankers, innkeepers, auctioneers, stable
   masters, flight masters, spirit healers and guild registrars on Forever.
2. `UnitGUID("npc")` and `UnitName("npc")` name the NPC while its window is open (and the GUID's form).
3. A merchant's list is complete at `MERCHANT_SHOW` or a moment later; `CanMerchantRepair` answers.
4. Reagent vendors' items are item class 5, arrows and bullets 6, food and drink 0/5 on Forever.
5. `C_Trainer.GetTrainerType()` at a class trainer (General), a profession trainer (Tradeskills) and a pet trainer, and
   whether weapon masters or riding trainers also report General (they would be listed as class trainers).
6. Whether `UnitPosition("npc")` gives the NPC's own position (the probe says). If it does, marks could be exact.
7. Markers on the world map and on map exploration's seamless map: placement, the click menu, dimmed reports.
8. Sharing between two or more clients over whisper, party and guild: the question, auto from guild, a whisper asking
   on auto, and how long a full list takes to arrive.
9. `UnitFactionGroup("npc")` returns `Alliance` or `Horde` for faction NPCs and nothing (or `Neutral`) for neutral ones such as
   Booty Bay's (the probe prints "side"). Until this is seen, a wrong or missing answer shows an NPC to both sides, as before.
10. `GetMerchantItemID` is filled for every listing once the merchant's list is in, and stock lists look right for a merchant
    with more than one page.
11. For an item this client has never met: `C_Item.RequestLoadItemDataByID` brings in its name, `GET_ITEM_INFO_RECEIVED` fires,
    and a search for it then finds the merchant. Items other players' lists mention are the case that matters.
12. **Show items for sale** over the world map: the window sits above it, rows have the right icon, name colour and tooltip,
    Shift-click links the item into chat, and Esc closes it.
13. How long a list with stock takes to arrive, and that live messages with stock don't hold up the other addon traffic.
