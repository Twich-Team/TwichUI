-- TwichUI: Echoes of Faith, Holy Light effects that need Lua to know what changed
-- The game draws the ambient radiance and the cast illumination itself (Dawnweaver.lua, native slots). These effects
-- need Lua to know a charge was spent or a cooldown finished, so they run ONLY from the engine's events while its reading
-- is verified (the aura data said so just now): never from a cast estimate, never in a restricted fight, never for an
-- unknown state. In the settings preview (simulated events, labelled as such) they all run, which is how to see them.
--   burst        eight-frame authored burst at the pip that was spent (jump / use of a charge / last charge)
--   final pulse  gentle breathing halo in the last remaining crystal (the crystal itself stays lit)
--   ready        crest illumination fades up and down once when the cooldown is confirmed ready
--   embers/dust  occasional painted flecks from lit crystals (at most three at once)
-- One elapsed-time driver (OnUpdate) runs only while something is moving. All textures are made once, out of combat.

local R = TwichUI
local E, C, D = R.Echoes, R.EchoesConfig, R.EchoesDawn
local V = {}
R.EchoesVfx = V
local Plain = R.EchoesSpell.Plain

local PIPS = 5
local G = D.G
local vf, pool
local bursts, embers = {}, {}
local state = { lit = 0, final = false, ok = false, preview = false }
local ready = { t0 = nil }
local pcast = { t0 = nil }
V.started = { burst = 0, ready = 0, cast = 0 }   -- counts, for tests and diagnostics
local nextSpawn = 0
local finalA = 0

local function Now() return GetTime() end
local function Smooth(t) if t <= 0 then return 0 elseif t >= 1 then return 1 end return t * t * (3 - 2 * t) end
local function Clamp(v, a, b) return v < a and a or (v > b and b or v) end
local function I() if C.Get("vfx") ~= true then return 0 end return C.Get("vfxIntensity") / 100 end
local function Reduced() return C.Get("reducedMotion") == true end
local function Rand(a, b) return a + math.random() * (b - a) end

---------------------------------------------------------------------------
-- Textures (made once)
---------------------------------------------------------------------------
local function Tex(layer, blend)
    local t = vf:CreateTexture(nil, layer or "OVERLAY")
    t:SetBlendMode(blend or "ADD")
    t:SetAlpha(0)
    t:Hide()
    return t
end

local function Build()
    if vf or not D.Art() then return end
    vf = CreateFrame("Frame", nil, UIParent)
    vf:EnableMouse(false)
    pool = true
    for k = 1, 2 do bursts[k] = { a = Tex("OVERLAY"), b = Tex("OVERLAY"), active = false } end
    for k = 1, 3 do embers[k] = { tex = Tex("OVERLAY"), active = false } end
    V.finalHalo = Tex("OVERLAY")
    V.crest = Tex("OVERLAY", "BLEND")
    V.rad, V.halo = {}, {}
    for i = 1, PIPS do V.rad[i] = Tex("ARTWORK"); V.halo[i] = Tex("ARTWORK") end
end

local function Center(i) return G.pips[i][1] * D.s, -G.pips[i][2] * D.s end
local function Place(t, i, size) t:ClearAllPoints(); t:SetPoint("CENTER", D.Art(), "TOPLEFT", Center(i)); t:SetSize(size, size) end

function V.Layout()
    Build()
    local art = D.Art()
    if not (vf and art) then return end
    local s, ppu = D.s, D.ppu
    vf:SetFrameStrata(art:GetFrameStrata())
    vf:SetFrameLevel(math.min(65000, art:GetFrameLevel() + 25))
    vf:ClearAllPoints(); vf:SetAllPoints(art)
    local burstPx = 168 * s
    local path = D.Path("burst", burstPx * ppu * 4)
    for _, b in ipairs(bursts) do b.a:SetTexture(path); b.b:SetTexture(path); b.px = burstPx end
    local emberPath = D.Path("ember", 48 * s * ppu)
    for _, e in ipairs(embers) do e.tex:SetTexture(emberPath) end
    V.emberPath, V.dustPath = emberPath, D.Path("dust", 130 * s * ppu)
    V.finalHalo:SetTexture(D.Path("halo", 145 * s * ppu))
    V.crest:ClearAllPoints(); V.crest:SetAllPoints(art); V.crest:SetTexture(D.Path("crest", art:GetWidth() * ppu))
    for i = 1, PIPS do
        V.rad[i]:SetTexture(D.Path("radiance", 90 * s * ppu)); Place(V.rad[i], i, 90 * s)
        V.halo[i]:SetTexture(D.Path("halo", 145 * s * ppu)); Place(V.halo[i], i, 145 * s)
    end
    Place(V.finalHalo, 1, 145 * s)
end

---------------------------------------------------------------------------
-- Effects
---------------------------------------------------------------------------
local function BurstFrame(tex, k)
    k = Clamp(k, 0, 7)
    local col, row = k % 4, math.floor(k / 4)
    tex:SetTexCoord((col * 256 + 2) / 1024, ((col + 1) * 256 - 2) / 1024, (row * 256 + 2) / 512, ((row + 1) * 256 - 2) / 512)
