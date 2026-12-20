-- Private settings artwork samples. Every frame and value below is synthetic;
-- this never opens the tracker, reads a unit/aura, or reparents live artwork.
local R = TwichUI
local C, A, D = R.EchoesConfig, R.EchoesMessengerArt, R.EchoesDawn
local P = {}
R.EchoesPreview = P

local Scene = {}
Scene.__index = Scene
local POINTS = { CENTER = { 0, 0 }, LEFT = { -0.5, 0 }, RIGHT = { 0.5, 0 },
    TOP = { 0, 0.5 }, BOTTOM = { 0, -0.5 }, TOPLEFT = { -0.5, 0.5 }, TOPRIGHT = { 0.5, 0.5 },
    BOTTOMLEFT = { -0.5, -0.5 }, BOTTOMRIGHT = { 0.5, -0.5 } }
local function Combat() return InCombatLockdown and InCombatLockdown() end
local function Finite(n) return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge end
local function Charges(n, previous)
    if not Finite(n) then return previous or 3 end
    return math.max(0, math.min(5, math.floor(n)))
end
local function Frame(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:EnableMouse(false)
    return frame
end
local function Texture(parent, layer, path, additive)
    local tex = parent:CreateTexture(nil, layer or "ARTWORK")
    if path then tex:SetTexture(path) end
    if additive then tex:SetBlendMode("ADD") end
    return tex
end
local function Sample(parent)
    local sample = Frame(parent)
    sample:SetSize(190, 38)
    local back = Texture(sample, "BACKGROUND")
    back:SetAllPoints(sample); back:SetColorTexture(0.045, 0.04, 0.035, 1)
    local health = Texture(sample, "BORDER")
    health:SetPoint("TOPLEFT", sample, "TOPLEFT", 2, -2)
    health:SetPoint("BOTTOMRIGHT", sample, "BOTTOMRIGHT", -2, 2)
    health:SetColorTexture(0.18, 0.31, 0.22, 1)
    local name = sample:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    name:SetPoint("LEFT", sample, "LEFT", 10, 0)
    name:SetText("Sample party member")
    local value = sample:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    value:SetPoint("RIGHT", sample, "RIGHT", -10, 0); value:SetText("82%")
    return sample, name
end

-- The entire sample is fitted as one object, including extreme offsets. Anchor
-- offsets remain in the same UI units as live placement; only the final scene
-- container is scaled to the available well. No individual texture is stretched.
local function Fit(scene, bounds)
    local width = math.max(1, bounds.right - bounds.left)
    local height = math.max(1, bounds.top - bounds.bottom)
    local availableW, availableH = scene.frame:GetWidth(), scene.frame:GetHeight()
    if not Finite(availableW) or availableW < 1 then availableW = 320 end
    if not Finite(availableH) or availableH < 1 then availableH = 190 end
    local scale = math.min(1, math.max(1, availableW - 24) / width, math.max(1, availableH - 24) / height)
    scene.stage:SetScale(scale); scene.stage:SetSize(width, height)
    scene.stage:ClearAllPoints(); scene.stage:SetPoint("CENTER", scene.frame, "CENTER", 0, 0)
    scene.bounds, scene.fitScale = bounds, scale
    return (bounds.left + bounds.right) / 2, (bounds.bottom + bounds.top) / 2
end

local function BuildMessenger(scene, config)
    if scene.messenger then return end
    local sample, name = Sample(scene.stage)
    local host = Frame(sample)
    local button = Frame(host)
    button:SetPoint("CENTER", host, "CENTER", 0, 0)
    local art, why = A.Build(button, { preview = true, config = config })
    if not art then return nil, why end
    local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    count:SetPoint("BOTTOM", button, "BOTTOM", 0, -2)
    scene.messenger = { sample = sample, name = name, host = host, button = button, art = art, count = count }
    return true
end

local function DrawMessenger(scene, config)
    local _, why = BuildMessenger(scene, config)
    if not scene.messenger then return false, why or "art unavailable" end
    local m, size = scene.messenger, config.messengerSize
    local ownPoint, targetPoint, x, y = C.MessengerAnchor(config)
    local own, target = POINTS[ownPoint], POINTS[targetPoint]
    local cx = target[1] * 190 + x - own[1] * size
    local cy = target[2] * 38 + y - own[2] * size
    -- Rotating wisps need more than their unrotated square. Include hover,
    -- arrival swell and count text in the fitted footprint even when disabled.
    local radius = size * 1.05 + 3
    local bounds = { left = math.min(-95, cx - radius), right = math.max(95, cx + radius),
        bottom = math.min(-19, cy - radius, cy - size / 2 - 16), top = math.max(19, cy + radius) }
    local mx, my = Fit(scene, bounds)
    m.sample:ClearAllPoints(); m.sample:SetPoint("CENTER", scene.stage, "CENTER", -mx, -my)
    m.sample:Show()
    m.host:SetSize(size, size); m.host:ClearAllPoints()
    m.host:SetPoint(ownPoint, m.sample, targetPoint, x, y)
    A.Apply(m.art, config)
    m.count:SetText(config.messengerCount and scene.charges > 0 and tostring(scene.charges) or "")
    m.host:SetShown(scene.charges > 0)
    if scene.charges == 0 then A.Suspend(m.art) end
    return true
end

local function BuildDawn(scene)
    if scene.dawn then return end
    local sample, name = Sample(scene.stage)
    name:SetText("Sample priest")
    local portrait = Frame(scene.stage)
    portrait:SetSize(64, 64)
    local face = Texture(portrait, "BACKGROUND", "Interface\\Icons\\Spell_Holy_PrayerOfMending")
    face:SetAllPoints(portrait); face:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local art = Frame(scene.stage)
    local border = Texture(art, "ARTWORK")
    border:SetAllPoints(art)
    local dawn = { sample = sample, portrait = portrait, art = art, border = border, gems = {}, halos = {}, radiance = {} }
    for i = 1, 5 do
        dawn.halos[i] = Texture(art, "OVERLAY", nil, true)
        dawn.radiance[i] = Texture(art, "OVERLAY", nil, true)
        dawn.gems[i] = Texture(art, "OVERLAY")
    end
    scene.dawn = dawn
end

local function DrawDawn(scene, config)
    if not (D and D.G and D.Path and D.Ppu) then return false, "art unavailable" end
    BuildDawn(scene)
    local dawn, geometry = scene.dawn, D.G
    local s = 64 / geometry.reg.size
    local canvas = geometry.canvas * s
    local left = -32 - geometry.reg.x * s
    local top = 32 + geometry.reg.y * s
    local sampleX = 32 + 6 + 95
    local bounds = { left = math.min(left, -32), right = math.max(left + canvas, sampleX + 95),
        bottom = math.min(top - canvas, -32), top = math.max(top, 32) }
    local mx, my = Fit(scene, bounds)
    dawn.sample:ClearAllPoints(); dawn.sample:SetPoint("CENTER", scene.stage, "CENTER", sampleX - mx, -my)
    dawn.portrait:ClearAllPoints(); dawn.portrait:SetPoint("CENTER", scene.stage, "CENTER", -mx, -my)
    dawn.art:SetSize(canvas, canvas); dawn.art:ClearAllPoints()
    dawn.art:SetPoint("TOPLEFT", scene.stage, "CENTER", left - mx, top - my)
    local ppu = D.Ppu(scene.stage)
    dawn.border:SetTexture(D.Path("border", canvas * ppu))
    local intensity = config.vfx == false and 0 or (config.vfxIntensity or 65) / 100
    local ambient = config.vfxAmbient ~= false and intensity or 0
    for i, point in ipairs(geometry.pips) do
        local active = i <= scene.charges
        local function Put(tex, key, extent, alpha)
            local size = extent * s
            tex:SetSize(size, size); tex:ClearAllPoints()
            tex:SetPoint("CENTER", dawn.art, "TOPLEFT", point[1] * s, -point[2] * s)
            tex:SetTexture(D.Path(key, size * ppu)); tex:SetAlpha(alpha); tex:SetShown(active)
        end
        Put(dawn.gems[i], "gem", geometry.gem, 1)
        Put(dawn.radiance[i], "radiance", geometry.radiance, 0.20 * ambient)
        Put(dawn.halos[i], "halo", geometry.halo, 0.12 * ambient)
    end
    dawn.sample:Show(); dawn.portrait:Show(); dawn.art:Show()
    return true
end

function Scene:Stop()
    if self.messenger then A.Suspend(self.messenger.art) end
    self.running = false
end

function Scene:Draw(mode, charges)
    mode = mode == "dawnweaver" and "dawnweaver" or "messenger"
    self.mode, self.charges = mode, Charges(charges, self.charges)
    if Combat() then self:Stop(); self.pending = true; return false, "combat" end
    self.pending = false
    if self.messenger then self.messenger.sample:Hide(); A.Suspend(self.messenger.art) end
    if self.dawn then self.dawn.sample:Hide(); self.dawn.portrait:Hide(); self.dawn.art:Hide() end
    local config = C.Snapshot()
    local ok, why
    if mode == "dawnweaver" then ok, why = DrawDawn(self, config) else ok, why = DrawMessenger(self, config) end
    self.running, self.renderedMode = ok == true, ok and mode or nil
    return ok, why
end

function Scene:Arrival()
    return self.running and self.mode == "messenger" and self.charges > 0 and self.messenger
        and A.PreviewArrival(self.messenger.art) or false
end

function P.Create(parent)
    local scene = setmetatable({}, Scene)
    scene.frame = Frame(parent)
    scene.frame:SetAllPoints(parent)
    scene.stage = Frame(scene.frame)
    scene.stage:SetSize(190, 38)
    scene.frame:SetScript("OnHide", function() scene:Stop() end)
    scene.frame:SetScript("OnShow", function() if scene.mode then scene:Draw(scene.mode, scene.charges) end end)
    scene.frame:SetScript("OnSizeChanged", function() if scene.mode then scene:Draw(scene.mode, scene.charges) end end)
    return scene
end
