# Data Bars interaction review

## Prior native evidence

Reviewed the December 28 Instruments export ending in `938ddd72feea`, the Awakening export ending in `04b391b1af60` and the 11:01 Windows screen recording. Both exports are from `a484f9bbb996`. The recording shows the Studio controls, context changes and replay. The reference images in this thread are concept boards. No separate recording of a physical Hearthstone click or new instrument creation was attached.

The configured profession, mail states, MiB ranking, currency cap, and dungeon and raid readings are useful baselines. The saved Combat Lens configuration already placed Gold at 100%, aligned to the end with zero offset. Automatic edge avoidance subsequently packed it inward. On a crowded wing, the allocator could also remove the drag target entirely. The two profession selections were already saved, with Tailoring and Enchanting both at 80%. Their full labels could fail to fit and fall straight through to a dash.

Explicit start and end pins now reserve space at the authored insets. Nearby readouts still use automatic avoidance. Pins can therefore share screen space with third-party frames. Right-click an independent instrument to pin it, or drag it to the viewport edge. An Off rail tab recovers a reading that did not fit. The Quick Access editor is under Content. Each Micro Menu owns its entries. An adaptive centerpiece follows the first Micro Menu in the bar's instance order and uses the bar's retained list when the last menu is removed.

## Awakening artwork requirements

The 120, 330 and 560 ms frames show abrupt stops at the shoulder seams. In `InstrumentSurface:DrawAwakening` the additive copy of each rim uses the rim's whole UV rectangle and one brightness per slice, sampled at its midpoint. The sweep and long filament stretch across the width of each slice at a fixed lip height. Their mask is the material silhouette. It cannot follow a recessed channel or feather the join. The veil and glint add surface light without depth. Bottom orientation mirrors the lip and UV crop, so the same discontinuities survive the flip.

Keep the current silhouette pending art approval. For the next art review, request these coordinated layers.

* A matte, blackened metal or volcanic stone body, with painted occlusion inside the recess, thin bevel highlights and a quiet unlit state.
* Separate body, rim, channel and spill masks. Register all maps to the same shoulder landmarks, center stretch region and top/bottom crop. Keep shoulder caps at their native aspect ratio.
* A grayscale emissive core, wider falloff and a path-distance map or overlapping tapered sweep textures. Carry travel distance across both shoulder joins and the variable-width center. Fade at physical channel ends and protect the reading area from spill.
* Validate seams and silhouettes at actual HUD sizes, both orientations, 0.8 and 1.0 UI scale and bright and dark scenes. Compare held stages, rapid changes and reduced motion against the quiet state.

Gameplay uses a short content fade or the selected instant policy. In the Designer select Adaptive Centerpiece, then **Content → Preview transitions**. Clear **Use HUD transition on replay** to compare the experimental effect. Stage buttons inspect the experimental layers. These previews use simulated contexts. No replacement artwork or visual approval is implied.

## Verification boundaries

The simulator scenario in `tools/simlab/scenarios/databar_interactions.lua` runs after `tools/simlab/scenarios/lib.lua` with saved variables disabled. It exercises the real Designer handlers with simulated cursor positions, profession, money and mail data. The round trip rebinds copied configuration in the same process. The saved-layout check used a separate copy of the owner's bar with simulated provider data. Neither test operates the game client.

For native review, reload first. With Settings closed, use `/tuilab databars mark`, `/reload`, `/tuilab databars check`, then `/tuilab design capture databars parity`. Repeat at each resolution. The report records requested, resolved and rendered anchors for the live bar and Designer, including separate authored endpoint checks. Run `/tuilab design capture databars materials` for the four material views. Let each capture finish and save before starting another.

Verify a ready, carried Hearthstone with a physical left click out of combat. Confirm the cast or cooldown change, then verify the unavailable and combat paths. Open a learned profession to populate observed cooldowns. Unknown means the client has not confirmed the current state. Verify real recipe names, timers, mail delivery, search results, guild visibility and menu edits on the character before accepting the candidate.
