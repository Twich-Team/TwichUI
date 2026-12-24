# Divine Messenger: Forever API research

This audit establishes source evidence for the optional [Divine Messenger implementation](../!!!TwichUI/echoes/Messenger.lua). It does **not** establish actual Forever client compatibility. No live game client, installed player addon configuration, or gameplay session was inspected in this Cloud task. The desktop's installed interface-source reference and simulator are development resources, not an installed game client.

No Blizzard or third-party implementation was copied into TwichUI. Archive Lua was inspected as text and never executed.

## Source provenance

The installed read-only Gethe `wow-ui-source` reference was on `forever` at `bebcb6bf309cf41b41bd74f8ca651e6a105b2676`. Remote `forever` HEAD during this audit was `d3c9f5a2632e742b0314bd01ac547abf30d4b8f5`. Fifteen relevant Lua files were downloaded separately for comparison; all were byte-identical to their installed-reference counterparts. The reference checkout was not changed.

Pinned source directories:

- [Blizzard_AuraContainer](https://github.com/Gethe/wow-ui-source/tree/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_AuraContainer)
- [Blizzard API documentation](https://github.com/Gethe/wow-ui-source/tree/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated)
- [EllesmereUI at b454f2b6653953d21a852438ea52ca01483bfe9b](https://github.com/EllesmereGaming/EllesmereUI/tree/b454f2b6653953d21a852438ea52ca01483bfe9b)

The compared Blizzard files were `Blizzard_AuraContainer.lua`, `Blizzard_AuraContainerInbound.lua`, `Blizzard_AuraContainerSources.lua`, `Blizzard_AuraContainerSlots.lua`, `Blizzard_AuraContainerUtil.lua`, `Blizzard_AuraContainerShared.lua`, `Blizzard_AuraContainerFrameProviders.lua`, `Blizzard_ManagedAuraContainer.lua`, `Blizzard_CustomAuraContainer.lua`, `Blizzard_CustomAuraButton.lua`, `Blizzard_AuraButton.lua`, `UnitAuraDocumentation.lua`, `CombatLogDocumentation.lua`, `CombatLogSecureDocumentation.lua`, and `CombatLogInternalDocumentation.lua`.

The CurseForge project main pages identified these latest advertised WoW Forever archives in their embedded file metadata. Their actual Lua source was downloaded from public Forge CDN and inspected. File-list pages returned HTTP 403; optional widget metadata returned HTTP 522. Successful main-page metadata and downloaded archives, rather than those failed endpoints, provide the evidence below.

| Addon | Inspected archive | Pinned file |
| --- | --- | --- |
| Your Prayer of Mending | `YourPrayerOfMending-1.0.0.zip` | [10220680](https://www.curseforge.com/wow/addons/your-prayer-of-mending/files/10220680) |
| PoM Ready | `PoMReady-1.2.0.zip` | [10450176](https://www.curseforge.com/wow/addons/pom-ready/files/10450176) |
| PoM Tracker | `PoMTracker-1.0.0.zip` | [10214709](https://www.curseforge.com/wow/addons/pom-tracker-shared-prayer-of-mending/files/10214709) |
| Fjordhexa | `Fjordhexa_0.5.0.zip` | [10245568](https://www.curseforge.com/wow/addons/fjordhexa/files/10245568) |

Archive SHA256 identities:

| Archive | SHA256 |
| --- | --- |
| `YourPrayerOfMending-1.0.0.zip` | `67dcebc4774010773d887d03cf0ff4a4b0b1efbc3d0d178ce560dc5b261fd7fb` |
| `PoMReady-1.2.0.zip` | `0ff8483875c5a144f3885387abceceadc27e952451c181061f4e1594d94551e1` |
| `PoMTracker-1.0.0.zip` | `f764ce1705c17056cc307868618f746c5b0122fcf4fbc7382e3de0f98c3e8d11` |
| `Fjordhexa_0.5.0.zip` | `67a4aa78cc1de1774bd70f5496770429c96e2683941bfefafdd095d52d084ecb` |

PoM Ready includes the MIT license. EllesmereUI's custom license reserves all rights. The other three archives include no code license; permission to copy was not inferred.

## Capability matrix

Every native capability below is **source-inspected**, with **no actual-client verification in this task**. Local unit mocks can check TwichUI's behavior against an explicit contract; they cannot upgrade a native API claim to client-verified. Implementation test counts and simulator results belong with the feature's verification report, not this source audit.

| Capability | Source evidence | Local/mock evidence establishes | Actual-client status |
| --- | --- | --- | --- |
| Recipient-specific native slot | `Blizzard_CustomAuraContainer.lua:416`, `AddAuraSlot`; YourPrayerOfMending `watch`; PoM Ready `addCovers` | Calls, bounds, lifecycle and fallback contract only | Unverified |
| Own helpful prayer | `HELPFUL|PLAYER` plus `candidateFilters.includeSpellIDs`, an ID-to-truth map | Correct declared filter; no observed recipient | Two-priest ownership unverified |
| Friendly group/pet filtering | `Blizzard_AuraContainerUtil.lua:52–85` explicitly permits helpful identity filters for player-controlled/group units and pets | Candidate declaration only | Valid pet recipients unverified |
| Native remaining charges | `SetApplicationCount` and `SetApplicationBar`, `Blizzard_CustomAuraButton.lua:66–96` | Native binding requested with descendant regions | Charge accuracy unverified |
| Native duration | `SetDurationCooldown`, `Blizzard_CustomAuraButton.lua:158–167`; stable duration object in `Blizzard_AuraButton.lua` | Binding and fallback only | Duration/removal unverified |
| Native application, bounce and removal | `Blizzard_ManagedAuraContainer.lua:349–405` processes native aura changes; `Blizzard_AuraContainerSlots.lua:176–194` clears empty slots | Synthetic setup/rebind/disable behavior only | First combat cast, bounces, recasts, expiry and final charge unverified |
| Native arrival | `AddAuraAssignedAnimation`; `Blizzard_CustomAuraButton.lua:684–691` plays on nonempty assignment and stops on clear | Registration success/failure branches only | Method presence and acceptance unverified |
| Native ambient motion | `AddAuraShownAnimation`; `Blizzard_CustomAuraButton.lua:694–704` plays on native show and stops on clear | Registration success/failure branches only | Method presence and acceptance unverified |
| Native departure | No aura-cleared animation registration in audited mixin; clear immediately hides slot | No inferred departure allowed | Unsupported through this API |
| Cross-frame combat flight | Native slot exports no nonsecret recipient transition; animation targets must remain slot-owned | No guessed flight or side-channel tracking | Unsupported without separate legitimate transition evidence |

A material source/version caveat appears in EllesmereUI `EllesmereUI_AuraKit.lua:1745–1807`: its comments describe shown animations as added in 12.1.5 and explicitly unavailable on WoW Forever; `CanRunAnimations` checks methods. This is not live evidence either, but shows why Gethe's branch cannot establish installed-client capabilities. Check runtime presence and successful native registration; gracefully retain static, native-controlled artwork when unavailable.

## Secret values, ownership and animation restrictions

References in this section use the pinned Blizzard files above.

- `Blizzard_AuraContainerShared.lua:108` applies `DenyTaintedAccessWhenAurasAreSecret` to created aura frames. `Blizzard_AuraContainerFrameProviders.lua:85–105` runs the initializer before applying access restrictions and forcing the first native display update. Build and bind descendants in the initializer; avoid insecure slot-subtree restyles while restricted.
- `Blizzard_AuraContainerUtil.lua:309–359` validates that inbound objects are not explicitly forbidden/protected and belong below the owner. Adoption forbids changing parent or removing secret aspects.
- `Blizzard_AuraContainerUtil.lua:367–404` validates the whole animation group before adopting it. Group and animation objects must descend from the slot. Targets may be the slot owner or its descendants. Adoption forbids adding animations, changing targets, and querying progress; target alpha, vertex color and texcoords become secret. Complete groups before registration. Do not inspect animation callbacks, progress, alpha or visibility to infer recipient identity.
- `Blizzard_CustomAuraButton.lua:695–703` wraps visibility as secret and controls shown animations internally. Native visibility is an output, not an addon tracking channel.
- `SetApplicationCount` adopts a FontString and marks Text/Shown secret; `SetApplicationBar` marks BarValue secret. Native charge pips and numbers can display the value without exposing it to addon Lua.
- `UnitAuraDocumentation.lua:190–249` marks aura lookups secret under restrictions; spell-name lookup additionally requires nonsecret aura. `UNIT_AURA`, at `:645–653`, is secret when auras are restricted.
- `CombatLogDocumentation.lua:130–150` marks combat events restricted callbacks. `CombatLogSecureDocumentation.lua:6,45` puts the event getter in `SecureOnly`; the internal getter documents no returned payload. Legacy addon combat-log code does not demonstrate current access. No combat-log workaround was pursued.

## Spell ranks and verification boundary

YourPrayerOfMending `YourPrayerOfMending.lua:4–6` and EllesmereUI `EllesmereUI_BuffPresets.lua:100–105` independently identify the same ranks. EllesmereUI explicitly separates cast IDs from the buffs they apply:

| Rank | Cast ID | Buff ID | Evidence |
| --- | --- | --- | --- |
| 1 | `401859` | `401877` | Third-party source only |
| 2 | `1240826` | `1240848` | Third-party source plus prior owner client confirmation recorded in TwichUI |
| 3 | `1240827` | `1240849` | Third-party source only |

[Spell.lua](../!!!TwichUI/echoes/Spell.lua) preserves `AURA_ID = 1240848` for the established Dawnweaver native tracker. Its separate `AURA_IDS` map declares the three source-supported buff IDs for Divine Messenger. [Slots.lua](../!!!TwichUI/echoes/Slots.lua) retains the owner-confirmed single buff ID; research did not silently widen Dawnweaver's live filter. Other-rank Messenger matching remains client-unverified. No cast ID or older-version `41635` is treated as a confirmed Messenger buff.

## Native rebinding, disable and stale state

`Blizzard_AuraContainer.lua:28–48` exposes `SetEnabled` and `SetUnit` through public secure delegates. `SetUnit` requires a string and updates native event registrations/full refresh on change; neither has a Lua combat guard. Button access restrictions apply to button descendants, not the containing AuraContainer. This is source support for rebinding, not proof of a successful restricted-client call.

EllesmereUI `EUI_RaidFrames_AuraContainers.lua:3566–3606` implements `RFC_OnUnitAssigned` from secure-header `OnAttributeChanged("unit")`, including midcombat assignments, and calls each container's `SetUnit`/`UpdateAllAuras`. Its `:3518–3558` separately audits containers left on old tokens by queued construction. A public, nonsecret provider token can therefore select a native container binding without reading aura visibility. Never change protected unit attributes.

Source inspection alone cannot certify that hiding an arbitrary holder parented or anchored to a protected frame is combat-safe in the target client. Prebuild outside combat, avoid protected layout/attribute writes, and fail closed when a required operation is unavailable. Mock `pcall` success is not taint evidence.

`SetEnabled(false)` schedules a full rebuild. The dirty pass runs when visible, so hiding a container before that pass can retain hidden assignments or running bound animations. `SetAuraSlotEnabled(key,false)` immediately invokes the native slot reset/clear path before requesting further updates. EllesmereUI `EllesmereUI_AuraKit.lua:2566–2579` explicitly disables slots after hiding a released container to stop retained animation work. Use intended native slot disable for lifecycle clearing; do not manipulate adopted animation state from restricted insecure code.

The expected native removal path is `Blizzard_ManagedAuraContainer.lua:349–405`: removed instance IDs delete cache entries and candidates, then request assignment refresh. `Blizzard_AuraContainerSlots.lua:176–194` clears a slot with no preferred candidate. `UpdateAllAuras` schedules a full source parse/reset; continuous addon-side rescanning is not needed for ordinary delivery.

There is independent corroboration of native stale-cell problems: EllesmereUI `EllesmereUI_AuraKit.lua:2198–2320` describes a Forever missing-removal issue when a buff is replaced by another copy, range swap, rank or caster (comment references PR #3710). It audits readable player aura identities outside restrictions and requests a reparse only when an older instance no longer exists, deferring when restricted. This does **not** establish that TwichUI's observed expired-in-combat prayer has the same cause or has been fixed. Its workaround was not copied.

TwichUI's observed stale-aura problem remains a live-client acceptance gap. Removing recipient visibility instrumentation or repeated full refreshes addresses addon safety/lifecycle behavior; neither proves that native expiry, final charge and bounce removal work in the installed build. No arbitrary timeout may disguise that uncertainty.

## Addon architectures reviewed

- **Your Prayer of Mending 1.0.0:** fixed native slots for player/pet, party/partypet, raid/raidpet, `HELPFUL|PLAYER`, native numeric formatter/cooldown. Slots overlap on a shared panel without reading protected applications. This supports the per-token native rendering approach; Divine Messenger needs recipient-frame anchoring.
- **PoM Ready 1.2.0:** fixed native slots cover ready cues while an own prayer exists; setup/restyles defer outside combat. Discovers buff IDs outside combat. Its 0.1-second ready ticker is unrelated to recipient detection and should not be multiplied across raid units.
- **PoM Tracker 1.0.0:** 0.25-second aura scans and addon messages; falls back to last cast target for 12 seconds when hidden. That target cannot confirm the recipient after bounces and is unsuitable for this feature.
- **Fjordhexa 0.5.0:** legacy combat-log getter, older IDs, inferred five charges and 30-second duration. Its comment that combat log remains accessible is not demonstrated against current restrictions. It does not provide a reliable combat tracking contract.

## Frame-provider evidence and remaining acceptance

### Table-content access

The audited Forever [FrameScript documentation](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/FrameScriptDocumentation.lua#L48) defines `canaccesstable`: a nonsecret reference may still contain data the immediate caller cannot index because of taint. `issecrettable` also detects flags making accesses secret. `issecretvalue(table)` alone therefore does not establish permission to traverse its contents. Blizzard's `Blizzard_SharedXML/Dump.lua` checks table access before traversing external tables and treats denied tables as opaque.

`UnitAuraDocumentation.lua` marks `GetUnitAuras` with conditional secret contents and `GetUnitAuraInstanceIDs` as requiring unit-aura access. Echoes now checks table-content access before reading returned lists/records or incremental removal data. Restricted results remain unverified, without iterating, guessing absence or using an opaque duration object to confirm the old recipient. Frame discovery applies the same defensive principle to external provider arrays and pools. This is refusal handling, not a way to recover restricted information; actual battleground error resolution still requires owner reproduction.

Current EllesmereUI uses `EllesmereUIRaidFrames` for party/raid. `EUI_RaidFrames_Party.lua:626–697` defines `ERFPartyHeader`, `ERFPartySelfButton`, and `ERFPartyRaidSelfButton`. `EUI_RaidFrames_Layout.lua:81–123` defines `ERFGroupHeader1` through `8` and `ERFFlatHeader`. Secure header children can be recycled/reassigned. These are source compatibility contracts; this task did not verify the player's installed provider/version, settings, pet frames or layout.

Actual Forever checks remain required for native acceptance: first combat application, existing prayer on combat entry, consecutive bounces, recast, final charge, natural expiration, two priests, self/pet recipients, death/disconnection, frame recycling/roster changes, disable, zoning/reload, scales, visual sharpness, interaction, taint and performance. Simulator and unit results cannot establish those facts. Do not advertise supported combat flight or declare later milestones accepted while essential recipient/removal behavior remains unverified.
