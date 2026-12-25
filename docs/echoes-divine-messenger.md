# Divine Messenger review and client acceptance

> **Temporarily off (Dec 25, 2026):** `C.SPRITE_PAUSED` in `!!!TwichUI/echoes/Config.lua` keeps the sprite from starting while a
> battleground error is tracked down. Saved settings are kept. Set it to `false` to bring the sprite back.

**2.6 note:** ported from `feat/divine-messenger`. Its settings are now the **Party sprite** canvas tab on the Echoes of Faith page (`center/CombatEchoes.lua`, `builders.echoesMessenger`). The settings-page, companion-sample and Slots lifecycle descriptions below are from the original branch and are not part of this port.

Divine Messenger is implemented as an optional Echoes of Faith renderer. **EllesmereUI party and raid frames are the primary integration target**, with Blizzard frames as fallback. Actual Forever client acceptance is pending: this Cloud computer has interface source and a simulator, but no installed game or owner interface. No milestone after the native recipient proof is accepted as finished by mock/simulator evidence.

## Behavior and architecture

Open Echoes of Faith in TwichUI Settings, choose **Messenger**, and enable Divine Messenger for live use. Dawnweaver and its preferences remain separate. Raid and pet rendering are available as explicit opt-ins while their client acceptance remains pending.

Choose **On frame** to place the artwork at the center, any edge or any corner of the recipient frame. Horizontal and vertical offsets fine-tune the result. **Beside frame** preserves the original outside-edge placement, including existing saved side and offsets. Placement changes to live frames defer during combat; the settings sample uses the same anchor calculation. Reset position affects placement only, preserving size, effects and enable/visibility choices. The artwork stays above the health/text layers without taking mouse input; check your own healing indicators before choosing an overlapping position.

## Settings and live sample

The page uses the existing crafted settings materials, feature cards and segmented task navigation. It keeps the same page and setting IDs, so searches and saved preferences continue to work.

| Existing TwichUI pattern | Echoes application |
| --- | --- |
| Healer Watch and Notifications: contextual companion with private rendering and cleanup | A persistent sample beside Echoes settings, with explicit made-up charge choices and no live aura reads |
| Class Bars: focused groups instead of one long form | Overview, Messenger, Dawnweaver, and Tracker & tests |
| Execute Range: customize appearance while disabled | Placement, size and effects stay editable without enabling Echoes or being a Priest |
| Existing feature cards: concise summaries with extra detail on demand | Clear display choices, scoped defaults and compact compatibility explanations |

The sample follows the selected task: Messenger shows a fake recipient frame with the actual Messenger artwork renderer; Dawnweaver uses private authored portrait/crystal artwork with the shared placement metadata. Appearance changes and profile switches refresh it immediately. Choose a sample charge count and use **Replay arrival** to inspect the Messenger arrival animation. It never enables tracking, starts the old tracking model, reparents live portrait art or reads the group. The entire sample fits its available canvas, including large sizes/offsets.

Hide sample, navigation, search and closing settings stop sample animation. The original floating Messenger preview, on-screen Dawnweaver simulation, tracking-model actions and read-only diagnostics remain under **Tracker & tests**. Opening one of those previews hides the contextual sample.

`MessengerProviders.lua` discovers source-verified EllesmereUI party, grouped raid, merged/flat raid and pet shells. It collects dormant secure-header buttons before combat. Public unit-attribute hooks rebind the native container when a frame is recycled. Each presentation host follows its actual unit frame through parent/anchor inheritance; addon code never writes the provider's attributes, geometry or settings. Default regular/compact/raid layouts have a separate adapter. Other providers receive no guessed marker.

Each eligible shell has one native `AuraContainer`/`AddAuraSlot`, filtered by `HELPFUL|PLAYER` and the buff-only rank map. This reuses Echoes' existing native-slot approach. Separate per-frame slots are necessary because their visibility/animations and targets belong to the slot subtree; the portrait's slot cannot reveal a restricted recipient or drive an unrelated frame. There is no additional Lua aura scanner, cast target estimate, combat-log tracker, aura polling timer or per-frame updater.

