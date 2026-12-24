# Delivery, review and acceptance

## Coordinated development
Start from actual current git status/branch/history and active work. V2.4 style checkpoint was reported at 50e8e37d, but this is contextual, not an instruction to reset or checkout it. Preserve integrated profile fixes and active branches, don't merge unrelated unfinished work. Reuse repo docs/AGENTS.md and established deployment. Prefer one coordinated V2.5 branch/checkpoint, separate commits as warranted.

Phase A — audit and map the actual registry, settings pages, existing architecture, approved assets, migration/persistence guardrails, loading bug and layout tooling. Draft per-feature coverage matrix and identify stale renderer paths and safe fallback. Validate existing components/asset naming.
Phase B — implement real shared framework: canonical shell, navigation, registry adapters, routes, Home, Explore, global search, release discovery, reusable workspace/inspector/collection patterns, preview and media integration. Migrate representative modules. Design handoff boards are the reference; owner approves visual direction rather than each page sequentially.
Phase C — sweeping UX rebuild of every existing feature settings page in grouped batches, ensuring all legitimate settings are reachable. Legacy form reskin is NOT acceptance. Use shared patterns as appropriate, improve advanced disclosure, grouping, labels/state, purposeful visual selectors; fix broken paths and preserve controller behavior. Preserve old routes to new pages. Remove obsolete renderer only after parity. Prepare grouped native capture and review.
Phase D — focused refinement and safe cutover: respond to evidence, document performance, verify profile/sharing/recovery and existing behaviors with targeted tests; route default settings entry only after native approval and parity review. Keep V2.4 baseline/recovery until owner approval. Prepare PR/CI at appropriate integration boundary; not release from visual iteration.

Future scopes: provide contracts/registration points for preset composition, module ownership, Layout Studio and additional shareable scope; do not add disabled or fake navigation for them. Integrate existing genuine capabilities where safe. Do not claim v2.9 or V3 features shipped. Final V2.5 includes all current settings rebuilt, core discoverability and common configuration architecture; deeper new preset/ownership/gameplay module capability remains roadmap.

### Acceptance matrix (review status must distinguish automated vs native manual)
| Area | Representative evidence / required checks |
|---|---|
| Home | A purposeful landing view, working Customize/Explore/What's New, active profile, actual recent item or empty state, layout action supported or clear fallback |
| Sidebar | Priorities, expanded and selected states distinguishable, scrolling with many modules, long names, current destination and direct alias navigation |
| Explore | Category/filter/relevant status, card selection, preview, empty search, correct route, no fake future features |
| Search | Exact feature, prefix portrait vs incidental important, alias, exact setting, typo tolerance if implemented, no result, keyboard/escape, feature and setting icons/breadcrumbs, exact-page focus, no writes |
| What's New | unread badge and parent marker; actual release manifest, visit clears targeted mark, mark all as seen, persistence across reload; first-run prompt once only if implemented |
| Shared configuration | Major collection/inspector existing or validated dev specimen; medium preview and advanced disclosure; grouped small utilities; no disjointed divergent controls |
| Preview | Click target -> correct setting highlight; control-to-preview highlight; responsive fit/zoom/background; playing/paused/closed cleanup; document synthetic origin |
| Reminders/rule builder | collection with long text, condition tree available, scope/actual appearance consistent, chips/drag/reorder/menu, undo or existing transaction behavior, safe cancel |
| Profiles | populated and empty recovery fixtures; active/assigned/shared counts, scope confirmation, copy/recovery flow using real profile service in isolated fixture; no real writes |
| Global appearance | representative UI preview; override vs inherited; font/texture/sound previews, open color picker favorites/recents/palette, apply/cancel semantics, overlay z-order |
| Changed Settings | false positive fix; no write on navigation; compare defaults correctly |
| Sharing | real supported scopes with native UI transfer status and consent; isolate fixture if no second client. Explicitly document untested two-client interaction |
| Per-feature rebuild | complete inventory/coverage matrix, native image per major page and representative state; additional screenshots for meaningful unique details/overlays; no unexplained lost settings |
| Scaling | 3440×1440 native and physical 1920×1080 if available; layout clamps, preview placement, popup edges, long/localized strings. State what was simulated vs physical. |
| Performance | cold/warm open, navigate, search, high density previews, close; timing/listeners/cached frames status where observable; compare targeted measurements only |
| General safety | profile migration safeguards unchanged; no errors or blocked actions observed in evidence; capture cannot guarantee real combat behavior; actual protected feature tests deferred/required where relevant |

## Native screenshot review
Use existing developer-only collector and package script (resolve exact current commands from repo), not standalone tests per feature. Group captures by workspace and include full‐resolution originals, build/commit, revision and actual effective UI scale, manifest, errors and diagnostic report, explicit missing states. Open dropdowns, tooltip, color picker, search results, selected preview etc., with stable-client settling and correct data readiness; do not fake pointer input as native observed manual interaction. Include 1080 and ultrawide when test equipment available. Do not change real profiles or transact for capture. In evidence call out fixtures, redactions, actual capability and manual-only checks. Capture all current pages via batch rather than requiring owner to manually open every module. Screens captured from original client are the visual acceptance source.

## Tests and agent usage
Owner requests speed, efficient Codex use and focused testing. Use subagents where tasks genuinely partition: read-only inventory/architecture audit, independent workspace batches/asset verification, narrow QA. Choose lowest capable available model/appropriate reasoning, reserve higher effort for shared architecture, migration safety and API/security issues; avoid duplicate scans, overlapping writes, broad speculative research. Coordinate interface contracts before workers edit and integration owner resolves conflicts. No agent fan-out for routine work.
Run focused tests only for files/behavior touched (especially persistence, search ranking/routes, release seen-state, scope/preview cleanup, existing sharing validation); no broad simulator or all-module CI sweep every iteration. Full CI on PR/main integration and pre-release qualification. Do not modify test expectations to hide defects. Note failures, no fake pass claims. No approval/merge/release during initial refinement.

## Deploy locally
Use owner's WSL-only `tools/deploy.sh` after work is deployable; don't substitute uploading to public distribution. Verify installed revision/art paths and native packaging; do not overwrite SavedVariables. If unavailable in the current environment, report exact limitation and commands, do not claim deployment. Return reload/capture/package commands matching current repo, concise changed scopes and code/service mapping, grouped inventory status, observed performance and outstanding checks. No merge/tag/publish without owner approval.
