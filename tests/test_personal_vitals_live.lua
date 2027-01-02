-- Personal Vitals on screen: off until switched on, unit-filtered events, one draw per burst, restricted readings that
-- are only ever handed to the client, and nothing left running when switched off. No Settings page or Test Lab needed
-- by the live files; the settings mock only supplies the client.
dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")

local c = SettingsClient()
local R = c.TwichUI
local V, C = R.PersonalVitals, R.PersonalVitals.Config

-- A restricted value: a number to type(), and an error to anything that would compare or compute with it.
local secrets = setmetatable({}, { __mode = "k" })
local function Secret(n)
    local function Refuse() error("a restricted value was used in Lua", 2) end
    local s = setmetatable({}, { __add = Refuse, __sub = Refuse, __mul = Refuse, __div = Refuse, __mod = Refuse,
        __unm = Refuse, __lt = Refuse, __le = Refuse, __concat = Refuse, __tostring = function() return "secret" end })
    secrets[s] = n
    return s
end
c.issecretvalue = function(v) return secrets[v] ~= nil end
c.type = function(v) if secrets[v] ~= nil then return "number" end return type(v) end

local now = { health = 3000, healthMax = 5000, power = 200, powerMax = 400, powerType = 0, token = "MANA" }
c.UnitHealth = function() return now.health end
c.UnitHealthMax = function() return now.healthMax end
c.UnitPower = function(_, kind) assert(kind == now.powerType, "power is read for the reported type"); return now.power end
c.UnitPowerMax = function() return now.powerMax end
c.UnitPowerType = function() return now.powerType, now.token end
c.UnitClass = function() return "Druid", "DRUID" end
local inCombat = false
c.InCombatLockdown = function() return inCombat end
c.GetPhysicalScreenSize = function() return 3440, 1440 end

