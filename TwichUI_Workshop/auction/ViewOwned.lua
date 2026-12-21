-- Current owned auctions: one bounded table and a selection action dock.
-- Native listing status/precision and explicit transaction reviews remain authoritative.
local R,W=TwichUI,TwichUI.Workshop
local A,UI,Q,AD=W.AuctionUI,(W.AuctionUI.Style or W.UI),W.AuctionReads,W.AdvisorData
local C,QF=R.DesignComponents,R.QuietForged
local ACTIVE,SOLD=0,1
local DONE_SMALL=R.PATH..[[media\guides\status-done-small]]
local function Money(n) return type(n)=="number" and UI.Money(n) or "Unknown" end
local function Sold(row) return row and row.status==SOLD end
local function SaleTotal(row) return Sold(row) and (row.total or row.bid) or nil end
local function PendingAction() return W.AuctionActions.Snapshot().pending>0 end
local function Actionable(p) return not p.visualReview and A.Live() and Q.Available() and Q.Pending()==0 and not PendingAction() end
local function Remaining(row,snapshot)
    if not row or row.status~=ACTIVE or row.seconds==nil or not snapshot or not W.Finite(snapshot.at) then return nil end
    return math.max(0,row.seconds-math.max(0,GetTime()-snapshot.at))
end
local function TimeText(row,snapshot)
    if not row or row.status~=ACTIVE then return "" end
    local seconds=Remaining(row,snapshot)
    if seconds~=nil then
        if seconds<=0 then return Sold(row) and "Delivery due" or "Ending now" end
        if seconds<60 then return "Less than 1m" end
        local minutes=math.ceil(seconds/60)
        if minutes<60 then return minutes.."m" end
        local hours=math.floor(minutes/60)
        return hours.."h"..(minutes%60>0 and (" "..(minutes%60).."m") or "")
    end
    if row and row.band and AuctionHouseUtil and AuctionHouseUtil.GetTimeLeftBandText then
        local text=AuctionHouseUtil.GetTimeLeftBandText(row.band)
        if text and text~="" then return text end
    end
    return "Time unavailable"
end
local function Info(row)
    if row.reviewInfo then return row.reviewInfo end
    local info=AD.Info(row.link or row.item);info.item=row.item
    if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
        local ok,native=pcall(C_AuctionHouse.GetItemKeyInfo,row.itemKey)
        if ok and type(native)=="table" then
            if not info.known then info.name=W.Text(W.Plain(native.itemName),200) or info.name end
            info.icon=info.icon or W.Plain(native.iconFileID)
            info.quality=info.quality or W.Int(W.Plain(native.quality),0,20)
        end
    end
    return info
end
local function ItemTip(owner,row)
    if not row or not GameTooltip then return end
    if row.reviewInfo then return end
    local link=row.link
    if not link and C_AuctionHouse and C_AuctionHouse.GetItemKeySampleLink then
        local ok,value=pcall(C_AuctionHouse.GetItemKeySampleLink,row.itemKey)
        if ok then link=W.Text(W.Plain(value),1000) end
    end
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    if link then GameTooltip:SetHyperlink(link) else GameTooltip:SetItemByID(row.item) end
    GameTooltip:Show()
end
local function UpdateTimes(p)
    for _,line in ipairs(p.list.rows) do
        if line:IsShown() and line.data then
            line.time:SetText(TimeText(line.data,p.snapshot))
            local left=Remaining(line.data,p.snapshot)
            UI.Paint(line.time,left and left<=1800 and not Sold(line.data) and UI.K.bronzeText or UI.K.text)
        end
    end
    local row=p.chosen
    p.time:SetText(row and TimeText(row,p.snapshot) or "")
    local seconds=Remaining(row,p.snapshot)
    p.timeNote:SetText(not row and "" or Sold(row) and "Check your mailbox for payment." or row.status~=ACTIVE and "" or seconds==0 and "Waiting for final status."
        or seconds==nil and "Native time band; no exact expiry supplied." or "")
end
local function RequestRefresh(p)
    if p.visualReview or not p.needsRefresh or not A.Live() or not Q.Available() or Q.Pending()>0 or PendingAction()
        or not C_AuctionHouse.IsThrottledMessageSystemReady() then return end
    p.needsRefresh=false
    local ok,why=Q.Begin("owned")
    if not ok then p.error=why;A.Note(why) else p.error=nil end
