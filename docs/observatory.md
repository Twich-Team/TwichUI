# Performance Observatory: recording and exporting

The Observatory is part of the Developer Lab. It records nothing until you start it. TwichUI Diagnostics must be turned on.

## Record

Open `/tui dev` and pick the Observatory tab to choose a mode, name the session, start, pause, bookmark and turn bookmark
screenshots on or off. The same controls as commands:

| Command | What it does |
| --- | --- |
| `/tui dev obs start [mode] [name]` | Start a session. Without a mode, the last one chosen is used (at first, diagnostic). |
| `/tui dev obs pause`, `resume` | Leave time out of the recording. |
| `/tui dev obs mark [note]` | Bookmark the moment you noticed something. |
| `/tui dev obs note <text>` | Add or change the words on the latest bookmark. |
| `/tui dev obs key <KEY>` | Bind a bookmark key. With no key it is cleared. Not in combat. |
| `/tui dev obs status` | Say whether it is recording. |
| `/tui dev obs stop` | End the session. |
| `/tui dev probe` | Ask this client which names TwichUI uses exist. Run it on each client, and again in a dungeon fight. |

| Mode | For | Length limit | Cost |
| --- | --- | --- | --- |
| `passive` | Long sessions: frame times, memory, errors and context. No operation timing. | 120 minutes | Lowest. A memory read every minute causes a small hitch. |
| `diagnostic` | The default for a dungeon: adds module timings, event activity and the timeline. | 90 minutes | Low. A memory read every 30 seconds. |
| `deep` | A short look at one problem. Slow calls keep their call path. | 10 minutes | Affects what it measures. |

## Save and export

The game writes the data only on `/reload` or logout. A crash or a forced close loses it. The last five sessions are kept.
After stopping, `/reload`, then run this in the WSL checkout:

```
python3 tools/diagnostics_export.py
```

It takes the newest session from either client and writes a folder and a zip under `diagnostics-out/`.

- `--list` shows the sessions, and `--session <number or uid>` picks one.
- `--client forever` or `retail`, `--account`, `--wow-root` and `--file` narrow where it looks.
- `--baseline <earlier zip or folder>` adds a comparison. A flag means a change over 25%, not a pass or a fail.
  `--budgets file.json` sets other percentages (`default`, `frames`, `modules`, `memory`, `events`). Sessions that differ
  in client, build, resolution, mode or group size are reported as not comparable.
- `--no-screenshots` leaves pictures out.

Hand Claude the zip and say what you noticed. `START-HERE.md` inside says which file holds what. Account folder names are
replaced. Screenshots show whatever was on screen, and your own notes are copied as written, so look before you share.

## Reading the numbers

Average FPS and the worst frame are measured. The p50, p95 and p99 frame times are estimates from histogram buckets about
19% wide. The 1% low is an estimate from the same buckets. Module times are self times. Events near a long frame happened
at about the same time and are not shown to be its cause.

## Not measured

- Frame and texture creation counts. The game gives no count, and finding out would mean hooking the creation calls of all code.
- Other code's active `OnUpdate` handlers. There is no list of them, and walking every frame would distort the timing.
- Running animation counts. There is no client call that lists them.
- True allocation per operation outside focused traces. The client's measured figure needs a focused trace, which the
  Observatory does not run. The per-operation heap rise in `module-profiles.json` is only approximate, because garbage
  collection during a call hides part of it.
- Errors in other addons, and in TwichUI's timers and frame scripts. The game's error handler is not replaced.
