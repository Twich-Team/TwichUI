-- Charge diamonds follow readable, native action charges. The number and sweep remain the client's.
local R = TwichUI
local B, X, D, G = R.ActionButtons, R.Experience, R.DesignTheme, R.GameplayLook
local H = {}
R.ActionBarCharges = H

local ART = "Gameplay/Spellcraft/"
local MAX_PIPS, MIN_BUTTON, MIN_PIP = 4, 28, 6.5
local PIP_STEP = 0.83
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

local function StopGlows(view)
    for _, pip in ipairs(view.pips) do
        if pip.glow then X.Motion.Cancel(pip.glow, CHANNEL); pip.glow:Hide() end
    end
end

X.OnChange(function()
    for _, view in pairs(visuals) do StopGlows(view) end
end)

local function HideVisual(button)
    local view = visuals[button]
    if not view then return end
    StopGlows(view)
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

-- Use the lower socket edge and leave one digit of space beside the row. Label
-- geometry comes from settings alone, even when the native text is restricted.
local function Strip(width, maximum, v)
    local left, right = 1, width - 1
    if v.keyShow ~= false and (v.keyCorner == "BOTTOM" or v.keyCorner == "BOTTOMLEFT" or v.keyCorner == "BOTTOMRIGHT"
        or (v.keyY or 0) < -width / 4) then return end
    local alignRight = false
    if v.countShow ~= false then
        local corner = v.countCorner or "BOTTOMRIGHT"
        local size = math.max(9, width * .32 * (v.countSize or 100) / 100)
        local reserve = math.ceil(size * .72) + 1
        if corner == "BOTTOMRIGHT" then
            right = right - reserve + math.min(0, v.countX or 0)
        elseif corner == "BOTTOMLEFT" then
            left = left + reserve + math.max(0, v.countX or 0)
            alignRight = true
        elseif corner == "BOTTOM" then
            right = math.min(right, width / 2 + (v.countX or 0) - reserve / 2)
        elseif (v.countY or 0) < -width / 4 then
            return
        end
    end
    local slots = 1 + (maximum - 1) * PIP_STEP
    local ceiling = width * .31
    if v.numbers ~= "off" and (v.numbersSize or 100) > 100 then
        local maxHeight = width * .42 * v.numbersSize / 100
        ceiling = math.min(ceiling, (width - maxHeight * .83) / 2)
    end
    local size = math.floor(math.min(ceiling, (right - left) / slots) * 2) / 2
    if size < MIN_PIP then return end
    return size, alignRight and right - slots * size or left
end

local function Position(texture, button, index, size, left)
    texture:ClearAllPoints()
    texture:SetSize(size, size)
    texture:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", left + (index - 1) * size * PIP_STEP, 0.75)
end

local function Draw(button, current, maximum, width, values)
    if not Counts(current, maximum) or maximum > MAX_PIPS or not width or width < MIN_BUTTON then
        HideVisual(button)
        return
    end
    local size, left = Strip(width, maximum, values)
    if not size then
        HideVisual(button)
        return
    end
    local view = visuals[button]
    if not view then view = Make(button); visuals[button] = view end
    local moved = view.size ~= size or view.left ~= left
    view.size, view.left = size, left
    for i = 1, maximum do
        local pip = view.pips[i]
        if not pip then
            pip = { art = G.Art(view.frame, ART .. "diamond_empty", "OVERLAY") }
            view.pips[i] = pip
            Position(pip.art, button, i, size, left)
        elseif moved then
            Position(pip.art, button, i, size, left)
            if pip.glow then Position(pip.glow, button, i, size, left) end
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

local PEAK = .24
local function RekindleAt(texture, phase)
    local alpha = phase < PEAK and phase / PEAK or 1 - (phase - PEAK) / (1 - PEAK)
    texture:SetAlpha(alpha * alpha)
end

local function Hide(texture) texture:Hide() end
local REKINDLE = { duration = .34, ease = "linear", apply = RekindleAt, done = Hide }
local function Rekindle(button, view, from, current, phase)
    if phase and (phase <= 0 or phase >= 1) then return end
    if X.Reduced() or not X.Resolve("actionbars").decorative then return end
    for index = from + 1, current do
        local pip = view.pips[index]
        if not pip.glow then
            pip.glow = G.Art(view.frame, ART .. "diamond_rekindle", "OVERLAY", 1)
            pip.glow:SetBlendMode("ADD")
            Position(pip.glow, button, index, view.size, view.left)
        end
        RekindleAt(pip.glow, phase or 0)
        pip.glow:Show()
        if not phase and not X.Motion.Play(pip.glow, CHANNEL, REKINDLE) then pip.glow:Hide() end
    end
end

local fixture = {}
-- Fixture-only presentation for Studio and the Workshop. With a previous count,
-- show the same transition as production. A supplied phase samples it without a tween.
function H.Pose(button, current, maximum, width, from, phase, values)
    local view = Draw(button, current, maximum, width or button:GetWidth(), values or fixture)
    if not view then return false end
    StopGlows(view)
    if Counts(from, maximum) and from < current then Rekindle(button, view, from, current, phase) end
    return true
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
        local view = Draw(button, current, maximum, values.size, values)
        if returned and view then Rekindle(button, view, from, current) end
    else
        HideVisual(button)
    end
    return not not returned
end
