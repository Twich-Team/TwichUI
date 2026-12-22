# Portable aspect-aware layouts

## Goal

A profile created on Rich's high-resolution ultrawide should be shared with a friend using 1920×1080. The interface needs to feel intentionally laid out, not a uniformly shrunk screenshot. Preserve actual readability and key gameplay geometry. A single portable logical profile is the canonical source; viewport-adapted geometry is derived locally, never written back as a different resolution's profile.

## Layout model

Distinguish device pixel resolution, effective UI scale and available logical viewport. Prefer supported native UIParent/viewport geometry and actual effective frame scale; verify client APIs in Forever. Do not infer a layout directly from raw desktop resolution or assume pixel ratios. Normalize anchors into semantic regions (screen corners/edges/center, relative frame anchors, groups with spacing). Store intent (anchor point, target, relative offsets in logical units or normalized bounded region, size preference, alignment, priority/visibility) not absolute ultrawide pixel coordinates. If existing persistence stores pixels, build an audited compatibility adapter; do not destructively rewrite.

- Centered gameplay clusters keep meaningful central offsets and relative relationships; don't distribute critical cooldowns to distant ultrawide borders simply because the screen is wider.
- Edge-anchored minimap/chat/sidebar examples remain edge-relative with safe inset.
- Frames and windows have minimum comfortable dimensions and maximum useful density/width; align responsive rows based on available content dimensions rather than raw resolution labels.
- Recompute logical viewport on scale/display changes, on relevant layout changes and on loading profiles; coalesce updates and avoid layout loops. Clamp off-screen positions, but do not persist clamped local values into shared canonical intent.
- Respect user-selected scale and per-feature size overrides. Use a reasonable maximum width to avoid overlong text and table columns. Pixel snapping only when supported and meaningful; test at fractional effective scale so fine borders do not jitter or blur.
- Do not scale text, icon corners and every control down to fit by default. Preserve a readable text floor. Reflow columns, stack secondary areas, hide optional content through an accessible affordance, scroll, truncate with tooltip/details, or adapt density.

## Settings windows

At generous content width display navigation + content + live preview; at narrower width collapse or toggle secondary preview into a panel/drawer/tab with an explicit control; at smaller widths prioritize main content and keep navigation/preview reachable. Proposed starting content width thresholds in tokens.json are 1020/780 **logical units**, not final breakpoints; test actual longest labels and minimum controls. Full functionality remains available, including preview actual size, settings editing and save/apply behavior. Avoid clipping and horizontal scroll for ordinary settings. A scroll container should not hide critical action buttons or force users to Shrink UI to use it.

## Auction House/data

Preserve fast search, filters, item names/icons/quality, price, count and primary actions. Window can use responsive filter rows, adjustable sidebar or collapse secondary filters, natural scroll and consistently aligned columns. Don't remove real data solely to fit; secondary data remains accessible. Use compact row heights only if text/icon legibility survives native rendering. Do not convert table to cards to overcome width.

## Profiles

One source profile should round-trip across display sizes and existing characters. Store logical layout intent, optional per-feature scale, anchors and presentation preferences; preserve schema, explicitly record any migration and ensure backwards-readable fallback. Derive per-device local adaptations without polluting the common export. Provide validated import: version checks, unknown keys safe, missing frame anchors resolve to screen/valid fallback, no cyclic anchor graphs. Never require extra profiles in the ordinary case. Device-specific overrides may be an opt-in escape hatch, not the default.

For an existing saved absolute position, capture baseline and convert only in a reversible phase, validate that old values remain untouched by a preview. Allow reset current element vs reset layout; do not reset all profiles, bindings or unrelated feature settings.

## Test matrix

Repeat the identical portable profile and task paths at:
- 1920 × 1080 (mandatory lower-resolution baseline), both typical and intentionally larger effective UI scale.
- 2560 × 1440 (representative).
- 3440 × 1440 (representative ultrawide).
- 5120 × 1440 or 5120 × 2160 (representative wider/high-resolution case, if available).
- Rich's actual ultrawide resolution and scale (discover/record; don't assume exact resolution).

For each native availability: record actual OS/game viewport, effective scale, profile ID/export digest, screenshot, readable text, clamped bounds, row controls, scroll, long text, frame assembly and no duplicate widgets. Test profile export/import and moving back to the original display. Gallery simulation covers unavailable sizes for layout logic only; report unavailable native cases and request Rich's test. Native 1080p and owner's actual/representative ultrawide are mandatory acceptance gate; real different monitors may be tested by him/friends.
