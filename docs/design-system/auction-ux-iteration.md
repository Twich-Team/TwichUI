# Auction House — approved production reference

The owner has approved Auction House as the V2.4 production reference, subject to remaining minor fixes and functional checks. The current authorized milestone is the coordinated addon-wide migration; historical per-window approval holds below are superseded. Release publication remains unauthorized.

## Lists usability follow-up

Audit: Watch in Item Advisor toggled AdvisorData.Track and persisted advisorTracked; Workshop uses the shared tracked-item collection. This working shared functionality and its data are preserved. Only AH write integration was removed: Browse watch entry, tracking-only inspector control, Shopping Track button and TrackButton factory. Market read compatibility is retained; no replacement feature was added.

Browse Manage lists uses shared nested ContextMenu plus the existing list membership toggle path. Checkmarks refresh on each open, multiple memberships remain independent, and Create new list opens the existing bookmark chooser's inline name field. Suffix/group identity rules are unchanged. Caller redraw plus scheduled refresh synchronize bookmark art. Dynamic shared submenu entries use bounded pools and existing viewport placement, clipping, keyboard and dismissal behavior.

Lists Options and Refresh prices use shared PreferredWidth with anchored title/status space. Sidebar right-click and Options share action definitions, explicit clicked-list targets and the shared menu/confirmation shell. Right-click does not change selection; rename/icon/delete still target that list. Delete remains a separate confirmation. No broader redesign.

Focused submenu, Lists365, Browse, Shopping110, shared interaction and capture45 checks plus Lua5.1 syntax pass (synthetic). No full suite or simulator run. The existing `/tui dev capture auction candidate` route now has nine poses, including the new submenu: real saved list names against a labelled synthetic item, all mutations disabled. To capture actual checkmarks, manually open a real Browse item's Manage lists submenu and use passive `/tui dev capture auction live`. Verify add/remove/create and List header/sidebar menus natively. No purchase/post/cancel is required. After EACH run `/reload`, then `./tools/package_design_review.py --originals` (latest-only ZIP in test-output/design-system). Native appearance and owner acceptance remain pending; no merge or release.

## Final refinement candidate

Latest before evidence: `20261220-143804-e937716846c4`, 16/16 native captures. Browse overlap, empty filled-Sell inputs and sold countdowns are confirmed. Worst capture slice94.6ms/frame105ms is not a gameplay benchmark.

Shared compact chips now use regular sans typography and level-filtered counts. Browse dynamically measures identity/stat/price rows, reflows on resize and omits partial footer rows. Missing stat metadata no longer produces perpetual loading copy. Readable Actions controls replace clipped ellipses; Owned menus anchor to their invoking controls and sold rows omit countdowns/irrelevant actions.

Sell price defaults were removed from item-selection initialization during redesign. Cached/asynchronous Guidance now fills only the same untouched draft; manual edits and item switches invalidate defaults. Sell history used a local-only projection instead of Browse's working load/poll path. It now shares HistoryFor, with bounded cancellable polling and stale-callback checks. Filled fixtures refresh before applying price and invoke actual form arithmetic. Posting review uses separate label/value columns. Fee examples remain estimates, not native policy evidence.

ServerMarket.ResolveVariant centralizes exact matching against validated canonical upstream identities. Base identities and validated explicit deep links are supported. Native suffix/level/pet or extra upstream identity fields remain unmapped. One delivered record is not proof of a match; ambiguous identities remain unavailable without substituting base prices. The player-facing chooser is removed. Data contracts and existing Market consumers remain intact.

Focused syntax, Studio/interaction, Browse/history, Sell251, iteration197, Owned54/states22, action/modal and capture45 checks pass (offline/synthetic). No full suite or simulator sweep. Native after evidence is pending.

The existing candidate command now captures eight affected poses: chips, selected offers, chart loading, filled Sell/review, Owned availability/context/sold. Use `/reload`, `/tui ahpreview`, `/tui dev capture auction candidate`. For real Browse/Sell history and prices, manually prepare actual auctioneer data and use passive `/tui dev capture auction live`. Genuine input remains `/tui dev hover`. After EACH run `/reload`, then `./tools/package_design_review.py --originals`; output is `test-output/design-system/`. Package before starting another run.

