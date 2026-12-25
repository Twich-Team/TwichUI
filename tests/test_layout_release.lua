-- Releasing a layout with the addon (unlock/Release.lua) and turning the release into unlock/Shipped.lua
-- (tools/ship_layouts.lua). Elements are stand-ins.
ROOT = ROOT or "../!!!TwichUI/"
local REPO = ROOT .. "../"
local failures = 0
local function Check(cond, what) if not cond then failures = failures + 1 print("FAIL: " .. what) end end

local db = { modules = { foodDrink = true, classBars = false }, ui = {} }
TwichUIDB = db
UIParent = { GetWidth = function() return 1600 end, GetHeight = function() return 900 end }
InCombatLockdown = function() return false end
GetTime = function() return 0 end
TwichUI = { On = function() end, Fault = function(_, err) error(err) end, Enabled = function(_, k) return db.modules[k] == true end }
for _, f in ipairs({ "unlock/Registry.lua", "unlock/Draft.lua", "unlock/Studio.lua", "unlock/Presets.lua", "unlock/Shipped.lua", "unlock/Release.lua" }) do
    assert(loadfile(ROOT .. f))("!!!TwichUI", {})
end
local U, S, L = TwichUI.Unlock, TwichUI.LayoutStudio, TwichUI.LayoutRelease
local places = { ["twichui.a"] = { 700, -300 }, ["twichui.b"] = { 0, 0 } }
for id, p in pairs(places) do
    U.Register({ id = id, name = id, position = function() return p[1], p[2] end,
        setPosition = function(x, y) p[1], p[2] = x, y end, default = function() return 0, 0 end,
        size = function() return 100, 40 end })
end

Check(not L.Author(), "nobody releases until it is turned on")
Check(not L.Stage(L.Build(nil, "Healer")), "and nothing is staged")
L.SetAuthor(true)
local entry = L.Build(nil, "  Healer ", "For healing", true)
Check(entry.name == "Healer" and entry.switches.foodDrink == true and entry.switches.classBars == false, "the features on now go in")
Check(L.Stage(L.Build(nil, "!!!", "", false)) == false, "a name needs letters or numbers")
Check(L.Stage(entry) == "healer", "staged under its name")
Check(L.List()[1].state == "new", "waiting to be shipped")

local d = L.Check(entry, 2580, 900)
Check(d.values["twichui.a"].x == 1190, "near an edge keeps its distance from that edge on a wider screen")
Check(d.values["twichui.b"].x == 0, "the middle stays in the middle")

local function Quote(v)
    if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
    local out = {}
    for k, x in pairs(v) do out[#out + 1] = "[" .. Quote(k) .. "] = " .. Quote(x) .. "," end
    return "{" .. table.concat(out, "\n") .. "}"
end
local saved, shipped = os.tmpname(), os.tmpname()
local function Ship()
    local f = io.open(saved, "w") f:write("TwichUIDB = " .. Quote(db)) f:close()
    local ok = os.execute(("lua5.1 '%stools/ship_layouts.lua' '%s' '%s' >/dev/null"):format(REPO, saved, shipped))
    Check(ok == 0 or ok == true, "the ship tool runs")
    local env = { TwichUI = {} }
    local chunk = assert(loadfile(shipped)) setfenv(chunk, env) chunk()
    return env.TwichUI.ShippedLayouts
end
io.open(shipped, "w"):close()
local list = Ship()
Check(#list == 1 and list[1].id == "healer" and list[1].revision == 1 and list[1].elements["twichui.a"].x == 700, "added")
TwichUI.ShippedLayouts = list
Check(L.List()[1].state == "shipped", "the new version knows it shipped")
Check(Ship()[1].revision == 1, "shipping again changes nothing")
places["twichui.b"][1] = 50
L.Stage(L.Build(nil, "Healer", "For healing", true))
Check(L.List()[1].state == "changed", "a change waits")
list = Ship()
Check(#list == 1 and list[1].revision == 2 and list[1].elements["twichui.b"].x == 50, "updated in place")
TwichUI.ShippedLayouts = list
L.Retire("healer")
Check(L.List()[1].state == "removing", "removal waits")
Check(#Ship() == 0, "removed")
os.remove(saved) os.remove(shipped)

if failures > 0 then os.exit(1) end
print("test_layout_release: ok")
print("PASSED")
