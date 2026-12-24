# Expanded shared component contracts

## 1. Continuity with Quiet Forged

Use the centralized active theme, token roles, component factories, layout adapter, state/motion system, and media registry already under development. Inspect the branch first and reuse existing capabilities. These are responsibilities and interoperability requirements, not a mandate to invent new modules or APIs.

Keep low-contrast fine material texture; practical opacity; warm ivory text; muted secondary text; thin dark dividers; selected states in muted slate with a marker, edge or other non-color cue; primary actions in muted bronze; destructive actions unmistakable but not alarming. An ordinary hover must not read like a selected option. Most widgets are nearly flat. Ornamental aged-brass corners belong primarily to windows, not menus or individual rows. Maintain item-quality, class, threat, dispel, and resource colors. The existing approved boards determine style; the expansion does not redefine primary token values. Use actual token values, rather than sampling colors out of this rendered artwork.

Make common components configurable by caller without forking style or interaction. Support default/hover/pressed/focused/selected/disabled/error states as relevant; expose callbacks only for committed actions, with a separate preview path. Reuse instances; lazily instantiate/open larger popups; close on page change, parent hide, Escape and outside click where appropriate; restore focus predictably. Prevent per-frame polling and excessive frame allocations; respect reduced motion and client capabilities. Do not alter global UI scale or force resolution-specific profiles. Reflow, scroll, wrap, collapse secondary panes, and keep critical actions within safe screen bounds at 1920×1080 and ultrawide. Verify actual Forever APIs against existing client/repository before assuming retail functionality.

## 2. Interaction components

### Chips / tags
- Informational: optional icon and text, no button affordance unless clickable, semantic text/status optional.
- Removable: text or icon + text, independent remove action, focus and hover state; clickable body optional; no inadvertent parent activation on remove.
- Selectable/filter: explicit selected indicator, optional multi-select, clear-all behavior where caller supplies it. Support wrap, ellipsis + full-name tooltip, disabled items, and keyboard navigation where available. Compact relative to adjacent fields.
- Do not use large glossy pills or require every label to have a surrounding box.

### Tabs and segmented controls
- Shared tab strip (text and optional art) for page navigation; current tab remains visible, with clear low-key underline/edge/slate treatment. Reflow or overflow for long localized names.
- Segmented control for mutually exclusive or explicit multi-select options (not page navigation); single connected surface with consistent widths, optional icons, selected marker and disabled states. Maintain selected semantics independent of hue.
- Illustrated choice tiles: optional label, icon or texture, selection marker and valid keyboard/focus state; use compact grid or row layout.

### Floating surfaces
- Context menu builds on the existing dropdown popup engine. Shared menu width, padding, full-width rows, optional caller-provided icons, labels, shortcut, checkable actions, separator, submenu and disabled state. Distinguish hovered, current selected and keyboard-focused states. Open relative to trigger/cursor, reposition near screen edges and manage parent-child popup focus/close.
- Destructive actions are explicit; optional confirmation only where appropriate; use restrained muted danger treatment rather than standard bronze or slate. The confirmation button is distinct from Cancel. Preserve existing behavior.
- Tooltip: light keyline around dark opaque material; optional title, text, secondary text, icon, item-quality role, multi-line wrap and placement protection. Do not replace Blizzard/game item tooltip logic, strip item data, or introduce unsupported secure interactions. Addon-created explanatory tooltips are first validation surface.
- Compact confirmation/popover inherits popup material, not decorative window corners. Optional anchor and meaningful action; Escape/cancel restores focus, no hidden modal trapping.

### Precision controls
- Continue and refine the shared slider: recessed track, contained muted bronze fill, visible thumb, direct editable numeric value, optional unit/min/max/step and wheel/keyboard behavior if supported. Validate, clamp or show inline error on invalid entry; preserve last committed value on cancel. Live preview distinct from commit; coalesce frequent changes.
- Range slider: two independently focusable handles and start/end numeric values, consistent range/step semantics, prevent crossing or define deliberate swap policy.
- Stepper: minus, editable number, plus; no repeated event churn. Accessible disabled min/max states.
- Keep the current spinner, scrollbar, action socket and status bar fixes; this supplement isn't authorization to undo them.

