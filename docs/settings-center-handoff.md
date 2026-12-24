# V2.5 Settings Center development handoff

**Now:** finishing pass complete; see [V2.5 release readiness](v2.5-release-readiness.md) for the focused capture,
blockers and in-game checks.

## Current checkpoint: premium experience refinement pass

The owner's brief of 2026-12-23 and every finding in it, with status and evidence or reason, are in
[the refinement matrix](v2.5-premium-refinement-matrix.md). Summary of changes since the `be5eeaec` native capture:

- Subfeatures are workspaces (Chat Cleaning, World Map, Hazard Alerts, Action Bar Glows, Pins and Pings, NPC
  Knowledge, Journey Chronicle). Categories open straight into features; Home has one customizing entry.
- Canvas enlarges small objects, offers 400% and 600% and Zoom to selection.
- Sharing: large invitations on the Inbox only, a grouped feature picker, clearer stage marks, select-to-copy, a
  verified addon backup before anything is replaced, and skipped items in the summary.
- Packaging accepts runs of 100 or more screens.

**Native capture:** deploy the branch head, run `/tuilab migration capture acceptance` once (121 screens, Home added),
`/reload`, then package with `python3 tools/package_design_review.py --originals`.

**Needs the client or a second player:** gear stat-priority drag numbering (the one deferred row); Tank Assist corner
drag over real map art; spending-limit entry; workspace selectors and search jumps; canvas zoom and drag; the addon-settings
backup and restore on a real profile; a two-player send, decline, cancel, retry and apply; key-conflict messages;
anything with spell or item data, which the cloud simulator lacks.

**Preexisting offline failures** (same at `45a4188d`): 13 files in the `settings` group, `test_profiles.lua`,
`test_backup_own.lua` and two `shared-ui` tests. They expect the old settings layout or counts and are for release
qualification.

## Previous checkpoint: feature workspaces and Canvas refinement

Owner package: `docs/design-system/reference-packages/feature-workspaces-canvas-v1.0`. Awaiting owner acceptance; nothing here is approved.

- Workspaces are declared once in `TwichUI_Settings/center/Sidebar.lua` (`S.Workspaces`) and drawn under the feature title by the shell. Each opens a real route, or a surface inside one (`w.workspaceState` / `w.SetWorkspace`). Adopted: Loot Rolls, Dungeon Tracker, Markers, Navigation.
- Kept as single pages, using their own tabs or canvas: Notifications, Tooltips, Camping, Fishing, Vendor Restocking, Food & Drink, Cozy Sleeping Bag.
- Canvas: `V.Stage` now owns one bounded editor (toolbar row, selection tools row that wraps when narrow, fine grid). `V.Panel` is the outlined surface for the stage, library and inspector. The window is 940 units tall.
- A category holding one page opens that page. Feature cards show a channel count state, not channel names. Review captures use distinct sharing samples and an unread sample for What's New.
- Deferred: sharing retry and failure recovery, two-client acceptance, sharing wizard stepper and density polish, broader per-feature settings UX.

## Previous checkpoint: guided workflow and Settings Center consolidation

Owner feedback: the first Sharing Experience felt like legacy functionality inside the Settings Center and is not approved. Permanent rule: no production settings workflow opens an old independent configuration window (small popovers, pickers, menus, tooltips and confirmations are fine; gameplay windows are exempt). Rebuild inside the Settings Center reusing controllers; do not reparent old frames. Not natively verified.

- `center/Workflow.lua`: `S.Workflow` and `S.StepIndicator`, the one guided step framework (steps, check marks, Cancel, Back, primary action, inline validation). Use it for profile creation, preset selection, setup and layout flows.
- `center/SharingSend.lua` and `center/SharingReceive.lua`: the send and receive flows. Addon selection is inside the send contents step.
- `center/Sharing.lua`: home with Inbox, Saved setups, Activity, Trusted players, Compatibility and Preferences; the transfer view.
- `center/Backups.lua`: local backups inside Profiles. `W:Show` in `setup/Window.lua` now redirects share, received and backups to the Settings Center.
- Self test, saved data explorer and stored data are launched from Troubleshooting.

Remaining independent windows (do not call the consolidation complete):

| Window | Reached from | Note |
| --- | --- | --- |
| Layout setup wizard | Unlock & Layout, Layout setup buttons | Candidate for `S.Workflow` |
| Profile recovery guide | Profiles, when recovery is needed | Candidate for `S.Workflow` |
| Map pin manager | Pins page, `/tui pins` | Needs a native manager |
| Guild bank tools | Magic Inventory, "Open full guild bank tools" | Tab assignment and placement preview exist only in the classic page |
| Saved data explorer, stored data, support and performance reports | Troubleshooting | Diagnostics, not settings |
| Never sell window, journal, gear and welcome windows | slash commands | Settings equivalents exist for never sell |
| Reminder offers | popup | Invitation, not yet in the workflow |

## Production assets (owner requirement)

[Asset rules](asset-rules.md), [manifest](asset-manifest.md) and `tools/asset_audit.py`. 100 unreferenced files (3.0 MB) moved to `assets/archive/addon-media/`. Shipped folders went from 351.2 MB to 348.3 MB. The adventure cartography maps (148 MB, uncompressed TGA) dominate; changing their format needs the owner's agreement and native verification.

## Previous checkpoint: feature cards

Design authority: [feature card collection](design-system/reference-packages/feature-cards-v1.0/START-HERE.md). Not natively verified.

`TwichUI_Settings/center/FeatureCard.lua` is the one card renderer and art registry (`S.FeatureCard`, `S.CardFrame`, `S.CardArt`), used by every category directory, Explore and the two Sharing actions. Art is `!!!TwichUI/media/design-v1/Cards/<page key>.tga`; a new page needs its file and its key in that list. Adventure Center and Dungeon Tracker are featured. Source sheets stay in the owner's package.

## Previous checkpoint: Sharing Experience

Design authority: [sharing experience package](design-system/reference-packages/sharing-experience-v1.0/START-HERE.md). Not natively verified.

- `TwichUI_Settings/center/Sharing.lua`: the Sharing Center (its own sidebar entry) with send, feature, offer, review and apply, transfer and options views, plus `S.ShareDialog` for Foresight and feature header Share buttons.
- `!!!TwichUI/setup/SharingHub.lua`: one read model over `setup/Share.lua` and `reminders/Share.lua`, a session-only history and the invitation card. It sends nothing itself.
- `ST:Compose` builds what a send carries without saving. A single feature is one `TwichConfig` group. It is stored by the receiver under `sender#group`, so it never replaces the full setup from the same friend. Protocol 2 is unchanged; older clients ignore the added fields, and would store a feature over that sender's full setup.

