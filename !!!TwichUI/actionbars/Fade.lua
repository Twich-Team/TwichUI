-- TwichUI action bars: a bar's opacity, and dimming it while it isn't needed. How present it should be is
-- R.Experience.Presence's answer; this only plays it. Opacity is not protected, so this works in a
-- fight; whether a bar is there at all is the game's own secure visibility (Bars.lua). The client runs the fade: there
-- is no OnUpdate. A dimmed bar still takes the pointer, which is what brings it back; its keys always work.
--
--   F.Apply(id)     reads the bar's settings and settles it; after a change
--   F.Hold(on)      every bar at full opacity (an action on the pointer needs somewhere to go)

local R = TwichUI
local A, B, S = R.ActionBars, R.ActionButtons, R.ActionBarFrames
local F = {}
R.ActionBarFade = F

local IN = 0.12   -- seconds
local OUT, LINGER = { quick = 0.15, soft = 0.35, slow = 1 }, { short = 0.25, medium = 1, long = 3 }
local bars, held, listening = {}, false, false
local X = R.Experience
local OWNER = "actionbars.fade"

local function Reduced() return X.Reduced() end

local live = {}
local function Target(state)
    live.combat, live.over, live.held = state.combat, state.over, held
    live.facts = state.mode == "living" and X.Context.Facts() or nil
    return (X.Presence.Alpha(state, live))
end
local function Settle(state, now)
    local target = Target(state)
    if state.target == target and not now then return end
    state.target = target
    local from = state.header:GetAlpha()
    state.group:Stop()
    state.header:SetAlpha(target)
    local draw = R.BarGlowDraw
    if draw and draw.FadeChanged and (target == 0 or from == 0) then
        for _, record in ipairs(B.Bar(state.id)) do draw.FadeChanged(record.button) end
    end
    if now or Reduced() or math.abs(from - target) < 0.01 or not state.header:IsVisible() then return end
    state.anim:SetFromAlpha(from)
    state.anim:SetToAlpha(target)
    state.anim:SetDuration(target > from and IN or state.out)
    state.group:Play()
end

local function CancelPointer(state)
    if not state.pointerTimer then return end
    state.pointerTimer:Cancel()
    state.pointerTimer = nil
end

local function CheckPointerLater(state)
    CancelPointer(state)
    state.pointerTimer = C_Timer.NewTimer(state.linger, state.look)
end

-- Leaving one button for the next one, or the space between the two, is not leaving the bar.
local function Look(state)
    state.pointerTimer = nil
    if not (B.live and state.mode ~= "never" and state.header:IsVisible()) then return end
    state.over = state.header:IsMouseOver()
    if state.over then CheckPointerLater(state) end
    Settle(state)
end
local function OnEnter(self)
    local record = B.Of(self)
    local state = record and bars[record.bar]
    if not state or state.mode == "never" then return end
    CancelPointer(state)
    state.over = true
    Settle(state)
end
local function OnLeave(self)
    local record = B.Of(self)
    local state = record and bars[record.bar]
    if not state or state.mode == "never" then return end
    CheckPointerLater(state)
end

-- A fight shows the bars at once. One that ends waits as long as leaving the bar does, so that the next pull does not
-- find them half faded.
local fights = 0
local function OnCombat(event)
    local fighting = event == "PLAYER_REGEN_DISABLED"
    fights = fights + 1
    local turn = fights
    for _, state in pairs(bars) do
        if fighting then
            state.combat = true
            if state.mode == "combat" then Settle(state) end
        else
            C_Timer.After(state.linger, function()
                if fights ~= turn then return end
                state.combat = false
                if state.mode == "combat" then Settle(state) end
            end)
        end
    end
end
local function Listen(on)
    if listening == on then return end
    listening = on
    for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
        if on then R:On(event, OnCombat) else R:Off(event, OnCombat) end
    end
end

-- A living bar follows where the player is; combat shows it at once, and it settles again a moment after.
local following = false
local function OnContext(context)
    for _, state in pairs(bars) do
        if state.mode == "living" then
            state.combat = context.combat
            Settle(state)
        end
    end
end
local function Follow(on)
    if following == on then return end
    following = on
    if on then X.Context.Listen(OWNER, OnContext) else X.Context.Forget(OWNER) end
end

function F.Apply(id)
    local header = S.headers[id]
    if not header then return end
    local state = bars[id]
    if not state then
        state = { id = id, header = header, combat = UnitAffectingCombat("player") and true or false }
        state.look = function() Look(state) end
        state.group = header:CreateAnimationGroup()
        state.anim = state.group:CreateAnimation("Alpha")
        for _, record in ipairs(B.Bar(id)) do
            record.button:HookScript("OnEnter", OnEnter)
            record.button:HookScript("OnLeave", OnLeave)
        end
        bars[id] = state
    end
    state.mode, state.full = A.Get(id, "fade"), A.Get(id, "opacity") / 100
    state.rest = math.min(state.full, A.Get(id, "restOpacity") / 100)
    local role = A.Get(id, "livingRole")
    local quiet = A.Get(id, "quietOpacity") / 100
    state.quiet = role == "standard" and quiet or math.max(0.20, quiet)
    state.primary, state.rules = A.IsPrimary(id), role == "utility" and X.Presence.UTILITY or nil
    state.out, state.linger = OUT[A.Get(id, "fadeSpeed")], LINGER[A.Get(id, "fadeWait")]
    if state.mode == "never" then
        CancelPointer(state)
        state.over = false
    else
        state.over = header:IsVisible() and header:IsMouseOver()
    end
    Settle(state, true)
    local any, living = false, false
    for _, one in pairs(bars) do
        any = any or one.mode == "combat"
        living = living or one.mode == "living"
    end
    Listen(any and B.live)
    Follow(living and B.live)
end

function F.Hold(on)
    held = on and true or false
    for _, state in pairs(bars) do if state.mode ~= "never" then Settle(state) end end
end
function F.Stop()
    Listen(false)
    Follow(false)
    fights = fights + 1
    for _, state in pairs(bars) do
        CancelPointer(state)
        state.group:Stop()
        state.over = false
    end
    held = false
end