### Drag, reorder, disclosure, utility
- Six-dot handle (2×3 small dots), hovered/pressed/focus treatment; meaningful hit area beyond decorative dots. Use only when draggable. Support accessible alternative move-up/down actions where possible.
- Show dragged item, insertion indicator, valid/invalid drop target and cancel; when permitted, autoscroll long lists, commit one reorder on successful drop, restore original on cancel. Never persist each drag movement. No protected/game action in gallery. For real future features preserve native restrictions.
- Disclosure/accordion: compact leading chevron, text, optional summary; state, focus and predictable expand/collapse; hide contents without ongoing work.
- Utility icon button: icon + accessible tooltip, meaningful hit area, explicit disabled/selected/hover. Overflow, search, add, reset, help, lock are examples. Reuse existing registered glyphs; do not depend on unsupported Unicode glyphs.
- Resizable splitters and grips: quiet visible grip, minimum pane size, clamp to safe viewport, sensible default/reset and hidden/disabled state. Geometry local to logical profile, not resolution presets.
- Status text and inline validation: meaning through words/check/cross and subdued semantic colors. Distinguish error, pending, success and unknown; no purely chromatic signal.

## 3. Shared media selection

Create/extend a single role-aware media registry (audit existing registry/shared-media support first). Preserve current paths and display names. Use stable asset IDs; allow existing overrides and installed, licensed, supported media. Do not assume arbitrary installed fonts or other add-ons' assets are available or licensed for redistribution. Fallback clearly to valid existing media when unavailable. Search/filter, category list, selection marker, compact menus and expanded browsers should share popup and list/grid infrastructure. Reuse/pool visible entries; load previews only as needed. Don't create thousands of textures/fonts in a single tick.

### Font selector
- Closed field shows selected name; popup/search list labels plus a short real sample rendered in each font (Aa 123).
- Sample preview uses the actual selected font, optionally caller sample text/size/outline/color; separately show current vs preview if needed.
- Handle glyph coverage, fallback and missing font safely. Keep font roles/defaults unchanged.
- List actual available typefaces, not generated sample names as bundled assets.

### Sound selector
- Search, optional category, selected sound and None/silent.
- Every audible row has independent play/stop audition control; preview does not select; keyboard/focus and disabled unavailable asset.
- One audition at a time where supported; avoid playback on mouse hover or selection without consent; stop/cancel on close where supported, rate-limit. Use actual supported native playback behavior and document limitations.
- Optional preview level control that does not modify the player's master audio settings. Integrate with existing sound/media service rather than inventing duplicate.
- The three named sounds in board are illustrative candidates; no mastered/new sound files are bundled here. Use existing supported audio for gallery; later import the separately approved sound kit.

### Texture selector
- Search and appropriate role/category filtering, e.g. status fills, background materials, borders where registries support them.
- Preview actual texture at useful dimensions/aspect: status-bar sample with neutral/tint applied, background/material thumbnail tiled according to real use, optional projected scale. Do not stretch 9-slice corners or misrepresent repeatable textures as solid colors.
- Selected check and preview field; caller supplied tint/default; missing texture fallback. Preserve current serialized media IDs.

### Icon/artwork selector
- Searchable pooled grid, native item/spell icons and existing authorized TwichUI illustrations, optional category/favorites where supported.
- Show transparent illustration with original aspect/alpha vs inset square game icon, no forced crop; selection outline/check and appropriate tooltip/name.
- Allow clear/default if supported by caller. Never create/use secure gameplay actions merely to preview icons.

## 4. One shared custom color picker

Original TwichUI implementation and interface: near-opaque quiet panel; accessible selection; do not replicate a specific third-party proprietary color picker. Use existing UI texture primitives/gradients where accurately supported or request a minimal technical mask/gradient asset, not a baked PNG of the whole picker.

