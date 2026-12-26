-- TwichUI action bars on the Living Forge: the border glows under the pointer, on a press and when a cooldown ends; a
-- checked button holds Forged Blue; the metal is a little quieter in a city than in a fight. Also registers each bar and
-- button as an anchor and says what happens (R.Experience.Events). Pictures of TwichUI's own only: no attributes, no
-- sizes, no places, and nothing that reads as a cast having succeeded.
--
--   G.Start() / G.Stop()                      with the bars
--   G.Press(record, v) / G.Ready(record, v, charge) / G.Proc(record, on)     from Effects.lua
--   G.Cooling(record, on [, now])             its own cooldown (never the global one) started or ended
--
-- On cooldown the metal goes cold, warms back over the last G.WARM seconds and flashes when ready. The time left is
-- hidden in a fight, so it is never read: the client turns its own duration into an opacity on a curve and that goes
-- straight to the texture. Where it cannot, the metal stays cold until ready.

local R = TwichUI
local A, B, S, X = R.ActionBars, R.ActionButtons, R.ActionBarFrames, R.Experience
local C = R.DesignComponents
local G = {}
R.ActionBarLight = G

local OWNER = "actionbars"
-- how bright the metal is in each place (the rim's own picture, multiplied)
G.MATERIAL = { sanctuary = 0.78, adventure = 0.9, delve = 1, battle = 1, peril = 1 }
G.COLD = { 0.36, 0.40, 0.48 }   -- the metal of a button on cooldown (the trim's picture, multiplied)
G.WARM, G.TICK = 2.5, 0.1       -- seconds of warming before ready, and how often it is redrawn

local running, presentation = false, nil
local lights = {}    -- [button] = the Illumination
local hooked = {}
local payload, proc = {}, {}
local cold = {}      -- [button] = its record, while its own cooldown runs
local chill = {}     -- [button] = 0..1, how cold its metal is drawn
local ticker, curve, unable

local function Wanted(record)
    return running and A.Get(record.bar, "light")
end

-- What a button rests at: blue while checked (the game's own answer), otherwise unlit. A fight brightens the metal
-- (Material, one call for a button); it lights no rims, so that starting one never eases a hundred buttons at once.
local function Rest(button)
    if button.GetChecked and button:GetChecked() then return "selected" end
    return "dormant"
end

-- which trim the bar wears, and how broad
local function Dress(button, light)
    local record = B.Of(button)
    if not record then return end
    light:SetLook(A.Get(record.bar, "frame"), A.Get(record.bar, "trimWeight"), button.twichSocketVariant)
end

local function LightOf(button)
    local light = lights[button]
    if not light then
        light = C.Illumination(button, button.icon, { module = OWNER })
        Dress(button, light)
        lights[button] = light
    end
    return light
end

local function Settle(button, seconds)
    local record = B.Of(button)
    local state = record and Wanted(record) and (button.twichOver and "hover" or Rest(button)) or "dormant"
    local light = lights[button]
    if not light then
        if state == "dormant" then return end
        light = LightOf(button)
    end
    light:SetState(state, seconds)
end

local function OnEnter(button)
    button.twichOver = true
    if running then Settle(button, R.DesignTheme.Tokens.livingMs.hover / 1000) end
end
local function OnLeave(button)
    button.twichOver = nil
    if running then Settle(button) end
end
local function OnHide(button)
    button.twichOver = nil
    local light, record = lights[button], B.Of(button)
    if light then light:Snap(running and record and Wanted(record) and Rest(button) or "dormant") end
end
local function OnChecked(button)
    if running then Settle(button) end
end

-- The metal's brightness: the trim over the button, never the icon, so usability and range read as before.
-- the trim's picture for a place and for how cold it is (0..1); the Design Studio's samples are painted by this too
function G.Paint(socket, place, k)
    local value, c = place and G.MATERIAL[place] or 1, G.COLD
    socket:SetVertexColor(value * (1 - k * (1 - c[1])), value * (1 - k * (1 - c[2])), value * (1 - k * (1 - c[3])))
end

local function Material(button)
    local socket = button.twichSocket
    if not socket then return end
    local record = B.Of(button)
    local place = running and record and X.Resolve(OWNER).context and presentation or nil
    G.Paint(socket, place, chill[button] or 0)
end

local function Chilled(record)
    return running and A.Get(record.bar, "cooldownLight") and A.Get(record.bar, "frame") ~= "none"
end

-- The warm picture's opacity against the seconds left, as the client's own curve.
local function Curve()
    if curve == nil then
        curve = false
        pcall(function()
            local c = C_CurveUtil.CreateCurve()
            c:SetType(Enum.LuaCurveType.Linear)
            c:AddPoint(0, 1)
            c:AddPoint(G.WARM, 0)
            curve = c
        end)
    end
    return curve or nil
end
local function Kindle(button, record)
    local duration = C_ActionBar.GetActionCooldownDuration(B.Slot(record), true)
    LightOf(button):Kindle(duration and duration:EvaluateRemainingDuration(curve))
end
local function Warm()
    if unable then return end
    for button, record in pairs(cold) do
        if button:IsVisible() and not pcall(Kindle, button, record) then
            unable = true   -- this client will not: cold until ready, and no more trying
            for other in pairs(cold) do if lights[other] then lights[other]:Kindle(nil) end end
            if ticker then ticker:Cancel() ticker = nil end
            return
        end
    end
end
local function Tend()
    local wanted = next(cold) ~= nil and not unable and Curve() ~= nil
        and C_ActionBar ~= nil and C_ActionBar.GetActionCooldownDuration ~= nil
    if wanted and not ticker then
        ticker = C_Timer.NewTicker(G.TICK, Warm)
    elseif not wanted and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local function Fade(button, to, seconds)
    local from = chill[button] or 0
    if from == to then return end
    X.Motion.Play(button, "temper", { from = from, to = to, duration = seconds, ease = "out", rank = X.Motion.RANK.environment,
        apply = function(_, k)
            chill[button] = k > 0 and k or nil
            Material(button)
        end })
end

local function Hook(record)
    local button = record.button
    if not hooked[button] then
        hooked[button] = true
        button:HookScript("OnEnter", OnEnter)
        button:HookScript("OnLeave", OnLeave)
        button:HookScript("OnHide", OnHide)
        if button.SetChecked and hooksecurefunc then hooksecurefunc(button, "SetChecked", OnChecked) end
    end
    X.Anchors.Register("actionbar.button." .. record.id, { owner = OWNER, frame = button })
end

function G.Cooling(record, on, now)
    local button = record.button
    local want = on and Chilled(record) and record or nil
    if cold[button] == want then return end
    cold[button] = want
    local light = lights[button]
    if light then light:Kindle(nil) end
    if now then
        X.Motion.Cancel(button, "temper")
        chill[button] = want and 1 or nil
        Material(button)
    else
        Fade(button, want and 1 or 0, R.DesignTheme.Tokens.livingMs.ready / 1000)
    end
    Tend()
end

function G.Refresh()
    if not running then return end
    B.Each(function(record)
        local button = record.button
        if cold[button] and not Chilled(record) then G.Cooling(record, false, true) end
        Material(button)
        Settle(button, R.DesignTheme.Tokens.livingMs.environment / 1000)
        if lights[button] then Dress(button, lights[button]) lights[button]:Refresh() end
    end)
end

local function OnContext(state)
    if presentation == state.presentation then return end
    presentation = state.presentation
    G.Refresh()
end

function G.Press(record)
    payload.component = record.id
    payload.charge = nil
    X.Events.Emit("interaction.pressed", payload)
    if Wanted(record) then LightOf(record.button):Flash("pressed") end
end
function G.Ready(record, v, charge)
    payload.component = record.id
    payload.charge = charge and true or false
    X.Events.Emit("ability.ready", payload)
    X.Audio.Play("ready", v.readySound, OWNER)
    if Wanted(record) or Chilled(record) then LightOf(record.button):Flash("ready") end
    -- the chosen accent around the button, from the shared recipes: within the preset's budget, or not at all
    if v.readyAccent and v.readyAccent ~= "none" then
        X.Effects.Play("ready." .. v.readyAccent, { at = "actionbar.button." .. record.id,
            alpha = record.button.GetEffectiveAlpha and record.button:GetEffectiveAlpha() or 1 })
    end
end
function G.Proc(record, on)
    proc.component, proc.on = record.id, on and true or false
    X.Events.Emit("ability.proc", proc)
end

function G.Start()
    if running then return end
    running = true
    B.Each(Hook)
    for id, header in pairs(S.headers) do X.Anchors.Register("actionbar." .. id, { owner = OWNER, frame = header }) end
    X.Context.Listen(OWNER, OnContext)
    G.Refresh()
end
function G.Stop()
    if not running then return end
    running = false
    X.Context.Forget(OWNER)
    X.Anchors.Release(OWNER)
    presentation = nil
    for button, light in pairs(lights) do
        button.twichOver = nil
        light:Snap("dormant")
        light:Kindle(nil)
    end
    for button in pairs(chill) do X.Motion.Cancel(button, "temper") end
    wipe(cold)
    wipe(chill)
    Tend()
    B.Each(function(record) Material(record.button) end)
end
function G.Snapshot()
    local out = { lights = 0, running = running, presentation = presentation }
    for _ in pairs(lights) do out.lights = out.lights + 1 end
    return out
end

B.OnChange(function(what, record)
    if running and what == "added" then Hook(record) Material(record.button) end
end)
A.OnChange(function(what) if what == "config" then G.Refresh() end end)
X.OnChange(G.Refresh)
