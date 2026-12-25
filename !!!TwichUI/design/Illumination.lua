-- Design Studio element (2.8, a candidate until the owner approves it): a forged border that heats. The metal of an
-- action button's trim goes from its own steel to red or blue hot and cools again, in its own shape and grain, with a
-- hotter inner line and a faint spill (media/design-v1/Light, tools/make_living_forge_art.py). The border can be
-- widened (C.TRIM_WEIGHTS). Textures only, made the first time something heats; no events, no OnUpdate of its own
-- (R.Experience.Motion eases it).
--
--   local light = C.Illumination(frame, face, { module = "actionbars", weight = "forged", style = "forged" })
--   light:SetState("hover" [, seconds])    one of C.LIGHT_STATES; light:GetState()
--   light:Flash("ready")                    up to that state and back to the one set
--   light:SetLook(weight, style)            C.TRIM_WEIGHTS and C.HEAT_STYLES
--   light:Refresh()                         after the settings changed
--   C.TrimArt(kind, weight)                 the trim picture of that weight, or nil for the approved one

local R = TwichUI
R.DesignComponents = R.DesignComponents or {}
local C = R.DesignComponents

local ART = [[media\design-v1\Light\]]

C.TRIM_WEIGHTS = {
    slim = { name = "Slim (as 2.7)", level = 1, grow = 1 },
    forged = { name = "Forged", level = 2, grow = 1.5 },
    heavy = { name = "Heavy", level = 3, grow = 2 },
}
C.TRIM_WEIGHT_ORDER = { "slim", "forged", "heavy" }
function C.TrimArt(kind, weight)
    local w = C.TRIM_WEIGHTS[weight]
    if not w or w.level == 1 then return nil end
    return R.PATH .. ART .. "trim_" .. kind .. "_w" .. w.level .. ".tga"
end

-- core and spill scale the inner line and the glow; cool scales how slowly the metal lets its heat go.
C.HEAT_STYLES = {
    forged = { name = "Forged steel", core = 0.6, spill = 0.5, cool = 1 },
    ember = { name = "Deep ember", core = 0, spill = 0.3, cool = 1.8 },
    white = { name = "White hot", core = 1, spill = 1, cool = 0.8 },
}
C.HEAT_STYLE_ORDER = { "forged", "ember", "white" }

-- what metal looks like as it heats: barely, hot, hottest
local RAMPS = {
    red = { { 0.45, 0.03, 0.01 }, { 1, 0.15, 0.02 }, { 1, 0.72, 0.40 } },
    blue = { { 0.04, 0.10, 0.45 }, { 0.12, 0.52, 1 }, { 0.70, 0.92, 1 } },
    gold = { { 0.45, 0.22, 0.03 }, { 1, 0.66, 0.14 }, { 1, 0.94, 0.72 } },
    jade = { { 0.04, 0.25, 0.14 }, { 0.30, 0.78, 0.48 }, { 0.78, 1, 0.86 } },
}

