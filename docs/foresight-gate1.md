# V2.5 Experience Reset — Gate 1, Foresight

This development candidate is confined to Reminders (working display name Foresight), its known-ammunition route, and the navigation needed to reach it. The owner rejected the earlier 35-pose native evidence package `5624ebfdcd4d`. The PNG reference boards in the Experience Reset package are the composition target. Other workspace designs remain at their existing checkpoint.

## Configuration coverage

| Existing capability | Foresight destination and authority |
| --- | --- |
| Module enable, saved reminders, enabled/disabled rules, names, duplicate and delete | Persistent searchable, scrollable shelf, independent enable controls and context menu. Existing Reminders controller, destructive confirmation and profile-generation guards. |
| All supported templates and custom rules | In-workspace template gallery from `RM.TEMPLATES`; no saved rule or ID allocated before explicit valid save. |
| Equipment, enchant, buff, player, spell, supplies, ammunition, talent and other existing condition providers | Searchable typed library from the Reminders registry and presentation metadata. Full ALL/ANY group tree, condition fields, negation where supported, direct drag, contextual edit, alternate moves and remove/duplicate. |
| Scope | Appearance / Character scope, with current-character add/remove, existing character list, all/selected-character modes and class restriction. |
| Pictures, bundled and item icons, text, size, proportions, font, outline, color, background, opacity | Appearance; approved media, color and artwork pickers and genuine reminder renderer. No additional texture or artwork introduced. |
| Fade, pulse, delay, minimum show duration, sound and spell-button glow | Appearance / Feedback, Motion & timing and Action button glow, including isolated glow sample and sound audition. |
| Placement presets, custom offsets and frame layer | Appearance / Placement; actual-renderer temporary on-screen sample with Finish/Cancel, positions staged in the rule draft. |
| Real decision inspection and synthetic scenarios | Persistent inspector uses the existing evaluator. Synthetic inputs and actual saved reminder observations have separate labels. Sample evaluation ignores the module switch and player scope, matching existing simulator semantics. |
| Individual reminder sharing | Contextual share review of saved rule, actual player/group/guild transport through ReminderShare, status and existing recipient consent/import UI. Character assignments excluded by the existing protocol. Known-ammunition configuration remains shareable through the existing configuration-sharing workflow. |
| Known ammunition | Direct subordinate route with existing client-known illustrated item picker, bag drop, arrow/bullet classification and remove. Retains the existing client-known item search boundary. |
| Profile and saved data | Existing controller and schema. Full draft transaction validates on save, preserves untouched extension fields, rejects stale profile/record edits, and keeps bounded undo/redo. Legacy rule-only transaction remains available to the compatibility renderer. No review fixture can save. |

The compatibility renderer stays accessible through the existing explicit legacy settings command, outside ordinary Foresight navigation. Only Foresight and known ammunition are grouped into the new Alerts & Reminders destination at this gate; the existing Notifications and Hazard Alerts destinations are preserved for later navigation review. Explore tiles go directly to actual feature routes. Search resolves Foresight, Reminders and exact contextual appearance destinations without creating new persisted setting identifiers.

## Native review

`/tuilab migration capture foresight` requests up to 14 targeted native poses, including the populated isolated shelf, nested condition tree, chooser and local draft, library, synthetic drag target, contextual edit, appearance and artwork picker, matching/nonmatching scenarios, share review, known ammunition, exact sound search, dirty resolution and an explicitly simulated 1920×1080 available canvas. The actual physical resolution and effective scale remain independently recorded. The Lab compares saved reminder revision/count and profile generation before and after each pose. No transfer or real rule commit is used for review. Pointer-driven interaction, actual physical 1080p, placement finish/cancel and real two-client delivery require native owner/client evidence. The existing collector packages acknowledged latest-run native originals and diagnostics.

## Remaining acceptance checks

- Visual composition, density, real fonts, preview and overlay layering, responsive canvas and actual drag/drop must be reviewed in Forever before approval.
- Verify actual create/save/discard and reopening, invalid/unknown condition repair, nested moves with undo/redo, appearance selection and on-screen placement on a safe disposable reminder. The temporary preview does not activate live action-bar glows.
- Existing protocol still delivers recipient consent via the established incoming-offer UI; common universal sharing remains a later scope.
- Unknown item names outside the client-known collection and unknown conditional observations retain existing reference/unknown-state behavior.
- The shipped Foresight display name remains subject to owner approval. No other feature migration, release, tag or merge is authorized by this gate.

