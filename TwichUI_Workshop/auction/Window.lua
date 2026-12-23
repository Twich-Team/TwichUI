-- One lazy five-page shell for standalone preview and Host-owned auctioneer mode.
-- Native geometry/session lifecycle belongs exclusively to AuctionHost.
local R, W = TwichUI, TwichUI.Workshop
local Legacy = W.UI
local Q, C = R.QuietForged, R.DesignComponents
local UI = Q and setmetatable({}, { __index = Legacy }) or Legacy
local A = { pages = {}, views = {}, nav = {}, Style = UI }
W.AuctionUI = A

-- The auction consumer retains Workshop's row/data contracts and uses the
-- approved shared artwork and typography on its own frames.
if Q then
    function UI.Init()
        Legacy.Init()
        UI.K = setmetatable({
            text = Q.Color("bodyText"), textDim = Q.Color("supportText"),
            bronzeText = Q.Color("accentText"), bronzeLo = Q.Color("separator"),
            bronze = Q.Color("frameAccent"), stone = Q.Color("supportText"),
            sage = Q.Color("success"), danger = Q.Color("error"),
        }, { __index = Legacy.K })
        UI.L = setmetatable({}, { __index = Legacy.L })
        UI.CL = setmetatable({}, { __index = Legacy.CL })
        function UI.L.EditBox(parent, width, height)
            local field = CreateFrame("EditBox", nil, parent)
            field:SetSize(width, height or 28); field:SetAutoFocus(false)
            field:SetTextInsets(8, 8, 0, 0)
            field:SetScript("OnEscapePressed", field.ClearFocus)
            field:SetScript("OnEnterPressed", field.ClearFocus)
            field:HookScript("OnHide", field.ClearFocus)
            Q.Input(field)
            return field
        end
        function UI.CL.Dress(frame, kind)
            if kind == "field" then Q.Input(frame) else Q.Button(frame, kind) end
        end
        function UI.CL.Font(fs, size, _, role)
            local r,g,b,a = fs:GetTextColor()
            Q.Font(fs, role == "serif" and "sectionTitle" or "body", size)
            if r then fs:SetTextColor(r,g,b,a) end
            return fs
        end
        function UI.CL.ScrollRail(scroll)
            Q.Scroll(scroll,{shared=true})
            local bar=scroll.ScrollBar
            if not bar then return end
            local total
            local function Fit()
                local visible=scroll:GetHeight()
                local length=total or visible+(scroll:GetVerticalScrollRange() or 0)
                if visible<=0 then return end
                bar:SetMetrics(length,visible,scroll:GetVerticalScroll())
            end
            scroll:HookScript("OnSizeChanged",Fit)
            scroll:HookScript("OnScrollRangeChanged",Fit)
            return function(length) total=length; Fit() end
        end
    end
    function UI.Text(parent, size, color, role, layer)
        local fs = parent:CreateFontString(nil, layer or "OVERLAY")
        size = size or 15
        local heading = role == "serif"
        Q.Font(fs, heading and "sectionTitle" or role == "strong" and "controlLabel" or size <= 12 and "supporting" or "body", size)
        UI.Paint(fs, color or UI.K.text)
        fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
        return fs
    end
    function UI.Panel(frame, kind) return Q.Panel(frame, kind == "canvas" and "well" or kind) end
    function UI.Popup(frame)
        return C.Floating(Q.Context(frame), frame:GetParent(), frame)
    end
    function UI.Rule(parent, alpha)
        local t = C.Fill(Q.Context(parent), parent, "separator", alpha or .65, "ARTWORK")
        t:ClearAllPoints(); t:SetHeight(1); return t
    end
    function UI.Hover(row, corner, variant)
        local skin = Q.Row(row, {managed=true,variant=variant})
        local rule = UI.Rule(row,.28); rule:SetPoint("BOTTOMLEFT", 2, 0); rule:SetPoint("BOTTOMRIGHT", -2, 0)
        return Legacy.Hover(row, corner, skin)
    end
    function UI.ItemIcon(parent, size)
        local frame, _, art = C.Icon(Q.Context(parent), parent, size, nil)
        frame.tex = art; art:Show()
        return frame
    end
    function UI.Button(parent, label, width, kind, click, height)
        local b = C.Button(Q.Context(parent), parent, label, width, kind == "danger" and "destructive" or kind or "secondary", click, height or 28)
        b.quietForgedDirect = true
        return b
    end
    function UI.DropButton(parent,width,click)
        local b=UI.Button(parent,"",width,"dropdown",click,32)
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT",10,0); b.text:SetPoint("RIGHT",-28,0)
        b.text:SetJustifyH("LEFT")
        local arrow=C.Art(Q.Context(b),b,"Controls/dropdown_chevron","OVERLAY")
        arrow:SetSize(16,12); arrow:SetPoint("RIGHT",-8,0)
        b.dropdownArrow=arrow
        return b
    end
    function UI.CategoryArrow(parent)
        local art=C.Art(Q.Context(parent),parent,"Controls/dropdown_chevron","OVERLAY")
        art:SetSize(11,8)
        function art:SetExpanded(on)
            self.expanded=on==true
            self:SetRotation(self.expanded and 0 or math.pi/2)
        end
        art:SetExpanded(false)
        return art
    end
    function UI.Segment(parent, label, width, click)
        local b = C.Tab and C.Tab(Q.Context(parent),parent,label,width,click,26) or UI.Button(parent,label,width,"secondary",click,26)
        function b:SetOn(on) self.on = on == true; self:SetSelected(self.on) end
        return b
    end
    function UI.Search(parent, width, height, placeholder)
        local field = UI.L.EditBox(parent, width, height)
        field.hint = Legacy.CL.SearchDecoration(field, placeholder)
        Q.Font(field.hint, "supporting", 14)
        return field
    end
    function UI.HeaderBand(parent,top,height)
        return C.HeaderSurface(Q.Context(parent),parent,top,height,4)
    end
    function UI.Head(parent, text, width, align)
        local fs = UI.Text(parent, 14, UI.K.textDim, "strong")
        Q.Font(fs,"tableHeader"); UI.Paint(fs,UI.K.textDim)
        fs:SetWidth(width); fs:SetJustifyH(align or "RIGHT"); fs:SetText(text); return fs
    end
    function UI.List(parent, rowH, make, minH, surface, slim)
        local list=Legacy.List(parent,rowH,make,minH,surface,slim,UI)
        local setData=list.SetData
        function list:SetData(rows,text,state)
            setData(self,rows,text)
            local loading=state=="loading" and #rows==0
            if loading and not self.loadingState then self.loadingState=C.DataState(Q.Context(parent),self.box) end
            if self.loadingState then self.loadingState:SetState(loading and "loading" or "ready","Loading…",text) end
            if loading then self.empty:Hide() end
        end
        return list
    end
    function UI.AdvancedMarketChart(parent,w,h) return Legacy.AdvancedMarketChart(parent,w,h,UI) end
    function UI.Switch(parent, label, click)
        local b
        b = C.Check(Q.Context(parent), parent, label, false, function() if click then click(b) end end, true, {externalState=true})
        b:SetSize(48,24); b.label = b.text
        b.label:ClearAllPoints(); b.label:SetPoint("RIGHT", b, "LEFT", -8, 0)
        local width = math.ceil((b.label:GetStringWidth() or 0) + 14)
        if b.SetHitRectInsets then b:SetHitRectInsets(-width, 0, -3, -3) end
        function b:SetOn(on) self.on = on == true; self:SetValue(self.on, true) end
        b:SetOn(false)
        return b
    end
    function UI.ChipSkin(chip,h)
        local skin = C.Slice(Q.Context(chip),chip,"Controls/button_neutral",h,"BACKGROUND"); skin:Tint(.85); return skin
    end
    function UI.Chip(parent,w,h) return Legacy.Chip(parent,w,h,UI) end