end
local function Repost(p)
    if not Actionable(p) or not p.chosen or p.chosen.status~=ACTIVE then return end
    local ok,why=W.AuctionActions.PrepareRepost(p.chosen);A.Note(ok and W.AuctionActions.message or why)
end
local function Cancel(p)
    if not Actionable(p) or not p.chosen or p.chosen.status~=ACTIVE then return end
    local ok,why=W.AuctionActions.RequestCancel(p.chosen);if not ok then A.Note(why) end
end
local Layout
local function Detail(p)
    local chosen
    for _,row in ipairs(p.rows or {}) do if row.auctionID==p.selected then chosen=row;break end end
    if not chosen then chosen=p.rows[1];p.selected=chosen and chosen.auctionID end
    p.chosen=chosen;p.detail:SetShown(chosen~=nil)
    p.cancel:SetShown(chosen~=nil and chosen.status==ACTIVE);p.repost:SetShown(chosen~=nil and chosen.status==ACTIVE)
    p.cancel:SetEnabled(Actionable(p) and chosen~=nil and chosen.status==ACTIVE)
    p.repost:SetEnabled(Actionable(p) and chosen~=nil and chosen.status==ACTIVE)
    p.cancel.text:SetText("Cancel auction…")
    local info=chosen and p.infoByID[chosen.auctionID]
    p.detail.name:SetText(info and info.name or "")
    A.DetailArt(p.detail.pic,info and info.icon,"npc:gavel");UI.ItemQuality(p.detail.name,info and info.quality)
    local sold=Sold(chosen)
    p.detail.kind:SetText(chosen and ((sold and "Sold" or chosen.status==ACTIVE and "Active" or "Status unavailable").." · "..chosen.qty..(chosen.qty==1 and " item" or " items")) or "")
    local economics
    local fees=W.Fees or R.AuctionEconomics
    if chosen and (sold or chosen.status==ACTIVE) and fees and fees.Quote then
        local house
        if p.visualReview then house=p.visualReview.house or {reason="Synthetic review: no auctioneer house supplied."}
        elseif fees.CurrentHouse then house=fees.CurrentHouse() end
        economics=fees.Quote({house=house,gross=chosen.total or chosen.bid,quantity=chosen.qty,listingCount=1})
    end
    economics=economics or {}
    p.commissionLabel:SetText("Sale commission"..(economics.rate and (" ("..math.floor(economics.rate*100+.5).."%)") or ""))
    p.commission:SetText(Money(economics.commission))
    p.netLabel:SetText(chosen and chosen.status~=ACTIVE and not sold and "Net unavailable" or sold and "Net proceeds estimate" or chosen and not chosen.total and chosen.bid and "Net at current bid · estimate" or "Net if sold · estimate")
    p.net:SetText(Money(economics.netIfSold))
    p.economicsNote:SetText(chosen and (chosen.status~=ACTIVE and not sold and "Auction status unavailable. Refresh before taking action." or economics.commission==nil and (economics.reason or "Auction-house fee policy unavailable.")
        or sold and "Sale price reported by the house; actual payment is confirmed by mail."
        or "Deposit refunded on sale; cancellation can forfeit it.") or "")
    p.list:Layout();UpdateTimes(p);Layout(p)
end
local function SortRows(p)
    local key,descending=p.sortKey,p.descending
    local function Value(row)
        if key=="name" then return (p.infoByID[row.auctionID].name or ""):lower()
        elseif key=="qty" then return row.qty
        elseif key=="amount" then return row.total or row.bid
        else return Remaining(row,p.snapshot) end
    end
    table.sort(p.rows,function(a,b)
        local av,bv=Value(a),Value(b)
        if av==bv then return a.auctionID<b.auctionID end
        if av==nil then return false elseif bv==nil then return true end
        if descending then return av>bv end
        return av<bv
    end)
    local bidOnly,hasActive=false,false
    for _,row in ipairs(p.rows) do
        if row.status==ACTIVE then hasActive=true;if not row.total and row.bid then bidOnly=true end end
    end
    p.hasActive=hasActive
    for _,head in ipairs(p.headings) do
        if head.key=="amount" then head.text:SetText(p.filter=="sold" and "Sale total" or bidOnly and "Buyout / bid" or "Total buyout") end
        if head.arrow then head.arrow:SetState(head.key==key,not descending) end
    end
