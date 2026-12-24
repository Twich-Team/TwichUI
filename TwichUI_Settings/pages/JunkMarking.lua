-- Independent feature settings; Workshop provides item advice, not navigation.
local R=TwichUI
local K=R.SettingsKit
local function Launcher() return R.WorkshopLauncher end
local function Loaded() return Launcher() and Launcher().Enabled() and Launcher().Loaded() end

local function Status()
    if not Launcher().VendorJunkEnabled() then return "Off" end
    if not Loaded() then return "Waiting for Item Advisor" end
    local ej=R.EllesmereJunk
    local status=ej and ej.Status() or "not-ready"
    return status=="ready" and "On" or (ej and ej.REASONS[status] or "EllesmereUI Bags is unavailable.")
end

-- Read-only collection; selecting a saved rule directs the existing draft
-- editor to that index. Rule changes still go through its Save transaction.
local workspace
local function Workspace()
    if workspace then return workspace end
    local C,Q = R.DesignComponents,R.QuietForged
    local host = CreateFrame("Frame")
    if not (C and Q and Q.Context) then return host end
    local ctx = Q.Context(host)
    workspace = host
    local title = C.Text(ctx,host,"sectionTitle","Your marking rules")
    title:SetPoint("TOPLEFT",6,-2)
    local inspector = C.Panel(ctx,host)
    inspector:SetPoint("TOPRIGHT",0,-28)
    local name = C.Text(ctx,inspector,"sectionTitle","Rule details")
    name:SetPoint("TOPLEFT",12,-10)
    name:SetPoint("TOPRIGHT",-12,-10)
    local detail = C.Text(ctx,inspector,"body","")
    detail:SetPoint("TOPLEFT",12,-38)
    detail:SetPoint("TOPRIGHT",-12,-38)
    detail:SetWordWrap(true)
    detail:SetHeight(104)
    detail:SetJustifyV("TOP")
    inspector:EnableMouse(true)
    R.Interact.Tip(inspector,"Rule details",function() return detail:GetText() end)
    local selected, rules, held
    local edit = C.Button(ctx,inspector,"Edit rule…",142,"primary",function()
        if not selected or not R.JunkBuilder then return end
        if R.JunkBuilder.Shown() then R.JunkBuilder.Select(selected) else R.JunkBuilder.Open(selected) end
    end)
    edit:SetPoint("BOTTOMLEFT",12,12)
    local all = C.Button(ctx,host,"Open rule builder…",172,"secondary",function()
        if R.JunkBuilder then R.JunkBuilder.Open() end
    end)
    all:SetPoint("TOPRIGHT",0,0)
    local function Choose(item)
        selected = item and item.id
        local rule = selected and rules[selected]
        name:SetText(item and item.name or "Rule details")
        detail:SetText(rule and Launcher().JunkTree.Summary(Launcher().JunkTree.Effective(rule)) or
            (held and "Rules are held for a newer version." or "Select a rule, or open the rule builder to start a new one."))
        edit:SetEnabled(rule ~= nil and not held)
    end
    local list = C.Table(ctx,host,{
        {key="name",label="Rule",fraction=3,min=130},
        {key="on",label="Status",fraction=1,min=70},
    },4,Choose)
    list:SetPoint("TOPLEFT",0,-28)
    local function Refresh()
        rules,held = Launcher().JunkRules()
        local items = {}
        for i, rule in ipairs(rules) do
            local label = rule.name or rule.kind or "Rule"
            items[#items+1] = {id=i,name=label:gsub("^%l",string.upper),on=rule.on and "On" or "Off"}
        end
        list:SetItems(items)
        list:SetSelection(selected and items[selected] and selected or (items[1] and 1))
        all:SetEnabled(not held and R.JunkBuilder ~= nil)
    end
    host.list, host.detail, host.edit = list, detail, edit
    host.Refresh = Refresh
    host:HookScript("OnShow",Refresh)
    host:HookScript("OnSizeChanged",function(self)
        local width = math.max(1,self:GetWidth())
        local side = math.floor(width*.42)
        inspector:SetSize(side,math.max(192,list:GetHeight()))
        list:SetWidth(math.max(1,width-side-12))
    end)
    if R.Profiles and R.Profiles.OnChange then R.Profiles.OnChange(function()
        selected = nil
        if host:IsVisible() then Refresh() end
    end) end
    Refresh()
    return host
end

K.Page({key="junkMarking",name="Junk marking",icon="vendors",group="everyday",order=45.5,
    description="Choose which items are marked as junk using your own rules.",
    keywords="junk rules rule builder conditions templates quality gear upgrade ignore never mark protections bags vendor",
    when=function() return Launcher()~=nil end,
    host=Workspace, hostHeight=function()
        if workspace then
            workspace.Refresh()
            return 28 + math.max(192,workspace.list:GetHeight())
        end
        return 1
    end,
    overview={label="Junk marking",tip="Mark selected Advisor Vendor recommendations in EllesmereUI Bags.",
        status=Status},
    build=function()
        K.Header("Junk marking", "Enable marking only when your rules are ready. Marked items can be sold by EllesmereUI.")
        local junk=K.ProxyToggle("workshopVendorJunk", "Mark items as junk",
            "Off by default. Marks carried items that match your junk rules. The Workshop Vendor condition waits for the complete Advisor evaluation for every carried copy. Requires EllesmereUI Bags and its Junk Marker. Marks apply to every copy of an item ID across your account, including future copies. EllesmereUI may sell them through Auto Sell Junk or its Sell Junk button. Workshop corrects its own marks when their rules no longer match and withholds automatic selling while their evaluation is pending or disabled. Older and manual marks stay under your control; use EllesmereUI's junk coin to change them. Workshop respects manual unmarking for the rest of the session and leaves custom categories alone. Workshop itself sells nothing. Uses the Item Advisor service. Use Load Item Advisor below once; enabled junk marking loads the authorized service on future logins.", false,
            function() return Launcher().VendorJunkEnabled() end,
            function(on) Launcher().SetVendorJunkEnabled(on) end)
        K.Button("Item Advisor service", "Load Item Advisor (Experimental)", function()
            local ok,why=Launcher().SetEnabled(true)
            if ok then ok,why=Launcher().Load() end
            if not ok then R.Print("Junk marking: "..Launcher().Explain(why)) end
            K.RefreshOverview()
        end,"Load the Workshop Advisor dependency without opening Workshop or starting a scan. Junk marking remains controlled here. Your enabled junk feature loads this dependency on future logins.")
        K.Status("Junk marking",Status)

        K.Header("Marking rules")
        K.Status("Your rules",function()
            local rows,held=Launcher().JunkRules()
            if held then return "Held for a newer version" end
            local on=0
            for _,rule in ipairs(rows) do if rule.on then on=on+1 end end
            return ("%d of %d on"):format(on,#rows)
        end)
        K.Button("Marking rules", "Open the rule builder", function()
            if R.JunkBuilder then R.JunkBuilder.Open() end
        end,"Edit and test rules. Only Save changes a rule.")

        K.Header("Protections", "Protections can prevent an item from being marked, and they always win over a rule. The Cozy Sleeping Bag, quest items and keys are always protected.")
        K.Button("Never mark items", "Choose from bags / drop item", function() R.WorkshopJunkSettings.Open() end,
            "Choose bag items or drop them into the ignore area. The list is shared across your account and covers every copy of each item ID. This prevents new Workshop marks; remove existing junk marks in EllesmereUI.")
        K.Status("Never mark list", function() return #Launcher().JunkIgnoreList().." items · Cozy Sleeping Bag always protected" end)
    end,
})