Interaction and values:
- HSV saturation/value square, hue control, visible markers, color current/previous swatches, and an opacity slider with checkerboard transparency reference. 100% opacity = fully opaque. Use real color conversions and clamped values.
- Editable hex RGB with optional alpha (document accepted formats, e.g. #RRGGBB / #RRGGBBAA), RGBA entries in 0–255, optionally hide alpha for callers that do not support it. All controls synchronize without recursive change handlers; tolerate intermediate edits and present invalid input clearly. Compute the displayed values from actual state, not mock positions.
- Live preview via caller's preview callback, Apply commits exactly once, Cancel/Escape restores original RGBA and leaves feature settings unchanged. Reset to Default stages caller-defined default; commit remains explicit. Handle close/page switch/reopen correctly.
- Preserve original alpha when callers choose RGB-only colors unless explicitly changed. Swatches display transparency where applicable.

Selectable collections:
1. **TwichUI style colors**: build directly from the active authoritative theme tokens, names and exact values. Click any swatch to load it into the current preview/fields. Include the core palette, not arbitrary baked mock colors. Named tokens are read-only here. Use the standard palette (background #141618, surface #1C1E20, elevatedSurface #252729, warmSurface #2B251E, agedBrass #8E7450, antiqueGold #C3A16A, moonlitSlate #293B46, warmIvory #EAE3D5, mutedSilver #A4A39F, ironDivider #343537) through the registry; example only, active theme governs. Default selection copies its resolved RGBA to the current value; an optional live theme-token binding is a separate explicitly supported caller feature, not silently assumed.
2. **Favorites**: an explicit labeled "Save current color" action (star icon optional) adds the exact current RGBA. Optionally name/edit the favorite. Existing favorites are clickable to load their RGBA; separately remove or manage without inadvertently applying. Clearly highlight exact matches, avoid accidental duplicate entries, allow many favorites via scroll/wrap and bounded safe storage. Saving a favorite is its own explicit collection operation; it must not silently commit a feature color change.
3. **Recent**: record applied colors, not every slider move or canceled preview; deduplicate exact RGBA, ordered newest first, bounded length; click to reuse. Provide understandable empty states. Theme colors/favorites/recent must all be independently accessible; names and swatches remain readable.

For eventual production, favorites and recent colors should be account-wide across characters by recommendation, using the existing versioned profile/database infrastructure and safe defaults. The developer gallery should use a scratch or clearly dev-scoped collection and not modify real user profiles. No persistence changes/migrations without the usual approval.

## 5. Reusable editor and layout patterns

The existing Reminders and Workshop/Junk rule builder may already share a generic editor. Verify actual source and data model first. Reuse existing condition catalog, evaluation, typed params, boolean groups, action bindings, validation, undo/redo and storage where they exist. Avoid rebuilding a parallel rules engine merely for visual exploration.

Gallery rule-editor specimen:
- Searchable illustrated condition catalog; categories.
- Clear condition sections (e.g. When and Only while), ALL/ANY or AND/OR groups, nested indentation/guides, row grips, field appropriate to condition type, optional removable chips, add/remove and context menu.
- Show evaluation state and reason in separate area, including unknown/unavailable where appropriate. Sample logic must be coherent and synthetic; no actual item marking, combat actions, protected data, or rule writes. Undo/redo and save/cancel respect existing transaction model. Long nested lists reflow or scroll; keep footer visible.
- Use shared component factories; layout patterns are not final feature screen designs.

Master–detail/inspector specimen:
- Configurable element list (optional icon and selection), editable inspector using shared controls, separately toggleable live preview.
- Splitter, safe minimum widths; narrow layouts collapse/stack preview instead of shrinking text. Use explicit preview lifecycle, reset control and good navigation. Do not build actual action bar/unit frame subsystem in this gallery.

Artwork/banner and progress:
- Optional illustrated header, navigational feature tiles and badges only when they convey meaningful information; retain Adventure Center's illustrated character where appropriate. Reduce unnecessary panels and decorative framing. Future settings navigation is a separate IA/UX redesign.
- Reuse contained horizontal status/progress bars. Add determinate radial progress specimen via an existing ring/progress component if available; distinguish progress from indeterminate spinner. Numeric label and meaningful counts, 0/partial/100%, clamp inputs, unknown has honest presentation.
- Reusable inline status/error/empty state, item or art drop slot with clear placeholder and valid/invalid target, no global destructive behaviors in gallery. Do not manufacture game actions/data.

## 6. Review and evidence

This is a rapid visual iteration. Build representative functional synthetic specimens rather than a production implementation of each feature. Preserve existing tests and future validation requirements, but defer full simulator/regression runs during visual discovery. Focused syntax and inexpensive smoke checks, no fabricated passes. Native capture should clearly show opened menus/media selectors, actual selected previews, color picker save/select recent/favorites/theme color, canceled live preview, alpha/hex entry, representative drag/slider/tab/tooltip state and editor patterns. Keep named poses and matching build/revision diagnostics, clearly separate synthetic handler states from actual physical input, flush report and pair screenshots after reload if necessary.

Deploy current developer build with existing local WSL tools/deploy.sh; no manual install if script available. Preserve settings, Test Lab, assets. Provide owner concise next-review instructions. Native 1080p and ultrawide, interaction, lifecycle/performance and full qualification are final requirements, not blockers for every rapid visual iteration. Production migration, settings redesign, protected gameplay implementation and broader rule-engine consolidation require separate authorization.
