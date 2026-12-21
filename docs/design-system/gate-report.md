> The owner approved the Quiet Forged visual direction on December 20, 2026 and authorized the initial v2.4 Auction House and Reminders migration. The tables below retain earlier development evidence. Production interface acceptance, native performance comparison and release approval remain pending. See production-audit.md for current scope and the capture reliability investigation.

# Design System v1.0 — Phase I evidence and owner test

The subsequent [initial native-feedback refinement report](refinement-report.md) identifies the current development candidate. This report retains the original Phase I build and verification history.

**Disposition: Gate 0 audit delivered with native baseline pending. Gate I development candidate built and tested offline and in the simulator. Native acceptance and owner approval are pending.** Phase II (Auction House and Reminders) has not started.

- Branch `feat/style-engine`, base `be8ec1339acebdfd528fba6f617a7460087ac4bc`.
- Candidate is the uncommitted development working tree. Runtime tree SHA-256 `9ef924fcc167b38d5c3cd69b2444836ab0956a23d9e49e9702be73f904dfd49b` (ordered archive paths and per-file hashes).
- Local development archive `test-output/design-system/TwichUI-Design-Studio-dev-be8ec133.zip`, SHA-256 `ba2d70339ab8c27a0164af6bd80d11bc228174b132028c441e01c6dc3846e425`. Contains eight normal addon folders plus the existing development Test Lab. Archive CRC and byte-by-byte current runtime source correspondence checked. No release, push, commit or deployed client change was performed.
- [Architectural audit](audit.md), [canonical tokens](tokens.json), [artwork manifest](asset-manifest.json), [font provenance](font-provenance.json).

## Gate 0 — architecture and safety

| Acceptance item | Status | Evidence / limitation |
| --- | --- | --- |
| Read handoff, references, identify branch and SHA, production scope | PASS | Four reference images inspected; package SHA256SUMS passed. Audit identifies the clean base and implementation boundary. |
| Concrete responsibility and reuse audit | PASS | `audit.md` maps style, assets, fonts, components, layouts, profile persistence, motion, rules/events, diagnostics and feature call sites. |
| Active feature branch isolation | PASS | Local and remote-tracking Auraweave and Echoes refs examined, Timeflow absent. No active feature files changed. Exact dev command and new manifest entries are independently located from Auraweave edits. |
| Baseline appearance/profile and rollback | PENDING | Schema 2 and live/profile ownership mapped, clean base recorded. No native baseline screenshots, live saved-data export or CPU measurements taken. Owner baseline workflow below. |
| Forever API evidence | PENDING | Local Forever source `1.60.1.71542` and repository usage support the chosen UI APIs. Passive samples use synthetic state only. Actual client execution, error and blocked-action observations await the owner capture. |
| File-level plan and resolution matrix | PASS | Audit and pure layout tests; 1080p and representative ultrawide simulator construction. Native matrix below. |

## Gate I — assets, typography and shared factories

| Acceptance item | Status | Evidence / limitation |
| --- | --- | --- |
| Runtime asset and font import with notices | PASS | 49 TGAs, four static TTFs, two OFL notices, exact SHA-256 comparison with supplied files. Package checksum manifest passed; `fc-scan` reported all four fonts nonvariable with expected family and weight. Source art, previews and QA files excluded from runtime. Supplied fontTools/Node verifiers could not be rerun because the local environment lacks those dependencies; package checksums, independent hashes, TGA/TrueType headers and fontconfig checks ran. |
| Native fonts, bounds, glyphs and fallback | PENDING | Semantic roles use shared font probe and candidate registrations; CJK locales use the native locale font. Simulator substitutes fonts; owner must verify the four fonts and individual glyphs in game. |
| Central tokens and precedence | PASS | `DesignTokens`, `DesignTheme` use semantic aliases and default/global/feature/scratch precedence; validated numeric/color values and deterministic export tested. Candidate is opt-in. |
| Actual factory usage | PASS | Studio creates its native samples with `DesignComponents` and the explicit context. Existing Look motion runner reused. No feature copies or screenshot-as-UI. |
| Frame corners, rails, tile seam, alpha | PENDING | Eight raster parts and repeating material tested structurally; compact/wide/tall specimens and 128/256 logical material scale samples provided. Simulator screenshot reviewed; native orientation, seams, alpha and fractional scale pending. |
| Control states and width behavior | PENDING | Buttons, tabs, field focus/validation, dropdown, switch, checkbox, slider and data sorting implemented; mock and simulator cover factory state and popover lifecycle. Native pointer, keyboard focus, contrast, artwork joins and slider interactions pending. |
| Aged brass/material restraint and quality | PENDING | Actual supplied raster art rendered in simulator screenshots; compare in game against the supplied refined Auction House reference and design board. |
| Data density, scrolling, long/empty/error states | PENDING | Synthetic table sorts, filters, selects, scrolls with bounded rows, compact density and explicit states; long name detail. Native interaction, text clipping and scrollbar direction pending. |

