-- Actual shared production adapter with the existing synthetic Auction House client.
AUCTION_MOCK_OPTIONS={quietForged=true}
local c, g, Press = dofile(TESTS .. "auction_mock.lua")
local R, W = c.TwichUI, c.TwichUI.Workshop
local A, count = W.AuctionUI, 0
local function same(a,b,msg) count=count+1; assert(a==b,(msg or "").." expected "..tostring(b)..", got "..tostring(a)) end
assert(A.Show(), "Quiet Forged preview must build")
local f = A.Frame()
assert(f.quietForgedWindow,"shared production window")
local titleFont = f.title:GetFont()
assert(titleFont:find("Alegreya%-Semibold%.ttf"),"window title uses supplied font")
assert(f.title:GetFont())
assert(A.Style~=W.UI,"Workshop remains on its own style")
same(W.Window.Frame(),nil,"Workshop remains lazy")
for _,key in ipairs({"browse","shopping","lists","sell","owned"}) do
    assert(A.Go(key),"page "..key)
    same(A.Page(key):IsShown(),true,key)
end
same(A.Page("sell").post:IsEnabled(),false,"preview does not post")
same(A.Page("owned").cancel:IsEnabled(),false,"preview does not cancel")
same(A.Page("owned").repost:IsEnabled(),false,"preview does not repost")
assert(A.Page("browse").tableCard.quietForgedSurface,"table uses shared material")
assert(A.Page("browse").search.quietForgedField,"search uses shared field")
local browse = A.Page("browse")
assert(browse.unitHead:GetFont():find("SourceSans3%-Semibold%.ttf"),"table headings use supplied sans font")
assert(browse.list.scroll.ScrollBar.quietForgedRail,"shared scroll rail")
same(browse.list.rowH,R.DesignTokens.geometry.tableRowHeight,"comfortable results density")
same(A.nav.browse.quietForgedRow.variant,"navigation","navigation selection family")
same(browse.categoryList.rows[1].quietForgedRow.variant,"category","category selection family")
assert(browse.categoryDrop.PopupFrame and browse.categoryDrop.ReviewDetails and browse.categoryDrop.ReviewRow,"matte shared dropdown with artwork chevron")
assert(browse.list.scroll.quietForgedSharedScroll,"approved scrollbar replaces native rail")
same(browse.list.scroll.quietForgedLegacyRail:IsShown(),false,"legacy arrows and rail are hidden with legacy frame")
same(browse.uncollectedButton:GetWidth(),124,"uncollected label has room")
assert(f.close.designClose,"window close is the Studio factory")
same(f.close:GetWidth(),38,"shared close width");same(f.close:GetHeight(),32,"shared close height")
assert(browse.headerSurface and browse.headerSurface.SetOffset,"header surface supports contextual offset")
assert(browse.headButtons[browse.itemHead].text:IsShown(),"non-sortable saved headers retain their labels")
assert(browse.extraHeads[1]:GetWidth()>=R.DesignComponents.TextWidth(browse.extraHeads[1]),"level column reserves measured label width")
local row=browse.list.rows[1]
if row then
    same(R.DesignComponents.RowState(R.QuietForged.Context(row),row),row.quietForgedRow,"production adapter consumes shared renderer")
    row:SetHot(true);row:SetSelected(true)
    assert(row.quietForgedRow:ReviewDetails().hover and row.quietForgedRow:ReviewDetails().selected,"shared independent states")
    row.quietForgedRow:Reset()
    assert(not row.quietForgedRow:ReviewDetails().hover and not row.quietForgedRow:ReviewDetails().selected,"recycled visual reset")
