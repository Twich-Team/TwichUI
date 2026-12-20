-- TwichUI Workshop: the Opportunities list (pure)
-- Turns recipes into rows (the planning estimator, Estimate.lua, or Prices.Estimate over a price lookup, for ONE craft each), then filters and
-- sorts them. Unknown estimates are
-- never mixed in with known ones: they come after every known row, whatever the sort. A range of output is sorted and filtered by its
-- LOW end (what you get if the craft gives the least), so a recipe is "profitable" only when it is even at its worst case.

local R = TwichUI
local W = R.Workshop
local PR = W.Prices
local Op = {}
W.Opps = Op

Op.DEFAULTS = { sort = "profit", desc = true, prof = nil, profitOnly = false, hideLow = false }
local FIRST_DIRECTION = { profit = true, sell = true, cost = false, margin = true }   -- descending first for profit, sell price and margin

local VALUE = {
    profit = function(e) return e.profitLow end,
    cost = function(e) return e.cost end,
    sell = function(e) return e.sellLow end,
    -- profit for each copper spent (a free craft ranks by its profit above every costed one)
    margin = function(e) return e.cost and e.cost > 0 and e.profitLow / e.cost or (e.profitLow > 0 and math.huge or e.profitLow) end,
}
local CONFIDENCE = { high = 3, medium = 2, low = 1 }

-- recipes: the rows the window read (id, name, prof, outItem, outMin, outMax, mats). Returns { { rec, est, avail } ... }
-- avail (optional): function(rec) -> Stock.Craft's answer for one craft ("ready" in the bags, "collect" from the bank or guild bank, "short", "unknown").
-- It is carried beside the estimate and never goes into it: stored materials are not free, so the cost, the sell price and the profit are
-- what they are without them (the material list priced is always the full one).
-- estimator (optional): Estimate.New's answer; with it every row is its planning estimate and lookup / rate are not used.
function Op.Rows(recipes, lookup, rate, avail, estimator)
    local rows = {}
    for i, rec in ipairs(recipes) do
        local est = estimator and estimator:Craft(rec, 1) or PR.Estimate(rec, lookup, rate)
        rows[i] = { rec = rec, est = est, avail = avail and avail(rec) or nil }
    end
    return rows
end

-- The craft the Overview headlines: the most profitable one whose estimate is not Low confidence (a single listing on an empty market can't
-- headline). Returns the row and whether only Low-confidence crafts were profitable (then the best of them is the second answer).
function Op.Best(rows)
    local best, low
    local less = Op.Comparator(Op.DEFAULTS)
    for _, r in ipairs(rows) do
        local e = r.est
        if e.state == "ok" and e.profitLow > 0 then
            if e.confidence == "low" then
                if not low or less(r, low) then low = r end
            elseif not best or less(r, best) then best = r end
        end
    end
    if best and low and less(best, low) then low = nil end
    return best, low
end

-- The words for a craft's availability: "Ready to craft" (all in the bags) or "Collect materials" (some in the bank or guild bank), else nil
function Op.AvailWord(a)
    if not a then return nil end
    if a.state == "ready" then return "Ready to craft" end
    if a.state == "collect" then return "Collect materials" end
    return nil
end

