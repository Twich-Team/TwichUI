# Visual standard

## Identity and reference hierarchy

TwichUI is a real Warcraft-inspired interface, not a web app placed on top of the game. Modern refinement comes from hierarchy, typography, spacing, legible information, subtle feedback and consistency, not new glass panels and bright accents. The refined Auction House image is the primary material and restraint reference; the approved Design System board establishes the shared component style; the approved Asset Production board defines modular art; the Reminders example shows settings layout with more gold than desired.

The four reference images are artistic mockups. Text, data, dimensions, fonts depicted by the renderer, and control arrangement are illustrative. Preserve real feature behavior and authoritative names. Do not redesign the Auction House as a decorative card grid or replace working settings paths to match generated content.

## Material and color

- Deep neutral charcoal with a subtle slate undertone; use dark leather and worked iron with very fine low-contrast texture; no loud grain, black gradients, glowing gold, or saturated blue theme wash.
- Distinguish surfaces mostly with brightness, spacing and alignment. Avoid stacked outline boxes and repeated section framing.
- Aged brass only: thin, muted, gently worn, small crafted corners. Concentrate detail on outer window perimeter, title emblem and meaningful original/authorized illustrations.
- Warm-brown secondary surfaces are occasional. Selected navigation has a quiet desaturated slate-blue wash edged subtly in brass; primary actions use dark bronze with ivory text.
- Warm ivory primary text and muted silver secondary text; accent gold selectively. Color must not be the sole distinction for interactive or status states.
- Preserve real item-quality, class, resource, threat and dispel colors and existing user color choices. Do not override game meanings to enforce aesthetic consistency.
- Keep sufficient background opacity over busy and bright scenes. Do not apply a low opacity to text/controls because the background is intended to be translucent.
- Magical light is localized to interactions or class features whose meaning warrants it. Auraweave and Echoes of Faith keep their recognizable visual effects; a generic frame or setting is not magical by default.

## Typography

Use **Alegreya** for titles/major section headings and selected navigation, **Source Sans 3** for controls, data, body copy, unit names and values. The supplied Alegreya derivatives are static Medium (500) and Semibold (600); the Adobe Source Sans 3 Regular (400) and Semibold (600) files are unmodified. Register through the existing font/shared-media mechanism when appropriate; no duplicate registry. Use a safe native font fallback for missing glyphs or load failure.

Use semantic roles from Theme/tokens.json. Do not hardcode a separate font file or size in each module. Titles may retain their gold accent where appropriate; text in tables, descriptive fields and native gameplay overlays should remain clean and high contrast. Font selection is global by default, with existing specific features allowed to override; user customizations are intentional and survive migration. Verify actual text bounds, kerning, outlines/shadows, thin fonts, scaling, numbers, punctuation, and language coverage in Design Studio. The included offline specimen demonstrates actual typefaces but is not a benchmark for native renderer sizing.

## Component standard

| Component | Default treatment |
|---|---|
| World-size/panel window | Modular aged-brass outer frame on quiet material; 16-unit internal starting padding; sparing title icon; practical close control |
| Settings section | Heading plus spacing or thin iron divider; no nested frame around each field |
| Primary action | Matte dark-bronze treatment, single delicate edge, clear ivory label |
| Secondary action | Matte charcoal surface, restrained highlight; primary action visually distinguishable |
| Selected navigation/tab | Desaturated slate wash/edge; text + selected marker or clear geometry; do not rely solely on glow |
| Field/dropdown | Quiet near-black field, readable value/placeholder, fine edge; no heavy bevel |
| Toggle | On/off state shown by thumb position and text/context, muted brass/ivory on, neutral off |
| Checkbox | Clear tick geometry; disabled differentiated without losing legibility |
| Slider | Low profile track, readable value, accessible thumb and keyboard behavior where supported |
| Data table/list | Useful density, aligned columns, stable widths, header and sorting feedback, subtle row dividers; preserve item icons and quality |
| Tooltip/popover | Near-opaque, readable, compact, safely positioned on screen; do not obscure the primary action |
| Icon/socket | Near square with subtle art rim; no uniform big glow |
| Status bar | Neutral tintable fill + quiet track; never encode health/mana as baked color |
| Gameplay cluster | Compact, crisp font, restrained background; feature-specific class art can be expressive |
| Notification/banner | Real meaning and actionable info only; brief and stable |
| Disabled/focus/error | States visible without color alone, retain meaningful labels and keyboard/native controls |

Prefer the supplied modular raster artwork where material finesse is meaningful, not procedural shapes meant to approximate the brass or leather. It is appropriate to use simple native color fills/dividers for utilitarian elements and masks. Never bake live text or data into a texture. Avoid rendering each whole window as a static image.

Use Artwork/manifest.json and Artwork/README.md for slices, alpha, tint and file paths. Frame rails stretch only in their long direction. Corners remain fixed at the selected logical scale. Button caps stay fixed at height-derived width; center span stretches. Material tiles repeat without stretching grain. For simpler components, derive restrained states from the raster assets via runtime tint, alpha and position rather than inventing a new skin.

## Density and accessibility

Content wins over visual treatment. A 1080p user must be able to complete the same tasks as a high-resolution user without needing a second profile. Respect target contrast (body and essential labels aim at least 4.5:1 on backgrounds; meaningful large headings and boundaries at least 3:1, checked over representative actual composited backgrounds where possible). Disabled labels remain decipherable. Don't claim standards compliance until measured in real rendering; native client text rendering and background opacity matter.

Minimum text guidance is a baseline, not a reason to shrink content to fit. Use scrolling, reflow, compact columns, collapsible secondary preview or accessible details. Keep action buttons and critical statuses visible and make focus predictable. Long names and locale changes must not cover controls or price values. Use tooltip/ellipsis when appropriate, accessible expansion for full content, and preserve core task affordances.

## Acceptance visual intent

A screenshot of Auction House and Reminders should read as the same product without sacrificing their different densities. Auraweave, Echoes of Faith and other gameplay features may have selective animated accents distinct from settings. The design should look calmer and more refined than the Reminders sample's gold; if it does not, correct the shared system instead of patching individual screenshots.
