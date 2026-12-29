-- TwichUI action bars: the bars there are, what is saved about them, and where they sit by default (no frames).
-- docs/action-bars.md has the plan, the contracts and what the client does.
--
-- A bar shows a page of the game's own action slots, so what the player put on their bars, and their key bindings,
-- stay the game's: TwichUI never writes a slot or a binding.
--
-- Saved (the profile's): TwichUIDB.ui.actionBars[id] = { only what the player changed on that bar }, with
-- TwichUIDB.ui.actionBars.all for the look every bar shares unless it has its own, and the places
-- TwichUIDB.ui.actionBarPositions[id] = { x, y } from the middle of the screen (kept on this computer by sharing).

local R = TwichUI
local A = {}
R.ActionBars = A
local G = R.GlowStyles

local procLooks = { "proc", "ants", "soft", "pixel", "none" }
if R.GlowStyles then R.GlowStyles.Append(procLooks, true) end

local PER_BAR = 12
A.PER_BAR = PER_BAR

-- command: the game's binding for a button is command .. n. native: the game's frame for the same buttons.
-- kind: nil for a page of action slots, or "stance" / "pet" (Small.lua). A bar with no native one (9 and 10) is an extra
-- page: its keys are bound to its own buttons, and it is off until the player turns it on.
A.BARS = {
    { id = "bar1", name = "Action Bar 1", page = 1, command = "ACTIONBUTTON", native = "MainActionBar", pages = true },
    { id = "bar2", name = "Action Bar 2", page = 6, command = "MULTIACTIONBAR1BUTTON", native = "MultiBarBottomLeft", toggle = 1 },
    { id = "bar3", name = "Action Bar 3", page = 5, command = "MULTIACTIONBAR2BUTTON", native = "MultiBarBottomRight", toggle = 2 },
    { id = "bar4", name = "Action Bar 4", page = 3, command = "MULTIACTIONBAR3BUTTON", native = "MultiBarRight", toggle = 3 },
    { id = "bar5", name = "Action Bar 5", page = 4, command = "MULTIACTIONBAR4BUTTON", native = "MultiBarLeft", toggle = 4 },
    { id = "bar6", name = "Action Bar 6", page = 13, command = "MULTIACTIONBAR5BUTTON", native = "MultiBar5", toggle = 5 },
    { id = "bar7", name = "Action Bar 7", page = 14, command = "MULTIACTIONBAR6BUTTON", native = "MultiBar6", toggle = 6 },
    { id = "bar8", name = "Action Bar 8", page = 15, command = "MULTIACTIONBAR7BUTTON", native = "MultiBar7", toggle = 7 },
    { id = "bar9", name = "Action Bar 9", page = 2 },
    { id = "bar10", name = "Action Bar 10", page = 10 },
    { id = "stance", name = "Stance Bar", kind = "stance", count = 10, command = "SHAPESHIFTBUTTON", native = "StanceBar" },
    { id = "pet", name = "Pet Bar", kind = "pet", count = 10, command = "BONUSACTIONBUTTON", native = "PetActionBar" },
}
A.byId = {}
for i, bar in ipairs(A.BARS) do
    bar.index = i
    bar.count = bar.count or PER_BAR
    bar.frame = "TwichUIActionBar" .. (bar.kind and bar.name:gsub(" ", "") or i)
    A.byId[bar.id] = bar
end
-- The binding command behind button n of a bar.
function A.Binding(bar, n)
    if bar.command then return bar.command .. n end
    return "CLICK " .. bar.frame .. "Button" .. n .. ":Keybind"
end

-- Every setting: its default, and either limits { low, high } or the values it can take.
-- shared: a bar without a value of its own uses the shared look's.
local function Range(default, low, high, shared) return { default = default, low = low, high = high, shared = shared } end
local function One(default, values, shared)
    local known = {}
    for _, value in ipairs(values) do known[value] = true end
    return { default = default, values = values, known = known, shared = shared }
end
local function Flag(default, shared) return { default = default, flag = true, shared = shared } end
local function Color(default) return { default = default, color = true, shared = true } end
local EDGES = { "OUTLINE", "THICKOUTLINE", "SHADOW", "OUTLINESHADOW", "NONE" }
local TURNS = { "none", "bar2", "bar3", "bar4", "bar5", "bar6", "bar7", "bar8", "bar9", "bar10" }
local S = {
    -- one bar's own
    enabled = One("game", { "game", "on", "off" }),   -- "game": as the player's own Action Bars options say
    buttons = Range(PER_BAR, 1, PER_BAR),             -- how many show
    perLine = Range(PER_BAR, 1, PER_BAR),             -- buttons in a row before the next one starts
    growUp = Flag(false),                             -- the next row goes above
    growLeft = Flag(false),                           -- the first button is the rightmost
    show = One("always", { "always", "combat", "peace", "target", "group", "never" }),
    layer = One("medium", { "low", "medium", "high" }),   -- which of TwichUI's and other addons' frames it lies over
    -- the first bar only: another bar's actions while a key is held, or with a friendly target
    turnShift = One("none", TURNS), turnCtrl = One("none", TURNS), turnAlt = One("none", TURNS), turnFriend = One("none", TURNS),
    -- the shared look
    size = Range(40, 24, 64, true),                   -- a button's width and height
    spacing = Range(4, 0, 16, true),
    empties = Flag(false, true),                      -- show the empty slots; the first bar does unless told otherwise
    opacity = Range(100, 10, 100, true),
    fade = One("never", { "never", "mouse", "combat", "living" }, true),   -- when it dims to restOpacity
    restOpacity = Range(0, 0, 90, true),
    quietOpacity = Range(35, 0, 90, true),            -- "living": how faint a bar gets while resting
    livingRole = One("standard", { "standard", "utility", "combat" }, true),
    fadeWait = One("short", { "short", "medium", "long" }, true),   -- how long it stays after the pointer left
    fadeSpeed = One("soft", { "quick", "soft", "slow" }, true),
    tooltip = One("always", { "always", "peace", "never" }, true),
    frame = One("iron", { "iron", "brass", "minimal", "none" }, true),   -- the Design Studio's action button trims
    trimWeight = One("medium", { "slim", "medium", "broad" }, true),   -- how broad the trim's metal is
    zoom = Range(8, 0, 20, true),                     -- how much of the icon's own edge is cut off, in percent
    plate = One("none", { "none", "panel" }, true),   -- something behind the whole bar
    platePadding = Range(6, 0, 16, true),
    plateOpacity = Range(80, 10, 100, true),
    swipe = Range(72, 20, 90, true),                  -- how dark a cooldown is
    global = One("soft", { "same", "soft", "none" }, true),   -- how the global cooldown's sweep compares with a real one
    edge = Flag(false, true),                         -- the bright line at a cooldown's edge
    numbers = One("game", { "game", "on", "off" }, true),
    reverse = Flag(false, true),                      -- the sweep fills the icon instead of clearing it
    numbersSize = Range(100, 60, 160, true),
    quality = Flag(true, true),                       -- a thin line in an item's quality color
    range = One("button", { "button", "key" }, true), -- what turns red when the target is too far away
    -- effects (Effects.lua)
    proc = One(G and G.METAL or "proc", procLooks, true),  -- an absent choice follows the shipped look
    procTint = One("gold", { "gold", "class", "color" }, true),
    procColor = Color("ff9b8ceb"),
    procMotion = One("moving", { "moving", "breathing", "still" }, true),
    procSpeed = Range(100, 25, 300, true),
    procSize = Range(100, 80, 130, true),
    procOpacity = Range(100, 20, 100, true),
    procHalo = Range(100, 0, 150, true),
    procTrail = Range(100, 0, 150, true),
    procThickness = Range(2, 1, 6, true),             -- the plain outline's, in pixels
    procSound = { default = "none", text = true, shared = true },
    ready = One("shimmer", { "none", "shimmer", "pulse" }, true),                 -- when a cooldown ends
    readyCharge = Flag(true, true),                   -- also when a charge comes back
    readySound = { default = "none", text = true, shared = true },
    light = Flag(true, true),                         -- the rim lights under the pointer, on a press, when ready
    cooldownLight = Flag(true, true),                 -- the border goes cold on cooldown and warms before ready
    cooldownAwakening = Flag(false, true),             -- native perimeter presentation where the duration can be assigned safely
    chargeEmbers = Flag(false, true),                  -- one pip per readable charge on a spell
    readyAccent = One("none", { "none", "flare", "sparks", "mist" }, true),   -- thrown off the border when ready
    press = One("soft", { "none", "soft", "strong" }, true),
    hover = One("soft", { "none", "soft", "bright" }, true),
    font = { default = "default", text = true, shared = true },
    outline = One("OUTLINE", EDGES, true),            -- what sets the lettering off from the icon
}
local CORNERS = { "TOPLEFT", "TOP", "TOPRIGHT", "CENTER", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
A.CORNERS = CORNERS
for label, d in pairs({ key = { true, "TOPRIGHT", "ffd8cfbc" }, count = { true, "BOTTOMRIGHT", "ffeae3d5" }, name = { true, "BOTTOM", "ffd8cfbc" } }) do
    S[label .. "Show"] = Flag(d[1], true)
    S[label .. "Size"] = Range(100, 60, 160, true)
    S[label .. "Color"] = Color(d[3])
    S[label .. "Corner"] = One(d[2], CORNERS, true)
    S[label .. "X"], S[label .. "Y"] = Range(0, -16, 16, true), Range(0, -16, 16, true)   -- from that corner
    S[label .. "Font"] = { default = "bar", text = true, shared = true }                  -- "bar": the bar's font and outline
    S[label .. "Outline"] = One("bar", { "bar", unpack(EDGES) }, true)
end
A.SETTINGS = S
A.SHARED = "all"

-- The two side bars stand upright, as the game's do; stance and pet buttons are small.
local OWN = { bar1 = { empties = true }, bar4 = { perLine = 1 }, bar5 = { perLine = 1 }, bar9 = { enabled = "off" }, bar10 = { enabled = "off" },
    stance = { size = 32, buttons = 10, perLine = 10, nameShow = false },
    pet = { size = 32, buttons = 10, perLine = 10, nameShow = false } }

local function Known(id) return id == A.SHARED or A.byId[id] ~= nil end

function A.Valid(key, value, id)
    local spec = S[key]
    if not spec then return false end
    if spec.flag then return type(value) == "boolean" end
    if spec.known then return spec.known[value] == true end
    if spec.color then return type(value) == "string" and value:match("^%x%x%x%x%x%x%x%x$") ~= nil end
    if spec.text then return type(value) == "string" and value ~= "" and #value <= 80 end
    local high = spec.high
    if id and A.byId[id] and (key == "buttons" or key == "perLine") then high = A.byId[id].count end
    return type(value) == "number" and value % 1 == 0 and value >= spec.low and value <= high
end

-- Looks of the first 2.7 builds, as the trim closest to each. frameColor went with them.
local LEGACY = { frame = { forged = "iron", class = "iron", color = "iron", gilt = "brass", leather = "brass" } }
A.RETIRED = { frameColor = true }
function A.Current(key, value)
    local names = LEGACY[key]
    return names and names[value] or value
end

local function Ui()
    return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil
end
local GEOMETRY = { size = true, spacing = true, buttons = true, perLine = true }
local function RelatedPositions(id)
    local ui = Ui()
    return A.byId[id] and not A.byId[id].kind and ui and ui.actionBarArrangement ~= nil
end
local function Saved(field, id)
    local ui = Ui()
    local all = ui and ui[field]
    local one = type(all) == "table" and all[id]
    return type(one) == "table" and one or nil
end

-- What a bar has without a value of its own: what kind of bar it is, then the shared look, then the default.
function A.Default(id, key)
    local own = OWN[id]
    if own and own[key] ~= nil then return own[key] end
    local spec = S[key]
    if spec.shared and id ~= A.SHARED then
        local shared = Saved("actionBars", A.SHARED)
        local value = shared and A.Current(key, shared[key])
        if A.Valid(key, value) then return value end
    end
    return spec.default
end

function A.Get(id, key)
    local saved = Saved("actionBars", id)
    local value = saved and A.Current(key, saved[key])
    if A.Valid(key, value, id) then return value end
    return A.Default(id, key)
end

-- The player's own value for a bar, or nil while it follows the default.
function A.Own(id, key)
    local saved = Saved("actionBars", id)
    local value = saved and A.Current(key, saved[key])
    if A.Valid(key, value, id) then return value end
end

local quiet = false
function A.Quiet() return quiet end
local listeners = {}
-- fn(what, id): "config", "position" or "state" (id is the bar, or nil for all of them).
function A.OnChange(fn)
    for _, known in ipairs(listeners) do if known == fn then return end end
    listeners[#listeners + 1] = fn
end
function A.Notify(what, id)
    if A.Quiet() then return end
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
    if not (Known(id) and A.Valid(key, value, id)) then return false end
    if id == A.SHARED and not S[key].shared then return false end
    if A.Get(id, key) == value then return true end
    local saved = Store("actionBars", id)
    if not saved then return false end
    if value == A.Default(id, key) then saved[key] = nil else saved[key] = value end
    A.Notify("config", id ~= A.SHARED and not (GEOMETRY[key] and RelatedPositions(id)) and id or nil)
    return true
end

-- The shared settings a bar has its own value for, and forgetting them all.
function A.Overrides(id)
    local saved, count = Saved("actionBars", id), 0
    for key, value in pairs(saved or {}) do
        if S[key] and S[key].shared and A.Valid(key, A.Current(key, value), id) then count = count + 1 end
    end
    return count
end
function A.UseShared(id)
    local saved = A.byId[id] and Saved("actionBars", id)
    if not saved or A.Overrides(id) == 0 then return false end
    for key in pairs(saved) do if S[key] and S[key].shared then saved[key] = nil end end
    A.Notify("config", not RelatedPositions(id) and id or nil)
    return true
end
-- Puts every bar, or one, back to how it shipped. Places are Unlock Mode's.
function A.Reset(id)
    local ui = Ui()
    if not (ui and type(ui.actionBars) == "table") then return end
    if id then ui.actionBars[id] = nil else ui.actionBars = nil end
    A.Notify("config", id ~= A.SHARED and not RelatedPositions(id) and id or nil)
end

-- The Design Studio's action button trims (Components.lua: C.Socket), as one choice for every bar. A bar's own trim stays.
A.STYLES = {
    { id = "iron", name = "Dark Iron", note = "Dark worked iron.", values = { frame = "iron" } },
    { id = "brass", name = "Antique Brass", note = "Warm, aged brass.", values = { frame = "brass" } },
    { id = "minimal", name = "Minimal Charcoal", note = "A quiet, thin edge.", values = { frame = "minimal" } },
}
local STYLE_KEYS = { "frame" }
function A.StyleInUse()
    for _, style in ipairs(A.STYLES) do
        local same = true
        for _, key in ipairs(STYLE_KEYS) do same = same and A.Get(A.SHARED, key) == style.values[key] end
        if same then return style.id end
    end
end
-- Several settings as one change: the bars are laid out once.
local function Together(fn)
    quiet = true
    local ok, err = pcall(fn)
    quiet = false
    if not ok then error(err, 0) end
    A.Notify("config")
end
A.Together = Together
function A.ApplyStyle(id)
    for _, style in ipairs(A.STYLES) do
        if style.id == id then
            Together(function() for _, key in ipairs(STYLE_KEYS) do A.Set(A.SHARED, key, style.values[key]) end end)
            return true
        end
    end
    return false
end

-- Arrangements place existing action pages. The newer presets keep a responsive base position for
-- each row or wing. A place set in Unlock Mode takes priority over that base.
local ROW = { perLine = 12, show = "always", fade = "never" }
local UTILITY = { perLine = 6, show = "always", fade = "living", livingRole = "utility" }
local COMBAT = { perLine = 6, show = "always", fade = "living", livingRole = "combat" }
local COLUMN = { perLine = 1, show = "always", fade = "living", livingRole = "combat" }
A.ARRANGEMENTS = {
    { id = "game", name = "As in the game", note = "The bars you turned on in the game's own options.", bars = nil },
    { id = "minimal", name = "One bar", note = "The main bar alone, low in the middle.", bars = {} },
    { id = "compact", name = "Compact", note = "Two centered rows.", rows = { "bar1", "bar2" }, bars = { bar1 = ROW, bar2 = ROW } },
    { id = "expanded", name = "Expanded", note = "Two centered rows with a wing on each side.", rows = { "bar1", "bar2" },
        left = "bar4", right = "bar5", bars = { bar1 = ROW, bar2 = ROW, bar4 = UTILITY, bar5 = COMBAT } },
    { id = "stacked", name = "Stacked", note = "Three centered rows.", rows = { "bar1", "bar2", "bar3" },
        bars = { bar1 = ROW, bar2 = ROW, bar3 = ROW } },
    { id = "hybrid", name = "Hybrid", note = "Three centered rows, a wing and a vertical bar.", rows = { "bar1", "bar2", "bar3" },
        left = "bar4", right = "bar5", bars = { bar1 = ROW, bar2 = ROW, bar3 = ROW, bar4 = UTILITY, bar5 = COLUMN } },
}

local function Arrangement(id)
    for _, plan in ipairs(A.ARRANGEMENTS) do if plan.id == id then return plan end end
end
local function ActiveArrangement()
    local ui = Ui()
    return ui and Arrangement(ui.actionBarArrangement) or nil
end
local function PlanEnabled(plan, id)
    if plan.bars then return plan.bars[id] and "on" or "off" end
    return A.byId[id].toggle and "game" or "off"
end

function A.ArrangementInUse()
    local active = ActiveArrangement()
    for _, plan in ipairs(A.ARRANGEMENTS) do
        local same = not plan.rows or plan == active
        for i = 2, 10 do
            local id = "bar" .. i
            same = same and A.Get(id, "enabled") == PlanEnabled(plan, id)
        end
        for id, shape in pairs(plan.bars or {}) do
            for key, expected in pairs(shape) do same = same and A.Get(id, key) == expected end
        end
        if same then return plan.id end
    end
end

function A.IsPrimary(id)
    local plan = ActiveArrangement()
    return id == "bar1" or id == "bar2" and plan and plan.rows ~= nil
end

local function ArrangementBlocked()
    if InCombatLockdown and InCombatLockdown() then return "combat" end
    if R.Unlock and R.Unlock.Active and R.Unlock.Active() then return "editing" end
    if not Ui() then return "unavailable" end
end

function A.Arrange(id)
    local blocked = ArrangementBlocked()
    if blocked then return false, blocked end
    local plan = Arrangement(id)
    if not plan then return false, "invalid" end
    local ui = Ui()
    local snapshot = { arrangement = ui.actionBarArrangement, bars = {} }
    local anchors = R.Unlock and R.Unlock.SavedAnchors and R.Unlock.SavedAnchors() or {}
    Together(function()
        ui.actionBarArrangement = plan.rows and id or nil
        for i = 1, 10 do
            local bar, anchorId = "bar" .. i, "twichui.actionBar" .. i
            local shape = plan.bars and plan.bars[bar]
            local before = { settings = {} }
            snapshot.bars[bar] = before
            local function Change(key, value)
                before.settings[key] = A.Own(bar, key) or false
                A.Set(bar, key, value)
            end
            if i > 1 then Change("enabled", PlanEnabled(plan, bar)) end
            for key, value in pairs(shape or {}) do Change(key, value) end
            if i == 1 or shape or not plan.bars then
                before.moved, before.anchor = true, anchors[anchorId]
                local place = Saved("actionBarPositions", bar)
                if place then before.position = { x = place.x, y = place.y } end
                if type(ui.actionBarPositions) == "table" then ui.actionBarPositions[bar] = nil end
                if type(ui.unlockAnchors) == "table" then ui.unlockAnchors[anchorId] = nil end
            end
        end
        ui.unlockUndo = { kind = "actionBars", label = plan.name, data = snapshot }
    end)
    return true
end

function A.CanUndoArrangement()
    local ui = Ui()
    local record = ui and ui.unlockUndo
    return type(record) == "table" and record.kind == "actionBars"
end

-- Every setting of a bar as it stands: what the geometry, the renderer and the previews work from.
function A.Values(id)
    local out = {}
    for key in pairs(S) do out[key] = A.Get(id, key) end
    return out
end

-- A stance bar is only as long as the stances known. Changes v and returns it.
function A.Trim(id, v)
    if A.byId[id].kind == "stance" and R.ActionBarSmall then
        v.buttons = math.max(1, math.min(v.buttons, R.ActionBarSmall.Count("stance")))
    end
    return v
end

-- A bar's size on screen for some settings: { size, spacing, buttons, perLine }.
function A.Footprint(v)
    local across = math.min(v.perLine, v.buttons)
    local down = math.ceil(v.buttons / v.perLine)
    return across * v.size + (across - 1) * v.spacing, down * v.size + (down - 1) * v.spacing
end

-- Where button n sits, from the bar's top left corner.
function A.Cell(n, v)
    local column, row = (n - 1) % v.perLine, math.floor((n - 1) / v.perLine)
    if v.growLeft then column = math.min(v.perLine, v.buttons) - 1 - column end
    if v.growUp then row = math.ceil(v.buttons / v.perLine) - 1 - row end
    local step = v.size + v.spacing
    return column * step, -row * step
end

local STACK = { bar1 = 0, bar2 = 1, bar3 = 2, bar6 = 3, bar7 = 4, bar8 = 5, bar9 = 6, bar10 = 7 }   -- rows above the bottom of the screen
local SIDE = { bar4 = 0, bar5 = 1 }                                                                  -- columns from its right edge
local BOTTOM_GAP, SIDE_GAP = 96, 8   -- above the micro menu, the bags and the experience bars; nothing beside the right edge

local function StandardPosition(id, w, h)
    local size, gap = S.size.default, S.spacing.default
    local step = size + gap
    if SIDE[id] then return math.floor(w / 2 - SIDE_GAP - size / 2 - SIDE[id] * step), 0 end
    local base = -h / 2 + BOTTOM_GAP + size / 2
    if STACK[id] then return 0, math.floor(base + STACK[id] * step) end
    -- stance and pet bars sit either side of the main bar, clear of it
    local wide = A.Footprint(A.Trim(id, { size = OWN[id].size, spacing = gap, buttons = 10, perLine = 10 }))
    local across = PER_BAR * step / 2 + 24 + wide / 2
    return math.floor(id == "stance" and -across or across), math.floor(base)
end

-- Each core row has its own center. The wings use the two-row footprint, irrespective of the
-- wings' presence. On a narrow screen a wing that wouldn't fit alongside sits above the stack.
local function ArrangementPositions(plan, sw, sh, values)
    local places = {}
    if not (plan and plan.rows) then return places end
    local function Shape(id)
        local v = values and values[id] or { buttons = A.Get(id, "buttons"), perLine = A.Get(id, "perLine"),
            size = A.Get(id, "size"), spacing = A.Get(id, "spacing") }
        local width, height = A.Footprint(v)
        return width, height, v.spacing
    end
    local base = -sh / 2 + BOTTOM_GAP
    local nextBottom, lastGap, halfCore = base, 0, 0
    for i, id in ipairs(plan.rows) do
        local width, height, gap = Shape(id)
        if i <= 2 then halfCore = math.max(halfCore, width / 2) end
        if i > 1 then nextBottom = nextBottom + math.max(lastGap, gap) end
        places[id] = { 0, math.floor(nextBottom + height / 2 + 0.5) }
        nextBottom, lastGap = nextBottom + height, gap
    end
    local overflow = nextBottom + SIDE_GAP * 2
    local function Wing(id, side)
        if not id then return end
        local width, height = Shape(id)
        local x, bottom = halfCore + SIDE_GAP * 2 + width / 2, base
        local screenLimit = math.max(0, sw / 2 - SIDE_GAP - width / 2)
        if x > screenLimit then
            x, bottom = screenLimit, overflow
            overflow = bottom + height + SIDE_GAP
        end
        places[id] = { side * math.floor(x), math.floor(bottom + height / 2 + 0.5) }
    end
    Wing(plan.left, -1)
    Wing(plan.right, 1)
    return places
end

function A.DefaultPosition(id)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local plan = ActiveArrangement()
    local place = plan and plan.rows and plan.bars[id] and ArrangementPositions(plan, w, h)[id]
    if place then return place[1], place[2] end
    return StandardPosition(id, w, h)
end

function A.ArrangementPreview(plan, sw, sh)
    sw, sh = sw or UIParent:GetWidth(), sh or UIParent:GetHeight()
    local values = {}
    for i = 1, 10 do
        local id = "bar" .. i
        local enabled = PlanEnabled(plan, id)
        local bar = A.byId[id]
        if i == 1 or enabled == "on" or (enabled == "game" and type(GetActionBarToggles) == "function"
            and select(bar.toggle, GetActionBarToggles())) then
            local v = A.Values(id)
            for key, value in pairs(plan.bars and plan.bars[id] or {}) do v[key] = value end
            values[id] = v
        end
    end
    local places, out = ArrangementPositions(plan, sw, sh, values), {}
    for i = 1, 10 do
        local id = "bar" .. i
        local v = values[id]
        if v then
            local x, y = StandardPosition(id, sw, sh)
            if places[id] then x, y = unpack(places[id]) end
            local width, height = A.Footprint(v)
            out[#out + 1] = { id = id, x = x, y = y, width = width, height = height, values = v }
        end
    end
    return out
end

local function Offset(n) return type(n) == "number" and n == n and n > -5000 and n < 5000 end

local ARRANGEMENT_SETTINGS = { enabled = true, perLine = true, show = true, fade = true, livingRole = true }
function A.RestoreArrangement(snapshot)
    local blocked = ArrangementBlocked()
    if blocked then return false, blocked end
    if type(snapshot) ~= "table" or type(snapshot.bars) ~= "table" then return false, "invalid" end
    local ui = Ui()
    local plan = Arrangement(snapshot.arrangement)
    local unlock = R.Unlock
    Together(function()
        ui.actionBarArrangement = plan and plan.rows and plan.id or nil
        for i = 1, 10 do
            local id, before = "bar" .. i, snapshot.bars["bar" .. i]
            if type(before) == "table" and type(before.settings) == "table" then
                for key, value in pairs(before.settings) do
                    if ARRANGEMENT_SETTINGS[key] and (value == false or A.Valid(key, value, id)) then
                        Store("actionBars", id)[key] = value ~= false and value or nil
                    end
                end
                if before.moved == true then
                    local p = before.position
                    if type(p) == "table" and Offset(p.x) and Offset(p.y) then
                        local saved = Store("actionBarPositions", id)
                        saved.x, saved.y = p.x, p.y
                    elseif type(ui.actionBarPositions) == "table" then ui.actionBarPositions[id] = nil end
                    local anchorId = "twichui.actionBar" .. i
                    local anchor = before.anchor
                    if unlock and unlock.ValidAnchor and unlock.ValidAnchor(anchor) then
                        if type(ui.unlockAnchors) ~= "table" then ui.unlockAnchors = {} end
                        if not unlock.Cycles(ui.unlockAnchors, anchorId, anchor.to) then ui.unlockAnchors[anchorId] = unlock.Copy(anchor) end
                    elseif type(ui.unlockAnchors) == "table" then ui.unlockAnchors[anchorId] = nil end
                end
            end
        end
    end)
    return true
end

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

-- Whether the player wants a bar: their own choice, else the game's Action Bars options. Bar 1 is always there.
function A.Shown(id)
    local bar = A.byId[id]
    if bar.pages then return true end
    local wanted = A.Get(id, "enabled")
    if wanted ~= "game" then return wanted == "on" end
    if bar.kind then return true end
    if not bar.toggle or type(GetActionBarToggles) ~= "function" then return false end
    return (select(bar.toggle, GetActionBarToggles())) and true or false
end
