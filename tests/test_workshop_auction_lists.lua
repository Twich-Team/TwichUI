-- Lists tab and Browse bookmarks over synthetic native records. Offline only:
-- no real game calls, no purchases (a search is the only request ever sent).
local count=0
local function Check(value,why) count=count+1;assert(value,why or "lists check") end
local function Same(a,b,why) Check(a==b,(why or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function Setup(saved)
    local c,W,s,Press,g=dofile(TESTS.."auction_debug_mock.lua")
    local chunk=assert(loadfile(ROOT.."auction/Build.lua"));setfenv(chunk,c);chunk()
    if saved then c.TwichUIDB.workshop=c.TwichUIDB.workshop or {};c.TwichUIDB.workshop.view=c.TwichUIDB.workshop.view or {};c.TwichUIDB.workshop.view.ahLists=saved end
    s.commodity=false
    return c,W,s,Press,g
end
local function Money(L,text) return L.ParseMoney(text) end

-- Data layer: stable identities, limits, membership, shortfall and pure status.
do
    local c,W=Setup();local L=W.AuctionLists
    Same(L.LinkSuffix("|cff1eff00|Hitem:2425:0:0:0:0:0:-26:1234|h[Knife of Eagle]|h|r"),-26,"roll field of a real link");Same(L.LinkSuffix("item:25:0:0:0:0:0"),0);Same(L.LinkSuffix(nil),nil)
    Same(L.Key(10,0),"10:0");Same(L.Key(10,5),"10:5");Check(L.Key(0,0)==nil,"invalid item has no identity")
    local a=L.Create("  Priest Reagents  ");Same(L.Get(a).name,"Priest Reagents")
    Check(L.Create("   ")==nil,"blank names are refused")
    Same(L.Toggle(a,10,0),true);Check(L.Has(a,"10:0"));Same(L.Toggle(a,10,0),false);Check(not L.Has(a,"10:0"))
    L.Toggle(a,10,7);Check(L.InAny(10,7,true));Check(not L.InAny(10,0,true),"exact membership is per suffix");Check(L.InAny(10,0,false),"a group row counts any variant")
    Same(L.Items(a)[1].item,10);Same(L.Items(a)[1].suffix,7);Check(L.Items(a)[1].name==nil,"no display names are stored")
    local key="10:7"
    Check(L.SetQty(a,key,20));Same(L.Items(a)[1].qty,20);Check(not L.SetQty(a,key,0) or L.Items(a)[1].qty==nil)
    L.SetQty(a,key,20);Check(L.SetPrice(a,key,12500));Same(L.Items(a)[1].price,12500)
    Same(L.Shortfall({qty=20},8),12);Same(L.Shortfall({qty=5},9),0);Same(L.Shortfall({},8),nil,"no target, no shortfall")
    Same(Money(L,"12"),120000);Same(Money(L,"1g 20s 5c"),12005);Same(Money(L,"50s"),5000);Same(Money(L,"12.5g"),125000)
    Check(Money(L,"abc")==false,"garbage is invalid");local blank,clear=Money(L,"");Check(blank==nil and clear,"blank clears")
    -- Status: a live quote is only live while fresh; later it is "last seen" with an age; nothing seen is "not checked".
    L.quotes["10:7"]={unit=900,at=100,wall=1000,epoch=1}
    Same(L.Status("10:7",nil,110,1010,1).state,"live");Same(L.Status("10:7",nil,131,1031,1).state,"last","30s later it is cached")
    Same(L.Status("10:7",nil,110,1010,2).state,"last","a new auctioneer visit voids freshness")
    Same(L.Status("10:7",{unit=500,at=2000},500,3000,1).unit,500,"the newer observation wins");Same(L.Status("1:0",nil,1,1,1).state,"unchecked")
    local st=L.Status("10:7",nil,110,1010,1);Check(L.AtTarget({price=1000},st) and not L.AtTarget({price=800},st) and not L.AtTarget({},st))
    st=L.Status("10:7",nil,500,1400,1);Check(not L.AtTarget({price=1000},st),"a cached price never counts as a live hit")
end

-- Browse bookmark -> menu -> new list, without losing the search; then Lists tab.
do
    local c,W,s,Press,g=Setup();local A,Q,L=W.AuctionUI,W.AuctionReads,W.AuctionLists
    g.names=g.names or {};g.names[10]="Sacred Candle";g.names[11]="Robe of Insight";g.names[12]="Belt of Insight"
    local bags={[10]=8,[11]=1,[12]=0}
    c.C_Item=c.C_Item or {};c.C_Item.GetItemCount=function(id,bank) Check(not bank,"bags only");return bags[id] or 0 end
    local p=A.Page("browse");A.Go("browse");A.Render();Press.Must(p.submit)
    s.browse={{itemKey={itemID=10},totalQuantity=40,minPrice=900},{itemKey={itemID=11},totalQuantity=2,minPrice=500},{itemKey={itemID=12},totalQuantity=3,minPrice=700}}
    Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
    local row;for _,rw in ipairs(p.list.rows) do if rw.data and rw.data.item==10 then row=rw end end
    Check(row.mark:IsShown(),"bookmark on item rows");Check(not row.mark.saved,"unsaved at first")
    local nameRight=select(5,row.name:GetPoint(2));local before=#p.rows;local snap=p.liveSnapshot
    row.mark:GetScript("OnClick")(row.mark)
    local menu=A.SaveMenu();Check(menu:IsShown(),"click opens the anchored menu");Same(p.selected,nil,"bookmark click never selects or inspects the row")
    Same(s.Count("SendSearchQuery"),0,"bookmark click sends no request")
    Same(#menu.list.data,1,"only the new-list action with no lists");menu:Choose({new=true});Check(menu.creating)
    menu.name:SetText("Priest Reagents");menu.name:GetScript("OnEnterPressed")(menu.name)
    local pr=L.Lists()[1];Same(pr.name,"Priest Reagents");Check(L.Has(pr.id,"10:0"),"created and added in one step")
    Check(row.mark.saved,"bookmark is filled once saved");Same(#row.mark.listNames,1);Same(row.mark.listNames[1],"Priest Reagents");Same(#p.rows,before);Check(p.liveSnapshot==snap,"search and results are untouched")
    Check(not menu:IsShown(),"choosing a list closes the menu")
    local function Choose(n) row.mark:GetScript("OnClick")(row.mark);Check(menu:IsShown());menu:Choose(menu.list.data[n or 1]);Check(not menu:IsShown(),"menu closes after a choice") end
    Choose();Check(not L.Has(pr.id,"10:0"));Check(not row.mark.saved);Choose();Check(L.Has(pr.id,"10:0"))
    -- The packaged art is chosen from the saved state; removing the last membership restores the unsaved art, and a
    -- recycled row never carries one item's state to another.
    Check(tostring(row.mark.art):find("list_marker_filled_",1,true),"saved art when in a list")
    Choose();Check(tostring(row.mark.art):find("list_marker_outline_",1,true),"unsaved art after removing the last membership")
    Choose()
    for _,rw in ipairs(p.list.rows) do if rw:IsShown() and rw.data then
        Same(rw.mark.saved,rw.data.item==10,"only the saved item shows saved art (item "..rw.data.item..")")
    end end
    local other=row.data
    local replacement=p.rows[1].item==10 and p.rows[2] or p.rows[1]
    A.OpenSaveMenu(row.mark,other.item,0)
    row:fill(replacement)
    Check(not menu:IsShown(),"recycling dismisses a chooser belonging to the prior row")
    Check(not row.mark.saved,"recycled row shows another item's own state")
    Same(#row.mark.listNames,0,"new identity never inherits stale membership names")
    row:fill(other);Check(row.mark.saved);Same(row.mark.listNames[1],"Priest Reagents")
    Same(row.mark:GetWidth()>26 and row.mark:GetHeight()>26,true,"hit area is larger than the art")
    -- Placement and visibility: right after the label inside the Item column; saved is always visible, the outline only
    -- while the row is hot or the menu is open, and the slot never changes size.
    A.Browse.Release();local fresh;for _,rw in ipairs(p.list.rows) do if rw:IsShown() and rw.data and rw.data.item~=10 then fresh=rw end end
    Check(row.mark.visible,"saved bookmark always visible");Check(not fresh.mark.visible,"unsaved outline hidden at rest")
    fresh:SetHot(true);Check(fresh.mark.visible,"outline shows on row hover");fresh:SetHot(false);Check(not fresh.mark.visible)
    local w0,h0=fresh.mark:GetWidth(),fresh.mark:GetHeight();fresh:SetHot(true);Same(fresh.mark:GetWidth(),w0,"no size change on hover");fresh:SetHot(false)
    -- Hover uses the shared art feedback at a fixed size; rapid enter/leave is safe,
    -- and a recycled or hidden row starts at rest.
    local mk=fresh.mark;mk:GetScript("OnEnter")(mk);Same(mk.motion,1);Check(mk.visible)
    mk:GetScript("OnLeave")(mk);Same(mk.motion,0);mk:GetScript("OnEnter")(mk);mk:GetScript("OnLeave")(mk);mk:GetScript("OnEnter")(mk);Same(mk.motion,1)
    Same(mk:GetWidth(),w0,"hit area stays put while the artwork tint changes")
    local item=fresh.data;fresh:fill(row.data);Same(mk.motion,0,"recycling to another item resets the animation");Check(mk.saved==true)
    mk:GetScript("OnEnter")(mk);mk:GetScript("OnHide")(mk);Same(mk.motion,0,"hiding resets it");fresh:fill(item);Check(not mk.saved);mk:GetScript("OnLeave")(mk)
    -- Closing a chooser returns to the actual pointer; no artificial held-row polling.
    c.GetCursorPosition=function() return 10,10 end
    row:SetHot(false);Choose();Choose()   -- off then on again: membership ends as it began
    Check(not row.hovered,"a row outside the actual pointer clears after chooser close")
    fresh:SetHot(true);Check(fresh.hovered,"a neighbouring row can receive normal pointer feedback");c.GetCursorPosition=function() return 40,40 end
    A.Browse.Release();fresh:SetHot(false);row:SetHot(false)
    A.OpenSaveMenu(fresh.mark,fresh.data.item,0,function() end);Check(fresh.mark.visible,"outline stays while its menu is open")
    A.CloseSaveMenu();A.OpenSaveMenu(fresh.mark,fresh.data.item,0,function() end,"Any Carving Knife")
    Check(A.SaveMenu().head:GetText()=="Saving: Any Carving Knife" and A.SaveMenu().head:IsShown(),"menu says what is being saved")
    A.CloseSaveMenu();A.OpenSaveMenu(fresh.mark,fresh.data.item,0,function() end,"This exact roll");Check(A.SaveMenu().head:GetText()=="Saving: This exact roll")
    A.CloseSaveMenu();A.OpenSaveMenu(fresh.mark,fresh.data.item,0,function() end)
    A.CloseSaveMenu();A.Browse.Release();fresh:SetHot(false);Check(not fresh.mark.visible,"and hides again when the menu closes")
    A.CloseSaveMenu()
    -- A second list holding two BiS pieces (saved without any quantity).
    local bis=L.Create("BiS Chest");L.Toggle(bis,11,0);L.Toggle(bis,12,0)

    -- Lists tab: opens without searching; no quantity goal is a wishlist ("Watching") entry.
    A.Go("lists");A.Render();local lp=A.Page("lists")
    local function Row(itemID) for _,rw in ipairs(lp.list.rows) do if rw:IsShown() and rw.data and rw.data.item==itemID then return rw end end end
    local function Groups() local g={};for _,d in ipairs(lp.list.data) do if d.group then g[#g+1]=d.group end end return table.concat(g,",") end
    Same(s.Count("SendSearchQuery"),0,"opening a list starts no scan");Same(lp.selected,pr.id)
    Same(lp.title:GetText(),"Priest Reagents");Same(lp.summary:GetText(),"1 item");Check(lp.addItems:IsShown())
    Same(Groups(),"Watching");local r=Row(10);Same(r.need:GetText(),"in bags","no goal is not a shortage");Check(r.hint:IsShown(),"Set quantity hint");Same(r.price:GetText(),"—")
    -- Quantity is edited right on the row: 8 in bags / 20 wanted -> Need 12.
    local function SetQty(rw,text) rw.qty:SetText(text);rw.qty:GetScript("OnEditFocusLost")(rw.qty) end
    SetQty(r,"20")
    Same(L.Items(pr.id)[1].qty,20);Same(Groups(),"To restock");r=Row(10);Same(r.need:GetText(),"Need 12");Same(r.bags:GetText(),"8 /");Check(not r.hint:IsShown())
    Same(r.buy.text:GetText(),"Buy 12","Quick Buy shows the shortfall");Same(lp.summary:GetText(),"1 item · 1 to restock")
    -- Quick Buy reuses the existing flow: 3 in bags of 10 wanted prefills 7; a wishlist or stocked row defaults to 1.
    local got;local orig=A.QuickBuy;A.QuickBuy=function(row,q) got={row=row,q=q};return orig(row,q) end
    s.commodity=true;bags[10]=3;SetQty(r,"10");A.Render();r=Row(10);Same(r.buy.text:GetText(),"Buy 7")
    Press.Must(r.buy);Check(got,"opens the existing Quick Buy");Same(got.q,7,"7 prefilled: 10 wanted minus 3 in bags");Same(got.row.itemKey.itemLevel,0)
    got=nil;SetQty(r,"2");A.Render();r=Row(10);Same(r.buy.text:GetText(),"Quick Buy");Press.Must(r.buy);Same(got.q,1,"stocked row defaults to 1, not the full target");Same(Groups(),"Stocked")
    got=nil;SetQty(r,"");A.Render();r=Row(10);Press.Must(r.buy);Same(got.q,1,"wishlist row defaults to 1");Same(Groups(),"Watching")
    A.QuickBuy=orig;s.commodity=false;bags[10]=8;SetQty(r,"20");A.Render()
    Same(s.Count("PlaceBid")+s.Count("StartCommoditiesPurchase")+s.Count("ConfirmCommoditiesPurchase"),0,"opening Quick Buy never purchases")
    -- Goals popover still carries the optional price alert and Remove.
    local function SetGoals(listID,entry,qty,price)
        A.Lists.EditGoals(lp.options,listID,entry);local f=c.TwichUIAuctionListGoals;Check(f:IsShown())
        f.qty:SetText(qty or "");f.price:SetText(price or "");Press.Must(f.done)
    end
    -- Mixed list: grouped, with an accurate summary.
    lp.selected=bis;A.Render();Check(lp.queue,"opening a list starts refreshing its prices")
    for _=1,6 do if not lp.queue then break end s.browse={};Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render() end
    Check(lp.queue==nil,"the automatic refresh finishes");lp.autoDone[bis]=true
    Same(Groups(),"Watching");Same(lp.summary:GetText(),"2 items")
    SetQty(Row(11),"1");SetQty(Row(12),"2");A.Render()
    Same(Groups(),"To restock,Stocked");Same(lp.summary:GetText(),"2 items · 1 to restock")
    Same(#L.Missing(bis),1,"item 11 is covered (1 of 1), item 12 is missing");Same(L.Missing(bis)[1].item,12)
    -- One quiet list-level Refresh prices (no per-row check buttons).
    Check(Row(11).check==nil,"no per-row Check price button");Check(lp.checkAll==nil and lp.checkMissing==nil)
    local b0=s.Count("SendBrowseQuery")
    Press.Must(lp.refresh);Same(s.Count("SendBrowseQuery"),b0+1,"refresh uses the ordinary name browse");A.Render()
    Check(lp.status:GetText():find("Refreshing",1,true),"progress is shown in place")
    s.browse={{itemKey={itemID=11},totalQuantity=2,minPrice=500}}
    Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render();Same(s.Count("SendBrowseQuery"),b0+2,"next item")
    s.browse={{itemKey={itemID=12,itemLevel=15},totalQuantity=3,minPrice=700},{itemKey={itemID=99},totalQuantity=1,minPrice=5}}
    Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render()
    Same(s.Count("SendBrowseQuery"),b0+2,"queue ends");Check(lp.queue==nil);Same(s.Count("SendSearchQuery"),0,"never an item-ID-only key")
    Check(L.KnownKey(12,0).itemLevel==15,"the game's own key is remembered");Same(L.Quote("11:0").unit,500)
    Same(lp.status:GetText(),"Prices checked just now","one shared timestamp")
    local quote=L.Quote("12:0");Check(quote and quote.unit,"live quote recorded");Same(L.Status("12:0",nil,c.GetTime(),os.time(),Q.epoch).state,"live")
    -- Price alert: a live price at or below the max turns the row green and marks it.
    SetGoals(bis,L.Items(bis)[2],"2",tostring(quote.unit+100).."c");A.Render()
    local gear=Row(12);Check(gear.atTarget,"live quote at or below the max is highlighted");Check(gear.selected)
    SetGoals(bis,L.Items(bis)[2],"2",tostring(quote.unit-1).."c");A.Render();Check(not Row(12).atTarget)
    -- Gear is bought one listing at a time: Quick Buy opens its live listings by the game's own key.
    local before=s.Count("SendSearchQuery");Press.Must(Row(12).buy);Same(s.Count("SendSearchQuery"),before+1,"gear opens its live listings");Same(s.calls[#s.calls].args[1].itemLevel,15)
    -- Add Items goes to Browse with a banner naming the list and a way back.
    A.Go("lists");Q.snapshot=nil;lp.queue=nil;A.Render()
    Press.Must(lp.addItems);Same(A.Mode(),"browse");local bar=A.Frame().addBar;Check(bar and bar:IsShown());Check(bar.text:GetText():find("BiS Chest",1,true))
    Press.Must(bar.back);Same(A.Mode(),"lists");Check(not bar:IsShown())
    A.Lists.BeginAdd(bis);A.Go("sell");Check(not bar:IsShown(),"leaving Browse ends add mode")

    -- Reload: a new session reads the same saved lists, settings and bookmarks.
    local saved=c.TwichUIDB.workshop.view.ahLists
    local c2,W2,s2,Press2=Setup(saved);local A2,L2=W2.AuctionUI,W2.AuctionLists
    Same(#L2.Lists(),2);Same(L2.Items(pr.id)[1].qty,20);Same(L2.Items(bis)[2].price,quote.unit-1);Check(L2.InAny(10,0,true))
    local p2=A2.Page("browse");A2.Go("browse");A2.Render();Press2.Must(p2.submit)
    s2.browse={{itemKey={itemID=10},totalQuantity=40,minPrice=900}}
    W2.AuctionReads.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A2.Render()
    Check(p2.list.rows[1].mark.saved,"bookmark state survives a reload")
end
-- Older saved data without ahLists is untouched by reads.
do
    local c,W=Setup();local L=W.AuctionLists
    c.TwichUIDB.workshop=c.TwichUIDB.workshop or {};c.TwichUIDB.workshop.view={advisorTracked={[5]=true}}
    Same(#L.Lists(),0);Same(c.TwichUIDB.workshop.view.ahLists,nil,"reading never writes")
    L.Create("X");Check(c.TwichUIDB.workshop.view.advisorTracked[5],"existing view data is preserved")
end
-- Exact roll: another roll in the bags never covers it, an unreadable link is never guessed, and its auctions open exactly.
do
    local c,W,s,Press,g=Setup();local A,Q,L=W.AuctionUI,W.AuctionReads,W.AuctionLists
    g.names=g.names or {};g.names[20]="Carving Knife"
    local roll,readable=9,true
    c.C_Item=c.C_Item or {};c.C_Item.GetItemCount=function() return 1 end
    c.C_Container.GetContainerItemInfo=function(bag,slot)
        if bag~=0 then return end
        return {itemID=20,stackCount=1,hyperlink=readable and ("item:20:0:0:0:0:0:-"..roll..":0") or nil}
    end
    local id=L.Create("Gear");L.Toggle(id,20,0);L.Toggle(id,20,5);L.SetQty(id,"20:0",1);L.SetQty(id,"20:5",1)
    local any,exact=L.Items(id)[1],L.Items(id)[2]
    local bags,ok=L.Bags(any);Same(bags,1);Same(L.Shortfall(any,bags,ok),0,"any roll is covered by any copy")
    bags,ok=L.Bags(exact);Same(bags,0);Check(ok);Same(L.Shortfall(exact,bags,ok),1,"another roll does not cover the exact one")
    Same(#L.Missing(id),1);Same(L.Missing(id)[1].suffix,5)
    A.Go("lists");A.Render();local lp=A.Page("lists")
    local rows={};local function Rows() for _,rw in ipairs(lp.list.rows) do if rw:IsShown() and rw.data then rows[rw.data.suffix]=rw end end end;Rows()
    Same(rows[0].need:GetText(),"Stocked");Same(rows[5].need:GetText(),"Need 1");Check(rows[5].name:GetText():find("exact roll",1,true))
    Same(rows[5].buy.text:GetText(),"Buy 1")
    readable=false;A.Render();Rows()
    Check(L.Bags(exact)==0 and select(2,L.Bags(exact))==false,"unreadable links are not verified")
    Same(rows[5].need:GetText(),"can't verify exact roll");Same(#L.Missing(id),1,"unverified stays to-restock")
    readable=true;roll=5;A.Render();Rows();Same(rows[5].need:GetText(),"Stocked","the exact roll in bags covers it");Same(#L.Missing(id),0)
    -- Quick Buy on an exact roll never falls back to a different roll.
    for _=1,8 do if not lp.queue and Q.Pending()==0 then break end s.browse={};Q.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");A.Render() end
    local b0,s0=s.Count("SendBrowseQuery"),s.Count("SendSearchQuery")
    Press.Must(rows[5].buy);Same(s.Count("SendBrowseQuery"),b0);Same(s.Count("SendSearchQuery"),s0,"no key for this roll: explained, not broadened")
    L.keys["20:5"]={itemID=20,itemLevel=7,itemSuffix=5,battlePetSpeciesID=0}
    Press.Must(rows[5].buy);Same(s.Count("SendSearchQuery"),s0+1);Same(s.calls[#s.calls].args[1].itemSuffix,5,"exact roll, not a broader search");Same(s.calls[#s.calls].args[1].itemLevel,7,"with the game's own key")
    -- Empty states, each with one action.
    local c2,W2=Setup();local A2=W2.AuctionUI;A2.Go("lists");A2.Render();local p2=A2.Page("lists")
    Check(p2.empty:IsShown());Same(p2.empty.title:GetText(),"Create your first list");Same(p2.empty.action.text:GetText(),"+ New List");Check(not p2.addItems:IsShown())
    local id2=W2.AuctionLists.Create("Empty");A2.Render()
    Same(p2.empty.title:GetText(),"Add items from Browse");Check(p2.empty:IsShown());Check(not p2.list.box:IsShown())
    W2.AuctionLists.Toggle(id2,20,0);A2.Render();Check(not p2.empty:IsShown());Check(p2.list.box:IsShown())
end
-- List icons: the shared picker; Apply saves one list only, Cancel/reset leave the other alone, and icons survive rename
-- and reload. (The picker itself is exercised by test_artwork_picker.lua; here it is a recording stand-in.)
do
    local c,W,s,Press=Setup();local A,L=W.AuctionUI,W.AuctionLists;local V=A.Lists
    if not c.TwichUI.Artwork then local chunk=assert(loadfile(ROOT.."artwork/Catalog.lua"));setfenv(chunk,c);chunk() end
    Check(c.TwichUI.Artwork~=nil,"the shared artwork catalog is loaded")
    local opened
    c.TwichUI.SettingsArtworkPicker={Open=function(owner,opts) opened={owner=owner,opts=opts};return true end,Close=function() opened=nil end}
    local a,b=L.Create("Herbs"),L.Create("Fishing");L.Toggle(a,10,0);L.SetQty(a,"10:0",5)
    A.Go("lists");A.Render();local lp=A.Page("lists")
    local art,game={kind="art",id="art-herbs"},{kind="item",id=6948}
    Check(V.ChooseIcon(a));Same(opened.opts.subtitle,"Choose an icon for this list.");Same(opened.opts.selection,nil,"no icon yet");Same(opened.opts.automatic.label,"Use default icon")
    Check(opened.opts.IsCurrent());Check(opened.opts.OnApply(art));A.Render();Same(L.Icon(L.Get(a)).id,"art-herbs");Same(L.Icon(L.Get(b)),nil,"only that list changed")
    opened.opts.OnClosed();opened=nil
    Check(V.ChooseIcon(b));Check(opened.opts.OnApply(game));opened.opts.OnClosed();opened=nil
    Same(L.Icon(L.Get(b)).kind,"item");Same(L.Icon(L.Get(b)).id,6948)
    -- Reopening preselects the current icon; Cancel (no Apply) leaves it unchanged.
    Check(V.ChooseIcon(a));Same(opened.opts.selection.id,"art-herbs","current icon preselected");opened.opts.OnClosed();opened=nil;Same(L.Icon(L.Get(a)).id,"art-herbs")
    -- Rename keeps both icons; items and quantities are untouched.
    lp.selected=a;A.Render();lp.naming="rename";lp.nameBox:SetText("Herbs & Reagents");lp.nameBox:GetScript("OnEnterPressed")(lp.nameBox)
    Same(L.Get(a).name,"Herbs & Reagents");Same(L.Icon(L.Get(a)).id,"art-herbs");Same(L.Icon(L.Get(b)).id,6948);Same(L.Items(a)[1].qty,5)
    -- Use default icon resets that list only.
    Check(V.ChooseIcon(a));Check(opened.opts.OnApply({kind="automatic"}));opened.opts.OnClosed();opened=nil
    Same(L.Icon(L.Get(a)),nil,"reset to the default scroll");Same(L.Icon(L.Get(b)).id,6948,"the other list is unaffected");Same(L.Items(a)[1].qty,5)
    -- The header icon opens the same picker; the sidebar click only selects.
    lp.selected=b;A.Render();Check(not opened);lp.pick.rows[1]:GetScript("OnClick")(lp.pick.rows[1]);Check(not opened,"sidebar click never opens the picker")
    lp.selected=b;A.Render();lp.iconButton:GetScript("OnClick")(lp.iconButton);Check(opened,"header icon opens the picker");Same(opened.opts.selection.id,6948);opened.opts.OnClosed();opened=nil
    -- New List: optional icon, saved with the new list.
    lp.naming="new";A.Render()
    Check(lp.nameDialog:IsShown() and not lp.newButton:IsShown())
    Check(lp.nameDialog.confirm.text:GetText()=="Create list" and lp.nameDialog.title:GetText()=="New list")
    Check(lp.newIconButton:IsShown())
    lp.nameBox:GetScript("OnEscapePressed")(lp.nameBox)
    Check(lp.naming==nil and not lp.nameDialog:IsShown() and lp.newButton:IsShown())
    lp.naming="new";A.Render();Check(lp.newIconButton:IsShown())
    Check(V.ChooseIcon("new"));Same(opened.opts.selection,nil);Check(opened.opts.OnApply(art));opened.opts.OnClosed();opened=nil
    lp.nameBox:SetText("With icon");lp.nameBox:GetScript("OnEnterPressed")(lp.nameBox)
    local made;for _,l in ipairs(L.Lists()) do if l.name=="With icon" then made=l end end;Same(L.Icon(made).id,"art-herbs");Same(lp.newIcon,nil)
    lp.naming="new";A.Render();lp.nameBox:SetText("Plain");lp.nameBox:GetScript("OnEnterPressed")(lp.nameBox)
    for _,l in ipairs(L.Lists()) do if l.name=="Plain" then Same(L.Icon(l),nil,"icon choice is optional") end end
    -- Missing assets and older lists show the default without changing anything saved.
    L.Get(a).icon={kind="art",id="no-such-art"};L.Get(b).icon="garbage";A.Render()
    Same(L.Items(a)[1].qty,5);Same(L.Icon(L.Get(b)),nil)
    -- Reload.
    L.SetIcon(a,art);L.SetIcon(b,game)
    local c2,W2=Setup(c.TwichUIDB.workshop.view.ahLists);local L2=W2.AuctionLists
    local chunk=assert(loadfile(ROOT.."artwork/Catalog.lua"));setfenv(chunk,c2);chunk()
    Same(L2.Icon(L2.Get(a)).id,"art-herbs");Same(L2.Icon(L2.Get(b)).id,6948)
end
-- Both list options entry points share the context interaction and operate on the invoking list.
do
    local c,W,s,Press=Setup();local A,L=W.AuctionUI,W.AuctionLists
    local a,b=L.Create("Supplies"),L.Create("Crafting")
    L.Toggle(a,10,0)
    A.Go("lists");A.Render();local p=A.Page("lists")
    Same(p.selected,a)
    for _,button in ipairs({p.options,p.addItems,p.refresh}) do
        Check(button:GetWidth()>=button:PreferredWidth(),"control fits its full label")
    end
    -- A native fractional-scale anchor reports widths just below their requested value.
    for _,button in ipairs({p.options,p.addItems,p.refresh}) do
        local width=button.GetWidth
        button.GetWidth=function(self) return width(self)-.00005 end
        button.GetEffectiveScale=function() return .64 end
    end
    A.Render()
    for _,button in ipairs({p.options,p.addItems,p.refresh}) do
        Check(button:GetWidth()>=button:PreferredWidth(),"measured minimum survives native fractional-scale rounding")
    end
    local other=p.pick.rows[2]
    Same(other.data.id,b)
    Press.Must(p.options)
    local header=p.options.listOptionsMenu
    Check(header:IsMenuOpen());Same(header:ReviewRow(1).entry.label,"Change icon…")
    other:GetScript("OnClick")(other,"RightButton")
    local menu=other.listOptionsMenu
    Check(menu:IsMenuOpen() and not header:IsMenuOpen(),"sidebar opens the shared menu at its own anchor")
    Same(p.selected,a,"right click preserves current list")
    other:fill(L.Get(a));Check(not menu:IsMenuOpen(),"recycling dismisses the prior list menu")
    other:fill(L.Get(b));other:GetScript("OnClick")(other,"RightButton")
    Check(menu:IsMenuOpen(),"the recycled row opens actions for its current list")
    for i=1,3 do Same(menu:ReviewRow(i).entry.label,header:ReviewRow(i).entry.label) end
    Check(menu:ReviewRow(3).entry.destructive,"destructive action uses shared styling")
    local iconTarget
    A.Lists.ChooseIcon=function(id) iconTarget=id end
    menu:ReviewChoose(1);Same(iconTarget,b,"change icon targets unselected list")
    other:GetScript("OnClick")(other,"RightButton");menu:ReviewChoose(2)
    Same(p.nameBox:GetText(),"Crafting");p.nameBox:SetText("Crafted goods")
    p.nameBox:GetScript("OnEnterPressed")(p.nameBox)
    Same(L.Get(b).name,"Crafted goods");Same(L.Get(a).name,"Supplies");Same(p.selected,a)
    other:GetScript("OnClick")(other,"RightButton");menu:ReviewChoose(3)
    Check(L.Get(b) and menu:IsMenuOpen(),"delete requires confirmation")
    Same(menu:ReviewRow(1).entry.label,'Yes, delete "Crafted goods"')
    menu:ReviewChoose(2);Check(L.Get(b) and not menu:IsMenuOpen(),"Keep it cancels")
    other:GetScript("OnClick")(other,"RightButton");menu:ReviewChoose(3);menu:ReviewChoose(1)
    Check(not L.Get(b) and L.Get(a),"confirmation deletes only the invoking list");Same(p.selected,a)
    Press.Must(p.options);header:ReviewChoose(3);header:ReviewChoose(2)
    Check(L.Get(a) and not header:IsMenuOpen(),"Options retains the same confirmation")
end
-- The native-review chooser uses real geometry with explicitly synthetic
-- choices and cannot call the saved-list mutation paths.
do
    local c,W,s=Setup();local A,L=W.AuctionUI,W.AuctionLists
    c.TwichUI.TestLab={}
    local original=L.Create("Keep this list")
    assert(L.Toggle(original,10,0))
    local marker=A.Bookmark(A.Frame(),function() error("fixture must not invoke live callback") end)
    Check(not A.OpenReviewSaveMenu(marker,{names={"Fixture"}}),"review chooser refused in real auctioneer context")
    A.Hide();A.Show()
    marker:Show();marker.reviewOnly=true
    marker:SetSaved(true,"review:marker",{"Synthetic Supplies"})
    Check(A.OpenReviewSaveMenu(marker,{names={"Synthetic Supplies","Crafting"},members={true,false}}))
    local menu=A.SaveMenu();Check(menu:IsShown());Same(menu.list.data[1].list.name,"Synthetic Supplies")
    Check(menu.list.data[1].member and not menu.list.data[2].member)
    Check(not menu:Choose(menu.list.data[2]),"review choice never toggles membership")
    Check(not menu:Choose(menu.list.data[3]),"review fixture never creates a list")
    Check(not menu:Apply(original),"review apply cannot write saved data")
    menu.name:SetText("Do not create");menu.name:GetScript("OnEnterPressed")(menu.name)
    Same(#L.Lists(),1,"fixture did not read or create real list choices")
    Check(L.Has(original,"10:0"),"real membership untouched")
    A.CloseSaveMenu();Check(not menu:IsShown());Check(menu.reviewRows==nil)
    A.Hide()
end
print("PASSED: Auction Lists "..count.." checks (synthetic only)")
