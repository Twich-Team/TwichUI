dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
-- V2.5 semantic preview elements (TwichUI_Settings/Elements.lua): stable ids route to real setting rows and back,
-- the component list is complete, selection and hover change no saved data, and registering twice does not duplicate.
local c, S = SettingsClient({})
local R, K = c.TwichUI, c.TwichUI.SettingsKit
local E = R.SettingsElements
local function Snapshot(v, out, indent)
  out, indent = out or {}, indent or ""
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do
    local val = v[k]
    if type(val) == "table" then out[#out + 1] = indent .. tostring(k) .. ":"; Snapshot(val, out, indent .. " ")
    else out[#out + 1] = indent .. tostring(k) .. "=" .. tostring(val) end
  end
  return out
end
assert(E, "the registry loads with the settings")

-- Healer Watch's parts all point at real rows on that page
local list = E.List("healerWatch")
assert(#list == 5, "five Healer Watch parts are listed, got " .. #list)
for _, def in ipairs(list) do
  for _, setting in ipairs(def.settings) do
    local row = K.rowsById[setting]
    assert(row, def.id .. " names a setting that does not exist: " .. setting)
    assert(row.page == "healerWatch", setting .. " is on another page")
  end
end

-- reverse lookup, and the same id twice does not duplicate
assert(E.ForSetting("healerWatchColorMana")[1] == "healerWatch.bar", "a setting finds its part")
local n = #E.List("healerWatch")
E.Register("healerWatch.bar", E.Get("healerWatch.bar"))
assert(#E.List("healerWatch") == n and #E.ForSetting("healerWatchColorMana") == 1, "registering again replaces, not adds")

-- selection routes through the window, remembers the part, never writes data
local before = table.concat(Snapshot(c.TwichUIDB), "\n")
local routed
local UI = R.SettingsUI
local real = UI.Navigate
UI.Navigate = function(page, row) routed = { page, row } end
local heard
local off = E.OnSelect(function(id) heard = id end)
assert(E.Select("healerWatch.bar") and routed[1] == "healerWatch" and routed[2] == "healerWatchShowBar", "select reveals the first setting")
assert(heard == "healerWatch.bar" and E.Selected("healerWatch") == "healerWatch.bar")
assert(not E.Select("nope"), "an unknown part routes nowhere")
off(); heard = nil; E.Select("healerWatch.name"); assert(heard == nil, "unsubscribed")
UI.Navigate = real

local hovered
E.OnHover(function(id) hovered = id end)
E.Hover("healerWatch.value"); assert(hovered == "healerWatch.value" and E.Hovered() == "healerWatch.value")
E.Unhover(); assert(hovered == nil and E.Hovered() == nil)
E.Reset(); assert(E.Selected("healerWatch") == nil)
assert(table.concat(Snapshot(c.TwichUIDB), "\n") == before, "selecting and hovering write nothing")

-- an unavailable part drops out of the list but the others stay
E.Register("test.hidden", { page = "healerWatch", label = "Hidden", available = function() return false end })
assert(#E.List("healerWatch") == n, "an unavailable part is not listed")
-- Navigation appearance's parts all point at real rows on that page
do
  local nl = E.List("navigationLook")
  assert(#nl > 0, "navigationLook parts are listed")
  for _, def in ipairs(nl) do
    for _, setting in ipairs(def.settings) do
      local row = K.rowsById[setting]
      assert(row, def.id .. " names a setting that does not exist: " .. setting)
      assert(row.page == "navigationLook", setting .. " is on another page")
    end
  end
end

print("PASSED")
