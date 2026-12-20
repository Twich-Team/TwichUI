# Component refinement v1.1 — local native review candidate

Deployed to the owner's local Forever installation using `LOCAL_EXTRA_INTERFACE= bash tools/deploy.sh`. Branch `feat/style-engine`. Test Lab revision `design-v1.1-5b2cd0f1ab67f0f13a3628412064018350fca956`. The existing script targets the AddOns folders only; SavedVariables are outside that path. Verified identical deployed shared source, Test Lab TOC, all 63 runtime TGAs and four original TTFs. No release or external deployment.

- Checked the 14 supplemental TGA files against their manifest and retained the v1.0 library. Imported runtime artwork only.
- Conventional panels have opaque backing beneath the fine material texture, with separate gameplay-overlay opacity. Navigation has quieter flat unselected rows, and buttons, slider fill/thumb, focus and pressed presentations are refined.
- Scrollbars use the six authored track/thumb caps and centers, with proportional sizing and native slider input. The gallery uses the same implementation throughout.
- Table states include centered loading and empty/error messages, retry and inline refresh. The forged and Arcane ring specimens use native animation groups; reduced motion shows static artwork. The hourglass is illustrated and static in this iteration. Progress is explicit sample work (12 of 20).
- Four functional dropdown variations use continuous menu rows, optional icons/colors, checkmarks, disabled entries, a scrollable listing, and searchable filtering with arrow/Enter/Escape focus behavior. Keyboard navigation is currently provided through the searchable field; the other variants use native pointer selection.
- Gameplay samples compare all three sockets on the same icons, with separate synthetic cooldown, disabled, hover, pressed, selected, count and keybind states. No real spells or bindings.
- Container spacing follows the sample height, material-scale edges identify the specimen, and lightweight synthetic Auction House/Reminders compositions exercise the shared components. Font specimen sizes are rounded; the data-table heading uses measured widths.

## Native review

Run `/reload`, then `/tui dev design`. Run `/tuilab design capture` outside combat and leave the pointer outside the review while it proceeds. **44** named captures are scheduled across four bounded Test Lab cases. The same collector supports completed prior 26-pose reports as well as new reports with their explicit capture count. For manual pre-marking use `--expected 44`, collect with `--suite design-studio`, and package with `design-bundle`; or ask for collection after completing the sweep and normally reloading to flush the report.

Review the opaque surfaces against bright/busy scenes, distinct hover/press, scrollbar cap joins and thumb sizes at actual scale, loading and cleanup, dropdown search and selection, compact table headings, the three sockets, and both compositions. Inspect the actual 1080p viewport when practical; the previous 3440×1440 / 0.64-scale run does not establish native 1080p behavior. The earlier four Test Lab overruns, including a 305 ms callback, remain recorded for later investigation.

Focused checks passed: Lua 5.1 syntax and `test_design_studio.lua` (updated artwork inventory, all pages and 44-pose mock walkthrough), and the existing `test_testlab.lua` safety checks. Native rendering/input, spinner animation groups, clipping and cap joins are pending the owner's fresh capture. The full regression/simulator gate was intentionally deferred per owner direction. Owner approval is still required before migrating any production feature.
