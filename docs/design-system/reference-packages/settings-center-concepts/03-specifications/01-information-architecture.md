# Information architecture and page model

## Product hierarchy
A **workspace** is a major area of TwichUI. A **module** is a meaningful configurable system within a workspace. A **section** is a configuration task. A **setting** is a stable addressable control. A minor feature may be a section/card inside a coherent module, not a permanent peer to a major system.

This is a target navigation taxonomy, not a list of already released capabilities. Resolve current modules and actual feature names from the repo. Do not register visible placeholders for unavailable capabilities.

| Priority | Workspace | Target destinations (only expose implemented functionality) |
|---|---|---|
| 1 | Home | Home, Explore TwichUI, What's New; recent configuration; recommended next action |
| 2 | Interface | Action Bars, Unit Frames, Party & Raid, Nameplates, Cast Bars, Maps/Minimap, Chat, Tooltips, Bags; interface ownership, as available |
| 3 | Combat | Auraweave, Timeflow, Echoes of Faith, Healer Watch, Class Resources, Reminders/condition tools where appropriate |
| 4 | Adventure | Adventure Center, Journey Chronicle, Dungeon Tracker, Tank Assist, Navigation, Fishing |
| 5 | Inventory & Economy | Auction House, Workshop, Magic Inventory, Loot Management |
| 6 | Quality of Life | Notifications, Markers, Chat Cleaning, Automation, Equipment, Consumables, Camping and other grouped utilities |
| 7 | Appearance | Theme and palette, fonts, textures, sounds, accessibility |
| 8 | Profiles & Sharing | Assignments, copy/switch, import/export, sharing, recovery |
| 9 | System | Compatibility, performance, troubleshooting, about |

Unlock/Layout is a persistent high-priority action. Use the verified current layout capability until Layout Studio becomes mature; if there is no supported action, do not fabricate one. Investigate the observed error "couldn't open the layout setup ... ran into an error while loading" using existing diagnostics.

One module has one canonical destination. Search aliases, related links, Explore and recents may route to the same target. Do not duplicate configuration or maintain two independently writable views of the same setting. Distinguish expanded category from selected destination, keep selected visible, allow sensible collapse/scroll behavior, and preserve workspace history/back navigation. Group minor features under a relevant parent if appropriate:
- target/class portrait art → future Unit Frames/Portraits; retain a usable current location until that module exists
- action button glow → future Action Bars/Effects
- execute range → future unit frame/nameplate indicators, where semantically appropriate
- map toolbar / world map → Maps
- food and drink, camping → relevant Quality of Life group
The mapping is navigational, not authorization for data migration or rewritten feature semantics.

## What each page should do

### Home
Show actual active profile, current role/layout/theme if supported, a prominent Unlock/Layout action, distinct pathways to Customize, Explore and What's New, recent *real* destinations, and a meaningful next action only when applicable. No duplicated full directory, decorative badges or false status. Persist bounded recents; navigate without changing configuration.

### Explore
Browse by workspace/recommended/enabled/all/new as useful; searchable illustrated cards with real feature status, recommendation and actionable Configure/Enable when supported. Selection can show a compact description and representative preview; do not force all cards to autoplay. Avoid a second settings architecture. Reuse existing feature icon/art mappings; use new package art only where additive.

### Major module workspace
A collection (bars, groups, unit-frame types, rule sets) with a persistent selection; preview/canvas and context-sensitive inspector; compact tabs for Overview/Appearance/Behavior/Visibility only when useful. Presets if supported. Changes to a selected item must not inadvertently edit siblings. Support long names and empty collections.

### Medium feature workspace
Purposeful preview-first layout; recommended presets or meaningful quick choices; essential controls, compact visual selectors, conditional advanced sections; appropriate visibility/background/state samples. Don't populate unsupported controls. Actual-size/fit/zoom where relevant.

### Small utility grouping
An illustrated or compact row/card with meaningful state, action and optional expandable control group. Use a dedicated page only if complexity warrants it. Group logically, not alphabetical dumping.

### Shared patterns
Collections, dynamic rules, table rows, media browsers, precision fields, color pickers, ranges, option tiles, status elements, modal confirmation, undo/history where supported, staged edits when risky. Use canonical design engine for all states. Avoid duplicate Apply/OK buttons; use immediate apply for safe settings or explicit staged Apply/Cancel for scope-changing operations. Show changed state only for actual differences.

## V2.5 requirement: rebuild EVERY current feature settings page
Inventory the actual settings registry and legacy settings destinations including obscure options, nested sections, dialogs/editors, global settings, module-specific settings and entry points. Assign each to one of the page patterns above. Conduct a UX pass on **every** page; do not accept translation of legacy setting rows/toggles as the final design.

For each module record current sections and controls, purpose, new home, quick/default path, advanced path, dependencies, preview potential, persistence scope, edge states, and native capture. All valid existing user-facing controls must remain reachable unless the owner explicitly approves removal. Keep specialized rule/collection editors where appropriate but redesign their workflows and common components. No loss of configuration functionality, no silent profile resets, no copying legacy frame placement as a new layout.

First prove several representative pages (Healer Watch, Reminders, Magic Inventory, global appearance, profiles). Then execute a sweeping coordinated batch across *all* remaining current modules, grouped by pattern/workspace, with automatic review evidence. No per-page owner interaction is required before capturing the batch. Owner may approve a representative framework first; final V2.5 completion requires the whole current settings surface reviewed, including any explicit exceptions.

Maintain a migration coverage matrix: feature ID, old entry route(s), new route, pattern, current settings count/coverage, omitted/deprecated settings with approval, shared components used, data authority, evidence path, status and known limitations. Delete dead alternate renderers only after route parity; preserve compatibility aliases. Legacy fallback must remain safe until validated; retire the old UI only when cutover is approved.
