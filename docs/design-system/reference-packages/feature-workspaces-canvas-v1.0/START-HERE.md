# TwichUI 2.5 — Feature Workspaces & Canvas Refinement
Owner direction, 2026-12-22. Implementation handoff for Claude Code.

## Goal
Make complex features easy to discover and configure within the existing Settings Center. Refine the existing reusable Canvas into the premium editing surface established by the Unit Frames concept. Do not rebuild the whole Settings Center or implement future unit frames now.

## Read in this order
1. EXPERIENCE-SPEC.md — shared navigation and Canvas contracts, migration scope.
2. Mockups/01–05 — visual references. 05 supersedes the Canvas chrome shown in 03; 04 is a future-feature concept and visual benchmark, not scope.
3. REVIEW-FOLLOWUPS.md — issues from the previous native package.
4. CLAUDE-PROMPT.txt — task instructions and review gate.

## Art and source
All five PNGs are design references, not in-game textures. Archive them with development design documentation outside release packaging. No new runtime artwork is required for this iteration; use the existing utility icon pack, feature icons and Quiet Forged shared styling surfaces. If an essential icon is missing, report it rather than shipping invented duplicate art. Do not overwrite existing art or ship unused assets. Preserve the existing tool contracts and settings.

Reference-Evidence/ contains a small subset of the latest native review, not new acceptance evidence. Its run reports identify revision 1598fddb2669; the original ZIP filename bears a different hash. The remote branch must be checked before work.
