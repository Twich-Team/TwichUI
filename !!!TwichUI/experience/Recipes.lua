-- The Living Forge: composed effects. A recipe is data: layers of pooled sprites, each with its own start, life, path
-- and transform, all driven by one tween on the shared engine (experience/Motion.lua) from the shared pool
-- (experience/Effects.lua). Layers run side by side; delays put them in order; `chain` carries a travelling recipe on
-- to the next anchor. Decorative only, within the preset's budget, and nothing here is made until something plays.
--
--   F.Define(id, recipe)    recipe = { name, travel = true, provisional = "what is stand-in art", layers = { layer... } }
--   layer = { art, path = "stay"|"perimeter"|"burst"|"rise"|"travel", at = "from"|"to", count, delay, stagger, life,
--             size = { from, to } (times the unit), alpha, fade = "out"|"there"|"hold", particle, moves, blend, color,
--             lift, spread, fall, spin, flip, lag, arrives = true (says when its first sprite lands) }
--   F.Play(id, { from, to, at, fallback, unit, color, scale, intensity, duration, alpha, key, chain = { ids },
--                onStart, onArrive(toId), onDone(finished) }) -> handle, or nil and why ("off", "budget", "from", "to")
--   F.Pause(handle, on)   F.Rate(handle, k)   F.Cancel(handle)

local R = TwichUI
local X = R.Experience
local N, M, F = X.Anchors, X.Motion, X.Effects

local EMBER, GLOW, RING, DUST = [[media\echoes\VFXEmber_64.tga]], [[media\echoes\VFXInnerRadiance_128.tga]],
    [[media\echoes\VFXHalo_128.tga]], [[media\echoes\VFXDustCluster_128.tga]]
local COIN = [[Interface\MoneyFrame\UI-GoldIcon]]
local random, sin, cos, pi, abs, max, min = math.random, math.sin, math.cos, math.pi, math.abs, math.max, math.min

