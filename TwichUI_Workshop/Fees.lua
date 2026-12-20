-- TwichUI Workshop: auction house fees for estimates (the cut and the deposit). No frames, no auction house calls, nothing saved here
-- except the player's own choice of how the cut is treated (TwichUIDB.workshop.view.cut).
-- docs/workshop/pricing-realism-proposal.md, section 5.3.
--
-- Existing planning modes and Ledger evidence remain compatible. The live
-- Quote API below applies the measured Forever policy independently of those
-- display preferences and never infers live house identity from market feeds.
-- Commission rounds down per sale. A deposit is refundable, not a sale fee;
-- a native quote wins over the separately labelled faction policy estimate.
-- The public study did not establish Blackwater duration mapping: do not guess.
local R = TwichUI
local W = R.Workshop
local PR = W.Prices
local Int = W.Int
local F = { POLICY = 2 }
W.Fees = F

F.ASSUMED = { faction = 0.05, neutral = 0.15 }   -- compatibility name; measured Forever policy rates
F.LEDGER_MIN = 3                                 -- invoices that must agree before a rate is called "matches your sales"
F.LEDGER_DAYS = 90                               -- how far back the Ledger is read (its own journal window)
F.MODES = { assumed = true, off = true }
F.DURATIONS = 3                                  -- the client offers three listing durations (Blizzard_AuctionHouseSellFrame, forever)

---------------------------------------------------------------------------
-- The player's choice
---------------------------------------------------------------------------
function F.Mode()
    local ws = type(TwichUIDB) == "table" and TwichUIDB.workshop
    local v = type(ws) == "table" and ws.view
    return type(v) == "table" and v.cut == "off" and "off" or "assumed"
end

-- Returns true, or false and why ("bad", "held", "unsaved"). The default ("assumed") is stored as nothing.
function F.SetMode(mode)
    if not F.MODES[mode] then return false, "bad" end
    if W.Queue and W.Queue.Held and W.Queue.Held() then return false, "held" end
    if type(TwichUIDB) ~= "table" then return false, "unsaved" end
    local ws = TwichUIDB.workshop
    if type(ws) ~= "table" then
        if mode == "assumed" then return true end
        ws = { v = W.SAVED_VERSION }
        TwichUIDB.workshop = ws
    end
    if type(ws.view) ~= "table" then ws.view = {} end
    ws.view.cut = mode ~= "assumed" and mode or nil
    return true
end

-- The listing duration estimates use: the Auction House's own "Default auction duration" (1 to 3), else the shortest
function F.Duration()
    local L = R.WorkshopLauncher
    local ok, s = pcall(function() return L and L.AuctionSettings and L.AuctionSettings() end)
    local d = ok and type(s) == "table" and Int(s.duration, 1, F.DURATIONS) or nil
    return d or 1
end

function F.DurationLabel(d)
    local names = { AUCTION_DURATION_ONE, AUCTION_DURATION_TWO, AUCTION_DURATION_THREE }
    local fallback = { "Short", "Medium", "Long" }
    local n = names[d]
    return type(n) == "string" and n ~= "" and n or fallback[d] or "Short"
end

---------------------------------------------------------------------------
-- Which kind of auction house a market is
---------------------------------------------------------------------------
-- "faction" for an Alliance or Horde auction house, "neutral" for a neutral one, nil when the side is not known. What
-- UnitFactionGroup("npc") returns at a neutral auctioneer in Forever is NOT verified (WP0); "Neutral" is Blizzard's word elsewhere.
function F.HouseKind(side)
    if type(side) ~= "string" then return nil end
    local s = side:lower()
    if s == "alliance" or s == "horde" then return "faction" end
    if s == "neutral" or s == "blackwater" then return "neutral" end
    return nil
end

---------------------------------------------------------------------------
-- What the Gold Ledger proves (read-only; cached per Ledger revision and day)
---------------------------------------------------------------------------
local cache, cacheKey
local function Ledger() return R.Ledger end

local function Now() return time and time() or 0 end

