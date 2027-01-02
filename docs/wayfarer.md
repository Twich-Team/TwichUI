# Wayfarer: transport countdowns

Boats, zeppelins, airships and the Deeprun Tram in the adaptive centerpiece. First build; **nothing here has been
tried in the game yet**.

## Pieces (`!!!TwichUI/wayfarer/`)

| File | Job |
| --- | --- |
| `Schedule.lua` | Pure arithmetic: loop position, confidence, matching a departure path |
| `Routes.lua` | Generated route table (`tools/make_wayfarer_routes.lua`) |
| `Provider.lua` | Optional, checked reading of Voyager: Forever's public API |
| `Guild.lua` | Shares sightings under two hours old with the guild (prefix `TwichUIWay`) |
| `Voyager.lua` | Receive-only reader of Voyager users' guild and group timing messages |
| `Service.lua` | Samples position once a second, recognises rides, saves sightings per realm (`TwichUIDB.wayfarer`), answers `W.Listen` / `W.State` |

Presentation is the `transport` context in `databars/Adaptive.lua`. It ranks below encounter, raid and dungeon, and above
city and open world. Settings are on the adaptive centerpiece in the Data Bar designer.

## How timing is learned

- **Riding:** being carried without walking, along a route's departure path, fixes that route's whole loop. Arrival
  corrects it.
- **Dockmaster calls** (Zephras Isle and Dalaran, English client, skipped if the text is secret).
- **Voyager: Forever**, if installed.

- **Guildmates:** their rides and dockmaster calls, marked `~`. Sent only while a centerpiece shows transport, never
  in combat lockdown or where sharing is blocked. A report keeps its original age, never outranks a recent ride of your
  own (unless 10 minutes newer) and never counts as a server restart. Whether layers run different timings is unknown.
  Nothing goes on another add-on's channel.
- **Voyager users in guild, group or nearby:** their messages are read and never answered. A timing goes to the guild only when two
  players report it from two different riders' sightings, marked unconfirmed: it only fills a gap, is never passed on again
  or counted as agreement, and any ride replaces it. A nearby
  stranger's report only fills a gap. The reader is ours;
  it holds their route numbers, one loop offset and lap time per route, taken from their GPL-3.0 route data so that a
  message can be understood.

Sightings age from exact, to `~` estimates, to "Timing unknown" (never past 12 hours). A new
sighting that contradicts a still-good one is read as a server restart and clears the realm's other sightings.

## Research and licences

| Add-on | Licence | Used |
| --- | --- | --- |
| NauticusClassicResurrected | MIT | Dock positions, timings, periods, departure paths; NPC names. Notice in `licenses/` |
| Voyager: Forever | GPL-3.0 | Public API; message format and a few interface numbers. No code |
| Azeroth Tripview | GPL-3.0 | Nothing. Claims login-time estimates from a fixed server-clock loop (about 10 s) |
| Krabs Transit Times | GPL-3.0 | Nothing. Learns from rides, calls and peers; reads Voyager and Nauticus |
| DockWatch | MIT | Nothing. Player-learned, shares over hidden channels |
| ForeverTransport | All rights reserved | Nothing |

The last four were read from their CurseForge descriptions only.

## Lap times to check in game

The sources disagree on three routes, so TwichUI's countdowns there may drift and Voyager reports are not read:
Zephras Isle to Mulgore (347 s here, 320 s in Voyager), Zephras Isle to Dalaran (353 s, 359 s) and Undercity to
Grom'gol (335 s, 333 s). Timing one full lap with a stopwatch settles each.

## Not done

- No countdown before a first ride (or Voyager), and again after a server restart. A login-time baseline was left out:
  a countdown needs a fixed point in each loop, and no licence-compatible source gives one. Sighting phases are logged
  in `TwichUIDB.wayfarerLog`. If a route's phase (the fourth column) matches before and after a server restart, loops
  are tied to the server clock and a baseline can be built from our own measurements.
- No progress art aboard, no manual route choice, no Rule Studio condition, no layer detection.
- No offline test file yet, no live evidence, no Performance Observatory capture. Offline timing of one tick with one
  listener: about 12 µs near a dock, 2 µs far from one.

## Icons

Boat and zeppelin art is the owner's painted set (Jan 2), used by the countdown (Design Studio context glyphs, 32 and 64)
and by the map's dock markers (`map/Places.lua`, the 64). Originals:
`assets/originals/!!!TwichUI/media/design-v1/Gameplay/Databars/Supplemental/Glyphs/`.

## Map tooltips

Hovering a dock marker lists each ride that calls there and when it next arrives, or departs if docked (`MPL.Rides`,
`W.At`), counting down while hovered. Estimates carry `~`, second-hand times name their source, and a ride with no
usable timing says "Time not known". Not seen in game.
