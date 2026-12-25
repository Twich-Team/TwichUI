-- TwichUI action bars on the Living Forge: the border glows under the pointer, on a press and when a cooldown ends; a
-- checked button holds Forged Blue; the metal is a little quieter in a city than in a fight. Also registers each bar and
-- button as an anchor and says what happens (R.Experience.Events). Pictures of TwichUI's own only: no attributes, no
-- sizes, no places, and nothing that reads as a cast having succeeded.
--
--   G.Start() / G.Stop()                      with the bars
--   G.Press(record, v) / G.Ready(record, v, charge) / G.Proc(record, on)     from Effects.lua

local R = TwichUI
local A, B, S, X = R.ActionBars, R.ActionButtons, R.ActionBarFrames, R.Experience
local C = R.DesignComponents
local G = {}
R.ActionBarLight = G

local OWNER = "actionbars"
-- how bright the metal is in each place (the rim's own picture, multiplied)
G.MATERIAL = { sanctuary = 0.78, adventure = 0.9, delve = 1, battle = 1, peril = 1 }

local running, presentation = false, nil
local lights = {}    -- [button] = the Illumination
local hooked = {}
local payload, proc = {}, {}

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
    local v = R.ActionBars.Values(record.bar)
    light:SetLook(v.frame, v.trimWeight)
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
local function Material(button)
    local socket = button.twichSocket
    if not socket then return end
    local record = B.Of(button)
    local value = 1
    if running and record and X.Resolve(OWNER).context then value = G.MATERIAL[presentation] or 1 end
    socket:SetVertexColor(value, value, value)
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

function G.Refresh()
    if not running then return end
    B.Each(function(record)
        local button = record.button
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
    if Wanted(record) then LightOf(record.button):Flash("ready") end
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
    end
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