Blizzard controls presence and the optional charge text. Native shown groups provide restrained hover, halo, ribbons and dust; assignment groups provide a short arrival burst. Both bindings are independently checked; a missing/refused animation API leaves the accurate additive core. Reduced motion uses a static core and faint halo. No flight or departure animation is presented: confirmed recipient transitions/clear reasons are unavailable and the animation target rules prevent targeting unrelated frames.

The source-supported buff IDs are `401877`, `1240848`, `1240849`; cast IDs are excluded. Only `1240848` has the owner's previous live confirmation. Existing portrait Slots retains its previously confirmed single-buff filter.

All five displayed layers use the supplied square TGA artwork with `ADD`. All eighteen runtime assets and the original editable/reference package are preserved. Texture selection uses physical dimensions and 128/256 variants; no atlas/reference image is used at runtime. A 28-unit core canvas gives approximately a 21×19-unit luminous footprint. The CPU sampling comparison finds negligible 128/256 differences at small footprints; native filtering and final placement still need game screenshots.

## Stale-aura investigation

Existing `Slots.lua` inspected native visibility and forced full aura resets on every aura event and twice per second in combat. These duplicate native event handling, can reset assignments/replay effects, and do not establish that an old aura is gone. The patch removes those paths, leaves incremental updates/removals with Blizzard, and immediately disables each native slot before disabling/hiding its container. No arbitrary expiration timeout is added.

**The original combat stale-aura bug is unresolved until reproduced/tested in the client.** Current EllesmereUI also documents a Forever missing-removal issue on replaced auras. Source inspection cannot prove that native expiration, replacement or removal works correctly in the installed build. If a stale messenger is seen, keep the feature disabled pending diagnosis; no hidden-state workaround is installed.

## Verification and performance

See the [recorded settings captures and verification](evidence/echoes-settings/README.md). Unit tests distinguish native wiring from native behavior. Simulator tests use synthetic values and the actual ordinary preview renderer, with no injected live aura or simulated recipient claim. They do not prove combat/taint, click casting, font/render fidelity, actual EUI settings or native removal.

Structural performance checks cover forty raid shells, one native slot each, reuse through repeated layout changes, no combat object creation, and no duplicated hooks. A known frame callback updates only that frame instead of rediscovering the whole raid. Provider checks retain eighty public hooks across one hundred discoveries of forty frames. The pool is bounded to 256 retained shells; inactive slots have native animation control disabled. `echoes.messenger.refresh` scopes setup/rebinding and `echoes.messenger.frames` counts retained shells in Diagnostics. These are bounded-allocation/operation checks, not measured in-game frame time or CPU.

## Restricted table access when joining a battleground

The owner reported repeated "attempted to iterate a table that cannot be accessed while tainted" errors when joining Alterac Valley without casting or opening settings. The screenshot has no usable stack, so the exact originating path is not yet proven. An audit found concrete unsafe reads: the legacy tracker and plain portrait reader checked `issecretvalue` on aura-list references without checking table-content access, and provider discovery similarly traversed external frame/pool tables.

Those paths now check the documented table-access APIs before indexing or iteration. Denied aura tables mean unverified information; inaccessible providers are skipped. Opaque duration objects are no longer used as proof that an old recipient still has the prayer. No errors are suppressed and no alternate extraction is attempted. `/tui eof messenger` includes bounded counts of aura tables skipped safely. Regression fixtures model nonsecret references whose contents cannot be indexed/iterated, including a forty-member raid. Retesting the actual Alterac Valley join remains required to confirm the reported error is resolved.

## One owner-directed acceptance procedure

