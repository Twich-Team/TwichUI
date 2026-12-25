# TwichUI — Road to v3.0

**Working product roadmap · December 20, 2026**  
Current release: v2.3.0 · Target platform: WoW Forever

## 1. Product vision

TwichUI v3.0 is an independent, comprehensive UI platform for WoW Forever, capable of replacing a general-purpose UI suite such as EllesmereUI for the owner and friends. It is not a visual clone, a wholesale rewrite, or a bundle of unrelated addons. Preserve TwichUI's existing adventure, economy, reminders and utility features; integrate a complete gameplay interface into the same product.

**Design promise: excellent out of the box, deeply customizable when desired.** Quiet Forged is the default identity: premium, restrained, genuinely Warcraft-compatible, and consistent. Application windows use the approved illustrated and aged-brass treatment; gameplay uses quieter, compact dark-iron components; class-specific magic is reserved for features that benefit from it. Support global inheritance and selective overrides without requiring players to edit individual settings for a visually coherent result.

The owner must be able to build a layout on an ultrawide, share it with a friend at 1920 × 1080, and have the layout remain intentional, readable and playable. Design against actual client dimensions, UI scale, effective scale and protected gameplay constraints. No pixel-coordinate-only layout sharing.

## 2. Release train

Version numbers are proposed milestones, not deadlines or mandatory version ceilings. Minor releases are durable, independently usable improvements; use patch releases for stabilization. Additional v2.x milestones are preferable to rushing or reducing quality to reach v3.0. Existing concurrent feature work can continue on separate branches, but integrate through shared foundations and release gates.

| Version | Release focus | Player-visible outcome |
|---|---|---|
| 2.3.x | Finish Quiet Forged approval | Reliable Design Studio review; current addon remains stable |
| 2.4.0 | Quiet Forged visual transition | Existing TwichUI surfaces adopt the approved identity, shared controls and sound design |
| 2.5.0 | Configuration and layout platform | Redesigned Settings Center, responsive profiles, Unlock Mode, diagnostics/support center |
| 2.6.0 | Combat intelligence | Echoes of Faith completion, Auraweave and Timeflow integration, shared spell/aura/cooldown services |
| 2.7.0 | Action and resource HUD | Action bars, stance/pet/utility bars, resources and player cast display |
| 2.8.0 | Unit and group frames | Player/target/focus, party and raid layouts, healer-first controls and previews |
| 2.9.0 | Nameplates and combat visibility | Friendly/enemy plates, cast/aura/threat indicators, coherent HUD behavior |
| 2.10.0 | Everyday interface | Minimap, chat, quest tracker, bags/bank, data bars, friends and Blizzard skinning |
| 2.11.x, if needed | Integration and release candidate | Cross-module polish, performance and compatibility qualification; no filler release if unnecessary |
| 3.0.0 | Full interface overhaul | Complete, coherent recommended setup; independently optional modules and successful replacement acceptance |

### v2.3.x → v2.4.0 — Quiet Forged

1. Finish the developer-only Design Studio approval. Fix or verify screenshot timing before treating capture artifacts as underlying rendering bugs.
2. Audit existing styling, component factories, fonts/textures, audio, profile settings and event lifecycles. Reuse capable existing code; consolidate overlapping implementations behind supported interfaces. Retain compatibility adapters only where necessary and remove obsolete duplicate paths after migration.
3. Freeze approved visual tokens, artwork, typography, interaction state rules, density and motion. Use real supplied textures, not substitutes that compromise the approved style. Register fonts, textures, icons and sounds centrally; confirm asset rights, format and native rendering.
4. Migrate Auction House and Reminders first as design validation surfaces; review 1080p and ultrawide, then migrate Adventure Center, Workshop, Magic Inventory, Item Advisor, all other supported existing addon windows, settings, menus, dialogs, tooltips and relevant compact overlays. Inventory all surfaces before assigning a release-complete status; no inconsistent legacy theme in default TwichUI-owned windows. Preserve exceptional feature artwork.
5. Existing Settings receives a practical transitional restyle using shared factories; do not invest in an expensive layout rewrite destined for replacement in v2.5.
6. Integrate foundational UI sounds using the approved sound set after audition. Make semantic playback centralized: click/selection, open/close where appropriate, confirmation, cancel, warning/error; separate UI feedback from important gameplay alerts. Default to gentle and sparse sound, avoid hover chatter and repeated passive sounds, provide global UI sound enable/volume and preview where client support permits. Rate-limit/de-duplicate events; honor quiet/reduced-motion preferences where applicable.
7. Establish the first native performance baseline, lightweight error capture, build/version diagnostics and copyable support reports. Build on existing Test Lab and screenshot collector. Do not wait until v3 to instrument the product.
8. Release with tested SavedVariables migration, user content/settings preserved, compatibility checks, release notes and rollback instructions. Enable no new disruptive replacement modules automatically.

