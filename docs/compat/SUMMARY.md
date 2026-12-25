# Forever and Retail compatibility (static audit)

**This compares Blizzard's UI source and API documentation. It does not prove anything about runtime behavior.** Nothing
here was run in a game client. Only an in-game test settles what a client really does.

Sources: Forever 1.60.1.71619 (`2b3f09328bec`), Retail 12.1.7.71586 (`1b7e7107d1f4`). Details: [report.json](report.json).

Regenerate (needs `lua5.1`, `luac5.1`, both source checkouts), then update this page by hand:
`python3 tools/compat/audit.py` (writes `report.json` and `tools/compat/probe.lua`).
Test: `python3 tests/test_compat_audit.py`.

## Counts

| Kind | compatible | with adapter | restricted or different | runtime check | unsupported |
| --- | --- | --- | --- | --- | --- |
| Functions | 545 | 22 | 51 | 34 | 1 |
| Events | 237 | 0 | 18 | 0 | 0 |
| Widget methods | 269 | 0 | 0 | 0 | 0 |
| Templates | 17 | 0 | 1 | 0 | 0 |

No item was client-specific. "Restricted or different" is mostly restrictions that are **the same in both clients**
(`SecretWhen*`, `HasRestrictions`); the `reason` field says "same in both" or "differs".

## What differs for TwichUI

- `LFGVanilla_ShowFrame`: Forever only (`!!!TwichUI/groupfinder/Controller.lua:620`). Guarded: returns false.
- `GetShapeshiftForm`: Forever's source calls it, Retail's does not (`reminders/Character.lua:342`). Probe it.
- `C_UnitAuras.GetUnitAuras`: Forever marks the `unit` argument `NeverSecret`, Retail does not
  (`echoes/Tracker.lua:87`, Developer Lab).
- `ActionButtonTemplate`: Retail adds an `InsufficientResourceFlash` texture. LibActionButton does not use it.
- 22 "with adapter": almost all are old action and spell globals that both clients define only under
  `loadDeprecationFallbacks`. `actionbars/Library.lua` already falls back to `C_ActionBar`.

## Action bars, bindings, radial, LibActionButton

Nothing found that statically breaks them in Retail. Checked by reading both sources:

| Area | Result |
| --- | --- |
| Slot layout | Same: 12 buttons, 6 pages, multi bars on pages 6, 5, 3, 4, 13, 14, 15 (`MultiActionBars.lua:1-8`), matching `actionbars/Config.lua:22-31` |
| Paging | `ActionBarController.lua` identical |
| Secure templates, state drivers, handlers, restricted environment | All eight files identical (`secure_files` in the report) |
| Override bindings | Engine functions, not documented; Blizzard calls them in both |
| `C_ActionBar` cooldown, charge, duration objects | Signatures and flags identical for every one TwichUI uses |
| `C_SpellActivationOverlay.IsSpellOverlayed` | Identical |
| `C_Secrets`, `C_RestrictedActions` docs, restriction types, secret predicates | Identical |
| `C_AddOnProfiler` | Documentation identical |
| Stance and pet button templates | XML identical (mixin Lua not compared) |

Differences to keep in mind:

- LibActionButton takes a different branch: `WoWMainlineStandard` is true only on Retail (`LibActionButton-1.0.lua:45`),
  so loss-of-control cooldowns are **on in Retail and off in Forever** (`:2953`). Forever is matched by interface number
  (`:46`), although its source defines `WOW_PROJECT_ID = WOW_PROJECT_CAMELOT` (18).
- Retail's own buttons do more (action-combat range, spell-type restrictions, insufficient-resource flash,
  `EnterActionButton`). TwichUI's buttons will not have these.
- `GetMacroSpell`, `GetMacroItem`, `GetSpellInfo`, `SetBindingClick`, `FindSpellBookSlotBySpellID` and similar appear
  in neither source. They are engine globals or removed ones: run the probe on both clients.

## Developer Lab and Diagnostics in Retail

- Diagnostics: no non-compatible item found. `C_AddOnProfiler` is the same in the docs; whether the profiler is enabled
  and what it reports is runtime.
- Developer Lab: uses only restricted-in-both unit, aura and spell reads, plus `GetUnitAuras` above. Expect secret
  values wherever Retail applies restrictions.
- Both TOCs say `## Interface: 16001` and depend on `!!!TwichUI`.

## Follower dungeons

- The source shows six restriction types: Combat, Encounter, ChallengeMode, PvPMatch, Map, Chat
  (`RestrictedActionsConstantsDocumentation.lua`). None names or exempts follower dungeons.
- Follower dungeons appear as LFG queries (`C_LFGInfo.IsInLFGFollowerDungeon`, `IsLFGFollowerDungeon`) and party-frame
  and queue UI, not in any restriction or secrecy documentation.
- **The source cannot say** whether the engine applies the Map or Encounter restriction there. Assume it behaves like a
  normal dungeon until tested with `C_RestrictedActions.GetAddOnRestrictionState` for each type, in both.

## TOC files

- Retail 12.1.7 implies interface `120107`; TwichUI declares only `16001`, so expect "out of date" in Retail. The
  Blizzard TOCs carry no real `## Interface` value, so the source says nothing about listing several numbers.
- Forever's game type is `camelot`. Blizzard uses `## AllowLoadGameType:` / per-file `[AllowLoadGameType ...]`
  (`standard, camelot`, `mainline`, ...), with `[Family]` = `Mainline` for both and `[Game]` = `Camelot` on Forever.
- Both trees have only two `_Mainline.toc` files and no `_Camelot.toc` or `_Standard.toc`. Which flavor suffix a client
  accepts for a third-party addon **cannot be read from the source**.

## Only a runtime test can settle

1. TOC: does Retail load it, and which `Interface` line or suffix does each client honor.
2. `type()` of every name in `tools/compat/probe.lua` (`functions`, `events`, `templates`) on both clients.
3. Bars in combat: paging (forms, stealth, vehicle, override, skyriding page 11), override bindings, hold-to-empower,
   flyouts, stance and pet bars, hiding Blizzard's bars under Edit Mode, no taint or blocked-action errors.
4. Cooldowns, charges and counts while values are secret (encounter, keystone, PvP, follower and normal dungeon).
5. Restriction state per content type.

## Limits of the audit

Only `!!!TwichUI` and `TwichUI_*` Lua (libs listed separately as `lib_files`, tests excluded). Dynamic names, TwichUI's
XML, enum values, mixin Lua behind templates and function bodies are not compared. A widget method's receiver type is
unknown. Undocumented globals count as compatible when both sources define or call them. Events are found by name in
string literals. "compatible" items omit their file list.
