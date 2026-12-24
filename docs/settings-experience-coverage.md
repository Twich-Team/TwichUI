# V2.5 Settings Experience Overhaul — coverage matrix

Visual and experience acceptance is recorded separately in the [visual acceptance register](visual-acceptance-register.md), which also holds the 2.5 premium experience audit and its batches. A row here marked built or migrated is not accepted.

## Scope and source of truth

The current `TwichUI_Settings/TwichUI_Settings.toc` loads **70 registered routes: 43 root pages and 27 child pages**. This includes Home, Explore and What's New, as well as conditional feature providers. A static comparison of the TOC-loaded `K.Page` declarations and the [generated settings inventory](settings-modernization-inventory.md) found the same 70 unique stable keys. Runtime visibility continues to depend on each descriptor's `when` predicate and its parent. The older modernization tracker describes an earlier, smaller catalog.

The owner provisionally approved the clean-sheet architecture and representative workspace patterns. A new presentation is registered for every stable page key; the development build still retains explicit access to specialized previous-interface editors where configuration or direct manipulation parity is incomplete. The declaration-only load resolved 65 available routes in the existing fixture, while source coverage is 70/70 including conditional providers. Native evidence for the expansion and actual gameplay checks remain pending.

## Shared navigation and visual contract

Use the feature's own **Overview**, **Appearance**, **Behavior**, **Visibility**, **Layout**, **Rules** and **Sounds** destinations only when they have real content. Overview presents the main controls and status, Appearance changes the visual treatment, Behavior changes how the feature works, Visibility changes when or where it is presented, Layout changes its position and geometry, Rules configures conditional decisions, and Sounds configures audible feedback. Task-specific destinations are appropriate for an existing distinct editor or workflow (for example Known ammunition, Dungeon Tracker, Places, or Stat weights). Compact one-task pages can keep their settings together. Global appearance is a dedicated theme workspace and can use Colors, Typography, Textures, Effects, Sounds and Defaults directly.

Use one consistent horizontal destination strip and one title area per feature. Keep active destination, selected feature, parent/child relationship and keyboard focus visible. Preserve route keys for old launchers, slash commands, sidebar, Home, Explore, What's New, Quick access and feature shortcuts. Search must resolve stable setting IDs, reveal their actual destination and any containing disclosure, and provide a visible focus/highlight without altering configuration. Avoid empty destinations, redundant labels, stacked tab strips and duplicate settings. A specialized editor can use an internal list, canvas, inspector and local toolbar where the workflow requires them.

Reuse the approved Quiet Forged visual foundation, including the [settings design system](settings-design-system.md), [V2.4 stabilization](design-system/v2.4-stabilization.md), [shared components](design-system/shared-api.md) and [V2.5 editor glyphs](design-system/v2.5-editor-glyphs.md). Use dimensional materials, shared glyphs, typography and semantic states, with restrained separators and progressive disclosure. Fit primary actions and readable content at supported window sizes and scales, with scrollable detail, deliberate focus, meaningful disabled/empty states, and preview or sample states where they aid decisions. Keep status and previews accurate, and clearly label simulated examples. Existing immediate/deferred/reload behavior and user-set artwork/theme overrides remain authoritative.

Patterns used below:

- **Compact** — purposeful form with primary controls at the top and secondary detail as needed.
- **Visual** — preview and grouped controls, with sample selection and clear controls for layout and appearance where available.
- **Collection** — list or table, selection, details and explicit collection actions, with an instructional empty state.
- **Major** — a substantial multipurpose feature, with coherent task destinations and contextual editors.
- **Management** — a profile, system or global workspace organized around status and explicit actions.

## Coverage matrix

