# TwichUI — Road to 3.0

**Revised master product roadmap · 2026-12-26**  
**Production target:** World of Warcraft Forever  
**Current development:** v2.8 — The Living Forge  
**Suggested repository destination:** `docs/road-to-v3.md`

> Quiet when nothing is happening. Responsive when something matters. Magical when something deserves to be celebrated.

## 1. Product destination

TwichUI 3.0 is a complete, cohesive Warcraft experience platform: a premium modular gameplay interface, adventure companion, commerce ecosystem and social workspace. It should replace the need for EllesmereUI, DBM/BigWigs and most ordinary utility addons **for verified, supported functionality**, while remaining independent, performant, accessible and deeply customizable. It must have an unmistakably original identity, not reproduce another suite's interface.

The flagship experience is the **Quiet Forged** design language: charcoal and slate, restrained aged bronze, small crafted details, precise typography, lightweight magical accents and modern information hierarchy. Not every component needs a frame or an opaque surface. Most visual richness comes from material, silhouette, texture, proportion, responsive light and meaningful animation.

### Six product pillars

| Pillar | Promise |
|---|---|
| Quiet Forged | Recognizable materials, typography and craftsmanship across both large workspaces and compact HUD elements. |
| Living Interface | Context-aware presence and information hierarchy; calm at rest, purposeful in combat. |
| Spellcraft | Tactile action buttons, class identity, readiness, charge and proc feedback. |
| Atmosphere & Interface Resonance | Selective satisfying reward moments and coordinated visual/audio feedback across components. |
| Interface Composer | Professional defaults, visual customization, portable layouts and sharing. |
| Performance by Design | Secure, measurable, lightweight foundations, evidence-based acceptance, and efficient development. |

The Adventure Center, Timeflow, Auraweave, Echoes of Faith, Workshop, Auction House, Gold Ledger, Magic Inventory and Journey Chronicle are existing differentiators to preserve and connect, not discard during interface replacement.

### The approved creative target: Combat Lens

The owner approved the general direction of the refined healer mockups on December 26. They are creative references, not final pixel specifications, asset approvals or evidence of implemented functionality. Retain the latest reference in the repository's design documentation when available. Develop equally considered tank, DPS and exploration compositions before finalizing shipped layouts.

- **Attention first.** Keep the character, enemies and ground mechanics clear. Use a compact central combat cluster with the player's vitals and primary actions independently anchored to the exact horizontal screen center. Aim to concentrate persistent lower HUD elements in roughly the bottom quarter of the viewport; accessibility, readable scale and actual encounter needs outweigh a rigid percentage.
- **Role-aware composition.** For a healer, five compact, generous health-focused party frames sit near the central cluster, typically to its left; a dedicated target frame and Auraweave area balance the right. Other roles may prioritize enemies, resources, casts, defensives or personal cooldowns differently. Preserve stable positions during combat and offer alternate arrangements.
- **Personal vitals.** Distinctive, low-profile health and resource silhouette: dark iron, fine chamfered terminals, softly layered fills and restrained optional class sigils. Avoid both generic flat rectangles and excessive wings, crests or opaque backing.
- **Action bar architecture.** Two core rows are a curated default, never a cap. Support additional rows, configurable side wings, utility banks, radial menus, contextual fading and hover reveal without changing the center anchor. Users may keep all essential buttons visible. Respect secure visibility and binding restrictions.
- **Auraweave and Timeflow.** Airy, expressive aura-duration ribbons and an elegant cooldown rail are distinct instruments, not generic bordered panels. Place important personal auras close to vitals and target auras in a compact right-side cluster. Personal cooldown and encounter timing lanes must be distinct; keep readability and functional hierarchy in busy fights.
- **Party intelligence.** Health is the primary surface. Use localized aggro/threat illumination and icon, type-aware dispellable debuff accents and icons, Vital Echo for supported damage/heal feedback, Wardglass for absorbs, Last Stand for danger, Cast Flow, and Resurrection Bloom. Echoes of Faith charge pips belong inside the correct recipient frame; a subtle holy orb may travel between anchors only on verified events. Avoid inferring hidden health or spell states.
- **Peripheral information.** Chat should provide real conversation history, channel tabs, input, whisper indicators and legibility. Combat Intelligence should support real five-player and larger-group data, with full expandable breakdowns rather than fake decorative stats. The Adventure Tracker should intelligently combine tracked quests, dungeon objectives, progress and supported navigation under a lightly framed minimap. Databars should be modular; no unnecessarily heavy continuous chrome.
- **Adaptive presentation.** Sanctuary, Adventure, Delve, Battle and Peril are composable environment and urgency layers, not rigid mutually exclusive modes. The interface responds without moving essential controls unexpectedly. Competitive, Refined (default) and Cinematic experience presets retain equivalent essential gameplay information. Reduced motion and sound preferences take precedence.
- **Interface Resonance.** A verified event can produce synchronized cues in action buttons, frame indicators, Auraweave/Timeflow and optional audio, using the same semantic identity and registered visual anchors. Never confuse a button press with successful activation; suppress or locally fall back when information or a destination is unavailable.