end

local function StartBurst(pip)
    if not (pool and C.Get("vfxBurst") == true) or I() <= 0 then return end
    local slot
    for _, b in ipairs(bursts) do if not b.active then slot = b break end end
    if not slot then return end            -- at most two at once
    V.started.burst = V.started.burst + 1
    slot.active, slot.t0, slot.pip = true, Now(), Clamp(pip, 1, PIPS)
    Place(slot.a, slot.pip, slot.px); Place(slot.b, slot.pip, slot.px)
    slot.a:Show(); slot.b:Show()
    V.Kick()
end

local function StartReady()
    if not pool or C.Get("vfxReady") ~= true or I() <= 0 then return end
    V.started.ready = V.started.ready + 1
    ready.t0 = Now(); V.Kick()
end

local function StartPreviewCast()
    if not pool or C.Get("vfxCast") ~= true or I() <= 0 then return end
    V.started.cast = V.started.cast + 1
    pcast.t0 = Now(); V.Kick()
end

local function Transients()
    local n = 0
    for _, e in ipairs(embers) do if e.active then n = n + 1 end end
    return n
end

local function SpawnFleck()
    if Transients() >= 3 or state.lit < 1 then return end
    local slot
    for _, e in ipairs(embers) do if not e.active then slot = e break end end
    if not slot then return end
    local dust = math.random() < 0.35
    slot.active, slot.t0, slot.dust = true, Now(), dust
    slot.life = dust and 2.0 or Rand(0.75, 1.3)
    slot.pip = math.random(1, math.max(1, state.lit))
    slot.dx, slot.dy = Rand(-14, 18), Rand(dust and 14 or 30, dust and 26 or 60)
    slot.size = dust and Rand(90, 130) or Rand(25, 48)
    slot.peak = dust and 0.22 or 0.55
    slot.tex:SetTexture(dust and V.dustPath or V.emberPath)
    slot.tex:Show()
end

---------------------------------------------------------------------------
-- The driver: runs only while something is moving
---------------------------------------------------------------------------
local function Active()
    if ready.t0 or pcast.t0 or finalA > 0.002 or state.final then return true end
    for _, b in ipairs(bursts) do if b.active then return true end end
    for _, e in ipairs(embers) do if e.active then return true end end
    if state.lit > 0 and (state.preview or C.Get("vfxDust") == true) and not Reduced() then return true end
    if state.preview and state.lit > 0 then return true end
    return false
end

local function Tick()
    local now, s, intensity, reduced = Now(), D.s, I(), Reduced()
    -- bursts
    for _, b in ipairs(bursts) do
        if b.active then
            local t = now - b.t0
            local dur = reduced and 0.30 or 0.58
            if t >= dur then
                b.active = false; b.a:Hide(); b.b:Hide()
            else
                local u = t / dur
                local env = Smooth(u / 0.25) * (1 - Smooth((u - 0.78) / 0.22))
                local peak = (reduced and 0.35 or 0.6) * intensity
                if reduced then
                    BurstFrame(b.a, 2); b.a:SetAlpha(peak * env); b.b:SetAlpha(0)
                else
                    local f = u * 7.999
                    local k = math.floor(f)
                    local frac = f - k
                    BurstFrame(b.a, k); BurstFrame(b.b, k + 1)
                    b.a:SetAlpha(peak * env * (1 - frac)); b.b:SetAlpha(k < 7 and peak * env * frac or 0)
                    local sc = 0.85 + 0.25 * Smooth(u)
                    b.a:SetSize(b.px * sc, b.px * sc); b.b:SetSize(b.px * sc, b.px * sc)
                end
            end
        end
    end
    -- embers and dust
    for _, e in ipairs(embers) do
        if e.active then
            local u = (now - e.t0) / e.life
            if u >= 1 then
                e.active = false; e.tex:Hide()
            else
                local cx, cy = Center(e.pip)
                local x = cx + (e.dx * u + math.sin(u * math.pi * 2) * 3) * s
                local y = cy + e.dy * u * s
                e.tex:ClearAllPoints(); e.tex:SetPoint("CENTER", D.Art(), "TOPLEFT", x, y)
                e.tex:SetSize(e.size * s, e.size * s)
                e.tex:SetAlpha(e.peak * intensity * math.sin(u * math.pi) ^ 1.2)
            end
        end
    end
    if state.lit > 0 and not reduced and C.Get("vfxDust") == true and intensity > 0 and now >= nextSpawn then
        nextSpawn = now + Rand(3, 7)
        SpawnFleck()
    end
    -- last-charge pulse
    local want = (state.final and C.Get("vfxFinal") == true and intensity > 0) and 1 or 0
    finalA = finalA + (want - finalA) * 0.12
    if finalA > 0.002 then
        local breath = reduced and 0.5 or (0.5 + 0.5 * math.sin(now * 2 * math.pi / 1.8))
        V.finalHalo:SetAlpha(finalA * intensity * (0.18 + 0.32 * breath)); V.finalHalo:Show()
    else
        V.finalHalo:Hide(); finalA = 0
    end
    -- crest: ready shimmer and the preview's cast illumination share one texture
    local crestA = 0
    if ready.t0 then
        local t = now - ready.t0
        if t >= 0.85 then ready.t0 = nil else crestA = math.max(crestA, 0.32 * (t < 0.30 and Smooth(t / 0.30) or 1 - Smooth((t - 0.30) / 0.55))) end
    end
    if pcast.t0 then
        local t = now - pcast.t0
        if t >= 0.75 then pcast.t0 = nil else crestA = math.max(crestA, 0.32 * (t < 0.30 and Smooth(t / 0.30) or 1 - Smooth((t - 0.30) / 0.45))) end
    end
    if crestA > 0 then V.crest:SetAlpha(crestA * intensity); V.crest:Show() else V.crest:Hide() end
    -- preview ambient: radiance and halo on the lit crystals (live ambient is drawn by the game)
    for i = 1, PIPS do
        local on = state.preview and i <= state.lit and intensity > 0 and C.Get("vfxAmbient") == true
        if on then
            local boost = 0
            if pcast.t0 and not reduced then
                local u = (now - pcast.t0 - (i - 1) * 0.075) / 0.5
                if u > 0 and u < 1 then boost = 0.35 * math.sin(u * math.pi) end
            end
            local br = reduced and 0.5 or 0.5 + 0.5 * math.sin(now * 2 * math.pi / (2.8 + i * 0.4) + i * 1.3)
            local br2 = reduced and 0.5 or 0.5 + 0.5 * math.sin(now * 2 * math.pi / (3.0 + i * 0.35) + i * 0.7)
            V.rad[i]:SetAlpha((0.12 + 0.20 * br + boost) * intensity); V.rad[i]:Show()
            V.halo[i]:SetAlpha((0.07 + 0.11 * br2 + boost * 0.5) * intensity); V.halo[i]:Show()
        else
            V.rad[i]:Hide(); V.halo[i]:Hide()
        end
    end
    if not Active() then vf:SetScript("OnUpdate", nil); V.driving = false end