**Exit:** approved native screenshots on both target resolutions, coherent existing surfaces, accessibility and interaction verified, sounds accepted, no relevant new errors or blocked actions, targeted performance compared to v2.3, existing workflows still work. Remaining polish is tracked rather than silently dropped.

### v2.5.0 — Settings, layout and support platform

- Implement a discoverable first-run flow: recommended setup, preview, choose full or selective modules, review overlaps and safely apply. Existing users retain their settings; no forced profile reset.
- Design a new Settings Center for the future product, not the existing menu structure. Use feature registration, search (including aliases), logical sections, navigation history/deep links, contextual instructions and live previews. Provide simple recommended controls first, advanced groups on demand, global defaults with clear inheritance/override/reset or revert, per-module enable/disable and meaningful changes/undo. Avoid exposing unsupported functions.
- Expand the shared engine based on audit findings: feature lifecycle, scheduler/events, safe frame operations, media, layout, conditions, profile migrations, settings, motion, audio, diagnostics. Avoid an oversized universal rules DSL or duplicate aura/cooldown scans. Separate domain-specific predicates from common evaluation.
- Create a responsive layout engine with logical sizes, relative anchors, intentional edge/center offsets, growth direction, grouping, gap alignment, min/max sizes, safe areas, stable anchor IDs and cycle detection, compact reflow and optional local device/display overrides. Keep logical layout/sizes separate from effective UI scale and text size.
- Ship Unlock Mode with actual-mover and simulated-frame previews, named elements, snap/guides, align/distribute, resize, width/height matching, group/multi-select, anchor picker, precise X/Y, nudge, lock, undo/redo, safe reset and apply/cancel. Allow directly jumping between an element and its settings. Protected changes queue or are unavailable in combat and apply only when legal.
- Profiles: account/character/spec where supported, share/import/export, preview changes, version/schema checks, back up before apply, import subtree/appearance/layout separately as appropriate, no executable Lua or arbitrary paths in imports. Allow shareable presets with per-device offsets only when necessary.
- Support Center: first-party error viewer and low-overhead performance monitor with explicit detailed capture mode, copy/export and redaction; Test Lab remains a development/opt-in tool.
- Validate by sharing an actual profile between the owner's ultrawide and friend's physical 1080p machine. Test UI scale changes, windowed/fullscreen changes and reconnect/reload. Simulated layout checks supplement rather than replace native validation.

**Exit:** a nontechnical friend can start from defaults, move elements, change appearance, preview and reset without assistance; same layout profile works on both displays; safe restoration and compatibility are proven.

### v2.6.0 — Combat intelligence

Continue active Echoes of Faith and Auraweave work and planned Timeflow work now; do not throw away existing work or delay unrelated style delivery. Reconcile each actual branch and approved artwork/feature specification before estimating; completion status has not been independently audited in this roadmap.

- **Echoes of Faith:** complete remaining Prayer of Mending tracking behavior and visual polish, artwork/pips, purposeful animations, configurable position/size/text/sounds, previews and diagnostics. Test initial casts, recasts, bounces, expiration and combat transitions against client capabilities. If the client withholds aura identity or values, use only permitted transitions or honest unknown states; do not fabricate charges or timers.
- **Auraweave:** finish the intended custom aura visualization, templates, timers/stacks, bars/icons/text, class-specific art, configurable colors/fonts/textures/growth/visibility and event-driven triggers; live previews and setup presets. Validate multiple characters/specs and supported aura flows.
- **Timeflow:** implement readable cooldown timelines with configurable windows, lanes, direction, spacing, grouping, categories and duration thresholds; ability-ready feedback, optional sounds and visual cues, preview/testing and graceful unknown cooldown states. Use approved visual concept; provide a compact default.
- Ensure a conventional icon or bar cooldown view is available for players who prefer it; advanced timelines are not mandatory. Reuse a shared spell metadata, permitted aura/cooldown data adapter and event lifecycle where appropriate. Keep individual feature state separate and connect all to Unlock Mode.
- Any one of these features can be released earlier once complete and integrated (e.g. v2.5.x); v2.6 closes the milestone, not a requirement to withhold useful completed work.

**Exit:** approved default presets, configuration previews and reliable native evidence for supported paths; documented client limitations, robust fallback and no hidden background work for disabled modules.

