# Detailed engineering rules

Feature-specific detail supplements [shared engineering rules](engineering-rules.md). Read only the sections the task touches; start at [AGENTS.md](../AGENTS.md).

## Settings architecture

TwichUI's authoritative configuration UI is a **dedicated TwichUI-owned settings window**.

- Do not add full config pages to Blizzard's AddOns settings panel, skin it, or keep two competing config interfaces. A minimal native launcher that opens the dedicated window is allowed only if requested or approved.
- Use one central open/close/navigate API for slash commands, broker actions and module shortcuts. Opening for a module should land on its category. Do not silently change established primary-command behavior.
- Structure: header (title, search, close), persistent category navigation, content area with category title and description, clearly separated setting groups, profile status if profiles exist. Adapt to the real implementation rather than treating this as a mockup.
- Group by player-facing purpose, not internal file layout. Keep common settings visible and technical ones behind simple progressive disclosure. Avoid deep nesting and long unstructured pages.
- Keep multi-step workflows (sharing, backups, saved-data exploration) in focused views with links from settings. Do not duplicate them as settings pages.
- **Search** is first-class: search across all settings (labels, descriptions, categories, a few aliases) without building every page; use stable IDs; show setting name plus category; selecting a result navigates and reveals the control with a restrained highlight (respect reduced motion); never enable modules or change values just because a result was selected; handle empty query and no results; do not rescan or allocate heavily per keystroke; Escape must not conflict with closing dialogs; keep the index in sync with registered settings.
- Controls: explain disabled states and prerequisites; distinguish immediate, deferred and reload-required changes; reuse existing validation and application paths; preserve tooltips, confirmations, keyboard behavior and cleanup; no silent clipping at larger fonts or window sizes; scroll areas must not hide essential actions; color pickers keep correct confirm/cancel; reopening must not duplicate widgets, hooks or callbacks; closing cleans up previews and transient work; no global Apply/Cancel unless approved; destructive actions state their exact scope first.
- **Core operation must not depend on the settings window.** Defaults, persistence init, runtime validation, profile selection, module enable/disable, combat-deferred work and non-settings slash commands must work without it ever opening. Modules own their configuration behavior, and settings controls call established APIs rather than poking module internals. Avoid closures that keep using an old profile after a profile change.
- **Lazy construction is not load on demand.** Build frames and pages only when needed, cache reusable pages, and do not claim settings code is unloaded when it is only unbuilt. A load-on-demand companion addon needs a clear packaging, namespace and failure-handling plan and must not be introduced incidentally. Do not claim memory savings without measurement, and report whether a change saves startup work, widget memory, loaded code, or some combination.
- **Migration** (only when requested): inventory every existing control and entry point first; preserve saved keys, defaults, profile scope and effective values; keep recovery functionality reachable; route old launchers (including third-party skin shortcuts) to the new window; remove obsolete native registration only after verification; update docs and help text; report anything not yet migrated. This file does not authorize doing the migration during an unrelated task.

## Visual direction