Focused loading and direct isolated controller checks covered route aliases, exact setting lookup, nested scenario match/nonmatch, undo/redo, fixture save refusal and unchanged saved collection/generation. Controller implementation additionally checked cancellation, valid commit, capacity and stale-edit protection in disposable in-memory data. Lua parsing and packaging-script parsing passed. Native evidence for this candidate is pending the owner-started run; no full simulator, Lua regression suite or CI was invoked.

## Gate 1 refinement after native review 2229bd35be92

The reviewed run captured 14/14 poses at native 3440×1440, effective UI scale 0.64, with 15/15 passing cases and zero new reported Lua errors, blocked actions or settling timeouts. The compact pose used a simulated available canvas. Fourteen Lab callback overruns remain a diagnostic observation. Visual approval is still pending.

This refinement retains the master-detail Foresight workspace and its draft controller. It introduces shared quiet collection cards, legible nested groups and drag feedback, a subdued and selectable appearance preview, separate scenario outcomes with per-group and per-condition results, template-specific previews, compact appearance controls, and a canonical viewport-aware artwork picker. Known Ammunition now opens within the same workspace and returns to the retained reminder draft. The Settings title bar uses shared position persistence and clamping. Character labels are formatted for display only; internal identities remain intact. Home illustrated cards use a reusable theme-colored gradient.

The focused capture plan covers the revised rule tree and drag specimen, template chooser/draft, condition library and editor, appearance selection, artwork picker, scenario failure, ammunition and its item picker with a draft-preserving round trip, exact sound search, Home gradient and simulated compact canvas. Run `/reload`, `/tuilab migration capture foresight`, wait for completion, then `/reload` to save the evidence. From the repository run `python3 tools/package_design_review.py --originals`. A new native run is required for this candidate. Actual pointer dragging and placement, title-bar movement across reload, and physical 1920×1080 remain owner/client checks. Automated drag and scenario poses are fixtures, not proof of real gameplay or pointer interaction.

## Refinement after native review 866c4505c712

The reviewed package has 14/14 native captures and 15/15 passing cases. The owner confirmed pointer-driven condition dragging, preview editing and scope formatting. Settings window dragging remained unsuccessful. The title hit frame now sits above the mouse-enabled shell, with search, back and close controls above it; actual movement deltas are recorded by the focused capture without moving the window programmatically. The shared profile-scoped position storage remains in use.

The shared API now includes five distinct alpha-masked status glyphs, compact segmented choices, insertion actions, overflow triggers and illustrated choice tiles. Foresight uses semantic icons for actual evaluator outcomes with concise labels. The template chooser has a neutral pre-configuration state. The appearance sample and scenario results remain independent. Ammunition item names and icons update on client item-data events while visible, with neutral placeholders while unresolved. Home now uses lighter recent rows and consistent navigation geometry. The existing native capture includes ALL/ANY label clipping checks and records real owner title-drag deltas if performed before the run. See `docs/design-system/shared-api.md` for the status API.

Use `/reload`, open Settings, physically drag its title bar, close and reopen it, and then run `/tuilab migration capture foresight` in the same session. Wait for completion, `/reload` again, and verify the position. Package with `python3 tools/package_design_review.py --originals`. The preceding evidence is actual ultrawide and simulated 1080p canvas evidence; the new refinement requires fresh native review and physical 1080p remains pending. No broad tests, migration or release.

## Final targeted refinement — December 21, 2026

The latest prior native review (`4657178cc283`) captured all 14 poses and passed all 15 cases, including ALL/ANY clipping checks. The report contained no owner title-drag delta. The final pass replaces the scenario result column with vertically centered semantic artwork and full-width condition labels with observed-result tooltips. Simulated results describe condition matches explicitly, while the current-player saved-rule mode retains actual status wording. Anonymous groups describe their ALL/ANY logic; an existing explicit name is displayed when present. Home consolidates access to the classic interface under General settings & help while retaining exact setting search and the compatibility command. See [the development handoff](settings-center-handoff.md) for authoritative references and remaining work.