-- temp = which ramp (nil keeps the one it has, so metal cools in its own color); heat 0..1.
C.LIGHT_STATES = {
    dormant = { heat = 0 },
    neutral = { temp = "red", heat = 0.16 },
    engaged = { temp = "red", heat = 0.34 },
    hover = { temp = "red", heat = 0.7 },
    focused = { temp = "blue", heat = 0.82 },
    selected = { temp = "blue", heat = 0.7 },
    pressed = { temp = "red", heat = 1 },
    ready = { temp = "gold", heat = 1 },
    success = { temp = "jade", heat = 0.7 },
    unavailable = { heat = 0 },
    warning = { temp = "red", heat = 0.85 },
    critical = { temp = "red", heat = 1 },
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

local function Ramp(temp, heat, channel)
    local ramp = RAMPS[temp] or RAMPS.red
    local a, b, t = ramp[1], ramp[2], heat / 0.7
    if heat > 0.7 then a, b, t = ramp[2], ramp[3], (heat - 0.7) / 0.3 end
    return a[channel] + (b[channel] - a[channel]) * t
end

local function Layer(frame, blend, sub)
    local t = frame:CreateTexture(nil, "OVERLAY", nil, sub)
    t:SetBlendMode(blend)
    return t
end

local function Art(self)
    local level = (C.TRIM_WEIGHTS[self.weight] or C.TRIM_WEIGHTS.forged).level
    self.body:SetTexture(R.PATH .. ART .. "heat_w" .. level .. ".tga")
    self.core:SetTexture(R.PATH .. ART .. "heat_core_w" .. level .. ".tga")
    local cut = 2 / 64
    self.body:SetTexCoord(cut, 1 - cut, cut, 1 - cut)
    self.core:SetTexCoord(cut, 1 - cut, cut, 1 - cut)
end

local function Draw(self)
    local heat = self.heat
    if not self.body then
        if heat <= 0 then return end
        made = made + 1
        self.body, self.core, self.spill = Layer(self.frame, "BLEND", 2), Layer(self.frame, "ADD", 3), Layer(self.frame, "ADD", 2)
        self.body:SetAllPoints(self.frame)
        self.core:SetAllPoints(self.frame)
        self.spill:SetAllPoints(self.face)
        self.spill:SetTexture(R.PATH .. ART .. "rim_glow.tga")
        local cut = 2 / 64
        self.spill:SetTexCoord(cut, 1 - cut, cut, 1 - cut)
        Art(self)
    end
    local scale = Strength(self)
    local lit = scale > 0 and heat > 0
    if self.lit ~= lit then
        self.lit = lit
        self.body:SetShown(lit)
        self.core:SetShown(lit)
        self.spill:SetShown(lit)
    end
    if not lit then return end
    -- while one temperature crosses into another, both ramps are read and mixed
    local p, from, to = self.mix, self.fromTemp, self.temp
    local r, g, b = Ramp(to, heat, 1), Ramp(to, heat, 2), Ramp(to, heat, 3)
    if p < 1 and from ~= to then
        r = r * p + Ramp(from, heat, 1) * (1 - p)
        g = g * p + Ramp(from, heat, 2) * (1 - p)
        b = b * p + Ramp(from, heat, 3) * (1 - p)
    end
    local style = C.HEAT_STYLES[self.style] or C.HEAT_STYLES.forged
    self.body:SetVertexColor(r, g, b)
    self.body:SetAlpha(math.min(1, heat * 1.5 * scale))
    self.core:SetVertexColor((r + 1) / 2, (g + 1) / 2, (b + 1) / 2)
    self.core:SetAlpha(math.min(1, math.max(0, (heat - 0.45) / 0.55) * style.core * scale))
    self.spill:SetVertexColor(r, g, b)
    self.spill:SetAlpha(math.min(1, heat * heat * style.spill * scale))
end

local function Ease(self, name, seconds, after)
    local state = C.LIGHT_STATES[name]
    local temp = state.temp or self.temp
    -- cold metal has no color to cross from
    self.fromTemp = self.heat > 0 and self.temp or temp
    self.temp, self.mix = temp, 0
    self.fromHeat, self.toHeat = self.heat, state.heat
    self.done = after
    R.Experience.Motion.Play(self, "light", { duration = seconds, ease = "out", rank = R.Experience.Motion.RANK.interaction,
        apply = self.apply, done = self.finished })
end

function Light:SetState(name, seconds)
    if not C.LIGHT_STATES[name] then return false end
    if self.state == name then return true end
    self.state = name
    if not seconds then
        -- metal heats quickly and lets the heat go slowly
        local ms = R.DesignTheme.Tokens.livingMs
        if C.LIGHT_STATES[name].heat >= self.heat then seconds = ms.heat / 1000
        else seconds = ms.cool / 1000 * (C.HEAT_STYLES[self.style] or C.HEAT_STYLES.forged).cool end
    end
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
function Light:SetLook(weight, style)
    weight, style = C.TRIM_WEIGHTS[weight] and weight or "forged", C.HEAT_STYLES[style] and style or "forged"
    if weight == self.weight and style == self.style then return end
    self.weight, self.style = weight, style
    if self.body then
        Art(self)
        Draw(self)
    end
end

function C.Illumination(frame, face, options)
    local light = setmetatable({ frame = frame, face = face or frame, module = options and options.module,
        preview = options and options.preview, weight = options and C.TRIM_WEIGHTS[options.weight] and options.weight or "forged",
        style = options and C.HEAT_STYLES[options.style] and options.style or "forged",
        state = "dormant", heat = 0, temp = "red", fromTemp = "red", mix = 1, fromHeat = 0, toHeat = 0 }, Light)
    light.apply = function(_, p)
        light.heat, light.mix = light.fromHeat + (light.toHeat - light.fromHeat) * p, p
        Draw(light)
    end
    light.finished = function(_, finished)
        local after = light.done
        light.done = nil
        if finished and after then after() end
    end
    -- what Motion asks before easing something out of sight
    function light.IsVisible() return frame:IsVisible() end
    return light
end
