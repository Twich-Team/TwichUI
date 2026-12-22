# TwichUI V2.5 — Settings Center
## Road to V3 • implementation handoff • design revision 1

**Owner-approved concept direction, not a published addon or a gameplay release.**
This package provides the ten approved UI concepts (five boards), original supplementary artwork in runtime-friendly formats, design decisions, implementation scope, acceptance criteria and the Codex implementation prompt. Existing approved Quiet Forged components, fonts, sounds, and feature art already in the repository remain authoritative. No source checkout or live addon has been modified by this package.

### Start the development task
1. Attach this ZIP to the existing TwichUI Codex session in the local development environment.
2. Ask it to extract the package into a temporary review location, read this file and `CODEX-PROMPT.md`, and inspect all five mockup boards.
3. It must audit the actual branch, profile safeguards, settings implementation and existing shared components before editing. **Do not revert current work to match the old screenshots.**
4. Integrate only the necessary runtime art into the existing canonical asset registry/pipeline. Keep design boards and source sheets out of the installed addon.
5. Establish the real V2.5 shell, registry, navigation, search, discovery and common page patterns; then rebuild every existing feature's configuration UX in coordinated batches. Every supported setting must remain reachable and data-safe.
6. Use the existing local `tools/deploy.sh` (on the owner's WSL) to deploy a review build; produce native evidence with the local Test Lab, not new screenshot infrastructure.
7. Owner visual approval remains required. Do not merge, publish, or label speculative modules as implemented.

### Package map
- `01-mockups/` — five two-screen boards, ten concept screens. The V3 features/release example in these are hypothetical.
- `02-artwork/` — supplementary category/module icons and editorial cards. Source sheets, PNG review assets, TGA runtime exports, preview sheets and manifest. Use existing canonical feature artwork when it already fits.
- `03-specifications/` — information architecture, visual/interaction system, architecture, delivery and review requirements, proposed roadmap.
- `CODEX-PROMPT.md` — pasteable coordinated development brief and scope.

### Design intent
V2.4 establishes the premium Quiet Forged visual identity. V2.5 establishes the real, native Settings Center product architecture, not a new skin over old lists of toggles. Future V3 functionality plugs into it gradually. Excellent defaults first, deep configuration when wanted, smooth guided experiences and safe configuration ownership/recovery throughout.

The boards are reference composition, not pixel-perfect specifications. The brighter cyan accents and inconsistent mockup navigation labels/icons must be normalized to the approved restrained slate-blue and aged-brass style. Future spell and player frames are illustrative; do not reproduce them as canonical gameplay art. Use actual existing feature APIs and verified state, not mock data in normal production.
