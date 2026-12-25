-- TwichUI action bars: taking over from EllesmereUI without losing a bar. Main.lua asks the player, this file reads what
-- they have and sets ours out.
--
-- EllesmereUI's saved settings and the places of its bars are read, once, while its addon is still running, and never
-- written. Only the layout comes over: which bars there are, where, how big, how many rows and when they show. What is on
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

-- One bar of theirs, or nil when anything about it can't be trusted: { on, x, y, values }.
local function Bar(id, s)
    local bar, frame = A.byId[id], _G["EABBar_" .. (THEIRS[id] or "Bar" .. id:match("%d+"))]
    if not (s and frame and frame.GetCenter) then return nil end
    local shown = frame:IsShown()
    if Hidden(shown) then return nil end
    -- a bar of theirs that is on screen is one the player has, whatever hides it in general
    if s.enabled == false or ((s.alwaysHidden or s.barVisibility == "never") and not shown) then return { on = false } end
    local x, y = frame:GetCenter()
    local wide, scale, whole = frame:GetWidth(), frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    x, y, wide, scale, whole = Number(x), Number(y), Number(wide), Number(scale), Number(whole)
    if not (x and y and wide and scale and whole) or whole <= 0 or scale <= 0 then return nil end
    scale = scale / whole
    x, y = x * scale - UIParent:GetWidth() / 2, y * scale - UIParent:GetHeight() / 2
    if math.abs(x) > UIParent:GetWidth() / 2 or math.abs(y) > UIParent:GetHeight() / 2 then return nil end   -- off screen
    local v, across = Shape(s, bar.count)
    local known = bar.kind == "stance" and R.ActionBarSmall and R.ActionBarSmall.Count("stance") or 0
    if known > 0 then across = math.min(across, known) end   -- their stance bar is only as long as the stances known
    local gap = math.max(0, Number(s.buttonPadding) or 2)
    local size = (wide - (across - 1) * gap) / across * scale
    if size < 8 or size > 200 then return nil end
    local show, pointer = When(s)
    v.size, v.spacing, v.show = Within("size", size), Within("spacing", gap * scale), show
    v.fade, v.restOpacity = pointer and "mouse" or "never", 0
    local alpha = Number(pointer and s._savedBarAlpha or not pointer and s.mouseoverAlpha) or 1
    v.opacity = Within("opacity", 100 * (alpha > 0 and alpha or 1))
    if not bar.kind then v.empties = s.alwaysShowButtons ~= false end
    return { on = true, x = x, y = y, values = v }
end

local function Read()
    local db = Table(EllesmereUIDB)
    local profile = db and Table(db.profiles) and Table(db.profiles[db.activeProfile or "Default"])
    profile = profile and Table(profile.addons) and Table(profile.addons[FOLDER])
    local bars = profile and Table(profile.bars)
    if not bars then return nil end
    local plan = {}
    for _, bar in ipairs(A.BARS) do
        local one = Bar(bar.id, Table(bars[THEIRS[bar.id] or "Bar" .. bar.index]))
        -- all of it, or none; but a stance or pet bar may have nothing to measure yet, and keeps our own place and shape
        if not one and bar.kind then one = { on = true, values = {} } end
        if not one then return nil end
        plan[bar.id] = one
    end
    return plan
end
-- Their layout as it stands, or nil when it can't be read reliably.
function D.Read()
    local ok, plan = pcall(Read)
    return ok and plan or nil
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

-- Their layout on our bars. Looks, effects and keys are not part of it.
function D.Apply(plan)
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
                A.SetPosition(bar.id, one.x, one.y)
            end
        end
    end)
end

-- Bars 9 and 10 have no bindings in the game: their keys belong to whichever addon draws them.
function D.LosesKeys()
    for n = 1, 2 * A.PER_BAR do
        local command = ("EUI_BAR%d_BUTTON%d"):format(n > A.PER_BAR and 10 or 9, (n - 1) % A.PER_BAR + 1)
        if GetBindingKey(command) then return true end
    end
    return false
end
