-- The HUD is opt-in. Unlock handoff saves
-- positions separately from the authored layout and provider settings.
local R = TwichUI
local D = R.Databars
local C = R.DesignComponents
local Anchors, Context = R.Experience.Anchors, R.Experience.Context
local U = R.Unlock
local host, authored
local views, byID, registered = {}, {}, {}
local KEY = "databars"
local pending, reviewLease
local Resize
local function UI() return TwichUIDB and TwichUIDB.ui end
local function Locked() return InCombatLockdown and InCombatLockdown() end

local function CombatEnded()
    R:Off("PLAYER_REGEN_ENABLED", CombatEnded)
    local work = pending
    pending = nil
    if work then work() end
end

local function Defer(work)
    if not pending then R:On("PLAYER_REGEN_ENABLED", CombatEnded) end
    if not pending or work == D.Refresh then pending = work end
end

local groups = { money = "gold", bags = "inventory", item_quantity = "inventory", xp = "experience",
    watched_reputation = "reputation", mail = "mail" }
local function Destination(node)
    if node.provider == "currency" and node.currencyID then return "datatext.currency." .. node.currencyID end
    local name = groups[node.provider]
    return name and ("datatext." .. name)
end

local function ActiveFrame(barID, nodeID)
    local view = byID[barID]
    local node = view and view:Find(nodeID)
    local frame = node and node.frame
    if frame and frame:IsVisible() and frame:GetEffectiveAlpha() > 0 then return frame end
end

