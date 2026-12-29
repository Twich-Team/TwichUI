-- Illuminated Metal. Both sheets follow the same phase on Living Highlights' shared motion track.
local R = TwichUI
local A, S = R.Experience.Assets, R.GlowStyles
local Ribbon = { Arrival = .63, Cycle = 3.12 }
local core = A.Get("spellcraft.highlights.metal_ribbon")
local wake = A.Get("spellcraft.highlights.metal_wake")
local sheet = core.sheet
local coords = {}
local floor, sin, cos, pi = math.floor, math.sin, math.cos, math.pi

for i = 0, sheet.frames - 1 do
    coords[i] = { A.Coords(sheet, i) }
end
S.ByID[S.METAL].ribbon = Ribbon

local function Layer(o, art, sublevel)
    local t = o:CreateTexture(nil, "OVERLAY", nil, sublevel)
    t:SetTexture(A.Path(art))
    t:SetBlendMode(art.blend)
    t:Hide()
    return t
end

local function Tint(light)
    local r, g, b = light.r, light.g, light.b
    for i = 1, 2 do
        light[i]:SetVertexColor(.72 + .28 * r, .55 + .45 * g, .47 + .53 * b)
        light[i + 2]:SetVertexColor(r, .84 * g, .77 * b)
    end
end

function Ribbon.Configure(o, r, g, b, strength, trail)
    local light = o.ribbonLight or {}
    o.ribbonLight = light
    light.r, light.g, light.b = r, g, b
    light.strength, light.trail = strength, trail
    if light[1] then Tint(light) end
end

function Ribbon.Layout(o, w, h)
    local light = o.ribbonLight
    light.width, light.height = w, h
    for _, texture in ipairs(light) do
        texture:SetPoint("CENTER", o.highlightTrim)
        texture:SetSize(w * 1.42, h * 1.42)
    end
end

local function Show(light, i, alpha)
    local t = light[i]
    t:SetAlpha(alpha)
    local shown = alpha > 0
    if shown ~= t:IsShown() then t:SetShown(shown) end
end

function Ribbon.Paint(o, power)
    local light = o.ribbonLight
    if not light[1] then
        if power <= 0 then return end
        for i = 1, 2 do
            light[i] = Layer(o, core, 6)
            light[i + 2] = Layer(o, wake, -1)
        end
        Tint(light)
        local trim = o.highlightTrim
        Ribbon.Layout(o, light.width or trim:GetWidth(), light.height or trim:GetHeight())
    end
    local at = (light.turn or 0) % 1 * sheet.frames
    local frame = floor(at)
    local blend = at - frame
    if power > 0 and frame ~= light.frame then
        local left, right = coords[frame], coords[(frame + 1) % sheet.frames]
        light[1]:SetTexCoord(unpack(left))
        light[2]:SetTexCoord(unpack(right))
        light[3]:SetTexCoord(unpack(left))
        light[4]:SetTexCoord(unpack(right))
        light.frame = frame
    end
    local intensity = power * light.strength
    local hot = intensity * (light.gain or 0)
    local soft = math.min(1, intensity * light.trail * (light.wake or 0))
    Show(light, 1, hot * (1 - blend))
    Show(light, 2, hot * blend)
    Show(light, 3, soft * (1 - blend))
    Show(light, 4, soft * blend)
end

local arrivalStart, arrivalEnd = -.08, .79
local arrivalSpan = arrivalEnd - arrivalStart
-- Match the speed of the sustained ribbon at the end of the arrival.
local endSlope = 2 * Ribbon.Arrival / (Ribbon.Cycle * arrivalSpan)
function Ribbon.Kindle(o, phase)
    local light, flash = o.ribbonLight, sin(pi * phase)
    light.turn = arrivalStart + arrivalSpan * phase * (1 + (1 - endSlope) * (1 - phase))
    light.gain = .46 + .37 * phase + .29 * flash
    light.wake = .60 + .37 * phase + .24 * flash
    return .40 + .17 * phase + .31 * flash
end

function Ribbon.Sustain(o, phase)
    local light, cycle = o.ribbonLight, phase * 2 * pi
    light.turn = arrivalEnd + 2 * phase
    light.gain = .83 + .052 * sin(3 * cycle) + .031 * sin(5 * cycle) - .033 * (.5 - .5 * cos(2 * cycle))
    light.wake = .97 + .09 * sin(cycle) + .065 * sin(4 * cycle)
    return .57 + .086 * sin(2 * cycle)
end