Owner checks: physical1080p/ultrawide, real cached/late recommendation and manual edits, real exact/unavailable history, menus and physical hover, Get total then cancel. No transaction required. Approval remains closed; no release, merge or further migration.

Scope: the owner's pasted v2.4 experience request, three approved reference layouts and subsequent protected-purchase error. Continue `feat/style-engine`; no release, version bump, other feature migration or saved-data migration. Reference images are development-only in [auction-ux-reference](auction-ux-reference/). Their text, prices and oversized controls are illustrative; runtime art, type, density and safeguards remain the shared Quiet Forged system.

## Previous native evidence and source identity

Reviewed `TwichUI-v2.4-auction-candidate-native-review-20261220-131704-b442d5137c5a-focused.zip`: 15 acknowledged native captures, physical 3440×1440, effective UIParent scale approximately 0.64, no settle timeout, zero reported font mismatches. Report revision `v2.4-ah-parity-fc3de5ba8e9cb9052e4f9206b26804592c55a12c` matched both this checkout's Test Lab metadata and the installed copy before this iteration. The ZIP's `b442…` package digest is not the source revision. The iteration will receive a new content revision on deployment.

The reported zero blocked actions/errors did not prove purchases were working: the prior observer excluded the `TwichUI_Workshop` addon name. That attribution is fixed. Previous synthetic hover captures also did not prove real pointer handling. The 50 ms worst capture callback/59 ms frame interval and nine cooperative overruns describe the capture, not steady-state gameplay performance.

## Shared presentation and actual pointer handling

- `design/Components.lua:C.RowState` used an intrinsically transparent `C.Fill(...,0)` wash, then faded its object alpha to 0.18. Multiplication left the wash invisible. Its intrinsic alpha is now one; the common context fader supplies the actual 0.18 wash. Stripe opacity had the same zero-alpha defect. Studio and production share this renderer and timing.
- `C.PointerInside` corroborates recycled-row hover through native `GetMouseFoci` ancestry when supplied, with a documented rectangle fallback. `Workshop/Style.lua:UI.Hover` explicitly enables row mouse input, follows nested controls, preserves tooltip dispatch, and reads the shared pointer test when rebinding. Item-icon frames are mouse-transparent. Shared lists explicitly clip children, including partial bottom rows. The old Browse chooser's held-hover OnUpdate loop was removed: closing a chooser returns to the real hit target, including neighbouring rows.
- `C.BindInputFocus`/`C.FocusOutline` sample the actual text-field/neutral/primary raster geometry with eight border pieces. Caps derive from the control height, matching the original three-slice renderer. The transparent middle is omitted; restrained additive moonlight tint follows the existing silhouette, without changing hit bounds or adding a rectangular line. Blur, hide and disable clear it. Borders are lazy until first focus, avoiding eight unused textures per pooled row/control.
- `C.EmptyState`, `C.DataState`, `C.ListMarker`, `C.HeaderSurface`, `C.HeaderFeedback`, `C.SortIndicator`, `C.Modal` and shared scrollbars retain presentation ownership. Scrollbars suppress subpixel overflow; the chooser includes the scroll viewport's inner padding so a few entries fit without a near-full active thumb. Menu width measures names up to a bounded maximum.
- `C.BindReveal` reuses context faders for a brief 90–100% opacity reveal. Inputs work immediately; reduced motion settles immediately and hiding stops the effect. Sell, the Browse inspector and the Studio container specimen use it. There is no new animation framework or recurring owner timer.
- The Controls gallery wraps the Hourglass still/moving caption and demonstrates compact/spacious bookmark memberships plus pressed, focused and disabled states. Its focused-field reference is explicitly script-driven; the separate guided observer supplies genuine input evidence.

All six forged-bookmark TGAs remain unchanged. No new runtime artwork or sound was generated. The actual supplied Alegreya and Source Sans 3 assignments remain in the common theme. Native item/comparison tooltips and required Blizzard warning dialogs intentionally keep their native renderers.

