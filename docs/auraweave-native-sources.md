# Auraweave native API audit

This is source verification and offline fixture evidence, **not in-game proof**.
Auraweave is original TwichUI code; no Blizzard or third-party implementation is
copied into the module. The engine runs only supported public inbound methods.

## Reconciled source identities

The read-only reference is Gethe/wow-ui-source `forever`, commit
`bebcb6bf309cf41b41bd74f8ca651e6a105b2676`, version `1.60.1.70938`.
The kit describes a later build; it must not be treated as proof that the reference
checkout itself is build 71542.

An independent `git ls-remote https://github.com/Gethe/wow-ui-source.git
refs/heads/forever` resolved current public Forever to
`d3c9f5a2632e742b0314bd01ac547abf30d4b8f5`.
[Its raw version.txt](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/version.txt)
is **1.60.1.71542**. Each file below was fetched from that exact commit's raw URL
and compared byte-for-byte to the local reference, without fetching into,
switching, or modifying the reference checkout. They are identical:

| File in `Interface/AddOns/Blizzard_AuraContainer/` | Current raw SHA-256 |
| --- | --- |
| `Blizzard_CustomAuraContainer.lua` | `4a47de0e56ba97acbea4e6a65916e9974b98303b4e7ffe6c305a98d62bbba0f1` |
| `Blizzard_CustomAuraButton.lua` | `e583c0306774cb209a7a4d1b4c29a96f39dab0761da965af173b843ef61704c5` |
| `Blizzard_CustomAuraContainer.xml` | `9e6d3119c2ee343e40efccdd930d01bfcfc5260026f2f33c345513f0c527cdc0` |
| `Blizzard_CustomAuraButton.xml` | `99469860152566b58e05c03beaf7fcb41e6877430fd8e249347a2ad063adc26f` |
| `Blizzard_AuraContainerFrameProviders.lua` | `2d1e3f6486636b7a285978aa6ee240205aacb38a5c255c23cfb294987192925e` |
| `Blizzard_AuraContainerShared.lua` | `9eda989a81824d6084e3b652282761d563c70fd11ed60e42753c96ea988fd245` |
| `Blizzard_AuraContainerInbound.lua` | `82198f2d69e86f692b163f2224c40ddc475ec4a84a3fd929077446f9935b60f4` |
| `Blizzard_ManagedAuraContainer.lua` | `a31f6e6c79a2166fabdcdb945bb44abf0cf8854dcc39221a9271e7c9eb907363` |
| `Blizzard_AuraContainer.lua` | `d5bbfef83112027f9a6f55aa2382d3c48f17e79cc45acd4e8214ab4bd9fbd681` |
| `Blizzard_AuraButton.lua` | `2b42f37f9ca22718ec4c35088d4723cbd8bbe1338fb4f78d2f57c8b5f949b8aa` |
| `Blizzard_AuraButton.xml` | `2d9bd1f01a89469bd1bd040beaf4c1fc63d44f6a7d0a7bb3c1b24ffea811f661` |

The kit's CustomAuraContainer and CustomAuraButton Git blob identities
`a8ce187d23916a466e6a2df9a84d4a8da6baa070` and
`9e373b9e44e352e77771eef30f058217151dbdb7` therefore still describe those
two current files. Mainline TargetFrame.lua, AuraUtil.lua,
AuraContainerUtilDocumentation.lua, SimpleStatusBarAPIDocumentation.lua,
SimpleScriptRegionAPIDocumentation.lua and SharedXMLBase/AnchorUtil.lua were
also independently fetched and matched. The current EditModeManager.lua differs
from the reference overall, but still emits `EditMode.Enter` at line 105 and
`EditMode.Exit` at line 124. These callbacks are not invented EUI events.

## Public contracts used

- [CustomAuraContainer.lua](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua)
  validates group initialization, maximum counts, candidate filters, sorting and
  layout. `AddAuraGroup` creates a custom frame provider. Public setters change
  group filter strings, candidates, cap, sort, enable and layout. Processing policy
  `None` avoids addon-specific classification. No spell matching is necessary.
