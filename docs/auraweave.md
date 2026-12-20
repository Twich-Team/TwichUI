# Auraweave development candidate

Auraweave adds optional, compact target aura bars and Studio inside TwichUI's
existing large Settings window. This candidate is **uncertified**. Cloud tests
and simulated previews cannot qualify native combat tracking or the installed
EllesmereUI target anchor. Owner acceptance is required before release.

The active integration base is `Twich-Team/TwichUI` main at
`be8ec1339acebdfd528fba6f617a7460087ac4bc`. The requested `rldiamond/TwichUI`
repository at `21dd18fd106a4f81518ecf4fe0c343987aa37228` is the older small
companion, without the current large settings implementation. Reconciliation
and the development candidate identity belong in the final PR/build report.

## Enable and configure

Open `/tui auraweave` (or `/tui auraweave preview`) for Studio. Enable Auraweave
explicitly through its module control; it defaults off. Settings navigation,
widgets, fonts, search and whole-addon Profiles remain shared with TwichUI.

- **Design:** click a simulated bar part or use its inspector selector. Choose
  All, Helpful or Harmful scope explicitly; group overrides inherit All values.
  Hidden elements can be recovered from the selector. Presets, section reset and
  undo operate on configuration, never on actual target aura state.
- **Auras:** helpful and harmful groups have independent native limits (three
  each by default), with harmful before helpful. Native sort applies within each
  group. Only my auras uses native `PLAYER`, including the player's pet/vehicle.
- **Position:** select the supported target anchor or a manual fallback, width,
  offsets and scale. `/tui auraweave move` opens the existing mover path. Inspect
  the reported anchor; an available fallback does not certify the EUI anchor.
- **Profiles:** module export/import uses bounded, validated
  `TUI-AURAWEAVE:1` text and explicit import review/apply. Whole-addon profile
  operations use the existing Profiles page. Preview scenario/playback is
  transient and is not a gameplay cache or a profile.

Design defaults are 18 logical px height, 2 px gaps, no border, charcoal track
at 35% opacity and Living Ink artwork with native icon/name/time/applications.
Native duration binding, rather than artwork or a Lua countdown, controls fill.
With both groups full, six default bars occupy 118 logical px before placement
offsets. Check actual readability at the owner's UI scale.

## Capability and appearance boundaries

The live display uses `CustomAuraContainerTemplate` and
`CustomAuraButtonTemplate`, current unit `target`, native filter/sort/binders,
and `RemainingTime` duration direction. See the implementation audit in
[native sources](auraweave-native-sources.md), including its pinned Forever
revision and the difference from the installed client. A native API unavailable
on the client must produce a clear inactive/capability state, never fake bars.

Live fill uses supplied, precomposed **static** ink. Subtle/Enhanced motion in
Studio is illustrative preview alpha motion; it does not establish native
clipping, assignment/refresh effects or an expiration warning. Reduced motion
and Static must stop decorative preview motion. No automatic spell-school
inference or per-spell include/exclude/priority overrides are claimed. Group or
explicitly selected palette colors are fixed configuration.

Native appearance and width are baked when the reusable native pools are first
created. Studio edits save and update the simulated preview, but appearance and
width changes after first enable require **`/reload`** to reach native bars.
The safe status reports `reloadRequired`. Disable/re-enable is not a substitute
for reload. Public runtime filter/sort/limit/spacing/position changes are applied
outside combat; structural changes made in combat remain pending until it ends.
No full live styling claim is made for this candidate.

Timed-only defaults to a maximum **original duration** of 3600 seconds, not
remaining time. A non-nil native duration cap excludes permanent effects. Changing
that setting must follow the native filter's actual policy; no timer is invented
for a permanent aura. Limits remain independent; this is not a secret-data-based
global six-row cap or cross-group sort.

The addon must not read protected aura payloads, native fill geometry/value or
text to derive gameplay state. No combat log reconstruction, hidden aura polls,
precombat cache, private mixin hooks or changes to EUI are permitted. Native
tracking, combat protection and exact EUI placement remain client-only checks.

## Offline and simulated verification

Use the repository's [verification workflow](testing.md). Preview each selection
with `--list` before running it. The `auraweave` group includes native, position,
appearance, asset, Studio, config/profile and acceptance wiring modules as
present, plus the focused simulator scenario. Behavioral regressions belong to
their module owners; the acceptance contract checks Test Lab lifecycle,
isolation and integration wiring.

```sh
./tests/run.sh development auraweave --list
./tests/run.sh development auraweave
./tests/run.sh integration auraweave --with-group settings --with-group core --profile cloud --list
./tests/run.sh integration auraweave --with-group settings --with-group core --profile cloud
bash tools/simlab/run.sh auraweave
```

Activate the environment's prepared Lua/SimLab toolchain first when needed.
The four simulator poses are Design,
Auras, Position and Profiles; optional positional arguments select a subset.
They construct real Settings pages and verify that opening preserves resolved
configuration and the module switch. Screenshots are **simulated structural
evidence**, with no game assets/fonts or native combat guarantee. The scenario
does not inject fake native auras or enable the module to make a screenshot.

Global module/TOC initialization changes require the existing **full gate** on
the final integrated source. The lead owns that run and packaging. A passing
development group is not full regression or release certification. Reports must
retain failures and separate baseline, final offline, simulator and owner-client
results. This document intentionally does not certify unrun checks.

## Owner native Studio review

