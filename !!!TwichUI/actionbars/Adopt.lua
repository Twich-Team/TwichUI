-- TwichUI action bars: taking over from EllesmereUI without losing a bar. Main.lua asks the player, this file reads what
-- they have and sets ours out.
--
-- EllesmereUI's saved settings and the places of its bars are read, at the switch or when the player asks for it again,
-- and never written. Only the layout comes over: which bars there are, where, how big, how many rows and when they show. What is on
-- a bar and what its keys are is the game's and stays as it is.

local R = TwichUI
local A = R.ActionBars
local D = {}
R.ActionBarAdopt = D

local FOLDER = "EllesmereUIActionBars"
local THEIRS = { stance = "StanceBar", pet = "PetBar", bar1 = "MainBar" }   -- the rest are Bar2 to Bar10
local SHOW = { in_combat = "combat", out_of_combat = "peace", in_raid = "group", in_party = "group",
    hide_in_combat = "peace", hide_out_of_combat = "combat" }

local function Hidden(value) return issecretvalue and issecretvalue(value) or false end
local function Table(value) return type(value) == "table" and value or nil end
local function Number(value) return not Hidden(value) and type(value) == "number" and value == value and value or nil end
local function Within(key, value)
    return math.max(A.SETTINGS[key].low, math.min(A.SETTINGS[key].high, math.floor(value + 0.5)))
end

-- When a bar of theirs shows, in our words: a "show" value and whether it waits for the pointer. A rule we have no equal
-- for shows the bar: better one too many than one gone.
local function When(s)
    local mode, one = s.barVisibility, nil
    for name, on in pairs(Table(s.visibilityModes) or {}) do
        if on then
            if one then return "always", false end   -- several at once
            one = name
        end
    end
    mode = one or mode
    if mode == "mouseover" or (s.mouseoverEnabled and not SHOW[mode]) then return "always", true end
    if SHOW[mode] then return SHOW[mode], false end
    return s.visHideNoTarget and "target" or "always", false
end

-- Rows and order. Their upright bars with several columns fill downwards and ours across: the outline is the same.
local function Shape(s, count)
    local buttons = Number(s.overrideNumIcons) or Number(s.numIcons) or count
    if buttons < 1 or buttons > count then buttons = count end
    buttons = math.floor(buttons)
    local lines = math.max(1, math.min(buttons, math.floor(Number(s.overrideNumRows) or Number(s.numRows) or 1)))
    local long = math.ceil(buttons / lines)
    lines = math.ceil(buttons / long)
    local upright = s.orientation == "vertical"
    local order = s.iconOrder or (s.reverseIconOrder and "reversed") or "default"
    local grow = type(s.growDirection) == "string" and s.growDirection:lower() or "up"
    local right, up = order == "TOPRIGHT" or order == "BOTTOMRIGHT", nil
    if upright then
        up = order == "reversed" or order == "BOTTOMLEFT" or order == "BOTTOMRIGHT"
    else
        right = right or order == "reversed"
        up = grow == "up" or grow == "center"
        if order == "TOPLEFT" or order == "TOPRIGHT" then up = false elseif order:find("^BOTTOM") then up = true end
    end
    return { buttons = buttons, perLine = upright and lines or lines == 1 and count or long,
        growLeft = right, growUp = up and (upright or lines > 1) },
        upright and lines or long
end

local function Key(bar) return THEIRS[bar.id] or "Bar" .. bar.index end
-- Bars 9 and 10 are off until their owner shows them. Their defaults are not saved, so a missing value means that one.
local function Away(bar, s)
    if s.enabled == false or s.alwaysHidden or s.barVisibility == "never" then return true end
    return not bar.command and s.barVisibility == nil and s.alwaysHidden == nil
end

-- Its place from the frame on screen: the middle, from the middle of the screen, and the button size its width gives.
local function Live(bar, frame, across, gap)
    if not (frame and frame.GetCenter) then return nil end
    local x, y = frame:GetCenter()
    local wide, scale, whole = Number(frame:GetWidth()), Number(frame:GetEffectiveScale()), Number(UIParent:GetEffectiveScale())
    x, y = Number(x), Number(y)
    if not (x and y and wide and scale and whole) or whole <= 0 or scale <= 0 then return nil end
    scale = scale / whole
    local size = (wide - (across - 1) * gap) / across * scale
    return x * scale - UIParent:GetWidth() / 2, y * scale - UIParent:GetHeight() / 2, size >= 8 and size <= 200 and size or nil
end

local AT = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, TOP = { 0, 1 }, BOTTOM = { 0, -1 }, CENTER = { 0, 0 },
    TOPLEFT = { -1, 1 }, TOPRIGHT = { 1, 1 }, BOTTOMLEFT = { -1, -1 }, BOTTOMRIGHT = { 1, -1 } }
-- Its place from what they saved: a point of the bar at a point of the screen. The very middle is their "not placed yet".
local function Saved(pos, w, h)
    local own, x, y = pos and AT[pos.point], pos and Number(pos.x), pos and Number(pos.y)
    local other = own and AT[pos.relPoint or pos.point]
    if not (other and x and y) or (pos.point == "CENTER" and x == 0 and y == 0) then return nil end
    return other[1] * UIParent:GetWidth() / 2 + x - own[1] * w / 2, other[2] * UIParent:GetHeight() / 2 + y - own[2] * h / 2
end

