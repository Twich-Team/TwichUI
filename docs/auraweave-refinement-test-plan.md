# Auraweave refinement: test plan and staged results

## Evidence boundary

Baseline revision: `b87d13f35388ffa2ba3113ed2f19d47781326afb`.
The full owner request, repository rules, kit specifications and test matrix
were read; approved references 01–06 were visually inspected. The owner's
current screenshot remains missing. Initial native functionality is
owner-observed, not comprehensive gameplay qualification.

All results below distinguish unit fixtures, simulator structure and native
acceptance. Neither offline assertions nor simulated captures prove combat,
taint, native timing, real pointer/keyboard behavior, font/material rendering
or visual approval. No native aura values, text, visibility, fill geometry or
animation progress are read by the feature tests' addon-facing boundary.
Initializer-only `GetStatusBarTexture()` obtains a reference, not geometry.

## Baseline and final checkpoints

The clean baseline passed `./tests/run.sh development auraweave`: 12/12 test
files/modules, Lua and runner syntax, no simulator, 4.719 seconds. The settings
window, window-size and defaults contracts also passed. Original logs and
source identity are retained in the refinement evidence packet's
`baseline-tests/` directory.

After integration, the lead's round3 development checkpoint passed 17/17
modules plus 27 Lua syntax files. Its report is
`test-output/verification/development-auraweave-g04_sm45/report.json` in the
integration checkout. This is a focused checkpoint, not certification. The
lead owns the full cloud gate, final package identity and archive checks.

Latest targeted E unit checks include:

| Coverage | Passing evidence |
| --- | --- |
| Configuration and migration | Configuration 72; v1/v2 migration, validation and bounded history 500 checks |
| Profiles and transport | 130 checks, including real full SettingsClient Build/CleanEntry/Plan/Apply |
| Native safety | 235 checks; public inbound fixture only |
| Native motion/format/color | 125 checks; configuration and failure boundaries only |
| Appearance | 18,986 assertions, including geometry extremes, ARGB, locale/media fallback and independent text |
| Position | 65 checks; synthetic provider/mover geometry only |
| Preview | E checkpoint: 125 checks; lead final: 132 after seven explicit-zoom disclosure regressions. Covers held masters, color interpolation and allocation/resource bounds. |
| Effects and art | 551 synthetic effect checks; four Python asset tests |
| Capture selection | Two Python tests; bounded catalog, listing and invalid-input paths create no lab artifacts |

The lead owns the reconciled contract wiring test. B's actual Runner/Live
458-check suite covers the read-only 13-capture review, original negative
controls, interruption/cleanup, held profiles and scalar facts. Do not copy the
obsolete four-capture contract fixture over that integration work.

## Implemented safety and compatibility coverage

| Owner requirement | Regression boundary |
| --- | --- |
| Preserve the native foundation | Existing filters, current-target refresh, RemainingTime binder, inert native input, coalescing, combat deferral, login/world/disable/profile guards remain covered. Post-initializer native mutation and forbidden reads fail the fixture. |
| Safe configuration upgrade | Independently pinned complete v1 wire inventory migrates to v2; no-write reads, sparse inheritance, false/zero, unrelated stored keys, repeatability and future `C.VERSION + 1` holds are tested. |
| Import/history/profile protection | Strict bounded data-only imports, prepared-data revalidation, preview/cancel/apply, one-action undo, nested edits, history cap, redo invalidation and stale profile state are covered. Held export returns nil instead of serializing fallback defaults. |
| Complete typography and media | ARGB storage becomes numeric RGBA rendering. Independent text settings, crop/icon spacing, reverse fill, missing registered media and locale fallback use the shared appearance binder. |
| Honest optional native effects | Optional factory or duration-options failure preserves tracking. A rejected optional duration binder gets one bare retry; failure of that baseline remains fatal. Sticky/partial fallback summaries survive later successful prepared rows and are returned as allowlisted scalar copies. |
| Bounded native preparation | The fixture models batches of ten: two caps of twelve can prepare forty frames. This is an allocation bound, never visible or active aura count. |
| Conditional exact-ID exclusions | Bounded unique IDs, control-character/duplicate/range rejection, empty normalization, module wire/history/profile preservation and native candidate-map forwarding are tested. Matching remains conditional on native identity availability. |
| Existing mover lifecycle | Configured enabled-group sample counts, spacing and six-sample cap; staged drag/arrow/Shift-arrow, Enter/right-click save, Escape cancel, undo and held-profile refusal are covered. Provider frames remain untouched. |
| Studio integration | All nine contexts, aliases, keyboard alternatives, hidden-part recovery, explicit scope, hosted search, no duplicate outer rows and ordinary Notifications rows are checked. |

Whole-setup sharing intentionally retains the authoritative legacy scalar
inventory. Newly added Studio fields are classified LOCAL/module-only there;
normal profiles and the complete module export retain all advanced fields and
sparse overrides. Tests verify that incoming module-only fields cannot overwrite
recipient typography, position or exclusions while another shared group still
applies. The common 1,000-value cap was preserved. Inventory and budget figures
must come from the measured schema; do not infer counts from schema size.

