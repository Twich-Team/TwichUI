# What to copy

Find the row, open the named code, follow it. These are production files; do not build a second version.

## Step-by-step recipes

[Feature setting](add-feature-setting.md) · [Settings page](add-settings-page.md) · [Module and events](add-module.md) ·
[On/off switch](add-switch.md) · [Slash command](add-slash-command.md) · [Forever API lookup](wow-api-lookup.md) ·
[Food and drink module](food-drink-module.md)

## Quiet Forged interface

Design Studio factories come first. Read the matching row of [shared APIs](../design-system/shared-api.md) only.

| Need | Use | Example in production |
| --- | --- | --- |
| Theme, fonts, colors | `R.DesignTheme.New` (`!!!TwichUI/design/Theme.lua`, `Tokens.lua`) | any consumer below |
| Panel, button, input, checkbox, slider, dropdown, tabs | `R.DesignComponents` (`design/Components.lua`, `Interaction.lua`) | `TwichUI_Settings/center/Support.lua` |
| Window shell and close box | `C.CloseButton`, `C.Modal`; older windows `R.FrameLook` | `!!!TwichUI/unlock/Studio.lua`, `FrameLook.lua` header |
| Table | `C.Table` (stable row ids, states) | `TwichUI_Workshop/auction/ViewBrowse.lua` |
| Dialog and popover | `C.Modal`, `C.Popover` | `TwichUI_Settings/center/SharingReceive.lua` |
| Tooltip | `C.Tooltip` | `TwichUI_Settings/center/LayoutStudio.lua` |
| Line chart | `C.LineChart` (`design/Chart.lua`) | `TwichUI_Settings/center/Performance.lua` |

## Settings Center, Canvas and rules

| Need | Code |
| --- | --- |
| Register a page or route | `TwichUI_Settings/Kit.lua`, `pages/`, `center/Shell.lua` |
| Direct-manipulation editor | `S.Canvas` (`center/Canvas.lua`); adapters `center/TrackerEditor.lua`, `A.Canvas` in `center/ForesightAppearance.lua` |
| Guided multi-step flow | `center/Workflow.lua`; consumers `center/SharingSend.lua`, `SharingReceive.lua` |
| Rule editing | `center/RuleStudio.lua` (page), `RuleEditor.lua` + `RuleConditions.lua` (parts). The feature supplies an adapter and keeps its own engine: `center/ForesightStudio.lua` over `!!!TwichUI/reminders/Evaluate.lua`; `center/QualityRules.lua`, `EconomyRules.lua` |

## Media

| Need | Code |
| --- | --- |
| Font, sound, texture, artwork picker | `design/MediaSelectors.lua` (`C.MediaSelector`), `design/EntitySelector.lua` for items and spells, `TwichUI_Settings/ArtworkPicker.lua` |
| Color | `design/ColorPicker.lua` |
| Interface sounds | `R.UIFeedback` (`design/Sound.lua`) |
| Adding art | [asset rules](../asset-rules.md) |

## Behaviour

| Need | Code |
| --- | --- |
| Events and ownership | `R:On` / `R:Off` / `R:OnInit` (`Core.lua`), [lifecycle](../lifecycle.md) |
| Combat-safe change | pending flag + `PLAYER_REGEN_ENABLED`: `modules/FoodDrink.lua` (`OnRegenEnabled`) |
| Hidden values | [Forever API: secret values](../forever-api.md#secret-values) |
| Saved data and migration | `Persist.lua`, [persistence](../persistence.md) |
| Profiles | `Profiles.lua` (`R.Profiles.OnApply`), [profiles](../profiles.md) |
| Sharing a setting | schema in `setup/TwichConfig.lua`, engine `setup/Share.lua`, [sharing](../twichui-sharing.md) |
| Moving an on-screen element | `R.Unlock.Register` (`unlock/Registry.lua`), [Unlock Mode](../unlock-mode.md) |

## Testing

| Need | Code |
| --- | --- |
| Offline test | a small `tests/test_*.lua` beside the nearest existing one; reuse `tests/harness.lua` and the `*_mock.lua` files |
| Played-out scenario | `TwichUI_DeveloperLab/scenarios/`, `adapters/` ([developer lab](../developer-lab.md)) |
| Native evidence | [Test Lab](../testlab.md) |
| Guardrails | [guardrails](../guardrails.md) |