-- One bar of theirs. x and y are missing when nothing says where it is.
local function Bar(bar, s, profile)
    local frame = _G["EABBar_" .. Key(bar)]
    local shown = frame and frame:IsShown()
    -- a bar of theirs that is on screen is one the player has, whatever hides it in general
    if Away(bar, s) and (s.enabled == false or Hidden(shown) or not shown) then return { on = false } end
    local v, across = Shape(s, bar.count)
    local known = bar.kind == "stance" and R.ActionBarSmall and R.ActionBarSmall.Count("stance") or 0
    if known > 0 then across = math.min(across, known) end   -- their stance bar is only as long as the stances known
    local gap = math.max(0, Number(s.buttonPadding) or 2)
    local own = Number(s.buttonWidth)
    local x, y, size = Live(bar, frame, across, gap)
    size = size or own and own > 0 and own or bar.kind and 30 or 45   -- the game's own button sizes
    local w, h = A.Footprint({ size = size, spacing = gap, buttons = known > 0 and math.min(v.buttons, known) or v.buttons, perLine = v.perLine })
    if not x then
        x, y = Saved(Table(Table(profile.barPositions) and profile.barPositions[Key(bar)]), w, h)
    end
    if x and (math.abs(x) > UIParent:GetWidth() / 2 or math.abs(y) > UIParent:GetHeight() / 2) then x, y = nil, nil end   -- off screen
    local show, pointer = When(s)
    v.size, v.spacing, v.show = Within("size", size), Within("spacing", gap), show
    v.fade, v.restOpacity = pointer and "mouse" or "never", 0
    local alpha = Number(pointer and s._savedBarAlpha or not pointer and s.mouseoverAlpha) or 1
    v.opacity = Within("opacity", 100 * (alpha > 0 and alpha or 1))
    if not bar.kind then v.empties = s.alwaysShowButtons ~= false end
    return { on = true, x = x, y = y, w = w, h = h, values = v }
end

-- A bar without a place of its own may hang on the side of another one, which may hang on a third.
local function Hang(plan, bars, links, id, depth)
    local one, link = plan[id], Table(links[bars[id]])
    if not one.on or one.x or not link or depth > #A.BARS then return end
    for target, key in pairs(bars) do
        local at, side = key == link.target and plan[target], AT[link.side]
        if at and at.on and side and link.mode ~= "POINT" then
            Hang(plan, bars, links, target, depth + 1)
            if at.x then
                one.x = at.x + side[1] * (at.w + one.w) / 2 + (Number(link.offsetX) or 0)
                one.y = at.y + side[2] * (at.h + one.h) / 2 + (Number(link.offsetY) or 0)
            end
        end
    end
end

local function Profile()
    local db = Table(EllesmereUIDB)
    local profile = db and Table(db.profiles) and Table(db.profiles[db.activeProfile or "Default"])
    profile = profile and Table(profile.addons) and Table(profile.addons[FOLDER])
    return profile and Table(profile.bars) and profile or nil
end
local function Read()
    local profile = Profile()
    if not profile then return nil end
    local plan, keys = {}, {}
    for _, bar in ipairs(A.BARS) do
        plan[bar.id], keys[bar.id] = Bar(bar, Table(profile.bars[Key(bar)]) or {}, profile), Key(bar)
    end
    local links = Table(EllesmereUIDB.unlockAnchors) or {}
    for _, bar in ipairs(A.BARS) do Hang(plan, keys, links, bar.id, 1) end
    return plan
end
-- Their layout as it stands, or nil when it can't be read. It works with their bars running, and from what they saved
-- after they were turned off, as long as the rest of EllesmereUI is on.
function D.Read()
    local ok, plan = pcall(Read)
    if not ok then R.Fault("action bars", plan) end
    return ok and plan or nil
end
function D.Available()
    local ok, profile = pcall(Profile)
    return ok and profile ~= nil
end

-- Whether any slot of a bar holds something. What the game hides counts: it is not nothing.
local function Holds(bar)
    for n = 1, bar.count do
        local kind = GetActionInfo((bar.page - 1) * A.PER_BAR + n)
        if Hidden(kind) or kind then return true end
    end
    return false
end

-- TwichUI's own layout with the bars the player had: theirs where it could be read, else every bar that holds something.
-- A bar the player already turned on or off in TwichUI stays so.
function D.Keep(plan)
    A.Together(function()
        for _, bar in ipairs(A.BARS) do
            if not bar.pages and A.Own(bar.id, "enabled") == nil then
                if plan and not (bar.kind and plan[bar.id].on) then
                    A.Set(bar.id, "enabled", plan[bar.id].on and "on" or "off")
                elseif not plan and bar.page and Holds(bar) then
                    A.Set(bar.id, "enabled", "on")
                end
            end
        end
    end)
end

-- Their layout on our bars. Looks, effects and keys are not part of it. Returns the names of the bars that are on but
-- whose place could not be told: those stay where they are.
function D.Apply(plan)
    local lost = {}
    A.Together(function()
        local first = plan.bar1.values
        if first then for _, key in ipairs({ "size", "spacing" }) do A.Set(A.SHARED, key, first[key]) end end
        for _, bar in ipairs(A.BARS) do
            local one = plan[bar.id]
            if bar.pages then
                if not one.on then A.Set(bar.id, "show", "never") end   -- the first bar is always there
            else
                A.Set(bar.id, "enabled", one.on and (bar.kind and "game" or "on") or "off")
            end
            if one.on then
                for key, value in pairs(one.values) do A.Set(bar.id, key, value) end
                if one.x then A.SetPosition(bar.id, one.x, one.y) elseif not bar.kind then lost[#lost + 1] = bar.name end
            end
        end
    end)
    return lost
end

-- Bars 9 and 10 have no bindings in the game: their keys belong to whichever addon draws them.
function D.LosesKeys()
    for n = 1, 2 * A.PER_BAR do
        local command = ("EUI_BAR%d_BUTTON%d"):format(n > A.PER_BAR and 10 or 9, (n - 1) % A.PER_BAR + 1)
        if GetBindingKey(command) then return true end
    end
    return false
end
