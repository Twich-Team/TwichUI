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

-- Opening Workshop is the page's one main action, so it is drawn as such under the access switches.
local function WorkshopButton()
    for _,row in ipairs(K.pages.workshop.rows) do
        if row.kind=="button" and row:GetName()=="Workshop window" then return row end
    end
end
local function OpenWorkshop(parent,width,w)
    local row=WorkshopButton()
    if not row then return 1 end
    local button=U.Button(parent,"Open Workshop",0,0,math.min(220,width),function()
        if not S.reviewPrivacy and row:Enabled() and row.click then row.click() end
    end,"primary",32)
    w.focus[row.id]=button
    U.OnRefresh(parent,function() button:SetEnabled(row:Enabled()) end)
    parent:SetHeight(36)
    return 36
end

S.Register("workshop",function(w)
    local open=WorkshopButton()
    local access=Group("Workshop access","General","Experimental · Load preferences on demand, or explicitly open Workshop.")
    local general=access.rows[1]
    access.rows={function(row) return general(row) and row~=open end}
    Workspace(w,{
        tabs={
            {key="general",label="General",ids={open and open.id},groups={access},build=OpenWorkshop},
            {key="prices",label="Prices",groups={Group("Item value preferences","Price preferences")}},
            {key="selling",label="Selling",groups={Group("Auction House and draft defaults","Auction House","Listing, purchasing and cancellation actions keep their in-game confirmations.")}},
            {key="market",label="Diagnostics",ids=StatusIds("workshop","Market Data"),groups={Group("Saved observations","Market Data","Load saved observations without starting an Auction House scan.",true)},build=StatusCards("workshop","Market Data")},
            {key="planning",label="Crafting & shopping",ids=StatusIds("workshop","Crafting & Shopping"),groups={Group("Planning, progress and estimates","Crafting & Shopping",nil,true)},build=StatusCards("workshop","Crafting & Shopping")},
        },
    })
end)