-- { invoices, match = { faction = n, neutral = n }, rates = { { tenths, n } } (fee / gross in tenths of a percent, most common first),
--   deposits = { [item] = { { per (copper per item, a float), r (duration or nil), t } } }, deposits counted, at }
function F.Evidence(now)
    now = now or Now()
    local L = Ledger()
    local rev = L and L.Revision and L.Revision() or 0
    local key = tostring(rev) .. ":" .. tostring(math.floor(now / 86400))
    if cache and cacheKey == key then return cache end
    local ev = { invoices = 0, match = { faction = 0, neutral = 0 }, rates = {}, deposits = {}, depositCount = 0, at = now }
    local counts = {}
    if L and L.Characters and L.Record then
        local from = now - F.LEDGER_DAYS * 86400
        for _, ch in ipairs(L.Characters() or {}) do
            local rec = L.Record(ch.key)
            for _, e in ipairs(rec and rec.entries or {}) do
                if type(e) == "table" and type(e.t) == "number" and e.t >= from then
                    if e.k == "ahSale" and type(e.s) == "table" and type(e.s.invoices) == "table" then
                        for _, inv in ipairs(e.s.invoices) do
                            local g, f = Int(inv.g, 1, PR.MAX_COPPER), Int(inv.f, 0, PR.MAX_COPPER)
                            if g and f and f <= g then
                                ev.invoices = ev.invoices + 1
                                local tenths = math.floor(1000 * f / g + 0.5)
                                counts[tenths] = (counts[tenths] or 0) + 1
                                -- A native invoice only corroborates this policy if
                                -- its exact per-sale floor-to-copper cut agrees.
                                for kind,rate in pairs(F.ASSUMED) do
                                    if f==F.CutOf(g,{rate=rate}) then ev.match[kind]=ev.match[kind]+1 end
                                end
                            end
                        end
                    elseif e.k == "ahDeposit" then
                        local item, qty = Int(e.i, 1, W.MAX_ID), Int(e.q, 1, W.MAX_ID)
                        local paid = type(e.a) == "number" and -e.a or nil
                        if item and qty and paid and paid >= 1 then
                            local list = ev.deposits[item]
                            if not list then list = {} ev.deposits[item] = list end
                            list[#list + 1] = { per = paid / qty, r = Int(e.r, 1, F.DURATIONS), t = e.t }
                            ev.depositCount = ev.depositCount + 1
                        end
                    end
                end
            end
        end
    end
    for tenths, n in pairs(counts) do ev.rates[#ev.rates + 1] = { tenths = tenths, n = n } end
    table.sort(ev.rates, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.tenths < b.tenths end)
    cache, cacheKey = ev, key
    return ev
end

function F.ClearCache() cache, cacheKey = nil, nil end

-- "5% (assumed)" / "15% (matches your sales)"
function F.RateText(rate)
    local tenths = math.floor(rate * 1000 + 0.5)
    local whole = tenths % 10 == 0
    return (whole and ("%d%%"):format(tenths / 10) or ("%.1f%%"):format(tenths / 10))
end

---------------------------------------------------------------------------
-- The cut
---------------------------------------------------------------------------
-- The cut for a market's side: { rate, kind, source = "confirmed" | "assumed" | "ledger", matches (invoices at this rate), label } or nil and
-- why: "off" (the player chose not to deduct it) or "house" (which kind of auction house it is isn't known). A rate confirmed in the code
-- (Prices.CUT, the documented place for a rate read from the game) comes first.
function F.Cut(side, now)
    if F.Mode() == "off" then return nil, "off" end
    local confirmed = PR.CutRate and PR.CutRate(side)
    if confirmed then
        return { rate = confirmed, kind = F.HouseKind(side), source = "confirmed", matches = 0, label = F.RateText(confirmed) .. ", confirmed" }
    end
    local kind = F.HouseKind(side)
    if not kind then return nil, "house" end
    local rate = F.ASSUMED[kind]
    local ev = F.Evidence(now)
    local n = ev.match[kind] or 0
    local source = n >= F.LEDGER_MIN and "ledger" or "assumed"
    return { rate = rate, kind = kind, source = source, matches = n,
        label = F.RateText(rate) .. (source == "ledger" and ", matches your sales" or ", assumed") }
end

-- The cut of one gross listing, floored to copper. nil cut is the explicit planning preference only.
function F.CutOf(amount, cut)
    if not cut then return 0 end -- explicit planning "do not deduct" contract
    local rate=type(cut.rate)=="number" and cut.rate or nil
    if not Int(amount,0,PR.MAX_COPPER) or not rate or not W.Finite(rate) or rate<0 or rate>=1 then return nil end
    local denominator=1000000
    local numerator=math.floor(rate*denominator+.5)
    return math.floor(amount/denominator)*numerator+math.floor((amount%denominator)*numerator/denominator)
end

---------------------------------------------------------------------------
-- The deposit
---------------------------------------------------------------------------
local function Median(xs)
    table.sort(xs)
    local n = #xs
    if n == 0 then return nil end
    if n % 2 == 1 then return xs[(n + 1) / 2] end
    return (xs[n / 2] + xs[n / 2 + 1]) / 2
end

-- The deposit for posting `qty` of an item as ONE listing for `duration` (default F.Duration()), from the player's own recorded deposits of
-- that item: { amount (whole copper, at least 1), perItem, n (postings used), source = "ledger", duration, durationKnown (the postings used
-- recorded this duration) } or nil and why ("none": never posted through TwichUI with the Ledger on, "badqty").
function F.Deposit(item, qty, duration, now)
    qty = Int(qty, 1, W.MAX_ID)
    item = Int(item, 1, W.MAX_ID)
    if not (item and qty) then return nil, "badqty" end
    duration = Int(duration, 1, F.DURATIONS) or F.Duration()
    local list = F.Evidence(now).deposits[item]
    if not list or #list == 0 then return nil, "none" end
    local same, any = {}, {}
    for _, d in ipairs(list) do
        any[#any + 1] = d.per
        if d.r == duration then same[#same + 1] = d.per end
    end
    local use, known = any, false
    if #same > 0 then use, known = same, true end
    local per = Median(use)
    local amount = math.ceil(per * qty - 1e-9)
    if amount < 1 then amount = 1 end
    return { amount = amount, perItem = per, n = #use, source = "ledger", duration = duration, durationKnown = known }
end

-- How many failed (expired) listings a profit survives: floor(profit / deposit). nil when either is not positive.
function F.Covers(profit, deposit)
    if type(profit) ~= "number" or type(deposit) ~= "number" or profit <= 0 or deposit <= 0 then return nil end
    return math.floor(profit / deposit)
end

-- For the settings page: one line on what the Ledger shows about the cut
function F.EvidenceText()
    local ev = F.Evidence()
    if ev.invoices == 0 then return "No verified auction sales in the Gold Ledger yet." end
    local parts = {}
    for i, r in ipairs(ev.rates) do
        if i > 3 then break end
        parts[#parts + 1] = ("%d at %s"):format(r.n, F.RateText(r.tenths / 1000))
    end
    return ("%d verified %s in the last %d days: %s."):format(ev.invoices, ev.invoices == 1 and "sale" or "sales", F.LEDGER_DAYS, table.concat(parts, ", "))
end

---------------------------------------------------------------------------
-- Live economics: read-only identity and pure integer-copper calculations.
-- The planning preference never suppresses a real posting's costs.
---------------------------------------------------------------------------
R.AuctionEconomics=F
F.POLICY_ID="forever-2026-12-20-measured"
F.POLICY_SOURCE="https://wowfah.com/reports/wow-forever-auction-house-fees-measured"
F.DEPOSIT_SOURCE="https://www.wowhead.com/forever/news/auction-house-minimum-deposit-reduced-to-1-copper-in-wow-forever-383917"
local function Copper(v) return Int(v,0,PR.MAX_COPPER) end
local function Positive(v) return Int(v,1,PR.MAX_COPPER) end
local function FractionFloor(amount,numerator,denominator)
    return math.floor(amount/denominator)*numerator+math.floor((amount%denominator)*numerator/denominator)
end
local function PolicyKind(house)
    if type(house)=="table" then return house.kind end
    if house=="faction" or house=="neutral" then return house end
    if house=="Blackwater" or house=="blackwater" then return "neutral" end
    return F.HouseKind(house)
end
-- Missing NPC faction is not neutral. Never substitute player/feed faction.
function F.CurrentHouse()
    local q=W.AuctionReads
    local active=q and q.Available and q.Available()
    if not active and W.Scan and W.Scan.AuctionOpen then active=W.Scan.AuctionOpen() end
    if not active then return {reason="Visit an auctioneer to identify the sale commission.",source="unavailable"} end
    local ok,side=pcall(function() return W.Plain(UnitFactionGroup and UnitFactionGroup("npc")) end)
    local kind=ok and PolicyKind(side)
    if not kind then return {reason="The current auctioneer's house could not be identified.",source="native-auctioneer-unresolved"} end
    return {kind=kind,side=side,source="native-auctioneer"}
end
-- Recognise the reported duration policy only when current native labels
-- confirm the complete 2/8/24-hour sequence. Other labels use native quotes.
function F.NativeDurationHours(index)
    local names={AUCTION_DURATION_ONE,AUCTION_DURATION_TWO,AUCTION_DURATION_THREE}
    local hours={2,8,24}
    for i=1,3 do
        if type(names[i])~="string" or tonumber(names[i]:match("%d+"))~=hours[i] then return nil end
    end
    return hours[Int(index,1,3) or 0]
end

-- gross is aggregate, not unit price. More than one listing needs listingGross
-- explicitly so each commission rounds before aggregation. Commodity partial
-- sales can differ: whole-posting commission remains an estimate.
function F.Quote(input)
    input=input or {}
    local out={policy=F.POLICY_ID,confidence="unknown",commissionSource="unknown",depositSource="unknown"}
    local count=Int(input.listingCount or 1,1,W.MAX_ID)
    local gross,per=Positive(input.gross),Positive(input.listingGross)
    if input.gross~=nil and not gross then out.reason="The aggregate sale price is invalid.";return out end
    if input.listingGross~=nil and not per then out.reason="The per-listing sale price is invalid.";return out end
    if not count then out.reason="The listing count is invalid.";return out end
    if count==1 then per=per or gross end
    if not per then out.reason="Each listing's price is required for commission rounding.";return out end
    if per>PR.MAX_COPPER/count then out.reason="The proposed total is out of range.";return out end
    local total=per*count
    if gross and gross~=total then out.reason="The aggregate and per-listing totals disagree.";return out end
    out.gross,out.listingGross,out.listingCount=total,per,count
    out.quantity=Int(input.quantity,1,W.MAX_ID)
    out.grouping=count==1 and "one listing" or "separate listings"
    if input.groupingKnown==false then
        out.reason="The native listing structure is unavailable; per-sale commission is unknown."
        if input.nativeDeposit~=nil then
            out.depositDue=Copper(input.nativeDeposit)
            if out.depositDue~=nil then out.depositSource="native-quote";out.depositConfidence="native-quote" end
        end
        return out
    end
    local kind=PolicyKind(input.house)
    out.house=kind
    if input.policy and input.policy~=F.POLICY_ID then out.reason="The requested auction fee policy is unsupported.";return out end
    local numerator=kind=="faction" and 5 or kind=="neutral" and 15 or nil
    local expected=numerator and FractionFloor(per,numerator,100)*count
    out.expectedRate=numerator and numerator/100 or nil
    if input.nativeCommission~=nil then
        local fee=Copper(input.nativeCommission)
        if fee and fee<=total then
            out.commission=fee;out.commissionSource="native-quote";out.commissionConfidence="native-quote"
            out.commissionMismatch=expected~=nil and expected~=fee
            out.rate=not out.commissionMismatch and out.expectedRate or nil
        else out.reason="The native commission quote is unreadable or inconsistent." end
    elseif expected then
        out.commission=expected;out.rate=out.expectedRate
        out.commissionSource="measured-policy";out.commissionConfidence="measured-estimate"
        out.provenance=F.POLICY_SOURCE
    else out.reason=type(input.house)=="table" and input.house.reason or "The auction house is unknown; commission cannot be estimated." end
    if out.commission~=nil then out.netIfSold=total-out.commission;out.confidence=out.commissionConfidence end
    local vendor=Int(input.vendorEach,0,PR.MAX_COPPER)
    local items=Int(input.itemsPerListing or input.quantity or 1,1,W.MAX_ID)
    local hours=Int(input.durationHours,1,48)
    local depositNumerator=kind=="faction" and ({[2]=5,[8]=20,[24]=60})[hours] or nil
    local model
    if vendor and vendor>0 and items and vendor<=PR.MAX_COPPER/items and depositNumerator then
        local one=math.max(1,FractionFloor(vendor*items,depositNumerator,100))
        if one<=PR.MAX_COPPER/count then model=one*count end
    end
    out.expectedDeposit=model
    if input.nativeDeposit~=nil then
        local paid=Copper(input.nativeDeposit)
        if paid~=nil then
            out.depositDue=paid;out.depositSource="native-quote";out.depositConfidence="native-quote"
            out.depositMismatch=model~=nil and model~=paid
        else out.depositReason="The native deposit quote is unreadable." end
    elseif model~=nil then
        out.depositDue=model;out.depositSource="reported-duration-policy";out.depositConfidence="measured-estimate"
        out.depositProvenance=F.DEPOSIT_SOURCE
    else
        out.depositReason=kind=="neutral" and "Blackwater duration-to-deposit mapping needs a native quote."
            or vendor==0 and "No-vendor-value items require a native deposit quote."
            or not vendor and "Vendor value is unavailable."
            or "A verified duration mapping or native deposit quote is required."
    end
    out.depositReturn,out.depositLoss=out.depositDue,out.depositDue
    local settled=input.settlement
    if type(settled)=="table" then
        local sg,sf,sd,sc=Positive(settled.gross),Copper(settled.commission),Copper(settled.depositReturn),Copper(settled.collected)
        if sg and sf and sd and sc and sf<=sg and sg<=PR.MAX_COPPER-sd and sg+sd-sf==sc then
            out.actualRecordedProceeds=sg-sf;out.actualCollected=sc;out.actualDepositReturn=sd
            out.actualCommission=sf;out.settlementSource="recorded-native-invoice"
        else out.settlementReason="The recorded settlement does not reconcile." end
    end
    return out
end
