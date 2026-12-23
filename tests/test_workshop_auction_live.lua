local count=0
local function Check(x,label) count=count+1;assert(x,label or "check") end
local function Setup() return dofile(TESTS.."auction_debug_mock.lua") end
do
 local c,W,s,Press=Setup();local A,Q=W.AuctionUI,W.AuctionReads
 Check(#s.calls==0,"showing complete frame never starts a query")
 A.ToggleDebug();Check(A.DebugShown(),"first click shows diagnostics");A.ToggleDebug();Check(not A.DebugShown())
 local p=A.Page("browse");Check(p.liveMode and p.submit.text:GetText()=="Search")
 p.search:SetText("Peacebloom");Press.Must(p.submit)
 Check(s.Count("SendBrowseQuery")==1 and Q.state=="loading")
 Q.Event("OWNED_AUCTIONS_UPDATED");Check(Q.Pending()==1,"unrelated response ignored")
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
 Check(Q.state=="empty" and Q.snapshot.complete and #Q.snapshot.rows==0,"completed empty is explicit")
 A.Render();Check(p.list.empty:GetText():find("completed",1,true)~=nil)
 Press.Must(p.submit);Check(s.Count("SendBrowseQuery")==2,"normal refresh/repeat has no one-query lease")
 s.browse={{itemKey={itemID=10},totalQuantity=3,minPrice=99}}
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Check(#p.rows==1 and p.rows[1].source=="live")
 Press.Must(p.list.rows[1]);Check(s.Count("SendSearchQuery")==1)
 s.items={{auctionID=4,itemKey={itemID=10},quantity=3,buyoutAmount=299,containsOwnerItem=false,containsAccountItem=false}}
 Q.Event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=11});Check(Q.Pending()==1)
 Q.Event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=10});A.Render()
 Check(p.rows[1].total==299 and p.rows[1].unit==299)
 Press.Must(p.detail.buy);Check(W.AuctionActions.Review().total==299)
 Check(not W.AuctionActions.Review().allowed,"native activation remains per-mode")
 A.Go("market");Check(W.AuctionActions.Review()==nil,"navigation invalidates an old confirmation")
 A.Hide();Check(A.Snapshot().jobs==0 and A.Snapshot().events==0 and A.Snapshot().timers==0)
 Check(Q.Snapshot().timers==0,"closing cancels owned read timers")
end
do
 local c,W,s=Setup();local Q=W.AuctionReads;s.full=false
 Check(Q.Begin("browse",{searchString="empty",sorts={}}));Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
 Check(Q.state=="unverified" and not Q.snapshot.complete,"partial absence never means empty AH")
 Check(Q.More());Check(s.Count("RequestMoreBrowseResults")==1,"continuation requires a click")
 s.full=true;Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");Check(Q.snapshot.complete)