### v2.7.0 — Action bars and resources

- Action bars: standard slots, multiple rows/bars, dimensions/growth/spacing, page/stance/shapeshift handling, supported pet/possess/vehicle equivalents, utility/menu and bag bars, native-compatible binding and lock/rebinding flow. Preserve existing bindings and macros; offer explicit native/other-addon ownership switch, secure fallback and safe-mode restoration.
- Action display: icon sockets, count/keybind/macro labels, cooldown shading and numbers, resource usability/range, appropriate proc/state feedback, conditional visibility and mouseover. Provide class-aware recommended placement and compact style. Secure operations only through supported native mechanisms; no automated gameplay or synthetic protected input.
- Resource and cast bars: player health/power where useful in HUD, class resources, cast/channel and supported swing timer, mana/energy/rage and alternate resources, orientation, labels and textures. Coordinate with Timeflow/Auraweave to avoid duplicates.
- Preview sizes, states and paging without real combat or spells; validate actual play as guided tests.

**Exit:** user can level and play priest and druid with TwichUI action bars, including class changes/forms where available, recover stock bars safely, and see no binding loss, taint or unauthorized protected actions.

**Before bar refinement and effects (owner, 2026-12-25):** a development-only Retail test harness for follower dungeons
([retail testing](retail-testing.md), [compatibility](compat/SUMMARY.md)) and the Developer Lab's
[Performance Observatory](observatory.md). Built and checked offline; game validation is open. The shared Motion &
Effects Engine, custom spell effects and unit frames are not started.

### v2.8.0 — Unit and group frames

- Player, target, focus, target-of-target, pet and other valid Forever unit types; optional cast bars, portraits, resource/class indicators, level/health/status/name text, transparency, range, aura filtering and supported prediction/absorb information.
- Party and raid: flexible groups, ordering, role/class cues, range/connection/dead states, health, relevant buff/debuff indicators, dispel cues, supported threat/aggro and secure click-target/cast bindings. Preview with synthetic party/raid rosters; do not require real groups to configure.
- Healing-first default for the owner and practical tank/damage templates; preserving fast information pickup, readable frames and consistent target/focus indicators. Provide conditional visibility and frame growth/anchor options.
- Test protected frame creation/layout changes across combat, group changes, raids, reload and spec changes. Unavailable server/client values must remain unknown; no unsupported predictions.

**Exit:** full party and representative raid scenes function, live healing gameplay is tested, 1080p layout remains legible, and module ownership/recovery works.

### v2.9.0 — Nameplates and combat visibility

- Friendly/enemy and relevant NPC/pet nameplates: health, level, name, target distinction, cast/interruptibility cues where known, threat, aura filters, class/faction colors, sizing and readable numbers. Include configurable combat/out-of-combat, selected-target and distance behavior only where legal.
- Integrate target status, resource, action and aura/cooldown components without double-displaying data unless explicitly enabled.
- Consolidate shared combat event data while respecting client restrictions; efficient per-visible-unit updates and pooled visuals, no full-frame scan every frame.
- All nameplate defaults visually distinct for helpful/hostile targets, legible during a dense pull.

**Exit:** native performance and rendering in dense scenes, no blocked actions, no accidental replacement of independent user-selected nameplate addons.

### v2.10.0 — Everyday UI and Blizzard integration

- Minimap shape/position, icons, tracking, time and navigation integration; chat windows/tabs, readable channel presentation and optional existing cleaning; quest/objective tracker and native navigation integration.
- Bags/bank: usable slot/search/filter/sort interactions, existing Magic Inventory and Workshop integrations, native actions and safe handling; avoid changing item state merely through preview. Preserve an independent native bag option.
- Data bars, experience/reputation/currencies, friends/social surfaces; appropriate damage/threat data surface with a lightweight native display or verified existing integration if permitted data is available. No unsupported combat-log reconstruction.
- Skin supported character, spellbook, talents, quests, merchant, guild, mail, bank, trade, loot, dialogs/tooltips and other native surfaces identified by actual inventory. Preserve native functionality, secure behavior and art that conveys meaningful information; lazily skin loaded native windows; no global invasive hooks or blind force-hide.
- Audit optional extras against the Forever-specific scope (such as cursor cues); do not chase Retail-specific Mythic+ or flying features not relevant to this client. Existing TwichUI Adventure Center remains the home for appropriate adventuring tools.

**Exit:** top everyday workflows and stock-window inventory reviewed, fallback works, no new duplicated UI or missing core surfaces; all available core modules can be enabled together.

