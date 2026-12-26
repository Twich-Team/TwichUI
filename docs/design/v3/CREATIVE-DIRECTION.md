# Quiet Forged — Creative Direction

> Quiet when nothing is happening. Responsive when something matters. Magical when something deserves to be celebrated.

TwichUI should look like an original interface designed alongside an evocative fantasy game: tactile materials, modern information hierarchy, responsive craftsmanship, restrained ornament, beautiful defaults, and extensive customization. It is not a clone of any existing UI suite.

![Quiet Forged component reference](references/quiet-forged-components.png)

## Visual vocabulary

| Element | Treatment |
|---|---|
| Surfaces | Deep charcoal/slate, satin dark iron; low-contrast grained or quiet leather textures where justified. |
| Metal | Aged bronze/brass hairlines and chamfered bevels; small crafted terminal details. Avoid bright yellow gold and constant ornate framing. |
| Light | Illuminate the material itself through selective edge and surface lighting, not a generic halo. |
| Depth | Fine separation and shadow; use translucency or no backing for compact gameplay indicators where legible. |
| Typography | Precise, readable and consistent. Use established type roles and actual FontString metrics; tabular/aligned values where feasible. |
| Density | Compact without crowding. Make gameplay values primary, peripheral details secondary, and relevant actions obvious. |
| Magic | Selective localized class-specific cues; particles, ribbons and effects express meaningful events and do not obscure gameplay. |

Large settings and application workspaces can use the established illustrated Quiet Forged shell. Compact HUD elements are lighter and may have distinct silhouettes (Auraweave ribbons, Timeflow rail, player vitals), not obligatory boxes. Do not impose large window chrome on action buttons, nameplates, chat, quest trackers or combat instrumentation.

## Color and typography authority

Use [docs/design-system/tokens.json](https://github.com/Twich-Team/TwichUI/blob/main/docs/design-system/tokens.json), [shared API](https://github.com/Twich-Team/TwichUI/blob/main/docs/design-system/shared-api.md) and actual runtime Style Engine tokens; do not sample the mockups to override them. Current reference palette: background `#141618`, surface `#1C1E20`, elevated surface `#252729`, aged brass `#8E7450`, antique gold `#C3A16A`, moonlit slate `#293B46`, iron divider `#343537`, warm ivory `#EAE3D5`, muted silver `#A4A39F`. The repository marks numeric implementation defaults as requiring native validation. Recheck current tokens before use.

The established token specimens name Alegreya for heading/navigation roles and Source Sans 3 for body/control/gameplay information. Verify available registered font files, actual font rendering and fallback on the current branch. Avoid inventing fonts or hard-coding new file paths.

| Semantic color | Intent |
|---|---|
| Aged bronze | Neutral/resting material |
| Illuminated bronze | Active/interactive material |
| Champagne gold | Readiness, success, achievement |
| Forged Blue | Focus/selection, supported special availability |
| Ember red | Danger/failure/urgency |
| Muted jade | Restoration/recovery |
| Class-specific hues | Optional magical identity, secondary to functional semantics |

Semantic states should remain distinguishable with icon/shape/text; color is not the only critical indicator. Use approved runtime colors where they exist; proposals require design and native contrast review. The boards' sample sizes and comparative numbers are illustrative, not global pixel constants.

## Component direction

- **Buttons:** thin dark iron sockets, consistent small bevel, low saturation; distinct neutral, hover, pressed, selected, cooldown and ready states. A press is not proof of activation.
- **Vitals:** compact, floating low-profile health/power instrument, thin crafted silhouette, layered fills, optional small class mark; no giant wings or head crest.
- **Party frames:** health occupies most of the area; localized aggro/dispellable cues, supported absorbs/healing/damage echo; in-frame charges.
- **Target/nameplates:** concise readable bars, selection, casts and verified aura/threat cues; compact with restrained decoration.
- **Auraweave/Timeflow:** expressive airy ribbon/rail artwork, clear time and icon identity; not forced into the standard panel treatment.
- **Chat/meters/tracker:** premium typography, subtle surface hierarchy, accurate user-relevant information, restrained tabs and controls, no empty decorative furniture. Meter class colors are accents with clear names/values.
- **Settings/popups/menus:** retain approved shared factories, full-width affordances, consistent focus states, visible layering, clean corner joints and appropriate overlay contrast.

## Approval discipline

Use the approved existing repository assets and the Design Studio as production-path references. New concepts can improve visual style, but do not silently replace shared tokens or every existing approved component. Check the result against the complete interface, functional readability, native runtime evidence, and owner feedback.
