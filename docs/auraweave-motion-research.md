# Auraweave live motion: Forever public-boundary investigation

## Early implementation recommendation and interface

**Live decorative motion is source-supported.** Preserve the working native
container, its two persistent groups, duration binder and immutable initializer.
Inside that initializer, prepare an original bounded alpha animation on the
native status bar's own fill texture and register it using
`button:AddAuraShownAnimation(group)`. Native code starts the loop when an aura
becomes shown and stops it when the aura is cleared. This requires no aura,
duration, fill-width, text or animation-progress readback, polling or Lua updater.
It modulates actual native fill pixels; it cannot paint outside that fill.

Implemented independent module contract in `!!!TwichUI/auraweave/Motion.lua`
(lead integrates its TOC and native initializer call):

```lua
R.AuraweaveMotion.BindNative(button, regions, immutableStyle, polarity)
-- Called once, only inside initializeFrame, after Appearance.Create and before
-- SetDurationBar. regions.bar already has its final status-bar texture.
-- May obtain bar:GetStatusBarTexture() once here to configure that texture;
-- this obtains an object reference, never its geometry or timer values.
-- Builds Alpha + BOUNCE groups, then AddAuraShownAnimation; no direct Play.
-- Returns a plain capability summary; no frames/regions/groups escape.
-- Static / reducedMotion / zero intensity: no animation allocations or binders.
-- Subtle: restrained fill breathing; Enhanced: bounded stronger breathing.
-- Native owns start/stop. No callbacks/scripts on adopted objects.
```

Use fixed configuration amplitude and cycle lengths (kit suggests 2.8–4.5 sec),
independent of aura duration. Keep text, track and icon out of the breathing
target. A low-amplitude fill breath is an initial live implementation, not full
approval of the layered Living Ink storyboard. Preserve reload-required status
for captured motion/style changes until a separately verified safe replacement
mechanism exists. Lead retains Native.lua, configuration and TOC integration;
Motion.lua ownership is assigned to this workstream; Native/Config/TOC integration
remains lead-owned. The shared B/D interface is recorded at
the external review packet (`interfaces/motion.md`).

Native assignment and pandemic binders also exist. Assignment is not refresh;
pandemic is not a universal last-three-seconds or expiration signal. Do not
promise those effects under the wrong name. Independent layers anchored/clipped
to native fill and flipbooks need additional qualification below.

## Evidence identity and limits

Requested TwichUI base: `b87d13f35388ffa2ba3113ed2f19d47781326afb`.
Read-only local Forever reference:
`bebcb6bf309cf41b41bd74f8ca651e6a105b2676`, version `1.60.1.70938`.
An independent `git ls-remote` resolved public `refs/heads/forever` to
`d3c9f5a2632e742b0314bd01ac547abf30d4b8f5`, version **1.60.1.71542**.
Fifty-four current raw source/API files were fetched in memory from that exact
revision and match the local reference byte for byte. Paths, current SHA-256,
line counts and URLs are recorded in
the external review packet (`current-source-identity.json`, development evidence,
not runtime packaging). No source checkout was modified, and no external
implementation was copied into addon code.

All capability conclusions here are **source-supported, not client-proven**.
The owner's initial native functionality observation is encouraging but does not
qualify decorative animations, clipping, combat lifecycle, native typography or
current EllesmereUI geometry. The missing owner screenshot has already been
requested by the lead; none is assumed available in this investigation.

Source links below pin the current public revision, not a moving branch.

## Native registration and secrecy boundary