Scope coverage:

| Scope | Sent by | Applied by |
| --- | --- | --- |
| Eligible TwichUI settings, all ticked features | `SH:SendTo` | `TwichConfig` review, apply, Undo |
| One feature group | same, one group | same |
| One reminder | `ReminderShare` | added disabled |
| Addon saved tables | saved snapshot | staged apply with backup and reload |
| EllesmereUI profile | its export API | new profile |
| Edit Mode layout | text | manual import |
| Layout packages | layout window | layout window |
| Tracker, junk and loot list items, themes | not supported | no serializer |

Gaps: automatic retry and resume (the protocol has neither), portraits and presence beyond group and target, addon table selection and the addon checklist in older windows, reminder offers still a popup, the unused inline share view in Foresight, and no real two client test.

## Previous checkpoint: premium experience refinement and visual acceptance

The owner approves the design direction, Quiet Forged, navigation and the Canvas concept. Individual feature experiences are not universally approved, and this remains the premium experience development phase. The [visual acceptance register](visual-acceptance-register.md) is the authority for what still needs work; only the owner marks a row Approved.

Built in this batch (not natively verified): popover and menu placement and empty selections; the Tooltip Designer under Interface > Tooltips; Appearance with theme, customize, feature looks and motion and sound tabs; Profiles and Configuration Sharing pages; the contextual share icon; the Cozy Sleeping Bag page; the Fishing HUD gameplay scene and the navigation trail on real map art; stat ranking with preset and custom status.

Known limitations:

- Sharing: choosing what to send and reviewing and applying what was received still open the older sharing window. Reminder offers, Always accept, trusted senders and Undo are there too. Only scopes the existing protocol carries can be shared. Items such as one tracker layout or one rule list have no serializer and therefore no Share control. `K.RegisterCapability(feature,"sharing",id,{version,available,open})` is the registration point; per item serializer, validator and import preview are future work.
- A real two client transfer is an owner acceptance task. No capture sends a message or applies configuration.
- The Restock blank page during capture has no known root cause; the current repair is a workaround.

Capture: `/tuilab migration capture acceptance` (changed, unreviewed and defect views); `qolsettings` and the other area selections remain.

## Previous checkpoint: Canvas consolidation and Settings Center completion

