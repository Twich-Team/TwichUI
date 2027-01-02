# Approved Quiet Forged shared APIs

The owner approved the shared visual language. Core factories live in `!!!TwichUI/design`. Design Studio and DesignExpansion remain executable developer specimens in the optional Test Lab companion. Review helpers expose evidence and do not commit domain changes.

## Design Studio first

Standing owner rule: every interface uses the Design Studio's assets, styles and components first. Use the factory, not its art, and let it draw its own normal, hover, pressed and disabled states. Do not add local outlines, fills, color values or font sizes. Report a missing component instead of inventing one.

No window swaps in its own control art. The Settings Center keeps only its shell surfaces and, through `ctx.quietTabs`, its underlined tabs.

## Context

`R.DesignTheme.New(globalOverrides,featureOverrides)` creates a lazy context. `Get(path)`, `Color(role)`, `Font(region,role,color,sizeOverride)`, `FontAudit()` and `Refresh(scope)` read the approved token contract. Override precedence is scratch, feature, global, approved defaults. RGB values are normalized. Supplied Alegreya and Source Sans 3 assignments have explicit fallback diagnostics. `Bind(owner,paint)` associates a callback with its owner. `Fader` and `Motion` reuse Look.Motion. Owners close popups and stop motion on hide.

## Native factories

Constructors receive `(context,parent,...)`. Sizes use logical units. Consumers retain domain state and callbacks. Refer to the constructor signatures for optional parameters.

