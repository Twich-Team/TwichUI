-- Simulator lab scenario (docs/simulator-lab.md, docs/bindings.md): the Key bindings page with a few sample bindings, and
-- quick bind over TwichUI's bars. Run by tools/simlab/bindings.sh. Real: bindings/ and the page. Not real: the
-- simulator's spells, keys and combat; nothing here shows that a press casts.
local R, view = TwichUI, SIMLAB_PARAMS.view
local Check = Lab.Check
A_Admin.SetManualClock(GetTime())
Lab.Solo()
for _, name in ipairs({ "IsActionInRange", "EnableActionRangeCheck" }) do
    if not C_ActionBar[name] then Lab.Say("stand-in", name) C_ActionBar[name] = function() end end
end
-- Its secure handlers run a snippet as plain Lua and lack a few methods of the client's restricted handles
-- (RestrictedFrames.lua: Run, RunAttribute, RunFor, CallMethod) and of its environment (RestrictedEnvironment.lua). These do
-- what those do minus the security, so the snippets' own logic runs; that the client accepts them is not shown.
do
    local env = setmetatable({}, { __index = function(_, key)
        local own = C_ActionBar[key]
        if own ~= nil then return own end
        return _G[key]
    end })
    local function Run(self, body, ...)
        local fn = assert(loadstring("local self = ... return (function(...) " .. body .. "\nend)(select(2, ...))"))
        setfenv(fn, env)
        return fn(self, ...)
    end
    for _, kind in ipairs({ "Frame", "CheckButton" }) do
        local methods = getmetatable(CreateFrame(kind)).__index
        if type(methods) == "table" and not methods.RunAttribute then
            Lab.Say("stand-in", kind, "restricted handle methods")
            methods.Run = Run
            methods.RunAttribute = function(self, name, ...) return Run(self, self:GetAttribute(name), ...) end
            methods.CallMethod = function(self, name, ...) self[name](self, ...) end
        end
    end
    env.control = { RunFor = function(_, frame, body, ...) return Run(frame, body, ...) end }
    control = control or env.control
end
local Bind, E = R.Bindings, R.BindingEngine

-- The simulator gives every frame SetText; the game does not, and a page that calls it on a plain frame dies there.
do
    local methods = getmetatable(CreateFrame("Frame")).__index
    local real = methods.SetText
    methods.SetText = function(self, ...)
        if self:GetObjectType() == "Frame" then error("SetText on a plain frame, which the game doesn't have", 2) end
        return real(self, ...)
    end
end

Lab.Step("sample bindings", function()
    Bind.Put({ kind = "spell", value = 139, name = "Renew", key = "SHIFT-BUTTON3", targets = { "mouseover", "player" }, react = "help", life = "alive", frames = true, load = { class = select(2, UnitClass("player")) } })
    Bind.Put({ kind = "spell", value = 2061, name = "Flash Heal", key = "SHIFT-F", targets = { "mouseover", "target", "player" }, react = "help", life = "alive" })
    Bind.Put({ kind = "spell", value = 585, name = "Smite", key = "SHIFT-F", targets = { "target" }, react = "harm" })
    Bind.Put({ kind = "spell", value = 17, name = "Power Word: Shield", key = "F", combat = "in" })
    Bind.Put({ kind = "item", value = 6948, name = "Hearthstone", key = "CTRL-H", combat = "out" })
    Bind.Put({ kind = "text", name = "Fade and shield", value = "/cast Fade" })
    Lab.Settle(0.5)
    Lab.Say("status", E.status)
    Check("state", "a button holds the key", true, E.keys["SHIFT-F"] ~= nil)
    Check("state", "the override is set", "CLICK TwichUIBindKey1:LeftButton", GetBindingAction("SHIFT-BUTTON3", true))
end)

if view == "page" or view == "conditions" or view == "targets" then
    Lab.Step("the page", function()
        R:OpenSettings("bindings")
        Lab.Settle(1)
        R.SettingsCenter.Open("bindings")
        Lab.Settle(1)
        Check("construct", "open", true, R.SettingsCenter.Frame():IsShown())
    end)
elseif view == "map" then
    Lab.Step("the key map beside another binding add-on", function()
        local loaded = C_AddOns.IsAddOnLoaded
        C_AddOns.IsAddOnLoaded = function(name) if name == "Clicked" then return true end return loaded(name) end
        Bind.SetFlag("beside", true)
        R:OpenSettings("bindings")
        Lab.Settle(1)
        R.SettingsCenter.Open("bindings")
        Lab.Settle(1)
        local function Find(frame)
            if frame:GetObjectType() == "Button" then
                for _, region in ipairs({ frame:GetRegions() }) do
                    if region.GetText and region:GetText() == "Key map" then return frame end
                end
            end
            for _, child in ipairs({ frame:GetChildren() }) do
                local found = Find(child)
                if found then return found end
            end
        end
        local toggle = Find(R.SettingsCenter.Frame())
        Check("construct", "key map button", true, toggle ~= nil)
        toggle:GetScript("OnClick")(toggle, "LeftButton")
        Lab.Settle(1)
        Check("state", "both in use", "active", E.status)
    end)
