# Settings Center information architecture

**Status: implemented, not yet checked in the client.**

Settings are grouped by what the player wants to do. Route keys, setting ids, persistence keys and SavedVariables stay as they are.

## Groups and destinations

| Group | Destination (route key) | What lives there |
|---|---|---|
| Interface | Tooltips (`tooltips`, new) | Upgrade hint and its reveal key, private rating on player tooltips, "What's it worth?" designer |
| Interface | World Map (`worldMap`), Map Toolbar (`mapToolbar`) | Zoom and places; toolbar |
| Interface | Chat (`chatClean`) | Channels, rules, live view |
| Interface | Target Portrait (`targetArt`), Player Portrait (`classPortrait`) | Portrait decorations |
| Combat | Existing combat features, Markers (`markers`) | Markers: target, world, marker bar |
| Alerts | Foresight (`reminders`), Notifications (`notifications`), Hazard Alerts (`hazard`) | Each with its existing child routes |
| Adventure | Adventure Center, Chronicle, Navigation, Fishing, Pins, NPCs, Guild Locations, RestedXP | As today |
| Adventure | Dungeon Tracker (`adventureTracker`) | One canvas workspace for layout and appearance (`adventureTrackerLook` opens it on the background), with its own feature card |
| Adventure | Camping (`camping`), Sleeping Bag (`cozyBag`) | Camping bar, rest bar, quest guide |
| Inventory & Economy | Existing destinations, Gear Comparison (`gear`) | Estimate strictness, talent tree, bag and loot-roll marks, stat weights |
| Quality of Life | `qol`, `food` | Conveniences, food and drink buttons |
| Appearance, Profiles, System | Unchanged | |

Future interface-replacement modules belong under Interface. No placeholder is added for them.

## Rules

- Each setting has one control. Its former page links to it.
- A deep link or search result for a moved setting opens the page that shows it now. Its definition stays on the original page, so the previous settings window is unchanged.
- Behavior stays with its feature; only presentation moves. For example, gear estimate strictness stays with Gear Comparison, and detailed price display stays with Workshop.
