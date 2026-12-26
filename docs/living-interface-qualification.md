# Living Interface production candidate

Open **Settings Center → Combat → Auraweave → Appearance** or **Timeflow → Overview** for Restrained, Living and Ascendant. Living is the default for a new configuration. Existing profiles keep their previous fill or timeline theme until a presentation is selected or an explicit theme is changed. Explicit tuning, spell rules, filters and placement survive preset selection. **Use preset tuning** clears only the selected feature's preset-controlled appearance overrides, with confirmation. Auraweave applies it to the selected style scope.

- In **Auraweave → Tracking**, choose Target or Player to inspect filters and limits. The master switch controls both groups. Disable both target effect types to show only player bars. The player switch remains independent. Both groups use the same order.
- In **Appearance**, choose a style scope and select a bar or component on Canvas. The compact cards compare the same Renew at 70%. Pause and replay control the simulated bars. There is no scrubber. Select **Bar fill → Painted edge** to change the edge on target and player bars. Design Studio retains the synchronized **Aura Comparison** for inspection.
- **Spells → Custom appearance** accepts spellbook drops and supports a material gallery, the legacy inks and tint reset. **Visibility rules** contains exclusions and the player buff lists. The game restricts filtering individual player debuffs.
- **Placement** illustrates the resolved anchor with a simplified frame. Use **Unlock & Layout** for exact positioning. Each position reset preserves filters and spell lists. The broader player reset is under **Tracking → Advanced filters and reset**.

### Painted bars

**Living Edge** is the default for painted bars. It uses a short falloff, a soft inner light and a spell-school accent within the particle budget. **Contained Energy** keeps the inner light and a fixed track. **Ethereal** hides the track and border while selected. The shared, helpful, harmful and player scopes retain their own choices. Saved light size and intensity values now control the soft edge. Existing custom textures and spell overrides keep their priority.

The native fill anchors a clip over a full-width painting. Static and reduced-motion modes use the same geometry. Two overlapping masks reveal a brighter sample of the same artwork as Living Edge drains. The game owns the fill, timers and animation groups. The inspection clock in Design Studio can hold an exact pose and resolve a particle's release position. Native groups use the same school artwork, lifetime and motion range with the client's moving anchor.

For a client check, compare a long buff and a short debuff at gameplay size in both drain directions. Inspect the last tenth, refresh, switch targets, and verify expiration. Change the edge with a tinted spell override, then try reduced motion and check that switching away from Ethereal restores the chosen border and track.

### Auraweave settings review

The development candidate uses the existing Quiet Forged controls and production bars. The two tracking groups share a layout and the selected appearance scope is independent. The focused simulator checks covered both display sizes, search and field routing, playback, duplicate drops, gallery selection, tint and reset. A simulated drop exercises the selector callback. Native drag, real providers, combat transitions and visual acceptance remain open.

Close Settings out of combat and run `/tuilab migration capture auraweave`. This captures nine views including both placement groups, the fill and text inspectors, synthetic spell examples, visibility rules and a search result. Run `/reload` after capture to flush the Test Lab report.

### Other Living Interface views

- **Timeflow → Design:** select the rail, NOW, an icon or another preview element. **Abilities** accepts spellbook drops and holds independent behavior and sound choices. **Effects** includes expandable NOW and audio controls. A search result opens its section.
- **Design Studio → Living Interface:** compare the three presentations, choose a scale and scene, then switch between Standard and Dense workloads. Held Timers keep the ambient motion running. Live Simulation plays, pauses and restarts the scripted timers. Use the layer checkboxes and separate audio switch to isolate effects.

## Evidence

The existing production artwork and Sonic Identity files are used by both review and gameplay. The Auraweave offline suite passed 10 modules, including profile transport and a fixture that rejects writes to adopted buttons. Timeflow's targeted engine and feedback tests passed. The feedback fixture checks all 72 installed sound mappings, verifies the completion and warning paths, and supplies simulated sound handles. The existing Living Forge checks and asset audit passed. Guardrails reported one upvalue-budget warning in the shared media selector and zero errors.

The simulator exercised the production widgets with held and moving timers, reverse fill, lifecycle previews, target switching, layer isolation, empty timeline dimming, three simultaneous exit icons and muted or enabled cue routing. The dense scenario checked 16 aura bars and 24 cooldowns at 1920×1080 and 3440×1440. The settings scenario opened both contextual editors and confirmed that a Timeflow sound search focus opens the collapsed section.

| Studio workload | 1920×1080 mean ms per step | 3440×1440 mean ms per step |
| --- | ---: | ---: |
| Disabled workload, Studio page hidden | 0.0001 | 0.0001 |
| Restrained | 0.7519 | 0.7742 |
| Living | 0.8530 | 0.8566 |
| Ascendant | 0.8432 | 0.8563 |

Each measurement advanced the shared animation clock through 120 steps at a simulated 60 Hz. The measurement includes the Lua preview driver and widget calls, including the comparison rail. It excludes rendering, native texture animation and combat processing. Post-collection Lua memory showed no growth over this short window. The separate Timeflow provider fixture measured 0.0090 ms per visible update, 0.437 ms per cooldown event and 172 KB of incremental Lua memory with 40 tracked abilities.

Use 1.25 ms mean per dense simulator step and under 10 KB retained growth per repeated 120-step window as development targets for this fixture. Verify zero Living Interface clock work after the Studio page closes. Live limits include eight painted sprite allocations per Auraweave container, at most five infall particles from the shared budget per Timeflow lane, and at most three Timeflow exit copies per lane. Native CPU, rendering and memory budgets need an in-game baseline before release. Run the workload with `tools/simlab/scenarios/living-interface-qualification.lua`.

## Owner acceptance in WoW Forever

1. Restart WoW after installing the new media. Open `/tui dev design` → **Living Interface** and compare the three presentations at 1× with Daylight and Night selected. Check the eight materials at full and almost empty, reverse the drain, then try live simulation and the dense workload.
2. On a real target, apply a buff and debuff, refresh at different times, add a stack, let effects expire and switch targets during combat. Check the fill junction throughout the drain, the player-only filter, custom spell material and tint, group limits, placement on the current unit frames and the player bars. Verify reduced motion and a large and small UI scale.
3. In Timeflow, test an ordinary spell, an important spell, a multi-charge spell, a reset or cooldown reduction, and several completions together. Check position and countdown clarity. Change settings or targets during a cooldown and confirm there is no unsolicited cue. Check the individual Silent override, an alternate cue, reduced motion, SFX mute, and the warning with a readable remaining time.
4. In Studio, enable **Review audio** and listen at the usual game volume. Play and stop the ambient sample. Check Normal, Quiet and Subtle and compare the single and grouped completion cues with the NOW response. Ambient is a one-shot preview and requires a native handle for interruption. No persistent looping runs.
5. Compare Disabled, Restrained, Living and Ascendant on the same character and workload. Use `/tuidiag` and the module reports to check `auraweave.configure`, `timeflow.update` and `experience.motion`, with screenshots or error logs if a case fails.

Native Forever combat rendering, SFX playback and frame cost still need this pass. Auraweave relies on native input and timing. The client can bind application accents on the stable player pool and refresh-window effects. Target acquisition can reassign existing auras, so target bars omit the assignment accent. The Studio's explicit stack and detached expiration cues remain review simulations. Auraweave reuses retained native looks when possible. After 12 newly constructed painted looks per container in a session, unusual additional looks are saved and require a reload.
