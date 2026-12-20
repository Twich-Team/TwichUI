-- Posting drafts and explicit reviews. Price edits never submit an auction.
local W=TwichUI.Workshop
local A,UI,D,AD=W.AuctionUI,(W.AuctionUI.Style or W.UI),W.AuctionSellData,W.AdvisorData
local function Money(n) return n~=nil and UI.Money(n) or "Unknown" end
local Detail,Refresh,Find
local function Review(p) return TwichUI.TestLab and A.Context()=="preview" and p.visualReview end
local function StockWatch() W.Strategy.Bump();A.Schedule() end
local function Fields(p)
    return table.concat({p.money.gold:GetText(),p.money.silver:GetText(),p.money.copper:GetText()},":")
end
local function SetPrice(p,n,origin)
    p.autoPrice=nil
    p.settingDraft=true;p.filledPrice=n;p.priceOrigin=origin;p.money:SetCopper(n);p.filledFields=Fields(p);p.settingDraft=false
    Detail(p)
end
local function Copy(p,tier)
    if Review(p) then return end
    local amount,rounded=D.Copy(p.competition,tier,p.chosen)
    if not amount then A.Note("That price is unavailable or its item/market context changed. Refresh listings.");return end
    p.matched=tier.key
    SetPrice(p,amount,p.competition.source=="live" and (rounded and "Current listing · rounded to silver" or "Current comparable listing") or "Historical observed price · estimate")
end

-- Price edits recompute arithmetic immediately. They do not rebuild the price
-- evidence, chart or the virtual table; native data events invalidate that cache.
local function Market(p,row)
    local snapshot=W.AuctionReads.snapshot
    if not p.evidenceDirty and p.evidenceRow==row and p.evidenceRequest==p.request and p.evidenceSnapshot==snapshot then
        if p.evidenceMatched~=p.matched then p.evidenceMatched=p.matched;p.competitionList:Layout() end
        return
    end
    p.evidenceDirty,p.evidenceRow,p.evidenceRequest,p.evidenceSnapshot=false,row,p.request,snapshot
    p.evidenceMatched=p.matched
    local review=Review(p)
    local ctx=review and review.competition or D.Competition(row,p.request or {})
    p.competition=ctx
    if review and review.suggestion then
        p.suggestion,p.recommendation,p.facts=review.suggestion,review.recommendation,nil
    else p.suggestion,p.recommendation,p.facts=D.Guidance(row,ctx) end
    local live=ctx.source=="live"
    local lowest
    for _,r in ipairs(ctx.rows) do if r.copy and (not lowest or r.unit<lowest.unit) then lowest=r end end
    p.lowestTier=lowest
    p.currentLabel:SetText(live and "Lowest comparable / item" or "Lowest observed / item")
    p.currentPrice:SetText(lowest and Money(lowest.unit) or "No comparable price")
    p.quoteState:SetText(review and "Synthetic market evidence · visual review" or live and ((ctx.complete and "Current listings" or "Partial current results").." · "..UI.Ago(time()-math.max(0,GetTime()-(ctx.at or GetTime()))))
        or "Historical evidence · current availability unknown")
    p.qtyHead:SetText(live and "Available" or "Seen quantity*")
    p.competitionNote:SetText(live and "Select a listing to use its unit price. Availability is not a stack." or "*Historical price tiers, not purchasable stacks.")
    local empty="No comparable observations for this item."
    if p.request and W.AuctionReads.Pending()>0 then empty="Loading comparable listings…"
    elseif live then empty=ctx.returned==0 and "No current listings returned." or "No comparable buyout prices returned."
    elseif row.keyComparable==false then empty="Exact comparable identity is unavailable."
    elseif p.request then empty="Current listings unavailable. Use Refresh to retry." end
    p.competitionList:SetData(ctx.rows,empty,p.request and W.AuctionReads.Pending()>0 and "loading")
    local suggestion=p.suggestion
    p.match:SetEnabled(not review and suggestion~=nil and suggestion.state=="ok" and D.Current(ctx,row))
    local distinct=lowest and (not suggestion or suggestion.state~="ok" or suggestion.price~=lowest.unit)
    p.lowest:SetShown(distinct==true);p.lowest:SetEnabled(not review and lowest~=nil and D.Current(ctx,row))
    p.lowest.text:SetText(live and "Use lowest listing" or "Use lowest observed")
    if p.lowest.PreferredWidth then
        p.lowest:SetWidth(p.lowest:PreferredWidth()+2)
        p.find:SetWidth(p.find:PreferredWidth()+2)
    end
    local types=Enum and Enum.ItemCommodityStatus
    p.find:SetEnabled(row.itemKey~=nil and row.keyComparable~=false and W.AuctionReads.Available() and types~=nil and (row.mode==types.Item or W.AuctionReads.Integrated() and row.mode==types.Commodity) and W.AuctionReads.Pending()==0)
    local rec=p.recommendation or {}
    p.advisorTitle:SetText(rec.text or "Price guidance unavailable")
    p.advisorNote:SetText((rec.reasons or {})[1] or rec.evidenceText or "")
    local art={auction="gavel",vendor="coins",craft="hammer",disenchant="inscribed-stone",watch="balance-scales",unknown="sealed-scroll"}
    UI.Art(p.advisorArt,"npc:"..(art[rec.action] or "sealed-scroll"),32)
    p.advisorBanner:SetShown(rec.text~=nil and rec.text~="")
    p.guidanceTip=table.concat(rec.reasons or {},"\n")..(suggestion and suggestion.caution and ("\n"..suggestion.caution) or "")
    p.advice:SetText(suggestion and suggestion.state=="ok" and ("Suggested: "..Money(suggestion.price)..(suggestion.source=="live" and " · current comparable" or " · historical estimate")) or "Enter your unit price or refresh current listings.")
