# Quiet Forged v2.4 initial migration audit

> Current Auction House experience iteration: [UX audit and native review commands](auction-ux-iteration.md) supersede the older 15-pose sequence below with the focused 16-pose route, passive live capture and genuine guided pointer/focus observation. Owner approval remains pending.

The owner approved Quiet Forged on December 20, 2026. Auction House and Reminders are the authorized production validation surfaces. Design Studio remains a permanent optional Test Lab tool. Acceptance of the migrated interfaces and release remains pending native review.

| Area | Existing infrastructure | Integration decision |
| --- | --- | --- |
| Tokens and typography | Chronicle Style, Look, FrameLook, CraftLook, MenuStyle, SettingsMaterial, DesignTheme | Keep approved DesignTokens/Theme authoritative for the two consumers. QuietForged adapts existing frames through approved factories. Retain existing adapters for their other consumers. |
| Auction controls | Workshop Style, auction Components, pooled List/Hover | Scope an Auction Style adapter to Auction views. Preserve data bindings, pooling, sorting, money formatting and transaction ownership. |
| Reminder configuration | SettingsWidgets/Material, Reminders editor/designer/preview | Use reminder-scoped adapters. Preserve rule edit sessions, validation, Apply/Cancel and saved appearance overrides. |
| Fonts and media | modules/Media, DesignTheme audit, artwork/Catalog | Reuse media resolution and supplied fonts. Semantic UI audio uses the existing registry. Gameplay alerts retain their existing choice contracts. |
| Interaction/motion | Look.Motion and DesignTheme contexts | Reuse faders and approved states. Owner hide stops context animation and floating children. |
| Floating surfaces | DesignComponents.Floating/OpenFloating, existing dynamic menus | Preserve dispatch, hierarchy and screen placement while applying the shared visual treatment. |
| Scaling/layout | FitToScreen, feature responsive reflow, DesignTheme pixel utilities | Preserve feature geometry and responsive layout. Validate physical 1920×1080 and ultrawide with scale recorded. |
| Lifecycle | feature subscriptions, frame pools, context stop | Cache skins and preserve existing reuse, disable and combat semantics. |
| Diagnostics | Test Lab Runner/Report/Live, BugGrabber delta, Perf/Diagnostics addon | Reuse native screenshot acknowledgement and scratch export. Record FPS, memory, feature snapshots and revision. These contracts can support future Support Center work. |

## Capture reliability

Initial Design Studio scroll/refresh captures intermittently lose logically visible table elements. Repeated poses render correctly and the owner reports correct manual behavior. Keep this open as a capture/rendering reliability investigation during actual Auction House validation. Logical counts alone cannot certify pixels.

## Native evidence

Baseline and candidate must run on their corresponding deployed builds at the same resolution, scale, scene and interface state. A phase label records the owner's intent; build revision identifies the source. The available Design Studio screenshots do not establish a production pre-migration performance baseline. Production baseline, candidate performance, physical 1080p/ultrawide and manual interaction remain pending owner-started runs.

For Auction review, close the live auctioneer interface, then open the independent preview with `/tui ahpreview` through its existing consent workflow. Run `/tui dev capture auction candidate`. The focused 15-pose sequence includes actual local Browse observations (or explicit unavailable evidence), a scrolled variant/stat fixture with ascending sort, descending selected/hovered rows and bookmark states, the actual list chooser, chart loading, refresh/close hover, the actual category dropdown, Sell background and disabled-confirm posting review, nested native tooltip availability, Shopping, and four isolated Studio references (ascending table, descending/close hover, bookmarks and modal). Synthetic rows and quotes are labelled. No live search, posting, buy or cancellation is automated. The sequence restores prior preview page, window geometry, Browse state and any existing Sell draft; fixture caches are invalidated on restore.

Local observations are real saved data, not a new live auctioneer result. A populated integrated Browse capture still requires the owner's actual auctioneer state; missing data and unsupported pointer/tooltip states are reported rather than fabricated. The capture uses supported script-dispatch hover poses, not external cursor automation.
Reminders retains `/tui dev capture reminders candidate` for three captures of the current page or rule builder. Both entry points load the optional Test Lab automatically. Use `baseline` in place of `candidate` only on a baseline build. Repeat captures at the actual physical 1920×1080 and ultrawide resolutions. Mocked window geometry checks are recorded separately from physical screen tests.

After each run use `/reload`, then `./tools/package_design_review.py --originals`. The latest-run collector supports both Design Studio and production reports with full-resolution original bytes. Package each interface before another run, since scratch evidence retains the latest report per suite. `/tuilab modern stop` cancels capture. The probe reads the current interface and performs no auction transaction or reminder edit.

## Implemented validation and outstanding approval

