# TwichUI — Claude Code entry point

TwichUI is a native WoW: Forever addon (Lua 5.1). Start with [AGENTS.md](AGENTS.md), [shared engineering rules](docs/engineering-rules.md) and the relevant [feature rules](docs/dev-rules.md). The active V2.5 development branch is `feat/settings-center`.

## Start every V2.5 continuation here

- [Current Settings Center handoff](docs/settings-center-handoff.md) — current checkpoint, owner approval, architectural decisions, known gaps, exact next batch and cloud/local workflow.
- [Coverage matrix](docs/settings-experience-coverage.md) and [settings capabilities](docs/settings-capabilities.md) — stable routes, existing capabilities, legacy dependencies and verification status. Confirm actual registrations in `TwichUI_Settings/Kit.lua`, `pages/` and `.toc` files.
- [Foresight quality benchmark](docs/foresight-gate1.md) and [Experience Reset reference poses](docs/design-system/v2.5-experience-reset/START-HERE.md). Read the appropriate PNG reference boards, visual contract and interaction guide before designing a workspace.
- [Owner-supplied design reference index](docs/design-system/reference-packages/README.md), [approved Quiet Forged shared APIs](docs/design-system/shared-api.md), [complete Road to V3](docs/road-to-v3.md) and [living product roadmap](docs/product-roadmap.md). Historical prompts are specifications of their respective stages; follow the current handoff and owner task for scope.

## Development contract

- Deliver premium, intuitive product experiences with the approved Warcraft identity. Design from the player's workflow. Use meaningful visual choices, excellent defaults, direct manipulation, previews with click-to-configure, discoverable actions and clear navigation. Preserve full capability, including sophisticated rule, collection and layout editors, nested logic, drag-and-drop, undo/redo where supported, and accessible alternatives.
- Use canonical shared design factories, media, theme bindings, semantic states and animation lifecycle. Prefer shared fixes over feature-specific duplicates. Preserve profile integrity, data scopes, secure actions, custom appearance and existing gameplay behavior. Keep samples isolated and cancel hidden work. Future V3 modules remain roadmap items until explicitly selected.
- Use economical models/subagents for genuinely independent bounded work. Reserve stronger reasoning for architecture, data integrity, compatibility, security and difficult debugging. Avoid duplicated scans and unnecessary restarts.
- During rapid visual development, run changed-file loading/syntax and narrowly relevant direct checks, with essential persistence/protected-action safeguards. No routine full Lua/regression suite, simulator sweep or manually triggered CI before visual approval. Maintain appropriate regression coverage and defer comprehensive qualification to approved integration and release gates. Passing diagnostics never establish visual approval.
- Work in coordinated feature batches and review consolidated native evidence. Owner checkpoints should be concise: progress, issues, required owner involvement and next goal. Maintain the handoff and coverage matrix at checkpoints.
- The owner runs native tests on local Forever; cloud runs cannot establish real client rendering, pointer behavior, hardware performance or gameplay. Keep native screenshots, synthetic native fixtures, automated logic checks and guided actual gameplay distinct. Use the existing Test Lab and packaging workflow. Keep gameplay SavedVariables, personal evidence and local logs out of Git.

## Cloud checkpoint workflow

Follow the handoff's remote/local steps. Develop and commit within `feat/settings-center`, push intentional owner-authorized implementation checkpoints normally to `origin`, and report the exact verified remote SHA. Do not merge, force push, tag, publish or expand into another batch without owner direction. Use the tracked assets and docs; the cloud checkout lacks the owner's WSL game installation and private evidence. Ask the owner to synchronize and deploy through `tools/deploy.sh` when ready for native review. The established [test and live-client workflow](docs/testing.md#live-client-review) applies at the appropriate milestone.

## Design Studio first (standing owner rule)

Every interface, in settings and in gameplay, uses the Design Studio's assets, styles and components first: the factories in `!!!TwichUI/design` and the tokens behind them (color roles, typography roles, sizes), as the Design Studio draws them, with their own states. Do not add local borders, outlines, fills, color values or font sizes, or rebuild a component from its art. Where no component exists, say so to the owner instead of inventing one. Player-chosen colors and textures and game data colors (item quality, coins) stay. Compare new work with the Design Studio's samples at full size before reporting it. See [shared APIs](docs/design-system/shared-api.md).

## Production assets

Only artwork actively used by supported production features is distributed. Follow [asset rules](docs/asset-rules.md): production art lives in the addon folders' `media/`, source art in `assets/`, superseded art in `assets/archive/`, references in `docs/`. Run `python3 tools/asset_audit.py --check` after changing art.
