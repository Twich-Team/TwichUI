-- Auction posting: comparable listings, the suggestion and the posting checks
-- (auction/Price.lua), used by the Auction House sell page.
local env = setmetatable({}, {__index = _G})
env._G = env
env.TwichUI = {}
local function Load(file)
  local chunk = assert(loadfile(ROOT .. file)); setfenv(chunk, env); chunk("!!!TwichUI", {})
end
Load("auction/Price.lua")
local P = env.TwichUI.AuctionPrice

-- Commodities: per unit; your own share doesn't count; ties add up.
local c = { { unitPrice = 1500, quantity = 10, numOwnerItems = 10 },   -- all yours
            { unitPrice = 1240, quantity = 40, numOwnerItems = 0 },
            { unitPrice = 1240, quantity = 25, numOwnerItems = 5 },
            { unitPrice = 1300, quantity = 5,  numOwnerItems = 0 } }
local s = P.SummariseCommodities(c)
assert(s.lowest == 1240 and s.lowestQuantity == 60, "lowest and its quantity")
assert(s.comparable == 3 and s.own == 1 and s.found == 4)
assert(c[1].status == "own" and c[2].status == "match")
local sg = P.Suggest(s, true)
assert(sg.price == 1240 and not sg.limited and not sg.rounded, "matches, never undercuts")
sg = P.Suggest(s, false)
assert(sg.price == 1300 and sg.rounded, "rounded up to whole silver")

-- An item listed only by you: nothing to compare with.
s = P.SummariseCommodities({ { unitPrice = 900, quantity = 3, numOwnerItems = 3 } })
assert(s.lowest == nil and P.Suggest(s, true) == nil)

-- Equipment: only the same item level and suffix compare; bid-only and your own are counted, not used.
local target = { matchVariant = true, itemLevel = 25, itemSuffix = 1040 }
local items = { { itemLevel = 25, itemSuffix = 1040, buyout = 50000, quantity = 1 },
                { itemLevel = 25, itemSuffix = 1041, buyout = 20000, quantity = 1 },  -- other suffix
                { itemLevel = 28, itemSuffix = 1040, buyout = 10000, quantity = 1 },  -- other level
                { itemLevel = 25, itemSuffix = 1040, buyout = nil, minBid = 100, quantity = 1 },
                { itemLevel = 25, itemSuffix = 1040, buyout = 30000, quantity = 1, own = true },
                { itemLevel = 25, itemSuffix = 1040, buyout = 45000, quantity = 1 } }
s = P.SummariseItems(items, target)
assert(s.lowest == 45000, "cheapest of the same variant, not the cheaper other variants: " .. tostring(s.lowest))
assert(s.comparable == 2 and s.otherVariant == 2 and s.bidOnly == 1 and s.own == 1)
assert(items[2].status == "variant" and items[4].status == "bid" and items[5].status == "own")
sg = P.Suggest(s, true)
assert(sg.price == 45000 and sg.limited, "two comparable listings is a thin basis")

-- Non-equipment items compare on the item alone.
s = P.SummariseItems({ { itemLevel = 1, buyout = 700, quantity = 5 }, { itemLevel = 9, buyout = 650, quantity = 2 } },
  { matchVariant = false })
assert(s.lowest == 650 and s.comparable == 2)

-- Posting checks.
local ok = { price = 1200, quantity = 5, maxQuantity = 20, copperAllowed = false, deposit = 300, money = 10000 }
assert(P.Check(ok) == nil)
local function With(k, v) local t = {} for a, b in pairs(ok) do t[a] = b end t[k] = v return t end
assert(P.Check(With("quantity", 0)) and P.Check(With("quantity", 21)))
assert(P.Check(With("price", 0)) and P.Check(With("price", P.MAX_PRICE + 100)))
assert(P.Check(With("price", 1250)), "copper refused where the auction house takes whole silver")
assert(P.Check(With("copperAllowed", true)) == nil and P.Check(With("price", 1250)) ~= nil)
local cp = With("price", 1250); cp.copperAllowed = true
assert(P.Check(cp) == nil, "copper fine where allowed")
assert(P.Check(With("money", 299)), "deposit must be affordable")

---------------------------------------------------------------------------
-- Listed price against vendor value: both in copper for one auction, on the same number of items.
local function Money(v) return v .. "c" end
-- A commodity is one auction of `quantity` items priced each x quantity; an item is `quantity` auctions of one.
local plan = P.VendorPlan("commodity", 5, 8, 10)
assert(plan.auctions == 1 and plan.items == 5 and plan.buyout == 40 and plan.vendorEach == 10)
local c = P.VendorCheck(plan)
assert(c.status == "below" and c.vendor == 50 and c.vendorTotal == 50 and #c.low == 1 and c.low[1].kind == "buyout" and c.low[1].price == 40,
  "5 at 8 each is 40, against 5 x 10 = 50, not against one item's 10")
