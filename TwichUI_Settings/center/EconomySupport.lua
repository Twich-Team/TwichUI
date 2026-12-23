-- Task workspaces for economic and merchant configuration. All changes go
-- through the existing SettingsKit descriptors and feature controllers.
local R = TwichUI
local K, S = R.SettingsKit, R.SettingsCenter
local U = S.Components

local function Group(title, section, description, omitStatus)
    return {title=title, description=description, rows={function(row)
        return row.section and row.section:GetName()==section and (not omitStatus or row.kind~="status")
    end}}
end

local function Workspace(w, spec)
    U.ConfigurationWorkspace(w,spec)
end

local function StatusIds(page,section)
    local ids={}
    for _,row in ipairs(K.pages[page].rows) do
        if row.kind=="status" and row.section and row.section:GetName()==section then ids[#ids+1]=row.id end
    end
    return ids
end

-- Status rows convey their diagnostic detail as well as the current value.
local function StatusCards(page,section)
    return function(parent,width,w)
        local C=R.DesignComponents
        local rows={}
        local title=section=="Pricing and totals explained" and "Pricing and mail totals" or section=="Market Data" and "Market diagnostics" or "Estimate information"
        U.Section(parent,title,0,0,width)
        local y=34
        for _,row in ipairs(K.pages[page].rows) do
            if row.kind=="status" and row.section and row.section:GetName()==section then
                local panel=U.Panel(parent,0,y,width,40)
                local label=U.Text(panel,row:GetName(),"body",10,10,width*.39)
                local value=U.Text(panel,"","body",width*.42,10,width*.58-14)
                value:SetJustifyH("RIGHT")
                C.Tooltip(w.ctx,panel,{title=row:GetName(),text=function()
                    return row.detail and row.detail() or row:GetTooltip()
                end})
                panel:EnableMouse(true)
                rows[#rows+1]={row=row,panel=panel,value=value,label=label}
                w.focus[row.id]=panel
                if #rows==1 then w.focus[row.section.id]=panel end
                y=y+44
            end
        end
        local function Paint()
            if not parent:IsVisible() then return end
            local top=34
            for _,entry in ipairs(rows) do
                entry.value:SetText(tostring(entry.row.value() or "Unavailable"))
                local h=math.max(36,entry.value:GetStringHeight()+18,entry.label:GetStringHeight()+18)
                U.Place(entry.panel,parent,0,top,width,h)
                top=top+h+4
            end
            parent:SetHeight(top)
        end
        parent:HookScript("OnShow",Paint)
        U.OnRefresh(parent,Paint)
        return y
    end
end

-- The Tooltip Designer itself is center/TooltipDesigner.lua; search lands on this tab through the old row ids.
local function TooltipDesigner(parent,width,w)
    local height=S.TooltipDesigner(parent,width,w)
    for _,row in ipairs(K.pages.workshop and K.pages.workshop.rows or {}) do
        if row:GetName()=="Tooltip Designer" then w.focus[row.id]=parent end
    end
    return height
end

-- What the switches above add, on a made-up item and player.
local function TooltipSample(parent, width)
    local box = U.Panel(parent, 0, 26, math.min(width, 440), 150, "charcoal_panel")
    U.Text(parent, "Example", "sectionTitle", 0, 0, width)
    local w = math.min(width, 440) - 24
    U.Text(box, "Knight's Longsword", "controlLabel", 12, 10, w)
    U.Text(box, "Item from the game, shown as usual", "supporting", 12, 32, w)
    local hint = U.Text(box, "", "body", 12, 60, w)
    local why = U.Text(box, "", "supporting", 12, 82, w)
    local rating = U.Text(box, "", "body", 12, 116, w)
    local function On(id)
        local row = K.rowsById[id]
        local setting = row and row:GetSetting()
        return setting and setting:GetValue()
    end
    local function Paint()
        local hints = On("gearHints")
        hint:SetText(hints and "|cff6fcf6fLikely upgrade|r" or "|cff8a8a8aNo upgrade hint|r")
        local reveal = On("gearReveal")
        local reveals = K.rowsById.gearReveal
        why:SetText(hints and reveals and K.ValueText(reveals:GetSetting()) ~= "" and ("Reasoning: " .. K.ValueText(reveals:GetSetting())) or "")
        rating:SetText(On("adventureRatingTooltips") and "Your rating: Good · 3 runs together (player tooltips)" or "|cff8a8a8aNo rating line on player tooltips|r")
    end
    U.OnRefresh(box, Paint); Paint()
    parent:SetHeight(184)
    return 184
end

-- Interface > Tooltips: the one place for what TwichUI puts on tooltips.
S.Register("tooltips",function(w)
    local ids={}
    for _,id in ipairs({"gearHints","gearReveal","adventureRatingTooltips"}) do
        if K.rowsById[id] then ids[#ids+1]=id end
    end
    local designer={}
    for _,row in ipairs(K.pages.workshop and K.pages.workshop.rows or {}) do
        if row:GetName()=="Tooltip Designer" then designer[#designer+1]=row.id end
    end
    local tabs={{key="general",label="Tooltips",groups={
        {title="Item and player tooltips",description="Upgrade hints on items, and your private rating on players you have grouped with.",rows=ids},
    },build=TooltipSample}}
    if S.TooltipDesigner then
        tabs[#tabs+1]={key="tooltip",label="Tooltip Designer",ids=designer,build=TooltipDesigner}
    end
    Workspace(w,{pages={"tooltips"},tabs=tabs})
end)

S.Register("workshop",function(w)
    Workspace(w,{
        tabs={
            {key="general",label="General",groups={
                Group("Workshop access","General","Experimental · Load preferences on demand, or explicitly open Workshop."),
                Group("Item value preferences","Price preferences"),
            }},
            {key="selling",label="Selling",groups={Group("Auction House and draft defaults","Auction House","Listing, purchasing and cancellation actions keep their in-game confirmations.")}},
            {key="market",label="Diagnostics",ids=StatusIds("workshop","Market Data"),groups={Group("Saved observations","Market Data","Load saved observations without starting an Auction House scan.",true)},build=StatusCards("workshop","Market Data")},
            {key="planning",label="Crafting & shopping",ids=StatusIds("workshop","Crafting & Shopping"),groups={Group("Planning, progress and estimates","Crafting & Shopping",nil,true)},build=StatusCards("workshop","Crafting & Shopping")},
        },
    })
end)

-- A made-up posting, to show what Sell from Bags works out before you post. Nothing is searched or listed.
local function Coins(copper)
    local g,sv,c=math.floor(copper/10000),math.floor(copper/100)%100,copper%100
    local out={}
    if g>0 then out[#out+1]=g.."|cffffd100g|r" end
    if sv>0 then out[#out+1]=sv.."|cffc7c7cfs|r" end
    if c>0 or #out==0 then out[#out+1]=c.."|cffeda55fc|r" end
    return table.concat(out," ")
end
local AUCTION_SAMPLES={
    {name="Linen Cloth",icon="INV_Fabric_Linen_01",count=20,price=140,vendor=13},
    {name="Healing Potion",icon="INV_Potion_51",count=5,price=1850,vendor=100},
    {name="Small Brilliant Shard",icon="INV_Enchant_ShardBrilliantSmall",count=1,price=2000,vendor=3000},
}
local function AuctionSample(w,panel,width)
    U.Section(panel,"What you see before posting (example)",14,10,width-28)
    U.Place(R.DesignComponents.Divider(w.ctx,panel),panel,14,37,width-28,1)
    local listW=math.min(320,math.floor(width*.4))
    local x=listW+30
    local rowsShown,chosen={},1
    local title=U.Text(panel,"","sectionTitle",x,50,width-x-14)
    local detail=U.Text(panel,"","body",x,82,width-x-14)
    local warning=U.Text(panel,"","body",x,142,width-x-14)
    local note=U.Text(panel,"Posting happens at the auctioneer, one item at a time.","supporting",x,196,width-x-14)
    local function Paint()
        local item=AUCTION_SAMPLES[chosen]
        for i,button in ipairs(rowsShown) do button:SetSelected(i==chosen) end
        title:SetText(item.name)
        detail:SetText(("Lowest listing %s each\nQuantity %d · total %s"):format(Coins(item.price),item.count,Coins(item.price*item.count)))
        local P=R.AuctionPrice
        local check=P and P.VendorCheck(P.VendorPlan("commodity",item.count,item.price,item.vendor))
        if check and check.status=="below" then
            local words=P.VendorWords(check,Coins)
            warning:SetText(words.title.."\n"..words.detail)
            warning:SetTextColor(w.ctx:Color("warning"))
        else
            warning:SetText("Above what a vendor pays: "..Coins(item.vendor).." each.")
            warning:SetTextColor(w.ctx:Color("supportText"))
        end
        panel:SetAlpha(R:Enabled("auctionPosting") and 1 or .6)
    end
    for i,item in ipairs(AUCTION_SAMPLES) do
        local button=U.Card(panel,14,50+(i-1)*54,listW,48,function() chosen=i;Paint() end,function() return chosen==i end)
        local art=button:CreateTexture(nil,"ARTWORK")
        art:SetTexture([[Interface\Icons\]]..item.icon);art:SetTexCoord(.08,.92,.08,.92)
        U.Place(art,button,10,8,32,32)
        U.Text(button,item.name,"controlLabel",52,9,listW-62)
        U.Text(button,"x"..item.count,"supporting",52,27,listW-62)
        rowsShown[i]=button
    end
    U.OnRefresh(panel,Paint);Paint()
end

-- One destination, so no tab strip: the two switches side by side, then how prices and totals work.
S.Register("auction",function(w)
    local C=R.DesignComponents
    w.hasWorkspace=true
    local width,gap=w.width,14
    local columns=width>=760 and 2 or 1
    local column=columns==2 and math.floor((width-gap)/2) or width
    local H,used,cards=U.Quality,{},{}
    local function Card(title,icon,master,description)
        local card=H.Card(w,w,title,column,used,{art=icon,master=master})
        local holder=CreateFrame("Frame",nil,card.frame)
        holder:SetSize(card.inner,1)
        local text=U.Text(holder,description,"supporting",0,0,card.inner)
        card.Block(holder,function() return math.max(18,text:GetStringHeight() or 18) end)
        card.column=#cards%columns+1
        cards[#cards+1]=card
        -- how prices and totals work is one hover away instead of a table of fixed sentences
        card.frame:EnableMouse(true)
        C.Tooltip(w.ctx,card.frame,{title="How totals are worked out",text=function()
            local lines={}
            for _,row in ipairs(K.pages.auction.rows) do
                if row.kind=="status" and row.section and row.section:GetName()=="Pricing and totals explained" then
                    lines[#lines+1]=row:GetName()..": "..tostring(row.value() or "Unavailable")
                end
            end
            return table.concat(lines,"\n")
        end,width=280})
        for _,row in ipairs(K.pages.auction.rows) do
            if row.kind=="status" then w.focus[row.id]=card.frame end
        end
        return card
    end
    Card("Sell from your bags","auctionHouse","auctionPosting","Select an item at an auctioneer, check its price and post it yourself. A listing below known vendor value requires confirmation.")
    local mail=Card("Collected mail gold","reviewChanges","mailGoldSummary","A private chat total of the money received, shown when you close the mailbox. Fees and deposits aren't deducted.")
    local sample=CreateFrame("Frame",nil,mail.frame)
    sample:SetSize(mail.inner,22)
    U.Text(sample,"Example: |cffffd100TwichUI|r  Collected 12|cffffd100g|r 40|cffc7c7cfs|r from your mail.","body",0,2,mail.inner)
    mail.Block(sample,22)
    local sell=U.Panel(w,0,0,width,226)
    AuctionSample(w,sell,width)
    U.OnRefresh(w,function()
        local bottom=H.Columns(w,cards,0,columns)
        U.Place(sell,w,0,bottom)
        w:SetHeight(bottom+226+6)
    end)
end)

local function RestockList(parent,width,w)
    return U.CollectionEditors.restock(parent,width,w)
end

local function AutoBuyingNotice(parent,width)
    local text=U.Text(parent,"","body",0,0,width)
    local function Paint()
        local pending=R.Restock.AutoWaiting()
        text:SetShown(pending)
        text:SetText(pending and "Automatic buying is awaiting your confirmation on this account. Restocking asks before purchasing until you confirm it below." or "")
        parent:SetHeight(pending and math.max(30,text:GetStringHeight()+8) or 1)
    end
    U.OnRefresh(parent,Paint);Paint()
    return parent:GetHeight()
end

local function CloseRestockPreview()
    local prompt=R.RestockPrompt
    if prompt and prompt.IsPreview() then prompt.Hide() end
end

-- The appearance tab: the real question window, with made-up items, edited on the Canvas. It is built only once the
-- tab is on screen: building it with the rest of the page left every tab of this page blank in the client.
local function ConfirmationAppearance(parent,width,w)
    local height=500
    parent:SetHeight(height+88)
    local pane,queued,wanted
    local function Build()
        if pane or not S.RestockAppearance then return end
        pane=S.RestockAppearance(parent,width,height,w)
    end
    local function Apply()
        if pane and wanted and pane.selectRow(wanted) then wanted=nil end
    end
    parent:HookScript("OnShow",function()
        if queued then return end
        queued=true
        C_Timer.After(0,function()
            queued=nil
            if not parent:IsVisible() then return end
            Build();Apply();S.Refresh()
        end)
    end)
    parent:HookScript("OnHide",CloseRestockPreview)
    for _,row in ipairs(K.pages.restock.rows) do
        if row.section and row.section:GetName()=="Question window appearance" then
            w.focus[row.id]=w.focus[row.id] or parent
            w.focus[row.section.id]=w.focus[row.section.id] or parent
        end
    end
    w.OnPreviewSettingFocus=function(_,id) wanted=id;Apply() end
    w.review.restockPreviewButton=function(what)
        w:SelectCombatTab("appearance")
        Build()
        if not pane then return false end
        return pane.review[what=="cancel" and "selectBorder" or "selectBackground"]()
    end
    w.review.restockFormat=function(what)
        w:SelectCombatTab("appearance")
        Build()
        return pane~=nil and pane.review.openTool(what)
    end
    return parent:GetHeight()
end

local function Restock(w)
    local appearance={}
    for _,row in ipairs(K.pages.restock.rows) do
        if row.section and row.section:GetName()=="Question window appearance" then appearance[#appearance+1]=row.id end
    end
    Workspace(w,{
        pages={"restock","restockItems"},defaultTab=w.page=="restockItems" and "items" or "behavior",
        tabs={
            {key="behavior",label="Purchases",build=AutoBuyingNotice,buildFirst=true,groups={
                Group("Merchant restocking","Vendor restocking","Keep supplies at their target quantities in carried bags. Purchase priority determines spending when gold is limited."),
                Group("Supply list","Restock items"),
            }},
            {key="items",label="Supply list",build=RestockList},
            {key="appearance",label="Confirmation Appearance",ids=appearance,
                build=function(parent,width) return ConfirmationAppearance(parent,width,w) end},
        },
    })
    w.combatTabByRoute={restock="behavior",restockItems="items"}
    local browse,drag,add,sample,query=w.review.openPicker,w.review.drag,w.review.restockAdd,w.review.collectionSample,w.review.restockQuery
    w.review.openPicker=function(...) w:SelectCombatTab("items");return browse(...) end
    w.review.drag=function(...) w:SelectCombatTab("items");return drag(...) end
    w.review.restockAdd=function(...) w:SelectCombatTab("items");return add(...) end
    w.review.restockSample=function() w:SelectCombatTab("items");return sample() end
    w.review.restockQuery=function(text) w:SelectCombatTab("items");return query(text) end
    w.review.restockPreview=function() return w:SelectCombatTab("appearance") end
    w:HookScript("OnHide",CloseRestockPreview)
end
S.Register("restock",Restock)
S.Register("restockItems",Restock)
