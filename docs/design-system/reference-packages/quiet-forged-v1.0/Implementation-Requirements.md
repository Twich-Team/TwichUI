# Implementation scope and architecture

## Project intent

This is foundation work for eventual all-in-one TwichUI. The project may already have theme, settings, layout, shared media, event, profile, animation, and rule infrastructure. **Do not assume it does not.** Audit the actual branch/repository first and map the current implementations to the proposed responsibilities. Extend or consolidate working systems instead of bolting on competing services.

### Explicit scope of the first branch

- Central styling registry (tokens, assets, fonts, component variations and states), reusing existing shared systems.
- Reusable native UI factories for gallery components; safe isolated developer-only Design Studio and initial layout laboratory.
- Real font and texture import using the supplied files and font licenses.
- Responsive layout/anchor model audit, proposed compatible profile strategy, gallery proof of adaptable windows and portable mock clusters.
- Existing rules/events/animations/profile audit, identify duplication and describe future migration; consolidate only safely necessary shared behavior for the gallery.
- Tests and native approval artifacts.

**Out of scope until approval:** replacing the visible settings or Auction House, altering existing settings or profiles, touching live gameplay behavior, changing current Auraweave or Echoes of Faith work without coordination, building all action bars/unit/raid frames, or creating a full new rules engine as speculative rewrite. Existing production visual behavior is invariant through phase I. New gameplay mock components in the gallery are passive visual samples, not protected-action implementations.

## Phase 0 — map current infrastructure

Document repository name/branch/SHA, addon TOC/runtime variants, settings frameworks, asset paths/types, theme registries and media registration, frame creation and component factories, event lifecycles, OnUpdate/timer use, animation helpers, state logic, profile database and migration versioning, anchors and effective scale handling, combat restrictions, and available tests/in-game verification paths. Locate concrete usages in Auction House, Reminders, Adventure Center, Auraweave, Echoes of Faith, and any existing future Timeflow code if present. Produce a concise file/function evidence table with reuse/replace/adapter decisions, duplication risks, ownership and compatibility. Identify cross-session conflicts; avoid editing modules active in parallel.

Take a baseline of existing profile data/schema, appearance screenshots at available resolutions, Lua errors, and idle/visible CPU/frames where instrumentation is supported. Never invent baselines or assume a check passed merely because source compiles.

## Shared responsibility map

These are responsibilities, not mandatory namespace names or new modules:

| Responsibility | Contract |
|---|---|
| Theme registry | One authoritative versioned set of semantic tokens, appearance presets and asset refs; override precedence default→theme→user global→feature-specific allowed overrides; no competing local token tables |
| Asset/media registry | Own paths and load/use assets on demand; integrate with existing shared media when available; verify missing assets and missing glyphs, degrade safely |
| Typography | Resolve semantic font/size/weight/outline settings; provide native fallback; respect locale and explicit existing overrides |
| Component factories | Common creation/update/lifecycle for windows, controls, data display; react to theme invalidation without recreating every frame; predictable states; no gallery-only forks |
| Layout engine/adapter | Portable logical anchor geometry, reflow and constraints; actual effective scale and viewport metrics; preserve previous position persistence until migration is gated |
| Animation helper | One supported mechanism for purposeful, cancelable, reduced-motion-aware transitions, stopping on hide; no duplicated per-feature update loops |
| Profile integration | Versioned defaults and migrations, no silent overwrite, no duplicate storage, clean export/import and old-profile fallback |
| Shared rules/events | Audit common conditions, validation, visibility/event handling and safe availability logic. Plan future typed reusable condition contracts, event-driven evaluation, unavailable/unknown semantics and combat deferral; specialized feature rules stay local |
| Developer diagnostics | Gallery state, native test controls, errors/measurement, screenshot evidence, owner approval feedback; no player-facing overhead when closed |

Prefer adapters to new duplicated subsystems where existing code works. Keep API boundaries stable and document ownership; no arbitrary refactors without proof of benefit. Shared changes should not change public defaults until explicit feature migration. Do not make external network requests from the addon or require backend services.

## Architecture and asset import

Map Theme/tokens.json into repository-native data structures (Lua, existing constants or generator); it is the package interchange specification, not a runtime JSON parser dependency. Asset paths should be centralized and resolve to actual textures. Use Artwork/Textures and Fonts plus notices; no external art fallback or vector substitute for the approved material pieces unless needed for an accessible fallback documented in the audit.

Support global aesthetic adjustments without duplicating per-feature values; theme updates should invalidate affected visible components once and use lazy application for hidden ones. Use event-driven rendering and frame reuse; idempotent creation, clear teardown, avoid repeated Show/Hide hook chains. Keep the production theme/default registration isolated until owner approval. A dev-mode theme preview must not write ordinary user profile state when opened, altered, reset, or closed.

## Safe Forever behavior

Inspect actual WoW Forever runtime/interface API and current source rather than assuming current retail behavior, and verify all proposed APIs in the client. Preserve combat restrictions and protected frame/action semantics. Do not read, compare, serialize or operate on restricted values in unsupported ways. Reconfiguration requiring secure attributes, protected positioning or visibility changes must be deferred or handled through supported secure paths, and never break existing combat operation. Handle unavailable APIs or data explicitly. Passive gallery samples must not execute real actions, alter bindings, affect combat, or subscribe to every gameplay event. Do not implement forbidden reconstructions of hidden data.

No feature migration should proceed if native diagnostics cannot validate basic rendering; record the limitation and ask for the specific owner client acceptance step. Do not claim a successful native test based only on offline mocks/compilation.

## Performance and maintainability

- No per-frame polling for static styling/layout; coalesce layout invalidation, avoid feedback loops, cache font and texture references rather than instantiating duplicates.
- Use only necessary visible animations; stop animations/timers/subscriptions on hide/unload, recycle reusable objects. No constant allocation during hover, idle or combat from styling.
- Texture assets lazy-loaded where practical, keep only needed assets in runtime release, use compact slices, apply stable state rather than recreate texture each update.
- Report native frame counts and CPU/memory measurements using supported tools; use repeatable scenario, unchanged baseline and same elapsed window. Compare closed gallery to baseline with no active gallery update/timer and no recurring frame allocations. Any material regression must be explained or fixed. Do not claim invented exact FPS.
- Preserve scrolling, keyboard controls, drag/drop, input focus, callbacks, auction actions, live data, settings binding, saved values, and performance. Visual code must not consume action data or change business logic.

## Staged delivery and rollback

Phase I: developer-only gallery and audit evidence, no live changes. A branch/demo build with rollback and owner instructions. Rich approves native gallery; track component feedback and export/revise tokens under version control.

Phase II: staged migrations of Auction House and Reminders only after explicit approval. Use shared components, preserve settings and behavior, validate manual flows and same-profile resolution adaptation. Owner approves both surfaces. Maintain existing fallback style branch/flag during trial; don't delete old paths prematurely.

Phase III: migrate more surfaces with an inventory, prioritize current feature interoperability, align Auraweave/Echoes of Faith with shared assets through owner-approved branch coordination. Introduce additional future interface modules separately, not as part of styling foundation. Profile migrations and centralized rules engine changes are separate reviewable tasks after documented audit.

Commit small, reviewable changes with test evidence. Report exact branch/commit, files, settings/profile migration implications, actual tests, unavailable checks, and rollback instructions. No commits to release or deployment solely to demonstrate gallery; respect repository workflow and owner authorization.
