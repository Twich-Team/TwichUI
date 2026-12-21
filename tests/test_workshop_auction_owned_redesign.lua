-- Deterministic native-handler/model checks. These are not physical pointer or
-- native resolution evidence, and every preview transaction remains disabled.
local c,g,Press=dofile(TESTS.."auction_mock.lua")
local W,A=c.TwichUI.Workshop,c.TwichUI.Workshop.AuctionUI
local n=0
local function Same(a,b,why) n=n+1;assert(a==b,(why or "value")..": "..tostring(a).." ~= "..tostring(b)) end
assert(A.Show());assert(A.Go("owned"));local p=A.Page("owned")
c.TwichUI.TestLab={}
local function Row(id,name,qty,total,status,seconds,band)
    return {auctionID=id,item=910000+id,itemKey={itemID=910000+id},qty=qty,total=total,unit=total and math.ceil(total/qty),status=status,seconds=seconds,band=band,
        reviewInfo={name=name,known=true,quality=2,icon="Interface\\Icons\\INV_Misc_Herb_01"}}
end
local rows={Row(1,"Silver ore",5,1375,0,300),Row(2,"Ancient bow",1,10000,1,nil,2),Row(3,"Copper ore",3,900,0,3600),Row(4,"Ancient sword",1,nil,0,nil,3)}
p.visualReview={rows=rows,complete=true,at=c.GetTime(),house={kind="faction",source="synthetic-review"}}
W.AuctionReads.Begin=function() error("fixture cannot request live data") end
W.AuctionActions.RequestCancel=function() error("fixture cannot cancel") end
W.AuctionActions.PrepareRepost=function() error("fixture cannot repost") end
A.Render()
Same(#p.rows,4);Same(p.rows[1].auctionID,1);Same(p.rows[4].auctionID,4,"unknown time tie is deterministic")
Same(p.detail.market,nil,"old Market destination absent");Same(p.advice,nil,"empty advisor inspector removed")
Same(p.detail:IsShown(),true);Same(p.cancel:IsEnabled(),false);Same(p.repost:IsEnabled(),false)
Same(p.postedValue:GetText():find("Unknown",1,true),nil,"known posted aggregate is not confused with unknown selection quote")
Same(p.incomingValue:GetText(),W.UI.Money(10000),"sold summary is the reported sale total")
Same(p.detail.kind:GetText(),"Active · 5 items")
if W.Fees and W.Fees.Quote then
    Same(p.commission:GetText(),W.UI.Money(68),"one listing rounds commission once")
    Same(p.net:GetText(),W.UI.Money(1307),"deposit not deducted twice")
end
Press.Must(p.headings[2]);Same(p.sortKey,"qty");Same(p.rows[1].qty,1)
Press.Must(p.headings[2]);Same(p.rows[1].qty,5,"descending numeric sort")
Press.Must(p.headings[3]);Same(p.rows[1].auctionID,3);Same(p.rows[4].auctionID,4,"unknown buyout last")
p.search:SetText("Ancient");p.search:GetScript("OnEnterPressed")(p.search);Same(#p.rows,2)
Press.Must(p.statusButtons.sold);Same(#p.rows,1);Same(p.chosen.auctionID,2)
Same(p.cancel:IsShown(),false);Same(p.repost:IsShown(),false,"sold rows expose no active-only transaction actions")
Same(p.netLabel:GetText(),"Net proceeds estimate","sold state does not claim actual mail settlement")
Same(p.list.rows[1].time:GetText(),"","sold listing never presents its stale expiry as time remaining")
Same(p.time:GetText(),"","sold dock omits time remaining")
Same(p.timeNote:GetText(),"Check your mailbox for payment.")
Same(p.headings[4]:IsShown(),false,"sold-only table has no irrelevant time header")
Same(p.headings[3].text:GetText(),"Sale total")
Press.Must(p.statusButtons.active);Same(#p.rows,1);Same(p.chosen.auctionID,4)
p.search:SetText("");p.search:GetScript("OnEnterPressed")(p.search);Same(#p.rows,3)
local line=p.list.rows[1];Press.Must(line.more);Same(line.menu:IsMenuOpen(),true)
Same(line.more.text:GetText(),"Actions","explicit shared control avoids a clipped ellipsis glyph")
Same(line.menu:GetParent(),line.more,"menu is anchored and owned by the invoking control")
Same(p.headings[4]:IsShown(),true,"active results restore the time column")
local frames=#c.testFrames;line.menu:CloseMenu();Press.Must(line.more);Same(#c.testFrames,frames,"pooled context menu reused")
Same(line.menuEntries[1].disabled,true);Same(line.menuEntries[2].disabled,true,"fixture context actions disabled")
p.cancel:GetScript("OnClick")(p.cancel);p.repost:GetScript("OnClick")(p.repost)
p:SetWidth(900);p:Fire("OnSizeChanged");Same(p.detail:GetHeight(),176,"narrow action dock stacks without tiny text")
p:SetWidth(1200);p:Fire("OnSizeChanged");Same(p.detail:GetHeight(),112,"wide action dock is horizontal")
p.filter="all";p.visualReview.rows={Row(5,"Unreadable status",1,500,nil,300)};A.Render()
Same(p.cancel:IsShown(),false);Same(p.repost:IsShown(),false)
Same(p.time:GetText(),"");Same(p.netLabel:GetText(),"Net unavailable")
Same(p.net:GetText(),"Unknown","unknown status cannot imply active sale proceeds")
p.visualReview.rows={};A.Render();Same(p.detail:IsShown(),false);Same(p.emptyState:IsShown(),true)
Same(p.emptyState.loader:IsShown(),false,"empty is not an endless loading state")
A.Go("browse");Same(line.menu:IsMenuOpen(),false);Same(p.clock,nil);Same(p.listening,false);Same(p.visualReview,nil)
Same(p.detail:IsShown(),false,"no hidden selection overlay")
print("PASSED: Owned redesign "..n.." checks (synthetic only)")