-- the client's frames, as far as the live files use them beyond the mock
local made = {}
local create = c.CreateFrame
c.CreateFrame = function(kind, ...)
    local f = create(kind, ...)
    local shown, scale, point, textures, scripts = true, 1, {}, {}, {}
    f.SetScript, f.GetScript = function(_, n, fn) scripts[n] = fn end, function(_, n) return scripts[n] end
    f.Show, f.Hide = function() shown = true end, function() shown = false end
    f.SetShown = function(_, on) shown = on and true or false end
    f.IsShown, f.IsVisible = function() return shown end, function() return shown end
    f.SetScale, f.GetScale = function(_, v) scale = v end, function() return scale end
    f.SetPoint = function(_, ...) point = { n = select("#", ...), ... } end
    f.GetPoint = function() return unpack(point, 1, point.n) end
    local width = 0
    f.SetSize, f.GetWidth = function(_, w) width = w end, function() return width end
    if kind == "StatusBar" then
        textures.fill = f:CreateTexture()
        f.GetStatusBarTexture = function() return textures.fill end
        f.SetStatusBarTexture = function() return true end
        f.SetValue = function(_, v, how) textures.value, textures.how = v, how end
        f.LastEasing = function() return textures.how end
    end
    local unit, global = {}, {}
    f.quietForgedContext, f.style = false, false   -- the mock answers any unknown key with a function
    f.unit, f.global = unit, global
    f.RegisterUnitEvent = function(_, event, token) unit[event] = token; return true end
    f.RegisterEvent = function(_, event) global[event] = true; return true end
    f.UnregisterAllEvents = function() for k in pairs(unit) do unit[k] = nil end for k in pairs(global) do global[k] = nil end end
    made[#made + 1] = f
    return f
end

-- the real design system and renderer, which the settings mock leaves out
for _, file in ipairs({ "design/Components.lua", "design/Pieces.lua", "design/StatusBars.lua", "design/Production.lua", "vitals/Renderer.lua",
    "vitals/Unit.lua", "vitals/Live.lua" }) do
    local chunk = assert(loadfile(ROOT .. file)); setfenv(chunk, c); chunk("!!!TwichUI", {})
end
local L, U = R.PersonalVitalsLive, V.Unit
local faults = {}
R.Fault = function(where, err) faults[#faults + 1] = tostring(where) .. ": " .. tostring(err) end

c.TwichUIDB.modules = c.TwichUIDB.modules or {}
c.TwichUIDB.modules.personalVitals = false
local before = #made
L.Refresh()
assert(not L.Running() and #made == before, "off: nothing is built and nothing listens")

local function Listener()
    for _, f in ipairs(made) do if next(f.unit) then return f end end
end
local function Fire(event) local f = Listener(); f:GetScript("OnEvent")(f, event) end

R:SetEnabled("personalVitals", true)
assert(L.Running(), "the switch starts it")
local host, view = L.Frames()
local listener = assert(Listener())
for event, unit in pairs(listener.unit) do assert(unit == "player", event .. " is filtered to the player") end

-- words handed to the health and power readouts
local said = {}
for key, text in pairs({ health = view.healthText, power = view.powerText }) do
    text.SetText = function(_, s) said[key] = { s } end
    text.SetFormattedText = function(_, ...) said[key] = { ... } end
end
local writes = 0
local set = view.health.SetValue
view.health.SetValue = function(bar, ...) writes = writes + 1; return set(bar, ...) end

L.Draw()
assert(host:IsShown() and said.health[1] == "3000 / 5000" and said.power[1] == "200 / 400", "the first draw shows the player")
assert(view.style.class == "DRUID" and view.style.powerRole == "mana", "class from the player, color from the power")
assert(#faults == 0, faults[1])

-- a burst is one draw, and a value event never restyles
local applied, built = V.Renderer.applied, V.Renderer.created
writes = 0
now.health = 2500
for _ = 1, 20 do Fire("UNIT_HEALTH") end
Fire("UNIT_MAXHEALTH")
assert(writes == 0, "events only mark")
L.Draw()
assert(writes == 1 and said.health[1] == "2500 / 5000", "one draw for the burst")
assert(V.Renderer.applied == applied and V.Renderer.created == built, "no layout and no new region")

-- a shapeshift changes the power type; the emblem stays the class's
now.powerType, now.token, now.power, now.powerMax = 1, "RAGE", 30, 100
Fire("UNIT_DISPLAYPOWER"); L.Draw()
assert(view.style.powerRole == "rage" and view.style.class == "DRUID" and said.power[1] == "30 / 100")
assert(V.Renderer.applied == applied, "a power change restyles nothing")

-- restricted readings: formatted by the client, never computed with
now.health, now.healthMax, now.power = Secret(1), Secret(5000), Secret(30)
inCombat = true
Fire("UNIT_HEALTH"); Fire("UNIT_POWER_FREQUENT"); L.Draw()
assert(said.health[1] == "%d / %d" and said.health[2] == now.health and said.health[3] == now.healthMax)
assert(said.power[1] == "%d / %d" and view.edgeMarked == true, "a restricted boundary stays drawn")
assert(L.Stats().faults == 0 and L.Stats().refused == 0)
assert(L.Stats().restrictedHealth == 1 and L.Stats().combatHealth >= 1)

-- percentages come from the client's curve; without one the amount is shown instead
C.Set("healthText", "percent"); L.Draw()
assert(said.health[1] == "%d" and said.health[2] == now.health, "no percentage API: the true amount")
local points, percent = {}, Secret(60)
c.C_CurveUtil = { CreateCurve = function() return { AddPoint = function(_, x, y) points[#points + 1] = { x, y } end } end }
c.UnitHealthPercent = function(unit, predicted) assert(unit == "player" and predicted == false); return percent end
-- the curve is looked up once, so a second copy of the reader is needed to see it
local chunk = assert(loadfile(ROOT .. "vitals/Unit.lua")); setfenv(chunk, c); chunk("!!!TwichUI", {})
local words = {}
local readout = { SetText = function(_, s) words = { s } end, SetFormattedText = function(_, ...) words = { ... } end }
local state = V.Unit.Health("player", {})
assert(V.Unit.Write(readout, state, "percent") and words[1] == "%.0f%%" and words[2] == percent)
assert(points[1][2] == 0 and points[2][2] == 1 and points[#points][2] == 100 and points[#points - 1][2] == 99,
    "only empty reads 0% and only full reads 100%")
assert(V.Unit.Write(readout, state, "both") and words[1] == "%d  %.0f%%")
c.AbbreviateNumbers = function(v) return v end
assert(V.Unit.Write(readout, state, "value", true) and words[1] == "%s / %s", "the client shortens")
assert(V.Unit.Write({ SetText = function(_, s) words = { s } end, SetFormattedText = error }, state, "current") == false
    and words[1] == "", "a refused formatter leaves the readout blank")
V.Unit = U

-- no reading: nothing old is left as current
inCombat = false
now.health, now.healthMax, now.power, now.powerMax = 100, 100, nil, 100
C.Set("healthText", "value")
Fire("UNIT_POWER_FREQUENT"); L.Draw()
assert(said.power[1] == "" and not view.power:IsShown() and view.health:IsShown(), "unavailable power is blank")

-- the design follows edits, and places and scale apply to the host
C.Set("width", 410); C.Set("scale", 120); C.Set("x", 60); L.Draw()
assert(view:GetWidth() == 410 and host:GetScale() == 1.2)
local _, _, _, x = host:GetPoint()
assert(math.abs(x - 50) < .001, "the saved place is the center in screen units")

-- smooth movement: off unless asked for, the client's own easing, and never from nothing or across power types
c.Enum = c.Enum or {}
c.Enum.StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 }
local function Draw(event) Fire(event); L.Draw() end
now.health, now.healthMax, now.power, now.powerMax = 90, 100, 50, 100
Draw("UNIT_POWER_FREQUENT"); Draw("UNIT_HEALTH")
assert(view.health:LastEasing() == nil and view.power:LastEasing() == nil, "off by default")
C.Set("smoothHealth", true); C.Set("smoothPower", true); L.Draw()
now.health, now.power = 80, 40
Draw("UNIT_HEALTH"); Draw("UNIT_POWER_FREQUENT")
assert(view.health:LastEasing() == 1 and view.power:LastEasing() == 1, "eased")
now.powerType, now.token, now.power = 3, "ENERGY", 60
Draw("UNIT_DISPLAYPOWER")
assert(view.power:LastEasing() == nil, "a new kind of power is placed at once")
Draw("UNIT_POWER_FREQUENT")
assert(view.power:LastEasing() == 1)
now.health = nil; Draw("UNIT_HEALTH")
now.health = 70; Draw("UNIT_HEALTH")
assert(view.health:LastEasing() == nil, "never in from nothing")
C.Set("smoothHealth", false); C.Set("smoothPower", false); L.Draw()

-- Layout Studio lists it while it is on, and never the cast bar
local function Listed(id) for _, e in ipairs(R.Unlock.Elements()) do if e.id == id then return true end end return false end
assert(Listed("twichui.personalVitals") and not Listed("twichui.personalCast"))

-- a review hold and the switch both stop everything; repeats build and register nothing twice
L.Hold(true)
assert(not L.Running() and not host:IsShown() and not next(listener.unit) and c.TwichUIDB.modules.personalVitals == true)
L.Hold(false)
assert(L.Running())
built = V.Renderer.created
for _ = 1, 10 do R:SetEnabled("personalVitals", false); R:SetEnabled("personalVitals", true) end
assert(V.Renderer.created == built, "cycling builds nothing")
R:SetEnabled("personalVitals", false); L.Refresh()
assert(not L.Running() and not host:IsShown() and not next(listener.unit) and not next(listener.global))
assert(listener:GetScript("OnEvent") == nil and not Listed("twichui.personalVitals"))
assert(C.Get("width") == 410, "turning it off keeps the design")
print("PERSONAL VITALS LIVE TESTS PASSED")
