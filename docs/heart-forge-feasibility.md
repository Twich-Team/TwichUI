# Heart Forge feasibility and First Forging

**First Forging visual gate open.** The overseer approved the TwichUI-owned, library-neutral core after reviewing Phase 1. This document preserves the Phase 1 native evidence and records the First Forging prototype below. Production acceptance remains gated.

## Build and scope

- The phase branch is `dev/heart-forge-feasibility`, based on the merged TwichUI 2.10 source at `d0596c8098ac0241f52ea47cdf776772f4ccf2eb` (tree `1f5750f3043326c82c82609028ab1fbec41b7b43`). Its tree matches the attached audit's `1e0c185d` exactly. The subsequently published v2.10.0 tag points to that exact merge. [2.10 merge](https://github.com/Twich-Team/TwichUI/pull/205), [v2.10.0 release](https://github.com/Twich-Team/TwichUI/releases/tag/v2.10.0)
- The native test host is the installed Forever client `1.60.1.71619`, interface 16001. API references were read at `2b3f09328bec9bc7ccc08aa3a15090d0307d86ac`. The installed development build was initially stamped `f461a31f9046-dirty-highlights-24331330dc70`. The Observatory pair reports version 2.10.0 with installed TOC stamp `a521d5070fea`, which differs from the release tag. A post-capture comparison against the branch matched all 110 Lua/XML files in Diagnostics and the two staged labs, and 492 of 493 in Core, ignoring line endings. The sole Core difference was the vendored LibDeflate file. Keep the declared stamp and file-match evidence with the capture. [Build-matched API declarations](https://github.com/Gethe/wow-ui-source/tree/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated)
- The lab command loads the optional test code. Starting it adds a separate player-only hit area and instrument beside the native UI. Stop removes its event subscriptions and shared click registration, with protected cleanup deferred until combat ends. The suppression experiment tests only a synchronous alpha and mouse-click roundtrip. It skips uncertain or shared native hierarchies. The prototype is confined to the two development addons.
- The attached decision was used as an audit reference. The current request authorizes the feasibility experiment, and the owner separately authorized staging the probe in the installed development labs.

## Forever capability matrix

Runtime observations belong in the evidence package. API declarations establish the contract, and a successful setter call establishes sink eligibility. Visual agreement and physical clicks require separate observation.

| Area | Forever contract and probe | Native verdict |
| --- | --- | --- |
| Probe startup | The first owner-run start on Forever failed at `DesignTheme:Color` because the probe requested the undefined `text` token. Both call sites now use `bodyText`. A failed panel build leaves the probe hidden and the next start rebuilds it. | Initial native failure reported by owner and reproduced offline using the shared theme. The owner's 3440×1440 screenshot confirms the corrected probe started successfully. |
| Secure target and context menu | Player-only `SecureUnitButtonTemplate`; native target and togglemenu attributes; no simulated protected clicks. | Owner confirmed physical left-click targeting and right-click menu both out of combat and in combat. The combat run observed 22 target-change events during lockdown. |
| Click casting and coexistence | `R.BindingClicks.Register/Unregister` on the probe only. Test an existing binding, unmodified target/menu and the active external binding setup individually. | The existing player and target displays render alongside the probe in the ultrawide capture. The probe started with shared click registration and stopped with successful unregistration. TwichUI middle-click casting initially failed with the party/raid flag and an empty target priority. The compiler reproduced the missing attribute. The owner added Mouseover first, confirmed a physical click cast, and reloaded. The saved binding confirms the new priority. External binding compatibility remains pending. |
| Combat lockdown, suppression and fallback | Reject start and suppression in combat, defer Stop. Snapshot and restore alpha/click state of a visible eligible stock frame in one command. Probe normally keeps both native player and cast UI available. | Stop deferred once during combat and completed after combat, with successful click unregistration. Both blocked/forbidden listeners registered and neither received a blocked-action event during the recorded combat pass. The player roundtrip first skipped in the Ellesmere configuration. With the affected Blizzard frames visible, the player frame and player cast bar each passed alpha and mouse-click suppression and restoration readback. Sustained suppression and taint-log review remain pending. |
| Health | `UnitHealth` and `UnitHealthMax` directly to native `SetValue` and `SetMinMaxValues`; classify accepted restricted payloads without storing them. Unavailable main health blocks start. | Restricted health reached the native sink out of combat and on 15 observed health events during combat. The screenshot confirms the initial fill. Visual agreement during health changes still needs a recorded comparison. |
| Power and form | Plain power identity from `UnitPowerType`, shared resource selection and color. Direct native power and max sinks include off-form druid mana. Combo points use the shared provider only with plain inputs. | 258 restricted primary power assignments accepted in the out-of-combat interaction run and 339 during combat. The initial fill renders. Form changes, off-form mana and target-bound combo points remain pending. |
| Incoming heals | `CreateUnitHealPredictionCalculator` / `UnitGetDetailedHealPrediction`. Total incoming heals on a labeled independent track. Native clamp flag to `SetAlphaFromBoolean`. | Six prediction events observed. Nine restricted range/value and clamp-indicator assignments succeeded out of combat, with 15 more in combat. Separate own/other and visual behavior need a controlled scenario. |
| Damage absorbs and overflow | Cap the separate damage absorb track to maximum health so a shield at full health can still appear. A native clamp indicator reports overflow above that cap. Does not measure overflow relative to missing health. | Two absorb events observed. Nine restricted range/value assignments and nine clamp-indicator assignments succeeded out of combat. The owner observed the lane fill during the follow-up shield test. The follow-up recorded two absorb events and five successful restricted range/value assignments. The combat run accepted another 15 restricted assignments. Visible overflow remains pending. |
| Healing absorbs | Independent labeled track and native clamp indicator. Verify simultaneous incoming healing and heal absorption with calculator defaults. | Nine restricted range/value and clamp-indicator assignments succeeded out of combat and 15 in combat. An applied heal absorb and simultaneous prediction remain pending. |
| Cast and channel | Event-selected `UnitCastingDuration` / `UnitChannelDuration`. Use `SetTimerDuration` with elapsed or remaining direction only for eligible opaque objects. Success, stop, fail and interruption event counts are recorded separately. | Three native elapsed cast timers accepted out of combat. The owner confirmed timed-heal progress, completion and movement cancellation in play. One native elapsed cast timer also succeeded in combat. Owner confirmed channel progress. The follow-up saved one accepted remaining-time timer out of combat and one in combat. Independent hostile interruption remains pending. |
| Last Stand | Native curve via `UnitHealthPercent("player", false, curve)` directly into `SetAlpha`. Static text also serves reduced motion. | The curve and alpha assignment succeeded out of combat and on 15 updates in combat. A low-health transition and reduced-motion visual check remain pending. |
| Wardglass and Cast Flow | Wardglass uses the static absorb material. Cast Flow tests a short neutral Motion fade after a terminal event on a displayed bar, with a reduced-motion bypass. | The owner observed the Wardglass track fill with a shield and exercised cast termination. The Cast Flow fade and reduced-motion behavior remain pending. |
| Artwork and scale | The packaged 256×32 RGBA bar library and 32×32 diamond are present. The four bar textures used by the probe match the approved library ZIP byte for byte in both the branch and the local game install. Probe uses Living Vitals, Forged Satin, Quiet Ink and Charcoal Track with the shipped diamond and native class icon as stand-ins. The approved Heart Forge bezel and per-class diamond sigil files were not in the supplied attachment or identified in the repository asset sets. | Native 3440×1440 capture shows the shared diamond, class icon, health and power fills, and the three labeled prediction tracks. 1080p and final-art review pending. |
| Performance | Observatory operation scope `heartForge.update`. No Heart Forge-owned OnUpdate or recurring timer. Motion runs the short fade through its shared active driver. | One native low-activity pair captured. The scoped probe cost was 0.226 ms over 15 calls. Repeat and active workload pending. |

Sources for sink and event contracts are the [unit declarations](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua), [status-bar declarations](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleStatusBarAPIDocumentation.lua), [prediction calculator](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitHealPredictionCalculatorAPIDocumentation.lua), [secure templates](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua) and [cast attachments](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_UnitFrame/Shared/PlayerFrame.lua).

## Architecture decision

| Criterion | TwichUI-owned native core | oUF 14.3.2 |
| --- | --- | --- |
| Forever support | Uses the Forever widgets directly and selects each element independently. | TOC declares interface 16001 and game type `camelot`. The pinned release includes Forever-specific code. |
| Secure lifecycle | Use the shared click compiler and build out-of-combat ownership around independently controlled player and cast adapters. | `Spawn("player")` calls `DisableBlizzard` before style initialization. The pinned player routine unregisters events and changes rolesets, with a Forever-specific PvP sound replacement. |
| Scope and restoration | Stock remains authoritative until the replacement clears health and interaction checks. Both can coexist in development. | The cast element can disable the stock player **and pet** cast bars. Default spawn also publishes its frame to `ClickCastFrames`. Integration would need control over suppression, click ownership and exact restoration. |
| Vitals and reuse | Native calculator and duration widgets, existing class-resource providers, Style, Motion and media. A small TwichUI adapter must own lifecycle and present each native outcome. | Mature elements, style registration and future group headers. Its health element uses the same native calculator and sinks. Its cast element also has player timing arithmetic and class power has numeric branches that would need restricted-context validation. |
| Feasibility outcome | Recommended for the player-only scope, conditional on native gate results. | Source comparison at `8114fd161d9cf473ff8cc6dab69b9d498eb67f3a`. No native spawn test was performed. The unmodified spawn path trips the ownership constraint by design, and there is no measured performance or capability advantage that justifies a patched dependency. |

[oUF tag and TOC](https://github.com/oUF-wow/oUF/blob/8114fd161d9cf473ff8cc6dab69b9d498eb67f3a/oUF.toc), [spawn and ClickCastFrames](https://github.com/oUF-wow/oUF/blob/8114fd161d9cf473ff8cc6dab69b9d498eb67f3a/ouf.lua), [suppression](https://github.com/oUF-wow/oUF/blob/8114fd161d9cf473ff8cc6dab69b9d498eb67f3a/blizzard.lua), [cast element](https://github.com/oUF-wow/oUF/blob/8114fd161d9cf473ff8cc6dab69b9d498eb67f3a/elements/castbar.lua), [class power](https://github.com/oUF-wow/oUF/blob/8114fd161d9cf473ff8cc6dab69b9d498eb67f3a/elements/classpower.lua)

## Unsupported or awaiting qualification

| Capability | Graceful alternative |
| --- | --- |
| Restricted directional Vital Echo, Wardglass formation/fracture, or Last Stand threshold events | Keep primary health immediate. Static native absorb output and critical-state opacity are the candidates. Shared Motion can animate an eligible plain visual input or an authorized terminal event. |
| Production status finish overlays on restricted fill | Use approved static material. `StatusBarMaterials.Attach` always computes a portion from widget readback. A restricted-safe finish needs its own native sink and separate proof. |
| Combined prediction segments, damage absorb relative to missing health and effective health | Use labeled independent native tracks when their results are verified. Omit any segment whose semantics or eligibility cannot be verified. |
| Restricted or unavailable duration, unknown spell identity, precise timer text, channels with inferred ticks, visual distinction between success and interruption | Leave the stock cast bar available. Keep a neutral timer and terminal fade only where verified. Report interrupted/failed and succeeded events separately during review. |
| Hidden/contested native frame, attached cast bar or other-unit descendants | Coexist and keep the affected stock instrument active. A same-stack roundtrip does not establish safe persistent suppression. |
| Unsupported class-resource layouts or no readable combo points | Hide the optional track. Reuse the existing Forever Class Bars rather than extrapolating from Retail power types. |
| Unprovided approved Heart Forge artwork | Use the shared approved status textures and identify stand-ins as such. Validate final bezel and each class sigil once the game-ready kit is available. |

## Production integration after approval

| Service | Integration point |
| --- | --- |
| Ownership and bindings | Register independent player and cast ownership in `unlock/Ownership.lua`, with reversible claim/release and protected work reconciled out of combat. Adapt its suspend/resume contract for the two registrations. Use `bindings/Clicks.lua` for TwichUI attributes and validate external binding order with the owner. |
| Settings Canvas | `TwichUI_Settings/center/VisualEditor.lua` and the combat workspace can host the renderer with synthetic fixtures. Keep the current `UnitFrameSample.lua` as a sample until reviewed. Bind only saved design/profile choices in production. |
| Layout Studio | Register player and cast placement through `R.Unlock.Register` in `unlock/Registry.lua`. Draft moves use preview geometry. Apply protected placements out of combat. |
| Design Studio and Style | Use `DesignTheme`, `DesignComponents`, `StatusBarMaterials.Path` and `R.Experience.Resolve` for art, type, tint and shared policy. Show approved textures with real pixel scale and test clipping. |
| Shared Motion | Use `R.Experience.Motion` for cancellable, short recipes fed with plain visual parameters. Static reduced-motion states keep all functional readings immediate. |
| Auraweave | Use a settled player frame anchor for optional juxtaposition. Leave aura ownership and restricted state in its existing native containers. |
| Timeflow | Coordinate the detachable cast location and existing cooldown layout through shared anchor geometry. Keep Timeflow as the cooldown provider and cast timing in its native player widget. |
| Spellcraft | Reuse shared presentation policies and compatible visual assets. Spellcraft action-button effects keep their own inputs and lifecycle. |
| Anchor registry | Publish player, identity and cast anchors through `R.Experience.Anchors` with independent lifetimes. Anchors return static frame geometry and release on disable. |

1. Close this gate with owner and overseer approval, exact-build evidence for restricted primary health and secure interactions, and an exit strategy for any ineligible frame. Keep stock ownership when recovery, taint or an external binding remains uncertain.
2. Build the player-only core and a renderer driven by native widgets. Prove health, primary power and secure lifecycle first, then add class identity and shared optional resources. Prove profile switch, login/reload, edit-mode and vehicle ownership behavior before suppressing stock.
3. Add prediction and personal cast as optional, independent adapters. Qualify a native cast handoff and preserve the stock cast whenever the adapter cannot initialize. Check completion, delay, cancellation, interrupt, channel progress and teardown under restrictions.
4. Integrate approved art, motion, Canvas, Layout Studio and static anchors. Run matching 1080p and ultrawide screenshot and recording sweeps, plus the shared performance and regression suites. Derive performance budgets from repeatable matched captures.

## Performance Observatory

The owner ran `hf-baseline` (`1798655694-1`) with Heart Forge stopped and `hf-probe` (`1798655767-2`) with the lab probe active. Both ran on Forever 71619 in diagnostic mode at 3440×1440, UI scale 0.64, out of combat. The export classified the sessions as comparable on its metadata checks. The client event summaries each observed five spellcast starts and five successes during the capture. The probe session also loaded Test Lab.

| Metric | Baseline | Probe |
| --- | ---: | ---: |
| Recorded seconds | 63.75 | 62.32 |
| Heart Forge timed updates | 0 | 15 |
| Heart Forge scoped self time | 0 ms | 0.226 ms |
| Heart Forge slowest update | — | 0.034 ms |
| All profiled TwichUI self time per second | 6.98 ms/s | 5.98 ms/s |
| Average FPS | 90.6 | 156.7 |
| Estimated p50 frame time | 6.9 ms | 6.9 ms |
| Estimated p95 frame time | 39.0 ms | 8.2 ms |
| Frames over 50 ms | 3 | 3 |
| Whole-UI Lua heap change | +26,762 KB | −6,827 KB |
| Recorder overhead | 264.3 ms | 292.1 ms |
| Recorded TwichUI errors / warnings / other-addon blocked events | 0 / 0 / 0 | 0 / 0 / 0 |

The measured probe scope cost about 0.0036 ms per recorded second. Workshop activity, recorder memory reads, and different heap trajectories were present across the pair. The global FPS, frame percentile and heap figures describe the sessions and cannot isolate a Heart Forge effect. These short samples do not establish an active-combat or retained-memory budget. For the next pair, run `/tui dev heartforge help` before both recordings to preload Test Lab, keep the game focused, and repeat with a controlled active workload. The evidence ZIP contains the two exports, machine-readable comparison, and saved probe counters under `observatory/` and `native/`.

## Evidence still required at the gate

The owner captured the running prototype at 3440×1440 after the palette fix. The unmodified capture is filed as `screenshots/forever-3440x1440-probe-active.png` in the ZIP. It shows successful startup, initial fills, the labeled tracks and coexistence on screen. The tracks are empty in this capture, so gameplay scenarios must establish prediction and absorb behavior.

The subsequent owner-played out-of-combat run verifies secure self-targeting, the context menu, timed heal completion and movement cancellation. The owner stopped the probe and reloaded to save the report. The ZIP includes the observed results in `native/owner-observations.json` and the saved counters in `native/ultrawide-out-of-combat-probe-report.json`. The earlier startup fallback report is also retained.

The shield and ownership follow-up is in `native/owner-observations.json`. The owner observed the damage absorb lane fill, and the suppression command reported an unavailable or hidden stock player frame. The saved counters are in `native/shield-and-ownership-probe-report.json`. The owner confirmed self-targeting and the context menu during combat. The saved report in `native/combat-probe-report.json` verifies a deferred stop, a successful stop and unregistration after combat, and restricted native health, power, prediction, and absorb assignments during combat. No blocked-action event was recorded by the probe in this pass. The installed Forever client had no taint log available for the pass.

The owner confirmed a channel worked and that TwichUI middle-click casting worked after putting Mouseover first. The saved channel timers are in `native/channel-and-click-probe-report.json`. The owner reported successful same-command suppression/restoration readback for the Blizzard player frame and, separately, the visible Blizzard player cast bar. The original Ellesmere cast bar configuration kept the native cast frame hidden until the separate replacement was disabled. Both successful roundtrip counters are in `native/blizzard-roundtrips-probe-report.json`. The reload saved this active run without a Stop marker. Earlier runs cover explicit stop and unregistration. Hostile interruption, incoming healing, heal absorbs, overflow, taint review, recordings, 1080p, and repeated active Observatory measurements also remain pending. The one-minute Observatory comparison is included.

## Running and reviewing the native pass

1. From an out-of-combat character run `/tui dev heartforge start`. Try unmodified targeting and context menu, your existing click cast, and stock frame clicks. Observations can be logged as `/tui dev heartforge mark target pass`, with `menu`, `binding` or `coexist` substituted as needed. Use `fail` or `skip` where appropriate.
2. With the Blizzard player frame visible, run `/tui dev heartforge roundtrip player`. In EllesmereUI, the Player frame's Visibility cog offers **Frame Source → Blizzard Default** and requests a reload. EllesmereUI's **Resource & Cast Bars → Cast Bar → Enable Player Cast Bar** is a separate switch. Turn that replacement off temporarily to expose the Blizzard cast bar, then try `roundtrip cast` during a visible out-of-combat cast. Restore the original frame source and cast bar preference after the test. The command returns its restoration result immediately and refuses a shared native hierarchy. Confirm stock interactions still work.
3. On a healer, test damage, healing to full, a shield at full health, a normal cast, a channel, a cancelled cast, and an interrupted cast when an encounter allows it. Include a heal absorb if available. Mark snapshots or record a short clip. On a rogue or druid, check combo points through a target change and check druid form changes. Repeat the secure and display checks in combat and record where actual restrictions applied.
4. Try `/tui dev heartforge motion reduced` and repeat the same cast. Use `motion normal` to reapply the shared policy. To prove deferred removal, request `stop` during combat and leave combat. In all cases, confirm native stock availability after Stop and reload. Check Forge's Health view, and review session-scoped taint diagnostics if enabled.
5. For Observatory, enable TwichUI Diagnostics, capture `hf-baseline` with the probe stopped and `hf-probe` with it active. Use the same mode, resolution, UI scale, character, addons, location, group size and workload. Repeat a matched idle and active gameplay pair before judging budgets. Stop each with `/tui dev obs stop`. A normal reload or logout flushes the reports, and `tools/diagnostics_export.py --client forever` exports and compares them.

Guardrails and 25 offline tests passed across Developer Lab, live review, release tooling, bindings, layouts and shared UI. The local Forever build staged both development manifests and their probe files. The offline development checks exercise opt-in load, cast eligibility, combat-deferred cleanup and fallback after a simulated health-sink rejection. Native reports must carry build, resolution, UI scale, exercised contexts, outcome codes and owner-observed results. Keep raw SavedVariables, taint logs, account names, spell payloads and screenshots unrelated to this run out of the review bundle.

## First Forging visual review

**Review gate open.** The overseer approved the TwichUI-owned native architecture. The prototype and art live in the two development labs on the v2.10.0-based feasibility branch. Release settings, sustained player-frame ownership and production acceptance remain gated.

The source is `TwichUI-2.11-Heartforge-Artwork-v1.0.zip`, SHA-256 `c8e051d9ab1997ab55a9733d4c5793e2529b07f4f4a3749d490f1f9ef2350918`. The kit's README contains the geometry and motion recipes. All 20 originals match the manifest's SHA-256, TGA dimensions, 32-bit pixel format, origin and alpha range. The development renderer registers them in the shared Style asset registry and uses the Design Studio theme and the Quiet Forged Status Bar Library. The installed Test Lab holds matching TGA files. The asset assignment probe measures the client's texture call outcome. A successful assignment and visible decoding are recorded separately.

The prototype uses the kit's 320-unit body, 38-unit socket and fixed 16-unit vitals caps. It stretches only the centers. Health text keeps a fixed right inset over immediate native health. The narrower power and optional resource channels sit below it. The cast vessel has a separate anchor and lifecycle. Compact prediction places shield and incoming-heal strips on distinct edges inside the housing. Each reports its own native amount against maximum health. The shield stays eligible at full health. The labeled calculator readouts, including healing absorbs and clamp flags, are available in diagnostics.

### First Forging capability matrix

| Capability | Implementation and result | Visual acceptance |
| --- | --- | --- |
| Housing, sigils and material | 20 original TGA files validated and staged. Vitals and cast use fixed end caps and a variable center. The live renderer and the nine-class gallery share the same housing, sigil and palette paths. | The 1920×1080 simulator gallery shows all nine sigils, and the 3440×1440 synthetic priest preview shows the two housings, compact strips and critical text. Both captures ran without script errors. Native decoding and game-scale appearance remain pending. |
| Health and health text | Native min/max/value with no smooth lag, health requested without client prediction, and a separate native `SetFormattedText` sink. A declined text setter hides the text. | Phase 1 proved restricted health display. The new health-text sink and native live appearance need a First Forging capture. |
| After-start health fallback | A rejected or unavailable primary health sink clears the vitals. Out of combat the secure input unregisters immediately. In combat a visible Native vitals label remains on the hit area until it can safely release. The cast listener and vessel stay independent. | Offline tests cover a sink rejection in combat, continued casting, and post-combat input cleanup. `fallback` exercises the same path on request in Forever. |
| Power and optional resources | Class identity resolves at initialization and world entry. Unit power type, color and providers resolve on context events. Frequent power events update the relevant fill. The lower-frequency event is used for combo points. The widget range is cached only when plain. | Offline tests confirm frequent mana updates reuse cached identity and resource selection. Verify native mana readability and druid/rogue resource transitions. |
| Prediction and Wardglass | Authoritative calculator values feed compact native strips. Damage uses maximum-health clamping. Incoming healing uses missing-health clamping at 100% and remains distinguishable from current health. Diagnostics expose separate native lanes and clamp indicators. | Phase 1 proved native assignments and a visible damage absorb. The compact presentation, simultaneous incoming heals and shields, heal absorbs and overflow need native observation. |
| Integrated prediction experiment | In edge mode, an unprotected clipped container anchors a thin incoming-heal bar to the native health fill's right edge. Both bars use the same native maximum-health range. Lua does not query width or reconstruct values. Wardglass retains its separate full-health-capable strip. | Edge attachment, zero/full behavior, clipping and any shield chaining need a restricted native test. Compact is the default. |
| Last Stand and Soul Awakening | The native health-percent curve sets critical label and rim opacity directly. Actual combat events drive a brief class-rim tint through shared Motion. Health damage history, shield fracture and heal blending await eligible inputs and event semantics. | Native low-health transition, recovery, and reduced-motion appearance need capture. |
| Cast and channel | Elapsed and remaining duration sinks remain independent from health. Spell names are eligible only through the native text sink. Failed and interrupted events clear visual effects. Neutral terminal accent uses shared Motion and stops in reduced mode. | Phase 1 proved cast and channel timers, completion and movement cancellation. Inspect the authentic cast housing and reduced-motion path in Forever. |
| Secure and reversible ownership | Existing secure unit template and TwichUI click compiler stay in the development probe. The same-command stock player and cast roundtrips remain available. An optional cast-only hold uses alpha for at most 1.25 seconds on a visible, unprotected stock cast bar that already ignores clicks. It releases on cast end, combat entry, stop or timeout. | Phase 1 verified target/menu/click-cast and both roundtrips. Offline tests cover the bounded hold and restoration. A persistent player lease remains gated because restoring its protected mouse state during a combat-time failure is unproven. |
| Performance and taint | Event-driven updates and bounded shared Motion. One timer only during an explicitly requested cast hold. | Phase 1's short pair measured 0.226 ms of probe update time over 15 calls. First Forging active combat comparison and scoped taint-log review are pending. |

### Native review commands

- `/tui dev heartforge assets` checks the 20 texture assignments. `preview` opens the nine-class gallery without live input; run it again or use Close to dismiss.
- `/tui dev heartforge start` activates the probe. `castpos 0 204` restores the starting personal-cast position in UIParent units. `prediction diagnostic` opens the separate tracks, and `prediction compact` returns to the default strips. Arm `prediction edge` out of combat before testing restricted incoming healing.
- `/tui dev heartforge motion reduced` suppresses decorative Motion. Compare a cast completion and a low-health state with `motion normal`. `fallback` requests a simulated required-health failure while preserving the independent cast probe.
- `/tui dev heartforge roundtrip player` and `roundtrip cast` retain the Phase 1 tests. When the Blizzard cast is visible, `holdcast` tests the bounded cast-only path. Use a timed cast, verify restoration and restore the original provider settings after capture.
- Capture 3440×1440 and 1920×1080 with the UI at your gameplay scale. Capture the gallery, priest identity, damage/recovery, full-health shield, incoming healing, critical health, cast/channel, and reduced motion. A short live recording can cover multiple transitions; identify fixture versus gameplay evidence.
- For active performance, preload Test Lab with `/tui dev heartforge help` before both parts. Keep resolution, scale and addons matched. Record the same short combat/cast workload with the probe off and on in diagnostic Observatory mode. Keep the client focused and save the pair on reload. Record taint for a scoped run if enabled, report the findings without packaging raw taint logs, and restore the previous preference afterward.

The Phase 1 observations above retain their original conditions. First Forging qualification uses versioned native reports, captures and review artifacts from the new renderer.

Guardrails, the focused Developer Lab, live-review, and release-tools checks, and the local Forever staging build passed. The production asset audit returned its existing failure for five duplicate groups. Its output and exit status matched the unmodified 2.10 tree byte for byte. The separate First Forging validation covered all 20 development textures.

## Visual Tempering comparison

The owner reported that the overseer accepted the authentic artwork integration as a milestone and requested a proportions and material pass before visual approval. The 20 supplied TGA files remain byte-identical to the approved kit. The selectable profiles are development fixtures.

| Profile | Width | Diamond | Health / power | Cast housing | Health material |
| --- | ---: | ---: | ---: | ---: | --- |
| Compact | 326 | 53 | 16 / 5 | 246 × 22 | Living Vitals |
| Signature (recommended) | 352 | 55 | 18 / 6 | 272 × 24 | Refined Satin |
| Expanded | 374 | 57 | 20 / 7 | 294 × 26 | Quiet Ink |

Dimensions are logical gameplay units. The 53/55/57 diamonds are approximately 39%/45%/50% larger than the 38-unit First Forging diamond. Vitals caps preserve the supplied 32:64 aspect ratio and cast caps preserve 32:32. The center alone stretches. The power fill sits in the lower recessed band of the artwork, corresponding to its original interior rows 44–52. Health has a cool, subdued emerald tint derived from the Style palette, with a fixed translucent inset behind the right-aligned ivory values. Warrior, Rogue, Hunter and Shaman use a restrained second pass of their own emblem pixels. The socket and metal trim keep their original color.

`/tui dev heartforge compare` lays out all three profiles side by side at the current gameplay scale, using the same synthetic priest, warrior, rogue, hunter and shaman states per column. The priest sample shows mana, shields, incoming healing and a cast. The headings select the next live preset; **Replay cast** plays a single synchronized synthetic cast using shared Motion. The preview does not bind keys or create any secure unit buttons. For the nine-class gallery use `/tui dev heartforge preview signature`. For a live review, close the comparison and use `/tui dev heartforge start compact`, `start signature` or `start expanded`. Stop between profiles to preserve each run's context and keep all protected hit-area changes out of combat.

The native values, protected hit area, click compiler, health fallback, and independent cast lifecycle still use the First Forging paths. The health-track overlay experiment uses each profile's actual native widget extent. Visual Tempering needs its own live qualification for edge anchoring with restricted healing data, cast and channel readability, reduced motion, and matched active combat costs. The earlier phase results retain their original geometry and test conditions. Simulator captures use 0.90 and 1.20 effective pixels per logical unit for the 1080p and ultrawide layouts, consistent with the scale observed in the earlier 3440×1440 Forever screenshot. Their event inputs are synthetic. Native capture should use the owner's actual UI scale.

The Visual Tempering comparison was rendered in the simulator at 1920×1080 and 3440×1440 without script errors. The silent 4.5-second simulator recording samples the synchronized cast from empty to full using 18 renders of the same instrument layout. Guardrails and the Developer Lab, live-review and release-isolation checks passed. All 20 installed art assets match the First Forging manifest. Native screenshot, recording and current-profile gameplay counters are pending.

## Motion and Gameplay Qualification

Signature remains the provisional default. Compact and Expanded are selectable through the existing Test Lab commands. The approved textures, material assignments and fixed geometry are unchanged for this pass. The health values use a slightly stronger shared text shadow. The development recipes compose the existing Motion channels, budget and functional clock with the existing Style component and asset registries. Only active playback or a finite decorative transition needs the shared Motion driver.

### Effect capability matrix

| Effect | Development behavior and operating limit | Evidence for this revision |
| --- | --- | --- |
| Vital Echo | Live health updates immediately through the native StatusBar. A directional trail requires a trustworthy previous/current comparison. Forever can restrict both values, so the trail only appears with authored Test Lab inputs. | Normal and reduced fixtures render the same new health. Only the normal fixture shows the old fill's brief afterimage. |
| Wardglass | The native calculator fills the upper strip against maximum health, including at full health. The absorb-change event adds a small settle to the existing fill when its native sink accepts the result. The event gives no direction for restricted amounts. Shield formation and fracture remain unsupported. Incoming heals stay in their separate lower strip by default. | The earlier native pass confirmed a shield filled the diagnostic bar. This revision exercises the compact strip and settle in playback. Native recognition at zero and full health, plus native incoming edge clipping, are pending. |
| Last Stand | The native percent curve feeds two alpha setters directly. It shows the rim and label at or below 20% and fades to zero through 25%. Loss of the optional curve or a rejected alpha setter hides both cues. A rejected required health fill activates native fallback independently of the cast. | Critical and recovery render in playback. The offline check passes an opaque stand-in through both alpha setters unchanged. Native curve behavior, recovery and loss of eligibility in combat are pending. |
| Cast Flow | Native timers determine cast and channel progress. Ordinary stop can show a short neutral settle. Explicit failure and interruption clear the display. A channel stop with an interrupting actor or a restricted actor field also clears immediately. Ordinary stop and generic success events lack verified completion correlation here. The opt-in `flow edge` places the approved accent using the client's fill-texture anchor. | Earlier native passes confirmed elapsed and remaining timers and movement cancellation. The simulator placed the experimental fill anchor at the end of the whole cast track, so playback positions the accent from its authored progress. The offline check covers a channel stop with a restricted actor field. Native accent placement, channel reversal, timely rejection cleanup and interruption by another actor are pending. |
| Soul Awakening | Combat entry and exit drive a quiet class-colored rim fade using shared Motion. Under reduced motion, the combat rim uses a static low-alpha state. Vitals and functional cast timing remain readable. | Synthetic side-by-side playback covers entry, exit and reduced motion. Native readability and Phase 1 interaction results need reconfirmation on Signature. |

The native report discriminator is `motion-qualification`. Simulator screenshots use effective scales of 0.90 and 1.20 screen pixels per UI unit at 1920×1080 and 3440×1440 respectively, matching the previous visual review setup. The simulator recording samples the Test Lab timeline. The owner deferred the live session. Current-revision native recordings, combat timings, taint results and ownership restoration results are pending. Earlier actual native results above retain their original scope.

### Native sweep

1. Restart the Forever client to load the staged Test Lab files. Use `/tui dev heartforge playback play` to review both fixtures. Use the **Next** control or `/tui dev heartforge playback critical` to hold a particular state for a screenshot. Close the preview before measuring live gameplay. `/tui dev heartforge assets` records the 20 texture assignments after the next reload or logout.
2. Enable TwichUI Diagnostics and load the labs with `/tui dev heartforge help`. With the live probe stopped, use `/tui dev obs start diagnostic hf-motion-base`, do 60–90 seconds of repeatable combat, then `/tui dev obs stop`. Repeat with `/tui dev heartforge start` and `/tui dev obs start diagnostic hf-motion-probe`. Keep character, gameplay workload, combat time, talents, equipment, addons, resolution, scale and capture settings consistent. Run visual recording separately from the timed pair. Compare `heartForge.update`, `experience.motion`, workload counters and combat time before interpreting frame-time differences.
3. With Signature running, record native damage and recovery, shielding at full and partial health, an incoming heal, a low-health transition, a cast, a channel and one confirmed interruption. Try `prediction edge` and `flow edge` out of combat, then repeat in combat. Verify empty and full endpoints and channel direction. Revert to `prediction compact` and `flow simple` if the candidate visuals fail. Use `motion reduced` for a short repeat and `motion normal` to restore the shared policy. Capture the actual window and record the native resolution and scale. `mark` accepts observations such as `critical`, `ward`, `soul`, `predictionedge` and `castedge`.
4. Repeat secure target, menu and the previously configured shared click cast. Use `roundtrip player` and `roundtrip cast` independently when the respective Blizzard frame is visible. Use `holdcast` only for the bounded cast test under its existing eligibility checks. Test `fallback` and a combat-deferred `stop` last. Verify stock interactivity and inspect Forge Health and any scoped taint evidence. Reload out of combat after stopping and export the saved report and Observatory comparison. Sustained player suppression remains outside the probe's capability.

Production settings, ownership expansion and release merging remain behind owner and overseer acceptance.

## Reconstruction and material fidelity

**Static review gate.** The comparison uses the original V3 healer mockup, the Quiet Forged component reference, Heartforge artwork v1.0 and Quiet Forged Status Bar Library v1.0. The mockup shows a more substantial dark metal body with deeper channels than the kit's baked three-slice shell. The v1.0 assembly proof establishes the diamond and tapered silhouettes. Its placeholder fills are illustrative. The native review draws the original housing, socket, sigil and cast artwork on the same 352-wide cell as the previous and reconstructed Signature builds. The original artwork column omits fills to expose the source surface.

### Asset usage audit

`HF` below expands to `Interface/AddOns/TwichUI_TestLab/media/HeartForge`. `SB` expands to `Interface/AddOns/!!!TwichUI/media/design-v1/StatusBars`. The comparison uses the same native renderer as the live development instrument. All sizes below are logical UI units unless they describe source pixels. All three vitals columns have the same 352-unit nominal width. Body height is the design variable.

| Texture and native path | Source dimensions | Reconstructed Signature usage |
| --- | --- | --- |
| `HF/housing/vitals-{left,center,right}.tga` | 32×64 caps, 64×64 center | Fixed 30×60 caps with 277×60 center. The cap and center share adjacent native anchors. The native artwork draw order puts the housing behind the fills. Full UVs, standard client filtering and a mild shared muted-silver RGB attenuation keep the baked bronze dark. The original column draws the same assembly geometry with neutral tint. |
| `HF/housing/diamond-socket.tga`, `HF/sigils/{warrior,paladin,hunter,rogue,priest,shaman,mage,warlock,druid}.tga` | 128×128 each | Unrotated 49×49 diamond and exact same-bounds class texture. Its visual host sits above the bars. Existing corrective lift uses a faint second pass of the same sigil for Warrior, Rogue, Hunter and Shaman. There is no new halo. |
| `SB/living_vitals.tga` | 256×32 | True health at x47, width 288 and height 14. The success color is blended 58% toward the selection slate. Health foreground starts at baked cavity row 14. The cavity shows through at empty health. Right-aligned ivory numbers have a shared text shadow. The previous Signature used Refined Satin, Charcoal Track and a 108-unit translucent readout block. |
| `SB/refined_satin.tga` | 256×32 | Power at x45, width 285, height 6, starting at cavity row 45. Existing resource colors blend 28% toward the selection slate. The native texture leaves the bronze separator and lower cap clear. The previous version used Forged Satin and applied the health track endpoints to power. |
| `HF/effects/healing-prediction.tga`, `HF/effects/wardglass.tga`, `SB/charcoal_track.tga` | Effects 256×64 each, track 256×32 | Two 140.5×7.97 insets below true health, separated by 7 units. Mint incoming healing starts at x47 and blue-gray Wardglass starts at x194.5. Each bar separately uses the authoritative amount against maximum health. Authored V crop 0.29–0.71 where the client retains it. The native status bar controls the fill extent. The kit textures retain .78 and .76 opacity respectively. Approved Charcoal Track floors the two wells. |
| `HF/housing/cast-{left,center,right}.tga`, `SB/gilded_enamel.tga` | 32×32 caps, 64×32 center, 256×32 fill | Independent 272×26 bar with undistorted 26×26 caps and 220-unit stretchable center. The 233-unit fill ends inside the tapered caps. The track is about 7.3 units tall, with the spell caption centered and a text shadow. The previous 272×24 bar had a 222-unit Forged Satin fill. The live bar retains native duration objects. |
| `HF/effects/cast-leading-edge.tga`, `HF/effects/diamond-rim-mask.tga` | 128×32 and 128×128 | The cast streak retains its 4:1 aspect and is clipped to the casting rail in the static diagnostic. The reconstructed comparison displays authored progress and the native anchor as separate columns. Last Stand uses the approved rim over the diamond and a static Low health label. The live combat awakening, shield flourish and cast-stop settle are paused. |

The old renderer applied its same horizontal endpoints to health and power and covered the last 108 units of health with a dark scrim. Its separate effect textures were two units tall. The reconstruction exposes the original health and power cavities, shortens the gaps at the diamond and endpoints, and reserves nearly eight units for each material inset. The new height is 62 units overall, compared with 58 in the previous Signature. No source files were repainted, resampled or replaced. The branch and game installation matched the 20 Heartforge TGAs and the original Quiet Forged library files by SHA-256.

### Native and simulator observations

The owner's Forever 1.60.1.71619 session captured five acknowledged 3440×1440 poses after which the Test Lab report finalized and saved on reload. The report recorded UI scale 0.64, one passing case, zero blocked TwichUI actions, zero settle timeouts and unavailable BugGrabber integration. These are in-client static fixtures. They establish visual geometry with known inputs. They cannot establish restricted gameplay eligibility, live performance, click casting, ownership restoration or the sequence of spell events. The requested 1080p resolution is included as simulator evidence only, per the owner's choice to retain ultrawide as the sole native capture.

| Question | Observation and disposition |
| --- | --- |
| Endpoints | At native scale, 0% displays empty health and mana. Both have visible narrow starts at 1%, fill about half the cavity at 50%, and end inside the trim at 99% and 100%. Numeric health stays in the same location. |
| Concurrent prediction and absorbs | The native separate insets remain readable alongside true health, including shield at full health. The center diagnostic shows the mint projection extending from the native health boundary at 35% and 70%. Near full extent, it crosses the numeric text. The crystal-over-health candidate remains visible at full health, but can be read as part of the current health fill. Both candidates stay static diagnostics for reconstructed Signature. |
| Cast geometry | The native samples show an open 0% cavity and bounded full extent for the tapered housing. The static leading-edge probe is separate from the authored progress reference. The simulator renders the native anchor at the track end. An actual timed cast and channel have not qualified the accent on this version, so Signature's live edge remains disabled. |
| Original artwork fidelity | The original and rebuilt housing preserve the baked rim, texture orientation, fixed cap aspect and central stretch. The source recess is dark and lightly textured. At gameplay scale it still reads shallower than the V3 concept. Thin joined cap highlights and compressed Wardglass veins remain visible limitations. Further tint changes would not restore detail that occupies only a few pixels. |

If the owner and overseer want a closer match to the V3 reference, request three targeted art changes using the same silhouettes and palette. Give the vitals and cast shells a wider dark bevel face with matched edge pixels at the cap seams. Supply a separate alpha mask for the intended interior shape so a future qualified native fill can follow the taper. Make a Wardglass variant with fewer, broader high-contrast crystalline facets authored for a 7–10-pixel rail. Keep the current approved pieces in the development branch until that revised artwork is approved.

Use `/tui dev heartforge review` for the five static tabs. `/tui dev heartforge review capture` starts the Test Lab's owner-initiated screenshot sweep outside combat, with the live probe stopped. Click **Reload UI** to save the acknowledged report. The native captures include the longer Overlays tab label, which was shortened afterward to prevent text truncation. The instrument rendering in the evidence matches the staged review. Signature remains pending owner and overseer approval before motion qualification restarts.

## Second Forging

The V3 healer mockup remains the visual benchmark. Its green health channel dominates the composition, the blue resource value is subordinate but readable, and both channels share the same dark metal body and class diamond. The previous reconstruction preserved the kit's silhouette but gave almost as much visual weight to the prediction insets as to power. Its body was 352×60 with 14-unit health and 6-unit power. Second Forging uses a 344-unit overall width and 54-unit chassis with 20-unit health and 8-unit power. The approved 49-unit socket and all nine original sigils remain. The socket is vertically centered over the joint. Vitals use Living Vitals and Refined Satin with the shared muted green and class-resource palette. Cast uses Gilded Enamel and independent placement. The original shell remains the outer silhouette. A fixed Quiet Forged recess shade and a darker bronze treatment give the wells more depth without adding glow.

### Renderer and art boundary

| Surface | Renderer change | Remaining source constraint |
| --- | --- | --- |
| Vitals housing | The 32×64 fixed caps render at 27×54. The neutral 64×64 center stretches horizontally between adjacent cap anchors. The artwork keeps full UVs and shared pixel snapping. Bounded live health is x47–328, and power is x43–321. The fore-edge remains behind the class diamond. | The original trim is part of the backing. It has thin highlights, a shallow dark bevel and a fixed separator. Ink tint, masking and layering cannot widen those modeled faces. A wider dark bevel and roomier lower well require a source revision. |
| Fitted windows | The Endpoints tab applies fixed alpha to the native fill texture using `CreateMaskTexture` and `AddMaskTexture`. A successful attachment widens the static review rails to 290 health and 286 power units. The cast probe uses a 234-unit rail from x11. The mask follows the full rail frame. The client separately sets the moving fill. The regular live path uses bounded fills. | A procedural test window approximates the measured inner silhouette. Production needs an artist-authored window from the same master as the housing. One authored width cannot cover later production resizing without fixed-cap mask slices. |
| Wardglass | The sheath reserves no new row and occupies the upper 7 units inside the health well. The extension uses the native health texture as its anchor and clips to the health window. The fixed 9-unit crystal inset shows independent total coverage, including at full health. The extension comparison includes that same inset so clipping cannot conceal total shield capacity. All three use the approved crystalline TGA in restrained blue-gray. | The commissioned crystal has too much fine, low-contrast detail for a 7–9-pixel track. The same opaque source samples can still resemble a progress strip. Test a broader-facet revision before visual acceptance. |
| Incoming healing | The static projected fill shares the true health extent and clips at maximum. Its mint material has .50 alpha. The numeric host is above the candidate overlays, uses a shared shadow, and starts centered. The compact live fallback uses a separate lower strip in the same well. | A thinner etched texture with enough luminance difference from green health would make the preferred edge easier to read. Restricted live geometry and simultaneous semantics need separate Forever qualification. |
| Typography | The Numbers tab compares centered current/max, right-aligned current/max, centered percentages, and a reduced current-only health display. The live development default passes current/max directly to each native FontString. A rejected power text sink hides the text while keeping the functional bar. | The baked mana well limits type height. Its text stays small and centered using the shared gameplay value role. Expanded art should allow clear baseline padding while retaining a compact housing. |
| Cast | The 256×26 independent bar uses matched 26×26 caps, a dark recessed floor, native timers and a spell label. The static fixture compares a right-hand remaining-time position and a clipped approved streak anchor. | A static timestamp proves alignment only. Live remaining time stays hidden until it can be maintained accurately without drawing a number from restricted fields or adding an idle loop. No cast animation is approved. |

All experimental windows are review-only. No Lua code queries the moving texture's rectangle or converts restricted health, absorb, healing or cast payloads into custom geometry. There are no new protected actions or persistent clocks. The new shared-font power text receives the same native amounts already used by the power bar. Forecast, restore, click-cast routing and independent native cast behavior continue through their prior event paths.

### Targeted artwork requirements

Supply these as additive candidate assets beside the approved v1 set. Preserve the existing sigils, socket and Quiet Forged Status Bar Library. Use straight-alpha, 32-bit uncompressed game-ready TGA with power-of-two dimensions and matching editable PNGs. Extrude edge color into transparent texels to prevent dark fringes. Transparent cutouts should have no opaque edge pixels outside the intended silhouette. Treat the dimensions below as an approval target independently of the existing review-only geometry masks.

| Candidate files | Source dimensions | Geometry, alpha and material requirements |
| --- | --- | --- |
| `housing/vitals-v2-{left,center,right}.tga` | 64×128 each cap and 128×128 center | Fixed caps at the existing 1:2 ratio. At the 54-unit shell height each cap renders 27 units wide. Match RGBA across both seams. Keep the socket overlap in the left cap. Give the upper and lower edges a 3–5-unit dark bevel face, with the aged bronze highlight confined to about one logical pixel. Keep the health window around 19–20 units high and widen the lower well toward 9–10 units. Reserve a 2–3-unit readable dark separator. Use the V3 charcoal and aged-bronze values, with restrained local highlights and no baked glow. |
| `housing/vitals-v2-trim-{left,center,right}.tga` | 64×128 cap and 128×128 center, matched to the backing | Optional separated foreground trim for hiding fill at the inner slopes and joining the socket. Leave both interiors transparent. Match fixed-cap positions and seam RGB/alpha exactly. Draw the trim below numeric text. |
| `housing/cast-v2-{left,center,right}.tga` and optional `housing/cast-v2-trim-{left,center,right}.tga` | 64×64 caps and 128×64 center | Keep square caps at the 26-unit review height. Use the same metal and seam contract as vitals, with a 2–3-unit dark bevel around a recessed 8–10-unit interior. Preserve the tapered terminal. Keep the visible lane wide enough for the centered spell label and an independently anchored right-side time. |
| `masks/vitals-v2-{health,power}-window.tga` and `masks/cast-v2-window.tga` | 512×32 per fixed-width proof | Use white RGB with transparent outside, opaque interior and antialiased boundary. Export from the same coordinates as housing and trim. For the 344-unit Signature proof test health x47–337 at y12.81–32.81, power x43–329 at y37.79–45.79, and cast x11–245 at y8.94–17.06. Preserve a small visible central start at 1% on every rail. A resizable handoff should supply matching `-left`, `-center`, `-right` windows at the housing slice dimensions, with shared registration coordinates and only the center stretchable. |
| `effects/wardglass-v2.tga` | 256×64, neutral RGBA | Use four to six broad irregular facets with visibly different matte luminance. Place a readable facet break within the first 24 source pixels so short fills still look crystalline. Use subdued gray planes and sparse pale seams, no blue baked in and no outer halo. Keep the same asset useful in a 7-unit sheath and 9-unit inset. Check 10%, 25%, 50% and full width under a cool blue-gray tint at .65–.80 opacity. |
| `effects/healing-prediction-v2.tga` | 256×64, neutral RGBA | A sparse etched or translucent wash with readable structure at both 4 and 18 logical units tall. Keep the leading region distinguishable from Living Vitals across 5–30% of the health width. Mint is supplied by the renderer. Keep the floor visible under the proposed .45–.55 alpha and avoid bright visual noise behind numerals. |

Preview each part composited at 344×56 vitals and 256×26 cast, with the 49×49 diamond. At effective .90 and 1.20 pixels per logical unit, compare roughly 310×50 and 413×67 vitals, and 230×23 and 307×31 cast. Provide dark and bright backgrounds and native stills at 0%, 1%, 50%, 99% and 100%. Keep cap joins and texel snapping visible in 1:1 crops. Supply an uncluttered Wardglass comparison with simultaneous healing and shield at maximum health. Evaluate the common art without motion before qualifying either effect live.

### Updated acceptance matrix

Both owner-started sweeps completed in Forever 1.60.1.71619 at 3440×1440, configured UI scale 0.64. The final sweep paired all seven screenshots to native acknowledgement epochs and saved its report on reload. There were zero blocked TwichUI actions and zero settle timeouts. BugGrabber was unavailable. The seven 1920×1080 screenshots are simulator evidence, following the owner's ultrawide-only native capture preference.

| Area | Result and remaining acceptance work |
| --- | --- |
| V3 hierarchy and identity | The native assembly compares the supplied shell, the earlier reconstruction and the revised 20/8-unit hierarchy. The Gameplay pose shows the revised instrument at its configured anchor over the real Forever world, with known, visibly labeled static health, power, prediction, shielding and a cast. The Sigils pose shows all nine unchanged assets. The old shell still has visibly thin bronze edges and a shallow bevel in the 1:1 crop. Craftsmanship approval remains open. |
| Shape and endpoints | Forever attached all three fixed alpha windows. Native health and power show empty, near-empty, halfway and full/near-full poses. The wider fitted proof follows the tapers better at full fill. The first cast mask hid the 1% tick in the taper. The revised leading aperture produces a tiny visible mark in the second native sweep. Its earliest progress remains less obvious than the bounded rail's. The masks are proven with static native widgets and remain review-only while restricted values, live timers and other native scales await qualification. |
| Wardglass | The first Forever run exposed a frame-order issue that hid the sheath. The updated layering produced a visible sheath at partial and full health. The extension sits against the moving boundary at partial health and runs out of space at full health. The additional inset still shows total protection. The static inset also works independently. The sheath preserves the compact hierarchy best, while the inset offers the clearest separation. All three still show subdued facets, and the flatter gray-blue appearance remains an artwork issue. |
| Incoming healing and typography | The full-height mint projection followed the native boundary and stopped at the maximum. At 35% health with an incoming heal and absorb, the projection reached behind the centered numbers and the raised readout remained legible. Cast and power labels stayed readable in the native fixture. Centered current/max remains the development default. The percentage and reduced-number treatments are comparison fixtures. The projected heal at the gameplay anchor uses authored values in the static pose. |
| Independent cast | Native fixture comparisons cover 0%, 1%, 50%, 99% and 100%, plus a channel sample. The tapered window and right-side time were assessed on known fixture values. The cast accent remains a separate probe and the time is hidden in live casts. Earlier native cast timers retain their previous scope. Timed accent tracking and interruption behavior on the revised build remain outside this static review. |
| Safety and verification | Targeted guardrails and all nine DevLab, live-review and release-tool offline checks passed. Offline tests exercise bounded fallback on a missing mask, static attachment after acceptance, click registration boundaries, native vitals fallback and independent cast cleanup. The broader asset scan still flags the five existing shared-media duplicate groups. All 32 supplied original Heart Forge and Quiet Forged textures match the original packages and the staged files. This review has no new live combat, taint, Observatory or restoration result. |

The first and second native captures are retained together so the layer-order and near-empty cast changes can be checked directly. Owner and overseer approval is required before motion qualification, production activation or merging.

## V2 Layered artwork qualification

The owner supplied `TwichUI-2.11-Heart-Forge-Artwork-V2.zip` and authorized its `CODEX-HANDOFF.md`. Phase A imports the kit as a static, fixed-width Test Lab comparison. All 27 uncompressed BGRA TGAs match the supplied SHA-256, dimensions and format and use a separate `heartforge.v2` Style registry. The source PNGs, design tools and assembly proofs stay outside the addon. V2 reuses the existing nine sigils, Quiet Forged status materials and Design Theme. The original review, secure hit area, native bounded fallback and live cast paths retain their prior behavior.

The geometry follows the supplied `geometry.json` verbatim. The 344×56 vitals view has a 323×54 shell at x21, y1, with 27-unit caps and adjacent center anchors. Native health is `[44, 12, 293, 20]` and power is `[42, 36, 287, 10]`. The new 49×49 socket and existing sigil share `[0, 3.5, 49, 49]`. The independently positioned 256×26 cast bar uses 26-unit caps and the native rail `[11, 7, 234, 12]`. Backing and foreground trim use the same anchored rectangles, full UVs and consistent texel snapping without per-slice tint. Living Vitals, Refined Satin and Gilded Enamel supply the fills. Real status bars retain their full rectangles. The trim covers the corners, the socket sits above the trim, and centered current/max text and the spell caption use a higher noninteractive layer and the shared shadow treatment.

`/tui dev heartforge review v2` opens the new tabs. They compare both versions of V1 with V2, show all nine sigils, show vitals and cast at 0%, 1%, 50%, 99% and 100% against dark and light surfaces, include an authored channel pose, and place a labeled static fixture at the actual gameplay anchor. `/tui dev heartforge review capture v2` runs the five-pose suite through the existing owner-started Test Lab capture. Apply the usual out-of-combat reload confirmation to save the screenshot receipts.

This first V2 proof uses trim occlusion alone. The twelve masks and two neutral effect textures are registered and included in the asset assignment check. The V2 fixture neither attaches masks nor creates Wardglass, healing, cast-edge or motion layers. Phase B's optional fixed-window comparison and Phase C's effect treatment remain behind the handoff's geometry gate. A decoder or assignment check is distinct from visible rendering, and a static fixture cannot qualify restricted combat values or secure actions.

### Phase A capability matrix

The owner completed the five-pose sweep in Forever 1.60.1.71619 at 3440×1440. The native report saved all five acknowledgement epochs and the reload receipt. The Lab recorded configured UI scale 0.64, zero blocked TwichUI actions and zero settle timeouts. BugGrabber was unavailable. The capture spanned about 1.20 screen pixels per fixture unit. The 1920×1080 comparison was rendered in the simulator at .90 screen pixels per unit.

| Area | Result | Qualification boundary |
| --- | --- | --- |
| Asset import | Forever accepted all 27 texture assignments. Both sets of backing and trim slices and the new socket rendered with their supplied alpha. All nine existing class emblems rendered in the new socket. | The fourteen effect and mask assets were assigned to the diagnostic texture only. Their visible material and mask behavior await their own probes. |
| Trim registration | The dark and light native poses show the green, blue and bronze fills following the authored apertures at full capacity. No exterior fill bleed or open cap seam was visible at the reviewed gameplay scale. The foreground assembly preserves the broader V2 bevel seen in the supplied proof. | This covers the fixed Signature geometry at the captured native scale plus the secondary simulator scale. Alternate widths, resolutions and actual restricted data have separate acceptance criteria. |
| Endpoints | Native health, power and cast show empty 0% poses, visible 1% starts, halfway fills and bounded 99% and 100% fills. The cast's 1% taper is a narrow tick. The visible difference between 99% and 100% is small because the same apertures cover their tapered ends. | The Lua renderer passes native values through the original ranges without adjusting fraction or drawing a fake endpoint. The channel and casting states shown are authored fixtures. |
| Text and gameplay placement | Centered health and power current/max values remain readable over empty and full wells. The cast caption sits above the trim and the independent bar remains aligned under the vitals at the gameplay anchor. The green and bronze tints differ from the artwork proof's illustrative gradients because both use the shipped Quiet Forged materials. | Static critical health uses the explicit text cue. The V1 rim and streak are excluded here. Live duration text, secure interactions, native ownership, taint under combat and Observatory performance were outside the static sweep. |
| Follow-on | The trim-only implementation is sufficient for the fixed Phase A proof. DevLab, native-review tooling and release-isolation verification passed offline. | Owner and overseer review the Phase A evidence before integrating V2 healing or Wardglass. Additional mask work is optional. Motion, production activation and merging remain paused. |

## V2 mask and effect comparisons

Added for the static evidence set; offline checks only, not yet seen in Forever or the simulator. `/tui dev heartforge review v2` gains three tabs, and `review capture v2` now records eight poses.

- **Masked vitals** and **Masked cast** put trim only beside trim plus one supplied full-window mask on each native fill. The rails keep their `geometry.json` rectangles. A rejected attachment leaves the trim-only construction and is reported as `unavailable`.
- **Wardglass** compares the upper sheath, the crystal extension with an independent total inset, and the inset alone, with the V2 healing segment starting at the health edge. It includes combined and full-health cases and shows both textures raw and tinted. Effects draw above the fills and below the trim.
- The projected segments are anchored by the client to a static fill. Anchoring to restricted live values, a zero-width fill, and the extension's duplicate reading of the total are all still open.
- The live probe, motion, ownership and production paths are unchanged.

### Native result, build 0166fbf7

The owner's eight-pose sweep ran in Forever 1.60.1.71619 at 3440×1440, UI scale 0.64. All three V2 masks attached, 27 texture assignments were accepted and no settle timed out. Owner and overseer approval is still pending.

- Trim only shows no fill bleed, open seam or gap at 0, 1, 50, 99 or 100%. The 1% cast tick is faint. The masked cast columns differ from trim only by a handful of pixels, so trim only is the recommended construction.
- The bevel still reads as a thin bronze line. The trim polygon spans artwork y 5–50 inside a 54-unit shell, leaving about 6 units of metal above the health channel and 5 below power.
- Current/max power text is taller than the 10-unit channel. The shared type roles have no size below 13.
- Only the full-height crystal extension reads as crystal, and it disappears at full health. The 7-unit sheath and the inset read as a flat strip. Their vertical crop was changed after this sweep and is unverified.

## V2.1 bevel revision

Offline checks only; not yet seen in Forever.

- The owner's V2.1 kit replaces the 27 V2 textures under the same names (all match its manifest). V2 stays in git history at `e220f41c`, and the `0166fbf7` captures are the V2 comparison.
- Health moves to `[44,10,293,20]` and power to `[42,33,287,13]`. Shell, caps, socket, view and the cast rail are unchanged.
- The mask pages are gone: V2 showed no visible difference from trim only.
- **Wardglass** and **Ward amounts** compare the crystal extension, a full-height laminate (a native reverse-filled bar at .55 over the health rail) and the separate inset. The static `Ward` figure is a fixture. Above maximum health the laminate only fills the rail; that the figure stays truthful live, and what it shows with no shield, are unqualified.

### V2.1 native result, build 41c0d669

Seven-pose sweep on the owner's client at 3440×1440, 27 assignments accepted, no settle timeouts. Approval is pending.

- The iron bevel now reads as a solid housing and power text sits inside its 13-unit channel. No bleed or seams at the reviewed endpoints.
- The bronze edge is faint, so the frame reads mostly grey iron, and the unchanged socket looks warmer than the new metal.
- The laminate is the only treatment that shows protection at full health. Its facets are faint at 10% and 38% and clear above maximum.

## V2.2 Artisan Iron material

The owner rejected the V2.1 look. The V2.2 kit changes the RGB of 13 housing and socket textures (all 27 match its manifest). Geometry, rails, sigils, masks, effects, status materials and the renderer are unchanged. The `41c0d669` captures and that commit are the V2.1 baseline. Offline checks only; native approval is pending.

## R3 candidate

The owner approved the R3 compact visual direction and nine emblems; the exported assembly awaits Forever review. V2.2 and earlier stay selectable for comparison and rollback (`review v2`, `review assembly`). Offline checks only.

- `verify.cjs` passed on the kit. Its 26 textures are staged byte for byte under `media/HeartForge/r3/`. The nine emblems differ from the earlier sigils, so they are stored beside them. Shared status materials are reused.
- `HeartForgeR3.lua` holds the geometry table: 344×56 vitals (72 and 24 fixed slices), health `[59,9,272,18]`, power `[59,30,272,16]`, 256×26 cast, tested widths 300/344/410 and 212/256/322.
- `/tui dev heartforge review r3` shows assembly, endpoints, widths, class emblems, casting, states and a gameplay placement; `review capture r3` records the seven.
- Fills use the theme success, class resource and frame accent colors, not the proof's tint values. Numbers use the shared 13-unit gameplay value role, not the proof's 12.5/11.5/10/9.5.
- Static only: incoming healing, Wardglass with end gem, Last Stand rim and cast flow. Not built: the live probe, portrait mode, Vital Echo, motion and reduced motion, Layout Studio anchors, saved selection and Canvas preview.
- Pending: native captures, 1920×1080, secure behavior, restricted values and performance.


### R3 native capture, build 5fd33a66

Forever 1.60.1 (71619, interface 16001), 3440×1440, UI scale 0.64 (about 413×67 pixels for 344×56). Report: 1 case pass, 0 fail, 26 of 26 texture assignments, 0 settle timeouts, 0 TwichUI blocks, seven poses. The 26 staged files match the kit manifest's TGA hashes. Screenshots are the client's JPGs, not PNG.

- Matches the assembly proof: silhouette, cap joins and socket at 300/344/410 and 212/256/322, nine emblems, critical rim, no fill bleed.
- Differs: health, power and cast fills are paler than the proof (theme colors); incoming healing is faint; the 1% sliver is almost hidden under the trim point and 99% is close to 100%; over-maximum absorb looks the same as 100%; the rogue hood is weak on the dark socket.
- Pending: bright scene, 1920×1080, combat placement, and everything listed as not built above.

## R3.1 comparison

The owner's review of the 5fd33a66 capture: fix the health reading first, compare the proof's colors, and judge the intended placement. R3 stays selectable as the control. Static native fixtures only; no live data, production stays off. `/tui dev heartforge review r31`, record with `review capture r31` (eleven poses).

- Health read (B): the full-height crystal is drawn lighter over the health fill than over the empty well, split by native anchors to the fill texture. A two-screen-pixel ivory edge, anchored to that same texture, sits above healing and protection. Nothing reads or compares a value. Anchoring to the fill is not yet qualified with live or restricted values.
- Incoming healing is the proof mint at lower opacity. The absorb total is written above the right cap from fixture text (6,500 for 130% of 5,000).
- Cast edge (B): ivory with a dark companion, reaching two units past the rail so the spell name cannot hide it.
- Proof colors: health 588B35, mana 176CAA, rage BF4433, energy ECC23B, cast D69C37, healing 91ECC7, in a Test Lab table only. Not theme tokens, no profile writes.
- Placement: a temporary preview above the player's own action bars (their rectangles are read, nothing moves), with the below-bars pose kept. Timeflow's position and any overlap are recorded, not adjusted.
- Audit: the shared `living_vitals`, `refined_satin`, `gilded_enamel`, `quiet_ink` and `charcoal_track` files are byte-identical to the kit's `shared/`, and the 26 R3 textures match its manifest. `Materials.Path` applies no user override. The grain is white-tinted on top of the fill, as in the proof. So the color gap comes from the theme tints, not double tinting; the capture reads each fill's tint, alpha, blend and layer back from the client to confirm it.
- Pending: native review, 1920×1080, dark and bright scenes, live values, secure behavior, performance, motion.

### R3.1 native review and left-end fit

Build 5b18f60f, 3440×1440, UI scale 0.64: 1 case pass, 11 poses, 0 settle timeouts, 0 TwichUI blocks. The preview sat above `TwichUIActionBar1`; Timeflow was not visible. One scene only: a second scene and 1920×1080 are missing.

- Read back from the client: proof tints and current theme tints as expected, alpha 1, grain white. No double tinting.
- The health edge is clear at 70% under every shield. At 100% it hides in the right tip. Incoming healing stays faint, above all under a shield. The rogue hood stays weak. Three nav labels were cut off (shortened now).
- The owner asked for a better left-end fit. The bars were already behind the art; the left slice's curved opening and corner blocks were the problem. `tools/make_heart_forge_fit.py` derives `vitals-left-fit.tga` (the kit file is kept): both wells run to the socket diamond, and B starts its rails at x=40 instead of 59 so the socket clips them. R3 (A) is unchanged.
- Cost of the fit: the diamond covers part of the first 7% of a fill (up to 19 units at mid height, less toward the rail's outer edge). At 1% only a very small corner shows.
- The cast edge now sits under the trim and stops short of the pointed ends.

### R3.1 fit capture and the corrections that followed

Build b7e90f73, 3440×1440, UI scale 0.64: 1 case pass, 11 poses, 27 assignments, 0 settle timeouts, one scene. Timeflow not visible.

The socket fit held at 300, 344 and 410 units with no gaps on the left. Three faults were visible and are corrected, **not yet seen in game**:

- 1% looked the same as empty. The fitted bars started under the socket. The value rails are back at the kit's 59 to 331, and a second pair of native bars fills the run from the socket (40 to 59) from the same value at the same rate: full from about 7%, empty at 0, nothing read or compared. Below 7% a short gap shows between the socket and the rail sliver. The decorative run makes a half bar look about 53% long.
- Incoming healing was dark and merged with the crystal. It is now more opaque and drawn above it.
- The cast edge was hidden by the spell name once it sat under the trim. It is above the trim again, clear of the pointed ends.

Still open against the review: a second (bright or dark) scene, 1920×1080, Timeflow in the placement, and the rogue hood, which is weak in the approved art.

### R3.1 right-end fit

Capture of 583b09fd (3440×1440, a bright dock scene, 11 poses, 1 case pass): 1% now reads, incoming healing is a distinct mint, and the run into the socket had no health tint in current theme colors (drawn white). That tint is fixed.

The owner asked for the same fit work on the right. `tools/make_heart_forge_fit.py` now also derives `vitals-right-fit.tga`: each well ends on a straight cut parallel to the cap's outer chevron, down to the gem bezel, and B's rails end at 332 instead of 331. The kit files and R3 are unchanged. The cast bar's ends are mirror images in the kit and were left alone. Offline composite only; not yet seen in game.

### R3.1 both ends, native

Build e7270835, 3440×1440: 1 case pass, 11 poses, 28 assignments, 0 settle timeouts. Both ends hold at 300, 344 and 410 units with the kit's chamfer gone and no see-through. Two small faults, corrected after this capture and **not yet seen in game**: a faint line at x=59 (the grain is uneven along its length and restarted at the join, now mirrored there), and a fleck of the health edge beside the cap at 100% (the edge now stops just short of the tip).

Still open: 1920×1080, Timeflow in the placement, the rogue hood.

## R3.1 final visual checks

Baseline: build b3f58c9a (includes 548a46d1), 3440×1440, UI scale 0.64, 11 poses, 1 pass. The join by the socket and the fleck at full health are gone. The Test Lab's single 5 ms slice overrun repeated in all five r31 runs (5.6 to 6.2 ms, in the capture case); it is not a combat measurement.

Changes after it, Test Lab only, **not yet seen in game**:

- Low values: the socket run and its second bars are gone. Each fitted fill is one native bar slanted along the diamond with `SetVertexOffset` (health leans at the top, power at the bottom). Width on every row is exactly the value's share of 286 units, empty is empty, and nothing reads, compares or floors a value. Cost: the leading edge is slanted like the socket, and at full the bottom of each rail reaches the cap a little before the top. Whether Forever keeps vertex offsets on a status bar fill is the thing to verify.
- Health edge: a one-pixel warm line, plus the two-pixel ivory line only inside the crystal's own rectangle (a native clip, no state read). The endpoint behaviour of that clip with no shield needs the capture. The earlier solid line is shown beside both.
- Protection is drawn as a crystal under the fill and a lighter one over it, so draw order does what the two clips did.
- Cast edge: honey gold, bright at the top and bottom, faint behind the name, under the lettering. Static.
- Rogue: `sigils/rogue-lift.tga` brightens the hood edge and dagger; the kit file is kept.
- `review capture r31` is now fourteen poses, including a pressured pose with a labelled sample absorb total.

### First native capture of the slanted fills (build 8d946f6b) and the changes after it

One run, 3440×1440, UI scale 0.64, warm daylight (Valley of Spirits). Timeflow did not appear in it. The slant applies in
Forever (`fill.shear.supported=true`). Five 5 ms slice overruns, worst 6.9 ms; earlier R3.1 runs had one, 5.6 to 6.2 ms.

Found: the edge line hid the 1% health sliver; 99% and 100% looked alike; the cast edge still read as a text cursor; two
page names were cut off.

Changed, checked offline only: the right cap's cut now runs at the fills' slant; the plain edge line is partly clear; the
candidate's cast edge is two short tips without the kit's streak; the pages are "No text" and "At full"; the fills of one
rail share a clipping window. Whether the shared window removes the extra overruns needs a native run.

### Final native capture for the R3.1 decision (4a7afdec, deployed as 4bce7bbc)

One run, 3440×1440, UI scale 0.64, 14 of 14 screens, one dim scene. Held in game: the 1% sliver shows, 99% differs from
100%, the right cut is parallel to the fills, page names fit, and the cast edge has bright tips with a dimmer middle. At
54% the fill still ends in the gap of "Greater Heal", so it can read faintly as a cursor. Three slice overruns, worst
6.2 ms (the run before had five, worst 6.9 ms).

Not covered: 1920×1080, a bright scene, Timeflow (not visible in the run), live values, combat, secure interaction,
restoration, taint, performance and animation. Shield totals and all values are samples.

## Personal Vitals: settings design (2.11)

Approved January 1. The frame on screen is not built: nothing here replaces the game's player frame or cast bar.

- Renderer: `!!!TwichUI/vitals/Renderer.lua`, art in `!!!TwichUI/media/vitals/`. Settings and Test Lab both draw with it.
- Saved design: `TwichUIDB.ui.personalVitals` (`vitals/Config.lua`). Not shared between players until the frame is live.
- Page: Interface, after Action Bars. Card art `media/design-v1/Cards/personalVitals.blp`, original in
  `assets/originals/cards/`.
- Layout Studio elements are registered but stay hidden until the frame is live.
- Capture: `/tui dev heartforge review capture vitals`. It puts your saved design back afterwards.

Open: the page has no navigation icon of its own (it borrows `reminderShow`); the Interface directory now has 13 cards
and needs a fifth row, so it scrolls; not checked in game, at 1080p, or with the Test Lab removed.

### R3.1 native run on 75a3d8f0 (January 1, 13:08)

3440×1440, UI scale 0.64, 14 of 14 screens, 1 overrun (5.2 ms). Static fixtures, one scene; 1080p not covered.

- 0% draws no health; 1% shows a sliver; 1 to 8% each step further. Mana does the same downward at 300, 344 and 410.
- 98, 98.5, 99, 99.5 and 100% advance in order. 99.5 and 100% are nearly indistinguishable. The light health edge is
  still drawn at 100%.
- Cast 42 to 62%: the gold tips follow the fill. At some steps a tip crosses the spell name. A long name is shortened
  at 212 and 256 units and fits at 322.
- Nothing broken. Sheets: project files `heart-forge-r3/final-75a3d8f0/`.

### Personal Vitals capture on 80d7616c (January 1, 13:38)

3440×1440, UI scale 0.64, 34 of 34 screens, renderer count 48 first and last, edit/undo/redo/reopen/reset values as
expected. 32 overruns, mostly 9 to 12 ms, two of 32.5 and 16.6 ms in the edit group; each step was a whole pose, so
no single action is attributed (the capture now records `prepare.ms.<pose>`).

- Capture faults, fixed and unseen natively: the Values screen and the scrolled cast inspector showed Health.
- Fixed: "Select part" cut off Cast bar.
- Interface directory scrolls with 13 cards. Proposed, waiting for the owner: four across.
- Simulator only: the page draws with no Test Lab loaded, and at 1920×1080.

## Personal Vitals refinement (January 1, Rich's brief)

Starting build: source 7d041053, installed as 7c7e5ac8f83a.

- A category directory that would scroll at three cards across takes four when the pane is wide enough and four fit.
- Own page icon. Status stays "Design only".

### Icon and text controls (owner supplement)

- The owner's icon replaces the drawn one. It is a standalone pair in `media/icons/`, outside the generated sheets; the
  master is `assets/originals/icons/personalVitals-master.png`.
- The Behavior view stays with its two rows (a review of the e983c329 capture found it had gone).
- Five readouts (health, power, shield total, spell name, cast timer) resolve color, size, font and outline on their
  own, then from Values, then from the theme or role. Health and power also resolve alignment and shortening. Saved
  `""`/`0` means inherit; a chosen value stays. Offsets are bounded so the spell name and timer keep their own room.
- Added: incoming heal tint and opacity, crystal strength over filled health, own cast opacity, cast tip on or off.
- The capture has a `text` step and an `icon-registry` sheet for these.
- Inspector lists every part, offers the sample that shows a missing one without saving anything, has "Actual size",
  and hides the sample controls in Behavior.
- Cast accents sit on the rail's lips only. No health or cast accent at empty or full. 100% means full and a shortened
  pair is written out when it would read equal. The crystal over occupied health is a faint neutral facet.
- Live values the client restricts are never compared, so their boundary stays drawn at full and empty.

Capture: `/reload`, leave Settings closed, then `/tui dev heartforge review capture vitals`. One timed pass without
screenshots, then 48 screens. By hand: the same run at 1920×1080, and one screenshot with Test Lab turned off.

The simulator cannot show the cast accents or health edge (its status bar texture does not shrink with the value), and
its colors are paler than the client's.

### Overseer assignment 01 (settings refinement and qualification)

- Spell name selection: the name is drawn at the left of a centred box, but its target was computed as centred text. The
  targets now come from `Renderer.TextSpan` and the regions' own justification. The capture's `targets` step clicks the
  first, middle and last letters of every readout at its place on screen, across 13 fixtures at Fit and 100%.
- The capture checks what is on screen for Behavior, Design, Fit and Actual size.
- `/tui dev heartforge review capture vitals` is run twice: the first run saves a throwaway design
  (`TwichUIDB.ui.personalVitalsReloadCheck`) and offers a reload, the second checks and removes it, then captures. The
  player's design is never written.
- Cast tip sheets compare the current tip, no tip and a bevel-only tip at 212, 256 and 322. The default is unchanged.
- Timing facts split cold load into addon load and page open, and measure each piece of a change.
- Native run of ed6c1d77 (X-Build da4b33c3ce9b, 3440x1440): 316 of 316 targets and the reload check passed. The renderer
  count check failed because the timing probe built a second renderer (fixed). The screens showed a stale zoom readout
  after Actual size and a shield total target set too high; both fixed, checked in the simulator only.

### Overseer assignment 02 (settings qualification)

- The capture runs on a throwaway design (`Config.Use`), held in memory, so a reload in the middle of a run returns to
  the player's own. The left-over table is removed the next time the Test Lab loads.
- Renderer reuse: the same frames are checked after every screen, edit, undo, reset and reopening, and the creation
  count is read before the timing probe. The probe is built once a session.
- The inspector builds each field the first time it is shown (`spec.lazyFields`, Personal Vitals only).
- Subtle draws the bevel-only accent. Off is unchanged.
- The renderer's method is `SetStyle`, which keeps the Test Lab inside its safety scan.
- Known: each step of a slider drag is its own undo step, in every page built on the shared editor.

## Assignment 03: live Personal Vitals (housing since replaced, see 03A)

- `!!!TwichUI/vitals/Unit.lua` reads the player's health and primary power and writes their text. Restricted values
  are only handed to native widgets and formatters. `vitals/Live.lua` owns the frame, the events and the switch.
- Off by default: Settings, Interface, Personal Vitals, Behavior, "Show health and power on screen". Blizzard's
  frames, bindings and other addons are not touched. It takes no mouse input.
- Evidence: turn it on, play, then `/tui dev heartforge review capture live` out of combat. It records counts (never a
  reading), costs and pictures, and leaves the player's design and switch as they were.
- Not built: live cast and channel, heal prediction, absorbs, motion, secure clicks, other unit frames.

## Assignment 03A: Tempered Bronze

- The owner's chosen housing replaces the slanted R3.1 fills: two rectangular tracks with the same left edge and width.
  Art is in `!!!TwichUI/media/vitals/tempered/`, layers and master in `assets/originals/vitals/tempered/`.
  `tools/make_tempered_art.py` sizes it to at most twice its normal size: at the supplied size it broke up on screen.
- Health and power draw the chosen bar texture and nothing over it. The R3.1 grain overlay was removed at the owner's
  request, so a texture reads as it does in the Design Studio.
- The moving end is rounded by a fixed 384x16 mask anchored to each fill texture's right edge, so the client moves it,
  eased or not, with restricted amounts too. No width is read. A client that refuses the mask keeps the square end.
- The straight boundary lines are gone. The replaced R3.1 slices are in `assets/archive/vitals-r31/`; the socket, center
  slice and gem that the R3 Test Lab control still draws moved to the Test Lab's media.

## Assignment 04: live cast and channel bar

- `vitals/CastUnit.lua` reads the client, `vitals/CastFlow.lua` decides how a cast ended, `vitals/LiveCast.lua` owns the
  frame and switch (`personalCast`, off by default). `Renderer.lua` draws it.
- The client's duration object drives the fill (`SetTimerDuration`) and the time text (a duration text binding).
  `castBarID`, which is never restricted, keeps a late event from clearing a newer cast.
- "Interrupted" is shown only when the client names who did it. A finished and a broken-off channel look the same.
- Evidence: `/tui dev heartforge review capture cast`. Its casts are demonstrations; only its `played.*` counts are live.

Still to do before release:

- Incoming-heal notches: fixed in Assignment 05, not yet seen in game.
- Live coverage of channels, interruptions, failures, pushback, reload mid-cast and combat.
- Reload persistence of material choices, and Reduce Motion in game.
- Asset manifest, expected-value lists, full suite, and an artwork compression review.

## Assignment 04A: Spearpoint cast housing

- The owner's chosen three-piece housing replaces the R3.1 cast slices, which moved to the Test Lab's media. Art is in
  `!!!TwichUI/media/vitals/spearpoint/`, master and exporter in `assets/originals/vitals/spearpoint/`.
- The cast fill's moving end uses the health and power mask at 384x12. The live bar is at HIGH strata.
- 04B: with the spell icon on, `spearpoint/socket-left` replaces the left spear and the track starts 10 units in. The
  picture is set on every cast, shown or not, so a mid-cast toggle can't show an earlier spell. Source is in
  `assets/originals/vitals/spearpoint-socket/`.

## Assignment 05: incoming heals and Wardglass (built, awaiting native capture)

- One `UnitHealPredictionCalculator` per live frame (`vitals/Unit.lua`), reused. The client clamps: a heal to the missing
  health (`MissingHealth`, overflow 1.0), a shield to maximum health (`MaximumHealth`). Amounts go straight to
  StatusBars and `C_StringUtil.TruncateWhenZero`; Lua never compares or adds them.
- `Renderer:SetPrediction(maximum, incoming, absorb, total)` is the shared entry point for other unit frames.
- Layers, bottom up: well, strong Wardglass (reverse fill from the right, visible only where uncovered), heal bridge,
  health, pending heal, the Wardglass rim over both, frame, diamond light, text.
- The bridge is a 0 to 1 bar under the health fill's rounded end (full for any heal), which closes the corner notches.
  The diamond light is a 0 to 1 bar too, so any shield lights it without a comparison.
- Shield total: plain whole number, never shortened (a restricted value can't be shortened and hidden at zero).
- Art (05A, Veilglass, `media/vitals/veilglass`): jade `healing` tinted by the heal color (Heart Forge default #82F9B1),
  blue glass `wardglass` under health at .85, `ward-rim` over health and heals at .60, clear in the middle. The pending
  heal's leading end is square. The earlier `effects/healing` and `effects/wardglass` moved to the Test Lab's R3 control.
- Supported but not shown: own and others' incoming heals are returned separately (`GetIncomingHeals`). Heal absorbs
  are available and not drawn.
- Events are registered only while incoming heals or Wardglass are on. Nothing polls.
- Capture: `/tui dev heartforge review capture ward`.

## Cast bar lag mark

The end of each cast (the left end of a channel) is marked by the world latency from `GetNetStats`, a second status bar
whose range is the cast duration's total, so nothing is divided in Lua. Settings: Show your lag, Lag color.

## Assignment 06: Vital Echo and Last Stand (built, awaiting native capture)

- Vital Echo: a status bar under the health takes the same reading, eased with `ExponentialEaseOut`. Lua never keeps or
  compares a reading. The client has one easing curve. With smooth health on, the echo reads health afresh a moment
  after it changes (Quick .08 s, Balanced .13 s, Lingering .28 s; one timer at most, so hits cannot keep postponing it),
  which gives the trail its hold without storing a reading. With smooth health off it eases at once, as before.
  Snapped (no trail) on maximum health changes, world entry, death, revival, restriction changes and restyle. Off under
  Reduce motion.
- Last Stand: `UnitHealthPercent("player", false, curve)` into `SetAlpha` on two socket textures (full at 20% and
  below, gone above 25%). Hidden when dead or a ghost. No entry swell: Lua cannot know when the threshold is crossed.
- Health track layers, bottom up: well, echo, Wardglass, heal bridge, health, heal, Wardglass rim. `effects/last-stand`
  moved to the Test Lab's R3 control.
- Capture: `/tui dev heartforge review capture stand`.