F.RECIPES, F.ORDER = {}, {}
function F.Define(id, recipe)
    if type(id) ~= "string" or type(recipe) ~= "table" or type(recipe.layers) ~= "table" then return false end
    if not F.RECIPES[id] then F.ORDER[#F.ORDER + 1] = id end
    F.RECIPES[id] = recipe
    return true
end

F.Define("ready.flare", { name = "Flare of light", layers = {
    { art = RING, path = "stay", life = 0.45, size = { 1.35, 2.5 }, alpha = 0.95, fade = "out", moves = true },
    { art = RING, path = "stay", delay = 0.08, life = 0.4, size = { 1.2, 1.9 }, alpha = 0.6, fade = "out", moves = true },
    { art = GLOW, path = "stay", life = 0.3, size = { 1.9, 2.2 }, alpha = 0.15, fade = "there" },
} })
F.Define("ready.sparks", { name = "Forge sparks", layers = {
    { art = EMBER, path = "burst", count = 10, stagger = 0.012, life = 0.6, size = { 0.48, 0.16 }, alpha = 1, fade = "out",
        spread = 0.75, fall = 0.55, particle = true, moves = true },
    { art = RING, path = "stay", life = 0.25, size = { 1.25, 1.6 }, alpha = 0.5, fade = "out", moves = true },
} })
F.Define("ready.mist", { name = "Cooling steam", layers = {
    { art = DUST, path = "rise", count = 4, stagger = 0.09, life = 0.95, size = { 0.85, 1.7 }, alpha = 0.6, fade = "there",
        lift = 0.85, spread = 0.3, particle = true, moves = true, blend = "BLEND", color = { 0.82, 0.80, 0.76 } },
} })
F.Define("ability", { name = "Ability: forge burst", provisional = "ring, glow and ember are borrowed Echoes art", layers = {
    { art = GLOW, path = "stay", life = 0.8, size = { 1.8, 2.3 }, alpha = 0.6, fade = "there" },
    { art = RING, path = "stay", delay = 0.1, life = 0.5, size = { 1.1, 3 }, alpha = 0.9, fade = "out", moves = true },
    { art = EMBER, path = "perimeter", count = 7, lag = 0.025, delay = 0.05, life = 0.6, size = { 0.45, 0.3 }, alpha = 1,
        fade = "hold", particle = true, moves = true },
    { art = EMBER, path = "burst", count = 10, delay = 0.55, stagger = 0.01, life = 0.5, size = { 0.26, 0.08 }, alpha = 1,
        fade = "out", spread = 0.9, fall = 0.4, particle = true, moves = true },
} })
F.Define("coins", { name = "Flying coins", travel = true, provisional = "the game's gold coin icon; trail ember", layers = {
    { art = COIN, path = "travel", count = 7, stagger = 0.07, life = 0.75, size = { 0.5, 0.42 }, alpha = 1, fade = "hold",
        lift = 0.28, spread = 0.18, flip = 2.5, spin = 0.5, particle = true, moves = true, blend = "BLEND",
        color = { 1, 1, 1 }, arrives = true },
    { art = EMBER, path = "travel", count = 7, stagger = 0.07, delay = 0.05, life = 0.75, size = { 0.48, 0.26 }, alpha = 0.65,
        fade = "hold", lift = 0.28, particle = true, moves = true },
    { art = GLOW, path = "stay", at = "to", delay = 0.7, life = 0.75, size = { 1.6, 2.4 }, alpha = 0.7, fade = "there" },
} })
F.Define("orb", { name = "Holy orb", travel = true, provisional = "orb and trail are borrowed Echoes art", layers = {
    { art = GLOW, path = "travel", life = 0.8, size = { 0.95, 0.95 }, alpha = 0.95, fade = "hold", lift = 0.2,
        particle = true, moves = true, arrives = true },
    { art = EMBER, path = "travel", count = 8, lag = 0.03, life = 0.8, size = { 0.5, 0.18 }, alpha = 0.8, fade = "hold",
        lift = 0.2, particle = true, moves = true },
    { art = RING, path = "stay", at = "to", delay = 0.78, life = 0.45, size = { 0.9, 2.4 }, alpha = 0.9, fade = "out",
        moves = true },
    { art = GLOW, path = "stay", at = "to", delay = 0.74, life = 0.6, size = { 1.5, 2 }, alpha = 0.6, fade = "there" },
} })
F.Define("progress", { name = "Progression energy", travel = true, provisional = "embers only; no final art", layers = {
    { art = EMBER, path = "travel", count = 14, stagger = 0.035, life = 0.7, size = { 0.55, 0.32 }, alpha = 0.95,
        fade = "hold", lift = 0.22, spread = 0.3, particle = true, moves = true, arrives = true },
    { art = GLOW, path = "stay", at = "to", delay = 0.7, life = 0.8, size = { 0.9, 1.6 }, alpha = 0.75, fade = "there" },
} })

local keyed = {}
local layer_ = {}

local function Fade(kind, t)
    if kind == "there" then return sin(pi * t) end
    if kind == "hold" then return min(1, t * 8) * min(1, (1 - t) * 6) end
    return (1 - t) * min(1, t * 12)
end

-- a point on the edge of a square of half side h, u in turns
local function Edge(u, h)
    u = u % 1 * 4
    local s = u % 1 * 2 - 1
    if u < 1 then return s * h, h elseif u < 2 then return h, -s * h elseif u < 3 then return -s * h, -h end
    return -h, s * h
end

local function Draw(handle, time)
    local unit, scale = handle.unit, handle.scale
    for _, p in ipairs(handle.sprites) do
        local l, texture = p.layer, p.texture
        local t = (time - p.start) / l.life
        if t < 0 or t > 1 then
            texture:SetAlpha(0)
        else
            local at = l.at == "to" and handle.to or handle.from
            local size = unit * scale * (l.size[1] + (l.size[2] - l.size[1]) * t)
            local x, y = at.x, at.y
            if l.path == "travel" then
                local from, to = handle.from, handle.to
                local k = M.EASE.inout(t)
                local mx = (from.x + to.x) / 2 + p.a * unit
                local my = (from.y + to.y) / 2 + abs(to.x - from.x) * (l.lift or 0.25) + p.b * unit * 3
                x, y = M.Curve(from.x, mx, to.x, k), M.Curve(from.y, my, to.y, k)
            elseif l.path == "burst" then
                local ex, ey = Edge(p.u, at.width / 2)
                local out = M.EASE.out(t) * (l.spread or 0.7) * unit * (0.6 + p.b)
                local length = max(1, (ex * ex + ey * ey) ^ 0.5)
                x, y = x + ex + ex / length * out, y + ey + ey / length * out - (l.fall or 0) * unit * t * t
            elseif l.path == "rise" then
                x = x + p.a * unit + sin((t + p.u) * pi * 2) * (l.spread or 0.2) * unit * 0.4
                y = y + at.height * 0.45 + t * (l.lift or 0.7) * unit
            elseif l.path == "perimeter" then
                local ex, ey = Edge(M.EASE.inout(t) * 1.25 - p.index * (l.lag or 0.03), at.width / 2)
                x, y = x + ex, y + ey
                size = size * (1 - (p.index - 1) / (l.count or 1) * 0.7)
            end
            local w = size
            if l.flip then w = size * max(0.12, abs(cos(t * pi * 2 * l.flip + p.u * pi))) end
            texture:SetSize(w, size)
            if l.spin then texture:SetRotation((p.b - 0.5) * l.spin + sin(t * pi * 2 + p.u * 6) * l.spin * 0.3) end
            texture:ClearAllPoints()
            texture:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
            local trail = l.path == "travel" and l.lag and (1 - (p.index - 1) / (l.count or 1) * 0.75) or 1
            texture:SetAlpha(min(1, (l.alpha or 1) * Fade(l.fade, t) * trail * handle.intensity))
        end
        if l.arrives and not handle.arrived and t >= 1 then
            handle.arrived = true
            if handle.onArrive then handle.onArrive(handle.toId) end
        end
    end
end

local function Point(place, fallback)
    if type(place) == "table" then return place end
    if not place then return nil end
    local chain = { place }
    for _, id in ipairs(fallback or {}) do chain[#chain + 1] = id end
    return N.First(chain)
end

function F.Play(id, opts)
    local recipe = F.RECIPES[id]
    if not recipe then return nil, "unknown" end
    local view = X.Resolve()
    if not view.decorative then F.stats.off = F.stats.off + 1 return nil, "off" end
    local from = Point(opts.from or opts.at)
    local to, toId = Point(opts.to, opts.fallback)
    if not from then F.stats.missing = F.stats.missing + 1 return nil, "from" end
    if recipe.travel and not to then F.stats.missing = F.stats.missing + 1 return nil, "to" end
    if recipe.travel and view.travel == 0 then
        F.Highlight(to, opts.color)
        if opts.onArrive then opts.onArrive(toId or opts.to) end
        return nil, "off"
    end
    if opts.key and keyed[opts.key] then F.Cancel(keyed[opts.key]) end   -- a new one interrupts the old
    local effects, travelling = F.Running()
    if effects >= view.effects or (recipe.travel and travelling >= view.travel) then
        F.stats.budget = F.stats.budget + 1
        return nil, "budget"
    end
    -- the layers that may play now, and how thinly the particles must be spread to stay within the preset's number
    local need, count = 0, 0
    for _, l in ipairs(recipe.layers) do
        layer_[l] = not (view.reduced and l.moves) and not (l.particle and view.particles == 0)
        if layer_[l] and l.particle then need = need + (l.count or 1) end
    end
    local left = view.particles - F.Particles()
    if need > 0 and left < need * 0.4 then F.stats.budget = F.stats.budget + 1 return nil, "budget" end
    local thin = need > left and left / need or 1
    local unit = opts.unit or from.width
    local handle = { kind = recipe.travel and "travel" or "light", recipe = id, textures = {}, sprites = {}, particles = 0,
        from = from, to = to or from, toId = toId or opts.to, unit = unit, scale = opts.scale or 1,
        intensity = min(1.5, opts.intensity or 1) * min(1, view.illumination) * (opts.alpha or 1),
        onArrive = opts.onArrive, onDone = opts.onDone, chain = opts.chain, opts = opts, key = opts.key }
    local color = opts.color or { X.Light("champagne") }
    local total = 0
    for _, l in ipairs(recipe.layers) do
        if layer_[l] then
            local n = l.count or 1
            if l.particle then n = max(1, math.floor(n * thin)) end
            for i = 1, n do
                local texture = F.Take(l.art, l.color or color, unit, l.blend)
                if not texture then break end
                handle.textures[#handle.textures + 1] = texture
                if l.particle then handle.particles = handle.particles + 1 end
                local start = (l.delay or 0) + (i - 1) * (l.stagger or 0)
                handle.sprites[#handle.sprites + 1] = { layer = l, texture = texture, start = start, index = i,
                    u = (i - 1) / n + random() * 0.08, a = (random() - 0.5) * (l.spread or 0), b = random() }
                total = max(total, start + l.life + (l.lag or 0) * n)
                count = count + 1
            end
        end
    end
    if count == 0 then return nil, "off" end
    F.Keep(handle)
    if opts.key then keyed[opts.key] = handle end
    if opts.onStart then opts.onStart() end
    local seconds = total * (opts.duration or 1)
    local rate = total / seconds
    M.Play(handle, "recipe", { from = 0, to = 1, duration = seconds, ease = "linear", rank = M.RANK.decorative,
        apply = function(_, p) Draw(handle, p * seconds * rate) end,
        done = function(_, finished)
            if handle.key and keyed[handle.key] == handle then keyed[handle.key] = nil end
            F.Drop(handle)
            if handle.onDone then handle.onDone(finished) end
            local chain = handle.chain
            if finished and chain and chain[1] then
                local following = {}
                for key, value in pairs(handle.opts) do following[key] = value end
                following.from, following.to = handle.toId, chain[1]
                following.chain = {}
                for i = 2, #chain do following.chain[i - 1] = chain[i] end
                F.Play(id, following)
            end
        end })
    return handle
end

function F.Pause(handle, on) M.Pause(handle, "recipe", on) end
function F.Rate(handle, k) M.Rate(handle, "recipe", k) end
