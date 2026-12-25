-- TwichUI: Echoes of Faith, the Dawnweaver theme (opt-in art on the native slots)
-- Draws the Dawnweaver border around the Priest's portrait and lights its five crystals with the game's own aura slots, so
-- the crystals follow the real charge count in combat without Lua ever reading it (see Slots.lua). The art pack and its
-- placement numbers are in docs/evidence/echoes-dawnweaver/. Holy Light effects live in two places:
--   * native (here): inner radiance and halo on lit crystals (looping alpha), a crest illumination and a crystal swell that
--     the game plays when a prayer is assigned to a unit. Driven by the game, so they work in combat and are never guessed.
--   * Lua (Vfx.lua): the burst when a charge is spent, the last-charge pulse, the cooldown-ready shimmer, embers. These need
--     Lua to know the charge change, so they run only while the engine's reading is verified (never in combat estimates).
--
-- Texture sampling: the game draws UI textures with bilinear filtering and no mipmaps, so a 1024 px border shown ~150 px
-- wide skips most texels and looks jagged. D.Path picks a pre-filtered variant (tools/make_dawnweaver_variants.py) that is
-- at least as large as the size on screen in physical pixels, and sizes are rounded to whole physical pixels.

local R = TwichUI
local E, S, C, X = R.Echoes, R.EchoesSpell, R.EchoesConfig, R.EchoesSlots
local D = {}
R.EchoesDawn = D

local Plain = S.Plain
local ART = "media\\echoes\\"
local PIPS = 5
D.G = { canvas = 1024, reg = { x = 432, y = 311, size = 452 }, gem = 98, radiance = 90, halo = 145,
    pips = { { 246, 376 }, { 250, 478 }, { 268, 576 }, { 304, 669 }, { 361, 744 } } }
local G = D.G
local FILES = {
    border = { "DawnweaverBorder", { 128, 256, 512, 1024 } }, gem = { "DawnweaverGemLit", { 32, 64, 128, 256 } },
    radiance = { "VFXInnerRadiance", { 32, 64, 128, 256 } }, halo = { "VFXHalo", { 32, 64, 128, 256 } },
    ember = { "VFXEmber", { 32, 64, 256 } }, dust = { "VFXDustCluster", { 64, 128, 256 } },
    crest = { "VFXCrestIllumination", { 256, 512, 1024 } }, burst = { "VFXHolyBurstAtlas", { 256, 512, 1024 } },
}
-- the width of each texture's full-size file; variants are NAME_<width>
local FULL = { border = 1024, gem = 256, radiance = 256, halo = 256, ember = 256, dust = 256, crest = 1024, burst = 1024 }

function D.Path(key, px)
    local f = FILES[key]
    for _, w in ipairs(f[2]) do
        if w >= (px or 0) * 0.97 then return R.PATH .. ART .. f[1] .. (w == FULL[key] and "" or ("_" .. w)) end
    end
    return R.PATH .. ART .. f[1]
end

