# TwichUI: agent entry point

The one starting point for Claude Code and Codex. TwichUI is a **WoW: Forever** addon (Lua 5.1) growing, along the
[Road to V3](docs/road-to-v3.md), into a premium, modular, standalone interface suite with the Quiet Forged identity.
The core folder is `!!!TwichUI/`; single-quote it in shell commands. Source and `.toc` manifests say what exists. A
roadmap or a handoff is not permission to build anything.

## Work loop

1. Read the task and its acceptance criteria.
2. Open only the subsystem it touches, found through [architecture](docs/architecture.md). Do not rescan the repository
   or reread what you already read.
3. Reuse existing contracts, components, assets and test fixtures: [what to copy](docs/recipes/README.md).
4. Make the smallest complete change that meets the criteria. No unrelated refactors, extra features, planning documents
   or new frameworks.
5. Verify at the tier below. Do not repeat a run when nothing changed.
6. Report in a few lines what changed, what was verified and how, and what is unverified. Then stop.

## Verification

| When | Run |
| --- | --- |
| While editing | `python3 tools/guardrails.py --base HEAD` ([rules](docs/guardrails.md)) |
| Behaviour change, ready for review | `python3 tools/guardrails.py --base HEAD --test`, or `./tests/run.sh development <group>` |
| Feature complete | `./tests/run.sh feature <group>` |
| Crosses subsystems | `./tests/run.sh integration <group> --with-group <other>` |
| Release, or saved data, global start-up, shared infrastructure | `./tests/run.sh full` ([details](docs/testing.md)) |

- Find the group with `./tests/run.sh --recommend '<path>'`.
- While the owner is still judging how something looks, stop at the first row. Regression tests and the higher tiers
  follow their approval.
- Every feature and bug fix has a regression test before it merges. Never weaken an assertion to pass.
- Simulator runs and screenshot sweeps only when the change needs them; never for a minor fix.
- On failure, reproduce with the smallest case, state a hypothesis, rerun only that.
- Label evidence: offline, simulator, native screenshot, or played in game. Only the owner approves appearance.

## Standing rules

- **Product quality:** design from the player's workflow: excellent defaults, visual choices, direct manipulation, previews,
  discoverable actions. Keep the full capability of rule, collection and layout editors.

- **Design Studio first.** Every interface, settings and gameplay, uses the factories in `!!!TwichUI/design` and their
  tokens, with their own states. No local borders, fills, color values or font sizes, and no look-alike parts. Where no
  component exists, tell the owner. Player-chosen and game data colors stay. Compare with the Design Studio samples at
  full size. ([shared APIs](docs/design-system/shared-api.md))
- **Safety:** no protected actions from timers or events; respect combat lockdown; never assume a value is readable
  ([Forever API](docs/forever-api.md)); never run received text as Lua.
- **Player data:** preserve profiles and saved data; never edit gameplay SavedVariables; keep personal evidence and logs
  out of Git.
- **Art:** only art a shipped feature uses goes in an addon folder, sized to how it is drawn, with originals outside
  ([asset rules](docs/asset-rules.md)).
- **Owner gates:** no merge, tag, release, publish, force push or deploy to the owner's game without their say so.
  Commit and push only when the task calls for it.

## Read when the task needs it

| Topic | Document |
| --- | --- |
| Project map, safety, persistence, scope | [engineering rules](docs/engineering-rules.md) |
| Settings, visuals, one feature's principles | the matching section of [feature rules](docs/dev-rules.md) |
| WoW API, secret values, combat | [Forever API](docs/forever-api.md) |
| Components, pickers, lifecycle, sharing, tests to copy | [recipes](docs/recipes/README.md) |
| Test tiers, groups, live review | [testing](docs/testing.md) |
| Native capture evidence, packaged automatically on the owner's drive | [evidence watcher](docs/evidence-watcher.md) |
| Releases | [RELEASING.md](RELEASING.md) |
| Branches and PRs | [git workflow](docs/git-workflow.md) |

## Context, models and handoffs

- Use the cheapest capable model and effort. Premium models for architecture, combat restrictions, security, data
  integrity and stubborn bugs.
- Delegate only independent work that saves real time, with one owner per file. No duplicate scans.
- Leave a handoff only when work continues elsewhere: decisions, files changed, tests run, what remains. Put it where
  the task already lives (PR or feature doc), not in a new planning file.