elseif view == "quick" then
    Lab.Step("quick bind", function()
        R.ActionBars.Choose("twichui")
        Lab.Settle(0.5)
        Check("state", "opened", true, (R.QuickBind.Open()))
        Lab.Settle(0.5)
    end)
end
if view == "page" then
    Lab.Step("delete from the list", function()
        local function Find(frame)
            if frame.menu and frame.menu.OpenMenu and frame:IsVisible() then return frame end
            for _, child in ipairs({ frame:GetChildren() }) do
                local found = Find(child)
                if found then return found end
            end
        end
        local row = Find(R.SettingsCenter.Frame())
        Check("construct", "a list row has a menu", true, row ~= nil)
        local before = #Bind.List()
        row:Click("RightButton")
        Lab.Settle(0.3)
        local menu = row.menu:PopupFrame()
        Check("interact", "right-click opens it", true, menu:IsShown())
        for _, item in ipairs(menu.rows) do
            if item:IsShown() and item.entry and item.entry.label == "Delete" then item:Click() break end
        end
        Lab.Settle(0.3)
        Check("state", "it deletes that binding", before - 1, #Bind.List())
        Check("state", "and Undo brings it back", true, Bind.Undo() and #Bind.List() == before)
        Lab.Settle(0.3)
    end)
end
if view == "targets" then
    Lab.Step("targets", function()
        local function Find(frame, test)
            if test(frame) then return frame end
            for _, child in ipairs({ frame:GetChildren() }) do
                local found = Find(child, test)
                if found then return found end
            end
        end
        local root = R.SettingsCenter.Frame()
        local tab = Find(root, function(f)
            if f:GetObjectType() ~= "Button" then return false end
            for _, region in ipairs({ f:GetRegions() }) do
                if region.GetText and region:GetText() == "Targets" then return true end
            end
        end)
        Check("construct", "a Targets tab", true, tab ~= nil)
        tab:Click()
        Lab.Settle(0.3)
        local list = Find(root, function(f) return f.BeginAdd ~= nil and f:IsVisible() end)
        Check("construct", "the order list", true, list ~= nil)
        local function Order() return table.concat(Bind.List()[1].targets or {}, ",") end
        Check("state", "starts as saved", "mouseover,player", Order())
        list:BeginAdd({ id = "target", label = "Target" })
        list:MoveDrag(2)
        list:EndDrag(true)
        Lab.Settle(0.3)
        Check("interact", "a target dragged in lands where dropped", "mouseover,target,player", Order())
        list:BeginDrag(3)
        list:MoveDrag(1)
        list:EndDrag(true)
        Lab.Settle(0.3)
        Check("interact", "rows drag into a new order", "player,mouseover,target", Order())
        list.rows[3].editor.remove:Click()
        Lab.Settle(0.3)
        Check("interact", "and can be taken out", "player,mouseover", Order())
    end)
end
if view == "conditions" then
    Lab.Step("conditions", function()
        local function Find(frame)
            if frame:GetObjectType() == "Button" then
                for _, region in ipairs({ frame:GetRegions() }) do
                    if region.GetText and region:GetText() == "Conditions" then return frame end
                end
            end
            for _, child in ipairs({ frame:GetChildren() }) do
                local found = Find(child)
                if found then return found end
            end
        end
        local tab = Find(R.SettingsCenter.Frame())
        Check("construct", "conditions tab", true, tab ~= nil)
        tab:Click()
        Lab.Settle(0.5)
        Check("interact", "conditions shown", true, tab:IsShown())
    end)
end
if view == "radial" or view == "ring" then
    Lab.Step("radial menu", function()
        local M = R.Radial
        M.SetOn(true)
        M.SetKey("CTRL-G")
        for i, id in pairs({ [1] = 139, [2] = 2061, [3] = 585, [5] = 17 }) do M.SetSlot(i, { kind = "spell", value = id, name = "Spell " .. id }) end
        M.SetSlot(7, { kind = "item", value = 6948, name = "Hearthstone" })
        Check("state", "ready", "ready", M.status)
        if view == "radial" then
            R:OpenSettings("radial")
            Lab.Settle(1)
            R.SettingsCenter.Open("radial")
        else
            TwichUIRadialRing:Show()   -- the key itself can't be pressed here
        end
        Lab.Settle(1)
        Check("construct", "drawn", true, TwichUIRadialRing ~= nil)
    end)
end
Lab.Finish()