end

local function StopHistory(p)
    p.historySerial=(p.historySerial or 0)+1
    if p.historyTimer then p.historyTimer:Cancel();p.historyTimer=nil end
end
local function History(p,row)
    local review=Review(p)
    local market=not review and W.Market.Source().market
    local identity=tostring(row.identity or row.key)..":"..tostring(market and market.key)
    if p.historyIdentity~=identity then
        StopHistory(p);p.historyIdentity=identity;p.historyPolls=0;p.historyKey=nil
    end
    if p.historyTimer then return end
    local chart=review and review.history or A.Browse.HistoryFor(row.item,row.variant,market,(p.historyPolls or 0)>=60,{identity=row})
    local signature=chart.key or chart.state..":"..tostring(chart.text)
    if signature~=p.historyKey then
        p.historyKey=signature
        p.chart:SetShown(chart.state=="chart")
        p.chart:Set(chart.series,UI.Money,chart.key)
        p.historySpinner:SetShown(chart.state=="loading")
        p.history:SetText(chart.state=="chart" and (review and "Sample market history · 14 days" or "Historical lowest observed price · 14 days") or chart.state=="loading" and "Loading price history…" or "Price history unavailable.")
    end
    if chart.state=="loading" and C_Timer and C_Timer.NewTimer then
        p.historyPolls=(p.historyPolls or 0)+1
        local serial=p.historySerial
        p.historyTimer=C_Timer.NewTimer(.25,function()
            if serial~=p.historySerial then return end
            p.historyTimer=nil
            if p.historyIdentity==identity and p:IsShown() and A.Mode()=="sell" then p.evidenceDirty=true;Detail(p) end
        end)
    end
end

