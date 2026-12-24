-- TwichUI interface ownership: who provides each interface piece TwichUI takes part in, and who places it.
-- Two separate questions: which addon draws a thing, and which one positions it. Only switches TwichUI itself has are
-- offered; nothing of another addon's saved data is read or changed, and nothing changes until the player chooses.
--
--   O.Modules()     { { id, name, providers = { { value, label } }, get(), set(value), available(), note, position = bool } }
--   O.Suspend()     turns off TwichUI's replacements of the game's own windows that are on, remembering them
--   O.Resume()      turns back on exactly those
-- Future replacement modules register here with O.Register; none is switched on just because it exists.

local R = TwichUI
local O = { list = {} }
R.Ownership = O

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function Ellesmere()
    local e = EllesmereUI
    return type(e) == "table" and type(e.RegisterUnlockElements) == "function"
end

function O.Register(module)
    assert(module and module.id and module.get and module.set and module.providers, "a module needs id, providers, get, set")
    O.list[#O.list + 1] = module
    return module
end

function O.Modules()
    local out = {}
    for _, m in ipairs(O.list) do
        if not m.available or m.available() then out[#out + 1] = m end
    end
    return out
end

-- A TwichUI window that stands in for one of the game's own.
local function Replacement(id, name, key, note)
    O.Register({ id = id, name = name, switch = key, replaces = true, note = note,
        providers = { { "twichui", "TwichUI" }, { "game", "Game" } },
        get = function() return R:Enabled(key) and "twichui" or "game" end,
        set = function(value) R:SetEnabled(key, value == "twichui") return true end })
end
Replacement("lootRolls", "Loot roll window", "lootRolls", "TwichUI's cards stand in for the game's roll frames.")
Replacement("friendLogin", "Friend online pop-up", "friendLogin", "TwichUI's card stands in for the game's pop-up.")
Replacement("arrival", "Zone name text", "arrival", "TwichUI's title card stands in for the game's zone text.")
Replacement("worldMap", "World map exploration", "mapExplore", "Adds to the game's world map: deeper zoom, terrain and places.")

-- Who places a TwichUI element: TwichUI's Unlock Mode, or EllesmereUI's (the feature's own opt-in switch).
local function Position(id, name, get, set, available)
    O.Register({ id = id, name = name, position = true, available = available,
        providers = { { "twichui", "TwichUI" }, { "ellesmere", "EllesmereUI" } },
        get = function() return get() and Ellesmere() and "ellesmere" or "twichui" end,
        set = function(value)
            if value == "ellesmere" and not Ellesmere() then return false, "no-ellesmere" end
            set(value == "ellesmere")
            return true
        end,
        note = "Anchor links made in EllesmereUI stay in EllesmereUI." })
end
Position("foodDrinkPlace", "Food & Drink buttons",
    function() return TwichUIDB.modules.foodDrinkUnlock == true end,
    function(on) R:SetEnabled("foodDrinkUnlock", on) end, function() return R.FoodDrink ~= nil end)
local function Feature(id, name, source, unlock)
    Position(id, name,
        function() return R[source].Get("unlockMode") == true end,
        function(on) R[source].Set("unlockMode", on) local u = unlock and unlock() if u and u.Refresh then u.Refresh() end end,
        function() return R[source] ~= nil end)
end
Feature("campingPlace", "Camping and sleeping bag bars", "Camping", function() return R.CampingUnlock end)
Feature("favorPlace", "Return the Favor", "BuffBack", function() return R.BuffBackUnlock end)
Feature("timeflowPlace", "Timeflow", "TimeflowConfig", function() return R.TimeflowUnlock end)

---------------------------------------------------------------------------
-- The one master switch
---------------------------------------------------------------------------
local function Ui() return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil end

function O.Suspended()
    local ui = Ui()
    return ui ~= nil and type(ui.replacementsSuspended) == "table"
end

function O.Suspend()
    if InCombat() then return false, "combat" end
    local ui = Ui()
    if not ui or O.Suspended() then return false end
    local off = {}
    for _, m in ipairs(O.Modules()) do
        if m.replaces and m.get() == "twichui" then off[#off + 1] = m.switch m.set("game") end
    end
    ui.replacementsSuspended = off
    return true, #off
end

function O.Resume()
    if InCombat() then return false, "combat" end
    local ui = Ui()
    if not O.Suspended() then return false end
    for _, key in ipairs(ui.replacementsSuspended) do
        for _, m in ipairs(O.list) do
            if m.switch == key then m.set("twichui") end
        end
    end
    ui.replacementsSuspended = nil
    return true
end

-- Interface pieces TwichUI has no replacement for yet, so the page can say so instead of implying otherwise.
function O.NotReplaced()
    local who = Ellesmere() and "EllesmereUI or the game" or "the game or your other addons"
    return "Action bars, unit frames and nameplates stay with " .. who .. ". TwichUI doesn't replace them yet."
end