## Browse, Sell, My Auctions and Shopping

Browse retains its normal search/category/results workflow. Exact-item inspection collapses the category pane, preserves Back query/filter/category/sort/selection/scroll state, and gives the offers table more room. Names/icons are omitted only when normalized identity and visible name/quality/icon metadata agree; differing variants remain explicit. Native item-search quantity means availability, not a stack multiplier. The existing `priceEach`/`purchaseQty` contract is preserved; a representative item buyout is never multiplied by availability. Commodity quotes remain tier-aware and explicit. Offer sorting reorders loaded offers, including refreshed pages, while normal Browse retains its server/local sort semantics.

The inspector combines selected item/quality/bookmark, price/availability/buyout, a compact 14-day observed-history plot and the guarded primary action. No item means one illustrated explanation without dead chart/actions. The former Compare control only scrolled the inspector: no comparison model was removed. Item Advisor tracking is distinct from saved lists. Its Auction House integration was subsequently removed at owner request; shared Workshop tracking and existing data remain intact. Bookmark memberships and the real chooser remain. Refresh uses one indicator near retained data. Measured filter/header labels and a dedicated wrapped stat strip avoid truncation/overlap, including a bounded second layout pass after category collapse.

Sell has inventory search/Recommended filter, a focal selected-item form with immediate aligned economics/review, and a responsive current-market column that stacks when space is limited. Selecting the same item or receiving asynchronous suggestions does not overwrite edits. Suggested price and explicit comparable-price copy retain their distinct provenance. Aggregate tier value is omitted from the default table and retained as tooltip evidence; it is never a buyable stack. Empty Sell uses the shared illustrated state, with form/context hidden. The existing confirmation modal receives the same unit/quantity/duration/gross/commission/deposit/net breakdown as the form. Fixture confirmation stays disabled.

My Auctions has compact truthful summaries, Active/Sold/All controls, search/refresh, a full-width sortable table and a responsive selected-action dock. Cancel/repost remain explicit and guarded; sold gross is not called settled incoming mail. Coarse native time buckets remain coarse. A visible-page 30-second clock replaces the one-second update. Context menus, listeners and clock are released on hide. Missing deposit amounts are reported as unknown, including cancellation loss.

Shopping changes are limited: a known positive empty plan, unavailable plan and filtered-empty result are distinct common states. Irrelevant detail/acquisition controls disappear; Workshop return remains available. Populated labels/actions use measurement and wrapping. Workshop planning/source/stock behavior is preserved.

## Market and economics

The Market navigation destination and Open Market buttons are removed. `ViewMarket.lua:A.OpenMarket` is a normalized historical compatibility redirect into Browse, retaining explicit local/server source and exact variant while stripping live-operation flags. The inline variant selector reuses `ServerMarket.Variants`; an exact suffix never silently borrows a base price. Bridge, MarketData, ServerMarket, caches, data files and profitability consumers remain. The old longer-window/summary/scoped capabilities remain service APIs; the visible inline plot intentionally uses the approved compact 14-day view. The header badge says Reference, and its tooltip explicitly distinguishes external observations from live listings.

See [Auction Economics audit](auction-economics.md). The fee defect was a disconnected path: SellData.Draft populated gross/native deposit but never commission or net, while the legacy verified-cut table intentionally stayed empty. The existing Fees service now supplies pure integer-copper quotes with grouping, policy/provenance, confidence, unknown and mismatch states. Known NPC house estimates no longer remain permanently unverified. Native deposits remain authoritative and mandatory for posting; measured commission estimates remain labelled. Rounding is per actual listing; successful net excludes the refundable deposit, which is separate upfront cash. No sale or mail collection was automated to validate the policy.

## Protected commodity purchase correction

The supplied error reached `StartCommoditiesPurchase` through a nested generic pcall/profiling path while opening a review, with an extra unit-price argument. The local Forever source is branch `forever`, version 1.60.1.71542: generated documentation declares a restricted two-argument quote function, while the shared native mixin still contains an older third argument. This discrepancy and dispatch path were corrected; the stack alone does not establish which restriction caused the native block.

