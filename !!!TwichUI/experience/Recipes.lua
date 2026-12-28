-- The Living Forge: composed effects. A recipe is data: layers of pooled sprites, each with its own start, life, path
-- and transform, all driven by one tween on the shared engine (experience/Motion.lua) from the shared pool
-- (experience/Effects.lua). Layers run side by side; delays put them in order; `chain` carries a travelling recipe on
-- to the next anchor; F.Sequence runs one recipe after another. Art is named by asset id (experience/Assets.lua), never
-- by file. Decorative only, within the preset's budget, and nothing here is made until something plays.
-- docs/living-forge-effects.md lists every recipe (tools/living_forge_catalog.lua writes it).
--
--   F.Define(id, { name, description, status = "experimental"|"candidate"|"approved", travel, follow,
--                  cues = { { at = seconds|"start"|"arrive", category, sound } }, layers = { layer... } })
--   layer = { name, art = assetId, use = particleId, path = "stay"|"perimeter"|"burst"|"rise"|"travel"|"arc", at = "from"|"to",
--             count, delay, stagger, life, size = { from, to } (times the unit), alpha = n|{ from, to },
--             fade = "out"|"there"|"hold", particle, moves, blend, color, lift, spread, fall, spin, flip, lag,
--             rotate = { from, to } (radians), move = { x0, y0, x1, y1 } (units), stretch = { wide, tall },
--             arc = { start turn, turns swept, x radius, y radius }, cycles (turns of a sprite sheet), arrives }
--   F.Particle(id, layer fields)       a named emitter a layer takes with use = id; the layer's own fields win
--   F.Play(id, { from, to, at, fallback, unit, color, scale, intensity, duration, alpha, key, owner, module,
--                chain = { ids }, follow = false, without = { [layer] = true }, art = { [assetId] = otherId },
--                sounds = { [category] = name }, silent, preview, previewTime, previewReduced, onStart, onArrive(toId), onDone(finished) })
--        -> handle, or nil and why ("unknown", "off", "budget", "from", "to")
--   F.Sequence({ { id, opts }, ... }) -> handle; the next starts when the one before finishes
--   F.StandIn(id)                      the recipe's art that is not final
--   F.Highlight(place, color)          a place: an anchor id, or { x, y, width, height }
--   F.Pause(handle, on)   F.Rate(handle, k)   F.Cancel(handle)   F.CancelOwner(owner)   F.Cost(id)

local R = TwichUI
local X = R.Experience
local N, M, F, S = X.Anchors, X.Motion, X.Effects, X.Assets

local random, sin, cos, pi, abs, max, min, floor = math.random, math.sin, math.cos, math.pi, math.abs, math.max, math.min,
    math.floor

F.RECIPES, F.ORDER, F.PARTICLES = {}, {}, {}
F.STATUS = { experimental = true, candidate = true, approved = true }
function F.Particle(id, config)
    if type(id) ~= "string" or type(config) ~= "table" then return false end
    F.PARTICLES[id] = config
    return true
