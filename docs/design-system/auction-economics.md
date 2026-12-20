# Auction Economics: candidate investigation

The permanent unknown commission was an integration gap: `auction/SellData.lua:Draft` only called `W.Sell.Proceeds` (gross) and the native deposit APIs. It never called the existing `W.Fees` service or assigned `fees`/`net`. `Prices.CUT` is deliberately empty, and the existing planning fee/ledger logic was separate from the live draft. A native deposit could therefore appear while commission stayed unknown forever.

`TwichUI_Workshop/Fees.lua` remains the central service, also exposed as `R.AuctionEconomics` once Workshop loads. Its existing planning preferences and saved-data contract are unchanged. `Quote` is independent of the planning “do not deduct” preference, since a live posting still has real costs. `SellData.Draft` supplies the actual listing structure and native deposit. It exposes `economics`, `fees` and `net`; a policy estimate never replaces the native deposit required to submit a valid posting.

## Client/source evidence

Read-only audit used the local `wow-ui-source` **forever** branch at `d3c9f5a26`:

- `Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua`: `CalculateItemDeposit(ItemLocation, durationIndex, quantity)` and `CalculateCommodityDeposit(itemID, durationIndex, quantity)`, both nil-able copper returns. No commission-rate or active-house-rate getter was found in that API.
- `Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseItemSellFrame.lua:GetDepositAmount` and its commodity counterpart call those signatures. Existing whole-silver quote rounding remains intact.
- `Blizzard_AuctionHouseSellFrame.lua` builds three ordered native duration labels. The service only applies the reported faction duration estimate if the current labels confirm 2/8/24 hours; native deposits remain authoritative.
- `UnitDocumentation.lua:UnitFactionGroup` plus the existing Workshop native-NPC market reader establish the read API. `CurrentHouse` requires an active native auctioneer context and reads **npc**, never player faction or an external market's side. Explicit Alliance/Horde identify faction; explicit Neutral/Blackwater identify neutral. Missing, secret, unreadable or other values remain unknown with a reason.

The [primary measured Forever report](https://wowfah.com/reports/wow-forever-auction-house-fees-measured) supports 5% faction and 15% Blackwater commission, floored per sale, and a one-copper minimum deposit. It does **not** map deposit rates to durations. The [reported faction duration mapping](https://www.wowhead.com/forever/news/auction-house-minimum-deposit-reduced-to-1-copper-in-wow-forever-383917) is treated as an estimate, not native confirmation. Blackwater duration mapping is deliberately not inferred from the three observed rates. No-vendor-value items require native deposit evidence; native zero is valid.

## Quote contract

`F.Quote{house, gross, listingCount=1, listingGross, quantity, itemsPerListing, vendorEach, durationHours, nativeDeposit, nativeCommission, settlement, policy}` is pure and bounded. `gross` is aggregate copper. More than one separate auction requires its explicit `listingGross`; commission rounds on each auction before aggregation. `groupingKnown=false` preserves gross and any valid native deposit but refuses to invent commission. `CurrentHouse()` returns a descriptor with kind/source or a precise unknown reason.

Outputs include `gross`, `commission`, `rate` (fraction), `netIfSold`, `depositDue`, `depositReturn`, `depositLoss`, per-field source/confidence, policy ID and mismatch observations. A native quote wins over an estimate. Commission is labelled `measured-estimate`; the audited native API has no commission getter. The optional explicit nativeCommission input is for a caller with authoritative evidence, not an invented client function. Unknown costs remain nil, never a fabricated zero.

Five items at 275 copper sold together: gross 1375, faction commission 68, earned net 1307. Five separate 275-copper sales: aggregate commission 65, earned net 1310. Future partial commodity sales may round differently, so whole-posting proceeds remain an estimate. Refundable deposit is separate: a one-copper deposit is due upfront, returned after a successful sale, or lost on cancellation/expiry; it is not deducted from earned net twice.

The shared planning `F.CutOf` now uses integer floor arithmetic, so existing profitability consumers of the same service agree. `Prices.Cut` retains its explicitly separate legacy estimate/reference contract; new Auction Economics does not use it. Ledger corroboration now requires the exact floored per-sale fee, rather than accepting a one-copper discrepancy. Settings, ledger schemas and completed money records are not changed.

Optional `settlement={gross,commission,depositReturn,collected}` is accepted only if `gross + depositReturn - commission == collected`. Outputs distinguish actual earned proceeds from collected cash and the deposit refund. No current/sold listing is silently treated as settled mail.

## Focused verification and native review

Unit-tested: `test_auction_economics.lua` (550 deterministic/reference checks), existing `test_workshop_estimate.lua`, syntax, and two focused economic mutations (aggregate-before-rounding and policy-overwrites-native-deposit) both killed. These are synthetic checks, not native rate verification. No transaction or mail collection was executed.

Owner-directed, read-only native follow-up:

1. At a normal faction auctioneer, select a real eligible bag item and change quantity/duration without posting. Confirm deposit against Blizzard's native preparation display; check commission is labelled estimated, the identified house source is native, and earned net excludes the refundable deposit.
2. Repeat at Blackwater if convenient; do not force a neutral rate when NPC faction is unresolved. Capture the unresolved reason if encountered. Native zero/minimum/whole-silver quotes and any model mismatch should be retained in diagnostics.
3. When a naturally occurring completed sale exists, inspect its existing seller invoice or already-recorded Gold Ledger settlement. Compare each transaction's gross, commission, returned deposit and collected cash. Do not post a test auction, collect mail automatically, intercept mail or write a synthetic settlement to SavedVariables. Absent completed mail remains unverified.

Native fee behavior, Blackwater identity tokens, locale duration-label recognition and real settlement reconciliation remain pending. They must not be reported as passed from this offline test suite.