| Factory | Supported behavior |
| --- | --- |
| Frame, Text, Fill, Art | Context-owned frame/region construction and typography binding. |
| EditorGlyph, PaintEditorGlyph | V2.5 playback and inheritance glyphs selected from the canonical registry by nearest nominal physical size, with POT padding cropped and UV reset on rebind. Existing controls own interaction, text and hit bounds. |
| StatusIcon | `C.StatusIcon(ctx,parent,state,size)` returns a pixel-aligned artwork region. `SetStatus(state)` changes shape and semantic tint. States: `success` (check), `failure` (X), `pending` (clock), `unknown` (question), `warning` (triangle). Default size 18 logical pixels. Pair with meaningful text or a tooltip. Domain controllers determine actual status. |
| Material, Border, Panel, Floating | Approved material/framing, quiet nested overlays and shared placement. |
| Button | Label, width, primary/secondary/destructive/nav/dropdown variant, click and optional height. SetLabel, SetIcon, SetSelected, SetFocused. |
| BindInputFocus, InputDetails | Baked v1.4 three-slice input surfaces: disabled > invalid > focused > hover > normal. Native caret/blur/disable/hide hooks, fixed hit bounds and read-only surface diagnostics. Shared factory and existing-frame adapter; action-control focus remains separate. |
| PointerInside | Native mouse-focus ancestry for pooled-row reconciliation; rectangle fallback only when the client lacks the read. |
| BindReveal | Existing context fader, restrained opacity reveal, immediate interaction, reduced motion and hide cleanup. |
| EmptyState | Illustrated title/text/optional action with measured responsive width; domain controller chooses the state. |
| Illumination | `C.Illumination(frame,face,{module,preview,trim,kind})`: the button trim itself changes color (the same art recolored and crossfaded), no overlay around it. SetState, GetState, Flash, SetLook, Refresh; `C.LIGHT_STATES`, `C.TRIM_KINDS`. Color direction chosen by the owner, in-game look not yet approved. See [Living Forge](../living-forge.md). |
| CloseButton | Same secondary button, multiplication glyph, 38×32 logical hit target as Studio; optional compact width for overlay headers. Closing remains the caller's action. |
| RowState | Existing-frame presentation controller shared by Table and QuietForged.Row. SetHot, SetSelected, SetStripe, SetFocused and Reset; managed mode preserves domain hover dispatch. Cached fader reuses context motion, stops on hide. |
| HeaderSurface, HeaderFeedback, SortIndicator | Continuous flat table material with SetOffset; authored 10×8 chevron, six-unit text gap, shared tint and ascending/descending texture coordinates. Numeric labels remain right aligned. |
| DataState | Explicit loading/empty/error presentation with shared ring, title, supporting text and optional retry callback. SetState; no text-based state detection. |
| ListMarker | Forged Bookmark membership independent of normal/hover/pressed/focused/disabled state. SetListed, SetMarkerVisible, SetFocused, Rest. Selects original 16/32/64 raster by physical size; no membership writes. |
| StackCount, MapCard | `design/MapStack.lua`, map pins. StackCount draws the stack marker and its count. MapCard is a pin's tooltip, stack list and action menu on the instrument surface: `SetCard({title, icon, detail, items, notes, footer, actions})`. Sample on Design Studio's Containers page. Awaiting owner visual approval. |
| Modal | Parent-window scrim plus opaque shared Floating shell. Open, Dismiss, Close; explicit caller actions, Escape dismisses, Enter does not confirm. Inherits at least the parent stratum, with a native-warning accommodation. |
| Input | Width, text, changed callback, validator. Callback receives text, validity and user-edit flag. |
| Check | Checkbox/switch value and changed callback. Native enabled state. |
| Slider, NumericSlider, RangeSlider, Stepper | Native value changes, precision controls, explicit preview/commit/cancel where supplied. Handles retain independent state. |
| Dropdown | Static entry tables with optional search/art/color/disabled states. OpenMenu, CloseMenu, SetValue. Existing dynamic dispatch adapters retain function-driven choices. |
| Scroll, Scrollbar | Native scrolling. Scroll returns viewport and content. RequestLayout coalesces clip updates and cancels on hide. Scrollbar exposes SetMetrics, SetPosition, MoveBy. |
| Table | Stable row pool. SetItems, SetQuery, SetFilter, SetState, SetSelection, SetDense, SetCapacity, Scroll. Items require stable ids. States include ready, refreshing, Loading… and explicit error text. |
| Tooltip, Popover | Anchor replaces parent argument. Open/Close follow owner visibility, screen bounds and nested strata. |
| ReadoutPanel | `C.ReadoutPanel(ctx, anchor, { width, interactive, paintIcon })` opens a structured HUD reading with `Open(model)` and closes with `Close()`. Models carry an icon, title, optional primary value and summary, and sections of labeled readings, condition bars or actions. Interactive panels scroll when needed and use shared outside-click and Escape dismissal. |
| Tabs, Segmented, Chip, ChipStrip, Disclosure, IconButton | Shared selection and utility controls. |
| Loading, Progress, Socket | Approved artwork and motion. Hidden loading groups stop. |
| LineChart | `C.LineChart(ctx,parent,width,height)` (`design/Chart.lua`): `SetData(series, {formatX, formatY, zero, empty})`. Theme color roles only, thins long series keeping peaks, hover readout, no work unless hovered. Awaiting owner visual approval. |
| ReorderList, DropSlot | Reusable bounded row and drag state, explicit commits. With `config.add(item, position)`, `BeginAdd(item, pointer)` and `Drop()` drag a new item in from outside. |
| KeyCapture | `C.KeyCapture(ctx,parent,width,{read,set,done,blocked})`. Takes the next key or mouse button; shown chosen while listening. `SetKey`, `Cancel`. |
| TextArea | `C.TextArea(ctx,parent,width,height,value,changed,hint)`: several lines on the single-line field's surface; the EditBox is `.input`. |
| TextShadow, ScreenMap, CooldownFlash | `design/Pieces.lua`, shared with gameplay frames. |
| MediaSelector | Existing font/sound/texture/artwork registries, pooled previews, filter and lifecycle. |
| EntitySelector | `C.EntitySelector(parent,{kinds,width,prompt,value,onSelect,onClear,suggestions,validate,ctx})` (`design/EntitySelector.lua`). Item/spell card with overlay search over suggestions, bags, spellbook and session-resolved entities, plus ID, link or drag; no catalog scan, never uses or saves anything. Open, Close, SetValue, GetValue, Refresh, SetQuery. |
| ColorPicker | Width and options value/default/alpha/preview/commit/previewAnchor. Open/GetValue/SetValue. Apply commits; Cancel and owner hide restore preview. Modeless, session-local position and exact RGBA. |

## Existing-frame adapter

`R.QuietForged.Context(owner)` caches the theme per top-level owner. `Font(region,role,size)` preserves intentional size overrides in diagnostics. `Window(frame,{bare=true})` optionally omits the opaque canvas. `Panel(frame,kind)`, `Button(button,variant)`, `Input(field)`/`Field`, `Row(row,{managed=true,variant="navigation"})`, `Nav(button)`, `ScrollRail(slider)` and `Scroll(viewport)` cache skins on existing feature frames. Button hooks preserve existing callbacks. Managed rows leave hover ownership with their original dispatcher. Row variants distinguish navigation slate artwork from warm category selection. `Scroll(viewport,{shared=true})` replaces the complete native template rail with the approved shared scrollbar, keeping the original viewport and pooled content. Consumers retire their old visual layers at the scoped adapter boundary.

