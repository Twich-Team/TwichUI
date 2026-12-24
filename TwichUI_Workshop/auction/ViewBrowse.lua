-- Stored research and explicit live search/inspection. Clicking a live browse
-- group inspects that item's listings; no row click performs a transaction.
local R, W = TwichUI, TwichUI.Workshop
local A, UI, D, AD = W.AuctionUI, (W.AuctionUI.Style or W.UI), W.AuctionBrowseData, W.AdvisorData
local V = {}
A.Browse = V
local page
local Start, Paint, Detail, LayoutResults, SyncEmpty
local SubmitLive, Inspect, Back, SortBy, NormalizeSort, OrderBrowseRows
local linkHooks=setmetatable({}, {__mode="k"})
local function Key(r)
    if r.listingKey then return r.listingKey end
    if r.auctionID then return "auction:"..r.auctionID end
    local k=r.itemKey
    if k then return table.concat({k.itemID,k.itemLevel or 0,k.itemSuffix or 0,k.battlePetSpeciesID or 0},":") end
    return r.item
end
local function Money(n) return n and UI.Money(n) or "Unavailable" end
local function LiveInfo(row)
    local info=AD.Info(row.link or row.item)
    info.item=row.item
    if row.itemKey and C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
        local ok,native=pcall(C_AuctionHouse.GetItemKeyInfo,row.itemKey)
        if ok and type(native)=="table" then
            info.quality=info.quality or W.Int(W.Plain(native.quality),0,20)
            info.icon=info.icon or W.Plain(native.iconFileID)
            if not info.known then
                local name=W.Text(W.Plain(native.itemName),200)
                if name then info.name=name end
            end
        end
    end
    if row.itemKey then
        local level=W.Int(W.Plain(row.itemKey.itemLevel),1,W.MAX_ID)
        if level then info.itemLevel=level end
        if C_AuctionHouse and C_AuctionHouse.GetItemKeyRequiredLevel then
            local ok,value=pcall(C_AuctionHouse.GetItemKeyRequiredLevel,row.itemKey)
            if ok then
                local required=W.Int(W.Plain(value),0,W.MAX_ID)
                if required~=nil then info.requiredLevel=required end
            end
        end
    end
    return info
end
local function SavedMarket(p)
    if p.researchMarketKey and p.researchMarketKey~="auto" then return W.Prices.Market(p.researchMarketKey) end
    return W.Market.Source().market
end
local function Stamp(m, p)
    return m and (m.key .. ":" .. W.Valuation.Generation(m)) or "none"
end
local function Options(p)
    return {market=p.market,query=p.query,category=p.category,quality=p.quality,exact=p.exact,
        auctionable=p.auctionable,nativeCategory=p.nativeByID and p.nativeByID[p.category],
        item=p.forceItem,sort=p.sort:gsub("Desc$",""),reverse=p.sort:match("Desc$")~=nil,
        minrequiredLevel=p.minrequiredLevel,maxrequiredLevel=p.maxrequiredLevel,
        minitemLevel=p.minitemLevel,maxitemLevel=p.maxitemLevel}