end
-- Explicit empty/loading state; bounded shared animation is stopped on clear.
local statusList=A.Style.List(f,44,function(parent) return c.CreateFrame("Button",nil,parent) end,88,false,true)
statusList:SetData({},"Waiting for native results","loading")
assert(statusList.loadingState:IsShown() and statusList.loadingState.loader:IsShown() and not statusList.empty:IsShown(),"centered shared loader")
local statusFrames=#c.testFrames
statusList:SetData({},"No matches")
assert(not statusList.loadingState:IsShown() and statusList.empty:IsShown(),"clearing loading restores empty state")
statusList:SetData({},"Waiting","loading");same(#c.testFrames,statusFrames,"status frames reused")
statusList:SetData({})
local frames=#c.testFrames
f:Hide(); same(A.Snapshot().events,0,"closed event ownership")
assert(A.Show())
for _,key in ipairs({"browse","shopping","lists","sell","owned"}) do assert(A.Go(key)) end
same(#c.testFrames,frames,"no new frames on revisit")
-- Synthetic geometry only. Physical client verification remains owner evidence.
for _,size in ipairs({{1920,1080},{3440,1440}}) do
    c.UIParent:SetSize(size[1],size[2])
    assert(A.Resize(1800,1050))
    local scale=f:GetEffectiveScale()
    assert(f:GetWidth()*scale<=size[1]-48+.01,"simulated window fits horizontal safe area")
    assert(f:GetHeight()*scale<=size[2]-48+.01,"simulated window fits vertical safe area")
    assert(f:GetLeft()*scale>=24-.01 and f:GetBottom()*scale>=24-.01,"simulated frame clamp")
    count=count+3
end
-- Exercise the full capture setup against the real pooled rows and dropdown.
assert(A.Go("browse"))
for i=1,20 do FlushTimers() end
local sell=A.Page("sell")
sell.quantity:SetText("7");sell.money.gold:SetText("2");sell.money.silver:SetText("11");sell.money.copper:SetText("03")
local savedCategory,savedSort=browse.category,browse.sort
local savedW,savedH=f:GetWidth(),f:GetHeight()
local case,shots,facts
local TL={Category=function() end,Case=function(spec) case=spec end,Select=function() return {case} end}
R.TestLab=TL
c.GetPhysicalScreenSize=function() return 3440,1440 end -- mock only
f.GetRect=function(self) return self:GetLeft(),self:GetBottom(),self:GetWidth(),self:GetHeight() end
local studioFrame=c.CreateFrame("Frame",nil,c.UIParent);studioFrame:SetSize(800,650);studioFrame:Hide()
TL.DesignComparison={Open=function() studioFrame:Show();return studioFrame,studioFrame end,Close=function() studioFrame:Hide() end}
TL.Live={Finish=function() end,Begin=function() return true end,End=function() end,Layout=function() return 0,1,1,{wall=0,work=0,peak=0} end,Diagnostics=function() end,
    Settle=function(_,options) for i=1,4 do FlushTimers() end;return options.visible() and (not options.ready or options.ready()) end,
    Capture=function(t,i,label,clip,visible,measure,before,key,options)
        assert(visible() and options.signature())
        before();shots=shots+1
        if label:find("browse%-stats") then
            same(browse.list.rows[1].data.info.classID,2,"weapon stat fixture")
            assert(browse.extraHeads[1]:IsShown(),"weapon levels visible")
            assert(browse.headerOffset>=40+browse.stripH and browse.statStrip:IsShown(),"dedicated measured stat area")
            local arrow=browse.headButtons[browse.unitHead].arrow
            assert(arrow:IsShown() and arrow.ascending and arrow:GetTexture():find("dropdown_chevron",1,true),"exact shared ascending artwork")
        elseif label:find("selected%-offers") then
            assert(browse.list:RowCount()<#browse.list.data,"virtualized row pool is bounded")
            same(browse.list.rows[1].data.unit,32*2137+107,"descending price order")
            assert(not browse.statStrip:IsShown(),"fixture transition clears stale strip")
            assert(browse.inspecting and browse.detail:IsShown() and not browse.filters:IsShown(),"selected offers use the inspector instead of categories")
            assert(browse.headButtons[browse.unitHead].arrow.ascending==false,"shared descending indicator")
        elseif label:find("manage%-lists%-submenu") then
            local row=browse.list.rows[1]
            assert(row.contextMenu:ReviewDetails().submenuDepth>=1,"shared submenu visibly open")
            assert(row.contextMenu:ReviewRow(1).entry.disabled,"capture list mutations disabled")
        elseif label:find("bookmark%-chooser") then
            assert(A.SaveMenu():IsShown(),"actual chooser visible")
        elseif label:find("sell%-filled") then
            local sell=A.Page("sell")
            assert(#sell.list.data==5 and sell.chosen and sell.chosen.key=="review:1","populated deterministic inventory")
            assert(sell.suggestion.price==12275 and sell.money:GetCopper()==12275,"recommended price displayed")
            assert(#sell.chart.data.points==14 and sell.chart:IsShown(),"deterministic historical series displayed")
            assert(sell.draft.net and sell.netValue:GetText()==A.Style.Money(sell.draft.net),"calculated proceeds shown")
        elseif label:find("sell%-review") then
            local dialog=A.ReviewFrame()
            assert(dialog:IsShown() and not dialog.confirm:IsEnabled() and dialog.blocker:IsShown(),"safe actual modal")
        end
    end}
TL.Window={Frame=function() end,OnDone=function() end}
TL.Runner={Active=function() return false end,Start=function(cases,opts)
    local t={Fact=function(_,key,value) facts[key]=value end,Check=function(_,ok,msg) assert(ok,msg) end,Skip=function(_,why) error(why) end}
    local ok,err=pcall(case.run,t);opts.onDone({});assert(ok,err);return true
end}
local code=assert(loadfile(REPO.."TwichUI_TestLab/Modernization.lua"));setfenv(code,c);code()
shots=0;facts={};assert(TL.Modernization.Start("auction","candidate"));same(shots,13,"affected review poses captured")
same(A.Mode(),"browse","review restores page");same(browse.category,savedCategory);same(browse.sort,savedSort)
same(f:GetWidth(),savedW);same(f:GetHeight(),savedH)
same(browse.visualReview,nil,"no retained review model")
same(sell.quantity:GetText(),"7","hidden Sell draft quantity restored")
same(sell.money.gold:GetText(),"2");same(sell.money.silver:GetText(),"11");same(sell.money.copper:GetText(),"03","raw draft denominations preserved")
same(facts["closed.loaders"],0,"actual preview close stops loaders")
same(facts["closed.animations"],0,"actual preview close stops faders")
same(facts["closed.events"],0,"actual preview close releases listeners")
same(facts["closed.subscriptions"],0,"actual preview close releases subscriptions")
assert(not browse.categoryDrop:IsMenuOpen() and (not A.SaveMenu() or not A.SaveMenu():IsShown()) and not A.ReviewFrame():IsShown() and not studioFrame:IsShown(),"no retained overlays")
local ownerContext,beginRead=A.Context,W.AuctionReads.Begin
local beforeMode=A.Mode();local beforeCategory=browse.category
A.Context=function() return "auctioneer" end
W.AuctionReads.Begin=function() error("passive capture must never search") end
shots=0;facts={};assert(TL.Modernization.Start("auction","live"));same(shots,1,"single passive live evidence pose")
same(A.Mode(),beforeMode,"passive capture preserves page");same(browse.category,beforeCategory)
assert(facts["live.behavior"] and facts["closed.lifecycle"],"live evidence declares passive limitations")
A.Context,W.AuctionReads.Begin=ownerContext,beginRead
-- The narrow market table apportions its width rather than overlapping price and quantity.
assert(A.Go("sell"));local tiers=sell.competitionList
local width=230;tiers.scroll:SetWidth(width);tiers.scroll:SetHeight(162)
tiers:SetData({{qty=12345678,unit=99999887766,key="sample",copy=true}})
local tier=tiers.rows[1]
assert(tier.qty:GetWidth()+tier.unit:GetWidth()+20<=width,"narrow columns preserve the gap between quantity and price")
-- The same parts are now consumed by Workshop's existing shell and views.
A.Hide();W.Window.Show()
local workshop=W.Window.Frame()
assert(workshop.close.designClose and workshop.tabOverview.navSkin,"shared close and navigation")
assert(workshop.nav.quietForgedSurface and workshop.well.quietForgedSurface,"shared Workshop surfaces")
assert(workshop.chip.text:GetText()=="No local scan yet","the local scan label distinguishes server references")
W.Window.SetMode("craft")
assert(W.Window.Craft().segRecipes.designChoice,"actual recipe tabs use the shared tab renderer")
W.Window.SetMode("advisor")
local advisor=W.Window.Page("advisor")
assert(advisor.source.PopupFrame and advisor.category.PopupFrame,"Item Advisor shares dropdowns")
assert(advisor.list.scroll.quietForgedSharedScroll,"Item Advisor list uses the shared rail")
assert(advisor.list.completeRows and W.Window.Lists().recipes.completeRows,"action rows require full visibility")
W.Window.Hide()
local full=A.Style.List(f,36,function(parent)
    local row=c.CreateFrame("Button",nil,parent);row.fill=function(self,data) self.data=data end;return row
end,162,false,true)
full.completeRows=true;full.scroll:SetHeight(162);full:SetData({1,2,3,4,5,6})
same(full:RowCount(),4,"partial bottom price tier suppressed")
full.scroll:SetVerticalScroll(18);full:Layout();same(full:RowCount(),4,"scrolling does not expose partial rows")
assert(not full.rows[1]:IsShown(),"partial top tier suppressed")
full.scroll:SetVerticalScroll(54);full:Layout();same(full:RowCount(),4,"bottom scroll position exposes the final full tier")
assert(full.rows[5]:IsShown() and full.rows[5].data==6,"final complete tier remains reachable")
local anchors,geometry=0,0
local pooled=full.rows[2];local anchor=pooled.ClearAllPoints
pooled.ClearAllPoints=function(self) anchors=anchors+1;return anchor(self) end
local setHeight=full.content.SetHeight
full.content.SetHeight=function(self,value) geometry=geometry+1;return setHeight(self,value) end
full:Layout();full:Layout()
same(anchors,0,"stable redraw leaves the pooled row anchored")
same(geometry,0,"stable redraw leaves the scrolling extent unchanged")
print("PASSED: auction quiet forged: "..count.." checks")