local function RegisterAnchors()
    Anchors.Release(D)
    local canonical = {}
    for _, bar in ipairs(authored.bars) do
        for _, node in ipairs(bar.instances) do
            local name = Destination(node)
            if name then
                local barID, nodeID = bar.id, node.id
                local function Frame() return ActiveFrame(barID, nodeID) end
                Anchors.Register(name .. "." .. nodeID:gsub("-", "_"), { owner = D, get = Frame })
                canonical[name] = canonical[name] or {}
                -- Prefer the bags summary to any selected item when both are visible.
                local choices = canonical[name]
                if node.provider == "bags" then table.insert(choices, 1, Frame) else choices[#choices + 1] = Frame end
            end
        end
    end
    for name, choices in pairs(canonical) do
        Anchors.Register(name, { owner = D, get = function()
            for _, resolve in ipairs(choices) do
                local frame = resolve()
                if frame then return frame end
            end
        end })
    end
end

local nativeActionBars = { "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight",
    "MultiBarLeft", "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7",
    "EABBar_MainBar", "EABBar_Bar2", "EABBar_Bar3", "EABBar_Bar4", "EABBar_Bar5",
    "EABBar_Bar6", "EABBar_Bar7", "EABBar_Bar8", "EABBar_Bar9", "EABBar_Bar10" }

-- Reserve known visible controls at the dock. The effective inset is never written to Unlock.
function D.DockInset(dock, railHeight)
    local margin = R.DesignTheme.Tokens.spacing.sm
    local height = UIParent:GetHeight()
    local top = D.Number(UIParent:GetTop()) or height
    local bottom = top - height
    local inset = 0
    local function Bounds(frame)
        if not (frame and frame:IsVisible()) then return end
        local frameTop, frameBottom = D.Number(frame:GetTop()), D.Number(frame:GetBottom())
        local scale = D.Number(frame:GetEffectiveScale())
        if not (frameTop and frameBottom and scale) then return end
        scale = scale / UIParent:GetEffectiveScale()
        if dock == "bottom" then return frameBottom * scale - bottom, frameTop * scale - bottom end
        return top - frameTop * scale, top - frameBottom * scale
    end
    for id = 1, 32 do
        local near, far = Bounds(_G["EllesmereUIDataBarsBar" .. id])
        if near and near <= margin and far > 0 and far < height / 6 then inset = math.max(inset, far + margin) end
    end
    if dock == "bottom" and railHeight then
        local bands = {}
        local function Add(frame)
            local near, far = Bounds(frame)
            if near and far > 0 and far < height / 4 then bands[#bands + 1] = { near, far } end
        end
        for _, name in ipairs(nativeActionBars) do Add(_G[name]) end
        for _, frame in pairs(R.ActionBarFrames and R.ActionBarFrames.headers or {}) do Add(frame) end
        table.sort(bands, function(a, b) return a[1] < b[1] end)
        for _, band in ipairs(bands) do
            if band[1] >= inset + railHeight + margin then break end
            if band[2] > inset then inset = band[2] + margin end
        end
    end
    return inset
end

function D.DefaultTop() return D.DockInset("top") end

function D.VisibleHUD()
    if host and host:IsVisible() then
        for _, view in ipairs(views) do
            if view.frame:IsVisible() then return view end
        end
    end
end

-- The scratch view owns its own providers. The gameplay HUD remains shown and
-- subscribed; the lease only suppresses its pixels and input while capturing.
function D.BeginHUDReview(onInterrupted)
    if reviewLease or Locked() then return end
    local lease = { alpha = host and host:GetAlpha() or 1 }
    local Interrupt
    local function Release()
        if reviewLease ~= lease then return end
        reviewLease = nil
        if lease.timer then lease.timer:Cancel() end
        R:Off("PLAYER_LEAVING_WORLD", Interrupt)
        R:Off("PLAYER_REGEN_DISABLED", Interrupt)
        if host then host:SetAlpha(lease.alpha) end
        for _, view in pairs(byID) do view:SetInputSuspended(false) end
    end
    function Interrupt()
        if reviewLease ~= lease then return end
        Release()
        if onInterrupted then onInterrupted() end
    end
    lease.release = Release
    reviewLease = lease
    R:On("PLAYER_LEAVING_WORLD", Interrupt)
    R:On("PLAYER_REGEN_DISABLED", Interrupt)
    lease.timer = C_Timer.NewTimer(90, Interrupt)
    if host then host:SetAlpha(0) end
    for _, view in pairs(byID) do view:SetInputSuspended(true) end
    return Release
end

function D.ReviewHUDState()
    local ui = UI()
    return { layout = ui and ui.databars, positions = ui and ui.databarPositions, profile = R.Profiles.Current(),
        enabled = R:Enabled(KEY), shown = host and host:IsShown() or false, alpha = host and host:GetAlpha() }
end

function D.RecoverHUD()
    if reviewLease then reviewLease.release() end
    if R:Enabled(KEY) and (not host or not host:IsShown()) then D.Refresh() end
end

local function Default(bar, index)
    local spacing = R.DesignTheme.Tokens.spacing
    local top = D.DefaultTop()
    if index ~= 1 or not D.Layout.HasHorizontalCenterpiece(bar) then top = math.max(spacing.sm, top) end
    return 0, top + (index - 1) * spacing.xxl
end

local function IncludeEdge(frame, top, bottom, width, margin, leftInset, rightInset)
    if not (frame and frame:IsVisible()) then return leftInset, rightInset end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, right = D.Number(frame:GetLeft()), D.Number(frame:GetRight())
    local frameTop, frameBottom = D.Number(frame:GetTop()), D.Number(frame:GetBottom())
    if not (left and right and frameTop and frameBottom) then return leftInset, rightInset end
    if frameTop * scale <= bottom or frameBottom * scale >= top then return leftInset, rightInset end
    local origin = D.Number(UIParent:GetLeft()) or 0
    left, right = left * scale - origin, right * scale - origin
    if left >= width / 2 then rightInset = math.max(rightInset, width - left + margin)
    elseif right <= width / 2 then leftInset = math.max(leftInset, right + margin) end
    return leftInset, rightInset
end

local function MeterWindow(index)
    if index <= 3 then return DamageMeter and DamageMeter.GetSessionWindow and DamageMeter:GetSessionWindow(index) end
    return _G["EllesmereUIDMFrame" .. (index - 3)]
end

local meterHooks = setmetatable({}, { __mode = "k" })
local pendingMeterUpdate
local function MeterChanged()
    if pendingMeterUpdate or not host or not host:IsShown() then return end
    pendingMeterUpdate = true
    C_Timer.After(0, function()
        pendingMeterUpdate = nil
        if host and host:IsShown() then Resize() end
    end)
end

local function ObserveMeter(frame)
    if not frame or meterHooks[frame] then return end
    meterHooks[frame] = true
    frame:HookScript("OnShow", MeterChanged)
    frame:HookScript("OnHide", MeterChanged)
    frame:HookScript("OnSizeChanged", MeterChanged)
    frame:HookScript("OnDragStop", MeterChanged)
end

local function HUDHeight(bar)
    return math.max(1, math.min(D.Layout.Height(bar), UIParent:GetHeight() - 2 * R.DesignTheme.Tokens.spacing.sm))
end

function D.HUDBounds(bar, topInset, dock)
    local margin = R.DesignTheme.Tokens.spacing.sm
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local height = HUDHeight(bar)
    local left, right = margin, margin
    local safeArea = bar.safeArea or (bar.placement and bar.placement ~= "classic" and "automatic" or "classic")
    if bar.fullWidth and (safeArea == "automatic" or safeArea == "classic") then
        local top = (D.Number(UIParent:GetTop()) or screenHeight) - (topInset or margin)
        local bottom = top - height
        local function Include(frame)
            left, right = IncludeEdge(frame, top, bottom, screenWidth, margin, left, right)
        end
        Include(MinimapCluster); Include(BuffFrame); Include(DebuffFrame)
        Include(_G.EllesmereUIPlayerAuraBars_Buffs); Include(_G.EllesmereUIPlayerAuraBars_Debuffs)
        if dock == "bottom" or bottom <= margin then
            for index = 1, 8 do
                local frame = MeterWindow(index)
                ObserveMeter(frame)
                Include(frame)
            end
        end
        local limit = math.max(margin, screenWidth * .29)
        left, right = math.min(left, limit), math.min(right, limit)
        if safeArea == "classic" then left, right = math.max(left, right), math.max(left, right) end
    elseif bar.fullWidth then
        left, right = 0, 0
    end
    local maxWidth = screenWidth - left - right
    local width = bar.fullWidth and maxWidth or (bar.width or (bar.orientation == "vertical" and 180 or 620))
    return math.max(1, math.min(width, maxWidth)), height, (left - right) / 2
end

function D.HUDSize(bar, topInset, dock)
    local width, height = D.HUDBounds(bar, topInset, dock)
    return width, height
end

function D.ResolveDockOffset(bar, dock, height, saved)
    local explicit = bar.dock == dock
    local offset = explicit and (bar.dockOffset or 0) or 0
    local automatic = bar.safeArea == "automatic" or not bar.safeArea and not explicit
        and (dock == "bottom" or not saved)
    if automatic then offset = math.max(offset, D.DockInset(dock, dock == "bottom" and height or nil)) end
    return offset
end

local function Position(bar, index)
    local x, top = Default(bar, index)
    local positions = UI() and UI().databarPositions
    local saved = type(positions) == "table" and positions[bar.id]
    local screenHeight, height = UIParent:GetHeight(), HUDHeight(bar)
    local hasSaved = D.PlainTable(saved)
    if hasSaved then x, top = D.Number(saved.x) or x, D.Number(saved.top) or top end
    local dock = bar.dock
    if not dock and (bar.fullWidth or D.Layout.HasHorizontalCenterpiece(bar)) then
        if hasSaved then
            if saved.dock == "top" or saved.dock == "bottom" then dock = saved.dock
            elseif saved.dock == nil then dock = D.Layout.Dock(top, height, screenHeight, 1) end
        elseif index == 1 then dock = "top" end
    end
    if dock == "floating" or bar.orientation == "vertical" then dock = nil end
    local offset
    if dock then
        offset = math.min(math.max(0, screenHeight - height),
            R.DesignTheme.SnapLength(D.ResolveDockOffset(bar, dock, height, hasSaved),
                R.DesignTheme.PixelsPerUnit(UIParent)))
        top = dock == "top" and offset or screenHeight - height - offset
    end
    top = math.max(0, math.min(screenHeight - height, top))
    local width, _, shift = D.HUDBounds(bar, top, dock)
    local free = math.max(0, (UIParent:GetWidth() - width) / 2)
    return bar.fullWidth and shift or math.max(-free, math.min(free, x)), top, width, height, dock, shift, offset
end

function D.PlaceHUDView(view, bar, index)
    local x, top, w, h, dock, shift, offset = Position(bar, index)
    view.frame:ClearAllPoints()
    if dock == "bottom" then view.frame:SetPoint("BOTTOM", UIParent, "BOTTOM", x, offset)
    else view.frame:SetPoint("TOP", UIParent, "TOP", x, -top) end
    view.frame:SetSize(w, h)
    view:SetDock(dock, shift, offset == 0 and bar.safeArea == "full")
end

Resize = function()
    if not authored then return end
    if Locked() then Defer(Resize); return end
    for index, bar in ipairs(authored.bars) do D.PlaceHUDView(views[index], bar, index) end
end

local function LayoutFor(id)
    if not authored then return end
    for index, bar in ipairs(authored.bars) do if bar.id == id then return bar, index end end
end

local function Unlock(bar)
    local id = bar.id
    if registered[id] then registered[id].name = bar.name; return end
    registered[id] = U.Register({
        id = "twichui.databar." .. id, name = bar.name, icon = "workspaceInterface", category = "Interface", page = KEY,
        available = function()
            local active = LayoutFor(id)
            return active and active.dock ~= "top" and active.dock ~= "bottom" and byID[id] and host:IsShown()
        end,
        position = function()
            local layout, index = LayoutFor(id)
            if not layout then return 0, 0 end
            local x, top, _, h = Position(layout, index)
            return x, UIParent:GetHeight() / 2 - top - h / 2
        end,
        setPosition = function(x, y)
            local layout, index = LayoutFor(id)
            local ui = UI()
            if not layout or not ui then return end
            local _, currentTop, _, h, currentDock = Position(layout, index)
            if type(ui.databarPositions) ~= "table" then ui.databarPositions = {} end
            local screenHeight = UIParent:GetHeight()
            local top = screenHeight / 2 - y - h / 2
            local dock = (layout.fullWidth or D.Layout.HasHorizontalCenterpiece(layout))
                and (D.Layout.Dock(top, h, screenHeight, U.SNAP_DISTANCE) or "floating") or nil
            if dock == "floating" and currentDock == "bottom" and math.abs(top - currentTop) < 1 then
                dock = "bottom"
            end
            ui.databarPositions[id] = { x = x, top = top, dock = dock }
            Resize()
        end,
        default = function()
            local layout, index = LayoutFor(id)
            if not layout then return 0, 0 end
            local x, top = Default(layout, index)
            return x, UIParent:GetHeight() / 2 - top - D.Layout.Height(layout) / 2
        end,
        size = function()
            local layout, index = LayoutFor(id)
            if layout then local _, _, width, height = Position(layout, index); return width, height end
            return 1, 1
        end,
        frames = function() return byID[id] and { byID[id].frame } or {} end,
    })
end

local function ApplyPresence(state, facts)
    if not authored then return end
    for index, bar in ipairs(authored.bars) do
        views[index]:SetContext(state, facts)
    end
end

local function RefreshInteractionBounds()
    for _, view in pairs(byID) do view:RefreshInteractionBounds() end
end
local function StopHost()
    Context.Forget(D)
    Anchors.Release(D)
    R:Off("PLAYER_ENTERING_WORLD", Resize)
    R:Off("PLAYER_REGEN_DISABLED", D.CloseInteractions)
    R:Off("PLAYER_REGEN_ENABLED", RefreshInteractionBounds)
end
function D.CloseInteractions()
    for _, view in pairs(byID) do view:CloseInteractions() end
end
local function NeedsContext(policy)
    return policy and (policy.mode ~= "never" or policy.restOpacity ~= nil or policy.combatOpacity ~= nil or policy.hoverOpacity ~= nil)
end
local function Show()
    if not authored then return end
    R:On("PLAYER_ENTERING_WORLD", Resize)
    R:On("PLAYER_REGEN_DISABLED", D.CloseInteractions)
    R:On("PLAYER_REGEN_ENABLED", RefreshInteractionBounds)
    RegisterAnchors()
    for _, bar in ipairs(authored.bars) do
        if NeedsContext(bar.presence) then Context.Listen(D, ApplyPresence); return end
        for _, instance in ipairs(bar.instances) do
            if NeedsContext(D.InstrumentPresence(bar, instance)) then Context.Listen(D, ApplyPresence); return end
        end
    end
end

function D.ApplyBarAppearance(id, key, value)
    local bar = LayoutFor(id)
    if not bar then return end
    if Locked() then Defer(D.Refresh); return end
    bar[key] = value
    byID[id]:SetBar(bar)
end

function D.Refresh()
    if Locked() then Defer(D.Refresh); return end
    if pending then pending = nil; R:Off("PLAYER_REGEN_ENABLED", CombatEnded) end
    for key in pairs(byID) do byID[key] = nil end
    if host then host:Hide() end
    local ui = UI()
    if not (ui and R:Enabled(KEY)) then authored = nil; return end
    authored = D.GetLayout()
    if not authored then return end
    if not host then
        host = C.Frame(R.DesignTheme.New(), "Frame", UIParent)
        host:Hide()
        host:SetAllPoints(UIParent)
        host:HookScript("OnShow", Show)
        host:HookScript("OnHide", StopHost)
        host:HookScript("OnSizeChanged", Resize)
    end
    local ctx = R.QuietForged.Context(host)
    for index, bar in ipairs(authored.bars) do
        local view = views[index] or D.CreateView(host, ctx, { hud = true })
        views[index], byID[bar.id] = view, view
        view:SetInputSuspended(reviewLease ~= nil)
        view:SetBar(bar)
        view:SetContext(nil, nil, true)
        D.PlaceHUDView(view, bar, index)
        view.frame:Show()
        Unlock(bar)
    end
    for i = #authored.bars + 1, #views do views[i].frame:Hide() end
    if reviewLease then host:SetAlpha(0) end
    host:Show()
end

function D.Command(arg)
    local mode = (arg or ""):match("^%s*(%S*)"):lower()
    if mode == "recover" then
        local studio = R.TestLab and R.TestLab.DesignStudio
        if studio and studio.StopCapture then studio.StopCapture("databars") end
        D.RecoverHUD()
        local layout = D.GetLayout()
        R.Print("Databars %s. %d configured bar(s).", R:Enabled(KEY) and "enabled" or "disabled",
            layout and #layout.bars or 0)
        return
    end
    if mode == "on" or mode == "off" then R:SetEnabled(KEY, mode == "on") end
    if mode == "" or mode == "status" or mode == "on" or mode == "off" then
        if pending == D.Refresh then R.Print("Databar changes will apply after combat.")
        else R.Print("Databars %s. /tui databars on | off", R:Enabled(KEY) and "on" or "off") end
    else R.Print("Usage: /tui databars on | off | status | recover") end
end

R.Ownership.Register({
    id = KEY, name = "Data Bars", providers = { { "twichui", "TwichUI" }, { "off", "Hidden" } },
    note = "Displays TwichUI information instruments alongside the game's interface.",
    get = function() return R:Enabled(KEY) and "twichui" or "off" end,
    set = function(value) return R:SetEnabled(KEY, value == "twichui") end,
})
R.Profiles.OnApply("layout", KEY, D.Refresh)

-- Switches records the loaded value as already applied. An enabled bar needs
-- its own startup entry after profile selection and the first world layout.
R:OnInit(function()
    local function Start()
        R:Off("PLAYER_ENTERING_WORLD", Start)
        if not host or not host:IsShown() then D.Refresh() end
    end
    R:On("PLAYER_ENTERING_WORLD", Start)
end)