- Warm, restrained, at home in WoW: Forever: warm charcoal, deep umber, aged bronze, muted gold, parchment and carefully chosen richer accents, with ivory text. No flat near-black, glassmorphism, neon, heavy glow, heavy gradients or ornate fantasy decoration. Restrained gradients (e.g. status-bar fills) are fine.
- Pixel-textured borders and subtle material cues where they fit. EllesmereUI may inspire finish, but TwichUI keeps its own identity.
- Legibility first. Hierarchy and meaningful color over coloring everything. Do not rely on color alone for grouping, selection, warnings or disabled states, and preserve semantic colors. Selected navigation and keyboard focus must be clear. Danger/reset actions sit apart from ordinary preferences.
- Animation sparingly: short and smooth. Respect existing reduced-motion preferences, and add none unnecessarily.
- **Framed windows (`FrameLook.lua`, `R.FrameLook`):** the treatment approved on the guild bank panel (neutral espresso interior, narrow illustrated chestnut/bronze frame from `media/guildbank/frame-*.tga`, shallow beveled buttons, antique gold only on the primary action). Magic Inventory's guild panel, review window and item picker use it, and so do the settings window (its shell, close box and every `Wg.Button` in `TwichUI_Settings/Widgets.lua`), the Cozy Sleeping Bag guide, the support information window, the Saved Data Explorer (with its cleanup dialog), the Addon data window, the welcome window and the Diagnostics workspace; and the setup, sharing and onboarding family: the sharing window (`setup/Window.lua`: its main window, all ten popups and the Edit Mode text dialog), the first-run welcome panel (`FirstRunWelcome.lua`), the layout wizard (its window, footer, page and preview buttons, and the full-size preview bar's buttons) and the layout publishing workspace with its export popup. `Look.Button`, `Look.Shell` and `Look.CloseBox` are unchanged: other windows (the Chronicle, and the Restock question's older rim) still use them. Two things in that family deliberately stay Look's: the sharing window's transfer toast (a small progress bar, not a window) and the wizard's choice cards, tiles and stepper. Quiet internal cards, wells, fields, tabs and the scroll bars stay Look's; only outer shells and buttons are the framed look's. An outer window puts its textures (icon, bullets, rules) on a frame of its own above the shell (`s:Header(h)` returns one for the title strip): the simulator draws a parent's own textures under a child shell, and the game may differ, so no window relies on it. It loads after `Look.lua`, needs only it and `chronicle/Style.lua`, draws textures only and reads/writes no saved data: a consumer with a player appearance setting passes it as `style` (the player's value wins) and calls `Restyle` when it changes; a fixed-look consumer passes nothing. Its API is in the file's header. **Panels whose background and border the player sets** (a MenuStyle look) adopt it by default through that look's own defaults, never through `MenuStyle.lua`: the Refreshments panel and its trade strip (`refreshmentsStyle`), the Restock question (`restockPromptStyle`), the pin window and the new pin window (`pinsLook`, `pinsEditorLook`) use `FrameLook.PANEL_BG`/`PANEL_BORDER` and offer the frame as one of their own border ids (`FrameLook.BORDER`, `options.extraBorders`); the navigation frame (a heads-up frame, not a window) takes only the two colors with a plain line. `FrameLook.Frame(frame, look)` is called after `look.Apply(frame)`: it shows a *bare* shell (frame only, no interior or grain: the background is the player's) while the border is the frame and hides it for any other border, so artwork is never drawn over a border or background the player chose. A saved value, equal to an old default or not, is the player's and is read and drawn as saved; defaults are read lazily and never written. The data bar menus' look (`R.MenuStyle`, which Mage Travel, Mage Conjuring, RestedXP's menu and the healer menu share, and which the pin menu copies), the Chronicle, class bars, healer bars, the marker bar, RestedXP and SpeakStone looks keep their own defaults, and the notification cards take only the colors (`NotifyLook.lua`, with the old colors kept as the reference a saved color is measured against). Mage Sell is a fixed-look window (full shell, close box and buttons). **The crafted settings family on standalone windows** (`CraftLook.Window`, docs/settings-design-system.md): the sharing window and its popups and Edit Mode dialog, the Saved Data Explorer and its cleanup dialog, Addon data, the layout wizard (with its preview bar) and publishing workspace with its export popup, the welcome and first-run welcome windows, Support information, the Diagnostics workspace, the Cozy Sleeping Bag guide, Magic Inventory's guild panel and item picker, Mage Sell, NPC stock and the reminder sharing picker wear it over their FrameLook shells; geometry, input and lifecycle stay theirs. The troubleshooting report window keeps its EllesmereUI-skin contract (`tests/test_friend_diagnostics.lua`). Player-set surfaces (pin windows, Refreshments panel and trade strip, Restock question, Chronicle) offer the crafted frame as a border choice (`FrameLook.CRAFTED_BORDER`, frame only). Restock uses it by default. Saved borders keep their values.
- TwichUI-owned windows must look complete without EllesmereUI or other optional addons. Reuse the shared styling helpers, and use optional EllesmereUI styling APIs only when verified, with a clean standalone fallback.
- The Journey Chronicle should read as a practical, well-used field ledger, not a dashboard or a theatrical parchment prop. The settings window should feel like an organized adventurer's toolkit.

### EllesmereUI textured borders (this has gone wrong more than once)

