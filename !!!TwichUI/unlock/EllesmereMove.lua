-- TwichUI: taking over places that EllesmereUI's Unlock Mode used to hold.
-- Earlier versions could hand some TwichUI elements to EllesmereUI ("Use EllesmereUI Unlock Mode"). TwichUI places them
-- itself now, so each profile that had the choice on is moved over once: the element's place on screen is read from
-- EllesmereUI (which alone knows its anchor links), written to TwichUI's own record, and the choice is turned off.
--
-- To read it, a plain hidden stand-in is registered under the same key as before, EllesmereUI is asked to apply that
-- element's anchor, and the stand-in's centre is read twice; nothing is written until both readings agree. Nothing of
-- EllesmereUI's saved data is read or written. Without EllesmereUI installed the saved place is already what shows, so
-- only the choice is turned off. With it installed but not loaded, the profile stays pending.
--
-- ui.euiMove[choice] = { from = { [element] = the old record, or false }, to = { [element] = the place read } } is kept
-- in the profile, so a move can be undone by hand.

local R = TwichUI
local M = {}
R.EllesmereMove = M

local FIRST, AGAIN, TRIES, MARGIN = 5, 3, 4, 8

local function Ui() return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil end
local function Copy(v) if type(v) ~= "table" then return false end return { x = v.x, y = v.y } end
local function Round(v) return math.floor(v * 10 + 0.5) / 10 end

---------------------------------------------------------------------------
-- What moves. place() is where TwichUI itself would show it, set(x, y) puts it somewhere, held() is where the old mover
-- put it for the stored record; all in screen units from the screen's centre. raw() is the stored record.
---------------------------------------------------------------------------
local function Feature(module, choice, key, label, order, record, footprint, place, set)
    return { choice = choice, key = key, label = label, order = order, raw = record, size = footprint, place = place, set = set,
        held = place, source = module }
end

local function NavItem(kind, key, label, order, pref, default)
    local function Scale() return UIParent:GetScale() end
    local function Size()
        local m = kind == "frame" and R.NavFrame or R.NavArrow
        if m and m.Footprint then return m.Footprint() end
        return 100, 60
    end
    return { choice = "navigation", key = key, label = label, order = order, size = Size,
        raw = function() return R.NavPrefs.Get(pref) end,
        place = function()
            local p = R.NavPrefs.Get(pref)
            if p then return p.x * Scale(), p.y * Scale() end
            return default(Size)
        end,
        -- what EllesmereUI wrote was in screen units; TwichUI's own place for these is in its own
        set = function(x, y) R.NavPrefs.Set(pref, { x = Round(x / Scale()), y = Round(y / Scale()) }) end,
        -- the old mover took the record's numbers as screen units, whatever TwichUI's own drag meant by them
        held = function()
            local p = R.NavPrefs.Get(pref)
            if p then return p.x, p.y end
            return default(Size)
        end }
end

local function Items()
    local out = {}
    local F, C, RB, BB = R.FoodDrink, R.Camping, R.CampingRest, R.BuffBack
    if F then
        out[#out + 1] = Feature(F, "foodDrink", "TwichUI_FoodDrink", "TwichUI Food & Drink", 900,
            function() return Ui() and Ui().foodDrinkPosition end,
            function() local w, h = F.Footprint() return w, h end, F.Position, F.SetPosition)
    end
    if C then
        out[#out + 1] = Feature(C, "camping", "TwichUI_CampingBar", "TwichUI Camping bar", 906,
            function() return Ui() and Ui().campingBarPosition end, C.Footprint, C.Position, C.SetPosition)
    end
    if RB and C then
        out[#out + 1] = Feature(RB, "camping", "TwichUI_CampingRest", "TwichUI Sleeping bag bar", 907,
            function() return Ui() and Ui().campingRestPosition end, RB.Footprint, RB.Position, RB.SetPosition)
    end
    if BB then
        out[#out + 1] = Feature(BB, "buffBack", "TwichUI_BuffBack", "TwichUI Return the Favor", 909,
            function() local x, y = BB.Place() return { x = x, y = y } end,
            function()
                local w, h = BB.Footprint()
                local s = BB.Get("scale") / 100
                return w * s, h * s
            end, BB.Place, BB.SetPlace)
    end
    if R.NavPrefs then
        out[#out + 1] = NavItem("frame", "TwichUI_NavFrame", "TwichUI Navigation", 910, "position", function(size)
            local _, h = size()
            return 0, UIParent:GetHeight() / 2 - 140 - h / 2
        end)
        out[#out + 1] = NavItem("arrow", "TwichUI_NavArrow", "TwichUI Navigation Arrow", 911, "arrowPosition",
            function() return 0, 220 end)
    end
    return out
