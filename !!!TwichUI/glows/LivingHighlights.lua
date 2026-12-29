-- The arbiter owns the condition. The functional bevel follows the exact socket.
-- Optional radiance and accents share one decorative channel in the Living Forge.
local R = TwichUI
local X, C, S = R.Experience, R.DesignComponents, R.GlowStyles
local M, A, Metal = X.Motion, X.Assets, R.IlluminatedMetal
local H = {}
R.LivingHighlights = H

local RISE, FALL, PERIOD = .22, .18, 3.6

local function Part(o, field, id, layer)
    if not o[field] then
        local t, asset = o:CreateTexture(nil, "OVERLAY", nil, layer), A.Get(id)
        t:SetBlendMode(asset.blend)
        t:Hide()
        o[field] = t
    end
    if o[field .. "Art"] ~= id then
        o[field]:SetTexture(A.Path(A.Get(id)))
        o[field .. "Art"] = id
    end
    return o[field]
end

local function Alpha(t, value)
    if not t then return end
    t:SetAlpha(value)
    t:SetShown(value > 0)
end

local function Paint(o)
    local strength = o.highlightLevel * o.haloTarget
    if o.ribbonMotion then
        local power = o.highlightMoving and o.ribbonLive and 1 or 0
        if o.ribbonLeaving then power = o.highlightLevel / o.ribbonLeaving end
        o.ribbonMotion.Paint(o, power)
        Alpha(o.halo, math.min(1, strength))
        return
    end
    Alpha(o.halo, strength)
    local reflection = o.metalTravel and o.highlightMoving and o.reflectionLevel or 0
    Alpha(o.reflection, reflection * (o.reflectionStrength or 0))
    local shoulder = o.metalTravel and reflection * (o.reflection and .48 or .90) or .69
    Alpha(o.radiance, strength * shoulder)
    Alpha(o.emberLight, strength * (o.highlightMoving and o.accentAllowed and o.sparkLevel or 0))
end

local function Layout(o)
    local socket = o.highlightTrim
    local w, h = socket:GetWidth(), socket:GetHeight()
    if w <= 0 or h <= 0 then return end
    local halo = o.halo
    if halo then
        halo:ClearAllPoints()
        halo:SetPoint("CENTER", socket)
        halo:SetSize(w * o.haloSize, h * o.haloSize)
    end
    if o.ribbonMotion then o.ribbonMotion.Layout(o, w, h); return end
    if o.metalTravel then Metal.Layout(o, w, h); return end
    local spot = o.radiance
    if spot then
        -- One broad pool of reflected light at the upper shoulder. Its centre
        -- sits outside the socket so the falloff leaves the spell face legible.
        spot:ClearAllPoints()
        spot:SetPoint("BOTTOM", socket, "TOP", -w * .20, -h * .11)
        spot:SetSize(w * .70, h * .44)
    end
    local spark = o.emberLight
    if spark then
        spark:ClearAllPoints()
        spark:SetPoint("CENTER", socket, "TOP", -w * .24, h * .03)
        spark:SetSize(w * .39, h * .39)
    end
end

local function Quiet(o)
    M.Cancel(o, "highlight")
    if o.ribbonMotion then o.ribbonMotion.Paint(o, 0) end
    o.ribbonLive, o.ribbonLeaving = nil, nil
    o.highlightMoving, o.highlightFaded = nil, nil
    o.highlightLevel, o.sparkLevel, o.reflectionLevel = 0, 0, 0
    Alpha(o.reflection, 0)
    Alpha(o.halo, 0)
    Alpha(o.radiance, 0)
    Alpha(o.emberLight, 0)
end

function H.Clear(o)
    if not o.highlight then return end
    Quiet(o)
    o.ribbonMotion = nil
    if o.marker then o.marker:Hide() end
    o.highlight:Highlight()
    o.highlightActive, o.haloTarget, o.highlightLeaving, o.metalTurn = nil, nil, nil, nil
end

function H.Visible(o)
    if not o:IsVisible() then return false end
    local alpha = o:GetEffectiveAlpha()
    return not (issecretvalue and issecretvalue(alpha)) and alpha > 0
end