-- Physical pixels per unit of a frame (UI scale and the frame's own scale included).
function D.Ppu(frame)
    local ph = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
    local uh = UIParent:GetHeight()
    local base = (Plain(ph) and type(ph) == "number" and ph > 0 and uh and uh > 0) and ph / uh or 1
    local fe, ue = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    return base * ((Plain(fe) and Plain(ue) and ue and ue > 0) and fe / ue or 1)
end
local function Snap(v, ppu) return math.floor(v * ppu + 0.5) / ppu end

local art, running
local entries = {}            -- unit -> layers built on that unit's container
D.mock = nil                  -- textures used by the preview (Vfx.lua draws them)
D.s, D.ppu = 1, 1

function D.Wanted()
    return C.Get("theme") == "dawnweaver" and E.Enabled() and E.Available() and C.Get("slotDisplay") == true
end
function D.Art() return art end

local function Intensity()
    if C.Get("vfx") ~= true then return 0 end
    return C.Get("vfxIntensity") / 100
end

local function Portrait()
    local CP = R.ClassPortraitDisplay
    if CP and CP.Find then local _, p = CP.Find(); if p then return p end end
end

---------------------------------------------------------------------------
-- The ornament frame and placement
---------------------------------------------------------------------------
local function BuildArt()
    if art then return end
    art = CreateFrame("Frame", "TwichUIEchoesDawnweaver", UIParent)
    art:EnableMouse(false)
    art.border = art:CreateTexture(nil, "ARTWORK")
    art.border:SetAllPoints(art)
    art.unknown = art:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    if R.EchoesNative and R.EchoesNative.Font then R.EchoesNative.Font(art.unknown, "gameplayName") end
    art.unknown:SetText("?")
    art.unknown:Hide()
    D.mock = { gem = {} }
    for i = 1, PIPS do
        local g = art:CreateTexture(nil, "OVERLAY")
        g:Hide()
        D.mock.gem[i] = g
    end
end

local sizeHooked
-- Re-place everything from the portrait's size. Out of combat only (it moves frames the game owns).
function D.Place()
    if not art or (InCombatLockdown and InCombatLockdown()) then return false end
    local p = Portrait()
    local w
    if p then
        w = p:GetWidth()
        local pe, ae = p:GetEffectiveScale(), art:GetEffectiveScale()
        if Plain(w) and type(w) == "number" and Plain(pe) and Plain(ae) and ae and ae > 0 then w = w * pe / ae else w = nil end
    end
    art:ClearAllPoints()
    if p and w and w > 0 then
        art:SetFrameStrata(p:GetFrameStrata())
        art:SetFrameLevel(math.min(65000, p:GetFrameLevel() + 30))
    else
        w = 64    -- no portrait to follow (settings preview on another frame): a nominal one, centred
    end
    local ppu = D.Ppu(art)
    local s = w / G.reg.size
    D.s, D.ppu = s, ppu
    local canvas = Snap(G.canvas * s, ppu)
    art:SetSize(canvas, canvas)
    if p and w ~= 64 then
        art:SetPoint("TOPLEFT", p, "TOPLEFT", -Snap(G.reg.x * s, ppu), Snap(G.reg.y * s, ppu))
    else
        art:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
    art.border:SetTexture(D.Path("border", canvas * ppu))
    if art.unknown then art.unknown:ClearAllPoints(); art.unknown:SetPoint("CENTER", art, "TOPLEFT", (G.reg.x + G.reg.size / 2) * s, -(G.reg.y + G.reg.size / 2) * s) end
    local gemPx = Snap(G.gem * s, ppu)
    for i, pt in ipairs(G.pips) do
        local mg = D.mock and D.mock.gem[i]
        if mg then
            mg:SetSize(gemPx, gemPx); mg:ClearAllPoints()
            mg:SetPoint("CENTER", art, "TOPLEFT", pt[1] * s, -pt[2] * s)
            mg:SetTexture(D.Path("gem", gemPx * ppu))
        end
    end
    D.placed.tried, D.placed.refused, D.placed.last = 0, 0, nil
    for _, e in pairs(entries) do D.PlaceEntry(e) end
    if p and not sizeHooked and p.HookScript then
        sizeHooked = true
        p:HookScript("OnSizeChanged", function() if art and art:IsShown() then D.Place() end end)
    end
    if R.EchoesVfx then R.EchoesVfx.Layout() end
    return true
end

-- The game locks its aura buttons against addon code while auras are hidden (a battleground), so a crystal cannot be
-- relied on to move after it is built. Each one is therefore laid out once, as it is built, in the ornament's own canvas
-- units inside its container. The container is our frame: sizing and moving the whole set means touching only that.
-- What the last placements asked of the game; a refusal is kept for /tui eof slots.
D.placed = { tried = 0, refused = 0, last = nil }
local function Ask(frame, method, ...)
    local ok, err = pcall(frame[method], frame, ...)
    D.placed.tried = D.placed.tried + 1
    if not ok then D.placed.refused, D.placed.last = D.placed.refused + 1, method .. ": " .. tostring(err) end
    return ok
end

-- Inside an initialize callback only.
local function Put(btn, container, i, size)
    Ask(btn, "SetSize", size, size)
    Ask(btn, "ClearAllPoints")
    Ask(btn, "SetPoint", "CENTER", container, "TOPLEFT", G.pips[i][1], -G.pips[i][2])
end

-- The texture variant for a size in canvas units, as large as it is drawn now.
local function Art(key, size) return D.Path(key, size * D.s * D.ppu) end

local function Scale(f)
    local ok, v = pcall(f.GetEffectiveScale, f)
    if ok and Plain(v) and type(v) == "number" and v > 0 then return v end
end

-- One canvas unit of the container is one canvas unit of the ornament, at the ornament's size and top left corner.
function D.PlaceEntry(e)
    local c = e.container
    if not (e.dawn and c and art) then return end
    local own, above = Scale(art), Scale(c:GetParent() or UIParent)
    Ask(c, "SetScale", D.s * ((own and above) and own / above or 1))
    Ask(c, "ClearAllPoints")
    Ask(c, "SetPoint", "TOPLEFT", art, "TOPLEFT", 0, 0)
end

-- Back to the plain display's own size and place.
local function Unplace(e)
    local c = e.container
    local home = c:GetParent()
    if not home then return end
    pcall(c.SetScale, c, 1)
    pcall(c.ClearAllPoints, c)
    pcall(c.SetPoint, c, "CENTER", home, "CENTER", 0, 0)
end

---------------------------------------------------------------------------
-- Native layers on one unit's container
---------------------------------------------------------------------------
local BREATH = { 3.1, 4.4, 3.7, 4.7, 2.9 }      -- seconds per breath, different per crystal so they never blink together
local HALO_BREATH = { 4.2, 3.3, 4.6, 3.0, 3.8 }

local function Filter() return { includeSpellIDs = { [S.AURA_ID] = true } } end

-- Build the Dawnweaver slots for one unit. Everything inside the initialize callbacks is guarded: a failure turns that
-- layer off (and is reported) but never the crystals.
local function BuildEntry(entry)
    local c = entry.container
    local d = { gemBtn = {}, gemBar = {}, glowBtn = {}, glowBar = {}, haloBtn = {}, haloBar = {}, loops = {}, pulses = {},
        pulseOn = false, errors = {} }
    local function Guard(what, fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok then d.errors[#d.errors + 1] = what .. ": " .. tostring(err) end
        return ok
    end
    -- what Apply sets later is also set as each crystal is built, for when the buttons are locked by then
    local glow = Intensity()
    local swell = glow > 0 and C.Get("vfxCast") == true and C.Get("reducedMotion") ~= true
    d.pulseOn = swell
    local function Window(btn, bar, i) btn:SetApplicationBar(bar, { minApplications = i - 1, maxApplications = i }) end
    for i = 1, PIPS do
        local delay = (i - 1) * 0.075
        local function Swell(btn, peak)   -- brighten and settle when a prayer is assigned: a short swell of the crystal's layer
            local g = btn:CreateAnimationGroup()
            local up = g:CreateAnimation("Scale")
            up:SetScaleFrom(1, 1); up:SetScaleTo(peak, peak); up:SetDuration(0.20); up:SetOrder(1); up:SetStartDelay(delay)
            up:SetSmoothing("IN_OUT")
            local down = g:CreateAnimation("Scale")
            down:SetScaleFrom(peak, peak); down:SetScaleTo(1, 1); down:SetDuration(0.32); down:SetOrder(2); down:SetSmoothing("IN_OUT")
            d.pulses[#d.pulses + 1] = { btn = btn, group = g }
            if swell then btn:AddAuraAssignedAnimation(g) end
        end
        local function Loop(bar, lo, hi, period)
            local g = bar:CreateAnimationGroup()
            g:SetLooping("BOUNCE")
            local a = g:CreateAnimation("Alpha")
            a:SetFromAlpha(lo); a:SetToAlpha(hi); a:SetDuration(period / 2); a:SetSmoothing("IN_OUT")
            bar:SetAlpha((lo + hi) / 2)
            bar:SetScript("OnShow", function() pcall(g.Play, g) end)
            d.loops[#d.loops + 1] = { bar = bar, group = g, rest = (lo + hi) / 2 }
            g:Play()
        end
        d.gemBtn[i] = c:AddAuraSlot("gem" .. i, "HELPFUL|PLAYER", { candidateFilters = Filter(), initializeFrame = function(btn)
            local bar = CreateFrame("StatusBar", nil, btn)
            bar:SetAllPoints(btn); bar:SetStatusBarTexture(Art("gem", G.gem)); bar:SetStatusBarColor(1, 1, 1)
            Window(btn, bar, i)
            d.gemBar[i] = bar
            Put(btn, c, i, G.gem)
            Guard("gem swell", Swell, btn, 1.12)
        end })
        d.glowBtn[i] = c:AddAuraSlot("glow" .. i, "HELPFUL|PLAYER", { candidateFilters = Filter(), initializeFrame = function(btn)
            local bar = CreateFrame("StatusBar", nil, btn)
            bar:SetAllPoints(btn); bar:SetStatusBarTexture(Art("radiance", G.radiance)); bar:SetStatusBarColor(1, 1, 1)
            bar:GetStatusBarTexture():SetBlendMode("ADD")
            Window(btn, bar, i)
            d.glowBar[i] = bar
            Put(btn, c, i, G.radiance)
            Ask(btn, "SetAlpha", glow)
            Guard("radiance loop", Loop, bar, 0.12, 0.32, BREATH[i])
            Guard("radiance swell", Swell, btn, 1.30)
        end })
        d.haloBtn[i] = c:AddAuraSlot("halo" .. i, "HELPFUL|PLAYER", { candidateFilters = Filter(), initializeFrame = function(btn)
            local bar = CreateFrame("StatusBar", nil, btn)
            bar:SetAllPoints(btn); bar:SetStatusBarTexture(Art("halo", G.halo)); bar:SetStatusBarColor(1, 1, 1)
            bar:GetStatusBarTexture():SetBlendMode("ADD")
            Window(btn, bar, i)
            d.haloBar[i] = bar
            Put(btn, c, i, G.halo)
            Ask(btn, "SetAlpha", glow)
            Guard("halo loop", Loop, bar, 0.07, 0.18, HALO_BREATH[i])
            Guard("halo swell", Swell, btn, 1.20)
        end })
    end
    -- the crest illumination: shown with the prayer, invisible at rest, fades up and down when a prayer is assigned
    d.crestBtn = c:AddAuraSlot("crest", "HELPFUL|PLAYER", { candidateFilters = Filter(), initializeFrame = function(btn)
        Ask(btn, "SetSize", G.canvas, G.canvas)
        Ask(btn, "ClearAllPoints")
        Ask(btn, "SetPoint", "TOPLEFT", c, "TOPLEFT", 0, 0)
        local tex = btn:CreateTexture(nil, "OVERLAY")
        tex:SetAllPoints(btn); tex:SetTexture(Art("crest", G.canvas)); tex:SetAlpha(0)
        Ask(btn, "SetAlpha", glow)
        d.crestTex = tex
        Guard("crest fade", function()
            local g = tex:CreateAnimationGroup()
            local up = g:CreateAnimation("Alpha"); up:SetFromAlpha(0); up:SetToAlpha(0.32); up:SetDuration(0.30); up:SetOrder(1); up:SetSmoothing("IN_OUT")
            local down = g:CreateAnimation("Alpha"); down:SetFromAlpha(0.32); down:SetToAlpha(0); down:SetDuration(0.45); down:SetOrder(2); down:SetSmoothing("IN_OUT")
            d.crest = { btn = btn, group = g }
            if glow > 0 and C.Get("vfxCast") == true then btn:AddAuraAssignedAnimation(g); d.crestOn = true end
        end)
    end })
    entry.dawn = d
    for i = 1, PIPS do   -- start disabled; Apply enables what the settings want
        for _, k in ipairs({ "gem", "glow", "halo" }) do pcall(c.SetAuraSlotEnabled, c, k .. i, false) end
    end
    pcall(c.SetAuraSlotEnabled, c, "crest", false)
end

---------------------------------------------------------------------------
-- Apply the theme and the settings (out of combat)
---------------------------------------------------------------------------
local function SetPulses(d, on)
    if d.pulseOn == on then return end
    for _, p in ipairs(d.pulses) do
        if on then pcall(p.btn.AddAuraAssignedAnimation, p.btn, p.group) else pcall(p.btn.RemoveAuraAssignedAnimation, p.btn, p.group) end
    end
    d.pulseOn = on
end
local function SetCrest(d, on)
    if not d.crest or d.crestOn == on then return end
    if on then pcall(d.crest.btn.AddAuraAssignedAnimation, d.crest.btn, d.crest.group)
    else pcall(d.crest.btn.RemoveAuraAssignedAnimation, d.crest.btn, d.crest.group) end
    d.crestOn = on
end

function D.Apply()
    if InCombatLockdown and InCombatLockdown() then D.pending = true return end
    D.pending = false
    local wanted = D.Wanted() and X and X.Running() and X.status == "ready"
    local preview = D.previewing
    running = wanted
    local I = Intensity()
    local reduced = C.Get("reducedMotion") == true
    local ambient = I > 0 and C.Get("vfxAmbient") == true
    local cast = I > 0 and C.Get("vfxCast") == true
    local unknown = D.Wanted() and C.Get("slotDisplay") == true and not wanted
    if wanted or preview or unknown then BuildArt() end
    if wanted then D.Place() end   -- sizes are known before any new crystal is built
    for unit, entry in pairs(X and X.Slots() or {}) do
        local c = entry.container
        pcall(c.SetAuraSlotEnabled, c, "prayer", not wanted)   -- the icon, count and name chip: only the crystals under Dawnweaver
        if entry.dawn and not wanted then Unplace(entry) end
        if wanted and not entry.dawn then
            local ok, err = pcall(BuildEntry, entry)
            if not ok then X.why = "dawnweaver: " .. tostring(err) end
            entries[unit] = entry
        end
        local d = entry.dawn
        for i = 1, PIPS do
            if entry.pips and entry.pips[i] then pcall(c.SetAuraSlotEnabled, c, "pip" .. i, not wanted) end
            if d then
                pcall(c.SetAuraSlotEnabled, c, "gem" .. i, wanted)
                pcall(c.SetAuraSlotEnabled, c, "glow" .. i, wanted and ambient)
                pcall(c.SetAuraSlotEnabled, c, "halo" .. i, wanted and ambient)
                pcall(d.glowBtn[i].SetAlpha, d.glowBtn[i], I)
                pcall(d.haloBtn[i].SetAlpha, d.haloBtn[i], I)
            end
        end
        if d then
            pcall(c.SetAuraSlotEnabled, c, "crest", wanted and cast)
            if d.crestBtn then pcall(d.crestBtn.SetAlpha, d.crestBtn, I) end
            for _, l in ipairs(d.loops) do
                if reduced then pcall(l.group.Stop, l.group); pcall(l.bar.SetAlpha, l.bar, l.rest) else pcall(l.group.Play, l.group) end
            end
            SetPulses(d, wanted and cast and not reduced)
            SetCrest(d, wanted and cast)
        end
    end
    if art then
        if wanted or preview or unknown then D.Place(); art:Show() else art:Hide() end
        -- not tracking (frames unbuilt or unsupported) while the theme is chosen: say so, never imply zero charges
        art.unknown:SetShown(unknown and not preview)
        if not preview and D.mock then for i = 1, PIPS do D.mock.gem[i]:Hide() end end
    end
    if R.EchoesVfx then R.EchoesVfx.Refresh() end
end

-- The simulated preview shows the Dawnweaver art when that theme is chosen, or when the preview button asked for it.
function D.Wants() return E.IsPreview() and (C.Get("theme") == "dawnweaver" or D.force == true) end

function D.TogglePreview()
    if E.IsPreview() then
        D.force = false
        if R.EchoesSim then R.EchoesSim.Stop() end
    else
        D.force = true
        if R.EchoesSim then R.EchoesSim.Play() end
    end
    if R.EchoesVfx then R.EchoesVfx.Refresh() end
    return E.IsPreview()
end

function D.Wake() if D.pending then D.Apply() end end

local ev
local function Events()
    if ev then return end
    ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function() local ok, err = pcall(D.Wake); if not ok then R.Fault("echoes dawnweaver", err) end end)
end
Events()

function D.Running() return running == true end
function D.Errors()
    local out = {}
    for unit, e in pairs(entries) do for _, m in ipairs(e.dawn and e.dawn.errors or {}) do out[#out + 1] = unit .. " " .. m end end
    return out
end

-- One report from the game (/tui eof slots): the scales, and where each crystal should be and is, in the ornament's
-- units from its top left corner. "?" is a value the game would not give. Reading only.
function D.Report()
    local function Num(obj, method)
        if not obj then return nil end
        local ok, v = pcall(function() return obj[method](obj) end)
        if ok and Plain(v) and type(v) == "number" then return v end
    end
    local function Show(v) return v and string.format("%.3f", v) or "?" end
    local p, holder = Portrait(), _G.TwichUIEchoesSlots
    R.Print("Dawnweaver placement 4: theme %s, Scale %s, combat %s; calls %d, refused %d%s", tostring(C.Get("theme")), tostring(C.Get("scale")),
        tostring(InCombatLockdown and InCombatLockdown() or false), D.placed.tried, D.placed.refused, D.placed.last and (" (" .. D.placed.last .. ")") or "")
    R.Print("  scales: screen %s, ornament %s, holder %s, portrait %s; portrait width %s, ornament width %s, unit %s",
        Show(Num(UIParent, "GetEffectiveScale")), Show(Num(art, "GetEffectiveScale")), Show(Num(holder, "GetEffectiveScale")),
        Show(Num(p, "GetEffectiveScale")), Show(Num(p, "GetWidth")), Show(Num(art, "GetWidth")), Show(D.s))
    local own, left, top = Num(art, "GetEffectiveScale"), Num(art, "GetLeft"), Num(art, "GetTop")
    for unit, e in pairs(entries) do
        local d = e.dawn
        if d and (unit == "player" or unit == "raid1") then
            R.Print("  %s container scale %s, left %s, top %s", unit, Show(Num(e.container, "GetEffectiveScale")), Show(Num(e.container, "GetLeft")), Show(Num(e.container, "GetTop")))
            for i = 1, PIPS do
                local b = d.gemBtn[i]
                local es, l, bottom, w, h = Num(b, "GetEffectiveScale"), Num(b, "GetLeft"), Num(b, "GetBottom"), Num(b, "GetWidth"), Num(b, "GetHeight")
                local got = "?"
                if own and left and top and es and l and bottom and w and h then
                    got = string.format("%.1f,%.1f size %.1f", (l + w / 2) * es / own - left, top - (bottom + h / 2) * es / own, w * es / own)
                end
                R.Print("  pip%d want %.1f,%.1f size %.1f got %s (button scale %s)", i, G.pips[i][1] * D.s, G.pips[i][2] * D.s, G.gem * D.s, got, Show(es))
            end
        end
    end
end

-- Layout preview: show the ornament with N lit crystals (made-up; proves placement). n = nil hides it.
function D.PreviewLayout(n)
    if InCombatLockdown and InCombatLockdown() then return false, "not in combat" end
    BuildArt()
    if n == nil then
        D.previewing = false
        D.Apply()
        return true
    end
    D.previewing = true
    D.Place()
    art:Show()
    for i = 1, PIPS do D.mock.gem[i]:SetShown(i <= n) end
    return true
end

C.Subscribe(function() local ok, err = pcall(D.Apply); if not ok then R.Fault("echoes dawnweaver", err) end end)
