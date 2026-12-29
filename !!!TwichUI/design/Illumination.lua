-- Design Studio element (2.8): a button's own trim changing color so that the metal seems to glow. The same art in
-- other colors (media/design-v1/Light, tools/make_living_forge_art.py) is crossfaded in exactly over the trim: same
-- shape, thickness and grain, nothing around it or on the icon. Aged bronze warming to champagne is the owner's
-- choice. Textures only, made the first time something lights; no events, no OnUpdate of its own
-- (R.Experience.Motion eases it).
--
--   local light = C.Illumination(frame, face, { module = "actionbars", trim = texture, kind = "iron" })
--   light:SetState("hover" [, seconds])    one of C.LIGHT_STATES; light:GetState()
--   light:Flash("ready")                    up to that state and back to the one set
--   light:Snap("dormant")                   there at once, ending any ease or flash
--   light:Kindle(alpha)                     the warm trim at this opacity, under the states; nil hides it. The value
--                                           is only handed to the texture, so it may be one the game keeps hidden
--   light:SetLook(kind, weight, variant)    the material and weight, with an optional explicit art variant
--   C.TrimArt(kind, weight, variant, tone)  the trim texture, or nil for the approved slim one
--   light:Refresh()                         after the settings changed
--
-- trim is the texture to follow (default frame.twichSocket, else the frame).

local R = TwichUI
R.DesignComponents = R.DesignComponents or {}
local C = R.DesignComponents

local ART = [[media\design-v1\Light\]]
C.TRIM_CLEAR = 2 / 64   -- the trims' own clear margin, cut off as on the button

C.TRIM_KINDS = { iron = true, brass = true, minimal = true }
C.TRIM_VARIANTS = { spellcraft = "Light/Spellcraft/", ["spellcraft-refined"] = "Light/Spellcraft/Refined/",
    ["spellcraft-r3"] = "Light/Spellcraft/R3/" }
-- How broad the trim's metal is: the same art with its band stretched. grow is how much of a button it then takes.
C.TRIM_WEIGHTS = { slim = { name = "Slim", grow = 1, suffix = "" },
    medium = { name = "Medium", grow = 1.35, r3Grow = 1.215, suffix = "_m" },
    broad = { name = "Broad", grow = 1.7, r3Grow = 1.445, suffix = "_b" } }
C.TRIM_WEIGHT_ORDER = { "slim", "medium", "broad" }
function C.TrimArt(kind, weight, variant, tone)
    local w = C.TRIM_WEIGHTS[weight]
    local directory = C.TRIM_VARIANTS[variant]
    if directory and C.TRIM_KINDS[kind] then
        return R.DesignTheme.Asset(directory .. kind .. "_" .. (w and weight or "slim") .. "_" .. (tone or "neutral"))
    end
    if not w or w.suffix == "" then return nil end
    return R.PATH .. ART .. "trim_" .. kind .. w.suffix .. ".tga"