Auction and Reminder consumers are the initial production adopters. Other legacy look families remain supported for their current callers until their migration is authorized.

## Semantic interface sound

Factory-owned clicks and existing-frame adapters share one feedback owner; programmatic `SetValue`/selection synchronization is silent. Active native Lab automation suppresses ordinary feedback while explicit sound audition remains available. Shared `CloseButton` owns full-square glyph geometry and the close interaction semantic. `Check:SetMixed(boolean)` / `GetMixed()` represent partial multi-selection; `SetValue` clears mixed state, and a click resolves it to selected. Rich dropdown rows use `RowState(...,{variant="dropdown"})`, sharing `OptionSelection` with canonical dropdown option rows rather than navigation markers.

`R.UIFeedback.Play(event)` provides select/click, open/close, confirm, cancel and warning/error feedback through the existing media resolver. `GetEnabled/SetEnabled`, `GetVolume/SetVolume`, `GetSound/SetSound` and `Choices` expose account preferences. `Preview(event,name)` is an explicit audition. `Stop()` stops the owned clip. Global disable, Quiet Screen, reduced window motion, a short event guard and active-clip priority keep feedback restrained. Gameplay alerts use their existing separate choices. Overview exposes enable, standard/extra-quiet mixes, per-role selection and audition. The initial variant choices are provisional pending owner audition of the supplied assets.

Auction's `A.Bookmark` preserves membership names/counts, the existing conditional visibility policy and anchored chooser. `A.Style.List` keeps the working virtual pool, and forwards explicit third-argument `"loading"` to DataState only when there are no rows. Refreshing populated results keeps the rows visible. Normal menus use PlaceFloating/OpenFloating/BindFloatingDismissal and remain modeless.

### Input states v1.4 and floating corners

Inputs use supplied baked standard three-slice states and original normal art. No input focus overlay or material tint remains. Precedence: disabled, invalid, focused, hover, normal. Invalid retains the caret; geometry stays fixed. Compact art is registered for optional native qualification, not automatically selected. Action focus is unchanged.

Floating backing and material now share an inset derived from snapped corner size. The old full rectangular backing extended beneath transparent chamfers. Eight original border slices, width and opacity are unchanged. Small/large geometry tests at two scales pass; native pixels remain pending.

Native review: `/tuilab design inputs` shows Studio search/numeric/compact-numeric matrix. On owner-open AH Browse and Sell separately use `/tuilab modern inputs`. Follow physical pointer/focus prompts without transactions; Tab/Shift-Tab cycle Studio ready fields. `/tuilab modern stop` cancels. Package EACH run after `/reload` with `./tools/package_design_review.py --originals`. Inspect all four corners of small dropdowns/context menus/tooltips and large popovers at physical1080p/ultrawide. Existing routes remain available; no broad sweep needed.

Offline package hashes/format, original normal art, state precedence/reuse, floating geometry, Studio, observer, AH adapter, Sell and color-picker checks pass. Native appearance, physical key use and client filtering remain pending. No release or further migration.

### Canonical production dropdowns

`QuietForged.Dropdown(parent,width,choices,current,choose,options)` adapts existing value/label/art/depth tuples or structured nested options into `DesignComponents.Dropdown`. Standard, illustrated, quality-colored, searchable, scrollable, hierarchical, disabled and multiple-selection variations use the same trigger, popup, option rows, checkmarks, slices, fonts, shared input and scrollbar. Category hierarchy remains domain data, flattened with explicit depth for searchable selection; category filter semantics stay in the feature controller. `options.art` enables the selected icon in the closed control. `options.multiple` returns a selection set without closing on each choice. Dynamic sources refresh on open and explicit Refresh, reusing a viewport-sized row pool. A 1,000-option focused check retains every value with seven rendered rows; scrolling rebinds absolute option identities. PopupFrame exposes the actual surface for diagnostics. Studio's production category specimen uses this same adapter. Reusing the approved selection artwork does not route options through navigation-row factories.

### Consolidated navigation, tabs and rails

