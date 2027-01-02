-- The notification center: entries are kept, dismissed and retired as their sources change.
local on = {}
local function Enabled(_, key) return on[key] ~= false end
TwichUI = { Enabled = Enabled, On = function() end, Off = function() end }
TwichUIDB = {}
function UnitGUID() return "Player-1" end
function geterrorhandler() return error end
function GetTime() return 1 end
local level = 30
function UnitLevel() return level end
local training = { 1 }
TwichUI.Training = { ForLevel = function() return training end }
assert(loadfile((ROOT or "../!!!TwichUI/") .. "modules/NotificationCenter.lua"))()
local N = TwichUI.NotificationCenter

local function Read(status) return { learned = { { id = 197, name = "Tailoring", cooldowns = { { name = "Mooncloth", status = status } } } } } end
local changes = 0
N.Listen("test", function() changes = changes + 1 end)

N.Cooldowns(Read("Unknown"))
assert(N.Count() == 0, "an unknown cooldown is not listed")
N.Cooldowns(Read("Ready"))
N.Cooldowns(Read("Ready"))
assert(N.Count() == 1 and changes == 1, "a ready cooldown is listed once")
assert(N.List()[1].text == "Mooncloth")
N.Dismiss("cooldown:197")
N.Cooldowns(Read("Ready"))
assert(N.Count() == 0, "a dismissed cooldown stays away while it is still ready")
N.Cooldowns(Read("Unknown"))
N.Cooldowns(Read("Ready"))
assert(N.Count() == 0, "an unreadable moment does not bring it back")
N.Cooldowns(Read("Cooling"))
N.Cooldowns(Read("Ready"))
assert(N.Count() == 1, "ready again after being used is news")

N.Training()
assert(N.Count() == 2 and N.List()[1].key == "training", "newest first")
N.Dismiss("training")
N.Training()
assert(N.Count() == 1, "dismissed for this level")
level = 32
N.Training()
assert(N.Count() == 2, "a new level posts it again")
training = {}
N.Training()
assert(N.Count() == 1, "learning it removes the entry")

on.notificationCenterCooldowns = false
assert(N.Count() == 0, "a source turned off is not shown")
on.notificationCenterCooldowns = true
on.notificationCenter = false
assert(N.Count() == 0 and not N.Sample(), "off means off")
on.notificationCenter = true

local closed
local model = N.Model(function() closed = true end, function() end)
assert(model.sections[1][2].label == "Open profession" and model.sections[1][3].label == "Dismiss")
model.sections[1][3].run()
assert(N.Count() == 0 and N.Model(function() end, function() end).summary)
print("notification center OK")

-- A workspace with no Settings Center page opens the old settings window instead.
local function Source(name)
    local file = assert(io.open((REPO or "../") .. "TwichUI_Settings/center/" .. name))
    local text = file:read("*a"); file:close()
    return text
end
local routes = assert(Source("Sidebar.lua"):match("\n    notifications = %b{}"))
local built = Source("QualityEveryday.lua") .. Source("VisualAdapters.lua")
for route in routes:gmatch('route = "(%w+)"') do
    assert(built:find('S.Register("' .. route .. '"', 1, true), route .. " is built inside the Settings Center")
end
print("notification settings routes OK")