Detail=function(p)
    if not p.controlsReady or p.releasing or not p:IsShown() or not A.IsShown() or A.Mode()~="sell" then return end
    local row
    for _,r in ipairs(p.rows or {}) do if r.key==p.selected then row=r;break end end
    local review=Review(p)
    if review then row=not review.empty and (review.row or row) or nil end
    p.chosen=row
    p.formCard:SetShown(row~=nil);p.marketCard:SetShown(row~=nil);p.emptyState:SetShown(row==nil)
    local identity=row and (row.identity or row.key)
    if row and identity~=p.revealedIdentity then
        p.revealedIdentity=identity
        TwichUI.DesignComponents.BindReveal(TwichUI.QuietForged.Context(p),p.formCard)()
    elseif not row then p.revealedIdentity=nil end
    p.detail.name:SetText(row and row.info.name or "")
    UI.ItemQuality(p.detail.name,row and row.info.quality)
    A.DetailArt(p.detail.pic,row and row.info.icon,"npc:leather-backpack")
    p.detail.kind:SetText(row and (tostring(D.Max(row)).." available · "..(row.reserved or 0).." reserved"..(row.variant and " · exact variant" or "")) or "")
    local price,why=p.money:GetCopper()
    local draft=D.Draft(row,tonumber(p.quantity:GetText()),price,p.durationIndex or 1)
    if review and review.economics and draft.gross==review.economics.gross then
        local econ=review.economics
        draft.economics=econ;draft.fees=econ.commission;draft.net=econ.netIfSold;draft.depositEstimate=econ.depositDue
    end
    p.draft=draft
    p.post:SetEnabled(not review and A.Live() and draft.valid);p.post.text:SetText("Review posting")
    p.max:SetEnabled(D.Max(row)>0)
    if not row then
        p.competition,p.suggestion,p.recommendation,p.facts,p.referenceFacts=nil,nil,nil,nil,nil
        StopHistory(p);p.historyIdentity=nil;p.historyKey=nil;p.historySpinner:Hide()
        p.evidenceRow=nil;p.competitionList:SetData({});p.chart:Set(nil,UI.Money)
        return
    end
    local reason=row and D.Max(row)>0 and not price and why or draft.reason
    if row.pending then reason=p.planState=="planning" and "Checking crafting reservations…" or "Crafting requirements are incomplete. Update queued recipes in Workshop."
    elseif not A.Live() and draft.valid then reason="Preview only. Visit an auctioneer to review a posting." end
    if review then reason="Visual review fixture · no posting or native quote request." end
    p.validation:SetText(reason or "")
    p.grossValue:SetText(Money(draft.gross));p.depositValue:SetText(Money(draft.deposit or draft.depositEstimate))
    p.depositLabel:SetText(draft.deposit==nil and draft.depositEstimate and "Deposit upfront (est.)" or "Refundable deposit")
    p.feesValue:SetText(Money(draft.fees));p.netValue:SetText(Money(draft.net))
    local econ=draft.economics or {}
    local estimated=econ.commissionSource~="native-quote"
    p.feesLabel:SetText(econ.rate and ("Commission ("..string.format("%g",econ.rate*100)..(estimated and "% est.)" or "%)")) or "Sale commission")
    p.summaryNote:SetText(draft.net and ("Net if sold excludes the refundable deposit."..(estimated and " Commission is an estimate." or ""))
        or econ.reason or (draft.gross and "Auction house fee policy is unavailable in this preview." or "Enter a unit price to calculate proceeds."))
    p.origin:SetText(p.priceOrigin or "Your unit price")
    local vendor=row.info.sell
    local warning,near
    if price and vendor and vendor>0 then
        if price<=vendor then warning="At or below vendor value: "..Money(vendor).." per item."
        elseif price-vendor<=math.floor(vendor/10) then warning="Within 10% of vendor value: "..Money(vendor).." per item.";near=true end
    end
    p.vendorIcon:SetShown(warning~=nil)
    p.vendorText:SetText(warning or (vendor and vendor>0 and "Vendor value: "..Money(vendor).." per item." or vendor==0 and "No vendor value." or "Vendor value unavailable."))
    UI.Paint(p.vendorText,warning and (near and UI.K.bronzeText or UI.K.danger.text) or UI.K.textDim)
    Market(p,row)
    History(p,row)
    local suggestion=p.suggestion
    if not review and p.autoFillIdentity and p.autoFillIdentity==row.identity and suggestion and suggestion.state=="ok" and suggestion.price and D.Current(p.competition,row) then
        p.autoFillIdentity=nil
        SetPrice(p,suggestion.price,suggestion.source=="live" and "Current comparable listing" or "Historical observed price · estimate")
    end
    if review then p.find:SetEnabled(false);p.match:SetEnabled(false);p.lowest:SetEnabled(false) end
end
local function Reset(p)
    Detail(p)
    local s=p.suggestion
    SetPrice(p,s and s.state=="ok" and s.price or nil,s and s.state=="ok" and (s.source=="live" and "Current comparable listing" or "Historical observed price · estimate") or nil)