`C.BindNavigation` is the common selected/unselected renderer for `C.Navigation`/Studio nav and `Q.Navigation`/`Q.Nav` native frames. Icons, counts and badges remain feature-owned children or creation options. `C.BindChoiceButton` renders both Studio `C.Tabs`/`C.Segmented` children and standalone `C.Tab`/`Q.Tab` adapters; tab selection uses a bottom indicator rather than a navigation marker. `C.Tab` supports dynamic SetText/GetText/SetLabel and selected state. Native callbacks and geometry stay with their feature controller.

`LegacyDesign.ScrollRail` now installs `Q.Scroll(...,{shared=true})`. The original native rail is hidden and mouse-disabled. Its existing arrow children may be retained as hidden references solely because Forever native vertical-scroll callbacks update their enabled state. `C.Scrollbar:SetColors(trackRGB,thumbRGB)` applies explicitly configured tint; nil restores canonical artwork tint. Existing wheel scripts and vertical-scroll callbacks remain operational.

### Gameplay configuration and previews (V2.5)

`SettingsCenter.Components.CombatWorkspace(w,spec)` builds a persistent preview and independently scrolling configuration sections. `spec.tabs` contains `key`, `label`, explicit `groups` and optional custom `build(parent,width,w)` (returns a height or updates its own height). A group supplies a short title, optional contextual description and stable descriptor IDs. Optional `spec.tabInset` reserves space in UI units at the right end of the tab strip for persistent controls. Auraweave uses this space for its master switch and live status. The default is zero. `spec.pages` may include existing child route IDs. `w:FocusSetting(id)` opens the correct section, reveals and highlights its actual field; `w:SelectCombatTab(key)` selects a local destination. `spec.preview(parent,width,height,w)` owns a private renderer and sample inputs, independent of live observations. Prefer existing renderer APIs and semantic status icons. Preview callbacks and subscriptions are scoped to the visible workspace and real on-screen previews are separate explicit actions. This contract is a starting point for future presentational workspaces; it does not introduce new gameplay controllers or ownership mechanisms.

`U.PreviewToolbar(parent,x,y,width,spec)` uses the canonical play/pause/replay editor glyphs, compact state controls and overflow menu. Each consumer supplies local preview callbacks, a playback state getter, and optional background/sizing/placement controls with enabled predicates. The toolbar does not allocate its own playback timer. The generic `U.ConfigurationWorkspace` alias provides the same persistent tabbed configuration surface for future noncombat modules. Shared settings fields present contextual reset actions using the original confirmation callback and safely editable inactive configuration only when the workspace supplies a permitted predicate.

### Shared rule editor

There is one rule editing interface. It is the Foresight implementation, promoted into two production files that Foresight itself uses. A feature that edits rules supplies an adapter; it does not draw its own rule list, header, condition tree or drag feedback. The files never read or write a feature's saved data.

- `TwichUI_Settings/center/RuleEditor.lua` publishes `S.Components.RuleEditor` (`E` below).
- `TwichUI_Settings/center/RuleConditions.lua` adds `E.Conditions`. Both load after `CombatWorkspace.lua` and before every consumer.

| Part | Use |
| --- | --- |
| `E.Shelf(parent, width, height, adapter)` | Rule library: create control or template menu, search, enabled filter, icon, name, switch, right-click menu, and priority drag when `move` is supplied. |
| `E.Header(parent, width, adapter)` | Selected rule: icon (opens the artwork selector when `openArtwork` is supplied), click-to-rename name, detail line, switch and actions menu. Call `Commit()` before saving or leaving and `Cancel()` before discarding. |
| `E.Conditions(parent, width, height, adapter)` | Condition tree: groups, ALL/ANY, library, field editor, drag and menu ordering, duplicate, remove, undo, redo, summary and example marks. |
| `E.Form(parent, width, height)` | Action settings: `Heading`, `Note`, `Choice`, `Switch`, `Stepper`, `Input`, `Block`. |
| `E.Workspace(parent, width, height, w, adapter)` | Shelf, header, tabs, conditions, action panels, example line and Save/Discard footer composed together. `conditions` is optional. |
| `E.Session(w, adapter)` | The open rule: draft, choosing another rule, save, discard, stale checks, profile changes and `w:RequestLeave`. |
| `E.Draft()`, `E.View()`, `E.TreeOps()` | Draft with undo and redo; a normalized view of an all/any tree; limited, whole-or-refused edits of a plain nested tree. |
| `E.Switch`, `E.Verdict`, `E.Artwork`, `E.OpenArtwork`, `E.ItemPicker`, `E.Drag` | The canonical 48 by 24 switch, the check, cross or unknown mark, rule artwork and its selector, the item selector, and the drag ghost and insertion line. |

