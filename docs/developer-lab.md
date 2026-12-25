# TwichUI Developer Lab (beta)

A development-only addon, `TwichUI_DeveloperLab`, that plays made-up (or recorded) game situations through TwichUI's
own feature logic and renderers, so most behaviour can be checked without playing. It loads only when you open it, is
left out of releases (`.pkgmeta`, `tools/release.py`) and writes only its own saved data.

A passing scenario shows what TwichUI does **with** a set of observations. It never proves that the game would send
those observations. Real combat, secret values and art still need the client.

## Use it in game

Copy `TwichUI_DeveloperLab/` next to the other TwichUI folders and restart the client. Out of combat:

| Command | What it does |
|---|---|
| `/tui dev` | open the Lab |
| `/tui dev run echoes.lifecycle` | open and play one scenario |
| `/tui dev record`, `/tui dev mark <what happened>`, `/tui dev stop` | record a real fight (opt-in) |
| `/tui dev inspect` | read what the client hides right now, also in combat |
| `/tui dev inspector`, `/tui dev health` | restrictions view; memory, CPU, Lua errors, blocked actions |
| `/tui dev evidence` | the report and JSON of the current run |

In the window: pick a scenario on the left, then Play, Step, Step back, change speed or drag the timeline. The right
side shows what the feature concluded and which checks passed. **Record** lists the last five recordings, to replay or
export as a fixture. A recording keeps classes, roles, your casts and effects on the group, deaths, encounters and
what was hidden. It stores no character, player or realm names and no GUIDs. Your casts keep the spell's name, cast or
channel time and usual cooldown, and an item use is marked with its item. In combat the game hides aura changes and
cooldown timing from addons: the recording keeps that a cooldown is running, and reads the auras and the time left as
soon as the game allows. The built-in **Real fight: Priest** scenario is such a recording.

Playing a recording shows the fight from your seat: the spell or item just used with its cast or channel bar, your
recent casts, your buffs on Auraweave's bars and the recorded cooldowns riding Timeflow with your own settings. The
**Timeflow** and **Buffs** buttons on the stage choose what is shown. **On my screen** also draws copies of Timeflow, your Auraweave
buff bars and, when the recording has them, Echoes of Faith and Healer Watch, marked as simulated, where yours sit (drag the Lab window aside to see it). It touches nothing of your own setup and
goes away with the window or when you enter combat. Health and mana appear only if the game let them be read while
recording. Recordings are named by class, length and pulls; the **Record** tab renames and deletes them.

**Your own recordings** are listed first. Point at one for an X to delete it, or right-click it to rename or delete; both ask
first. The "Real fight: Priest" example ships with the Lab and cannot be deleted.

**Collapse** (top right) shrinks the window to a small bar you can drag: restart, step, play or pause, speed, the timeline and the
feature buttons. For a recording it turns **On my screen** on. **Expand** returns to the same place in the replay; the bar's
position is remembered, and entering combat still stops it.

**Tests** runs the Test Lab's checks inside the game, in its own runner (not in combat): all of them, one group, one test or only
the failed ones. It loads `TwichUI_TestLab` without opening its window. Results are saved with the Lab's runs. Screenshot
captures and the checks that wait for you still run from `/tuilab`.

## First run in the game (about five minutes)

1. Copy the addon folders including `TwichUI_DeveloperLab/`, restart the client, and log in out of combat.
2. `/tui dev`. Choose **Jumps and last charge** and press **Play**. The group strip, tracker panel and art should
   follow the checks on the right, and every check should end in PASS.
3. Choose **Procs and ready cooldowns** and drag the timeline to about 13 s. Two buttons should glow and move.
4. Choose **Several cooldowns** (Timeflow) and **Low mana and drinking** (Healer Watch) and play each once.
5. Open **Evidence**, press **All scenarios**, then **Screenshot**.
6. Fight an ordinary mob or a dungeon pull with `/tui dev record` first. `/tui dev mark <what looked wrong>` when something
   does, `/tui dev stop` after, then **Record** and **Replay**.
7. In combat once, type `/tui dev inspect`, and afterwards open **Inspector**.

## Saved runs

Each finished run, and each **All scenarios** pass, is saved with its results, timings (logic, drawing, frames while
playing, memory in All scenarios only), errors, build and time. The last 30 are kept, without character or realm names. The game writes the
file on `/reload` or logout: `<game folder>/WTF/Account/<account>/SavedVariables/TwichUI_DeveloperLab.lua`, table
`TwichUIDeveloperLabDB.runs`. Read it with `lua5.1 tools/devlab/runs.lua <file>`.

## The brief, item by item

