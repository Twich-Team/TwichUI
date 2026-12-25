-- TwichUI action bars: the bars there are, what is saved about them, and where they sit by default (no frames).
-- docs/action-bars.md has the plan, the contracts and what the client does.
--
-- A bar shows a page of the game's own action slots, so what the player put on their bars, and their key bindings,
-- stay the game's: TwichUI never writes a slot or a binding.
--
-- Saved (the profile's): TwichUIDB.ui.actionBars[id] = { only the settings the player changed }, and the places
-- TwichUIDB.ui.actionBarPositions[id] = { x, y } from the middle of the screen (kept on this computer by sharing).

local R = TwichUI
local A = {}
R.ActionBars = A

local PER_BAR = 12
A.PER_BAR = PER_BAR

-- command: the game's binding for a button is command .. n. native: the game's frame for the same slots.
A.BARS = {
    { id = "bar1", name = "Action Bar 1", page = 1, command = "ACTIONBUTTON", native = "MainActionBar", pages = true },
    { id = "bar2", name = "Action Bar 2", page = 6, command = "MULTIACTIONBAR1BUTTON", native = "MultiBarBottomLeft" },
    { id = "bar3", name = "Action Bar 3", page = 5, command = "MULTIACTIONBAR2BUTTON", native = "MultiBarBottomRight" },
    { id = "bar4", name = "Action Bar 4", page = 3, command = "MULTIACTIONBAR3BUTTON", native = "MultiBarRight" },
    { id = "bar5", name = "Action Bar 5", page = 4, command = "MULTIACTIONBAR4BUTTON", native = "MultiBarLeft" },
    { id = "bar6", name = "Action Bar 6", page = 13, command = "MULTIACTIONBAR5BUTTON", native = "MultiBar5" },
    { id = "bar7", name = "Action Bar 7", page = 14, command = "MULTIACTIONBAR6BUTTON", native = "MultiBar6" },
    { id = "bar8", name = "Action Bar 8", page = 15, command = "MULTIACTIONBAR7BUTTON", native = "MultiBar7" },
}
A.byId = {}
for i, bar in ipairs(A.BARS) do
    bar.index = i
    A.byId[bar.id] = bar
end

A.DEFAULTS = {
    size = 40,        -- a button's width and height
    spacing = 4,
    buttons = 12,     -- how many of the twelve show
    perLine = 12,     -- buttons in a row before the next one starts
    empties = true,   -- show the empty slots
}
A.LIMITS = { size = { 24, 64 }, spacing = { 0, 16 }, buttons = { 1, PER_BAR }, perLine = { 1, PER_BAR } }
-- The two side bars stand upright, as the game's do.
local OWN_DEFAULTS = { bar4 = { perLine = 1 }, bar5 = { perLine = 1 } }

function A.Default(id, key)
    local own = OWN_DEFAULTS[id]
    if own and own[key] ~= nil then return own[key] end
    return A.DEFAULTS[key]
end

function A.Valid(key, value)
    local limit = A.LIMITS[key]
    if limit then return type(value) == "number" and value % 1 == 0 and value >= limit[1] and value <= limit[2] end
    return key == "empties" and type(value) == "boolean"
end

local function Ui()
    return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil
end
local function Saved(field, id)
    local ui = Ui()
    local all = ui and ui[field]
    local one = type(all) == "table" and all[id]
    return type(one) == "table" and one or nil
end

function A.Get(id, key)
    local saved = Saved("actionBars", id)
    if saved and A.Valid(key, saved[key]) then return saved[key] end
    return A.Default(id, key)
end

local listeners = {}
-- fn(what, id): "config", "position" or "state" (id is the bar, or nil for all of them).
function A.OnChange(fn)
    for _, known in ipairs(listeners) do if known == fn then return end end
    listeners[#listeners + 1] = fn
end
function A.Notify(what, id)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what, id)
        if not ok then R.Fault("action bars", err) end
    end
end

local function Store(field, id)
    local ui = Ui()
    if not ui then return nil end
    if type(ui[field]) ~= "table" then ui[field] = {} end
    if type(ui[field][id]) ~= "table" then ui[field][id] = {} end
    return ui[field][id]
end

function A.Set(id, key, value)
    if not (A.byId[id] and A.Valid(key, value)) then return false end
    if A.Get(id, key) == value then return true end
    local saved = Store("actionBars", id)
    if not saved then return false end
    if value == A.Default(id, key) then saved[key] = nil else saved[key] = value end
    A.Notify("config", id)
    return true
end

-- A bar's size on screen for some settings: { size, spacing, buttons, perLine }.
function A.Footprint(v)
    local across = math.min(v.perLine, v.buttons)
    local down = math.ceil(v.buttons / v.perLine)
    return across * v.size + (across - 1) * v.spacing, down * v.size + (down - 1) * v.spacing
end

function A.Values(id)
    return { size = A.Get(id, "size"), spacing = A.Get(id, "spacing"), buttons = A.Get(id, "buttons"),
        perLine = A.Get(id, "perLine"), empties = A.Get(id, "empties") }
end

-- Where button n sits, from the bar's top left corner.
function A.Cell(n, v)
    local step = v.size + v.spacing
    return ((n - 1) % v.perLine) * step, -math.floor((n - 1) / v.perLine) * step
end

local STACK = { bar1 = 0, bar2 = 1, bar3 = 2, bar6 = 3, bar7 = 4, bar8 = 5 }   -- rows above the bottom of the screen
local SIDE = { bar4 = 0, bar5 = 1 }                                            -- columns from its right edge
local BOTTOM_GAP, SIDE_GAP = 96, 8   -- above the micro menu, the bags and the experience bars; nothing beside the right edge

function A.DefaultPosition(id)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local size = A.DEFAULTS.size
    local step = size + A.DEFAULTS.spacing
    if SIDE[id] then return math.floor(w / 2 - SIDE_GAP - size / 2 - SIDE[id] * step), 0 end
    return 0, math.floor(-h / 2 + BOTTOM_GAP + size / 2 + STACK[id] * step)
end

local function Offset(n) return type(n) == "number" and n == n and n > -5000 and n < 5000 end

function A.Position(id)
    local p = Saved("actionBarPositions", id)
    if p and Offset(p.x) and Offset(p.y) then return p.x, p.y end
    return A.DefaultPosition(id)
end

function A.SetPosition(id, x, y)
    if not (A.byId[id] and Offset(x) and Offset(y)) then return false end
    local saved = Store("actionBarPositions", id)
    if not saved then return false end
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    if saved.x == x and saved.y == y then return true end
    saved.x, saved.y = x, y
    A.Notify("position", id)
    return true
end

-- Whether a bar shows: bar 1 always, the others as the player's own Action Bars options in the game say.
function A.Shown(id)
    local bar = A.byId[id]
    if bar.index == 1 then return true end
    if type(GetActionBarToggles) ~= "function" then return false end
    return (select(bar.index - 1, GetActionBarToggles())) and true or false
end
