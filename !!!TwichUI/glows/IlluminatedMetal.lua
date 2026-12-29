-- The moving reflection on Illuminated Metal. Distance follows the bevel,
-- including the turns at its corners. The Living Forge provides the clock.
local R = TwichUI
local Metal = { Arrival = .49, Cycle = 7.05 }
R.IlluminatedMetal = Metal

local sin, cos, pi = math.sin, math.cos, math.pi
local turnAngle, twoPi = pi / 2, 2 * pi
local arrivalEnd = .62

function Metal.Configure(o, tone, r, g, b, strength)
    local assets = R.Experience.Assets
    local mask = assets.Path(assets.Get("spellcraft.highlights.metal_reflection"))
    -- A pale reflection over warmer metal gives the glint room to read.
    o.reflection, o.reflectionMask = o.highlight:Reflection(tone, mask, .68 + .32 * r, .57 + .43 * g, .53 + .47 * b)
    o.reflectionStrength = strength
end

-- Two identical half-turns. Within a half-turn there is a horizontal run,
-- an arc, a vertical run, and another arc. The joins have matching tangents.
local function Point(o, turn)
    local width, height = o.metalWidth, o.metalHeight
    local radius, arc = o.metalRadius, o.metalArc
    local xRun, yRun = width - radius, height - radius
    local span = 2 * (xRun + yRun + arc)
    local distance = turn % 1 * 2 * span
    local sign = 1
    if distance >= span then distance, sign = distance - span, -1 end
    local x, y, nx, ny, angle
    if distance <= 2 * xRun then
        x, y, nx, ny, angle = distance - xRun, height, 0, 1, 0
    else
        distance = distance - 2 * xRun
        if distance <= arc then
            local phase = distance / radius
            nx, ny = sin(phase), cos(phase)
            x, y, angle = xRun + radius * nx, yRun + radius * ny, -phase
        elseif distance <= arc + 2 * yRun then
            x, y, nx, ny, angle = width, yRun - (distance - arc), 1, 0, -turnAngle
        else
            local phase = (distance - arc - 2 * yRun) / radius
            nx, ny = cos(phase), -sin(phase)
            x, y, angle = xRun + radius * nx, -yRun + radius * ny, -turnAngle - phase
        end
    end
    return x * sign, y * sign, nx * sign, ny * sign, angle + (sign < 0 and pi or 0)
end

local function Place(o, step)
    o.metalTurn = step
    if not o.metalWidth then return end
    local x, y, nx, ny, angle = Point(o, step)
    local trim, mask = o.highlightTrim, o.reflectionMask
    if mask then
        mask:SetPoint("CENTER", trim, "CENTER", x, y)
        if mask.SetRotation then mask:SetRotation(angle) end
    end
    if o.radiance then
        local spill = o.metalRadius * .87
        o.radiance:SetPoint("CENTER", trim, "CENTER", x + nx * spill, y + ny * spill)
    end
    if o.emberLight then
        local spill = o.metalRadius * .43
        o.emberLight:SetPoint("CENTER", trim, "CENTER", x + nx * spill, y + ny * spill)
    end
end

function Metal.Layout(o, width, height)
    local side = math.min(width, height)
    local inset = side * .032
    o.metalWidth, o.metalHeight = width / 2 - inset, height / 2 - inset
    o.metalRadius = side * .10
    o.metalArc = o.metalRadius * turnAngle
    if o.reflectionMask then o.reflectionMask:SetSize(side * .74, side * .74) end
    if o.radiance then
        o.radiance:ClearAllPoints()
        o.radiance:SetSize(side * .44, side * .44)
    end
    if o.emberLight then
        o.emberLight:ClearAllPoints()
        o.emberLight:SetSize(side * .30, side * .30)
    end
    Place(o, o.metalTurn or arrivalEnd)
end

function Metal.Sustain(o, phase)
    local rounds = phase * 3
    local lap, phrase = rounds * twoPi, phase * twoPi
    -- Soften the speed through the bright bends. The three laps have
    -- different peaks, but the loop joins at the same speed and brightness.
    Place(o, arrivalEnd + rounds + .034 * sin(lap) + .026 * sin(phrase))
    local gain = .77 + .13 * sin(phrase + lap) + .08 * sin(lap * 2)
    o.reflectionLevel = gain
    o.sparkLevel = .28 * math.max(0, (gain - .91) / .07)
    return .88 - .12 * (.5 - .5 * cos(phrase * 2))
end

function Metal.Kindle(o, phase)
    local flare = sin(phase * pi)
    Place(o, arrivalEnd * phase * (1.69 - .69 * phase))
    o.reflectionLevel = math.min(1, .48 + .29 * phase + .46 * flare)
    o.sparkLevel = .92 * flare
    return (.62 + .26 * phase) + .18 * flare
end
