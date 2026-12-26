-- Spellcraft keeps only explicit, verified-ID recipe choices on the active profile.
local usable, reapplied = true
local hidden = setmetatable({}, { __index = function() error("restricted value was read") end })
local restrictedTable = setmetatable({}, { __index = function() error("restricted table was read") end })
issecretvalue = function(value) return rawequal(value, hidden) end
issecrettable = function(value) return rawequal(value, restrictedTable) end

TwichUIDB = { ui = {} }
TwichUI = { Profiles = {
    Available = function() return usable end,
    OnApply = function(phase, name, fn)
        assert(phase == "views" and name == "spellcraft")
        reapplied = fn
    end,
} }
assert(loadfile(ROOT .. "actionbars/SpellcraftConfig.lua"))()
local P = TwichUI.SpellcraftConfig
local changes = {}
P.OnChange(function(id) changes[#changes + 1] = id or "profile" end)

assert(P.Get(17) == nil and P.Intensity() == 1 and TwichUIDB.ui.spellcraft == nil)
assert(not P.Set(hidden, { recipe = "holy", trigger = "ready" }))
assert(not P.Set(0, { recipe = "holy", trigger = "ready" }))
assert(not P.Set(17, hidden) and not P.Set(17, restrictedTable))
assert(not P.Set(17, { recipe = hidden, trigger = "ready" }))
assert(not P.Set(17, { recipe = "C:/not-an-asset", trigger = "ready" }))
assert(not P.Set(17, { recipe = "holy", trigger = "synthetic" }))
assert(TwichUIDB.ui.spellcraft == nil and #changes == 0)

local choice = { recipe = "holy", trigger = "proc", action = "unowned" }
assert(P.Set(17, choice))
choice.recipe = "shadow"
assert(P.Get(17).recipe == "holy" and P.Get(17).trigger == "proc")
assert(P.Get(17).action == nil and changes[1] == 17)
P.Get(17).trigger = "charge"
assert(P.Get(17).trigger == "proc")
assert(P.Set(99, { recipe = "none" }) and P.Get(99).recipe == "none" and P.Get(99).trigger == nil)
assert(#P.Assigned() == 2 and P.Set(17, nil) and P.Get(17) == nil)
assert(#P.Assigned() == 1 and P.Assigned()[1] == 99)
assert(P.SetIntensity(45) and P.Intensity() == .45 and changes[#changes] == "profile")
assert(not P.SetIntensity(-1) and not P.SetIntensity(hidden) and P.Intensity() == .45)

local first = TwichUIDB.ui
TwichUIDB.ui = {}
reapplied()
assert(P.Get(99) == nil and P.Intensity() == 1 and changes[#changes] == "profile")
TwichUIDB.ui = first
assert(P.Get(99).recipe == "none" and P.Intensity() == .45)
usable = false
assert(P.Get(99) == nil and not P.Set(99, nil) and not P.SetIntensity(0))
usable = true
local future = { version = 2, preserved = true }
TwichUIDB.ui.spellcraft = future
assert(not P.CanEdit() and not P.Set(99, { recipe = "holy", trigger = "ready" }) and TwichUIDB.ui.spellcraft == future)

GetActionInfo = function(slot)
    if slot == 1 then return "spell", 123 end
    if slot == 2 then return "macro", 123 end
    if slot == 3 then return hidden, 123 end
    if slot == 4 then return "spell", hidden end
    if slot == 5 then return "spell", "123" end
end
assert(loadfile(ROOT .. "actionbars/Registry.lua"))()
local B = TwichUI.ActionButtons
assert(B.DirectSpell(1) == 123 and B.DirectSpell(2) == nil and B.DirectSpell(3) == nil)
assert(B.DirectSpell(4) == nil and B.DirectSpell(5) == nil and B.DirectSpell(hidden) == nil)

-- The Workshop and Test Lab share the actual warm-texture parameters on isolated cells.
local combat, widgets = false, 0
InCombatLockdown = function() return combat end
GetTime = function() return 500 end
CreateFrame = function(kind)
    assert(kind == "Cooldown")
    widgets = widgets + 1
    local widget = {}
    local function Record(key)
        widget[key] = function(self, ...) self[key .. "Args"] = { ... } end
    end
    for _, name in ipairs({ "ClearAllPoints", "SetAllPoints", "SetSwipeTexture", "SetTexCoordRange", "SetReverse",
        "SetDrawSwipe", "SetDrawEdge", "SetDrawBling", "SetHideCountdownNumbers", "SetCooldown", "Pause",
        "Show", "Hide", "Clear", "EnableMouse" }) do Record(name) end
    return widget
end
TwichUI.DesignTheme = { Asset = function(key) return key end }
TwichUI.ActionBars = { OnChange = function() end }
TwichUI.Experience = { OnChange = function() end }
assert(loadfile(ROOT .. "design/Illumination.lua"))()
assert(loadfile(ROOT .. "actionbars/Light.lua"))()
local Light = TwichUI.ActionBarLight
local skin = "spellcraft-r3"
local neutral = TwichUI.DesignComponents.TrimArt("iron", "medium", skin)
local socket = { designArtKey = neutral, SetTexture = function(self, value) self.art = value end }
local cell = { twichSocket = socket }
assert(Light.Pose(cell, skin, "iron", "medium", 25))
local widget = cell.twichAwakeningPose
assert(widgets == 1 and widget.SetAllPointsArgs[1] == socket and widget.SetCooldownArgs[1] == 470)
assert(widget.SetSwipeTextureArgs[1]:match("iron_medium_warm$") and socket.art:match("iron_medium_cold$"))
assert(widget.SetTexCoordRangeArgs[1].x == TwichUI.DesignComponents.TRIM_CLEAR and widget.PauseArgs)
assert(widget.SetReverseArgs[1] and not widget.SetDrawEdgeArgs[1] and not widget.SetDrawBlingArgs[1])
assert(Light.Pose(cell, skin, "iron", "medium", 100) and widgets == 1 and socket.art:match("iron_medium_warm$"))
Light.ClearPose(cell)
assert(socket.art == neutral and not cell.twichAwakeningRest and widget.ClearArgs)
combat = true
assert(not Light.Pose(cell, skin, "iron", "medium", 50) and socket.art == neutral)
print("test_spellcraft_workshop: PASSED")
