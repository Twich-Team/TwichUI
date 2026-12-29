-- TwichUI Unlock Mode: an editing session as a draft (no frames). Everything the editor changes lives here; nothing
-- reaches a feature or the saved profile until Commit, and Commit refuses in combat or after a profile change.
--
-- Saved, per profile: TwichUIDB.ui.unlockAnchors (id -> anchor) and TwichUIDB.ui.unlockGroups ({ { id, id } }).

local R = TwichUI
local U = R.Unlock
local D = {}
D.__index = D

local HISTORY = 100

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
U.Same, U.Copy = Same, Copy

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function Profile() return R.Profiles and R.Profiles.Current and R.Profiles.Current() or nil end

local function Ui()
    return type(TwichUIDB) == "table" and type(TwichUIDB.ui) == "table" and TwichUIDB.ui or nil
end

function U.SavedAnchors()
    local out, ui = {}, Ui()
    local t = ui and ui.unlockAnchors
    if type(t) == "table" then
        for id, a in pairs(t) do
            if type(id) == "string" and U.ValidAnchor(a) then out[id] = Copy(a) end
        end
    end
    return out
end

function U.SavedGroups()
    local out, ui, used = {}, Ui(), {}
    local t = ui and ui.unlockGroups
    if type(t) == "table" then
        for _, g in ipairs(t) do
            local list = {}
            if type(g) == "table" then
                for _, id in ipairs(g) do
                    if type(id) == "string" and not used[id] then used[id] = true list[#list + 1] = id end
                end
            end
            if #list > 1 then out[#out + 1] = list end
        end
    end
    return out
end

-- Brings a centre that is off the screen (or not a number) back onto it. A place with its centre on the screen is
-- left exactly as it is, even where its box reaches past an edge.
function U.Keep(x, y, w, h, sw, sh)
    local function Bad(n, half) return type(n) ~= "number" or n ~= n or math.abs(n) > half end
    if not (Bad(x, sw / 2) or Bad(y, sh / 2)) then return x, y, false end
    if type(x) ~= "number" or x ~= x then x = 0 end
    if type(y) ~= "number" or y ~= y then y = 0 end
    x, y = U.Clamp(x, y, w, h, sw, sh)
    return U.Round(x), U.Round(y), true
end

local function KeepAll(d)
    for _, v in pairs(d.values) do v.x, v.y = U.Keep(v.x, v.y, v.w, v.h, d.sw, d.sh) end
end

local function Settle(self)
    self.missing = U.Resolve(self.anchors, self.values, self.sw, self.sh)
    KeepAll(self)
end

-- A session over the elements there are now.
function U.NewDraft(screenW, screenH)
    local d = setmetatable({ sw = screenW, sh = screenH, profile = Profile(), values = {}, undo = {}, redo = {} }, D)
    for _, spec in ipairs(U.Elements()) do
        local v = {}
        v.x, v.y = spec.position()
        for _, f in ipairs(spec.fields) do v[f.key] = f.get() end
        v.w, v.h = spec.size(v)
        v.x, v.y = U.Keep(v.x, v.y, v.w, v.h, screenW, screenH)
        d.values[spec.id] = v
    end
    d.anchors, d.groups = U.SavedAnchors(), U.SavedGroups()
    d.original = { values = Copy(d.values), anchors = Copy(d.anchors), groups = Copy(d.groups) }
    Settle(d)
    return d
end

function D:State() return { values = Copy(self.values), anchors = Copy(self.anchors), groups = Copy(self.groups) } end

local function Restore(self, state)
    self.values, self.anchors, self.groups = Copy(state.values), Copy(state.anchors), Copy(state.groups)
    Settle(self)
end

-- Call before a change. Changes with the same key in quick succession (a drag, held arrows) are one step.
function D:Mark(key)
    local now = GetTime and GetTime() or 0
    if key and key == self.lastKey and now - (self.lastAt or 0) < 0.8 then self.lastAt = now return end
    self.lastKey, self.lastAt = key, now
    self.undo[#self.undo + 1] = self:State()
    if #self.undo > HISTORY then table.remove(self.undo, 1) end
    self.redo = {}
end

function D:Undo()
    local state = table.remove(self.undo)
    if not state then return false end
    self.redo[#self.redo + 1] = self:State()
    self.lastKey = nil
    Restore(self, state)
    return true
end

function D:Redo()
    local state = table.remove(self.redo)
    if not state then return false end
    self.undo[#self.undo + 1] = self:State()
    self.lastKey = nil
    Restore(self, state)
    return true
end

function D:Locked(id)
    local spec = U.Get(id)
    return not spec or not self.values[id] or U.Owner(spec).locked == true
end

-- What an anchor points at: another element, or a screen edge.
function D:Target(id) return self.values[id] or (U.ScreenTarget(id, self.sw, self.sh)) end

-- Moves an element's centre. An anchored element keeps its link: the offset takes up the move.
function D:MoveTo(id, x, y)
    local v = self.values[id]
    if self:Locked(id) then return false end
    x, y = U.Clamp(x, y, v.w, v.h, self.sw, self.sh)
    local a = self.anchors[id]
    local t = a and self:Target(a.to)
    v.x, v.y = U.Round(x), U.Round(y)
    if t then a.x, a.y = U.OffsetBetween(v, t, a.point, a.rel) end
    Settle(self)
    return true
end

-- Moves several together. One that follows another of them moves through its anchor, not twice.
function D:Nudge(ids, dx, dy)
    local set = {}
    for _, id in ipairs(ids) do set[id] = true end
    for _, id in ipairs(ids) do
        local a = self.anchors[id]
        if not (a and set[a.to]) and not self:Locked(id) then
            local v = self.values[id]
            self:MoveTo(id, v.x + dx, v.y + dy)
        end
    end
end

function D:SetField(id, key, value)
    local v, spec = self.values[id], U.Get(id)
    -- size and layout are the feature's own settings: they stay editable when something else places it
    if not (v and spec) then return false end
    for _, f in ipairs(spec.fields) do
        if f.key == key then
            if f.kind == "number" then
                if type(value) ~= "number" or value ~= value then return false end
                value = math.max(f.min, math.min(f.max, U.Round(value)))
            end
            v[key] = value
            v.w, v.h = spec.size(v)
            Settle(self)
            return true
        end
    end
    return false
end

-- Links id to target, keeping it where it is; nil target removes the link. Refuses loops and locked followers.
function D:Anchor(id, target, point, rel)
    if self:Locked(id) then return false, "locked" end
    if not target then self.anchors[id] = nil Settle(self) return true end
    local to, edge = self.values[target], nil
    if not to then to, edge = U.ScreenTarget(target, self.sw, self.sh) end
    if not to then return false, "missing" end
    if U.Cycles(self.anchors, id, target) then return false, "cycle" end
    -- against a screen edge the element's same edge is measured, so the offset is its distance from it
    point, rel = point or edge or "BOTTOM", rel or edge or "TOP"
    local x, y = U.OffsetBetween(self.values[id], to, point, rel)
    self.anchors[id] = { to = target, point = point, rel = rel, x = x, y = y }
    Settle(self)
    return true
end

function D:SetAnchorOffset(id, x, y)
    local a = self.anchors[id]
    if not a or self:Locked(id) then return false end
    a.x, a.y = U.Round(x or a.x), U.Round(y or a.y)
    Settle(self)
    return true
end

function D:Reset(id)
    local spec, v = U.Get(id), self.values[id]
    if not (spec and v) then return false end
    local locked = self:Locked(id)
    if not locked then self.anchors[id] = nil end
    for _, f in ipairs(spec.fields) do
        if f.default ~= nil then v[f.key] = f.default end
    end
    v.w, v.h = spec.size(v)
    if not locked then v.x, v.y = spec.default() end
    Settle(self)
    return true
end

---------------------------------------------------------------------------
-- Several at once
---------------------------------------------------------------------------
local function Movable(self, ids)
    local out = {}
    for _, id in ipairs(ids) do
        if not self:Locked(id) then out[#out + 1] = id end
    end
    return out
end

-- how: left, right, top, bottom, centerX, centerY. Aligns to the first picked.
function D:Align(ids, how)
    local first = self.values[ids[1]]
    if not first then return end
    for i = 2, #ids do
        local v = self.values[ids[i]]
        if v and not self:Locked(ids[i]) then
            local x, y = v.x, v.y
            if how == "left" then x = first.x - first.w / 2 + v.w / 2
            elseif how == "right" then x = first.x + first.w / 2 - v.w / 2
            elseif how == "top" then y = first.y + first.h / 2 - v.h / 2
            elseif how == "bottom" then y = first.y - first.h / 2 + v.h / 2
            elseif how == "centerX" then x = first.x
            elseif how == "centerY" then y = first.y end
            self:MoveTo(ids[i], x, y)
        end
    end
end

-- Even gaps between the outermost two, along "x" or "y".
function D:Distribute(ids, axis)
    local list = Movable(self, ids)
    if #list < 3 then return false end
    local size = axis == "x" and "w" or "h"
    table.sort(list, function(a, b) return self.values[a][axis] < self.values[b][axis] end)
    local lo, hi = self.values[list[1]], self.values[list[#list]]
    local used = 0
    for i = 2, #list - 1 do used = used + self.values[list[i]][size] end
    local start = lo[axis] + lo[size] / 2
    local gap = (hi[axis] - hi[size] / 2 - start - used) / (#list - 1)
    for i = 2, #list - 1 do
        local v = self.values[list[i]]
        local at = start + gap + v[size] / 2
        self:MoveTo(list[i], axis == "x" and at or v.x, axis == "y" and at or v.y)
        start = at + v[size] / 2
    end
    return true
end

function D:GroupOf(id)
    for index, g in ipairs(self.groups) do
        for _, member in ipairs(g) do if member == id then return g, index end end
    end
end

function D:Ungroup(ids)
    for _, id in ipairs(ids) do
        local g, index = self:GroupOf(id)
        if g then table.remove(self.groups, index) end
    end
end

function D:Group(ids)
    if #ids < 2 then return false end
    self:Ungroup(ids)
    self.groups[#self.groups + 1] = Copy(ids)
    return true
end

---------------------------------------------------------------------------
-- Ending
---------------------------------------------------------------------------
function D:Changed()
    local out = {}
    for id, v in pairs(self.values) do
        if not Same(v, self.original.values[id]) then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

function D:Dirty()
    return #self:Changed() > 0 or not Same(self.anchors, self.original.anchors) or not Same(self.groups, self.original.groups)
end

-- Takes in what was changed outside the editor (the settings window saves at once) since the draft was made or
-- last rebased. The later change wins: such a value replaces the draft's, here and in the undo history, so neither
-- Undo nor Save puts the old one back. Everything else in the draft stays. Returns whether anything changed.
function D:Rebase()
    local fresh = U.NewDraft(self.sw, self.sh).original.values
    local changed = false
    local states = { self }
    for _, list in ipairs({ self.undo, self.redo }) do
        for _, state in ipairs(list) do states[#states + 1] = state end
    end
    for id, now in pairs(fresh) do
        local was = self.original.values[id]
        if was then
            local keys, any = {}, false
            for key, value in pairs(now) do
                if key ~= "w" and key ~= "h" and was[key] ~= value then
                    -- a sub-unit difference in a place is rounding, not a change
                    if not ((key == "x" or key == "y") and math.abs(value - was[key]) < 1) then keys[key], any = value, true end
                end
            end
            if any or now.w ~= was.w or now.h ~= was.h then
                changed = true
                for _, state in ipairs(states) do
                    local v = state.values[id]
                    if v then
                        for key, value in pairs(keys) do v[key] = value end
                        v.w, v.h = U.Get(id).size(v)
                    end
                end
                self.original.values[id] = Copy(now)
            end
        else
            changed = true
            self.values[id], self.original.values[id] = Copy(now), Copy(now)
        end
    end
    if changed then Settle(self) end
    return changed
end

-- Why this draft may not be saved now: "combat", "profile", or nil.
function D:Blocked()
    if InCombat() then return "combat" end
    if Profile() ~= self.profile then return "profile" end
    return nil
end

-- Writes what changed through each feature's own API. Returns true and the number of elements written, or false and why.
function D:Commit()
    local why = self:Blocked()
    if why then return false, why end
    if type(TwichUIDB) ~= "table" then return false, "unavailable" end
    local count, failed = 0, nil
    for _, id in ipairs(self:Changed()) do
        local spec, v, old = U.Get(id), self.values[id], self.original.values[id]
        do
            local locked = U.Owner(spec).locked
            local ok, err = pcall(function()
                for _, f in ipairs(spec.fields) do
                    if v[f.key] ~= old[f.key] then f.set(v[f.key]) end
                end
                -- after the fields: a new scale or size can change how the place is converted and saved
                if locked then return end
                if v.x ~= old.x or v.y ~= old.y or v.w ~= old.w or v.h ~= old.h then
                    local x, y = U.Keep(v.x, v.y, v.w, v.h, self.sw, self.sh)
                    spec.setPosition(x, y, v, old)
                end
            end)
            if ok then count = count + 1 else failed = err R.Fault("unlock mode", err) end
        end
    end
    local function Store(key, value, before)
        if Same(value, before) then return end
        TwichUIDB.ui = type(TwichUIDB.ui) == "table" and TwichUIDB.ui or {}
        TwichUIDB.ui[key] = next(value) ~= nil and Copy(value) or nil
    end
    Store("unlockAnchors", self.anchors, self.original.anchors)
    Store("unlockGroups", self.groups, self.original.groups)
    for id in pairs(self.values) do
        local spec = U.Get(id)
        if spec and spec.anchorChanged and not Same(self.anchors[id], self.original.anchors[id]) then
            local ok, err = pcall(spec.anchorChanged)
            if not ok then failed = err; R.Fault("unlock mode anchor", err) end
        end
    end
    if failed then return false, "failed" end
    self.original = self:State()
    self.undo, self.redo, self.lastKey = {}, {}, nil
    return true, count
end

-- Brings any saved place whose centre is off the screen back onto it (after a login or a profile change). Places on
-- the screen are not rewritten. Out of combat only. Returns how many were moved.
function U.Rescue()
    if InCombat() then return 0 end
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    if not (sw and sh and sw > 0 and sh > 0) then return 0 end
    local moved = 0
    for _, spec in ipairs(U.Elements()) do
        local ok, err = pcall(function()
            if U.Owner(spec).locked or spec.follows and spec.follows() then return end
            local v = {}
            for _, f in ipairs(spec.fields) do v[f.key] = f.get() end
            v.w, v.h = spec.size(v)
            local x, y = spec.position()
            local nx, ny, off = U.Keep(x, y, v.w, v.h, sw, sh)
            if off then
                v.x, v.y = nx, ny
                spec.setPosition(nx, ny, v)
                moved = moved + 1
            end
        end)
        if not ok then R.Fault("unlock rescue", err) end
    end
    return moved
end

-- Puts anchored elements back against their targets (after a login or a profile change, when a target may have been
-- moved by something else). Writes only what is out of place; out of combat only.
function U.ApplyAnchors()
    if InCombat() or next(U.SavedAnchors()) == nil then return false end
    local d = U.NewDraft(UIParent:GetWidth(), UIParent:GetHeight())
    for id in pairs(d.anchors) do
        local v, old, spec = d.values[id], d.original.values[id], U.Get(id)
        -- original was copied before anchors were resolved, so it is where the element is now
        if v and spec and not U.Owner(spec).locked and (math.abs(v.x - old.x) > 0.5 or math.abs(v.y - old.y) > 0.5) then
            spec.setPosition(U.Round(v.x), U.Round(v.y), v)
        end
    end
    return true
end
