# TwichUI V3 — Creative Direction Kit

**Version:** 1.0 · 2026-12-26 · Owner-approved creative direction  
**Production target:** World of Warcraft Forever  
**Canonical location:** `docs/design/v3/` in Twich-Team/TwichUI

This kit is the common visual and experience reference for all V3 feature-design sessions. It is not a runtime art pack, fixed UI specification or authorization to add unplanned scope.

## Read in this order

1. [Master roadmap](https://github.com/Twich-Team/TwichUI/blob/main/docs/road-to-v3.md) — current release scope and acceptance.
2. [Creative direction](CREATIVE-DIRECTION.md) — common styling, semantic colors, typography, materials.
3. [Combat Lens](COMBAT-LENS.md) — complete interface compositions and information priority.
4. [Living Interface](LIVING-INTERFACE.md) — shared movement, light, feedback and event vocabulary.
5. [Artwork guide](ARTWORK-GUIDE.md) — source-to-production and native review.
6. [Reference index](references/README.md) — which images to use and their limitations.
7. [Feature brief template](FEATURE-BRIEF-TEMPLATE.md) — scope and handoff; [2.9 Spellcraft brief](FEATURE-BRIEF-2.9-SPELLCRAFT.md) is the first example.

Start with the component and motion boards, plus the relevant role composition. Obtain the latest approved healer composition before making a final HUD design. The reference index distinguishes included files from linked references. The portable distribution includes a private Library link sheet for any references that are not yet embedded; do not publish private Library links to the public repository.

## Operating rules

- The V3 headquarters session owns roadmap and product-level decisions. Feature sessions own detailed exploration and implementation briefs; record decisions and hand back scope, evidence, uncertainties and gaps.
- Inspect the current repository and approved production assets first. Reuse existing engines and renderers, not screenshots as literal assets. If a visual reference conflicts with the approved token registry or current release scope, investigate and record it before changing common standards.
- The owner approved these images as directional references. Pixel dimensions, colors, sample names and values, icons, artwork, unsupported API-dependent cues and arrangements are **not** production assertions.
- Do not turn a broad visual vision into a single oversized release. New modules must be opt-in when appropriate, usable within their release, and retain safe native fallback.
- Final art and behavior require Design Studio and actual Forever runtime review. Retail is an optional development harness only.

For every new design session, supply this kit, the feature brief and the current branch/release identity, then ask it to audit existing functionality before generating designs.
