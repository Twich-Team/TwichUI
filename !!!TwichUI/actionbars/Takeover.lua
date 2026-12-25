-- TwichUI action bars: putting the game's own bars out of the way, and giving them back. Out of combat only, and only
-- after TwichUI's bars were built and checked (Bars.lua). Nothing is unregistered, rewritten or destroyed.
--
--   * Bars 2 to 8, and the stance and pet bars, are parked under a hidden frame. Their own Show and Hide keep working, they are just not on screen, so
--     the game never has a protected call refused because of TwichUI.
--   * The main bar keeps its place in the game's own chain (vehicles and special bars switch through it) and is only
--     made see-through and deaf to the mouse. The game shows it again by itself, so its opacity is repeated then.
--   * The button that leaves a vehicle or lands a flight early is a child of the main bar. It stays the game's, and stays
--     visible and clickable, over TwichUI's bars.
--   * The experience and reputation bars, the micro menu and the bag bar are parked like bars 2 to 8. In a vehicle the game
--     takes the micro menu to its own bar and brings it back; the button for a queue is a frame of its own and stays.
--   * The possess, override and totem bars and the extra action and zone ability buttons are never touched.

local R = TwichUI
local T = { hidden = false }
R.ActionBarTakeover = T

local vault
local EXTRAS = { "StatusTrackingBarManager", "MicroMenuContainer", "BagsBar" }
local parents, mice, levels = {}, {}, {}   -- what to give back: frame -> parent, frame -> true, frame -> level
local opacity

local function Vault()
    if vault then return vault end
    vault = CreateFrame("Frame", nil, UIParent)
    vault:SetAllPoints()   -- a real size: parked bars still measure themselves
    vault:Hide()
    return vault
end

local function Deafen(frame)
    if not (frame and frame.IsMouseEnabled) or mice[frame] or not frame:IsMouseEnabled() then return end
    mice[frame] = true
    frame:EnableMouse(false)
end
-- A frame and everything in it but the way out of a vehicle. The pager's arrows are nested in the main bar.
local function DeafenAll(frame)
    if frame == MainMenuBarVehicleLeaveButton then return end
    Deafen(frame)
    for _, child in ipairs({ frame:GetChildren() }) do DeafenAll(child) end
end

local strata
local function KeepExit(on)
    local exit = MainMenuBarVehicleLeaveButton
    if not exit then return end
    if on then strata = exit:GetFrameStrata() end
    exit:SetIgnoreParentAlpha(on)
    exit:SetFrameStrata(on and "HIGH" or strata or "MEDIUM")
end

local hooked = false
local function Veil(frame) if T.hidden then frame:SetAlpha(0) end end

-- Again on every refresh: the game takes the bag bar back to the screen after a full-screen view of its own.
local function ParkExtras()
    for _, name in ipairs(EXTRAS) do
        local frame = _G[name]
        if frame and frame:GetParent() ~= Vault() then
            parents[frame], levels[frame] = frame:GetParent(), frame:GetFrameLevel()
            frame:SetParent(Vault())
        end
    end
end

function T.Hide()
    if InCombatLockdown() then return false end
    ParkExtras()
    if T.hidden then return true end
    T.hidden = true
    for _, bar in ipairs(R.ActionBars.BARS) do
        local frame = bar.native and _G[bar.native]
        if frame and bar.pages then
            opacity = frame:GetAlpha()
            DeafenAll(frame)
            KeepExit(true)
            frame:SetAlpha(0)
            if not hooked then
                hooked = true
                frame:HookScript("OnShow", Veil)
            end
        elseif frame then
            parents[frame] = frame:GetParent()
            frame:SetParent(Vault())
        end
    end
    return true
end

function T.Restore()
    if InCombatLockdown() then return false end
    if not T.hidden then return true end
    T.hidden = false
    for frame, parent in pairs(parents) do frame:SetParent(parent) end
    for frame, level in pairs(levels) do frame:SetFrameLevel(level) end
    for frame in pairs(mice) do frame:EnableMouse(true) end
    wipe(parents)
    wipe(levels)
    wipe(mice)
    local main = _G[R.ActionBars.BARS[1].native]
    if main then main:SetAlpha(opacity or 1) end
    KeepExit(false)
    return true
end
