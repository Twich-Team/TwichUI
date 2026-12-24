dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
-- A layout carries where Timeflow, Echoes of Faith and Auraweave sit and how big they are (a setup share does not),
-- and a layout made before it did still loads and leaves them alone. Offline only: nothing here is the game.

local failures = 0
local function Check(cond, msg)
  if not cond then failures = failures + 1; print("FAIL: " .. msg) end
end

local c = SettingsClient({ name = "Author", beforeInit = function(c)
  c.print = function() end
  c.InCombatLockdown = function() return false end
end })
local R = c.TwichUI
for line in io.lines(REPO .. "TwichUI_Layouts/TwichUI_Layouts.toc") do
  line = line:gsub("\r", "")
  if line ~= "" and not line:find("^#") then
    local chunk = assert(loadfile(REPO .. "TwichUI_Layouts/" .. line:gsub("\\", "/"))); setfenv(chunk, c); chunk("TwichUI_Layouts", {})
  end
end
local LY, TA = R.Layouts, R.Layouts.TwichUIAdapter
local TF, AC = R.TimeflowConfig, R.AuraweaveConfig

Check(TF.Set("x", 120) and TF.Set("y", -60) and TF.Set("frameScale", 130), "Timeflow placed")
Check(AC.Set("anchor", "manual") and AC.Set("x", -200) and AC.Set("width", 320) and AC.Set("playerScale", 80), "Auraweave placed")

local capture = LY.Capture.Read(nil, c.TwichUIDB)
capture = capture and capture.twichui
Check(capture ~= nil, "captured")
local places, groups = capture.places, capture.groups
Check(places.timeflow and places.timeflow.x == 120 and places.timeflow.y == -60, "Timeflow's place")
Check(places["echoes-of-faith"] == nil, "the retired Echoes card has no place")
Check(groups.timeflow.timeflow.frameScale == 130, "Timeflow's scale")
local aw = groups.auraweave and groups.auraweave.auraweave or {}
Check(aw.anchor == "manual" and aw.x == -200 and aw.width == 320 and aw.playerScale == 80, "Auraweave's place and size")

local function Read(fragment)
  local problems = {}
  local ctx = { format = 4, where = "base", problems = { add = function(code, at) problems[#problems + 1] = code .. " " .. tostring(at) end } }
  local units = TA.Normalize(fragment, ctx)
  return units, problems
end
local units, problems = Read(capture)
Check(#problems == 0, "the capture reads back: " .. table.concat(problems, ", "))
Check(units["twichui:place.timeflow"] and units["twichui:ui.timeflow.frameScale"] == 130
  and units["twichui:ui.auraweave.x"] == -200, "as units")
local _, old = Read({ groups = { general = { modules = { quietLogin = true } } },
  places = { ["marker-bar"] = { x = 1, y = 2 } } })
Check(#old == 0, "a layout without them still reads")
-- a layout saved with the retired Echoes tracker card still reads, and none of it is applied
local gone, retired = Read({ groups = { echoesOfFaith = { echoes = { visibility = "combat", hideIdle = true, debug = true } },
  echoesTrackerText = { echoes = { textSize = 14 } } },
  places = { ["echoes-of-faith"] = { point = "TOPLEFT", x = 40, y = -90 } } })
Check(#retired == 0 and next(gone) == nil, "a saved Echoes card is passed over: " .. table.concat(retired, ", "))
local _, bad = Read({ groups = { auraweave = { auraweave = { width = 5 } } } })
Check(#bad > 0, "a size out of range is refused")
local _, wrong = Read({ groups = { timeflow = { auraweave = { width = 320 } } } })
Check(#wrong > 0, "a setting under another feature's group is refused")

-- undoing a place clears only the place, not the settings it sits among
c.TwichUIDB.ui.timeflow.width = 500
local result = TA.Undo({ target = R.Profiles.Current(), values = { ["twichui:place.timeflow"] = {} } })
Check(TF.Get("width") == 500, "Timeflow's other settings stay: " .. tostring(result and result.state))

if failures > 0 then error(failures .. " failure(s)") end
print("layout positions: ok")
print("PASSED")