local function Level(o, value)
    o.highlightLevel = value
    Paint(o)
end

local function Cycle(o, phase)
    if o.ribbonMotion then
        o.ribbonLive = true
        Level(o, o.ribbonMotion.Sustain(o, phase))
        return
    end
    if o.metalTravel then Level(o, Metal.Sustain(o, phase)); return end
    -- Keep a readable resting glow. Add one glint per slow decorative cycle.
    local breath = .5 - .5 * math.cos(phase * math.pi * 2)
    o.highlightLevel = 1 - .22 * breath
    local spark = math.max(0, 1 - math.abs(phase - .70) / .052)
    o.sparkLevel = spark * .52
    Paint(o)
end

local function Sustain(o)
    o.sparkLevel, o.reflectionLevel = 0, 0
    o.ribbonLive = nil
    Level(o, o.ribbonMotion and .57 or 1)
    if o.highlightMoving and H.Visible(o) then
        local duration = o.metalTravel and Metal.Cycle or PERIOD
        duration = o.ribbonMotion and o.ribbonMotion.Cycle or duration / o.highlightSpeed
        M.Play(o, "highlight", { duration = duration, ease = "linear", loop = true, moves = true,
            rank = M.RANK.decorative, apply = Cycle })
        if o.ribbonMotion then M.Rate(o, "highlight", o.highlightSpeed) end
    end
end

local function Kindle(o, value)
    if o.ribbonMotion then
        o.ribbonLive = true
        Level(o, o.ribbonMotion.Kindle(o, value))
        return
    end
    if o.metalTravel then Level(o, Metal.Kindle(o, value)); return end
    o.sparkLevel = math.sin(math.pi * value) * .88
    Level(o, .48 + value * .52)
end

local function AfterKindle(o, finished)
    if finished then Sustain(o) end
end

function H.Resume(o, settled)
    if not o.highlightActive then return end
    M.Cancel(o, "highlight")
    o.highlightFaded = not H.Visible(o) or nil
    if o.highlightFaded then return end
    Layout(o)
    o.highlightMoving = o.animateHalo and (o.haloTarget > 0 or o.metalTravel or o.ribbonMotion) or nil
    o.sparkLevel = 0
    if o.highlightMoving and not (settled or o.highlightSustain) then
        local arrival = o.ribbonMotion and o.ribbonMotion.Arrival or o.metalTravel and Metal.Arrival
        local played = M.Play(o, "highlight", { duration = arrival or RISE,
            ease = arrival and "linear" or nil, moves = o.ribbonMotion ~= nil,
            budgeted = o.ribbonMotion ~= nil, rank = M.RANK.decorative, apply = Kindle, done = AfterKindle })
        if o.ribbonMotion then
            if played then M.Rate(o, "highlight", o.highlightSpeed)
            else o.ribbonLive = nil; Level(o, .57) end
        end
    else
        Sustain(o)
    end
end

function H.Hidden(o)
    if o.highlight then Quiet(o) end
end

function H.FadeChanged(o)
    if not H.Visible(o) then
        H.Hidden(o)
        o.highlightFaded = true
    elseif o.highlightFaded then
        H.Resume(o, true)
    end
end

