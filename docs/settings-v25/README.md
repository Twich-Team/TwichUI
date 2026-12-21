# Settings Center V2.5: implementation status

Source of truth for UX: the V2.5 design package (Reference mockups, DESIGN-SPEC). Function is authoritative from the repo.
Branch: `claude/project-thread-7w600s`, also merged to `claude/integration` for local review.

## Built (representative pattern, awaiting visual acceptance)
- **Navigation (stage A):** `TwichUI_Settings/Directory.lua` gives every top-level page one category; the sidebar shows Home, Quick access, then Interface, Combat, Adventure, Inventory & Economy, Quality of Life, Appearance, Profiles, System. Search, deep links (`R:OpenSettings`), tabs and page content are unchanged. Parity matrix: [parity-matrix.md](parity-matrix.md).
- **Shared preview contract (stage B):** `TwichUI_Settings/Elements.lua`, a frame-free registry of semantic preview parts (`feature.part` ids -> page + setting row ids). Click a part to reveal its settings, hover a setting to outline its part, pick a part from the accessible list. Selection/hover never write data. Healer Watch is the first consumer (`previews/HealerWatchElements.lua`, parts bound in `pages/HealerWatch.lua`), with a sample backdrop control (dark/bright/scenery, session only).
- **Color (stage C):** swatches open the approved V2.4 picker (`design/ColorPicker.lua`: hex/RGBA, named palette, favorites, recents) through `Wg.ColorPicker`; favorites and recents persist in `TwichUIDB.ui.colorPicker` (bounded by the picker). The game and EllesmereUI pickers remain the fallback.

## Added after the first review request (overnight run)
- **Custom / Restore / Undo on setting rows:** the smallest inheritance model the spec allows. A row whose setting has a default shows "Custom" when its value differs; one click restores the default through the setting's own setter and offers one Undo, kept only while the row still shows that default. Nothing is saved, no scope is added (`Window.lua` `RefreshState`).
- **Preview parts, batch 1:** Navigation look (`navigationLook.trail/ants`), Execute Range (`bar/threshold/fill`), Target Portrait (`frame/portrait/artwork`), each with the part list picker.
- **Test Lab poses** (`/tuilab migration capture settings`): `center-home`, `healer-watch`, `healer-watch-selected-part`.
- **Full offline suite on this branch:** every Lua/Python test passed except the test-runner's own negative fixtures and the timeout-kill test in this cloud container, and the simulator smoke/interact runs, which need a game install (`SIMLAB_ASSETS=0` in this environment; they passed on 2026-12-19). Re-run those on your machine. Native gameplay, hover, picker and layout behavior are unverified.

## Judgment calls to review
1. Category assignments (Directory.lua), e.g. Notifications under Interface, Mage and Return the Favor under Quality of Life, Hazard under Combat, Navigation under Interface.
2. Quick access shortcuts now sit above the categories and leave their category list, so nothing is listed twice; the old fixed "Everyday/Adventure/Tools" groups are gone, and every feature can now become a shortcut.
3. Pages whose preview is not inline were skipped (Notifications, Loot Rolls, Class bars: on-screen cards; Reminders: floating companion with its own click targets; Fishing: a mode; Chronicle and Pins: no sample frame). Their rows still get Custom/Restore/Undo and category navigation.
4. The color picker is the approved V2.4 one with favorites and recents stored in `ui.colorPicker` (classified "other" in TwichConfig, bounded to the picker's 24 and 8). Swatches are opaque, so opacity is off for them.
5. Profiles, Reminders and the rule editors were not restyled (hardened or transaction-heavy). The legacy shell is not retired.

## Deliberate exceptions and follow-ups
- Profiles, Reminders, Magic Inventory, Loot/Junk rules, Workshop and the other hosted pages are untouched: the Profiles page was just hardened and is not restyled in this pass; rule editors keep their transaction models.
- Inherited-vs-custom values, scoped undo/redo and the "modified settings" scope view need a global-appearance model that does not exist in the repo (no account/class/spec scope is invented). Existing "Review changed settings" on Home still works.
- Auraweave (#187) is an unmerged draft; nothing was integrated. The shared element contract is ready for it.
- Not done: font/texture/sound media-picker rework, retiring the legacy shell, the rest of page migration (stage E), Test Lab native capture (stage F), performance capture.
- Editor glyph TGAs from the package are not registered: nothing consumes them yet (register only gaps).

## Review
Deploy: `tools/pull-deploy.sh claude/integration` (WSL), then `/reload`.
Check in game: sidebar categories and Quick access; Healer Watch: click each part of the sample, use the Part list, hover rows, switch Backdrop; any color swatch (picker opens, Cancel restores, Apply remembers a recent color).
Scoped tests: `./tests/run.sh development settings --jobs 4` and `development healer-watch`, `development shared-ui`. Simulator and full suite not run.