| Asked for | State |
|---|---|
| Separate load-on-demand addon, `/tui dev`, left out of releases, nothing running in normal play | done |
| Combat, aura, cooldown, proc and class-mechanic simulation | done for the features listed below |
| Group health, deaths, dungeon progress, boss phases | simulated and shown; deaths also run through the party death notice's own rule. Healer Watch has its own scenarios. Nothing consumes boss phases or dungeon progress yet |
| Play, pause, rewind, step, speed, live preview | done |
| Recording, replay, incident markers, exportable fixtures | done; one real fight recorded and replayed |
| Restriction inspector, performance, Lua errors, assertions, evidence and screenshot | done |
| Deterministic offline tests | done; they run with the full suite, which CI runs on pull requests to main and on main |
| One registry, clock and runner; live, simulation and replay sources | done |
| Consolidation | Test Lab runs the scenarios as a case; SimLab renders the window; Design Studio is unchanged |
| Settings Center and Canvas patterns | same components and materials, its own fitted and zoomable stage rather than the Canvas editor code |
| Action bars and unit frames | action bar glows done; TwichUI has no unit frames |

## Performance Observatory

The Observatory tab records performance while you play: see [observatory.md](observatory.md). `/tui dev probe` checks
which API names this client has.

## Offline

```
lua5.1 tools/devlab/run.lua                      # every scenario and fixture
lua5.1 tools/devlab/run.lua --client             # Echoes also through the real tracker on a fake client
lua5.1 tools/devlab/run.lua --export out echoes.hidden
./tests/run.sh development devlab                # the two Lab tests (also part of the full CI run)
bash tools/simlab/devlab.sh jump:scenarios:echoes.lifecycle:7     # picture of one view
```

To turn a recording into a regression test, run
`lua5.1 tools/devlab/import.lua <WTF/.../SavedVariables/TwichUI_DeveloperLab.lua> <name>`. It writes
`tests/fixtures/devlab/<name>-N.lua` with checks frozen to what the current code concludes. Read the file before
committing it: frozen behaviour is not automatically correct behaviour.

## What is real and what is stood in

| Feature | Real code used | Stood in |
|---|---|---|
| Echoes of Faith | `echoes/Model`, display, Dawnweaver art; with `--client`, the whole tracker | the game events |
| Timeflow | `R.TimeflowSample` and `R.TimeflowView` | the cooldowns |
| Healer Watch | `healer/Logic`, `healer/Display` | mana and chat |
| Action bar glows | `glows/Logic`, `glows/Draw`, shipped defaults | the observation |
| Auraweave | the filters, exclusions, limits and order it asks for (`auraweave/Native.lua`), bar appearance | the client's answer to them |
| Group and encounters | none (TwichUI has no feature that consumes it yet) | everything |

TwichUI has no unit frames of its own, so there is no unit frame scenario; the party strip is only a readout.

## How it fits the existing tools

Test Lab (`/tuilab`) stays the home of screenshot captures and feature proofs, SimLab draws the game UI offline,
Design Studio stays the design tool, and Diagnostics stays player-facing. The Lab adds what none had: one scenario
registry, one virtual clock and runner, and three sources for it (authored simulation, recording, replay).

Add a feature: an adapter in `adapters/` (`DL.Adapter`), scenarios in `scenarios/` (`DL.Scenario`), a stage in `ui/`
(`UI.Stage`), and list the files in the `.toc`. `core/`, `adapters/`, `scenarios/` and `record/` (except
`Session.lua`) must stay loadable without a client.

## Still to check in the game

- `/tui dev` opens, fits the screen, and pauses when combat starts.
- Each scenario looks right with real art: icons, action bar glow animation, Timeflow and Healer Watch bars (the
  cloud simulator cannot draw some animations or status bar fills).
- Recording during a real fight: casts with their targets, auras, and what is marked as hidden.
- Inspector values in combat; Health memory and CPU numbers.
- Echoes of Faith with a hidden party member identity or target name (see below).

## Found while building

- Echoes of Faith could report the recipient as gone when another group member's identity was hidden. Fixed in
  `echoes/Tracker.lua`.
- With the target's name hidden, Echoes used to assume your target or yourself. It now shows the recipient as
  unknown until the aura can be read.

## Tests that wait for you, and screenshot captures

The Tests tab also lists the guided groups. Running one hides the Lab until the run ends. Groups that are never run as a whole (load test style, manual probes) list every case, and you run them one at a time.

**Screenshot captures** (last entry in the group list) starts the same captures as the `/tuilab` commands. The report and evidence are written as before, so `tools/live_review.py` and `tools/package_design_review.py` need no change. `/reload` afterwards.

**Copy report** and **Copy failures** on the Tests tab select the last run as text (Ctrl+C), including a run started by a capture command.
