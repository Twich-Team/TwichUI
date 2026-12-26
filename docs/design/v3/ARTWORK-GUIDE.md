# Artwork Guide — Concept to Game-ready

1. Audit existing repository artwork, the Style Engine, approved tokens, design-system manifest and matching generators. Use approved existing assets rather than redraw or duplicate them indiscriminately.
2. Select the relevant approved concept board and current production component as visual references. Match material, silhouette, contrast, thickness, density and interaction semantics. Do not treat generated screenshot game assets, icons or content as reusable originals. Use the client's supported native icons where appropriate; create original proprietary TwichUI frame/effect artwork.
3. Present a concept board with neutral and all meaningful interaction/functional states, at normal and compact size, on dark and bright/busy backgrounds. Ask for owner approval before producing production artwork.
4. Design assets with transparent space and clean edges; preserve consistent crop, alpha and alignment across state variants. Use separate endcaps or suitable slicing for stretchable components. Do not stretch ornamental corners. Verify mip/sampling behavior, small-size readability and pixel scaling in the real client.
5. For animation, use compatible frame sheets/registered assets for actual Living Forge recipes. Define intended size, frame count/layout, blend, alpha, timing and fallback. Keep original source separate from game-ready formats. Use established generators, asset manifest and repository load order/packaging conventions; do not regenerate unrelated artwork.
6. Use approved shared palette and fonts, check fallback, ensure semantic colors are not the sole cue. Test rendered text and artwork at real 1920×1080 and ultrawide scale.
7. Register reusable assets and recipes centrally. Record source, ownership/license, original and runtime paths, intended variants, generator and candidate/approved status. Verify no unwanted LFS pointers, incorrect transparency, clipping, repeated glow or first-use spikes.
8. Validate in Design Studio using production components and actual in-game screens; compare with the full HUD, not only enlarged isolated previews. Native approval is separate from concept approval.

## Handoff deliverables

- Approved board, exact asset list and reference revision/path.
- Original source files and validated game-ready assets when within scope.
- State/recipe specifications and shared renderer integration points.
- Native screenshots, relevant performance and secure-behavior evidence, limitations and remaining review.

The included images are **directional reference images, not game-ready textures**, and their sample spell icons, named characters, numerical stats, quest/mechanic text, dimensions and environment details are illustrative.