## Gate I — studio and lifecycle

| Acceptance item | Status | Evidence / limitation |
| --- | --- | --- |
| Developer-only entry and lazy construction | PASS | Exact `/tui dev design` requires installed Test Lab (already excluded from release packaging). `/tuilab design` also works once loaded. Simulator confirms companion initially unloaded, one initial page; core candidate load creates zero frames in the unit test. |
| Eight interactive pages | PASS | Foundations, Containers, Controls, Data Display, Gameplay Samples, Motion, Layout Lab and Diagnostics constructed at both simulator resolutions. Native owner interaction pending. |
| Isolated scratch settings | PASS (synthetic) | Entire synthetic TwichUIDB deep-equal before/after candidate changes, comparisons, resets and reopen cycles. Actual client ordinary profile export comparison pending. No new production saved keys or schema changes. |
| Reuse and closed motion/events | PASS (simulator/unit) | Both final simulator runs reported 276 factory frames before and after reopening, zero active gallery animations and no display event subscriptions when closed. Frame counts omit the existing shared animation driver and template-generated children; no native addon-wide count or CPU inference. |
| Versioned delta export | PASS (simulator/unit) | Sorted scratch token paths, preset and schema; local viewport, scale, layout intent and feedback appended. Simulator opened export, checked schema text and closed it. Native clipboard interaction requires owner Ctrl+C. |

## Gate I — responsiveness, accessibility and reliability

| Acceptance item | Status | Evidence / limitation |
| --- | --- | --- |
| Single portable profile, responsive layout and offscreen constraints | PASS (logic) | `studio-portable-v1` uses centered and right-edge-relative intent with view-derived geometry. Pure tests at 1920×1080, 2560×1440, 3440×1440, 5120×1440 and larger effective scale. Controls reflow into two columns or stacked content, compact navigation remains accessible. Native clipping and scale validation pending. |
| Native 1080p and owner's ultrawide captures | PENDING | Neither resolution was captured in the real client. Simulator resolution evidence is listed below. |
| Readability, focus, selection, disabled and errors | PENDING | Real edit box Tab/Escape path, selection marker, invalid field indicator and checked/unchecked/disabled states available. Native font metrics, contrast and large-scale legibility pending. |
| Dark/bright/busy composite contrast | PENDING | Three backdrop samples and editable surface opacity provided. Native composited contrast and owner visual judgement pending. |
| Restrained interruptible motion and reduced motion | PENDING | Shared `Look.Motion` Fader, candidate reduced-motion toggle, transition timing sliders, immediate callbacks and scoped settling exercised in unit tests. Actual hover/press/toggle feel and native lifecycle pending. The existing account reduced-motion preference also applies. |
| Real client errors, taint and blocked actions | PENDING | Native Test Lab capture suite uses existing screenshot acknowledgement and blocked-action/error observers. No real client run performed. Both simulator runs loaded without Lua errors and completed their 20 checks. |
| No protected gameplay or bindings/settings changes | PASS (source/unit) | Ordinary unprotected native controls with synthetic data; no real spells, action slots, protected attributes, restricted combat data, gameplay events or bindings. The developer command refuses to load while in combat. Native blocked-action observations pending. |
| Baseline idle, visible and closed measurements | PENDING | Simulator frame reuse and zero active gallery animations/event subscriptions verified. Actual baseline and comparable open/closed CPU and memory measurements require the native client. The Diagnostic page samples native font and memory APIs only on explicit viewing/refresh; no recurring gallery idle work. |
| Ordinary feature regression and native appearance/profile baseline | PENDING | Core (15 checks including profiles and Auction House), Reminders (17), shared UI (10) and existing Test Lab regressions pass offline. The existing feature modules and profile persistence files have no changes. Native appearance/behavior and real saved profile equivalence pending. |

## Gate I — handoff

| Acceptance item | Status | Evidence / limitation |
| --- | --- | --- |
| Exact candidate, evidence, pending checks and rollback | PASS | Branch, base SHA, runtime fingerprint and local archive SHA above. Offline and simulator outputs below. Native evidence explicitly pending. |
| Owner access and feedback guide | PASS | Instructions below. |
| Owner approval of native gallery and style values | PENDING | Await explicit approval after native review. Phase II remains gated. |

## Automated observations

