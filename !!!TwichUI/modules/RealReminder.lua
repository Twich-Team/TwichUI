-- TwichUI: Tarnished Undermine Real reminder
-- The Real drops once per boss per day in high-level dungeons and is easy to leave behind. After a dungeon boss
-- dies, a small pulsing line (and an optional sound) stays on screen until the Real is looted, a short time passes,
-- you leave the instance, or you click it away. A boss already looted today (since the daily reset) is not reminded.
-- Off by default: /undermine on | off | sound | test. Stored: TwichUIDB.ui.realReminder = { on, sound, done = { [encounterID] = resetTime } }.
-- Looting is seen two ways: the loot window holding a currency slot named like the Real, or the "You receive currency"
-- chat line naming it. Names are matched, not IDs, because the Forever currency ID is not confirmed.

local R = TwichUI
local M = {}
R.RealReminder = M

local NAME = "undermine real"
local TIMEOUT = 300
local lastEncounter, shown

local function Plain(v)
    if v ~= nil and issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Cfg()
    if type(TwichUIDB) ~= "table" then return nil end
    TwichUIDB.ui = type(TwichUIDB.ui) == "table" and TwichUIDB.ui or {}
    local c = TwichUIDB.ui.realReminder
    if type(c) ~= "table" then c = {}; TwichUIDB.ui.realReminder = c end
    if type(c.done) ~= "table" then c.done = {} end
    return c
end

local function ResetStamp()
    local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and C_DateAndTime.GetSecondsUntilDailyReset()
    return (GetServerTime and left) and (GetServerTime() + left) or nil
end

local function DoneToday(c, id)
    local stamp = c.done[id]
    return stamp ~= nil and GetServerTime and stamp > GetServerTime()
end

local function IsReal(text)
    text = Plain(text)
    return type(text) == "string" and text:lower():find(NAME, 1, true) ~= nil
end

local frame
local function Build()
    if frame then return frame end
    frame = CreateFrame("Button", "TwichUIRealReminder", UIParent)
    frame:SetSize(360, 30)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -170)
    frame:SetFrameStrata("HIGH")
    frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.text:SetPoint("CENTER")
    frame.text:SetText("Loot the Tarnished Undermine Real")
    frame.text:SetTextColor(1, 0.82, 0.3)
    frame.anim = frame:CreateAnimationGroup()
    frame.anim:SetLooping("BOUNCE")
    local a = frame.anim:CreateAnimation("Alpha")
    a:SetFromAlpha(1) a:SetToAlpha(0.35) a:SetDuration(0.8)
    frame:SetScript("OnClick", function() M.Hide() end)
    frame:Hide()
    return frame
end

function M.Hide()
    shown = nil
    if frame then frame.anim:Stop(); frame:Hide() end
end

function M.PlaySound()
    if PlaySound and SOUNDKIT and SOUNDKIT.UI_70_BOOST_THANKSGIVING_ENCOUNTER_REWARD_CLAIM then
        return PlaySound(SOUNDKIT.UI_70_BOOST_THANKSGIVING_ENCOUNTER_REWARD_CLAIM, "Master")
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then return PlaySound(SOUNDKIT.UI_EPICLOOT_TOAST, "Master") end
end

function M.Show(encounterID)
    local c = Cfg()
    if not c then return end
    local f = Build()
    shown = encounterID or true
    f:Show()
    f.anim:Play()
    if c.sound then M.PlaySound() end
    local mine = shown
    C_Timer.After(TIMEOUT, function() if shown == mine then M.Hide() end end)
end

local function Looted()
    if not shown then return end
    local c = Cfg()
    if c and type(shown) == "number" then c.done[shown] = ResetStamp() end
    M.Hide()
end

local function LootHasReal()
    local n = GetNumLootItems and GetNumLootItems() or 0
    for i = 1, n do
        local _, name, _, _, _, _, isCurrency
        if GetLootSlotInfo then
            local icon, nm = GetLootSlotInfo(i)
            name = nm
        end
        if IsReal(name) then return true end
    end
    return false
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ENCOUNTER_END")
ev:RegisterEvent("LOOT_OPENED")
ev:RegisterEvent("CHAT_MSG_CURRENCY")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, event, ...)
    local c = Cfg()
    if not c or not c.on then return end
    if event == "ENCOUNTER_END" then
        local id, _, _, _, success = ...
        id, success = Plain(id), Plain(success)
        if success ~= 1 or type(id) ~= "number" then return end
        local _, instanceType, difficulty = GetInstanceInfo()
        if instanceType ~= "party" then return end
        if DoneToday(c, id) then return end
        M.Show(id)
    elseif event == "LOOT_OPENED" then
        if shown and LootHasReal() then Looted() end
    elseif event == "CHAT_MSG_CURRENCY" then
        if shown and IsReal((...)) then Looted() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        M.Hide()
    end
end)

local function Say(msg) print("|cffd4a24cTwichUI|r Undermine Real reminder: " .. msg) end

function M.Command(arg)
    local c = Cfg()
    if not c then return end
    arg = (arg or ""):lower()
    if arg == "on" then c.on = true; Say("on")
    elseif arg == "off" then c.on = nil; M.Hide(); Say("off")
    elseif arg == "sound" then c.sound = not c.sound or nil; Say("sound " .. (c.sound and "on" or "off"))
    elseif arg == "test" then M.Show(nil)
    else Say("/undermine on | off | sound | test  (now " .. (c.on and "on" or "off") .. ", sound " .. (c.sound and "on" or "off") .. ")") end
end

SLASH_TWICHUIREAL1 = "/undermine"
SLASH_TWICHUIREAL2 = "/tuireal"
SlashCmdList.TWICHUIREAL = M.Command
