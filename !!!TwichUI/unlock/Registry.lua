-- TwichUI Unlock Mode: the list of editable interface elements, and the geometry the editor shares (no frames).
-- A feature advertises what it can do with one Register call; the editor knows nothing about particular features.
--
-- Coordinates are UIParent units from the centre of the screen, x to the right and y up (as TwichUI_Layouts/Geometry.lua
-- and every feature's saved place). A draft value is the element's CENTRE; each element converts to its own saved form.
--
-- spec = {
--   id        stable, never reused: "twichui.markerBar"
--   name, category, icon (Icons id), page (settings page key for Edit Feature)
--   available() -> bool            the feature's code is present
--   enabled()   -> bool            the feature is switched on (an off element can still be placed)
--   position()  -> x, y            its centre now
--   setPosition(x, y)              commit through the feature's own API (never called while drafting)
--   default()   -> x, y            where it sits with nothing saved
--   size(v)     -> w, h            its size in screen units for draft values v
--   owner()     -> { position = "TwichUI" | "EllesmereUI", locked = bool, note = text }
--   fields = { { key, label, kind = "number" | "choice" | "toggle", min, max, step, options, get(), set(v) } }
--   preview(parent) -> object with :Update(v) -> w, h  (optional; otherwise a labelled box)
--   note()      -> one line for the inspector (optional)
-- }

local R = TwichUI
local U = { list = {}, byId = {} }
R.Unlock = U

function U.Register(spec)
    assert(type(spec) == "table" and type(spec.id) == "string" and spec.id ~= "", "element needs an id")
    assert(not U.byId[spec.id], "duplicate element " .. spec.id)
    for _, fn in ipairs({ "position", "setPosition", "default", "size" }) do
        assert(type(spec[fn]) == "function", spec.id .. " needs " .. fn)
    end
    spec.fields = spec.fields or {}
    U.byId[spec.id] = spec
    U.list[#U.list + 1] = spec
    return spec
end

function U.Get(id) return U.byId[id] end

function U.Elements()
    local out = {}
    for _, spec in ipairs(U.list) do
        if not spec.available or spec.available() then out[#out + 1] = spec end
    end
    return out
end

function U.Owner(spec)
    local o = spec.owner and spec.owner()
    return o or { position = "TwichUI", locked = false }
end

---------------------------------------------------------------------------
-- Geometry (pure)
---------------------------------------------------------------------------
U.POINTS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
local POINT = {
    TOPLEFT = { -1, 1 }, TOP = { 0, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { -1, 0 }, CENTER = { 0, 0 }, RIGHT = { 1, 0 },
    BOTTOMLEFT = { -1, -1 }, BOTTOM = { 0, -1 }, BOTTOMRIGHT = { 1, -1 },
}
function U.ValidPoint(p) return POINT[p] ~= nil end

-- The x, y of one of a rect's nine points; the rect is its centre and size.
function U.PointOf(x, y, w, h, point)
    local f = POINT[point] or POINT.CENTER
    return x + f[1] * w / 2, y + f[2] * h / 2
end

-- The centre of a w by h rect whose point is at px, py.
function U.CenterFor(px, py, w, h, point)
    local f = POINT[point] or POINT.CENTER
    return px - f[1] * w / 2, py - f[2] * h / 2
end

function U.Round(n) return math.floor(n + 0.5) end

-- Keeps a rect's centre on a screen of sw by sh (an element wider than the screen is centred).
function U.Clamp(x, y, w, h, sw, sh)
    local mx, my = math.max(0, (sw - w) / 2), math.max(0, (sh - h) / 2)
    return math.max(-mx, math.min(mx, x)), math.max(-my, math.min(my, y))
end

---------------------------------------------------------------------------
-- Snapping (pure): a moving rect against the screen's centre lines and the other rects' edges and centres, else the
-- grid. others = { { x, y, w, h } }. Returns x, y and the guide lines that matched ({ { axis = "x"|"y", at = n } }).
---------------------------------------------------------------------------
U.SNAP_DISTANCE = 6

local function Nearest(pos, half, targets, limit)
    local best, at, delta = nil, nil, limit + 1
    for _, t in ipairs(targets) do
        for _, edge in ipairs({ -half, 0, half }) do
            local d = t - (pos + edge)
            if math.abs(d) < math.abs(delta) then best, at, delta = pos + d, t, d end
        end
    end
    if math.abs(delta) <= limit then return best, at end
    return nil
end

function U.Snap(x, y, w, h, others, options)
    local xs, ys = {}, {}
    local guides = {}
    if options.guides ~= false then
        xs[1], ys[1] = 0, 0
        for _, o in ipairs(others) do
            xs[#xs + 1], xs[#xs + 2], xs[#xs + 3] = o.x - o.w / 2, o.x, o.x + o.w / 2
            ys[#ys + 1], ys[#ys + 2], ys[#ys + 3] = o.y - o.h / 2, o.y, o.y + o.h / 2
        end
    end
    local nx, gx = Nearest(x, w / 2, xs, U.SNAP_DISTANCE)
    local ny, gy = Nearest(y, h / 2, ys, U.SNAP_DISTANCE)
    local grid = options.grid and options.gridSize or nil
    if nx then guides[#guides + 1] = { axis = "x", at = gx } elseif grid then nx = U.Round(x / grid) * grid end
    if ny then guides[#guides + 1] = { axis = "y", at = gy } elseif grid then ny = U.Round(y / grid) * grid end
    return nx or x, ny or y, guides
end

---------------------------------------------------------------------------
-- Anchors (pure): anchors[id] = { to = id, point, rel, x, y } puts id's point at to's rel point plus x, y.
---------------------------------------------------------------------------
-- The screen's edges and centre can be anchored to as well: points with no size.
U.SCREEN = { { "screen:TOP", "TOP", "Screen top", 0, 0.5 }, { "screen:BOTTOM", "BOTTOM", "Screen bottom", 0, -0.5 },
    { "screen:LEFT", "LEFT", "Screen left", -0.5, 0 }, { "screen:RIGHT", "RIGHT", "Screen right", 0.5, 0 },
    { "screen:CENTER", "CENTER", "Screen center", 0, 0 } }

-- The target rectangle of a screen anchor, its matching point and its name; nil for anything else.
function U.ScreenTarget(id, sw, sh)
    for _, s in ipairs(U.SCREEN) do
        if s[1] == id then return { x = s[4] * (sw or 0), y = s[5] * (sh or 0), w = 0, h = 0 }, s[2], s[3] end
    end
end

function U.ValidAnchor(a)
    return type(a) == "table" and type(a.to) == "string" and POINT[a.point] ~= nil and POINT[a.rel] ~= nil
        and type(a.x) == "number" and type(a.y) == "number" and math.abs(a.x) < 10000 and math.abs(a.y) < 10000
end

-- Whether anchoring id to target would make a loop (including to itself).
function U.Cycles(anchors, id, target)
    local seen = {}
    while target do
        if target == id or seen[target] then return true end
        seen[target] = true
        local a = anchors[target]
        target = a and a.to or nil
    end
    return false
end

-- Moves every anchored element in values (id -> { x, y, w, h }) to where its anchor puts it, targets first.
-- A target that isn't in values (missing, unavailable) leaves the follower where it is; returns those ids.
function U.Resolve(anchors, values, sw, sh)
    local done, missing = {}, {}
    local function Place(id, depth)
        if done[id] or depth > 32 then return end
        done[id] = true
        local a, v = anchors[id], values[id]
        if not (U.ValidAnchor(a) and v) then return end
        local t = values[a.to] or sw and U.ScreenTarget(a.to, sw, sh)
        if not t or U.Cycles(anchors, id, a.to) then missing[id] = true return end
        Place(a.to, depth + 1)
        local px, py = U.PointOf(t.x, t.y, t.w, t.h, a.rel)
        v.x, v.y = U.CenterFor(px + a.x, py + a.y, v.w, v.h, a.point)
    end
    for id in pairs(anchors) do Place(id, 0) end
    return missing
end

-- The offset that keeps follower f where it is when anchored to t by point and rel.
function U.OffsetBetween(f, t, point, rel)
    local fx, fy = U.PointOf(f.x, f.y, f.w, f.h, point)
    local tx, ty = U.PointOf(t.x, t.y, t.w, t.h, rel)
    return U.Round(fx - tx), U.Round(fy - ty)
end