- Lua 5.1 parse checks on changed files and selected groups.
- `./tests/run.sh development shared-ui` — 10 passed, final `test-output/verification/development-shared-ui-4q5l03bd`.
- `./tests/run.sh development core` — 15 passed, `test-output/verification/development-core-xz3nyjkl`.
- `./tests/run.sh development reminders` — 17 passed, `test-output/verification/development-reminders-8ycbh403`.
- Existing `test_testlab.lua` and `test_testlab_window.lua` passed; Test Lab's strict API/saved-data safety scan passed. Early failures were addressed (test-runner success marker and wording caught by the Lab's literal API-name scan). New test covers runtime file headers, theme precedence, validation, scratch export, layout geometry, real factory construction in a recording mock, dropdown close, lazy entry and repeated reuse.
- Sandbox simulator with read-only game assets, source staged into a disposable addon root, no saved variables. The custom `design-studio.lua` fixture in `test-output/simlab/fixtures/` executed the direct command, all pages, candidate/reset/compare, close/reopen, dropdown and copy-dialog handler paths. The final run `test-output/simlab/artifacts/design-studio-nQ8VJQNT` completed 20/20 assertions at 1920×1080 and 20/20 at 3440×1440, with 276 factory frames stable on reopen. The prior simulator screenshot revealed clipped headings; fixed with explicit line bounds and two-column control reflow. One subsequent fixture attempt had a syntax error in the temporary harness; corrected and both final launches passed. Screenshots are simulator evidence, not native typography or visual approval. Full release certification was not run for this isolated milestone.

## Owner test guide

1. Before using the candidate, capture current Auction House and Reminders settings screenshots at 1080p and at your ultrawide if practical. Export the current named profile through the existing settings/sharing workflow for comparison. Use the existing Diagnostics (`/tui perf`) capture UI to record an idle baseline in a repeatable stationary scene for 60 seconds. Export the report.
2. Close the game and install the development archive into a development Forever AddOns installation. Retain your previous addon folders so you can roll back. Leave SavedVariables intact. Enable TwichUI and TwichUI Test Lab in the AddOns list. In game, outside combat, enter `/tui dev design`. Alternatively use the existing Test Lab broker entry followed by `/tuilab design`.
3. On **Foundations**, inspect all palette swatches, actual font roles and long language samples, material thumbnails/scale specimens and dark/bright/busy panels. Tune body ivory, material, opacity, font size and spacing at the bottom of the page. Compare toggles the canonical baseline while preserving the candidate delta. Reset page clears that page's token edits; Reset all restores canonical styling.
4. On **Containers**, select Compact, Wide and Tall and inspect four corners and rails, grain and close behavior. Check scrolling, tooltip and popover. On **Controls**, hover and press each action, change tab, click dropdown items, enter invalid/valid numeric text, Tab between fields, toggle/checkbox, and drag/wheel the slider. Compare against the supplied approved boards and the subdued Auction House reference.
5. On **Data Display**, filter and sort, select the deliberately long item name, scroll, switch density, and inspect empty/loading/error states. **Gameplay Samples** are passive. Inspect icons, resource tints, label readability, manual cooldown stepping and localized class accent. On **Motion**, rapidly interrupt transitions, vary timings, toggle reduced motion and close/reopen the gallery.
6. In **Layout Lab**, use the same `studio-portable-v1` intent across presets and custom effective scales. Then change the actual game resolution to 1920×1080 and repeat at normal and larger UI scale. Repeat on your actual ultrawide at its usual scale. Record the actual logical dimensions and scale from **Diagnostics**. Test a narrower logical viewport as available. Check that critical controls remain reachable, columns stack, and text stays readable.
7. For native evidence at each actual resolution, enter `/tuilab design capture` outside combat. The existing Lab runner captures 12 poses, checks bounds, records font/texture region counts and truncation candidates, and compares gallery frame reuse, active motion, display subscriptions, addon memory and blocked-action/error diagnostics. Let it finish. The screenshot files land in the normal Forever Screenshots directory. Reload/log out once to flush its separate development evidence report; use the existing Test Lab's report viewer or `tools/live_review.py` (suite `design-studio`, expected 12 captures). Also take screenshots of states requiring subjective or physical keyboard/mouse interaction. Repeat capture on ultrawide with the same candidate. Capture does not certify visual approval by itself.
8. Repeat the same 60-second Diagnostics baseline scenario on the candidate before opening the studio, with studio open, and after closing/reopening it repeatedly and then closing it. Record the supported CPU and memory outputs. Open Auction House and Reminders settings after testing and compare with the original screenshots and profile export. Confirm ordinary workflows and no new Lua errors/blocked actions.
9. For feedback, open the relevant gallery page, type a short comment in the bottom field, press **Export**, Ctrl+C, and share the pasted delta with the screenshot. Export includes schema/preset, deterministic token edits, layout profile, current page, logical/physical viewport, effective scale and comparison state. Scratch is session-only. No production profile is written. Please explicitly approve or identify changes to the native components and tokens before the two-surface pilot.

## Rollback

Close the game and restore your previous addon folders if you installed this local candidate. Leave gameplay SavedVariables in place. The base code/checkpoint above is the source rollback. There are no new core persisted settings or schema to reverse; the Test Lab's separate evidence save is development-only. The branch has not been committed or pushed. No feature migration, release or deployment occurred.
