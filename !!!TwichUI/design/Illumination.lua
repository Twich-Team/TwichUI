-- Design Studio element (2.8, a candidate until the owner approves it): light on forged metal. A lit edge over a
-- component's rim and a faint spill inwards (media/design-v1/Light, tools/make_living_forge_art.py).
-- The material underneath stays what it is. Textures only, made the first time something lights; no events, no
-- OnUpdate of its own (R.Experience.Motion eases it).
--
--   local light = C.Illumination(frame, face, { module = "actionbars" })
--   light:SetState("hover" [, seconds])    one of C.LIGHT_STATES; light:GetState()
--   light:Flash("ready")                    up to that state and back to the one set
--   light:Refresh()                         after the settings changed

local R = TwichUI
R.DesignComponents = R.DesignComponents or {}
local C = R.DesignComponents

local RIM, WASH = [[media\design-v1\Light\rim_light.tga]], [[media\design-v1\Light\rim_glow.tga]]

-- light = a role of DesignTokens.light; edge and wash = strengths at full illumination. A shape differs as well as a
-- color where the state tells the player something (warning and critical light the face too).
C.LIGHT_STATES = {
    dormant = { light = "dormant", edge = 0, wash = 0 },
    neutral = { light = "neutral", edge = 0.16, wash = 0 },
    engaged = { light = "engaged", edge = 0.34, wash = 0 },
    hover = { light = "engaged", edge = 0.62, wash = 0.16 },
    focused = { light = "forged", edge = 0.75, wash = 0.14 },
    selected = { light = "forged", edge = 0.65, wash = 0.08 },
    pressed = { light = "champagne", edge = 0.8, wash = 0.4 },
    ready = { light = "champagne", edge = 1, wash = 0.45 },
    success = { light = "jade", edge = 0.75, wash = 0.22 },
    unavailable = { light = "dormant", edge = 0.22, wash = 0 },
    warning = { light = "ember", edge = 0.85, wash = 0.2 },
    critical = { light = "ember", edge = 1, wash = 0.5 },
}
C.LIGHT_ORDER = { "dormant", "neutral", "engaged", "hover", "focused", "selected", "pressed", "ready", "success",
    "unavailable", "warning", "critical" }

local made = 0
function C.IlluminationCount() return made end

local Light = {}
Light.__index = Light

local function Strength(self)
    local X = R.Experience
    local view = self.preview or X.Resolve(self.module)
    return view.illumination, view.flash
end

local function Draw(self)
    local v = self.v
    if not self.edge then
        if v[4] <= 0 and v[5] <= 0 then return end
        made = made + 1
        local edge = self.frame:CreateTexture(nil, "OVERLAY", nil, 2)
        edge:SetTexture(R.PATH .. RIM)
        edge:SetBlendMode("ADD")
        edge:SetAllPoints(self.frame)
        local wash = self.frame:CreateTexture(nil, "OVERLAY", nil, 2)
        wash:SetTexture(R.PATH .. WASH)
        wash:SetBlendMode("ADD")
        wash:SetAllPoints(self.face)
        self.edge, self.wash = edge, wash
    end
    local scale = Strength(self)
    -- the color changes only while one state crosses into another
    if self.r ~= v[1] or self.g ~= v[2] or self.b ~= v[3] then
        self.r, self.g, self.b = v[1], v[2], v[3]
        self.edge:SetVertexColor(v[1], v[2], v[3])
        self.wash:SetVertexColor(v[1], v[2], v[3])
    end
    self.edge:SetAlpha(math.min(1, v[4] * scale))
    self.wash:SetAlpha(math.min(1, v[5] * scale))
    local lit = scale > 0 and (v[4] > 0 or v[5] > 0)
    local washed = lit and v[5] > 0
    if self.lit ~= lit then self.lit = lit; self.edge:SetShown(lit) end
    if self.washed ~= washed then self.washed = washed; self.wash:SetShown(washed) end
end

local function Target(name, out)
    local state = C.LIGHT_STATES[name]
    out[1], out[2], out[3] = R.Experience.Light(state.light)
    out[4], out[5] = state.edge, state.wash
    return out
end

local function Ease(self, name, seconds, after)
    local from, to, v = self.from, Target(name, self.to), self.v
    for i = 1, 5 do from[i] = v[i] end
    -- coming from nothing there is no color to cross: it arrives in its own
    if from[4] <= 0 and from[5] <= 0 then from[1], from[2], from[3] = to[1], to[2], to[3] end
    self.done = after
    R.Experience.Motion.Play(self, "light", { duration = seconds, ease = "out", rank = R.Experience.Motion.RANK.interaction,
        apply = self.apply, done = self.finished })
end

function Light:SetState(name, seconds)
    if not C.LIGHT_STATES[name] then return false end
    if self.state == name then return true end
    self.state = name
    seconds = seconds or R.DesignTheme.Tokens.livingMs.illumination / 1000
    Ease(self, name, seconds)
    return true
end
function Light:GetState() return self.state end

-- Reduced flashing lowers how far it goes, and takes it away entirely at 0.
function Light:Flash(name)
    local _, flash = Strength(self)
    if flash <= 0 or not C.LIGHT_STATES[name] then return false end
    local tokens = R.DesignTheme.Tokens.livingMs
    Ease(self, name, tokens.press / 1000, function() Ease(self, self.state, tokens.ready / 1000) end)
    return true
end
function Light:Refresh() Draw(self) end

function C.Illumination(frame, face, options)
    local light = setmetatable({ frame = frame, face = face or frame, module = options and options.module,
        preview = options and options.preview, state = "dormant", v = { 0, 0, 0, 0, 0 }, from = {}, to = {} }, Light)
    light.apply = function(_, p)
        local from, to, v = light.from, light.to, light.v
        for i = 1, 5 do v[i] = from[i] + (to[i] - from[i]) * p end
        Draw(light)
    end
    light.finished = function(_, finished)
        local after = light.done
        light.done = nil
        if finished and after then after() end
    end
    Target("dormant", light.v)
    -- what Motion asks before easing something out of sight
    function light.IsVisible() return frame:IsVisible() end
    return light
end
