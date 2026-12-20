# Echoes settings and placement evidence

These are **screenshot-reviewed, simulator-tested** views of addon-owned settings with synthetic data. They are not native-client visual acceptance. No game client or actual EllesmereUI installation is available on this Cloud computer. The simulator uses pinned Forever UI, no-game-assets mode and fallback fonts; wrapping, interaction, taint, gameplay CPU and real combat behavior remain owner checks.

| Capture | Pose | Echoes checks |
| --- | --- | --- |
| [Messenger corner](messenger-corner-wide.png) | Wide settings, On frame / Top right corner, zero offsets | 102 passed |
| [Messenger center](messenger-center-narrow.png) | Narrow settings, On frame / Center, zero offsets | 102 passed |
| [Dawnweaver](dawnweaver-wide.png) | Dawnweaver task, private authored portrait/crystal sample | 97 passed |

Each capture invocation also passed 22 Overview checks. The samples use made-up names and charge counts, update from the same configuration as live rendering, and do not enable tracking or read the group. The frames/controls were reviewed at normal screenshot scale; corners, offsets, center placement, readability and clipping behaved as expected. A user-selected overlay can cover healing text; placement and offsets let the owner choose a clear location. Existing outside placement remains the default.

Verification: `./tests/run.sh feature echoes-of-faith --profile cloud` passed **73 test modules**, Lua syntax for 224 files, simulator smoke and the focused settings scenario (119 structured checks including Overview). The explicit corner/center captures add their placement-pose checks. This includes existing Dawnweaver, settings contract, profile, shared-window and native tracker tests. Focused regressions include 77 pure-placement checks, 82 controller checks, 39 private-preview checks, 95 provider checks and 34 hostile table-payload checks.

The first integration attempt found two UI test issues: the conditional point control needed its On frame mode exercised, and reusing a navigation icon violated the unique-icon contract. The final code adds a dedicated registry entry reusing the shipped Priest badge, and tests both conditional control modes. The final regression assertions and feature selection pass. This is not full/release certification.

Native recheck still required: join Alterac Valley with settings closed and without casting, matching the owner's report. Unsafe external table reads were guarded, but the original screenshot has no stack identifying the exact originating path. No claim is made that the observed live error or older stale-aura issue has been resolved. See the [implementation and acceptance procedure](../../echoes-divine-messenger.md) and [source audit](../../echoes-divine-messenger-research.md).