1. Install the review addon files into a test copy of your normal Forever setup with **your usual EllesmereUI enabled**. Open Echoes settings and try Messenger/Dawnweaver tasks, including On frame center/corners and fine offsets, before enabling anything. Close Settings; the sample must disappear. Enable Echoes of Faith and Divine Messenger for live tests, and Show in raids for the raid portion. Keep Dawnweaver's existing choices. `/tui eof messenger` reports setup, skipped-table counts and animation bindings without reading aura visibility. `bound tokens` counts configured unit frames, not active prayers.
2. In an EllesmereUI party, cast once outside combat. Then enter combat with no prayer, cast for the first time, let it bounce several times, recast, consume the final charge, and separately let it expire. Verify by eye that exactly the current recipient has a messenger and that both final consumption and expiration remove it immediately. Repeat with a second priest's prayer active; only yours should appear. Include a bounce to yourself.
3. Repeat in EllesmereUI grouped and merged raid layouts. Exercise a roster/layout change, death/disconnect, combat start/end, zoning and reload. If using pets, enable Include pet frames and test a valid pet recipient on its own actual pet frame. Disable the feature during an active prayer, including combat; every messenger must disappear. Re-enable outside combat.
4. Check reduced motion, side/offset, size and UI scale against your normal healing layout. Confirm health/name/debuff/dispel information remains clear, mouseover macros/click casting work, and no Lua/secret-value errors or blocked actions occur. Capture the same active view at normal scale and enlarged, for 128/256 comparison where physical sizes select them. Use `/tui perf` for a representative party/raid capture if smoothness is uncertain. Run `/tui eof messenger` after the party and raid checks and report any failed step plus its output; screenshots may show only the relevant frames.
5. Join Alterac Valley with settings closed and without casting, matching the reported error. Check BugSack for new errors and collect `/tui eof messenger` output. If the error returns, copy the full BugSack entry/stack so the originating path can be identified.

The development-only Test Lab `echoes` category includes messenger setup facts, ordinary sample bounds and the redesigned settings layout (open the Echoes settings page for that case). These do not automate gameplay or replace the steps above. Native before-and-after captures and owner gameplay results remain pending because this Cloud computer has no game client.

## Acceptance checklist

| Checks | Current evidence |
| --- | --- |
| First cast outside/inside combat; enter with prayer; consecutive bounces; recast | Native wiring unit-tested; gameplay pending |
| Final charge, natural expiration, two priests, self bounce | Native owns state; gameplay pending, stale-aura gate open |
| EUI party, grouped/flat raids, pet recipients | Source-backed adapters + fixtures; installed EUI/gameplay pending |
| Death/disconnect, roster/layout, combat start/end, reload/zoning | Lifecycle fixtures; gameplay pending |
| Disable, reduced motion, setting/profile preservation, unsupported APIs | Unit-tested; native restrictions/appearance pending |
| Frame sizes/scales, healing information, click casting | Synthetic preview/layout checks; gameplay pending |
| No Lua/secret/taint/blocked-action errors, no stale/duplicate markers | Offline guards; actual client pending |
| Dawnweaver/native/model/settings regressions | Affected automated suite; actual client regression pending |

## Changed areas

- Runtime: `echoes/Messenger.lua`, `MessengerArt.lua`, `MessengerProviders.lua`, private `Preview.lua`, native `Slots.lua` lifecycle, buff-only rank map and table-access guard in `Spell.lua`, legacy read safety in `Tracker.lua` and `Native.lua`.
- Loading/diagnostics: core TOC load order, `/tui eof messenger` command, Diagnostics scope registration and retained-frame gauge.
- Settings: existing Echoes config/page, isolated Messenger defaults, preview cleanup and search.
- Artwork: `media/echoes/messenger/` runtime TGAs; `assets/echoes-divine-messenger/` original source, reference and placement metadata.
- Development: Echoes Test Lab facts/sample cases, regression tests, settings contract, test-group selection and synthetic preview scenario.

Code stays in the normal core package; Messenger frames are created only when enabled and safe to configure. Settings remains load on demand. The ordinary preview is created lazily and reused. No new load-on-demand addon or library is introduced. The development Test Lab and source/reference artwork remain excluded from production packaging.

Research evidence and API restrictions: [Forever source audit](echoes-divine-messenger-research.md).