- [Shared constants](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerShared.lua)
  state that **CustomAuraButtonTemplate is always inherited first**. The module
  therefore does not duplicate it in `templateNames`. Providers allocate batches
  of ten. The custom container is created with `CreateFrame("AuraContainer", nil,
  holder, "CustomAuraContainerTemplate")`, not a plain frame pretending to track
  auras.
- [Frame providers](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainerFrameProviders.lua)
  call `initializeFrame(button)` before applying access restrictions. Only there
  does the module create the shared appearance and bind its icon, spell name,
  application count, duration text and duration StatusBar. No native button or
  returned region is kept in an addon registry after this callback.
- [CustomAuraButton.lua](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua)
  exposes `SetIcon`, `SetSpellName`, `SetApplicationCount`, `SetDurationText` and
  `SetDurationBar`. The latter receives
  `{direction = Enum.StatusBarTimerDirection.RemainingTime}`; its engine-owned
  implementation feeds the native duration object to `StatusBar:SetTimerDuration`.
  Addon code supplies no duration, start time, expiration or per-frame updater.
- [AuraButton.lua](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraButton.lua#L22)
  exposes `SetCancelAuraButtons(nil)`, which clears registered cancel clicks.
  The intrinsic has native OnClick code, so the initializer explicitly calls this
  method and the public `EnableMouse(false)` setter. The holder, container and
  duration StatusBar also disable mouse input. No script is installed on a native
  button, no click is synthesized, and no private OnClick method is hooked.
  [SimpleScriptRegion API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua#L73)
  lists this public setter; actual client protection still requires qualification.
- [AuraContainer.lua](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer/Blizzard_AuraContainer.lua#L40)
  accepts a **string** unit. `SetUnit("target")` is fixed; clearing with nil would
  be invalid. Disable uses public `SetEnabled(false)` and hides only the owned root.
  Native event registration and authoritative aura assignment/removal remain
  engine-owned. `SetEditModePreviewEnabled(false)` prevents native demonstration
  auras from appearing as live data during Edit Mode.
- [Mainline TargetFrame.lua](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L593)
  calls public `UpdateAllAuras` on target updates. Auraweave does the same on every
  `PLAYER_TARGET_CHANGED`, including combat, without consuming any aura payload.
  It also requests refresh at combat transitions. Structural edits wait until
  combat ends. World exit invalidates queued configuration work; world entry
  reapplies config and the current native target.
  First allocation waits one event turn after `PLAYER_LOGIN`, so EllesmereUI's
  later login handler can create the target before width is frozen. The startup
  fixture covers a saved enable and a provider appearing during that event;
  this does not certify the installed EUI frame or native combat layout.
- [AuraUtil filters](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_FrameXMLUtil/AuraUtil.lua#L270)
  document PLAYER as player/pet/vehicle. Helpful uses `HELPFUL|PLAYER` by default.
  Harmful uses `HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY`, matching the native target
  display's inclusion of nameplate-only debuffs in
  [TargetFrameAuraShared.lua](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UnitFrame/Shared/TargetFrameAuraShared.lua#L27).
  Turning onlyMine off removes only PLAYER.

`candidateFilters.maxDuration` is an inclusive maximum **original duration**, not
remaining time; any non-nil maximum excludes permanent auras. Timed-only off
removes this filter entirely, allowing permanent auras. There is no invented
duration for them. Helpful/harmful caps are independent and never balanced by
reading hidden counts. Harmful is registered first, then helpful. Native
Expiration, Name and Default sorts and Normal/Reverse directions are supported;
there is no original-duration sort. Index in config means **native default**.

## Reconfiguration, lifetime and appearance limitation

The current public API has **no initializer replacement setter** and no public
group clearing/removal. Its private `ClearAuraGroups` comment explicitly explains
that removal would make the provider's frames irrecoverable. Auraweave never
calls it, provider internals, `GetAuraGroupFrame`/counts, or native region getters.

The supported solution is one container and two persistent providers per session,
with the original immutable style and width captured in each initializer. Repeated
enable, disable, profile application and edits reuse those providers. Native
allocation is limited by two configured caps (currently at most 12 each), with
the engine's batch granularity, rather than one new pool per editor value.
No finite rotating generation scheme can safely implement arbitrary restyling
without a supported way to change its initializer or clear/repaint its instances.

Filters, caps, sort, spacing, growth, positioning and scale use public setters.
Notifications coalesce into one native configuration callback per event turn.
Combat structural changes flush once afterward; disable cancels pending work.
Changes to captured appearance fields or matched/manual width set
**`reloadRequired=true`**. The existing native display retains its previous style
until reload; Studio and placement examples update immediately. Restoring the
active style clears this status. Motion/reduced motion always use the static live
fallback and do not require a new native pool. This is not immediate live styling.

The root has fixed config dimensions and no OnSizeChanged script. Nothing anchors
an untrusted frame to the dynamic native container. Native flow layout grows
vertically from BOTTOMLEFT or TOPLEFT; dynamic sizes never flow into addon layout.
Art uses the native StatusBar's real fill; there is no geometry-based clipping,
school inference, live decorative animation, hidden polling or combat-log cache.

## Position and mover qualification

Position reuses `R.TargetArtEllesmere.Find`, whose repository adapter documents
EllesmereUIUnitFrames 9.3.5/9.6.7: actual
`EllesmereUIUnitFrames_Target`, verified target unit attribute. This work does not
claim to have tested a current EUI installation. The detected frame is read-only;
no EUI anchor, region, settings or visibility is changed. Blizzard's actual
TargetFrame is accepted only with a plain target unit attribute. Missing,
forbidden, secret or incompatible providers fall back to an independent manual
anchor with a safe reason available via status.

Width matching reads provider configuration geometry outside combat only and
accounts for provider, UI and module scale. Out-of-range matches use explicit
configured width. Retarget/config/world/login events re-resolve outside combat;
arbitrary third-party moves that emit no such event need a refresh or reopening
the editor. The owned root follows UIParent HUD visibility; independent EUI
visibility changes are not observed by private hooks.

There is no repository `R.EditMode` service. The existing pattern is native
[EditMode.Enter/Exit callbacks](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua#L105)
and an owned mover. Auraweave uses this pattern plus the real
`R.SettingsUI.SuspendForPlacement` handoff. Its single mover reuses six static,
clearly simulated rows through Appearance.Create/Apply, with a drag handle.
Dragging stages a manual position; right-click saves one undo transaction and
Escape cancels. Profile apply and duplication cancel placement, and a captured
Profiles.Generation token independently rejects stale saves. Combat, world exit and disable cancel placement. No timers animate
the sample. Manual numeric positioning works independently of this mover.

## Offline evidence and pending checks

Run with the repository's Lua 5.1 environment:

```sh
source /workspace/twichui-env/activate.sh
luac5.1 -p '!!!TwichUI/auraweave/Native.lua' '!!!TwichUI/auraweave/Position.lua'
lua5.1 -e 'ROOT="!!!TwichUI/"; TESTS="tests/"' tests/test_auraweave_native.lua
lua5.1 -e 'ROOT="!!!TwichUI/"; TESTS="tests/"' tests/test_auraweave_position.lua
```

Fixtures prove public binding arguments, immutable instance boundaries, inert
input, safe failures, deferred/coalesced configuration and persistent pools. The
real shared appearance binder is exercised. They do **not** prove actual drain,
expiry/removal/refresh/stack updates, target secrecy policy, combat protection,
taint, rendered art, native width/scale alignment or exact EUI anchoring. Those
need an owner-started current Forever client sweep. `/tui auraweave status` exposes
only capability/config/pending/reload/anchor/error summaries; no aura state.
`/tui auraweave move` invokes the simulated placement handoff.

Diagnostics scopes are `auraweave.configure` and `auraweave.position`. Gauges expose
only owned container, configured group, mover and target-listener counts, plus config-pending
state, never actual visible/native aura counts or protected geometry.
