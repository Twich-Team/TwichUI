# Adventure Center: WoW Forever API audit

- **Source:** Gethe `wow-ui-source`, branch `forever`, commit `733304ddcbc8d5253be566457fd2e95f59985d76`
- **Client version (version.txt):** `1.60.1.71346`
- **Method:** static reading of the source only. Nothing here was tested in a real client.
- Paths below are relative to `Interface/AddOns/`. Doc line numbers point to the `Name =` line of the entry in `Blizzard_APIDocumentationGenerated/`.

## 0. Read this first: how Forever loads (this changes the premise)

Forever is **not** the `vanilla` game type in this tree. It is its own game type, **`camelot`**:

- `Blizzard_ProjectConstants/Camelot/ProjectConstants.lua:1-2` sets `WOW_PROJECT_CAMELOT = 18; WOW_PROJECT_ID = WOW_PROJECT_CAMELOT`. It loads only for `camelot` (`Blizzard_ProjectConstants.toc`).
- In this tree, `[Family]` resolves to `Mainline` and `[Game]` resolves to `Camelot`. For example, `Blizzard_FrameXML.toc:17` lists `[Family]\TutorialFrame.lua`, and only `Mainline/TutorialFrame.lua` exists.
- The `mainline` tag **includes** camelot. Blizzard has to opt camelot out explicitly, e.g. `[AllowLoadGameType mainline] [ExcludeLoadGameType camelot]` (`Blizzard_UIPanels_Game.toc:44,52,61,140`) and `## ExcludeLoadGameType: camelot` (GarrisonUI, GroupFinder, PVPUI).
- `classic`, `vanilla` and `standard` do **not** include camelot. Blizzard lists them separately (`## AllowLoadGameType: classic, camelot` in GroupFinder_VanillaStyle, `standard, camelot` in MoneyReceipt). Vanilla-tagged files such as `Vanilla/BankFrame.lua` therefore do **not** load for Forever.
- `Blizzard_Game/Camelot/EventRouting.lua` `InitEvents()` calls `RegisterSharedEvents()`, `RegisterMainlineEvents()` and `RegisterCamelotEvents()`.

So Forever is a vanilla-ruleset game running the **modern (Mainline / 12.x-era) UI and API**, with `Camelot/` overrides. That includes the Midnight-style secret-value system (`C_Secrets`, `SecretArguments`, `SecretWhen*`, `C_RestrictedActions`).

"Forever-loaded" below means the file is reachable from a `.toc` line that passes the camelot filter under the rules above (untagged lines, `mainline` or `camelot` tags, no camelot exclusion).

**Verdict legend**
- **CONFIRMED**: a Forever-loaded Blizzard file calls or registers it.
- **DOC-ONLY**: it is in the generated docs, but no Forever-loaded caller was found (or only PTR or tutorial code). This is unverified for vanilla data.
- **ABSENT**: no doc entry and no Forever-loaded caller.

## 1. Summary table

