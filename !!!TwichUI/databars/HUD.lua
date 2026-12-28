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
local pending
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

-- Reserve the observed edge used by a known third-party databar. Saved Unlock
-- positions still take precedence for the live HUD.
function D.DockInset(dock)
    local margin = R.DesignTheme.Tokens.spacing.sm
    local height = UIParent:GetHeight()
    local top = D.Number(UIParent:GetTop()) or height
    local bottom = top - height
    local inset = 0
    for id = 1, 32 do
        local frame = _G["EllesmereUIDataBarsBar" .. id]
        if frame and frame:IsVisible() then
            local frameTop, frameBottom = D.Number(frame:GetTop()), D.Number(frame:GetBottom())
            local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            if frameTop and frameBottom then
                local near = dock == "bottom" and frameBottom * scale - bottom or top - frameTop * scale
                local far = dock == "bottom" and frameTop * scale - bottom or top - frameBottom * scale
                if near <= margin and far > 0 and far < height / 6 then inset = math.max(inset, far + margin) end
            end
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

local function Default(bar, index)
    local spacing = R.DesignTheme.Tokens.spacing
    local top = D.DefaultTop()
    if index ~= 1 or not D.Layout.HasHorizontalCenterpiece(bar) then top = math.max(spacing.sm, top) end
    return 0, top + (index - 1) * spacing.xxl
end

local function InsetFor(frame, top, bottom, width, margin)
    if not (frame and frame:IsVisible()) then return margin end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, right = D.Number(frame:GetLeft()), D.Number(frame:GetRight())
    local frameTop, frameBottom = D.Number(frame:GetTop()), D.Number(frame:GetBottom())
    if not (left and right and frameTop and frameBottom) then return margin end
    if frameTop * scale <= bottom or frameBottom * scale >= top then return margin end
    left, right = left * scale, right * scale
    if left >= width / 2 then return math.max(margin, width - left + margin) end
    if right <= width / 2 then return math.max(margin, right + margin) end
    return margin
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

-- Use symmetric insets for native controls so readouts stay centered inside the full-width shell.
function D.HUDSize(bar, topInset)
    local margin = R.DesignTheme.Tokens.spacing.sm
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local height = HUDHeight(bar)
    local inset = margin
    if bar.fullWidth then
        local top = (D.Number(UIParent:GetTop()) or screenHeight) - (topInset or margin)
        local bottom = top - height
        inset = math.max(InsetFor(MinimapCluster, top, bottom, screenWidth, margin),
            InsetFor(BuffFrame, top, bottom, screenWidth, margin), InsetFor(DebuffFrame, top, bottom, screenWidth, margin),
            -- Ellesmere can replace both hidden Blizzard containers.
            InsetFor(_G.EllesmereUIPlayerAuraBars_Buffs, top, bottom, screenWidth, margin),
            InsetFor(_G.EllesmereUIPlayerAuraBars_Debuffs, top, bottom, screenWidth, margin))
        if bottom <= margin then
            for index = 1, 8 do
                local frame = MeterWindow(index)
                ObserveMeter(frame)
                inset = math.max(inset, InsetFor(frame, top, bottom, screenWidth, margin))
            end
        end
        inset = math.min(inset, math.max(margin, screenWidth * .29))
    end
    local maxWidth = screenWidth - 2 * inset
    local width = bar.fullWidth and maxWidth or (bar.width or (bar.orientation == "vertical" and 180 or 620))
    return math.max(1, math.min(width, maxWidth)), height
end

local function Position(bar, index)
    local x, top = Default(bar, index)
    local positions = UI() and UI().databarPositions
    local saved = type(positions) == "table" and positions[bar.id]
    local screenHeight, height = UIParent:GetHeight(), HUDHeight(bar)
    local dock
    if type(saved) == "table" then
        x, top = D.Number(saved.x) or x, D.Number(saved.top) or top
        if D.Layout.HasHorizontalCenterpiece(bar) then
            if saved.dock == "top" or saved.dock == "bottom" then dock = saved.dock
            elseif saved.dock == nil then dock = D.Layout.Dock(top, height, screenHeight, 1) end
            if dock then top = dock == "top" and 0 or screenHeight - height end
        end
    elseif index == 1 and D.Layout.HasHorizontalCenterpiece(bar) then
        dock = "top"
    end
    top = math.max(0, math.min(screenHeight - height, top))
    local width = D.HUDSize(bar, top)
    local free = math.max(0, (UIParent:GetWidth() - width) / 2)
    return bar.fullWidth and 0 or math.max(-free, math.min(free, x)), top, width, height, dock
end

local function Place(view, bar, index)
    local x, top, w, h, dock = Position(bar, index)
    view.frame:ClearAllPoints()
    if dock == "bottom" then view.frame:SetPoint("BOTTOM", UIParent, "BOTTOM", x, 0)
    else view.frame:SetPoint("TOP", UIParent, "TOP", x, -top) end
    view.frame:SetSize(w, h)
    view:SetDock(dock)
end

Resize = function()
    if not authored then return end
    if Locked() then Defer(Resize); return end
    for index, bar in ipairs(authored.bars) do Place(views[index], bar, index) end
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
        available = function() return byID[id] and host:IsShown() end,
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
            local _, _, _, h = Position(layout, index)
            if type(ui.databarPositions) ~= "table" then ui.databarPositions = {} end
            local screenHeight = UIParent:GetHeight()
            local top = screenHeight / 2 - y - h / 2
            local dock = D.Layout.HasHorizontalCenterpiece(layout)
                and (D.Layout.Dock(top, h, screenHeight, U.SNAP_DISTANCE) or "floating") or nil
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
local function Show()
    if not authored then return end
    R:On("PLAYER_ENTERING_WORLD", Resize)
    R:On("PLAYER_REGEN_DISABLED", D.CloseInteractions)
    R:On("PLAYER_REGEN_ENABLED", RefreshInteractionBounds)
    RegisterAnchors()
    for _, bar in ipairs(authored.bars) do
        if bar.presence.mode ~= "never" then Context.Listen(D, ApplyPresence); return end
        for _, instance in ipairs(bar.instances) do
            if instance.presence and instance.presence.mode ~= "never" then Context.Listen(D, ApplyPresence); return end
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
        view:SetBar(bar)
        view:SetContext(nil, nil, true)
        Place(view, bar, index)
        view.frame:Show()
        Unlock(bar)
    end
    for i = #authored.bars + 1, #views do views[i].frame:Hide() end
    host:Show()
end

function D.Command(arg)
    local mode = (arg or ""):match("^%s*(%S*)"):lower()
    if mode == "on" or mode == "off" then R:SetEnabled(KEY, mode == "on") end
    if mode == "" or mode == "status" or mode == "on" or mode == "off" then
        if pending == D.Refresh then R.Print("Databar changes will apply after combat.")
        else R.Print("Databars %s. /tui databars on | off", R:Enabled(KEY) and "on" or "off") end
    else R.Print("Usage: /tui databars on | off | status") end
end

R.Ownership.Register({
    id = KEY, name = "Databars", providers = { { "twichui", "TwichUI" }, { "off", "Hidden" } },
    note = "Displays TwichUI information instruments alongside the game's interface.",
    get = function() return R:Enabled(KEY) and "twichui" or "off" end,
    set = function(value) return R:SetEnabled(KEY, value == "twichui") end,
})
R.Profiles.OnApply("layout", KEY, D.Refresh)
