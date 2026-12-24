# Information architecture — canonical navigation

Prior handoff allowed quick settings in Explore. That pattern is now explicitly retired as the normal entry path. Clicking an actual feature opens its complete editor. Explore is discovery/search only (a feature card navigates directly; harmless preview may be shown without requiring a second confirmation).

## Persistent navigation
Top header: brand, Settings Center, global search, close. No duplicated breadcrumbs, Back to current category button or page-level Done competing with save. Sidebar: stable top-level order; one expandable family at a time unless owner tests show benefit to multi-expand. Selecting a family expands its direct destinations; the active module remains in the sidebar, scrolling parent to keep it visible. A category can have an optional overview, never the required intermediary. Clicking a module from search, sidebar, Home recents, What's New, provided entry point or related links leads directly to its one canonical workspace. A top-level category may reopen its last visited module, but must not redirect to quick settings. Remember navigation only; write no profile settings. Maintain actual module order in groups by significance and player tasks, not alphabetical order.

| Family | Current destinations and recommended nesting | Future destinations: show only when implemented |
|---|---|---|
| Home | Home, Explore (via Home and optional search), What's New | Setup assistant |
| Interface | Maps & Minimap (world map, map toolbar), portrait decorations (group as Portraits until unit frames exist), bags/inventory **interface** (if presently configurable); Chat appearance when implemented | Action Bars (glows under Effects), Unit Frames (portraits, class/target decorations), Party & Raid, Nameplates (execute indicators where applicable), Cast Bars, Tooltips, Chat |
| Combat & Tracking | Healer Watch, Class Resources, Action Bar Glows (until Action Bars), Execute Range, Echoes of Faith | Auraweave, Timeflow as their branches are qualified; combat text |
| Alerts & Reminders | Foresight (formerly Reminders, known ammunition nested where required), Notifications, Hazard Alerts; related links from Combat and Adventure | Encounter reminders; no duplicate copies of the same rule editor |
| Adventure | Adventure Center, Dungeon Tracker (including compact tracker), Journey Chronicle, Navigation (pins & pings, guild locations as navigation sections if coherent), Tank Assist if exposed, Fishing | Future travel & encounter tools |
| Inventory & Economy | Auction House, Workshop, Magic Inventory (transfer rules, recipients, protected items), Junk Marking, Gear Comparison (stat priorities), Loot Rules, Restocking; bags link to interface ownership, not duplicate configs | Additional economy tools |
| Quality of Life | Food & Drink, Camping/Cozy Sleeping Bag, chat cleaning (may become Chat > Filtering when full Chat exists), QoL automation, equipment convenience, markers (could move to Interface once module exists), Return the Favor where its actual intent fits Combat or Adventure rather than unrelated generic bucket. Audit current features for the right grouping. | Convenience tools |
| Appearance | Global Theme, typography, colors, textures, sounds, accessibility; only global defaults, feature override clearly identified | Additional theme/preset choices |
| Profiles & Sharing | Profiles, character assignment, presets that exist, snapshots/recovery, import/export, sharing | Composable role/theme/layout presets and guided migration when supported |
| System | Compatibility, troubleshooting, help, performance, ownership/suspend where physically supported; developer Lab separate load-on-demand, not production settings | Per-module provider ownership and safe fallback |

The above is a candidate taxonomy derived from current screenshot evidence and existing design specs, not a verified list of actual registry entries. In the first run audit just Foresight routes and any affected links; before the scaling gate compare the actual registry and update a one-to-one map. Do not delete, shift scope or silently create feature IDs. Leave all unrelated destinations working until approved migration.

## Feature labels
Foresight — custom reminders & alerts. Search aliases: Reminders, reminder, condition, rules, buff reminder, weapon oil, well fed, known ammunition (if existing sub-capability), current names/IDs. Display name only; do not rename storage keys, addon communication protocols, imports or slash commands. Preserve legacy entry path aliases to the same actual workspace. All aliases/search results must carry exact destination and selection/setting identifiers.

## Discovery and search
Home is purposeful: active profile, Unlock/Layout, illustrated Customize/Explore/What's New, recent real features. Don't duplicate the entire settings directory on Home. A single optional "continue setup" action only when real. Explore has illustrated, recognizable actual modules, filters, enabled state and direct click. No "coming soon" ghosts in live navigation.
Global Search:
- Empty: recent searches/destinations where applicable.
- Features first with real icons and direct canonical paths, then individual settings with context and typed matches. High-confidence exact settings remain immediately accessible.
- Related/also-mentioned subordinate and bounded. Prefix token match not substrings within unrelated words ("porta" not "important"). Foresight and Reminders both find identical route.
- Keyboard ↑↓ Enter Esc where appropriate and non-conflicting; no global keybind by default unless supported. Feature click goes to complete workspace. Exact setting click opens correct tab, selects rule/element as needed, makes the target visible, and briefly highlights it. Navigation performs no writes.
- Release manifest-backed unread indicators only; visit clears indicator by actual destination/version. What's New links to the correct real workspace, no modal spam.

## User-facing module ownership and future
Retain existing layout wizard and ownership safety until separately approved; the design direction is a single clear Unlock & Layout action in sidebar. Never expose future modules not shipped. User can choose supported providers and master suspend as roadmap functionality; no promise to auto-configure other addons without verified, safe support and confirmation. Profile and sharing paths must remain recoverable.