end
local function Render(p)
    if not p.listening then
        for _,event in ipairs({"OWNED_AUCTIONS_UPDATED","AUCTION_CANCELED","AUCTION_HOUSE_NEW_BID_RECEIVED",
            "AUCTION_HOUSE_CLOSED","AUCTION_HOUSE_DISABLED","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT",
            "ITEM_KEY_ITEM_INFO_RECEIVED","AUCTION_HOUSE_THROTTLED_SYSTEM_READY"}) do p:RegisterEvent(event) end
        p.listening=true;p.eventCount=9;p.needsRefresh=A.Live()
        if A.Live() then
            -- Native time labels have minute/band precision. No per-row ticker.
            p.clock=C_Timer.NewTicker(30,function()
                if not p:IsShown() or not A.IsShown() or A.Mode()~="owned" then return end
                UpdateTimes(p)
                if p.filter=="soon" then A.Schedule() end
            end)
        end
    end
    RequestRefresh(p)
    local fixture=R.TestLab and A.Context()=="preview" and p.visualReview
    local snapshot=fixture and {rows=fixture.rows or {},complete=fixture.complete~=false,at=fixture.at or GetTime(),epoch=Q.epoch} or Q.snapshot
    if fixture or snapshot and snapshot.kind=="owned" and snapshot.epoch==Q.epoch and Q.Available() then p.snapshot=snapshot end
    snapshot=p.snapshot
    if not fixture and snapshot and (snapshot.epoch~=Q.epoch or not Q.Available()) then snapshot=nil;p.snapshot=nil end
    local view=A.Capture(p.list,function(row) return row.auctionID end)
    p.rows={};p.infoByID={};p.known={};p.complete=snapshot and snapshot.complete==true
    local active,sold,saleTotal,missing,total,posted,unpriced=0,0,0,0,0,0,0
    local query=(p.query or ""):lower()
    if snapshot then
        local seen={}
        for _,row in ipairs(snapshot.rows) do
            if not seen[row.auctionID] then
                seen[row.auctionID]=true;total=total+1;p.known[row.item]=true
                if row.status==ACTIVE then
                    active=active+1;local value=row.total or row.bid
                    if value then posted=posted+value else unpriced=unpriced+1 end
                end
                if Sold(row) then sold=sold+1;local amount=SaleTotal(row);if amount then saleTotal=saleTotal+amount else missing=missing+1 end end
                local seconds=Remaining(row,snapshot)
                local matches=p.filter=="all" or p.filter=="active" and row.status==ACTIVE or p.filter=="sold" and Sold(row)
                    or p.filter=="soon" and row.status==ACTIVE and seconds and seconds<=3600
                if matches then
                    local info=Info(row)
                    if query=="" or (info.name or ""):lower():find(query,1,true) then
                        p.rows[#p.rows+1]=row;p.infoByID[row.auctionID]=info
                    end
                end
            end
        end
    end
    local partial=snapshot and not p.complete
    p.postedValue:SetText(snapshot and (((partial or unpriced>0) and "≥ " or "")..Money(posted)) or "—")
    p.activeValue:SetText(snapshot and ((partial and "≥ " or "")..active) or "—")
    p.soldValue:SetText(snapshot and ((partial and "≥ " or "")..sold) or "—")
    p.incomingValue:SetText(snapshot and (((partial or missing>0) and "≥ " or "")..Money(saleTotal)) or "—")
    p.soldSummary:SetShown(snapshot~=nil and sold>0)
    for key,button in pairs(p.statusButtons) do button:SetOn(p.filter==key) end
    p.statusButtons.active.text:SetText("Active"..(snapshot and (" ("..active..")") or ""))
    p.statusButtons.sold.text:SetText("Sold"..(snapshot and (" ("..sold..")") or ""))
    local empty=not A.Live() and "Visit an auctioneer to see your auctions." or
        (Q.Pending()>0 or p.needsRefresh) and "Loading your auctions…" or p.error or Q.lastError or "Your auctions are unavailable. Try Refresh listings."
    if snapshot then empty=total>0 and "No auctions match this filter." or p.complete and "You have no active auctions or pending sales." or "No auctions returned yet." end
    SortRows(p);p.list:SetData(p.rows,empty,Q.Pending()>0 and "loading")
    local loading=not fixture and Q.Pending()>0 and #p.rows==0
    p.emptyState:SetState(#p.rows==0 and not loading and "empty" or "ready",total>0 and "No matching auctions" or "Your auctions",empty)
    p.emptyArt:SetShown(#p.rows==0 and not loading)
    if #p.rows==0 and not loading then p.list.empty:Hide() end
    for _,head in ipairs(p.headings) do head:SetShown(#p.rows>0 and (head.key~="time" or p.hasActive)) end
    p.refresh:SetEnabled(not fixture and A.Live() and Q.Available() and Q.Pending()==0 and not PendingAction())
    p.refresh.text:SetText(Q.Pending()>0 and "Refreshing…" or "Refresh")
    p.status:SetText(snapshot and #p.rows>0 and (#p.rows..(#p.rows==1 and " auction" or " auctions")..(partial and " · partial results" or "")..
        " · Updated "..UI.Ago(time()-math.max(0,GetTime()-snapshot.at))..(fixture and " · synthetic review" or "")) or "")
    Detail(p);A.Restore(p.list,view,function(row) return row.auctionID end)
end
local function OpenMenu(p,row)
    if not row.data then return false end
    p.selected=row.data.auctionID;Detail(p)
    if row.data.status~=ACTIVE or not C or not QF then return false end
    if not row.menu then
        row.menuEntries={{label="Prepare repost",action=function() Repost(p) end},
            {label="Cancel auction…",destructive=true,action=function() Cancel(p) end}}
        row.menu=C.ContextMenu(QF.Context(p),row.more,230,row.menuEntries)
    end
    for _,entry in ipairs(row.menuEntries) do entry.disabled=not (Actionable(p) and row.data.status==ACTIVE) end
    row.menu:OpenMenu();return true
end
Layout=function(p)
    if not p.list or not p.detail then return end
    local width=p:GetWidth();local compact=width>0 and width<980
    local dockH=compact and 176 or 112
    p.detail:SetHeight(dockH)
    p.card:ClearAllPoints();p.card:SetPoint("TOPLEFT",0,-118);p.card:SetPoint("BOTTOMRIGHT",0,p.chosen and dockH+10 or 0)
    local dock=p.detail
    dock.name:ClearAllPoints();dock.name:SetPoint("TOPLEFT",64,-14);dock.name:SetPoint("RIGHT",compact and -20 or -math.max(680,width*.66),0)
    dock.kind:ClearAllPoints();dock.kind:SetPoint("TOPLEFT",64,-42)
    p.time:ClearAllPoints();p.time:SetPoint("TOPLEFT",64,-66)
    p.timeNote:ClearAllPoints();p.timeNote:SetPoint("LEFT",p.time,"RIGHT",8,0);p.timeNote:SetPoint("RIGHT",dock,"RIGHT",compact and -20 or -math.max(680,width*.66),0)
    local x=compact and 14 or math.max(280,width*.35)
    local y=compact and -86 or -18
    p.commissionLabel:ClearAllPoints();p.commissionLabel:SetPoint("TOPLEFT",x,y)
    p.commission:ClearAllPoints();p.commission:SetPoint("TOPLEFT",x+182,y)
    p.netLabel:ClearAllPoints();p.netLabel:SetPoint("TOPLEFT",x,y-24)
    p.net:ClearAllPoints();p.net:SetPoint("TOPLEFT",x+182,y-24)
    p.economicsNote:ClearAllPoints();p.economicsNote:SetPoint("TOPLEFT",x,y-48);p.economicsNote:SetWidth(math.max(220,width-x-354));p.economicsNote:SetHeight(32)
    p.repost:ClearAllPoints();p.repost:SetPoint("BOTTOMRIGHT",-180,compact and 20 or 38)
    p.cancel:ClearAllPoints();p.cancel:SetPoint("BOTTOMRIGHT",-12,compact and 20 or 38)
    local qtyRight,amountRight,timeRight=compact and 344 or 420,compact and 190 or 240,compact and 100 or 110
    p.columnRight={name=compact and 420 or 500,qty=qtyRight,amount=amountRight,time=timeRight}
    for _,head in ipairs(p.headings) do
        head:ClearAllPoints()
        if head.key=="name" then head:SetPoint("TOPLEFT",14,-8);head:SetPoint("RIGHT",-p.columnRight.name,0)
        else
            head:SetWidth(head.key=="amount" and (compact and 132 or 160) or head.key=="time" and (compact and 84 or 108) or 70)
            head:SetPoint("TOPRIGHT",-p.columnRight[head.key],-8)
        end
    end
    if p.list then p.list:Layout() end
    local searchWidth=math.max(140,width-688)
    p.search:SetWidth(math.min(390,searchWidth))
end
local function Build(p)
    p.filter="all";p.query="";p.sortKey="time";p.descending=false;p.requested={};p.rows={};p.infoByID={};p.statusButtons={};p.headings={}
    p.heading=A.Text(p,"My Auctions",24,0,-2,-20,UI.K.bronzeText,"serif");p.heading:SetHeight(32)
    local summary=CreateFrame("Frame",nil,p);summary:SetPoint("TOPLEFT",0,-36);summary:SetPoint("TOPRIGHT",0,-36);summary:SetHeight(26)
    p.summary=summary
    local label=UI.Text(summary,13,UI.K.textDim);label:SetText("Posted value");label:SetPoint("LEFT",0,0)
    p.postedValue=UI.Text(summary,14,UI.K.text);p.postedValue:SetPoint("LEFT",label,"RIGHT",8,0)
    p.soldSummary=CreateFrame("Frame",nil,summary);p.soldSummary:SetPoint("LEFT",p.postedValue,"RIGHT",26,0);p.soldSummary:SetSize(400,26)
    local soldLabel=UI.Text(p.soldSummary,13,UI.K.textDim);soldLabel:SetText("Sold value · before fees");soldLabel:SetPoint("LEFT")
    p.incomingValue=UI.Text(p.soldSummary,14,UI.K.text);p.incomingValue:SetPoint("LEFT",soldLabel,"RIGHT",8,0)
    -- Counts remain available for state evidence without disconnected metric cards.
    p.activeValue=UI.Text(summary,13,UI.K.text);p.activeValue:Hide();p.soldValue=UI.Text(summary,13,UI.K.text);p.soldValue:Hide()
    UI.Tip(p.soldSummary,"Sold value before fees","Native listed sale amounts, before commission. Actual mail proceeds and deposit reimbursement can differ.")
    for i,entry in ipairs({{"active","Active"},{"sold","Sold"},{"all","All"}}) do
        local key=entry[1]
        local button=UI.Segment(p,entry[2],108,function() p.filter=key;p.list:ScrollTop();Render(p) end)
        button:SetHeight(32);button:SetPoint("TOPLEFT",(i-1)*112,-76);p.statusButtons[key]=button
    end
    p.filters=A.Dropdown(p,148,function() return {{"all","Other filters"},{"soon","Ending soon"}} end,
        function() return p.filter=="soon" and "soon" or "all" end,function(value) p.filter=value;p.list:ScrollTop();Render(p) end)
    p.filters:SetPoint("TOPLEFT",342,-76)
    UI.Tip(p.filters,"Ending soon","Filters auctions with a native precise time remaining of at most one hour. Coarse time bands do not become invented countdowns.")
    p.search=UI.Search(p,300,32,"Find an auction…");p.search:SetPoint("TOPLEFT",500,-76)
    p.search:SetScript("OnEnterPressed",function(self) self:ClearFocus();p.query=W.Text(self:GetText(),200) or "";p.list:ScrollTop();Render(p) end)
    p.search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    p.refresh=UI.Button(p,"Refresh",116,"secondary",function() p.needsRefresh=true;Render(p) end,32);p.refresh:SetPoint("TOPRIGHT",0,-76)
    p.card=A.Card(p,"My Auctions",100);p.card.heading:Hide();p.card:SetPoint("TOPLEFT",0,-118);p.card:SetPoint("BOTTOMRIGHT",0,0)
    if UI.HeaderBand then UI.HeaderBand(p.card,4,31) end
    for _,entry in ipairs({{"name","Item",0},{"qty","Qty",70},{"amount","Total buyout",160},{"time","Time left",132}}) do
        local head=CreateFrame("Button",nil,p.card);head:SetSize(entry[3],26);head.key=entry[1]
        head.text=UI.Head(head,entry[2],entry[3],head.key=="name" and "LEFT" or "RIGHT");head.text:SetPoint("LEFT");head.text:SetPoint("RIGHT")
        if C and QF then head.arrow=C.SortIndicator(QF.Context(p),head,head.text,head.key~="name");C.HeaderFeedback(QF.Context(p),head) end
        head:SetScript("OnClick",function()
            if p.sortKey==head.key then p.descending=not p.descending else p.sortKey=head.key;p.descending=false end
            p.list:ScrollTop();Render(p)
        end)
        p.headings[#p.headings+1]=head
    end
    p.columnRight={name=500,qty=420,amount=240,time=110}
    p.list=UI.List(p.card,QF and R.DesignTokens.geometry.tableRowHeight or 48,function(parent)
        local row=CreateFrame("Button",nil,parent);UI.Hover(row)
        row.pic=UI.ItemIcon(row,QF and R.DesignTokens.geometry.tableIconSize or 34);row.pic:SetPoint("LEFT",6,0)
        row.sold=row.pic:CreateTexture(nil,"OVERLAY");row.sold:SetTexture(DONE_SMALL);row.sold:SetSize(16,16);row.sold:SetPoint("BOTTOMRIGHT",3,-2)
        row.name=UI.Text(row,14,UI.K.text);row.name:SetPoint("LEFT",50,0);row.name:SetWordWrap(false)
        row.sub=UI.Text(row,11,UI.K.textDim);row.sub:SetPoint("LEFT",50,-12)
        local function Number(width)
            local text=UI.Text(row,13,UI.K.text);text:SetWidth(width);text:SetJustifyH("RIGHT");return text
        end
        row.qty=Number(70);row.amount=Number(160);row.time=Number(132)
        row.more=UI.Button(row,"Actions",72,"secondary",function() OpenMenu(p,row) end,26);row.more:SetPoint("RIGHT",-6,0);row:Follow(row.more)
        row.fill=function(self,data)
            if self.data~=data and self.menu then self.menu:CloseMenu() end
            self.data=data
            local info=p.infoByID[data.auctionID] or Info(data)
            self.name:SetText(info.name);UI.ItemQuality(self.name,info.quality);self.pic.tex:SetTexture(info.icon or UI.ICON_BLANK)
            self.sold:SetShown(Sold(data));self.more:SetShown(data.status==ACTIVE)
            self.qty:SetText(tostring(data.qty));self.amount:SetText(Money(data.total or data.bid))
            self.time:SetText(TimeText(data,p.snapshot))
            self.sub:SetText(Sold(data) and "Sold · sale total" or data.status==ACTIVE and (not data.total and (data.bid and "Bid only" or "No buyout") or "") or "Status unavailable")
            self.sub:SetShown(self.sub:GetText()~="")
            self.name:ClearAllPoints();self.name:SetPoint("LEFT",50,self.sub:IsShown() and 6 or 0);self.name:SetPoint("RIGHT",-p.columnRight.name+24,0)
            self.amount:SetWidth(p:GetWidth()>0 and p:GetWidth()<980 and 132 or 160)
            self.time:SetWidth(p:GetWidth()>0 and p:GetWidth()<980 and 84 or 108)
            for _,key in ipairs({"qty","amount","time"}) do self[key]:ClearAllPoints();self[key]:SetPoint("RIGHT",-p.columnRight[key]+24,0) end
            self:SetSelected(data.auctionID==p.selected)
            if not info.known and not data.reviewInfo and not p.requested[data.item] then p.requested[data.item]=true;AD.Request(data.item,true) end
        end
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(self,button)
            if not self.data then return end
            if button=="RightButton" then OpenMenu(p,self)
            else p.selected=self.data.auctionID;if not self.data.reviewInfo then AD.Request(self.data.item) end;Detail(p) end
        end)
        row.TipEnter=function(self) ItemTip(self,self.data) end;row.TipLeave=function(self) R.Interact.HideTip(self) end
        return row
    end,400,false)
    p.list.box:SetPoint("TOPLEFT",4,-36);p.list.box:SetPoint("BOTTOMRIGHT",-4,38)
    p.status=UI.Text(p.card,12,UI.K.textDim);p.status:SetPoint("BOTTOMLEFT",12,12);p.status:SetPoint("RIGHT",-12,0)
    p.emptyState=C.DataState(QF.Context(p),p.list.box)
    p.emptyArt=UI.ItemIcon(p.emptyState,32);p.emptyArt:SetPoint("TOP",0,-4);A.DetailArt(p.emptyArt,nil,"npc:gavel")
    p.detail=CreateFrame("Frame",nil,p);UI.Panel(p.detail,"espresso");p.detail:SetPoint("BOTTOMLEFT");p.detail:SetPoint("BOTTOMRIGHT");p.detail:SetHeight(112);p.detail:Hide()
    local d=p.detail
    d.pic=UI.ItemIcon(d,44);d.pic:SetPoint("TOPLEFT",10,-15)
    d.name=UI.Text(d,21,UI.K.bronzeText,"serif");d.name:SetHeight(26);d.name:SetWordWrap(false)
    d.kind=UI.Text(d,13,UI.K.textDim)
    p.time=UI.Text(d,13,UI.K.textDim);p.timeNote=UI.Text(d,11,UI.K.textDim);p.timeNote:SetWordWrap(false)
    p.commissionLabel=UI.Text(d,13,UI.K.textDim);p.commission=UI.Text(d,13,UI.K.text)
    p.netLabel=UI.Text(d,13,UI.K.textDim);p.net=UI.Text(d,13,UI.K.text)
    p.economicsNote=UI.Text(d,11,UI.K.textDim);p.economicsNote:SetWordWrap(true)
    p.repost=UI.Button(d,"Prepare repost",156,"secondary",function() Repost(p) end,32)
    p.cancel=UI.Button(d,"Cancel auction…",156,"danger",function() Cancel(p) end,32)
    p.repost:SetEnabled(false);p.cancel:SetEnabled(false)
    UI.Tip(p.repost,"Prepare repost","Prepare a later posting. Cancel separately and collect the returned item, then review a new posting under Sell. This action never cancels or posts.")
    d:EnableMouse(true);d:SetScript("OnEnter",function(self) ItemTip(self,p.chosen) end);d:SetScript("OnLeave",function(self) R.Interact.HideTip(self) end)
    d:HookScript("OnHide",function(self) R.Interact.HideTip(self) end)
    p:HookScript("OnSizeChanged",function() Layout(p) end)
    p:SetScript("OnEvent",function(_,event,itemID)
        if event=="AUCTION_CANCELED" or event=="AUCTION_HOUSE_NEW_BID_RECEIVED" then p.needsRefresh=true end
        if event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" or event=="ITEM_KEY_ITEM_INFO_RECEIVED" then
            local value=W.Plain(itemID);local id=W.Int(type(value)=="table" and W.Plain(value.itemID) or value,1,W.MAX_ID)
            if not id or not p.known or not p.known[id] then return end
        end
        A.Schedule()
    end)
    function p:ReviewDetails()
        local menus=0;for _,row in ipairs(self.list.rows) do if row.menu and row.menu:IsMenuOpen() then menus=menus+1 end end
        return {rows=#self.rows,populated=self.list:RowCount(),selected=self.selected or 0,dock=self.detail:IsShown(),
            fixture=self.visualReview~=nil,filter=self.filter,sort=self.sortKey,descending=self.descending,
            clock=self.clock~=nil,listeners=self.listening and self.eventCount or 0,menus=menus}
    end
    Layout(p)
end
A.Register("owned",{Build=Build,Render=Render,Release=function(p)
    if p.clock then p.clock:Cancel();p.clock=nil end
    Q.Cancel("page hidden");p:UnregisterAllEvents();p.listening=false;p.needsRefresh=false
    for _,row in ipairs(p.list.rows) do if row.menu then row.menu:CloseMenu() end;row.data=nil end
    p.rows,p.chosen,p.selected,p.snapshot,p.known,p.visualReview=nil,nil,nil,nil,nil,nil
    p.requested={};p.infoByID={};p.list:SetData({});p.detail:Hide();p.emptyState:Hide()
end})