end
-- tone = which recolored trim (nil: the metal as it is); mix = how far it has crossed over at full illumination.
C.LIGHT_STATES = {
    dormant = { mix = 0 },
    neutral = { tone = "warm", mix = 0.2 },
    engaged = { tone = "warm", mix = 0.45 },
    hover = { tone = "warm", mix = 0.85 },
    focused = { tone = "forged", mix = 1 },
    selected = { tone = "forged", mix = 0.9 },
    pressed = { tone = "bright", mix = 0.9 },
    ready = { tone = "bright", mix = 1 },
    success = { tone = "jade", mix = 0.9 },
    unavailable = { mix = 0 },
    warning = { tone = "ember", mix = 0.85 },
    critical = { tone = "ember", mix = 1 },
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

local function Path(self, tone)
    if C.TRIM_VARIANTS[self.variant] then return C.TrimArt(self.kind, self.weight, self.variant, tone) end
    return R.PATH .. ART .. "glow_" .. self.kind .. "_" .. tone .. C.TRIM_WEIGHTS[self.weight].suffix .. ".tga"
end

local function Layer(self, sub)
    local t = self.frame:CreateTexture(nil, "OVERLAY", nil, sub)
    t:SetAllPoints(self.trim)
    local clear = C.TRIM_CLEAR
    t:SetTexCoord(clear, 1 - clear, clear, 1 - clear)
    t:Hide()
    return t
end

local function Texture(t, self, tone)
    if t.tone ~= tone or t.kind ~= self.kind or t.weight ~= self.weight or t.variant ~= self.variant then
        t.tone, t.kind, t.weight, t.variant = tone, self.kind, self.weight, self.variant
        t.trimPath = Path(self, tone)
        t:SetTexture(t.trimPath)
    end
    return t.trimPath
end

local function Show(t, self, tone, mix, scale)
    local alpha = tone and math.min(1, mix * scale) or 0
    if alpha <= 0 or not Texture(t, self, tone) then t:Hide() return end
    t:SetAlpha(alpha)
    t:Show()
end

local function Draw(self)
    if not self.over then
        if not C.TRIM_KINDS[self.kind] or (self.mix <= 0 and self.pastMix <= 0) then return end
        made = made + 1
        self.under, self.over = Layer(self, 2), Layer(self, 3)
    end
    if not C.TRIM_KINDS[self.kind] then
        self.under:Hide()
        self.over:Hide()
        return
    end
    local scale = Strength(self)
    Show(self.under, self, self.past, self.pastMix, scale)
    Show(self.over, self, self.tone, self.mix, scale)
end

-- Two layers: the color being left fades out under the one arriving, so blue crosses to bronze without a jump.
local function Ease(self, name, seconds, after)
    local state = C.LIGHT_STATES[name]
    local tone = state.tone or self.tone
    if tone ~= self.tone then
        self.past, self.pastFrom = self.tone, self.mix
        self.tone, self.mix = tone, 0
    else
        self.pastFrom = self.pastMix
    end
    self.from, self.to = self.mix, state.mix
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
-- Straight to a state, ending whatever was easing: for a button that goes away halfway through a press or a fade, which
-- would otherwise come back still half lit, as SetState does nothing for the state it already has.
function Light:Snap(name)
    local state = C.LIGHT_STATES[name]
    if not state then return false end
    R.Experience.Motion.Cancel(self, "light")
    self.state, self.done = name, nil
    self.tone, self.mix = state.tone or self.tone, state.mix
    self.past, self.pastMix = nil, 0
    Draw(self)
    return true
end

-- Reduced flashing lowers how far it goes, and takes it away entirely at 0.
function Light:Flash(name)
    local _, flash = Strength(self)
    if flash <= 0 or not C.LIGHT_STATES[name] then return false end
    local tokens = R.DesignTheme.Tokens.livingMs
    Ease(self, name, tokens.press / 1000, function() Ease(self, self.state, tokens.ready / 1000) end)
    return true
end
function Light:Refresh() Draw(self) end
function Light:SetLook(kind, weight, variant)
    weight = C.TRIM_WEIGHTS[weight] and weight or self.weight
    if kind == self.kind and weight == self.weight and variant == self.variant then return end
    self.kind, self.weight, self.variant = kind, weight, variant
    if self.over then Draw(self) end
    if self.kindled and self.kindled:IsShown() then
        if not C.TRIM_KINDS[kind] or not Texture(self.kindled, self, "warm") then self.kindled:Hide() end
    end
end

-- Its own layer, below the states' two. Never read the value back or decide anything from it.
function Light:Kindle(alpha)
    local layer = self.kindled
    if type(alpha) == "nil" or not C.TRIM_KINDS[self.kind] then
        if layer then layer:Hide() end
        return
    end
    if not layer then
        layer = Layer(self, 1)
        self.kindled = layer
    end
    Texture(layer, self, "warm")
    layer:SetAlpha(alpha)
    layer:Show()
end

-- Sustained functional light uses the same layered material and trim geometry
-- as hover and cooldown illumination. Its intensity belongs to the caller.
function Light:Highlight(tone, r, g, b, alpha, tint, hotR, hotG, hotB, hotAlpha)
    if not tone then
        if self.highlight then self.highlight:Hide() end
        if self.specular then self.specular:Hide() end
        return
    end
    local layer = self.highlight or Layer(self, 4)
    self.highlight = layer
    Texture(layer, self, tone)
    layer:SetDesaturated(tint)
    layer:SetVertexColor(r, g, b)
    layer:SetAlpha(alpha)
    layer:Show()
    local specular = self.specular
    if not specular then
        specular = Layer(self, 5)
        specular:SetBlendMode("ADD")
        specular:SetDesaturated(true)
        self.specular = specular
    end
    Texture(specular, self, tone)
    specular:SetVertexColor(hotR, hotG, hotB)
    specular:SetAlpha(hotAlpha)
    specular:Show()
end

-- The mask is moved over a second reading of the authored bevel. Its alpha
-- gates the reflection without filling any part of the spell face.
function Light:Reflection(tone, file, r, g, b)
    local spot, mask = self.reflection, self.reflectionMask
    if spot == false then return end
    if not spot then
        if not self.frame.CreateMaskTexture then self.reflection = false; return end
        spot = Layer(self, 6)
        if not spot.AddMaskTexture then self.reflection = false; return end
        mask = self.frame:CreateMaskTexture()
        if not mask then self.reflection = false; return end
        if mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") == false then
            self.reflection = false
            return
        end
        spot:SetBlendMode("ADD")
        spot:SetDesaturated(true)
        spot:AddMaskTexture(mask)
        self.reflection, self.reflectionMask = spot, mask
    end
    Texture(spot, self, tone)
    spot:SetVertexColor(r, g, b)
    return spot, mask
end

function C.Illumination(frame, face, options)
    local light = setmetatable({ frame = frame, face = face or frame, module = options and options.module,
        preview = options and options.preview, trim = options and options.trim or frame.twichSocket or frame,
        kind = options and options.kind or "iron", variant = options and options.variant,
        weight = options and options.weight or "slim", state = "dormant", mix = 0, pastMix = 0, pastFrom = 0, from = 0, to = 0 },
        Light)
    light.apply = function(_, p)
        light.mix = light.from + (light.to - light.from) * p
        light.pastMix = light.pastFrom * (1 - p)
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
