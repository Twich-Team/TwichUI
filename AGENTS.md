# TwichUI agent entry point

TwichUI targets **WoW: Forever, Lua 5.1**. The core folder is `!!!TwichUI/`;
single-quote it in shell commands. Start with the task, not a historical milestone.

## Efficient AI development

- Use the lowest-cost capable model and appropriate reasoning effort. Reserve premium models and high reasoning for complex architecture, data integrity, security, compatibility, and difficult debugging.
- Delegate routine implementation, styling, asset integration, documentation, and focused verification to less expensive models. Spawn subagents only when parallel work provides a meaningful benefit.
- Avoid duplicated research, repository scans, and unnecessary agent restarts. Reuse established architecture, documentation, and prior findings.
- Run focused tests relevant to changed code during development; reserve full regression testing for PR integration, main, and release qualification.
- Prioritize straightforward implementation and preserve correctness and data integrity even when conserving usage.

- Optimize for a responsive, premium, cohesive player experience and maintainable code; reuse existing primitives instead of inventing frameworks.
- Read only relevant source, contracts, and documentation sections. Avoid broad scans and planning artifacts for routine changes.
- Run the smallest useful tests while iterating; expand to affected feature/integration coverage at checkpoints and the documented full gate for release or high-risk changes.
- Every feature and bug fix includes an appropriate regression test. Cover the behavior, safety boundary or failure that changed. Do not weaken assertions to pass.
- Extend the development-only TwichUI Test Lab for new UI functionality. Reuse its addon-owned navigation, native screenshots, layout checks and Lua diagnostics. Substantial visual changes require actual Forever before-and-after captures.
- Use supported Forever addon APIs exclusively for live testing. The owner starts the in-game sweep and supplies only necessary protected, gameplay or subjective input. Keep Test Lab and evidence tooling out of production releases.
- Use the [development verification and review workflow](docs/testing.md#live-client-review) to run the affected suites, collect screenshots and diagnostic results, and build a local ZIP for independent review. Record offline, simulator, live-client and manual gameplay verification separately. If a genuine dependency prevents a live check, record it as pending.
- Measure plausible performance risks with representative bounded inputs. Do not create testing infrastructure or run long benchmarks unless justified by the change.
- Review the diff, report verification and limitations concisely, and stop when acceptance criteria are met.

1. Read [shared engineering rules](docs/engineering-rules.md), then only the relevant
   sections of [feature rules](docs/dev-rules.md). These are the shared policy authorities.
2. Use [architecture and ownership](docs/architecture.md) to locate source, manifests,
   settings and contracts. Source and `.toc` manifests establish what exists.
3. Use [test selection](docs/testing.md#source-to-test-guidance) and preview the plan
   before choosing coverage. Shared or unknown changes require broader review.
4. Follow [release engineering](RELEASING.md) for candidate/promotion work.

Edit the repository, preserve user data and unrelated changes, and respect combat,
experimental and publication protections. Commit/push only when requested; never use
destructive cleanup. Keep changes within the task and label verification honestly.
[Current status](STATUS_AND_BACKLOG.md) is context, not authorization for more work.
[Product roadmap and idea bank](docs/product-roadmap.md) is optional planning context
for prioritization only; read it when needed, never treat its ideas as assigned work.
For an **explicitly owner-authorized autonomous batch only**, use
[Autonomous-Ready tasks](docs/autonomous-ready-tasks.md); Ready is eligibility,
not standing permission to implement or merge.

Development follows [protected main and short-lived PR branches](docs/git-workflow.md). Workshop and release/v1.3 are preserved historical branches, not new work targets.

For V2.5 Settings Center work, read the [current development handoff](docs/settings-center-handoff.md) for the latest feature scope, shared component patterns, reference boards and remaining acceptance checks.

## V2.5 Settings Center visual development and cloud checkpoints

The [current handoff](docs/settings-center-handoff.md) is the continuation authority for the active feature branch. Premium, intuitive product design is mandatory: purpose-built workspaces, meaningful defaults and visual choices, direct manipulation, discovery, responsive previews and ease of customization. Preserve complex existing interactions and all configuration capabilities, including rule and layout editors. Use shared Quiet Forged styling/interaction factories and profile-safe controllers; avoid legacy-form transplantation and parallel renderers. Keep hidden runtime work bounded.

The owner's rapid visual-development direction permits narrowly scoped loading, syntax and changed-behavior checks, plus essential data/protected-action safeguards. Defer full regression, simulator and CI qualification until visual approval and the integration/release gate; maintain appropriate regression coverage. Continue in coordinated feature batches, never infer visual approval from successful diagnostics, and keep owner checkpoints brief (progress, issues, required owner involvement, next goal). For owner-authorized cloud implementation checkpoints on `feat/settings-center`, use ordinary commits and pushes, verify the remote SHA and update the handoff. Local deployment and native captures remain owner-directed. No merge, force push, tag or publication without distinct authorization.

## Design Studio first (standing owner rule)

Every interface, in settings and in gameplay, uses the Design Studio's assets, styles and components first: the factories in `!!!TwichUI/design` and the tokens behind them (color roles, typography roles, sizes), as the Design Studio draws them, with their own states. Do not add local borders, outlines, fills, color values or font sizes, or rebuild a component from its art. Where no component exists, say so to the owner instead of inventing one. Player-chosen colors and textures and game data colors (item quality, coins) stay. Compare new work with the Design Studio's samples at full size before reporting it. See [shared APIs](docs/design-system/shared-api.md).

## Production assets

Only artwork actively used by supported production features is distributed. Follow [asset rules](docs/asset-rules.md): production art lives in the addon folders' `media/`, source art in `assets/`, superseded art in `assets/archive/`, references in `docs/`. Run `python3 tools/asset_audit.py --check` after changing art.