end
local root, active = nil, "browse"
local context, hostVisit = "preview", nil
local epoch, scheduled, renders = 0, false, 0
local refreshTimer
local initialized, lastError
local function Fault(where, err)
    initialized = nil
    lastError = tostring(err):sub(1, 1000)
    if context == "auctioneer" and R.AuctionHost then R.AuctionHost.ReplacementFailed(hostVisit, where) end
    R.Fault(where, err)
end
local function StopRefresh()
    if refreshTimer then refreshTimer:Cancel(); refreshTimer = nil end
    scheduled = false
end
local destinations = {
    { "browse", "Browse", "diagOverview", "Browse Auctions" },
    { "shopping", "Shopping", "npc:reagent-pouch", "Shopping List" },
    { "lists", "Lists", "npc:sealed-scroll", "Saved Lists" },
    { "sell", "Sell", "npc:gavel", "Sell Auctions" },
    { "owned", "My Auctions", "npc:leather-backpack", "My Auctions" },
}
local events = { "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }

function A.Register(key, def) A.pages[key] = def end
function A.Frame() return root end
function A.Mode() return active end
function A.Context() return context end
function A.Live() return context=="auctioneer" and R.AuctionHost and R.AuctionHost.DebugEnabled and R.AuctionHost.DebugEnabled() or false end
function A.IsShown() return root ~= nil and root:IsShown() end
function A.Page(key) return A.views[key] end
-- Bind only this window's controls, once. Pooled rows opt in when created;
-- page and dialog construction binds their remaining buttons and fields.
local sounded=setmetatable({}, {__mode="k"})
function A.MenuSound() if R.UIFeedback then R.UIFeedback.Play("select") elseif R.PlayMenuSound then R:PlayMenuSound() end end
function A.BindSound(frame)
    if sounded[frame] or not root or frame.quietForgedDirect then return end
    local parent=frame
    while parent and parent~=root do parent=parent:GetParent() end
    if parent~=root then return end
    local kind=frame:GetObjectType()
    if kind=="Button" or kind=="CheckButton" or kind=="EditBox" or kind=="Slider"
        or frame:GetScript("OnMouseDown") or frame:GetScript("OnMouseUp") then
        sounded[frame]=true
        frame:HookScript("OnMouseDown",A.MenuSound)
        if kind=="EditBox" then frame:HookScript("OnEnterPressed",A.MenuSound) end
    end
end
function A.BindSounds(frame)
    A.BindSound(frame)
    for _,child in ipairs({frame:GetChildren()}) do A.BindSounds(child) end
end
-- One passive indicator for the existing read/action controllers. The native
-- spinner animates only while visible; no polling, new timers or requests.
function A.UpdateBusy()
    if not root or not root.busy then return end
    local reads,actions=W.AuctionReads,W.AuctionActions
    local view=A.views[active]
    local waiting=actions and (actions.state=="waiting" or actions.state=="quoting" or actions.state=="refreshing")
    local fixture=context=="preview" and R.TestLab and view and view.visualReview and view.visualReview.state
    local text=fixture=="loading" and "Loading preview rows…"
        or fixture=="refresh" and "Refreshing preview rows…"
        or reads and reads.Pending()>0 and "Loading auctions…"
        or waiting and "Waiting for Auction House…"
        or view and view.planState=="planning" and "Checking crafting reservations…"
        or view and view.job and "Preparing results…"
    if not text and context=="auctioneer" and reads and reads.Available() and C_AuctionHouse
        and C_AuctionHouse.IsThrottledMessageSystemReady and not reads.Snapshot().throttle then
        text="Auction House busy…"
    end
    if active=="browse" and view and view.refreshIndicator and view.refreshIndicator:IsShown() then text=nil end
    root.busy:SetShown(text~=nil and text~=false)
    root.busy.text:SetText(text or "")
end
function A.Note(text)
    if not root then return end
    root.note:SetText((context == "auctioneer" and "TwichUI Auction House · " or "Preview · Replacement off · ") .. (text or "Transactions unavailable"))
    -- The footer line is gone; real messages go to chat, the idle status does not.
    if text and not text:find("Live search available",1,true) and R.Print then R.Print(text) end
end
function A.Schedule()
    if not A.IsShown() or scheduled then return end
    scheduled = true
    local mine = epoch
    refreshTimer = C_Timer.NewTimer(0.15, function()
        if mine ~= epoch then return end
        refreshTimer = nil
        scheduled = false
        A.Render()
    end)
end
local function Release(key, page)
    local def = A.pages[key]
    if not (page and page.built and def and def.Release) then return end
    local ok, err = pcall(def.Release, page)
    if not ok then R.Fault("auction preview cleanup", err) end
end
function A.Render()
    if not A.IsShown() then return false end
    local def, page = A.pages[active], A.views[active]
    if page and page.failed then return false end
    local ok, err = pcall(function()
        if A.UpdateDebug then A.UpdateDebug() end
        if A.UpdateReview then A.UpdateReview() end
        local fresh = W.Bridge.Freshness()
        root.marketChip.tipLines = fresh.tip
        -- Compact status in the header on every page: icon, state word and the loaded data's age.
        local age = fresh.age and fresh.age >= 0 and (fresh.age < 3600 and math.floor(fresh.age / 60) .. 'm' or fresh.age < 86400 and math.floor(fresh.age / 3600) .. 'h' or math.floor(fresh.age / 86400) .. 'd')
        local word = fresh.state == 'ready' and 'fresh' or fresh.state == 'aging' and 'aging' or fresh.state == 'stale' and 'stale'
            or fresh.state == 'unsupported' and 'unsupported' or fresh.state == 'unavailable' and 'not loaded' or 'age unknown'
        local icon = fresh.state == 'ready' and 'done' or (fresh.state == 'aging' or fresh.state == 'unknown') and 'current' or 'failed'
        if fresh.mismatch then word = 'files changed · reload'; icon = 'current' end
        root.marketChip:Set('Reference ' .. word .. (age and (' · ' .. age) or ''), icon, fresh.state == 'ready' and UI.K.text or UI.K.bronzeText)
        root.marketChip:SetShown(true)
        if not (def and def.Render and page and page.built and not page.failed) then error("page-not-ready", 0) end
        R.Perf.Call("auction.previewRender", def.Render, page)
        A.UpdateBusy()
        renders = renders + 1
        page.rendered = epoch -- only a completed render counts
    end)
    if not ok then
        if page then Release(active, page); page.failed = true; page:Hide() end
        root.failure:SetText("This page could not be displayed. Close the window and try again.")
        root.failure:Show()
        Fault("auction page render", err)
    end
    return ok
end
local function Page(key)
    if A.views[key] then return A.views[key].built and A.views[key] or nil end
    local page = CreateFrame("Frame", nil, root.content)
    page:SetAllPoints()
    page:Hide()
    A.views[key] = page
    local def = A.pages[key]
    if def then
        local ok, err = pcall(function() R.Perf.Call("auction.previewPageBuild", def.Build, page) end)
        if not ok then Fault("auction preview build", err); return nil end
    else
        local text = UI.Text(page, 16, UI.K.textDim)
        text:SetPoint("TOPLEFT", 12, -12); text:SetPoint("RIGHT", -12, 0)
        text:SetWordWrap(true)
        text:SetText((key == "browse" or key == "shopping") and "This page is being prepared. No auction actions are available." or
            "Preview only. This page belongs to a later milestone and has no auction actions.")
        page.placeholder = text
    end
    A.BindSounds(page)
    page.built = true
    return page
end
local function Go(key)
    if key=="market" then key="browse";if A.HideReview then A.HideReview() end end -- historical deep link
    local found
    for _, d in ipairs(destinations) do if d[1] == key then found = d end end
    if not found then return false end
    if not root then active = key; return true end
    if active~=key and A.HideReview then A.HideReview() end
    for other, page in pairs(A.views) do
        if other ~= key and page:IsShown() then
            Release(other, page)
            page:Hide()
        end
    end
    active = key
    if A.OnPage then A.OnPage(key) end
    root.heading:SetText(found[4])
    root.sub:SetText(key == "browse" and "Search stored observations and compare prices and market history." or
        key == "shopping" and "Gather what your existing Workshop queue and crafting plan still need." or key == "sell" and "Choose bag items, compare current listings and review a posting." or key == "owned" and "Track your active auctions, incoming payments and time remaining." or "Inspect stored market history, listing prices and observation coverage.")
    root.failure:Hide()
    local page = Page(key)
    if page then page.failed = nil; page:Show()
    else
        root.failure:SetText("This page could not be built. Reload the UI before trying again. Blizzard's Auction House is unchanged.")
        root.failure:Show()
    end
    for k, button in pairs(A.nav) do
        button.on = k == key
        if button.quietForgedRow then button.quietForgedRow:SetSelected(button.on) else button.sel:SetShown(button.on) end
        UI.Paint(button.text, button.on and UI.K.text or UI.K.textDim)
    end
    if page then return A.Render() end
    if context == "auctioneer" then R.AuctionHost.ReplacementFailed(hostVisit, "page-build-failed") end
    return false
end
function A.Go(key)
    local ok, result = pcall(Go, key)
    if not ok then Fault("auction page navigation", result); return false end
    return result
end
local function Band(frame)
    local CL = R.CraftLook
    CL.Tile(frame, "BACKGROUND", -4, "dark", 1, { 0.90, 0.94, 0.98 })
    CL.Tile(frame, "BACKGROUND", -3, "warm", 0.04, { 0.70, 0.83, 0.96 })
    CL.QuietTile(frame, "header", "BACKGROUND", -2)
end
-- Resize only this independent preview. Its minimum logical dimensions keep
-- the approved three-column layout usable; FitToScreen handles smaller screens.
function A.Resize(width, height)
    if not root or not W.Finite(width) or not W.Finite(height) then return false end
    R.Perf.Call("auction.previewResize", function()
        -- FitToScreen preserves at least 0.6 scale. Bound growth so that
        -- floor cannot push an enlarged window outside a narrow viewport.
        local maxW = math.max(1354, math.min(1920, math.floor((UIParent:GetWidth() - 48) / 0.6)))
        local maxH = math.max(850, math.min(1200, math.floor((UIParent:GetHeight() - 48) / 0.6)))
        root:SetSize(math.max(1354, math.min(maxW, math.floor(width + 0.5))),
            math.max(850, math.min(maxH, math.floor(height + 0.5))))
        R.FitToScreen(root)
        A.Schedule()
    end)
    return true
end
local function StopSizing()
    if root and root.resize then
        root.sizing = nil
        root.resize:SetScript("OnUpdate", nil)
    end
end
local function ResizeGrip()
    local grip = CreateFrame("Button", nil, root)
    root.resize = grip
    grip:SetSize(22,22); grip:SetPoint("BOTTOMRIGHT",-12,8)
    for x=0,2 do for y=0,2-x do
        local dot=UI.L.Solid(grip,"OVERLAY",UI.K.bronzeText,0.7)
        dot:SetSize(2,2);dot:SetPoint("BOTTOMRIGHT",-3-x*5,3+y*5)
    end end
    UI.Tip(grip,"Resize preview","Drag to resize. The approved layout keeps a minimum size and fits smaller screens by scaling.")
    grip:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then return end
        local scale=root:GetEffectiveScale()
        local x,y=GetCursorPosition()
        local left,top=root:GetLeft(),root:GetTop()
        if left and top then
            root:ClearAllPoints();root:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left,top)
        end
        root.sizing={x=x/scale,y=y/scale,w=root:GetWidth(),h=root:GetHeight(),since=0}
        grip:SetScript("OnUpdate",function(_,elapsed)
            if not root.sizing then return end
            if not IsMouseButtonDown("LeftButton") then StopSizing();return end
            local d=root.sizing
            d.since=d.since+elapsed
            if d.since<0.05 then return end
            d.since=0
            local px,py=GetCursorPosition()
            A.Resize(d.w+px/scale-d.x,d.h+d.y-py/scale)
        end)
    end)
    grip:SetScript("OnMouseUp",StopSizing)
