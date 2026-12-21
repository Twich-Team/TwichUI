# TwichUI V2.5 · Settings Experience Reset
**Design handoff | 2026-12-21 | candidate, not owner-approved**

This is the replacement UX direction for the V2.5 Settings Center presentation. It is intentionally NOT a new feature migration sweep. Keep the V2.4 Quiet Forged style engine and the useful V2.5 registration, routing, search, data adapters, preview/collection/media infrastructure, profile safety and native capture tooling. Verify their actual implementations locally before reuse.

## Read in order
1. guide/01-Information-Architecture.md — canonical placement and shortcuts
2. guide/02-Visual-Contract.md — dimensions, hierarchy, responsive behavior and reusable surfaces
3. guide/03-Foresight-Interaction-Contract.md — the reference workspace to implement FIRST
4. guide/04-Reference-Workspaces.md — Healer Watch, Dungeon Tracker, Profiles & Sharing (future gates)
5. guide/05-Acceptance-and-Evidence.md — rejection criteria and minimal evidence
6. CODEX-PROMPT.md — paste into the existing Codex session, with this directory.

Open prototype/index.html in a desktop browser at 1440×900 or larger (supported design baseline 1080p screen). The hash routes are visual design poses, not a playable or production application. #home, #foresight, #library, #new, #appearance, #shareRule, #healer, #tracker, #profiles, #sharing, #search. The eleven PNGs in reference/ are the primary visual composition references. The optional HTML/CSS demo was syntax-checked but not browser-rendered in this environment. The page contains sample profiles, rules, representative icons, previews and static states; it does not modify or communicate with the game. Not all controls are functional in the prototype. The HTML/CSS is a precise layout reference, not technology for the addon.

**Scope of first run:** navigation access for Foresight and the complete integrated Foresight workspace only. No changes to unrelated feature pages. Other reference layouts are direction for later, not authority to implement all at once. No merge, release, broad testing, profile migration or SavedVariables replacement.

## Reference boards

- 01 Home and 11 Search: navigation and discovery direction (later gates).
- 02–06 Foresight: condition editor, condition library, template creation, appearance and contextual sharing (Gate 1).
- 07 Healer Watch, 08 Dungeon Tracker, 09 Profiles, 10 Sharing: future workspace archetypes.

The sidebar uses concise labels (Combat, Alerts, Inventory); the architecture uses the full category names.

## Provenance
- Existing V2.4 design system fonts, textures and previously supplied V2.5 illustrated assets reused from the owner's prior handoff. Identical source art; do not introduce a parallel asset set in the addon.
- Current native review: 5624ebfdcd4d; 35/35 captures at 3440×1440, UI scale 0.64; native isolated review poses, no evidence of actual input or gameplay acceptance. 36/36 runner cases; no new reported errors. Not proof of full functional parity.
- Mockup controls and artwork are visual stand-ins for supported capabilities. Resolve actual feature icons, templates, fields/values and player settings from local registry/controllers. No new rule types, preview state or capabilities may be fabricated to match a design pose.
- Foresight is the proposed Reminders display name; preserve IDs, data/profile/schema and slash/old route aliases. Confirm owner wishes to ship this display name before final cutover.
