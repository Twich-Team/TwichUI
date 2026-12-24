# Auraweave native-client acceptance checklist

**Status: native qualification pending.** The owner observed initial tracking
functionality in the earlier candidate. That does not qualify this refinement's
artwork, fonts, motion, combat lifecycle or EllesmereUI placement. The current
owner screenshot is still absent. Offline tests use synthetic frames and capture
acknowledgements; no native-client run or screenshot is claimed here.

## Owner-started Studio capture

Use the development candidate with the matching `TwichUI_TestLab` folder installed
beside `!!!TwichUI`. Test Lab is excluded from production packaging. In the actual
Forever client, outside combat:

1. Open **Test Lab (development)** from TwichUI's data bar menu. Alternatively,
   `/run C_AddOns.LoadAddOn("TwichUI_TestLab")` loads the development addon.
2. Finish any current Settings edit and close the Settings window. Leave Test Lab
   available. Record the candidate identity, client build, locale, resolution and
   UI scale alongside the evidence. Keep the existing profile and enable state.
3. Start the explicitly opt-in sweep:
   `/run TwichUI.TestLab.AuraweaveReview.Start()`.
   A second start, combat, another running Lab case, an already-open Settings
   window, or unavailable capture support refuses the start without navigation.
4. Let the sweep navigate the existing Settings window. Avoid changing the active
   profile, tab, scope or inspector. Combat, profile changes, closing/navigation
   away, or changing the requested inspector interrupts the review. Use the
   existing Lab stop path if needed; the cooperative runner also enforces its
   60-second case budget. This is a budget, not a measured client run time.