end

-- The choices themselves. Timeflow only ever drew from its own record, so turning its choice off is the whole move.
local CHOICES = {
    foodDrink = {
        on = function() return TwichUIDB.modules and TwichUIDB.modules.foodDrinkUnlock == true end,
        off = function() TwichUIDB.modules.foodDrinkUnlock = false end,
    },
}
local function Choice(name, source)
    CHOICES[name] = {
        on = function() return R[source] ~= nil and R[source].Get("unlockMode") == true end,
        off = function() R[source].Set("unlockMode", false) end,
    }
end
Choice("camping", "Camping")
Choice("buffBack", "BuffBack")
Choice("navigation", "NavPrefs")
Choice("timeflow", "TimeflowConfig")

local ITEMS                       -- built on first use, once every feature has loaded
local stands = {}                 -- key -> the registered stand-in
local reading = {}                -- key -> true while EllesmereUI should treat the element as shown
local running, again = false, false

local function InCombat() return InCombatLockdown and InCombatLockdown() and true or false end

local function Pending()
    if not Ui() or type(TwichUIDB.modules) ~= "table" then return {} end
    local out = {}
    for name, choice in pairs(CHOICES) do
        if choice.on() then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end
M.Pending = Pending

local function Record(name)
    local ui = Ui()
    ui.euiMove = type(ui.euiMove) == "table" and ui.euiMove or {}
    local r = ui.euiMove[name]
    if type(r) ~= "table" or type(r.from) ~= "table" or r.done then
        r = { from = {}, to = {}, first = type(r) == "table" and (r.first or r.from) or nil }
        ui.euiMove[name] = r
    end
    r.to = type(r.to) == "table" and r.to or {}
    return r
end

-- The stored place is no longer the one first seen: the player moved it since, and that stands.
local function Moved(record, item)
    local was, now = record.from[item.key], item.raw()
    if not was then return type(now) == "table" end
    return type(now) ~= "table" or now.x ~= was.x or now.y ~= was.y
end

local function Finish(name)
    Record(name).done = true
    CHOICES[name].off()
end

local function Clamp(v, size)
    local edge = size / 2 - MARGIN
    return math.max(-edge, math.min(edge, v))
end

-- The stand-in's centre from the screen's centre, or nil when it has no place yet.
local function Read(key)
    local s = stands[key]
    if not s then return nil end
    local cx, cy = s:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local scale, uscale = s:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not (cx and cy and ux and uy and scale and uscale and uscale > 0) then return nil end
    return (cx * scale - ux * uscale) / uscale, (cy * scale - uy * uscale) / uscale
end

local function Api()
    local e = EllesmereUI
    if type(e) == "table" and type(e.RegisterUnlockElements) == "function" and type(e.MakeUnlockElement) == "function" then return e end
end

local function Installed()
    if not (C_AddOns and C_AddOns.DoesAddOnExist) then return true end
    return C_AddOns.DoesAddOnExist("EllesmereUI") and true or false
end

local function Register(e, items)
    local elements = {}
    for _, item in ipairs(items) do
        if not stands[item.key] then
            local s = CreateFrame("Frame", nil, UIParent)
            local function Size()
                local w, h = item.size()
                return math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5))
            end
            local function Put()
                s:SetSize(Size())
                s:ClearAllPoints()
                s:SetPoint("CENTER", UIParent, "CENTER", item.held())
            end
            Put()
            stands[item.key] = s
            elements[#elements + 1] = e.MakeUnlockElement({
                key = item.key, label = item.label, group = "TwichUI", order = item.order, noResize = true,
                getFrame = function() return s end,
                getSize = Size,
                isHidden = function() return not reading[item.key] end,
                savePos = function() end,
                loadPos = function()
                    local x, y = item.held()
                    return { point = "CENTER", relPoint = "CENTER", x = x, y = y }
                end,
                clearPos = function() end,
                applyPos = function() if not reading[item.key] then Put() end end,
            })
        end
    end
    if #elements > 0 then e:RegisterUnlockElements(elements) end
