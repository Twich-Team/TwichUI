# TwichUI Design Studio — first, isolated deliverable

## Purpose

Rich must be able to assess the real art, fonts, components, visual states, scaling and motion in WoW Forever before existing feature frames are migrated. Design Studio is a **developer-only component tester** using the actual shared production factories, token system, layout adapter, fonts and runtime assets. It is not a separate showcase skin with look-alike widgets and it must not be a static web page.

## Entry, lifecycle and isolation

Expose through an existing developer utilities flag/menu or a dedicated dev-only slash command such as `/tui dev design` (confirm existing command conventions). Absent from normal navigation by default. Loading the addon must not create the gallery's entire tree or start any live preview loops; create lazily on first open, reuse frames on subsequent opens, release or stop all update subscriptions/timers/animations when closed. The gallery can read current theme/profile defaults; all modifications write an isolated scratch theme override only, never production profile settings or actual feature state without an explicit, reviewed later workflow.

Preview state is reversible: Reset Page, Reset All, Restore Canonical, copy/export current scratch delta, compare approved baseline vs candidate. Export a schema-versioned deterministic delta (token paths and values, including preset ID); no automatic global commit. No need for a backend/network. Respect escape/close conventions, keyboard navigation and safe combat position; if canvas change involves protection, defer safely and give clear feedback.

## Pages

1. **Foundations** — actual color swatches with hex and token names, typography hierarchy and file names, source text and numbers, spacing rhythm, materials with native rendering (1×, 2× and tiled); show separate surface opacity on bright/dark/busy preview backdrops.
2. **Containers** — window with eight-piece frame and adjustable logical sizes; optional internal divider, panel, scrolling content, close action, simulated tooltip and popover; compare compact/large widths.
3. **Controls** — buttons, tabs, nav row, text input, dropdown, toggle, checkbox, slider; interactive enabled through hover, pressed, selected, disabled, focus, validation/error and keyboard states; labels and actual binding to a mock state. Each must call the same reusable factories as future consumers.
4. **Data Display** — Auction House-style table with real-looking but clearly synthetic sample data, numeric alignment, quality colors, sorting, search/filter interactions, selected rows, empty state, loading/error/long-label handling, scrollbar, multiple density settings.
5. **Gameplay Samples** — passive simulated icon socket, cooldown visual sample, status bars for health/mana/resource tint, unit label, class-specific magic accent, compact buffs. No live protected action or secret-data dependency; actual gameplay integrations later.
6. **Motion** — manually trigger transitions and compare durations, interrupt rapidly, toggle reduced motion, check lifecycle on hide; demonstrate no delayed action and no loops remaining after close.
7. **Layout Lab** — viewport presets and custom width/height/effective scale, show actual logical content bounds, responsive windows/scroll behavior, anchor diagram and portable mock cluster, compare same profile across 1080p, 1440p and representative ultrawide at same visual scale; preview aids reasoning, not replacement for actual native resolution changes.
8. **Diagnostics** — actual build/branch identifier where available, texture/font load success, missing paths, current effective scale and screen bounds, live count of gallery frames/visible animations, optional instrumented timings and validation warnings (supported APIs only). Report observed values, not fabricated measurements.

## Feedback workflow

- Begin with provided palette/geometry/motion defaults, display exact semantic token values.
- Gallery may expose token tuning for color, material, opacity, spacing, type role/size and timing. Use safe ranges, no arbitrary script evaluation. Use the shared factory to apply scratch overrides, so feedback changes are representative.
- Each state is inspectable in situ without changing another feature. Add bright/dark/busy background samples. Include alternate text sample lengths and a clear selected/disabled/focus state with more than color alone.
- Provide an easy way for Rich to reproduce an issue: page, component, preset, effective scale, resolution, candidate delta, screenshot. Store or copy the delta only on explicit action; allow owner feedback to be applied through source-controlled registry after review.
- Closed gallery must have no recurring updates or changes to production profile. Confirm with state introspection and before/after native observation.
- Keep the gallery after the launch as a durable regression tool, gated by dev mode; every new shared component should eventually have a gallery specimen.

## Approval deliverable

Provide a branch/build and brief in-game test guide: open command, where to preview textures/font/controls, layout lab and how to export candidate changes. Capture native screenshots of the actual gallery at 1920×1080 and owner's ultrawide or documented representative alternative; if unavailable, flag pending, not "passed." Do not migrate live feature screens until Rich explicitly approves this native gallery.
