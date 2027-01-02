-- Personal Vitals: the saved design (validation, reset, places), the two palettes, and the page described by the
-- settings companion with no Test Lab loaded.
dofile(TESTS .. "harness.lua")
dofile(TESTS .. "settings_mock.lua")

local c, S = SettingsClient()
local R = c.TwichUI
local V, K = R.PersonalVitals, S.K
local C = V.Config

assert(not c.TwichUI.TestLab, "the page is described without the Test Lab")
assert(R.PersonalVitalsLive == nil, "the settings suite loads no live frame")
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

-- Text: every readout follows the shared choice until it has its own, property by property, and a color of its own
-- stays even where it equals what it would have inherited.
C.Reset()
local function Text(name) return V.Style(theme).text[name] end
assert(Text("health").color == nil and Text("health").size == 13 and Text("absorb").size == nil, "nothing is overridden at first")
assert(c.TwichUIDB.ui.personalVitals.textColor == nil, "resolving saves nothing")
C.Set("textColor", "FFF2E8CF"); C.Set("powerInk", "FFA9D2FF"); C.Set("timerInk", "FFFFB347")
C.Set("textColor", "FFFFFFFF")
assert(Text("health").color[3] == 1 and Text("spell").color[3] == 1, "linked readouts follow the shared color")
assert(Text("timer").color[3] < .3 and Text("power").color[1] < .7, "own colors stay")
assert(Text("power").size == 13 and Text("power").font == "default", "a color leaves size and font linked")
C.Set("powerInk", "FFFFFFFF")
assert(c.TwichUIDB.ui.personalVitals.powerInk == "FFFFFFFF", "a chosen color is kept even when it matches")
C.Set("powerInk", "")
assert(Text("power").color[1] == 1, "cleared, it inherits again")
local red, green, blue, alpha = V.RGBA("80FF0000")
assert(red == 1 and green == 0 and blue == 0 and math.floor(alpha * 255 + .5) == 128, "color round trip keeps alpha")
C.Set("healthSize", 16)
assert(Text("health").size == 16 and Text("power").size == 13, "size is per readout")
assert(not C.Set("healthSize", 40) and not C.Set("spellX", 900), "unsafe sizes and offsets are refused")
C.Set("abbreviate", true); C.Set("powerShort", "off")
assert(Text("health").abbreviate and not Text("power").abbreviate, "shortening is per bar")
local power = K.rowsById.personalVitalsPowerInk:GetSetting()
assert(power:GetValue() == "" and power.display() == "FFFFFFFF", "history keeps the source; the swatch shows the color")
C.Reset()
assert(C.Get("textColor") == "" and C.Get("healthSize") == 0 and C.Get("timerInk") == "" and C.Get("x") == 25,
    "reset restores the design and leaves places")
print("PERSONAL VITALS TEXT TESTS PASSED")

-- A readout's clickable span is where its words are drawn: a name given a box sits at its left, not its middle.
local Span = V.Renderer.TextSpan
local from, width = Span(142, 80, "LEFT"); assert(from == 0 and width == 80)
from, width = Span(142, 80, "CENTER"); assert(from == 31 and width == 80)
from, width = Span(142, 80, "RIGHT"); assert(from == 62 and width == 80)
from, width = Span(142, 260, "LEFT"); assert(from == 0 and width == 142, "a cut name ends where its box does")
-- The reload check's throwaway design never touches the player's.
C.Reset()
C.Set("width", 360)
C.Use("personalVitalsReloadCheck"); C.Set("width", 390); assert(C.Get("width") == 390); C.Use()
assert(C.Get("width") == 360 and c.TwichUIDB.ui.personalVitalsReloadCheck.width == 390, "kept apart")
c.TwichUIDB.ui.personalVitalsReloadCheck = nil
C.Reset()
print("PERSONAL VITALS TARGETING TESTS PASSED")

-- nested redirects go back where they were, and only a throwaway design can be discarded
do
    local C = R.PersonalVitals.Config
    C.Set("width", 390)
    assert(C.Use("run") == nil and C.Use("check") == "run")
    assert(C.Use("run") == "check"); C.Set("width", 320); C.Use()
    assert(C.Get("width") == 390 and C.Peek("run").width == 320)
    C.Discard("run"); C.Discard("personalVitals"); C.Discard()
    assert(C.Peek("run") == nil and C.Peek().width == 390)
    C.Reset()
end

-- Subtle's accent stays on the rail's bevels: nothing of it reaches further than half a unit into the rail
do
    local D = R.PersonalVitals.Renderer
    local rail = D.geometry.cast.rail[4]
    for _, piece in ipairs(D.TIPS) do
        local top, bottom = piece[1], piece[1] + piece[2]
        assert(bottom <= .5 or top >= rail - .5, "a cast tip piece crosses the middle of the rail")
    end
end