Use a disposable development install/profile. Install `TwichUI_TestLab` separately
from the same source revision, following [Test Lab](testlab.md); it is excluded
from the candidate's production ZIP. Do not replace live SavedVariables.

1. Leave combat and close Settings. Load the development addon:
   `/run C_AddOns.LoadAddOn("TwichUI_TestLab")`.
2. Start the opt-in sweep:
   `/run TwichUI.TestLab.AuraweaveReview.Start()`.
3. Allow four numbered native screenshots (Design, Auras, Position, Profiles).
   The sweep navigates only addon-owned Settings, checks visible window bounds,
   records text-clipping candidates, observes blocked actions/Lua diagnostics
   and returns to Test Lab. It changes no Auraweave config or module enable.
4. Copy the report. Combat, closed Settings or an error invalidates/interrupts
   the sweep; repeat only after recording and resolving the cause. Inspect the
   images for missing art, clipping, overlap and private information before sharing.

For matched baseline/after passes use [live-client review](testing.md#live-client-review)
in separate marked directories, `--expected 4`, and collector suite
`auraweave-review`. A normal reload/logout saves the development-only scratch
report. A Studio screenshot is not evidence of native gameplay tracking.

For example, with the development client and review output paths selected:

```sh
python3 tools/live_review.py mark --wow "$forever" --out "$after" --expected 4
# Owner starts the sweep above, then reloads/logs out normally to save its report.
python3 tools/live_review.py collect --wow "$forever" --out "$after" --suite auraweave-review
```

## Owner gameplay acceptance

Record Forever version/build, candidate commit and ZIP SHA256, EUI revision, UI
scale, test profile, zone/instance and whether combat was active. Keep each result
PASS, FAIL, BLOCKED or NOT RUN with its evidence. Start with EUI disabled, then
repeat the anchor and regression checks with the owner's installed EUI enabled.

| Check | Required observation |
|---|---|
| Login, disabled module, no target | No unsolicited bars, error or changes to existing frames/action bars. |
| Enable, target with no matching effects | No fabricated countdowns or empty active rows. |
| Enter combat, apply own harmful timed aura | Actual native icon/name/time, right-to-left duration drain; refresh, dispel/remove and natural expiry update immediately. |
| Retarget two enemies in combat, then clear target | Only current-target rows; no stale timer, carry-over or Lua/protected-action error. |
| Friendly helpful aura and native stacks | Apply/refresh/remove a HoT/shield and a stackable aura; actual native text/counts update. Use any class-appropriate equivalents. |
| Other caster, pet/vehicle, polarity | Own-only excludes another player's same spell; pet/vehicle follows native PLAYER semantics; helpful/harmful controls remain truthful. |
| Timed/permanent/max duration | Original-duration cap and permanent policy match the displayed controls; no fabricated permanent timer. |
| Sort, reverse and independent group caps | Per-group native order, honest caps and gap-free layout; no cross-group sort promise. |
| Art and typography | Runtime TGAs load with correct alpha/tint; dark track, border off/bronze, native icons and long names remain readable as fill drains. No ink beyond remaining fill. |
| Studio and input | Each part selects its inspector; hidden parts recover; scopes, preview scenarios/playback/scrub/apply/refresh/stacks, reset/undo, import preview/cancel/apply and presets work with pointer/keyboard. Search reaches controls without enabling the module. |
| Motion/reload boundary | Static/reduced motion stops decorative preview motion; native remains static. Change appearance/width after enable: preview updates, reload warning appears, reload applies saved style. |
| Anchor and mover | With actual EUI frame present/late loaded and absent: reported anchor is correct, permitted width match is safe, manual offsets/scale work, no castbar/aura overlap or EUI frame movement. |
| Combat edits and lifecycle | Change runtime layout/filter settings during combat: clear pending state; apply once afterwards. Disable cancels pending work; repeated toggles/profile changes/reload leave no orphan pools, callbacks, errors or other-module regressions. |
| Persistence and profiles | Duplicate/switch profile, scoped overrides, module import/export and reload preserve intended settings and unrelated addon data. |
| Instance/PvP as available | Repeat combat/retarget tests under actual restrictions; unvisited contexts stay NOT RUN. |

Use `/tui auraweave status` for a bounded capability/anchor/pending/reload/static
fallback summary. Record errors with stacks; never dump native aura objects,
secret timing, display text or fill geometry. `ADDON_ACTION_BLOCKED`,
`ADDON_ACTION_FORBIDDEN`, secret-operation errors, stale bars or fabricated timing
are failures. Static artwork is an optional-effects fallback, not proof of core
tracking. No current game client is available in cloud: all gameplay checks above
remain pending until the owner performs them on the actual candidate bytes.

## Installable candidate and publication

The lead builds a local **internal uncertified** candidate from the final frozen
commit using `tools/release.py internal`, disposable-clone stamping and the
packager pinned in `.github/workflows/release.yml`, then checks/seals the archive.
`.pkgmeta` and `tools/release.py ADDONS` currently require eight production addon
folders, including Fishing; Test Lab, docs, tools, assets and kit references are
not shipped. See [release engineering](../RELEASING.md) and the existing
[local packaging reference](release-engineering-legacy.md#development-and-internal-builds).
`tools/live_review.py bundle` creates an evidence packet, not an installable addon.

Deliver candidate commit, branch/draft PR, exact ZIP SHA256, metadata, actual test
reports and explicit client gaps. No merge, tag, release, upload, publication or
production profile mutation is authorized by this QA workstream.
