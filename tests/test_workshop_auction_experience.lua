-- Handler/geometry contracts only; genuine pointer motion is NativeHover evidence.
local c,g,Press=dofile(TESTS.."auction_mock.lua")
local R,W=c.TwichUI,c.TwichUI.Workshop
local A=W.AuctionUI
assert(A.Show());local p=A.Page("browse")
for i=1,40 do FlushTimers() end
assert(not p.detail:IsShown() and p.emptyState:IsShown(),"one purposeful unavailable state")
assert(p.detail.compare==nil and p.detail.market==nil and p.detail.track==nil,"redundant inspector actions removed")
assert(A.nav.market==nil and A.pages.market==nil,"retired destination has no UI")
R.TestLab={}
local rows={}
for i=1,16 do
 rows[i]={item=910001,source="live",liveKind="item",itemKey={itemID=910001,itemLevel=0,itemSuffix=0},
  auctionID=920000+i,unit=100+i,total=100+i,qty=i,priceEach=true,purchaseQty=1,
  info={known=true,item=910001,name="Synthetic offers",icon="Interface\\Icons\\INV_Sword_04",quality=2}}
end
p.visualReview={rows=rows,category={key="all",name="All Categories"},inspect=true,select=2,sort="PriceDesc"}
assert(A.Go("browse"));assert(p.offerOnly and p.detail:IsShown() and not p.filters:IsShown(),"same-item offers reclaim categories")
assert(p.qtyHead:GetText()=="Available" and p.totalHead:GetText()=="Buyout total","availability is distinct from one auction's buyout")
assert(p.detail.factLines[1]:GetHeight()>=32,"large listing price reserves its full line height")
assert(p.detail.summary:GetHeight()>=90,"financial rows contribute measured summary height")
local row=p.list.rows[1];local skin=row.quietForgedRow;local ctx=R.QuietForged.Context(row)
assert(row.pic:IsShown()==false and row.name:IsShown()==false,"inspector owns exact item identity")
assert(row.total:GetText()==A.Style.Money(row.data.total),"availability never multiplies the buyout")
ctx:Set("motion.reduced",true)
row.IsMouseOver=function() return true end
row:GetScript("OnEnter")(row)
assert(skin:ReviewDetails().hover and skin.wash.rgba[4]==1 and skin.wash:GetAlpha()==.18,"actual production wash has nonzero composited alpha")
row:SetSelected(true);assert(skin:ReviewDetails().selected and skin:ReviewDetails().hover,"selected and hover remain independent")
row.IsMouseOver=function() return false end
row.mark:Show();row.mark.IsMouseOver=function() return true end
row:GetScript("OnLeave")(row)
assert(skin:ReviewDetails().hover,"pointer entering a followed child retains full row wash")
row.mark:GetScript("OnEnter")(row.mark)
row.mark.IsMouseOver=function() return false end
row.mark:GetScript("OnLeave")(row.mark)
assert(not skin:ReviewDetails().hover and skin.wash:GetAlpha()==0,"leaving row and child clears real texture alpha")
assert(skin.pointerEnters>=2 and skin.pointerLeaves>=2,"natural dispatch hooks available to native observer")
row.IsMouseOver=function() return true end
local blocker=c.CreateFrame("Frame",nil,c.UIParent)
c.GetMouseFoci=function() return {blocker} end
row:SyncHover();assert(not skin:ReviewDetails().hover,"an occluding surface cannot light a recycled row behind it")
c.GetMouseFoci=function() return {row.mark} end
row:SyncHover();assert(skin:ReviewDetails().hover,"native child focus is part of the row hit target")
c.GetMouseFoci=function() return {} end
row:SyncHover();row.IsMouseOver=function() return false end
local previous=row.data
rows[1]={item=910002,source="live",liveKind="browse",unit=200,qty=1,info={known=true,name="Other fixture",icon="OtherIcon",quality=1}}
p.visualReview.inspect=false;p.visualReview.select=nil;p.visualReview.sort="Price";A.Render()
assert(not p.offerOnly and row.pic:IsShown() and row.name:IsShown(),"different identity restores ordinary rows")
assert(row.data~=previous and not row.quietForgedRow:ReviewDetails().hover,"rebind clears hovered identity")
p.visualReview=nil;A.Hide()
assert(ctx:Active()==0 and A.Snapshot().events==0,"hidden surfaces release shared animation and listeners")
print("PASSED: Auction experience and production pointer-handler contracts (synthetic only)")