The Auction migration reuses one scoped presentation adapter across Browse, Shopping, Sell, Owned, Lists and Market. The Reminders migration reuses scoped configuration materials, rule-builder and preview framing, while preserving explicit saved gameplay fonts/colors and the existing edit transaction. Shared controls retain native input and existing pools. Automated checks cover production adapter use, all Auction pages, reminder rule preservation and frame reuse, sound preference/rate-limit behavior, shared factory reuse and latest-run native pairing. These are offline checks. Owner-started native screenshot, real 1080p/ultrawide layout, sound audition and baseline/candidate performance comparison remain pending.

## Auction House component refinement

The first native Auction screenshot exposed legacy Chronicle dropdown backgrounds and ornamental native scrollbar ends. Auction dropdown triggers now originate in the shared matte factory; navigation uses the approved sliced slate selection and restrained indicator, category selections use the warm token, and category labels use warm ivory. Native rails are retired as complete objects in favor of shared scrollbars. Browse uses the comfortable 44-logical-unit row token; feature-specific two-line tables retain sufficient space. The Uncollected action has a wider toolbar allocation and category expansion uses authored chevron artwork.

Focused offline checks cover weapon/armor required/item-level column rules, unknown numeric values, name/price/quantity/level sort directions and label synchronization, row ownership, callback preservation, retired native rail suppression and geometry at simulated 1920×1080 and 3440×1440. These geometry checks are synthetic. Physical client runs at both resolutions and owner approval remain pending.


## Shared-component parity pass

The divergence was presentation ownership, rather than missing color tokens:

| Before | Shared source and current callers |
| --- | --- |
| Studio Table had an immediate 18% hover wash, while Production.Row implemented its own 65% transition and selection. | `design/Components.lua:C.RowState` now owns both states and the context fader. `design/Production.lua:Q.Row` delegates; `Workshop/Style.lua:UI.Hover/List` retains pooling and item tooltip dispatch, resets visual state on rebind. Browse, Shopping, Lists, Sell competition, Owned and Market reuse it. |
| Browse header FontStrings appended Unicode arrows, unlike Studio's authored chevron. | `C.SortIndicator` serves Studio Table and `auction/ViewBrowse.lua:SyncHeads`. Existing server/local sort decisions remain in SortBy/OrderBrowseRows. Measured level captions and reserved price/quantity gaps avoid clipping; optional gear columns are retained. |
| The native fixture bypassed SyncStrip, leaving the old stat chips visible over a relocated first row. | `ViewBrowse.lua:RenderVisualReview` now calls SyncStrip, clears inappropriate strips, measures wrapped chips, and moves the shared `C.HeaderSurface`, headings and viewport beneath the dedicated strip. Synthetic stats never query fake item IDs. |
| The titlebar wrapped a legacy small Close constructor; transaction review used an inline-looking card. | `C.CloseButton` is used by Studio and AH window/overlays. `design/Interaction.lua:C.Modal` uses `C.Floating`, parent-only blocking scrim, explicit actions and correct nested levels. Actual `auction/Debug.lua:BuildReview/ReviewAction` and QuickBuy use it, not just capture previews. |
| Some loading paths retained SpinnerTemplate and empty details used the generic unknown icon. | Shared Loading now supplies header, chart and action indicators; DataState is shared by Studio Table and AH empty-table loading. Chart polling is cancelled/invalidated on hide. Meaningful guide/supply/bag/scales art replaces known empty placeholders through `auction/Components.lua:A.DetailArt` and the shared icon renderer. |
| The old AH bookmark was independently rendered. | `design/ListMarker.lua:C.ListMarker`, registered centrally by Tokens and core TOC; `auction/ListsMenu.lua:A.Bookmark` adapts the original membership/chooser behavior. Six runtime TGAs retain exact supplied hashes. Source/approved references remain development-only under `forged-bookmark-v1.3/`. |

Floating surfaces reuse eight fixed-corner slices of the approved neutral-control artwork around an opaque charcoal body; rails stretch on one axis. No new border artwork or procedural line replaces the approved raster. Everyday menus share placement/layering and dismissal without taking window modality. Studio's posted-review specimen uses the same modal shell.

Intentional differences: native Blizzard item/comparison tooltips and required native warning dialogs retain their own renderers; feature controllers still own sorting, data requests, virtual pools, transaction validation and settings. Other Workshop interfaces keep their existing style family. Long item names may ellipsize with their native full-name tooltip. Physical 1920×1080/3440×1440, visual border joins, animation appearance, actual input and integrated live Browse remain pending owner review of this deployment. Synthetic geometry and handler tests cannot certify them.

Focused offline verification passes: shared Studio/interaction factories, 15-pose production setup, modal lifecycle/read-only safeguards, integrated sort semantics, list membership/chooser recycling, Auction lifecycle, Sell preparation, Owned states and Test Lab. Existing initial-scroll/refresh missing-render investigation remains open; fixing the stale fixture strip is not a claim to have resolved that separate native rendering issue. No comprehensive simulator or release sweep was run for this iteration. The v2.4 owner-approval gate remains closed.