- [CustomAuraButton.lua:314–338](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua#L314):
  public `AddAuraAssignedAnimation` and `AddAuraShownAnimation` adopt groups.
  The shared mixin is exported through `CustomAuraButtonInboundMixin` (379).
- [AuraContainerUtil.lua:311–400](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerUtil.lua#L311):
  group, animations and targets are validated before adoption. The group and
  animations must descend from the button; target may be the button or its
  descendant region. Explicitly forbidden/protected inbound objects fail.
  Adoption forbids parent changes, adding animations, changing targets and
  querying progress; targets receive secret Alpha, VertexColor and TexCoords
  aspects. This is a public one-way binding, not permission to inspect results.
- [FrameProviders.lua:75–94](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerFrameProviders.lua#L75):
  initializer runs before access restrictions, followed by native display update.
  Create/configure all groups, targets and animation parameters there. Do not
  retain objects for runtime mutations or install scripts/private hooks.
- [Shared.lua:101–109](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerShared.lua#L101):
  native providers allocate batches of ten, then apply
  `DenyTaintedAccessWhenAurasAreSecret`; allocation is not visible aura count.

## Exact motion and lifecycle capabilities

| Mechanism | Source-supported behavior | Recommendation / remaining client check |
| --- | --- | --- |
| Alpha animation | `CreateAnimationGroup`, `CreateAnimation("Alpha")`, `SetFromAlpha`, `SetToAlpha`, duration and smoothing; `SetLooping("BOUNCE")` | Primary live implementation. Target only fill/decorative pixels, not readable text. |
| Repeat loop | `SetLooping("REPEAT")` | Valid for native flipbooks; never infer an aura period from loop phase. |
| Native aura shown | `AddAuraShownAnimation` → play on false→true shown, stop on clear | Correct lifetime binder for decorative loops. No addon OnShow/OnHide hooks needed. |
| Native assignment | `AddAuraAssignedAnimation` → stop on Assignment, play if assigned aura non-nil | A short assignment flourish is possible. Initial display, retarget and pool reassignment may trigger it; it does not prove a newly cast application. |
| Native aura update | Native `UpdateAuraInstance` uses Update mode | Duration/stack display refresh is automatic; there is no public generic aura-refreshed animation binder in these files. |
| Pandemic | `AddPandemicEnterAnimation`, `AddPandemicActiveAnimation`, `AddPandemicLeaveAnimation`, `AddPandemicRegion` | Native-controlled optional refresh-window decoration for qualifying auras; do not label it universal expiration/refresh. |
| Arbitrary last-N-seconds pulse | No matching native threshold animation registration in current custom button or StatusBar API | Not established. Do not build Lua estimates or inspect duration to supply one. |
| Low-time text color | `SetDurationText(fs, {textColor={curve=..., property=RemainingDuration}})` | Native color cue is available without reading timing; qualify actual client rendering. |
| Play-on-show property | No `SetPlayOnShow`, `PlayOnShow`, `playOnShow`, `StopOnHide` or `stopOnHide` API/source match in this checkout | Use the actual native shown binder. XML or addon `OnShow` script tricks are unnecessary and forbidden on the native button. |

The exact lifecycle evidence is
[CustomAuraButton.lua:402–413, 684–725, 744–815](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua#L684).
`ApplyAuraAssignmentAnimations` explicitly checks Assignment mode; Update mode
does not restart it. Shown loops persist across normal updates. On clear,
Assignment groups are stopped, Shown groups are stopped, and pandemic-active
groups are stopped. The provider then hides the released frame
([FrameProviders.lua:115–127](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerFrameProviders.lua#L115)).
This is stronger evidence than assuming any generic animation automatically
stops whenever an ancestor hides.

Disabling via public `container:SetEnabled(false)` updates event registration
and requests native rebuilding
([AuraContainer.lua:28–33](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainer.lua#L28)).
Native dirty phases reset assignments; disabled containers do not reacquire
frames ([ManagedAuraContainer.lua:63–79, 591–605](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_ManagedAuraContainer.lua#L591)).
Hide the owned holder immediately as the existing engine does. Do not claim that
the asynchronous native reset has already completed on the same Lua instruction.
Client acceptance must check disable while active, HUD ancestor hide/show,
world transitions, rapid retarget, expiration and pooled reuse. No addon animation
registry or per-aura cleanup callback is necessary for this initial contract.

`RemoveAuraShownAnimation` and `ClearAuraShownAnimations` remove registrations;
their implementation does **not** stop those groups. Likewise for assignment and
pandemic list removal. Do not equate unregistering a loop with stopping it.
Configure once in the immutable initializer; do not use removal as a runtime
reduced-motion switch unless separately qualifying explicit stop/rebind access.

The [AnimationGroup API:10–25, 275–365](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleAnimGroupAPIDocumentation.lua#L275)
documents Play, Restart, looping, Stop and SetToFinalAlpha. Build complete groups
before adoption, keep `SetToFinalAlpha(false)` for transient effects, and avoid
simultaneous groups writing the same target/property. In particular, an
assignment Alpha flare and a shown Alpha breath on the same fill are not an
established compositing scheme. Separate a supported flourish target or keep
the baseline shown loop alone. Never translate/scale the actual native fill.

## Layers, native fill extent and clipping without readback

The duration bar uses `SetTimerDuration(nativeDuration, interpolation, direction)`
inside native code ([CustomAuraButton.lua:615–630](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua#L615)).
The only native duration-bar binding is singular: `self.durationBar` is replaced
by `SetDurationBar`. Binding three separate StatusBars successively would leave
only the last bound, not create three synchronized native fills.

Three distinct implementation levels deserve different evidence labels:

1. **Actual fill texture Alpha:** obtain the existing texture object in the
   initializer, create its group, register it and discard references. Alpha
   changes no fill geometry or UVs. This preserves the engine-rendered fill
   shape by construction and is the strongest first live candidate. Precompose
   supplied material/threads/edges in that fill for rich artwork independently
   of whether additional live layers qualify.
2. **Prepared overlays anchored to the fill object:** a texture owned by the
   native bar can `SetAllPoints(fillTexture)` once before adoption. Native anchor
   relationships then follow the fill rectangle without a getter or resize
   callback. Alpha-only motion cannot move that rectangle, but the artwork
   rescales as the rectangle shrinks; this is not stable full-track UV cropping.
   Public anchoring makes this a credible original layered candidate, not an
   impossible feature. Exact zero-fill behavior, draw order, layout-aspect
   validation and restricted-client behavior remain unqualified.
3. **Full-size moving artwork through a fill-sized clip/mask:** prepare a native
   descendant host whose bounds follow the fill and whose children are clipped,
   or a fill-anchored mask on fixed-size overlay artwork. This is the candidate
   for wisps/threads that drift without shrinking the artwork. Source exposes
   the needed primitives, but does not prove the whole composition under the
   aura access restrictions. It needs a small native public-boundary probe
   before being enabled. No geometry-derived setters, OnSizeChanged or progress
   readers are acceptable substitutes.

Relevant exact APIs and source patterns:

- [SimpleStatusBar API:136–146](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleStatusBarAPIDocumentation.lua#L136)
  returns the actual fill texture reference. This is an initializer-only object
  reference lookup in the proposal, not a texture-size readback. Its geometry,
  value, timer, shown state, texcoords and color must never be queried live.
- [SimpleScriptRegionResizing API:111–147](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L111)
  lists `SetAllPoints` and `SetPoint`, both with
  `CheckAllowInheritForbiddenLayoutAspects`; not every ordinary frame is a legal
  destination for anchors from restricted layout.
- [ForbiddenAspectTemplates.xml:4–22](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_SharedXMLBase/ForbiddenAspectTemplates.xml#L4)
  explicitly offers `DisableUntrustedLayoutScriptsTemplate` for addon-created
  frames that need to opt in. This is a supported restriction, not a bypass.
  `CustomAuraContainer.lua:317–324` recommends it when anchoring frames to native
  container layout. Any fill clip host must remain a descendant and execute no
  untrusted layout scripts. Its applicability to this exact composition still
  needs client confirmation.
- [SimpleFrame API:1218–1225](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1218)
  exposes `SetClipsChildren(true)`. Setting it on the full-width bar only clips to
  the full bar, not to remaining fill; it does not alone meet the requirement.
- [UIWidgetTemplateFillUpFrames.lua:203–206](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIWidgets/Blizzard_UIWidgetTemplateFillUpFrames.lua#L203)
  anchors its spark and flipbook mask directly to a native bar's fill texture.
  [Its XML:55–85](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIWidgets/Blizzard_UIWidgetTemplateFillUpFrames.xml#L55)
  contains a masked full-size flipbook and repeating native animation. This is
  evidence for the rendering technique, not proof that an addon can copy that
  setup unchanged into a restricted custom aura button. No code was copied.

Do not reuse `StatusBarOverlaySegmentMixin:UpdateFillPosition` for this work:
its source reads size/min/max and calculates segment widths
([StatusBarOverlaySegment.lua:66–86](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UnitFrame/Shared/StatusBarOverlaySegment.lua#L66)).
That calculation is outside this task's boundary even though the mixin is public.
Likewise no full-track luminous layer may masquerade as active remaining fill.

## Flipbooks and the supplied artwork

The [FlipBook API:75–124](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleAnimFlipBookAPIDocumentation.lua#L75)
supports rows, columns, frames and frame width/height. TwichUI already uses
`CreateAnimation("FlipBook")`, zero frame width/height, duration and REPEAT in
[glows/Draw.lua:100–115](../!!!TwichUI/glows/Draw.lua#L100), and registers it
through `AddAuraShownAnimation` at 160–185. This proves an existing project
pattern, not a current-client acceptance result for Auraweave.

The kit's two optional sheets are 2048×128, four columns × two rows, eight frames,
each cell 512×64. They are **alpha-breathing** sparse motes and edge shimmer, not
animated particle trajectories. Using native Alpha on the corresponding static
FX can achieve their basic breathing direction with fewer moving UV concerns.
Do not claim the sheets add spatial motion. Applying a FlipBook directly to the
native fill texture combines flipbook-controlled texcoords with StatusBar UV
behavior; the Lua/API source does not settle the compositor's ordering. It also
replaces the fill asset with an FX sheet unless a new original composite is
prepared. Prefer separate clipped layers after qualification, and retain the
premium precomposed fill beneath them. Native flipbook existence does not prove
safe active-fill clipping.

All six approved references were visually inspected. Reference 02 asks for
barely visible sustained wisps, restrained motes, edge shimmer, a brief applied
flare and no residual effect after removal. Reference 06's actual exported
swatches are softer than the luminous concept art; breathing those static
swatches alone is useful progress but not full visual parity. Reference 01's
compact, legible text and dark depleted track remain acceptance constraints.
References 03–04 require approachable direct editing in the existing settings
window, and 05 is a placement study, not the missing owner screenshot. The art
integration plan explicitly requires native active-fill containment and rejects
UV wrapping before seam validation; do not introduce unverified UV translation.

## Assignment, refresh and expiration distinctions

`AddAuraAssignedAnimation` can support a fixed 150–220 ms cosmetic flourish,
subject to the target/property isolation above. The effect's time is decorative;
it must not control, extend or replace duration fill. Do not call it an
application detector: assignment can also mean presenting an already-active
aura after retarget/filter changes. Native normal updates use Update mode and
retain the frame, so a refresh of the same aura need not retrigger Assignment
([AuraContainerGroups.lua:251–267](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerGroups.lua#L251)).

Pandemic registration is public at `CustomAuraButton.lua:256–311`.
Native `AuraContainerUtil.GetPandemicWindow` at 13–27 rejects nil/non-Aura/private
data and requires positive refresh carry-over duration. It derives a native
window ending at expiration. Native timed signals at
`CustomAuraButton.lua:788–807` re-evaluate transitions; addon code must not call
this private helper, read its window or reproduce it. Enter/active/leave can
support an optional correctly named **refresh-window** effect. Leave can result
from a window changing on refresh, but is not a general refresh event.

For an ordinary low-time cue, native duration text color is a better-established
path: build a fixed color curve and pass
`{textColor={curve=curve, property=Enum.DurationTextBindingProperty.RemainingDuration}}`
to `SetDurationText`. `C_CurveUtil.CreateColorCurve` and
`LuaColorCurveObject:AddPoint(x, color)` are documented; the button forwards the
configuration to `binding:SetTextColorCurve`. The engine samples actual native
remaining duration, so no Lua timer or readback is introduced. Native font color
can warm near a configured threshold while the bar remains authoritative.
This is a color change, not the storyboard's universal expiring pulse. Binding
`SetExpiredText` changes fallback text; it is not an expiration event or a reason
to delay native removal.

## Duration formatting options available now

[AuraContainerUtilDocumentation.lua:316–333](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuraContainerUtilDocumentation.lua#L316)
defines duration-bar `interpolation` and `direction`, and text options `binding`,
`textFormatter`, `textFormat`, `textColor`.
[CustomAuraButton.lua:178–211](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua#L178)
copies a supplied binding into a retained native binding, associates the native
font and duration, then applies options. `textFormat` overrides `textFormatter`.
Prepare configuration at initialization; never obtain the live native binding.

`C_StringUtil.CreateSecondsFormatter()` produces a native NumericFormatter.
[SecondsFormatter API:319–470](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecondsFormatterAPIDocumentation.lua#L319)
supports abbreviation, desired unit count, min/max interval or curves,
rounding, interval promotion, last-unit round-up, decimal-seconds threshold,
lowercase and whitespace policy. Native bands are Seconds/Minutes/Hours/Days;
there is no Months or clock-style `m:ss` formatter option established here.
Do not expose a clock format by inventing a Lua countdown.

Suggested supported user choices: native compact default; two native units;
whole seconds; decimal seconds below a chosen threshold. Precise displayed
strings and interval behavior require native locale checks. Native whitespace
`Strip` respects locale overrides; avoid `StripIgnoreLocale` as the default.
The existing native default uses one abbreviated unit, truncate/last-unit
round-up and a stepped interval curve
([AuraContainerShared.lua:74–99](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerShared.lua#L74)).
Create owned formatters; do not modify the shared default object returned by
`AuraContainerInbound.GetDefaultAuraDurationFormatter()`.

[DurationTextBindingObject API:294–356](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/DurationTextBindingObjectAPIDocumentation.lua#L294)
also supports native `{}` text-format components, color curves and update
interval. Components pair a native duration property with a NumericFormatter;
they are not Lua format callbacks. `RemainingDuration` and other properties are
enumerated in [DurationTextBindingShared:6–60](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/DurationTextBindingSharedDocumentation.lua#L6).
Keep remaining-time semantics for the aura countdown. Do not use time modifiers,
start/end properties, computed-text getters or a supplied fake duration to
manufacture effects. Native color/format configuration can be shared with a
simulated preview, but simulated clocks remain preview-only.

## Per-spell candidate filters: implemented conditional exclusions

The lead integration now implements a bounded **Hidden effects** path while
preserving automatic native discovery. Config v2 includes two
non-scoped, module-only strings: `helpfulHiddenSpells` and `harmfulHiddenSpells`,
both defaulting to `"none"`. These are group-specific input fields, not scoped
appearance overrides. They are excluded from common scalar sharing; module
export/import, history and profiles retain them, and the Auras reset clears them.

`C.SpellMap(value)` accepts at most twelve unique positive exact spell IDs from
1 through 9,999,999 in a CSV string of at most 100 bytes. Invalid, duplicate,
out-of-range, empty-token and executable input is rejected. Empty `C.Set` input
normalizes to `"none"`; the sentinel means no exclusions. IDs are user-authored,
including the exact rank ID where applicable; there is no aura read, live spell
catalog scan or inferred identity.

Lead `Native.lua:61–68` now builds `Candidates(scope)`: it retains the original
`maxDuration` behavior and adds `excludeSpellIDs=C.SpellMap(list)` only for a
configured non-empty exclusion list. Both initial `AddAuraGroup` and runtime
`SetAuraGroupCandidateFilters` use the scoped candidate builder. It does not add
an include-only whitelist, change the native sort or reconstruct aura data.
This is **implemented in the lead integration tree**, source-supported but not
yet native-client-qualified. Native.lua is not owned or edited by this workstream.

`SetAuraGroupCandidateFilters(groupKey, filters)` is a public runtime setter
([CustomAuraContainer.lua:391–399](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua#L391)).
Include/exclude IDs are **maps** (`{[spellID]=true}`), not arrays, and contain
user-supplied public spell IDs. Native code performs the match; no aura identity
needs to be returned to Lua.

The validator's summary at 79–93 is not the whole policy. The executable native
policy in [AuraContainerUtil.lua:52–111](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerUtil.lua#L52)
allows never-secret spell IDs, helpful auras on player-controlled/group units,
otherwise helpful on assistable units and harmful on non-assistable units.
When identity filtering is not permitted:

- An include map rejects the unmatchable aura outright.
- An exclude map is not applied to that aura; it can remain visible if other
  filters allow it.

Thus “Hide spell” must disclose native limitations on friendly harmful/enemy
helpful cases; an include-only list can hide more than users expect. Empty
include maps reject all otherwise matchable auras, while empty exclude maps
exclude none. Native unit/faction events are registered for identity filters at
`AuraContainerUtil.lua:35–48`; the addon should not poll reaction/aura payloads.

The implemented exclusion UI must not promise universal hiding. Suggested concise
copy: **“Hides effects only where WoW permits spell matching. Some helpful effects
on hostile targets and harmful effects on friendly targets may still appear.
Enter exact spell IDs, including rank IDs where applicable.”** The native
never-secret and helpful player-controlled/group eligibility exceptions above
still apply. Source policy, not addon Lua, decides whether an exclusion can match.

There is no arbitrary per-ID priority comparator in the public group setter;
only native sort enum choices are available. No include-only or priority feature
is implemented. Per-spell appearance could be
preconfigured in separate native include-ID groups/slots, but duplication,
ordering, caps, layout, runtime lifetime and bounded pools then need an explicit
design. It is not automatic school detection and should not replace the working
two-group discovery engine merely to add a settings control. `maxDuration`
continues to mean inclusive maximum original duration and excludes permanent
auras whenever non-nil (`AuraContainerUtil.lua:157–162`).

## Runtime style replacement and reducing reloads

The current source has no public initializer replacement setter or public group
removal. The explicit private `ClearAuraGroups` warning says removal makes owned
frames irrecoverable
([CustomAuraContainer.lua:641–648](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua#L641)).
`UpdateAllAuras` requests a native data/display rebuild; it does not rerun
`initializeFrame` on already allocated frames. Updating a captured style table
affects only future allocations and creates inconsistent existing/new rows.
Creating a fresh container or group on every edit leaks unbounded native pools.

This does **not** establish that every runtime appearance edit is impossible:

- Public filter, max-count, sort and layout setters already support reuse of the
  existing providers. Spacing, group spacing, growth, root placement and owned
  root scale need no initializer replacement. Root opacity is another possible
  owned-frame-only adjustment if scope semantics are designed appropriately.
  Changing layout `elementWidth/Height` alone does not resize all fixed inner
  text/icon/bar regions prepared by Appearance.
- Public `GetAuraGroupFrameCount` and `GetAuraGroupFrame` at 335–356 return
  **owned allocated** frames, not visible aura count. The native button's public
  getters return bound region references and copied static options. Those APIs
  make a bounded, configuration-only restyle investigation legitimate; they do
  not authorize reading live values, text, visibility or geometry.
- [C_Secrets.ShouldAurasBeSecret:119–126](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicateAPIDocumentation.lua#L119)
  exposes a public global policy predicate. The access restriction means tainted
  access is denied while auras are secret, not merely while combat is active.
  An out-of-combat guard alone is insufficient. A future attempt should require
  both non-combat and a known false secrecy predicate, use only supported public
  reference APIs and known configuration setters, and never remove restrictions.
  This is a research candidate, not a qualified replacement contract. Missing
  capability or denied access must preserve reload-required behavior.
- Adoption still prevents adding animations or changing their targets. Dynamic
  motion/style replacement must separately handle existing groups, region
  references, unregistration versus Stop, and native Shown state transitions.
  Do not use `IsPlaying`, progress queries, secret shown state or native refresh
  detection to make restart decisions. Clearing registrations and re-adding a
  group while already shown does not itself promise to start that group.

**Recommendation for this refinement:** implement initializer-time live Alpha
motion now; preserve the working persistent-pool boundary and honest reload
feedback for immutable native style/motion. Apply the already-supported layout
setters and owned-root changes live outside combat. Qualify the bounded public
non-secret restyle route independently before broadening the engine contract.
The older audit's “no initializer replacement” finding remains correct; a claim
that all supported runtime appearance mutation is impossible would be stronger
than the evidence.

## Existing TwichUI patterns and what they establish

- `glows/Draw.lua:81–87` builds native Alpha/BOUNCE; 100–115 builds FlipBook/REPEAT;
  160–185 hands native aura loops to `AddAuraShownAnimation`; 224–241 creates
  descendants and avoids a native resize script. This is the closest existing
  structural precedent for the proposed binder. Do not transplant its external
  mount geometry or draw/update registry into Auraweave.
- `echoes/Dawnweaver.lua:186–220` builds native assignment swells and Alpha loops;
  257–260 registers assignment groups. It also has direct Play, OnShow and
  retained region references suited to its own feature. These are not evidence
  that Auraweave may keep runtime access to secret target bars. Do not copy those
  lifecycle assumptions.
- `reminders/Display.lua:322–354`, `nav/Flight.lua:98–99` and
  `healer/Display.lua:505–540` provide additional native group/loop conventions.
  Their ordinary addon frames do not qualify the custom aura protection boundary.

## Preview/live matrix and acceptance work

| Effect | Live recommendation | Studio simulation |
| --- | --- | --- |
| Static / reduced motion | Rich native precomposed fill, zero decorative groups | Same static art; no decorative updater |
| Subtle | Native shown Alpha breathing, fixed low amplitude; candidate anchored layers after qualification | Full restrained layered motion, clearly simulated |
| Enhanced | Stronger bounded shown breathing; optional correctly named native assignment flourish on isolated target | Application, refresh, stacking, expiration storyboard |
| Drifting wisps / moving motes | Native-anchor/clip candidate; not client-proven | Supported independent simulated layers |
| Flipbook shimmer/motes | API and project precedent; exact fill containment unqualified | Supplied eight-frame sheets, no claim of spatial particles |
| Low-time text warming | Native remaining-duration color curve | Same configured colors at simulated remaining time |
| Refresh-window pulse | Optional native pandemic effect, qualifying auras only | Explicit scenario |
| Generic refresh/expiration flash | No verified universal native binder; do not claim | Preview-only labeled effect |
| Automatic spell-school color | No verified native school binding in this investigation | Explicit fixed sample styles |
| Exact spell-ID hiding | Implemented native exclude maps, conditional on native identity-matching policy | Explicit configured lists; no simulated proof of native matching |

The existing outer `auraweave.configure` scope covers the tiny initializer;
no separate motion scope is needed. The binder reports configured capabilities
and prepared allocations, never live playing/visible counts or progress. Static,
reduced-motion and fully transparent styles allocate zero decorative groups.
One Alpha group/animation per
prepared native row is the bounded first target; batch granularity means default
two groups initialize twenty rows even if the visible cap is six. At cap twelve
per group, two batches per group can prepare forty rows. These are source-derived
allocation bounds, **not measured native memory/CPU results**. Actual native
animation costs need existing Test Lab/diagnostics measurement before acceptance.

The next native checks should use an owner-started development-only Test Lab
case and supported APIs, with no external game input or private hooks:

1. Confirm current client build, binder presence and no Lua errors during
   initialization; compare Static/Subtle/Enhanced at actual compact size.
2. Apply/refresh/stack/remove an aura, retarget between friendly/enemy/no target,
   enter/leave combat, and disable/re-enable while loops are active. Confirm
   disappearance is immediate and pooled reuse does not preserve a stale flare.
3. For any separately enabled layer candidate, verify full, partial, nearly-zero
   and zero native fill at both fill directions and supported UI scales. Inspect
   depleted track/outside bounds for leaked glow and texture stretching.
4. Hide/show HUD ancestors and transition worlds; verify native loop restart and
   cleanup. Save style/motion in combat; confirm clear pending/reload feedback.
5. Verify duration formatter choices, decimals, long durations and locale spacing;
   test a permanent aura without inventing a duration. Verify native low-time
   color and pandemic eligibility independently of generic expiration semantics.
6. Measure default six visible bars and configured maximum; compare Static versus
   animated CPU/memory and repeated hide/show/retarget/toggle cycles. Record real
   observations separately from offline bounds and simulator screenshots.

## Implemented motion and duration contract

`BindNative(button, regions, immutableStyle, polarity)` builds at most one native Alpha
animation/group, registers it with `AddAuraShownAnimation`, and returns only a
plain capability summary. It never directly plays/stops a group, installs a
script/callback, changes native duration, queries native geometry/tint/alpha or
retains a native object. Its sole reference lookup is `GetStatusBarTexture` in
the initializer. Static, reduced-motion, zero-intensity and zero overall/fill-
opacity branches return without native object access or group allocation.
The transparency guard uses known style only and returns `reason="transparent"`.

Subtle has a 3.6-second BOUNCE cycle with maximum 10% alpha dip; Enhanced has a
3.2-second cycle with maximum 18% dip. Actual amplitude is scaled by configured
intensity (default 35%). Alpha affects only the actual fill. The B interface
requires texture Alpha=1 at rest and `fillOpacity` in the vertex alpha argument
of `bar:SetStatusBarColor(r,g,b,a)`, with overall opacity on the row parent. This
keeps text/track independent and avoids overwriting or reading fill opacity.
Optional setup failures leave the static native bar intact, report to `R.Fault`
and return a stable fallback reason. Created-but-unadopted groups were never
played. There is no failed-group retry loop.

`DurationOptions(style)` returns `(nativeOptions, plainSummary)`. The first return
necessarily contains native formatter/curve configuration for direct handoff to
`SetDurationText`. The lead now prepares it once per immutable group closure and
reuses that description for each initializer; it contains no live aura duration,
button or region. Do not mutate it after preparation. The module caches no
objects. The second return and `Counters()` contain only scalar configuration
status/allocation counts, never visible aura counts or native progress.

| durationFormat | Implementation |
| --- | --- |
| native | No formatter override; preserve the native default. |
| twoUnits | New native SecondsFormatter, desired unit count 2, seconds–days, one-letter native abbreviations. |
| seconds | New native SecondsFormatter, min/max interval Seconds, one unit, no fractional-seconds threshold. |
| decimal | New native SecondsFormatter, one unit, seconds–days, decimal seconds below 10 seconds. |

Owned formatters configure native rounding/last-unit promotion and leave native
locale whitespace/case defaults intact. No formatter is evaluated in addon Lua.
Missing/failed formatter capability falls back to native default independently
of the color cue; missing/failed curve capability retains the valid formatter.
These are native formatting configurations, not client-proven output strings.

The amended configuration contract uses **ARGB saved colors**, matching
TwichUI pickers/sharing. `lowTimeColorEnabled=true`, `warningSeconds=3` bounded
0–10 and `lowTimeColor=FFE8C88F` are scoped. Zero threshold or disabled color
allocates no curve. Otherwise a native Linear RemainingDuration color curve has
points `(0, warningColor)` and `(warningSeconds, baseColor)`: it progressively
warms during the configured final interval. Base color comes from
`durationFontColor` when `durationStyle=true`, otherwise `fontColor`, with
`FFF5F0E0` fallback. The ARGB parser returns native RGBA channels without any
readback. This cue remains available in Static/reduced motion and uses no
animation group. Exact native endpoint/locale rendering remains a client check.

Enhanced assignment VertexColor was deliberately **not implemented**. The exact
public [SimpleAnimVertexColor API:36–52](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleAnimVertexColorAPIDocumentation.lua#L36)
provides `SetStartColor(ColorMixin)` and `SetEndColor(ColorMixin)`, both full RGBA
colors. It does not document a relative tint operation or compositor ordering
with an independent Alpha animation. The optional fourth `polarity` argument and current
`Appearance.Resolve(style, polarity)` make the configured r/g/b/fillAlpha available
without native readback; missing tint metadata is therefore no longer a blocker.
However, the API still does not specify independent-property composition or a
relative-RGB-only highlight, so preserving those configured numeric channels
does not by itself qualify simultaneous VertexColor/Alpha animations. One shown Alpha group is the supported implemented limit. The
API's existence is not being labeled impossible; a native composition probe using the available fixed
resolved tint could qualify it.

## Precise runtime-restyle setter assessment

The policy distinction matters: `SecretArguments="AllowedWhenTainted"` on a
setter permits its argument category; it does **not** override object access
restrictions or forbidden aspects. All inputs in a future restyle investigation
must be fixed configuration. A global false `C_Secrets.ShouldAurasBeSecret()` plus
no combat is a necessary conservative gate, not proof of every object's access
or the success of a multi-region transaction. The predicate says auras
“generally” produce secrets. Public `IsForbidden()` is not a substitute: its
[documentation at 242–253](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameScriptObjectAPIDocumentation.lua#L242)
reports explicitly forbidden status regardless of execution context and may
itself have ObjectSecurity secret returns. Motion does not query it.

| Setter family | Definitive source finding | Shipping disposition |
| --- | --- | --- |
| Public container filter/candidates/count/sort/enable/layout/flow setters | Exported secure inbound delegates validate/copy configuration and perform native changes. Do not return live aura state. | Existing supported engine path; keep structural calls outside combat per project contract. |
| Ordinary owned holder alpha/scale/known-config anchors | Setters on the independent addon holder; no adopted button access or geometry readback. | Safe configuration-only family for reducing reload needs, with existing combat/position rules. Do not let secret native bounds drive the holder. |
| Bound-region `SetFont`, `SetTextColor`, `SetShadowColor/Offset`, align; `SetAlpha`, `SetVertexColor`; texture `SetTexture`/`SetTexCoord` | Public static-input setters exist; no intrinsic time/geometry read is needed. Their argument annotations do not waive native object restrictions. Native text bindings can overwrite color; Alpha motion owns fill Alpha. | Plausible non-secret restyle families, **not qualified for a transactional native pass**. No mutation path ships. |
| Button size/points; bar orientation/reverse fill/dimensions | Public setters exist, but layout checks/protection and fixed child geometry remain. Changing only native layout element dimensions does not restyle all children. | Needs public-boundary qualification and complete layout design. No native geometry-derived calculations or runtime callbacks. |
| `SetStatusBarTexture` replacement | Public API explicitly has `CheckAllowChangeParent`; adopted elements disallow parent changes. Source does not reveal whether each asset replacement reuses/reparents the current internal texture. | No blanket safe runtime replacement claim from Lua source. Keep initializer-only; probe separately, never relax ChangeParent. |
| Public `SetDurationText` rebind | Secure inbound setter copies new native config and reuses a retained binding. Source supports the API; access, new region adoption and active binding lifecycle still need qualification. | Initializer-only here; no live binding getter or timing read. |
| `SetParent` on adopted objects | `InitializeInboundScriptObject` adds ChangeParent; `SetParent` checks it. | Definitively prohibited by the adopted contract, even after combat/secrecy ends. |
| Adding animations/changing adopted targets | Adoption adds AddAnimations and ChangeAnimationTarget; APIs check those exact aspects. | Definitively prohibited. Prepare complete groups/targets before adoption. |
| Native scripts/hooks, progress/value/text/geometry reads | Native template disables untrusted scripts/layout scripts; adoption blocks progress queries, and secret gameplay readback is forbidden by task. | No OnShow/OnHide/OnUpdate/private hooks, no indirect probes or aura reconstruction. |
| Remove/Clear animation registration followed by re-add | List removal is not Stop; re-add does not force a shown transition to restart. | Cannot establish correct runtime reduced-motion lifecycle by itself. Keep captured settings/reload feedback. |

The exact static-input API annotations are in
[SimpleRegion API:123–130, 191–201](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua#L123),
[SimpleFontString API:500–515, 620–635, 675–685](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua#L500),
[SimpleTextureBase API:580–618](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua#L580),
[SetParent:653–661](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua#L653),
and [SetTarget:407–419](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleAnimAPIDocumentation.lua#L407).
The “not qualified” rows are deliberately separate from definitive prohibitions;
lack of current implementation is not evidence of impossibility. This change
ships no speculative non-secret mutation path.

## Independent integrated implementation safety audit

Audit target: the integration working tree over base
`b87d13f35388ffa2ba3113ed2f19d47781326afb`. Historical Native SHA-256
`eacc7db44a80497852247daa7b6bf3440aba5a2b9774b6b096fbb29e63abd477`
identifies the earlier revision where the findings below were reproduced.
**Final re-audited Native SHA-256:**
`22171aae2264fba2ff635bc9bc2a11af0403be72c0270c8230086b053120eeac`.
**Final re-audited Motion SHA-256 (transparency guards and gauges):**
`6497ca405ec121037e6ef9b3f2bcc0de94ceeecf2bb6e0fd89d6938838b69627`.
These identities describe the reviewed files, not an immutable release candidate.
Native was read and exercised without edits by this workstream.

The original independent audit probe and source fingerprint report are included
in the external review packet (`audit_integrated_native.lua` and
`final-integrated-audit.json`). The probe executes real integrated Native/Motion
through the existing public-boundary fixture. The final re-audit passes **2,484
checks**, now asserting positive fallback behavior and isolated status ownership.
All five audited Native/Motion/Config/Appearance/Effects source fingerprints
remained unchanged during that run. These checks prove synthetic boundary behavior,
not native-client gameplay qualification. It never executes Blizzard/reference
source, consumes real aura values or operates a native client.

### Historical findings — all fixed after independent re-audit

The following P2/P3 findings describe the historical Native revision above.
**All three are fixed and independently re-audited; none is an unresolved blocker.**

**P2 — FIXED: optional duration-option rejection previously disabled tracking.**
In the historical revision, the factory pcall in `Native.lua:83–88` protected only
construction of the optional formatter/curve description. `SetDurationText(font, options)` at
114 was inside the required whole-button pcall; rejection by that native binder
reached `Fault("button-binding-failed")` and disabled the container. Injecting
an option-rejecting binder while leaving bare `SetDurationText(font)` functional
reproduces `active=false`, `capability="unavailable"` and
`lastError="button-binding-failed"`.

Implemented lead fix: protect the optional binder invocation itself, record the
original exception through `R.Fault`, mark an optional duration fallback and retry
the same public binder with nil/default options once while still initializing.
Only failure of that bare baseline remains a required-binding failure. The
native source's nil-options path resets the retained binding to native defaults;
no private binding getter, runtime region mutation or retry loop is needed.
This was a fault-isolation gap demonstrated synthetically, not evidence that the
current valid options actually fail in the owner client. Final verification
confirms tracking stays active, all 20 rejected optional bindings receive exactly
one bare retry, and native duration bars still bind. A throwing optional error
collector does not interrupt fallback; a failing bare baseline still fails closed.

**P2 — FIXED: handled capability failures and partial rows were underreported.** `Motion.BindNative` catches
API errors internally and returns `sourceSupported=false`; `DurationOptions`
similarly returns explicit formatter/color fallback reasons. Their enclosing
pcall in the historical Native succeeded, so `effectFallback` remained nil.
Historical `Native.lua:105` also overwrote the per-scope motion summary on every
prepared row. Injecting a shown
animation adoption failure on only the first row yields 19 registered groups,
one fallback and active tracking, while the final harmful-group summary says
Subtle/nativeShownAlpha=true and the top-level optional fallback is nil.

Implemented lead fix: set sticky per-scope and aggregate optional fallback from
the **plain returned indicators**, as well as thrown paths:

- Motion: `sourceSupported == false`.
- Duration: `formatterReason == "native-formatter-unavailable"` or
  `warningReason == "native-color-curve-unavailable"`.

Do not flag intentional Static, reduced-motion, zero-intensity, transparent or
disabled-warning reasons as errors. Preserve collector reporting and tracking;
do not rethrow a handled optional failure. The implementation retains a sticky
fallback/partial-fallback indicator, so later row success cannot erase it. A mixed group retains native motion plus an explicit `partialFallback` flag.
No native playing/shown/count inspection is necessary. Final verification confirms
19 motion registrations plus one fallback remain visible in the plain status
summary, and handled formatter/color failures reach the aggregate fallback.
Mixed duration-option adoption now also reports `partialFallback=true`; uniform
bare-default fallback reports false.

**P3 — FIXED: returned status previously aliased nested summaries.**
Historical `Native.lua:247` returned the actual motion/duration capability tables.
The probe could mutate `Status().motion.harmful.mode` and change a later result.
This leaked no native object or aura information, but weakened diagnostic ownership.
The lead now returns bounded allowlisted scalar-summary copies without a generic
deep copy or native traversal. Final verification confirms mutations of returned
motion/duration tables do not affect later status results.

### Passed boundaries and exact ownership

| Owner / data | Audited boundary |
| --- | --- |
| Native holder/container | One owned holder, one native container, two persistent providers. Native retains these top-level references; no native button/region registry. |
| Appearance/Effects | Native explicitly passes context `"native"`; Appearance never calls preview Effects.Create/Apply in that context. Live material uses fixed precomposed paths, not live overlay geometry. |
| Motion | Local fill/group/animation references exist only during initializer execution and native adoption. Module closures retain numeric counters, not native regions. Alpha does not affect icon/text/track. |
| Duration description | Native retains one immutable formatter/curve description per group closure, shared across prepared buttons. It contains no live duration/button/region; native binding receives actual timing. |
| Capability status | Only scalar configuration summaries are retained; public status returns independent allowlisted snapshots. No native object, aura identity, value, visibility or geometry is exposed. |
| Future/held configuration | Initial future schema or held persistence produces zero containers, zero motion allocations and no target listener; unknown saved data remains unchanged. An explicit Refresh after entering a hold disables an existing container. |
| Toggles / captured styles | Twelve disable/re-enable cycles and a motion edit preserve the original pool/group allocations; appearance edits set reload-required. No speculative restyle path. |

The probe confirms absent Motion, a missing shown-animation method and a throwing
DurationOptions **factory** keep the core native engine active. Default setup
prepares 20 native rows, 20 groups and 20 animations; two color-curve descriptions
are allocated because duration options are prepared once per group closure.
Default native formatting allocates zero custom formatters. Hiding duration
skips duration-option construction in the current integrated initializer.

Configured caps remain at most 12 per group. With native ten-row batches and
release-before-acquire reuse, the **source-derived** lifetime bound is 40 prepared
rows, at most one group/animation per row. The fixture verifies the initial
20-row bound and zero growth on toggles, not actual native maximum-batch behavior
or CPU/memory costs. Earlier failed unadopted groups are counted as prepared
allocations and are never directly played.

### Diagnostics and Test Lab proposal (lead-owned integration)

Motion registers these optional gauges at load; each reader directly returns a
number from the local counts table, without native access, UI creation, mutation
or a `Counters()` snapshot allocation:

| ID | Label / semantics | Kind |
| --- | --- | --- |
| `auraweave.motionGroupsPrepared` | Auraweave cumulative prepared group allocations; includes failed unadopted preparation | pool |
| `auraweave.motionAnimationsPrepared` | Auraweave cumulative prepared animation allocations | pool |
| `auraweave.motionFallbacks` | Auraweave cumulative optional visual fallbacks: motion, formatter or color setup | state |

All use unit `count`; totals are session-cumulative, not active/playing/visible
counts and do not reset on hide/disable. Existing `auraweave.configure` measures
setup; another scope is unnecessary. Shared diagnostics documentation, the
optional diagnostics metadata registry and Test Lab Catalog remain lead-owned.
Exact IDs/semantics and requested E assertions were sent in
the external review packet (`interfaces/motion.md`).

For the readonly capability-facts case, propose a bounded allowlist of existing
enabled/active/capability/pending/reloadRequired/effectFallback fields, then
helpful/harmful motion mode/requestedMode/sourceSupported/clientQualified/reason/
nativeShownAlpha/assignmentSupported and duration format/requestedFormat/
formatterReason/lowTimeColor/warningReason. Accept only strings/booleans/numbers;
bound strings and never dump arbitrary nested tables. Include the three direct
numeric gauges above with their cumulative-preparation labels. Keep explicit
`live acceptance pending` evidence.

An owner-started lifecycle case can compare before/after configured allocation
totals across toggles; no growth is expected after initial preparation. Static,
reduced or transparent initialization should add zero decorative groups. A
readonly facts case must never enable the module, mutate config, enumerate native
frames, read playing/progress/shown state or infer aura lifetime. Synthetic tests
and these gauges cannot certify native gameplay, zero-fill rendering or taint.

## Verification performed for this research and implementation

- Read the full owner request, worktree entry point, shared engineering rules and
  relevant native/performance/testing rules; inspected existing Appearance and
  Native code without edits, native animation precedents and kit technical/art
  documents. Visually reviewed all six supplied reference PNGs.
- Re-resolved `refs/heads/forever` and byte-compared fifty-four relevant files to
  the pinned current raw source. All fifty-four match the read-only reference;
  the manifest records SHA-256 and file/line identities without copying source
  into addon implementation.
- Validated all thirty-six pinned external source citations against the local
  identical files: revision and target line exist. This verifies citation
  identity, not native runtime behavior.
- `luac5.1 -p '!!!TwichUI/auraweave/Motion.lua'` passes; the independent
  external review-packet probe also passes syntax validation.
- The independent public-boundary fixture in the external review packet passes
  **988 checks**: strict allowed method fixture rejects all unapproved native
  methods/readbacks, checks zero-allocation static/reduced/zero/transparent paths, one group
  per prepared row, post-adoption inaccessibility, bounded failures, formatter
  configuration, ARGB parsing/opacity, independent duration color, independent
  capability fallback (including explicitly missing methods returning Static
  without throwing), optional fourth polarity compatibility, requested-versus-
  configured mode, the lead Config v2 snapshot without saved writes, and
  scalar-only counters/summaries, optional Perf absence and direct scalar gauges
  independent of the allocating Counters() snapshot. These are original
  offline public-boundary tests, not execution of Blizzard/reference code and
  not native render/taint/lifecycle qualification. E may incorporate them into
  owned regression tests during integration.
- E-owned motion regression assertions also pass **119 checks** with the updated
  Motion dependency; the independent fixture above covers the new gauges and
  transparent early guards.
- Reviewed owned diffs and ran `git diff --check`. Owned repository changes are the
  assigned document and new Motion.lua (the lead-supplied Config.lua is only a
  read-only test dependency, excluded from this workstream); the fixture/identity manifest remain
  external development evidence, not shipping files. The explicitly requested
  shared interface note is included in the external review packet.

No native-client or simulator tests were run for this isolated new module.
No live data, external GPL implementation, private hooks, EUI edits, commits,
pushes or PR operations are part of this investigation.
