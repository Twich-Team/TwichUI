# Settings Center V2.5: implementation status

Source of truth for UX: the V2.5 design package (Reference mockups, DESIGN-SPEC). Function is authoritative from the repo.
Branch: `claude/project-thread-7w600s`, also merged to `claude/integration` for local review.

## Built (representative pattern, awaiting visual acceptance)
- **Navigation (stage A):** `TwichUI_Settings/Directory.lua` gives every top-level page one category; the sidebar shows Home, Quick access, then Interface, Combat, Adventure, Inventory & Economy, Quality of Life, Appearance, Profiles, System. Search, deep links (`R:OpenSettings`), tabs and page content are unchanged. Parity matrix: [parity-matrix.md](parity-matrix.md).
- **Shared preview contract (stage B):** `TwichUI_Settings/Elements.lua`, a frame-free registry of semantic preview parts (`feature.part` ids -> page + setting row ids). Click a part to reveal its settings, hover a setting to outline its part, pick a part from the accessible list. Selection/hover never write data. Healer Watch is the first consumer (`previews/HealerWatchElements.lua`, parts bound in `pages/HealerWatch.lua`), with a sample backdrop control (dark/bright/scenery, session only).
- **Color (stage C):** swatches open the approved V2.4 picker (`design/ColorPicker.lua`: hex/RGBA, named palette, favorites, recents) through `Wg.ColorPicker`; favorites and recents persist in `TwichUIDB.ui.colorPicker` (bounded by the picker). The game and EllesmereUI pickers remain the fallback.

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