Symptom: with an `eui:` border such as Pixels Textured there is a wide empty margin between the content and the border; a smaller
thickness shrinks the margin but the border looks invisible; the border is the wrong size after the frame is scaled; or it is a thick white
line until something redraws it after a reload. Fix:
- **Padding comes from the line, not the setting.** An EllesmereUI edge is drawn in a cell as many pixels thick as the setting, centred on the
  frame's edge, and only the outer part of the cell is line (`_borderInk`, `EllesmereUI_PixelPerfect.lua`: Pixels Textured starts at 0.321).
  `MenuStyle`'s `Style.Apply(frame)` returns the whole thickness, so padding by it leaves a margin that grows with the setting. Use
  `Style.ApplyInset(frame)` (draws the same, returns the line's reach for an `eui` border and `Apply`'s answer for anything else), or
  `R.Borders.Inside` when `drawn == "eui"` as `classbars/Bar.lua` does. Never lay content out by `Apply`'s first result.
- **Set the frame's scale before drawing the border.** EllesmereUI's `ApplyBorderStyle` and `MenuStyle`'s `Pixels` read the frame's effective scale
  as they draw, so `SetScale` (or a new parent) after `Apply` leaves the border drawn for the old scale. Draw again after any later scale change.
- **Don't draw an `eui:` border before every addon has loaded.** TwichUI loads first (`!!!TwichUI`), so in `R:OnInit` (our `ADDON_LOADED`)
  EllesmereUI's border list does not exist yet: `Borders.Ellesmere()` is nil, `MenuStyle` resolves the border as "missing" and draws a plain
  line at the saved thickness in the texture's seeded colour. That is a thick white border after every `/reload`, fixed by opening anything that
  redraws the look. A frame that is built and styled at startup must draw its look again at `PLAYER_LOGIN` (or build lazily when first shown, as
  the menus do); `markers/Bar.lua` does the former. EllesmereUI's border functions exist from then on.
- **A thin textured border is invisible by nature.** The line is a fraction of the cell (under about 8 px it is sub-pixel); do not widen the
  padding or clamp the thickness to compensate. `MenuStyle` seeds a suitable thickness when a texture is chosen, and the setting's tooltip says so.
- Test it with a stand-in `EllesmereUI` (`tests/test_marker_bar.lua`, section 7b): assert the padding is far smaller than the cell, that the
  border was drawn at the frame's final scale, and that it is drawn with EllesmereUI's border after `PLAYER_LOGIN` when the stand-in appears only
  then; check each test fails with the old code.
- When touching a frame that uses `Style.Apply(...)` for padding (`grep -rn "Style.Apply(" '!!!TwichUI'`), check it for the same fault.


## Feature principles

**Gear comparison:** scores and upgrade markers are guidance, not simulation-quality predictions. One shared evaluation implementation for every interface. Use class, spec, level, slot and item data only when reliable, and fall back safely when uncertain. Explain dependence on user-set weights. Item level alone does not prove an upgrade. Never claim precise DPS, healing, survivability or best-in-slot results without evidence. Keep defaults subtle, with explanation on demand.

**Configuration sharing, backups, exploration:**
- Snapshot only for an explicit operation and release temporary data afterward. Do not copy other addons' SavedVariables at login.
- Export only selected data. Exclude Chronicle and unrelated personal data unless explicitly requested.
- Preview and confirm before applying another player's config or restoring a backup, and create a restore point when importing a backup. Previews must use the real payload preparation and filtering pipeline, and what is sent must be what was previewed.
- Inspection is read-only: no normalizing, migrating, restoring or transmitting. Label sanitized inspection copies separately from exact outgoing data.
- Do not assume filesystem or OS clipboard access. Use supported player-mediated copy/paste. Never send backups through public chat or external services without an explicit supported request.

**Journey Chronicle:** a private, per-character field ledger.
- Record only meaningful, reliably exposed events. Never fabricate history or infer precise values from unreliable data. Tracking is bounded, event-driven and deduplicated.
- Event types and local notifications are controllable. Never broadcast Chronicle feedback to Party, Guild or public chat. Preserve player-authored notes.
- Keep it separate from navigation/social modules and from config sharing and restore points unless asked.
- Store timestamps as data, never parse display text for filtering, and never invent missing timestamps. Use an authoritative API for total played time.
- Suppress false arrivals during flight-path travel and do not queue every intermediate zone. Arrival treatments are brief chapter cards, not alerts. Do not duplicate another addon's or Blizzard's zone banner. Sounds and effects are subtle and optional.
- Scope window-appearance changes so they do not restyle arrival or welcome-back displays.