end
local function Cleanup()
    local id = hostVisit
    context, hostVisit = "preview", nil
    epoch = epoch + 1; initialized = nil; StopRefresh(); StopSizing(); root:UnregisterAllEvents()
    for key, page in pairs(A.views) do
        Release(key, page)
    end
    if A.HideExtras then A.HideExtras() end
    if id and R.AuctionHost then R.AuctionHost.InterfaceHidden(id) end
end
local function Build()
    UI.Init()
    local CL, F, K = R.CraftLook, R.FrameLook, UI.K
    root = CreateFrame("Frame", "TwichUIAuctionPreview", UIParent)
    root:Hide(); root:SetSize(1354, 850); root:SetPoint("CENTER")
    root:SetFrameStrata("HIGH"); root:SetToplevel(true); root:EnableMouse(true)
    root:SetMovable(true); root:SetClampedToScreen(true)
    if root.SetDontSavePosition then root:SetDontSavePosition(true) end
    if Q then root.shell = Q.Window(root) else
    root.shell = F.Shell(root, { below = true, follow = true, legacy = true })
    if root.shell.grain then root.shell.grain:Hide() end
    CL.Tile(root.shell, "BACKGROUND", -4, "dark", 1, { 0.90, 0.94, 0.98 }):SetAllPoints(root.shell.interior)
    CL.QuietTile(root.shell, "outer", "BACKGROUND", -3):SetAllPoints(root.shell.interior)
    CL.LegacyRails(root.shell, false); root.frameArt = CL.Frame(root.shell)
    end
    local header = CreateFrame("Frame", nil, root)
    header:SetPoint("TOPLEFT", 10, -10); header:SetPoint("TOPRIGHT", -10, -10); header:SetHeight(42)
    if Q then
        local rule = UI.Rule(header); rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT")
    else Band(header); root.shell:Groove():Place(header, "BOTTOM", 0, 0, 0) end
    header:EnableMouse(true); header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() root:StartMoving() end)
    header:SetScript("OnDragStop", function() root:StopMovingOrSizing() end)
    local crest = header:CreateTexture(nil, "ARTWORK")
    crest:SetSize(32, 32); crest:SetPoint("LEFT", 10, 0); UI.Art(crest, "npc:balance-scales", 32)
    root.brand = UI.Text(header, Q and 25 or 20, K.text, "serif")
    root.brand:SetPoint("LEFT", crest, "RIGHT", 10, 0); root.brand:SetText("TwichUI")
    root.title = UI.Text(header, Q and 25 or 20, K.bronzeText, "serif")
    root.title:SetPoint("LEFT", root.brand, "RIGHT", 8, 0); root.title:SetText("Auction House")
    if Q then Q.Font(root.brand,"windowTitle"); Q.Font(root.title,"windowTitle"); UI.Paint(root.title,K.bronzeText) end
    root.busy=CreateFrame("Frame",nil,header)
    root.busy:SetSize(240,28);root.busy:SetPoint("LEFT",root.title,"RIGHT",18,0);root.busy:EnableMouse(false)
    root.busy.spinner=Q and C.Loading(Q.Context(root),root.busy,22) or CreateFrame("Frame",nil,root.busy,"SpinnerTemplate")
    root.busy.spinner:SetSize(22,22);root.busy.spinner:SetPoint("LEFT");root.busy.spinner:EnableMouse(false)
    root.busy.text=UI.Text(root.busy,13,K.bronzeText)
    root.busy.text:SetPoint("LEFT",root.busy.spinner,"RIGHT",8,0)
    root.busy:Hide()
    root.close = Q and C.CloseButton(Q.Context(root),header,function() root:Hide() end) or F.Close(header,function() root:Hide() end)
    if not Q then root.close:SetSize(24,24);CL.Control(root.close) end
    root.close:SetPoint("RIGHT",-10,0)
    root.blizzard = UI.Button(header, "Blizzard Auction House", 190, "secondary", function()
        if context == "auctioneer" then R.AuctionHost.ToBlizzard()
        else
            root:Hide()
            R.Print("Auction House replacement is not enabled. Preview closed; Blizzard's Auction House is unchanged.")
        end
    end, 26)
    root.blizzard:SetPoint("RIGHT", root.close, "LEFT", -10, 0)
    root.debug=UI.Button(header,"Debug",70,"secondary",function() if A.ToggleDebug then A.ToggleDebug() end end,26)
    root.debug:SetPoint("RIGHT",root.blizzard,"LEFT",-10,0);root.debug:Hide()
    UI.TipFn(root.blizzard, "Blizzard Auction House", function()
        return context == "auctioneer" and "Return to Blizzard's Auction House during this visit."
            or "Closes only the preview. Visit an auctioneer normally to use Blizzard's window."
    end)
    local nav = CreateFrame("Frame", nil, root)
    nav:SetPoint("TOPLEFT", 10, -62); nav:SetPoint("BOTTOMLEFT", 10, 10); nav:SetWidth(150)
    UI.Panel(nav, "espresso"); root.nav = nav
    for i, d in ipairs(destinations) do
        local key = d[1]
        local b = CreateFrame("Button", nil, nav)
        b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 42); b:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 42); b:SetHeight(38)
        if not Q then CL.NavItem(b) end
        b.art = b:CreateTexture(nil, "ARTWORK"); b.art:SetSize(24, 24); b.art:SetPoint("LEFT", 8, 0); UI.Art(b.art, d[3], 24)
        b.text = UI.Text(b, Q and 17 or 15, K.text, "serif"); b.text:SetPoint("LEFT", 38, 0); b.text:SetPoint("RIGHT", -8, 0); b.text:SetText(d[2])
        if Q then Q.Row(b,{variant="navigation"}) end
        b:SetScript("OnClick", function() A.Go(key) end)
        A.nav[key] = b
    end
    local mark = nav:CreateTexture(nil, "ARTWORK")
    mark:SetSize(100, 100); mark:SetPoint("BOTTOM", 0, 16); UI.Art(mark, "npc:balance-scales", 100); mark:SetAlpha(0.32)
    root.heading = UI.Text(root, 24, K.text, "serif")
    root.heading:SetPoint("TOPLEFT", 174, -62); root.heading:SetPoint("RIGHT", -24, 0)
    root.sub = UI.Text(root, 14, K.textDim)
    root.sub:SetPoint("TOPLEFT", 175, -94); root.sub:SetPoint("RIGHT", -24, 0)
    -- Page titles were removed to give the content the vertical space; the
    -- strings stay set (hidden) for diagnostics and tests.
    root.heading:Hide(); root.sub:Hide()
    root.content = CreateFrame("Frame", nil, root)
    root.content:SetPoint("TOPLEFT", 172, -62); root.content:SetPoint("BOTTOMRIGHT", -20, 12)
    root.failure = UI.Text(root, 16, K.bronzeText)
    root.failure:SetPoint("TOPLEFT", root.content, "TOPLEFT", 14, -14); root.failure:SetPoint("RIGHT", root.content, "RIGHT", -14, 0)
    root.failure:SetWordWrap(true); root.failure:Hide()
    root.note = UI.Text(root, 12, K.textDim)
    root.marketChip=UI.Chip(header,210,22)
    root.marketChip.maxW=220
    root.marketChip:SetPoint('RIGHT',root.blizzard,'LEFT',-10,0)
    UI.TipFn(root.marketChip,'External price reference',function()
        local fresh=W.Bridge.Freshness()
        local function Span(sec)
            local m=math.floor(sec/60)
            if m<2 then return 'just now' elseif m<90 then return m..' minutes ago' end
            local h=math.floor(m/60)
            if h<48 then return h..(h==1 and ' hour ago' or ' hours ago') end
            local d=math.floor(h/24);return d..' days ago'
        end
        local lines={}
        lines[1]='External observed prices. This is not live Auction House freshness.'
        if fresh.state=='ready' then lines[1]='External observations are fresh; live offers require a current search.'
        elseif fresh.state=='aging' then lines[1]='External observations are aging; live offers require a current search.'
        elseif fresh.state=='stale' then lines[1]='External observations are old; live offers require a current search.'
        elseif fresh.state=='unsupported' then lines[1]='This Market data needs a newer TwichUI.'
        elseif fresh.state=='unavailable' then lines[1]='No Market data is loaded.'
        else lines[1]='Price age could not be read.' end
        if fresh.age and fresh.age>=0 then lines[#lines+1]='Prices from '..Span(fresh.age)..'.' end
        lines[#lines+1]='The server updates about every hour; the companion app checks every 30 minutes.'
        if fresh.mismatch then lines[#lines+1]='Newer data was found. Click here to reload and use it.'
        elseif fresh.state=='ready' then lines[#lines+1]='Nothing to do.'
        elseif fresh.state=='unavailable' or fresh.state=='unsupported' then lines[#lines+1]='Run the TwichUI companion app, then click here to reload.'
        else lines[#lines+1]='Make sure the companion app is running, then click here to reload.' end
        return table.concat(lines,'\n')
    end)
    root.marketChip:SetScript('OnMouseUp',function(_,button) if button=='LeftButton' then W.Bridge.RequestReload() end end)
    root.note:SetPoint("BOTTOMLEFT",24,12); root.note:SetPoint("RIGHT", -24, 0); root.note:Hide()
    root.note:SetText("Standalone preview  •  Replacement off  •  Transactions unavailable")
    root:SetScript("OnEvent", function()
        local ok, err = pcall(function() StopSizing(); R.FitToScreen(root); A.Schedule() end)
        if not ok then Fault("auction window layout", err) end
    end)
    root:HookScript("OnShow", function()
        epoch = epoch + 1; StopRefresh(); initialized = nil
        local ok, err = pcall(function()
            R.FitToScreen(root)
            for _, event in ipairs(events) do root:RegisterEvent(event) end
            if A.Go(active) then initialized = epoch end
            if context == "preview" and A.EnsureNavigation then A.EnsureNavigation(epoch) end
        end)
        if not ok then Fault("auction window show", err) end
    end)
    root:HookScript("OnHide", Cleanup)
    ResizeGrip()
    A.BindSounds(root)
    A.ready = true
    if UISpecialFrames then tinsert(UISpecialFrames, "TwichUIAuctionPreview") end
end
-- Build hidden before Host leases any native geometry. No query or
-- Market load is required. Page objects remain pooled across switches/visits.
function A.Prepare()
    if not W.Active() then return false, "EXPERIMENTAL_OFF" end
    if InCombatLockdown and InCombatLockdown() then return false, "COMBAT" end
    if not root then R.Perf.Call("auction.previewBuild", Build) end
    if not A.ready then return false, "INCOMPLETE" end
    return Page("browse") ~= nil
end
function A.ShowIntegrated(id)
    local h = R.AuctionHost
    if not h or not h.IsCurrent(id) or h.Snapshot().state ~= "preparing" then return false end
    if A.IsShown() then A.Hide() end
    context, hostVisit = "auctioneer", id
    initialized, lastError = nil, nil
    active = "browse" -- switching never implicitly selects/loads an external Market
    A.Note("Live search available; transaction permissions are shown per action")
    -- Only our own root is positioned; foreign parent/ancestor state is never changed.
    if root:GetParent() ~= UIParent then return false end
    root:ClearAllPoints(); root:SetPoint("CENTER", UIParent, "CENTER")
    root:SetFrameStrata("HIGH"); root:Raise()
    root:Show()
    return context == "auctioneer" and A.Presentation().usable
end
-- Passive health check shared with Host's commit and watchdog. A Show callback
-- can be swallowed by the client: require its completion and a render receipt.
function A.Presentation()
    local h = R.AuctionHost
    local s = h and h.Presentation and h.Presentation(root, true) or { usable = false, why = "missing-host" }
    local page = A.views[active]
    s.initialized = initialized == epoch
    s.browse = A.views.browse and A.views.browse.built or false
    s.rendered = page and page.rendered == epoch or false
    s.error = lastError
    if not A.ready or not root or root:GetParent() ~= UIParent or s.strata ~= "HIGH" or not s.initialized or not s.rendered
        or not page or page.failed or not page:IsVisible() or page:GetAlpha() <= 0
        or not root.content:IsVisible() or root.content:GetAlpha() <= 0 or root.failure:IsShown() then
        s.usable, s.why = false, "render-incomplete"
    end
    -- The left navigation must be usable too, not just the page.
    if s.usable and A.EnsureNavigation then
        local ok, why = A.EnsureNavigation(epoch)
        if not ok then s.usable, s.why, s.navigation = false, "navigation-unusable", why end
    end
    return s
end
function A.Show(initialMode)
    if not W.Active() then return false, "EXPERIMENTAL_OFF" end
    if InCombatLockdown and InCombatLockdown() then return false, "COMBAT" end
    -- A preview request while integrated is already open must not detach Host.
    if context == "auctioneer" then return true end
    if not root then R.Perf.Call("auction.previewBuild", Build) end
    if not A.ready then return false, "INCOMPLETE" end
    context, hostVisit = "preview", nil
    root.debug:Hide()
    A.Note()
    active = initialMode == "market" and "market" or "browse"
    if root:IsShown() then A.Go(active) else root:Show() end
    return true
end
function A.Hide()
    if not root then return end
    if root:IsShown() then root:Hide() else Cleanup() end
end
function A.Snapshot()
    local pages, listeners, rows, results, jobs, timers = 0, 0, 0, 0, 0, refreshTimer and 1 or 0
    for _ in pairs(A.views) do pages = pages + 1 end
    if A.IsShown() then listeners = #events end
    for _, p in pairs(A.views) do
        if p.list then rows = rows + #p.list.rows end
        results = results + #(p.rows or {})
        if p.job then jobs = jobs + 1 end
        if p.clock then timers=timers+1 end
        if A.IsShown() and p.listening then listeners = listeners + (p.eventCount or 2) end
    end
    local out={ timers = timers, reads = W.AuctionReads and W.AuctionReads.Pending() or 0, liveResults = W.AuctionReads and W.AuctionReads.snapshot and #W.AuctionReads.snapshot.rows or 0, shown = A.IsShown() and 1 or 0, pages = pages, events = listeners, rows = rows, results = results, jobs = jobs, subscriptions = (W.Strategy.ListenerCount and W.Strategy.ListenerCount() or 0) + (W.Storage.ListenerCount and W.Storage.ListenerCount() or 0), renders = renders, sizing = root and root.sizing and 1 or 0 }
    for k,v in pairs(W.AuctionBrowseData and W.AuctionBrowseData.Stats() or {}) do out["catalog_"..k]=v end
    return out
end
