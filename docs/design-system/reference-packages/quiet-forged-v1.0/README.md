# TwichUI Design System v1.0
**The approved direction: crafted, calm, distinctly Warcraft, and subtly modern.**  
Feature handoff for WoW Forever • December 20, 2026 • Implementation pending

This package turns Rich's approved visual direction into a reusable design system, artwork library, typography standard, responsive-layout foundation, and a testable development workflow. It is a specification and source-art package—not a patched addon and not an authorization to change every live panel.

## Start here

1. Read [Implementation-Prompt.md](Implementation-Prompt.md), [Implementation-Requirements.md](Implementation-Requirements.md), and [Acceptance-Criteria.md](Acceptance-Criteria.md).
2. Inspect all four files in [Reference/](Reference/). The refined Auction House is the anchor for quiet brass and restrained materials; the approved design and asset boards govern the cross-module language. Reminders shows how to style settings, not a mandate to copy its brighter gold or generated sample text.
3. Audit the existing repository and current UI infrastructure before designing replacement code. Preserve useful systems. Confirm actual Forever API behavior against checked client/source evidence.
4. Integrate a central theme registry, reusable components, and an isolated developer-only **TwichUI Design Studio**; no production feature migration before Rich approves the native gallery.
5. After gallery approval, pilot the Auction House and Reminders settings, verify across resolutions, obtain approval again, then migrate remaining features incrementally.

## Contents

| File/folder | Purpose |
|---|---|
| Design-System.md | Visual and component design rules |
| Implementation-Requirements.md | Central architecture, scope, migration, performance and safeguards |
| Design-Studio.md | First deliverable: isolated, interactive native component gallery and layout lab |
| Layout-Standards.md | One portable profile, aspect-aware layout, resolution validation |
| Motion-Standards.md | Premium interaction states, motion budgets and responsiveness |
| Acceptance-Criteria.md | Gates and objective requirements; owner approvals |
| Implementation-Prompt.md | Paste into the dedicated coding session with this package |
| Theme/tokens.json | Exact approved palette plus clearly provisional semantic/geometry/motion defaults |
| Artwork/Textures/ | 49 runtime TGA textures |
| Artwork/PNG/, Source/, QA/ | Pixel-identical PNGs, original generated sources, manifest, validation and assembly proofs |
| Fonts/ | Four static TrueType font files |
| Licenses/ | Upstream font licenses; attribution required on distribution |
| TypographySource/ | Variable Alegreya source, instance naming script and provenance |
| Reference/ | Original approved Auction House and Reminders mockups; approved design and asset boards |
| QA/ | Actual offline font specimen, font provenance, package verification |

## Native client status

The assets are format-validated offline. The frame edge joins and repeating material edges were tested pixel-for-pixel and all 49 TGAs decoded identically to supplied PNGs. The fonts were checked as static TrueType files and inspected for family, weight and core glyphs. No WoW Forever client rendering, secure combat behavior, live effective-scale or perf acceptance was performed. All such checks belong in Design Studio and the two pilot surfaces.

Only `Artwork/Textures/`, `Fonts/`, their licenses and the repository-native theme implementation should be runtime inputs. Do not ship the development artwork, variable source, generated reference images, QA proofs or this entire ZIP inside the release addon.

The first implementation must remain in a separate development branch and have a clear rollback. Keep the current player-facing style and behavior unchanged until the appropriate signed-off phase.