The adapter fields are listed above each constructor. These rules apply to every consumer:

- An operation the feature's model has no meaning for is left out of the adapter, and its control is not drawn. Do not add order, groups or an icon that the saved data cannot hold.
- The switch says whether a rule is enabled. It carries no On or Off text; its tooltip explains it. Example marks (`verdict`) only describe sample data and never the enabled state.
- Validation, limits, identities and storage stay in the feature's model. `store` or `save` returns false and a sentence, which the footer shows.
- Under `S.reviewPrivacy` an adapter returns isolated samples, and nothing is saved.

| Consumer | Adapter | Model specifics |
| --- | --- | --- |
| Foresight | `ForesightConditions.lua`, `Foresight.lua` | Own tabs, inspector and sharing around the shared shelf, header and conditions. Reminder draft controller; example marks come from the inspector's simulation. |
| Loot roll rules | `EconomyRules.lua` | Priority order, nested groups, artwork. Edits are a draft saved by `LR.SaveRule`, which refuses a stale or invalid rule. |
| Junk marking | `EconomyRules.lua` | `R.JunkSession` draft, nested groups, artwork. Rules are independent alternatives, so there is no priority. |
| Magic Inventory rules | `EconomyMagic.lua` | Priority order and artwork. One filter of each kind, all required, plus two item lists that override them: no groups or condition order. Guild arrangement rules can only be switched here. |
| Hazard alert rules | `QualityRules.lua` | One aura and one event for each rule; no priority, groups or artwork. The spell's icon is shown. |
| Chat filters | `QualityChat.lua` | Shelf, header and footer only, with a form. A filter is text and has no conditions or icon. |

### Settings navigation and release marks

`center/Sidebar.lua` draws the sidebar's rows (`S.NavRow(ctx, parent, "category" | "feature", label, icon, click)`, with `SetSelected`, `SetExpanded`, `SetExpander`, `SetBadge`) and the release mark (`S.ReleaseMark(ctx, parent, size)`, `Set("New" | "Updated" | nil, summary)`). Category art is registered in `R.Icons`; marks are `media/design-v1/Indicators`. Both come from the [navigation artwork pack](reference-packages/navigation-artwork-v1.0/README.md) and its [specification](reference-packages/navigation-artwork-v1.0/Navigation-Specification.md).

Release metadata is the one manifest in `TwichUI_Settings/Discovery.lua`: an immutable `id` for each change, `kind`, `page`, an optional `row`, `title` and `description`. Acknowledgements are account wide (`TwichUISettingsDiscoveryDB`). Opening a page marks its own entries (and a `row` entry only when that row is the destination); opening a category marks nothing. A new significant change takes a new `id`. No mark is drawn beside tabs or individual settings yet, because no current entry needs one.

### Artwork standard for navigation and feature cards

Settings navigation and feature card headings use TwichUI's own Quiet Forged artwork, registered in `R.Icons` and drawn with `R.Icons.Apply` (`H.Card` takes `art = "<icon id>"`). Game artwork belongs to gameplay previews and to real items and spells, not to settings categories. New card art is a 64×64 uncompressed 32-bit RGBA TGA with a transparent background and consistent padding, shown at 22 units, greyed by the shared treatment when its feature is off (no per-state files). Ship only the runtime TGAs; sources and references stay in `assets/`.

### Rule Studio

The visual rule editor, the counterpart of Canvas for behaviour: `center/RuleStudio.lua` (state, toolbar, composition, palette) and `center/RuleStudioSide.lua` (test panel and inspector). Foresight is the first adapter (`center/ForesightStudio.lua`). The owner approved the builder on 24 December 2026, and Junk Marking, Loot Rolls rules, Magic Inventory transfer rules and custom aura alerts have moved onto it. Magic Inventory and aura alerts keep their fixed shapes through `sections()`. Chat Cleanup filters stay as they are: they are text and channel lists, not conditions.

`RS.Workspace(parent,width,height,w,spec)` is a whole rule page (rules, rule, testing) and takes the same description as `E.Workspace`, so a feature moves without restating its rules. Its route needs the wide page (`IsWide` in `Shell.lua`). A feature without `scenario` gets the inspector alone.

