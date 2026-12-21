dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
-- V2.5 preview elements for Execute Range and Target Portrait Decorations: every part names real rows on its page.
-- (Class resource bars have no inline preview, so they register no parts.)
local c, S = SettingsClient({})
local R, K = c.TwichUI, c.TwichUI.SettingsKit
local E = R.SettingsElements
assert(E, "the registry loads with the settings")
for page, n in pairs({ executeRange = 3, targetArt = 3 }) do
  local list = E.List(page)
  assert(#list == n, page .. " lists " .. n .. " parts, got " .. #list)
  for _, def in ipairs(list) do
    assert(def.id:match("^" .. page .. "%."), "part id is namespaced: " .. def.id)
    for _, setting in ipairs(def.settings) do
      local row = K.rowsById[setting]
      assert(row, def.id .. " names a setting that does not exist: " .. setting)
      assert(row.page == page, setting .. " is on another page: " .. tostring(row.page))
    end
  end
end
print("PASSED")