Owner approved the Settings Center design, navigation and Canvas experience, and verified Marker and Camping editing.
This pass added: menus kept inside the window, a calmer first zoom, palette states, shared formatting tools in the
context bar, Canvas editors for the restock question and the Cozy Sleeping Bag button, visual Stat weights, and search
fixes so every visible setting resolves to a control. Canvas, Rule Studio and Standard Settings assignments are in the
[coverage matrix](settings-experience-coverage.md#canvas-adoption). Pushed to `feat/settings-center`; syntax and cloud
load checks only. No full suite, simulator sweep or CI was run.

Known limitations and open items:

- Vendor restocking blank page under automated capture: **root cause not found**. The capture shows the scroll area had
  an anchor but no screen position until laid out again (`page.repair=try 1, 1 points, now placed`). The repair works
  around it; opening the page by hand was never affected.
- Visual acceptance of the new editors and Stat weights is pending a native capture.
- Previous-settings entry points that remain are listed in the coverage matrix.

Next: owner visual acceptance, then full test runs and release qualification. No merge, tag or release without
the owner's direction.

## Previous checkpoint: visual editor refinement

**Not approved, not yet seen in the client.** Sidebar widened to 274 (window 1494, workspace unchanged) with reserved mark and chevron slots. One scrollbar with `standard` and `compact` variants. Canvas: grouped, stable context bar; row-style element palette; inspector breadcrumb; selectable border; darker canvas against raised tool panels. A cloud load probe raised no Lua errors. New textures: none, so `/reload` is enough after the navigation artwork checkpoint has been loaded once.

Native evidence: `/tuilab migration capture qolsettings` out of combat, wait, `/reload`, `python3 tools/package_design_review.py --originals`. It covers nothing selected, element, row, background, border, text panel, menu, two rows, drag, preview and navigation in each shot. Check by hand: hover and drag over the palette and canvas, clicking the frame's edge, the breadcrumb, undo after a border change, and the scrollbars while dragging (also `/tuilab design` for both variants).

Open: Restock still draws blank when the capture opens it (the report now records `.blank.*` frame facts); no marks beside tabs or single settings; keyboard focus on sidebar rows is not drawn; companion-window skins keep their own scrollbar; resize handles exist for elements only.

## Previous checkpoint: navigation artwork and release marks

**Not approved, not yet seen in the client.** Refined sidebar (240 wide, scrolling, chevrons, pinned Unlock & Layout), the owner's navigation artwork and Quiet Forged utility icons, New and Updated marks on categories, features, cards and What's New. New texture files need a full game restart. Category ownership already matched the specification, so nothing moved. A cloud simulator load probe raised no Lua errors.

Native evidence still needed: a category open and closed, hover and selection, both marks, a mark clearing after a visit and staying cleared after `/reload`, What's New, the sidebar at 1920x1080 and ultrawide, and the Canvas states listed below. Remaining: no marks beside tabs or single settings; no Design Studio specimen of the icons or rows; keyboard focus on sidebar rows is not drawn.

## Previous checkpoint: Canvas interaction pass (candidate `2a68e3cfff48`)

**Not approved, not yet seen in the client.** On top of the Canvas checkpoint below: a shared dashed selection overlay without the floating delete button, a context bar with Fill, Border and All text panels, a utility icon registry (temporary artwork in [shared-api.md](design-system/shared-api.md)), untruncated toolbar buttons, distinct palette pictures, and the Quiet Forged fill, frame and corner size. A cloud simulator load probe opened the workspace and its review poses without Lua errors; it says nothing about how it looks.

Native evidence still needed: unselected, hovered and selected element; background and text selection with their panels; a row; the context menu; a drag and a resize; clean preview. The capture includes poses for all of these except a live resize. **Vendor Restocking** is still unconfirmed (below).

## Previous checkpoint: TwichUI Canvas (candidate `a8bc5451a7cf`)

**Not approved, not yet seen in the client.** Canvas (`center/Canvas*.lua`, `TrackerEditor.lua`) replaces the form-style tracker editor. Restock pages are now built after the Settings window is shown (inferred cause of the blank captures; opening by hand worked). Capture: sync, deploy, `/reload`, outside combat `/tuilab migration capture qolsettings`, wait for the end, `/reload`, `python3 tools/package_design_review.py --originals`.

## Previous checkpoint: architecture and UX correction pass (candidate `c3ee82f0f4da`)

Owner-directed, **not approved and not yet checked in the client**; changed Lua was syntax-checked only. The `qolsettings` capture of `2f4c76aa87a6` showed five blank Vendor Restocking pages with passing cases.

- Information architecture by player intent: [settings-information-architecture.md](settings-information-architecture.md) (new Interface > Tooltips; Notifications and Hazard alerts under Alerts; Dungeon Tracker is its own destination).
- One shared rule editor (`center/RuleEditor.lua`, `RuleConditions.lua`) for Foresight, Loot rules, Junk marking, Magic Inventory and Hazard alerts; chat filters use its list and header. Loot, hazard and chat edits are now drafts until **Save rule**.
- Dungeon Tracker is the first TwichUI Canvas workspace (`center/Canvas.lua`, `CanvasPanels.lua`, `TrackerEditor.lua`), replacing the editor the owner did not approve. Not yet checked in the client. The Adventure Center has one link to it, and `adventureTrackerLook` opens it with the background selected.
  - The layout model holds each element once and at most four rows. Spacing, font, text size and text color belong to the whole tracker. It has no duplicates, saved empty rows, row padding, text outline, portrait spacing, per-element artwork or defeat styles, so none is offered.
  - The data bar tracker stores opacity and scale only. Screen position is saved at once and is not undoable.
- Map Toolbar, Echoes, NPC/Guild and portrait previews use the real art.
- Vendor Restocking: the confirmation preview is built only when its tab opens (inferred cause of the blank pages; confirm natively). Capture now fails a settings pose whose page text has no on-screen geometry; it cannot detect a page that has geometry but is not drawn.

**Owner steps:** sync and deploy with the commands under "Cloud development and local deployment", `/reload`, check the pages, then outside combat `/tuilab migration capture qolsettings`, wait for "Migration capture ended", `/reload`, `python3 tools/package_design_review.py --originals`.

**Remaining:** regression tests and Test Lab poses for the new editors; `npcs`/`npcsList` styling; Execute Range target portrait; name search in the selector is limited to known items and spells.

## Previous checkpoint: QoL/alerts and corrections batch (candidate revision `2f4c76aa87a6`)

The `adventuresettings` native review of revision `27165cc29353` returned 57/57 captures and 58/58 passing cases. Passing cases are not visual approval. This batch on top of it, **all unverified natively**:

- Shared item/spell selector `!!!TwichUI/design/EntitySelector.lua`.
- Restock class suggestions, selector search and an embedded Confirmation Appearance preview.
- Junk and loot rule editor redesign; Magic Inventory quality/category chips.
- Adventure refinements.
- Purpose-built Quality of Life and alerts workspaces (`center/Quality*.lua`).

**Capture:** `/reload`, close Settings, outside combat run `/tuilab migration capture qolsettings` (44 poses when all providers are available), wait for "Migration capture ended", `/reload`, then `python3 tools/package_design_review.py --originals`.

A headless mock load opened the `qolsettings`, `adventuresettings` and `economysettings` poses. It could not check Fishing routes (load-on-demand addon absent), the Workshop tooltip Shift pose (Workshop not loaded) or NPC record selection (no records), nor any rendering or pointer behavior.

**Known gaps:** the autosave footer text in `Shell.lua` is unchanged; glow, Reminders, Foresight and mage pickers do not use the selector yet; NPC marker and Guild Locations pages are not refined; the navigation preview line is a sample; the key-capture popup is still legacy-styled.

## Preceding checkpoint: Economy and Adventure

**Preceding checkpoint:** `feat/settings-center`, implementation commit `ae81fb12` (candidate revision `27165cc29353`), followed by the documentation/reference handoff. The implementation is deployed to the owner's Forever client and changed Lua files matched the installed copies. Cloud development takes over from this checkpoint. V2.4 Quiet Forged and profile recovery are owner-approved; Foresight is the accepted workspace benchmark for subsequent work. The V2.5 migration remains in development. Combat is reviewed with targeted corrections, Inventory & Economy's previous evidence has been reviewed but not visually approved, and the latest Economy + Adventure build awaits its first native capture. No V2.5 release, merge, tag or promotion is authorized.

## Preceding continuation plan and batch list

1. **Review the latest deployed build first.** The last saved native report is revision `977954757c4f`, `economysettings`, with 36/36 captures, 37/37 passing cases, zero new TwichUI faults, blocked actions or settling timeouts. It is evidence of the preceding candidate. Ask the owner to run the combined `adventuresettings` capture on the deployed `27165cc29353` build (instructions below). Review the actual screenshots with the primary reference boards, record layout/interaction issues, and make focused corrections only as directed. Do not repeat the earlier broad capture or claim approval because cases pass.
2. **Recommended next implementation batch, after owner direction:** the remaining Quality of Life and utility settings. Start with `qol`, `food`, `camping`, `campingRest`, `cozyBag`, `notifications`, `notificationsLook`, `hazard`, `hazardRules`, `markers`, `markersTarget`, `markersWorld`, `markersBar`, `chatClean`, `chatCleanChannels`, `chatCleanRules`, `chatCleanLive`, `gear` and `statWeights`. Audit the actual providers and current routes, choose purpose-built simple/visual/collection workspaces by player intent, preserve secure key bindings and actions, and bring existing rule collections, marker cycles and rank editor up to Foresight interaction quality. Reuse the existing preview/rendering and transaction APIs. Keep individual rules and settings, scopes, default values and import/export compatibility intact. Do one coordinated native review covering populated samples, open selectors, preview selections, direct manipulation and compact layout. This batch is a recommendation, pending owner selection, not an authorization to start work now.
3. **Subsequent batch:** interface customization (`mapToolbar`, `worldMap`, `worldMapPlaces`, `targetArt`, `classPortrait`), global Appearance, profiles/sharing and System/integrations (`globalAppearance`, `profiles`, `sharing`, `skins`, `troubleshooting`), plus final Home/discovery/search coherence. Finish the current Adventure optional NPC, Guild and RestedXP specialized parity if needed. Audit every descriptor and genuinely useful interaction before retiring compatibility access. Keep the approved standalone Profile Recovery Guide; its work is complete unless a demonstrated regression occurs. Do not implement future V3 interface ownership or placeholders to fill navigation.
4. After owner visual approval, undertake formal regression/test maintenance, native manual gameplay and real 1080p checks, then PR/CI qualification as authorized. No publication from this checkpoint.

## Route status and outstanding parity

The [coverage matrix](settings-experience-coverage.md) lists all 70 stable declarations (43 roots, 27 children) with capabilities and known legacy dependencies. Conditional routes depend on the actual class and installed providers. A registered replacement renderer alone is insufficient for parity. The following current status supersedes earlier dated rows and evidence notes.

| Group | Covered routes and current status | Remaining verification or work |
| --- | --- | --- |
| Shell | `overview`, `explore`, `whatsNew` — implemented Home, feature discovery, direct navigation, compact indicators and ranked universal search. | Verify title-bar drag, position restoration across reload/scale, exact focus on more features; Home label reflow fix owner-confirmed. |
| Foresight | `reminders`, `ammoCustom` — reference master-detail workspace, library, stacked condition groups, editor, scenario inspector, appearance, scope/sharing, subordinate ammo. | Approved benchmark; preserve drag, accessible moves, undo/redo and semantics. Verify actual placement, sharing and physical 1080p; no migration away from its pattern. |
| Combat | `healerWatch`, `buffBack`, `classBars`/`classBarsLayout`/`classBarsLook`/`classBarsEffects`, `barGlows`/`barGlowsSpells`, `executeRange`, `echoesOfFaith`, `mage`/`refreshmentShares` — purpose-built previews, sections and dedicated editors. | Owner reviewed prior screenshots; corrected mana focus, generic glow art, clipped actions, toolbar, disabled-feature preview and sample contexts. Newest batch pending capture, especially Mage-only routes and other class contexts; real spell/placement/protected actions remain manual. |
| Inventory & Economy | `magicInventory`, `junkMarking`, `lootRolls`/`lootRules`, `restock`/`restockItems`, `workshop`, `auction` — integrated rules, protection, supply and configuration workspaces, refined on latest checkpoint. | Previous 36-pose review showed nil selectors, clipped labels, drag specimen and placeholder library art; fixes are implemented but await visual validation. Verify true drag/drop, multi-quality, guild grid, rule drafts, loot victory context, supply quantities, tooltip drag. Existing live transaction tools stay in gameplay. Long lists retain priority arrows; edge autoscroll not yet established. |
| Adventure | `adventure`, `adventureTracker`, `adventureTrackerLook`, `chronicle`/`chronicleLook`, `navigation`/`navigationLook`, `pins`/`pings`/`pinsLook`, `fishing` — new task workspaces; Tank Assist is an integrated Adventure tab. Tracker uses persistent direct manipulation and preset canvas. | Latest candidate pending native review. Check actual pointer operations, layout history, alignment, sample states, map/route tools, placement and secure Fishing actions. `npcs`/`npcsList`/`npcsKnowledge`, `guildLocations`, `restedxp` remain curated existing workspaces with specialized tools and provider-dependent coverage, rather than newly approved full redesigns. |
| Quality of Life and alerts | `qol`, `food`, `camping`/`campingRest`, `cozyBag`, `notifications`/`notificationsLook`, `hazard`/`hazardRules`, `markers`/`markersTarget`/`markersWorld`/`markersBar`, `chatClean`/`chatCleanChannels`/`chatCleanRules`/`chatCleanLive`, `gear`/`statWeights` — earlier clean-sheet presentations and collection prototypes already present. | Next recommended batch. Preserve advanced editors, channel rules, marker keys/ordering, hazard conditions and samples, ranked stat precision and all existing controls. Some specialized editors and settings still depend on explicit fallback. |
| Interface | `mapToolbar`, `worldMap`/`worldMapPlaces`, `targetArt`, `classPortrait` — earlier workspaces preserve real routes, visual artwork and existing controls. | Later batch ensure purpose-built navigation, direct preview placement and full parity. Existing V2.4 visual exceptions are intentional. |
| Appearance, account and system | `globalAppearance`, `profiles`, `sharing`, `skins`, `troubleshooting` — theme/visual selectors, sound audition, profile controls and existing scoped sharing/diagnostics available. | Later batch validate appearance inheritance, selectors, active/selected/default status, existing transfer/backup workflows and optional addon availability. V2.5 uses existing sharing capabilities, not a proposed future universal service. |

## Road to V3 and design authority

The [complete original owner roadmap](road-to-v3.md) is preserved verbatim, including the release train, milestones, performance/observability, support and error handling, Test Lab, compatibility, and V3 exit criteria. The [living product roadmap](product-roadmap.md) records subsequent changes and the current sequencing. V2.4 establishes Quiet Forged and shared audio; V2.5 establishes the Settings Center, reusable configuration architecture, profile and layout/support foundations. V2.6 extends validated presets/sharing and combat intelligence (Echoes of Faith, Auraweave, Timeflow) as authorized. V2.7 begins action and resource HUD and verified layout/ownership foundations; V2.8 unit/group frames; V2.9 nameplates; V2.10 everyday UI and Blizzard integrations; optional V2.11 integration and V3 qualification. Exact milestone assignments may evolve with owner direction and verified Forever API capabilities. No proposed future feature is authorized by its presence in a board or roadmap.

Read the [design reference index](design-system/reference-packages/README.md). The original V1.0–V1.4 Quiet Forged visual references, revised Auction House boards, initial V2.5 mockups, all five coordinated V2.5 concept boards, eight original initial boards, all eleven Experience Reset reference poses and supplemental prototype are preserved in this repository. The Experience Reset's native layout/interaction references are the authority for current Settings Center work; older overlapping compositions are historical. Approved V2.4 shared styles and actual registered artwork remain authoritative. The source WAV archive and duplicate original runtime asset archives are local source materials; all game-ready sound variants and artwork needed for current development are already tracked. The [asset](design-system/asset-manifest.json), [font](design-system/font-provenance.json), [sound](design-system/ui-sound-assets.json) and [editor glyph](design-system/v2.5-editor-glyph-manifest.json) manifests record provenance. See `!!!TwichUI/media/design-v1/` (core textures and Alegreya/Source Sans 3 fonts/licenses), `!!!TwichUI/media/icons/`, feature artwork folders and `!!!TwichUI/media/sounds/quiet-forged/`. No duplicated art kit or HTML runtime.

The V2.4 owner-approved language is premium Quiet Forged: illustrated aged-brass application frames, restrained charcoal/iron gameplay surfaces, slate-blue navigation selections and warm category selections, subtle dividers, appropriate coin denominations, continuous headers, consistent row heights, approved sliced surfaces and correctly contained corners. Use actual Alegreya display roles, Source Sans 3 for UI/data, the existing semantic sound controller with global disable and rate limiting, reduced motion and the approved artwork. Preserve explicit custom appearance. Reserved magic is a principle for meaningful gameplay effects. Use [shared APIs](design-system/shared-api.md) including `R.DesignTheme`, `R.DesignComponents`, `R.QuietForged`, `R.UIFeedback`, canonical selectors and `R.DesignAppearance`. `Tokens.lua`, `Theme.lua`, `Components.lua`, `Interaction.lua`, `MediaSelectors.lua`, `ColorPicker.lua`, `Production.lua`, `Gameplay.lua`, `Sound.lua` in `!!!TwichUI/design/` own reusable presentation and production adapters. Never duplicate dropdowns or theme controllers. `TwichUI_TestLab/DesignStudio.lua` and `DesignExpansion.lua` are executable developer references.

## Profile and runtime safeguards

The owner approved the profile recovery behavior after the Forever identity regression. Read [profile recovery](profile-recovery.md) (especially the current player recovery guide) and [profiles](profiles.md). `!!!TwichUI/Profiles.lua`, `ProfileRecovery.lua` and `TwichUI_Settings/ProfileRecoveryGuide.lua` are authoritative. Forever may return a blank realm and `UnitFullName`'s second value can be a surname. Never treat that field or changing historical realm labels as stable identity. Use verified GUID bindings or reliably resolved existing mappings. Ambiguity preserves the active/live configuration, locks unsafe edits, and offers standalone guided recovery; never guess which old name assignment or default to apply. A same-live-profile confirmed association can bind identity without a redundant snapshot; switching/replacing a different assignment requires bounded validated recovery copies. Recovery failure/stale confirmations preserve data. Friendly scope labels are presentation-only. Schema migrations must be deterministic and preserve false/zero/empty values, unknown optional data, explicit overrides and profile/account/character boundaries; `TwichUIDB` profile scope is separate from feature records and companion roots. Do not rewrite live SavedVariables, import via executable Lua, or expose private identity labels. Keep backups and profile fixtures intact, no synthetic capture writes, no real protected gameplay or transaction actions in automation.

## Cloud development and local deployment

Cloud checkout: clone the authorized repository on `feat/settings-center` or fetch/switch to that branch in a clean checkout. Read `AGENTS.md` and `CLAUDE.md`, use Lua 5.1 (`luac5.1 -p <changed-file>`) and targeted checks per the current task. `git status --short --branch` and `git diff --check` before commits. Work only on the owner-authorized batch. Commit intentional changes and handoff updates, push normally with `git push origin feat/settings-center`, verify `git rev-parse HEAD` equals the SHA printed by `git ls-remote origin refs/heads/feat/settings-center`. If remote is ahead or diverged, preserve both histories and investigate; never force push or reset. No manual CI, merge, tag or release before authorized qualification.

The owner's WSL checkout has `tools/deploy.sh`, targeting `/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/`. Cloud does not have the installed client, actual SavedVariables or screenshots, local attachment paths, private evidence ZIPs, sibling read-only `../wow-ui-source`/`../reference_addons`, or optional simulator/client integration environment unless explicitly provisioned. Repository docs/source establish the contract; when a changed Forever-specific or secure API cannot be confirmed, request owner-provided API evidence or targeted native verification. Do not invent a remote deployment mechanism or run client automation out of process. No need for a cloud-generated install ZIP.

Owner sync from the existing WSL checkout (with Forever outside combat or closed for deployment):

```bash
git status --short --branch
git fetch origin feat/settings-center
git switch feat/settings-center
git merge --ff-only origin/feat/settings-center
git rev-parse HEAD
bash tools/deploy.sh
```

Run the switch/fast-forward only with a clean tree and the correct branch. If there are local changes or divergence, preserve them and inspect; a separate detached worktree of the verified remote checkpoint is a safe alternative (`git worktree add --detach ../TwichUI-native-review origin/feat/settings-center`, then run that worktree's `tools/deploy.sh`). Never reset or overwrite unrelated local changes. The script synchronizes only addon directories (including Test Lab); the owner should keep independent complete `WTF` backups including `.bak`. Verify deployed source and Test Lab revision metadata; the last deployed candidate is `27165cc29353`, distinct from its Git checkpoint and any later docs-only commit. Maintain a traceable candidate ID in `TwichUI_TestLab/TwichUI_TestLab.toc` when shipping changed runtime code. Avoid updating release version/interface metadata in these visual checkpoints.

Native review of the preceding candidate: `/reload`, close Settings, outside combat run `/tuilab migration capture adventuresettings`, wait for “Migration capture ended”, then `/reload` again to flush Test Lab SavedVariables. On WSL, from the checkout run:

```bash
python3 tools/package_design_review.py --originals
```

Optional `--wow` selects an alternate local installation; `--out` sets output location. The script uses the latest acknowledged matching run, exact original files, diagnostics, a visual index and verification report. Pillow enables a contact sheet (the script has a uv dependency declaration; `uv run tools/package_design_review.py --originals` is also suitable if uv is installed). Inspect full-resolution originals for material/labels/geometry rather than trusting a contact sheet or case pass alone. Send the ZIP privately to Claude/the owner; do not commit native screenshots, private SavedVariables or logs to Git. The current latest saved report predates the new build. Prior local ZIPs in `test-output/design-system/` are not cloud references. Native capture fixtures do not establish actual pointer events, real transactions, physical 1080p or general performance. A compact canvas at ultrawide remains simulated geometry. Real pointer and secure gameplay require owner-assisted checks.

## Historical implementation and evidence record

The rest of this document is the chronological development record (earlier commands, gates and recommendations are historical). The current checkpoint at the top of this document takes precedence.

## Start here

- [Agent workflow and economical development rules](../AGENTS.md)
- [Experience Reset visual and interaction specification](design-system/v2.5-experience-reset/START-HERE.md), [visual contract](design-system/v2.5-experience-reset/guide/02-Visual-Contract.md), [reference workspaces](design-system/v2.5-experience-reset/guide/04-Reference-Workspaces.md)
- [Foresight conditions](design-system/v2.5-experience-reset/reference/02-foresight-conditions.png), [library](design-system/v2.5-experience-reset/reference/03-foresight-library.png), [creation](design-system/v2.5-experience-reset/reference/04-foresight-new.png), [appearance](design-system/v2.5-experience-reset/reference/05-foresight-appearance.png), [sharing](design-system/v2.5-experience-reset/reference/06-foresight-share.png)
- [Home](design-system/v2.5-experience-reset/reference/01-home.png), [Healer Watch](design-system/v2.5-experience-reset/reference/07-healer-watch.png), [Dungeon Tracker](design-system/v2.5-experience-reset/reference/08-dungeon-tracker.png), [profiles](design-system/v2.5-experience-reset/reference/09-profiles.png), [sharing](design-system/v2.5-experience-reset/reference/10-sharing.png), [search](design-system/v2.5-experience-reset/reference/11-search.png)
- [Shared Quiet Forged APIs](design-system/shared-api.md), [feature coverage matrix](settings-experience-coverage.md), [Foresight capability and evidence record](foresight-gate1.md), [Road to V3](product-roadmap.md)

The reference PNGs and specification are preserved in the repository for either development agent. They define target visual composition and interactions. The latest owner instructions supersede earlier gate instructions in the archived design package. Reference boards do not establish client API availability or native validation.

## Runtime ownership and reusable patterns

| Area | Contract |
| --- | --- |
| Navigation and routing | `TwichUI_Settings/center/Shell.lua` owns the persistent title bar, sidebar, search, context and workspace viewport. `SettingsLauncher.lua` uses this production path. `SettingsKit` remains the registry and setting identity authority. Search resolves exact IDs and reveals focused controls. |
| Feature workspaces | `center/Components.lua` and `center/Workspace.lua` provide placement, role typography, quiet cards, gradients and adaptable layout. Design each feature around its tasks, use single-page experiences for small utilities, previews for visual settings and collection/canvas/inspector editors for complex work. Direct feature navigation opens the complete workspace. |
| Components and media | `!!!TwichUI/design/Components.lua`, `Interaction.lua`, `MediaSelectors.lua`, `Tokens.lua` own canonical controls, sliced surfaces, theme bindings, status icons, segmented choices, overflow actions, insertion targets, choice tiles and selectors. Reuse `C.StatusIcon` with success/failure/pending/unknown/warning and meaningful labels or tooltips. Use Alegreya for headings, Source Sans 3 for UI and data, restrained charcoal/slate materials and aged-brass accents. Avoid duplicate renderers. |
| Shared rule editor | `RuleEditor.lua` and `RuleConditions.lua` hold the Foresight rule library, header, condition tree, drag and draft handling. Foresight, Loot roll rules, Junk marking, Magic Inventory and Hazard alert rules supply adapters; Chat filters use the library and header. Loot rule edits are now saved with Save rule, not immediately. The contract is in [shared APIs](design-system/shared-api.md#shared-rule-editor). |
| Foresight | `Foresight.lua`, `ForesightConditions.lua`, `ForesightAppearance.lua` form the persistent shelf, integrated rule/appearance editor and inspector. `!!!TwichUI/reminders/Config.lua` owns draft validation, nested edits, undo/redo and save; `Evaluate.lua` owns simulation and real rule results. Known ammunition uses `CollectionEditors.lua` inside the same workspace. Preserve condition identities, AND/OR semantics, drag, alternate moves, sharing, scope, placement and profile protection. |
| Preview and scenario | Preview artwork uses the real isolated renderer, with clickable elements revealing settings. Keep display samples independent of evaluation. Simulation labels state that scope and switches are ignored; saved current-player evaluation has separate wording. Nested outcomes use distinct icons and contextual observed details. Never report live visibility from a simulated match. |
| Persistence and security | Existing profile recovery and identity mappings remain authoritative; friendly names are display-only. Use existing scope-aware controllers and validation. Keep fixtures unsavable, preserve data and explicit overrides, cancel hidden timers and avoid protected gameplay actions during capture. |
| Legacy access | Home has one compatibility action within General settings & help. `/tui legacysettings` and necessary per-feature fallback editors remain available until parity and approval. Ordinary Foresight navigation uses the new workspace. |

## Remaining work

1. Finish the current native visual/interaction approval. Latest prior archive `TwichUI-v2.5-foresight-native-review-20261221-144620-7d9a03cb8375-focused.zip` reports candidate `4657178cc283`, 14/14 captures and 15 passing cases; its actual 3440×1440 run includes a simulated 1080p canvas. No title-drag event was recorded. The production title-bar handlers, profile-scoped position and bounds logic must be verified by actual owner movement, close/reopen and reload. Rule dragging is independently owner-confirmed. Physical 1920×1080 and actual placement/transfer checks remain pending where applicable. The final row/title and Home changes require only targeted visual review.
2. After owner direction, redesign remaining workspaces in coordinated batches using the reference patterns. Use the coverage matrix against actual route registrations, preserve all specialized interactions and settings, and replace remaining legacy dependencies deliberately. Pay particular attention to Dungeon Tracker drag-and-drop, Healer Watch previews, rules, collections and profile/sharing flows. Existing source route coverage alone is insufficient evidence of configuration parity.
3. Consolidate only demonstrated shared defects while working on those pages. Keep native capture measurements separate from production frame cost; defer broad optimization to the Road to V3 performance initiative. Formal test maintenance and comprehensive qualification belong at the approved integration checkpoint.
4. V2.6 is planned for validated presets, scoped sharing and further developer evidence infrastructure. Later milestones add Layout Studio, guided setup, ownership and combat-safe modular interface replacements in stages before V3 qualification. Do not expose unavailable modules or implement them merely to fill the Settings interface.

## Local deployment and evidence

From the repository root run `tools/deploy.sh`. Its local WSL target is the Forever `Interface/AddOns` directory and it includes the development-only Test Lab. SavedVariables live separately and are preserved. Verify deployed `TwichUI_TestLab.toc` revision and relevant source/assets. Use `/reload` in Forever. For the targeted visual run, manually open Settings and drag the title bar before `/tuilab migration capture foresight`, wait for capture completion and `/reload` to flush SavedVariables. Run `python3 tools/package_design_review.py --originals` to package only the latest acknowledged originals and diagnostics. Do not repeat already accepted captures without a reason. Test Lab and the documentation reference boards are excluded from end-user release packaging.

Run only changed-area Lua loading/syntax and essential data/protected-action checks during visual development. Use economical Sol agents for independent bounded work and reserve premium reasoning for hard architecture, persistence and compatibility. Report native fixtures, actual manual interaction, simulator evidence and live gameplay independently. Do not merge or release without owner approval.

Final candidate `89b09d25bfaa` was deployed locally. Changed Lua syntax checks, direct anonymous/named group label checks, isolated evaluator checks for simulated ANY matching while a saved reminder is disabled or character-restricted, and deployed file byte comparisons passed. No full simulator, regression suite or CI ran. Native confirmation of title-bar movement is still outstanding at this checkpoint.

## Combat workspace batch

`U.CombatWorkspace(w,spec)` in `center/CombatWorkspace.lua` supplies a persistent isolated preview beside directly accessible configuration tabs and an independently scrolling settings region. Feature-specific tab groups map real descriptors, custom editors return their own height, and `w:FocusSetting(id)` opens the owning tab, reveals the field and highlights it. Child class-resource and Mage share routes reuse their root workspace. Search keeps existing row IDs and feature identity. The Combat sidebar expands to the available real feature destinations.

The batch covers Healer Watch, Return the Favor, Class Resource Bars (including layout, appearance and effects), Action Bar Glows and the integrated catalog editor, Execute Range, Echoes of Faith and conditional Mage/Refreshment Shares. The original registry, setting defaults, profile scopes and secure gameplay controllers remain authoritative. Sample changes are local to preview state. Existing explicit previews and actions keep their production guards. Hidden sample playback, timers and feature subscriptions stop on hide. No additional V3 gameplay features were introduced.

Declaration-only inspection on the Mage fixture accounted for all registered actionable descriptors, including custom editor destinations; the Class Resource Bars audit covered all nine classes with 56–81 applicable controls. These are mapping checks, not native gameplay verification. Changed Lua/Python syntax checks passed. Native verification must cover the 24-pose non-Mage run or 27-pose Mage-eligible run (depending on available routes), including sample states, open selectors, rule/editor tabs, exact search focus and simulated compact canvas. The physical resolution is recorded separately. Mage-specific evidence requires a character where its providers are actually available.

Candidate `7ff80d82782f` was deployed with `tools/deploy.sh`. Outside combat, `/reload`, close Settings, run `/tuilab migration capture combatsettings`, wait for completion, `/reload`, then run `python3 tools/package_design_review.py --originals`. The collector uses the latest paired run only. Actual pointer interactions, physical 1080p, profile movement, and protected gameplay require separate owner checks. No merge or release, and no full simulator/regression/CI execution.

### Combat native review and targeted correction

Native evidence `TwichUI-v2.5-combatsettings-native-review-20261221-152853-aee89acb419e-focused.zip` in `test-output/design-system/` was paired and verified against revision `7ff80d82782f`. It includes 24/24 original captures at actual 3440×1440 with effective UI scale 0.64, 25/25 passing cases, zero new reported TwichUI errors, zero blocked actions and zero settling timeouts. The compact Healer pose uses a simulated available canvas. The run recorded 31 Lab callback overruns (worst slice 56.8 ms, worst frame 133 ms). Mage and Refreshment Shares were unavailable on the reviewed character. Actual protected/gameplay behavior is still unverified by these fixture poses.

The screenshot review found bottom action clipping in the glow editor, generic category-default question-mark art, a truncated Healer mana-value button, and a stale Healer preview selection after exact-setting navigation. Targeted corrections shortened the editor to fit the existing viewport, use the registered glow icon for category defaults, shorten the selector label, and synchronize the preview cue when search focuses a mapped setting. Changed Lua syntax passed. Revision `35665a7588b4` was deployed locally; the ZIP remains evidence of the preceding candidate. These last visual corrections require a brief native check and were not fabricated into the ZIP. No broad regression run or release.

### Native text rendering reliability follow-up

The owner's post-review Home screenshot showed missing static headings, title-bar text, profile name and button labels although other text using the same assigned fonts rendered. Closing and reopening Settings did not restore them. The shared theme context now re-submits visible nonempty FontStrings once after the Settings window opens, changes routes or refits its scale, preserving assigned font, text, color and geometry. The pending callback is cancelled on hide, and EditBoxes and hidden regions are excluded. Test Lab records the reflow count and invalid text measurements. Focused syntax and visible/hidden/editable-region checks passed. Revision `a5019e1fa53e` was deployed and the owner confirmed all missing Home labels were restored after `/reload`. The client-internal cause remains unproven; follow up if missing table or other text regions recur.

## Combat targeted refinements and Inventory & Economy batch

The owner reviewed the prior combat evidence. The already-deployed glow footer sizing/category icon and Healer exact-search preview cue were retained. Shared `U.PreviewToolbar` now uses authored playback/replay glyphs and compact context actions. Healer Watch and Return the Favor use direct preview selection with a dropdown alternative; Echoes uses isolated scenario controls, actual Dawnweaver slot art and spell artwork. Safe inactive combat configuration is allowed for saved proxies while preserving explicit dependencies, profile availability, combat guards, secure actions and live selection/placement. Contextual reset rows retain existing confirmations; Action Bar Glows adds per-field inheritance feedback and scoped reset confirmation. Common combat tab ordering, directory cards and Execute Range target/nameplate examples are updated. Mage/Refreshment Shares and other conditional features remain outstanding native verification whenever the provider is unavailable; the prior Mage-unavailable run does not qualify them.

Inventory & Economy registry includes Magic Inventory, Junk marking, Loot rolls, Workshop, Auction House and Restock, plus Loot Rules and Restock Items subordinate routes. `center/EconomyMagic.lua` uses the existing flat inventory rule predicates, controller transactions, item picker and priority model. It adds a scrollable priority shelf, template/draft editor, test, destinations, local protections, guild reserved slot arrangement and sharing access. The controller has no nested Boolean tree for transfer criteria, so the workspace preserves its existing ALL/ANY filter semantics. Specialized live guild preparation and execution remain in the existing guild tools; actual execution is never part of automated capture. `center/EconomyRules.lua` uses the original JunkSession and LootRolls models with shared nested rule controls, priority drag, actual sample tests, explicit junk drafts and the existing immediately-saved loot rules. Loot nested moves are atomic and reject invalid cycles/depth. `center/EconomySupport.lua` provides actual Workshop tooltip draft editing, price/market/planning preferences, Auction House settings only, and Restock item selection/quantities/priorities.

The existing Settings registry and scope/protection controllers remain authoritative. Native screenshots use isolated samples and read-only inspection with actual client provider availability. The consolidated command is `/tuilab migration capture economysettings` after `/reload` with Settings closed and outside combat; wait, `/reload`, then `python3 tools/package_design_review.py --originals`. No full CI or simulator suite. Physical 1080p, controlled real pointer/gameplay checks and conditional Mage/provider coverage remain pending. Owner approval is required before integration or release.

Candidate `977954757c4f` has been deployed. Lua 5.1 syntax checks passed for 28 affected Lua files and changed Python scripts parsed. Declaration-only inspection with the actual conditional Workshop and Loot descriptor providers loaded mapped all actionable combat/economy setting rows, including Loot Rolls 35, Loot Rules 4, Junk marking 7, Workshop 34, Restock family 16 and Auction 6. Magic Inventory and glow spell collections use their dedicated models. Focused loot-controller reorder and nested move checks, Magic Inventory draft/fixture isolation and pooled rendering checks, and Workshop tooltip draft independence/explicit save checks passed. Magic's 64-rule shelf uses one scroll and absolute priority arrows; cross-viewport edge auto-scroll is not yet supported by the existing shared drag component. New native evidence and actual character-specific/protected interactions remain pending.

### Combined native review checkpoint

The owner completed the `economysettings` capture for deployed revision `977954757c4f` (implementation checkpoint `f060bad3`). The latest-only original-resolution archive is `test-output/design-system/TwichUI-v2.5-economysettings-native-review-20261221-190525-cf37704f3c7c-focused.zip`. All 36 requested screenshots were collected and all 37 diagnostic cases passed. No new TwichUI BugGrabber errors, blocked actions or settling timeouts were reported. Actual resolution was 3440×1440 at effective scale 0.64; the compact Restock pose simulates the available 1080p canvas. The run recorded 73 Lab callback overruns, a 62 ms worst slice and a 161 ms worst frame. These are capture measurements, not isolated production performance measurements.

Visual inspection of all 36 poses confirms populated combat and economy directories, the compact Healer toolbar and scenario menu, correct mana-bar selection on exact search navigation, inherited glow controls, Echoes artwork, Execute Range examples, integrated transfer/junk/loot editors, restock item picker, Workshop tooltip designer and Auction settings. Remaining visual issues to consider in owner review include the literal `nil` displayed in several rule/item selectors, some clipped rule/action labels, a drag specimen extending past the junk editor edge and generic question-mark condition-library thumbnails. The evidence includes noncommitting drag poses and sample gameplay previews; it does not establish manual drag/drop, actual secure gameplay or physical 1920×1080 behavior. Mage/Refreshment Shares were unavailable on this character. No additional redesign or release was performed during evidence collection.

## Economy refinement and Adventure workspace batch

This candidate follows the owner-reviewed 36-pose economy evidence. It preserves the Foresight and combat architecture while using the same selectable rule shelf, nested condition editor, semantic icons, drag feedback and contextual controls across inventory rule workspaces. Magic Inventory retains flat filter semantics, explicit drafts, destination/protection configuration and guild slot editing, with a compact quality selector and expanded guild canvas. Junk rules have nested condition manipulation and a draft transaction; the original matcher treats saved rules as independent alternatives, so the shelf does not introduce a fictitious saved priority. Loot rule priority is meaningful and remains reorderable; individual rule edits retain immediate-save behavior. The Loot Rolls Victory tab uses an isolated resolved visual sample, with the existing explicit replay action available. Vendor supply rows now show carried, shortage and target columns in a scrollable priority list, with the existing class suggestions, bag/link picker and validated purchasing safeguards. Workshop keeps its actual tooltip drag editor and places market information in compact diagnostics with contextual help; Auction configuration combines its two toggles and informational rows in one destination. The shared dropdown handles missing selections with a friendly label, and shared drag feedback is screen-clamped and rejects off-viewport targets.

Adventure Center now groups Overview, Group Finder, Recruitment and Tank Assist. Existing tracker controls, atlas artwork, Tank Assist map preferences and existing map/journal route editor remain available. The Dungeon Tracker editor retains direct manipulation, preview hit targets, explicit row/alignment destinations, history, sample states and precision controls. Journey Chronicle, Navigation, Pins & Pings and Fishing use task-specific tabs with private sample previews; NPC, guild location and RestedXP configuration remain in the grouped Adventure directory. Specialized existing live tools and compatibility access remain available. No gameplay scope or SavedVariables schema changes are introduced.

For native review, close Settings and run `/tuilab migration capture adventuresettings` outside combat after `/reload`. Wait until Migration capture ended, `/reload` again, then run `python3 tools/package_design_review.py --originals` from the checkout. The selection includes corrected economy rules, isolated priority/condition drag and selector states, Workshop tooltip modes and diagnostics, Adventure pages and tracker drag/appearance, exact search and simulated compact views. The collector pairs only the newest run. Native screenshots and manual pointer/gameplay verification are pending until the owner runs the capture; physical 1080p and conditional providers are recorded separately.

Candidate `27165cc29353` passed changed Lua 5.1 and Python syntax and diff checks. Bounded JunkSession and Loot Rules engine checks passed. Adventure declaration mapping covered 30 Adventure actions (including 11 Tank Assist), 19 Tracker appearance, 14 Chronicle, 38 Chronicle appearance, 63 Fishing, 20 Pins, 17 Pings, 36 Pins appearance, 19 Navigation and 30 Navigation appearance actions, with zero unmapped in those declarations. Native client rendering and functional interaction remain pending.

## Canvas adoption checkpoint

Marker Bar, Camping Bar, Sleeping Bag Bar, Notification appearance, Food and Drink, Fishing HUD (new route
`fishingHud`) and Navigation appearance use `S.VisualEditor` (see shared-api.md). Only syntax and cloud load probes
ran; none is verified in the client. The vendor restocking blank page (seen only when the capture opens it) has a
repair in `center/CombatWorkspace.lua` that is not confirmed: the next capture's `.anchor.*`, `.valid.*` and
`.page.repair` facts decide it.