end

local Run

local function Later(seconds, fn)
    C_Timer.After(seconds, function()
        local ok, err = pcall(fn)
        if not ok then
            running = false
            if R.Diag and R.Diag.Error then R.Diag.Error("ellesmere move", err) end
        end
    end)
end

local function Stop()
    running = false
    for key in pairs(reading) do reading[key] = nil end
    if again then again = false M.Schedule() end
end

-- Writes what was read. Everything is read before anything is written, so one element anchored to another holds still.
local function Commit(names, items, places)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local todo = {}
    for _, item in ipairs(items) do
        local p = places[item.key]
        local record = Record(item.choice)
        if p and not Moved(record, item) then
            local x, y = Round(Clamp(p[1], w)), Round(Clamp(p[2], h))
            local sx, sy = item.place()
            record.to[item.key] = { x = x, y = y }
            if math.abs(sx - x) > 1 or math.abs(sy - y) > 1 then todo[#todo + 1] = { item, x, y } end
        end
    end
    for _, t in ipairs(todo) do t[1].set(t[2], t[3]) end
    for _, name in ipairs(names) do Finish(name) end
    Stop()
end

local function Sample(names, items, last, tries, generation)
    if not running then return end
    if InCombat() or (R.Profiles and R.Profiles.Generation() ~= generation) then again = true return Stop() end
    local places, same = {}, true
    for _, item in ipairs(items) do
        local x, y = Read(item.key)
        local was = last and last[item.key]
        if x then places[item.key] = { x, y } end
        if not (x and was and math.abs(was[1] - x) < 0.5 and math.abs(was[2] - y) < 0.5) then same = false end
    end
    if same then return Commit(names, items, places) end
    if tries <= 0 then return Stop() end   -- not known yet: tried again at the next login or profile change
    Later(AGAIN, function() Sample(names, items, places, tries - 1, generation) end)
end

function Run()
    if running then again = true return end
    local names = Pending()
    if #names == 0 then return end
    if InCombat() then return end          -- PLAYER_REGEN_ENABLED asks again
    ITEMS = ITEMS or Items()
    local e = Api()
    local read, items, direct = {}, {}, {}
    for _, name in ipairs(names) do
        local record, any = Record(name), false
        for _, item in ipairs(ITEMS) do
            if item.choice == name then
                if record.from[item.key] == nil then record.from[item.key] = Copy(item.raw()) end
                if not Moved(record, item) then any = true end
            end
        end
        if not any or (not e and not Installed()) then direct[#direct + 1] = name
        elseif e then
            read[#read + 1] = name
            for _, item in ipairs(ITEMS) do
                if item.choice == name then items[#items + 1] = item end
            end
        end
    end
    for _, name in ipairs(direct) do Finish(name) end
    if #items == 0 then return end
    running = true
    local ok, err = pcall(Register, e, items)
    if not ok then
        if R.Diag and R.Diag.Error then R.Diag.Error("ellesmere move", err) end
        return Stop()
    end
    for _, item in ipairs(items) do
        reading[item.key] = true
        if type(e.ReapplyOwnAnchor) == "function" then pcall(e.ReapplyOwnAnchor, item.key) end
    end
    local generation = R.Profiles and R.Profiles.Generation()
    Later(AGAIN, function() Sample(read, items, nil, TRIES, generation) end)
end
if R.Perf then Run = R.Perf.Wrap("unlock.ellesmereMove", Run) end
M.Run = Run

local queued = false
-- Waits for EllesmereUI to have placed its own frames.
function M.Schedule()
    if queued or #Pending() == 0 then return end
    queued = true
    Later(FIRST, function() queued = false Run() end)
end

R:On("PLAYER_ENTERING_WORLD", function() M.Schedule() end)
R:On("PLAYER_REGEN_ENABLED", function() M.Schedule() end)
if R.Profiles and R.Profiles.OnApply then R.Profiles.OnApply("views", "ellesmereMove", function() M.Schedule() end) end