A feature adapter is the shared condition editor's adapter plus `outcome`, `exclude`, `group`/`ungroup`, `scenario` and `preview` (the contracts are in the two files' headers). The adapter's engine stays authoritative: Rule Studio stores nothing, every edit goes through the feature's draft, and `scenario.run(view, picks)` evaluates made-up facts without touching gameplay or saved data. The Developer Lab can call the same `scenario` functions rather than add another simulation.

Shared looks: `RS.FramedIcon` / `RS.Brass` (the antique brass icon socket), primary buttons for New rule and Add condition, and the shared selected-row state. A condition row is a dropdown (`a.replace`, `a.entryTitle`, `a.entryIcon`); the pill between top-level panels is the rule's AND/OR. Items and spells use `C.EntitySelector`. Foresight's Appearance tab is a `V.Stage` canvas (`A.Canvas` in `ForesightAppearance.lua`): common tools in the context bar, Foresight-only settings in the right column.

The test scenario belongs to the studio (`studio.picks`, `studio.preset`, `studio:Trial()`), so the rule and the side column show one answer. Each path node names its place in the rule (`at`, such as `2.1`); `RS.Lights(trial)` turns that into the marks on every condition and group and the lit path to the outcome. Color always comes with a check, cross or warning mark. The side column offers one control per input, taken from the adapter's `inputs(view)`. An adapter with `now(view)` also gets "Right now in game": a read-only look at the current state, where anything the game hides stays unknown.


### TwichUI Canvas

The shared direct-manipulation editor. The gameplay frame is the canvas; a feature adapter supplies its renderer, its nodes and its writes. Dungeon Tracker (`TwichUI_Settings/center/TrackerEditor.lua`) is the first adapter. Native approval is pending.

- `center/Canvas.lua` publishes `S.Canvas` (`V`): history, live values, drag and the stage. It knows nothing about any feature.
- `center/CanvasChrome.lua` adds the selection overlay, the utility icon registry, toolbar buttons and the context bar.
- `center/CanvasPanels.lua` adds the panels around the stage. All three load before their adapters.

| Part | Use |
| --- | --- |
| `V.Stage(w, parent, x, y, width, height, spec)` | Zoom, fit, actual size, pan, hover, selection, resize handle, row handles, insertion marks, hint line, Add control and context menu. |
| `V.History(spec)` | Undo and redo from whole snapshots. `Do(target, change, merge)` runs one write; writes sharing a `merge` token are one step. A change made elsewhere starts a new history. |
| `V.Live(name, get, write)` | `Preview`, `Commit` and `Done` for a slider or color session, as one undo step. |
| `V.Drag(w, spec)` | Virtual drag with a named ghost, Escape to cancel, and stale-state checks before a drop. |
| `V.SelectionOverlay(ctx, host, kind)` | `selection` (dashed, muted blue, 2 screen pixels) and `hover` (solid, 1 pixel) outlines drawn outside a rectangle, snapped to screen pixels at any zoom. |
| `V.ICONS`, `V.ToolButton` | The one place utility artwork is mapped, and a button that is measured so its label is never cut off. |
| `V.ContextBar(w, parent, x, y, width, scopeWidth)` | The selected object's common controls. The adapter adds each control once, with `shown`, `paint` and `group`, and names the scope. Each group shares a tray; the bar is always one row, and what does not fit moves into a More tools panel. |
| `V.Toolbar`, `V.Stack`, `V.Popover`, `V.PresetCards` | Toolbar (preview and history left; fit, zoom menu and maximize right), contextual inspector, anchored popover, illustrated presets. |
| `V.Panel`, `V.Tray`, `C.Nine`, `S.WorkspaceBar` | Rounded surfaces cut nine-slice from the shared control art: canvas panels, tool trays, and the raised workspace selector plates. Do not draw flat rectangles or hairline boxes for these. |
| `V.Library(w, parent, x, y, width, height, items, spec)` | The element palette: one row per element with art, full name and in-use check; draggable and clickable. The adapter supplies `items`, `click`, `bind` and, if wanted, `title`, `intro`, `used`. |
| `V.Breadcrumb(w, parent, x, y, width)` | The selection's place in the design. `Set({{label, click}, ...})`; every step but the last selects. |
| `V.AlignButtons`, `V.Thumbnails`, `V.Ring` | Alignment as pictures, real texture and border thumbnails, outline. |

