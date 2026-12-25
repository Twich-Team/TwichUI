-- TwichUI action bars: the stance and pet bars. Their buttons are the game's own secure templates (StanceButtonTemplate,
-- PetActionButtonTemplate), so a click is handled by the game's code; TwichUI makes them, draws them and gives them keys.
-- Made out of combat only. Reading what a stance or pet slot holds is allowed at any time, so they redraw in a fight.
--
--   M.Create(bar, header)   a bar's ten buttons, added to the registry
--   M.Update(kind)          redraws them
--   M.Count(kind)           how many this character has a use for now (stances known; ten pet slots)
--   M.Icon(kind, n)         the picture in slot n, for samples
--   M.Listen(on)

local R = TwichUI
local A, B, K = R.ActionBars, R.ActionButtons, R.ActionBarLook
local M = {}
R.ActionBarSmall = M

local PET_SLOTS = 10
local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

-- What a slot holds: icon, active, usable, spell, autocast allowed, autocast on.
local READ = {}
function READ.stance(n)
    if n > (Plain(GetNumShapeshiftForms()) or 0) then return end
    local icon, active, castable, spell = GetShapeshiftFormInfo(n)
    return Plain(icon), Plain(active), Plain(castable), Plain(spell)
end
function READ.pet(n)
    local _, icon, token, active, allowed, enabled, spell = GetPetActionInfo(n)
    icon = Plain(icon)
    if icon and Plain(token) then icon = _G[icon] end
    local usable = not GetPetActionSlotUsable or Plain(GetPetActionSlotUsable(n))
    return icon, Plain(active), usable, Plain(spell), Plain(allowed), Plain(enabled)
end
local COOLDOWN = { stance = "GetShapeshiftFormCooldown", pet = "GetPetActionCooldown" }

function M.Icon(kind, n) return (READ[kind](n)) end
function M.Count(kind)
    if kind == "pet" then return PET_SLOTS end
    return math.min(10, Plain(GetNumShapeshiftForms()) or 0)
end

local function Cooldown(kind, record)
    local cooldown = record.button.cooldown
    local start, length, enabled = _G[COOLDOWN[kind]](record.index)
    -- a hidden time can't be drawn by an addon: no sweep, rather than a wrong one
    start, length = Plain(start), Plain(length)
    if start and length and Plain(enabled) ~= 0 and start > 0 and length > 0 then
        cooldown:SetCooldown(start, length)
        cooldown:Show()
    else
        cooldown:Clear()
    end
end

local function Draw(kind, record)
    local button, index = record.button, record.index
    local icon, active, usable, _, allowed, enabled = READ[kind](index)
    button.icon:SetTexture(icon)
    button.icon:SetShown(icon ~= nil)
    local dim = usable and 1 or 0.4
    button.icon:SetVertexColor(dim, dim, dim)
    button:SetChecked(active and true or false)
    if button.AutoCastOverlay then
        button.AutoCastOverlay:SetShown(allowed and true or false)
        button.AutoCastOverlay:ShowAutoCastEnabled(enabled and true or false)
    end
    button:SetAlpha((icon or record.grid or A.Get(record.bar, "empties")) and 1 or 0)
    Cooldown(kind, record)
    B.Refreshed(button)
end

function M.Update(kind)
    for _, record in ipairs(B.Bar(kind)) do Draw(kind, record) end
end

-- The game's key text for a slot, short enough for a corner.
function M.Keys(kind)
    local show = A.Get(kind, "keyShow")
    for _, record in ipairs(B.Bar(kind)) do
        local key = R.ActionBarLibrary.KeyText(record.command, B.Action(record))
        record.button.HotKey:SetText(key or "")
        record.button.HotKey:SetShown(show and key ~= nil)
    end
end

local function DragStart(self)
    if InCombatLockdown() or (GetCVarBool("lockActionBars") and not IsModifiedClick("PICKUPACTION")) then return end
    PickupPetAction(self:GetID())
    M.Update("pet")
end
local function DragReceive(self)
    if InCombatLockdown() or GetCursorInfo() ~= "petaction" then return end
    PickupPetAction(self:GetID())
    M.Update("pet")
end

local TEMPLATE = { stance = "StanceButtonTemplate", pet = "PetActionButtonTemplate" }
-- Its own tooltip setting; the game's code for the rest. While the game's own quick binding mode is on nothing changes.
local function Tooltips(button, bar)
    local enter = button:GetScript("OnEnter")
    button:SetScript("OnEnter", function(self, ...)
        local when = A.Get(bar, "tooltip")
        if when == "never" or when == "peace" and InCombatLockdown() then return end
        if enter then enter(self, ...) end
    end)
end
function M.Create(bar, header)
    for n = 1, bar.count do
        local button = CreateFrame("CheckButton", bar.frame .. "Button" .. n, header, TEMPLATE[bar.kind])
        button:SetID(n)
        button.index = n   -- the template's own functions read both
        if bar.kind == "pet" then
            -- the game's versions of these redraw its own pet bar as well, from our code
            button:UnregisterAllEvents()
            button:SetScript("OnEvent", nil)
            button:SetScript("OnDragStart", DragStart)
            button:SetScript("OnReceiveDrag", DragReceive)
        end
        Tooltips(button, bar.id)
        K.Attach(button)
        B.Add(bar.id, n, button, A.Binding(bar, n), function()
            local icon, _, _, spell = READ[bar.kind](n)
            if icon then return bar.kind, spell end
        end)
    end
end

local EVENTS = {
    stance = { "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_USABLE", "UPDATE_SHAPESHIFT_COOLDOWN" },
    pet = { "PET_BAR_UPDATE", "PET_UI_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "PET_BAR_UPDATE_USABLE", "PLAYER_CONTROL_LOST",
        "PLAYER_CONTROL_GAINED", "PLAYER_FARSIGHT_FOCUS_CHANGED" },
}
local function OnStance() M.Update("stance") end
local function OnPet() M.Update("pet") end
local function OnUnitPet(_, unit) if unit == "player" then M.Update("pet") end end
local function Grid(on)
    for _, record in ipairs(B.Bar("pet")) do record.grid = on end
    M.Update("pet")
end
local function OnGridShown() Grid(true) end
local function OnGridHidden() Grid(nil) end
local function Wire(event, fn, on) if on then R:On(event, fn) else R:Off(event, fn) end end
local listening = {}
function M.Listen(kind, on)
    on = on and true or false
    if (listening[kind] or false) == on then return end
    listening[kind] = on
    for _, event in ipairs(EVENTS[kind]) do Wire(event, kind == "pet" and OnPet or OnStance, on) end
    if kind == "pet" then
        Wire("UNIT_PET", OnUnitPet, on)
        Wire("PET_BAR_SHOWGRID", OnGridShown, on)
        Wire("PET_BAR_HIDEGRID", OnGridHidden, on)
    end
end
