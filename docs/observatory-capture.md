# Observatory capture schema (version 1)

What the Developer Lab's Performance Observatory saves, and what `tools/diagnostics_export.py` reads. Written by the game on
`/reload` or logout to `<client>/WTF/Account/<account>/SavedVariables/TwichUI_DeveloperLab.lua`.

`TwichUIDeveloperLabDB.observatory = { schema = 1, sessions = { <session>, ... } }`, newest last, at most 5.

## Session

| Field | Type | Meaning |
| --- | --- | --- |
| `schema` | number | 1 |
| `uid` | string | unique, `<unix>-<n>` |
| `name` | string | the player's name for the session |
| `mode` | string | `passive`, `diagnostic` or `deep` |
| `client` | table | `flavor` (`forever`, `retail`, `unknown`), `version`, `build`, `interface`, `project` |
| `twichui` | table | `version`, `release`, `build` (commit) |
| `startedAt`, `startedUnix` | string, number | local time and unix time of the start |
| `duration` | number | recorded seconds, pauses left out |
| `stopReason` | string | `manual`, `time-limit`, `storage-limit`, `logout` |
| `display` | table | `width`, `height`, `uiScale`, `maxFPS`, `maxFPSBk`, `vsync`, `graphicsQuality`; any may be absent |
| `addons` | list of strings | loaded addon folder names |
| `capture` | table | the `TwichUI_Diagnostics` capture record (`Session.lua`, `Finish`): `frames`, `timeline`, `ops`, `events`, `memory`, `errors`, `overhead`, `profiler`, `env`, `findings` |
| `timeline` | list | `{ t, cat, kind, detail }` context events, `t` in seconds from the start, at most 600 |
| `timelineDropped` | number | events that did not fit |
| `bookmarks` | list | see below, at most 30 |
| `pauses` | list | `{ from, to }` in seconds from the start |
| `eventCounts` | table | client event name to times seen, including the too-frequent ones the timeline leaves out |

## Bookmark

`{ id, t, unix, note, combat, context = { instance, difficulty, group }, before = <slice>, after = <slice>,
events = <timeline entries near it>, errors = <errors so far>, screenshot = boolean }`

A slice is the capture timeline's parallel arrays cut to a window: `{ n = 30, t = {...}, frames = {...}, dtSum = {...},
dtMax = {...}, core = {...}, work = {...}, heap = {...}, fps = {...}, combat = {...}, group = {...} }`, one entry per second.
`before` is up to the 30 seconds before the mark, `after` up to the 10 seconds following it.

Units: milliseconds for frame and work times, seconds for session times, kilobytes for memory. No character, player or
realm names and no GUIDs are stored.

## Probes

`TwichUIDeveloperLabDB.probes` (at most 8), from `/tui dev probe`: `client`, `at`, `combat`, `checked`, `missing`,
`badEvents`, `missingTemplates` (lists of names), `restrictions` (type name to boolean), `instance`
(`kind`, `difficulty`, `follower`).
