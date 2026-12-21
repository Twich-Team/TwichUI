# V2.5 Settings Center representative review

The previous Settings Center is preserved at local checkpoint `44c81283`. The new presentation lives under `TwichUI_Settings/center/`. SettingsKit remains responsible for setting identity and authoritative getters/setters. The existing profile controller, recovery guide, sharing services, discovery state, search index, media, feature controllers and Quiet Forged factories remain in use.

## Representative gate

| Concept board | Native route and poses | Configuration authority and scope |
| --- | --- | --- |
| 01 Home and discovery | Home, selected Explore card, Combat directory | Existing feature catalog, account discovery and character quick-access records |
| 03 Search and What's New | Home with search overlay, actual 2.5 release entries | Existing search index and release manifest; exact setting navigation uses stable row IDs |
| 02 Module workspaces | Healer Watch overview, flask inspector, critical mana | Healer Watch setters and actual isolated display renderer, existing presets |
| 04 Presets | Food and Drink layout tiles and selected Food/Drink button | Existing module switches and consumable preferences; isolated nonsecure button renderer |
| 02 and 04 Complex workspace | Adventure overview, Dungeon Tracker collection, selected portraits, completed run sample | TrackerLayout and Store, canonical layout preview renderer, existing presets and element operations |
| 05 Sharing and ownership | Profiles management, recovery snapshots | Profiles and recovery services, explicit existing confirmation and sharing entry points; aliases for capture |
| 04 Theme | Global appearance, palette, open color picker, open font browser | Profile-scoped DesignAppearance API, canonical selector and color picker; isolated preview |

Navigation routes for all other features remain available from the category directories and exact-setting search. Unrepresented controls, specialized editors and advanced profile operations use the prior interface. The previous settings window can be opened directly with `/tui legacysettings`. This is a deliberate temporary presentation fallback. No settings have been removed from the registry, and the remaining feature UX and full parity are subject to the next approved batch. The existing inventory is in `docs/settings-experience-coverage.md` and `docs/settings-capabilities.md`.

## Reference adaptations

The new shell uses restrained Quiet Forged tones and actual supported product categories. It uses immediate configuration where existing setters already apply immediately. Profile operations retain explicit confirmation. Full UI presets, a replacement ownership manager, speculative Action Bars/Unit Frames modules and Layout Studio are future roadmap capabilities; the existing supported Layout Setup action is prominent. Discovery uses existing artwork and actual feature descriptions. The new representative pages are distinct layouts with native preview adapters; additional detail and established specialized control paths remain available from the fallback while visual approval is pending.

## Native evidence

After local deployment, reload outside combat, close Settings, then run `/tuilab migration capture settingsclean`. Wait for completion and reload to save the report. Run `python3 tools/package_design_review.py --originals` from the repository to collect the latest acknowledged native captures and original-resolution evidence. The 26 refinement poses include search and exact-setting navigation, opened texture, font, color and sound selectors, aliased owner profile labels, isolated synthetic recovery rows, and feature previews. The Lab records native screen dimensions, effective scale, source revision, capture timing, layout/font/texture observations, and errors. Capture stops on obstructing errors; incomplete poses are reported. Review the actual 3440×1440 and 1920×1080 client runs separately where the owner can physically select each resolution. The initial clean-sheet evidence was reviewed at 3440×1440, UI scale 0.64. The refined native screenshots and physical 1920×1080 evidence remain pending the owner-started capture. No automated gameplay or profile mutations are used by the pose sequence.

## Next batch after approval

Rebuild Combat and Adventure collections and editors (including Reminders and Fishing), Inventory & Economy (including Magic Inventory and Workshop), Interface, Quality of Life, and System in coordinated groups. Expand parity, contextual interaction and sharing presentation, then perform formal test maintenance and release qualification. Retire the previous presentation only after full coverage and approval.

## Focused visual refinement

The baseline package `TwichUI-v2.5-settingsclean-native-review-20261221-114606-4620abf875c4-focused.zip` contained all 18 acknowledged native poses. Its diagnostics recorded 19 passing cases, zero errors, zero blocked TwichUI actions and zero new TwichUI BugGrabber errors. These results establish native evidence for the preceding build. They do not qualify the current changes.