`Actions.RequestBuy` now opens a review without automatically reserving a quote. A separate Get total click invokes the documented two-argument API directly; authoritative quote receipt still requires a later explicit purchase confirmation. Quote/Confirm avoid the generic profiling/pcall trampoline; pure validation remains guarded. No secure macro, taint-clearing trick or restriction bypass was added. Matching synchronous or delayed blocked/forbidden events stop the owned attempt, release its timer/listeners and disable retries for that mode for the session. An unreturned direct call resolves to unknown at the existing bounded deadline; it cannot authorize a retry. Success sound only follows correlated native completion, never opening a review or requesting a quote. Actual client permission remains unverified: removal of wrappers is not proof the game permits the call.

## Focused verification

Lua 5.1 syntax and targeted shared Studio/interaction/color, production pointer/geometry, Browse/Back/sort, Sell, Owned, Shopping, Lists/chooser, transaction/modal, economics/reference and Test Lab checks pass. Two narrow economic mutations were killed. Collector checks cover latest-run pairing and preservation of exact native bytes, including passive/guided naming. No comprehensive simulator, release gate or actual transaction sweep was run. Updated simulator routes were syntax checked only.

Cold-start work was reduced by lazy focus art; financial input updates reuse cached chart/context work. Shared layout evidence yields cooperatively during scans. The revised capture actually closes the preview to record owned faders/loading/overlay/listener/controller state, then restores navigation, geometry, raw Sell draft strings and Browse/history state. Those gauges do not claim visibility into every global game timer. Native performance still needs the next run. The older intermittent first-scroll/refresh missing-render issue remains an investigation rather than a claimed fix.

## Owner native review and ZIP commands

The owner starts native runs; there is no out-of-process game control. First `/reload` the locally deployed candidate, close the live auctioneer, open `/tui ahpreview`, then run:

```text
/tui dev capture auction candidate
```

This takes 16 focused, settled screenshots through the existing collector: local Browse availability, scrolled variants/sort, selected offers, chooser, chart loading, refresh/dropdown, Sell empty/filled/review, Owned real availability/active/context/cancel/sold fixture, Shopping and Studio focus/marker states. Synthetic rows, fee examples and script-driven states are labelled. Fixtures never execute a transaction, alter memberships or write production preferences.

After EACH completed run use `/reload`, then from the checkout:

```bash
./tools/package_design_review.py --originals
```

The unique full-resolution ZIP, structured diagnostics and visual index go in `test-output/design-system/`. Package each run before starting the next; the collector intentionally selects only the latest run and refuses stale/unpaired screenshots.

For a populated REAL integrated Browse screenshot, manually open the actual Auction House and load the desired results, then use `/tui dev capture auction live`. This is one passive capture: no navigation, live request or transaction. It refuses an active transaction review. Real data availability is not fabricated.

For genuine pointer/focus evidence with populated rows shown, use `/tui dev hover`. Follow the bounded F9/countdown prompts across row center, icon, numeric columns and bookmark, selected/unselected rows, scrolling, tooltip, search focus and blur. The observer never invokes OnEnter/SetHot/SetFocus. Four hover/leave/focus/blur images are taken only when corroborated by native state; missing coverage remains pending. `/tui dev hover stop` cancels; `/tuilab modern stop` stops automatic capture. Package this run separately with the same command.

For the reported commodity error, manually open a normal purchase review, choose Get total and cancel after inspecting the quote; a purchase is not needed to test quote permission. If blocked, use the Blizzard Auction House and retain the new stack/blocked evidence. Do not treat offline tests as proof of protected-call permission.

The previous physical 3440×1440 run is before evidence. The new UX, actual input, quote permission, real fee/deposit/settlement reconciliation and physical 1920×1080/3440×1440 remain pending. Run a second physical resolution only when convenient; no simulated size is labelled native. Keep the v2.4 owner-approval gate closed.