5. On completion Settings closes and Test Lab returns. Copy its report. Preserve
   the numbered native screenshots and their capture epochs. The existing Live
   collector/export workflow is described in [testing.md](testing.md#live-client-review).
   A normal logout/reload saves the development-only scratch evidence report.

The sweep does not enable Auraweave, change a preset, edit configuration, migrate
a held/future profile, switch profiles, start gameplay or inspect native aura
objects. It uses the current profile, including read-only profiles. Preview
playback is stopped before captures and remains stopped on completion, error,
interruption and runner refusal. Existing scope/selection/show-all view state is
restored only if the profile generation remains unchanged. These are transient
view changes, not saved appearance changes. Profile changes are never undone.

The requested screenshot sequence is:

| Number | Pose |
| --- | --- |
| 01 | Design page |
| 02 | Auras page |
| 03 | Position page |
| 04 | Profiles page |
| 05 | Bars inspector |
| 06 | Background inspector |
| 07 | Fill inspector |
| 08 | Icon inspector |
| 09 | Name inspector |
| 10 | Duration inspector |
| 11 | Stacks inspector |
| 12 | Border inspector |
| 13 | Motion inspector |

Inspector captures use an explicitly selected **All** editing scope. The current
appearance, including helpful/harmful overrides, is preserved. All values shown
in the Studio sample bars and target schematic are simulated. No live aura text,
remaining time, fill width, visibility, geometry or animation progress is read.
The shared Live helper measures only the independent Settings window and its
owned descendants, flags truncation candidates and waits for the client's
screenshot acknowledgement. Acknowledgement proves that a screenshot was
accepted, not that its visual content or gameplay is correct. Failed screenshots
fail the case; a missing acknowledgement stops the run.

## Interpret the report

The ordinary **Auraweave capability facts** category runs without UI captures.
The owner-started Studio sweep also records these facts and Live diagnostics:

- Public capability, anchor, pending/reload and optional fallback facts.
- Helpful/harmful motion requested/actual mode and reason; shown-alpha,
  source-support, client-qualified and assignment-support booleans/reasons. Sticky `fallback`, `partialFallback` and `fallbackReason` preserve failures across prepared rows; the reported mode is not a promise that every row adopted the same optional effect.
- Helpful/harmful requested/actual duration format, formatter availability,
  low-time-color availability and reasons. `warningSeconds` is a configured
  threshold, not an observed duration. Duration `fallback`, `binderFallback` and `partialFallback` distinguish formatter/color fallback from partial native binder rejection; a successful later row does not erase earlier fallback.
- `auraweave.prepared.*`: cumulative configuration work from Motion.Counters:
  initializer calls, created groups/animations/formatters/color curves, registered
  shown loops and optional fallbacks. `shownRegistrations` names the module's
  cumulative `shownGroups` field. **None are active-aura, visible-row or playing-
  animation counts, and none are measured native CPU/memory.** Repeated captures
  do not reset or reinterpret them.
- Screenshot/layout results and shared observed Lua-error / blocked-action checks. The existing diagnostics gauges `auraweave.motionGroupsPrepared`, `auraweave.motionAnimationsPrepared` and `auraweave.motionFallbacks` also expose cumulative preparation/fallback counts, not current aura/animation counts.

Only explicitly allowlisted scalar fields are serialized. Native formatter,
curve, animation, frame and region objects are excluded. Unknown nested payloads
and active-state fields are not dumped. Missing native capability does not become
successful gameplay qualification. `auraweave.live.acceptance` and the visual
verdict remain pending even after every automated capture succeeds.

## Review the actual screenshots

- [ ] All 13 poses exist, correspond to their badges, and have no unexpected error
  or blocked-action report. Explain missing/skipped poses separately.
- [ ] Compare actual-size 18px bars with approved references 01 and 06: restrained
  ink, charcoal depleted track, crisp ivory text, thin optional bronze framing.
- [ ] Every inspector keeps its selected element and All scope obvious. The
  preview stays useful when changing inspectors; controls and labels fit.
- [ ] Auras, Position and Profiles remain usable inside the existing Settings
  shell. Read-only profile actions are visibly disabled without altering data.
- [ ] Assess actual game font loading and locale glyph coverage; a simulator font
  fallback cannot substitute for this review.
- [ ] Repeat manually at the owner's supported narrow/wide Settings sizes and
  UI scales. This automatic sweep does not resize or save the window geometry.
- [ ] Record screenshots and findings for helpful/harmful styles and chosen
  presets. This read-only sweep does not change presets or overwrite overrides.

## Separate owner-led gameplay qualification

These require the real client and owner input. They are **not** exercised or
passed by the Studio sweep. Any configuration choices below are made explicitly
by the owner outside the read-only capture case.

- [ ] Confirm the candidate/client identity, native capability and optional
  fallback reasons. Resolve reload-required feedback before judging saved styles.
- [ ] Friendly, enemy, mixed, no-target and rapid retarget: confirm discovery,
  filtering, native sorting, ownership, original-duration cap, stacks and removal.
  Check permanent effects without inventing a remaining duration.
- [ ] Confirm native remaining-time fill and text stay authoritative through
  apply, refresh, removal and expiration. No sample values appear on the live HUD.
- [ ] Normal and reverse fill: full, partial, nearly zero and empty fill. Rich
  material and breathing remain within actual fill; typography/track/icon remain
  stable and readable. No glow survives aura removal or leaks into depleted track.
- [ ] Static, Subtle, Enhanced, reduced motion and zero intensity: confirm actual
  motion matches the reported capability and is restrained. Moving preview wisps,
  motes, glints and refresh/expiration cues do not promise equivalent live layers.
  Assignment support remains false where composition is unqualified; do not treat
  assignment as refresh or claim an unsupported flash.
- [ ] Native / twoUnits / seconds / decimal formatting and native low-time text
  color: compare locale spacing, long durations, threshold transition and refresh.
  Reduced motion does not invent timing or remove native timing semantics.
- [ ] Widths 100–700 and heights 14–48: check independent name/duration/stack
  fonts, shadows, outlines and alignment; long names truncate without overlap.
  Effective icon/font caps are expected when the requested dimensions cannot fit.
- [ ] Missing font/statusbar providers retain the chosen names and display an
  honest fallback. Check icon crop, icon/bar border thickness, tint and opacity.
- [ ] Combat enter/leave, target changes and settings edits: tracking continues,
  protected changes defer as documented and no taint/blocked action appears.
- [ ] Disable/re-enable, HUD hide/show, world transitions and pooled reuse while
  motion is active: no orphan animation or stale cue, and no duplicate pools.
- [ ] EllesmereUI present/absent and manual anchor: alignment, width matching,
  scale, growth and offsets work without changing EllesmereUI's frames/settings.
- [ ] Use the existing TwichUI diagnostics and Test Lab workflow to record actual
  CPU/memory for Static versus moving modes, representative/default/max limits,
  repeated retargeting and hide/show. Prepared counters are not that measurement.

Owner screenshot review, gameplay findings and measured native diagnostics are
still required. Keep offline, simulator, screenshot-reviewed and native gameplay
evidence separate; no release acceptance follows from an automated PASS alone.
