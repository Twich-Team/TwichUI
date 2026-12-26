# Combat Lens — Interface Composition

## Shared principles

Keep the character, enemies and ground mechanics visually clear. The player health/resource and primary action bar cluster independently anchor at the exact horizontal screen center. Most persistent lower HUD information should occupy approximately the bottom quarter of the viewport, subject to readability and user scale; never enforce a percentage by shrinking crucial text or click targets. Do not create separate hand-maintained layouts per resolution: use relative anchors, effective scale, safe margins and minimum sizes.

Information priority: immediate nearby enemy casts/mechanics and urgent cues; high-priority personal/role vitals, cooldowns and dispels; primary abilities; peripheral chat, meter summaries, navigation, objective tracker and datatexts. Preserve familiar secure positions in combat. Context can change prominence but must not unpredictably rearrange active controls.

## Layouts

| Composition | Priority | Placement/behavior |
|---|---|---|
| Healer (flagship) | Party health, dispel, range and supported absorbs/aggro; Echoes of Faith | Compact health-focused party column just left of core. Center vitals/Timeflow/actions. Target and aura-duration ribbons right. Charge pips inside recipient frame. |
| Tank | Target casts, aggro/threat, defensive availability, resource | Center vitals/actions and defensive cooldowns; clear target and verified enemies/threat cues; compact but readable party. Personal timeline distinct from encounter mechanics. |
| DPS | Personal offensive cooldowns, class resources, target casts, mechanics | Center resource/cooldown core, distinct encounter lane, compact party and target/Auraweave groups, meter with personal highlight. |
| Sanctuary/exploration | World, navigation, quests, social and useful noncombat controls | Calm materials, visible essential controls, optional faded combat wings, idle timeline recedes, professional/travel/food utility controls, relevant quest/map and conversation context. Hide stale combat/dungeon content outside a relevant context. |

![Flagship healer reference](references/healer-layout.png)

![Expanded action-bar reference](references/expanded-action-bars.png)

![Tank role reference](references/tank-layout.png)

![DPS role reference](references/dps-layout.png)

![Sanctuary role reference](references/sanctuary-layout.png)

The approved healer composition remains the flagship composition, and the prior expanded-wing mockup is the optional bar reference; see [reference index](references/README.md). The tank/DPS/Sanctuary images are useful direction, not fixed layouts. Tone down the especially large, ornate tank crest and maintain Timeflow's actual rail identity; correct the stale dungeon banner in Sanctuary. Never copy fabricated illustrative encounter names, player statistics or objectives into code or defaults.

## Additional actions and ordinary utilities

Two core rows are a default, not a cap. Provide optional left/right wings, additional rows, freely positioned groups, radial and utility access; offer independent always-visible, context-dim and mouseover settings. Users needing many keys can keep relevant bars visible. Use secure ownership and bindings; no unintended page/visibility changes during lockdown.

Chat needs meaningful history and communication controls, not three fake decorative lines. Meters need actual participant data and a practical compact list, with expandable insights. The Adventure Tracker should combine supported quest/dungeon/objective state and navigation; use verified data. Use a modular databar, modest minimap and safe fallback.

## Runtime review

Test 1920×1080 and ultrawide with the same saved layout; check names, icon/number clarity, crowded encounter states, large groups, chat/meter collisions, hidden and expanded optional wings, focus/target changes, scale and ownership. Measure actual runtime cost, not the appearance of a mockup.
