# Acceptance gates and evidence

Every row has a status in the implementation report: **PASS**, **FAIL**, **PENDING / not verified**, or **N/A with reason**. A screenshot of a mock, a conceptual render, successful static parsing or unit tests alone is not native proof. Rich's in-game feedback and approvals are explicit gates.

## Gate 0 — architecture and safety review

- [ ] Read all package requirements and references; identify relevant repository/branch/SHA and existing workflow, and leave production untouched.
- [ ] Current theme, asset/font/media, component, layout, animation, condition/event, saved profile, developer tooling and combat safety infrastructure audit with code-level references; choose reuse/extension/adapter vs new implementation and justify.
- [ ] Identify conflicting active feature branches and coordinate migrations without overwriting work.
- [ ] Baseline appearance, current profile/schema and backups/rollback plan; actual native measurement availability noted.
- [ ] Audit WoW Forever API availability for any proposed native API, especially effective scale, secure frames and restricted combat data; record actual evidence.
- [ ] Proposed file-level plan and test matrix with clear production isolation.

## Gate I — owner-approved developer-only gallery (required before any production migration)

### Assets, typography and shared factory
- [ ] Runtime import contains the 49 approved artwork TGAs (or justified, approved subset); source hash/manifest and fonts verified. Font licenses included correctly. No duplicate or stand-in pseudo-art texture approximates approved corner/material graphics.
- [ ] All four static fonts load natively; inspect long text, item and player names, integer/decimal values, punctuation, and fallbacks. No clipping or fallback without explicit diagnostic, confirm family/role and appearance at 1080p.
- [ ] Shared central tokens resolve palette/semantics/states; global theme/default/override benefits all gallery examples; no duplicate per-component or per-feature token declarations.
- [ ] Exact component factories intended for production render all gallery pages. No presentation-only substitutes.
- [ ] Resizable frame at compact, wide, and tall proportions: corners never stretched, rails join, fine framing remains calm, material tiling has no visible wrap lines, no unexpected transparent holes or fringe.
- [ ] Stable control dimensions and caps at 3 widths; hover, press, selection, disabled, focus, invalid input, toggle, slider, checkbox, dropdown, sorted table all visibly and functionally respond in passive sample.
- [ ] Gold subdued as in primary Auction House; tiny ornament; material textures near-neutral; ivory hierarchy; no repeated outlines, show side-by-side reference comparison. Stronger magical effects reserved for feature sample.
- [ ] Data tables use practical density, aligned columns, scrolling/search, long/empty/error states; all required labels/actions usable.

### Design Studio
- [ ] Dev-only slash entry or appropriate developer utility, lazily constructed; not visible in normal player navigation or active unless opened. No production frame appearance/behavior changes.
- [ ] All eight pages or equally complete consolidated structure from Design-Studio.md; an actual interactive native gallery, with bright/dark preview and actual state testing.
- [ ] Scratch overrides are isolated; changing/resetting/exporting them leaves production profile and settings byte-for-byte or semantically equivalent, verified before/after.
- [ ] Theme changes reuse objects; repeated open→close→open and switches of pages do not duplicate frames, handlers, or state. Closing settles timers and animations.
- [ ] Copy/export candidate delta includes version and identifiable token paths; does not automatically apply to production/defaults.

### Responsiveness and accessibility
- [ ] Same logical mock profile applied in Layout Lab across 1920×1080, representative ultrawide and larger viewport test cases; relative anchoring and minimum bounds, no unintended clipping, off-screen controls or overlaps; no destructive rewrite of shared profile.
- [ ] Native Design Studio captured on actual 1080p AND actual owner's ultrawide or documented representative ultrawide (both mandatory for owner acceptance). If client/resolution unavailable, flag PENDING and give a specific owner checklist rather than fabricate.
- [ ] Controls/text readable at normal and larger effective UI scale; allow scroll/reflow/collapse while retaining tasks and secondary controls. Focus, selection, disabled and errors remain obvious without glow/color alone.
- [ ] Check background opacity on bright/dark/busy sample; contrast targets where measurable; preserve item/class semantics. Native visual result approved, not merely palette hex matching.
- [ ] Motion is brief, interruptible, feedback immediate; toggles reflect on/off even with reduced-motion; no perpetual glow across ordinary controls.