end
local function DetailRows(d, facts)
    local rows = W.Facts.Rows(facts, UI.Money)
    local info = d.data and d.data.info
    rows[#rows + 1] = { label = "Vendor sell / item", value = info and info.sell and UI.Money(info.sell) or "Unavailable" }
    for i, text in ipairs(d.factLines) do
        local r = rows[i]
        if r then
            local label = r.id == "min" and "Lowest seen / item" or r.id == "comp" and "Observed competing price" or r.label
            text:SetText(label .. ":  " .. r.value)
            text:Show()
        else text:Hide() end
    end
end
-- Where a selection's 14-day history comes from, and how to label it. Never presents item-level history as an exact variant.
function V.HistoryFor(item,variant,market,timedOut,options)
    options=options or {}
    local projection
    if options.market~="server" and not options.serverVariant then projection=W.AuctionMarketData.Project(item,market,14,{variant=variant}) end
    local series=projection and projection.series
    local hasLocal=series and ((series.points and #series.points>0) or (series.groups and #series.groups>0))
    local chart={state="none",text="No price history for this item yet."}
    if hasLocal and options.market~="server" then
        chart={state="chart",series=series,key=tostring(item)..":local:"..tostring(market and market.key)..":"..tostring(variant),
            label=variant and "Your scans · this exact variant" or "Your scans · all variants of this item"}
    elseif W.Bridge and W.ServerMarket then
        local st=W.Bridge.Status()
        local loadingText="Loading price history…"
        if not st.ready then
            -- Selecting an item is the player's request: start the (bounded, idempotent) Market load and report it as loading.
            if not st.loading and st.error~="missing" and st.state~="invalid" and not st.unsupported then pcall(W.Bridge.Load);st=W.Bridge.Status() end
            if st.loading and not timedOut then chart={state="loading",text=loadingText}
            else chart={state="unavailable",text=st.loading and "History is taking too long to load. Select the listing again to retry." or "History unavailable: Market data is not loaded."} end
        else
            local identity=options.identity or {itemKey=options.itemKey,link=options.link,variant=variant}
            if options.serverVariant then identity={serverVariant=options.serverVariant} end
            local key,why=W.ServerMarket.ResolveVariant(item,identity)
            if key then
                local x=W.ServerMarket.Project(item,key,"minimum",14)
                if x and x.series and x.series.points and #x.series.points>0 then
                    chart={state="chart",series=x.series,key=tostring(item)..":server:"..key..":"..tostring(st.generation),label="External observed prices",resolution=why}
                elseif x and (x.why=="loading" or x.historyWhy=="loading") and not timedOut then chart={state="loading",text=loadingText}
                end
            elseif why=="loading" and not timedOut then chart={state="loading",text=loadingText}
            else chart={state="unavailable",text="History unavailable for this item.",resolution=why} end
        end
    end
    return chart
end
-- Browse rows carry no commodity flag, so ask the game; a commodity is bought by quantity from either the browse list or its own book.
local function IsCommodityRow(r)
    if not r then return false end
    if r.liveKind=="commodity" then return true end
    if r.liveKind~="browse" or not r.itemKey or not C_AuctionHouse or not C_AuctionHouse.GetItemKeyInfo then return false end
    local ok,info=pcall(C_AuctionHouse.GetItemKeyInfo,r.itemKey)
    return ok and type(info)=="table" and W.Plain(info.isCommodity)==true
end
-- Pinned purchase footer: a single-item buyout shows no quantity box and its price on the button; an editable quantity says
-- what the total is at this price, or that it spans price tiers (the exact total is quoted by the existing purchase flow).
local function Footer(p,chosen)
    local d=p.detail
    local commodity=IsCommodityRow(chosen)
    d.quantity:SetShown(commodity);d.quantityLabel:SetShown(commodity);d.quantityHint:SetShown(commodity)
    local height=commodity and 132 or 62
    d.footer:SetShown(chosen~=nil and p.liveMode==true)
    if d.footerHeight~=height then
        d.footerHeight=height;d.footer:SetHeight(height)
        d.scroll:ClearAllPoints();d.scroll:SetPoint("TOPLEFT",6,-6);d.scroll:SetPoint("BOTTOMRIGHT",-24,height+10)
    end
    local text="Review buyout"
    if chosen and chosen.source=="live" then
        if not commodity then
            local price=chosen.total or chosen.unit
            if price then text="Review buyout · "..Money(price) end
        else
            local q=tonumber(d.quantity:GetText())
            if chosen.liveKind=="browse" then d.quantityHint:SetText(q and q>0 and "Exact total on review" or "Items to buy")
            elseif q and q>0 and chosen.qty and q<=chosen.qty and chosen.unit then d.quantityHint:SetText("Estimated at this tier: "..Money(chosen.unit*q))
            elseif q and q>0 then d.quantityHint:SetText("Spans price tiers · exact total on review")
            else d.quantityHint:SetText("Items to buy") end
        end
    end
    if chosen and not commodity and chosen.total==nil then text="No buyout available" end
    d.buy.text:SetText(A.Live() and text or "Stored observations only")
    if not p.liveMode then d.scroll:SetPoint("BOTTOMRIGHT",-24,8) end
    d.buy:SetPoint("BOTTOMLEFT",10,10);d.buy:SetPoint("BOTTOMRIGHT",-10,10)
end
Detail = function(p)
    local d, chosen = p.detail
    for _, r in ipairs(p.rows or {}) do if Key(r) == p.selected then chosen = r; break end end
    chosen=chosen or p.historyRow
    d.data = chosen
    d.buy:SetEnabled(A.Live() and p.liveMode==true and chosen~=nil and chosen.source=="live" and (chosen.commodity or chosen.auctionID~=nil and chosen.total~=nil)
        and W.AuctionReads.Available() and W.AuctionReads.Pending()==0)
    local commodity=IsCommodityRow(chosen)
    d.quantity:SetEnabled(A.Live() and commodity and W.AuctionReads.Pending()==0)
    if not commodity then d.quantity:SetText("1") end
    if chosen and d.quantityItem~=chosen.item then
        d.quantityItem=chosen.item
        if commodity and chosen.item==p.neededItem then d.quantity:SetText(tostring(p.neededQuantity or 1)) end
    end
    Footer(p,chosen)
    if not chosen then
        d.spinner:Hide();d.summary.heading:SetText("Market Summary · stored")
        d.mark.saveItem=nil;d.mark.saveSuffix=nil;d.mark.saveLabel=nil
        d.mark:SetSaved(false);d.mark:Hide()
        d.name:SetText("Choose an item"); d.kind:SetText("Stored observations only")
        A.DetailArt(d.pic,nil,"npc:balance-scales")
        for _, t in ipairs(d.factLines) do t:SetText("") end
        d.fresh:SetText("")
        d.chart:Set(nil, UI.Money,"browse-empty"); d.advice:SetText("Select an item to inspect its history.")
        d.evidence:SetText(""); d.cached = nil
        d.chartLabel:SetText("");d.chartMsg:SetText("Select an item to see its price history.");d:LayoutBody(false,false,false)
        return
    end
    local item = chosen.item
    d.name:SetText(chosen.info.name)
    UI.ItemQuality(d.name, chosen.info.quality)
    A.DetailArt(d.pic,chosen.info.icon,"npc:balance-scales")
    if chosen.source=="live" then
        -- The category path is already visible in Browse; show what distinguishes this roll instead.
        local stats
        if (chosen.itemKey and (chosen.itemKey.itemSuffix or 0)~=0) or p.variantGroup then local _,st=A.Variants.Describe(chosen);stats=st end
        d.kind:SetText(stats or "")
    else d.kind:SetText((chosen.info.category or "Category unavailable") .. (chosen.info.sub and " · " .. chosen.info.sub or "")) end
    do
        local suffix=V.SaveSuffix(chosen)
        local names=W.AuctionLists.MembershipNames(chosen.item,suffix,V.SaveExact(chosen))
        d.mark:SetSaved(#names>0,Key(chosen),names)
        d.mark:Show()
        d.mark.saveItem,d.mark.saveSuffix=chosen.item,suffix
        d.mark.saveLabel=chosen.variants and ("Any "..(chosen.info.name or "item")) or (suffix~=0 and "This exact roll" or nil)
    end
    local snapshot=chosen.source=="live" and (W.AuctionReads.snapshot or p.liveSnapshot)
    local age=snapshot and math.max(0,GetTime()-snapshot.at)
    if age then d.fresh:SetText(UI.Ago(time()-age)) end
    local stamp = (p.stamp or "live") .. ":" .. tostring(p.selected) .. ":" .. W.Strategy.epoch
    if d.cached == stamp then return end
    d.cached = stamp
    local k=chosen.itemKey
    local variant=k and ((k.itemLevel or 0)~=0 or (k.itemSuffix or 0)~=0 or (k.battlePetSpeciesID or 0)~=0) or false
    local facts = W.Facts.Of(item,{references=true,market = p.market,variant=variant})
    if p.historyRow and p.researchMarketKey=="server" and W.ServerMarket then
        local observed=W.ServerMarket.Project(item,p.historyVariant,"minimum",14)
        if observed and observed.facts then facts=observed.facts end
        d.kind:SetText("External observed reference · not a current offer")
    end
    DetailRows(d, facts)
    local live=chosen.source=="live"
    if live then
        -- What am I buying? One prominent per-item price, availability and freshness beneath it.
        d.summary.heading:SetText("Selected listing")
        local each=chosen.priceEach or chosen.commodity or chosen.auctionID==nil
        local price=Money(chosen.unit or chosen.total)
        local avail=chosen.qty and (chosen.qty.." available at this price") or (chosen.auctionID and "Single listing" or "")
        local fresh=age and UI.Ago(time()-age) or ""
        local lines={price..((chosen.priceEach or chosen.commodity) and " each" or ""),
            avail..(fresh~="" and (" · Updated "..fresh) or "")}
        if chosen.auctionID and not chosen.commodity and chosen.total then
            lines[3]="Buyout total: "..Money(chosen.total)
            if chosen.priceEach then lines[4]="One item per buyout" end
        end
        if chosen.bid and chosen.bid>0 then lines[#lines+1]="Bid from "..Money(chosen.bid) end
        for i,t in ipairs(d.factLines) do t:SetText(lines[i] or "");t:SetShown(lines[i]~=nil) end
        d.fresh:SetText("")
    else d.summary.heading:SetText("Market Summary · stored") end
    if not age and not live then d.fresh:SetText(facts.age and UI.Ago(time()-facts.age) or "No saved data") end
    local market=p.market or SavedMarket(p)
    if d.pollFor~=p.selected then d.pollFor=p.selected;d.polls=0 end
    local chart=V.HistoryFor(item,variant,market,(d.polls or 0)>60,{market=p.researchMarketKey,serverVariant=p.historyVariant,identity=chosen})
    d.chartKind=chart.state
    d.spinner:SetShown(chart.state=="loading")
    -- Inline loading uses the same authored ring; the caption stays inside its card.
    local loading=chart.state=="loading"
    d.chartMsg:ClearAllPoints();d.chartMsg:SetPoint("TOPLEFT",loading and 36 or 12,loading and -32 or -34);d.chartMsg:SetPoint("RIGHT",-12,0)
    d.chartMsg:SetHeight(loading and 24 or 34);d.chartMsg:SetJustifyV(loading and "MIDDLE" or "TOP")
    if chart.state=="loading" then
        -- Re-check shortly; data that arrives later replaces this state without another click.
        d.polls=(d.polls or 0)+1
        if d.polls<=60 and not d.pollTimer and C_Timer and C_Timer.After then
            d.pollSerial=(d.pollSerial or 0)+1
            local serial=d.pollSerial
            local function Ready()
                if serial~=d.pollSerial then return end
                d.pollTimer=nil;d.cached=nil
                if d:IsVisible() and A.Mode()=="browse" and not p.visualReview then A.Schedule() end
            end
            if C_Timer.NewTimer then d.pollTimer=C_Timer.NewTimer(.25,Ready)
            else d.pollTimer=true;C_Timer.After(.25,Ready) end
        end
    end
    -- Item Advisor only when it has advice for this selection.
    local rec = variant and {text="Variant-specific advice unavailable",reasons={"Base-item prices are excluded."}} or AD.Decide(item, false)
    d.recommendation = rec
    d.advice:SetText(rec.text or "Not enough data to compare")
    d.evidence:SetText((W.Advisor.EVIDENCE[rec.evidence] or "Limited evidence") .. "\n" .. table.concat(rec.reasons or {}, "\n"))
    d.advisorUseful=not variant and rec.text~=nil and rec.text~="Not enough data to compare" and rec.text~=""
    -- Show the chart BEFORE giving it data: a hidden chart clears itself and has no size, which left the first selection drawing
    -- "No supported history" until the next click re-fed it.
    d:LayoutBody(live,chart.state=="chart",d.advisorUseful)
    if chart.state=="chart" then
        d.chart:Set(chart.series,UI.Money,chart.key)
        if d.chart.Render then d.chart:Render() end
        d.chartLabel:SetText(chart.label);d.chartMsg:SetText("")
    else
        d.chart:Clear();d.chartLabel:SetText("");d.chartMsg:SetText(chart.text)
    end
end
Paint = function(p)
    D.Count("paints")
    p.list:SetData(p.rows or {}, p.error and "Saved observations could not be read. Use Search Saved Data to retry." or
        p.job and "Loading saved observations…" or p.market and "No stored observations match these filters." or
        "No saved market observations yet. Prices are never scanned automatically.",p.job and "loading")
    p.status:SetText(p.error and "Could not read observations" or p.job and "Loading stored observations…" or
        (tostring(#(p.rows or {})) .. " stored item observations" .. (p.capped and " · catalog limited to 20,000 items" or "")))
    p.list.box:SetAlpha(1)
    p.detail.buy:SetEnabled(false)
    Detail(p)
    if LayoutResults then LayoutResults(p,p.historyRow~=nil or p.selected~=nil and #(p.rows or {})>0) end
    if SyncEmpty then SyncEmpty(p) end
    if A.UpdateBusy then A.UpdateBusy() end
end
Start = function(p, reset)
    if p.visualReview then return end
    if p.job and p.job.discovering and D.SameMarket(p.market,SavedMarket(p)) and p.stamp==Stamp(SavedMarket(p),p) then
        p.refilter=true
        if reset then p.selected=nil;p.list:ScrollTop();p.pendingView=nil end
        return
    end
    if p.job and p.job.Cancel then p.job:Cancel() end
    p.token = p.token + 1
    p.state = "loading"
    if p.categoryList then p.categoryList:Layout() end
    local mine = p.token
    local view = reset and nil or (p.pendingView or p.viewport or A.Capture(p.list, Key))
    p.viewport = nil; p.pendingView = view
    if reset then p.list:ScrollTop(); p.selected = nil end
    local market=SavedMarket(p)
    local stamp=Stamp(market,p)
    local sourceKey=market and market.key or "none"
    if p.sourceKey and p.sourceKey~=sourceKey then p.rows={};p.selected=nil end
    p.sourceKey=sourceKey
    local cached=D.SameMarket(p.market,market) and p.stamp==stamp and p.catalog or nil
    if not cached then D.Count("invalidations");p.catalog,p.known,p.dirty=nil,nil,nil end
    p.market,p.stamp=market,stamp
    p.error = nil
    p.rows=p.rows or {}
    p.detail.cached = nil
    local opt=Options(p);opt.catalog=cached
    p.job = D.Job(opt)
    Paint(p)
    local function Step()
        if mine ~= p.token or not A.IsShown() or A.Mode() ~= "browse" then return end
        local ok, done, err = pcall(p.job.Step, p.job)
        if not ok then err, done = "failed", true end
        if not done then C_Timer.After(0, Step); return end
        local job = p.job
        if err and job.Cancel then job:Cancel() end
        p.job, p.error, p.capped = nil, err, job.capped
        p.rows = err and p.rows or job.rows
        if not err then
            p.catalog,p.known=job.catalog,job.seen;D.Patch(p,Options(p))
            if p.refilter then p.refilter=nil;Start(p,true);return end
        end
        p.state = err or (#p.rows > 0 and "results" or p.market and "no matching items" or "no stored data")
        local exists = false
        for _, r in ipairs(p.rows) do if r.item == p.selected then exists = true; break end end
        if not exists then p.selected = p.rows[1] and p.rows[1].item end
        Paint(p); A.Restore(p.list, view, Key); p.pendingView = nil
        if not D.SameMarket(p.market,SavedMarket(p)) or p.stamp~=Stamp(SavedMarket(p),p) then A.Schedule() end
    end
    local Advance=Step
    Step=function()
        local ok,why=pcall(Advance)
        if ok or mine~=p.token then return end
        if p.job and p.job.Cancel then p.job:Cancel() end
        p.token=p.token+1;p.job,p.dirty,p.refilter=nil,nil,nil
        p.error,p.state="failed","failed";D.Count("errors")
        p.status:SetText("Could not read observations · search saved data to retry")
        pcall(Paint,p);R.Fault("auction catalog callback",why)
    end
    C_Timer.After(0, Step)
    C_Timer.After(15, function()
        if mine ~= p.token or not p.job then return end
        p.token = p.token + 1
        if p.job.Cancel then p.job:Cancel() end
        p.job, p.error, p.state = nil, "timed out", "timed out"
        Paint(p)
    end)
end
-- Setup can fail before a new timer/deadline is installed. Invalidate and
-- clear any superseded job even when market identity/catalog construction fails.
local Begin=Start
Start=function(p,reset)
    local ok,err=pcall(Begin,p,reset)
    if ok then return end
    if p.job and p.job.Cancel then p.job:Cancel() end
    p.token=p.token+1
    p.job,p.rows,p.market,p.stamp,p.pendingView=nil,{},nil,nil,nil
    p.error,p.state="data unavailable","data unavailable"
    pcall(Paint,p)
    R.Fault("auction preview search",err)
end
local function Filter(p, name, value)
    if p.visualReview then return end
    if p[name] == value then return end
    p[name] = value
    if name=="category" then NormalizeSort(p) end
    if A.Live() then
        p.historyRow,p.historyVariant,p.researchMarketKey=nil,nil,nil
        p.liveMode=true;p.liveSnapshot=nil;p.inspecting=false;p.returnBrowse=nil;p.showBrowseCache=false
        if p.job and p.job.Cancel then p.job:Cancel();p.job=nil end
        W.AuctionReads.Abandon("Filters changed.")
        p.rows={};p.list:SetData({},"Filters changed. Click Search for fresh live results.")
        if p.categoryDrop then p.categoryDrop:Refresh();p.qualityDrop:Refresh();p.sortDrop:Refresh() end
        if p.RefreshCategories then p.RefreshCategories() end
        for key,button in pairs(p.categoryButtons or {}) do button:SetOn(key==p.category) end
        for key,button in pairs(p.qualityButtons or {}) do button:SetOn(key==p.quality) end
        if p.exactButton then p.exactButton:SetOn(p.exact) end
        -- Category, quality, exact-name and sort changes search immediately;
        -- level boxes still wait for Search so typing does not spam requests.
        if name=="category" or name=="quality" or name=="exact" or name=="sort" or name=="usable" or name=="uncollected" then
            if name=="sort" and p.sort:gsub("Desc$","")~="Name" and p.sort:gsub("Desc$","")~="Price" then A.Schedule();return end
            SubmitLive(p);return
        end
        A.Schedule();return
    end
    p.liveMode=false -- editing research never relabels stored rows as live
    if name=="category" and p.expanded then
        local key=value
        while type(key)=="string" do
            key=key:match("^(.*)%.%d+$")
            if key then p.expanded[key]=true else break end
        end
    end
    if p.categoryDrop then p.categoryDrop:Refresh(); p.qualityDrop:Refresh() end
    if p.RefreshCategories then p.RefreshCategories() elseif p.categoryList then p.categoryList:Layout() end
    if p.exactButton then p.exactButton:SetOn(p.exact);p.tradeButton:SetOn(p.auctionable) end
    if p.sortDrop then p.sortDrop:Refresh() end
    for key, button in pairs(p.categoryButtons or {}) do button:SetOn(key == p.category) end
    for key, button in pairs(p.qualityButtons or {}) do button:SetOn(key == p.quality) end
    Start(p, true)
end
function V.Filter(name, value)
    if not page then return end
    if name=="sort" then SortBy(page,value)
    elseif ({category=true,quality=true,exact=true,auctionable=true,usable=true,uncollected=true,minrequiredLevel=true,maxrequiredLevel=true,minitemLevel=true,maxitemLevel=true})[name] then Filter(page,name,value) end
end
function V.Search(query)
    if not page then return end
    page.liveMode=false;page.researchSaved=true;page.inspecting=false;page.returnBrowse=nil;page.showBrowseCache=false
    local history=page.pendingHistory;page.pendingHistory=nil
    page.historyRow=history and {item=history.item,info=AD.Info(history.item),source="reference",itemKey=history.itemKey} or nil
    page.historyVariant=history and history.serverVariant or nil
    page.query = W.Text(query, 200) or ""
    page.search:SetText(page.query)
    page.search.hint:SetShown(page.query == "" and not page.search:HasFocus())
    Start(page, true)
end
function V.Select(item, key)
    if not page then return end
    local selected=key or item
    for _,row in ipairs(page.rows or {}) do
        if Key(row)==selected and page.liveMode and row.liveKind=="browse" then
            AD.Request(item)
            if row.variants then A.Browse.OpenGroup(page,row.item) else Inspect(page,row) end
            return
        end
    end
    page.selected=selected;AD.Request(item)
    page.detail.scroll:SetVerticalScroll(0)
    for _,r in ipairs(page.list.rows) do if r.data then r:SetSelected(Key(r.data)==selected) end end
    Detail(page)
end
function A.OpenBrowse(item, qty, opt)
    item = W.Int(item, 1, W.MAX_ID)
    if not item or not A.IsShown() then return false end
    A.Go("browse")
    if A.Live() and opt and opt.live then
        page.historyRow,page.historyVariant,page.researchMarketKey=nil,nil,nil
        page.neededQuantity=qty;page.neededItem=item;page.researchSaved=false;page.liveMode=true;page.inspecting=true
        page.search:SetText(AD.Info(item).name)
        -- Search only with a key the game has returned (an item ID alone has the wrong item level for gear and is never
        -- answered); otherwise run the ordinary name search so the results offer the real keys.
        local suffix=W.Int(opt.suffix,0,W.MAX_ID) or 0
        local key=W.AuctionLists and W.AuctionLists.KnownKey(item,suffix)
        local ok,why
        if key then ok,why=W.AuctionReads.Search(key)
        elseif opt.named then page.liveMode=false;ok=SubmitLive(page);why=ok and nil or "Search could not start."   -- Lists only
        else ok,why=W.AuctionReads.Search({itemID=item,itemLevel=0,itemSuffix=suffix,battlePetSpeciesID=0}) end
        if not ok then A.Note(why) end
        A.Schedule();return ok
    end
    page.researchMarketKey=opt and opt.market or nil
    page.pendingHistory=opt and opt.historyOnly and {item=item,itemKey=opt.itemKey,serverVariant=opt.serverVariant} or nil
    page.forceItem = item
    for key,box in pairs(page.levelInputs) do page[key]=nil;box:SetText("") end
    page.category, page.quality, page.exact, page.auctionable = "all", -1, false, false
    page.categoryDrop:Refresh(); page.qualityDrop:Refresh()
    V.Search(tostring(item))
    if opt and opt.historyOnly then AD.Request(item,true) end
    A.Note("Find " .. tostring(qty or "the needed") .. " of this item at an auctioneer. This preview shows history; purchasing is unavailable.")
    return true
end
-- Blizzard shows extra browse columns by item class; mirror that.
local GEAR={{"Req. level","req"},{"Item level","ilvl"}}
local COLUMNS={[2]=GEAR,[4]=GEAR,[0]={{"Req. level","req"}},[1]={{"Slots","slots"}},
    [9]={{"Skill","skill"}},[3]={{"Item level","ilvl"}},[8]={{"Item level","ilvl"}}}
local COL_W=72
local PRICE_W,QTY_W=110,70
local PRICE_RIGHT=28
local function QtyRight() return PRICE_RIGHT+PRICE_W+24 end
local function ExtraRight() return QtyRight()+QTY_W+24 end
local NO_COLUMNS={}
local function ExtraValue(row,kind)
    if kind=="req" then return row.info.requiredLevel
    elseif kind=="ilvl" then return row.info.itemLevel end
    return A.Variants.Extra(row,kind)
end
local colCache={}
local function ExtraColumns(p)
    local node=p.nativeByID and p.nativeByID[p.category]
    local f=node and node.filters and node.filters[1]
    local cols=f and COLUMNS[f.classID] or NO_COLUMNS
    if not (p.variantGroup and p.liveRows and #cols>0) then return cols end
    -- In a variant drill-down, a column is hidden only when every member of the whole group shows the same value.
    local members=A.Variants.Members(p.liveRows,p.variantGroup)
    local keep,sig={}, {}
    for _,col in ipairs(cols) do
        local first,differs
        for i,row in ipairs(members) do
            local v=row.info and ExtraValue(row,col[2])
            if i==1 then first=v elseif v~=first then differs=true;break end
        end
        if differs or #members<2 then keep[#keep+1]=col;sig[#sig+1]=col[2] end
    end
    if #keep==#cols then return cols end
    local id=table.concat(sig,"|")..":"..tostring(f.classID)
    colCache[id]=colCache[id] or keep
    return colCache[id]
end
-- What a bookmark saves: a grouped row saves the base item (any variant); a variant row saves its own suffix.
function V.SaveSuffix(row)
    if row.variants then return 0 end
    return W.Int(row.itemKey and row.itemKey.itemSuffix,0,W.MAX_ID) or 0
end
function V.SaveExact(row) return not row.variants end
function V.Release()
    if page then for _,row in ipairs(page.list.rows) do if row.SyncHover then row:SyncHover() end end end
end
function V.Hold(row) if row and row.SyncHover then row:SyncHover() end end
local function MakeRow(parent)
    local r = CreateFrame("Button", nil, parent)
    UI.Hover(r)
    r.pic = UI.ItemIcon(r, R.QuietForged and R.DesignTokens.geometry.tableIconSize or 34); r.pic:SetPoint("LEFT", 8, 0)
    r.name = A.Text(r, "", 14, 50, -10, -274)
    r.sub = A.Text(r, "Stored observation", 12, 50, R.QuietForged and -24 or -31, -12, UI.K.text)
    r.qty = UI.Text(r, 13, UI.K.text); r.qty:SetWidth(42); r.qty:SetJustifyH("RIGHT"); r.qty:SetPoint("RIGHT", -222, 6)
    r.unit = UI.Text(r, 13, UI.K.text); r.unit:SetWidth(100); r.unit:SetJustifyH("RIGHT"); r.unit:SetPoint("RIGHT", -116, 6)
    r.extra={}
    for i=1,2 do r.extra[i]=UI.Text(r,13,UI.K.text);r.extra[i]:SetWidth(COL_W-8);r.extra[i]:SetJustifyH("RIGHT") end
    r.total = UI.Text(r, 13, UI.K.text); r.total:SetWidth(106); r.total:SetJustifyH("RIGHT"); r.total:SetPoint("RIGHT", -8, 6)
    r.mark=A.Bookmark(r,function(b)
        local row=r.data
        if page.visualReview then return end
        if row then
            local name=AD.Info(row.item).name or "item"
            local label=row.variants and ("Any "..name) or (V.SaveSuffix(row)~=0 and "This exact roll" or nil)
            A.OpenSaveMenu(b,row.item,V.SaveSuffix(row),function() if page then page.list:Layout() end end,label)
        end
    end)
    r:Follow(r.mark)
    local setHot=r.SetHot
    r.SetHot=function(self,on) setHot(self,on);self.mark:Refresh() end
    r.mark.onClosed=function() V.Hold(r) end
    r:HookScript("OnHide",function(self) self.mark:Rest();self.mark.identity=nil end)
    r:RegisterForClicks("LeftButtonUp","RightButtonUp")
    r:SetScript("OnClick", function(self,button)
        local row=self.data
        if not row or page.visualReview and button~="RightButton" then return end
        if button=="LeftButton" and IsModifiedClick and IsModifiedClick("DRESSUP") then
            -- Ctrl-click previews the item on the character, like any other item.
            local link=row.link
            if not link and row.itemKey and C_AuctionHouse and C_AuctionHouse.GetItemKeySampleLink then
                local ok,value=pcall(C_AuctionHouse.GetItemKeySampleLink,row.itemKey)
                if ok and type(value)=="string" then link=value end
            end
            link=link or (row.info and row.info.link) or (row.item and GetItemInfo and select(2,GetItemInfo(row.item)))
            if link then
                local dress=DressUpItemLink or DressUpLink
                if R.AuctionHost and R.AuctionHost.PanelGrace then R.AuctionHost.PanelGrace() end
                if dress then pcall(dress,link) end
            end
            return
        end
        if button=="RightButton" then
            R.Interact.HideTip(self)
            if not self.contextMenu then
                local quick={label="Quick buy…",action=function() if self.data then A.QuickBuy(self.data) end end}
                local inspect={label="Inspect live listings",action=function() if self.data then Inspect(page,self.data) end end}
                local lists={label="Manage lists",maxEntries=W.AuctionLists.MAX_LISTS+1,children=function()
                    local selected=self.data
                    if not selected then return {} end
                    local entries=A.ListMenuEntries(self,selected.item,V.SaveSuffix(selected),function() page.list:Layout();Detail(page) end,
                        selected.variants and "Any variant" or nil)
                    if page.visualReview then for _,entry in ipairs(entries) do entry.disabled=true end end
                    return entries
                end}
                self.contextEntries={quick,inspect,lists}
                self.contextMenu=R.DesignComponents.ContextMenu(R.QuietForged.Context(self),self,240,self.contextEntries)
                self:HookScript("OnHide",function() self.contextMenu:CloseMenu() end)
            end
            self.contextEntries[1].disabled=page.visualReview~=nil or not(A.Live() and row.source=="live")
            self.contextEntries[3].disabled=page.visualReview~=nil
            self.contextEntries[2].disabled=page.visualReview~=nil or not(A.Live() and row.source=="live" and row.liveKind=="browse")
            self.contextMenu:OpenMenu()
        elseif page.search:HasFocus() and IsModifiedClick("CHATLINK") then
            page.search:SetText(row.info.name);page.search:SetCursorPosition(#page.search:GetText())
        else V.Select(row.item,Key(row)) end
    end)
    r.fill = function(self, data)
        self.data = data
        if data.source=="live" and (not data.info.known or not data.info.icon) then
            page.liveRequested=page.liveRequested or {}
            if not page.liveRequested[data.item] then
                page.liveRequested[data.item]=true;AD.Request(data.item,true)
            end
        end
        local browse=data.source=="live" and data.liveKind=="browse"
        local shift=browse and 110 or 0
        local numericY=(data.source~="live" or browse and page.variantGroup and not data.variants) and 5 or 0
        self.total:SetShown(not browse)
        self.total:ClearAllPoints();self.total:SetPoint("RIGHT",-8,numericY)
        self.qty:ClearAllPoints();self.unit:ClearAllPoints()
        if browse then
            self.qty:SetWidth(QTY_W);self.qty:SetJustifyH("RIGHT");self.qty:SetPoint("RIGHT",-QtyRight()+20,numericY)
            self.unit:SetWidth(PRICE_W)
            self.unit:SetJustifyH("RIGHT")   -- prices are right-aligned under their header
        else
            self.qty:SetWidth(42);self.qty:SetJustifyH("RIGHT");self.qty:SetPoint("RIGHT",-222,numericY)
            self.unit:SetJustifyH("RIGHT")
        end
        self.unit:SetPoint("RIGHT",browse and -PRICE_RIGHT+20 or -116,numericY)
        local cols=browse and page.extraCols or {}
        for i=1,2 do
            local fs=self.extra[i];fs:SetJustifyH("RIGHT")
            if cols[i] then
                fs:ClearAllPoints();fs:SetPoint("RIGHT",-ExtraRight()+20-(#cols-i)*COL_W,numericY)
                local v=ExtraValue(data,cols[i][2]);fs:SetText(v and tostring(v) or "—");fs:Show()
            else fs:Hide() end
        end
        -- The bookmark owns a fixed slot at the right end of the name column, so the price columns never move.
        local saveable=browse or data.source~="live"
        local limit=browse and (-ExtraRight()+20-#cols*COL_W-12) or -286
        self.mark:SetShown(saveable)
        -- The slot is reserved inside the Item column (text truncates before it); the bookmark sits right after the text.
        local nameRight=limit-(saveable and 36 or 0)
        self.name:ClearAllPoints();self.name:SetPoint("LEFT",50,0);self.name:SetPoint("RIGHT",nameRight,0)
        if R.QuietForged and data.source~="live" then
            self.name:ClearAllPoints();self.name:SetPoint("TOPLEFT",50,-4);self.name:SetPoint("RIGHT",nameRight,0)
        end
        local title=data.info.name
        local variantSub
        if browse and data.variants then
            title=title.." |cff9d9d9d("..data.variantCount.." variants)|r"
        elseif browse and page.variantGroup then
            self.name:ClearAllPoints();self.name:SetPoint("TOPLEFT",50,R.QuietForged and -4 or -10);self.name:SetPoint("RIGHT",nameRight,0)
            local label,stats=A.Variants.Describe(data)
            if label and label~=title then title=title.." "..label end
            variantSub=stats or ""
        end
        self.pic.tex:SetTexture(data.info.icon or UI.ICON_BLANK); self.name:SetText(title)
        UI.ItemQuality(self.name, data.info.quality)
        if saveable then
            local text,box=self.name:GetStringWidth() or 0,self.name:GetWidth() or 0
            self.mark:ClearAllPoints()
            -- The entire 32px hit target stays within the reserved name gutter.
            if box>1 then
                self.mark:SetPoint("LEFT",self,"LEFT",54+math.floor(math.min(text,box)),0)
            else
                self.mark:SetPoint("RIGHT",self,"RIGHT",limit,0)
            end
            self.mark.reviewOnly=page.visualReview~=nil
            local names=page.visualReview and (data.reviewListNames or {}) or W.AuctionLists.MembershipNames(data.item,V.SaveSuffix(data),V.SaveExact(data))
            self.mark:SetSaved(#names>0,Key(data),names)
        else
            self.mark:SetSaved(false)
        end
        self.qty:SetText(data.qty and tostring(data.qty) or "—")
        self.unit:SetText(Money(data.unit)); self.total:SetText(data.source=="live" and
            (data.total and Money(data.total) or data.bid and ("Bid "..Money(data.bid)) or "—") or
            data.estimate and ("~" .. UI.Money(data.estimate)) or "—")
        self.sub:SetText((data.source=="live" and "Live experimental · " or "Stored · ") .. (data.info.category or "Metadata unavailable") .. " · Req " .. tostring(data.info.requiredLevel or "?") .. " · iLvl " .. tostring(data.info.itemLevel or "?") .. (data.source=="live" and (data.commodity and " · available at this price" or data.priceEach and " · price per item" or data.total and " · exact listing total" or data.bid and " · bid only" or " · grouped minimum") or data.at and (" · " .. UI.Ago(data.at)) or " · no saved price"))
        if data.source=="live" then
            self.sub:SetShown(variantSub~=nil)
            if variantSub then self.sub:SetText(variantSub) end
        else self.sub:Show() end
        self:SetSelected(page.selected == Key(data))
        self.pic:SetShown(not page.offerOnly);self.name:SetShown(not page.offerOnly)
        if page.offerOnly then
            self.sub:Hide();self.mark:Hide()
            self.qty:ClearAllPoints();self.qty:SetPoint("LEFT",6,0);self.qty:SetWidth(90);self.qty:SetJustifyH("RIGHT")
            self.unit:ClearAllPoints();self.unit:SetPoint("RIGHT",page.offerCommodity and -8 or -198,0);self.unit:SetWidth(150)
            self.total:ClearAllPoints();self.total:SetPoint("RIGHT",-8,0);self.total:SetWidth(160);self.total:SetShown(not page.offerCommodity)
            for _,text in ipairs(self.extra) do text:Hide() end
        end
    end
    -- UI.Hover owns the mouse scripts. Attaching the tooltip through its
    -- supported hooks preserves highlights and refreshes recycled rows safely.
    r.TipEnter=function(self)
        local row=self.data
        if not row or not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        if page.visualReview then
            GameTooltip:SetText(row.info.name);GameTooltip:AddLine("Synthetic visual fixture · not a live listing",nil,nil,nil,true);GameTooltip:Show();return
        end
        local link=row.link
        if not link and row.itemKey and C_AuctionHouse and C_AuctionHouse.GetItemKeySampleLink then
            local ok,value=pcall(C_AuctionHouse.GetItemKeySampleLink,row.itemKey)
            if ok and type(value)=="string" then link=value end
        end
        local ok
        if link then ok=pcall(GameTooltip.SetHyperlink,GameTooltip,link)
        elseif row.itemKey and GameTooltip.SetItemKey then
            local level
            if C_AuctionHouse and C_AuctionHouse.GetItemKeyRequiredLevel then
                local read,value=pcall(C_AuctionHouse.GetItemKeyRequiredLevel,row.itemKey)
                if read then level=value end
            end
            ok=pcall(GameTooltip.SetItemKey,GameTooltip,row.itemKey.itemID,row.itemKey.itemLevel,row.itemKey.itemSuffix,level)
        else ok=pcall(GameTooltip.SetItemByID,GameTooltip,row.item) end
        if ok then GameTooltip:Show() else GameTooltip:Hide() end
    end
    r.TipLeave=function(self) R.Interact.HideTip(self) end
    return r
end
local function BuildDetail(p)
    local d = A.Details(p, 370); p.detail = d
    R.DesignComponents.BindReveal(R.QuietForged.Context(p),d)
    d:SetPoint("TOPRIGHT", 0, -88); d:SetPoint("BOTTOMRIGHT", 0, 0)
    d.scroll:ClearAllPoints();d.scroll:SetPoint("TOPLEFT",6,-6);d.scroll:SetPoint("BOTTOMRIGHT",-24,132)
    -- No heavy box: the live price reads as part of the header; stored mode keeps its heading.
    d.summary = CreateFrame("Frame", nil, d.body); d.summary:SetHeight(126)
    d.summary.heading = A.Text(d.summary, "Market Summary · stored", 15, 12, -9, -12, UI.K.bronzeText)
    d.summary:SetPoint("TOPLEFT", 4, -100); d.summary:SetPoint("TOPRIGHT", -4, -100)
    d.factLines = {}
    for i=1,8 do d.factLines[i] = A.Text(d.summary,"",12,12,-31-(i-1)*18) end
    UI.CL.Font(d.factLines[1],12)
    -- Header actions: Save to list bookmark and Compare sit with the item name.
    d.name:ClearAllPoints();d.name:SetPoint("TOPLEFT",82,-14);d.name:SetPoint("RIGHT",d.body,"RIGHT",-92,0)
    d.mark=A.Bookmark(d.body,function(b)
        if b.saveItem and not page.visualReview then A.OpenSaveMenu(b,b.saveItem,b.saveSuffix or 0,function() if page then page.list:Layout() end end,b.saveLabel) end
    end,24)
    d.mark:SetPoint("TOPRIGHT",-12,-14)
    d.fresh = A.Text(d.body, "", 11, 10, -290, -8, UI.K.textDim)
    d.fresh:ClearAllPoints();d.fresh:SetPoint("TOPLEFT",12,-234);d.fresh:SetPoint("RIGHT",-8,0)
    d.fresh:SetHeight(18);d.fresh:SetWordWrap(false)
    local chartCard = A.Card(d.body, "Lowest observed price · 14 days", 238)
    chartCard:SetPoint("TOPLEFT",4,-262);chartCard:SetPoint("TOPRIGHT",-4,-262)
    d.chartCard=chartCard
    d.chart=UI.AdvancedMarketChart(chartCard,320,154)
    d.chartLabel=A.Text(chartCard,"",11,12,-32,-12,UI.K.textDim);d.chartLabel:SetWordWrap(false)
    d.chartMsg=A.Text(chartCard,"",12,12,-34,-12,UI.K.textDim);d.chartMsg:SetWordWrap(true);d.chartMsg:SetHeight(34)
    d.spinner=R.QuietForged and R.DesignComponents.Loading(R.QuietForged.Context(chartCard),chartCard,20) or CreateFrame("Frame",nil,chartCard,"SpinnerTemplate");d.spinner:SetSize(20,20);d.spinner:SetPoint("TOPLEFT",chartCard,"TOPLEFT",12,-34);d.spinner:Hide()
    d.chartMsg:ClearAllPoints();d.chartMsg:SetPoint("TOPLEFT",chartCard,"TOPLEFT",40,-34);d.chartMsg:SetPoint("RIGHT",-12,0)
    d.chart:SetPoint("TOPLEFT",8,-50);d.chart:SetPoint("TOPRIGHT",-8,-50)
    d:HookScript("OnHide",function()
        d.pollSerial=(d.pollSerial or 0)+1
        if d.pollTimer and d.pollTimer~=true and d.pollTimer.Cancel then d.pollTimer:Cancel() end
        d.pollTimer=nil;d.cached=nil;d.spinner:Hide()
    end)
    d.advisor = A.Card(d.body, "Item Advisor", 112)
    d.advisor:SetPoint("TOPLEFT",4,-496);d.advisor:SetPoint("TOPRIGHT",-4,-496)
    d.advice = A.Text(d.advisor, "", 14, 12, -31, -12, UI.K.bronzeText)
    d.advice:SetWordWrap(true); d.advice:SetHeight(32)
    d.evidence = A.Text(d.advisor, "", 11, 12, -68, -12, UI.K.textDim)
    d.evidence:SetWordWrap(true); d.evidence:SetHeight(38)
    UI.TipFn(d.advisor, "Item Advisor evidence", function()
        return d.recommendation and table.concat(d.recommendation.reasons or {}, "\n")
    end)
    d.body:SetHeight(574)
    d.body:SetHeight(664)

    d.footer=CreateFrame("Frame",nil,d);d.footer:SetHeight(122)
    d.footer:SetPoint("BOTTOMLEFT",4,4);d.footer:SetPoint("BOTTOMRIGHT",-4,4);UI.Panel(d.footer,"espresso")
    local quantityLabel=A.Text(d.footer,"Quantity",12,10,-8,-10,UI.K.textDim);d.quantityLabel=quantityLabel
    d.quantity=UI.L.EditBox(d.footer,90,28);UI.CL.Dress(d.quantity,"field")
    d.quantity:SetPoint("TOPLEFT",10,-28);d.quantity:SetMaxLetters(8);d.quantity:SetNumeric(true);d.quantity:SetText("1")
    d.quantityHint=UI.Text(d.footer,11,UI.K.textDim);d.quantityHint:SetPoint("LEFT",d.quantity,"RIGHT",10,0)
    d.buy = UI.Button(d.footer, "Buy unavailable", 122, "primary", function()
        if not A.Live() then return end
        local row=d.data
        A.RequestBuy(row,tonumber(d.quantity:GetText()))
    end, 32)
    d.buy:SetPoint("BOTTOMLEFT", 10, 10); d.buy:SetEnabled(false)
    d.quantity:HookScript("OnTextChanged",function() if d.data then Footer(p,d.data) end end)
    d.body:HookScript("OnSizeChanged",function(_,width)
        if width and width>1 and width~=d.measuredWidth then
            d.measuredWidth=width;d.cached=nil
            if d:IsVisible() then A.Schedule() end
        end
    end)
    -- Stacks the cards from the top so a missing chart or advisor leaves no empty plot behind.
    function d:LayoutBody(live,chartShown,advisorShown)
        self.layoutSig=nil
        local nameHeight=math.max(52,self.name:GetStringHeight() or 0)
        self.name:SetHeight(nameHeight)
        self.kind:ClearAllPoints();self.kind:SetPoint("TOPLEFT",12,-(20+nameHeight));self.kind:SetPoint("RIGHT",-90,0)
        self.kind:SetWordWrap(true)
        local kindHeight=self.kind:GetText()~="" and math.max(18,self.kind:GetStringHeight() or 0) or 0
        self.kind:SetHeight(math.max(1,kindHeight))
        local y=math.max(88,20+nameHeight+kindHeight+10)
        self.summary.heading:SetShown(not live)
        local sh=live and 0 or 30
        for i,t in ipairs(self.factLines) do
            t:ClearAllPoints();t:SetWordWrap(true)
            UI.CL.Font(t,(live and i==1) and 22 or 12)
            t:SetPoint("TOPLEFT",12,-sh);t:SetPoint("RIGHT",-12,0)
            if t:GetText()~="" and t:IsShown() then
                local height=math.max((live and i==1) and 32 or 20,t:GetStringHeight() or 0)
                t:SetHeight(height);sh=sh+height+4
            else t:SetHeight(1) end
        end
        sh=sh+6
        self.summary:SetHeight(sh);self.summary:ClearAllPoints()
        self.summary:SetPoint("TOPLEFT",4,-y);self.summary:SetPoint("TOPRIGHT",-4,-y)
        y=y+sh+6
        self.fresh:SetShown(not live)
        if not live then self.fresh:ClearAllPoints();self.fresh:SetPoint("TOPLEFT",12,-y);self.fresh:SetPoint("RIGHT",-8,0);y=y+24 end
        self.chart:SetShown(chartShown)
        self.chartCard:SetHeight(chartShown and 218 or 78)
        self.chartCard:ClearAllPoints();self.chartCard:SetPoint("TOPLEFT",4,-y);self.chartCard:SetPoint("TOPRIGHT",-4,-y)
        y=y+(chartShown and 218 or 78)+8
        self.advisor:SetShown(advisorShown)
        if advisorShown then
            self.advisor:ClearAllPoints();self.advisor:SetPoint("TOPLEFT",4,-y);self.advisor:SetPoint("TOPRIGHT",-4,-y);y=y+112+8
        end
        self.body:SetHeight(y+8)
    end
end
-- Header click: Name/Price sort on the server (new search); everything else
-- re-orders the loaded results in place.
SortBy=function(p,key)
    if p.sort==key then return end
    p.scrollTopOnce=true
    if p.visualReview and R.TestLab and A.Context()=="preview" then
        p.sort=key;p.visualReview.sort=key;p.sortDrop:Refresh();A.Render();return
    end
    local base=key:gsub("Desc$","")
    if p.inspecting and p.liveMode and p.liveSnapshot then
        p.sort=key;p.sortDrop:Refresh();OrderBrowseRows(p.rows,key);p.list:SetData(p.rows);A.Render();return
    end
    if A.Live() and base~="Name" and base~="Price" then
        p.sort=key;p.sortDrop:Refresh()
        if p.liveMode and p.liveSnapshot then p.liveSnapshot=nil;A.Render() end
        return
    end
    Filter(p,"sort",key)
end
local function SortChoices(p)
    local choices={{"Price","Lowest price"},{"PriceDesc","Highest price"},{"Name","Item name: A–Z"},{"NameDesc","Item name: Z–A"},
        {"requiredLevel","Required level: low to high"},{"requiredLevelDesc","Required level: high to low"},
        {"itemLevel","Item level: low to high"},{"itemLevelDesc","Item level: high to low"}}
    if A.Live() or p.visualReview then
        choices[#choices+1]={"qty","Quantity: low to high"}
        choices[#choices+1]={"qtyDesc","Quantity: high to low"}
        local node=p.nativeByID and p.nativeByID[p.category]
        local filter=node and node.filters and node.filters[1]
        for _,col in ipairs(filter and COLUMNS[filter.classID] or NO_COLUMNS) do
            if col[2]=="slots" or col[2]=="skill" then
                choices[#choices+1]={col[2],col[1]..": low to high"}
                choices[#choices+1]={col[2].."Desc",col[1]..": high to low"}
            end
        end
    end
    return choices
end
NormalizeSort=function(p)
    for _,choice in ipairs(SortChoices(p)) do if p.sort==choice[1] then return end end
    p.sort="Price"
end
local function HeadKey(p,head)
    if not (p.visualReview or A.Live() and p.liveMode and not p.inspecting) then return nil end
    local kind=p.liveSnapshot and p.liveSnapshot.kind
    if kind and kind~="browse" and not p.offerOnly then return nil end
    if head==p.itemHead then return "Name" elseif head==p.unitHead then return "Price" elseif head==p.qtyHead then return "qty" end
    for i=1,2 do
        local col=p.extraCols and p.extraCols[i]
        if head==p.extraHeads[i] and col then
            return ({req="requiredLevel",ilvl="itemLevel"})[col[2]] or col[2]
        end
    end
end
local function SyncHeads(p)
    for head,btn in pairs(p.headButtons) do
        local key=HeadKey(p,head)
        btn.key=key;btn:SetShown(head:IsShown() and (btn.text~=nil or key~=nil));btn:EnableMouse(key~=nil)
        local text=(head:GetText() or ""):gsub(" \226\134[\145\147]$","")
        head:SetText(text)
        if not btn.text and key and (p.sort==key or p.sort==key.."Desc") then head:SetText(text..(p.sort==key and " ↑" or " ↓")) end
        if btn.text then
            btn.text:SetText(text)
            btn.arrow:SetState(key and (p.sort==key or p.sort==key.."Desc") or false,key and p.sort==key)
        end
    end
end
V.SyncHeads=SyncHeads
local function Build(p)
    page = p
    p.query,p.category,p.quality,p.metadata,p.token,p.sort = "","all",-1,0,0,"Price"
    p.rows = {}
    p.statFilter={}
    function p:ReviewDetails()
        return {component="AuctionBrowse",source=self.visualReview and "synthetic-fixture" or self.historyRow and "observed-reference" or self.liveMode and "live-auctioneer" or "saved-observations",
            exactOffers=self.offerOnly==true,availability=self.offerAvailability==true,commodity=self.offerCommodity==true,
            rows=#(self.rows or {}),populated=self.list and self.list:RowCount() or 0,headerOffset=self.headerOffset or 0,
            statHeight=self.stripH or 0,statVisible=self.statStrip and self.statStrip:IsShown() or false,
            historyVariant=self.historyVariant or "",historySource=self.researchMarketKey or "automatic"}
    end

    p.search = UI.Search(p, 300, 32, "Search saved items or item ID…")
    p.search:SetPoint("TOPLEFT", 0, 0); p.search:SetMaxLetters(200)
    p.categoryDrop = A.Dropdown(p, 220, function() return p.categoryChoices or D.CATEGORIES end, function() return p.category end, function(v) Filter(p,"category",v) end,{search=true,art=true,width=300})
    p.categoryDrop:SetPoint("LEFT",p.search,"RIGHT",10,0)
    p.qualityDrop = A.Dropdown(p, 160, function() return D.QUALITIES end, function() return p.quality end, function(v) Filter(p,"quality",v) end,{color=function(e)
        local q=e[1]
        if type(q)~="number" or q<0 then return end
        local r,g,b
        if C_Item and C_Item.GetItemQualityColor then r,g,b=C_Item.GetItemQualityColor(q) elseif GetItemQualityColor then r,g,b=GetItemQualityColor(q) end
        return r,g,b
    end})
    p.qualityDrop:SetPoint("LEFT",p.categoryDrop,"RIGHT",10,0)
    p.sortDrop=A.Dropdown(p,220,function() return SortChoices(p) end,
        function() return p.sort end,function(v) SortBy(p,v) end,{width=240})
    p.sortDrop:SetPoint("LEFT",p.qualityDrop,"RIGHT",10,0)
    p.submit = UI.Button(p,"Search Saved Data",164,"primary",function()
        if A.Live() then SubmitLive(p) else V.Search(p.search:GetText()) end
    end,32)
    p.submit:SetPoint("TOPRIGHT",0,0)
    p.search:SetScript("OnEnterPressed",function(self) self:ClearFocus();if A.Live() then SubmitLive(p) else V.Search(self:GetText()) end end)
    p.search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    p.search:HookScript("OnTextChanged",function(self)
        self.hint:SetShown(self:GetText()=="" and not self:HasFocus())
    end)
    local filters = A.Card(p,"Category",540); p.filters=filters
    filters:SetWidth(222); filters:SetPoint("TOPLEFT",0,-88); filters:SetPoint("BOTTOMLEFT",0,0)
    p.categoryButtons={}
    p.expanded={}
    local function SetTree(tree,byID)
        p.nativeReady=#tree>0;p.nativeByID=byID
        filters.heading:SetText(p.nativeReady and "Categories" or "Saved item groups")
        if #tree==0 then
            for _,e in ipairs(D.CATEGORIES) do tree[#tree+1]={key=e[1],name=e[2],depth=0} end
        end
        p.categoryTree=tree;p.categoryChoices={{"all","All Categories","npc:balance-scales",0}}
        local function Choices(nodes,depth)
            for _,n in ipairs(nodes) do
                if n.key~="all" then
                    local ok,art=pcall(W.AuctionCategories.Art,n)
                    p.categoryChoices[#p.categoryChoices+1]={n.key,n.name,ok and art or nil,depth}
                end
                Choices(n.children or {},depth+1)
            end
        end
        Choices(tree,0)
    end
    SetTree(W.AuctionCategories.Tree())
    local Refresh
    local function CategoryRow(parent)
        local r=CreateFrame("Button",nil,parent); UI.Hover(r,nil,"category")
        r.text=A.Text(r,"",13,22,-6,-8);r.text:SetWordWrap(true);r.text:SetHeight(32)
        r.art=r:CreateTexture(nil,"ARTWORK");r.art:SetSize(28,28)
        r.arrow=UI.CategoryArrow and UI.CategoryArrow(r) or UI.Chevron(r,18)
        if not UI.CategoryArrow then r.arrow:SetWidth(10);r.arrow:SetHeight(18) end
        r.arrow:SetPoint("LEFT",7,0)
        r:SetScript("OnClick",function()
            local n=r.data
            if not n then return end
            if #(n.children or {})>0 then p.expanded[n.key]=not p.expanded[n.key] end
            Filter(p,"category",n.key); Refresh()
        end)
        r.fill=function(self,n)
            self.data=n
            self.text:ClearAllPoints();self.text:SetPoint("TOPLEFT",56+n.depth*6,-6);self.text:SetPoint("RIGHT",-8,0)
            self.text:SetText(n.name)
            self.art:ClearAllPoints();self.art:SetPoint("LEFT",22+n.depth*6,0)
            UI.Art(self.art,W.AuctionCategories.Art(n),28)
            self.arrow:ClearAllPoints();self.arrow:SetPoint("LEFT",7+n.depth*6,0)
            self.arrow:SetShown(#(n.children or {})>0)
            if UI.CategoryArrow then self.arrow:SetExpanded(p.expanded[n.key])
            else self.arrow:SetText(p.expanded[n.key] and "▾" or "›") end
            self.arrow:SetAlpha(p.expanded[n.key] and 1 or 0.65)
            UI.Paint(self.text, UI.CategoryArrow and UI.K.text or n.depth==0 and UI.K.bronzeText or UI.K.text)
            self:SetSelected(p.category==n.key)
        end
        r.TipEnter=function(self)
            if not self.data or not GameTooltip then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(self.data.name);GameTooltip:Show()
        end
        r.TipLeave=function(self) R.Interact.HideTip(self) end
        return r
    end
    p.categoryList=UI.List(filters,42,CategoryRow,360,false,true)
    p.categoryList.box:SetPoint("TOPLEFT",6,-36);p.categoryList.box:SetPoint("BOTTOMRIGHT",-6,8)
    Refresh=function()
        local rows={}
        if p.nativeReady then rows[1]={key="all",name="All Categories",depth=0} end
        local function Add(nodes)
            for _,n in ipairs(nodes) do rows[#rows+1]=n;if p.expanded[n.key] then Add(n.children or {}) end end
        end
        Add(p.categoryTree);p.categoryList:SetData(rows);p.categoryDrop:Refresh()
    end
    p.SetCategoryTree=SetTree
    p.UpdateCategories=function()
        if p.nativeReady then return end
        local tree,byID=W.AuctionCategories.Tree()
        if #tree>0 then SetTree(tree,byID);p.category="all";Refresh();if not p.liveMode then Start(p,false) end end
    end
    p.RefreshCategories=Refresh
    Refresh()
    UI.Tip(filters,"Category hierarchy","Uses the loaded Forever category tree and native filters. Before native category data is available, saved research offers broad item groups. Native categories become available after a normal auctioneer visit.")
    p.levelInputs={}
    local levelX=0
    for i,field in ipairs({"requiredLevel","itemLevel"}) do
        local x0=levelX
        local label=A.Text(p,field=="requiredLevel" and "Required level" or "Item level",11,12,-1,-12,UI.K.textDim)
        label:ClearAllPoints();label:SetPoint("TOPLEFT",x0,-53)
        local captionWidth=math.max(74,math.ceil(label:GetStringWidth() or 0)+10)
        levelX=x0+captionWidth+56*2+6+24
        for j,prefix in ipairs({"min","max"}) do
            local key=prefix..field
            local box=UI.L.EditBox(p,56,28);UI.CL.Dress(box,"field")
            box:SetPoint("TOPLEFT",x0+captionWidth+(j-1)*62,-44);box:SetMaxLetters(6);box:SetNumeric(true)
            p.levelInputs[key]=box
            UI.Tip(box,"Level filters (minimum / maximum)","Blank bounds allow any level. Unknown levels are excluded when a bound is set. Item level filters and level sorting apply to loaded live results; use More results for partial searches.")
            box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            local function Apply(self)
                local text=self:GetText()
                local value=text~="" and W.Int(tonumber(text),0,W.MAX_ID) or nil
                if text~="" and not value then A.Note("Enter a whole level or leave blank.");return end
                Filter(p,key,value)
            end
            box:SetScript("OnTextChanged",Apply)
            box:SetScript("OnEnterPressed",function(self) self:ClearFocus();if A.Live() then SubmitLive(p) else V.Search(p.search:GetText()) end end)
        end
    end
    p.qualityButtons={}
    p.exactButton=UI.Segment(filters,"Exact name only",194,function() Filter(p,"exact",not p.exact); p.exactButton:SetOn(p.exact) end)
    p.exactButton:SetPoint("BOTTOMLEFT",12,146);p.exactButton:Hide()
    p.tradeButton=UI.Segment(p,"Tradeable types",120,function() Filter(p,"auctionable",not p.auctionable); p.tradeButton:SetOn(p.auctionable) end)
    p.tradeButton:SetPoint("TOPRIGHT",-128,-44)
    if p.tradeButton.PreferredWidth then p.tradeButton:SetWidth(p.tradeButton:PreferredWidth(120)) end
    p.usableButton=UI.Segment(p,"Usable",80,function() Filter(p,"usable",not p.usable); p.usableButton:SetOn(p.usable==true) end)
    p.usableButton:SetPoint("TOPRIGHT",-260,-44)
    p.uncollectedButton=UI.Segment(p,"Uncollected",124,function() Filter(p,"uncollected",not p.uncollected); p.uncollectedButton:SetOn(p.uncollected==true) end)
    p.uncollectedButton:SetPoint("LEFT",p.usableButton,"RIGHT",8,0)
    UI.Tip(p.usableButton,"Usable only","Only items your character can use.")
    UI.Tip(p.uncollectedButton,"Uncollected only","Only appearances/toys/pets you have not collected yet.")
    UI.Tip(p.tradeButton,"Tradeable item types","Filters known unbound/BoE/BoU base types. This is not proof that an owned copy can currently be auctioned. Unknown binding metadata is excluded.")
    p.reset=UI.Button(p,"Reset Filters",120,"secondary",function()
        for key,box in pairs(p.levelInputs) do p[key]=nil;box:SetText("") end
        p.category,p.quality,p.exact,p.auctionable,p.forceItem,p.sort="all",-1,false,false,nil,"Price"
        p.usable,p.uncollected=nil,nil;p.usableButton:SetOn(false);p.uncollectedButton:SetOn(false)
        p.exactButton:SetOn(false); p.tradeButton:SetOn(false);p.categoryList:Layout()
        p.categoryDrop:Refresh(); p.qualityDrop:Refresh();p.sortDrop:Refresh()
        for key,b in pairs(p.categoryButtons) do b:SetOn(key=="all") end
        for _,b in pairs(p.qualityButtons) do b:SetOn(false) end
        V.Search("")
    end,28)
    p.reset:SetPoint("TOPRIGHT",0,-44)
    -- Results sit on the quieter espresso surface (not the leather card) so the rows and stats carry the contrast.
    local tableCard=CreateFrame("Frame",nil,p);tableCard:SetHeight(100);UI.Panel(tableCard,"espresso")
    tableCard.heading=A.Text(tableCard,"Stored observations",17,12,-9,-12,UI.K.bronzeText,"serif");p.tableCard=tableCard
    tableCard:SetPoint("TOPLEFT",filters,"TOPRIGHT",10,0); tableCard:SetPoint("BOTTOMRIGHT",-380,0)
    tableCard.heading:Hide()
    if UI.HeaderBand then p.headerSurface=UI.HeaderBand(tableCard,4,31) end
    local function Head(text,w,x)
        local h=UI.Head(tableCard,text,w,"RIGHT"); h:SetPoint("TOPRIGHT",x,-14);return h
    end
    local itemHead=A.Text(tableCard,"Item",13,14,-14,-280,UI.K.bronzeText);p.itemHead=itemHead
    -- Lightweight breadcrumb: "‹ Results / Carving Knife" (text only, no button chrome).
    p.back=CreateFrame("Button",nil,tableCard);p.back:SetHeight(26);p.back:SetPoint("TOPLEFT",12,-9);p.back:Hide()
    p.back.text=UI.Text(p.back,13,UI.K.bronzeText);p.back.text:SetPoint("LEFT",0,0);p.back.text:SetWordWrap(false)
    p.back.line=p.back:CreateTexture(nil,"ARTWORK");p.back.line:SetColorTexture(1,1,1,0.35);p.back.line:SetHeight(1)
    p.back.line:SetPoint("BOTTOMLEFT",p.back.text,"BOTTOMLEFT",0,-1);p.back.line:SetPoint("BOTTOMRIGHT",p.back.text,"BOTTOMRIGHT",0,-1);p.back.line:Hide()
    p.back:SetScript("OnClick",function() Back(p) end)
    p.back:SetScript("OnEnter",function(self) self.line:Show();UI.Paint(self.text,UI.K.text) end)
    p.back:SetScript("OnLeave",function(self) self.line:Hide();UI.Paint(self.text,UI.K.bronzeText) end)
    p.extraHeads={}
    for i=1,2 do p.extraHeads[i]=Head("",COL_W-8,-100);p.extraHeads[i]:SetJustifyH("RIGHT");p.extraHeads[i]:Hide() end
    p.qtyHead=Head("Seen qty*",64,-246); p.unitHead=Head("Seen / item",100,-138); p.totalHead=Head("Est. value*",110,-28)
    if R.DesignComponents then
        p.qtyHead:SetText("Available");p.unitHead:SetText("Lowest price")
        QTY_W=math.max(QTY_W,R.DesignComponents.TextWidth(p.qtyHead))
        PRICE_W=math.max(PRICE_W,R.DesignComponents.TextWidth(p.unitHead))
        p.qtyHead:SetText("Seen qty*");p.unitHead:SetText("Seen / item")
        p.extraHeads[1]:SetText("Required level");p.extraHeads[2]:SetText("Item level")
        COL_W=math.max(COL_W,R.DesignComponents.TextWidth(p.extraHeads[1])+24,R.DesignComponents.TextWidth(p.extraHeads[2])+24)
        for _,head in ipairs(p.extraHeads) do head:SetWidth(COL_W-8);head:SetText("") end
    end
    p.headButtons={}
    for _,head in ipairs({itemHead,p.qtyHead,p.unitHead,p.extraHeads[1],p.extraHeads[2]}) do
        local b=CreateFrame("Button",nil,tableCard)
        b:SetAllPoints(head);b:SetHeight(22);b:Hide()
        if R.DesignComponents then
            head:SetAlpha(0)
            b.text=R.DesignComponents.Text(R.QuietForged.Context(tableCard),b,"tableHeader",head:GetText() or "",head==itemHead and "accentText" or "bodyText")
            b.text:SetPoint("LEFT",0,0);b.text:SetPoint("RIGHT",0,0);b.text:SetJustifyH(head==itemHead and "LEFT" or "RIGHT")
            b.text:SetWordWrap(false)
            b.headerFeedback=R.DesignComponents.HeaderFeedback(R.QuietForged.Context(tableCard),b)
            b.arrow=R.DesignComponents.SortIndicator(R.QuietForged.Context(tableCard),b,b.text,head~=itemHead)
        end
        b:SetScript("OnClick",function(self)
            local key=self.key
            if not key then return end
            SortBy(p,p.sort==key and key.."Desc" or key)
        end)
        if not b.headerFeedback then
            b:SetScript("OnEnter",function() UI.Paint(head,UI.K.text) end)
            b:SetScript("OnLeave",function() UI.Paint(head,UI.K.stone) end)
        end
        p.headButtons[head]=b
    end
    p.list=UI.List(tableCard,R.QuietForged and R.DesignTokens.geometry.tableRowHeight or 56,MakeRow,360,false,true)
    p.list.completeRows=true
    p.list.box:SetPoint("TOPLEFT",4,-36); p.list.box:SetPoint("BOTTOMRIGHT",-4,72)
    p.status=A.Text(tableCard,"",12,12,-1,-12,UI.K.textDim)
    p.status:ClearAllPoints(); p.status:SetPoint("BOTTOMLEFT",12,46); p.status:SetPoint("RIGHT",-12,0)
    local scope=A.Text(tableCard,"*Aggregated quantity at the cheapest tier.\nStored history; no current auctions or exact stacks.",11,12,-1,-12,UI.K.textDim)
    scope:ClearAllPoints(); scope:SetPoint("BOTTOMLEFT",12,12); scope:SetPoint("RIGHT",-12,0); scope:SetWordWrap(true); scope:SetHeight(30)
    p.scope=scope
    p.liveState=A.Text(tableCard,"Saved Market Data · historical observations",11,12,-1,-12,UI.K.textDim)
    p.liveState:ClearAllPoints();p.liveState:SetPoint("BOTTOMLEFT",12,86)
    p.live=UI.Button(filters,"Prepare live search",194,"secondary",function()
        if p.inspecting and p.returnBrowse then Back(p) else SubmitLive(p) end
    end,26)
    p.live:SetPoint("BOTTOMLEFT",12,64);p.live:Hide()
    UI.TipFn(p.live,"Browse auctions",function()
        return p.inspecting and p.returnBrowse and "Return to your previous search results and scroll position." or "Search current auctions using these filters."
    end)
    p.more=UI.Button(tableCard,"More results",112,"secondary",function()
        -- Continue the search on screen, including one restored after inspecting an item.
        local cached=p.showBrowseCache and p.returnBrowse
        local ok,why=W.AuctionReads.More(cached and cached.snapshot or nil)
        if not ok then A.Note(why)
        elseif cached then p.showBrowseCache=false;p.returnBrowse=nil;p.inspecting=false end
        A.Schedule()
    end,24);p.more:SetPoint("BOTTOMRIGHT",-12,8);p.more:Hide()
    UI.TipFn(p.more,"More results",function() return p.moreWhy or "Ask the game for the next results of this search." end)
    p.refreshLive=UI.Button(tableCard,"Refresh",90,"secondary",function()
        if p.showBrowseCache then SubmitLive(p);return end
        local ok,why=W.AuctionReads.Refresh();if not ok then A.Note(why) end
    end,24);p.refreshLive:SetPoint("RIGHT",p.more,"LEFT",-6,0);p.refreshLive:Hide()
    BuildDetail(p)
    p:SetScript("OnEvent",function(_,event,item,ok)
        if p.liveMode then
            local payload=W.Plain(item)
            local id=W.Int(type(payload)=="table" and W.Plain(payload.itemID) or payload,1,W.MAX_ID)
            if ok~=false and id and p.liveKnown and p.liveKnown[id] then p.liveDirty=p.liveDirty or {};p.liveDirty[id]=true end
            A.Schedule();return
        end
        if event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" or event=="ITEM_KEY_ITEM_INFO_RECEIVED" then D.Metadata(p,item,ok) end
        A.Schedule()
    end)
end
SubmitLive=function(p)
    p.historyRow,p.historyVariant,p.researchMarketKey=nil,nil,nil
    for _,field in ipairs({"requiredLevel","itemLevel"}) do
        if p["min"..field] and p["max"..field] and p["min"..field]>p["max"..field] then
            A.Note("Minimum level must not exceed maximum level.");return false
        end
    end
    local node=p.nativeByID and p.nativeByID[p.category]
    local query,reason=W.AuctionReads.BrowseQuery({text=p.search:GetText(),category=node,quality=p.quality,exact=p.exact,usable=p.usable,uncollected=p.uncollected,
        sort=p.sort:find("^Name") and "Name" or "Price",reverse=p.sort=="PriceDesc" or p.sort=="NameDesc",
        minLevel=p.minrequiredLevel,maxLevel=p.maxrequiredLevel})
    if not query then A.Note(reason);return false end
    if p.job and p.job.Cancel then p.job:Cancel() end
    p.token=p.token+1;p.job=nil;p.rows={};p.liveMode=true;p.researchSaved=false;p.liveSnapshot=nil;p.detail.cached=nil;p.inspecting=false
    p.returnBrowse=nil;p.showBrowseCache=false;p.liveRequested={};p.variantGroup=nil;p.statFilter={}
    p.list:SetData({},"Waiting for a live search response…")
    local ok,why=W.AuctionReads.Begin("browse",query)
    if not ok then p.list:SetData({},why);A.Note(why) end
    A.Schedule();return ok
end
Inspect=function(p,row)
    if not row or not row.itemKey then return false end
    p.inspectItem=row.item;p.inspectedRow=row
    local previous=p.liveSnapshot
    if previous and previous.kind=="browse" then
        p.returnBrowse={selected=Key(row),variantGroup=p.variantGroup,snapshot=previous,view=A.Capture(p.list,Key),text=p.search:GetText(),category=p.category,quality=p.quality,sort=p.sort,exact=p.exact}
    end
    local ok,why
    if A.Live() then ok,why=W.AuctionReads.Search(row.itemKey)
    else ok,why=W.AuctionReads.Begin("item",row.itemKey) end
    if not ok then A.Note(why);return false end
    p.showBrowseCache=false;p.inspecting=true;p.liveSnapshot=nil;p.rows={};p.selected=nil;p.liveKnown=nil;p.liveRequested={};p.detail.cached=nil
    p.detail.scroll:SetVerticalScroll(0)
    p.list:SetData({},"Loading live listings…","loading")
    A.Schedule();return true
end
local function Crumb(p)
    local name
    if p.visualReview and p.visualReview.rows[1] then name=p.visualReview.rows[1].info.name
    elseif p.variantGroup then name=AD.Info(p.variantGroup).name end
    if p.inspecting and not p.variantGroup then name=AD.Info(p.inspectItem or 0).name end
    local text="‹ Results"..(name and (" / "..name) or "")
    p.back.text:SetText(text);p.back:SetWidth(math.max(80,(p.back.text:GetStringWidth() or 100)+4))
end
function V.OpenGroup(p,item)
    p.statFilter={};p.variantGroup=item;p.liveSnapshot=nil;p.selected=nil
    p.detail.scroll:SetVerticalScroll(0);p.list:ScrollTop();A.Render()
end
function V.CloseGroup(p)
    p.statFilter={};p.variantGroup=nil;p.liveSnapshot=nil;A.Render()
end
Back=function(p)
    if not (p.inspecting and p.returnBrowse) and p.variantGroup then return V.CloseGroup(p) end
    local previous=p.returnBrowse
    if not previous then return end
    p.variantGroup=previous.variantGroup
    p.showBrowseCache=true;p.liveMode=true;p.researchSaved=false;p.inspecting=false;p.liveSnapshot=nil;p.selected=previous.selected
    p.search:SetText(previous.text);p.category,p.quality,p.sort,p.exact=previous.category,previous.quality,previous.sort,previous.exact
    p.categoryDrop:Refresh();p.qualityDrop:Refresh();p.sortDrop:Refresh();p.exactButton:SetOn(p.exact);p.categoryList:Layout()
    A.Render();A.Restore(p.list,previous.view,Key)
end
-- Stat filter chips on a variants page: toggle stats to narrow the variants
-- (a variant must have every toggled stat). Chips wrap onto extra rows.
local CHIP_H=28
local SUMMARY_H=22
local MAX_QUIET=8   -- chips shown before the rest move behind "More stats"
local function SyncStrip(p)
    local show=p.variantGroup~=nil and not p.inspecting and (p.liveMode==true or p.visualReview~=nil)
    if not show then
        if p.statStrip then p.statStrip:Hide() end
        if p.stripH and p.stripH~=0 then p.detailsShown=nil end
        p.stripH,p.stripSig=0,nil
        return
    end
    local scoped={}
    local opt=Options(p)
    for _,row in ipairs(p.liveRows or {}) do if D.LevelMatches(row,opt) then scoped[#scoped+1]=row end end
    local members=A.Variants.Members(scoped,p.variantGroup)
    local keys={}
    if show then
        keys=A.Variants.StatKeys(members,function(row) return row.reviewStats or A.Variants.Items(row) end)
        while #keys>24 do keys[#keys]=nil end
    end
    local active={};for key in pairs(p.statFilter) do active[#active+1]=key end
    table.sort(active)
    local summary=""
    if show then
        local matched=#members
        if #active>0 then
            matched=0
            for _,row in ipairs(members) do if A.Variants.Matches((row.reviewStats or A.Variants.Items(row)),p.statFilter) then matched=matched+1 end end
        end
        summary=(#active>0 and (matched.." of "..#members) or tostring(#members)).." variants"
        if #active>0 then summary=summary.." · "..table.concat(active," + ") end
    end
    local sig=#keys>0 and (table.concat(keys,"|").."#"..tostring(p.tableCard:GetWidth() or 0)) or ""
    sig=sig.."@"..table.concat(active,"|").."!"..summary.."?"..tostring(p.moreStats==true)
    if p.stripSig==sig then return end
    p.stripSig=sig
    p.statStrip=p.statStrip or CreateFrame("Frame",nil,p.tableCard)
    local strip=p.statStrip
    if not strip.summary then
        strip.summary=UI.Text(strip,12,UI.K.text);strip.summary:SetPoint("TOPLEFT",0,-3);strip.summary:SetJustifyH("LEFT")
        strip.note=UI.Text(strip,11,UI.K.textDim);strip.note:SetPoint("LEFT",strip.summary,"RIGHT",10,0);strip.note:SetJustifyH("LEFT")
    end
    p.statChips=p.statChips or {}
    for _,chip in ipairs(p.statChips) do chip:Hide() end
    if #keys==0 then
        strip:Hide()
        if p.stripH~=0 then p.stripH=0;p.detailsShown=nil end
        return
    end
    strip.summary:SetText(summary)
    strip.note:SetText(#active>1 and "Matches all selected stats" or "")
    local avail=(p.tableCard:GetWidth() or 640)-24
    if avail<200 then avail=640 end
    local summaryWidth=math.max(100,avail-(#active>1 and 200 or 0))
    if R.DesignComponents.TextWidth(strip.summary)>summaryWidth then strip.summary:SetText(summary:match("^[^·]+").."· "..#active.." stat filters") end
    strip.summary:SetWidth(summaryWidth)
    strip.note:ClearAllPoints();strip.note:SetPoint("TOPRIGHT",0,-3);strip.note:SetWidth(190);strip.note:SetJustifyH("RIGHT")
    local x,row=0,0
    local function Chip(i,label,w,onClick,on)
        local chip=p.statChips[i]
        if not chip then chip=R.DesignComponents.Chip(R.QuietForged.Context(strip),strip,w,label,{kind="selectable"});p.statChips[i]=chip end
        chip:SetAction(onClick)
        chip:SetLabel(label)
        w=math.max(w,math.ceil(chip.text:GetStringWidth() or 0)+24)
        chip:SetWidth(math.min(avail,w));chip:SetSelected(on)
        if x>0 and x+w>avail then x=0;row=row+1 end
        chip:ClearAllPoints();chip:SetPoint("TOPLEFT",strip,"TOPLEFT",x,-SUMMARY_H-row*CHIP_H)
        chip:Show();x=x+w+6
    end
    local i=0
    if #active>0 then
        i=i+1;Chip(i,"Clear filters",96,function() p.statFilter={};p.liveSnapshot=nil;p.scrollTopOnce=true;A.Render() end,false)
    end
    -- Overflow: selected chips always stay visible and removable; the rest fold behind "More stats".
    local overflow=0
    for n,key in ipairs(keys) do
        local selected=p.statFilter[key]==true
        if selected or p.moreStats or n<=MAX_QUIET then
            i=i+1
            local color=A.Variants.Color(key)
            local label=color and ("|cff"..color..key.."|r") or key

            Chip(i,label,math.max(60,#key*6+18),function()
                p.statFilter[key]=not p.statFilter[key] or nil
                p.liveSnapshot=nil;p.scrollTopOnce=true;A.Render()
            end,selected)
        else overflow=overflow+1 end
    end
    if overflow>0 or (p.moreStats and #keys>MAX_QUIET) then
        i=i+1
        Chip(i,p.moreStats and "Fewer stats" or ("More stats ("..overflow..")"),104,function() p.moreStats=not p.moreStats or nil;p.stripSig=nil;A.Render() end,false)
    end
    local height=SUMMARY_H+(row+1)*CHIP_H
    strip:ClearAllPoints();strip:SetPoint("TOPLEFT",p.tableCard,"TOPLEFT",10,-44);strip:SetSize(avail,height);strip:Show()
    if p.stripH~=height then p.stripH=height;p.detailsShown=nil end
end
LayoutResults=function(p,details)
    local offset=(((details and (p.returnBrowse or p.inspecting)) or p.variantGroup) and 40 or 0)+((p.variantGroup and not p.inspecting) and (p.stripH or 0) or 0)
    local live=p.visualReview~=nil or p.liveMode==true
    if p.detailsShown==details and p.headerOffset==offset and p.footerLive==live and p.paneCollapsed==(p.variantGroup~=nil or p.inspecting==true) then return end
    p.detailsShown,p.headerOffset,p.footerLive,p.paneCollapsed=details,offset,live,(p.variantGroup~=nil or p.inspecting==true)
    -- Live mode keeps only a one-line footer: result count beside Refresh/More.
    p.status:ClearAllPoints();p.status:SetPoint("BOTTOMLEFT",12,live and 14 or 46);p.status:SetPoint("RIGHT",live and -230 or -12,0)
    p.detail:SetShown(details);p.back:SetShown(offset>0);if offset>0 then Crumb(p) end
    -- Variants are a drill-down: the category pane collapses so the table has the room.
    local collapse=p.variantGroup~=nil or p.inspecting==true
    p.filters:SetShown(not collapse)
    if p.headerSurface then p.headerSurface:SetOffset(offset) end
    p.itemHead:ClearAllPoints();p.itemHead:SetPoint("TOPLEFT",14,-14-offset);p.itemHead:SetPoint("RIGHT",-280,0)
    p.list.box:ClearAllPoints();p.list.box:SetPoint("TOPLEFT",4,-36-offset);p.list.box:SetPoint("BOTTOMRIGHT",-4,live and 40 or 72)
    p.tableCard:ClearAllPoints()
    if collapse then p.tableCard:SetPoint("TOPLEFT",p.filters,"TOPLEFT",0,0)
    else p.tableCard:SetPoint("TOPLEFT",p.filters,"TOPRIGHT",10,0) end
    p.tableCard:SetPoint("BOTTOMRIGHT",details and -380 or 0,0)
    if p.variantGroup and not p.inspecting and not p.resolvingStrip then
        local previous=p.stripH;p.resolvingStrip=true;SyncStrip(p)
        if previous~=p.stripH then p.detailsShown=nil;LayoutResults(p,details) end
        p.resolvingStrip=nil
    end
    p.list:Layout()
end
local function OfferMode(p)
    local snap=p.liveSnapshot
    local rows=p.visualReview and p.visualReview.rows or p.rows or {}
    local exact=p.inspecting==true and #rows>0
    local first=rows[1] and rows[1].itemKey
    local info=rows[1] and rows[1].info
    p.offerBids=false
    if exact then for _,row in ipairs(rows) do
        local k=row.itemKey
        if row.bid and not row.total then p.offerBids=true end
        if not row.info or not info or row.info.name~=info.name or row.info.quality~=info.quality or row.info.icon~=info.icon then exact=false;break end
        if not k or not first or k.itemID~=first.itemID or (k.itemSuffix or 0)~=(first.itemSuffix or 0)
            or (k.itemLevel or 0)~=(first.itemLevel or 0) or (k.battlePetSpeciesID or 0)~=(first.battlePetSpeciesID or 0) then exact=false;break end
    end end
    p.offerOnly=exact
    p.offerAvailability=exact and first and rows[1].priceEach==true
    p.offerCommodity=exact and ((snap and snap.kind=="commodity") or (p.visualReview and p.visualReview.commodity==true))
end
SyncEmpty=function(p)
    local has=#(p.rows or {})>0
    local pending=p.job or W.AuctionReads.Pending()>0 or p.visualReview and p.visualReview.state=="loading"
    local refreshing=has and ((p.visualReview and p.visualReview.state=="refresh") or p.liveMode and W.AuctionReads.Pending()>0)
    if not p.refreshIndicator then
        p.refreshIndicator=R.DesignComponents.Loading(R.QuietForged.Context(p),p.tableCard,18)
        p.refreshIndicator:SetPoint("BOTTOMLEFT",10,10)
    end
    p.refreshIndicator:SetShown(refreshing==true)
    if has or pending then
        if p.emptyState then p.emptyState:Hide() end
        p.status:Show();p.scope:SetShown(not p.liveMode);p.liveState:Hide()
        p.status:SetPoint("BOTTOMLEFT",refreshing and 34 or 12,(p.liveMode or p.visualReview) and 14 or 46)
        return
    end
    p.status:Hide();p.scope:Hide();p.liveState:Hide()
    if not p.emptyState then
        p.emptyState=R.DesignComponents.EmptyState(R.QuietForged.Context(p),p.list.box,{
            draw=function(t,size) UI.Art(t,"npc:balance-scales",size) end,
            actionLabel="Search",onAction=function() if p.emptyAction then p.emptyAction() end end})
    end
    local live=A.Live() and p.liveMode
    local title=live and (p.inspecting and "No current offers" or "Search current listings") or p.error and "Observations unavailable" or "No saved observations"
    local answered=live and p.liveSnapshot and not p.inspecting and (W.AuctionReads.snapshot==p.liveSnapshot)
    if answered then
        title=p.liveSnapshot.complete and "No auctions found" or "No matches loaded yet"
    end
    local detail=answered and (p.liveSnapshot.complete and "The search finished with nothing to show for these filters."
            or "The search is not finished. Use More results to keep looking.")
        or live and "Choose an item or adjust your search. Buying always requires explicit review and confirmation."
        or p.error and "Saved observations could not be read. Search again to retry."
        or "Saved observations are historical. Visit an auctioneer for current listings. External reference freshness does not describe live offers."
    p.emptyState:SetContent(title,detail);p.emptyState.action:SetLabel(live and "Search" or "Search saved data")
    p.emptyAction=function() local click=p.submit:GetScript("OnClick");if click then click(p.submit) end end
    if p.historyRow then p.emptyState:SetContent("Historical reference","Observed prices appear beside these results. Visit an auctioneer for current offers.") end
    p.emptyState:Show();p.list.empty:Hide();if not p.historyRow then p.detail:Hide() end
end
local function PriceColumns(p, browse)
    if p.offerOnly then
        p.itemHead:Hide();for _,head in ipairs(p.extraHeads) do head:Hide() end
        local y=-14-(p.headerOffset or 0)
        p.qtyHead:ClearAllPoints();p.qtyHead:SetPoint("TOPLEFT",14,y);p.qtyHead:SetWidth(90);p.qtyHead:SetText((p.offerCommodity or p.offerAvailability) and "Available" or "Quantity")
        p.unitHead:SetText("Price each");p.totalHead:SetText(p.offerBids and "Buyout / bid" or "Buyout total")
        p.unitHead:ClearAllPoints();p.unitHead:SetPoint("TOPRIGHT",p.offerCommodity and -28 or -218,y);p.unitHead:SetWidth(150)
        p.totalHead:ClearAllPoints();p.totalHead:SetPoint("TOPRIGHT",-28,y);p.totalHead:SetWidth(160);p.totalHead:SetShown(not p.offerCommodity)
        return
    end
    p.itemHead:Show()
    local shift=browse and 110 or 0
    p.totalHead:SetShown(not browse)
    local cols=browse and p.extraCols or {}
    for i=1,2 do
        local h=p.extraHeads[i]
        if cols[i] then
            h:ClearAllPoints();h:SetPoint("TOPRIGHT",-ExtraRight()-(#cols-i)*COL_W,-14-(p.headerOffset or 0));h:SetText(cols[i][1]);h:Show()
        else h:Hide() end
    end
    p.totalHead:ClearAllPoints();p.totalHead:SetPoint("TOPRIGHT",-28,-14-(p.headerOffset or 0))
    p.qtyHead:ClearAllPoints();p.qtyHead:SetPoint("TOPRIGHT",browse and -QtyRight() or -246,-14-(p.headerOffset or 0))
    p.qtyHead:SetWidth(browse and QTY_W or 64);p.qtyHead:SetJustifyH("RIGHT")
    p.unitHead:ClearAllPoints();p.unitHead:SetPoint("TOPRIGHT",browse and -PRICE_RIGHT or -138,-14-(p.headerOffset or 0))
    p.unitHead:SetWidth(browse and PRICE_W or 100)
    p.itemHead:SetPoint("RIGHT",browse and -ExtraRight()-#cols*COL_W-12 or -280,0)
    p.unitHead:SetJustifyH("RIGHT")
end
OrderBrowseRows=function(rows,sortKey)
    local base=sortKey:gsub("Desc$","")
    local desc=sortKey~=base
    local function Val(row)
        if base=="Name" then return row.info and row.info.name and row.info.name:lower()
        elseif base=="Price" then return row.unit elseif base=="qty" then return row.qty
        elseif base=="requiredLevel" then return row.info and row.info.requiredLevel
        elseif base=="itemLevel" then return row.info and row.info.itemLevel
        else return tonumber(A.Variants.Extra(row,base)) end
    end
    local idx={};for i,r in ipairs(rows) do idx[r]=i end
    table.sort(rows,function(a,b)
        local av,bv=Val(a),Val(b)
        if av~=bv then
            if av==nil then return false end
            if bv==nil then return true end
            if desc then return av>bv end
            return av<bv
        end
        return idx[a]<idx[b]
    end)
end
local function ProjectLive(p)
    p.rows={}
    local opt=Options(p)
    for _,row in ipairs(p.liveRows or {}) do
        if D.LevelMatches(row,opt) then p.rows[#p.rows+1]=row end
    end
    if p.sort:find("Level",1,true) then table.sort(p.rows,function(a,b) return D.Less(a,b,opt) end) end
    if p.liveSnapshot and p.liveSnapshot.kind=="browse" then
        if p.variantGroup then
            local all=p.rows
            local members=A.Variants.Members(all,p.variantGroup)
            p.variantTotal=#members
            if #members==0 then p.variantGroup=nil;p.rows=A.Variants.Group(all)
            elseif next(p.statFilter) then
                p.rows={}
                for _,row in ipairs(members) do
                    if A.Variants.Matches((row.reviewStats or A.Variants.Items(row)),p.statFilter) then p.rows[#p.rows+1]=row end
                end
            else p.rows=members end
        else p.rows=A.Variants.Group(p.rows) end
        OrderBrowseRows(p.rows,p.sort)
    elseif p.liveSnapshot and p.inspecting then OrderBrowseRows(p.rows,p.sort) end
end
-- Test Lab only: render deterministic rows through the actual virtualized list,
-- headers and category hierarchy. This never calls the live read/action controllers.
local function RenderVisualReview(p)
    local review=p.visualReview
    p.liveMode=false;p.inspecting=review.inspect==true
    p.variantGroup=review.variant and review.rows[1] and review.rows[1].item or nil
    p.liveRows=review.rows;p.sort=review.sort or "Price";p.extraCols=ExtraColumns(p)
    SyncStrip(p)
    p.submit.text:SetText("Preview Search");p.live.text:SetText("Preview only")
    p.more:SetShown(true);p.refreshLive:SetShown(true)
    p.more:SetEnabled(false);p.refreshLive:SetEnabled(false);p.submit:SetEnabled(false)
    p.live:SetEnabled(false);p.tradeButton:Hide();p.usableButton:Hide();p.uncollectedButton:Hide()
    LayoutResults(p,review.chartLoading==true or review.inspect==true);PriceColumns(p,true)
    local d=p.detail
    d.spinner:SetShown(review.chartLoading==true)
    if review.chartLoading then
        local row=review.rows[1]
        d.data=nil;A.DetailArt(d.pic,row and row.info.icon,"npc:balance-scales")
        d.name:SetText(row and row.info.name or "Preview item");d.kind:SetText("Synthetic detail loading state")
        for _,line in ipairs(d.factLines) do line:SetText("") end
        d.summary.heading:SetText("Synthetic detail loading state")
        d:LayoutBody(true,false,false)
        d.chartLabel:SetText("");d.chartMsg:SetText("Loading preview history…")
        d.mark:Rest();d.mark:SetSaved(false,nil,{})
        d.buy:SetEnabled(false);d.buy.text:SetText("Preview only")
    end
    p.qtyHead:SetText("Available");p.unitHead:SetText("Lowest price");p.itemHead:SetText("Item")
    p.scope:SetText("");p.liveState:SetText("")
    p.categoryList:Layout();p.categoryDrop:Refresh();p.sortDrop:Refresh()
    p.rows={}
    for i,row in ipairs(review.rows) do p.rows[i]=row end
    OfferMode(p);PriceColumns(p,not p.offerOnly)
    NormalizeSort(p);OrderBrowseRows(p.rows,p.sort)
    p.sortDrop:Refresh()
    if review.inspect and not review.chartLoading then
        local chosen=p.rows[review.select or 1]
        p.selected=chosen and Key(chosen)
        d.data=nil
        d.name:SetText(chosen and chosen.info.name or "Synthetic offers")
        d.kind:SetText("Synthetic selected-item listings")
        A.DetailArt(d.pic,chosen and chosen.info.icon,"npc:balance-scales")
        d.summary.heading:SetText("Selected listing · sample")
        for i,t in ipairs(d.factLines) do
            t:SetText(i==1 and chosen and (Money(chosen.unit).." each") or i==2 and chosen and (chosen.qty..(chosen.priceEach and " available" or " items")) or i==3 and chosen and ("Buyout total: "..Money(chosen.total)) or "");t:SetShown(i<=3)
        end
        d.chart:Set(nil,UI.Money,"synthetic-no-history");d.chartLabel:SetText("");d.chartMsg:SetText("No historical data is supplied by this fixture.")
        d:LayoutBody(true,false,false);d.mark:SetSaved(false,nil,{});d.buy:SetEnabled(false);d.buy.text:SetText("Visual review only")
        d.footer:Show();d.quantity:Hide();d.quantityLabel:Hide();d.quantityHint:Hide()
    end
    p.list:SetData(p.rows,review.state=="loading" and "Preparing preview results…" or "No preview results",review.state=="loading" and "loading")
    p.status:SetText(review.state=="loading" and "Loading preview results…" or review.state=="refresh" and "Refreshing preview results…" or (#review.rows.." synthetic results"))
    p.list.scroll:SetVerticalScroll(review.scroll or 0);p.list:Layout()
    for index,row in ipairs(p.list.rows) do
        if row:IsShown() then row:SetSelected(review.select==index);row:SetHot(review.hover==index) end
    end
    SyncHeads(p);SyncEmpty(p)
end
-- One line that says how complete the list is. Grouped rows are counted as shown.
function V.StatusText(p,snap,reads)
    local n=#p.rows
    local parts={}
    local listing=p.inspecting
    local function Count(word) return n.." "..word..(n==1 and "" or "s") end
    if p.variantGroup and not listing then
        parts[1]=(next(p.statFilter) and n.." of "..(p.variantTotal or n) or n).." variants"
    elseif n==0 then parts[1]=snap.complete and "No matches" or "No matches loaded yet"
    else
        parts[1]=Count(listing and "listing" or "result")
        if not listing and #(p.liveRows or {})>n then parts[1]=parts[1].." ("..#p.liveRows.." variants and items loaded)" end
    end
    local state
    if reads.Pending()>0 and reads.continuing==snap then state="loading more…"
    elseif snap.limited then state="safety limit of "..reads.BROWSE_MAX.." reached, refine the search"
    elseif (snap.rejected or 0)>0 and snap.nativeFull then state=snap.rejected.." could not be read"
    elseif not snap.complete then
        local ready=reads.Snapshot().throttle
        state=not ready and "partial, waiting for the Auction House"
            or reads.MoreState(snap) and "partial, more available" or "partial"
    elseif n>0 then state="complete" end
    parts[#parts+1]=state
    if p.minrequiredLevel or p.maxrequiredLevel or p.minitemLevel or p.maxitemLevel or p.sort:find("Level",1,true) then
        parts[#parts+1]="level filter/sort covers loaded results"
    end
    if not reads.Fresh(snap) then parts[#parts+1]=snap.kind=="browse" and "prices may be out of date" or "refresh before buying" end
    return table.concat(parts," · ")
end
local function Render(p)
    if R.TestLab and A.Context()=="preview" and p.visualReview then RenderVisualReview(p);return end
    -- Metadata events are needed in live mode too. Registration used to sit
    -- below that mode's early return, leaving names/icons unresolved forever.
    if not p.listening then
        W.Strategy.Listen(A.Schedule,true)
        for _,event in ipairs({"GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT","ITEM_KEY_ITEM_INFO_RECEIVED","BAG_UPDATE_DELAYED",
            "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED","ITEM_SEARCH_RESULTS_UPDATED","AUCTION_HOUSE_BROWSE_FAILURE","AUCTION_HOUSE_CLOSED","AUCTION_HOUSE_SHOW"}) do p:RegisterEvent(event) end
        p.eventCount=9;p.listening=true
    end
    local native=AuctionHouseFrame
    if native and native.SetSearchText and not linkHooks[native] and hooksecurefunc then
        hooksecurefunc(native,"SetSearchText",function(_,text)
            -- Follow the client's shift-click link path; never replace chat or
            -- bag handlers, and never send a search until Search/Enter is used.
            if A.IsShown() and A.Live() and A.Mode()=="browse" and p.search:HasFocus() and IsModifiedClick("CHATLINK") then
                local name=W.Text(text,200)
                if name then p.search:SetText(name);p.search:SetCursorPosition(#name) end
            end
        end)
        linkHooks[native]=true
    end
    p.UpdateCategories()
    NormalizeSort(p)
    p.sortDrop:Refresh()
    if A.Live() and not p.researchSaved and not p.liveMode then
        p.liveMode=true;p.rows={};p.liveSnapshot=nil;p.list:SetData({},"Search the live Auction House. No request starts when this page opens.")
    end
    p.submit:SetEnabled(true);p.live:SetEnabled(true)
    p.moreWhy=nil
    p.submit.text:SetText(A.Live() and "Search" or "Search Saved Data")
    p.live.text:SetText(A.Live() and (p.inspecting and p.returnBrowse and "Back to search results" or "Search live auctions") or "Prepare live search")
    p.tradeButton:SetEnabled(not A.Live());p.tradeButton:SetShown(not A.Live())
    p.usableButton:SetShown(A.Live());p.uncollectedButton:SetShown(A.Live())
    p.more:SetShown(A.Live() and p.liveMode==true);p.refreshLive:SetShown(A.Live() and p.liveMode==true)
    local reads=W.AuctionReads
    if p.liveMode then
        local display=p.showBrowseCache and p.returnBrowse and p.returnBrowse.snapshot or reads.snapshot or reads.continuing
        local kind=display and display.kind
        if kind=="item" or kind=="commodity" then p.inspecting=true elseif kind=="browse" then p.inspecting=false end
        SyncStrip(p)
        LayoutResults(p,p.inspecting==true)
        local newCols=(kind==nil or kind=="browse") and ExtraColumns(p) or NO_COLUMNS
        if newCols~=p.extraCols then p.extraCols=newCols;for _,r in ipairs(p.list.rows) do if r.data then r:fill(r.data) end end end
        PriceColumns(p,kind==nil or kind=="browse")
        p.qtyHead:SetText("Available")
        p.totalHead:SetText(kind=="item" and "Buyout / bid" or "Stack total")
        p.unitHead:SetText((kind==nil or kind=="browse") and "Lowest price" or "Price each")
        p.itemHead:SetText("Item")
        p.scope:SetText("")
        local canMore,why=reads.MoreState(display)
        p.moreWhy=why;p.more:SetEnabled(canMore)
        p.refreshLive:SetEnabled(reads.Pending()==0 and (p.showBrowseCache or reads.snapshot~=nil))
        local snap=display
        if snap and (snap.epoch~=reads.epoch or not reads.Available()) then snap=nil end
        p.liveState:SetText("")
        if snap and snap~=p.liveSnapshot and (snap.kind=="browse" or snap.kind=="item" or snap.kind=="commodity") then
            local view=A.Capture(p.list,Key)
            p.liveSnapshot=snap;p.rows={};p.liveRows={};p.liveKnown={};p.liveDirty=nil;p.detail.cached=nil
            for _,r in ipairs(snap.rows) do
                local row={};for key,value in pairs(r) do row[key]=value end
                row.info=LiveInfo(row);row.source="live";row.liveKind=snap.kind;p.liveRows[#p.liveRows+1]=row;p.liveKnown[row.item]=true
            end
            ProjectLive(p)
            local selected
            if snap.kind=="browse" and p.showBrowseCache and p.returnBrowse then
                for _,row in ipairs(p.rows) do if Key(row)==p.returnBrowse.selected then selected=p.returnBrowse.selected;break end end
            end
            if snap.kind~="browse" then
                for _,row in ipairs(p.rows) do if Key(row)==p.selected then selected=p.selected;break end end
                selected=selected or (p.rows[1] and Key(p.rows[1]))
            end
            p.selected=selected
            local noMatch=p.variantGroup and next(p.statFilter) and #p.rows==0 and "No variants have all of these stats: "..(function() local t={} for k in pairs(p.statFilter) do t[#t+1]=k end table.sort(t) return table.concat(t," + ") end)()..". Remove a stat, or use Clear filters."
            p.list:SetData(p.rows,noMatch or snap.complete and (#snap.rows>0 and "No auctions match these level filters." or "Live search completed: no auctions returned.")
                or "Nothing loaded matches yet. More results may contain matches.")
            Detail(p)
            if p.scrollTopOnce then p.scrollTopOnce=nil;p.list:ScrollTop() else A.Restore(p.list,view,Key) end
        elseif snap and p.liveDirty then
            for _,row in ipairs(p.liveRows or {}) do if p.liveDirty[row.item] then row.info=LiveInfo(row) end end
            ProjectLive(p);p.list:SetData(p.rows);
            A.PatchRows(p.list,p.liveDirty);p.liveDirty=nil;p.detail.cached=nil;Detail(p)
        elseif not snap and reads.interrupted and p.liveSnapshot then
            p.status:SetText("Search interrupted · "..#(p.rows or {}).." shown, list may be incomplete")
        elseif not snap and reads.state~="loading" then
            p.rows={};p.liveKnown=nil;p.list:SetData({},"Live search: "..reads.state..". Click Search to request results.")
            p.status:SetText(not reads.lastResponse and (reads.Available() and "Ready to search" or "Visit an auctioneer to search live") or "Search unavailable · click Search to retry");Detail(p)
        elseif not snap and reads.state=="loading" then p.list:SetData({},"Searching current auctions…","loading");p.status:SetText("Searching…")
        end
        if snap then
            p.status:SetText(V.StatusText(p,snap,reads))
            Detail(p) -- freshness changes also update review controls without clearing rows
        end
        OfferMode(p);PriceColumns(p,kind==nil or kind=="browse");p.list:Layout();SyncHeads(p);SyncEmpty(p)
        return
    end
    p.offerOnly,p.offerCommodity=false,false
    LayoutResults(p,p.historyRow~=nil or p.selected~=nil and #(p.rows or {})>0)
    p.extraCols=nil
    PriceColumns(p,false)
    p.qtyHead:SetText("Seen qty*");p.unitHead:SetText("Seen / item");p.totalHead:SetText("Est. value*");SyncHeads(p)
    p.scope:SetText("Historical observations · not current listings")
    p.liveState:SetText("Saved Market Data · historical observations")
    local market=SavedMarket(p)
    if p.job then return end
    if not p.stamp or not D.SameMarket(p.market,market) or p.stamp~=Stamp(market,p) then Start(p,false)
    else
        local view=A.Capture(p.list,Key)
        local changed,structural,selected,updates=D.Patch(p,Options(p))
        if changed and structural then p.detail.cached=nil;Paint(p);A.Restore(p.list,view,Key)
        else
            if changed then A.PatchRows(p.list,updates);if selected then p.detail.cached=nil end end
            Detail(p)
        end
    end
end
local function Release(p)
    p.visualReview=nil
    if not A.IsShown() then p.researchMarketKey=nil end
    p.viewport=p.pendingView or A.Capture(p.list,Key)
    if p.liveMode then W.AuctionReads.Abandon("canceled");p.liveMode=false;p.liveSnapshot=nil end
    p.state="canceled"
    if p.job and p.job.Cancel then p.job:Cancel() end
    p.catalog,p.known,p.dirty,p.refilter=nil,nil,nil,nil
    p.returnBrowse,p.showBrowseCache,p.variantGroup,p.statFilter=nil,nil,nil,{};p.moreStats=nil
    p.liveRows=nil
    p.liveKnown,p.liveDirty,p.liveRequested=nil,nil,nil
    p.token=p.token+1; p.job,p.rows,p.market,p.stamp,p.pendingView=nil,nil,nil,nil,nil
    p.list:SetData({}); p:UnregisterAllEvents(); p.listening=false
    W.Strategy.Listen(A.Schedule,false)
    for _,r in ipairs(p.list.rows) do r.data=nil end
    p.detail.data,p.detail.cached,p.detail.recommendation=nil,nil,nil
    p.inspecting,p.detailsShown=nil,nil
end
A.Register("browse",{Build=Build,Render=Render,Release=Release})

-- Plain text lines describing the current search, for diagnostics. Optionally
-- follows one item (name fragment or item ID) through each stage.
function W.AuctionSearchReport(trace)
    local reads,p=W.AuctionReads,page
    local out={}
    local function Line(...) local t={...};for i=1,select("#",...) do t[i]=tostring(t[i]) end out[#out+1]=table.concat(t," ") end
    local snap=reads.snapshot or reads.continuing or p and p.returnBrowse and p.returnBrowse.snapshot
    local q=reads.query
    Line("Search diagnostics · state:",reads.state,"· pending:",reads.Pending(),"· ready:",reads.Snapshot().throttle)
    if q then
        Line("Query text:",("%q"):format(q.searchString or ""),"· levels:",q.minLevel,q.maxLevel,"· filters:",table.concat(q.filters or {},","))
        local classes={}
        for _,f in ipairs(q.itemClassFilters or {}) do classes[#classes+1]=tostring(f.classID).."/"..tostring(f.subClassID).."/"..tostring(f.inventoryType) end
        local sorts={}
        for _,v in ipairs(q.sorts or {}) do sorts[#sorts+1]=tostring(v.sortOrder)..(v.reverseSort and " reversed" or "") end
        Line("Category filters (class/sub/slot):",table.concat(classes,", "),"· sort:",table.concat(sorts,", "))
    else Line("No search has been sent this session.") end
    local api=C_AuctionHouse
    local native=api and api.GetBrowseResults and api.GetBrowseResults() or {}
    Line("Native results:",#native,"· native says complete:",api and api.HasFullBrowseResults and api.HasFullBrowseResults())
    if snap then
        Line("Captured:",#snap.rows,"of",snap.rawCount,snap.kind,"· rejected (unreadable item key):",snap.rejected or 0,
            "· duplicates:",snap.duplicates or 0,"· complete:",snap.complete,"· age:",("%.0fs"):format(GetTime()-snap.at),"· search #",snap.browseSerial or snap.intent)
        local ok,why=reads.MoreState(snap)
        Line("More results:",ok and "available" or "unavailable: "..why)
    end
    if p then Line("Displayed rows (grouped):",#(p.rows or {}),"· before grouping and level filters:",#(p.liveRows or {}),"· last error:",reads.lastError) end
    if trace and trace~="" then
        local want=tostring(trace):lower()
        local function Named(item,key)
            local name
            if key and api and api.GetItemKeyInfo then local ok,info=pcall(api.GetItemKeyInfo,key);name=ok and info and W.Plain(info.itemName) end
            name=name or AD.Info(item).name
            return tostring(item)==want or (type(name)=="string" and name:lower():find(want,1,true)~=nil),name
        end
        local function Stage(label,list,keyOf)
            local found=0
            for i,row in ipairs(list or {}) do
                local key=keyOf(row)
                local item=key and key.itemID or row.item
                local match,name=Named(item,key)
                if match then
                    found=found+1
                    if found<=5 then Line(" ",label,"#"..i,name,"item",item,"level",key and key.itemLevel,"suffix",key and key.itemSuffix) end
                end
            end
            Line(label..":",found,"match(es) for",trace)
        end
        Stage("native",native,function(r) return r.itemKey end)
        Stage("captured",snap and snap.rows,function(r) return r.itemKey end)
        Stage("level-filtered input",p and p.liveRows,function(r) return r.itemKey end)
        Stage("displayed",p and p.rows,function(r) return r.itemKey end)
    end
    Line("Recent events:")
    for i=math.max(1,#reads.log-11),#reads.log do Line(" ",reads.log[i]) end
    return out
end
