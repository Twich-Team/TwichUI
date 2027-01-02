# Wayfarer: transport countdowns

Boats, zeppelins, airships and the Deeprun Tram in the adaptive centerpiece. First build; **nothing here has been
tried in the game yet**.

## Pieces (`!!!TwichUI/wayfarer/`)

| File | Job |
| --- | --- |
| `Schedule.lua` | Pure arithmetic: loop position, confidence, matching a departure path |
| `Routes.lua` | Generated route table (`tools/make_wayfarer_routes.lua`) |
| `Provider.lua` | Optional, checked reading of Voyager: Forever's public API |
| `Service.lua` | Samples position once a second, recognises rides, saves sightings per realm (`TwichUIDB.wayfarer`), answers `W.Listen` / `W.State` |

Presentation is the `transport` context in `databars/Adaptive.lua`. It ranks below encounter, raid and dungeon, and above
city and open world. Settings are on the adaptive centerpiece in the Data Bar designer.

## How timing is learned

- **Riding:** being carried without walking, along a route's departure path, fixes that route's whole loop. Arrival
  corrects it.
- **Dockmaster calls** (Zephras Isle and Dalaran, English client, skipped if the text is secret).
- **Voyager: Forever**, if installed.

Nothing is broadcast. Sightings age from exact, to `~` estimates, to "Timing unknown" (never past 12 hours). A new
sighting that contradicts a still-good one is read as a server restart and clears the realm's other sightings.

## Research and licences

| Add-on | Licence | Used |
| --- | --- | --- |
| NauticusClassicResurrected | MIT | Dock positions, timings, periods, departure paths; NPC names. Notice in `licenses/` |
| Voyager: Forever | GPL-3.0 | Public API only |
| Azeroth Tripview | GPL-3.0 | Nothing. Claims login-time estimates from a fixed server-clock loop (about 10 s) |
| Krabs Transit Times | GPL-3.0 | Nothing. Learns from rides, calls and peers; reads Voyager and Nauticus |
| DockWatch | MIT | Nothing. Player-learned, shares over hidden channels |
| ForeverTransport | All rights reserved | Nothing |

The last four were read from their CurseForge descriptions only.

## Not done

- No countdown before a first ride (or Voyager), and again after a server restart. A login-time baseline was left out:
  a countdown needs a fixed point in each loop, and no licence-compatible source gives one. Sighting phases are logged
  in `TwichUIDB.wayfarerLog`. If a route's phase (the fourth column) matches before and after a server restart, loops
  are tied to the server clock and a baseline can be built from our own measurements.
- No progress art aboard, no manual route choice, no Rule Studio condition, no cross-player sync, no layer detection.
- No offline test file yet, no live evidence, no Performance Observatory capture. Offline timing of one tick with one
  listener: about 12 µs near a dock, 2 µs far from one.
