# Quiet Forged — Settings Center navigation contract

Owner-approved direction: refined illustrated category artwork, Heraldic option A release indicators, and a clean sans-serif navigation list. Do not redesign the approved Settings Center shell, other gameplay frames, or Quiet Forged palette.

## Canonical category ownership

The following are player-facing destinations, not code-module names. Keep stable internal route IDs and aliases. Existing configuration keys, saved data and module ownership stay intact. Do not present placeholders for V3 features which are not yet available.

| Destination | Artwork | Contents / future ownership |
| --- | --- | --- |
| Home | home | Setup, recommendations, preferred features, What's New entry |
| Interface | interface | Core UI surfaces, maps/minimap, map toolbar, tooltips, chat, portraits; future action bars, unit frames, nameplates |
| Combat | combat | Combat and class utilities, class resources, Echoes of Faith, Auraweave and Timeflow when available |
| Alerts | alerts | Foresight, Hazard Alerts, notifications |
| Adventure | adventure | Adventure Center, Dungeon Tracker (first-class), Fishing, Journey Chronicle, Navigation, World Knowledge, Guild Locations |
| Inventory & Economy | inventory_economy | Bags/Inventory, Auction House, Workshop, Vendor Restocking, Junk Marking, Loot Rolls, Magic Inventory, Gear Comparison |
| Quality of Life | quality_of_life | Personal conveniences, automatic responses and small utilities |
| Appearance | appearance | Global themes, style palette, shared fonts/media/sounds; local appearance stays with its own feature |
| Profiles | profiles | Profile management, presets, character assignment, recovery, configuration import/export/sharing |
| System | system | Performance, compatibility, diagnostics, module controls |

Special destinations: Unlock & Layout (unlock_layout) is a pinned action, not a category. What's New (whats_new) is accessible via Home and appropriate release-indicator affordances; not a redundant expandable category.

Respect already approved ownership decisions and preserve all functionality. If a feature has multiple contexts, expose a contextual deep link to the canonical control, not a duplicate setting. Do not unnecessarily relocate already well-placed subfeatures (e.g. camping) solely to match a conceptual list.

## Navigation component

- Source Sans 3 Semibold for categories (17 logical units starting point) and Source Sans 3 Regular for features (16); selected features Semibold. Keep Alegreya for titles/headings.
- Category row height ~34, feature row ~28 logical; sidebar width ~220–240 logical as a starting point. Measure actual font metrics at effective scale, no clipped labels or sacrificed Canvas space.
- Use consistent left alignment, icon size ~24–28 logical and indentation, restrained slate selected surface, thin brass leading accent, muted inactive child text. Category icons richer than flat editing tools; use the supplied art (no stock or duplicate invented assets).
- Collapsible categories with a visually clear chevron; keep active category open, collapse unrelated groups by default. Independent scrolling keeps selected item visible. Pin Unlock & Layout at bottom. Keep search and breadcrumb routes stable.
- Feature cards open the actual feature configuration directly. Preserve keyboard focus, hover and disabled states. Avoid clutter when many sub-features are present.
- Responsive single authored layout: document behavior at real 1920×1080 and 3440×1440 effective UI scales; do not create per-resolution duplicate interfaces. Ensure long localized labels have a deliberate wrap/truncate-with-tooltip policy and meaningful hit target.
- Also correct Canvas palette density: no text crossing tiles; adapt tile height to icon, label and status marker; compact instructional copy; consistent enabled/in-layout indicators.

## Shared release discovery

Heraldic Option A: NEW uses the gold four-point glint, UPDATED uses the muted slate-blue circular arrow. These are passive marks, not refresh buttons or favorites.

- Central release metadata registry with stable content IDs and per-item change IDs/revision, release identifier, type (new/updated), summary, canonical route/section/control, and any applicability constraints. Reuse current What's New and acknowledgement services where present, rather than creating parallel storage.
- Acknowledgements persist across reload and profile switches at appropriate account/client scope (do not reset or migrate unrelated saved settings). A known change ID is not shown again. A subsequent significant change has a new ID and becomes unseen. No blanket marking every feature as changed each release.
- Category/card/tab aggregates reflect unseen applicable changes; prefer NEW when both kinds are unseen at group level. Navigating to a category or hovering a badge must not silently clear all its children. Acknowledge only after relevant destination/content is actually visible and visited; individual hidden controls remain unseen until reachable/visible. Explicit "mark as read" can clear the corresponding set knowingly.
- A tooltip explains NEW/UPDATED plus a brief actual change; badges in category/feature rows should not steal the row click. Search results and What's New deep-link to canonical content. Never depend solely on color; silhouettes differ, accessible tooltip names.
- Use a fixed trailing marker slot only where needed without reflow/jitter when cleared. Typical indicator ~12–16 logical pixels in sidebar and 16–20 in cards; choose source texture appropriate to physical size. Do not overlap text or chevrons.
- No constant pulsing, glow, animation or live gameplay polling. Changes are settings visibility/navigation event-driven and cached.
- Support an empty/no-new-changes state and an older profile with no acknowledgement data without destructive recovery behavior.

Both category artwork and release badges are centrally registered; production settings and Design Studio consume the same components.
