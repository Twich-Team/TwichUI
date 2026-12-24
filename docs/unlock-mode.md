# Unlock Mode, Layout Studio and interface ownership (2.6, in progress)

## Use
- `/tui unlock`, or Settings Center > Interface > Layout Studio > Open Unlock Mode (out of combat).
- Drag to move; drag a corner to resize; arrows nudge (Shift for 10); Shift-click selects several; Alt drags without
  snapping; Ctrl+Z / Ctrl+Y undo and redo. Nothing is saved until Save & Lock.
- Combat pauses the editor and keeps the draft; a profile change drops it.

## Adding an element (future action bars, unit frames, ...)
One `TwichUI.Unlock.Register` call; the contract is at the top of `!!!TwichUI/unlock/Registry.lua`, and
`unlock/Elements.lua` has the existing registrations. The editor has no feature-specific code.

## Where it lives
| File | What |
|---|---|
| `unlock/Registry.lua` | element contract, geometry, snapping, anchor resolution (pure) |
| `unlock/Draft.lua` | the unsaved session: undo/redo, align, groups, commit through feature APIs |
| `unlock/Editor.lua` | the full-screen editor |
| `unlock/Studio.lua` | saved layouts, feature presets, one-step undo |
| `unlock/Ownership.lua` | who draws and who places each piece; "use the game's own windows" |
| `TwichUI_Settings/center/LayoutStudio.lua` | the two Settings Center pages |

Saved layouts and feature presets are account-wide (`TwichUIDB.unlockLibrary`); per-profile lists from earlier 2.6
builds are copied there once and left in place until 2.6 has shipped.

Saved per profile in `TwichUIDB.ui`: `unlockAnchors`, `unlockGroups`, `unlockUndo`,
`replacementsSuspended`. Feature positions stay where each feature already keeps them.

## Known limits
- To anchor, pick an element, press Anchor, then click the element it should follow (on screen or in the list), or
  Screen top, bottom, left, right or center. A
  selected or hovered element draws an arrow to its anchor; dragging it or typing X/Y changes the offset.
- Size and layout controls come from each registration's `fields`. They stay editable when something else owns the
  position.
- Anchored elements follow their target inside Unlock Mode and when anchors are re-applied at login or a profile
  change, not live if something else moves the target.
- The toolbar's Preview switch shows each element as its own renderer draws it, with sample content, or as a plain
  placement box. Return the Favor, loot roll cards, Timeflow, Healer Watch, Echoes of Faith, class bars, the
  dungeon tracker, the food, marker and camping bars and the guide button have samples.
- Navigation arrow and frame, training and welcome-back cards, Auraweave and the Echoes messenger are not registered yet.
- Saved layouts travel with whole-setup sharing as "Saved screen layouts" (its own group, which TwichUI 2.5 skips):
  they are added to the receiver's list and move nothing until applied. There is no text code: layouts and saved feature presets (groups unlockLayouts and unlockPresets) are shared only through Sharing, and Layout Studio can send one on its own.
- Nothing here has been verified on a real client beyond the owner's own checks.

## Places that EllesmereUI used to hold

The "Use EllesmereUI Unlock Mode" option is gone from Food and Drink, the camping and sleeping bag bars, Return the
Favor, Timeflow and Navigation. `unlock/EllesmereMove.lua` moves each profile that had it on, once: it reads where
EllesmereUI puts the element (a hidden stand-in under the old key, `ReapplyOwnAnchor`, two equal readings), writes
TwichUI's own record and turns the option off. It waits out combat; with EllesmereUI installed but not loaded the profile
stays pending; without it the saved place already shows. The old record is kept in `ui.euiMove` in the profile.
EllesmereUI's saved data, its anchor links included, is never read or written.

## Hiding a mover

Shift+right-click a mover, or press **Hide** in the inspector, to get it out of the way of what is under it. Only for
the session: nothing in the draft or saved settings changes. The eye in Elements, or **Show hidden**, brings it back.