The expanded asset audit protects 28 byte-original kit files and 56 derived
fills. It checks exact inventory, original hashes, independently pinned derived
inventory, manifest source hashes, paths/case, payloads, alpha, neutral fills,
orientation and actual dimensions, including 64×64 glint and 2048×128 flipbooks.
The derived inventory digest is
`99c33f5f8cf292136408ec54364e0bca15a5cb838f6d8be48d744be38d54b8bb`.
It is not a packaged-candidate hash or a native loader test.

## Capture catalog and latest isolated passes

The default catalog has 29 orthogonal poses, covering Home, all four pages,
nine inspector contexts, four presets, helpful/harmful scopes, three motion
modes, both reduced-motion paths, sample lifecycle, reviewed module transport
and representative sizes. Existing four-page shorthand remains supported.

| Pose | Settings size | Purpose |
| --- | --- | --- |
| Standard Design contexts | 1280×900 | Canvas and beside-preview inspector, selected scope and keyboard alternatives |
| `narrow-fill` | 936×660 | Standard-height narrow editor |
| `narrow-duration` | 936×580 | Reduced-height search, actual control containment and unchanged outer scroll on ordinary selection |
| `narrow-position` | 936×660 | Corrected narrow target-relative placement page |
| `transport` | 1280×900 | Copy export, review, explicit apply, one undo, then imported-style review |

Sizes use the shell's saved-size/Fit path, not direct SetSize with stale content
width. The scenario asserts actual height, responsive host width and inspector
placement. Search compares the real control's bounds against both viewports,
composing ordinary addon-owned scroll offsets. Reduced-height search targets
the duration dropdown that fits that viewport; wide search covers the larger
compound font gallery. A shown flag alone is insufficient. Ordinary component
selection must leave outer scrolling unchanged.

Latest isolated E simulator evidence is in
`test-output/simlab/artifacts/auraweave-LWnTKMPD/`: narrow Duration passed 43
checks, narrow Position 15 and wide Design search 43. Reviewed transport passed
its earlier targeted checkpoint in `auraweave-N2aTkUn6/`; its text-change event
settles before Review, matching normal edit-then-click interaction. Earlier
failures remain retained rather than erased. The lead is collecting the full
29-pose integrated catalog and independent visual review.

Run targeted captures with
`bash tools/simlab/run.sh auraweave <selected poses>` after activating the
existing tool environment. The wrapper isolates state under the current
checkout's `test-output/simlab`; do not run another checkout's shared lab or
modify the simulator. Retain PNG/stdout/stderr, source identity and verdicts.

Compare captures with 03/04 for canvas/inspector hierarchy, 01/06 for compact ink
and readable foreground text, 02 for restrained composition and no residual
expiration effect, and 05 for placement. Earlier clipped labels and the Issue
report overlap were forwarded to Studio/integration owners; final visual
acceptance belongs to the corrected integrated captures and owner review.
The missing owner screenshot still blocks that particular before/after pair.

## Performance and lifecycle findings

The warmed unit stand-ins measured **0 bytes over 1,000 model steps** and
**314 bytes over 60 playback ticks**. GC was controlled only in the test;
geometry records and no-op methods in the local stand-ins are reused to avoid
manufacturing allocation. The assertions independently require stable sample
buffers, no new regions, no steady Snapshot/Layout/Apply calls, and at most
three decorative textures per preview row. These are Lua fixture measurements,
not native CPU, texture-memory or frame-time claims.

Settled Static and local/global reduced-motion playback performs zero
Effect Update/Stop/Apply calls; the synthetic countdown may still advance.
Hidden invalidation cannot restart work. Native Static/reduced/zero-intensity
and transparent settings create no decorative groups or texture lookups.
Native playback lifecycle remains engine-owned and requires client testing.

Use existing `auraweave.configure`, `auraweave.position` and `auraweave.preview`
scopes, native holder/group/listener/pending, preview-row and mover gauges, and
prepared motion counters. Gauges must count owned resources only, never aura
visibility, duration or fill geometry. The Test Lab review pauses simulated
playback, captures pages/inspectors and collects existing diagnostics.

For actual client comparison, use the existing Settings/Memory and lifecycle
presets with equivalent idle/off, maximum configured groups, all motion modes,
reduced motion, Studio playback and repeated open/close conditions. Compare
scope calls/CPU, supported MeasureCall allocation, retained gauges and per-addon
memory after warm-up. Keep candidate, workload, UI scale and duration comparable.
Rising heap alone is not a leak. Native animation cost is not fully attributed
by Lua scopes. Do not add aura polling, secret readback, arbitrary performance
thresholds or long synthetic benchmarks.

## Remaining acceptance and ownership

E's delivered files are the owned Auraweave tests, capture runner/scenario and
this report. Runtime, common TOC/Window/TwichConfig, shared fixture/default
snapshot and B Test Lab/contract files were read-only test dependencies and are
excluded from the handoff. No commits, pushes or PR operations were performed.
No generic full gate was run by this workstream.

Native-client qualification remains pending: no target/retarget/clear,
application/refresh/removal/expiry/stacks during combat, ownership and
pet/vehicle filtering, permanent/original-duration policy, caps/sorting,
conditional exclusions, EUI present/late/absent anchoring, all fill states and
directions, motion/reduced motion, combat edits and disable/profile/world
lifecycle, reload persistence, locale fonts/materials and owner visual approval.
Record exact candidate/client/EUI revisions, UI scale, context and outcomes.
A source-supported API or cloud fixture is never real-client-tested evidence.