### v2.11.x / v3.0 release qualification

Use an additional stabilization minor only if useful; otherwise move directly to v3 release candidates. Freeze core scope, close release blockers, complete first-run profiles, test support export, perform measured full-suite qualification and owner/friend acceptance. No late feature pile-on. Ship with public-facing feature documentation, changelog, installation and rollback instructions.

## 3. Cross-release engineering and experience contract

### Premium interaction

Use restrained material artwork and original Quiet Forged composition, high text contrast, clear hierarchy and density, consistent keyboard/hover/press/focus/disabled states, purposeful short animation, optional reduced motion, immediately responsive controls, clear empty/loading/error states and graceful live previews. Do not turn animations into a performance cost or rely on sound/color alone. Global theme and media values have one authority; module overrides inherit by default. New artwork needs an approved visual board and actual native pixel-scale check where appropriate; reuse existing assets first.

### Performance and observability

- Establish versioned baseline per scenario and hardware (v2.3, then v2.4/etc.). Include actual old 1080p hardware and owner's ultrawide, not just two rendered image sizes. Compare like-for-like settings, scenes and run length; record client build, enabled addons/modules, scale, machine class and capture configuration. Separate whole-client timings from attributable addon CPU.
- Aim for idle/disabled near-zero work; use event-driven invalidation, shared snapshots where suitable, batched updates/coalescing, dirty-region updates, reuse of frames/textures, bounded caches, lazy creation/load, cancellation and visibility-aware schedulers. Heavy refreshes must yield safely; no per-frame scan of all units/spells/items. No allocation/timer proliferation on reopen, repeated zone changes or profile switch.
- Monitor memory by available attribution, session slope, CPU/callback time by module/event/task where measurable, frame intervals (median/p95/p99/max), hitch count and long callback trace, counts of events/timers/OnUpdate tasks, pool size/reuse, active hidden components, queue/refresh backlog, Lua errors/blocked actions. Record unknown/unavailable explicitly. Detect real regressions with repeatable baselines; set numeric budgets after the first controlled native baseline, not arbitrary FPS promises.
- Provide low-overhead always-available summary counters; detailed instrumentation opt-in with clear overhead warning and start/mark/stop, bounded aggregation rather than raw unbounded samples. Verify capability and whether client CPU profiling requires a reload. Detailed results must distinguish measured TwichUI workloads from overall client FPS. Never imply profiling overhead is normal performance.
- Example proposed commands (confirm existing slash routing): /tui perf start, /tui perf mark dungeon, /tui perf stop, /tui perf report; /tui support export. Also accessible in UI. The owner can play normally, annotate a pull/raid/auction/window and paste a compact plain-text report into chat; detailed machine-readable support bundle via existing collector. No automatic network upload.
- Compare full suite against the owner's actual prior addon stack and important individual modules under controlled conditions; don't promise superior speed without measurement. Release regression gate: no unexplained material performance degradation, no disabled-module or hidden-animation leaks, no persistent memory/frame growth in repeated scenarios, no needless spikes; trace and waive only explicit, documented exceptions.

### First-party support and error handling

Build TwichUI's independent versioned equivalent of an error capture/viewer workflow without reproducing other addons' UI or code. Audit available error hooks and compatibility; chain existing handlers safely, guard reentrancy and don't suppress errors from other addons. Tag TwichUI vs other/unknown, count duplicates with first/last occurrence, bounded session and persisted history, Lua stack/context where provided, build/client/active modules, recent lifecycle breadcrumbs and blocked-action evidence. Provide a clear unread/error count, filters, detail view, copy one/all, clear/export, rate-limited optional notification. Redact player names, chat, paths, tokens or unrelated addon data as appropriate, avoid collecting chat or private content by default. Export requires deliberate user action. Critical incompatibility offers a safe path to disable affected module and restore native ownership; no silent gameplay corruption.

### Native Test Lab and release lifecycle

