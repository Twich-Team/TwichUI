# Adventure Center live-client sweep

Use the existing load-on-demand `TwichUI_TestLab` on the development installation. The sweep is opt-in, starts with one action in WoW and stops before taking another step on combat or cancellation. It uses local TwichUI navigation and the client’s native `Screenshot()` facility. The WSL collector reads the resulting image files and does not control the client.

## Policy and scope

Blizzard’s [Forever support notice](https://us.forums.blizzard.com/en/wow/t/world-of-warcraft-forever-info-known-issues/2396179/1) recognizes UI addons. The [UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534) and [Blizzard EULA](https://www.blizzard.com/en-us/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement) apply. The checked Forever API source documents `Screenshot`, `SCREENSHOT_SUCCEEDED`, `SCREENSHOT_FAILED` and `FontString:IsTruncated()`. The sweep uses those client facilities and stays in TwichUI’s own presentation. It does not synthesize input or interact with protected or server-facing game actions. Group Finder opens its local panel and filters any existing results. Refresh, contact and recruitment are manual.

`TwichUI_TestLab` declares one separate scratch report. The sweep uses existing state without writing ratings, notes, profiles or wishlist entries. Ordinary client login and addon initialization still own their usual persistence. The Lab and the collector are both excluded by `.pkgmeta`. Keep live screenshots local until names, chat and party details have been reviewed for sharing.

## Run

1. Install the development Test Lab beside the deployed core. Reload once for a candidate update or relaunch the client if it has never discovered the addon folder. Start outside combat and instances with Adventure Center, Settings and Blizzard’s Group Finder closed.
2. In WSL, choose a new output directory on the Windows filesystem and run:

   ```bash
   python3 tools/live_review.py mark --wow "$forever" --out "$evidence" --expected 63
   ```

   `forever` is the folder containing Forever’s `Wow.exe`, expressed as a WSL path. `evidence` is outside the client installation.
3. In WoW chat, start the sweep once:

   ```text
   /run C_AddOns.LoadAddOn("TwichUI_TestLab"); if TwichUI.TestLab and TwichUI.TestLab.Adventure then TwichUI.TestLab.Adventure.StartAcceptance() end
   ```

   `/tuilab acceptance` starts the combined Adventure Center and Tracker Designer suite when Test Lab is already loaded. `/tuilab acceptance stop` cancels it. The suite closes the Adventure window and opens Designer automatically. Avoid manual screenshots until the report appears so the native files can be matched by order.
4. Collect the native files:

   ```bash
   python3 tools/live_review.py collect --wow "$forever" --out "$evidence" --suite adventure-acceptance
   ```

   The consolidated result contains 59 Adventure poses and four Designer poses under one ordered index and one diagnostic report. Interrupted runs can produce fewer. The collector reads the report after the next normal logout or reload, bounds the captures by the report timestamps, and adds pose names when the counts align. [Shared review workflow](testing.md#live-client-review)

   Add `--wait-seconds 900` to collect automatically while the owner runs Test Lab. The command completes when it sees the marked screenshot count and the saved report. It keeps partial evidence and returns a failure status on timeout or an extra screenshot.

## Evidence

Rehearse the complete handoff in the simulator with `./tests/run.sh feature live-review`. The rehearsal checks that the final Designer capture follows the last Adventure capture, both windows are restored, the report is retained and the dry-run Designer layout leaves saved settings alone.

The sweep opens the nine pages and seven Journal tabs. It checks search results and empty search, navigation to the exact instance, the contextual Loot Index filter, window bounds at normal scale and four compact views, visible text and texture regions, the current Readiness profile and score, and optional broker registration and text. The Journal records shell creation, page construction, selection (including the first build of a tab), and rendering separately from layout inspection and screenshot pacing. The sweep revisits the same Ragefire Overview after the tabs have loaded. For cold evidence, start from a client session where the Journal has not opened. The runner’s longest frame interval covers the whole client. A native screenshot captures what Forever draws on each pose. A truncation count is an inspection aid. Intentional ellipses and clipped scroll content need visual review before filing a defect.

The Lab checks outstanding encounter identities through the native Journal API and records any display IDs it can resolve. It also records navigation and rendering exceptions, blocked TwichUI actions, and new TwichUI error counts if the existing BugGrabber integration is available. The absence of a collector limits error coverage. The report records its availability. Review native screenshots against the approved comparison package and update the [gameplay acceptance tracker](adventure-center-acceptance.md) per area.

Keep protected actions, live listing transactions, waypoint activation, real bank and inventory changes, wishlist and profile mutations, and ordinary dungeon gameplay player-controlled. Test Lab covers addon-owned navigation and the collector gathers screenshots and reports for independent review. Exact client behavior that needs a live run or a reload has its own verification status.

## Group Finder listing lifecycle

The `group-finder-list-myself` pose opens and closes the TwichUI form, checks status and visible controls, and captures the layout. It reads listing presence and leaves the client listing alone. The report records only the status category. Keep captures local if an active listing exposes personal notes.

Verify the server-facing lifecycle once during ordinary solo recruitment, when you actually want to advertise. Exact operation and notes access vary with the account and client build.

1. In **List Myself**, select at least two dungeons and choose your advertised roles and playstyle. Publish once. Check that the panel shows **Listing active**, the selected dungeons, elapsed time, and your solo party state. Open Blizzard’s finder to confirm it shows the same single listing.
2. With the listing active, choose **Edit notes in Blizzard**. Type and submit your notes in the native editor. Reopen TwichUI and confirm the same listing remains active. If the client exposes the note to addons, its text appears in TwichUI. For a new listing that needs notes from the start, use **Blizzard listing editor** from a clean TwichUI form and complete the listing there.
3. Change a dungeon or role through **List Myself** and save. Confirm the advertised selection updates in Blizzard’s finder and the listing’s elapsed timer continues. If you naturally form a party, check that party activity changes to reflect it.
4. Explicitly remove the listing in TwichUI when finished. Verify both windows show that it ended. During a later ordinary listing, remove it in Blizzard’s finder and confirm TwichUI also clears its active state.

Record server actions as owner-driven native verification. The development simulator exercises those transitions with disposable listings. The automated native sweep uses only the addon’s local form and the native screenshot and diagnostic interfaces.

## One guided Ragefire run

1. The native sweep opens the mapped Ragefire, Deadmines, Stockade and Zul'Farrak previews outside combat. It checks the mapped legs, Ragefire quest details, the independent pop-out, and the Deadmines switch to the lower foundry.
2. During a normal Ragefire run, **Start route guide** in the Tracker menu opens the prebuilt route. Use **Back** or **Next** as needed. A defeat of the currently selected boss can advance the instruction. **Map** opens the same route step in the pop-out. Leaving the dungeon closes the in-run instructions.
3. If the run naturally includes the Lost Satchel, compare the prebuilt cue with where the quest turns in. Verify the Deadmines foundry handoff during a normal Deadmines run. Capture the Tracker only if an in-game state needs evidence.

Private recording is optional customization for Ragefire and Stockade. **Record route** saves one local route after adding at least two stops. **Mark here** reads a supported map position when available. **Mark on map** uses a player-selected location. Explicit confirmation protects a saved route from replacement. Prebuilt navigation uses the existing run events and the preview moves only an addon map marker.

## Rehearsal

`SIMLAB_ASSETS=1 bash tools/simlab/run.sh adventure live-sweep` uses the same Test Lab, pages and report, with a synthetic acknowledgment in place of the native capture API. Its purpose is to check ordering, failure reporting and cleanup. It does not produce live-client evidence.

## Dungeon Tracker screenshots

Capture the previous tracker with Forever's screenshot key at a safe stop if a baseline is still needed. Keep any in-progress dungeon running normally and finish it before loading the new candidate. Collect the baseline before marking the candidate's output folder.

1. With the candidate and development Test Lab installed, run `python3 tools/live_review.py mark --wow "$forever" --out "$evidence" --expected 3` from WSL. Use a fresh folder for each pose.
2. At a safe stop with a real Tracker visible and Adventure Center closed, choose the desired appearance from the Tracker’s right-click menu, then close the flyout.
3. In WoW chat, run `/run C_AddOns.LoadAddOn("TwichUI_TestLab"); if TwichUI.TestLab then TwichUI.TestLab.Adventure.StartTracker() end`. Once loaded, use `/tuilab tracker`. The three captures show the current Tracker, its right-click menu, and its settings. Depending on the selected mode, the sweep opens the quick appearance flyout or the Tracker tab. It reads the current run and saved settings. Use `/tuilab tracker stop` to end it early.
4. Collect with `python3 tools/live_review.py collect --wow "$forever" --out "$evidence" --suite tracker`. A normal logout or reload after play makes the bounded diagnostic report available.

For the defeat overlay review, one 40% Compact capture after a natural kill is enough. A partially finished roster puts defeated and undefeated portraits side by side. The case checks the marker's footprint and opacity on any defeated portrait. The simulator covers zero, partial and complete progress, long overflow, multiple scales, metric combinations, and both styles. Check live placement, portrait hover text, and settings persistence at the next ordinary client restart.

## Tracker Layout Designer

Outside combat and instances, close Settings and Adventure Center. Mark a fresh folder with an expected count of two, then start `/tuilab tracker designer` once. If Test Lab has yet to load, start it with `/run C_AddOns.LoadAddOn("TwichUI_TestLab"); if TwichUI.TestLab then TwichUI.TestLab.Adventure.StartDesigner() end`. The sweep exercises the floating and broker layouts in temporary drafts and collects screenshots and Lua diagnostics. It restores the player’s settings and closes the window. Both suites may be marked in advance. Run Adventure and Designer one at a time, then perform one normal reload and collect each with its own `--suite` selector.

Run `./tests/run.sh feature live-review` to rehearse all three Test Lab sweeps in the simulator. `bash tools/simlab/run.sh adventure tracker-designer tracker-designer-broker tracker-custom-run` renders the two Settings targets and the floating tracker with disposable run data.

## Dungeon navigation

The development-only **TwichUI Test Lab — Passive Navigation** companion starts with the client. Ordinary dungeon play is enough. It samples on entry and relevant context changes, then at 15-second intervals while inside. It reuses recent Navigation samples when available. Marker geometry is checked when a map is already open, and route changes are recorded only if they occur. There is no automated window opening, screenshot, route recording or gameplay input.

The companion saves aggregate reports for the last four sessions in its own scratch SavedVariables at normal logout or reload. It records public instance and floor IDs, availability, restriction and binding outcomes, marker visibility and alignment, floor and route transitions, sample timings, sampled FPS and new TwichUI error counts when BugGrabber is available. It omits raw coordinates, headings, names and error messages. A marker geometry check covers the addon’s visible frame and rotation. It cannot establish pixel-level accuracy.

The local collector archives new reports automatically on the development machine. The same read-only collection can be run on demand with `python3 tools/live_review.py passive --wow "$forever" --out "$evidence"`. It reads only the passive companion’s scratch files.

### On-demand visual sweep

During ordinary dungeon play, pause outside combat with both Adventure Center and Dungeon Routes closed. Mark a fresh evidence directory with `python3 tools/live_review.py mark --wow "$forever" --out "$evidence" --expected 2`. In chat, start `/tuilab navigation`. When Test Lab has yet to load, use `/run C_AddOns.LoadAddOn("TwichUI_TestLab"); if TwichUI.TestLab then TwichUI.TestLab.Adventure.StartNavigation() end`.

The sweep opens Dungeon Routes and Adventure Journal on the same floor. The report records the restriction state, the public minimap floor if available, the chart each view displayed, and whether each view showed a player marker. It checks any visible marker against the shared coordinate projection in memory. The active route is preserved and the report contains no coordinates. `/tuilab navigation stop` ends the capture. After a normal logout or reload saves the report, collect it with `python3 tools/live_review.py collect --wow "$forever" --out "$evidence" --suite navigation`. A passing case can mean both maps correctly hid their markers when position was unavailable.

## Atlas artwork visibility

Fully exit and restart WoW after deploying new artwork or test-control files. At a safe stop outside dungeons and combat, with Adventure Center and Dungeon Routes closed, use `/run C_AddOns.LoadAddOn("TwichUI_TestLab"); if TwichUI.TestLab then TwichUI.TestLab.Cartography.Start() end`. Once Test Lab has loaded, `/tuilab atlas` starts the same sweep. It produces six screenshots in order and closes its own windows.

Mark a fresh evidence directory before the run with `python3 tools/live_review.py mark --wow "$forever" --out "$evidence" --expected 6`. Collect the screenshots with `python3 tools/live_review.py collect --wow "$forever" --out "$evidence" --suite atlas`. The collector can copy the images immediately. The report becomes available after a normal logout or reload.

Run `uv run --no-project --with pillow python tools/adventure_cartography_pixels.py PAGE01 PAGE02 PAGE03 --controls PAGE04 --report "$evidence/Atlas pixels.json"` against the native screenshots. Require all 34 image matches and the three positive controls. The other control cells distinguish path and encoding behavior. Then inspect images 05 and 06 for visible Shaper’s Terrace artwork under the Journal and Dungeon Routes overlays. A screenshot acknowledgment or texture object count does not establish visibility.