| Reference / baseline poses | Observations and implemented refinements |
| --- | --- |
| Boards 01 and 03, poses 01–05 | The 1210×792 window occupied about 1452×950 physical pixels, the economy label truncated, editorial cards and directory tiles lacked a clear edge, and search details were sparse. The candidate uses 1460×880 logical dimensions, a 270-wide primary sidebar, contextual back navigation, contained card rims, composed art, isolated selected-feature previews and quick choices. Search now labels prior-interface dependencies explicitly and retains the new workspace when an exact setting has no native control. The directory reuses a single card per feature and lazily creates selected details. |
| Boards 02 and 04, poses 06–10 | Healer and Food samples were small, selection was difficult to read and texture/color values clipped. Expanded independent examples and visual presets, shared focus artwork, wider/stacked media controls and distinct feature/element enablement address those observations. The Healer status-bar browser uses actual existing media IDs and resolver paths. |
| Board 02, poses 11–13 | The tracker canvas was dominated by empty space around a tiny single-row sample, presets were text-only and inspector grouping was subdued. The refined canvas supports actual, fit and detail zoom, selected elements, actual tracker-rendered preset miniatures, organized inspector and direct overview/appearance routes. |
| Board 05, poses 14–15 | Profile pagination collided with the recovery heading and the empty pane offered little guidance. The candidate uses compact profile/snapshot tables, clear selected profile actions and an empty-state explanation. A separate developer-only visual pose substitutes explicitly labelled synthetic snapshot rows in presentation memory. It disables restore and is cleared on hide. The real owner snapshot pose remains read-only. |
| Board 04, poses 16–18 | Theme palette values clipped and the representative preview lacked enough common states. The candidate expands the canonical color trigger width, uses RGB palette values, includes representative shared interface controls, font samples and actual sound audition. |

The previous interface still provides unreconstructed feature workspaces, advanced Healer/Food controls, full tracker drag/order/host mode and recruitment configuration, additional profile operations (reset/delete/default assignment), and the existing detailed sound/sharing editors. Profile rename and recovery dialogs reuse the existing profile management callbacks in the prior host, and copy uses the existing confirmed setting action. The new presentation does not alter stored profile schemas or recovery protections. The owner can open the previous settings directly using `/tui legacysettings`.

The refinement was checked by Lua syntax parsing and local deployment verification only. Actual interactions, media rendering and the new exact-setting search route are covered by the new owner-started review; native appearance and physical 1080p remain to be observed. No simulator, regression suite or CI sweep was run during the visual iteration.

## Coordinated expansion checkpoint

The refined baseline evidence (`TwichUI-v2.5-settingsclean-native-review-20261221-121117-4fc5f69cbea0-focused.zip`) contains 25 of 26 requested poses, with one failed diagnostic for the exact-setting route, zero new TwichUI errors, zero blocked actions and zero settling timeouts. It was captured at actual 3440×1440 and UI scale 0.64. The declaration-level search index resolves `Mana bar texture` to `healerWatchBarTexture` in `healerWatch`; the candidate forces synchronous population of the search result before activating it, and the Lab checks visible focused-control navigation. Native re-verification remains pending.

The new presentation now registers all 70 source route keys. The shared workspace builder uses explicitly chosen task groups, preview adapters, native collection editors, and a detailed-settings disclosure for remaining registered controls. Feature headers remain visible when content scrolls. Shared texture, font and sound browsers consume the actual current choice IDs through the existing media providers, including border previews from the established border renderer. Selection and precision controls use shared components. Dedicated previews remain isolated from real gameplay state. The [coverage matrix](settings-experience-coverage.md) documents scope, setting declarations, direct-manipulation changes, and explicit remaining previous-interface dependencies. The prior Settings Center stays reachable through `/tui legacysettings` until final parity and visual approval.

The consolidated native plan enumerates every available registered feature route and adds targeted search, overlay, selected preview and drag poses, capped at 99 captures per run to fit the existing collector. The tracker and transfer list poses compare the saved layout/priority signature across their transient drag state; no capture drag commits. Real pointer drops, undo/redo and rule editing require manual native interaction verification. Missing collections and unavailable controls remain explicit pending poses. Run `/tuilab migration capture settingsclean` after deployment, reload on completion, and package with `python3 tools/package_design_review.py --originals`. Do not conflate this candidate with the previous native evidence or simulate physical 1080p.

Lightweight direct loading resolved 65 available route registrations in the existing metadata fixture and 54 independently declared new workspace specifications; the other routes are conditional providers. The search reproduction returned the exact mana-bar setting first with score 120. Media adapter declaration checks found no errors. This is loading and direct reproduction evidence only. Lua syntax and deployment checks are separate. No full regression, simulator or CI suites were run. Final visual and functional approval is pending.

## Premium editor review

After the local development deployment, close Settings and error windows and `/reload` outside combat. Run `/tuilab migration capture settingseditors` and let it finish, then `/reload` once more to persist the latest report. Package the results using `python3 tools/package_design_review.py --originals` from the repository. The focused plan contains up to 35 poses depending on available providers, and reuses the standard latest-run capture pairing, diagnostics and contact sheets. `settingsclean` remains available for the complete catalog.

The native screenshots show the actual client. Automated drag poses are isolated visual-state samples and do not verify pointer-driven manipulation or commit gameplay actions. The prior run's incomplete Chat Cleaning pose and capacity-limited report have been addressed in the candidate; the new native capture remains pending. Current editor and parity details are in [the coverage matrix](settings-experience-coverage.md#premium-editor-checkpoint--v25-development).
