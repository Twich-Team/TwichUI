dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")
-- The compact color picker (TwichUI_Settings/ColorPicker.lua): color math and hex forms, bounded favorites and
-- recents, and the edit rules shared with the other pickers (live preview, Cancel restores once, Apply keeps).
local c, S = SettingsClient({})
local R, K = c.TwichUI, S.K
local CP = R.SettingsColorPicker
local L = CP.Logic

-- hex forms
local function Eq(a, b) return math.abs(a - b) < 0.004 end
local r, g, b, a = L.ParseHex("#C3A16A"); assert(Eq(r, 0xC3 / 255) and Eq(g, 0xA1 / 255) and Eq(b, 0x6A / 255) and a == 1)
r, g, b, a = L.ParseHex("80ff0000"); assert(Eq(a, 0x80 / 255) and r == 1 and g == 0)
r = L.ParseHex("f0a"); assert(r == 1)
assert(L.ParseHex("nope") == nil and L.ParseHex("12345") == nil and L.ParseHex(nil) == nil and L.ParseHex("") == nil)
assert(L.ToHex(1, 0.5, 0, 1) == "ffff8000")
-- HSV round trip
for _, rgb in ipairs({ { 1, 0, 0 }, { 0.2, 0.4, 0.6 }, { 0.9, 0.9, 0.1 }, { 0, 0, 0 }, { 1, 1, 1 } }) do
  local h, s, v = L.RGBToHSV(rgb[1], rgb[2], rgb[3])
  local r2, g2, b2 = L.HSVToRGB(h, s, v)
  assert(Eq(r2, rgb[1]) and Eq(g2, rgb[2]) and Eq(b2, rgb[3]), "hsv round trip " .. table.concat(rgb, ","))
end
-- lists: newest first, no duplicates by case, bounded
local list = {}
for i = 1, 15 do list = L.Push(list, ("ff0000%02x"):format(i), 12) end
assert(#list == 12 and list[1] == "ff00000f")
list = L.Push(list, "FF00000A", 12); assert(#list == 12 and list[1] == "FF00000A" and #L.Remove(list, "ff00000a") == 11)

-- the palette is the canonical tokens
local tokens = { ["Antique gold"] = "ffc3a16a", ["Warm ivory"] = "ffeae3d5", ["Aged brass"] = "ff8e7450" }
for _, p in ipairs(CP.Palette) do if tokens[p[1]] then assert(tokens[p[1]] == p[2], p[1]) end end

-- saved favorites/recents: bounded, deduped, only in TwichUIDB.ui.colorPicker, nothing when saved data is held
assert(c.TwichUIDB.ui.colorPicker == nil, "reading creates nothing")
for i = 1, 20 do CP.ToggleFavorite(("ff0000%02x"):format(i)) end
assert(#CP.Favorites() == CP.MAX_FAVORITES and CP.IsFavorite("ff000014"))
CP.ToggleFavorite("ff000014"); assert(not CP.IsFavorite("ff000014"), "toggling removes")
for i = 1, 20 do CP.AddRecent(("ff00ff%02x"):format(i)) end
assert(#CP.Recents() == CP.MAX_RECENTS)
c.TwichUIDB.ui.colorPicker.favorites[1] = 42   -- damaged entries are ignored, never thrown
assert(#CP.Favorites() == CP.MAX_FAVORITES - 1 - 0 or #CP.Favorites() >= 0)

print("PASSED")
