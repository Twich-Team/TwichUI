-- Charge diamonds follow readable, native action charges. The number and sweep remain the client's.
local R = TwichUI
local B, X, D, G = R.ActionButtons, R.Experience, R.DesignTheme, R.GameplayLook
local H = {}
R.ActionBarCharges = H

local ART = "Gameplay/Spellcraft/"
local MAX_PIPS, MIN_SIZE = 4, 32
local CHANNEL = "charge-rekindle"
local observed, visuals = {}, {}

local function Plain(value, kind)
    if type(value) == kind and not (issecretvalue and issecretvalue(value)) then return value end
end

local function Counts(current, maximum)
    return Plain(current, "number") and Plain(maximum, "number") and current >= 0 and current <= maximum
        and maximum >= 1 and current % 1 == 0 and maximum % 1 == 0
end

local function Read(record, slot)
    if not slot or record.reads or record.kind ~= "spell" or not (C_ActionBar and C_ActionBar.GetActionCharges) then return end
    local info = Plain(C_ActionBar.GetActionCharges(slot), "table")
    if not info or (issecrettable and issecrettable(info)) then return end
    local current, maximum = Plain(info.currentCharges, "number"), Plain(info.maxCharges, "number")
    if not Counts(current, maximum) then return end
    local spell = B.DirectSpell(slot)
    if spell then return spell, current, maximum end
end

local function HideVisual(button)
    local view = visuals[button]
    if not view then return end
    for _, pip in ipairs(view.pips) do
        if pip.glow then X.Motion.Cancel(pip.glow, CHANNEL); pip.glow:Hide() end
    end
    view.frame:Hide()
end

function H.Clear(button)
    observed[button] = nil
    HideVisual(button)
end

local function Make(button)
    local frame = CreateFrame("Frame", nil, button)
    frame:EnableMouse(false)
    frame:SetFrameLevel(button:GetFrameLevel() + 2)
    return { frame = frame, pips = {} }
end

local function Position(texture, icon, index, size)
    texture:ClearAllPoints()
    texture:SetSize(size, size)
    texture:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", (index - 1) * (size - 1), 0)
end

local function Draw(button, current, maximum, width)
    if not Counts(current, maximum) or maximum > MAX_PIPS or not width or width < MIN_SIZE then
        HideVisual(button)
        return
    end
    local view = visuals[button]
    if not view then view = Make(button); visuals[button] = view end
    local size = math.max(7, math.min(10, math.floor(width * 0.21 + 0.5)))
    local moved = view.size ~= size
    view.size = size
    for i = 1, maximum do
        local pip = view.pips[i]
        if not pip then
            pip = { art = G.Art(view.frame, ART .. "diamond_empty", "OVERLAY") }
            view.pips[i] = pip
            Position(pip.art, button.icon, i, size)
        elseif moved then
            Position(pip.art, button.icon, i, size)
            if pip.glow then Position(pip.glow, button.icon, i, size) end
        end
        local lit = i <= current
        if pip.lit ~= lit then
            pip.lit = lit
            pip.art:SetTexture(D.Asset(ART .. (lit and "diamond_lit" or "diamond_empty")))
            if not lit and pip.glow then X.Motion.Cancel(pip.glow, CHANNEL); pip.glow:Hide() end
        end
        pip.art:Show()
    end
    for i = maximum + 1, #view.pips do
        local pip = view.pips[i]
        pip.art:Hide()
        if pip.glow then X.Motion.Cancel(pip.glow, CHANNEL); pip.glow:Hide() end
    end
    view.frame:Show()
    return view
end

local function SetAlpha(texture, alpha) texture:SetAlpha(alpha) end
local function Hide(texture) texture:Hide() end
local REKINDLE = { from = 1, to = 0, duration = 0.26, apply = SetAlpha, done = Hide }
local function Rekindle(button, view, index)
    local pip = view.pips[index]
    if not pip.glow then
        pip.glow = G.Art(view.frame, ART .. "diamond_rekindle", "OVERLAY", 1)
        pip.glow:SetBlendMode("ADD")
        Position(pip.glow, button.icon, index, view.size)
        pip.glow:Hide()
    end
    pip.glow:SetAlpha(1)
    pip.glow:Show()
    if not X.Motion.Play(pip.glow, CHANNEL, REKINDLE) then pip.glow:Hide() end
end

-- Static, fixture-only presentation for Studio and the Workshop.
function H.Pose(button, current, maximum, width)
    Draw(button, current, maximum, width or button:GetWidth())
end

function H.Visible(button)
    local view = visuals[button]
    return view ~= nil and view.frame:IsVisible()
end

-- True only after a readable increase on the same visible action and capacity.
function H.Observe(record, values, notify)
    local button = record.button
    if not (values.chargeEmbers or values.readyCharge) or not button:IsVisible() then
        H.Clear(button)
        return false
    end
    local slot = B.Slot(record)
    local spell, current, maximum = Read(record, slot)
    if not spell then H.Clear(button); return false end
    local old = observed[button]
    local returned = notify and old and old.slot == slot and old.spell == spell
        and old.maximum == maximum and current > old.current
    local from = returned and old.current or current
    local state = old or {}
    state.slot, state.spell, state.current, state.maximum = slot, spell, current, maximum
    observed[button] = state
    if values.chargeEmbers then
        local view = Draw(button, current, maximum, values.size)
        if returned and view and X.Resolve("actionbars").decorative and not X.Reduced() then
            for index = from + 1, current do Rekindle(button, view, index) end
        end
    else
        HideVisual(button)
    end
    return not not returned
end