end
function F.Define(id, recipe)
    if type(id) ~= "string" or type(recipe) ~= "table" or type(recipe.layers) ~= "table" then return false end
    recipe.status = recipe.status or "experimental"
    if not F.STATUS[recipe.status] then return false end
    for _, layer in ipairs(recipe.layers) do
        local config = layer.use and F.PARTICLES[layer.use]
        if config then for key, value in pairs(config) do if layer[key] == nil then layer[key] = value end end end
        if not (layer.art and layer.life and layer.size and layer.path) then return false end
        if layer.path == "arc" and not (layer.arc and #layer.arc == 4) then return false end
    end
    if not F.RECIPES[id] then F.ORDER[#F.ORDER + 1] = id end
    F.RECIPES[id] = recipe
    return true
end

F.Particle("spark.burst", { art = "ember", path = "burst", particle = true, moves = true, fade = "out" })
F.Particle("steam.rise", { art = "smoke", path = "rise", particle = true, moves = true, fade = "there", blend = "BLEND",
    color = { 0.82, 0.80, 0.76 } })
F.Particle("trail.follow", { art = "ember", path = "travel", particle = true, moves = true, fade = "hold" })

F.Define("highlight", { name = "Highlight", description = "one soft light on a place", layers = {
    { art = "glow", path = "stay", life = 0.45, size = { 1.8, 1.8 }, alpha = 0.85, fade = "there" },
} })
F.Define("spark", { name = "Travelling spark", travel = true, description = "a spark and its trail between two anchors", layers = {
    { use = "trail.follow", count = 5, lag = 0.045, life = 0.7, size = { 0.55, 0.55 }, alpha = 1, lift = 0.25, arrives = true },
    { art = "glow", path = "stay", at = "to", delay = 0.7, life = 0.45, size = { 1.8, 1.8 }, alpha = 0.85, fade = "there" },
} })
F.Define("ready.flare", { name = "Flare of light", status = "candidate", description = "two rings and a light as a button comes ready",
    layers = {
    { art = "ring", path = "stay", life = 0.45, size = { 1.35, 2.5 }, alpha = 0.95, fade = "out", moves = true },
    { art = "ring", path = "stay", delay = 0.08, life = 0.4, size = { 1.2, 1.9 }, alpha = 0.6, fade = "out", moves = true },
    { art = "glow", path = "stay", life = 0.3, size = { 1.9, 2.2 }, alpha = 0.15, fade = "there" },
} })
F.Define("ready.sparks", { name = "Forge sparks", status = "candidate", description = "sparks off a button as it comes ready",
    layers = {
    { use = "spark.burst", count = 10, stagger = 0.012, life = 0.6, size = { 0.48, 0.16 }, alpha = 1, spread = 0.75, fall = 0.55 },
    { art = "ring", path = "stay", life = 0.25, size = { 1.25, 1.6 }, alpha = 0.5, fade = "out", moves = true },
} })
F.Define("ready.mist", { name = "Cooling steam", status = "candidate", description = "steam lifting from a button as it comes ready",
    layers = {
    { use = "steam.rise", count = 4, stagger = 0.09, life = 0.95, size = { 0.85, 1.7 }, alpha = 0.6, lift = 0.85, spread = 0.3 },
} })
F.Define("ability", { name = "Ability: forge burst", description = "light, ring, a sweep of the border, then sparks", layers = {
    { art = "glow", path = "stay", life = 0.8, size = { 1.8, 2.3 }, alpha = 0.6, fade = "there" },
    { art = "ring", path = "stay", delay = 0.1, life = 0.5, size = { 1.1, 3 }, alpha = 0.9, fade = "out", moves = true },
    { art = "ember", path = "perimeter", count = 7, lag = 0.025, delay = 0.05, life = 0.6, size = { 0.45, 0.3 }, alpha = 1,
        fade = "hold", particle = true, moves = true },
    { use = "spark.burst", count = 10, delay = 0.55, stagger = 0.01, life = 0.5, size = { 0.26, 0.08 }, alpha = 1,
        spread = 0.9, fall = 0.4 },
} })
F.Define("coins", { name = "Flying coins", travel = true, description = "coins flip from a source to the gold display",
    cues = { { at = "arrive", category = "confirm" } }, layers = {
    { art = "coin", path = "travel", count = 7, stagger = 0.07, life = 0.75, size = { 0.5, 0.42 }, alpha = 1, fade = "hold",
        lift = 0.28, spread = 0.18, cycles = 2.5, particle = true, moves = true, arrives = true },
    { use = "trail.follow", count = 7, stagger = 0.07, delay = 0.05, life = 0.75, size = { 0.48, 0.26 }, alpha = 0.65, lift = 0.28 },
    { art = "glow", path = "stay", at = "to", delay = 0.7, life = 0.75, size = { 1.6, 2.4 }, alpha = 0.7, fade = "there" },
} })
F.Define("orb", { name = "Holy orb", travel = true, description = "an orb crosses between anchors and bursts where it lands",
    layers = {
    { art = "orb", path = "travel", life = 0.8, size = { 0.95, 0.95 }, alpha = 0.95, fade = "hold", lift = 0.2,
        particle = true, moves = true, arrives = true },
    { use = "trail.follow", count = 8, lag = 0.03, life = 0.8, size = { 0.5, 0.18 }, alpha = 0.8, lift = 0.2 },
    { art = "ring", path = "stay", at = "to", delay = 0.78, life = 0.45, size = { 0.9, 2.4 }, alpha = 0.9, fade = "out",
        moves = true },
    { art = "glow", path = "stay", at = "to", delay = 0.74, life = 0.6, size = { 1.5, 2 }, alpha = 0.6, fade = "there" },
} })
F.Define("progress", { name = "Progression energy", travel = true, description = "a stream of embers into a progress bar",
    layers = {
    { use = "trail.follow", count = 14, stagger = 0.035, life = 0.7, size = { 0.55, 0.32 }, alpha = 0.95, lift = 0.22,
        spread = 0.3, arrives = true },
    { art = "glow", path = "stay", at = "to", delay = 0.7, life = 0.8, size = { 0.9, 1.6 }, alpha = 0.75, fade = "there" },
} })

-- the most sprites one playing of a recipe takes, how many of them are particles, and how long it lasts
function F.Cost(id)
    local recipe = F.RECIPES[id]
    if not recipe then return nil end
    local sprites, particles, seconds = 0, 0, 0
    for _, l in ipairs(recipe.layers) do
        local n = l.count or 1
        sprites = sprites + n
        if l.particle then particles = particles + n end
        seconds = max(seconds, (l.delay or 0) + (n - 1) * (l.stagger or 0) + l.life + (l.lag or 0) * n)
    end
    return sprites, particles, seconds
end

-- a recipe as text that F.Define takes back, with any layers left out and art put in
local ORDER = { "name", "art", "use", "path", "at", "count", "delay", "stagger", "life", "size", "alpha", "fade", "particle",
    "moves", "blend", "color", "lift", "spread", "fall", "spin", "flip", "lag", "rotate", "move", "stretch", "arc", "cycles", "arrives" }
local function Text(value)
    if type(value) == "string" then return ("%q"):format(value) end
    if type(value) ~= "table" then return tostring(value) end
    local out = {}
    for i, v in ipairs(value) do out[i] = Text(v) end
    if #value == 0 then
        local keys = {}
        for key in pairs(value) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do out[#out + 1] = key .. " = " .. Text(value[key]) end
    end
    return "{ " .. table.concat(out, ", ") .. " }"
end
function F.Export(id, opts)
    local recipe = F.RECIPES[id]
    if not recipe then return nil end
    opts = opts or {}
    local lines = { ("F.Define(%q, { name = %q, status = %q%s, layers = {"):format(id, recipe.name or id, recipe.status,
        recipe.travel and ", travel = true" or "") }
    for i, l in ipairs(recipe.layers) do
        if not (opts.without and opts.without[i]) then
            local fields = {}
            for _, key in ipairs(ORDER) do
                local value = l[key]
                if key == "art" then value = opts.art and opts.art[value] or value end
                if value ~= nil and key ~= "use" then fields[#fields + 1] = key .. " = " .. Text(value) end
            end
            lines[#lines + 1] = "    { " .. table.concat(fields, ", ") .. " },"
        end
    end
    lines[#lines + 1] = recipe.cues and ("}, cues = " .. Text(recipe.cues) .. " })") or "} })"
    return table.concat(lines, "\n")
end

-- which of a recipe's pictures are not final, in order of use
function F.StandIn(id)
    local out, seen = {}, {}
    for _, l in ipairs(F.RECIPES[id] and F.RECIPES[id].layers or {}) do
        local spec = S.LIST[l.art]
        if not seen[l.art] and spec and (spec.status == "provisional" or spec.status == "missing") then
            seen[l.art] = true
            out[#out + 1] = l.art
        end
    end
    return out
end

local keyed = {}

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

local function Cue(handle, cue)
    if handle.opts.silent then return end
    local sounds = handle.opts.sounds
    X.Audio.Play(cue.category, sounds and sounds[cue.category] or cue.sound, handle.opts.module)
end
local function Cues(handle, time)
    local cues = handle.cues
    if not cues then return end
    for i, cue in ipairs(cues) do
        local due = cue.at == "start" or (cue.at == "arrive" and handle.arrived) or (type(cue.at) == "number" and time >= cue.at)
        if due and not handle.cued[i] then
            handle.cued[i] = true
            Cue(handle, cue)
        end
    end
end

-- an anchor that moves takes the effect with it; one that goes away leaves it aimed where it last was
local function Follow(handle)
    if handle.followFrom then handle.from = N.Resolve(handle.followFrom) or handle.from end
    if handle.followTo then handle.to = N.Resolve(handle.followTo) or handle.to end
end

local function Draw(handle, time)
    Follow(handle)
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
            elseif l.path == "arc" then
                local arc = l.arc
                local angle = (arc[1] + arc[2] * M.EASE.out(t) + p.u) * 2 * pi
                x, y = x + cos(angle) * arc[3] * unit, y + sin(angle) * arc[4] * unit
            end
            if l.move then
                x = x + (l.move[1] + (l.move[3] - l.move[1]) * t) * unit
                y = y + (l.move[2] + (l.move[4] - l.move[2]) * t) * unit
            end
            local w, h = size, size
            if l.stretch then w, h = w * l.stretch[1], h * l.stretch[2] end
            local sheet = p.sheet
            if sheet then
                local frame = S.Frame(sheet, t * l.life, l.life, l.cycles)
                if frame ~= p.frame then
                    p.frame = frame
                    texture:SetTexCoord(S.Coords(sheet, frame))
                end
            elseif l.flip then
                w = w * max(0.12, abs(cos(t * pi * 2 * l.flip + p.u * pi)))   -- a flip the picture cannot draw itself
            end
            texture:SetSize(w, h)
            if (l.spin or l.rotate) and not sheet then   -- turning a sheet's frame would pull in its neighbours
                local angle = 0
                if l.rotate then angle = l.rotate[1] + (l.rotate[2] - l.rotate[1]) * t end
                if l.spin then angle = angle + (p.b - 0.5) * l.spin + sin(t * pi * 2 + p.u * 6) * l.spin * 0.3 end
                texture:SetRotation(angle)
            end
            texture:ClearAllPoints()
            texture:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
            local trail = l.path == "travel" and l.lag and (1 - (p.index - 1) / (l.count or 1) * 0.75) or 1
            local alpha = l.alpha or 1
            if type(alpha) == "table" then alpha = alpha[1] + (alpha[2] - alpha[1]) * t end
            texture:SetAlpha(min(1, alpha * Fade(l.fade, t) * trail * handle.intensity))
        end
        if l.arrives and not handle.arrived and t >= 1 then
            handle.arrived = true
            if handle.onArrive then handle.onArrive(handle.toId) end
        end
    end
    Cues(handle, time)
end

local function Point(place, fallback)
    if type(place) == "table" then return place end
    if not place then return nil end
    local chain = { place }
    for _, id in ipairs(fallback or {}) do chain[#chain + 1] = id end
    return N.First(chain)
end

-- with nothing travelling, the destination still answers, and what hangs on the arrival still happens
local function Answer(recipe, to, toId, opts)
    F.Highlight(to, opts.color)
    for _, cue in ipairs(recipe.cues or {}) do
        if cue.at == "arrive" then Cue({ opts = opts }, cue) end
    end
    if opts.onArrive then opts.onArrive(toId) end
end

local playable, art = {}, {}

F.Define("databars.awakening", { name = "Forged Awakening", status = "experimental",
    description = "Paired shoulder light and an inward seam reveal on a wide instrument surface", surface = true, layers = {
        { art = "databars.awakening.kindle_point", path = "surface", life = .30, size = { 1, 1 }, count = 2 },
        { art = "databars.awakening.rim_sweep_gradient", path = "surface", delay = .12, life = .44, size = { 1, 1 }, count = 2 },
        { art = "databars.awakening.reveal_veil", path = "surface", delay = .12, life = .38, size = { 1, 1 } },
        { art = "databars.awakening.filament_long", path = "surface", delay = .225, life = .625, size = { 1, 1 }, count = 2 },
        { art = "databars.awakening.micro_glint", path = "surface", delay = .33, life = .36, size = { 1, 1 } },
    },
})
local function Segment(time, first, last)
    return M.EASE.inout(max(0, min(1, (time - first) / (last - first))))
end
function F.AwakeningState(time)
    local swap = time >= .225
    return {
        time = time, incoming = swap,
        reading = swap and (.32 + .68 * Segment(time, .225, .48)) or (1 - .68 * Segment(time, .095, .225)),
        kindle = Segment(time, 0, .12) * (1 - Segment(time, .12, .30)),
        sweep = Segment(time, .12, .19) * (1 - Segment(time, .33, .56)),
        travel = Segment(time, .12, .33),
        veil = Segment(time, .12, .23) * (1 - Segment(time, .25, .50)),
        filament = Segment(time, .225, .36) * (1 - Segment(time, .42, .85)),
        resolve = Segment(time, .33, .50) * (1 - Segment(time, .50, .69)),
    }
end
-- Each of the three registered segments reuses two texture slots.
local obsidian = "databars.obsidian.awakening2"
local layers = {}
for _, part in ipairs({ "shoulder_left", "center", "shoulder_right" }) do
    local maps = {}
    for _, frame in ipairs(S.ObsidianFrames) do
        if frame[part] then maps[#maps + 1] = frame[part] end
    end
    layers[#layers + 1] = { art = maps[1], maps = maps, path = "surface", count = 2, life = .85, size = { 1, 1 } }
end
F.Define(obsidian, { name = "Forged Awakening II", status = "experimental", surface = true,
    description = "Paired pulses travel through the recessed Obsidian Forge channels", layers = layers })

function F.ObsidianState(time)
    local frames = S.ObsidianFrames
    local i = 2
    while i < #frames and time > frames[i].time do i = i + 1 end
    local previous, following = frames[i - 1], frames[i]
    local incoming = time >= .25
    return {
        time = time, incoming = incoming,
        reading = incoming and (.32 + .68 * Segment(time, .25, .42)) or (1 - .68 * Segment(time, .095, .25)),
        previous = previous, following = following, mix = Segment(time, previous.time, following.time),
    }
end

local ember = "databars.living-ember.v1"
local emberLayers = {}
for _, channel in ipairs({ "heat", "magic" }) do
    for _, part in ipairs(S.LivingEmberParts) do
        local maps = {}
        for _, frame in ipairs(S.LivingEmberFrames) do
            if frame[channel][part] then maps[#maps + 1] = frame[channel][part] end
        end
        emberLayers[#emberLayers + 1] = {
            art = maps[1], maps = maps, path = "surface", count = 2, life = 1.2, size = { 1, 1 },
        }
    end
end
local emberArt = "databars.living-ember."
local motes = {}
for i = 1, 4 do motes[i] = emberArt .. "ember_mote_0" .. i end
for _, sprite in ipairs({
    { "forge_shoulder_glint", 2 }, { "forge_core_glint", 1 },
    { "forge_wisp_left", 1 }, { "forge_wisp_right", 1 },
}) do
    emberLayers[#emberLayers + 1] = { art = emberArt .. sprite[1], path = "surface",
        count = sprite[2], life = 1.2, size = { 1, 1 } }
end
emberLayers[#emberLayers + 1] = { art = motes[1], maps = motes, path = "surface",
    count = 9, life = .51, delay = .26, stagger = .013, size = { .11, .14 }, particle = true }
F.Define(ember, { name = "Forged Awakening III", status = "experimental", surface = true,
    description = "Living Ember heats the metal, ignites and converges before cooling", layers = emberLayers })

function F.LivingEmberState(time)
    local frames = S.LivingEmberFrames
    local i = 2
    while i < #frames and time > frames[i].time do i = i + 1 end
    local previous, following = frames[i - 1], frames[i]
    local t = max(0, min(1, (time - previous.time) / (following.time - previous.time)))
    local mix = t * t * (3 - 2 * t)
    local incoming = time >= .32
    local function Opacity(key) return previous[key] * (1 - mix) + following[key] * mix end
    return {
        time = time, incoming = incoming, previous = previous, following = following, mix = mix,
        reading = incoming and (.28 + .72 * Segment(time, .32, .47)) or (1 - .72 * Segment(time, .17, .30)),
        shoulder = Opacity("shoulder"), core = Opacity("core"), wisp = Opacity("wisp"),
        drift = Segment(time, .30, .65), motes = motes,
    }
end

local tempered = "databars.tempered-awakening.v1"
local temperedLayers = {}
for _, part in ipairs(S.LivingEmberParts) do
    local maps = {}
    for _, frame in ipairs(S.TemperedFrames) do
        if frame[part] then maps[#maps + 1] = frame[part] end
    end
    temperedLayers[#temperedLayers + 1] = {
        art = maps[1], maps = maps, path = "surface", count = 2, life = 1.1, size = { 1, 1 },
    }
end
F.Define(tempered, { name = "Tempered Awakening", status = "experimental", surface = true,
    description = "A complete bronze bevel heats to cherry and copper before returning to rest", layers = temperedLayers })

function F.TemperedState(time)
    local frames = S.TemperedFrames
    local i = 2
    while i < #frames and time > frames[i].time do i = i + 1 end
    local previous, following = frames[i - 1], frames[i]
    local t = max(0, min(1, (time - previous.time) / (following.time - previous.time)))
    local incoming = time >= .325
    local reading = incoming and (.55 + .45 * Segment(time, .325, .44)) or (1 - .45 * Segment(time, .23, .325))
    return { time = time, incoming = incoming, reading = reading,
        previous = previous, following = following, mix = t * t * (3 - 2 * t) }
end

local function PlayOnSurface(id, opts)
    local view = opts.preview and opts.policy or X.Resolve(opts.module)
    if not opts.surface or not opts.owner or view.reduced or not view.decorative or view.illumination <= 0 then return nil, "off" end
    if F.Running() >= view.effects then return nil, "budget" end
    F.CancelOwner(opts.owner)
    local handle = { kind = "light", recipe = id, owner = opts.owner, textures = {} }
    local intensity = min(1, view.illumination) * (opts.intensity or 1)
    local sample = id == obsidian and F.ObsidianState or id == ember and F.LivingEmberState
        or id == tempered and F.TemperedState or F.AwakeningState
    local duration = id == ember and 1.2 or id == tempered and 1.1 or .85
    if id == ember then
        handle.slots = {}
        handle.particles = min(9, max(0, view.particles - F.Particles()))
        if F.Stats().inUse + 17 + handle.particles > X.HARD_LIMIT then return nil, "budget" end
    end
    if id == tempered then
        if F.Stats().inUse + 6 > X.HARD_LIMIT then return nil, "budget" end
        handle.slots = {}
    end
    handle.IsVisible = opts.visible
    local function Apply(time)
        local state = sample(time)
        if opts.without then
            for layer in pairs(opts.without) do
                if layer ~= "incoming" and layer ~= "reading" and layer ~= "time" then state[layer] = 0 end
            end
        end
        opts.surface(state, intensity, handle)
    end
    F.Keep(handle)
    if opts.preview and type(opts.previewTime) == "number" then
        Apply(max(0, min(duration, opts.previewTime)))
        handle.still = true
        handle.onDone = opts.onDone
        return handle
    end
    M.Play(handle, "recipe", { duration = duration * view.time / X.Resolve().time, ease = "linear", rank = M.RANK.environment,
        apply = function(_, value) Apply(X.Reduced() and duration or value * duration) end,
        done = function()
            F.Drop(handle)
            if opts.onDone then opts.onDone() end
        end })
    return handle
end

function F.Play(id, opts)
    local recipe = F.RECIPES[id]
    if not recipe then return nil, "unknown" end
    if recipe.surface then return PlayOnSurface(id, opts) end
    local view = opts.preview and opts.previewReduced and X.Compose(opts.module, nil, true) or X.Resolve(opts.module)
    local still = opts.preview and type(opts.previewTime) == "number" and not recipe.travel and not opts.chain
    -- with decoration off only a travelling recipe still goes on, to say it arrived
    if not view.decorative and not recipe.travel then F.stats.off = F.stats.off + 1 return nil, "off" end
    local source = opts.from or opts.at
    local from = Point(source)
    local to, toId = Point(opts.to, opts.fallback)
    toId = toId or (type(opts.to) == "string" and opts.to) or nil
    if recipe.travel then
        if not to then F.stats.missing = F.stats.missing + 1 return nil, "to" end
        if not from or view.travel == 0 then
            if not from then F.stats.missing = F.stats.missing + 1 end
            Answer(recipe, to, toId, opts)
            return nil, view.travel == 0 and "off" or "from"
        end
    elseif not from then
        F.stats.missing = F.stats.missing + 1
        return nil, "from"
    end
    if opts.key and keyed[opts.key] then F.Cancel(keyed[opts.key]) end   -- a new one interrupts the old
    local effects, travelling = F.Running()
    if effects >= view.effects or (recipe.travel and travelling >= view.travel) then
        F.stats.budget = F.stats.budget + 1
        return nil, "budget"
    end
    -- the layers that may play now, and how thinly the particles must be spread to stay within the preset's number
    local need, count = 0, 0
    for i, l in ipairs(recipe.layers) do
        art[i] = S.Get(opts.art and opts.art[l.art] or l.art)
        playable[i] = art[i] and not (opts.without and opts.without[i]) and not (view.reduced and l.moves)
            and not (l.particle and view.particles == 0) or false
        if playable[i] and l.particle then need = need + (l.count or 1) end
    end
    local left = view.particles - F.Particles()
    if need > 0 and left < need * 0.4 then F.stats.budget = F.stats.budget + 1 return nil, "budget" end
    local thin = need > left and left / need or 1
    local unit = opts.unit or from.width
    local follow = opts.follow ~= false and recipe.follow ~= false
    local handle = { kind = recipe.travel and "travel" or "light", recipe = id, textures = {}, sprites = {}, particles = 0,
        from = from, to = to or from, toId = toId, unit = unit, scale = opts.scale or 1,
        followFrom = follow and type(source) == "string" and source or nil,
        followTo = follow and to and type(toId) == "string" and toId or nil,
        intensity = min(1.5, opts.intensity or 1) * min(1, view.illumination) * (opts.alpha or 1),
        cues = recipe.cues, cued = recipe.cues and {} or nil, owner = opts.owner,
        onArrive = opts.onArrive, onDone = opts.onDone, chain = opts.chain, opts = opts, key = opts.key }
    local color = opts.color or { X.Light("champagne") }
    local total = 0
    for li, l in ipairs(recipe.layers) do
        if playable[li] then
            local n = l.count or 1
            -- Several independent one-sprite layers can each round up to one.
            if l.particle then n = min(left - handle.particles, max(1, floor(n * thin))) end
            for i = 1, n do
                local texture = F.Take(art[li], l.color or color, unit, l.blend, opts.preview)
                if not texture then break end
                handle.textures[#handle.textures + 1] = texture
                if l.particle then handle.particles = handle.particles + 1 end
                local start = (l.delay or 0) + (i - 1) * (l.stagger or 0)
                -- Native stills are repeatable and do not perturb the game's random sequence.
                local u, a, b = .04, (i * .37) % 1, (i * .67) % 1
                if not still then u, a, b = random() * .08, random(), random() end
                handle.sprites[#handle.sprites + 1] = { layer = l, texture = texture, sheet = art[li].sheet, start = start,
                    index = i, u = (i - 1) / n + u, a = (a - 0.5) * (l.spread or 0), b = b }
                total = max(total, start + l.life + (l.lag or 0) * n)
                count = count + 1
            end
        end
    end
    if count == 0 then return nil, "off" end
    F.Keep(handle)
    if opts.key then keyed[opts.key] = handle end
    if still then
        handle.still = true
        Draw(handle, max(0, min(total, opts.previewTime)))
        return handle
    end
    if opts.onStart then opts.onStart() end
    local seconds = total * (opts.duration or 1)
    if opts.preview and opts.previewReduced then seconds = min(seconds, .12 / view.time) end
    local rate = total / seconds
    M.Play(handle, "recipe", { from = 0, to = 1, duration = seconds, ease = "linear", rank = M.RANK.decorative,
        apply = function(_, p) Draw(handle, p * seconds * rate) end,
        done = function(_, finished)
            if handle.key and keyed[handle.key] == handle then keyed[handle.key] = nil end
            F.Drop(handle)
            if handle.onDone then handle.onDone(finished) end
            local chain = handle.chain
            if finished and not handle.stopped and chain and chain[1] then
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

local sequences = setmetatable({}, { __mode = "k" })
function F.Sequence(steps)
    local sequence = {}
    sequences[sequence] = true
    local function Go(n)
        local step = steps[n]
        if not step or sequence.stopped then sequence.current = nil return end
        local opts = {}
        for key, value in pairs(step[2] or {}) do opts[key] = value end
        opts.onDone = function(finished)
            if step[2] and step[2].onDone then step[2].onDone(finished) end
            if finished then Go(n + 1) end
        end
        sequence.owner = sequence.owner or opts.owner
        sequence.current = F.Play(step[1], opts)
    end
    Go(1)
    return sequence
end

function F.Highlight(place, color)
    local view = X.Resolve()
    local at = type(place) == "string" and N.Resolve(place) or type(place) == "table" and place or nil
    if not at then F.stats.missing = F.stats.missing + 1 return nil, "to" end
    return F.Play("highlight", { at = at, unit = max(at.width, at.height), color = color, intensity = view.flash })
end

local cancel = F.Cancel
function F.Cancel(handle)
    if handle and sequences[handle] then
        handle.stopped = true
        cancel(handle.current)
        handle.current = nil
        return
    end
    local onDone = handle and handle.still and handle.textures and handle.onDone
    cancel(handle)
    if handle and handle.still and handle.key and keyed[handle.key] == handle then keyed[handle.key] = nil end
    if onDone then onDone(false) end
end
function F.CancelOwner(owner)
    for sequence in pairs(sequences) do if sequence.owner == owner then F.Cancel(sequence) end end
    F.Each(function(handle) if handle.owner == owner then F.Cancel(handle) end end)
end

function F.Pause(handle, on) M.Pause(handle and handle.current or handle, "recipe", on) end
function F.Rate(handle, k) M.Rate(handle and handle.current or handle, "recipe", k) end