end

function V.Kick()
    if not vf or V.driving or not D.Art() or not D.Art():IsShown() then return end
    V.driving = true
    vf:SetScript("OnUpdate", function()
        local ok, err = pcall(Tick)
        if not ok then vf:SetScript("OnUpdate", nil); V.driving = false; R.Fault("echoes vfx", err) end
    end)
end

function V.Stop()
    if not vf then return end
    for _, b in ipairs(bursts) do b.active = false; b.a:Hide(); b.b:Hide() end
    for _, e in ipairs(embers) do e.active = false; e.tex:Hide() end
    ready.t0, pcast.t0, finalA = nil, nil, 0
    V.finalHalo:Hide(); V.crest:Hide()
    for i = 1, PIPS do V.rad[i]:Hide(); V.halo[i]:Hide() end
    vf:SetScript("OnUpdate", nil); V.driving = false
    state.lit, state.final = 0, false
end

---------------------------------------------------------------------------
-- From the engine
---------------------------------------------------------------------------
local function Verified(view)
    return view.confidence == "verified" and view.readable ~= false and not view.stale
end

function V.OnState(view, events)
    local preview = E.IsPreview() and D.previewing == true
    local live = (not E.IsPreview()) and D.Running() and D.Art() and D.Art():IsShown()
    if not (preview or live) or I() <= 0 then V.Stop(); return end
    Build(); if not vf then return end
    local ok = preview or Verified(view)
    state.preview, state.ok = preview, ok
    state.lit = (ok and view.status == "active" and view.charges) or 0
    state.final = ok and view.status == "active" and view.charges == 1
    if preview and D.mock then
        for i = 1, PIPS do D.mock.gem[i]:SetShown(view.status == "active" and view.charges ~= nil and i <= view.charges) end
    end
    for _, ev in ipairs(events or {}) do
        if ok and (ev.type == "jump" or ev.type == "consume") and type(ev.charges) == "number" and ev.charges >= 0 and ev.charges < PIPS then
            StartBurst(ev.charges + 1)                     -- the crystal that was just spent
        elseif ok and ev.type == "consumed" then
            StartBurst(1)                                  -- the last charge
        elseif ev.type == "cooldownReady" and (preview or (view.cooldown and view.cooldown.confidence == "verified")) then
            StartReady()
        elseif preview and (ev.type == "cast" or ev.type == "confirmed") then
            StartPreviewCast()
        end
    end
    if Active() then V.Kick() end
end

function V.Refresh()
    local want = D.Wants()
    if want ~= (D.previewing == true) then
        D.previewing = want
        D.Apply()
        return
    end
    if D.Art() and D.Art():IsShown() then V.Layout() end
    V.OnState(E.GetState(), {})
end

E.Subscribe(function(view, events)
    if D.Wants() ~= (D.previewing == true) then V.Refresh() return end
    V.OnState(view, events)
end)
