# TwichUI Navigation Artwork v1.0

Owner-approved Quiet Forged refined navigation concept and Heraldic option A. Twelve original illustrated navigation assets and two original simple release-indicator motifs. Art is produced from the approved board through a matching transparent generation, with technical alpha cleanup, isolation, scale normalization and native-format conversion. The source and exact approved visual reference are included; the generated sprite sheet is a faithful adaptation, not literal pixels cut from the approval board.

## Runtime art

- 12 Navigation icons × 32/64/128 px.
- 2 Indicators (new and updated) × 16/32/64 px.
- Total 42 uncompressed true-color 32-bit straight-alpha TGA textures, top-left origin, power-of-two dimensions.
- PNG counterparts match decoded TGA pixels exactly.
- Source folder: generated transparent sprite sheet and individual normalized transparent masters.
- Reference: owner-approved design comparison board.
- QA: exported art sheet, build and verification scripts, verification report.
- manifest.json: semantic asset identifiers, paths, dimensions, alpha bounds and SHA-256.
- Navigation-Specification.md: canonical categories, reusable sidebar layout and release discovery contract.
- Implementation-Prompt.md: next Claude sidebar + Canvas task.

Import the Textures folder content through the existing common media registry rather than copying resources per feature. Do not ship PNG/Source/Reference/QA in the standard addon. Use 32 or 64 source pixels for small category artwork as appropriate, 16/32 for indicators, and larger versions for feature cards. Preserve aspect ratio and alpha. Do not stack decorative category icon button chrome on top of illustrations; use canonical selected/hover surfaces. The art is precolored; use neutral vertex color, with opacity/states handled by the common component. Avoid applying additional hue tint by default.

Run QA/verify.py (Python + Pillow) to revalidate exports. QA/build.py uses Pillow, NumPy, SciPy to rebuild source slicing/conversion; the optional QA proof-board generation expects the approved font paths from the existing TwichUI Design System package beside this folder. Fonts are not bundled here. The build does not alter the original generated art source or reference.

All 42 runtime textures have passed offline validation. Actual game-client texture import, scale legibility, and native navigation/release acknowledgement require local deployment review. No repository modifications have been made in this art task.
