# Legacy Auction House: dependency audit (V2.5)

Owner brief, 2026-12-23, sections 5 and 6. Audited at `f0a6eeff` by searching every source, manifest, tool and test for
each file, table and setting key. Nothing here is verified in the client.

## Two implementations

| | Legacy | Current (protected) |
| --- | --- | --- |
| What | "Sell from Bags", a fourth tab on Blizzard's window | TwichUI Auction House (browse, shopping, lists, sell, My Auctions, market) |
| Code | `!!!TwichUI/auction/Window.lua`, `Scan.lua` | `!!!TwichUI/auction/Host.lua`, `Build.lua`, `TwichUI_Workshop/auction/*` |
| Switch | `modules.auctionPosting` (on by default) | `ui.auctionDebug`, "Use TwichUI Auction House (Experimental)", off by default, on the Workshop page |

**Player-facing consequence:** the legacy tab was on by default and the current Auction House is opt-in. After removal, a
player who has not turned the current one on sells through Blizzard's own Sell tab.

## Remove

| Item | Why it is obsolete |
| --- | --- |
| `auction/Window.lua` (tab, bag list, posting form, sample renderer, hooks on `AuctionHouseFrame`, `AUCTION_HOUSE_CLOSED` reset) | The legacy UI itself |
| `auction/Scan.lua` (`R.AuctionScan`, one-item search) | Only `Window.lua` ever starts a search. The other uses are "is it busy" guards |
| `R.AuctionScan` / `R.AuctionWindow` guards in `Host.lua`, `Workshop/Scan.lua`, `Workshop/Auto.lua`, `auction/Actions.lua` | Nil-safe checks for the removed code |
| `Define("auctionPosting")` refresh hook, diagnostics status row | Nothing to refresh or report |
| "Auction House" settings category (`pages/Auction.lua`, its Settings Center view and posting sample) | Its two switches were the legacy tab and mailbox gold, which moves to Gold Ledger |
| Tests of the removed code (`test_auction_window.lua`, the search half of `test_auction_price.lua`), busy-guard cases and one mutation anchor | Test removed behaviour |

The current Auction House's settings stay where they are (Workshop page, Selling tab), so no Auction House card is needed.

## Keep

| Item | Why |
| --- | --- |
| `auction/Price.lua` | `SellData.lua`, `Actions.lua` and `Debug.lua` use `Suggest`, `Check`, `VendorPlan`, `VendorCheck`, `VendorQuestion`. Unused helpers in it were left: the file is small and shared |
| `auction/Host.lua`, `Build.lua`, all of `TwichUI_Workshop/auction/` | Current Auction House |
| `auction/LedgerAuction.lua` | Attributes the current Auction House's transactions to the ledger |
| `auction/Ledger*.lua`, `Mail.lua`, `Vendor.lua` | Gold Ledger recording and the mailbox total; only the folder name is historical |
| `TwichUI_Workshop/AuctionButton.lua`, market, pricing, history and storage services | Price scanning and data, independent of the legacy tab |
| `media/auction/vendor-warning*.tga`, `categories/`, bookmarks | Used by the current Auction House |
| `auctionHouse` icon | Used by reminders, the tooltip designer and others |
| Card art `Cards/auction.tga` | Scales, coins and a ledger book: renamed to `goldLedger.tga` |
| `modules.auctionPosting` default (`Core.lua`), its entry in the sharing group and in the curated layout | Saved profiles, older shares and layouts carry the key. It is now inert and nothing deletes it |
| Sharing group id `auction` | Protocol compatibility. Only its label and page change |
| `workshopAutoScan` | A dormant stored switch in the same sharing group; unrelated to the legacy tab |
| Legacy name in historical evidence under `docs/evidence/` | Records of past runs |

## Commands and slash entries

None were specific to the legacy tab. `/tui ahpreview` and `/tui ahdebug` belong to the current Auction House.

## Gold Ledger

The collected-mail-gold switch now has its own page under Inventory & Economy (`pages/GoldLedger.lua`, route `goldLedger`;
the old `auction` route opens it). The setting key `modules.mailGoldSummary` and `TwichUILedgerDB` are unchanged. The page
states only what the recorder does: it records while Workshop is on, and the mail total is a chat line that is not saved.

Native evidence still needed: the Gold Ledger page (in the acceptance capture as `gold-ledger`), and one visit to the
current Auction House (browse, sell, My Auctions) after the removal.