| Feature | API / event | Evidence (file:line) | Verdict | Fallback |
|---|---|---|---|---|
| Instance id | `GetInstanceInfo()` returns `name, instanceType, difficultyID, difficultyName, maxPlayers, dynamicDifficulty, isDynamic?, instanceID, instanceGroupSize, lfgDungeonID?, hasWorldTier` | Doc: InstanceDocumentation.lua:103 (no secret flags). Calls: FrameXML/InstanceDifficulty.lua:183, FrameXMLUtil/AdventureGuideUtil.lua:32 (`select(8)`), LFGUtil/Mainline/LFGUtil.lua:26 | CONFIRMED | `IsInInstance()` plus `GetRealZoneText()` |
| In instance | `IsInInstance()` returns `isInInstance, instanceType` | Doc: InstanceDocumentation.lua:170. Call: FrameXMLUtil/DifficultyUtil_Shared.lua:56 | CONFIRMED | `select(2, GetInstanceInfo())` |
| Map | `C_Map.GetBestMapForUnit(unit)` returns `uiMapID?` ("player and party only") | Doc: MapDocumentation.lua:49. Call: FrameXMLUtil/Mainline/MapUtil.lua:76 | CONFIRMED | Instance ID from `GetInstanceInfo` |
| Zone text | `GetRealZoneText([mapID])` | Doc: ZoneScriptDocumentation.lua:28. Call: ObjectiveTracker/Blizzard_ObjectiveTrackerUIWidgetContainer.lua:10 | CONFIRMED | `GetInstanceInfo()` name |
| Login / reload | `PLAYER_ENTERING_WORLD (isInitialLogin, isReloadingUi)` | Doc: SystemDocumentation.lua:134. Handled: ChatFrameBase/Mainline/ChatFrameOverrides.lua:99, Game/Camelot/EventRouting.lua | CONFIRMED | `PLAYER_LOGIN` |
| Zone change | `ZONE_CHANGED_NEW_AREA` | Doc: MapDocumentation.lua:663. Reg: FrameXML/Mainline/ZoneText.lua:78, Minimap/Mainline/Minimap.lua:375 | CONFIRMED | Poll on `PLAYER_ENTERING_WORLD` |
| Lockout refresh | `UPDATE_INSTANCE_INFO` | Doc: EncounterInfoDocumentation.lua:90. Reg: FrameXML/InstanceDifficulty.lua:6, GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua:40, RaidFrame/Mainline/RaidFrame.lua:11 | CONFIRMED | n/a |
| Lock dialog | `INSTANCE_LOCK_START` / `INSTANCE_LOCK_STOP` (no payload) | Doc: EncounterInfoDocumentation.lua:66/72. Routed: Game/Shared/EventRouting.lua:82-83 | CONFIRMED | `GetInstanceLockTimeRemaining()` |
| Reset warning | `INSTANCE_RESET_WARNING (warningMessage, timeLeft)` | Doc: ChatInfoDocumentation.lua:2725. Routed: Game/Mainline/EventRouting.lua:54 | CONFIRMED | n/a |
| Reset action | `ResetInstances()`, `CanShowResetInstances()` | Doc: InstanceDocumentation.lua:195/36. Call: StaticPopup_Game/GameDialogDefs.lua:662 | CONFIRMED | n/a |
| Reset result text | `CHAT_MSG_SYSTEM` + `INSTANCE_RESET_SUCCESS` / `ERR_RAID_GROUP_ONLY` | CHAT_MSG_SYSTEM doc: ChatInfoDocumentation.lua:2452, flagged **`SecretInChatMessagingLockdown`**. Global strings: **not in this tree** | Event DOC-ONLY; strings ABSENT from source | Record the reset when `ResetInstances` is called; match the string only if `not issecretvalue(text)` |
| Boss kill | `BOSS_KILL (encounterID, encounterName)` | Doc: EncounterInfoDocumentation.lua:15. Reg: FrameXML/BossBannerToast.lua:182 (mainline-tagged, so it loads for Forever) | CONFIRMED | n/a |
| Encounter start/end | `ENCOUNTER_START (encounterID, encounterName, difficultyID, groupSize)`; `ENCOUNTER_END (..., success, encounterUnitStatus)` | Doc: EncounterInfoDocumentation.lua:53/38. Only caller: PTRFeedback/Blizzard_PTRFeedback_Events.lua:265 (`OnlyBetaAndPTR`) | DOC-ONLY | `BOSS_KILL`; `UNIT_DIED` on known boss GUIDs |
| Encounter loot | `ENCOUNTER_LOOT_RECEIVED (encounterID, itemID, itemLink, quantity, itemName*, fileName*)` | Doc: LootDocumentation.lua:130. Reg: FrameXML/BossBannerToast.lua:183. *Caller reads args 5-6 as `playerName, className` (line 194) | CONFIRMED | `CHAT_MSG_LOOT` |
| Combat log | `COMBAT_LOG_EVENT_UNFILTERED` | Doc: CombatLogDocumentation.lua:130, **`HasRestrictions`**. Blizzard reads it only via `C_CombatLogSecure.GetCurrentEventInfo` (Environment **SecureOnly**), CombatLogProcessor/Blizzard_CombatLogProcessor.lua:105 | Restricted | Do not depend on it |
| CL payload | `CombatLogGetCurrentEventInfo` / `C_CombatLog.GetCurrentEventInfo` | **Not** in public `C_CombatLog` docs. Only an alias in DeprecatedCombatLog/Deprecated_CombatLog.lua:18 (CVar-gated, and points at the undocumented function). Comment: "relocated to the secure environment" | ABSENT for addons | `UNIT_DIED`, `BOSS_KILL` |
| Deaths | `UNIT_DIED (unitGUID)`, `PARTY_KILL (attackerGUID, targetGUID)` | Doc: UnitDocumentation.lua:4224/3724, **`SecretWhenUnitIdentityRestricted`**. No registration found (the strings appear only as CL filter keys) | DOC-ONLY, may be secret | Check `issecretvalue`; skip if secret |
| Encounter Journal UI | `Blizzard_EncounterJournal` | toc: `## AllowLoadGameType: standard, classic`, so it does **not** load for camelot. The Camelot micro menu gates EJ through `GameRulesUtil.EJIsDisabled` (MicroMenu/Camelot/MicroMenuContainerOverrides.lua:14) | ABSENT (UI) | Ship our own boss list and loot tables |
| EJ API | `EJ_GetEncounterInfo`, `EJ_GetInstanceInfo`, `EJ_GetCreatureInfo`, `EJ_GetLootInfoByIndex` | **Not** in generated docs. Callers only in non-Forever features (WeeklyRewards, Delves, PTR) | ABSENT (unverified) | Static data |
| EJ API (C_) | `C_EncounterJournal.GetLootInfoByIndex(index, encounterIndex?)` returns `EncounterJournalItemInfo` | Doc: EncounterJournalDocumentation.lua:105 (`MayReturnNothing`) | DOC-ONLY | Static data |
| Portrait | `SetPortraitTextureFromCreatureDisplayID(tex, displayID)` | Doc: UnitDocumentation.lua:584. Callers only in Delves UI | DOC-ONLY | Class/skull icon; static displayIDs |
| Roster count | `GetNumGroupMembers()`, `IsInRaid()`, `GetRaidRosterInfo(i)` | Not in generated docs. Calls: Calendar/Mainline/Blizzard_Calendar.lua:4022, CompactRaidFrames/Blizzard_CompactRaidFrameContainer.lua:396 | CONFIRMED (undocumented) | n/a |
| Roster event | `GROUP_ROSTER_UPDATE` | Doc: PartyInfoDocumentation.lua:678. Reg: BuffFrame/BuffFrame.lua:332 | CONFIRMED | n/a |
| Name | `UnitName(unit)` returns `name, unitServer` (2nd return is a **surname** in Forever, see §3) | Doc: UnitDocumentation.lua:2489, **`SecretWhenUnitNameIdentityRestricted`**. Forever override: FrameXMLUtil/Camelot/NameUtil.lua:5 | CONFIRMED, may be secret | Key by GUID; use the name only for display |
| GUID | `UnitGUID(unit)` | Doc: UnitDocumentation.lua:1241, **`SecretWhenUnitIdentityRestricted`**, unit type `UnitTokenPvPRestrictedForAddOns`. Call: AddOnList/AddonList.lua:16 | CONFIRMED, may be secret | `UnitGUID("player")` captured at login |
| Full name | `UnitFullName`, `UnitNameUnmodified` | Doc: UnitDocumentation.lua:1224/2523, `SecretWhenUnitIdentityRestricted`. Call: FrameXMLUtil/Camelot/NameUtil.lua:15 | CONFIRMED | `UnitName` |
| Display name | `GetUnitName(unit, showSurname)` (Lua wrapper) | UnitFrame/Mainline/UnitFrame.lua:1094 calls `NameUtil.FormatUnitNameForDisplay` (Camelot version) | CONFIRMED | n/a |
| Class/level/role | `UnitClass` (className is `ConditionalSecret`), `UnitLevel`, `UnitGroupRolesAssigned` | Doc: UnitDocumentation.lua:911/2474/1318. Call: CompactRaidFrames/...Container.lua:525 | CONFIRMED | Cache values out of combat |
| Realm | `GetRealmName()`, `GetNormalizedRealmName()` | Doc: ConnectionDocumentation.lua:69, PlayerScriptDocumentation.lua:651. Call: UnitPopup/Mainline/UnitPopupUtils.lua:126 | CONFIRMED | n/a |
| Chat loot | `CHAT_MSG_LOOT` / `CHAT_MSG_MONEY` / `CHAT_MSG_CURRENCY` (standard 17+ arg chat payload) | Doc: ChatInfoDocumentation.lua:1814/1841/1511. **Not** lockdown-secret. Reg: ChatFrameBase/Shared/ChatTypeInfoConstants.lua:227/231 | CONFIRMED | `GetMoney()` deltas |
| Loot window | `LOOT_OPENED (autoLoot, isFromItem)`, `LOOT_SLOT_CLEARED (slot)`, `LOOT_CLOSED`, `LOOT_READY (autoloot)` | Doc: LootDocumentation.lua:218/259/187/229. Reg: UIPanels_Game/Mainline/LootFrame.lua:59-60,7 (`LOOT_READY` has no caller) | CONFIRMED (`LOOT_READY` DOC-ONLY) | `LOOT_OPENED` |
| Loot slots | `GetNumLootItems`, `GetLootSlotInfo`, `GetLootSlotLink` | Not in generated docs. Calls: LootFrame.lua:227-228, 69 | CONFIRMED (undocumented) | n/a |
| Loot source | `GetLootSourceInfo` | No doc, no caller | ABSENT | Target GUID at `LOOT_OPENED` |
| Rolls | `START_LOOT_ROLL (rollID, rollTime, lootHandle?)` | Doc: LootDocumentation.lua:406. Reg: UIPanels_Game/Mainline/GroupLootFrame.lua:1047 | CONFIRMED | n/a |
| Rolls done | `LOOT_ROLLS_COMPLETE (lootHandle)` | Doc: LootDocumentation.lua:239. No caller | DOC-ONLY | `C_LootHistory` events |
| Loot history | `C_LootHistory.GetAllEncounterInfos/GetSortedDropsForEncounter/GetInfoForEncounter`; `LOOT_HISTORY_UPDATE_DROP/ENCOUNTER` | Doc: LootHistoryDocumentation.lua:11-117. Loaded: FrameXML/Mainline/LootHistory.lua plus Camelot/LootHistory.lua (`ShouldAutoOpen` returns false) | CONFIRMED | `CHAT_MSG_LOOT` |
| Money | `GetMoney()`, `PLAYER_MONEY` | Doc: PlayerScriptDocumentation.lua:642, CurrencyInfoDocumentation.lua:635. Reg: MoneyFrame/Mainline/MoneyFrame.lua:30, UIPanels_Game/Camelot/BankFrame.lua:413 | CONFIRMED | n/a |
| Exclude vendor/mail | `PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE (type)`; `Enum.PlayerInteractionType` Merchant=5, MailInfo=17, Auctioneer=21, TradePartner=1, Banker=8 | MoneyReceipt/Blizzard_MoneyReceipt.lua:4-20 (toc `standard, camelot`) does exactly this (`GetMoney` delta for Merchant/Mail). Enum: PlayerInteractionManagerConstantsDocumentation.lua:14-34 | CONFIRMED (best) | n/a |
| Legacy open events | `MERCHANT_SHOW/CLOSED`, `MAIL_SHOW/CLOSED`, `AUCTION_HOUSE_SHOW/CLOSED`, `TRADE_SHOW/CLOSED` | Docs: MerchantFrameDocumentation.lua:110, MailInfoDocumentation.lua:146, AuctionHouseDocumentation.lua:1235, TradeInfoDocumentation.lua:141. Reg: TRADE_SHOW in UIPanels_Game/Mainline/TradeFrame.lua:7; AUCTION_HOUSE_SHOW in Game/Mainline/EventRouting.lua:14; MERCHANT/MAIL only in tutorials or none | TRADE/AH CONFIRMED; MERCHANT/MAIL DOC-ONLY | Use the interaction-manager events |
| Loot global strings | `LOOT_ITEM_SELF`, `LOOT_ITEM`, `LOOT_ITEM_PUSHED_SELF`, `LOOT_ITEM_SELF_MULTIPLE`, `LOOT_MONEY_SPLIT`, `YOU_LOOT_MONEY` | GlobalStrings.lua is **not in this tree**, and no Forever-loaded file references these names | ABSENT from source | Convert the global to a pattern at runtime with a nil-guard; prefer `GetMoney` deltas |
| Item info | `C_Item.GetItemInfo(item)` (18 returns incl. `classID, subclassID, bindType, expansionID`) | Doc: ItemDocumentation.lua:626 (`MayReturnNothing`). 75 calls, e.g. AuctionHouseUI/Shared/...BrowseResultsFrame.lua:161 | CONFIRMED | `Item` mixin |
| Item info (global) | `GetItemInfo`, `GetItemInfoInstant`, `IsEquippableItem`, `GetItemCount`, `GetItemClassInfo` | Not documented, no Forever caller, no deprecation alias (Blizzard_Deprecated has only Classic/Mainline 12.x files) | ABSENT | `C_Item.*` equivalents |
| Item cache | `GET_ITEM_INFO_RECEIVED (itemID, success)`, `ITEM_DATA_LOAD_RESULT`, `C_Item.RequestLoadItemDataByID` | Doc: ItemDocumentation.lua:1813/1855/1710. Reg: AuctionHouseUI/Shared/...SharedTemplates.lua:289; ObjectAPI/Mainline/AsyncCallbackSystem.lua:18 | CONFIRMED | n/a |
| Item mixin | `Item:CreateFromItemID`, `ItemMixin:ContinueOnItemLoad` | ObjectAPI/Mainline/Item.lua:40, 330 (`[Family]\Item.lua`, untagged) | CONFIRMED | n/a |
| Item misc | `C_Item.GetItemInfoInstant`, `C_Item.IsEquippableItem`, `C_Item.GetItemClassInfo/GetItemSubClassInfo` | Doc: ItemDocumentation.lua:659/1324/404/1020. Calls: FrameXML/SecureTemplates.lua:433, AuctionHouseUI/Shared/Blizzard_AuctionData.lua:94, AuctionHouseUI/Camelot/Blizzard_AuctionData.lua:199 | CONFIRMED | n/a |
| Item count | `C_Item.GetItemCount(item, includeBank, includeUses, includeReagentBank, includeAccountBank)` | Doc: ItemDocumentation.lua:451. Call: FrameXMLUtil/ItemUtil.lua:320 | CONFIRMED (whether bank counts work while away from the bank is unverified) | Our own bank snapshot |
| Tooltip data | `C_TooltipInfo.GetHyperlink/GetItemByID/GetBagItem` | Doc: TooltipInfoDocumentation.lua:337/439/137. Used by SharedXMLGame/Tooltip/TooltipDataHandler.lua:251 | CONFIRMED | n/a |
| Quests done | `C_QuestLog.IsQuestFlaggedCompleted(questID)` | Doc: QuestLogDocumentation.lua:916. Call: FrameXMLUtil/Mainline/QuestUtils.lua:251 | CONFIRMED | n/a |
| All done | `C_QuestLog.GetAllCompletedQuestIDs()`; legacy `GetQuestsCompleted` | Doc: QuestLogDocumentation.lua:116, no caller; legacy is absent | DOC-ONLY / ABSENT | Per-ID `IsQuestFlaggedCompleted` |
| Quest log | `C_QuestLog.GetNumQuestLogEntries()`, `C_QuestLog.GetInfo(i)`; legacy `GetQuestLogTitle` | Doc: QuestLogDocumentation.lua:303/191. Call: UIPanels_Game/Camelot/QuestMapFrameUtils.lua:16, Mainline/QuestMapFrame.lua:166. Legacy absent | CONFIRMED / legacy ABSENT | n/a |
| Quest events | `QUEST_LOG_UPDATE`, `QUEST_TURNED_IN (questID, xpReward, moneyReward)` | Doc: QuestLogDocumentation.lua:1371/1394. Routed: Game/Shared/EventRouting.lua:66; Reg: ObjectiveTracker/Blizzard_BonusObjectiveTracker.lua:4 | CONFIRMED | n/a |
| Reputation | `C_Reputation.GetFactionDataByID(id)` returns `FactionData` (`currentStanding`, `reaction`, thresholds); legacy `GetFactionInfoByID` | Doc: ReputationInfoDocumentation.lua:48/341. Camelot rep UI uses `C_Reputation.GetNumFactions/GetFactionDataByIndex` (UIPanels_Game/Camelot/ReputationFrame.lua:165-166); ByID used in FrameXMLUtil/Mainline/ReputationUtil.lua:18. Legacy absent | CONFIRMED / legacy ABSENT | Iterate by index |
| Rep event | `UPDATE_FACTION`; `CHAT_MSG_COMBAT_FACTION_CHANGE` | Doc: PaperDollInfoDocumentation.lua:430, ChatInfoDocumentation.lua:1375. Reg: UIPanels_Game/Camelot/ReputationFrame.lua:97 | CONFIRMED | n/a |
| XP | `UnitXP`, `UnitXPMax`, `PLAYER_XP_UPDATE`, `CHAT_MSG_COMBAT_XP_GAIN` | Doc: UnitDocumentation.lua:3474/3489/3996, ChatInfoDocumentation.lua:1456. Reg: StatusTrackingBar/Shared/ExpBar.lua:53; ChatTypeInfoConstants.lua:213 | CONFIRMED | Diff `UnitXP` |
| Lockouts | `RequestRaidInfo()`, `GetNumSavedInstances()`, `GetSavedInstanceInfo(i)` (14 returns, see §5) | Not in generated docs. Calls: GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua:158/217/219, RaidFrame/Mainline/RaidFrame.lua:50/157 | CONFIRMED (undocumented) | n/a |
| Bags | `C_Container.GetContainerNumSlots/GetContainerItemInfo/GetContainerNumFreeSlots/GetContainerItemID` | Doc: ContainerDocumentation.lua:313/192/297/175. Calls: MainMenuBarBagButtons/Shared/MainMenuBarBagButtons.lua:273, UIPanels_Game/Camelot/BankFrame.lua:98 | CONFIRMED | n/a |
| Bags (legacy) | Global `GetContainerItemInfo`, `GetContainerNumSlots`, etc. | Only in BoostTutorial (dead path); no doc | ABSENT | `C_Container` |
| Bag events | `BAG_UPDATE (bagID)`, `BAG_UPDATE_DELAYED` | Doc: ContainerDocumentation.lua:659/675. Many registrations | CONFIRMED | n/a |
| Bank events | `BANKFRAME_OPENED/CLOSED`, `PLAYERBANKSLOTS_CHANGED (slot)`, `BANK_TABS_CHANGED (bankType)` | Doc: BankDocumentation.lua:396/390/412/380. Reg: FrameXML/Mainline/EquipmentManager.lua:70 (weak, see §6), UIPanels_Game/Camelot/BankFrame.lua:351 | PLAYERBANKSLOTS/BANK_TABS CONFIRMED; BANKFRAME_* CONFIRMED-weak | `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` with Banker=8 |
| Bank IDs | `Enum.BagIndex`: Accountbanktab=-3, Characterbanktab=-2, **Keyring=-1**, Backpack=0, Bag_1..4=1..4, ReagentBag=5, CharacterBankTab_1..9=6..14, AccountBankTab_1..9=15..23 | BagIndexConstantsDocumentation.lua:25-51. **`BANK_CONTAINER` is not defined in any Forever-loaded file** (only Vanilla/BankFrame.lua, which does not load) | CONFIRMED | Use `Enum.BagIndex.*`, never the literal -1 |
| Bag count consts | `NUM_BAG_SLOTS`, `NUM_REAGENTBAG_SLOTS`, `NUM_CHARACTER_BANK_SLOTS`, `KEYRING_CONTAINER` | FrameXMLBase/Constants.lua:165-174, sourced from C `Constants.InventoryConstants.*`; numeric values are **not in source** | CONFIRMED (values unknown) | Read them at runtime |
| Bank access | `C_Bank.CanViewBank(bankType)`, `C_Bank.FetchPurchasedBankTabData(bankType)` | Doc: BankDocumentation.lua:91/241. Call: UIPanels_Game/Camelot/BankFrame.lua:91/115 | CONFIRMED | n/a |
| Use / pickup | `C_Container.UseContainerItem`, `C_Container.PickupContainerItem` | Doc: ContainerDocumentation.lua:584/420. **No** `IsProtectedFunction`/`HasRestrictions` flag in the docs (behavior in combat is not documented here) | CONFIRMED | Call only from user clicks, out of combat |
| Durability | `GetInventoryItemDurability(slot)`, `UPDATE_INVENTORY_DURABILITY` | Function not in generated docs; event doc PaperDollInfoDocumentation.lua:442. Calls: UIPanels_Game/Camelot/PaperDollFrame.lua:1598; Reg: UIPanels_Game/Mainline/MerchantFrame.xml:287 | CONFIRMED | n/a |
| Equip sets | `C_EquipmentSet.*` | Doc: EquipmentManagerDocumentation.lua:119+. Caller: ChatFrameBase/Shared/SlashCommands.lua:815 (`/equipset`). EquipmentManager.lua is tagged `wrath..mainline`, so it does load | DOC + generic caller; the feature may be disabled in Forever | Treat as optional |
| Combat | `InCombatLockdown()`, `PLAYER_REGEN_DISABLED/ENABLED` | Doc: RestrictedActionsDocumentation.lua:45, UnitDocumentation.lua:3885/3891 | CONFIRMED | n/a |
| Addon restrictions | `C_RestrictedActions.IsAddOnRestrictionActive(type)`, `ADDON_RESTRICTION_STATE_CHANGED (type, state)`; types Combat=0, Encounter=1, ChallengeMode=2, PvPMatch=3, Map=4, Chat=5 | RestrictedActionsDocumentation.lua:55/97; RestrictedActionsConstantsDocumentation.lua:26-31 | DOC-ONLY | Treat as "maybe restricted" |
| Secret probes | `issecretvalue`, `canaccessvalue`, `C_Secrets.HasSecretRestrictions()`, `C_Secrets.ShouldUnitIdentityBeSecret(unit)` | FrameScriptDocumentation.lua:287/65, SecretPredicateAPIDocumentation.lua:93/305. Call: UnitFrame/Shared/UnitFrameUtil.lua:120,378 | CONFIRMED | n/a |
| LFG search | `C_LFGList.Search(...)` | Doc: LFGListInfoDocumentation.lua:572, **`HasRestrictions`**. Forever caller: GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Browse.lua:345, called only from a button `OnClick` (line 327) | CONFIRMED, restricted | Search only from a user click |
| Auction house | `C_AuctionHouse.SendBrowseQuery/SendSearchQuery/ReplicateItems` | Doc: AuctionHouseDocumentation.lua:1021/1031/946. AH UI loads for Forever (toc `mainline...` plus `[Game]\Blizzard_AuctionData.lua [camelot]`). Search calls: Shared/Blizzard_AuctionHouseFrame.lua:753/823. Post/Bid/Cancel/Purchase are **`HasRestrictions`** | CONFIRMED | n/a |
| Legacy AH | `QueryAuctionItems`, `CanSendAuctionQuery` | Only mentioned in a doc comment; no function | ABSENT | `C_AuctionHouse` |

