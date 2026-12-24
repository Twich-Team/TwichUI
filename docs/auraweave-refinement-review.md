# Auraweave refinement: owner review packet

Auraweave keeps the native tracking foundation the owner initially tried and
replaces the prototype editor and appearance with a richer Studio and Living
Ink composition. This packet describes the implemented direction and the
remaining acceptance work. **It is not a release certification.** Final gate
results and candidate identity are recorded in the external review packet delivered with the candidate.

The owner's initial functionality report remains encouraging, but does not
qualify all combat, target-switching, stacking, anchor, motion or performance
cases. **The owner's current in-game screenshot is missing and requested.**
Reference 05 is an approved placement concept, not that missing before-capture.
No owner before/after comparison is claimed here.

## What to look for

Open `/tui auraweave` inside the existing large Settings window. Design now keeps
the simulated canvas and selected editing scope clear, with a contextual inspector
beside it or below on a narrow layout. Nine inspectors cover Bars, Background,
Fill, Icon, Name, Duration, Stacks, Border and Motion. The configuration has
92 fields, with advanced options disclosed progressively. The
[feature guide](auraweave.md) and
[customization inventory](auraweave-customization.md) explain the controls.

At ordinary gameplay size, judge the dark material track, rich ink, restrained
luminous detail, crisp text and almost frameless silhouette. Text must remain
readable over depleted fill. Helpful and harmful groups can have independent
styles. Position uses the established mover; Profiles offers Living Ink, Static
Spell Ink, Minimal and Fine Bronze without changing aura filters or placement.

Studio demonstrates the complete intended layered motion with simulated data.
Gameplay currently combines rich precomposed fill artwork with native fill
breathing and native duration formatting/color. The capability table below makes
that distinction explicit; an attractive preview is not proof of native parity.

## Requirements versus implementation

“Implemented” describes current source. Final automated, structural screenshot,
independent visual and actual-client results must be attached separately.

| Owner requirement | Implemented behavior | Acceptance still needed |
| --- | --- | --- |
| Preserve working native engine | Public target aura container/button binders continue to own tracking, time, text, stacks, filtering and sorting. No Lua aura tracker. | Native gameplay, combat/taint, retarget, removal and pooled reuse on candidate bytes. |
| Rebuild all four pages | Design, Auras, Position and Profiles remain in TwichUI's existing shell, navigation and search. Contextual inspector, direct selection and keyboard alternatives. | All nine inspectors, search/reveal, pointer/keyboard use and compact/wide layouts; independent visual verdict. |
| Complete appearance customization | Scoped material/color/opacity, fill direction, icons/framing/crop, shared and independent text styles, fonts, borders and effects. 92 configuration fields total. | Locale fallback, long names, extreme supported sizes, contrast and independent group inheritance. |
| Use supplied Living Ink art | All supplied FX/flipbooks integrated; 56 composed fill variants provide independent static component toggles. Original fills/tracks retained. | Native loader, tint/orientation, actual-size detail, zero/partial/reverse fill and UI scales. |
| Safe live motion | One native shown Alpha group on actual fill per prepared animated row; native remaining-duration text curve and formatter options. | Client lifecycle and composition checks; full clipped moving overlays remain a separate probe candidate. |
| Full intended Studio motion | Three bounded layers for moving ink, motes, shimmer and lifecycle glints, using known sample clipping. Static/reduced paths omit decorative updates. | Motion sequences and hidden/paused behavior in final captures; owner preference for intensity and subtlety. |
| Excellent preview | Friendly, Enemy and Mixed; application/refresh/stacks/expiration; play, pause, replay, scrub, fit/actual size/zoom; target anchor. Mixed bands follow native growth order with one group gap. | Final toolbar synchronization, selection, each lifecycle event and both growth directions after integration. |
| Auras controls | Native group filters, ownership, original-duration/permanent policy, independent limits/sort, bounded exact-ID exclusions. | Native conditional identity matching. Include-only and arbitrary spell priority are unavailable. |
| Position editor | Shared configured artwork, target-relative schematic, anchors, width, growth, offsets, scale and established mover lifecycle. | Actual EllesmereUI and fallback anchors, combat deferral and cancellation. No EUI changes. |
| Presets and saved-data protections | Appearance-only preset cards; schema-2 reads/mutation migration, legacy import normalization, review/apply, undo/reset and profile guards. | Final clean-install, schema-1/current migration, held/future-profile and reload-persistence tests. |
| Sharing compatibility | Normal profiles and module exports retain the complete Studio design. Whole-setup sharing preserves the original basic Auraweave inventory; new Studio fields remain module-only to preserve the existing 1,000-value inspection limit and unrelated imports. | Final combined transport, complete module round-trip and profile-preservation regressions. |
| Performance and cleanup | Six reusable preview records/rows, cached styles/layouts, bounded FX, no native Lua updater or retained native-region registry. | Final allocation reports, diagnostics CPU/memory and repeated lifecycle measurements; native cost remains unmeasured. |
| Visual acceptance and delivery | All six references inspected; review, source evidence and native checklist remain separate from certification. | Final capture index/comparisons, owner screenshot, integrated gate, installable archive and owner approval. |