Canvas contracts for a new adapter:

- **Selection and hit testing:** the adapter returns nodes (key, title, rectangle, and optionally tab, handle, slot, drag, resize, level, outline). The stage owns hit areas, hover and selection.
- **Overlays:** selection is dashed blue, hover is a solid blue line, a drop position is solid gold, and a resize handle appears only for a node with `resize`. Nothing floats over an element to delete it. Preview hides every editing aid.
- **Drag, drop and resize:** `V.Drag` asks the adapter for a destination and writes only on release. Resizing snaps to the node's `step`.
- **Context bar and inspector:** frequent controls go in the context bar, with drop-down panels (`V.Popover` and `V.Stack`) for fill, border and text. The inspector keeps what is detailed or rare. A setting that affects everything sits at the right end and says so ("Tracker text"), next to reset and remove.
- **Stable layout:** controls of one `group` sit together with a hairline between groups. A control that applies to this kind of object but not this one is disabled through `enabled`, not hidden. The bar, the inspector and the palette use the same element name.
- **Hierarchy:** the inspector shows the breadcrumb, art and name, then only what the toolbar does not offer.
- **Surfaces:** a border is its own node (four thin targets with one `outline`), separate from the background.
- **Context menu:** `spec.menu(node)` returns the entries, including every destructive action.
- **Undo, preview and writes:** all writes go through `V.History.Do`. The adapter never writes a setting from a paint.

Utility glyphs come from the owner's Quiet Forged pack ([reference](reference-packages/utility-icons-v1.0/README.md)): runtime TGAs in `media/design-v1/Utility`, resolved by `D.Utility(name, variant, size)` and named for Canvas only in `V.ICONS`. Brass by default; neutral tinted with the `error` colour for remove actions. Earlier and Later stay as words, as the pack has no left or right arrows. In the element library, Dungeon name uses `media/loot/door-small`, Boss portraits the `company` emblem, Next boss `media/loot/crown-small`, Route guide the `wayfinder` emblem, and a used element is marked with `media/guides/status-done-small`. The tracker and the data feed still draw each component's own icon. A Design Studio specimen of the button states is not built yet.

**Adapter contract** (full field list above `V.Stage`):

- `measure()` draws into `stage.box` at natural size and returns width, height and the scale that matches the game. The stage scales and places the box.
- `nodes(scale)` returns everything selectable, bottom to top, in content units. A node may have a `tab`, `handle`, `slot`, `drag`, `resize`, `remove` or `tools`. Leave out what the feature cannot do; no control is then drawn.
- `select(node)`, `menu(node)`, `remove(node)` and `resize(node, value, done)` perform the feature's commands. Resizing previews with `done = false` and writes once.
- A drag destination carries `line` or `zone` for the cue and `text` for the hint line.

**Rules:**

- Offer only what the saved model holds and the gameplay renderer draws. Validation, limits and storage stay in the feature.
- Use the gameplay renderer with isolated sample data. Refuse writes under `S.reviewPrivacy`.
- Editing aids are siblings above the content, never anchors for it. Popups use `C.OpenFloating`, so the canvas does not clip them.
- No timers. `OnUpdate` is set only during a pan, drag or resize and is cleared on release or hide.

### Lightweight visual editor

`S.VisualEditor(w, spec)` (`center/VisualEditor.lua`) is the shared editing experience for small compositions. The
framework owns selection (part, whole, background, border) and breadcrumb, the context bar and menu, the element
palette with add, remove, drag, insertion cues and drop targets, undo and redo, and the Design and Behavior views
(tabs only with three or more behavior rows). The adapter supplies `render(box)` from the feature's own renderer,
`classify(row)`, and `elements` with only the operations the runtime supports (`add`, `remove`, `move`); a preview
should use the production eligibility logic. Controls are the page's registered rows, so saved values, limits and
guards are unchanged. A renderer offers a separate, unnamed, non-secure `Sample(parent)` and never touches the live
frame. Adoption status is in `../settings-experience-coverage.md`.

## Scrollbar variants

`C.Scrollbar` and `C.Scroll(ctx, parent, variant)` are the only scrollbar. `standard` (7 wide) is for content and tables, `compact` (4 wide) for navigation, element palettes and inspectors. `bar:SetVariant` switches one built by a shared control. Both keep a 14-wide slider as the drag area, so gutters and layouts do not move, and hide when nothing scrolls. `C.ScrollRail(ctx, slider, variant)` gives an existing slider the same look. Do not tint or resize a scrollbar locally. Companion-window skins that go through `Look.ScrollBar` are not migrated.