- Extend the existing developer-only Test Lab, Design Studio and native screenshot collector. Keep dev automation opt-in/absent from ordinary runtime where appropriate; no synthetic actions that play the game, invoke arbitrary protected functions or bypass restrictions.
- Fast work-in-progress loop: focused changes, syntax and targeted checks, deploy via existing local WSL tools/deploy.sh, useful native review poses with stable rendered-state barriers, compile short structured evidence. Prefer targeted reviews to full sweeps every iteration.
- Shared regression scenarios: layout at both resolutions, scale/resize, profile import/upgrade/rollback, open/close/reopen, repeated settings changes, enabled/disabled state, animation/audio lifecycle, data states, long label/locale, clipping and overlay layering. Test class, group and combat transitions (real play guided by owner where needed), combat-lockdown defer/fallback, native stock recovery, protection of user inventory/bindings/settings.
- Distinguish simulator, synthetic client tests, observed native screenshots and guided gameplay; mark unavailable/not run rather than declaring success. All release candidates run relevant offline and native suites; final v3 runs full coverage with repeatable stress/soak sessions and owner/friend smoke testing.
- Native evidence: compact and detailed reports, revision/build IDs, test cases and expected vs actual, errors/blocked actions, timing, frame and font diagnostics, screenshot mapping and scaling metadata; preserve full native images for material/edge inspection. Stabilize capture state rather than mask real rendering problems. Keep records bounded and user-redactable.
- Release process: independently deployable branches, owner review, feature flags, migration fixtures, settings backup, native fallback, upgrade/rollback, explicit acceptance and release notes. No promotion from unverified synthetic results.

## 4. v3.0 release contract

TwichUI v3.0 is achieved when the owner and friends can reasonably remove their general-purpose UI suite and choose an elegant TwichUI setup without losing essential, supported Forever gameplay functions.

Required: complete approved Quiet Forged application surfaces; dependable settings and Unlock Mode; shared preset usable at 1080p and ultrawide without manual rebuilding; action bars, resources/casts, unit/party/raid frames, nameplates, aura/cooldown/reminder systems, Echoes of Faith, Auraweave, Timeflow, key everyday modules and native skinning; profile export/import with selective modules; original sounds and motion; shareable diagnostics and error viewer; reliable native test/capture infrastructure. Document any intentional module that uses a supported native/third-party integration rather than a complete original implementation, and obtain owner approval if it limits replacement scope.

Acceptance:
1. Install and configure fresh from recommended defaults; disable unneeded modules. Existing upgrade preserves settings, rules, saved records and keybinds.
2. Owner and friend share one profile; test real 1920×1080 and 3440×1440 displays and practical scale ranges. No essential overlap, overflow or unreadable text.
3. Level, quest, cast, switch forms, heal a dungeon and test representative group/raid scenarios with TwichUI taking selected module ownership. Confirm supported client behavior and safe recovery.
4. A new user can navigate settings, unlock, reposition, preview a color/sound/font and reset or import without editing files.
5. A session yields copyable performance and error evidence; no unresolved critical errors, data loss, blocked actions or material performance regression under agreed baselines.
6. Owner explicitly approves the visual quality, module coverage, native evidence and the replacement decision. Exact feature parity with every contemporary Retail-specific add-on feature is not required.

## 5. Immediate next actions

1. Finish the current Design Studio refinements and owner approval.
2. Start v2.4 implementation with a short source audit and a per-window inventory; identify existing systems and asset packages. Establish a performance/error baseline before broad changes.
3. Ship Auction House + Reminders as initial native validation, then migrate remaining owned surfaces in small reviewable batches before v2.4 release. Integrate approved foundational UI audio and minimal diagnostics now.
4. In parallel, design the full v2.5 Settings Center and gameplay layout/unlock concepts; continue active Echoes of Faith, Auraweave and Timeflow branch work without building duplicate final styling systems.
5. Before v2.5+ work proceeds, convert the roadmap to scoped implementation tasks with dependencies and acceptance tests based on actual repository and Forever API audit. Revisit version assignments where discovery warrants it.

## Scope and references

This is a proposed product/release plan, not a repository audit, build estimate or verified list of currently implemented TwichUI APIs. Existing feature work must be reconciled with its actual source and previously approved designs. WoW Forever support and exact achievable behavior must be verified in the installed client, particularly protected frames, aura/cooldown restrictions, profiling APIs and damage data. All features are conditional on supported client behavior.

Functional comparison reference (not a design or code source): [EllesmereUI public product overview](https://www.curseforge.com/wow/addons/ellesmereui), reviewed December 20, 2026. Its advertised broad module coverage and interactive layout editing motivate this roadmap's replacement baseline; TwichUI should use its own visual language and implementation. Retail-only feature parity is out of scope.

## Implementation note: TwichUI Canvas (December 2026)

V2.5 adds TwichUI Canvas, a shared direct-manipulation editor and the intended base for V3 visual editing, with Dungeon Tracker as the reference adapter and lighter adapters for other V2.5 visual features. Its contract is in [shared APIs](design-system/shared-api.md#twichui-canvas). Auraweave, Timeflow, action bars and unit frames are intended later adapters. None is started, and each needs its own verified layout model and owner selection. Native review of the tracker workspace is pending.
