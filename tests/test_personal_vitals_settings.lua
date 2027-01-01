-- Personal Vitals: the saved design (validation, reset, places), the two palettes, and the page described by the
-- settings companion with no Test Lab loaded.
dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")

local c, S = SettingsClient()
local R = c.TwichUI
local V, K = R.PersonalVitals, S.K
local C = V.Config

assert(not c.TwichUI.TestLab, "the page is described without the Test Lab")
assert(not V.live, "nothing replaces the game's frames yet")
assert(C.Get("palette") == "heartforge", "new designs start on the Heart Forge palette")
assert(c.TwichUIDB.ui.personalVitals == nil, "describing the page saves nothing")

C.Set("width", 9999)
assert(C.Get("width") ~= 9999, "a width outside the safe range is refused")
C.Set("width", 400); C.Set("x", 25); C.Set("palette", "theme")
assert(C.Get("width") == 400 and c.TwichUIDB.ui.personalVitals.width == 400, "a choice is saved")
C.Reset()
assert(C.Get("width") == 344 and C.Get("palette") == "heartforge", "reset puts the look back")
assert(C.Get("x") == 25, "reset keeps where it sits")

local theme = R.DesignTheme.New()
local r, g, b = V.PaletteColor(theme, "heartforge", "health")
assert(math.floor(r * 255 + .5) == 0x58 and math.floor(g * 255 + .5) == 0x8B and math.floor(b * 255 + .5) == 0x35,
    "the approved proof health color")
assert(V.Format(2500, 5000, "percent") == "50%", "percent format")

assert(K.pages.personalVitals.def.group == "interface", "under Interface")
assert(R.SettingsCenter == nil or R.SettingsCenter.CardArt("personalVitals"), "it has card art")
local art = assert(io.open(ROOT .. "media/design-v1/Cards/personalVitals.blp", "rb"))
assert(art:read(4) == "BLP2", "the card ships as a WoW texture"); art:close()
for _, name in pairs(V.Renderer.assets) do assert(name) end
print("PERSONAL VITALS SETTINGS TESTS PASSED")

-- 100% means full, a shortened pair never claims two different amounts are equal, and Reduce motion says it is shared
assert(V.Format(4975, 5000, "percent") == "99%" and V.Format(5000, 5000, "percent") == "100%", "only full reads 100%")
assert(V.Format(1, 5000, "percent") == "1%" and V.Format(0, 5000, "percent") == "0%", "only empty reads 0%")
assert(V.Format(4975, 5000, "value", true) == "4975 / 5000", "nearly full is written out")
assert(V.Format(5000, 5000, "value", true) == "5k / 5k", "full may be shortened")
assert(K.rowsById.personalVitalsReducedMotion:GetName():find("all of TwichUI", 1, true), "shared setting is labelled")
print("PERSONAL VITALS FORMAT TESTS PASSED")
