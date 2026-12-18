# Adventure Center simulator captures

Captured December 12, 2026 with the real addon UI running in wow-ui-sim v0.1.37. The rendered addon used installed Forever 1.60.1.71346 textures and the simulator's 1.60.1.70532 Lua environment. Characters, lists, party members, inventory and runs are deterministic fixtures. Production addon fonts, actual map and listing availability, combat restrictions and persistence in the live client remain outside this evidence.

- [Previous build and current build](before-and-after.png) pairs captures with the baseline at `6d77f8a2`. The baseline was captured without the installed game assets.
- [Fresh and populated comparison](fresh-and-populated.png) pairs the nine current pages with the two fixtures at the same logical window size.
- [First-run broker](captures/fresh-broker.webp) previews the registered shield at 16, 24 and 32 pixels below Readiness. The fixture checks registration, tooltip and both click states.
- [Runtime tracker](captures/tracker.webp), [paused run summary](captures/summary.webp) and [completed run summary](captures/complete-summary.webp) show the in-adventure and review flows.
- [Small Journal](captures/small.webp) and [small Overview](captures/small-overview.webp) show the 1280×800 viewport at 0.72 scale.

| Page | Fresh level 14 Tauren Druid | Populated adventurer |
|---|---|---|
| Overview | [No records](captures/fresh.webp), [active dungeon quests](captures/fresh-quests.webp), [fresh at level 60](captures/fresh-endgame.webp) | [Recorded partial and completed runs](captures/overview.webp) |
| Group Finder | [Before search](captures/fresh-finder.webp), [mixed level search](captures/fresh-finder-levels.webp) | [Groups](captures/finder.webp), [recruitment](captures/recruit.webp) |
| Adventure Journal | [Ragefire Chasm](captures/fresh-journal.webp), [Ragefire bosses](captures/fresh-bosses.webp) | [Blackrock Depths](captures/journal.webp), [boss detail](captures/bosses.webp), [quests](captures/journal-quests.webp), [map](captures/map.webp), [preparation](captures/journal-prep.webp), [history](captures/journal-history.webp) |
| Loot Index | [Nearby dungeon gear](captures/fresh-loot.webp) | [Raid reference](captures/loot.webp), [contextual item and encounter](captures/lootboss.webp) |
| Readiness | [Automatic leveling profile](captures/fresh-readiness.webp) | [Saved profile and stale bank](captures/readiness.webp) |
| Player Journal | [Empty journal](captures/fresh-players.webp) | [Rating, note and shared adventures](captures/players.webp) |
| Run History | [Empty history](captures/fresh-history.webp) | [Complete and partial records](captures/history.webp) |
| Progression | [Next steps and active quests](captures/fresh-progression.webp) | [Gear goal and faction lead](captures/progression.webp) |
| Reputation | [Known leveling standing](captures/fresh-reputation.webp) | [Known standing and curated beta rewards](captures/reputation.webp) |

Run the capture suite from the repository root with `SIMLAB_ASSETS=1 bash tools/simlab/run.sh adventure`. The suite covers the shared shell, route scopes, first use, native control handlers, markers, broker registration, synthetic reload and run transitions, and [the disabled fallback](captures/disabled.webp). Standalone Group Finder also passed its seven scenarios. Core, Adventure and Group Finder development checks passed 22 test modules in total.
