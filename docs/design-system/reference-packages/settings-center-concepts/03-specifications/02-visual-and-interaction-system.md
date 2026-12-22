# Visual and interaction system

## Quiet Forged is authoritative
The canonical style engine from V2.4 (not a mockup's generated colors) is the source of truth: restrained charcoal/slate surfaces, subdued brass perimeter, readable ivory type, muted blue selection, semantic colors, subtle texture and motion, consistent corner and border treatment. Keep existing font families/typography hierarchy, asset borders, palette, art and audio. Avoid cyan neon, repeated decorative bands/boxes, web styling, huge cards, gradients that impair contrast or ornamental badges. Keep 1080p usable and ultrawide efficient.

The boards show composition and information architecture. Use their proportions as guidance, not exact pixel measurements. Respect existing UI scale and user configuration. Determine layout from available physical dimensions, use canonical responsive/density tokens, fit long localized names and avoid truncation. Reserve space before adding scroll; visually distinguish scrollable areas. No empty wide gap between field labels and controls. Favor one/two compact columns, grouped labels, contextual inspector and meaningful preview.

## Visual communication
- Feature art helps recognition; use concise labels, state icons and semantic text when needed. Don't rely solely on color.
- Hide secondary explanation in helpful accessible hover/focus tooltips. Keep high-risk consequences, actual status, compatibility constraints and confirmation details plainly visible.
- Keep selected/hover/pressed/focused/disabled/error distinct with canonical shared art, not raw rectangles.
- Use existing surface components, overlays, rounded fill clipping, sort arrows, scrollbars, ornaments, action buttons, focus art, loading indicator and tooltip depth. Avoid duplicate local renderers.
- Render font preview in its own font; preview texture with representative bar fill; sound sample and audition without committing; color picker palette/favorites/recents, RGBA/hex, draggable, reversible preview/apply/cancel. Honor favorites and actual persisted settings; reuse existing selectors rather than create alternate variants.
- Reuse the existing audio service with player preferences, rate limits and reduced-motion preference. Do not play per-frame or repeated selection sounds; quiet meaningful feedback only.

## Universal Search
Fast global entry with predictable keyboard/escape behavior and optional discoverable keyboard shortcut when compatible/non-conflicting. Suggestions when empty, then a floating panel with direct results and optional expanded results page. Features/modules first, then matched individual settings, then low-confidence Related/Also mentioned collapsed or visually secondary. Strong exact setting matches must remain easy to access; don't bury them behind unrelated features.
- Use icons, names, breadcrumbs and concise context/current value where safe; highlight matching words; provide selected result feedback and optional contextual preview.
- Rank exact/prefix names, aliases and token matches above secondary description matches. Typo tolerance is bounded and opt-in; punctuation/case normalization. Example: "porta" must prioritize actual portrait-related matches, not "important"; "HP", "PoM", "cooldown timeline", "move bars", "enemy plates", "aura bars" should route to implemented relevant targets.
- Index only actual accessible features; gated prerequisites may be signposted without changing them. Use stable destination IDs and shared registry; do not scan/render all pages on every keystroke.
- Open exact setting, activate section, scroll and show brief highlight; preserve current unsaved draft or confirm leaving. Search is read/navigation, never an implicit mutation. Avoid leaking private data in evidence.

## Release discovery
Versioned manifest of real release changes, stable discovery IDs, title/icon/link/importance and optional preview. "New" and "Updated" visually distinct; small muted brass dot or short chip. Parent category indicates unread descendants, not a duplicate nav entry. Visiting relevant destination/section clears corresponding item; parent clears once its children are viewed. Persist bounded seen-state at account scope by default (verify repo conventions and document; no profile reset). Allow Mark all as seen. Major upgrade may show What's New once when safely out of combat; dismissible and accessible thereafter. Never repeatedly nag on reload or character switch. Minor fixes belong in collapsed notes. No fake entries or example dates/releases in production. Keep preview durations short and opt-in.

## Interactive and instructional previews
Three distinct modes:
1. discovery: short optional "what it does" animation, from shared rendered feature components if feasible;
2. live configuration: faithful appearance using the user's actual draft/style and isolated representative readings;
3. scenario: deterministic synthetic events for motion and state.
Click element -> select target setting -> expand relevant section, scroll, briefly highlight; setting selection highlights preview element. Hover shows editable region using subdued states. Keyboard or dropdown alternative. Fit/actual size/zoom, background choices where useful, pause/play/repeat when applicable; dock/detach/move/collapse automatically constrained to physical screen. At constrained resolutions use inline/overlay view that doesn't cover necessary controls. Default previews should be useful, not oversized blank panels; avoid scaling artifacts. Show labels if data are synthetic.

Use sanctioned sample providers. Do not touch gameplay stats, real transactions, profiles, or protected live APIs in preview mode. Need not install Test Lab in normal player package; production lightweight sample provider is separate from developer automation/replay. Start/cancel timers on show/hide; release listeners, animation and frames; respect reduced motion. Never constantly run previews across the entire directory.

## Presets and onboarding (foundation now, full UX later)
Composable types: full UI preset, profile, role recommendation, layout preset, visual theme, feature preset, individual rule. Role/visual/layout choices can be combined, independently changed and previewed; never overwrite unrelated configuration. Use explicit scoped diffs, validate before applying, recoverable commit and undo/recovery. Baseline preserve existing profile protections. A future Setup Assistant asks only relevant questions: role, implemented modules, layout, theme, preferences such as list/icon bags; illustrated choices with real preview. Skip/back/re-enter. Only offer available modules, supported preset choices and compatible providers. The examples Healer/Compact/Quiet Forged/Modern are concepts, not entitlement or promise. Existing working presets and configuration should be accessible now. Full preset engine, guided UI and true Layout Studio are later milestones; no hollow placeholder buttons.

## Interface ownership and sharing (see architecture)
Master suspend and provider selection must prioritize clarity and safety, not merely visual fidelity. User consent, safe changes, correct state, concise status and recovery. A common Sharing action should be callable from each valid exportable object. Scope, sender/recipient, preview, accept/decline, progress and success/failure are mandatory when applicable. No unrequested automatic imports.
