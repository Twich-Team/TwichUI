-- The Living Forge: named places on screen that an effect can start from or arrive at. A module registers its frame
-- under a stable id ("actionbar.bar1", "datatext.gold"); nobody else needs to know the frame.
--
--   N.Register(id, { owner, frame = f | get = fn() -> frame, point = "CENTER", meta })    again replaces
--   N.Unregister(id)  /  N.Release(owner)
--   N.Resolve(id) -> { x, y, width, height, scale } in UIParent units, or nil, "unknown"|"hidden"|"nowhere"
--   N.First({ id, id }) -> the first that resolves, and its id        (a fallback chain)

local R = TwichUI
local X = R.Experience
local N = {}
X.Anchors = N

local anchors = {}

function N.Register(id, spec)
    if type(id) ~= "string" or not id:match("^%a[%w_%.]*$") or type(spec) ~= "table" or not (spec.frame or spec.get) then
        return false
    end
    anchors[id] = { owner = spec.owner, frame = spec.frame, get = spec.get, point = spec.point or "CENTER", meta = spec.meta }
    return true
end
function N.Unregister(id) anchors[id] = nil end
function N.Release(owner)
    for id, anchor in pairs(anchors) do if anchor.owner == owner then anchors[id] = nil end end
end
function N.Has(id) return anchors[id] ~= nil end
function N.List()
    local out = {}
    for id in pairs(anchors) do out[#out + 1] = id end
    table.sort(out)
    return out
end

local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

function N.Resolve(id)
    local anchor = anchors[id]
    if not anchor then return nil, "unknown" end
    local frame = anchor.frame
    if anchor.get then
        local ok, got = pcall(anchor.get)
        frame = ok and got or nil
    end
    if not frame then return nil, "nowhere" end
    if not frame:IsVisible() then return nil, "hidden" end
    local x, y = frame:GetCenter()
    x, y = Plain(x), Plain(y)
    local width, height = Plain(frame:GetWidth()), Plain(frame:GetHeight())
    if not (x and y and width and height) then return nil, "nowhere" end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local point = anchor.point
    if point:find("TOP") then y = y + height / 2 elseif point:find("BOTTOM") then y = y - height / 2 end
    if point:find("LEFT") then x = x - width / 2 elseif point:find("RIGHT") then x = x + width / 2 end
    return { x = x * scale, y = y * scale, width = width * scale, height = height * scale, scale = scale }
end

function N.First(ids)
    local why = "unknown"
    for _, id in ipairs(ids) do
        local at, reason = N.Resolve(id)
        if at then return at, id end
        why = reason
    end
    return nil, why
end