### Reliability and efficiency
- [ ] Actual native client opens/closes gallery without Lua errors or taint/blocked-action regressions; use existing safe combat paths where necessary. If in-client access unavailable, pending explicit test.
- [ ] No protected gameplay action changes, real keybindings, saved gameplay settings, restricted combat reads or visibility manipulation introduced by passive samples.
- [ ] Baseline idle and gallery-closed repeated-scenario measurement; zero recurring gallery OnUpdate/timers/animations when closed, no frame/handler growth from repeatedly reopening; document observed CPU/memory/frame counts with supported tooling. Gallery-open measurements reported separately. Avoid material unexplained regressions; fix or document and obtain owner approval.
- [ ] Validate existing ordinary feature smoke tests unchanged; check profile and appearance baseline unaffected.

### Gate evidence and owner handoff
- [ ] Branch, exact commit, changes, offline suite results, observed native measurements, native screenshot paths, all pending/failed checks, and rollback instructions.
- [ ] Short owner-facing test guide: how to access Design Studio in-game, inspect components, test 1080p and ultrawide, provide feedback and export scratch settings.
- [ ] Rich explicitly approves the real component gallery and final central styling values. Until granted, STOP before production UI migration. A successful code review or prior image board approval does not authorize Phase II.

## Gate II — only after owner approves native Design Studio

Use two intentionally different pilot surfaces: Auction House and Reminders settings.

### Auction House
- [ ] Existing browse/search/filter/sort, row selection, price/quality/item icons, purchase/sell/list behavior and all relevant native links work according to existing baseline. Data remains real; no mock data from render.
- [ ] Preserve meaningful density and task speed; responsive filter/category/table layout with secondary data accessible; must not become cards or hide price/actions.
- [ ] Actual screen shows agreed quiet brass, charcoal, typography and component states, using the shared system without local visual duplication.

### Reminders
- [ ] Existing reminder list, toggle, conditions editor, image/text modes, actual live preview, sound/action/placement and saved settings remain functional; test relevant current paths discovered during audit.
- [ ] Full three-column vs compact/collapsible preview reflow; no loss of preview, fields or available interactions. Correct scale text and placement controls. Style matches Auction House without using its content layout; gold toned down.

### Cross-surface
- [ ] Native screenshots at 1920×1080 and ultrawide with same exported profile/scale intent; note effective scale, task evidence, post-change screenshots, and user adjustment needs. No resolution-specific authored profiles required for ordinary use.
- [ ] Old profiles load unchanged or reversible migration explicitly demonstrated, never reset existing settings or bindings. Correct rollback with baseline restoration.
- [ ] Verify supported actual client API paths, out-of-combat and relevant in-combat safe interactions; no forbidden game state or protected-operation regressions.
- [ ] Existing feature, accessibility and performance smoke tests pass; prior idle/visible baseline compared fairly; report limits.
- [ ] Rich explicitly approves the two native pilot surfaces before remaining migration.

## Gate III — subsequent work only

Inventory remaining surfaces and migrate in small reviewable groups, keeping shared components and profile compatibility. Timeflow, Auraweave and Echoes of Faith integrate once their own active work is coordinated. Advanced common rules engine and layout editor expansion require separate, audited scope and approval; general action bars/raid/unit frames are roadmap projects, not part of this package's first implementation.

## Report template

| Gate / ID | Status | Evidence / path | Actual observation | Follow-up / owner action |
|---|---|---|---|---|

Report facts and pending work separately. Show exact branch/SHA, screenshots at actual resolution, settings/profile exposure, tests (offline vs native), diagnostics/environment limits, risks and rollback. No "complete" on the basis of concept renders or formatting validation alone.