## Live versus preview

| Effect or mode | Native gameplay | Simulated Studio |
| --- | --- | --- |
| Base material and component toggles | Composed gradient/edge/themed ink/mote pixels are part of actual fill. External registered media stays selected; Minimal omits baked extra FX. | Same configured base material. |
| Static | No decorative animation group. | No decorative updates; simulated countdown can still play. |
| Subtle | Bounded native fill-alpha breathing while shown. | Restrained breathing ink, motes and shimmer. |
| Enhanced | Stronger bounded native fill-alpha breathing. | Additional application/refresh/stack glints and expiring tip treatment. |
| Reduced motion / intensity zero | Auraweave's local setting suppresses native decorative groups at initialization; saved changes can require reload. | Local or global Settings reduction suppresses decoration. Global Settings reduction alone does not switch live motion. |
| Duration formats | Native default, two units, whole seconds and decimal seconds through native formatter configuration. | Known sample formatting; exact native locale output remains a client check. |
| Low-time text color | Native linear remaining-duration curve: base at threshold, warning at zero; three seconds by default. Remains available with Static/reduced motion. | Same scalar RGBA interpolation from simulated remaining time. |
| Moving overlay layers and flipbooks | Not enabled pending a qualified active-fill/zero-fill path. A sibling overlay could survive a hidden zero fill; no guessed anchor is shipped. | Up to three reused textures clipped to known positive remaining fill; zero hides decoration. |
| Assignment/application/refresh/expiration flash | No generic live flash claimed. Assignment API exists, but simultaneous tint/alpha composition is unqualified; assignment is not refresh. | Intended application/refresh/stack cues and expiration sequence. |

Native implementations are **source-supported, not client-qualified**. The
[motion investigation](auraweave-motion-research.md) supplies 36 pinned public
source citations, including adoption, shown/clear lifecycle, formatting, color
curves, zero-fill concerns and precise runtime-restyle limits. It distinguishes
unqualified techniques from definitive restrictions. The
[native foundation audit](auraweave-native-sources.md) supplies the tracking and
filtering context. No reference implementation was copied into addon code.

Appearance, motion, duration settings and resolved width remain prepared with
the native pools. Studio reflects edits immediately and reports when `/reload`
is needed for gameplay. Public filter/sort/limit/spacing/placement setters retain
the existing out-of-combat application path. This preserves working tracking
while avoiding speculative mutation of adopted native regions.

## Artwork provenance

The inventory contains **84 runtime TGAs**: nine original fills, four tracks,
thirteen FX masks, two eight-cell flipbooks and 56 derived fills. Seven themes
and eight component combinations give edge/wisp/mote toggles real static pixels
inside the native fill. Original artwork is retained byte-for-byte; no mockup
pixels, replacement spell icons, fonts or external addon implementation were
added. These are owner-supplied project assets.

The [manifest](../assets/auraweave/manifest.json) contains actual per-file
SHA-256 values, source hashes, dimensions and composition recipes. The
[provenance record](../assets/auraweave/PROVENANCE.md) and
[reproduction script](../assets/auraweave/derive_fx.py) explain the derivation.
The current runtime payload totals 12,731,880 uncompressed bytes. That is an
asset inventory size, not measured resident memory or final archive size.
The delivered `candidate-identity.json` records the final archive and checksum.

## Evidence and performance limits

Source bounds describe the implementation, not a measured gameplay budget:

- Preview owns six reusable records and rows, with at most three decorative
  textures per row. Mixed grouping uses bounded passes without cloning or
  sorting row tables each frame. Styles/layouts are cached between invalidation
  and simulated lifecycle transitions.
- Static/reduced steady playback does no decorative work. Duration text/color
  and simulated countdown changes remain information updates. Pause freezes
  simulation; hide removes its updater and hides decorative layers.
- Native motion prepares at most one shown Alpha group/animation per eligible
  row. Static/reduced/zero intensity allocate none. Native owns the start/stop
  lifecycle; the addon adds no native update script or aura polling.
- Motion counters describe cumulative prepared configuration, not visible aura
  counts, playing groups or measured CPU. Unit stand-in allocation measurements
  are not native timings or installed-client memory findings.

| Evidence item | Final packet status |
| --- | --- |
| Targeted and relevant regression suites | Integration checkpoint: 17 modules plus affected Lua syntax passed. `TEST-RESULTS.md` and `reports/` in the delivered packet record final source identity, commands and results. |
| Required full integration gate | The unchanged full cloud plan covers 426 offline modules, 670 Lua syntax files and 11 simulator suites. The delivered `TEST-RESULTS.md` records the actual outcome, baseline exceptions and omitted native coverage. |
| Asset/install/migration checks | See packet `INSTALL.md`, packaging audit, migration test log and candidate identity. Real-client installation/reload persistence remains an owner check. |
| Preview allocation and lifecycle measurements | Packet test logs retain the bounded model/playback workload, observed bytes and allocation/lifecycle assertions. These use Lua stand-ins, not native client CPU/memory. |
| Actual native CPU/memory | **PENDING OWNER CLIENT:** default and configured group limits, Static/Subtle/Enhanced, retarget/toggle/hide and repeated Studio use. |
| Structural simulator captures | See packet `visual-review/owner-review-index.html` for source-matched images, independent scoped verdicts and unresolved native limitations. |
| Native visuals, fonts, motion, combat and anchors | **PENDING OWNER CLIENT:** use the separate native checklist. |

Simulator captures can review structure and handlers, but cannot certify native
combat, taint, real font/material rendering, precise icon appearance, EUI geometry
or reload persistence. Missing game assets and fallback addon fonts must be
disclosed alongside the actual captures. See the
[test plan](auraweave-refinement-test-plan.md),
[independent visual review](auraweave-refinement-gaps.md) and
[native checklist](auraweave-native-checklist.md); those documents retain their
own evidence identities and findings.

## Before-and-after review index

The delivered `visual-review/owner-review-index.html` links the approved references, before/after structural captures and scoped review verdicts. The capture catalog covers the feature card, four pages, nine inspectors, presets, both groups, standard/reduced windows, motion/reduced modes and sample lifecycle. Each report identifies its source and limitations. Actual-size and zoomed component captures are separate review poses.

**Owner before-capture remains PENDING.** Until supplied, compare the approved
references and clearly labeled development baseline only. Do not substitute a
concept image or simulator capture for the owner's screenshot. The final visual
verdict and corrective findings belong to the independent visual review and
owner, not this implementation narrative.

## Candidate and owner decision

| Delivery item | Final value |
| --- | --- |
| Candidate commit and branch | `candidate-identity.json`; branch `feat/auraweave`. |
| Existing draft PR update | [Draft PR #187](https://github.com/Twich-Team/TwichUI/pull/187). |
| Installable development archive | Packet `INSTALL.md` and `candidate-identity.json` identify the eight-folder ZIP. |
| Candidate archive SHA-256 | `candidate-identity.json` and `checksums.sha256`. |
| Source-matched evidence packet and test reports | `TEST-RESULTS.md`, `reports/`, artwork audit and visual index. |
| Outstanding visual/native issues and owner decisions | Native checklist, independent visual verdict and packet README. Owner screenshot is still absent. |
| Owner native and visual acceptance | **PENDING OWNER REVIEW** |

Use a disposable development install/profile and the owner-started Test Lab
sweep described in the [native checklist](auraweave-native-checklist.md).
Keep source evidence, offline results, structural captures and actual-client
observations separate. The lead prepares the installable internal candidate
under [release engineering](../RELEASING.md). Test Lab and review tooling stay
outside the production archive. No merge, tag, publication or release is
approved by this packet.
