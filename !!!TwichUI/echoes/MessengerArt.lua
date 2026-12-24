-- Divine Messenger: authored additive art on a native aura button. The owning
-- AuraContainer alone decides whether that button has an aura. No visibility,
-- animation progress or aura data is read here. Live groups are only played by
-- Blizzard; ordinary, explicitly synthetic previews may play their own groups.
local R = TwichUI
local A = {}
R.EchoesMessengerArt = A

local PATH = "media\\echoes\\messenger\\"
local FILES = { core = "MessengerCore", halo = "MessengerHalo", wisps = "MessengerWisps",
    dust = "MessengerDust", arrival = "MessengerArrival" }
local RATIOS = { core = 1, halo = 1.5, wisps = 34 / 24, dust = 33 / 24, arrival = 1.5 }
local built = 0

local function Combat() return InCombatLockdown and InCombatLockdown() end
local function Finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function Number(v, fallback, low, high)
    if not Finite(v) then return fallback end
    return math.max(low, math.min(high, v))
end
local function Plain(v) return not issecretvalue or not issecretvalue(v) end

function A.Path(layer, pixels)
    local stem = FILES[layer]
    if not stem then return end
    return R.PATH .. PATH .. stem .. ((pixels or 0) > 128 and "_256" or "_128")
end

-- Reuse Dawnweaver's scale calculation when available. The fallback reads only
-- layout quantities, never an aura-owned visibility/alpha/animation value.
function A.Ppu(frame)
    if R.EchoesDawn and R.EchoesDawn.Ppu then return R.EchoesDawn.Ppu(frame) end
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    return Plain(scale) and Finite(scale) and scale > 0 and scale or 1
end

