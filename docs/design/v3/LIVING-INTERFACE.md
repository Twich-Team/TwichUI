# Living Interface — Motion, Light and Resonance

![Motion and resonance concept board](references/living-interface-motion.png)

## One engine

Refer to [Living Forge](https://github.com/Twich-Team/TwichUI/blob/main/docs/living-forge.md), [effect catalogue](https://github.com/Twich-Team/TwichUI/blob/main/docs/living-forge-effects.md), [asset catalogue](https://github.com/Twich-Team/TwichUI/blob/main/docs/living-forge-assets.md) and [Observatory](https://github.com/Twich-Team/TwichUI/blob/main/docs/observatory.md). Inspect the latest `!!!TwichUI/experience/` contracts: motion, context, presence, audio, anchors, events, assets, recipes, effects and observing; `design/Illumination.lua` supplies shared material lighting. Reuse the engine, not independent per-feature animation loops.

## Design principles

- Material responds to state: quiet bronze, warmth on interaction, localized ready accent, cooling metal when appropriate, controlled special-availability blue. Never fire every decorative effect on every action.
- Distinguish input feedback from verified gameplay activation. Cooldown completion and other gameplay states must use supported authoritative signals/native presentation objects. Never reconstruct secret values.
- Use shared data-driven recipes, named artwork, easing, sprite sheets, pooling, cancellation, interruption, priorities and global budgets. Registered anchors are optional; missing/destroyed/hidden destinations require quiet local fallback or suppression. Release anchors with module lifecycle.
- Audio is optional and rate-limited, not a constant hover or passive-event soundtrack. Semantic warning, confirmation and reward sounds must be distinct. Respect actual client audio capabilities; avoid promises of unsupported mixing/volume behavior.
- Context is composable: Sanctuary, Adventure, Delve, Battle and urgency/Peril where supported. Avoid flicker; enter combat promptly, debounce exit; respect secure visibility and player rules. Do not rearrange protected controls based on decorative context.

## Signature experience examples (future scope follows roadmap)

| Moment | Visual language | Guardrail |
|---|---|---|
| Spellcraft | Tactile press, localized border light, readiness/charge cue | Press is not cast success; preserve functional cues with effects off. |
| Echoes of Faith | Holy orb near current verified recipient, short trail during verified transfer, internal charge pips, matching cooldown identity | Omit travel or unknown charges when restricted; no guessing recipient. |
| Goldstream | Small coins flip/travel to gold datatext, destination warms, animated display catches up | Actual totals authoritative; batch/deduplicate, fallback anchor, no false reward. |
| XP/reputation | Soft stream toward bar, localized fill and achievement feedback | Confirm event and progress, cap repetitive effects. |
| Party intelligence | Local ember aggro edge + icon; dispellable icon and localized cool edge; restorative jade; fading damage echo | Only supported threat/dispellability/health signals; critical info independent of animation or color. |
| Quest/item/dungeon moments | Selective rarity/completion feedback, not every trivial event | Verified state, no visual spam or obstruction. |

The static reference board communicates intention, not actual animation timing or exact numeric values. Some effects and visuals are candidates until actual native approval.

## Experience presets

- **Competitive:** minimal decorative motion, fast clear functional indicators, sparse optional audio.
- **Refined (default):** restrained material responses, smooth transitions, selected meaningful magic.
- **Cinematic:** richer optional particles, connected rewards, expressive accents within budgets.

All must expose equivalent essential information. Reduced-motion and user sound/decoration preferences win over preset. Drop decorative work first when budget is exhausted. Test hot-path costs, idle overhead, first-use allocations, transitions, cancellation and crowded group scenes in Forever.