**Optional skins and media:**
- Change appearance only, never progression, timers, click actions or functional state. Prefer supported theme APIs and callbacks.
- Hook narrowly and once. Do not replace functional scripts. Handle dynamically created and recycled frames. Never restyle on every tick or scan all frames continuously.
- Capture minimal original state for restoration, and do not restore stale values over legitimate changes. Explain when disabling needs a reload.
- Keep background, border and text opacity separate. Classify media by compatible usage, store stable media identifiers, and preserve unavailable selections with safe fallbacks. Do not scrape private asset paths and call it a supported API.
- Detect known competing skins where feasible and do not silently fight them. Do not copy or cache guide content to apply a skin.
- Route TwichUI integration preferences to the dedicated settings window, and do not redirect a third-party addon's own settings button unless requested.

**Mage, inventory, trade:**
- Verify secure casting, hold-to-cast, inventory and trade restrictions. A held key repeating a spell does not prove the addon can stop or switch it. Do not automate protected actions through timers or unsafe hooks, and keep the displayed item or spell consistent with the secure action.
- Selling is destructive and requires explicit opt-in. Skip items with uncertain classification or missing data. Protect conjured refreshments, quest items, special consumables and user exclusions per the feature's verified scope.
- Previews and dry runs use the real classifier with no inventory changes. Revalidate item identity and bag slots before each operation. Cancel pending operations when the merchant or trade closes or context changes.
- Never auto-accept trades. Do not report attempted sales or offered trade contents as verified completion. Do not promise buyback or recovery beyond real client behavior.

**Shared pins and location:**
- Use versioned, bounded protocols with unique TwichUI prefixes. Validate real sender, group membership, ownership, map IDs, coordinates, text and size. Rate-limit and bound sync. Define cleanup and stale-message behavior.
- Do not overwrite personal waypoints or start navigation without user choice. Keep shared pins separate from live location sharing.
- Live location is explicit opt-in with pause controls and expiry. No location history by default. **The sole exception is Guild Locations (`docs/guild-locations.md`), separately authorized: on by default, the local player's own current position only, GUILD addon channel only, Sharing/Invisible/Off controls, bounded expiry, no history, no relaying.** It never carries Chronicle data (the Chronicle prohibition below is unchanged). Party pins and map pings share places the player chooses, not live position, and keep their own rules. Do not infer shared layer or phase from matching coordinates. Keep labels, coordinates, identities and raw payloads out of routine diagnostics.
- Preserve saved local pins and kept protection independently of remote/group representations, and enforce protection in central mutation paths, not just UI controls.

**Chat commands and diagnostics:** a bare primary command prints concise help; aliases go through the same parser; settings launchers use the central window entry point. Output stays local unless explicitly communicating. Synthetic tests are isolated from gameplay state. Tracing is opt-in, bounded and temporary. Never replace the global error handler or suppress normal errors.

**Optional broker and addon integrations:** inspect the real APIs before integrating. Prefer interoperable standards such as LibDataBroker where supported, and verify library packaging (another addon is not automatically a library provider). Do not build standard and vendor-specific integrations without demonstrated need. Missing optional integrations must never prevent TwichUI from loading. Prefer documented interfaces over internals. Keep one authoritative owner for positions and settings when integrating movers, and preserve standalone and combat-safe positioning.


## Diagnostics coverage for new features

