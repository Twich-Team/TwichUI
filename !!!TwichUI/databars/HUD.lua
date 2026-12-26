-- The HUD is opt-in and adds only unprotected frames. Unlock handoff saves
-- positions separately from the authored layout and provider settings.
local R = TwichUI
local D = R.Databars
local C = R.DesignComponents
local Anchors, Context, Presence = R.Experience.Anchors, R.Experience.Context, R.Experience.Presence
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

local function Default(bar, index)
    local margin = R.DesignTheme.Tokens.spacing.sm
    return 0, margin + (index - 1) * R.DesignTheme.Tokens.spacing.xxl, bar.fullWidth and "wide" or nil
end

local function Dimensions(bar)
    local margin = R.DesignTheme.Tokens.spacing.sm
    local maxWidth, maxHeight = UIParent:GetWidth() - 2 * margin, UIParent:GetHeight() - 2 * margin
    local width = bar.fullWidth and maxWidth or (bar.width or (bar.orientation == "vertical" and 180 or 620))
    return math.max(1, math.min(width, maxWidth)), math.max(1, math.min(D.Layout.Height(bar), maxHeight))
end

local function Position(bar, index)
    local width, height = Dimensions(bar)
    local x, top, wide = Default(bar, index)
    local positions = UI() and UI().databarPositions
    local saved = type(positions) == "table" and positions[bar.id]
    if type(saved) == "table" then x, top = D.Number(saved.x) or x, D.Number(saved.top) or top end
    local free = math.max(0, (UIParent:GetWidth() - width) / 2)
    return wide and 0 or math.max(-free, math.min(free, x)),
        math.max(0, math.min(UIParent:GetHeight() - height, top)), width, height
end

local function Place(view, bar, index)
    local x, top, w, h = Position(bar, index)
    view.frame:ClearAllPoints()
    view.frame:SetPoint("TOP", UIParent, "TOP", x, -top)
    view.frame:SetSize(w, h)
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
        id = "twichui.databar." .. id, name = bar.name, icon = "workspaceInterface", category = "Interface",
        available = function() return byID[id] and host:IsShown() end,
        position = function()
            local layout, index = LayoutFor(id)
            if not layout then return 0, 0 end
            local x, top, _, h = Position(layout, index)
            return x, UIParent:GetHeight() / 2 - top - h / 2
        end,
        setPosition = function(x, y)
            local layout = LayoutFor(id)
            local ui = UI()
            if not layout or not ui then return end
            local _, h = Dimensions(layout)
            if type(ui.databarPositions) ~= "table" then ui.databarPositions = {} end
            ui.databarPositions[id] = { x = x, top = UIParent:GetHeight() / 2 - y - h / 2 }
            Resize()
        end,
        default = function()
            local layout, index = LayoutFor(id)
            if not layout then return 0, 0 end
            local x, top = Default(layout, index)
            return x, UIParent:GetHeight() / 2 - top - D.Layout.Height(layout) / 2
        end,
        size = function()
            local layout = LayoutFor(id)
            if layout then return Dimensions(layout) end
            return 1, 1
        end,
        frames = function() return byID[id] and { byID[id].frame } or {} end,
    })
end

local defaultPolicy = { mode = "never", full = 1 }
local function ApplyPresence(state, facts)
    if not authored then return end
    for index, bar in ipairs(authored.bars) do
        if bar.presence.mode ~= "never" then
            local alpha = bar.presence.opacity / 100
            views[index]:Presence({ mode = bar.presence.mode, full = 1, quiet = alpha, rest = alpha, rules = Presence.UTILITY },
                { state = state, facts = facts, combat = state and state.combat })
        end
    end
end

local function Hide()
    Context.Forget(D)
    Anchors.Release(D)
    if host then host:Hide() end
end
local function Show()
    if not authored then return end
    RegisterAnchors()
    for _, bar in ipairs(authored.bars) do
        if bar.presence.mode ~= "never" then Context.Listen(D, ApplyPresence); return end
    end
end

function D.Refresh()
    if Locked() then Defer(D.Refresh); return end
    if pending then pending = nil; R:Off("PLAYER_REGEN_ENABLED", CombatEnded) end
    for key in pairs(byID) do byID[key] = nil end
    Hide()
    local ui = UI()
    if not (ui and R:Enabled(KEY)) then authored = nil; return end
    authored = ui.databars == nil and D.CombatLens() or D.Config.Normalize(ui.databars)
    if not authored then return end
    if not host then
        host = C.Frame(R.DesignTheme.New(), "Frame", UIParent)
        host:Hide()
        host:SetAllPoints(UIParent)
        host:HookScript("OnShow", Show)
        host:HookScript("OnHide", function() Context.Forget(D); Anchors.Release(D) end)
        host:HookScript("OnSizeChanged", Resize)
    end
    local ctx = R.QuietForged.Context(host)
    for index, bar in ipairs(authored.bars) do
        local view = views[index] or D.CreateView(host, ctx)
        views[index], byID[bar.id] = view, view
        view:SetBar(bar)
        view:Presence(defaultPolicy, {}, true)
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