plan = P.VendorPlan("item", 3, 8, 10)
assert(plan.auctions == 3 and plan.items == 1 and plan.buyout == 8)
c = P.VendorCheck(plan)
assert(c.status == "below" and c.vendor == 10 and c.vendorTotal == 30 and c.low[1].total == 24, "three auctions, each judged on its own")
-- exactly the vendor value is not below; above is fine
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 10, 10)).status == "ok")
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 11, 10)).status == "ok")
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 9, 10)).status == "below")
assert(P.VendorCheck(P.VendorPlan("commodity", 1, 9, 10)).vendor == 10)
-- not known yet is neither zero nor safe; known zero is nothing to compare
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 8, nil)).status == "unknown")
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 8, nil)).vendor == nil)
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 8, 0)).status == "none")
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 8, -1)).status == "unknown", "nonsense is not a value")
assert(P.VendorCheck(P.VendorPlan("commodity", 5, 8, "10")).status == "unknown")
-- empty or invalid input is for the usual checks, not a vendor message
assert(P.VendorPlan("commodity", 5, 0, 10) == nil and P.VendorPlan("commodity", 5, nil, 10) == nil)
assert(P.VendorPlan("commodity", 0, 8, 10) == nil and P.VendorPlan("commodity", 1.5, 8, 10) == nil)
assert(P.VendorPlan("item", 2, -4, 10) == nil and P.VendorPlan("item", 2, 8.5, 10) == nil)
assert(P.VendorCheck(nil) == nil and P.VendorCheck({ auctions = 1, items = 1, vendorEach = 10 }) == nil)
-- bid and buyout: either low, or both; an absent buyout is not a zero buyout
local two = { auctions = 1, items = 5, vendorEach = 10 }
two.bid, two.buyout = 40, 90
c = P.VendorCheck(two)
assert(c.status == "below" and #c.low == 1 and c.low[1].kind == "bid", "low bid with a higher buyout")
two.bid, two.buyout = 40, nil
c = P.VendorCheck(two)
assert(c.status == "below" and #c.low == 1 and c.low[1].kind == "bid", "low bid, no buyout")
two.bid, two.buyout = nil, 40
assert(P.VendorCheck(two).low[1].kind == "buyout")
two.bid, two.buyout = 40, 45
c = P.VendorCheck(two)
assert(#c.low == 2 and c.low[1].kind == "bid" and c.low[2].kind == "buyout", "both, bid first")
two.bid, two.buyout = 50, 50
assert(P.VendorCheck(two).status == "ok", "equal is not below, for either")
two.bid, two.buyout = 0, nil
assert(P.VendorCheck(two) == nil, "a zero bid is not a price")
-- words: the page's and the question's
c = P.VendorCheck(P.VendorPlan("commodity", 5, 8, 10))
local w = P.VendorWords(c, Money)
assert(w.title == "Below vendor value" and w.detail == "Buyout: 40c per stack · Vendor: 50c per stack", w.detail)
assert(w.tip == "This auction could sell for less than you would receive from a vendor.")
two.bid, two.buyout = 40, nil
w = P.VendorWords(P.VendorCheck(two), Money)
assert(w.title == "Starting bid is below vendor value." and w.detail == "Starting bid: 40c per stack · Vendor: 50c per stack", w.detail)
two.bid, two.buyout = 40, 45
w = P.VendorWords(P.VendorCheck(two), Money)
assert(w.title == "Bid and buyout are below vendor value" and w.detail:find("Starting bid: 40c · Buyout: 45c", 1, true), w.detail)
local text = P.VendorQuestion(c, "[Linen]", Money)
assert(text == "Post below vendor value?\n\n[Linen] ×5\nBuyout: 40c per stack\nVendor value: 50c per stack\n\n"
  .. "This auction could sell for less than selling the items to a vendor.", text)
text = P.VendorQuestion(P.VendorCheck(P.VendorPlan("item", 3, 8, 10)), "[Axe]", Money)
assert(text:find("[Axe] - 3 auctions of 1 item each", 1, true) and text:find("Buyout: 8c per item", 1, true)
  and text:find("All 3 auctions: Buyout 24c · Vendor value 30c", 1, true) and text:find("These auctions could", 1, true), text)
two.bid, two.buyout = 40, nil
assert(P.VendorQuestion(P.VendorCheck(two), "[Linen]", Money):find("Starting bid: 40c per stack", 1, true))

print("PASSED")