## 2. Notes on secret values and restrictions

- This client ships the full secret-value system. `C_Secrets.HasSecretRestrictions()` is documented as: "If false, all APIs that are tagged as potentially returning secrets will never do so" (SecretPredicateAPIDocumentation.lua:95). Whether Forever has it switched on cannot be read from source. **Check at runtime.**
- Identity APIs (`UnitName`, `UnitGUID`, `UnitFullName`, `UnitClass`, `UnitGroupRolesAssigned`, `UNIT_DIED`, `PARTY_KILL`) are tagged `SecretWhenUnitIdentityRestricted` / `SecretWhenUnitNameIdentityRestricted`. Wrap every read in `if issecretvalue(x) then ... end`. Blizzard's own code branches on `C_Secrets.ShouldUnitIdentityBeSecret(unit)` (UnitFrame/Shared/UnitFrameUtil.lua:120).
- `CHAT_MSG_SYSTEM` (and party, raid, say and similar) carry `SecretInChatMessagingLockdown`. `CHAT_MSG_LOOT`, `CHAT_MSG_MONEY`, `CHAT_MSG_CURRENCY`, `CHAT_MSG_COMBAT_XP_GAIN` and `CHAT_MSG_COMBAT_FACTION_CHANGE` do **not**. So parsing a reset message from system chat can fail during lockdown, while loot and money chat should still work.
- `HasRestrictions = true` is not explained anywhere in the source. On Retail it marks hardware-event or protected requirements, but that is an inference, not something this tree states. `SecretArguments = "AllowedWhenUntainted"` (on most functions) means addon (tainted) code must not pass secret values *into* the call.
- Combat log: the public `C_CombatLog` namespace has no `GetCurrentEventInfo`. Blizzard's own processor uses `C_CombatLogSecure` (`Environment = "SecureOnly"`). `C_CombatLog.IsCombatLogRestricted()` exists (CombatLogDocumentation.lua:69). An undocumented-purpose `C_CombatLogInternal.GetCurrentEventInfo` (Environment All, empty return list) also exists. **Do not design around CLEU.**

