-- Spellcraft's sparse choices on the active profile. A missing choice uses the bar's own feedback.
local R = TwichUI
local P = { VERSION = 1 }
R.SpellcraftConfig = P

local recipes = { holy = true, shadow = true, fire = true, frost = true,
    nature = true, arcane = true, blood = true, poison = true }
local triggers = { ready = true, charge = true, proc = true }
local listeners = {}

local function Plain(value, kind)
    if issecretvalue and issecretvalue(value) then return false end
    if type(value) ~= kind then return false end
    if kind == "table" and issecrettable and issecrettable(value) then return false end
    return true
end

local function SpellID(id)
    return Plain(id, "number") and id > 0 and id <= 2147483647 and id % 1 == 0
end

local function Choice(option)
    if not Plain(option, "table") then return nil end
    local recipe, trigger = option.recipe, option.trigger
    if not Plain(recipe, "string") then return nil end
    if recipe == "none" then return { recipe = recipe } end
    if recipes[recipe] and Plain(trigger, "string") and triggers[trigger] then return { recipe = recipe, trigger = trigger } end
end

local function UI()
    if not R.Profiles.Available() then return nil end
    local ui = type(TwichUIDB) == "table" and TwichUIDB.ui
    if type(ui) == "table" then return ui end
end

local function Store(create)
    local ui = UI()
    if not ui then return nil end
    local saved = ui.spellcraft
    if saved == nil and create then
        saved = { version = P.VERSION }
        ui.spellcraft = saved
    end
    if type(saved) == "table" and saved.version == P.VERSION then return saved end
end

function P.CanEdit()
    local ui = UI()
    return ui ~= nil and (ui.spellcraft == nil or Store() ~= nil)
end

function P.SpellID(id) return SpellID(id) end

function P.Get(id)
    if not SpellID(id) then return nil end
    local saved = Store()
    local assignments = saved and saved.spells
    if type(assignments) == "table" then return Choice(assignments[id]) end
end

function P.Assigned()
    local saved, ids = Store(), {}
    if not saved or type(saved.spells) ~= "table" then return ids end
    for id, entry in pairs(saved.spells) do
        if SpellID(id) and Choice(entry) then ids[#ids + 1] = id end
    end
    return ids
end

function P.OnChange(fn) listeners[#listeners + 1] = fn end
local function Changed(id)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, id)
        if not ok then R.Fault("spellcraft settings", err) end
    end
end

function P.Set(id, option)
    if not SpellID(id) or not P.CanEdit() then return false end
    if issecretvalue and issecretvalue(option) then return false end
    local value = Choice(option)
    if option ~= nil and not value then return false end
    local saved = Store(value ~= nil)
    if not saved then return option == nil end
    local assignments = saved.spells
    if type(assignments) ~= "table" then
        if not value then return true end
        assignments = {}
        saved.spells = assignments
    end
    assignments[id] = value
    if not next(assignments) then saved.spells = nil end
    Changed(id)
    return true
end

local function ValidLevel(value)
    return Plain(value, "number") and value >= 0 and value <= 100 and value % 1 == 0
end

function P.Intensity()
    local saved = Store()
    local level = saved and saved.intensity
    return ValidLevel(level) and level / 100 or 1
end

function P.SetIntensity(value)
    if not ValidLevel(value) or not P.CanEdit() then return false end
    local saved = Store(value ~= 100)
    if saved then
        saved.intensity = value ~= 100 and value or nil
        Changed()
    end
    return true
end

if R.Profiles and R.Profiles.OnApply then R.Profiles.OnApply("views", "spellcraft", function() Changed() end) end