New UI must extend the existing development-only Test Lab. Reuse its [native review helpers](testlab.md) for owned-frame navigation, screenshot pacing, region and bounds checks, and error collection. Document the verification scope and capture native before-and-after evidence for substantial visual changes. Follow the [addon-wide evidence workflow](testing.md#live-client-review) to collect the results and build the review ZIP.

TwichUI has a built-in measuring tool (`TwichUI_Diagnostics/`, load on demand; `/tui perf`; design and bounds in `docs/diagnostics.md`). A report from it is how performance is judged here, so a feature the tool cannot see is a feature that cannot be judged. When adding or changing a feature, decide whether it belongs in the tool, and say so in the final report.

- **Scope work that can cost time.** Per-frame or throttled updaters, `OnUpdate` scripts, private event frames, hooks into Blizzard or other addons' code, rebuilds, layouts, searches, imports and decoding, and loading a load-on-demand addon. Use the core's `R.Perf` (`Core.lua`): `Perf.Call(id, fn, ...)`, `Perf.Wrap(id, fn)` for a hook or `OnEvent`, or `Perf.on and Perf.Start(id)` ... `Perf.Stop(pt)`. Put the scope after any throttle and early exit so it times real work. Ids are stable `area.operation` names; the work must behave identically with no capture recording.
- **Register the id** in `DX.OPS` (`TwichUI_Diagnostics/Gauges.lua`: module, label, kind, file, function, how often it is expected), with `visible = "map.open"` or `"settings.shown"` for work that should only happen while that window is shown. Add the row to the table in `docs/diagnostics.md`. A scope that is not in `DX.OPS` cannot be mapped to its file in a report.
- **Register gauges for what a feature keeps**: listener counts, pools of frames, caches, decoded data, running counts (`Perf.Gauge`, read-only; reading must not build, load or change anything). Growth in these is how a leak is told from a warming cache.
- **Memory of a new load-on-demand addon**: the report reads per-addon memory only for the addons named in `Collect.lua`'s `ReadMemory` and prints them in `Export.lua`; add the new addon to both (and to `DX` in `Base.lua`, the Memory view's `MEMS` in `Window.lua`, and `OURS` in `Collect.lua` so its load, errors and blocked actions are marked and recognised as ours).
- **Keep reports honest and bounded**: nothing personal in a report (no names, chat, item links, setting values; the redaction rules in `Export.lua` apply to anything you add), and anything saved by the tool stays plain values with a bound.
- **When a real capture shows a gap** (a figure that cannot be explained, a hitch with no scope, a finding that fires on normal behaviour), fix the tool in the same change as the code and add a test that fails without the fix (`tests/test_perf_engine.lua`).
- Not every feature needs a scope: one-off, event-rare and trivially cheap code does not, and a scope on a hot path costs a call. Say which and why.


## Performance and lifecycle (full)

- Correct and clear first, then surgical optimization of identified hot paths. Explain tradeoffs.
- Prefer events or bounded timers over per-frame work. If `OnUpdate` is needed, keep it small and throttled.
- Bound recurring work, queues, logs, caches and retained data. Avoid unnecessary allocation on high-frequency paths. Use dirty checking where it matters.
- No duplicate frames, hooks, timers, events or callbacks. Cancel or unregister owned work on disable. Install non-removable hooks once and gate behavior. Invalidate stale callbacks after profile, module or context changes.
- Do not deep-copy large databases just for styling or inspection, and do not force garbage collection as routine optimization.
- Rising memory alone is not a leak. Distinguish allocation churn, retained memory, library attribution and loaded data. Measure CPU separately from memory with equivalent before/after conditions. Keep profiling opt-in, and state hypotheses plainly when in-game profiling is unavailable.
- Settings window: measure startup separately from first open. Repeated open, close, navigation and search must not add handlers or grow retained state. Do not shift excessive synchronous work into a visibly stalled first open.

## Testing and validation (full)

- Inspect the real test, lint, build and packaging commands. Do not invent commands or claim checks passed without running them. Report missing tools.
- Review the final diff for unintended changes, `.toc` order, generated files and metadata changes.
- Distinguish source verification, automated checks and manual in-game tests. Static checks cannot prove visuals, combat safety or cross-client communication. Sharing features need multiple clients. For releases, test the packaged artifact.
- Use synthetic data and isolated fixtures. Never destructively test against valuable live data without approval.
- Settings changes additionally verify: saved config survives; core features work without opening settings; every launcher opens the right window and category; first open works in the packaged install; failed optional loading is handled; search finds settings without building every page and navigation reveals the right control; keyboard focus, Escape, scrolling, tooltips and modals are consistent; long labels, larger fonts and supported sizes stay usable; optional addons absent and present are represented accurately; profile changes refresh controls with no stale references; combat-restricted changes are rejected or deferred as defined; repeated use creates no duplicate callbacks; native AddOns settings keep no competing interface after migration.

## Final report (settings additions)

Report: what changed and why; files changed; API/integration evidence and its limits; diagnostics coverage added (scopes, gauges, memory) or why none; checks actually run and results; in-game testing still required; unresolved risks or release blockers. Never present inferred behavior, planned work or unperformed tests as completed.

Settings architecture tasks also report: what stays loaded during normal play; what is created or loaded on first open; lazy construction vs true load on demand vs both; migration coverage and anything not yet moved; packaging implications; whether performance claims are measured or not.

Research-only tasks: report source-grounded findings and a bounded plan, name the decisions that need approval, and stop before implementing.