end
Refresh=function(p)
    local view=A.Capture(p.list,function(r) return r.key end)
    local old=p.chosen
    local review=Review(p)
    p.inventoryCard.heading:SetText(review and "Bag inventory · sample" or "Bag inventory")
    if review and review.rows then
        p.rows,p.error,p.selected=review.rows,nil,review.row and review.row.key
    else p.rows,p.error=D.Bags(p.search:GetText()) end
    p.evidenceDirty=true
    if p.advisorOnly and not review then
        local filtered={}
        for _,r in ipairs(p.rows) do
            local _,rec=D.Guidance(r,D.Competition(r,r.key==p.selected and p.request or {}))
            if rec and rec.action=="auction" then filtered[#filtered+1]=r end
        end
        p.rows=filtered
    end
    local current
    for _,r in ipairs(p.rows) do if r.key==p.selected then current=r;break end end
    if not review and old and (not current or current.identity~=old.identity or current.qty~=old.qty or current.locked~=old.locked or current.bound~=old.bound) then
        if p.request and W.AuctionReads.serial==p.request.intent then W.AuctionReads.Cancel("bag draft changed") end
        p.selected,p.chosen,p.request,p.matched=nil,nil,nil,nil
        SetPrice(p,nil,nil);p.quantity:SetText("1")
    end
    p.list:SetData(p.rows,p.error or (p.advisorOnly and "No items currently recommended for auctioning." or "No matching bag items."))
    A.Restore(p.list,view,function(r) return r.key end)
    Detail(p)
end
Find=function(p)
    if Review(p) then return end
    -- Reading competition is safe while crafting reservations are being resolved.
    -- Quantity and posting stay guarded by D.Max/D.Draft and the action review.
    if not p.chosen then return end
    local request,why=D.Search(p.chosen)
    if request then
        p.request,p.autoPrice,p.matched=request,nil,nil
        if not p.money:GetCopper() then p.priceOrigin="Choose a price after current listings arrive" end
        Detail(p);A.Schedule()
    else p.autoPrice=nil;A.Note(why) end
end
local function Build(p)
    p.advisorOnly=false
    local left=A.Card(p,"Bag inventory",100);p.inventoryCard=left
    left:SetPoint("TOPLEFT",0,0);left:SetPoint("BOTTOMLEFT",0,0)
    p.search=UI.Search(left,230,32,"Filter bag items…")
    p.search:SetPoint("TOPLEFT",12,-40);p.search:SetPoint("TOPRIGHT",-12,-40)
    p.search:SetScript("OnEnterPressed",function(self) self:ClearFocus();Refresh(p) end)
    p.advisorFilter=UI.Switch(left,"Recommended only",function()
        if W.AuctionReads.Pending()>0 then A.Note("Wait for the current auction search to finish.");return end
        p.advisorOnly=not p.advisorOnly;p.advisorFilter:SetOn(p.advisorOnly);Refresh(p)
    end)
    p.advisorFilter:SetPoint("TOPRIGHT",-12,-84)
    p.list=UI.List(left,50,function(parent)
        local r=CreateFrame("Button",nil,parent);UI.Hover(r)
        r.pic=UI.ItemIcon(r,34);r.pic:SetPoint("LEFT",6,0)
        r.name=A.Text(r,"",14,48,-7,-34);r.name:SetHeight(20)
        r.sub=A.Text(r,"",11,48,-28,-8,UI.K.textDim)
        r.amount=UI.Text(r,13,UI.K.text);r.amount:SetPoint("TOPRIGHT",-8,-8);r.amount:SetWidth(30);r.amount:SetJustifyH("RIGHT")
        r.fill=function(self,x)
            self.data=x;self.name:SetText(x.info.name);self.pic.tex:SetTexture(x.info.icon or UI.ICON_BLANK)
            UI.ItemQuality(self.name,x.info.quality);self.amount:SetText(tostring(x.qty))
            self.sub:SetText(x.locked and "Locked" or (x.reserved or 0)>0 and ((x.reserved or 0).." crafting reserved") or x.bound~=false and "Binding unknown / bound" or "In your bags")
            self:SetSelected(p.selected==x.key)
        end
        r:SetScript("OnClick",function()
            if not r.data or Review(p) then return end
            if p.selected==r.data.key and p.chosen and p.chosen.identity==r.data.identity then Detail(p);return end
            if W.AuctionReads.Pending()>0 then A.Note("Wait for the current auction search to finish.");return end
            if p.request and W.AuctionReads.serial==p.request.intent then W.AuctionReads.Cancel("selected item changed") end
            p.selected,p.request,p.matched=r.data.key,nil,nil
            local defaults=TwichUI.WorkshopLauncher.AuctionSettings()
            p.durationIndex=defaults.duration;p.duration:Refresh()
            p.quantity:SetText(tostring(defaults.maxQuantity and math.max(1,D.Max(r.data)) or 1));AD.Request(r.data.item)
            p.evidenceDirty=true;p.autoFillIdentity=r.data.identity
            SetPrice(p,nil,nil);p.list:Layout()
            if A.Live() then Find(p) else Reset(p) end
        end)
        r.TipEnter=function()
            if not Review(p) and r.data and GameTooltip and GameTooltip.SetBagItem then
                GameTooltip:SetOwner(r,"ANCHOR_RIGHT");GameTooltip:SetBagItem(r.data.bag,r.data.slot);GameTooltip:Show()
            end
        end
        r.TipLeave=function(self) TwichUI.Interact.HideTip(self) end
        return r
    end,400,false,true)
    p.list.box:SetPoint("TOPLEFT",4,-120);p.list.box:SetPoint("BOTTOMRIGHT",-4,8)

    local formCard=A.Card(p,"Create auction",100);p.formCard=formCard
    local scroll=CreateFrame("ScrollFrame",nil,formCard,"UIPanelScrollFrameTemplate");p.formScroll=scroll
    scroll:SetPoint("TOPLEFT",6,-36);scroll:SetPoint("BOTTOMRIGHT",-24,10);UI.CL.ScrollRail(scroll)
    local form=CreateFrame("Frame",nil,scroll);p.formBody=form
    form:SetSize(400,638);scroll:SetScrollChild(form)
    scroll:HookScript("OnSizeChanged",function(_,w) if w and w>1 then form:SetWidth(w) end end)
    p.detail=CreateFrame("Frame",nil,form);p.detail:SetPoint("TOPLEFT",8,-2);p.detail:SetPoint("TOPRIGHT",-8,-2);p.detail:SetHeight(80)
    p.detail.pic=UI.ItemIcon(p.detail,56);p.detail.pic:SetPoint("TOPLEFT",4,-8)
    p.detail.name=A.Text(p.detail,"",20,72,-8,-8);p.detail.name:SetHeight(44);p.detail.name:SetWordWrap(true)
    p.detail.kind=A.Text(p.detail,"",12,72,-55,-8,UI.K.textDim);p.detail.kind:SetHeight(22)
    local qtyLabel=A.Text(form,"Quantity",13,12,-99);qtyLabel:ClearAllPoints();qtyLabel:SetPoint("TOPLEFT",12,-99);qtyLabel:SetWidth(92)
    p.quantity=UI.L.EditBox(form,120,30);UI.CL.Dress(p.quantity,"field");p.quantity:SetPoint("TOPLEFT",108,-90);p.quantity:SetMaxLetters(10);p.quantity:SetNumeric(true)
    p.quantity:SetText("1");p.quantity:SetScript("OnTextChanged",function() Detail(p) end)
    p.max=UI.Button(form,"Max",70,"secondary",function() p.quantity:SetText(tostring(D.Max(p.chosen)));Detail(p) end,30);p.max:SetPoint("LEFT",p.quantity,"RIGHT",8,0)
    UI.Tip(p.max,"Maximum usable quantity","Uses matching usable bag items, bounded by the native posting count. Locked, bound and crafting-protected items are excluded. No stacks are moved or split.")
    A.Text(form,"Price per item",13,12,-135)
    p.money=A.MoneyInputs(form,function()
        if not p.settingDraft and Fields(p)~=p.filledFields then p.filledPrice=nil;p.priceOrigin="Your unit price";p.matched=nil;p.autoPrice=nil;p.autoFillIdentity=nil end
        Detail(p)
    end);p.money:SetPoint("TOPLEFT",12,-157)
    p.origin=A.Text(form,"",11,12,-198,-12,UI.K.textDim)
    p.match=UI.Button(form,"Use suggested price",184,"secondary",function()
        local s=p.suggestion
        if s and s.state=="ok" and D.Current(p.competition,p.chosen) then SetPrice(p,s.price,s.source=="live" and "Current comparable listing" or "Historical observed price · estimate") end
    end,30);p.match:SetPoint("TOPLEFT",12,-223)
    p.reset=UI.Button(form,"Reset",90,"secondary",function() Reset(p) end,30);p.reset:SetPoint("LEFT",p.match,"RIGHT",8,0)
    local durationLabel=A.Text(form,"Duration",13,12,-281);durationLabel:ClearAllPoints();durationLabel:SetPoint("TOPLEFT",12,-281);durationLabel:SetWidth(84)
    p.duration=A.Dropdown(form,224,function()
        return {{1,AUCTION_DURATION_ONE or "Duration 1"},{2,AUCTION_DURATION_TWO or "Duration 2"},{3,AUCTION_DURATION_THREE or "Duration 3"}}
    end,function() return p.durationIndex or 1 end,function(i) p.durationIndex=i;Detail(p) end)
    p.duration:SetPoint("TOPLEFT",108,-272);p.duration:SetPoint("TOPRIGHT",-12,-272)
    local rule=UI.Rule(form,.35);rule:SetPoint("TOPLEFT",12,-318);rule:SetPoint("TOPRIGHT",-12,-318)
    local function Total(label,y,color)
        local line=CreateFrame("Frame",nil,form);line:SetPoint("TOPLEFT",12,-y);line:SetPoint("TOPRIGHT",-12,-y);line:SetHeight(24)
        local name=UI.Text(line,13,UI.K.textDim);name:SetPoint("LEFT",0,0);name:SetPoint("RIGHT",-150,0);name:SetText(label)
        local value=UI.Text(line,15,color or UI.K.text);value:SetPoint("RIGHT",0,0);value:SetWidth(145);value:SetJustifyH("RIGHT")
        return value,name
    end
    p.grossValue=Total("Gross if sold",332,UI.K.text)
    p.feesValue,p.feesLabel=Total("Sale commission",360)
    p.depositValue,p.depositLabel=Total("Refundable deposit",388)
    p.netValue=Total("Net if sold",416,UI.K.bronzeText)
    p.summaryNote=A.Text(form,"",11,12,-451,-12,UI.K.textDim);p.summaryNote:SetHeight(40);p.summaryNote:SetWordWrap(true)
    p.vendorWarning=CreateFrame("Frame",nil,form);p.vendorWarning:SetPoint("TOPLEFT",12,-495);p.vendorWarning:SetPoint("TOPRIGHT",-12,-495);p.vendorWarning:SetHeight(42)
    p.vendorIcon=p.vendorWarning:CreateTexture(nil,"OVERLAY");p.vendorIcon:SetSize(18,18);p.vendorIcon:SetPoint("TOPLEFT",0,-3);p.vendorIcon:SetTexture(TwichUI.PATH..[[media\auction\vendor-warning-small]])
    p.vendorText=A.Text(p.vendorWarning,"",12,26,-3,-4,UI.K.textDim);p.vendorText:SetWordWrap(true);p.vendorText:SetHeight(36)
    p.validation=A.Text(form,"",12,12,-545,-12,UI.K.textDim);p.validation:SetWordWrap(true);p.validation:SetHeight(40)
    p.post=UI.Button(form,"Review posting",220,"primary",function()
        if Review(p) or not A.Live() then return end
        local price=p.money:GetCopper()
        local id,why=W.AuctionActions.PreparePost(p.chosen,tonumber(p.quantity:GetText()),price,p.durationIndex or 1)
        A.ReviewAction(id,why)
    end,34);p.post:SetPoint("TOPLEFT",12,-590);p.post:SetPoint("TOPRIGHT",-12,-590);p.post:SetEnabled(false)

    local marketCard=A.Card(p,"Current market",100);p.marketCard=marketCard
    local marketScroll=CreateFrame("ScrollFrame",nil,marketCard,"UIPanelScrollFrameTemplate");p.marketScroll=marketScroll
    marketScroll:SetPoint("TOPLEFT",6,-36);marketScroll:SetPoint("BOTTOMRIGHT",-24,10);UI.CL.ScrollRail(marketScroll)
    local market=CreateFrame("Frame",nil,marketScroll);market:SetSize(320,710);marketScroll:SetScrollChild(market);p.marketBody=market
    marketScroll:HookScript("OnSizeChanged",function(_,w) if w and w>1 then market:SetWidth(w) end end)
    p.currentLabel=A.Text(market,"Lowest comparable / item",13,10,-4,-10,UI.K.textDim)
    p.currentPrice=A.Text(market,"",20,10,-28,-10,UI.K.bronzeText)
    p.quoteState=A.Text(market,"",11,10,-60,-10,UI.K.textDim);p.quoteState:SetHeight(36);p.quoteState:SetWordWrap(true)
    p.find=UI.Button(market,"Refresh",108,"secondary",function() Find(p) end,28);p.find:SetPoint("TOPRIGHT",-10,-101)
    UI.Tip(p.find,"Refresh current listings","Explicit read-only search for this bag item. A returned suggestion never changes a unit price you entered.")
    p.lowest=UI.Button(market,"Use lowest observed",174,"secondary",function() if p.lowestTier then Copy(p,p.lowestTier) end end,28);p.lowest:SetPoint("TOPLEFT",10,-101)
    p.competitionCard=CreateFrame("Frame",nil,market);p.competitionCard:SetPoint("TOPLEFT",4,-141);p.competitionCard:SetPoint("TOPRIGHT",-4,-141);p.competitionCard:SetHeight(235)
    if UI.HeaderBand then UI.HeaderBand(p.competitionCard,0,30) end
    p.qtyHead=UI.Head(p.competitionCard,"Available",115,"RIGHT");p.qtyHead:SetPoint("TOPLEFT",16,-9)
    p.unitHead=UI.Head(p.competitionCard,"Unit price",140,"RIGHT");p.unitHead:SetPoint("TOPRIGHT",-24,-9)
    local function TierWidths(width)
        local room=width>1 and width or 260
        local qty=math.min(115,math.floor(room*.40))
        return qty,math.max(1,room-qty-20)
    end
    p.competitionList=UI.List(p.competitionCard,36,function(parent)
        local r=CreateFrame("Button",nil,parent);UI.Hover(r)
        r.qty=UI.Text(r,13,UI.K.text);r.qty:SetWidth(115);r.qty:SetJustifyH("RIGHT");r.qty:SetPoint("LEFT",8,0)
        r.unit=UI.Text(r,13,UI.K.text);r.unit:SetPoint("RIGHT",-4,0);r.unit:SetWidth(140);r.unit:SetJustifyH("RIGHT")
        r.fill=function(self,x)
            self.data=x;self.qty:SetText(tostring(x.qty));self.unit:SetText(Money(x.unit))
            local qty,unit=TierWidths(parent:GetWidth())
            self.qty:SetWidth(qty);self.unit:SetWidth(unit)
            for size=13,11,-1 do
                UI.CL.Font(self.unit,size)
                if TwichUI.DesignComponents.TextWidth(self.unit)<=unit then break end
            end
            self:SetSelected(p.matched==x.key);self:SetAlpha(x.copy and 1 or .6)
        end
        r:SetScript("OnClick",function() if r.data then Copy(p,r.data) end end)
        r.TipEnter=function(self)
            local x=self.data
            if not x or not GameTooltip then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText("Use this unit price")
            GameTooltip:AddLine("Unit price: "..Money(x.unit))
            GameTooltip:AddLine(p.competition.source=="live" and "Available quantity is not a stack. Own listings are excluded." or "Historical price evidence; current availability is unknown.",nil,nil,nil,true)
            if x.total then GameTooltip:AddLine("Actual listing buyout: "..Money(x.total))
            elseif x.bid then GameTooltip:AddLine("Bid: "..Money(x.bid))
            elseif x.estimate then GameTooltip:AddLine("Aggregate tier value: ~"..Money(x.estimate).." (not a buyable lot)",nil,nil,nil,true) end
            GameTooltip:Show()
        end
        r.TipLeave=function(self) TwichUI.Interact.HideTip(self) end
        return r
    end,144,false,true)
    p.competitionList.completeRows=true
    p.competitionList.box:SetPoint("TOPLEFT",4,-30);p.competitionList.box:SetPoint("BOTTOMRIGHT",-4,38)
    local function FitTierHeads()
        local scroll=p.competitionList.scroll
        local qty,unit=TierWidths(scroll:GetWidth())
        p.qtyHead:ClearAllPoints();p.qtyHead:SetPoint("TOPLEFT",scroll,"TOPLEFT",8,25);p.qtyHead:SetWidth(qty)
        p.unitHead:ClearAllPoints();p.unitHead:SetPoint("TOPRIGHT",scroll,"TOPRIGHT",-4,25);p.unitHead:SetWidth(unit)
    end
    p.competitionList.onViewport=FitTierHeads;FitTierHeads()
    p.competitionNote=A.Text(p.competitionCard,"",11,8,-1,-8,UI.K.textDim);p.competitionNote:ClearAllPoints();p.competitionNote:SetPoint("BOTTOMLEFT",8,4);p.competitionNote:SetPoint("RIGHT",-8,0);p.competitionNote:SetHeight(30);p.competitionNote:SetWordWrap(true)
    p.advisorBanner=CreateFrame("Frame",nil,market);p.advisorBanner:SetPoint("TOPLEFT",8,-390);p.advisorBanner:SetPoint("TOPRIGHT",-8,-390);p.advisorBanner:SetHeight(98)
    p.advisorArt=p.advisorBanner:CreateTexture(nil,"ARTWORK");p.advisorArt:SetSize(32,32);p.advisorArt:SetPoint("TOPLEFT",0,-2)
    p.advisorTitle=A.Text(p.advisorBanner,"",14,42,-2,-2,UI.K.bronzeText);p.advisorTitle:SetHeight(36);p.advisorTitle:SetWordWrap(true)
    p.advisorNote=A.Text(p.advisorBanner,"",11,42,-42,-2,UI.K.textDim);p.advisorNote:SetHeight(48);p.advisorNote:SetWordWrap(true)
    UI.TipFn(p.advisorBanner,"Price guidance evidence",function() return p.guidanceTip end)
    p.advice=A.Text(market,"",11,10,-493,-10,UI.K.textDim);p.advice:SetHeight(34);p.advice:SetWordWrap(true)
    p.history=A.Text(market,"",11,10,-535,-10,UI.K.textDim);p.history:SetHeight(32);p.history:SetWordWrap(true)
    p.chart=UI.AdvancedMarketChart(market,280,134);p.chart:SetPoint("TOPLEFT",8,-575);p.chart:SetPoint("TOPRIGHT",-8,-575)
    p.historySpinner=TwichUI.QuietForged and TwichUI.DesignComponents.Loading(TwichUI.QuietForged.Context(market),market,20) or CreateFrame("Frame",nil,market,"SpinnerTemplate")
    p.historySpinner:SetSize(20,20);p.historySpinner:SetPoint("TOPLEFT",12,-578);p.historySpinner:Hide()

    p.emptyState=CreateFrame("Frame",nil,p);p.emptyState:SetPoint("TOP",0,0);p.emptyState:SetPoint("BOTTOM",0,0)
    p.emptyContent=TwichUI.DesignComponents.EmptyState(TwichUI.QuietForged.Context(p),p.emptyState,{
        draw=function(t,size) UI.Art(t,"npc:leather-backpack",size) end,title="Choose an item to sell",
        text="Select an item from your bags to prepare an auction."})
    p.emptyArt=p.emptyContent.art
    local function Layout(_,width)
        width=width or p:GetWidth();if width<=1 then return end
        local inventory=math.min(290,math.max(220,math.floor(width*.235)))
        left:SetWidth(inventory)
        formCard:ClearAllPoints();formCard:SetPoint("TOPLEFT",left,"TOPRIGHT",10,0);formCard:SetPoint("BOTTOM",p,"BOTTOM",0,0)
        local compact=width<1050
        if compact then
            formCard:SetPoint("RIGHT",p,"RIGHT",0,0)
            marketCard:SetParent(form);marketCard:ClearAllPoints();marketCard:SetPoint("TOPLEFT",6,-648);marketCard:SetPoint("TOPRIGHT",-6,-648);marketCard:SetHeight(760)
            form:SetHeight(1422)
        else
            marketCard:SetParent(p);marketCard:ClearAllPoints();marketCard:SetPoint("TOPRIGHT",0,0);marketCard:SetPoint("BOTTOMRIGHT",0,0)
            local marketWidth=math.min(380,math.max(300,math.floor(width*.29)));marketCard:SetWidth(marketWidth)
            formCard:SetPoint("RIGHT",marketCard,"LEFT",-10,0);form:SetHeight(638)
        end
        p.emptyState:ClearAllPoints();p.emptyState:SetPoint("TOPLEFT",left,"TOPRIGHT",10,0);p.emptyState:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",0,0)
        p.compactMarket=compact
    end
    p.LayoutSell=Layout;p:SetScript("OnSizeChanged",Layout);Layout()
    p.controlsReady=true
    p:SetScript("OnEvent",function(_,event) if event=="BAG_UPDATE_DELAYED" then W.Strategy.Bump() end;A.Schedule() end)
end
A.Register("sell",{Build=Build,Render=function(p)
    if not p.listening then
        local defaults=TwichUI.WorkshopLauncher.AuctionSettings()
        p.advisorOnly=defaults.advisorOnly;p.advisorFilter:SetOn(p.advisorOnly)
        p.durationIndex=defaults.duration;p.duration:Refresh()
        for _,event in ipairs({"BAG_UPDATE_DELAYED","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT","ITEM_SEARCH_RESULTS_UPDATED","AUCTION_HOUSE_CLOSED","AUCTION_HOUSE_DISABLED"}) do p:RegisterEvent(event) end
        W.Strategy.Listen(A.Schedule,true);W.Storage.Listen(StockWatch,true)
        p.listening=true;p.eventCount=6
    end
    p.planState=W.Session.QueueStrategy();Refresh(p)
end,Release=function(p)
    p.releasing=true;p.historySpinner:Hide();StopHistory(p);p.historyIdentity=nil;p.historyKey=nil;p.autoFillIdentity=nil
    if p.request and W.AuctionReads.serial==p.request.intent then W.AuctionReads.Cancel("page hidden") end
    W.Strategy.Listen(A.Schedule,false);W.Storage.Listen(StockWatch,false)
    p.planState=nil;p:UnregisterAllEvents();p.listening=false;p.rows=nil;p.chosen=nil;p.suggestion=nil;p.recommendation=nil;p.facts=nil
    p.selected,p.request,p.matched,p.competition,p.lowestTier,p.draft,p.guidanceTip,p.autoPrice=nil,nil,nil,nil,nil,nil,nil,nil
    p.evidenceRow,p.evidenceRequest,p.evidenceSnapshot=nil,nil,nil
    p.quantity:SetText("1");SetPrice(p,nil,nil)
    p.list:SetData({});p.competitionList:SetData({})
    for _,list in ipairs({p.list,p.competitionList}) do for _,row in ipairs(list.rows) do row.data=nil end end
    p.releasing=nil
end})
