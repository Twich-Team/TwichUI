-- Timeflow native combat proof (development only): the rail. docs/timeflow.md
-- Each riding icon is anchored to the fill edge of its own invisible StatusBar, fed the client's (possibly hidden)
-- remaining time through a curve. The client positions the icon; nothing here ever reads that position back.
-- Plain placeholder art on purpose: the look comes after this passes in combat.
local R = TwichUI
local TL = R.TestLab
local TF = TL.Timeflow

local WIDTH, HEIGHT, NOW_X, END_PAD, ICON = 560, 76, 80, 30, 28
local FUTURE = WIDTH - NOW_X - END_PAD
local FLAT = "Interface\\Buttons\\WHITE8X8"
local SCALES = {
    adaptive = { { 0, 0 }, { 15, 0.5 }, { 60, 0.8 }, { 120, 1 } },
    linear = { { 0, 0 }, { 120, 1 } },
}
local TICKS = { 5, 10, 15, 30, 60, 120 }
local CDEVENTS = { "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }

local rail, events, curve, formatter
local slots = {}            -- spell -> slot
local free = {}
local riding = 0
local scale, on, rescan = "adaptive", false, false
local ticks = {}
local cost = { frames = 0, ms = 0, peak = 0 }
TF.combats = 0

local function Line(parent, w, h, r, g, b, a)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetColorTexture(r, g, b, a)
    t:SetSize(w, h)
    return t
end

local function Text(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local font = fs:GetFont()
    if font then fs:SetFont(font, size, "OUTLINE") end
    return fs
end

local function BuildCurve()
    curve = C_CurveUtil.CreateCurve()
    if Enum.LuaCurveType and Enum.LuaCurveType.Linear then curve:SetType(Enum.LuaCurveType.Linear) end
    for _, p in ipairs(SCALES[scale]) do curve:AddPoint(p[1], p[2]) end
end

-- ticks use the same curve as the icons, evaluated on plain numbers
local function PlaceTicks()
    for i, seconds in ipairs(TICKS) do
        local x = NOW_X + curve:Evaluate(seconds) * FUTURE
        local t = ticks[i]
        t.line:ClearAllPoints()
        t.line:SetPoint("CENTER", rail, "LEFT", x, -14)
        t.text:ClearAllPoints()
        t.text:SetPoint("TOP", t.line, "BOTTOM", 0, -2)
        -- the linear scale bunches the early labels together
        local show = scale == "adaptive" or seconds == 30 or seconds == 60 or seconds == 120
        t.line:SetShown(show)
        t.text:SetShown(show)
    end
end

local function MakeFormatter()
    local ok, made = pcall(function()
        local f = C_StringUtil.CreateSecondsFormatter()
        f:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
        f:SetDesiredUnitCount(1)
        f:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
        f:SetCanRoundUpLastUnit(true)
        return f
    end)
    if ok then return made end
    TF.Error(made)
end

local function Build()
    rail = CreateFrame("Frame", "TwichUITimeflowProof", UIParent)
    rail:SetSize(WIDTH, HEIGHT)
    rail:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
    rail:SetFrameStrata("MEDIUM")
    rail:SetMovable(true)
    rail:SetClampedToScreen(true)
    rail:RegisterForDrag("LeftButton")
    rail:SetScript("OnDragStart", rail.StartMoving)
    rail:SetScript("OnDragStop", rail.StopMovingOrSizing)

    local bg = rail:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.045, 0.04, 0.55)
    local axis = Line(rail, WIDTH - 20, 1, 0.55, 0.44, 0.26, 0.9)
    axis:SetPoint("LEFT", rail, "LEFT", 10, -14)
    local now = Line(rail, 2, HEIGHT - 16, 1, 0.9, 0.65, 1)
    now:SetPoint("CENTER", rail, "LEFT", NOW_X, 0)
    local label = Text(rail, 10)
    label:SetPoint("BOTTOM", rail, "TOPLEFT", NOW_X, -4)
    label:SetText("NOW")
    for i, seconds in ipairs(TICKS) do
        ticks[i] = { line = Line(rail, 1, 7, 0.75, 0.68, 0.55, 0.9), text = Text(rail, 9) }
        ticks[i].text:SetText(seconds == 120 and "120s+" or (seconds .. "s"))
    end
    BuildCurve()
    PlaceTicks()
    formatter = MakeFormatter()
end

---------------------------------------------------------------------------
-- Slots (pooled: at most TF.MAX are ever made)
---------------------------------------------------------------------------
local function MakeSlot()
    local slot = {}
    local bar = CreateFrame("StatusBar", nil, rail)
    bar:SetStatusBarTexture(FLAT)
    bar:SetStatusBarColor(0, 0, 0, 0)
    bar:SetPoint("LEFT", rail, "LEFT", NOW_X, 4)
    bar:SetSize(FUTURE, 1)
    bar:SetMinMaxValues(0, 1)
    slot.bar = bar

    local icon = CreateFrame("Frame", nil, rail)
    icon:SetSize(ICON, ICON)
    slot.icon = icon
    slot.texture = icon:CreateTexture(nil, "ARTWORK")
    slot.texture:SetAllPoints()
    slot.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.text = Text(icon, 11)
    slot.text:SetPoint("BOTTOM", icon, "TOP", 0, 1)

    -- evidence only: does the client's own "cooldown finished" signal agree with isActive?
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, rail, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetSize(1, 1)
        cd:SetPoint("CENTER", rail, "LEFT", NOW_X, 0)
        cd:SetAlpha(0)
        cd:SetScript("OnCooldownDone", function() TF.stats.doneSignals = TF.stats.doneSignals + 1 end)
        slot.cd = cd
    end

    local ghost = CreateFrame("Frame", nil, rail)
    ghost:SetSize(ICON, ICON)
    ghost:SetPoint("CENTER", rail, "LEFT", NOW_X, 4)
    ghost:SetFrameLevel(rail:GetFrameLevel() + 20)
    slot.ghostTexture = ghost:CreateTexture(nil, "ARTWORK")
    slot.ghostTexture:SetAllPoints()
    slot.ghostTexture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local anim = ghost:CreateAnimationGroup()
    local grow = anim:CreateAnimation("Scale")
    grow:SetScale(1.45, 1.45)
    grow:SetDuration(0.18)
    grow:SetOrder(1)
    local slide = anim:CreateAnimation("Translation")
    slide:SetOffset(-55, 0)
    slide:SetDuration(0.9)
    slide:SetOrder(2)
    local fade = anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(0.9)
    fade:SetOrder(2)
    anim:SetScript("OnFinished", function() ghost:Hide() end)
    slot.ghost, slot.anim = ghost, anim
    ghost:Hide()
    return slot
end

local function Slot(s)
    local slot = slots[s]
    if not slot then
        slot = table.remove(free) or MakeSlot()
        slots[s] = slot
    end
    local tex = C_Spell.GetSpellTexture(s.id)
    slot.texture:SetTexture(tex)
    slot.ghostTexture:SetTexture(tex)
    return slot
end

local function Unbind(slot)
    if slot.binding then slot.binding:SetEnabled(false) end
    slot.text:SetText("")
end

local function Draw(s, slot)
    slot.bar:SetValue(s.dur:EvaluateRemainingDuration(curve))
end

local Update

local function Recount()
    riding = 0
    for _, s in ipairs(TF.spells) do if s.state == "riding" then riding = riding + 1 end end
    if rail then rail:SetScript("OnUpdate", riding > 0 and Update or nil) end
end

local view = {}
TF.view = view

function view.Ride(s)
    local slot = Slot(s)
    local ok, err = pcall(function()
        slot.icon:ClearAllPoints()
        slot.icon:SetPoint("CENTER", slot.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
        slot.icon:SetAlpha(1)
        slot.icon:Show()
        slot.bar:Show()
        Draw(s, slot)
    end)
    if not ok then TF.Error(err) end
    if slot.cd then pcall(slot.cd.SetCooldownFromDurationObject, slot.cd, s.dur, true) end
    local bound, why = pcall(function()
        if not slot.binding then
            slot.binding = C_DurationUtil.CreateDurationTextBinding()
            slot.binding:SetFontString(slot.text)
            if formatter then slot.binding:SetFormatter(formatter) end
        end
        slot.binding:SetDuration(s.dur)
        slot.binding:SetEnabled(true)
    end)
    if not bound then TF.Error(why) end
    Recount()
end

function view.Held(s)
    local slot = Slot(s)
    Unbind(slot)
    if slot.cd then slot.cd:Clear() end
    slot.bar:Hide()
    slot.icon:ClearAllPoints()
    slot.icon:SetPoint("CENTER", rail, "LEFT", NOW_X + FUTURE, 4)
    slot.icon:SetAlpha(0.45)
    slot.icon:Show()
    slot.text:SetText("held")
    Recount()
end

function view.Idle(s)
    local slot = slots[s]
    if slot then
        Unbind(slot)
        slot.bar:Hide()
        slot.icon:Hide()
    end
    Recount()
end

-- the effect starts at the fixed NOW position, never at the icon's (hidden) one
function view.Complete(s)
    local slot = slots[s]
    if not slot then return end
    slot.anim:Stop()
    slot.ghost:Show()
    slot.anim:Play()
end

local function Release()
    for s, slot in pairs(slots) do
        Unbind(slot)
        if slot.cd then slot.cd:Clear() end
        slot.anim:Stop()
        slot.ghost:Hide()
        slot.icon:Hide()
        slot.bar:Hide()
        free[#free + 1] = slot
        slots[s] = nil
    end
    for _, s in ipairs(TF.spells) do s.state, s.dur, s.confirmed = "idle", nil, nil end
    Recount()
end

local since = 0
Update = function(_, elapsed)
    local start = debugprofilestop()
    for s, slot in pairs(slots) do
        if s.state == "riding" then
            local ok, err = pcall(Draw, s, slot)
            if not ok then TF.Error(err) end
        end
    end
    since = since + elapsed
    if since >= 0.1 then
        since = 0
        TF.Refresh(nil)
    end
    local ms = debugprofilestop() - start
    cost.frames, cost.ms = cost.frames + 1, cost.ms + ms
    if ms > cost.peak then cost.peak = ms end
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
local function Reload()
    Release()
    TF.Rebuild()
    TF.Refresh("sweep")
end

local function OnEvent(_, event, arg1)
    if event == "PLAYER_REGEN_DISABLED" then
        TF.combats = TF.combats + 1
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if type(arg1) == "string" and arg1:find("TwichUI") then TF.stats.blocked = TF.stats.blocked + 1 end
    elseif event == "SPELLS_CHANGED" or (event == "PLAYER_REGEN_ENABLED" and rescan) then
        -- the spellbook is only read out of combat
        if InCombatLockdown() then rescan = true return end
        rescan = false
        TF.Rebuild()
        for s, slot in pairs(slots) do
            local kept = false
            for _, k in ipairs(TF.spells) do kept = kept or k == s end
            if not kept then
                Unbind(slot)
                slot.icon:Hide()
                slot.bar:Hide()
                free[#free + 1] = slot
                slots[s] = nil
            end
        end
        TF.Refresh("sweep")
    elseif event == "PLAYER_ENTERING_WORLD" then
        TF.Refresh("sweep")
    elseif event ~= "PLAYER_REGEN_ENABLED" then
        TF.stats.events = TF.stats.events + 1
        TF.Refresh(event)
    end
end

local function Supported()
    return C_Spell and C_Spell.GetSpellCooldownDuration and C_CurveUtil and C_CurveUtil.CreateCurve
        and C_DurationUtil and C_DurationUtil.CreateDurationTextBinding and true or false
end

local function Start()
    if not Supported() then R.Print("Timeflow proof: this client lacks the duration APIs.") return end
    if not rail then
        local ok, err = pcall(Build)
        if not ok then R.Print("Timeflow proof could not start: %s", tostring(err)) rail = nil return end
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for _, e in ipairs(CDEVENTS) do pcall(events.RegisterEvent, events, e) end
    on = true
    rail:Show()
    Reload()
    R.Print("Timeflow proof on: tracking %d abilities. /tuilab timeflow list", #TF.spells)
end

local function Shutdown()
    on = false
    events:UnregisterAllEvents()
    Release()
    rail:EnableMouse(false)
    rail:Hide()
    R.Print("Timeflow proof off.")
end

local function Report()
    local s = TF.stats
    local version, build = GetBuildInfo()
    R.Print("Timeflow proof report")
    print(("client %s.%s | supported %s | renderer native-statusbar | scale %s | on %s"):format(
        tostring(version), tostring(build), tostring(Supported()), scale, tostring(on)))
    print(("tracked %d | riding %d | events %d | combats %d"):format(#TF.spells, riding, s.events, TF.combats))
    print(("starts %d (in combat %d, found already running %d) | completed %d | ended silently %d | held %d"):format(
        s.starts, s.combatStarts, s.adopted, s.completed, s.silent, s.held))
    print(("durations hidden %d, readable %d | client done signals %d | unknown reads %d"):format(
        s.secretDurations, s.plainDurations, s.doneSignals, s.unknown))
    print(("update cost avg %.3f ms, peak %.3f ms over %d frames"):format(
        cost.frames > 0 and cost.ms / cost.frames or 0, cost.peak, cost.frames))
    print(("errors %d | blocked actions %d%s"):format(s.errors, s.blocked,
        TF.firstError and (" | first: " .. TF.firstError) or ""))
end

function TF.Command(arg)
    local word, rest = (arg or ""):match("^(%S*)%s*(.-)$")
    if word == "" then
        if on then Shutdown() else Start() end
        return
    elseif word == "report" then
        return Report()
    end
    if not on then Start() end
    if not on then return end
    if word == "add" or word == "remove" then
        local id, name = TF.Find(rest)
        if not id then R.Print("Timeflow proof: no spell called '%s'.", rest) return end
        if word == "add" then TF.added[name], TF.removed[name] = id, nil
        else TF.added[name], TF.removed[name] = nil, true end
        Reload()
        R.Print("Timeflow proof: %s %s.", word == "add" and "tracking" or "no longer tracking", name)
    elseif word == "list" then
        for _, s in ipairs(TF.spells) do print(("  %s (%d) %s"):format(s.name, s.base, s.state)) end
    elseif word == "linear" or word == "adaptive" then
        scale = word
        BuildCurve()
        PlaceTicks()
        Reload()
    elseif word == "move" then
        local enable = not rail:IsMouseEnabled()
        rail:EnableMouse(enable)
        R.Print(enable and "Drag the rail, then type /tuilab timeflow move again." or "Rail locked.")
    else
        R.Print("/tuilab timeflow [add <spell> | remove <spell> | list | linear | adaptive | move | report]")
    end
end
