-- Experimental read transport. No transactions, automatic sends or retries.
-- Native events have no request IDs. Any ambiguity poisons this session.
local R,W=TwichUI,TwichUI.Workshop
-- MAX bounds item, commodity and owned listings. Name/category searches keep
-- every native row up to BROWSE_MAX, a stated safety limit, not a page size.
local Q={experimental=false,epoch=0,serial=0,browseSerial=0,state="unavailable",MAX=500,BROWSE_MAX=50000,log={}}
W.AuctionReads=Q
local pending, stream, sending, hooked
local deadline, expiry
local function StopTimers()
    if deadline then deadline:Cancel();deadline=nil end
    if expiry then expiry:Cancel();expiry=nil end
end
function Q.Integrated()
    local h=R.AuctionHost
    if not h or not h.DebugEnabled or not h.DebugEnabled() then return false end
    local x=h.Snapshot()
    return x.enabled and (x.state=="preparing" or x.state=="twichui") and h.IsCurrent(x.visit)
end
local function Context()
    local p=C_PlayerInteractionManager
    local e=Enum and Enum.PlayerInteractionType
    if not (p and e and e.Auctioneer) then return false end
    local ok,a,b=pcall(function()
        return p.IsInteractingWithNpcOfType(e.Auctioneer),p.IsValidNPCInteraction(e.Auctioneer)
    end)
    return ok and a==true and b==true and not (InCombatLockdown and InCombatLockdown())
