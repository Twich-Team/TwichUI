-- The Living Forge: effects that travel between anchors or light a destination. Pooled textures on one click-through
-- layer of TwichUI's own, within the preset's budget. Decorative only: nothing the player needs is ever drawn here,
-- and nothing here is made while there is nothing to show.
--
--   F.Travel({ from = id, to = id, fallback = { ids }, color = { r, g, b }, size, duration, lift, trail, onArrive })
--        -> handle, or nil and why ("budget", "off", "from", "to")
--   F.Highlight(place, color)      place: an anchor id, or { x, y, width, height }
--   F.Cancel(handle) / F.CancelAll()
--   F.Stats()

local R = TwichUI
local X = R.Experience
local N, M = X.Anchors, X.Motion
local F = {}
X.Effects = F

local SPRITE, GLOW = [[media\echoes\VFXEmber_64.tga]], [[media\echoes\VFXInnerRadiance_128.tga]]
local layer
local pool, made, inUse = {}, 0, 0
local live = {}
F.stats = { travelled = 0, highlighted = 0, cancelled = 0, budget = 0, off = 0, missing = 0, peak = 0, misses = 0 }

local function Layer()
    if not layer then
        layer = CreateFrame("Frame", "TwichUIEffectsLayer", UIParent)
        layer:SetAllPoints(UIParent)
        layer:SetFrameStrata("HIGH")
        layer:EnableMouse(false)
    end
    return layer
end

-- A preview inside a window of TwichUI's own draws above it; nil puts the layer back over gameplay. A window that comes
-- to the front when clicked outranks everything else in its own strata, so a preview asks for a strata above it.
function F.Raise(strata)
    Layer():SetFrameStrata(strata or "HIGH")
end

local function Take(art, color, size, blend)
    local texture = table.remove(pool)
    if not texture then
        if made >= X.HARD_LIMIT then F.stats.misses = F.stats.misses + 1 return nil end
        made = made + 1
        texture = Layer():CreateTexture(nil, "ARTWORK")
    end
    texture:SetBlendMode(blend or "ADD")
    inUse = inUse + 1
    if inUse > F.stats.peak then F.stats.peak = inUse end
    texture:SetTexture(art:find("^Interface") and art or R.PATH .. art)
    texture:SetVertexColor(color[1], color[2], color[3])
    texture:SetSize(size, size)
    texture:SetAlpha(0)
    texture:ClearAllPoints()
    texture:Show()
    return texture
