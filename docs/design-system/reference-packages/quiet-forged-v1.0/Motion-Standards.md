# Premium motion and responsiveness

Premium means controls acknowledge input instantly, remain consistent and settle quietly. Animations clarify state; they do not make actions feel delayed. Suggested token timings are provisional native gallery targets, in milliseconds:

| Event | Default | Behavior |
|---|---:|---|
| Hover | 120 | very subtle surface brighten or edge; no shift |
| Press | 80 | obvious tactile darkening/inset; native click delivery is not delayed |
| Toggle | 150 | smooth thumb transition + state contrast; apply value immediately |
| Navigation | 140 | quiet selected background transition; content state and navigation react immediately |
| Window appear | 120 | modest opacity fade; no dramatic travel/scale |
| Expand/collapse | 160 | short, purposeful content change if practical and safe; maintain focus/scroll |
| Live preview | 0 | immediate data/render update, coalesce expensive layout invalidations |
| Focus | immediate or very short | clearly identifiable quiet outline; no continuous pulsing |
| Reduced motion | instant or brief non-moving opacity | avoid positional movement; preserve state feedback |

No ordinary component animation should exceed roughly 180ms by default unless an owner-approved class-specific effect merits it. Avoid simultaneous cascades, excessive bounces, spring overshoot, bright gold edge glows, continuous blinking, or decorative particles across ordinary settings. Use lightweight native-supported animation primitives and an existing shared runner if present. Prefer event-driven changes; only run updates while visible and active.

Inputs remain actionable; callbacks and underlying state don't wait on animation. Rapid clicks and hover changes cancel or retarget animation from the current value, converge on correct final state, and leave no stacked timers. Hide/show, disable, theme change, reduced motion, reload and combat-safe deferral must settle coherently. Close the gallery and ensure animation/event/update counters return to baseline.

Provide a global reduced-motion setting (or respect existing such setting). Class-specific effects in Auraweave/Echoes of Faith remain distinct and meaning-driven, with independent intensity/timing where existing settings allow. Never rewrite existing gameplay logic to introduce visual polish. Performance is an acceptance gate, not a marketing claim.
