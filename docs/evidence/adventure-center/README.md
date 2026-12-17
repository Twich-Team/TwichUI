# Adventure Center: simulated captures

**Simulated, not the real client.** Every image comes from `wow-ui-sim` v0.1.37, run as
`SIMLAB_ASSETS=0 bash tools/simlab/run.sh adventure` on 2026-12-10. The simulator's Blizzard UI is Forever
1.60.1.70532 (wow-ui-source `ca8368f2`). Game assets were off, so item icons are flat squares, some atlas icons
(the wishlist star, rating stars) are missing, and every font is drawn in Friz Quadrata.

All data is synthetic: the instance, roster, kills, loot, bank reading and Group Finder listings. Item names are
answered by the scenario (`tools/simlab/scenarios/adventure.lua`). The bank reading is 5 days old on purpose, so it
shows as stale.

The images are **structural**. They show layout, states and wording. They don't prove colours, fonts or text wrapping
in the client, and they don't cover combat lockdown, `/reload` persistence or Forever's real events.

| Image | Shows |
|---|---|
| `adventure-center-scale-side-by-side.png` | The Journal at scale 1.0 (1626×968) and at 0.72 (1280×800): the same window, nothing clipped. |
| `adventure-center-tabs.png` | Overview, Group Finder (embedded, wishlist badge "1" and private rating "4/5" on listings), Journal, Loot Index, Readiness (stale bank, withdraw and acquire), Player Journal. |
| `adventure-center-tracker-summary.png` | The run tracker after two kills (struck through and checked; the optional boss dimmed), and the run summary card above the window. |

All ten poses passed (`overview finder journal loot readiness players tracker summary small disabled`), with 16 to 32
handler and state checks each. The `disabled` pose checks that turning the feature off leaves no listeners and
reopens the standalone Group Finder.

## Overhaul captures (2026-12-11)

Same simulator, run as `SIMLAB_ASSETS=0 bash tools/simlab/run.sh adventure` after the overhaul
([adventure-center-overhaul.md](../../adventure-center-overhaul.md)). TwichUI's own media (banners, registry icons)
loads; game item icons and map tiles do not, so items are flat squares and the Map tab shows its layout only. All data
is synthetic; the `fresh` pose is a level 20 Tauren Druid with no saved data.

| Image | Shows |
|---|---|
| `overhaul-pages.png` | Every page: Overview for a new character and with a run, Group Finder, Adventure Journal (overview, bosses, map), Loot Index (default and with a boss-filter chip), Readiness, Player Journal, Run History, Progression, Reputation. |
| `overhaul-before-after.png` | Overview, Group Finder, Journal, Loot Index, Readiness and Player Journal before (left, 2026-12-10 captures) and after (right). The window grew from 1040 to 1240 wide, so the earlier captures show more background. |
| `overhaul-small-tracker.png` | The window at 1280×800 and scale 0.72, and the run tracker with its progress bar. |

All 17 poses passed (`fresh overview finder journal bosses map loot lootboss readiness players history progression
reputation tracker summary small disabled`, 10 to 32 checks each), and so did the Group Finder's 7 poses (77 to 80 checks each).
