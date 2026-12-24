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
what was hidden. It stores no names or GUIDs.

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
- Echoes of Faith with a hidden party member identity (see below).

## Found while building

- Echoes of Faith could report the recipient as gone when another group member's identity was hidden. Fixed in
  `echoes/Tracker.lua`.
- With the target's name hidden, Echoes assumes the prayer went to your target or yourself. Existing tests show this
  is deliberate, so it is unchanged.