## Three settings experiences

Choose by what the player is doing, not by how many settings the feature has.

- **Canvas**: visual gameplay elements. Edit what you see, with direct manipulation and the production renderer.
- **Rule Studio**: rules, conditions, priorities, actions and testing, on the shared Foresight-derived editor. A Rule
  Studio V2 is a separate, later piece of work.
- **Standard Settings**: simple preferences and integrations. Do not force these onto the Canvas.

### Canvas editor layout (`S.VisualEditor`)

- The framework owns the viewport, zoom (first view is at most 150% of game size; fit, manual zoom and 100% remain),
  selection, drag and drop, insertion cues, palette, context bar, menus, undo and redo, Design and Behavior.
- Formatting sits in four context-bar tools, always in this order: Text, Fill and background, Border, Size and
  arrangement. A row lands in a tool by its id, or by the adapter's `tool(row)`. The inspector holds only what no tool
  took, and never repeats a toolbar control.
- Context menus and popovers stay inside the settings window (`C.KeepInside`).
- Palette states: check (drawn), struck eye (enabled, not drawn now), lock (nothing for this character), plus (add).
- Adapters describe objects, capabilities and persistence. They must draw with sample data and never invoke gameplay:
  no purchase, cast, message, marker or other action.

The Canvas is the intended base for V3 visual editing (action bars, unit frames, nameplates, Auraweave, Timeflow,
data bars, class resources). It must not assume anything about the Dungeon Tracker. None of those are started.

## Popover placement, selection and the share control

- A popover must not cover the object it edits. `w.keepClear` (screen rectangle of the selection, from `stage:SelectionRect()`, four return values) is passed to `C.PlaceClear`, which tries beside, above and below before falling back; `C.KeepInside` keeps menus within the window margins.
- A Canvas never opens on an empty selection when the design has a sensible first object, and a click on empty stage keeps the inspector useful.
- Share controls use `D.Utility("share",...)`. Show one only where a registered sharing capability supports that scope; never a disabled or placeholder button.
- A redesigned page is not accepted until the owner says so. Record it in the [visual acceptance register](../visual-acceptance-register.md) as Awaiting owner acceptance.


## Feature workspaces and the canvas panel

A feature with distinct tasks declares them in `S.Workspaces[feature]` as `{ route, state?, label, icon, count?, shown? }`; the shell draws the selector. A feature with one task declares nothing. `V.Stage` draws the bounded editor and reports where its toolbar (`stage:Chrome(1)`) and selection tools (`stage:Chrome(2)`) sit; use `V.Panel` for panels beside it.

## Guided workflow (Settings Center)

`S.Workflow(ctx,parent,spec)` in `TwichUI_Settings/center/Workflow.lua` is the one step-by-step framework: a step indicator with check marks, one body frame per step (kept, so choices survive Back), and a footer with Cancel, Back and one primary action with inline validation. `spec.message(key)` returns what blocks a step; `spec.final` and `spec.finish` name the acting step. It lives inside a page and is never its own window. `S.StepIndicator` is the indicator alone.

`U.CombatWorkspace` `actions = {{id, label}}`: button rows drawn as a row under the preview instead of in a tab (`label` may be a function). `U.Settle(frame)` sets the anchors again, one frame later, on anything the client left without a screen position.

## Rule Studio parts the Design Studio does not have yet

Rule Studio (`TwichUI_Settings/center/RuleStudio.lua`) uses the shared surface, dropdown, button, switch, status icon, tooltip and menu factories. These pieces are its own because no factory draws them; add them to the Design Studio before another feature needs one.

| Piece | Where |
| --- | --- |
| Icon with a thin antique-brass rim, game art or TwichUI art | `RS.FramedIcon`, `RS.Brass` |
| Dropdown arrow drawn beside a row that opens a list | `Chevron` |
| Bare remove glyph beside a row (`CloseButton` draws a framed button) | condition rows |
| AND / OR join between two conditions, with lit rules either side | `Join` |
| Branch elbows inside a group and the path arrow down to the outcome | condition canvas |
| Outcome card with a lead-in arrow | condition canvas |
| Rule list card (art, name, detail line, switch) on `U.QuietCard` | `RS.Library` |
| Drag ghost and insertion line | `drag` |
