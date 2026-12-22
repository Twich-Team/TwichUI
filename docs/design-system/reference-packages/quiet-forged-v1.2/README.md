# TwichUI — Design System Expansion v1.2

Owner-approved reference boards for the ongoing Quiet Forged design system. This is an additive **component and interaction specification**, not a replacement theme, settings redesign, or production release.

## Dependencies and precedence

1. TwichUI Design System v1.0 — authoritative identity, theme tokens, fonts, layout principles, and primary refined Auction House visual reference.
2. TwichUI Component Refinement Textures v1.1 — the supplemental runtime texture kit and refinements; preserve the current shared implementation and ongoing native fixes.
3. This v1.2 supplement — expands the component vocabulary using the three newly approved boards.

If illustrations differ, prefer the v1.0 tokens and quiet aged-brass treatment of the refined Auction House. The component boards are visual direction, not pixel-perfect screens or authoritative sample data. Preserve the established Alegreya / Source Sans 3 role assignments, deep neutral charcoal surfaces, subtle moonlit slate selection, aged brass, and original hand-painted feature art. No wholesale recoloring, gold frames around every control, bright neon focus, or repetition of today's settings layout.

## Contents

- Reference/Approved-Interaction-Components.png
- Reference/Approved-Media-and-Color-Selectors.png
- Reference/Approved-Editor-and-Layout-Patterns.png
- Component-Contracts.md — shared functional, styling and state requirements.
- Implementation-Prompt.md — ready-to-use instructions for the current style-engine development session.

The references are for development only. No additional runtime textures, fonts or sounds are included deliberately. Use the existing v1.0/v1.1 media and the project's existing authorized artwork where appropriate. Native/simple geometry for utility marks (checkmarks, swatches, value tracks etc.) is acceptable; don't substitute procedural ornament for supplied material assets. Identify specific missing media or optical-size gaps and request a targeted artwork production pass if needed.

## Review gates

Owner approval covers visual direction for these reference boards. Native component presentation, responsiveness, behavior, licensing, and performance still require validation before production feature migration.

Implement in the shared style engine and developer-only Design Studio. Keep rapid native feedback cycles: focused inexpensive syntax and smoke checks, deploy locally with the existing tools/deploy.sh, capture and package native evidence; defer exhaustive simulator/regression qualification until the owner is happy. Preserve the ongoing native spinner/socket/status-bar/dropdown refinements. Do not overwrite unrelated work, current production feature UI, user settings, or gameplay behavior.