end
local function Give(texture)
    texture:Hide()
    texture:SetAlpha(1)
    texture:SetRotation(0)
    texture:SetVertexColor(1, 1, 1)   -- guardrail: allow local-style -- a pooled texture goes back untinted
    texture:SetTexture(nil)
    inUse = inUse - 1
    pool[#pool + 1] = texture
end
local function Put(texture, x, y)
    texture:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
end

local function Drop(handle)
    if not live[handle] then return end
    live[handle] = nil
    for _, texture in ipairs(handle.textures) do Give(texture) end
    handle.textures = nil
end

local function Busy(kind)
    local n = 0
    for handle in pairs(live) do if handle.kind == kind then n = n + 1 end end
    return n
end

local function Color(color)
    if color then return color end
    local r, g, b = X.Light("champagne")
    return { r, g, b }
end

-- What experience/Recipes.lua builds on: the same pool, the same list of what is in flight.
F.Take, F.Drop = Take, Drop
function F.Keep(handle)
    live[handle] = true
    if handle.kind == "travel" then F.stats.travelled = F.stats.travelled + 1 else F.stats.highlighted = F.stats.highlighted + 1 end
end
function F.Running()
    return Busy("travel") + Busy("light"), Busy("travel")
end
function F.Particles()
    local n = 0
    for handle in pairs(live) do n = n + (handle.particles or (handle.kind == "travel" and #handle.textures) or 0) end
    return n
end

function F.Highlight(place, color)
    local view = X.Resolve()
    if not view.decorative then F.stats.off = F.stats.off + 1 return nil, "off" end
    local at = type(place) == "string" and N.Resolve(place) or type(place) == "table" and place or nil
    if not at then F.stats.missing = F.stats.missing + 1 return nil, "to" end
    if Busy("light") + Busy("travel") >= view.effects then F.stats.budget = F.stats.budget + 1 return nil, "budget" end
    local size = math.max(at.width, at.height) * 1.8
    local texture = Take(GLOW, Color(color), size)
    if not texture then F.stats.budget = F.stats.budget + 1 return nil, "budget" end
    Put(texture, at.x, at.y)
    local handle = { kind = "light", textures = { texture } }
    live[handle] = true
    F.stats.highlighted = F.stats.highlighted + 1
    local strength = 0.85 * math.min(1, view.illumination * view.flash)
    M.Play(handle, "light", { from = 0, to = 1, duration = 0.45, ease = "linear", rank = M.RANK.decorative,
        apply = function(_, p) texture:SetAlpha(strength * M.EASE.there(p)) end,
        done = function() Drop(handle) end })
    return handle
end

function F.Travel(spec)
    local view = X.Resolve()
    local from = N.Resolve(spec.from)
    local to, toId
    local chain = { spec.to }
    for _, id in ipairs(spec.fallback or {}) do chain[#chain + 1] = id end
    to, toId = N.First(chain)
    if not to then F.stats.missing = F.stats.missing + 1 return nil, "to" end
    -- with no travel (reduced motion, Competitive, decorative off) or no source, only the destination answers
    if view.travel == 0 or not from then
        if not from then F.stats.missing = F.stats.missing + 1 end
        F.Highlight(to, spec.color)
        if spec.onArrive then spec.onArrive(toId) end
        return nil, view.travel == 0 and "off" or "from"
    end
    local parts = math.min(1 + (spec.trail or 4), view.particles)
    if Busy("travel") >= view.travel or inUse + parts > math.max(view.particles, view.effects) then
        F.stats.budget = F.stats.budget + 1
        return nil, "budget"
    end
    local color, size = Color(spec.color), spec.size or 22
    local handle = { kind = "travel", textures = {} }
    for i = 1, parts do
        local texture = Take(SPRITE, color, size * (1 - (i - 1) * 0.14))
        if not texture then break end
        handle.textures[i] = texture
    end
    if #handle.textures == 0 then F.stats.budget = F.stats.budget + 1 return nil, "budget" end
    live[handle] = true
    F.stats.travelled = F.stats.travelled + 1
    local lift = spec.lift or 0.25
    local mx, my = (from.x + to.x) / 2, (from.y + to.y) / 2 + math.abs(to.x - from.x) * lift
    M.Play(handle, "travel", { from = 0, to = 1, duration = spec.duration or 0.7, ease = "inout", moves = true,
        rank = M.RANK.decorative,
        apply = function(_, p)
            for i, texture in ipairs(handle.textures) do
                local t = math.max(0, p - (i - 1) * 0.045)
                Put(texture, M.Curve(from.x, mx, to.x, t), M.Curve(from.y, my, to.y, t))
                texture:SetAlpha(math.min(1, t * 8) * math.min(1, (1 - t) * 6) * (1 - (i - 1) * 0.18))
            end
        end,
        done = function(_, finished)
            Drop(handle)
            if finished then
                F.Highlight(to, spec.color)
                if spec.onArrive then spec.onArrive(toId) end
            end
        end })
    return handle
end

function F.Cancel(handle)
    if not live[handle] then return end
    F.stats.cancelled = F.stats.cancelled + 1
    handle.chain = nil
    M.Cancel(handle)
    Drop(handle)
end
function F.CancelAll()
    for handle in pairs(live) do F.Cancel(handle) end
end
function F.Stats()
    local out = { made = made, inUse = inUse, free = #pool, travel = Busy("travel"), light = Busy("light") }
    for key, value in pairs(F.stats) do out[key] = value end
    return out
end

X.OnChange(function() F.CancelAll() end)