-- One destination, so no tab strip: the mail total switch beside what the ledger records.
S.Register("goldLedger",function(w)
    w.hasWorkspace=true
    local width,gap=w.width,14
    local columns=width>=760 and 2 or 1
    local column=columns==2 and math.floor((width-gap)/2) or width
    local H,used,cards=U.Quality,{},{}
    local function Card(title,icon,master)
        local card=H.Card(w,w,title,column,used,{art=icon,master=master})
        card.column=#cards%columns+1
        cards[#cards+1]=card
        return card
    end
    local function Line(card,read,role)
        local holder=CreateFrame("Frame",nil,card.frame)
        holder:SetSize(card.inner,1)
        local text=U.Text(holder,"",role or "supporting",0,0,card.inner)
        U.OnRefresh(holder,function() text:SetText(read()) end)
        text:SetText(read())
        card.Block(holder,function() return math.max(18,text:GetStringHeight() or 18) end)
    end
    local mail=Card("Collected mail gold","reviewChanges","mailGoldSummary")
    Line(mail,function() return "A private chat total of the money received, shown when you close the mailbox. Fees and deposits aren't deducted." end)
    Line(mail,function() return "Example: |cffffd100TwichUI|r  Collected 12|cffffd100g|r 40|cffc7c7cfs|r from your mail." end,"body")
    local ledger=Card("What gets recorded","auctionHouse")
    for _,row in ipairs(K.pages.goldLedger.rows) do
        if row.kind=="status" then
            w.focus[row.id]=(row:GetName()=="Mail total" and mail or ledger).frame
            if row:GetName()~="Mail total" then
                Line(ledger,function() return row:GetName()..": |cffffd100"..tostring(row.value()).."|r\n"..tostring(row.detail() or "") end)
            end
        end
    end
    U.OnRefresh(w,function()
        w:SetHeight(H.Columns(w,cards,0,columns)+6)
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

-- The Purchases tab: how buying behaves on the left, what is on the list on the right, with a way to start it.
local function Purchases(parent,width,w,ids)
    local RS=R.Restock
    local left=math.floor(width*.55)
    local notice=CreateFrame("Frame",nil,parent);U.Place(notice,parent,0,0,left,1)
    AutoBuyingNotice(notice,left)
    local heading=U.Section(parent,"Merchant restocking",0,0,left)
    local fields={}
    for _,id in ipairs(ids) do
        local row=K.rowsById[id]
        -- a long choice goes under its label rather than squeezing it onto two lines
        local field,h=U.Field(parent,id,0,0,left,row and row.kind=="dropdown" and {stacked=true} or nil)
        if field then fields[#fields+1]={field=field,height=h,row=K.rowsById[id]} end
    end
    local x=left+18
    local panelW=width-x
    local panel=U.Panel(parent,x,0,panelW,10)
    U.Section(panel,"Your supply list",14,12,panelW-28)
    local note=U.Text(panel,"","body",14,44,panelW-28)
    local lines={}
    local function Line(i)
        if lines[i] then return lines[i] end
        local line=U.Panel(panel,10,0,panelW-20,48)
        line.icon=line:CreateTexture(nil,"ARTWORK");U.Place(line.icon,line,8,8,32,32)
        line.name=U.Text(line,"","body",48,6,panelW-170);line.name:SetMaxLines(1)
        line.use=U.Text(line,"","supporting",48,26,panelW-170);line.use:SetMaxLines(1)
        line.action=U.Button(line,"Add",panelW-112,9,82,function()
            if S.reviewPrivacy or not line.add then return end
            RS.AddSuggestion(line.class,line.add);S.Refresh()
        end,"secondary",30)
        lines[i]=line
        return line
    end
    local edit=U.Button(panel,"Edit supply list",14,0,panelW-28,function() w:SelectCombatTab("items") end,"primary",34)
    -- the quickest way to list anything: drop it here from your bags
    local drop=CreateFrame("Button",nil,parent)
    local zone=U.Panel(drop,0,0,width,72,"worked_iron");zone:SetFrameLevel(drop:GetFrameLevel())
    local bag=zone:CreateTexture(nil,"ARTWORK");bag:SetTexture([[Interface\Icons\INV_Misc_Bag_08]]);U.Place(bag,zone,16,16,40,40)
    local title=U.Text(zone,"Drag an item here from your bags to keep it stocked","controlLabel",68,18,width-80)
    local said=U.Text(zone,"","supporting",68,42,width-80)
    local function Take()
        if S.reviewPrivacy or not GetCursorInfo then return end
        local kind,id=GetCursorInfo()
        if kind~="item" then return end
        ClearCursor()
        local ok,why,result=RS.Add(id)
        if not ok then said:SetText(why) return end
        said:SetText(result=="exists" and "Already on your list." or "Added. Set how many to keep on the supply list.")
        S.Refresh()
    end
    drop:SetScript("OnReceiveDrag",Take);drop:SetScript("OnClick",Take)
    zone:EnableMouse(false)
    local function Paint()
        local y=notice:GetHeight()>1 and notice:GetHeight()+8 or 0
        U.Place(heading,parent,0,y,left)
        y=y+34
        for _,cell in ipairs(fields) do
            local shown=cell.row:Shown()
            cell.field:SetShown(shown)
            if shown then U.Place(cell.field,parent,0,y,left);y=y+cell.height+7 end
        end
        local rules=RS.Rules()
        local entries={}
        local class=RS.PlayerClass()
        if #rules>0 then
            for i=1,math.min(6,#rules) do
                local rule=rules[i]
                entries[i]={id=rule.id,use="Keep "..rule.target..(rule.enabled and "" or " · turned off")}
            end
            note:SetText(#rules>6 and ("Showing 6 of %d."):format(#rules) or "Bought in this order.")
        else
            for i,entry in ipairs(class and RS.Suggestions(class) or {}) do
                if i>6 then break end
                entries[#entries+1]={id=entry.id,use=entry.use.." · keep "..entry.target,add=entry.id}
            end
            note:SetText(#entries>0 and "Nothing yet. Add one of your class's reagents to start:"
                or "Nothing yet. Add any item on the supply list.")
        end
        local top=44+math.max(18,note:GetStringHeight() or 18)+10
        for i,entry in ipairs(entries) do
            local line=Line(i)
            local name=C_Item.GetItemNameByID and C_Item.GetItemNameByID(entry.id)
            if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(entry.id) end
            line.icon:SetTexture(C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.id) or [[Interface\Icons\INV_Misc_QuestionMark]])
            line.name:SetText(name or ("Item "..entry.id));line.use:SetText(entry.use)
            line.add,line.class=entry.add,class
            line.action:SetShown(entry.add~=nil)
            U.Place(line,panel,10,top,panelW-20,48);line:Show();top=top+52
        end
        for i=#entries+1,#lines do lines[i]:Hide() end
        U.Place(edit,panel,14,top+6,panelW-28,34)
        local panelH=top+52
        panel:SetHeight(panelH)
        local under=math.max(y,panelH)+14
        U.Place(drop,parent,0,under,width,72)
        parent:SetHeight(under+80)
    end
    parent:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    parent:SetScript("OnEvent",function() if parent:IsVisible() then Paint() end end)
    U.OnRefresh(parent,Paint);Paint()
    return parent:GetHeight()
end

local function Restock(w)
    local behaviour={}
    for _,row in ipairs(K.pages.restock.rows) do
        local section=row.section and row.section:GetName()
        if (section=="Vendor restocking" or section=="Restock items") and row.kind~="status" and row:GetName()~="Restock items" then
            behaviour[#behaviour+1]=row.id
        end
    end
    local appearance={}
    for _,row in ipairs(K.pages.restock.rows) do
        if row.section and row.section:GetName()=="Question window appearance" then appearance[#appearance+1]=row.id end
    end
    Workspace(w,{
        pages={"restock","restockItems"},defaultTab=w.page=="restockItems" and "items" or "behavior",
        tabs={
            {key="behavior",label="Purchases",ids=behaviour,
                build=function(parent,width) return Purchases(parent,width,w,behaviour) end},
            {key="items",label="Supply list",build=RestockList},
            {key="appearance",label="Confirmation Appearance",ids=appearance,
                build=function(parent,width) return ConfirmationAppearance(parent,width,w) end},
        },
    })
    w.reached=w.reached or {}
    for _,row in ipairs(K.pages.restock.rows) do
        if row.kind=="status" or row:GetName()=="Restock items" then w.reached[row.id]=true end
    end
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
