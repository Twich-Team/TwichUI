# WoW: Forever API reference

Read only the section your task touches. This is an index of facts and traps, not the API.

**Applies to** client `1.60.1.71619`, interface `16001`, from
[Gethe/wow-ui-source `forever` at `2b3f093`](https://github.com/Gethe/wow-ui-source/tree/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac).
Local checkout: `../wow-ui-source` (read-only). "Docs" below is `Interface/AddOns/Blizzard_APIDocumentationGenerated/`.

**Evidence.** *Source* means read in that checkout. *In game* means seen on a real client, with the date. Source says what
is declared, never how it behaves in a fight.

**Look up something new:** [recipe](recipes/wow-api-lookup.md). Names only: `tools/forever_api.txt` (grep it, never read it
whole). After a client patch, refresh it with `python3 tools/guardrails.py --update-api ../wow-ui-source` and recheck this page.
When you learn something another task will need, add one line here with its evidence.

## Secret values

- Functions in Docs carry flags: `SecretReturns` (always hidden), `SecretWhen...Restricted` (hidden in restricted states),
  `NeverSecret` (a field that stays readable), `SecretArguments` (`AllowedWhenTainted` accepts a secret from addon code;
  `AllowedWhenUntainted` does not). *Source.*
- Never compare, concatenate, format, index by, serialize or save a value that may be secret. Check first:
  `issecretvalue`, `canaccessvalue`, `issecrettable` (`FrameScriptDocumentation.lua`). Existing helper pattern:
  `Readable` in `!!!TwichUI/qol/QoL.lua`. *Source.*
- Secret values can be handed to widgets that accept them: `StatusBar:SetValue` and `FontString:SetText` /
  `SetFormattedText` are `AllowedWhenTainted`. *Source;* `SetValue` of a secret also seen working in game by a third party
  (see [Timeflow](timeflow.md)).
- `secretwrap` in a test fixture is how to make sure code survives a hidden value (see `tests/test_timeflow*.lua`).

## Addon restrictions and combat

- `Enum.AddOnRestrictionType`: Combat, Encounter, ChallengeMode, PvPMatch, Map, Chat. Query with
  `C_RestrictedActions.IsAddOnRestrictionActive(type)`; event `ADDON_RESTRICTION_STATE_CHANGED`
  (`RestrictedActions*Documentation.lua`). Restrictions are wider than combat. *Source.*
- `InCombatLockdown()` only answers for combat lockdown. Protected changes (secure buttons, their attributes, anchors,
  visibility) must wait: set a pending flag, redo on `PLAYER_REGEN_ENABLED` with a **named** handler. *Source and project
  practice:* [lifecycle](lifecycle.md), [recipe](recipes/add-module.md#combat).
- `ADDON_ACTION_BLOCKED` / `ADDON_ACTION_FORBIDDEN` name the function when this goes wrong. *Source.*

- **Reload UI**. On 2026-12-26, Forever 1.60.1 build 71619 displayed “Interface action failed” after a Test Lab timer called `ReloadUI()` outside combat. The owner confirmed the UI stayed loaded until manual `/reload`. Use a player click or the slash command. The underlying `C_UI.Reload()` declaration does not specify timer eligibility. *In game* (run `d666fbbd101a`) and *source* (`Blizzard_SharedXML/InterfaceUtil.lua`, `UIManagerDocumentation.lua`).

## Secure actions

- Templates and attribute resolution: `Blizzard_FrameXML/SecureTemplates.lua`. State and attribute drivers and secure
  handlers: `Blizzard_RestrictedAddOnEnvironment/`. Secure handler API calls error in combat. *Source.*
- Action slots by bar: 1 = page 1 (7 to 10 for stances and forms), then pages 6, 5, 3, 4, 13, 14, 15 for bars 2 to 8. The old
  globals (`HasAction`, `GetActionTexture`, ...) exist only with CVar `loadDeprecationFallbacks` on; use `C_ActionBar`. Hiding
  the game's bars safely: [action bars](action-bars.md). *Source.*
- Never cast, use, accept or sell from a timer or event; only from the player's own click or key.
- Working examples: `!!!TwichUI/markers/Keys.lua`, `!!!TwichUI/modules/SpellMenu.lua`, `TwichUI_Fishing/Action.lua`.

## Auras

- `C_UnitAuras.*` reads are `SecretWhenUnitAuraRestricted`; `GetPlayerAuraBySpellID` and `GetAuraDataBySpellName` also
  `RequiresNonSecretAura`. A missing result is not proof the aura is absent. *Source.*
- To *show* auras that may be hidden, use the client's `AuraContainer` with `CustomAuraContainerTemplate`; never query its
  buttons, regions or values. Contracts and limits: [Auraweave native sources](auraweave-native-sources.md) (audited at
  build 71542), `!!!TwichUI/auraweave/Native.lua`, `!!!TwichUI/echoes/Native.lua`. *Source.*
- Addons can filter player buffs by spell ID in a container, not debuffs; live spell names are hidden. *In game,
  2026-12-24.*

## Cooldowns

- `C_Spell.GetSpellCooldown` / `GetSpellCharges` and `C_ActionBar.GetActionCooldown` are `SecretWhenCooldownsRestricted`.
  Readable anyway (`NeverSecret`): `isActive`, `isEnabled`, `isOnGCD`, `maxCharges`. *Source.*
- Trust `isOnGCD` only while handling `SPELL_UPDATE_COOLDOWN` (documented). Skipping that caused false global-cooldown
  flashes; fixed and confirmed *in game, 2026-12-24*.
- To draw a countdown without reading it, pass the duration object from `C_Spell.GetSpellCooldownDuration` to the widget.
  Provider to copy or reuse: `!!!TwichUI/timeflow/Provider.lua`. *Source.*
- A native cooldown can use a custom swipe texture, fixed UV crop and reverse fill. Blizzard's Journeys progress ring
  uses those controls. `C_ActionBar.GetActionCooldownDuration(slot, true)` supplies an opaque duration for a separate
  Spellcraft Test Lab probe. The live rim reveal and restricted assignment still need Forever verification. *Source.*
- The 71619 `ActionButtonTemplate` already defines `chargeCooldown`, inherited by LibActionButton. `SPELL_UPDATE_CHARGES`
  has no payload and `currentCharges` may be secret. A cooldown widget finishing does not establish that a charge returned.
  `C_Secrets.ShouldActionCooldownBeSecret(slot)` reports the restriction for a slot. *Source.*
- Item cooldowns: `C_Item.GetItemCooldown` is not marked secret. *Source;* potions followed *in game, 2026-12-24*.

## Unit frames and units

- `UnitHealth`, `UnitHealthPercent` are hidden to addons; `UnitHealthMax`, `UnitPower`, `UnitName`, `UnitGUID` and cast
  info are hidden in the matching restricted states (`UnitDocumentation.lua`). Do no arithmetic on them. *Source.*
- TwichUI has no unit frames yet. Blizzard's: `Blizzard_UnitFrame/`, `Blizzard_CompactRaidFrames/`.
- A FontString built or shown under a hidden or unplaced frame can draw blank. Settle it (`U.Settle` and `Settle` in
  `!!!TwichUI/unlock/Editor.lua`). *In game, Dec 2026; the simulator does not reproduce it.*

## Inventory

- Bags are `C_Container.*`, items `C_Item.*`, addons `C_AddOns.*`. The old globals are gone (the guardrails list them).
  `C_Container.GetContainerItemInfo` returns a table and may return nothing. *Source.*
- Compare item and spell IDs, never English text. Verified calls: [recipe](recipes/wow-api-lookup.md#verified-facts-for-this-client).

## Encounters

- `ENCOUNTER_START(encounterID, encounterName, difficultyID, groupSize)` (`EncounterInfoDocumentation.lua`);
  `C_InstanceEncounter.IsEncounterInProgress`. Timeline APIs: `EncounterTimelineDocumentation.lua`. *Source.*
- Addon messages can be restricted during restrictions (Chat type; `C_ChatInfo.SendAddonMessage` takes no secret
  arguments). Do not rely on sending mid-fight without checking the result. *Source.*

## Limits of all of the above

Static checks and the offline simulator cannot show taint, combat lockdown, secret values as the server sends them, or
rendering. Those need a real client: Developer Lab `/tui dev inspect` reports what is hidden right now
([developer lab](developer-lab.md)).

## Game data tables

DB2 tables for a build: `https://wago.tools/db2/<Table>/csv?build=1.60.1.71619`.
