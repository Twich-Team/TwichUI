# Automated native Design Studio review

Design Studio extends the Adventure Center workflow in `TwichUI_TestLab/Adventure.lua`. It uses the shared `TL.Runner`, `Live.Begin/Settle/Layout/Capture/Diagnostics/End` and `TL.Window.OnDone` functions. The development-only Test Lab exports bounded reports in `TwichUITestLabEvidenceDB`. The external collector decodes those reports without executing Lua and pairs native screenshots with their acknowledged pose and request epoch.

## Local development capture

Deploy the development build with `python3 tools/deploy_dev.py --forever`. The deployed core TOC contains the development revision. Leave the game at the actual resolution and UI scale you want reviewed for the entire sweep.

In Forever, use `/reload` to load the deployed development build. Outside combat, open `/tui dev design` if necessary to load Test Lab, then enter **`/tuilab design capture focused`** for the 16-pose stabilization review. The complete 99-pose gallery remains available through `/tuilab design capture`. The starting message announces the expected screenshot count. Keep the mouse outside the gallery and leave the UI idle until the completion message. To cancel, enter `/tuilab design stop`.

**After a successful automated sweep, click Reload UI at the end of the three-second countdown.** Forever build 71619 blocked the timed reload without a click. The reload flushes the matching diagnostic SavedVariables. Use `/tuilab autoreload off` before capture to disable this for the session or `/tuilab autoreload cancel` to stay for this sweep. If the countdown is cancelled or unavailable, use `/reload` when safe. See [Test Lab reload safeguards](../testlab.md#automatic-reload-for-screenshot-sweeps).

From WSL in the TwichUI checkout, package the run with the following command.

```bash
./tools/package_design_review.py
```

The exporter pairs every native image with its acknowledged capture epoch and writes the original bytes, manifest, visual index, and native diagnostics into a timestamped directory on the Windows drive. It updates the review mode's `latest.json` after verifying the complete run. Configure the Windows-mounted root with `--output-dir`, `TUI_REVIEW_DIR`, or `review_dir` in `~/.config/twichui/review.json`, in that precedence order. Use `--wow` for a different Forever installation. Avoid unrelated screenshots until export has finished so the collector can match the run safely.

Use `--format zip --originals` when an archive is specifically needed. The legacy ZIP mode also supports `--scale` for a smaller full-gallery archive. Focused ZIPs retain their original resolution.

### Optional marked-run collection

For a capture that you want to preserve while its diagnostics are still pending, create a distinct collector folder before starting the sweep:

```bash
forever='/mnt/c/Program Files (x86)/World of Warcraft/_forever_'
run='test-output/design-system/native-review-expansion-v1.2'
python3 tools/live_review.py mark --wow "$forever" --out "$run" --expected 99
```

For the focused sweep use a distinct folder and `--expected 16`. After the in-game capture and reload, collect and package:

```bash
python3 tools/live_review.py collect --wow "$forever" --out "$run" --suite design-studio --wait-seconds 300
python3 tools/live_review.py design-bundle --run "$run" --out "$run.zip"
```

The default packager requires one complete native report matched against every screenshot's acknowledged epoch, along with the expected count and pose IDs. If native screenshots have already been copied while the report is still in memory, the collector retains the full expected sequence. A subsequent collection of that same folder after `/reload` pairs the original images even if additional screenshots exist. An earlier or later run with a different set of epochs is rejected. There is no need to repeat the capture to save the report. To share incomplete evidence immediately, use `design-bundle --pending-native` with a distinct output ZIP name. After the reload, repeat `collect` against the same run folder, then write a new paired ZIP. Avoid taking unrelated screenshots during an active sweep.

The previous v1.1 run was recovered this way after the owner flushed the report. `test-output/design-system/Design-Studio-v1.1-native-review-20261220.zip` retains the 44 original native captures matched to all 44 acknowledged epochs. Its observed display was 3440×1440 at an effective UI scale of approximately 0.64, and the scratch report identifies the deployed v1.1 revision. Archive integrity and original screenshot bytes were verified.

### Data Bars and Forged Instruments review

Deploy the Forever development build with `python3 tools/deploy_dev.py --forever`. Start `/tuilab design capture databars` out of combat. The six Material Lab poses cover compact values, ribbon endpoints, glyphs, fonts and interaction states. The gameplay sweep includes top-docked, bottom-docked and floating Combat Lens, a Bags tooltip, and the Gold, equipment, performance and clock, and quick-access panels. The gameplay panels use live readings. The capture restores the live HUD and preserves saved positions. After the captures, click **Reload UI** or run `/reload` to save the report.

For Checkpoint A, run `/tuilab design capture databars interactions` once against a bright gameplay background and once against a dark one. This seven-shot sweep captures the hover and open panels for Gold, equipment, and performance and clock, followed by the quick-access menu. Compare them against their respective panels on the *Forged Instruments — Interface Intelligence* concept board. Check that the current balance leads the Gold summary, equipment percentages and bars align, latency and clock values are easy to scan, and the navigation rows group related destinations. With the actual HUD, move the pointer from the instrument into the opened panel, use Escape and an outside click, and try an enabled action. Record physical input separately from staged poses. Gold Ledger session figures require an active ledger, and durability rows require equipped gear with durability. The spellbook destination uses the native API where available and is disabled otherwise.

The previous interaction layer used a single text region and generic action lists. The concept board calls for iconographic headers, distinct primary values, aligned detail columns, condition bars, and grouped destinations. `C.ReadoutPanel` supplies those layouts using the existing floating surfaces, scrollbars, progress tracks and navigation buttons. Snapshot providers supply readouts and action IDs. The databar interaction layer resolves those IDs through the existing availability checks. Use the three original Settings mockups to review Design, Behavior and Presets.

The instrument shell uses the compact Quiet Forged bronze corners and edges over warm charcoal. The durability rows use the same satin track and fill as the rail. The Quick Access pose lights an enabled row by staging its hover handler without dispatching a click. Panel bounds (`db.*.bounds`) record normalized left, bottom, width and height for close-up crops. Keep the full gameplay frames and identify close-ups as crops of those originals.

The earlier top-docked evidence placed the scratch rail at the screen edge, over the visible Ellesmere data bar. The docked poses reserve the occupied edge band of visible `EllesmereUIDataBarsBar` frames and record that inset. The bottom dock also clears intersecting Blizzard, TwichUI and Ellesmere action bars near the edge. Unlock Mode stores the chosen dock and floating positions separately from this effective clearance.

```sh
python3 tools/watch_spellcraft_review.py --mode databars
```

The watcher matches the saved report against the deployed core TOC's `X-Build` stamp. It stages complete native captures under `databars` and updates `databars/latest.json`. On macOS the default review root is `~/TwichUI Evidence`. Windows uses the configured review root. Each completed run stays in its own directory, including separate 1080p and ultrawide passes. Keep the watcher running through reload and let the first pass export before starting the second. Use `--once` to check once, or Ctrl+C to stop a foreground watcher.

For the Databars Settings Center, close Settings and run `/tuilab migration capture databardesigner` outside combat. The fourteen poses cover the Data Bars Settings card, the whole bar at Fit, a focused instrument, a Center drop, group styling, free positioning at two preview widths, the cluster inspector, the item and currency selectors, bar and instrument Behavior, and Presets at two preview aspect ratios. The same watcher exports this run under `databardesigner` after the reload. Wait for one export to finish before starting the other.

For layout freedom, use `/tuilab design capture databars layouts`. The seven scratch views cover edge-to-edge placement, fixed and flexible spacers, asymmetric clusters, the same layout at a narrower preview width, a floating instrument beside a vertical bar, and zero-offset top and bottom docking. With a visible authored HUD the sweep adds before and after shots. Use `/tuilab design capture databars style` to compare the rich Gold tooltip and Quick Access menu against the production Design Studio components on the same screen.

To verify startup persistence, run `/tuilab databars mark` with your saved bar visible. Run `/reload`, open `/tui dev design` again if the Lab needs loading, and run `/tuilab databars check`. Do this check before using Recover or toggling the HUD. The Lab compares fingerprints of your active profile, saved layout and saved positions and checks that the enabled HUD is already visible. A later layouts capture includes the result in its diagnostics. Repeat the marked check with a logout and login for login evidence.

To verify cancellation, take a screenshot of your HUD, start the layouts sweep, run `/tuilab design stop` while it stages a scratch bar and take the after screenshot. Use `/tui databars recover` to stop an interrupted preview and refresh any hidden, enabled HUD. The preview keeps the original subscriptions and restores its display through cleanup and a fallback timer. The capture never saves a fixture to the active profile.

Compare actual 1080p and ultrawide runs separately. The width controls in Design and the aspect switch in Presets change only their previews. To record physical interaction, open Design and choose **Edit draft** or switch a Classic bar to **Free positioning** to start a draft. Drag a clock to the left edge and Gold to the right, move a cluster by its label, and use Undo and Redo. Select the rail, an instrument and a cluster to exercise the inspector. Cancel and check that the original HUD is visible. Repeat a reversible change, choose **Apply draft**, and run the marked reload check. Record the pointer interactions with the client's screenshot key or as a screen recording between automated sweeps, so their images cannot be mistaken for staged poses by the watcher.

For physical interaction evidence, use the live HUD and the Designer before or after the staged capture. Hover Bags, left-click to open inventory, right-click for its instrument menu, then use the menu action. Drag another readout into the Combat Lens centerpiece and use Undo and Redo. Change one Center group style and one instrument override, then reload to confirm those settings persisted. Verify a visibility rule by entering and leaving its context. Verify the Hearthstone action separately with an ordinary carried Hearthstone, assigning it to a mouse button in Behavior. Record the resolution, capture type and any restricted or unavailable actions.

### Spellcraft effects and gameplay review

For the focused Dark Iron review, close Settings and use `/tuilab design capture spellcraft iron` outside combat. Keep at least one TwichUI action bar set to **Dark Iron** and move the pointer off the bars. The six captures compare the previous and recalibrated neutral palettes at 28, 32, 40, 72 and 104 logical pixels, plus two actual gameplay shots of the same resting Dark Iron buttons. The live check verifies the effective material and texture for each sampled bar, and logs rectangle, tint, opacity and blend readback. Other materials and buttons with active rim lighting, proc glows or item-quality trim stay out of the comparison. Choose **Reload UI** to save the report for Windows export.

With TwichUI action bars visible and outside combat, use `/tui dev design` and `/tuilab design capture spellcraft`. Close Settings before starting. The suite compares Revision 2 with Revision 3 and shows the previous Dark Iron and the blackened neutral finish side by side. It stages five paused Awakening positions and fixes the Imbuement recipes at their opening, peak and decay. The 40-pixel and enlarged Imbuement views exercise dark, bright and busy backgrounds. A shared charge fixture compares the same spell at 28, 32 and 40 logical pixels, including expenditure and a single returned charge at its peak and decay. Four rendered layouts and the Hybrid combat context exercise the real positions and visibility rules. When available, the sweep adds two live gameplay bar screenshots and two native Workshop poses using isolated charge and Fire fixtures. The sweep restores the live bar art after capture. Keep the pointer clear of the bars and let the sweep finish.

The verified `7da214dd` archive is the visual baseline for the previous Imbuement and Charge Ember passes. In the new Studio, use **Replay all** or **Loop** to inspect motion continuously or select **Play** for a single school. Use the same preview during a short recording if the desktop capture workflow is available. Capture one run at 1920×1080 and another at the usual ultrawide resolution when both are available. The exporter retains each completed directory.

On the 64-pixel texture, the nominal slim, medium, and broad rim widths are 4.00, 4.86, and 5.78 texels for Iron and Brass. Charcoal uses 2.55, 3.10, and 3.68 texels. The renderer crops a two-texel margin on each side, so the nominal physical rim width is the authored width multiplied by the displayed socket width and divided by 60. The capture records actual display scaling and button sizes alongside the artwork.

Once the UI has reloaded, the exporter can pin the review to the deployed revision.

```sh
./tools/package_design_review.py --mode spellcraft --revision "$(git rev-parse HEAD)"
```

For automatic export, leave `python3 tools/watch_spellcraft_review.py` running in a WSL terminal. It checks every four seconds for a saved Spellcraft report from the deployed Forever build, skips the current published run, and uses the same configured Windows destination. Leave the watcher running through the reload. Press Ctrl+C to stop, or pass `--once` to check for a pending export and exit.

For active review, enable Forged Awakening and Charge Embers in Settings → Action Bars → Spellcraft, and choose a spell with a readable own cooldown or multiple charges. Close Settings and Studio. Assign an effect and an own-cooldown trigger to a short-cooldown direct spell in **On bars**. Start `/tuilab spellcraft watch assigned r3` to select a visible assignment, preferring an own cooldown. Chat identifies the selected button and any second charge action. For a specific button use `/tuilab spellcraft watch bar1.1 r3` with its button ID. The probe lasts up to three minutes. It records readable charge changes, presentation events, the selected bar's fade mode and header opacity, motion preferences, intensity and shared effect counts. A context event alone cannot verify a visible fade. Use the action normally and wait for the cooldown or charges to return. The watch compares isolated native swipes, records readable client events and identifies combat or restricted fallbacks. End it with `/tuilab spellcraft stop`, then start the Studio capture within ten minutes. The sweep reload saves both reports. The exporter attaches the most recent unambiguous probe that matches the revision, client build and review window.

For performance, start `/tui dev obs start diagnostic Spellcraft` before the idle, active and reduced-motion gameplay passes. Include rapid use, overlapping school assignments and a combat transition where practical. Finish with `/tui dev obs stop`, then start the screenshot sweep within ten minutes. The directory exporter includes the redacted `Spellcraft` trace when the revision, Forever client build and timestamps match. Record a short in-game clip of the actual bar at the same time if the desktop capture workflow is available. Use the screenshots to assess appearance and the Observatory trace to assess gameplay timing.

#### Final acceptance follow-up

Use `/tuilab design capture spellcraft acceptance` after the live probe and Observatory recording. It shares one approved dense pose and, with TwichUI bars visible, a current live-bar shot. Keep the 31-shot visual reference. Use `/tuilab design capture spellcraft iron` only if a resting before-and-after texture comparison is still needed.

Wait for **Reload UI**, then click once. The native report records finalization before the prompt. Its receipt records whether `PLAYER_LOGOUT` ran inside the confirmed `ReloadUI()` call, occurred after the call returned, or whether the client reported a block or stayed running. A later logout event has no source payload. Treat it as corroboration and use the owner's observation to distinguish the reload from a manual fallback. If the client stays loaded, wait for Test Lab's fallback message before entering `/reload`. The exporter includes the receipt in the manifest and retains the previous pointer when the report says finalization is pending.

#### Elemental Release

Use the [shared playback audit](../living-forge.md#spellcraft-elemental-release) and the installed build stamp for this review. Run `/reload` after deployment, load Test Lab with `/tui dev design`, then close Studio and Settings. For a matched comparison, use Refined with default illumination and particles, 100% Spellcraft intensity and normal motion. The gallery respects the active settings. Run the live probe and Diagnostic recording described above before the sweep. Choose an assigned direct spell and use the real button normally. An isolated Studio pose cannot verify activation.

Outside combat, start `/tuilab design capture spellcraft elemental`. The focused sweep has 28 Studio poses and two Workshop images when available. Leave a Dark Iron bar visible at rest for a matched pair. If a visible bar fails the comparison checks, the sweep records a single current image and the comparison remains open. No gameplay image is recorded when no bar qualifies. With the probe idle, use `/tuilab spellcraft status` outside combat for eligibility counts and the reasons buttons were excluded. Keep the pointer off the bars. Click **Reload UI** after the countdown. The directory watcher matches the installed revision, saved diagnostics and acknowledged screenshot epochs. Only a complete matching export should replace the current pointer.

- Compare the previous 40 px peak against 40 px at 46% on Dark. The gallery uses the same native stand-in icons and current medium Dark Iron sockets throughout. The old effects are confined to Test Lab.
- Review all eight schools at 0, 16, 32, 46, 60, 76, 91 and 100% of their individual lifetimes. The report gives durations and sample times in milliseconds, ordered Holy, Shadow, Fire, Frost, Nature, Arcane, Blood and Poison. Verify the two dark endpoints and inspect the enlarged 16, 46 and 76% samples.
- Compare 28, 32 and 40 logical pixels on dark, bright and busy backgrounds. Check both two-row strips at each size. Each shows four releases in slots 2, 5, 9 and 12. The report lists the schools in slot order. Compare the complete Expanded and Hybrid layouts. Review keybinds, counts, neighboring icons and all wings. The Workshop shows isolated Fire and Charge Ember poses.
- Use Replay all, individual Play, Loop and Replay row to assess motion. When recording is available, retain full native 30–60 fps releases through dissipation, including Workshop. Otherwise use the timed stills. Repeat at 1920×1080 and the normal ultrawide setting when available. Keep the display unchanged within a sweep.

## Walkthrough and diagnostics

The 99-pose walkthrough covers all eleven gallery pages. The earlier expansion captures show the actual anchored submenu and a tooltip over a context menu, material and artwork selection, an artwork tooltip over the picker, a selector near a screen edge, four HSV/opacity positions spanning 0%, 50% and 100%, favorite removal, and determinate 0%, 100% and unknown progress. The polish captures add single-thumb hover and press, both range handles (including identical values), a destructive-button state matrix, expanded RGBA fields, and a repositioned compact picker beside the scratch low-health gameplay preview. The favorite and recent captures show their respective collection tabs. Repositioning uses the shared placement handler; physical dragging and keyboard input still require owner interaction. The inspector records its displayed numeric value alongside the preview width. The nested rule gallery uses inline editable parameters and shared selectable location chips.

For elapsed-time hourglass captures, the native animation groups restart, wait at least the desired time, then record their live playback state immediately before the screenshot request. Rest, mid-turn and settled captures use target elapsed times of 150, 580 and 920 ms, respectively. Actual elapsed time and group progress are retained. Frame scheduling and screenshot acknowledgement make these observed phases rather than exact deterministic angles. Reduced-motion images explicitly record stopped playback; the stationary rows of the spinner matrix demonstrate the resting artwork. Physical keyboard/pointer, sustained press and drag checks remain owner observations. The hover/press button captures exercise the addon's own rendering handlers. Layout Lab's illustration sizes are simulated geometry presented in the native client. The native display dimensions and actual scale are recorded separately.

Each pose records the layout's page and scroll coordinates and candidate clipping, fonts, texture-region counts and active animations. Unchanged geometry and scroll values carry forward from their last recorded occurrence. `pNN.metrics` packs the six counts in the order named by `metrics.fields`; the ZIP's Diagnostics.json also decodes these counts per pose. `pNN.capture` packs the screenshot status, call time and acknowledgement time in milliseconds. Normal and compact table captures include column geometry and right-edge alignment. More detailed specimen facts use `pNN.s.<property>` keys (`NN` references `capture.pose.NN`). `.all` means every sample shares a single property value. Otherwise numbered fields contain semicolon-delimited `sample-indices:value` groups; ranges such as `1-3,5` refer to specimen order in that capture. Repeated poses record changing properties and refer to the earlier static comparison for geometry. Texture paths starting with `@` are relative to the recorded `texture.root` path; an `assigned` texture status means the path was assigned and still needs visual checking. The report includes requested and assigned font evidence, theme tokens, lifecycle counts, blocked/forbidden events, runner errors and BugGrabber error deltas when available.

The gallery capture uses its own lazy reusable instance and restores the regular Studio and Test Lab visibility at completion or cancellation. No production profile is written. The review's loading groups and listeners stop on close. The ZIP preserves a named visual index, structured Diagnostics.json, the native report and a verification summary. Review image dimensions and original image hashes are recorded when using the downsampling option; `--originals` preserves full-resolution screenshot bytes. No simulator evidence is counted as a native capture. Owner approval remains necessary before any production migration.

## Native rendering corrections

The latest 99-pose native package was reviewed against the actual 3440×1440 originals. Poses 20 and 24 showed the data table disappearing during scrolling and refresh. Pose 20 reported seven populated rows (6–12 of 14), five logical headers and zero wrong parents; pose 24 had seven populated rows and a refresh caption. Poses 19–24 lost the search field visually and pose 48 had an orphaned mini-table header. The owner reported correct manual table operation. Floating corners, nested tooltip hierarchy and edge placement looked cohesive in the native originals. The evidence supports a capture-synchronization hypothesis; the precise native cause remains unconfirmed.

The focused review captures normal, compact, scrolled, refreshing, empty, loading and error results, repeats scrolling and tooltip display across page transitions, repeats refresh after closing and reopening the review window, and shows the nested edge artwork tooltip, range hover and three picker arrangements. The shared settling helper samples expected logical state and geometry for at least 450 ms and three client update cycles. The repeated problem poses use 750 ms. Diagnostics run immediately before the screenshot request, with one bounded rescan if the sampled state changes. Timeout evidence is retained with a failed check so reviewers can inspect the actual client image. Table loading and refresh animations are restarted for intentional elapsed-time evidence. These measures test observable stability; visual correctness still requires inspecting the pixels.

The focused report includes `pNN.prepare` and `pNN.settle` (status, elapsed milliseconds, client update cycles, signature changes, stable cycles), requested settle milliseconds, post-settle changes, logical search/filter/density bounds and assigned visible textures, and aggregate timeout counts. The compact picker uses a reset-position icon and named swatch tooltips. Native confirmation at 1920×1080 and ultrawide, physical drag feel, and corrected screenshot rendering await owner-started client sweeps.

## Expansion implementation and focused checks

- `design/Interaction.lua` extends shared buttons, dropdown popup rows, slider, scroll and theme state helpers. `design/MediaSelectors.lua` draws from the existing `R.MediaFonts`, `R.MediaSounds`, `R.MediaBorders`, `R.ResolveSound` and `R.Artwork` registry with pooled previews. `design/ColorPicker.lua` owns a per-context reusable scratch library. No additional artwork, font or sound files were imported.
- The rule gallery uses `R.ReminderConditions.Check` and `R.ReminderEval.Run` with synthetic observations. The existing reminder rule edit session requires a saved reminder ID; the gallery stages its small display draft and bounded history locally without opening or writing that production session. The existing Adventure Center readiness dial is reused where available. The short-list reorder/drag specimen avoids gameplay input; drop-slot validation in the gallery exercises explicit scratch states. Long-list drag autoscroll and real client pointer, keyboard, sound output and font coverage require further native validation.
- The Design Studio Lua mock exercises the 99-pose and 16-pose walkthroughs, elapsed callback and report-size budget, gallery instance reuse, popup/tooltip strata, exact RGBA values, media preview identity, inline rule state and inspector value binding, progress and artwork placement. Separate focused color and interaction tests exercise their state transitions.
- The earlier 79-pose native report measured 72 runner slice overruns, a worst resume of 378.7 ms, and a maximum screenshot-call duration of 0.12 ms (median 0.01 ms). The median acknowledgement interval was 112.63 ms. Those measurements do not identify the worst resume as the screenshot call itself. This iteration avoids repeated page hide/show and unnecessary scratch refresh, yields during the diagnostic layout scan, and uses a byte lookup table for report hex conversion. The new report records page build and maximum setup/diagnostic-scan wall time separately. New native timing is pending the next sweep.
- Four technical utility textures (white ramp, black ramp, hue spectrum and checkerboard) are registered to correct the native color field and transparency reference. `tools/make_design_color_masks.py` regenerates these exact assets. No decorative artwork, fonts or sounds were introduced.
- `python3 -m unittest discover -s tests -p test_live_review.py` passed all ten focused collector checks, including post-flush recovery of an existing screenshot set and rejection of another run's same-count report.
- Native visual acceptance of the new iteration, real animation playback, small-scale artwork clarity and physical input checks await the next owner-started capture.

## Production validation surfaces

The approved v2.4 initial migration and owner-started production capture procedure are documented in [production-audit.md](production-audit.md). The intermittent initial table capture discrepancy remains under investigation during Auction House review.

## V2.4 consolidated migration review

The production migration uses two sequential, owner-started native suites on the same deployed candidate. Outside combat, with the normal Auction House and production windows closed, load Test Lab using `/tui dev design` if necessary and close the Studio gallery. Then:

1. Open `/tui ahpreview` and run `/tuilab modern capture auction candidate`. Choose **Reload UI** when prompted. This captures thirteen poses, including actual AH and Studio instances of the shared category dropdown, Lists, the Sell empty and populated synthetic states, the disabled posting confirmation, and Owned availability and examples.
2. With production, profession and merchant windows closed, park the physical pointer clear of the centered windows and run `/tuilab migration capture`. Choose **Reload UI** when prompted. This categorizes Settings and reminder rule builder, Magic Inventory, Workshop pages, Adventure Center pages, Journey Chronicle, the full populated Group Finder with synthetic listings (including its dungeon dropdown and focused search), Fishing Journal pages and supported gameplay previews. Group Finder uses the real browser renderer without contacting the listing controller, changing saved filters or querying the server. The optional active dungeon tracker pose is observed only when it is already visible. Unavailable or disabled features are listed as pending, without changing their configuration.
3. From the repository directory, run `./tools/package_design_review.py --consolidated-migration`. The packager takes the latest matching reports for the two suites, verifies they identify the same deployed candidate and pairs each native image against its acknowledged capture epoch. The ZIP contains original-resolution bytes, categorized visual index, migration coverage report, and native diagnostic reports. Keep other screenshots until the archive is created only if they were taken before these sweeps, since additional screenshots after the latest saved run cause the collector to reject stale evidence.

For a focused follow-up, use `/tuilab migration capture settings`, `windows`, `workshop`, `adventure`, `fishing`, or `gameplay` as appropriate. After the UI reloads, package with `./tools/package_design_review.py --originals`. Auction House recaptures use the existing candidate command. A focused report replaces the latest report for its suite, so create the consolidated ZIP before focused recaptures. The separate Adventure acceptance, Tracker Designer and live Navigation sweeps remain available for their deeper feature-level cases. Passive native auctioneer evidence and actual gameplay-only interactions require owner preparation and are separate native observations. No real purchases, postings, cancellations or other gameplay transactions are submitted by these review suites.

After packaging the consolidated review, open `/tui ahpreview` and use `/tuilab modern hover` or `/tuilab modern inputs` for guided physical pointer and input-state evidence. Follow the in-client prompt and package that focused run separately after `/reload`.

The 47-image 20 December migration review contained two Workshop settle failures. Overview's sample changed 34 times over 5.030 seconds and Opportunities changed 41 times over 5.036 seconds. Its screenshot showed 209/209 recipes settled with the ranking still provisional. The new sweep retains the Workshop window across pages, waits for its actual recipe, opportunity and redraw readiness, and records engine state and redraw counts alongside the bounded visual signature. Any unresolved item/market data or calculation remains an explicit failed or pending native observation. The timeout is unchanged.

Per-pose facts include synchronous feature setup (`feature.prepare.ms`), settle sampling work/peak/sample count (`settle.sample.ms`), readiness and signature changes (`settle.changes`), and the one bounded layout scan's wall time/work/peak chunk (`lab.layout.ms`). Screenshot call duration and acknowledgement elapsed time remain separate in `capture`. The runner's worst resume measures a Lab callback that can include feature work, while the largest client frame interval includes the rest of the game. The previous migration report recorded a 139.9 ms callback in Settings followed by a 204 ms client interval and 0.01 ms synchronous screenshot calls. Screenshot acknowledgement elapsed time was approximately 127–158 ms. Exact attribution of the prior Settings resume requires the new phase timings from the next native sweep.

### V2.4 final stabilization recapture

Retain the approved 49-image consolidated baseline. After deploying the stabilization build and reloading in the client, close the production, profession, merchant and Auction House windows outside combat. Load the Test Lab with `/tui dev design` if necessary and close Studio. Run the focused native command.

```text
/tuilab migration capture stabilization
```

The first step opens the Reminders Builder and prompts for a physical hover on the **Specialization** entry under Character. Hold the pointer on that entry and press F9, or use the guided five-second countdown. Keep the pointer there until its screenshot completes, then move it clear of the windows. The guided case checks the complete explanatory text, clipping and tooltip viewport bounds. Skipping the step leaves its coverage pending.

The remaining poses cover Adventure Journal navigation, Chronicle and Magic Inventory. Group Finder includes the populated browser, dungeon selector and focused search, using an isolated synthetic fixture. Workshop includes Overview, Opportunities, Crafting Plan, Shopping and Item Advisor. The Magic Inventory read-only preview scrolls to its last content edge and checks the visible footer button bounds. Chronicle records whether its background, border, surfaces and typography are explicitly customized and preserves the selected appearance. The prior 49-image review used a brown customized Chronicle profile, retained when selected. A native default-appearance observation requires a suitable profile or an independently authorized default preview.

The 49-image review recorded three Workshop settle timeouts. Opportunity progress was 0/211 → 19/211 in Overview and 19/211 → 75/211 in Opportunities, with 223 bounded calculation batches and 410 invalidations across those two poses. Crafting Plan had 27 readiness changes and 81 redraws during its five-second settle. The ranking was still provisional. The worst Lab resume was in Settings at 156.8 ms (156.30 ms of synchronous feature preparation); the largest whole-client frame interval was 228 ms. Workshop's longest resume was 54.3 ms, with 54.16 ms attributed to preparing Overview. Native screenshot calls were 0.01 ms, with acknowledgements measured separately. The report recorded zero new TwichUI BugGrabber errors and zero blocked TwichUI actions.

For the focused recapture, native Workshop data readiness is checked against the production page's `ReviewState` contract before the existing five-second visual settle. Cold Overview and Opportunities get a bounded 45-second readiness window based on the previous measured 75/211 progress in ten seconds. Crafting, Shopping and Item Advisor get up to twenty seconds for their own page data. No wait length changes production scheduling. The capture logs readiness wall time, Lab readiness sampling time, recipe and strategy progress, and redraw counters. Unresolved references or other pending feature work remain explicit provisional failures if still unready at capture. The visual settle still requires 750 ms of unchanged state across at least four client update cycles.

Once the UI reloads, run the collector from the repository root.

```sh
./tools/package_design_review.py --originals
```

The focused ZIP retains original native screenshot bytes and the acknowledged report. It records the requested 12 poses, any missing or failed observations, any provisional data, and the measured diagnostic phases. It can be packaged independently of the older consolidated review. Native capture remains owner-started. No capture step submits transactions, modifies saved preferences, or establishes gameplay outcomes from fixture data.

### Release qualification follow-up

The stabilization archive `TwichUI-v2.4-migration-candidate-native-review-20261220-164253-8cefb64df87c-focused.zip` contains 11 of the 12 requested native poses. All eleven passed their settle checks and had no new TwichUI errors, blocked actions or capture timeouts. The Reminders guided pointer step expired at 30.16 seconds, so the suite's missing-pose assertion failed. Workshop Overview reached 211/211 published recipes in 13.281 seconds with 362 bounded batches, a worst batch of 2.28 ms and 52 coalesced redraws. Opportunities reused the settled calculation and required one additional redraw. Crafting showed 79 recipes, but its owner queue had no material rows, and Shopping showed no rows. Chronicle's owner-configured background, border, surfaces and fonts were all customized. Magic Inventory reached its measured 84.5/84.5 scroll offset.

The native report recorded eight long Lab resumes, a maximum measured callback of 167.4 ms and a whole-client frame interval of 216 ms. The largest synchronous feature preparation was Chronicle (163.58 ms). Settings first preparation, Adventure and Workshop Overview accounted for another 147.2, 59.68 and 45.12 ms respectively. These measurements identify work during the Lab's callbacks. The whole-client frame interval also includes the rest of the game. Workshop readiness sampling consumed 1.17 ms spread across 65 samples and the largest Lab layout chunk was 0.89 ms. Native screenshot acknowledgements were tracked separately.

Only the uncovered or changed surfaces need another native capture. With other windows closed and outside combat, start:

```text
/tuilab migration capture qualification
```

The five poses are the Reminders tooltip, the isolated Chronicle default-appearance preview, settled owner Opportunities and Crafting, and the populated synthetic Shopping list. On the first pose, move the actual mouse to **Specialization** under Character in the Add a condition palette. Hold the pointer over the complete explanatory tooltip until the screenshot is acknowledged. Holding the pointer for 750 ms triggers the guided native observation, and F9 or the five-second countdown also works. The prompt expires after 45 seconds and records a skipped observation if no physical sample succeeds. The Chronicle pose uses the isolated in-memory default appearance with the owner's appearance preferences preserved. Shopping uses two deterministic fixture material quantities and auction prices in the production Shopping renderer, and mouse actions are blocked while the fixture is visible. Its real reads and source choices are restored before the Workshop closes. The remaining two Workshop poses are observations of owner data, and the production readiness contract must settle before capture. The review records clipping in the affected money fields, visible profession labels, and the two exact fixture prices and total with their detail scroll position.

After the UI reloads, run the existing collector command in the repository.

```sh
./tools/package_design_review.py --originals
```

If the tooltip is the only missing pose, retain that ZIP and use `/tuilab migration capture tooltip` for a single guided retry. The native screenshots are kept at original resolution and paired with the acknowledged report. The qualification suite does not repeat the accepted Auction House, Fishing, Adventure, Group Finder or Magic Inventory poses. Native visual approval remains pending until the new focused evidence is reviewed.

### Binding and Spellcraft Settings Kit

On the deployed Forever build, close Settings, Quick Bind and Design Studio outside combat. Run `/tuilab design capture spellcraft settings`. It captures 17 native Settings Center poses, including the arrangement previews, inspector, Workshop library, keyboard modifier layers, binding override, and Quick Bind guide. Temporary review settings and fictional binding rows are used for screenshot evidence. The Quick Bind guide fixture never enters a binding draft or starts its input catcher. It cannot establish native click or key behavior.

Use `/tuilab design capture spellcraft settings stop` to cancel. Click **Reload UI** once after the successful countdown so the exporter gets the acknowledged images, finalized report and reload receipt. The same Spellcraft watcher publishes the settings sweep to the existing Windows review series and retains earlier directories. Run at 1920×1080 separately if that display mode is available.