end
do
 local c,W,s=Setup();local Q=W.AuctionReads
 s.browse={};for i=1,20000 do s.browse[i]={itemKey={itemID=i},totalQuantity=1,minPrice=i} end
 local start=os.clock();Check(Q.Begin("browse",{searchString="large",sorts={}}));Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
 Check(#Q.snapshot.rows==20000 and Q.snapshot.rawCount==20000 and Q.snapshot.complete,"every native browse row is kept")
 print(string.format("AH LIVE BENCH 20,000 native rows: %.3f ms",(os.clock()-start)*1000))
end
do
 local c,W,s=Setup();local Q=W.AuctionReads
 Check(Q.Begin("browse",{searchString="old",sorts={}}));s.visit=2;Q.AttachVisit(2)
 Check(Q.Pending()==0 and Q.snapshot==nil)
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");Check(Q.snapshot==nil,"closed-visit reply has no pending intent")
 Check(Q.Begin("browse",{searchString="current",sorts={}}));Q.Foreign()
 Check(Q.Pending()==0 and not Q.Available() and Q.Snapshot().state=="unattributed native query")
end

do
 local c,W,s=Setup();local Q=W.AuctionReads;s.full=false
 Check(Q.Begin("browse",{searchString="stream",sorts={}}));Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
 s.browse={{itemKey={itemID=10},totalQuantity=2,minPrice=5}};s.full=true
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
 Check(Q.snapshot.complete and #Q.snapshot.rows==1,"passive continuation updates the current partial response")
 Check(s.Count("SendBrowseQuery")==1,"streaming never sends another query")
 s.throttle=false;Check(not Q.Refresh());Check(Q.Snapshot().error:find("busy",1,true)~=nil,"refused action is visible")
end

do
 local c,W,s=Setup();s.commodity=true
 local row=W.AuctionSellData.Bags("")[1];local request=W.AuctionSellData.Search(row)
 Check(request~=nil,"Sell commodity competition uses its native read mode")
 s.commodities={{auctionID=91,itemID=10,quantity=2,unitPrice=400,containsOwnerItem=false,containsAccountItem=false}}
 W.AuctionReads.Event("COMMODITY_SEARCH_RESULTS_UPDATED",10)
 local ctx=W.AuctionSellData.Competition(row,request)
 Check(ctx.source=="live" and ctx.complete and #ctx.rows==1 and ctx.rows[1].unit==400,"Sell shows actual commodity competition")
end

do
 local c,W,s,Press,g=Setup();local A,S=W.AuctionUI,W.Session;s.qty=0
 g.recipes={[1]={name="Test recipe",diff=1}};g.filtered={1};g.bags={[10]=0,[90]=0}
 g.schem[1]={outputItemID=90,quantityMin=1,quantityMax=1,reagentSlotSchematics={
  {reagentType=1,reagents={{itemID=10}},quantityRequired=5,required=true}}}
 Check(S.Observe());local rec=S.Current().recipes[1];W.Observe.Fill(rec);Check(S.Add(rec));S.PickSource(10,"auction")
 A.Go("shopping");for i=1,45 do FlushTimers() end;A.Render()
 local p=A.Page("shopping");Check(p.detail.data.row.qty==5 and p.detail.buy:IsEnabled(),"actual crafting deficit enables acquisition search")
 Press.Must(p.detail.buy);Check(A.Mode()=="shopping" and s.Count("SendSearchQuery")==1,"quick buy stays on Shopping")
 s.items={{auctionID=44,itemKey={itemID=10},quantity=7,buyoutAmount=699,containsOwnerItem=false,containsAccountItem=false}}
 W.AuctionReads.Event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=10});A.Render()
 local d=W.AuctionActions.Review();Check(d.desired==1 and d.quantity==1 and d.excess==0 and d.total==699,"individual acquisition reviews one item, not the available stock")
 Check(W.Queue.Count()==1 and g.bags[10]==0,"review does not invent acquired stock")
end
do
 local c,W,s,Press=Setup();local A,S,Q=W.AuctionUI,W.Session,W.Queue
 assert(Q.Add({id=9001,name="Synthetic queued output",icon=1,outItem=90,outMin=1,outMax=1,mats={{item=10,qty=2}}},3))
 W.Window.Show();W.Window.SetMode("craft")
 local craft=W.Window.Craft();craft.segQueue:GetScript("OnClick")(craft.segQueue)
 local row=W.Window.Lists().queue.rows[1]
 Check(W.Window.IsShown() and A.IsShown() and not W.suspended,"queue and integrated AH coexist without a lifecycle change")
 Check(A.Frame().brand:GetParent():GetScript("OnDragStart")~=nil,"existing draggable AH can expose the Workshop beneath it")
 local linked=0;c.ChatEdit_InsertLink=function() linked=linked+1 end
 c.IsModifiedClick=function() return true end;c.IsShiftKeyDown=function() return true end
 row.iconBtn:GetScript("OnClick")(row.iconBtn,"LeftButton")
 Check(s.Count("SendSearchQuery")==1,"output shortcut sends one search")
 local request=s.calls[#s.calls]
 Check(request.name=="SendSearchQuery" and request.args[1].itemID==90,"search targets output, never reagent 10")
 Check(linked==0 and Q.Find(9001).crafts==3,"AH shortcut neither links nor changes queue")
 Check(s.Count("PlaceBid")==0 and s.Count("StartCommoditiesPurchase")==0 and s.Count("PostItem")==0,"search initiates no purchase or posting")
 s.throttle=false
 row:GetScript("OnClick")(row,"LeftButton")
 Check(s.Count("SendSearchQuery")==1 and S.Note():find("couldn't search",1,true),"refused search has guidance and no retry")
 s.throttle=true
 Q.Find(9001).outItem=nil
 row:GetScript("OnClick")(row,"LeftButton")
 Check(s.Count("SendSearchQuery")==1 and S.Note():find("no known output",1,true),"missing output never searches materials")
 Q.Find(9001).outItem=90
 s.debug=false
 Check(not S.SearchQueuedOutput(9001) and s.Count("SendSearchQuery")==1,"unavailable live context refuses search")
 A.Hide();Check(A.Show())
 local info=c.C_Item.GetItemInfo
 c.C_Item.GetItemInfo=function(id) return "Output", "item:"..id end
 row.iconBtn:GetScript("OnClick")(row.iconBtn,"LeftButton")
 Check(linked==1 and s.Count("SendSearchQuery")==1,"standalone preview preserves existing chat-link behavior")
 A.Hide();row.iconBtn:GetScript("OnClick")(row.iconBtn,"LeftButton")
 Check(linked==2 and s.Count("SendSearchQuery")==1,"closed AH preserves existing chat-link behavior")
 c.C_Item.GetItemInfo=info
 Check(not S.SearchQueuedOutput(9001),"direct call cannot create an AH visit")
end
do
 local c,W,s,Press=Setup();local A,Q=W.AuctionUI,W.AuctionReads
 local p=A.Page("browse")
 c.AuctionCategories={{name="Weapons",filters={{classID=2}}},{name="Armor",filters={{classID=4}}},{name="Trade Goods",filters={{classID=7}}},{name="Containers",filters={{classID=1}}}}
 -- Real browse controller and broker; a deliberately small native API fixture.
 c.Enum.AuctionHouseSortOrder={Name=0,Price=1}
 local metadata={
    [10]={"Cedar",120,33}, [11]={"Birch",90,40}, [12]={"Aspen",150,20}, [13]={"Unknown",nil,nil},
 }
 c.C_Item.GetItemInfo=function(item)
    local m=metadata[item];if not m then return nil end
    return m[1],nil,1,m[2],m[3],"Weapons","Sword",nil,"INVTYPE_WEAPON",134572,40,2,7,0
 end
 c.C_AuctionHouse.GetItemKeyRequiredLevel=function(key)
    if key.itemID==10 then return 35 end -- key-specific value is authoritative
    return nil -- pending native key must preserve an available item-info level
 end
 s.browse={
    {itemKey={itemID=10,itemLevel=120},totalQuantity=5,minPrice=100},
    {itemKey={itemID=11,itemLevel=90},totalQuantity=3,minPrice=300},
    {itemKey={itemID=12,itemLevel=150},totalQuantity=9,minPrice=200},
    {itemKey={itemID=13},totalQuantity=1},
 }
 A.Render()
 A.Browse.Filter("category","native:1")
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Check(p.extraHeads[1]:IsShown() and p.extraCols[1][2]=="req" and p.extraHeads[2]:IsShown() and p.extraCols[2][2]=="ilvl","weapons display both level columns")
 Check(p.rows[1].item==10 and p.rows[1].info.requiredLevel==35,"key-specific required level wins")
 local function Order(expected)
    for i,item in ipairs(expected) do Check(p.rows[i].item==item,"displayed sorted order at "..i) end
 end
 local function Indicator(head,ascending)
    local button=p.headButtons[head]
    local arrow=button and button.arrow
    return arrow and arrow:IsShown() and arrow.active and arrow.ascending==ascending
 end
 local requests=s.Count("SendBrowseQuery")
 local level=p.headButtons[p.extraHeads[1]]
 Press.Must(level);Order({12,10,11,13})
 Check(p.sort=="requiredLevel" and Indicator(p.extraHeads[1],true),"required-level header displays asc")
 Press.Must(level);Order({11,10,12,13})
 Check(p.list.rows[1].extra[1]:GetText()=="40","cached required level shown under descending header")
 Check(Indicator(p.extraHeads[1],false),"required-level header displays desc")
 A.Browse.Filter("sort","itemLevel");Order({11,10,12,13})
 Check(Indicator(p.extraHeads[2],true),"public sort filter uses same handler and ascending indicator")
 Press.Must(p.headButtons[p.extraHeads[2]]);Order({12,10,11,13})
 Check(Indicator(p.extraHeads[2],false),"item-level descending indicator")
 Press.Must(p.headButtons[p.qtyHead]);Order({13,11,10,12})
 Check(p.sortDrop.text:GetText()=="Quantity: low to high","dropdown label follows quantity header")
 Press.Must(p.headButtons[p.qtyHead]);Order({12,10,11,13})
 Check(p.sortDrop.text:GetText()=="Quantity: high to low","descending quantity label follows header")
 Check(s.Count("SendBrowseQuery")==requests,"local sort changes send no extra native request")
 A.Browse.Filter("sort","NameDesc")
 local sort=s.calls[#s.calls].args[1].sorts[1]
 Check(sort.sortOrder==c.Enum.AuctionHouseSortOrder.Name and sort.reverseSort,"name descending requests correct server sort")
 Check(p.sortDrop.text:GetText()=="Item name: Z–A","descending name label follows control")
 -- The broker may return another order; the displayed loaded results
 -- must still follow the selected semantic sort direction.
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Order({13,10,11,12})
 Check(Indicator(p.itemHead,false),"name descending indicator follows the server result order")
 Press.Must(p.headButtons[p.unitHead])
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Order({10,12,11,13})
 Check(p.sort=="Price" and Indicator(p.unitHead,true),"ascending price sorts loaded results and indicates direction")
 Press.Must(p.headButtons[p.unitHead])
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Order({11,12,10,13})
 Check(p.sort=="PriceDesc" and Indicator(p.unitHead,false),"descending price keeps unknown price last")
 -- Changing category really issues a new query with a new class filter.
 A.Browse.Filter("category","native:2")
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Check(p.extraCols[1][2]=="req" and p.extraCols[2][2]=="ilvl","armor displays both level columns")
 A.Browse.Filter("category","native:3")
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Check(not p.extraHeads[1]:IsShown() and not p.extraHeads[2]:IsShown(),"trade goods suppress irrelevant level columns")
 A.Browse.Filter("category","native:4")
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 local extra=A.Variants.Extra
 A.Variants.Extra=function(row,kind) if kind=="slots" then return ({[10]=16,[11]=8,[12]=12})[row.item] end end
 Press.Must(p.headButtons[p.extraHeads[1]]);Order({11,12,10,13})
 Check(p.sortDrop.text:GetText()=="Slots: low to high","category-specific header sort is an actual selectable label")
 A.Browse.Filter("category","native:3")
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Order({10,12,11,13})
 Check(p.sort=="Price" and p.sortDrop.text:GetText()=="Lowest price","leaving the slots category resets the invisible unsupported sort to price")
 A.Variants.Extra=extra
 A.Hide()
end
do -- A result past the first 500 is reached by continuing, and earlier rows stay.
 local c,W,s=Setup();local Q=W.AuctionReads;s.full=false
 local function Rows(n) s.browse={};for i=1,n do s.browse[i]={itemKey={itemID=i},totalQuantity=1,minPrice=i} end end
 Rows(500);Check(Q.Begin("browse",{searchString="",sorts={}}));Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
 Check(#Q.snapshot.rows==500 and Q.MoreState(Q.snapshot),"a full first batch can still continue")
 local first=Q.snapshot
 s.now=(s.now or 1)+90 -- age alone does not end browsing
 Check(Q.MoreState(first),"an old browse search can continue")
 Check(Q.More());Check(Q.continuing==first,"loaded rows survive while more load")
 Rows(700);s.full=true;Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
 Check(#Q.snapshot.rows==700 and Q.snapshot.complete and not Q.MoreState(Q.snapshot))
end
do -- Changing the search mid-flight discards the old reply instead of locking the visit.
 local c,W,s=Setup();local Q=W.AuctionReads;s.full=true
 Check(Q.Begin("browse",{searchString="old",sorts={}}));Q.Abandon("Filters changed.")
 Check(Q.Begin("browse",{searchString="new",sorts={}}));Check(s.Count("SendBrowseQuery")==1 and Q.Pending()==1)
 s.browse={{itemKey={itemID=1},totalQuantity=1,minPrice=1}}
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
 Check(Q.snapshot==nil and s.Count("SendBrowseQuery")==2 and not Q.ambiguous,"old reply discarded, new search sent")
 s.browse={{itemKey={itemID=2},totalQuantity=1,minPrice=2}}
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
 Check(#Q.snapshot.rows==1 and Q.snapshot.rows[1].item==2 and Q.snapshot.arg.searchString=="new")
end

do -- Back from an inspected item keeps the search continuable, and the list is not cleared while loading.
 local c,W,s,Press=Setup();local A,Q=W.AuctionUI,W.AuctionReads;s.full=false
 A.Show("auctioneer");A.Go("browse");local p=A.Page("browse")
 s.browse={{itemKey={itemID=10},totalQuantity=1,minPrice=5}}
 Press.Must(p.submit);Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
 Press.Must(p.list.rows[1]);s.items={};Q.Event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=10});A.Render()
 Press.Must(p.back);A.Render()
 Check(p.more:IsEnabled(),"restored results can continue")
 local report=table.concat(W.AuctionSearchReport("10"),"\n")
 Check(report:find("More results: available",1,true),report)
 Press.Must(p.more);A.Render()
 Check(s.Count("RequestMoreBrowseResults")==1 and #p.rows==1,"loaded rows stay visible while loading")
 s.browse[2]={itemKey={itemID=11},totalQuantity=1,minPrice=9};s.full=true
 Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_ADDED");A.Render()
 Check(#p.rows==2 and not p.more:IsEnabled())
end
print("PASSED: integrated live search "..count.." checks")
