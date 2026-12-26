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

-- A mounted Workshop drives the same production previews at the two inspection sizes.
combat, TwichUIDB.ui = false, {}
local R, bars, controls = TwichUI, { { page = 1, count = 1 } }, {}
local function NoOp() end
local function Frame()
    local frame = { shown = true }
    function frame:SetSelected(value) self.selected = value end
    function frame:SetSize(w, h) self.width, self.height = w, h end
    function frame:SetValue(value) self.value = value end
    function frame:SetShown(value) self.shown = value end
    function frame:SetEnabled(value) self.enabled = value end
    function frame:SetScript(event, callback) self[event] = callback end
    function frame:IsVisible() return self.shown end
    function frame:GetHeight() return self.height or 390 end
    frame.SetText, frame.SetTexture, frame.HookScript = frame.SetValue, frame.SetValue, frame.SetScript
    frame.SetPoint, frame.Hide, frame.RegisterEvent, frame.UnregisterAllEvents = NoOp, NoOp, NoOp, NoOp
    return frame
end
local C, U, refresh = R.DesignComponents, {}
for _, key in ipairs({ "Frame", "Fill", "Input", "Segmented", "Art", "Text" }) do C[key] = Frame end
for _, key in ipairs({ "Section", "Text", "Panel" }) do U[key] = Frame end
U.Card = function(_, _, _, _, _, click)
    controls.tile = click
    return Frame()
end
U.Hint = NoOp
U.Place = function(frame, _, x, _, width) frame.x, frame.width = x, width or frame.width; return frame end
U.OnRefresh = function(_, fn) refresh = fn end
U.Button = function(_, label, x, _, width, click)
    local frame = Frame()
    frame.x, frame.width, frame.click = x, width, click
    controls[label] = frame
    return frame
end
C.Table = function(_, _, _, _, choose)
    local frame = Frame()
    function frame:SetItems(items) self.items = items end
    function frame:SetSelection(id)
        for _, item in ipairs(self.items) do if item.id == id then choose(item); return end end
        choose(nil)
    end
    frame.SetQuery, frame.Scroll = NoOp, NoOp
    controls.catalog = frame
    return frame
end
C.Dropdown = function(_, _, _, options, _, choose)
    local frame = Frame()
    controls[options[1].value] = choose
    return frame
end
C.Check = function(_, _, label, _, toggle)
    controls[label] = toggle
    return Frame()
end
C.NumericSlider = function(_, _, _, _, _, _, _, commit)
    controls.intensity = commit
    return Frame()
end
local values = { frame = "iron", trimWeight = "medium", size = 28, cooldownLight = true,
    chargeEmbers = false, cooldownAwakening = false }
R.ActionBars = { BARS = bars, PER_BAR = 12, SHARED = "all", Get = function(_, key) return values[key] end,
    Values = function() local copy = {}; for key, value in pairs(values) do copy[key] = value end; return copy end }
R.SettingsCenter = { Components = U, Refresh = function() refresh() end }
R.Profiles.Generation = function() return 1 end
local reduced, effects, embers = false, {}, {}
R.Experience = { Get = function() return reduced end, Set = function(_, value) reduced = value end,
    Resolve = function() return { decorative = true, illumination = 1, reduced = reduced } end }
local recipe = { id = "fire", name = "Ember Burst" }
R.Spellcraft = { Recipes = { recipe }, ByID = { fire = recipe }, StopPreview = function(owner) effects[owner] = nil end,
    Preview = function(frame, id, owner, strength, options)
        effects[owner] = { frame = frame, id = id, strength = strength, reduced = reduced, options = options }
        return effects[owner]
    end }
R.ActionBarLook = { DefaultSocketVariant = skin, Sample = function()
    local sample = { cells = {}, ClearPose = NoOp }
    function sample:Update(v, _, options)
        assert(options.variant == skin and options.isolated)
        for i = 1, v.buttons do
            local button = self.cells[i] or { icon = Frame(), Count = Frame() }
            button.size = v.size
            self.cells[i] = button
        end
        return v.size * v.buttons, v.size
    end
    return sample
end }
R.ActionBarCharges = { Clear = function(frame) embers[frame.size] = nil end,
    Pose = function(frame, current, maximum, width, from, phase, options)
        assert(frame.size == width and maximum == 3 and options.trimWeight == "medium")
        embers[width] = { current = current, from = from, phase = phase, texture = frame.icon.value }
        return true
    end }
R.TestLab = {}
C_Spell = { GetSpellName = function() return "Workshop test spell" end, GetSpellTexture = function() return 135810 end }
assert(loadfile(REPO .. "TwichUI_Settings/center/SpellcraftWorkshop.lua"))()
local workshop, page, width = {}, Frame(), 1139
assert(R.SettingsCenter.SpellcraftWorkshop(page, width, workshop) == 690)
page:OnShow()
assert(#controls.catalog.items == 1 and controls.catalog.items[1].status == "Inherited")
controls.catalog:SetSelection(123)
controls.tile()
assert(not P.Get(123), "library audition must never assign a spell")
controls["Assign preview"].click()
assert(P.Get(123).recipe == "fire" and controls.catalog.items[1].status == recipe.name)
controls.inherit("fire")
local actual, enlarged = "spellcraft.workshop.actual", "spellcraft.workshop.enlarged"
assert(P.Get(123).recipe == "fire" and effects[actual].frame.size == 28 and effects[enlarged].frame.size == 76)
assert(effects[actual].frame.icon.value == effects[enlarged].frame.icon.value)
controls.intensity(40)
assert(effects[actual].strength == .4 and P.Intensity() == .4)
controls["Reduce motion globally"](true)
assert(effects[actual].reduced and effects[enlarged].reduced)
controls.intensity(0)
assert(not next(effects) and not controls["Play effect"].enabled)
controls.idle("charges")
local spend, restore = controls["Spend charge"], controls["Restore charge"]
assert(restore.x + restore.width <= width and spend.shown and not restore.enabled)
assert(embers[28].current == 3 and embers[28].texture == embers[76].texture and not values.chargeEmbers)
spend.click()
assert(embers[28].from == 3 and embers[28].current == 2 and embers[76].current == 2)
restore.click()
assert(embers[28].from == 2 and embers[28].current == 3 and not restore.enabled)
R.SettingsCenter.reviewPrivacy = true
assert(workshop:ReviewSpellcraft("charges", nil, { count = 2, from = 1, phase = .24 }))
assert(embers[28].current == 2 and embers[28].from == 1 and embers[76].phase == .24 and P.Get(123).recipe == "fire")
local status = {}
for _, row in ipairs(controls.catalog.items) do
    assert(row.id < 0)
    status[row.id] = row.status
end
assert(#controls.catalog.items == 5 and status[-1] == "Inherited" and status[-2] == recipe.name
    and status[-3] == "Disabled" and status[-5] == "Unavailable")
assert(workshop:ReviewSpellcraft("idle", "fire", nil, { intensity = .8, time = .28, reduced = true }))
assert(effects[actual].strength == .8 and effects[enlarged].options.time == .28 and effects[actual].options.reduced and P.Intensity() == 0)
page:OnHide()
assert(not next(effects) and not next(embers))
print("test_spellcraft_workshop: PASSED")