-- How many rows there are, how many have a known profit and how many are profitable (even at the worst case)
function Op.Summary(rows)
    local s = { total = #rows, priced = 0, profitable = 0 }
    for _, r in ipairs(rows) do
        if r.est.state == "ok" then
            s.priced = s.priced + 1
            if r.est.profitLow > 0 then s.profitable = s.profitable + 1 end
        end
    end
    return s
end

-- opts: { sort = "profit"|"cost"|"sell", desc, prof (a profession id to keep, nil for all), profitOnly }
function Op.Keep(r,opts)
    opts=opts or Op.DEFAULTS
    if opts.prof~=nil and r.rec.prof~=opts.prof then return false end
    local e=r.est
    return (not opts.profitOnly or e.state=='ok'and e.profitLow>0)
        and(not opts.hideLow or not(e.state=='ok'and e.confidence=='low'))
end
function Op.Comparator(opts)
    opts=opts or Op.DEFAULTS
    local value=VALUE[opts.sort]or VALUE.profit;local desc=opts.desc~=false
    return function(a,b)
        local ea,eb=a.est,b.est
        local ka,kb=ea.state=='ok',eb.state=='ok'
        if ka~=kb then return ka end
        if ka then
            local va,vb=value(ea),value(eb)
            if va~=vb then if desc then return va>vb else return va<vb end end
            local ca,cb=CONFIDENCE[ea.confidence]or 0,CONFIDENCE[eb.confidence]or 0
            if ca~=cb then return ca>cb end
        end
        local na,nb=a.rec.name:lower(),b.rec.name:lower()
        if na~=nb then return na<nb end
        return a.rec.id<b.rec.id
    end
end
function Op.Select(rows,opts)
    local out={};for _,r in ipairs(rows)do if Op.Keep(r,opts)then out[#out+1]=r end end
    table.sort(out,Op.Comparator(opts));return out
end

-- Clicking a column: the sorted column flips direction, another column starts in its natural direction
function Op.SetSort(opts, key)
    if not VALUE[key] then return end
    if opts.sort == key then opts.desc = not (opts.desc ~= false)
    else opts.sort, opts.desc = key, FIRST_DIRECTION[key] end
end

-- Why an estimate is unknown, in a few words
local WHY = {
    calculating = "Calculating prices...",
    nomats = "Its materials aren't known or can't be counted",
    noitem = "It doesn't make an item",
    noamount = "How much it makes isn't known",
}
function Op.WhyText(e)
    if WHY[e.why] then return WHY[e.why] end
    if e.why == "matprice" then
        return e.missing == 1 and "1 material has no price" or (e.missing .. " materials have no price")
    end
    if e.why == "sellprice" then return "What it makes has no price" end
    return nil
end

local function Range(a, b, f)
    if a == b then return f(a) end
    return f(a) .. " to " .. f(b)
end

-- The age and quality of the scan the prices come from, in a few words: "4 hours ago . Partial scan". src: { label, at, complete }.
function Op.ScanWords(src, now)
    if not (src and src.at) then return nil end
    local age = PR.Age(src.at, now)
    local parts = { PR.AgeText(age) }
    if age and age > PR.OLD_AFTER then parts[#parts + 1] = "Old prices" end
    if src.reference then parts[#parts + 1] = "Server reference"
    elseif src.complete == false then parts[#parts + 1] = "Partial scan" end
    return table.concat(parts, " \194\183 ")
end

-- What the profit is called: "Profit before fees" until the auction house's cut is known and taken off
function Op.ProfitLabel(row)
    return row.est.cutRate and "Estimated profit" or "Profit before fees"
end

-- The short tooltip of a row: its name, what it costs, sells for and earns, and one status line. { text } or { left, right }.
-- The first line is the title; a line starting with "!" is a warning and "~" a quiet hint (the window colours them).
local LegacyTip, LegacyBasis
local PlanTip, PlanBasis
function Op.Tip(row, src, money, now)
    if row.est.role == "estimate" then return PlanTip(row, src, money, now) end
    return LegacyTip(row, src, money, now)
end
LegacyTip = function(row, src, money, now)
    local e, out = row.est, {}
    local function L(left, right) out[#out + 1] = { left, right } end
    L(row.rec.name)
    if e.reference then L("Market server reference estimates; current listings and sale outcomes may differ.") end
    if e.cost then L("Cost to make", money(e.cost)) end
    if e.sellLow then L("Sell price", Range(e.sellLow, e.sellHigh, money)) end
    if e.state == "ok" then
        L(Op.ProfitLabel(row), Range(e.profitLow, e.profitHigh, money))
    else
        L("!" .. (Op.WhyText(e) or "Not priced"))
    end
    local status = Op.ScanWords(src, now)
    local extra = {}
    for _, m in ipairs(e.mats or {}) do
        if m.reference then extra[1] = "Market server estimates" break end
        if m.cheapest then extra[1] = "Cheapest listing only" break end
    end
    if status or extra[1] then
        L((status or "") .. (status and extra[1] and " \194\183 " or "") .. (extra[1] or ""))
    end
    L("~Hold Shift for details")
    return out
end

-- The estimate's details, as lines for a tooltip (Shift): the market, every material, the cut and the limits. { text } or { left, right }.
-- src: { label (the auction house), at, complete }. name(itemID) -> text; money(copper) -> text (negative amounts allowed).
function Op.Basis(row, src, name, money, now)
    if row.est.role == "estimate" then return PlanBasis(row, src, name, money, now) end
    return LegacyBasis(row, src, name, money, now)
end
LegacyBasis = function(row, src, name, money, now)
    local e, out = row.est, {}
    local function L(left, right) out[#out + 1] = { left, right } end
    L(row.rec.name)
    if src and src.at then
        L(("Prices: %s, scanned %s%s"):format(src.label or "this auction house", PR.AgeText(PR.Age(src.at, now)),
            src.complete and "" or " (not a complete scan)"))
    end
    L("For one craft")
    for _, m in ipairs(e.mats) do
        local left = ("%d x %s"):format(m.qty, name(m.item))
        if m.unit then
            L(left, ("%s each = %s%s"):format(money(m.unit), money(m.total), m.cheapest and " (cheapest listing only)" or ""))
        elseif m.unavailable == "few" then
            L(left, "not enough listed")
        else
            L(left, "no price")
        end
    end
    if e.cost then L("Cost to make", money(e.cost)) end
    local a = row.avail
    if a and a.state ~= "unknown" then
        if a.state == "short" then
            L("For one craft you hold", ("%d in bags, %d in storage; %d %s lacking"):format(a.bags, a.bank + a.guild, a.missing, a.missing == 1 and "material" or "materials"))
        else
            L("For one craft you hold", ("%d in bags, %d in storage"):format(a.bags, a.bank + a.guild))
        end
        L("~Owned materials are not free: the cost above counts them at their price.")
    end
    if e.outMin then
        local made = e.outMin == e.outMax and tostring(e.outMin) or (e.outMin .. "-" .. e.outMax)
        if e.unit then
            L(("Makes %s, listed at %s each"):format(made, money(e.unit)), Range(e.sellLow, e.sellHigh, money))
        else
            L(("Makes %s"):format(made), "no price")
        end
    end
    if e.sellLow then
        if e.cutRate then
            L(("Auction house cut (%s%%)"):format(tostring(math.floor(e.cutRate * 1000 + 0.5) / 10)), "-" .. Range(e.sellLow - e.netLow, e.sellHigh - e.netHigh, money))
        else
            L("Auction house cut", "not deducted (not confirmed)")
        end
    end
    if e.state == "ok" then L(Op.ProfitLabel(row), Range(e.profitLow, e.profitHigh, money)) end
    L("Cheapest buyout listings, not sales. Deposits and unsold listings aren't counted.")
    return out
end

---------------------------------------------------------------------------
-- The planning estimate's words (Estimate.lua rows)
---------------------------------------------------------------------------
local function Signed(v, money) return (v > 0 and "+" or "") .. money(v) end

-- "Confidence: Low", or nil for an estimate without one (unknown)
function Op.ConfidenceText(e)
    local w = W.Estimate and W.Estimate.ConfidenceWord(e.confidence)
    return w and ("Confidence: " .. w) or nil
end

-- The cooldown, in a few words: "On cooldown, 3 h left", or nil
local function Span(sec)
    if sec < 3600 then return ("%d min"):format(math.max(1, math.ceil(sec / 60))) end
    if sec < 86400 then return ("%d h"):format(math.floor(sec / 3600)) end
    local d = math.floor(sec / 86400)
    local h = math.floor((sec - d * 86400) / 3600)
    return h > 0 and ("%d d %d h"):format(d, h) or ("%d d"):format(d)
end
Op.Span = Span
function Op.CooldownText(e)
    local c = e.cooldown
    if not (c and c.left and c.left > 0) then return nil end
    return "On cooldown, " .. Span(c.left) .. " left"
end

-- The cut line's words: "5%, assumed" / "5%, matches your sales" / "not deducted (turned off)" / "not deducted (not confirmed)" (an auction house
-- whose kind isn't known: no rate is assumed for it)
function Op.CutText(e)
    if e.cut then return e.cut.label end
    return e.cutWhy == "off" and "not deducted (turned off)" or "not deducted (not confirmed)"
end

PlanTip = function(row, src, money, now)
    local e, out = row.est, {}
    if W.Estimate then W.Estimate.Typical(e) end
    local function L(left, right) out[#out + 1] = { left, right } end
    L(row.rec.name)
    if e.reference then L("Market server reference estimates; current listings and sale outcomes may differ.") end
    if e.cost then L("Cost to make", Range(e.cost, e.costHigh or e.cost, money)) end
    if e.sellLow then L(e.outlet == "vendor" and "Sell to a vendor" or "Sell price", Range(e.sellLow, e.sellHigh, money)) end
    if e.state == "ok" then
        L(Op.ProfitLabel(row), Range(e.profitLow, e.profitHigh, money))
        -- the usual profit only when it tells a different story
        if e.nowOnly then L("!Profitable now only: usually " .. Signed(e.typical.profit, money) .. ".") end
        if e.usually then L("~Usually profitable (" .. Signed(e.typical.profit, money) .. "): current prices are unusual.") end
    else
        L("!" .. (Op.WhyText(e) or "Not priced"))
    end
    local cd = Op.CooldownText(e)
    if cd then L("!" .. cd) end
    -- one status line: how sure the estimate is (and the first reason), then the scan's age
    local parts = {}
    local c = e.state == "ok" and Op.ConfidenceText(e) or nil
    if c then
        local first = e.reasons and e.reasons[1]
        parts[1] = c .. (first and (" (" .. first.text:gsub("%.$", "") .. ")") or "")
    end
    local status = Op.ScanWords(src, now)
    if status then parts[#parts + 1] = status end
    if #parts > 0 then L((e.confidence == "low" and "!" or "") .. table.concat(parts, " \194\183 ")) end
    L("~Hold Shift for details")
    return out
end

PlanBasis = function(row, src, name, money, now)
    local e, out = row.est, {}
    if W.Estimate then W.Estimate.Typical(e) end
    local function L(left, right) out[#out + 1] = { left, right } end
    L(row.rec.name)
    if src and src.at then
        L(("Prices: %s, scanned %s%s"):format(src.label or "this auction house", PR.AgeText(PR.Age(src.at, now)),
            src.complete and "" or " (not a complete scan)"))
    end
    L(e.crafts and e.crafts > 1 and ("For %d crafts"):format(e.crafts) or "For one craft")
    for _, m in ipairs(e.mats) do
        local left = ("%d x %s"):format(m.qty, name(m.item))
        if m.total then
            local how
            if m.source == "vendor" then how = "vendor"
            elseif m.typical then how = "usual value"
            elseif m.reference then how = "Market server"
            elseif m.cheapest then how = "cheapest listing only" end
            local total = m.high and m.high ~= m.total and Range(m.total, m.high, money) or money(m.total)
            L(left, ("%s each = %s%s"):format(money(m.unit), total, how and (" (" .. how .. ")") or ""))
            if m.skipped then L(("~  %d listed far below at %s not counted"):format(m.skipped.items, money(m.skipped.price))) end
        elseif m.unavailable == "few" then
            L(left, "not enough listed")
        else
            L(left, "no price")
        end
    end
    if e.cost then L("Cost to make", Range(e.cost, e.costHigh or e.cost, money)) end
    local a = row.avail
    if a and a.state ~= "unknown" then
        if a.state == "short" then
            L("For one craft you hold", ("%d in bags, %d in storage; %d %s lacking"):format(a.bags, a.bank + a.guild, a.missing, a.missing == 1 and "material" or "materials"))
        else
            L("For one craft you hold", ("%d in bags, %d in storage"):format(a.bags, a.bank + a.guild))
        end
        L("~Owned materials are not free: the cost above counts them at their price.")
    end
    if e.outMin then
        local lo, hi = e.outLow or e.outMin, e.outHigh or e.outMax
        local made = lo == hi and tostring(lo) or (lo .. "-" .. hi)
        if e.unit and e.outlet == "vendor" then
            L(("Makes %s; a merchant pays %s each"):format(made, money(e.unit)), Range(e.sellLow, e.sellHigh, money))
            if e.auctionNetLow then L(("~The auction house would leave %s after its cut."):format(money(e.auctionNetLow))) end
        elseif e.unit then
            L(("Makes %s, sold at %s each"):format(made, money(e.unit)), Range(e.sellLow, e.sellHigh, money))
            local basis = W.Estimate and W.Estimate.BASIS_WORDS[e.sellBasis]
            if basis then L("~  From " .. basis .. ".") end
            if e.capped then L(("~  Listed at %s; counted at 115%% of its Market Value."):format(money(e.listed))) end
            if e.bait then L(("~  %d listed far below at %s not counted."):format(e.bait.items, money(e.bait.price))) end
        else
            L(("Makes %s"):format(made), "no price")
        end
    end
    if e.sellLow and e.outlet ~= "vendor" then
        if e.cutRate then
            L(("Auction house cut (%s)"):format(e.cut and e.cut.label or (tostring(math.floor(e.cutRate * 1000 + 0.5) / 10) .. "%")),
                Range(e.cutLow, e.cutHigh, function(v) return "-" .. money(v) end))
        else
            L("Auction house cut", Op.CutText(e))
        end
    end
    if e.state == "ok" then
        L(Op.ProfitLabel(row), Range(e.profitLow, e.profitHigh, money))
        if e.outlet ~= "vendor" then
            if e.depositTotal then
                L("Deposit, refunded on a sale", money(e.depositTotal))
                if e.covers then
                    L(("~  Covers %d failed %s."):format(e.covers, e.covers == 1 and "listing" or "listings"))
                else
                    L("!  One failed listing loses more than the profit.")
                end
                if e.deposit and not e.deposit.durationKnown then L("~  From your postings of it; their duration wasn't recorded.") end
            else
                L("Deposit", "not known yet")
            end
        end
        if e.typical then L("Usually (Market Values)", Signed(e.typical.profit, money)) end
        local c = Op.ConfidenceText(e)
        if c then L(c) end
        for _, r in ipairs(e.reasons or {}) do L("~  " .. r.text) end
    end
    local cd = Op.CooldownText(e)
    if cd then L("!" .. cd) end
    L("Listings, not sales. Deposits are refunded when an item sells and lost when it doesn't.")
    return out
end