end
function Q.Pending() return (pending or Q.queued) and 1 or 0 end
local function Log(text)
    Q.log[#Q.log+1]=("%.1f %s"):format(GetTime(),text)
    if #Q.log>30 then table.remove(Q.log,1) end
end
function Q.Available() return W.Active() and (Q.experimental or Q.Integrated()) and Context() and not Q.ambiguous end
-- Display lifetime and action freshness differ: old results remain readable,
-- while reviews and continuation requests require a fresh response.
function Q.Fresh(snapshot)
    snapshot=snapshot or Q.snapshot
    if not snapshot or snapshot.epoch~=Q.epoch or snapshot.stale or not W.Finite(snapshot.at) then return false end
    local age=GetTime()-snapshot.at
    return age>=0 and age<30
end
function Q.End(reason)
    StopTimers()
    Q.epoch=Q.epoch+1
    Q.interrupted=Q.continuing~=nil
    pending=nil;stream=nil;Q.snapshot=nil;Q.continuing=nil;Q.queued=nil;Q.state=reason or "unavailable"
    Log("ended: "..Q.state)
    if W.AuctionActions and W.AuctionActions.ReadEnded then W.AuctionActions.ReadEnded(Q.state) end
    if W.AuctionUI then W.AuctionUI.Schedule() end
end
function Q.Cancel(reason)
    if pending then Q.ambiguous=true end
    Q.End(reason or "canceled")
end
-- The player moved on (filters, page) while our own request was in flight.
-- Its reply is discarded when it arrives, so it cannot mix with a later search
-- and does not make the whole visit uncertain the way Cancel does.
function Q.Abandon(reason)
    if not pending then return Q.End(reason or "canceled") end
    if not Q.Integrated() then return Q.Cancel(reason) end
    pending.superseded=true
    stream=nil;Q.snapshot=nil;Q.continuing=nil;Q.queued=nil;Q.interrupted=false;Q.state=reason or "canceled"
    Log("abandoned in-flight "..pending.kind)
    if W.AuctionActions and W.AuctionActions.ReadEnded then W.AuctionActions.ReadEnded(Q.state) end
    if W.AuctionUI then W.AuctionUI.Schedule() end
end
function Q.Foreign()
    if not W.Active() then return end
    if not sending then
        if W.AuctionActions then W.AuctionActions.Foreign() end
        Q.ambiguous=true;Q.End("unattributed native query")
    end
end
local names={"SendBrowseQuery","SendSearchQuery","SendSellSearchQuery","QueryOwnedAuctions",
    "RequestMoreBrowseResults","RequestMoreItemSearchResults","RequestMoreCommoditySearchResults",
    "RefreshItemSearchResults","RefreshCommoditySearchResults","ReplicateItems"}
local function Hooks()
    if hooked then return true end
    if not hooksecurefunc or not C_AuctionHouse then return false end
    for _,name in ipairs(names) do
        if type(C_AuctionHouse[name])=="function" then hooksecurefunc(C_AuctionHouse,name,Q.Foreign) end
    end
    hooked=true;return true
end
-- Advanced diagnostic read opt-in, not persisted. Must be enabled before a fresh visit.
function Q.EnableExperimental(on)
    Q.experimental=on==true;Q.ambiguous=true;Q.End("reopen auctioneer after experimental opt-in")
end
function Q.Key(k)
    k=W.Plain(k)
    if type(k)~="table" then return nil end
    local id=W.Int(W.Plain(k.itemID),1,W.MAX_ID)
    if not id then return nil end
    local out={itemID=id}
    for _,f in ipairs({"itemLevel","itemSuffix","battlePetSpeciesID"}) do
        local value=k[f]
        if type(value)=="nil" then value=0 else value=W.Plain(value) end
        out[f]=W.Int(value,0,W.MAX_ID)
        if not out[f] then return nil end
    end
    return out
end
local function Same(a,b)
    a,b=Q.Key(a),Q.Key(b)
    return a and b and a.itemID==b.itemID and a.itemLevel==b.itemLevel and
        a.itemSuffix==b.itemSuffix and a.battlePetSpeciesID==b.battlePetSpeciesID
end
local function Amount(v) return W.Int(W.Plain(v),1,W.Prices.MAX_COPPER) end
function Q.Listing(x,mode,requestedItem)
    x=W.Plain(x)
    if type(x)~="table" then return nil end
    local qty=W.Int(W.Plain(x.quantity),1,W.MAX_ID)
    local id=W.Int(W.Plain(x.auctionID),1,9007199254740991)
    local commodity=mode==true or mode=="commodity"
    local key=commodity and Q.Key({itemID=x.itemID or requestedItem}) or Q.Key(x.itemKey or {itemID=x.itemID})
    if not qty or not key or (not commodity and not id) then return nil end
    local unit,total
    local priceEach=mode=="item"
    if commodity then
        unit=Amount(x.unitPrice)
        if not unit then return nil end
        total=W.Int(unit*qty,1,W.Prices.MAX_COPPER)
    elseif priceEach then
        -- Forever item-search quantity is availability at this price, not a
        -- stack sold for buyoutAmount. The native buy frame uses that amount
        -- directly for the representative auction; never divide it by stock.
        total=Amount(x.buyoutAmount);unit=total
    else total=Amount(x.buyoutAmount);unit=total and math.ceil(total/qty) end
    local own,account=W.Plain(x.containsOwnerItem),W.Plain(x.containsAccountItem)
    return {auctionID=id,itemKey=key,item=key.itemID,link=W.Text(W.Plain(x.itemLink),1000),qty=qty,unit=unit,total=total,
        priceEach=priceEach,purchaseQty=priceEach and 1 or qty,commodity=commodity,
        listingKey=commodity and ("commodity:"..key.itemID..":"..("%.0f"):format(unit)) or nil,
        bid=Amount(x.bidAmount) or Amount(x.minBid),status=W.Int(W.Plain(x.status),0,1),
        seconds=W.Int(W.Plain(x.timeLeftSeconds),0,W.MAX_ID),band=W.Int(W.Plain(x.timeLeft),0,10),
        own=own==true,account=account==true,
        ownershipKnown=type(own)=="boolean" and type(account)=="boolean",actionable=false}
end
local function Finish(state,rows,complete,event,rawCount,extra)
    local current=pending or stream
    if not current then return end
    if deadline then deadline:Cancel();deadline=nil end
    if expiry then expiry:Cancel();expiry=nil end
    if Q.Integrated() and state=="empty" and not complete then state="unverified" end
    Q.snapshot={epoch=current.epoch,intent=current.id,kind=current.kind,rows=rows or {},arg=current.arg,
        complete=complete==true,at=GetTime(),experimental=true,visit=Q.visit,
        rawCount=rawCount or #(rows or {}),response=event,correlation="serialized-local"}
    for k,v in pairs(extra or {}) do Q.snapshot[k]=v end
    Q.continuing=nil;Q.interrupted=false
    Log(("%s: %d native, %d kept, complete=%s"):format(event,Q.snapshot.rawCount,#Q.snapshot.rows,tostring(Q.snapshot.complete)))
    Q.state=state;Q.lastResponse=event;pending=nil
    if W.AuctionLists and W.AuctionLists.Observe then pcall(W.AuctionLists.Observe,Q.snapshot) end
    -- Owned updates are unsolicited cache changes as well as query replies.
    -- Keep the sole visit-bound owned stream until another read or teardown;
    -- this observes sold/cancelled state without issuing recurring queries.
    stream=Q.Integrated() and (not complete or current.kind=="owned") and current or nil
    local snapshot=Q.snapshot
    expiry=C_Timer.NewTimer(30,function()
        if Q.snapshot~=snapshot then return end
        expiry=nil
        snapshot.stale=true
        if snapshot.kind~="owned" then stream=nil end
        Q.state="stale; refresh live results"
        Log("results older than 30s")
        if W.AuctionActions and W.AuctionActions.ReadEnded then W.AuctionActions.ReadEnded("The refreshed listings are no longer current. Try reviewing again.") end
        if W.AuctionUI then W.AuctionUI.Schedule() end
    end)
    if W.AuctionActions and W.AuctionActions.ReadReady then W.AuctionActions.ReadReady(snapshot) end
    if W.AuctionUI then W.AuctionUI.Schedule() end
end
function Q.AttachVisit(id)
    if not Q.Integrated() then return end
    if Q.visit~=id then
        Q.visit=id;Q.open=true;Q.used={};Q.sent={};Q.ambiguous=false;Q.End("ready")
        if not Hooks() then Q.ambiguous=true;Q.state="Live read hooks unavailable" end
    end
end
function Q.Search(key)
    key=Q.Key(key)
    if not key then return false,"Invalid item identity." end
    local ok,info=pcall(C_AuctionHouse.GetItemKeyInfo,key)
    if not ok or type(info)~="table" or type(W.Plain(info.isCommodity))~="boolean" then
        return false,"The game has not supplied this item's auction type yet. Try Inspect again."
    end
    return Q.Begin(info.isCommodity and "commodity" or "item",info.isCommodity and key.itemID or key)
end
function Q.Snapshot()
    local ready=false
    if Context() and C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady then
        local ok,value=pcall(C_AuctionHouse.IsThrottledMessageSystemReady);ready=ok and value==true
    end
    return {state=Q.state,pending=Q.Pending(),throttle=ready,lastRequest=Q.lastRequest,lastResponse=Q.lastResponse,
        results=Q.snapshot and #Q.snapshot.rows or 0,complete=Q.snapshot and Q.snapshot.complete==true or false,
        error=Q.lastError,epoch=Q.epoch,visit=Q.visit,timers=(deadline and 1 or 0)+(expiry and 1 or 0)}
end
function Q.BrowseQuery(opt)
    opt=opt or {}
    if opt.text~=nil and (type(opt.text)~="string" or #opt.text>200) then return nil,"Search text is invalid." end
    local query={searchString=W.Text(opt.text,200) or "",sorts={}}
    local filters=Enum and Enum.AuctionHouseFilter
    if filters then
        query.filters={}
        local names={[0]="PoorQuality",[1]="CommonQuality",[2]="UncommonQuality",[3]="RareQuality",[4]="EpicQuality",[5]="LegendaryQuality"}
        local quality=names[opt.quality]
        if quality and filters[quality] then query.filters[#query.filters+1]=filters[quality]
        elseif not quality then
            -- Blizzard's own search sends every quality when none is chosen.
            for i=0,5 do if filters[names[i]] then query.filters[#query.filters+1]=filters[names[i]] end end
            if filters.ArtifactQuality then query.filters[#query.filters+1]=filters.ArtifactQuality end
        end
        if opt.usable and filters.UsableOnly then query.filters[#query.filters+1]=filters.UsableOnly end
        if opt.uncollected and filters.UncollectedOnly then query.filters[#query.filters+1]=filters.UncollectedOnly end
        if opt.exact and filters.ExactMatch then query.filters[#query.filters+1]=filters.ExactMatch end
    end
    if opt.category then
        if #(opt.category.filters or {})==0 and not opt.category.implicit then
            return nil,"This category has no generic native browse filter; use its native workflow."
        end
        query.itemClassFilters=opt.category.filters
        if opt.category.implicit then
            query.filters=query.filters or {};query.filters[#query.filters+1]=opt.category.implicit
        end
    end
    query.minLevel=W.Int(opt.minLevel,0,W.MAX_ID)
    query.maxLevel=W.Int(opt.maxLevel,0,W.MAX_ID)
    if opt.minLevel~=nil and query.minLevel==nil or opt.maxLevel~=nil and query.maxLevel==nil or
        query.minLevel and query.maxLevel and query.minLevel>query.maxLevel then return nil,"Level restrictions are invalid." end
    local sorts=Enum and Enum.AuctionHouseSortOrder
    local allowed={Price=true,Name=true,Level=true,Bid=true,Buyout=true,TimeRemaining=true}
    if sorts and allowed[opt.sort] and sorts[opt.sort] then
        query.sorts={{sortOrder=sorts[opt.sort],reverseSort=opt.reverse==true}}
        local second=opt.sort=="Price" and sorts.Name or opt.sort=="Name" and sorts.Price
        if second then query.sorts[2]={sortOrder=second,reverseSort=false} end
    end
    return query
end
function Q.Begin(kind,arg,more,previous)
    if not Q.Available() then return false,"Live search unavailable: "..(Q.ambiguous and "another request or a timeout made the response uncertain; reopen the auctioneer." or "use the integrated TwichUI Auction House at an auctioneer.") end
    if pending then
        if pending.superseded and kind=="browse" and not more then
            Q.queued={kind=kind,arg=arg};Q.state="loading";Log("search queued behind an abandoned request")
            if W.AuctionUI then W.AuctionUI.Schedule() end
            return true
        end
        return false,"A live request is already pending."
    end
    if W.AuctionActions and W.AuctionActions.Busy() then return false,"An auction action is awaiting its result." end
    if not Q.Integrated() and Q.used and Q.used[kind] then return false,"Repeat reads cannot be attributed safely; reopen the auctioneer." end
    local api=C_AuctionHouse
    if not api or not Hooks() then return false,"Read APIs unavailable." end
    if not api.IsThrottledMessageSystemReady() then
        Log("refused: throttled")
        return false,more and "The Auction House is busy. Click More results again in a moment." or "Auction House is busy; click Search again when ready."
    end
    local fn,args
    if kind=="browse" then
        if type(arg)~="table" or type(arg.searchString)~="string" or #arg.searchString>200 then return false,"Invalid search." end
        fn,args=more and api.RequestMoreBrowseResults or api.SendBrowseQuery,more and {} or {arg}
    elseif kind=="owned" then fn,args=api.QueryOwnedAuctions,{{}}
    elseif kind=="item" or kind=="commodity" then
        if kind=="item" then arg=Q.Key(arg) else arg=W.Int(W.Plain(arg),1,W.MAX_ID) end
        if not arg then return false,"Invalid item identity." end
        local now=GetTime();local kept={}
        for _,t in ipairs(Q.sent or {}) do if now-t<60 then kept[#kept+1]=t end end
        Q.sent=kept
        if not more and #kept>=100 then return false,"Search minute quota reached; wait before trying again." end
        if not more then kept[#kept+1]=now end
        if kind=="item" then fn,args=more and api.RequestMoreItemSearchResults or api.SendSearchQuery,more and {arg} or {arg,{},true}
        else
            -- Commodity details use the ordinary item-key search contract.
            fn,args=more and api.RequestMoreCommoditySearchResults or api.SendSearchQuery,more and {arg} or {{itemID=arg,itemLevel=0,itemSuffix=0,battlePetSpeciesID=0},{},true}
        end
    else return false,"Unsupported live request." end
    if type(fn)~="function" then return false,"This client does not provide the requested read API." end
    StopTimers();stream=nil
    Q.used=Q.used or {};Q.used[kind]=true
    Q.serial=Q.serial+1
    local mine=Q.serial
    if kind=="browse" and not more then Q.browseSerial=Q.browseSerial+1;Q.query=arg end
    Q.queued=nil;Q.continuing=more and previous or nil;Q.interrupted=false
    pending={id=mine,epoch=Q.epoch,kind=kind,arg=arg,more=more==true,prior=more and previous and previous.rawCount,
        browseSerial=Q.browseSerial}
    Q.state="loading";Q.snapshot=nil
    Log("sent "..kind..(more and " continuation" or " search"))
    Q.lastRequest=kind..(more and " continuation" or " search");Q.lastResponse=nil;Q.lastError=nil
    if W.AuctionUI then W.AuctionUI.Schedule() end
    sending=true
    local ok,hasFull=pcall(fn,unpack(args))
    sending=false
    if not ok then Q.lastError=tostring(hasFull);Q.Cancel("search failed");return false,"Search failed; details are in Diagnostics." end
    if pending then
        deadline=C_Timer.NewTimer(10,function()
            if pending and pending.id==mine then Q.lastError="No matching response before timeout";Q.Cancel(Q.Integrated() and "search timed out; result unknown" or "search timed out") end
        end)
    end
    if more and hasFull==true then
        Q.Event(kind=="browse" and "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or kind=="item" and "ITEM_SEARCH_RESULTS_UPDATED" or "COMMODITY_SEARCH_RESULTS_UPDATED",arg)
    end
    return true
end
-- Whether more native results can be requested, and if not, exactly why.
function Q.MoreState(snap)
    if not snap then return false,"No results to continue." end
    if snap.epoch~=Q.epoch then return false,"The auctioneer session changed; search again." end
    if pending or Q.queued then return false,"A request is already in progress." end
    if not Q.Available() then return false,Q.ambiguous and "A request went unanswered; reopen the auctioneer." or "Not at an auctioneer." end
    if snap.kind=="browse" then
        -- Browsing is not a transaction: age alone does not end a search.
        if snap.nativeFull or snap.complete then return false,"All results are loaded." end
        if snap.browseSerial and snap.browseSerial~=Q.browseSerial then return false,"A newer search replaced these results; search again." end
        if snap.limited then return false,"Safety limit of "..Q.BROWSE_MAX.." results reached; refine the search." end
    elseif snap.kind=="owned" then return false,"Your auctions have no further pages."
    else
        if snap.complete then return false,"All listings are loaded." end
        if not Q.Fresh(snap) then return false,"Refresh these results before requesting more listings." end
        if #snap.rows>=Q.MAX then return false,"Showing the first "..Q.MAX.." listings." end
    end
    return true
end
function Q.More(snap)
    snap=snap or Q.snapshot
    local ok,why=Q.MoreState(snap)
    if not ok then return false,why end
    return Q.Begin(snap.kind,snap.arg,true,snap)
end
function Q.Refresh()
    local snap=Q.snapshot
    if not snap or snap.epoch~=Q.epoch then return false,"Choose a live search first." end
    return Q.Begin(snap.kind,snap.arg)
end
function Q.Event(event,key)
    if not W.Active() then return end
    if event=="AUCTION_HOUSE_SHOW" then
        if not Q.open then Q.open=true;Q.used={};Q.End("ready");Q.ambiguous=not ((Q.experimental or Q.Integrated()) and Context() and Hooks()) end
        return
    elseif event=="AUCTION_HOUSE_CLOSED" or event=="AUCTION_HOUSE_DISABLED" or event=="PLAYER_LEAVING_WORLD" then
        Q.open=false;Q.Cancel("unavailable");return
    end
    if event=="AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        local queued=Q.queued
        if queued and not pending then
            Q.queued=nil
            local ok,why=Q.Begin(queued.kind,queued.arg)
            if not ok then Q.lastError=why;Q.state="search not sent" end
        end
        if W.AuctionActions and W.AuctionActions.ReadReady then W.AuctionActions.ReadReady(Q.snapshot) end
        if W.AuctionUI then W.AuctionUI.Schedule() end
        return
    end
    local p=pending or stream
    if not p or p.epoch~=Q.epoch then return end
    if not Context() then Q.Cancel("session ended");return end
    if event=="AUCTION_HOUSE_BROWSE_FAILURE" or event=="AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        Log(event);Q.lastError=event;Q.Cancel("search failed; response unverified");return
    end
    local api=C_AuctionHouse
    if pending and pending.superseded then
        local wanted=pending.kind=="browse" and "AUCTION_HOUSE_BROWSE_RESULTS_" or pending.kind=="owned" and "OWNED_AUCTIONS_" or
            pending.kind=="item" and "ITEM_SEARCH_RESULTS_" or "COMMODITY_SEARCH_RESULTS_"
        if event:sub(1,#wanted)~=wanted then return end
        if deadline then deadline:Cancel();deadline=nil end
        pending=nil;Log("discarded abandoned "..event)
        local queued=Q.queued
        if queued and api.IsThrottledMessageSystemReady() then
            Q.queued=nil
            local ok,why=Q.Begin(queued.kind,queued.arg)
            if not ok then Q.lastError=why;Q.state="search not sent" end
        end
        if W.AuctionUI then W.AuctionUI.Schedule() end
        return
    end
    local function Read()
        -- RECEIVED has no item-ID payload on Forever. Only read it for our
        -- sole commodity request, with native evidence for that queried item.
        if event=="COMMODITY_SEARCH_RESULTS_RECEIVED" and p.kind=="commodity" and key==nil then
            if not api.HasSearchResults or not api.HasSearchResults(Q.Key({itemID=p.arg})) then return end
            key=p.arg
        end
        local rows,complete,rawCount,extra={},false,0,nil
        if p.kind=="browse" and (event=="AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event=="AUCTION_HOUSE_BROWSE_RESULTS_ADDED") then
            local native=api.GetBrowseResults() or {};rawCount=#native
            if p.more and p.prior and rawCount<p.prior then
                Q.lastError="The game no longer holds this search; search again";Q.browseSerial=Q.browseSerial+1
                Q.End("search interrupted");return
            end
            local seen,rejected,duplicates={},0,0
            for i,x in ipairs(native) do
                if i>Q.BROWSE_MAX then break end
                local k=Q.Key(x.itemKey)
                if k then
                    local id=k.itemID..":"..k.itemLevel..":"..k.itemSuffix..":"..k.battlePetSpeciesID
                    if seen[id] then duplicates=duplicates+1
                    else
                        seen[id]=true
                        rows[#rows+1]={itemKey=k,item=k.itemID,qty=W.Int(x.totalQuantity,1,W.MAX_ID),unit=Amount(x.minPrice),actionable=false}
                    end
                else rejected=rejected+1 end
            end
            local full=api.HasFullBrowseResults()==true
            local limited=rawCount>Q.BROWSE_MAX
            complete=full and not limited and rejected==0
            extra={nativeFull=full,limited=limited,rejected=rejected,duplicates=duplicates,browseSerial=p.browseSerial}
        elseif p.kind=="owned" and event=="OWNED_AUCTIONS_UPDATED" then
            local native=api.GetOwnedAuctions();rawCount=#(native or {})
            for i,x in ipairs(native or {}) do if i>Q.MAX then break end
                local r=Q.Listing(x);if r then rows[#rows+1]=r end
            end
            complete=type(api.HasFullOwnedAuctionResults)=="function" and
                api.HasFullOwnedAuctionResults() and #native<=Q.MAX and #rows==#native or false
            -- posting provenance follows its own auctions by native id only (LedgerCost.lua); it never changes this read
            if R.LedgerCost and R.LedgerCost.Owned then pcall(R.LedgerCost.Owned,rows,complete) end
        elseif p.kind=="item" and (event=="ITEM_SEARCH_RESULTS_UPDATED" or event=="ITEM_SEARCH_RESULTS_ADDED") and Same(p.arg,key) then
            local count=api.GetNumItemSearchResults(p.arg);rawCount=count
            for i=1,math.min(count,Q.MAX) do
                local r=Q.Listing(api.GetItemSearchResultInfo(p.arg,i),"item")
                if r and Same(r.itemKey,p.arg) then rows[#rows+1]=r end
            end
            complete=api.HasFullItemSearchResults(p.arg) and count<=Q.MAX and #rows==count
        elseif p.kind=="commodity" and (event=="COMMODITY_SEARCH_RESULTS_UPDATED" or event=="COMMODITY_SEARCH_RESULTS_ADDED" or event=="COMMODITY_SEARCH_RESULTS_RECEIVED") and key==p.arg then
            local count=api.GetNumCommoditySearchResults(p.arg);rawCount=count
            for i=1,math.min(count,Q.MAX) do
                local r=Q.Listing(api.GetCommoditySearchResultInfo(p.arg,i),true,p.arg)
                if r and r.item==p.arg then r.commodity=true;rows[#rows+1]=r end
            end
            complete=api.HasFullCommoditySearchResults(p.arg) and count<=Q.MAX and #rows==count
        else return end
        Finish(#rows>0 and "results" or "empty",rows,complete,event,rawCount,extra)
    end
    local ok,err=pcall(function() R.Perf.Call("auction.readSnapshot",Read) end)
    if not ok then Q.lastError=tostring(err);Q.Cancel(Q.Integrated() and "data unavailable; response unverified" or "data unavailable") end
end
local events={"AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED","AUCTION_HOUSE_DISABLED","PLAYER_LEAVING_WORLD",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY","AUCTION_HOUSE_BROWSE_RESULTS_UPDATED","AUCTION_HOUSE_BROWSE_RESULTS_ADDED","AUCTION_HOUSE_BROWSE_FAILURE", "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
    "ITEM_SEARCH_RESULTS_UPDATED","ITEM_SEARCH_RESULTS_ADDED","COMMODITY_SEARCH_RESULTS_UPDATED","COMMODITY_SEARCH_RESULTS_ADDED","COMMODITY_SEARCH_RESULTS_RECEIVED","OWNED_AUCTIONS_UPDATED"}
local handlers,listening={},false
function Q.Start()
    if listening or not W.Active() then return end
    listening=true
    for _,event in ipairs(events) do
        local name=event
        handlers[name]=handlers[name] or function(...) Q.Event(name,...) end
        R:On(name,handlers[name])
    end
end
function Q.Stop()
    if listening then
        for _,event in ipairs(events) do R:Off(event,handlers[event]) end
    end
    listening=false;Q.open=false;Q.ambiguous=true
    Q.Cancel("Workshop disabled; reopen auctioneer after enabling")
end
Q.Start()

-- Refused clicks are visible in the integrated panel without flooding chat.
for _,name in ipairs({"Begin","More","Refresh","Search"}) do
    local fn=Q[name]
    Q[name]=function(...)
        local ok,why=fn(...)
        if not ok then Q.lastError=why;if W.AuctionUI then W.AuctionUI.Schedule() end end
        return ok,why
    end
end