The default healer layout is an initial composition candidate, not the one layout every player must use. Author layouts once with responsive anchoring and scale cleanly to 1920×1080 and ultrawide; no separate hand-maintained resolution variants.

## 2. Verified starting point and immediate priorities

Repository: [Twich-Team/TwichUI](https://github.com/Twich-Team/TwichUI). Snapshot from the December 26 remote review:

| Release | Remote status | Important qualification |
|---|---|---|
| 2.6 — Foundations & Intelligent Gameplay | [PR #199](https://github.com/Twich-Team/TwichUI/pull/199) merged; released per owner | Unlock Mode, Layout Studio, Rule Studio, Auraweave, Timeflow, Support Center; party sprite disabled as a taint precaution. |
| 2.7 — Action Bars, Bindings & Developer's Forge | [PR #200](https://github.com/Twich-Team/TwichUI/pull/200) merged; `main` manifest identifies 2.7 | Action/pet/stance bars, bindings, radial, initial ownership and fallback, Observatory and Retail harness. Public package publication was not independently verified. |
| 2.8 — The Living Forge | [PR #201](https://github.com/Twich-Team/TwichUI/pull/201), draft at `f4b24c8` | Shared motion/context/audio/anchors/effects and first action-bar integration are implemented on the remote candidate. Owner is also actively refining Auraweave and Timeflow; not all ongoing changes are visible remotely. |

The former standalone Developer's Forge milestone is already included in 2.7. Do not rebuild it. The Observatory and development-only Retail harness exist, but follower-dungeon runtime feasibility, native overhead and performance baselines are not yet independently established. Actual Forever runtime remains authoritative. The 2.8 draft's offline/simulator results and effect-gallery demonstrations do not establish in-game acceptance or production integration.

### Finish 2.8 first

Preserve the current owner's work, finish the shared animation engine and the Auraweave/Timeflow refinements already in progress, and close its acceptance gates. Do not expand 2.8 to include unit frames, a reward ecosystem, a full effect designer or every future consumer. Fix urgent regressions as maintenance patches in any release, including profile recovery, taint, missing functionality and blocked actions.

Relevant current guides: [Living Forge](https://github.com/Twich-Team/TwichUI/blob/claude/project-thread-9tqpos/docs/living-forge.md), [Living Forge handoff](https://github.com/Twich-Team/TwichUI/blob/claude/project-thread-9tqpos/docs/living-forge-handoff.md), [Observatory](https://github.com/Twich-Team/TwichUI/blob/main/docs/observatory.md), [Retail testing](https://github.com/Twich-Team/TwichUI/blob/main/docs/retail-testing.md). Reconcile against the current branch before beginning a release; the working tree and future merges may supersede this snapshot.

## 3. Release strategy

- Versions are semantic components, not decimals: 2.10 follows 2.9. There is no limit on minor release numbers before 3.0 and no committed calendar date.
- Every public minor release should provide a usable feature or meaningful improvement independently. New replacement modules remain opt-in until accepted, with native/third-party coexistence or safe fallback. A development-only assignment does not require a public release or renumbering on its own.
- Rows below are release-sized slices, not fixed deadlines or claims of feasibility. If a slice exceeds its scope, split it; do not silently cut essential quality work. A maintenance patch can address regressions without waiting for its chapter.
- Each release's acceptance applies to the shipped scope. A missing or restricted API must be identified before promising a feature; gracefully reduce or defer unsupported behavior. Preserve already-working modules and profiles.
- Development may proceed in parallel where interfaces and dependencies are stable. Merge and release only independently verified increments. Keep the final layout workstream active from the first gameplay module instead of deferring all composition to the end.

## 4. Release train

### Chapter I — Living foundations and complete gameplay HUD

Goal: get the first credible TwichUI-owned combat interface into daily use early, with composable foundations and a growing library of production-quality components.

| Version | Release | Deliverable and acceptance boundary |
|---|---|---|
| **2.8** | **The Living Forge** — active | Finish reusable motion, light, context, audio, anchors, pooled recipes, presets and Studio tooling; refine Auraweave and Timeflow artwork, settings UX, visibility/unveil behavior, readability and supported runtime operation; preserve action-bar integration and current map fixes. **Gate:** approved native effects and reduced-motion behavior; no flicker between tracked auras; native cooldown tracking, fallback, pooling and unload verified; initial Observatory evidence; document unverified cases. |
| **2.9** | Spellcraft: Action Bar Craftsmanship | Refine action button sockets, tactile press/release, semantic lighting, cooldown awakening, charge/proc feedback and curated class effects with optional sound. Add selectable effect recipes and usable secondary action groups/wings with context or hover fade; preserve quick bind, paging, pet/stance/radial and native fallback. **Gate:** reliable combat bindings and activation, no misleading feedback, readable bars at both resolutions; verify relevant 2.7 open runtime cases. Full general-purpose effect authoring remains later. |
| **2.10** | Databars & Interface Intelligence | Ship first modular databar/datatext designer with providers for gold, bags, durability, clock, FPS, latency, XP, reputation, coordinates, social status and essential launchers/micro menu as supported; retain external broker interoperability. Register stable visual destinations; configurable size, spacing and appearance. **Gate:** accurate refresh, efficient providers, usable default bar, resolution-safe anchors and independent opt-in. Additional providers arrive with their modules. |
| **2.11** | Personal Vitals | Ship player frame, health/power, optional portrait/sigil, personal cast bar, native prediction/absorb information where available, Vital Echo, Wardglass, Last Stand and Cast Flow candidates. Create compact centered instrument and renderer contract. **Gate:** accurate supported values and safe secure unit interaction; player-frame ownership/fallback; native visual and idle/combat profiling. |
| **2.12** | Target & Companion Frames | Target, target-of-target, focus and pet, target cast and supported threat/range, optional portraits, personal/target Auraweave anchoring and configurable auras. Use the same renderer and stable unit identities. **Gate:** accurate target switches, missing units, target lifecycle, secure clicks, selective ownership, supported aura/cast readouts. |
| **2.13** | The Healer's Lens — Party Frames | Ship five-player secure party frames, role/status, supported health/power/absorbs, range and dispellable indicators, threat/aggro cues, Echoes of Faith integration, internal charge pips, click-casting and restrained Purification/Resurrection Bloom. Connect verified holy events via shared anchors. **Gate:** actual Forever party healing and combat click-casting; clear dispel/aggro cues with non-color equivalents; no taint, flicker or fabricated data. |
| **2.14** | Raid & Group Mastery | Scalable raid/group grids and supported encounter frames; group arrangement, role/assigned layout, status, reusable party treatments, frame lifecycle and safe binding support. **Gate:** native raid-scale evidence, frame cost and secure behavior; graceful partial coverage; no hidden-frame work. |
| **2.15** | Nameplates | Lightweight enemy and friendly nameplates, selected-target emphasis, supported threat and cast/interrupt cues and rule-driven appearance. **Gate:** crowded-scene profiling, lifecycle cleanup, accurate data and a reliable native fallback; no unsupported friendly/nameplate changes. |
| **2.16** | Class HUD & Aura Intelligence | Curated class power/resource indicators, personal/target auras, supported weapon enchants, swing/cast feedback, higher-quality Auraweave templates and Timeflow personal lane presets. Integrate existing class bars without parallel animation or polling systems. **Gate:** representative class/spec tests, supported data and readable combat priorities; default class packs are intentionally incremental. |
| **2.17** | Combat Lens: First Complete Gameplay Layouts | Deliver usable preliminary healer, tank and DPS layouts using the actual modules, modern centered vitals, peripheral utilities, optional wings and role-aware presentation. Expand Composer incrementally where a real layout requires it. **Gate:** owner plays with the initial composed HUD, verifies anchoring across 1080p/ultrawide, and can enable/disable individual frame families. Not final Masterwork. |

**Continuous engineering work:** establish Observatory baselines now, run controlled native comparisons after major rendering changes, record instrumentation overhead and first-use allocations; treat Retail as a conditional development-only test bed. Verify shared secure action bars in follower dungeons when feasible; document alternative native workflows if blocked. Do not defer all real-world checks until 2.17 or 3.0.

### Chapter II — Combat intelligence and adventures

Goal: a dependable gameplay companion that connects combat, planning and dungeon completion. Verified encounter coverage, rather than an unsupported promise to replace every boss mod, determines readiness.

| Version | Release | Deliverable and acceptance boundary |
|---|---|---|
| **2.18** | Adventure Center: Reforged | Audit and repair existing Group Finder, Journal, Loot Index, Readiness, Run History, Player Review, Tank Assist and Compact Tracker; reconcile data, artwork, portraits, availability and previously identified drop discrepancies. Improve navigation, spacing and Quiet Forged consistency. **Gate:** page-by-page native functional review, verified data gaps and no critical broken workflow. Ship urgent fixes earlier, not only here. |
| **2.19** | Combat Intelligence: Meters | Capability audit first. Ship damage/healing meters on permitted sources with compact party/raid views, current/last encounter, accurate totals and rates, rank/name/icon, restrained class-color fills and optional animation. Distinguish unavailable from zero. **Gate:** compare against available trusted native sources, documented limits, one practical usable meter with efficient updates. |
| **2.20** | Combat Intelligence: Insight & Threat | Expand permitted breakdowns, trend/position changes, personal highlights, encounter history and role-aware summaries; threat meter and aggro warnings where supported, datatext provider and run-history integration. **Gate:** accuracy, deduplicated encounter identity, bounded retained history and clear explanations of unavailable detail. |
| **2.21** | Timeflow: Encounter Foundations | Separate mechanics timeline and reusable versioned encounter packs, encounter detection, phases, pull countdowns, warning priorities, role filters, optional audio and Developer Lab simulation. Ship a narrow, useful verified initial pack. **Gate:** native encounter validation, known timing confidence/limitations, safe behavior in restricted combat and no hidden inference. |
| **2.22** | Timeflow: Dungeon Mastery | Expand verified dungeon and supported trash coverage; pack settings, artwork, accessible warnings and Adventure Center guide links. Split into further pack releases as needed. **Gate:** published dungeon/mechanic coverage matrix and representative native tests. |
| **2.23** | Timeflow: Raid Mastery | Expand raid coverage, larger-group priority, phased timelines, encounter pack maintenance and performance. Split per raid group if needed. **Gate:** explicit verified supported encounters, fallback for unsupported mechanics and raid runtime evidence. DBM/BigWigs replacement claims limited to proven coverage. |
| **2.24** | Adventure Center: Dungeon & Raid Companion | Connect preparation checklists, boss guides, Timeflow coverage, Tank Assist routes, loot opportunities, wishlists, run summaries and permitted combat history; enhance existing compact dungeon tracker. **Gate:** complete preparation-to-completion user journey, accurate links/progress and graceful missing-data behavior. |

### Chapter III — Reward, inventory and commerce

Goal: make ordinary gameplay feel rewarding and economically coherent without unnecessary automation or visual noise.

| Version | Release | Deliverable and acceptance boundary |
|---|---|---|
| **2.25** | Atmosphere: Rewards & Progression | Ship Goldstream coins, animated currency display, XP/reputation energy and level-up feedback using datatext/progression anchors, rarity-aware item acquisition with fallback if bags are hidden; optional rate-limited sounds and batching. **Gate:** authoritative totals unchanged, no duplicate effects or UI obstruction, bounded cost and approved in-game recipes. Defer elaborate choreography. |
| **2.26** | Magic Inventory: Bags | Replace supported bag windows with compact slots, categories, rule-backed organization, search, filters, recent items, junk indicators, gear/set awareness and accessible item operations. Preserve existing Magic Inventory rule workflows and shopping lists. **Gate:** safe item moves, no unintended deletion, accurate counts and native fallback. |
| **2.27** | Magic Inventory: Banking | Personal bank and guild bank integration/replacement in supported scope; cross-character counts, permission-aware operations, clear transaction review. **Gate:** no unauthorized operations, accurate container and currency visibility, safe interrupted transactions and fallback. Split guild banking if necessary. |
| **2.28** | Everyday Commerce | Mail, trade, merchant, repair, restocking and loot surfaces, or native skins where more reliable; share transaction and reward events. **Gate:** supported user-controlled transactions, confirmation for costly/destructive actions, mail and trade recovery, no duplicated effects. Split mail/trade and merchants/loot if testing scope grows. |
| **2.29** | Workshop & Auction House: Connected Economy | Refine existing Auction House browsing/selling/My Auctions, Workshop crafting and shopping, Gold Ledger, item/price provenance and economy notifications; connect new inventory and transaction services. **Gate:** accurate fees, net totals, item identity, reliable history and pricing behavior, no regressions in existing native workflows. |

### Chapter IV — Exploration, questing and progression

Goal: a seamless journey from discovering an objective to reaching it, completing it and tracking long-term progression.

| Version | Release | Deliverable and acceptance boundary |
|---|---|---|
| **2.30** | Cartography & Minimap | Enhance existing seamless maps, map pins, minimap and trackable POIs; premium lightweight minimap frame, zoom and integration. Adopt shared map/coordinate contracts, preserve group pin/privacy boundaries. **Gate:** correct verified locations, scale, mapping behavior and native map compatibility. |
| **2.31** | Navigation & Travel | Improve existing routes and premium waypoint HUD, direction cues, distance, arrival events, flight tracker/taxi map, transport estimates where supported, gathering/tracking and travel presentation. **Gate:** verified navigation and known route uncertainty, travel-state transitions, no automated movement. |
| **2.32** | Adventure Tracker | Ship contextual objective tracker: tracked quests, dungeon objectives, progress and next waypoint, collapsible grouped sections, optional distance and objective completion accents. Integrate map, Adventure Center and navigation providers. **Gate:** accurate supported objectives, reliable tracking, clean empty/combat states, no fabricated destination or progress. |
| **2.33** | Quest Journal & Questing System | Replace or enhance supported quest log, filtering, zone/chain views, quest detail, user-directed quest planning and objective selection; connect tracker and navigation. The game remains authoritative for acceptance, progression and completion. **Gate:** verified quest state, clear unknown prerequisites, native fallback and user-controlled supported interactions. |
| **2.34** | Adventure Center: The Adventurer's Journey | Attunement and key paths, prerequisite graphs, raid readiness, class quests, reputation and profession objectives, required-item shopping lists, character-specific progression and next steps. **Gate:** sourced, verified end-to-end journeys and transparent content gaps. |

### Chapter V — Social, character and interface completeness

Goal: replace or integrate ordinary interface surfaces with genuinely thoughtful workflows, not just reskinned windows. Native skinning is appropriate where a fully custom replacement adds little value or the API is restricted.

| Version | Release | Deliverable and acceptance boundary |
|---|---|---|
| **2.35** | TwichUI Social: Chat | A premium lightweight chat experience: clear typography, adjustable history, timestamps, class names, channel labels/tabs, input, links, whisper indicators, user-selected focus/filtering, optional sounds and adaptive presence. Preserve native messages and privacy. **Gate:** reliable send/receive and links, no lost messages attributable to TwichUI, native fallback and reliable combat behavior. |
| **2.36** | Social Workspace | Friends, guild, whispers/conversation workspace, supported social notices, group interactions, optional inspection, chat bubbles/context menus where supported, sharing and social datatexts. **Gate:** verified supported interactions, privacy-aware history and opt-in notifications. |
| **2.37** | Character & Equipment | Character sheet, supported stats, gear comparison, equipment sets and upgrades, consistent item tooltips and gear feedback; integrate existing Gear Advisor and inventory providers. **Gate:** accurate stats, safe equipment operations and clear provenance of recommendations. |
| **2.38** | Spellbook & Talents | Supported spellbook, spell/training information, talent/Legacy point surfaces and planner, secure action placement and Spellcraft preview integration. **Gate:** accurate spell/rank/talent data, safe user-initiated changes, native fallback; no automated talent spending. |
| **2.39** | Knowledge & Professions | Profession/skill and collection integration, training pathways, crafting navigation, progression summaries and Workshop connection; supported PvP and collection surfaces as appropriate. **Gate:** verified supported data and workflows; retain native panels where replacement provides little value. |
| **2.40** | Interface Completeness | Inventory all remaining Blizzard UI surfaces; finish skinning dialogs, tooltips, menus, popups, cursor/interaction feedback, supported native windows and accessibility, ownership interoperability and recovery. **Gate:** classify every in-scope surface as replaced, skinned, intentionally native or unsupported; no unexplained gaps; retained exceptions documented. |

### Chapter VI — The signature experience and release qualification

Goal: bring the already playable product together into a uniquely recognizable, professional experience. These milestones polish mature foundations, not rescue unfinished essential modules.

| Version | Release | Deliverable and acceptance boundary |
|---|---|---|
| **2.41** | Interface Composer: Creative Mastery | Mature visual layout authoring: snapping/alignment/distribution, grouping/hierarchy, relative anchors, constraints, undo/redo, responsive simulation, custom assets/materials, role/class variants and state previews; portable layouts and sharing with recovery. Usable motion/effect preset designer with preview, limited supported triggers, scale/intensity/color/duration/sound and reusable recipes. **Gate:** author, export, import and restore a complete layout without manual SavedVariables edits; single authored design verified at 1080p/ultrawide. Split editor and effects authoring if oversized. |
| **2.42** | Living Interface: Resonance | Curate connected class effects, spell and aura identity, combat lens role cues, environment adaptation, reward choreography, audio families, global effect priority and intensity. Integrate remaining feature-specific presentation paths. **Gate:** coherent sequences in actual gameplay, no false activation/hidden data, no flicker, no combat obscuration, functional equivalence across presets and measurable performance. |
| **2.43** | The Masterwork | Handcraft polished healer, tank, DPS and exploration layouts, optional class variants, custom game-ready assets and carefully selected defaults. Refine unit/vitals silhouettes, Auraweave, Timeflow, meters, chat, objectives and sound through whole-interface reviews. Ship previewable guided setup and portable versions. **Gate:** owner approves native visual compositions in actual gameplay; users can choose minimal or expressive experience and customize without breaking alignment. |
| **2.44** | The Final Tempering | Feature freeze; resolve critical issues, profile long sessions and crowded combat/raid scenarios, inspect taint/blocked actions, accessibility, reliability, migrations/recovery, third-party coexistence, privacy, packaging, documentation and support. Verify release candidate scope and known limitations. **Gate:** all essential supported replacement workflows accepted, release/rollback rehearsed, reproducible evidence and owner sign-off. No major new feature work. |
| **3.0** | The Quiet Forged Experience | Promote the accepted candidate; publish curated layouts, onboarding, verified supported surface and encounter coverage, measured native performance and recovery/support guidance. No surprise feature patch. Post-3.0 content/compatibility updates follow a sustainable maintenance process. |

The numbered schedule is a working proposal. For example, if raid encounter packs or Composer prove too broad, split into additional minor releases and shift later numbers; 3.0 remains the qualification milestone.

## 5. Cross-release engineering contracts

Establish only the smallest useful contract at the point it has a real consumer. Reuse existing contracts, evolve them compatibly, and explicitly migrate persisted data. Do not build future speculative systems ahead of need.

| Contract | Establish or verify by | Consumers |
|---|---|---|
| Secure execution vs visual presentation; binding and ownership service | Existing 2.7; verify 2.9 | Bars, party/raid, target/pet, spellbook, utilities |
| Forever capability reference, narrow adapters, telemetry and diagnostic exports | Existing 2.7–2.8; continuous | All client and combat modules; release evidence |
| Shared Style Engine, motion, audio, context, presence, policies, recipe/assets and anchor registry | 2.8; evolve 2.9+ | All presentation, Composer, reward effects |
| Datatext providers, destination anchors and authoritative vs animated display values | 2.10 | Gold, bags, XP, reputation, social, mail and meters |
| Secure unit renderer, unit identity, supported aura/power/health/cast/prediction adapters | 2.11–2.12 | Party/raid, nameplates, resource HUD and target integration |
| Group frame layout and anchors with lifecycle cleanup, click-casting registration | 2.13–2.14 | Echoes, dispels, role layouts, encounter features |
| Layout component IDs, relative anchor constraints and module ownership/fallback | Existing; extend every HUD release, 2.17 checkpoint | Composer, migration, curated layouts, portable sharing |
| Stable content, item, quest, instance and encounter IDs; source provenance | Existing Adventure Center; verify 2.18 | Guides, meters, quests, navigation and progression |
| Encounter summaries, data-provider capabilities and versioned encounter packs | 2.19–2.21 | Timeflow, Adventure Center, datatexts and reports |
| Reward event deduplication, batching and destination fallback | 2.25 | Inventory, commerce, quests, achievements and progression |
| Shared item/inventory identities, snapshots, safe transaction services | 2.26–2.29 | Banks, mail, merchants, gear, lists, Workshop |
| Map/coordinate, waypoint and objective/arrival providers | 2.30–2.33 | Tracker, quests, attunements, Tank Assist and progression |
| Shared communication/notifications and privacy-aware storage | 2.35–2.36 | Chat, social, support/sharing, notifications |
| Character/stat/spell/progression providers | 2.37–2.39 | Equipment, talents, professions, role layouts and readiness |
| Portable, versioned layout/asset/preset packages | Incremental from current Layout Studio; mature 2.41 | Masterwork, setup, sharing, migrations and backup |

### Shared presentation doctrine

- Bronze neutral, illuminated bronze active/interactive, champagne gold readiness/success, muted Forged Blue focus/selection, ember danger, muted jade restoration. Class colors and arcane identity may complement the tokens; functional semantics must be consistent, duplicated by icons/text when important, and owner-approved. Do not rely on color alone.
- One motion service and shared effect pool. Recipes are data, with named assets, sequences, priorities, cancellation, interruption, reduced motion, pooling and cost bounds. Decorative effects are shed before functional rendering. Audio is optional, rate-limited and governed by supported client capabilities.
- Use context facts independently from user rules and protected-frame visibility. Keep secure action initialization and changes within permitted conditions. Never try to reconstruct, compare or infer restricted combat data. Native duration/presentation objects may be used only as explicitly supported. Unknown means unknown.
- Every module may register and release named visual anchors. Consumer modules emit presentation events; they do not directly manipulate each other's rendering. Preserve functional status if an animation, sound, anchor or frame cannot be used.
- Avoid one private engine per feature. Incrementally migrate legacy class bars, aura/messenger, notification and effect paths as those modules are touched; test actual parity, remove obsolete paths once safe.

## 6. Permanent release standards

- **Design:** Reuse approved Style Engine, Canvas/Layout Studio, Rule Studio, shared settings, component factories, assets, font/texture registries and audio. Major visual changes get an owner-reviewed design concept and in-game approval; use Design Studio production-path previews, not separate demo-only renderers. Test real UI scale, font selection/fallback, texture resolution, clipping, color contrast and dense states.
- **Responsive composition:** Design once for ultrawide and 1920×1080 using stable relative anchors, explicit minimum sizes and allowed constraints. Verify centered player cluster, optional bars, per-role arrangement, chat/meter legibility and non-overlap. User layouts are portable but respect local scale and screen boundaries.
- **Performance:** Event-driven/lazy work, bounded buffers, pooling, stable hot-path allocations, no needless hidden-window rendering. Compare native baselines at equivalent resolution, scale, graphics, addon set, scenario and group size. Track idle, combat and long-session costs; set actual budgets from repeated measurements rather than invented thresholds. Record instrumentation overhead separately. Keep native evidence distinct from offline/simulator results.
- **QA:** Targeted tests for touched paths during iteration; complete comprehensive checks before PR/main merge and release; record candidate build identity and tests, reserve native validation for real gameplay/secure behavior and visual review. Use AI-ready review packages, deterministic tools and lower-cost agents for isolated work when authorized; keep dev tools load-on-demand or excluded as appropriate. Use existing authorized local deployment workflow.
- **Compatibility:** Forever is the sole production acceptance target. Retail harness is development-only, conditional and isolated; no implied Retail support. Preserve module-by-module native coexistence/fallback, profile migration, backups, recovery and safe ownership transfer. No forced replacement for existing users. No unsafe purchases/moves/deletion, no automated gameplay or attempts to bypass restrictions.
- **Product:** Beautiful defaults; accessible, reduced-motion and optional audio modes; functional parity across experience presets. Content provenance, supported coverage and limitations must be visible. Critical regressions are fixed promptly instead of waiting for a thematic release.

## 7. Release gate and oversight workflow

Track each scoped feature independently. Suggested states: **planned → implemented → offline/simulator tested → verified in Forever → owner accepted → shipped**. An open PR or loadable gallery does not imply acceptance. Track rejected/deferred/unsupported items with the reason, relevant evidence and next dependency. Use `not applicable` with an explanation rather than marking an irrelevant test as passed.

For every minor release:

- [ ] Reconcile scope with current remote branch and accepted predecessor; identify dependencies and reuse contracts.
- [ ] Identify user-facing release value, remaining exclusions, API capability and native fallback.
- [ ] Implement, run focused tests, complete required comprehensive merge/release validation; record candidate SHA and test evidence.
- [ ] Review actual UI in game, stress relevant states and preserve necessary functional cues, especially on combat/secure surfaces.
- [ ] Measure performance against comparable baseline, verify no unacceptable regression; account for instrumentation cost.
- [ ] Verify 1920×1080 and ultrawide with the same authored layout; confirm accessibility, visibility and customization.
- [ ] Check persistence, migration, sharing, ownership/fallback, packaging, documentation, support and recovery.
- [ ] Record owner approval, known gaps, supported coverage and deferred work; update this roadmap before selecting the next release.

### Immediate next steps

1. Complete and accept **2.8** without disrupting active Auraweave/Timeflow refinements. Review latest branch, deploy natively and approve shared recipes, visibility behavior and updated UX.
2. Collect comparable Observatory baselines and verify applicable combat restrictions, packaging and Retail follower-dungeon feasibility (or document the alternative). Address critical taint, binding, ownership and performance issues promptly.
3. Begin **2.9 Spellcraft**, including core and secondary action bar composition and premium feedback. Approve concept boards before creating production assets.
4. Establish datatext/anchor destinations, then complete the gameplay HUD incrementally. Review each module against the centered Combat Lens composition and iterate actual complete layouts as soon as enough modules exist.
5. Keep Adventure Center critical remediation and existing features healthy throughout; do not wait until its dedicated release to fix a blocking bug.

## 8. V3 graduation criteria

3.0 is earned when the owner can play with a predominantly TwichUI-owned interface in normal Forever gameplay, with the verified supported replacement surfaces working together, and can share an exceptionally authored layout with friends at different resolutions. Essential information remains available in all experience presets; optional artwork and sound make important moments feel special without obscuring gameplay. The product is reliable, measured and recoverable.

Publish an explicit replacement/coverage matrix (replaced, skinned, intentionally native, unsupported), supported dungeon/raid mechanics, performance evidence, known restrictions, setup/migration, support and rollback instructions. No requirement to recreate every obscure Blizzard window. Never represent unsupported functionality as available.

**Decision status:** The healer composition is an approved creative direction; detailed artwork, other roles, exact semantic treatments, release boundaries and all proposed features remain subject to feasibility, visual approval and scope review. This is a revised working plan, not an assertion that every visual effect or API is already supported. The roadmap should evolve as actual development evidence arrives.
