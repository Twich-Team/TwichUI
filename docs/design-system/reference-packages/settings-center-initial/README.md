# TwichUI V2.5 — Settings Center & Visual Editor Toolkit
Design handoff · Quiet Forged · 2026-12-20

**Start here, then IMPLEMENTATION-PROMPT.md and DESIGN-SPEC.md.** This is an artwork and implementation design handoff, not an addon installation or release.

## Release gates
- V2.4 is the approved aesthetic baseline, checkpoint 50e8e37d on feat/style-engine, draft PR #188; CI at that checkpoint was reported 429/429. Do not replace its components or silently merge unrelated branches.
- Profile data recovery/hardening and V2.4 release qualification are separate priorities. The profile architecture and migration fixes must be integrated and qualified before building V2.5 on that base. Do not assume a production fix was released.
- After the owner authorizes V2.5, branch from the correct qualified baseline.
- V2.5 is the Settings Center, shared inspectors, preview infrastructure and migration of existing settings. Full in-world editing is a future V2.6 direction; don't implement a full replacement HUD now.

## Contents
| Location | Purpose |
|---|---|
| Reference/01–06 | Home, Healer Watch, Reminders, Profiles & Recovery, Global Appearance, Auraweave |
| Reference/07-Unlock-Mode-Future.png | Future V2.6 unlock interaction concept, not approved gameplay art/layout |
| Reference/08-Visual-Editor-Toolkit.png | Owner-approved utility artwork direction |
| GameReady/Editor/ | Original uncompressed 32-bit TGA utility glyphs: four nominal physical sizes, with power-of-two texture dimensions |
| asset-manifest.json | IDs, intended use, physical size, UV crop, file digest, reuse notes |
| Source/GlyphMasters/ + Source/PNG/ | Vector masters and source raster variants |
| Source/build_glyphs.py | Original, reproducible shape and texture generator |
| DESIGN-SPEC.md | Interaction architecture, scope, migration, QA |
| IMPLEMENTATION-PROMPT.md | Ready-to-send Codex work instructions |
| ASSET-INTEGRATION.md | Texture, state, scaling and geometry contract |
| QA/ | Offline file, alpha, digest and size evidence |

## How to use
Treat renders as visual and interaction references, not exact implementation geometry. Reuse the approved canonical V2.4 media and controls. Register only genuinely missing glyphs; existing suitable eye and drag glyphs may win. Render dynamic thumbnails, selection outlines, resize handles and alignment guides with scale-aware geometry. Do not ship source/reference/QA media as runtime files. The gameplay artwork in the mockups is illustrative only. Do not replace approved or user-selected artwork, fonts, colors or textures.

## Evidence boundaries
The glyphs are authored as original vector shapes matched to the board rather than cropped from generated labels/backgrounds. Offline checks validate format, alpha, digest, and size. Actual In-game sampling, tint, UI scale, combat restrictions and performance must be verified in the Forever client. Profile snapshots, spell examples and new gameplay components in reference images are illustrative; do not imply they currently exist or work. No repository or local game files have been changed by this handoff.
