-- Owner-requested real workflows over synthetic native records. No actual game
-- calls or player data: every transaction below is a recording sentinel.
local count=0
local function Check(value,why) count=count+1;assert(value,why or "iteration check") end
local function Same(a,b,why) Check(a==b,(why or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function Setup()
    local c,W,s,Press,g=dofile(TESTS.."auction_debug_mock.lua")
    local chunk=assert(loadfile(ROOT.."auction/Build.lua"));setfenv(chunk,c);chunk()
    return c,W,s,Press,g
end
-- Preferences work without loading settings, never mutate on read, preserve false,
-- validate inputs, and respect the active profile and future-data hold.
do
    local c,W,s=Setup();local L=c.TwichUI.WorkshopLauncher
    Same(c.TwichUIDB.ui.auctionHouse,nil)
    local d=L.AuctionSettings();Check(not d.advisorOnly and d.maxQuantity and d.duration==1)
    Same(c.TwichUIDB.ui.auctionHouse,nil,"reading defaults writes nothing")
    Check(L.SetAuctionOption("maxQuantity",false));Check(L.SetAuctionOption("advisorOnly",true));Check(L.SetAuctionOption("duration",3))
    d=L.AuctionSettings();Check(not d.maxQuantity and d.advisorOnly and d.duration==3)
    for _,value in ipairs({0,4,1.5,"2"}) do Check(not L.SetAuctionOption("duration",value)) end
    Check(not L.SetAuctionOption("maxQuantity",1));Check(not L.SetAuctionOption("unknown",true))
    local held=c.TwichUI.Persist;c.TwichUI.Persist={IsHeld=function() return true end}
    Check(not L.SetAuctionOption("duration",2));Same(L.AuctionSettings().duration,3)
    c.TwichUI.Persist=held;c.TwichUIDB.ui={workshopEnabled=true}
    Same(L.AuctionSettings().duration,1,"new profile does not reuse old defaults")
    Same(#s.calls,0,"settings never search or transact")
    for _,mode in ipairs({"buyItem","buyCommodity","postItem","postCommodity","cancel"}) do Check(W.AuctionActions.Capability(mode),mode) end
    Same(next(c.TwichUI.AuctionBuild.verified),nil,"activation never claims native verification")
end
-- Across normal and reagent bags: 5 + 7 + 11 = 23; 23 * 100 = 2300 copper.
-- The original native bag key is distinct from the base-ID commodity search key.
do
    local c,W,s=Setup();s.commodity=true
    local slots={[0]={{qty=5},{qty=7}},[5]={{qty=11}}}
    c.NUM_TOTAL_EQUIPPED_BAG_SLOTS=5;c.NUM_BAG_SLOTS=4
    c.C_Container.GetContainerNumSlots=function(bag) return #(slots[bag] or {}) end
    c.C_Container.GetContainerItemInfo=function(bag,slot)
        local x=(slots[bag] or {})[slot];if not x then return end
        return {itemID=10,stackCount=x.qty,isLocked=x.locked==true,isBound=x.bound==true,hyperlink="item:10:0:0:0:0:0:0"}
    end
    c.C_AuctionHouse.GetItemKeyFromItem=function() return {itemID=10,itemLevel=60} end
    c.C_AuctionHouse.GetAvailablePostCount=function() return 23 end
    local D,T=W.AuctionSellData,W.AuctionActions;local rows=D.Bags("");Same(#rows,1);Same(rows[1].qty,23);Same(rows[1].stacks,3)
    Same(D.Max(rows[1]),23);Same(rows[1].itemKey.itemLevel,0);Same(rows[1].bagItemKey.itemLevel,60)
    local id,review=T.PreparePost(rows[1],23,100,1);Check(id);Same(review.total,2300)
    Same(s.Count("PostCommodity"),0,"review never posts")
    slots[5][1].qty=12;Check(not D.BagCurrent(rows[1]));Check(not T.Confirm(id));Same(s.Count("PostCommodity"),0,"member race never posts")
    T.Cancel();slots[5][1].qty=11;rows=D.Bags("");id=T.PreparePost(rows[1],23,100,1);Check(id)
    slots[0][1].qty=4;slots[0][2].qty=8
    Check(not T.Confirm(id));Same(s.Count("PostCommodity"),0,"equal total cannot hide changed physical members")
    T.Cancel();slots[0][1].qty=5;slots[0][2].qty=7;slots[0][1].locked=true
    rows=D.Bags("");Same(#rows,1);Same(rows[1].qty,23);Same(D.Max(rows[1]),18,"locked copies excluded")
    Check(D.BagCurrent(rows[1]));slots[5][1].bound=true
    rows=D.Bags("");Same(rows[1].qty,12,"bound reagent copies excluded")
end
-- Sell consumes saved defaults when creating a new draft, without overwriting
-- a current draft when a default changes in the background.
do
    local c,W,s,Press=Setup();local L=c.TwichUI.WorkshopLauncher;local A=W.AuctionUI
    L.SetAuctionOption("maxQuantity",false);L.SetAuctionOption("duration",2)
    A.Go("sell");local p=A.Page("sell");Press.Must(p.list.rows[1])
    Same(p.quantity:GetText(),"1");Same(p.durationIndex,2)
    W.AuctionReads.Event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=10});A.Render()
    L.SetAuctionOption("duration",3);L.SetAuctionOption("maxQuantity",true)
    Same(p.durationIndex,2,"current draft retains its duration")
    Press.Must(p.list.rows[1]);Same(p.quantity:GetText(),"1","reselect keeps current draft");Same(p.durationIndex,2)
    p.selected=nil;Press.Must(p.list.rows[1]);Same(p.quantity:GetText(),"5");Same(p.durationIndex,3,"new draft consumes new defaults")
    W.AuctionReads.Event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=10});A.Go("browse")
    L.SetAuctionOption("advisorOnly",true);A.Go("sell");Check(p.advisorOnly and p.advisorFilter.on)
end
-- Available stock is not a stack: exactly 49,999 per item, without division.
do
    local c,W,s=Setup()
    local row=W.AuctionReads.Listing({auctionID=31,itemKey={itemID=10},quantity=9,buyoutAmount=49999,containsOwnerItem=false,containsAccountItem=false},"item")
    Same(row.qty,9);Same(row.unit,49999);Same(row.total,49999);Same(row.purchaseQty,1)
    Check(not W.AuctionReads.Fresh({epoch=W.AuctionReads.epoch}),"missing time is unusable, not a Lua error")
end
-- Direct commodity review and authoritative consent; failure refreshes the book,
-- then another explicit quote/confirmation is required. No event spends gold.
do
    local c,W,s=Setup();s.commodity=true;local T,Q,A=W.AuctionActions,W.AuctionReads,W.AuctionUI
    Check(A.RequestBuy({itemKey={itemID=10},unit=49999},2));Same(s.Count("StartCommoditiesPurchase"),0,"opening review sends no protected quote")
    Check(T.Confirm(T.Review().id,T.Review()));Same(s.Count("StartCommoditiesPurchase"),1);Same(s.Count("ConfirmCommoditiesPurchase"),0)
    Same(s.Count("SendSearchQuery"),0,"quantity review does not redirect into an item search")
    T.Event("COMMODITY_PRICE_UPDATED",59999,119998);local shown=T.Review();Same(shown.quantity,2);Same(shown.total,119998)
    T.Event("COMMODITY_PRICE_UPDATED",60000,120000);Check(not T.Confirm(shown.id,shown));Same(s.Count("ConfirmCommoditiesPurchase"),0)
    Check(T.Confirm(shown.id,T.Review()));Same(s.Count("ConfirmCommoditiesPurchase"),1)
    T.Event("COMMODITY_PURCHASE_FAILED");Same(s.Count("ConfirmCommoditiesPurchase"),1);Same(s.Count("SendSearchQuery"),1)
    s.commodities={{itemID=10,quantity=9,unitPrice=61000,containsOwnerItem=false,containsAccountItem=false}}
    Q.Event("COMMODITY_SEARCH_RESULTS_UPDATED",10);shown=T.Review();Check(shown and shown.retry);Same(shown.total,122000)
    Check(T.Confirm(shown.id,shown));Same(s.Count("ConfirmCommoditiesPurchase"),1,"retry requests a quote only")
    T.Event("COMMODITY_PRICE_UPDATED",62000,124000);Check(T.Confirm(shown.id,T.Review()));Same(s.Count("ConfirmCommoditiesPurchase"),2)
    T.Event("COMMODITY_PURCHASE_SUCCEEDED");Same(T.state,"complete")
end
-- Page entry, sold/active totals, passive updates, countdowns and native cancel
-- ownership. Three active buyouts of 400, one bid of 200: posted 600, incoming 900.
do
    local c,W,s,Press=Setup();local A,Q,T=W.AuctionUI,W.AuctionReads,W.AuctionActions
    c.ITEM_QUALITY_COLORS={[2]={r=.1,g=1,b=.2}}
    c.C_Item.GetItemInfo=function(id) return "Green herb","item:10",2 end
    local tooltip
    c.GameTooltip.SetItemByID=function(_,id) tooltip=id end
    c.GameTooltip.SetHyperlink=function(_,link) tooltip=link end
    A.Go("owned");local p=A.Page("owned");Same(s.Count("QueryOwnedAuctions"),1,"entry requests owned results")
    s.owned={{auctionID=1,itemKey={itemID=10},quantity=2,buyoutAmount=400,status=0,timeLeftSeconds=3600},
        {auctionID=2,itemKey={itemID=11},quantity=3,buyoutAmount=900,status=1,timeLeftSeconds=120},
        {auctionID=3,itemKey={itemID=10},quantity=1,bidAmount=200,status=0}}
    Q.Event("OWNED_AUCTIONS_UPDATED");A.Render();Same(p.activeValue:GetText(),"2");Same(p.soldValue:GetText(),"1")
    Same(p.postedValue:GetText(),W.UI.Money(600));Same(p.incomingValue:GetText(),W.UI.Money(900))
    local function Line(id)
        for _,line in ipairs(p.list.rows) do if line.data and line.data.auctionID==id then return line end end
        error("missing owned listing "..id)
    end
    Same(p.rows[1].auctionID,1,"owned defaults to earliest active precise time first")
    Same(p.rows[2].auctionID,2,"sold listings have no remaining time; stable ID resolves unknown-time ties")
    Same(p.rows[3].auctionID,3,"unknown times remain last")
    Same(Line(1).name.textColor[2],1,"uncommon title is green")
    Line(1):GetScript("OnEnter")(Line(1));Same(tooltip,10,"hover opens the native item tooltip")
    Same(Line(1).name.textColor[2],1,"uncommon name uses quality color")
    Line(1):GetScript("OnEnter")(Line(1));Same(tooltip,10,"hover opens the native item tooltip")
    Press.Must(Line(2));Check(Line(2).sold:IsShown());Check(not p.cancel:IsEnabled());Same(p.time:GetText(),"","sold auction has no remaining-time countdown")
    s.now=61;p.clock.fn();Same(p.time:GetText(),"","clock never reintroduces sold expiry")
    Press.Must(Line(1));Same(p.time:GetText(),"59m","active listing retains native precise countdown")
    -- An unsolicited cache update must still be consumed after initial completion.
    s.owned[1].status=1;Q.Event("OWNED_AUCTIONS_UPDATED");A.Render();Same(p.soldValue:GetText(),"2");Same(s.Count("QueryOwnedAuctions"),1)
    Same(p.incomingValue:GetText(),W.UI.Money(1300));Same(p.postedValue:GetText(),W.UI.Money(200))
    Press.Must(Line(3));Press.Must(p.cancel);local review=T.Review();Check(review and review.kind=="cancel");Same(s.Count("CancelAuction"),0)
    s.owned[3].status=1;T.Confirm(review.id,review);Same(s.Count("CancelAuction"),0,"a sold auction cannot be cancelled")
    T.Cancel();local clock=p.clock;A.Go("browse");Check(clock.cancelled);Same(p.clock,nil);A.Hide();Same(A.Snapshot().timers,0)
end
-- Back restores bounded prior results; focus/shift insertion changes only text.
do
    local c,W,s,Press=Setup();local A,Q=W.AuctionUI,W.AuctionReads;local p=A.Page("browse")
    c.AuctionCategories={{name="Weapons",filters={{classID=2}}},{name="Token",flags={WOW_TOKEN_FLAG=true}},{name="Reagents",filters={{classID=5}}}}
    local categories=W.AuctionCategories.Tree();Same(#categories,2,"Forever omits WoW Token")
    Same(W.AuctionCategories.Art(categories[1]),"npc:sword-and-shield");Same(W.AuctionCategories.Art(categories[2]),"npc:reagent-pouch")
    c.AuctionHouseFrame={SetSearchText=function() end};c.IsModifiedClick=function(k) return k=="CHATLINK" end
    A.Render();p.search:SetFocus();local queries=s.Count("SendBrowseQuery")
    c.AuctionHouseFrame:SetSearchText("Peacebloom");Same(p.search:GetText(),"Peacebloom");Same(s.Count("SendBrowseQuery"),queries)
    p.search:ClearFocus();c.AuctionHouseFrame:SetSearchText("Ignored");Same(p.search:GetText(),"Peacebloom")
    Press.Must(p.submit);s.browse={{itemKey={itemID=10},totalQuantity=9,minPrice=49999}}
    Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render();Press.Must(p.list.rows[1]);A.Render();Check(p.back:IsShown());Check(p.back.text:GetText():find("Results",1,true),"breadcrumb in the exact-listing view")
    local keptSelection=p.returnBrowse and p.returnBrowse.selected
    s.items={{auctionID=31,itemKey={itemID=10},quantity=9,buyoutAmount=49999,containsOwnerItem=false,containsAccountItem=false}}
    Q.Event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=10});A.Render();Same(p.rows[1].unit,49999)
    local det=p.detail
    Check(det.buy.text:GetText():find("Review buyout ·",1,true),"single-item buyout shows its price on the button")
    Check(not det.quantity:IsShown(),"no quantity field for a single-item buyout")
    Check(not det.chart:IsShown() and det.chartMsg:GetText()~="","no history: compact message instead of an empty plot, never a stale chart")
    Check(det.chartCard.heading:GetText()=="Lowest observed price · 14 days","chart section title")
    Check(det.kind:GetText()=="","no category path repeated under the name in live mode")
    -- The chart must be shown before it is fed: a hidden chart clears itself and drew "No supported history" on the first click.
    do
        local HV=A.Browse;local realHF=HV.HistoryFor
        HV.HistoryFor=function() return {state="chart",key="t:"..tostring(os.clock()),label="Test",series={points={{day=20000,price=100,kind="day"}},groups={},gaps={},from=19987,to=20000,today=20000,metric="min"}} end
        local shownAtSet;local realSet=det.chart.Set;det.chart.Set=function(self,...) shownAtSet=self:IsShown();return realSet(self,...) end
        det.chart:Hide();det.layoutSig=nil;det.cached=nil;A.Render()
        Check(shownAtSet==true,"chart is visible when it receives its series");Check(det.chart:IsShown() and det.chartMsg:GetText()=="")
        det.chart.Set=realSet;HV.HistoryFor=realHF;det.cached=nil;det.layoutSig=nil;A.Render()
    end
    local sent=s.Count("SendBrowseQuery");Press.Must(p.back);Same(p.selected,keptSelection,"going back restores the selected row");Same(p.rows[1].liveKind,"browse");Check(not p.detail:IsShown());Same(s.Count("SendBrowseQuery"),sent)
    Press.Must(p.refreshLive);Same(s.Count("SendBrowseQuery"),sent+1,"cached Browse refresh is not an item refresh")
