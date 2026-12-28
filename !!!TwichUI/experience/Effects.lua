-- The Living Forge: the pool every effect draws from, and the list of what is in flight. Pooled textures on one
-- click-through layer of TwichUI's own. Decorative only: nothing the player needs is ever drawn here, and nothing here is
-- made while there is nothing to show. What is drawn, and how, is experience/Recipes.lua.
--
--   F.Take(assetSpec, color, size, blend) / F.Keep(handle) / F.Drop(handle)
--   F.Cancel(handle) / F.CancelAll() / F.Raise(strata)
--   F.Stats()

local R = TwichUI
local X = R.Experience
local M = X.Motion
local F = {}
X.Effects = F

local layer, previewLayer
local pool, made, inUse = {}, 0, 0
local parents = {}
local masks, masked = {}, {}   -- [texture] = its mask, made once; on it now
local WHITE = { 1, 1, 1 }
local live = {}
F.stats = { travelled = 0, highlighted = 0, cancelled = 0, budget = 0, off = 0, missing = 0, peak = 0, misses = 0 }

local function MakeLayer(name, strata)
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetAllPoints(UIParent)
    frame:SetFrameStrata(strata)
    frame:EnableMouse(false)
    return frame
end

local function Layer(preview)
    if preview then
        previewLayer = previewLayer or MakeLayer(nil, "TOOLTIP")
        return previewLayer
    end
    layer = layer or MakeLayer("TwichUIEffectsLayer", "HIGH")
    return layer
end

-- A preview inside a window of TwichUI's own draws above it; nil puts the layer back over gameplay. A window that comes
-- to the front when clicked outranks everything else in its own strata, so a preview asks for a strata above it.
function F.Raise(strata)
    Layer():SetFrameStrata(strata or "HIGH")
end

-- a sprite of an asset (experience/Assets.lua) from the pool
local function Take(spec, color, size, blend, preview, surface, sublevel)
    local texture = table.remove(pool)
    local host = surface or Layer(preview)
    if not texture then
        if made >= X.HARD_LIMIT then F.stats.misses = F.stats.misses + 1 return nil end
        made = made + 1
        texture = host:CreateTexture(nil, "ARTWORK")
        parents[texture] = host
    elseif parents[texture] ~= host then
        texture:SetParent(host)
        parents[texture] = host
        if masks[texture] then masks[texture]:SetParent(host) end
    end
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(not surface) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(surface and 0 or .5) end
    if texture.SetDrawLayer then texture:SetDrawLayer(surface and "BACKGROUND" or "ARTWORK", sublevel or 0) end
    texture:SetBlendMode(blend or spec.blend or "ADD")
    inUse = inUse + 1
    if inUse > F.stats.peak then F.stats.peak = inUse end
    texture:SetTexture(X.Assets.Path(spec))
    if spec.sheet then texture:SetTexCoord(X.Assets.Coords(spec.sheet, 0)) end
    if spec.mask and texture.AddMaskTexture and host.CreateMaskTexture then
        local mask = masks[texture] or host:CreateMaskTexture()
        masks[texture] = mask
        mask:SetTexture(spec.mask:find("^Interface") and spec.mask or R.PATH .. spec.mask, "CLAMPTOBLACKADDITIVE",
            "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(texture)
        texture:AddMaskTexture(mask)
        masked[texture] = mask
    end
    if spec.tint == false then color = WHITE end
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
    texture:SetTexCoord(0, 1, 0, 1)
    if masked[texture] then texture:RemoveMaskTexture(masked[texture]) masked[texture] = nil end
    texture:SetTexture(nil)
    texture:ClearAllPoints()
    inUse = inUse - 1
    pool[#pool + 1] = texture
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

-- What experience/Recipes.lua builds on: the same pool, the same list of what is in flight.
F.Take, F.Drop = Take, Drop
-- Shape-local layers share the global pool and are released with their recipe.
function F.SurfaceTexture(handle, host, index, key, sublevel)
    local slot = handle.slots[index]
    if not key then
        if slot then slot.texture:Hide() end
        return
    end
    local spec = X.Assets.Get(key)
    if not spec then return end
    if not slot then
        local texture = Take(spec, WHITE, 1, nil, nil, host, sublevel)
        if not texture then return end
        handle.textures[#handle.textures + 1] = texture
        slot = { texture = texture, key = key }
        handle.slots[index] = slot
    elseif slot.key ~= key then
        slot.texture:SetTexture(X.Assets.Path(spec))
        slot.key = key
    end
    return slot.texture
end

function F.Keep(handle)
    live[handle] = true
    if handle.kind == "travel" then F.stats.travelled = F.stats.travelled + 1 else F.stats.highlighted = F.stats.highlighted + 1 end
end
function F.Running()
    return Busy("travel") + Busy("light"), Busy("travel")
end
function F.Each(fn)
    for handle in pairs(live) do fn(handle) end
end
function F.Particles()
    local n = 0
    for handle in pairs(live) do n = n + (handle.particles or (handle.kind == "travel" and #handle.textures) or 0) end
    return n
end

function F.Cancel(handle)
    if not handle then return end
    handle.stopped = true   -- ends a sequence or chain even between two of its parts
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