function H.Set(o, button, style, recipe, sample, pixel, keep)
    local trim = button.twichSocket or button
    local kind, weight, variant = button.twichSocketKind, button.twichSocketWeight, button.twichSocketVariant
    if kind == "none" then return false end
    if not variant then
        if not sample or button.twichSocket then return false end
        kind, weight, variant = "iron", "medium", "spellcraft-r3"
    end
    local view = X.Resolve("actionbars")
    if view.illumination <= 0 then return false end
    if not o.highlight then o.highlight = C.Illumination(o, button.icon, { trim = trim }) end
    o.highlight:SetLook(kind, weight, variant)
    local tone, color, school = S.Material(recipe)
    local r, g, b
    if style.tint or not color then r, g, b = R.BarGlowDraw.Rgb(style.tint or style.color)
    else r, g, b = unpack(color) end
    local opacity = (style.opacity or 100) / 100
    local strength = math.min(1, math.max(.65, view.illumination) * (view.preset == "competitive" and .95 or 1)) * opacity
    local tint = style.tint or not recipe.tone
    local metal = recipe[1] == S.QUIET or recipe.ribbon ~= nil
    o.highlight:Highlight(tone, tint and (r + 1) / 2 or 1, tint and (g + 1) / 2 or 1,
        tint and (b + 1) / 2 or 1, strength, not not tint, r, g, b, (metal and .38 or .92) * strength)

    local animate = view.decorative and not view.reduced and not style.reduced and style.motion ~= "still"
    local accent = animate and style.motion == "moving"
    local ribbon = accent and recipe.ribbon or nil
    local halo = view.decorative and math.min(1, (ribbon and .92 or metal and .60 or .76)
        * (style.halo or 100) / 100 * strength) or 0
    local speed = (style.speed or 100) / 100
    local travel = recipe[1] == S.QUIET and accent
    local changed = o.animateHalo ~= animate or o.highlightSustain ~= style.sustain or not ribbon and o.highlightSpeed ~= speed
        or o.metalTravel ~= travel or o.ribbonMotion ~= ribbon
        or not (travel or ribbon) and ((o.haloTarget or 0) > 0) ~= (halo > 0)
    if o.ribbonMotion and not ribbon then o.ribbonMotion.Paint(o, 0) end
    o.metalTravel, o.ribbonMotion = travel, ribbon
    if travel then Metal.Configure(o, tone, r, g, b, strength) end
    if ribbon then ribbon.Configure(o, r, g, b, strength, (style.trail or 100) / 100) end
    o.highlightActive, o.highlightTrim = true, trim
    o.haloSize = 1.28 * math.min(1.08, math.max(.94, (style.size or 100) / 100))
    o.animateHalo, o.highlightSpeed, o.highlightSustain, o.haloTarget = animate, speed, style.sustain, halo

    if halo > 0 then
        Part(o, "halo", "spellcraft.highlights.rim", -2):SetVertexColor(r, g, b)
        if not ribbon then
            Part(o, "radiance", "spellcraft.effects.corner_bloom", -1):SetVertexColor(r, g, b)
            if accent then
                Part(o, "emberLight", S.Accent(school), 1):SetVertexColor((1 + r) / 2, (1 + g) / 2, (1 + b) / 2)
            end
        end
    end
    if ribbon then
        Alpha(o.radiance, 0)
        Alpha(o.emberLight, 0)
    end
    o.accentAllowed = accent
    local corner = button.twichSignalCorner and trim:GetWidth() >= 25 * pixel
    if corner and recipe.marker then
        local marker = Part(o, "marker", "spellcraft.highlights.signal", 2)
        marker:SetSize(8 * pixel, 8 * pixel)
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", trim, "TOPRIGHT", -3 * pixel, -3 * pixel)
        marker:SetVertexColor(r, g, b)
        Alpha(marker, .98 * strength)
    end
    if o:IsVisible() then
        if keep and not changed then
            if ribbon then M.Rate(o, "highlight", speed) end
            Layout(o)
            Paint(o)
        else
            H.Resume(o, keep)
        end
    end
    return true
end

function H.Resize(o)
    if o.highlightActive then Layout(o) end
end

function H.End(o, finish, immediate)
    local motion = o.highlightMoving and not X.Reduced() and H.Visible(o)
        and (not o.ribbonMotion or o.ribbonLive)
    local from = o.highlightLevel
    M.Cancel(o, "highlight")
    o.highlightActive, o.highlightMoving, o.sparkLevel, o.reflectionLevel = nil, nil, 0, 0
    Alpha(o.reflection, 0)
    o.highlight:Highlight()
    if o.marker then o.marker:Hide() end
    if immediate or not motion or from <= 0 then finish(o) return end
    if o.ribbonMotion and o.ribbonLive then o.ribbonLeaving = from end
    o.highlightLeaving = true
    local played = M.Play(o, "highlight", { from = from, to = 0, duration = FALL, ease = "out",
        budgeted = o.ribbonMotion ~= nil, rank = M.RANK.decorative,
        apply = Level, done = function(owner, finished) if finished then finish(owner) end end })
    if not played then finish(o) end
end