## 3. Names in Forever (surname, not realm)

- `Blizzard_FrameXMLUtil.toc:58-59` replaces `NameUtil.lua` with `Camelot\NameUtil.lua` for camelot.
- The Camelot version treats `UnitName(unit)`'s 2nd return as a **surname** and joins it with `Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR` (Camelot/NameUtil.lua:5-9). It splits full names with `"^([^-]+)"..SEP.."(.*)"` (line 32).
- `UnitPopup/Mainline/UnitPopupUtils.lua:126-131` shows both models: if `RegionalUniqueNamesEnabled()`, it uses the SURNAME separator; otherwise it uses the REALM separator (`-`).
- The separator's actual character is defined in C and is **not** in source. It is very likely a space, consistent with player names that contain spaces.
- Related: `RegionalUniqueNamesEnabled()` (UnitDocumentation.lua:536), `C_PlayerInfo.ShouldDisplaySurname()` (PlayerInfoDocumentation.lua:358), `C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator(fullName)` (NameUtilDocumentation.lua:11, used for `/who` at UIPanels_Game/Mainline/ItemRefHandlers.lua:38).
- **Advice:**
  - Key people by `UnitGUID` (when it isn't secret).
  - Never split names on `-` or a space to get a realm.
  - Store the display name exactly as returned.
  - Expect `playerName` in `CHAT_MSG_*` to possibly contain the separator.
  - `GetNormalizedRealmName()` still exists.

## 4. Encounter Journal and boss visuals

- `Blizzard_EncounterJournal.toc`: `## AllowLoadGameType: standard, classic` (camelot is excluded, under the tag model in §0). Within it, only `Cata\` (cata, mists) and Mainline files carry the UI; `[Family]\..._Bootstrap.lua [vanilla, tbc, wrath]` resolves to a non-existent `Mainline` path for vanilla. `EncounterJournal_LoadUI` is defined only in that addon.
- The Camelot micro menu still lists `EJMicroButton`, gated by `GameRulesUtil.EJIsDisabled()` (SharedXML/GameRulesUtil.lua:78). With the addon unloadable, assume the EJ is unavailable.
- Legacy `EJ_*` functions are **not** in the generated docs. `C_EncounterJournal` is documented (GetLootInfo, GetLootInfoByIndex, GetEncountersOnMap, GetInstanceForGameMap, IsEncounterComplete, ...), but there is no Forever caller and no proof that vanilla EJ data exists.
- **Fallback:** ship a static table of dungeon/raid → bosses → encounterIDs → loot. Use `BOSS_KILL` for kill detection. For portraits use class/skull atlases, or `SetPortraitTextureFromCreatureDisplayID` with hard-coded displayIDs (DOC-ONLY).

## 5. Lockouts

`GetSavedInstanceInfo(i)` returns, as read by Forever code:

`name, lockoutID, resetSeconds, difficultyID, locked, extended, instanceIDMostSig, isRaid, maxPlayers, difficultyName, numEncounters, encounterProgress, extendDisabled, instanceMapID`

Sources: RaidFrame/Mainline/RaidFrame.lua:157 and Blizzard_LFGVanilla_Listing.lua:219, which also calls `C_RaidLocks.GetRedirectedDifficultyID(mapID, difficultyID)`.

Flow:
1. Call `RequestRaidInfo()`.
2. Wait for `UPDATE_INSTANCE_INFO`.
3. Iterate `GetNumSavedInstances()`.

Also: `GetNumSavedWorldBosses` is used alongside it, `RAID_INSTANCE_WELCOME (mapname, timeLeft, locked, extended)` is documented at ChatInfoDocumentation.lua:2787, and the Camelot difficulty tooltip names 5/10/20/40-player sizes (FrameXML/Camelot/InstanceDifficultyOverrides.lua:1-6).

## 6. Inventory and bank details

- Forever uses the **tabbed bank model**, not the vanilla one. `UIPanels_Game.toc:138,141` loads `[Game]\BankFrame.lua/.xml` for camelot, and `Vanilla\BankFrame.lua` (which uses `BANK_CONTAINER`) is vanilla-only.
- The Camelot bank uses `Enum.BankType.Character/Account`, `C_Bank.FetchPurchasedBankTabData`, and `Enum.BagIndex.CharacterBankTab_1 + n - 1` (Camelot/BankFrame.lua:315). It also has `C_Bank.ShouldUsePlayerBagsInBank()` (line 87), which suggests vanilla-style bank bags mapped onto tabs.
- `-1` is **Keyring** in this enum, so a legacy `BANK_CONTAINER = -1` assumption would read the keyring.
- Readability while the bank is closed is **not** established by source. Blizzard reads bank slots only from the open BankFrame.
  - **Fallback:** snapshot all bank tabs when the Banker interaction opens (`PLAYER_INTERACTION_MANAGER_FRAME_SHOW`, type 8, or `BANKFRAME_OPENED`), store it in SavedVariables, and update it on `PLAYERBANKSLOTS_CHANGED`, `BAG_UPDATE` and `BANK_TABS_CHANGED` while open.
  - Treat `C_Item.GetItemCount(..., includeBank=true)` away from the bank as unverified.
- `BANKFRAME_OPENED`: the only registration is FrameXML/Mainline/EquipmentManager.lua:70. That toc line is `[AllowLoadGameType wrath, cata, mists, mainline]`, which includes camelot, so it does load. Treat it as CONFIRMED-weak.

## 7. Recommended detection recipes (source-backed)

- **Run start/end:** `PLAYER_ENTERING_WORLD` / `ZONE_CHANGED_NEW_AREA`, then `GetInstanceInfo()`. Key the run on `instanceID` (8th return), `difficultyID` and the entry timestamp. `lfgDungeonID` is nilable, so don't rely on it.
- **Boss kills:** `BOSS_KILL`. Optionally also `ENCOUNTER_END` with `success == 1` (DOC-ONLY), de-duplicated by `encounterID`.
- **Loot:** `CHAT_MSG_LOOT` (not secret), plus `ENCOUNTER_LOOT_RECEIVED` and `C_LootHistory`. Resolve items with `Item:CreateFromItemID():ContinueOnItemLoad`.
- **Gold:** take a `GetMoney()` delta on `PLAYER_MONEY`. Suspend while a Merchant, MailInfo, Auctioneer, TradePartner or Banker interaction is open, the same pattern as Blizzard_MoneyReceipt.
- **Guard everything** with `issecretvalue()` and `InCombatLockdown()`, and with `C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Encounter)` where available.

## 8. Unknowns (need in-client verification)

- Whether `C_Secrets.HasSecretRestrictions()` is true on Forever, and when unit identity becomes restricted.
- The value of `CHARACTERNAME_SURNAME_SEPARATOR`, and whether `RegionalUniqueNamesEnabled()` is true on Forever realms.
- Whether `ENCOUNTER_START`/`ENCOUNTER_END` fire for vanilla bosses on Forever.
- Whether `C_EncounterJournal` / `EJ_*` return vanilla data.
- The exact text of GlobalStrings (`LOOT_ITEM_SELF`, `YOU_LOOT_MONEY`, `INSTANCE_RESET_SUCCESS`, `ERR_RAID_GROUP_ONLY`, ...). They are not in this repository.
- The numeric values of `NUM_BAG_SLOTS`, `NUM_REAGENTBAG_SLOTS` and `NUM_CHARACTER_BANK_SLOTS`.
- Whether bank contents are readable while the bank is closed.