local function Error(renderer, label, err)
    if renderer.failed[label] then return end
    renderer.failed[label] = true
    renderer.errors[#renderer.errors + 1] = label .. ": " .. tostring(err)
end
local function Guard(renderer, label, fn)
    local ok, result = pcall(fn)
    if not ok then Error(renderer, label, result) end
    return ok, result
end

local function Alpha(group, from, to, duration, order)
    local a = group:CreateAnimation("Alpha")
    a:SetFromAlpha(from); a:SetToAlpha(to)
    a:SetDuration(duration); a:SetOrder(order or 1); a:SetSmoothing("IN_OUT")
    return a
end

local function Ambient(renderer, key, target, make)
    Guard(renderer, key .. " animation", function()
        local group = target:CreateAnimationGroup()
        local record = { key = key, group = group, target = target }
        make(group, record)
        renderer.ambient[#renderer.ambient + 1] = record
    end)
end

local function Animations(renderer)
    local phase = renderer.phase
    Ambient(renderer, "hover", renderer.art, function(g)
        g:SetLooping("BOUNCE")
        local a = g:CreateAnimation("Translation")
        a:SetOffset(0, 0.8); a:SetDuration(3.7 + phase * 0.11); a:SetSmoothing("IN_OUT")
    end)
    Ambient(renderer, "halo", renderer.layers.halo, function(g, record)
        g:SetLooping("BOUNCE")
        record.alpha = Alpha(g, 0.12, 0.24, 2.15 + phase * 0.09)
    end)
    Ambient(renderer, "wisps", renderer.layers.wisps, function(g)
        g:SetLooping("REPEAT")
        local a = g:CreateAnimation("Rotation")
        a:SetDegrees(360); a:SetDuration(14.7 + phase * 0.4)
    end)
    Ambient(renderer, "dust", renderer.layers.dust, function(g, record)
        g:SetLooping("BOUNCE")
        record.alpha = Alpha(g, 0.07, 0.18, 2.95 + phase * 0.13)
    end)
    Guard(renderer, "arrival animation", function()
        local g = renderer.layers.arrival:CreateAnimationGroup()
        local record = { group = g, target = renderer.layers.arrival }
        record.up = Alpha(g, 0, 0.65, 0.18, 1)
        record.down = Alpha(g, 0.65, 0, 0.35, 2)
        for i, limits in ipairs({ { 0.9, 1.08, 0.18 }, { 1.08, 1, 0.35 } }) do
            local a = g:CreateAnimation("Scale")
            a:SetScaleFrom(limits[1], limits[1]); a:SetScaleTo(limits[2], limits[2])
            a:SetDuration(limits[3]); a:SetOrder(i); a:SetSmoothing("IN_OUT")
        end
        renderer.arrival = record
    end)
end

-- Registration stamps belong to our renderer, never to the restricted button.
-- No IsPlaying/IsShown/alpha reads, handlers, or animation callbacks are used.
local function Bind(renderer, record, kind, on)
    if (record.bound == true) == on then return true end
    if renderer.preview then
        local ok = Guard(renderer, record.key or "arrival", function()
            if on and kind == "Shown" then record.group:Play() else record.group:Stop() end
        end)
        if ok then record.bound = on end
        return ok
    end
    local method = renderer.button[(on and "AddAura" or "RemoveAura") .. kind .. "Animation"]
    if type(method) ~= "function" then return not on end
    local ok = Guard(renderer, (record.key or "arrival") .. " registration", function()
        method(renderer.button, record.group)
        if not on then record.group:Stop() end
    end)
    if ok then record.bound = on end
    return ok
end

function A.Layout(renderer, size)
    if Combat() then return false, "combat" end
    size = Number(size, 28, 12, 64)
    local ppu = A.Ppu(renderer.button)
    renderer.size = math.floor(size * ppu + 0.5) / ppu
    renderer.button:SetSize(renderer.size, renderer.size)
    renderer.art:SetAllPoints(renderer.button)
    for key, tex in pairs(renderer.layers) do
        local pixels = math.floor(size * RATIOS[key] * ppu + 0.5)
        local extent = pixels / ppu
        tex:SetSize(extent, extent)
        tex:ClearAllPoints(); tex:SetPoint("CENTER", renderer.art, "CENTER", 0, 0)
        tex:SetTexture(A.Path(key, pixels))
    end
    return true
end

function A.Apply(renderer, config)
    if Combat() then return false, "combat" end
    config = config or {}
    local strength = Number(config.messengerIntensity, 65, 0, 100) / 100
    local reduced = config.messengerReducedMotion == true
    local ambient = config.messengerAmbient ~= false and not reduced and strength > 0
    local arrival = config.messengerArrival ~= false and not reduced and strength > 0
    A.Layout(renderer, config.messengerSize)
    renderer.layers.core:SetAlpha(0.95) -- glow strength never removes the accurate core
    renderer.layers.halo:SetAlpha((reduced and 0.10 or 0.18) * strength)
    renderer.layers.wisps:SetAlpha(0)
    renderer.layers.dust:SetAlpha(0)
    renderer.layers.arrival:SetAlpha(0)
    local shown = false
    for _, record in ipairs(renderer.ambient) do
        if record.alpha then
            local low, high = record.key == "halo" and 0.12 or 0.07, record.key == "halo" and 0.24 or 0.18
            Guard(renderer, record.key .. " intensity", function()
                record.alpha:SetFromAlpha(low * strength); record.alpha:SetToAlpha(high * strength)
            end)
        end
        local ok = Bind(renderer, record, "Shown", ambient)
        if ambient and ok then
            shown = true
            if record.key == "wisps" then renderer.layers.wisps:SetAlpha(0.32 * strength)
            elseif record.key == "dust" then renderer.layers.dust:SetAlpha(0.12 * strength) end
        end
    end
    local assigned = false
    if renderer.arrival then
        local record = renderer.arrival
        Guard(renderer, "arrival intensity", function()
            record.up:SetToAlpha(0.65 * strength); record.down:SetFromAlpha(0.65 * strength)
        end)
        assigned = arrival and Bind(renderer, record, "Assigned", true) or false
        if not arrival then Bind(renderer, record, "Assigned", false) end
    end
    renderer.capabilities.ambient, renderer.capabilities.arrival = shown, assigned
    renderer.reducedMotion = reduced
    return true
end

function A.Build(button, options)
    if Combat() then return nil, "combat" end
    options = options or {}
    built = built + 1
    local renderer = { button = button, preview = options.preview == true, layers = {}, ambient = {},
        errors = {}, failed = {}, capabilities = {}, phase = (built - 1) % 7 }
    button:EnableMouse(false)
    local art = CreateFrame("Frame", nil, button)
    renderer.art = art
    art:EnableMouse(false)
    if art.SetClipsChildren then art:SetClipsChildren(false) end
    for _, key in ipairs({ "halo", "wisps", "dust", "core", "arrival" }) do
        local tex = art:CreateTexture(nil, key == "arrival" and "OVERLAY" or "ARTWORK")
        tex:SetBlendMode("ADD"); tex:SetTexCoord(0, 1, 0, 1)
        renderer.layers[key] = tex
    end
    if renderer.preview or (type(button.AddAuraShownAnimation) == "function" and type(button.RemoveAuraShownAnimation) == "function") then
        Animations(renderer)
    elseif type(button.AddAuraAssignedAnimation) == "function" and type(button.RemoveAuraAssignedAnimation) == "function" then
        -- Assignment may exist independently of shown animations. Build all
        -- groups once; unavailable shown bindings remain static and unplayed.
        Animations(renderer)
    end
    A.Apply(renderer, options.config)
    return renderer
end

function A.Stop(renderer)
    if Combat() then return false, "combat" end
    local stopped = true
    for _, record in ipairs(renderer.ambient) do
        if not Bind(renderer, record, "Shown", false) then stopped = false end
    end
    if renderer.arrival and not Bind(renderer, renderer.arrival, "Assigned", false) then stopped = false end
    -- Stop independently even if this client refused unregistering a group.
    if not A.Suspend(renderer) then stopped = false end
    renderer.layers.arrival:SetAlpha(0)
    return stopped
end

-- Best-effort suspension for disable/zoning while layout and registration are
-- locked. This writes only to groups we already own; it never examines their
-- progress or their button. A client refusal is reported to the caller so it
-- can retain its deferred out-of-combat cleanup.
function A.Suspend(renderer)
    local stopped = true
    for _, record in ipairs(renderer.ambient) do
        local ok = pcall(record.group.Stop, record.group)
        if not ok then stopped = false end
        if renderer.preview then record.bound = false end
    end
    if renderer.arrival then
        local ok = pcall(renderer.arrival.group.Stop, renderer.arrival.group)
        if not ok then stopped = false end
        if renderer.preview then renderer.arrival.bound = false end
    end
    return stopped
end

function A.PreviewArrival(renderer)
    if not renderer.preview or renderer.reducedMotion or not renderer.capabilities.arrival or not renderer.arrival then return false end
    return Guard(renderer, "preview arrival", function() renderer.arrival.group:Stop(); renderer.arrival.group:Play() end)
end