The [current cloud handoff route status](settings-center-handoff.md#route-status-and-outstanding-parity) and the latest batch table at the end supersede historical row status/evidence. The 70-row matrix retains the original declaration inventory and detailed parity checklist.

The destinations are intended groupings (in player-facing language), not new saved settings. A child uses its existing route key even when the destination label is normalized. The final column names the feature-specific parity surface to audit against the generated inventory, owner APIs, [settings capabilities](settings-capabilities.md) and existing contract fixture. The implementation column identifies the new presentation source. The existing descriptor controls actual availability. Registry declaration counts are from the lightweight load, not a claim of interaction parity.

| Stable root / child route | Intended configuration scope | Pattern | New presentation | Preserved configuration / interaction surface | Legacy dependency or limitation | Expansion native evidence |
|---|---|---|---|---|---|---|
| `overview` | Overview, Behavior, Layout, Sounds | Management | `center/Home.lua` | 2 setting IDs in declaration load. Home, welcome/help, commands, layout setup, accessibility, media, login and the complete interface-sound enable/level/event/preview controls. | Home help and global actions under Detailed settings; existing Layout Setup stays separate. | Pending consolidated capture |
| `explore` | Overview | Management | `center/Home.lua` | 0 setting IDs in declaration load. Workspace discovery, feature cards, status and opening each available feature. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `whatsNew` | Overview | Management | `center/Home.lua` | 0 setting IDs in declaration load. Release changes with working related-feature routes. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `mapToolbar` | Overview | Compact | `center/InterfaceCombat.lua` | 3 setting IDs in declaration load. Map toolbar, NPC search and filter controls with the Party pins and toolbar dependencies. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `worldMap` | Overview, Behavior, Appearance | Compact | `center/InterfaceCombat.lua` | 8 setting IDs in declaration load. Enable and status, zoom/pan/smoothing, controls, unexplored treatment, terrain detail, current view and reset. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `worldMapPlaces` (`worldMap`) | Places | Compact | `center/InterfaceCombat.lua` | 6 setting IDs in declaration load. Marker category toggles, labels, sizes, opacity, map actions, coverage and reset; retain map-exploration route. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `targetArt` | Overview, Appearance, Layout, Rules | Visual | `center/InterfaceCombat.lua` | 19 setting IDs in declaration load. Classifications and artwork assignments, style/fitting, native-frame overlap, per-art and global placement, opacity/layer and legacy recovery. | Native visual artwork choices, rarity preview and appearance settings. | Pending consolidated capture |
| `classPortrait` | Overview, Appearance, Layout | Visual | `center/InterfaceCombat.lua` | 8 setting IDs in declaration load. Class-specific art and integration status, enable, automatic fit, offset/size/layer, preview and reset. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `healerWatch` | Overview, Appearance, Behavior, Visibility, Chat phrases, Diagnostics | Visual | `center/Healer.lua` | 69 actionable mapped descriptors including custom preset and particle preview. | Renderer-backed sample scenarios, clickable areas, phrase editing/test and live diagnostics in workspace; native manual interactions pending. | Combat capture pending |
| `buffBack` | Overview, Visibility, Replies, Appearance | Visual | `center/CombatFavor.lua` | 40 actionable mapped descriptors. | Inert original list renderer, source toggle, return spells, replies and row styling/position; actual spell clicks remain gameplay. | Combat capture pending |
| `mage` | Launchers, Refreshments, Shares, Selling, Bag review, Appearance | Visual / collection | `center/CombatMage.lua` | 36 actionable mapped descriptors on Mage; includes custom safety-confirmed marking status and item exclusion editor. | Mage-only; actual trade/selling controls and shared service scope retained. | Conditional native capture |
| `refreshmentShares` (`mage`) | Shares | Collection | `center/CombatMage.lua` | Same Mage workspace with party/raid share and reserve editor using existing controller. | Stable child route and direct sidebar parent navigation; actual trade separate. | Conditional native capture |
| `classBars` | General, Layout, Appearance, Border, Resources, Effects | Visual | `center/CombatResources.lua` | 56–81 actionable mapped descriptors across nine class-specific registries. | Existing rendering/effects and resource-specific overrides; isolated empty/partial/full samples. | Combat capture pending |
| `classBarsLayout` (`classBars`) | Layout | Visual | `center/CombatResources.lua` | Shared class root; positioning, spacing, geometry, scoped reset. | Direct tab redirect and exact setting focus; actual placement pending. | Combat capture pending |
| `classBarsLook` (`classBars`) | Appearance | Visual | `center/CombatResources.lua` | Shared class root; fill/text/border and resource-specific style. | Same persistent preview across route changes. | Combat capture pending |
| `classBarsEffects` (`classBars`) | Effects | Visual | `center/CombatResources.lua` | Shared class root; effects and test/reset. | Existing renderer-backed samples with cleanup. | Combat capture pending |
| `barGlows` | General, Conditions, Action bars | Visual | `center/CombatGlows.lua` | 41 actionable mapped descriptors. | Actual glow renderer and isolated action button sample. | Combat capture pending |
| `barGlowsSpells` (`barGlows`) | Catalog, look, alerts, custom entry | Collection | `center/CombatGlows.lua` | Existing category and per-entry controllers, style, conditions, quantity, sounds, add/remove/reset. | Integrated shelf, canvas and inspector, Fit/Actual, scoped confirmation and selected entry preview. | Combat capture pending |
| `executeRange` | Threshold & locations, Appearance | Visual | `center/CombatResources.lua` | 10 actionable mapped descriptors. | Real decoration samples and provider/protected-health details. | Combat capture pending |
| `echoesOfFaith` | Overview with sounds, Design, Party sprite, Visibility & layout | Visual | `center/CombatEchoes.lua` | 37 actionable mapped descriptors. | Actual model and Dawnweaver artwork; isolated states plus a looped on-screen preview from Design. | Combat capture pending |
| `fishing` | Overview, Assistance, Presentation | Visual | `center/AdventureEconomy.lua` | Conditional provider. Binding controls, session tracking, fishing assistance, estimated values, Fishing Mode, interface fading, HUD visibility/look/placement and previews; retain launcher enable/availability semantics. | Three visual mode choices and existing fishing settings; manual secure key and recovery behavior pending. | Pending consolidated capture |
| `chronicle` | Overview, Behavior, Sounds | Compact | `center/AdventureEconomy.lua` | 12 setting IDs in declaration load. Private character journal, automatic entry preferences, opening sound, opening journal and appearance links. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `chronicleLook` (`chronicle`) | Appearance | Visual | `center/AdventureEconomy.lua` | 36 setting IDs in declaration load. Window/background/border/typography/controls/accents, saved appearance overrides and reset; journal records remain independent. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `adventure` | Overview, Group Finder | Major | `center/Adventure.lua` | 17 setting IDs in declaration load. Adventure Center enable/entry, after-run settings, Group Finder, recruitment sound and private Player Journal preferences, navigation to existing workspace functions. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `adventureTracker` (own destination) | Dungeon Tracker | Visual | `center/TrackerEditor.lua` | 0 setting IDs in declaration load. Hosted tracker editor, its content, state, placement and preview actions, using the existing tracker model. | TwichUI Canvas: direct selection, drag, resize, row controls, context menu, contextual inspector, undo/redo, preview mode; Data Broker host previews remain available. Client check pending. | Pending consolidated capture |
| `adventureTrackerLook` (`adventureTracker`) | Tracker appearance and placement | Visual | `center/TrackerEditor.lua` | 0 setting IDs in declaration load. Tracker appearance controls (including provider-managed background, border, text and layer), scoped preview and reset. | Same workspace as `adventureTracker`, opened with the background selected. Client check pending. | Pending consolidated capture |
| `pins` | Overview, Behavior, Visibility, Sounds | Compact | `center/AdventureEconomy.lua` | 17 setting IDs in declaration load. Party pins/waypoint commands, placing/showing, broker/data bar, sound and related appearance links. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `pings` (`pins`) | Pings | Compact | `center/AdventureEconomy.lua` | 13 setting IDs in declaration load. Ping marker/sound, recent pings, previews and resets; preserve explicit sharing action. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `pinsLook` (`pins`) | Appearance | Visual | `center/AdventureEconomy.lua` | 30 setting IDs in declaration load. Data-bar menu, map text, pin window and new-pin window style settings. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `navigation` | Overview, Behavior, Visibility, Sounds | Compact | `center/AdventureEconomy.lua` | 17 setting IDs in declaration load. Start and end route, transport/flight preferences, display, arrival behavior and arrival sound. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `navigationLook` (`navigation`) | Appearance, Layout | Visual | `center/AdventureEconomy.lua` | 25 setting IDs in declaration load. Frame and arrow, text, trails, theme and background/border, preview and geometry. | Canonical static navigation sample; existing dedicated arrow/trail placement actions retained. | Pending consolidated capture |
| `npcs` | Overview, Visibility, Appearance | Compact | `center/AdventureEconomy.lua` | 26 setting IDs in declaration load. NPC/vendor/trainer/service categories, map display, marker presentation and existing filters. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `npcsList` (`npcs`) | Your list and sharing | Collection | `center/AdventureEconomy.lua` | 5 setting IDs in declaration load. List management, sharing consent, checking game reports and removal scope. | Available registry controls; specialized list/share editor remains. | Pending consolidated capture |
| `npcsKnowledge` (`npcs`) | World Knowledge | Collection | `center/AdventureEconomy.lua` | 0 setting IDs in declaration load. Hosted knowledge editor, service search/filter, selection and details with existing local data boundaries. | Searchable native knowledge list; specialized filters, record sharing/removal remain. | Pending consolidated capture |
| `guildLocations` | Overview, Visibility | Compact | `center/AdventureEconomy.lua` | 2 setting IDs in declaration load. Sharing/Invisible/Off, related local view and status, guild-only publication conditions and expiry. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `restedxp` | Overview, Appearance, Behavior, Visibility, Layout | Visual | `center/AdventureEconomy.lua` | 63 setting IDs in declaration load. Guide window, map waypoint, window/background/border, all per-text/step/header/footer/spacing/scroll appearance, arrow, timer bars and conditions. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `lootRolls` | Cards, Countdown, Victory | Visual | `center/EconomyRules.lua` | Existing card, placement, content, countdown and victory settings; renderer-backed samples. | Conditional provider; controls preserved, actual card actions pending native gameplay. | Consolidated economy capture pending |
| `lootRules` (`lootRolls`) | Rules, Automatic rolling | Collection | `center/EconomyRules.lua` | Actual priority and nested condition controllers, rule creation, context controls, scoped validation and sample card. | Immediate-save semantics retained; protected gameplay and pointer interactions pending. | Conditional capture pending |
| `restock` | Behavior, Items, Appearance | Visual / collection | `center/EconomySupport.lua` | 16 actionable root/child descriptors mapped in declaration load; existing purchasing/confirmation and preview. | No real purchases in capture. | Consolidated economy capture pending |
| `restockItems` (`restock`) | Supplies | Collection | `center/EconomySupport.lua`, `center/CollectionEditors.lua` | Shared bag item picker, class reagents, target/carried/short quantities and priority order. | Same root workspace; actual merchant interaction pending. | Consolidated economy capture pending |
| `junkMarking` | Rules, Marking & service, Protections | Collection | `center/EconomyRules.lua` | Existing draft session, templates, nested condition tree, undo/redo, inspection/survey, Never mark list and service guards. | Conditional Workshop provider; actual marking and pointer checks pending. | Consolidated economy capture pending |
| `workshop` | General, Selling, Tooltip designer, Market data, Crafting & shopping | Major | `center/EconomySupport.lua` | Existing experimental consent, prices, Auction House preferences, integrated actual tooltip draft editor, market and planning controls. | Tooltip provider may require explicit enabled Workshop load; no automatic scans. | Conditional native capture pending |
| `magicInventory` | Rules, Destinations, Protections, Guild arrangement, Sharing | Collection | `center/EconomyMagic.lua` | Flat filter semantics, priority scroll/drag, validated drafts, actual item selector, test model, destination and protected list management, guild reserved slot editor. | Specialized existing live guild preparation/execution tools remain accessible; no synthetic writes. Long-list drag uses scroll and absolute arrows. | Consolidated economy capture pending |
| `goldLedger` | Collected mail gold, What the ledger records | Compact | `center/EconomySupport.lua` | One setting control plus read-only recording status. Replaces the `auction` route after the legacy selling tab was removed ([audit](auction-house-legacy-audit.md)). | Native capture pending. |
| `gear` | Overview, Behavior, Visibility | Compact | `center/QualityRules.lua` | 9 setting IDs in declaration load. Tooltip hints, bag marks and loot hints, class/talent defaults and Stat weights link. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `statWeights` (`gear`) | Stat weights | Collection | `center/QualityRules.lua` | 0 setting IDs in declaration load. Hosted class/talent selection, all stat weights, editors and scoped reset. | Native rank editing and drag, numeric weights; drag from unranked chips/full table remains. | Pending consolidated capture |
| `notifications` | Overview, Behavior, Visibility, Sounds | Compact | `center/QualityRules.lua` | 14 setting IDs in declaration load. Accessibility and zone/training/friend/party-death events, text, timing/sound, previews and appearance link. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `notificationsLook` (`notifications`) | Appearance | Visual | `center/QualityRules.lua` | 16 setting IDs in declaration load. Card typography, divider, accent/backdrop, preview and scoped reset. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `reminders` | Collection with selected-item Appearance, Sound & glow, Placement, Test and Edit conditions | Major | `center/Foresight.lua`, `ForesightConditions.lua`, `ForesightAppearance.lua` | Preserve authored reminders, selected-item editor, plain/designer modes, artwork/templates, conditional logic, preview/placement, audio, advanced settings, enable/reset/share and approved draft safety. Local task labels may remain where they orient the builder. | Integrated nested condition groups, draft transactions, scenario/appearance and sharing, with actual placement/sharing and 1080p pending. | Approved benchmark; see Foresight record |
| `ammoCustom` (`reminders`) | Known ammunition utility action | Collection | `center/Foresight.lua`, `center/CollectionEditors.lua` | Integrated custom arrow/bullet registration, type, item-ID/link resolution, edit/remove and validation. | Existing item registration/edit/removal and subordinate route; actual item and sharing operations pending. | Foresight review |
| `qol` | Overview, Behavior, Visibility | Compact | `center/QualityRules.lua` | 22 setting IDs in declaration load. Summon/resurrection/release/duel/invite conveniences, shortcut button, Group Finder zones, error and speech filters, resource/item sparkles; preserve restrictions and per-toggle availability. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `markers` | Overview | Compact | `center/QualityRules.lua` | 0 setting IDs in declaration load. Master feature preference/status and entry to all three marker surfaces. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `markersTarget` (`markers`) | Target markers | Collection | `center/QualityRules.lua` | 4 setting IDs in declaration load. Target marker options and key bindings, distinct clear/unbind actions. | Direct cycle ordering and precision; advanced key capture remains. | Pending consolidated capture |
| `markersWorld` (`markers`) | World markers | Collection | `center/QualityRules.lua` | 2 setting IDs in declaration load. World marker options and key bindings, protected-action gating. | Direct cycle ordering and precision; advanced key capture remains. | Pending consolidated capture |
| `markersBar` (`markers`) | Marker bar | Visual | `center/QualityRules.lua` | 18 setting IDs in declaration load. Modifier/key, marker selection, location/visibility, size/look and placement preview. | Specialized hosted editor remains reachable through explicit previous settings link. | Pending consolidated capture |
| `chatClean` | Overview, Behavior | Compact | `center/QualityRules.lua` | 1 setting IDs in declaration load. Enable, built-in filters, custom and live/test entry points, statuses and reset. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `chatCleanChannels` (`chatClean`) | Channels | Collection | `center/QualityRules.lua` | 0 setting IDs in declaration load. Hosted per-channel and built-in filter choices, recommended defaults and validation. | Specialized hosted editor remains reachable through explicit previous settings link. | Pending consolidated capture |
| `chatCleanRules` (`chatClean`) | Rules | Collection | `center/QualityRules.lua` | 0 setting IDs in declaration load. Hosted word/pattern editor, channels for each rule, enabled state, ordering and validation. | Native create/edit/enable/remove, reorder drag; per-channel scopes and complete pattern preview remain. | Pending consolidated capture |
| `chatCleanLive` (`chatClean`) | Live view | Collection | `center/QualityRules.lua` | 0 setting IDs in declaration load. Hosted recent message/test/preview surfaces, filters, clear actions and memory/privacy boundaries. | Bounded live capture and tester; automatic collection stops on hide and is off in review. | Pending consolidated capture |
| `food` | Single configuration page | Compact | `center/Food.lua` | 20 setting IDs in declaration load. Enable, item preference/selection, click-only food/drink buttons, placement/unlock, appearance, preview and resets. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `camping` | Overview, Behavior, Visibility, Appearance, Layout | Major | `center/QualityRules.lua` | 78 setting IDs in declaration load. All profession/item categories, Eat button, bar content and visibility, position/size/style, previews and scoped resets. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `campingRest` (`camping`) | Sleeping bag bar | Visual | `center/QualityRules.lua` | 26 setting IDs in declaration load. Bar enable/style/size/position, notches, border, text and end condition. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `hazard` | Overview, Rules, Sounds | Compact | `center/QualityRules.lua` | 8 setting IDs in declaration load. Enable, alert categories, volume, built-in rules, preview and reset. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `hazardRules` (`hazard`) | Rules | Collection | `center/QualityRules.lua` | 0 setting IDs in declaration load. Hosted alert rules, conditions, validation, ordering and existing customization. | Native create/edit/duplicate/test/remove; detailed overlap validation remains. | Pending consolidated capture |
| `cozyBag` | Overview, Behavior, Appearance, Layout | Compact | `center/QualityRules.lua` | 5 setting IDs in declaration load. Guide opening, lock/move/reset, availability notice, character progress, launcher visibility/style/placement and both previews. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `globalAppearance` | Theme, Sounds & motion | Management | `center/Appearance.lua` | 18 setting IDs in declaration load. Shared palette roles, font selectors, window material, direct accessibility/interface-sound controls, preview and Restore Quiet Forged, using existing global/profile scope and override values. | Shared theme picker, typography/material, noncommitting sound audition; extra registered settings available via Details. | Pending consolidated capture |
| `skins` | Overview | Compact | `center/System.lua` | 3 setting IDs in declaration load. EllesmereUI and supported-addon status, Attune/Dungeon Journal/WhatsTraining skin choices and RestedXP link; preserve absent-addon disabled states and apply/restore. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |
| `sharing` | Overview, Sending, Received, Backups | Management | `center/Profiles.lua` | 4 setting IDs in declaration load. Enable/acceptance, shipping transport, transfer state, configuration review, received setups and explicit application, backups/recovery, group/version checks and saved-data explorers. | Current scoped sharing entry points; full sharing/transport and backup editors remain. | Pending consolidated capture |
| `profiles` | Overview, Profiles, Recovery | Management | `center/Profiles.lua` | 3 setting IDs in declaration load. Current character assignment, create/duplicate/copy/rename, deletion/reset confirmation, recovery and affected-character context. | Active/selected/default distinct; existing confirmation, rename/restore workflows; advanced assignment, delete/reset remain. | Pending consolidated capture |
| `troubleshooting` | Overview, Integrations, Diagnostics | Management | `center/System.lua` | 0 setting IDs in declaration load. Status and reload state, optional integrations, copy/report, performance/support, layout setup, opt-in temporary tracing and collected records. | Registry controls available via curated groups or Detailed settings; runtime parity pending. | Pending consolidated capture |

The 2026-12-22 reorganization adds the `tooltips` root (`center/EconomySupport.lua`: `gearHints`, `gearReveal`, `adventureRatingTooltips`, item value designer) and changes group placement; see [settings-information-architecture.md](settings-information-architecture.md). Native capture pending.

## Optional and conditional context

The 70-row catalog is the union of the existing stable declarations, including provider-dependent routes. Use the existing page descriptors to determine availability. In particular:

- `mage` requires `R.MageTravel.ForPlayer()` and the Travel provider. `refreshmentShares` also requires its owned workspace frame. Class-specific resource, equipment and effect controls must retain their existing class/spec gates; no synthetic Mage catalog can establish the controls for every character context.
- `fishing` checks its Fishing launcher. `workshop` and `junkMarking` check `R.WorkshopLauncher`. Preserve the launchers' optional-addon status, and Workshop's explicit experimental opt-in, including the installed, unavailable and disabled states. `lootRolls` and `lootRules` depend on the loot feature and card providers. `ammoCustom` requires the ammunition provider. Do not create a destination on an unavailable page.
- Visual, collection and management providers have their own predicates and fallback/status sections, including target/class portrait, Healer Watch, Return the Favor, class bars, bar glows, Chronicle appearance, map tools/places/navigation/NPCs, Guild Locations, marker pages, RestedXP, Restock, Chat cleaning, Camping's rest bar, Hazard, Gear stat weights, Magic Inventory, Reminders, Global appearance, Cozy Bag, and diagnostics. Keep the original predicate at route resolution; parent availability must also be observed. Optional integration status (such as EllesmereUI and RestedXP) is distinct from whether the settings route exists.
- `adventureTrackerLook` remains a registered child even if its tracker look provider is absent. Its build has an explicit unavailable-state message in that case. The generated inventory has just its fallback header, so compare with the populated provider in addition to the synthetic catalog. Hosted editor lists, inspector fields, dynamic controls, and separate owner-managed companions likewise require source-based review and a populated fixture.
- Several older feature roots use one task label for their original landing tab (`worldMap` Zoom, `pins` Pins, `lootRolls` Loot cards, `camping` Camping bar, `npcs` On the map). The registry's key is the entry contract. The intended destination label can change without losing that route or creating a second registered page for the same feature. Preserve the three existing Adventures routes including their parent (`adventure`) as distinct deep-link targets.
- The TOC includes helper files such as Reminders designer/placement/catalog, Workshop Worth/Junk, Junk Session/Builder, and Magic Inventory drag/guild. They support the registered experiences rather than independently registering settings routes. Keep their entry actions and owning editor models reachable during migration. The layout wizard, sharing/review and backup controllers, and other standalone functions remain separate workflows reached through their existing capabilities.

## Configuration parity and evidence required per row

1. **Inventory and navigation.** Compare all existing declared control and section IDs from the generated inventory with the new destination mapping. Audit the complete hosted editor source where descriptor controls are absent. Record which destination or retained editor owns every ID or action. Exercise direct route, sidebar, search result (including a formerly collapsed/advanced control), associated existing launcher and returning to the feature. Check that the page title, active sidebar feature and selected destination agree. Check disabled-provider routes, search-empty/no-result behavior and parent visibility.
2. **Configuration.** Compare the original settings contract's saved destination, getter/setter, accepted values, defaults, dependency gate, reset scope, profile ownership and effective value with the new control. Preserve explicit false/zero/empty values, profile changes, unavailable/reload-deferred behavior and legacy saved data. Exercise representative non-default values, valid and invalid input, disabled parents, a reset and reopen on synthetic or owner-authorized disposable data. Preserve existing capabilities and review/confirm flows. Hosted operations need their own acceptance cases for selection, add/edit/delete, reorder, draft cancel, preview, reset and explicit action where applicable. Do not infer parity from the presence of a control or a cosmetic screenshot.
3. **Experience.** Capture a native before-and-after for the appropriate pattern and the feature at typical and minimum supported dimensions, including populated, empty, selected, disabled and relevant preview/editor states. Inspect label/truncation, footer reachability, scroll/focus behavior, feedback states, destination selection, coherent hierarchy, typography and materials. Verify reduced motion, read-only/gameplay restrictions, cleanup when navigating or closing, and behavior when opening the feature again. Evaluate any manual protected gameplay or multi-client action separately.
4. **Record acceptance.** Keep the exact source/capture identity and named evidence for each row under the established [development review workflow](testing.md#live-client-review). Record descriptor/source comparison, focused functional verification, native screenshot review, real-client behavioral checks and any owner-dependent manual case separately. Mark parity verified only after the complete old control/action surface is accounted for and evidence is available. Owner approval of the representatives precedes the deferred redesign; release approval remains separate.

The existing `tests/test_settings_contract.lua` fixture provides a useful metadata and saved-data oracle for its recorded providers. A read-only comparison found 65 fixture route keys, five fewer than the generated inventory (`fishing`, `junkMarking`, `lootRolls`, `lootRules`, `workshop` are absent). Their configuration parity requires provider-aware checks in addition to the existing contract. Preserve the existing fixture and evaluate any intentional presentation-only contract changes explicitly during later approved verification, alongside the saved-value and reset assertions. No fixture regeneration or test suite, simulator, CI, native captures or gameplay checks were run for this coverage document. Matrix coverage is statically checked against the catalog; V2.5 configuration parity, native visual review and owner acceptance are pending.

The representative implementation uses stable registered page/row keys and a shared flat destination list. A declaration-only load with the existing metadata fixture and Fishing launcher resolved all nine representative routes, matched all 811 baseline setting identifiers, kinds, value types and defaults, and matched 47 available section headers to their destinations. Adventure Tracker appearance had its existing unavailable-provider fallback in that lightweight environment. The search index resolved the mana bar texture to Appearance and Textures. No setters, formal regression suite, simulator, or CI ran. Native UX, populated tracker parity, and hosted-editor interaction approval are still pending.

The second representative revision replaces the former Healer Watch and Fishing task strips, the Food and Drink destinations, eight Adventure tabs, and Global Appearance subdivisions with the workspaces above. Selected preview components reveal the original setting views in a contextual inspector when the window has room. The updated loading check matched 811 baseline identifiers, types, kinds and defaults and all 49 available representative headers. This verifies declaration compatibility only. The native client remains the visual and interaction authority. The expansion now registers all 70 source routes; specialized legacy dependencies remain identified above.

### Direct-manipulation audit

The owner identified an interaction regression in the representative Dungeon Tracker. The replacement workspace now reuses the existing virtual drag lifecycle and tracker layout controller. Components can be dragged from the list or its rendered preview to another component, a row, or an alignment target; authored ghost, insertion and drop cues indicate the proposed placement. Undo/redo holds at most 30 prior layouts per tracker surface and resets history when the underlying profile or layout changes. Precision controls and the existing Data Broker host preview remain available. Actual pointer manipulation, protected gameplay behavior and undo/redo are pending native review. Automated drag poses show transient ghost/insertion evidence and compare the saved layout before and during the pose.

The same audit restored native ordering in Magic Inventory, marker cycles, top-level reminder conditions, chat rules and ranked gear stats through the shared `C.ReorderList` component and their authoritative controllers. Magic Inventory uses a synthetic list for the review pose, with no actual transfer or priority change. Marker, reminder, chat and ranked-stat drag poses use actual available rows with noncommitting visual feedback; a collection without two usable entries reports the pose unavailable. Class resource previews support direct element selection and the existing on-screen drag/positioning workflow. Target artwork selection uses an illustrated gallery. Rule builders with nested group-to-group transfers, full per-spell override editing, dragging unranked gear stats, and specialized transfer destinations are remaining deliberate parity gaps; their existing full editors stay accessible. Loot Rules and restocking previously used priority arrows; these are preserved, as is restock bag-item insertion. The user must approve complete interaction parity before the previous settings implementation can be retired.

### Premium editor checkpoint — V2.5 (development)

The latest owner evidence package `ad41300a6b93` contained 97 of 98 requested native captures. The missing Chat Cleaning drag pose failed to open. The 128,000-byte recorded report was truncated. The previous package is visual evidence for the earlier candidate, with 98 passing cases, one failed case, zero new TwichUI errors or blocked actions, zero settling timeouts and 222 Lab callback overruns. Its complete source and physical-resolution facts could not be recovered from that truncated report.

The new candidate uses the following editor families. Existing setting identifiers, controller APIs, profile persistence and explicit confirmations remain authoritative.

| Workspace | Current implementation | Remaining parity or dependency |
| --- | --- | --- |
| Dungeon Tracker | Larger live canvas, fit/detail/actual zoom and panning, enlarged preset examples, direct insertion/reordering and row/alignment targets, bounded undo/redo; contextual appearance and broker previews | Actual pointer and history operation verification, narrow native display review |
| Reminders | Nested condition library, ALL/ANY groups, contextual condition editing, within-group dragging, group-to-group inspector moves, preview | Full designer transactions, cross-group pointer dragging, artwork, sounds, scope, glow, placement, sharing and live diagnostic testing |
| Junk Marking | Shared tree with validated rule drafts, nested groups, editing, ordering, undo/redo and save; review uses isolated data | Bag survey/test, artwork, templates, deletion/management and unsaved-draft navigation behavior |
| Loot Rules | Shared tree, existing templates, nested conditions, roll/display action, delay, copy, rule ordering, synthetic sample evaluation | Condition drag ordering and duplication require controller support; advanced item discovery and full template management remain |
| Magic Inventory | Priority drag list and local validated transfer rule editor with existing destinations, inclusions/exclusions and filters | Destination creation, guild-bank arrangement, detailed item browser/list and test preview |
| Chat Cleaning | Real filter editor, direct rule ordering, isolated multi-rule review fixture | Individual channel scope and matching preview |
| Restocking | Illustrated client-known item browser, bag drop, inline target quantity, enable/remove and priority drag | General server-wide item name search; shared configuration workflow |
| Ammunition | Illustrated bag browse/drop, registration, classification and removal | Sharing through existing scoped workflow; broader item search |
| Hazard alerts | Spellbook/aura reference browser, inline alert fields, duplicate/remove, validation and sound test | Unlearned/unknown auras require a name, link or ID; full native overlap verification |
| Stat weights | Separate ranking/weight modes, inline numerical values, rank-from-weights, resets, drag from available stats and reorder | Drag ranked item back to available palette, detailed context and native pointer verification |
| Portraits, resource bars, glows, Echoes | Larger interactive previews, selected elements, authentic media and contextual controls | Custom glow registration/removal, individual inheritance controls and additional event effects remain via existing workflow |
| Notifications | Inherited or card-specific appearance sample, production typography/appearance styling and clickable element controls | Verify sample fidelity and real notification previews in client |
| Global appearance | Shared media selectors, sound audition without commit, directly accessible remaining semantic sound settings | Exact native preview and interaction behavior pending |
| Profiles and sharing | Selected/active/default status, guarded rename and snapshot restore actions independent of the legacy host, delete/reset actions, existing scope/receipt/backup flows and transfer status | Unified recipient and scope editor, receipt and transport workflows remain in established sharing windows |

The previous Settings renderer remains accessible for explicit parity gaps. No future feature placeholders were added. The replacement editor presentation is still pending owner visual and functional approval.

The focused `settingseditors` native review includes editor layouts, actual opened item/spell and appearance selectors, isolated fixture drag poses, exact search focus and profile/sharing screens. Drag poses record transient ghost/insertion cues and compare saved order/layout, with a distinct synthetic fixture flag where applicable. They do not establish actual pointer-driven behavior or gameplay. The developer report and collector now share a bounded 512,000-byte report limit, retaining up to four distinct suites; critical run identity facts precede per-pose facts.

Direct checks for this checkpoint: 65 available route declarations loaded with all affected profile/notification setting identifiers present; 328,864-byte generated report retained all sample diagnostics, including physical/source facts and last pose. Changed Lua files and packaging Python parsed. Native evidence and actual drag/drop, editor commit/cancel, protected gameplay, profile assignments and narrow-resolution verification for this candidate are pending the owner-started capture and focused native checks. No full regression suite or CI run during rapid visual development.

### Economy refinement and Adventure batch — next native checkpoint

| Routes | Updated workspace and preserved functionality | Outstanding verification |
| --- | --- | --- |
| `magicInventory` | Direct selectable priority shelf, persistent draft commands, visual multi-quality criteria, destinations, protections, expanded reserved-slot guild grid, isolated sample test and sharing. Flat filters remain authoritative. | Manual priority/slot gestures and actual native compact layout; specialized live transfers remain guarded. |
| `junkMarking`, `lootRules` | Shared selectable rule library, nested tree/condition library, meaningful artwork, direct inspection, rule tests, contextual actions, existing drafts or immediate save, protected items. Junk rules have no meaningful saved priority; loot rules retain priority and reorder. | Rule selection, drag, group operations and destructive confirmation in client; protected gameplay remains untested. |
| `lootRolls` | Contextual renderer-backed waiting and resolved victory examples; explicit preview and placement workflows remain. | Runtime sample animation and gameplay verification. |
| `restock`, `restockItems` | Scrollable supply priority with item picker, class suggestions, separate carried/shortage/target values and existing purchase confirmation. | Native sample and real item insertion/reorder; real purchase omitted. |
| `workshop`, `auction` | Compact market diagnostics, explanatory tooltips, real tooltip draft and drag editor, consolidated Auction configuration. | Native tooltip editing and conditional loaded state; no market scan/transaction. |
| `adventure`, `adventureTracker`, `adventureTrackerLook` | Task-specific Adventure and Tank Assist settings, actual atlas preview, original tracker canvas direct manipulation, preset and appearance controls. | Actual map/route editing and tracker pointer/history/placement verification. |
| `chronicle`, `chronicleLook`, `navigation`, `navigationLook`, `pins`, `pings`, `pinsLook`, `fishing` | Dedicated task tabs, private examples, existing preference IDs and action guards. | Native appearance selector and manual gameplay checks. |
| `npcs`, `npcsList`, `npcsKnowledge`, `guildLocations`, `restedxp` | Existing current Adventure customization, related collection and operational tools retained. | Specialized record workflows and optional integrations remain to be reviewed. |

The `adventuresettings` native capture selection covers the changed workspaces, open controls, fixture drag, exact-setting search and compact simulation. Its screenshots, actual pointer interaction and physical-resolution verification remain pending. Existing V2.4 baseline and profile protections are retained.

## Latest batch: legacy dependency changes (candidate `2f4c76aa87a6`, not natively verified)

| Routes | Legacy dependency now |
| --- | --- |
| `food` | "Advanced settings" link to the previous window removed. |
| `npcsKnowledge` | "Manage records and sharing" link to the previous window removed. |
| `qol`, `gear`, `notifications`/`notificationsLook`, `cozyBag`, `camping`/`campingRest`, `chatClean` family, `hazard`/`hazardRules`, `markers` family, `statWeights` | Generic collection workspaces replaced by dedicated ones (`center/Quality*.lua`). |
| `markersTarget`, `markersWorld` | Key capture stays the existing popup (legacy-styled), now anchored to the Settings Center. |
| `magicInventory` | Live guild arrangement still opens the previous page. |
| `npcs`, `npcsList`, `guildLocations` | Unchanged; not refined. |

Capture selection: `qolsettings`.

## Canvas adoption

Every settings page uses one of three experiences (see [shared APIs](design-system/shared-api.md#three-settings-experiences)).

| Experience | Pages |
| --- | --- |
| Canvas | Dungeon Tracker, Marker Bar, Camping Bar, Sleeping Bag Bar, Food and Drink, Fishing HUD, Notification appearance, Navigation appearance, Restock question, Cozy Sleeping Bag guide button |
| Rule Studio | Foresight and the pages on the shared rule editor (junk marking, loot rules, Magic Inventory rules, chat clean-up rules, hazard alert rules) |
| Standard Settings | Everything else, including integrations, Profiles, Sharing, System and Stat weights |

A page that only renders on the Canvas is not migrated. "Native" means checked in the game; "Owner" means approved.

| Canvas consumer | Interactive editing | Writes to the running feature | Native | Owner |
| --- | --- | --- | --- | --- |
| Dungeon Tracker | Add, remove, drag rows and elements, parts, resize, undo, menus | Yes | Tested | Approved (reference) |
| Marker Bar | Add, remove, drag to reorder, whole/background/border, undo, menus, Design and Behavior | Yes (saved bar order) | Tested | Approved direction and editing |
| Camping Bar | Character-aware preview, filter, add, remove, drag, leave one object off, Design and Behavior | Yes (saved order) | Tested | Approved direction and editing |
| Sleeping Bag Bar | Select parts, show or hide the icon | Yes | Captured only | Not yet |
| Food and Drink | Select, show or hide each button; order is fixed | Yes | Captured only | Not yet |
| Fishing HUD | Select, show or hide each piece; size, plus list rows, order and value area | Yes | Captured only | Not yet |
| Notification appearance | Title, detail, divider, backdrop and whole card | Yes | Captured only | Not yet |
| Navigation appearance | Select and format | Yes | Captured only | Not yet |
| Restock question | Background, border and whole window on the real window with sample items; cannot buy | Yes | No | Not yet |
| Guide button | Size, opacity, add or remove the words | Yes | No | Not yet |

Not supported by the runtime and not offered: reordering camping objects inside one profession, per-marker size,
reordering the food and drink buttons, moving the Clear marker button from the end of the bar, and fonts, colors or
textures on the Fishing HUD pieces (their artwork is fixed). Map Toolbar has switches only and stays on Standard Settings.

### Registered route check

A cloud simulator pass opened all 70 registered pages with no errors, and every visible setting resolved to a control
from search. This is a load check, not native or visual verification.

Previous-settings entry points that remain on purpose: "Open classic settings" in Home's details, "Transport and
compatibility" on Sharing, and the guild task in Magic Inventory.

## Sharing and backups after consolidation

| Capability | Where it lives now | Status |
| --- | --- | --- |
| Send a setup, features, a saved setup or a reminder; choose addons; scan | Sharing, guided send | Built, awaiting owner acceptance |
| Receive, download, choose, apply, undo, restore | Sharing, guided receive | Built, awaiting owner acceptance |
| Saved setups, activity, trusted players, compatibility and recommended addons, preferences | Sharing tabs | Built, reviewed in `de20f0ca`, awaiting owner acceptance |
| Create, restore, undo, delete, export, import backups | Profiles, Local backups | Built, reviewed in `de20f0ca`, awaiting owner acceptance |
| Self test, saved data explorer, stored data | Troubleshooting | Launchers; the inspectors are still their own windows |

## Full acceptance evidence (`de20f0ca`, revision `224c1bf19afa`)

`/tuilab migration capture acceptance` now runs the whole set in one run. 117 of 119 screens were captured with no new Lua errors and all were reviewed; per-page results are in the [visual acceptance register](visual-acceptance-register.md). Gameplay behavior, secure actions, Mage tools, Refreshment Shares and two-client sharing remain unverified.

## Simulator-driven refinement (after `de20f0ca`)

All 119 screens were rendered with `tools/simlab/review.sh` (see [simulator lab](simulator-lab.md), which lists what the
renders cannot show) and reviewed against the native set. Changed since `de20f0ca`, none seen in the client:

| Screen | Change |
| --- | --- |
| World map | An example of the unexplored-ground, zoom-button and zoom-depth choices |
| World map places | The marker art at the chosen size, opacity and names; click a kind to toggle it |
| Quality of Life and Appearance categories | Each feature's sample and main switches under its card |
| Class resources | Sample magnified, and says when the bars are off |
| Adventure Center, Tank Assist | Drag a corner to size the map window; the width and height rows stay |
| Interface, Tooltips | An example of what the three switches add |
| Stat weights | The drag sample no longer draws over the exact weights |
| Sharing picker, target portrait, navigation appearance, ammunition picker, fishing keys | Defects from the full native review |

All 120 screens were then rendered with game art at 1920x1080 and 3440x1440 (commit `8ec3bcc9`) and reviewed. One
further fault showed: route lines spilled below the Tank Assist map, since clipped. The Tooltip Designer's selected line
and text states do not open in the simulator.

Profiles also gained a "Use for new characters" button, which closes the one `Redesign required` row.

A third pass changed these: category cards no longer put a question mark beside "Disabled" (the game showed it too);
chat channel columns are explained; a hazard alert says what you will hear; the Auction House sample is drawn with the
selling tab's own parts; and an unselected Tooltip Designer says what can be done. Foresight's secondary views, the
confirmation and the color picker were rendered and needed no change.

A fourth pass, from renders with game art, enlarged the Auction House sample and removed its scrollbars, gave wrapped
Tooltip Designer list entries a taller row, and widened the font list so long names fit. On the native list: coin icons
in the Auction House sample, and spell names and icons on Hazard alert rules (the simulator has no spell data).

Native checks needed for these: the two world map examples and their clicks; the category panels' switches and samples;
dragging the map size at the client's UI scale and confirming the real window takes the new size; the tooltip example's
wording; text fit everywhere (fonts differ in the simulator). Still unverified from before: gameplay and secure
behavior, two-client sharing, Mage tools and Refreshment Shares, Restock's fill and border screens.

Consolidated native capture: after deploying, run `/tuilab migration capture acceptance`, leave the screen alone until it
says it ended, `/reload`, and package as usual. It includes the new Tank Assist screen.

### Native review of `be5eeaec`

The full capture passed (120 of 120 screens, 121 of 121 cases, no new Lua errors or blocked actions). Coin icons in the
Auction House sample and hazard spell names and icons, which the simulator cannot show, render correctly. Fixed
afterwards, not yet seen in the client: the World Map sample's "+" button drew as a dot (one-sign buttons now keep less
padding, shared), the data bar tracker's "Painted layout" dropdown was cut off, and the chat cleaning channel tile now
summarizes long filter lists so every channel fits. `tools/package_design_review.py` refused runs of 100 or more
screens because it ordered them by name; it now orders them by number.

## Premium refinement pass (after `be5eeaec`)

Per-finding coverage is in [the refinement matrix](v2.5-premium-refinement-matrix.md). Every Settings Center page in the
121-screen acceptance set was reviewed against that brief. Feature areas and outcome:

| Area | Outcome |
| --- | --- |
| Home, Explore, category cards, search, What's New | Changed |
| Sharing and Profiles | Changed |
| Chat Cleaning, World Map, Hazard Alerts, Action Bar Glows, Pins and Pings, NPC Knowledge, Journey Chronicle | Changed: workspaces |
| Dungeon Tracker and other Canvas editors | Changed: zoom, duplicate buttons |
| Class Resources, Notifications, Gear, Fishing, Auction House, Markers, Troubleshooting | Changed: smaller fixes |
| Healer Watch, Return the Favor, Execute Range, Echoes of Faith, Loot Rolls, Restock, Junk marking, Magic Inventory, Workshop, Quality of Life, Appearance, portraits, Map Toolbar, Tooltips, Navigation, Camping, Sleeping Bag, RestedXP, Guild Locations, Adventure Center | Reviewed; no change or deferred items only |
| Foresight | Left unchanged (approved benchmark) |

None of these changes has been seen in the game client.


## 2.6 Layout Studio (not visually approved)

| Route | Page | State |
|---|---|---|
| `layoutStudio` | Layout Studio: layouts, presets, share codes, Open Unlock Mode | Built, simulator render only |
| `interfaceOwnership` | Interface ownership: who draws and places each piece | Built, simulator render only |

Editor and limits: `docs/unlock-mode.md`.
