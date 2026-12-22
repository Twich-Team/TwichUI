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

S.Register("auction",function(w)
    Workspace(w,{
        tabs={
            {key="assist",label="Overview",ids=StatusIds("auction","Pricing and totals explained"),groups={
                {title="Sell from your bags",description="Select an item at an auctioneer, check its price and post it yourself. A listing below known vendor value requires confirmation.",rows={"auctionPosting"}},
                {title="Collected mail gold",description="See a private chat total for money received when you close the mailbox. Fees and deposits aren't deducted, and the total is reset for each visit.",rows={"mailGoldSummary"}},
            },build=StatusCards("auction","Pricing and totals explained")},
        },
    })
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

local function Restock(w)
    Workspace(w,{
        pages={"restock","restockItems"},defaultTab=w.page=="restockItems" and "items" or "behavior",
        tabs={
            {key="behavior",label="Purchases",build=AutoBuyingNotice,buildFirst=true,groups={
                Group("Merchant restocking","Vendor restocking","Keep supplies at their target quantities in carried bags. Purchase priority determines spending when gold is limited."),
                Group("Supply list","Restock items"),
            }},
            {key="items",label="Supply list",build=RestockList},
            {key="appearance",label="Purchase review",groups={Group("Purchase question appearance","Question window appearance","Use the live sample button to inspect the confirmation window with made-up items.")},build=function(parent)
                parent:HookScript("OnHide",CloseRestockPreview)
                return 1
            end},
        },
    })
    w.combatTabByRoute={restock="behavior",restockItems="items"}
    local browse,drag,add,sample=w.review.openPicker,w.review.drag,w.review.restockAdd,w.review.collectionSample
    w.review.openPicker=function(...) w:SelectCombatTab("items");return browse(...) end
    w.review.drag=function(...) w:SelectCombatTab("items");return drag(...) end
    w.review.restockAdd=function(...) w:SelectCombatTab("items");return add(...) end
    w.review.restockSample=function() w:SelectCombatTab("items");return sample() end
    w.review.restockPreview=function()
        w:SelectCombatTab("appearance")
        local prompt=R.RestockPrompt
        if not prompt then return false end
        if not prompt.IsPreview() then prompt.TogglePreview() end
        return prompt.IsPreview()
    end
    w:HookScript("OnHide",CloseRestockPreview)
end
S.Register("restock",Restock)
S.Register("restockItems",Restock)