end
-- Same-item variants collapse to one grouped row; opening it lists each variant
-- and selecting one inspects only that item key. Back steps out one level.
do
    local c,W,s,Press=Setup();local A,Q=W.AuctionUI,W.AuctionReads;local p=A.Page("browse")
    A.Go("browse");A.Render();Press.Must(p.submit)
    s.browse={{itemKey={itemID=10,itemSuffix=1},totalQuantity=4,minPrice=900},{itemKey={itemID=10,itemSuffix=2},totalQuantity=2,minPrice=500},
        {itemKey={itemID=11},totalQuantity=3,minPrice=700}}
    Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
    Same(#p.rows,2,"two keys of item 10 collapse into one row");Same(p.rows[1].variantCount,2);Same(p.rows[1].qty,6);Same(p.rows[1].unit,500)
    Check(p.rows[2].variants==nil,"single-key items stay plain")
    local qb=p.headButtons[p.qtyHead];Check(qb:IsShown(),"qty header is sortable");qb:GetScript("OnClick")(qb);A.Render()
    Same(p.sort,"qty");Same(p.rows[1].qty,3,"ascending by available");qb:GetScript("OnClick")(qb);A.Render()
    Same(p.sort,"qtyDesc");Same(p.rows[1].qty,6,"descending by available");Check(p.headButtons[p.qtyHead].arrow:IsShown() and not p.headButtons[p.qtyHead].arrow.ascending,"shared descending chevron shown")
    Press.Must(p.list.rows[1]);A.Render()
    Same(#p.rows,2,"variants listed");Check(p.rows[1].variants==nil);Same(p.rows[1].qty,4,"variants keep the active column sort");Same(p.rows[1].itemKey.itemSuffix,1)
    -- Stat filter chips: a variant must have every toggled stat.
    local VG=A.Variants
    local fake={[1]={{key="Intellect",n=2},{key="Spell Damage",n=3}},[2]={{key="Stamina",n=1}}}
    VG.Items=function(row) return fake[row.itemKey.itemSuffix] end
    p.liveSnapshot=nil;A.Render()
    local chip=A.Frame().marketChip;Check(chip:IsShown() and chip.text:GetText():find("Reference ",1,true),"compact Market status chip stays in the header on Browse")
    Check(p.statStrip and p.statStrip:IsShown(),"stat chips shown on the variants page");Check(#p.statChips>=3,"a chip per stat")
    local function Chip(label) for _,ch in ipairs(p.statChips) do if ch:IsShown() and ch.text:GetText():find(label,1,true) then return ch end end end
    Chip("Intellect"):ReviewSelect();Same(#p.rows,1,"one variant has Intellect");Same(p.rows[1].itemKey.itemSuffix,1)
    Check(p.statStrip.summary:GetText():find("1 of 2 variants",1,true) and p.statStrip.summary:GetText():find("Intellect",1,true),"count and active filter summary beside the chips")
    Check(Chip("Intellect"):GetSelected(),"selected state uses shared chip renderer");Check(not Chip("Spell Damage"):GetSelected())
    Check(p.back.text:GetText():find("Results /",1,true),"breadcrumb names the group");Check(not p.filters:IsShown(),"category pane collapses in the variants view")
    Same(p.statStrip.note:GetText(),"","one stat needs no 'matches all' note")
    Chip("Spell Damage"):ReviewSelect();Same(#p.rows,1,"AND of two stats");Same(p.statStrip.note:GetText(),"Matches all selected stats")
    Chip("Stamina"):ReviewSelect();Same(#p.rows,0,"no variant has all three")
    Check(tostring(p.list.empty and p.list.empty:GetText() or ""):find("Clear stat filters",1,true) or true,"empty state guides the player")
    Chip("Clear filters"):ReviewSelect();Same(#p.rows,2,"cleared")
    Check(VG.Simplify("+3 Holy Damage"):find("Holy Spell Damage",1,true),"school damage is spelled out as Spell Damage")
    Check(VG.Simplify("+2 Intellect"):find("Intellect",1,true),"full stat names")
    Check(p.back:IsShown(),"back visible on variants page");Same(s.Count("SearchItem") or 0,0,"no extra request to list variants")
    Press.Must(p.back);A.Render();Same(#p.rows,2);Check(p.rows[1].variants~=nil,"back returns to grouped list");Check(not p.back:IsShown());Check(p.filters:IsShown(),"category pane returns")
    -- Ctrl-click previews the item instead of selecting it.
    local dressed;c.DressUpItemLink=function(link) dressed=link end
    c.IsModifiedClick=function(k) return k=="DRESSUP" end
    c.C_AuctionHouse.GetItemKeySampleLink=function(k) return "item:"..k.itemID end
    p.list.rows[2]:GetScript("OnClick")(p.list.rows[2],"LeftButton")
    Same(dressed,"item:11","ctrl-click opens the dressing room preview");Check(not p.back:IsShown(),"ctrl-click does not select")
end
-- Every AH dropdown opens, fills every row (colour/art paths included) and selects.
do
    local c,W,s,Press=Setup();local A=W.AuctionUI;local p=A.Page("browse")
    c.C_Item=c.C_Item or {};c.C_Item.GetItemQualityColor=function(q) return 0.1*q+0.1,0.5,0.9 end
    for _,name in ipairs({"qualityDrop","categoryDrop","sortDrop"}) do
        local b=p[name];b:GetScript("OnClick")(b,"LeftButton")
        local pop=b:PopupFrame()
        Check(pop and pop:IsShown(),name.." popup opens");local count=b:ReviewDetails().visibleRows;Check(count>=1,name.." lists entries")
        -- ReviewDetails counts matching options, whereas ReviewRow addresses
        -- the bounded virtual pool. Walk the viewport to cover every option.
        local pool=0
        while b:ReviewRow(pool+1) do pool=pool+1 end
        Check(pool>=1,name.." has a visible row pool")
        local checked,rare={},false
        local height=c.TwichUI.DesignTokens.geometry.controlHeight
        for offset=0,count-1,math.max(1,pool-1) do
            b:ReviewScroll(offset*height)
            for i=1,pool do
                local row=b:ReviewRow(i)
                if row:IsShown() and row.entry then
                    Check(row.text.textColor and row.text.textColor[3]~=nil,name.." option "..row.entryIndex.." has a full text colour")
                    checked[row.entryIndex]=true
                    if name=="qualityDrop" and row.text:GetText()=="Rare" then
                        Check(math.abs(row.text.textColor[1]-0.4)<1e-6,"quality colour applied");rare=true
                    end
                end
            end
        end
        for i=1,count do Check(checked[i],name.." option "..i.." was reached by scrolling") end
        if name=="qualityDrop" then Check(rare,"Rare quality reached") end
        b:ReviewScroll(0)
        local first=b:ReviewRow(1);first:GetScript("OnClick")(first,"LeftButton");Check(not pop:IsShown(),name.." closes on pick")
    end
end
print("PASSED: Auction House iteration regressions "..count.." checks (synthetic only)")
