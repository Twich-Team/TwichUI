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

local function TooltipDesigner(parent,width,w)
    local title=CreateFrame("Frame",nil,parent)
    U.Place(title,parent,0,0,width,28)
    U.Section(title,"Design your item tooltip",0,0,width)
    U.Text(parent,"Arrange tooltip lines using example items. Save to apply your layout.","supporting",0,29,width)
    local frame
    local editor=R.WorkshopWorthDesigner.New("workshop-worth-center",function(height)
        frame:SetHeight(height)
        parent:SetHeight(height+70)
    end)
    frame=editor.Frame()
    frame:SetParent(parent)
    U.Place(frame,parent,0,70,width,editor.Height())
    frame:Show()
    local function Paint()
        if not parent:IsVisible() then return end
        editor.Refresh()
        local height=editor.Height()
        frame:SetHeight(height)
        parent:SetHeight(height+70)
    end
    parent:HookScript("OnShow",Paint)
    U.OnRefresh(parent,Paint)
    for _,row in ipairs(K.pages.workshop.rows) do
        if row:GetName()=="Tooltip Designer" then w.focus[row.id]=title end
    end
    w.review.tooltipMode=function(shift)
        w:SelectCombatTab("tooltip")
        if not editor.Draft() then return false end
        editor.SetMode(shift==true or shift=="shift")
        return true
    end
    w.review.tooltipExample=function(key)
        w:SelectCombatTab("tooltip")
        if not editor.Draft() then return false end
        editor.SetExample(key)
        return true
    end
    function w:TooltipReviewDetails()
        local loaded=editor.Draft()~=nil
        local model=loaded and editor.Model()
        return {loaded=loaded,shift=editor.Mode(),dirty=editor.Dirty(),rows=model and #model.sec.rows or 0}
    end
    return editor.Height()+70
end

S.Register("workshop",function(w)
    Workspace(w,{
        tabs={
            {key="general",label="General",groups={
                Group("Workshop access","General","Experimental · Load preferences on demand, or explicitly open Workshop."),
                Group("Item value preferences","Price preferences"),
            }},
            {key="selling",label="Selling",groups={Group("Auction House and draft defaults","Auction House","Listing, purchasing and cancellation actions keep their in-game confirmations.")}},
            {key="tooltip",label="Tooltip designer",build=TooltipDesigner},
            {key="market",label="Diagnostics",ids=StatusIds("workshop","Market Data"),groups={Group("Saved observations","Market Data","Load saved observations without starting an Auction House scan.",true)},build=StatusCards("workshop","Market Data")},
            {key="planning",label="Crafting & shopping",ids=StatusIds("workshop","Crafting & Shopping"),groups={Group("Planning, progress and estimates","Crafting & Shopping",nil,true)},build=StatusCards("workshop","Crafting & Shopping")},
        },
    })
end)

-- One destination, so no tab strip: the two switches side by side, then how prices and totals work.
S.Register("auction",function(w)
    local C=R.DesignComponents
    w.hasWorkspace=true
    local width,gap=w.width,14
    local columns=width>=760 and 2 or 1
    local column=columns==2 and math.floor((width-gap)/2) or width
    local panels={}
    local function Panel(i,title,description,rowId)
        local panel=U.Panel(w,(i-1)%columns*(column+gap),columns==2 and 0 or (i-1)*150,column,136)
        U.Section(panel,title,15,10,column-30)
        U.Place(C.Divider(w.ctx,panel),panel,15,36,column-30,1)
        local text=U.Text(panel,description,"supporting",15,45,column-30)
        local field=U.Field(panel,rowId,15,92,column-30)
        panels[#panels+1]={panel=panel,text=text,field=field}
        local row=K.rowsById[rowId]
        if row and row.section then w.focus[row.section.id]=panel end
    end
    Panel(1,"Sell from your bags","Select an item at an auctioneer, check its price and post it yourself. A listing below known vendor value requires confirmation.","auctionPosting")
    Panel(2,"Collected mail gold","See a private chat total for money received when you close the mailbox. Fees and deposits aren't deducted, and the total is reset for each visit.","mailGoldSummary")
    local info=CreateFrame("Frame",nil,w)
    info:SetSize(width,1)
    info:SetHeight(StatusCards("auction","Pricing and totals explained")(info,width,w))
    U.OnRefresh(w,function()
        local height=0
        for _,entry in ipairs(panels) do
            local y=45+math.max(18,entry.text:GetStringHeight() or 18)+10
            if entry.field then U.Place(entry.field,entry.panel,15,y,column-30) end
            height=math.max(height,y+46)
        end
        for i,entry in ipairs(panels) do
            U.Place(entry.panel,w,(i-1)%columns*(column+gap),columns==2 and 0 or (i-1)*(height+gap),column,height)
        end
        local top=(columns==2 and 1 or #panels)*(height+gap)
        U.Place(info,w,0,top)
        w:SetHeight(top+info:GetHeight()+6)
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

local PREVIEW_WIDTH=476   -- the question window, with room for a thick border

-- The real question window drawn in the page with made-up items. It follows the appearance settings as they change;
-- its buttons only say what they would have done.
local function ConfirmationPreview(parent,width,w,fieldsWidth)
    local beside=fieldsWidth<width
    local holder=CreateFrame("Frame",nil,parent)
    local space=beside and width-fieldsWidth-20 or width
    local scale=math.min(1,space/PREVIEW_WIDTH)
    U.Section(holder,"Live preview",0,0,space)
    local note=U.Text(holder,"Sample items. These buttons never buy anything.","supporting",0,28,space)
    local prompt=R.RestockPrompt
    local preview=prompt and prompt.Embed and prompt.Embed(holder,function(what)
        note:SetText(what=="purchase" and "Preview only: Purchase would buy the listed items. Nothing was bought."
            or "Preview only: a real question would close without buying.")
    end)
    if not preview then note:SetText("The confirmation window can't be drawn right now.") end
    local window=U.Button(holder,"Show beside settings",0,0,190,function()
        if R.RestockPrompt then R.RestockPrompt.TogglePreview() end
    end)
    local function Arrange()
        local height=62
        if preview then
            preview:SetScale(scale);preview:ClearAllPoints()
            preview:SetPoint("TOPLEFT",holder,"TOPLEFT",0,-62/scale)
            height=62+preview:GetHeight()*scale+10
        end
        U.Place(window,holder,0,height,190,32)
        height=height+40
        holder:SetSize(space,height)
        if beside then
            local body=parent:GetParent()
            U.Place(holder,body,fieldsWidth+20,0,space,height)
            local top,at=body:GetTop(),parent:GetTop()
            local used=top and at and top-at or 0
            parent:SetHeight(math.max(1,height-used))
        else
            U.Place(holder,parent,0,0,space,height)
            parent:SetHeight(height)
        end
    end
    -- the page's own position is known only after the settings above it have been laid out
    local function Queue() if parent:IsVisible() then C_Timer.After(0,function() if parent:IsVisible() then Arrange() end end) end end
    parent:HookScript("OnShow",function()
        if preview then preview:Redraw() end
        note:SetText("Sample items. These buttons never buy anything.")
        Queue()
    end)
    parent:HookScript("OnHide",CloseRestockPreview)
    U.OnRefresh(parent,Queue)
    w.review.restockPreviewButton=function(what)
        w:SelectCombatTab("appearance")
        if not preview then return false end
        note:SetText(what=="cancel" and "Preview only: a real question would close without buying."
            or "Preview only: Purchase would buy the listed items. Nothing was bought.")
        return true
    end
    Arrange()
    return parent:GetHeight()
end

local function Restock(w)
    local fieldWidth=w.width-24
    local fieldsWidth=fieldWidth>=900 and math.max(520,math.min(840,fieldWidth-PREVIEW_WIDTH-20)) or fieldWidth
    Workspace(w,{
        pages={"restock","restockItems"},defaultTab=w.page=="restockItems" and "items" or "behavior",
        maxFieldWidth=math.min(840,fieldsWidth),
        tabs={
            {key="behavior",label="Purchases",build=AutoBuyingNotice,buildFirst=true,groups={
                Group("Merchant restocking","Vendor restocking","Keep supplies at their target quantities in carried bags. Purchase priority determines spending when gold is limited."),
                Group("Supply list","Restock items"),
            }},
            {key="items",label="Supply list",build=RestockList},
            {key="appearance",label="Confirmation Appearance",groups={Group("Confirmation window","Question window appearance","The window that asks before restocking. Changes show in the preview as you make them.")},
                build=function(parent,width) return ConfirmationPreview(parent,width,w,math.min(width,fieldsWidth)) end},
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
