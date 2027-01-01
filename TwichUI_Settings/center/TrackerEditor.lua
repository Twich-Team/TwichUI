-- The Dungeon Tracker workspace: the first TwichUI Canvas adapter. The real layout renderer draws private sample
-- runs on the canvas, and the player edits the tracker itself. Both tracker surfaces are edited here;
-- adventureTracker and adventureTrackerLook are two ways in.
-- The saved model (TrackerLayout.lua) decides what is offered: every element exists once, there are at most four
-- rows, and spacing, font and text color belong to the whole tracker.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U, V = S.Components, S.Canvas
local A = R.Adventure

---------------------------------------------------------------------------
-- Sample rendering: the tracker drawn at its natural size by the shipped renderer
---------------------------------------------------------------------------
local function Quiet() end
-- The in-game tracker's own buttons, doing nothing. They change the size of the route guidance, so they are kept.
local SAMPLE_ACTIONS = { step = Quiet, map = Quiet, toggleMap = Quiet, bosses = Quiet }

-- render(layout, data, surface) -> width, height; then dress() once the host has its final scale
local function Surface(host)
    local L, Store = A.TrackerLayout, A.Store
    local face = R.CraftLook.PanelFace(host, "walnut")
    local custom = CreateFrame("Frame", nil, host, "BackdropTemplate")
    custom:SetAllPoints(); custom:EnableMouse(false)
    local views, surface = {}, "floating"
    local out = { padX = 0, padY = 0, width = 0, height = 0 }
    local function View()
        local view = views[surface]
        if not view then
            if surface == "floating" then view = L.View(host, SAMPLE_ACTIONS, A.Tracker.StyleSampleText)
            else view = L.View(host) end
            view:SetFrameLevel(host:GetFrameLevel() + 3)
            views[surface] = view
        end
        return view
    end
    function out:Render(layout, data, which)
        surface = which
        local view = View()
        for name, other in pairs(views) do other:SetShown(name == which) end
        if data.route and not data.routeIndex then
            local step, total = data.route:match("^(%d+)/(%d+)")
            data.routeIndex, data.routeTotal = tonumber(step) or 1, tonumber(total) or 1
        end
        local floating = which == "floating"
        local w, h = view:Paint(layout, data, floating and UIParent:GetWidth() - 44 or 600)
        -- the same margins as Tracker.lua and the painted Data Broker view
        self.padX = floating and Store.Get("trackerPadding") or 9
        self.padY = floating and Store.Get("trackerPadding") or 7
        self.view, self.width, self.height = view, w, h
        view:ClearAllPoints(); view:SetPoint("TOPLEFT", self.padX, -self.padY)
        return math.max(24, w + 2 * self.padX), math.max(24, h + 2 * self.padY)
    end
    function out:Dress()
        local floating = surface == "floating"
        local look = floating and Store.Get("trackerCustomLook") and A.Tracker.Look
        custom:SetShown(look and true or false)
        if look then
            look.Apply(custom)
            if R.FrameLook then R.FrameLook.Frame(custom, look, Store.Get("trackerFrameScale")) end
        end
        L.Backdrop(face, look and 0 or Store.Get(floating and "trackerOpacity" or "trackerBrokerOpacity") / 100)
    end
    function out:SetMouse(on)
        for _, part in pairs(self.view and self.view.parts or {}) do
            part:EnableMouse(on)
            if part.medals then
                for _, tile in ipairs(part.medals) do tile:EnableMouse(on) end
                part.more:EnableMouse(on)
            end
            for _, key in ipairs({ "button", "back", "next", "map" }) do if part[key] then part[key]:EnableMouse(on) end end
        end
    end
    -- The visible rows as drawn, top to bottom, in content units.
    function out:Rows(layout)
        local list, rows = {}, L.Rows(layout)
        for i = 1, 4 do
            local row = { row = i, parts = {} }
            for _, item in ipairs(rows[i] or {}) do
                local part = self.view.parts[item.id]
                if part and part:IsShown() then
                    local _, _, _, x, y = part:GetPoint()
                    local entry = { id = item.id, item = item, part = part, x = self.padX + x, w = part:GetWidth(), h = part:GetHeight(),
                        top = self.padY - y, align = item.align or layout.align }
                    entry.bottom = entry.top + entry.h
                    row.parts[#row.parts + 1] = entry
                    row.top = math.min(row.top or entry.top, entry.top)
                    row.bottom = math.max(row.bottom or entry.bottom, entry.bottom)
                end
            end
            if #row.parts > 0 then list[#list + 1] = row end
        end
        return list
    end
    return out
end

-- A still tracker fitted into `parent`, for preset miniatures and other pages.
function S.TrackerSample(_, parent, width, height, spec)
    local box = CreateFrame("Frame", nil, parent)
    local surface = Surface(box)
    local inset = spec and spec.thumbnail and 4 or 16
    local sample = { box = box }
    function sample:Paint(layout, data, which)
        if type(data) ~= "table" then data = A.TrackerLayout.Preview(data) end
        local fw, fh = surface:Render(layout, data, which)
        local scale = math.min((width - inset) / fw, (height - inset) / fh, spec and spec.thumbnail and 1.25 or 3)
        box:SetSize(fw, fh); box:SetScale(scale)
        box:ClearAllPoints(); box:SetPoint("CENTER")
        surface:Dress()
        if spec and spec.thumbnail then surface:SetMouse(false) end
    end
    return sample
end

-- Scenarios are data for the same renderer; the added ones vary the shipped samples.
local SCENARIOS = { "Start of run", "During run", "Final boss defeated", "Rough run: wipes", "Deadmines: long boss list" }
local function Scenario(name)
    local L = A.TrackerLayout
    if name == "Rough run: wipes" then
        local data = L.Preview("During run")
        data.deaths, data.wipes, data.time = "7", "2", "41:56"
        return data
    end
    if name == "Deadmines: long boss list" then
        local data = L.Preview("During run")
        local inst = A.Content.Instance(36)
        if inst and inst.bosses and #inst.bosses > 0 then
            data.name, data.instance, data.required, data.bosses = inst.name or "The Deadmines", inst, #inst.bosses, {}
            for i = 1, #inst.bosses do data.bosses[i] = { boss = inst.bosses[i], kill = i <= data.killed or nil } end
            data.nextBoss = inst.bosses[data.killed + 1] and inst.bosses[data.killed + 1].name
            data.route, data.routeNote = "3/12 · Clear the foundry", "Wait for the patrol before you pull."
        end
        return data
    end
    return L.Preview(name)
end


---------------------------------------------------------------------------
-- Saved state and history
---------------------------------------------------------------------------
local function LayoutKey(target)
    return target == "floating" and "trackerLayout" or "trackerBrokerLayout",
        target == "floating" and "trackerCustomLayout" or "trackerBrokerCustomLayout"
end
-- What one undo step can put back besides the layout. The screen position is not part of it.
local OPTIONS = {
    floating = { "trackerCustomLook", "trackerOpacity", "trackerPadding", "trackerFrameScale", "trackerScale", "trackerFont", "trackerTextScale",
        "trackerTextColorOn", "trackerTextColor", "trackerStrata", "trackerShown", "trackerHoverOnly", "trackerLocked" },
    broker = { "trackerBrokerOpacity", "trackerBrokerScale", "trackerBrokerShown", "trackerBrokerOutside", "trackerBrokerRich" },
}
-- The border texture comes before its size and color: setting it reseeds both.
local LOOK = { "bgTexture", "bgColor", "bgOpacity", "borderTexture", "borderSize", "borderColor", "borderOpacity" }

local function Signature(layout)
    if not layout then return "" end
    local words = { layout.preset, tostring(layout.spacing), layout.align, tostring(layout.single) }
    for _, part in ipairs(layout.items) do
        for _, key in ipairs({ "id", "row", "align", "size", "label", "icon", "visible", "count" }) do
            words[#words + 1] = tostring(part[key])
        end
    end
    return table.concat(words, "/")
end

local function Snapshot(target)
    local L, Store = A.TrackerLayout, A.Store
    local key, customKey = LayoutKey(target)
    local current, saved = L.Get(target)
    local raw, rawCustom = Store.Get(key), Store.Get(customKey)
    local custom = L.Custom(target)
    local options, look, words = {}, {}, { Signature(current), tostring(saved), Signature(custom) }
    for _, name in ipairs(OPTIONS[target]) do options[name] = Store.Get(name); words[#words + 1] = tostring(options[name]) end
    if target == "floating" and A.Tracker.Look then
        for _, name in ipairs(LOOK) do look[name] = A.Tracker.Look.Get(name); words[#words + 1] = tostring(look[name]) end
    end
    return {
        layout = current, saved = saved, custom = custom, options = options, look = look,
        available = not (type(raw) == "table" and (tonumber(raw.version) or 0) > 1),
        customAvailable = not (type(rawCustom) == "table" and (tonumber(rawCustom.version) or 0) > 1),
        profile = R.Profiles and R.Profiles.Generation() or 0,
        signature = table.concat(words, "|"),
    }
end

local function SameSnapshot(a, b)
    return a and b and a.profile == b.profile and a.signature == b.signature and a.available == b.available
        and a.customAvailable == b.customAvailable
end

local function CanWrite()
    return not (S.reviewPrivacy or (R.Profiles and not R.Profiles.Available()) or (R.Persist and R.Persist.IsHeld("TwichUIDB")))
end

local history = V.History({
    snapshot = Snapshot, same = SameSnapshot, canWrite = CanWrite,
    restore = function(target, previous, current)
        local Store, key, customKey = A.Store, LayoutKey(target)
        -- An unsaved layout goes back to being unsaved; the separate custom preset is restored with it.
        if Signature(previous.layout) ~= Signature(current.layout) or previous.saved ~= current.saved then
            if not Store.Set(key, previous.saved and previous.layout or false) then return false end
        end
        if current.customAvailable and previous.customAvailable and Signature(previous.custom) ~= Signature(current.custom) then
            Store.Set(customKey, previous.custom or false)
        end
        for name, value in pairs(previous.options) do if Store.Get(name) ~= value then Store.Set(name, value) end end
        local look = A.Tracker.Look
        for _, name in ipairs(LOOK) do
            if previous.look[name] ~= nil and look.Get(name) ~= previous.look[name] then look.Set(name, previous.look[name]) end
        end
        return true
    end,
})

---------------------------------------------------------------------------
-- Row edits on a normalized layout
---------------------------------------------------------------------------
-- Distinct stored rows of every element except `skip`, in order (hidden elements keep their rows).
local function StoredRows(layout, skip)
    local seen, out = {}, {}
    for _, part in ipairs(layout.items) do
        local row = layout.single and 1 or part.row
        if part.id ~= skip and not seen[row] then seen[row] = true; out[#out + 1] = row end
    end
    table.sort(out)
    return out
end

-- One-row flow draws everything on row 1 whatever the stored rows say: make that explicit before editing rows.
local function Flatten(layout)
    if not layout.single then return end
    for _, part in ipairs(layout.items) do part.row = 1 end
    layout.single = false
end

-- Puts an element on a new row below the stored row `afterRow` (0: above everything).
local function NewRow(layout, id, afterRow)
    local L = A.TrackerLayout
    if layout.single then afterRow = math.min(afterRow, 1); Flatten(layout) end
    local rows = StoredRows(layout, id)
    if #rows >= 4 then return false end
    local at, map = 1, {}
    for _, row in ipairs(rows) do if row <= afterRow then at = at + 1 end end
    for i, row in ipairs(rows) do map[row] = i < at and i or i + 1 end
    local index, part = L.Index(layout, id)
    if index then table.remove(layout.items, index) end
    part = part or { id = id }
    local insertion = #layout.items + 1
    for i, other in ipairs(layout.items) do
        other.row = map[other.row]
        if other.row > at and i < insertion then insertion = i end
    end
    part.row = at
    table.insert(layout.items, insertion, part)
end

-- Moves a whole row below the stored row `afterRow` (0: to the top).
local function MoveRow(layout, from, afterRow)
    if layout.single or from == afterRow then return false end
    local order = {}
    for _, row in ipairs(StoredRows(layout)) do if row ~= from then order[#order + 1] = row end end
    local at = 1
    for _, row in ipairs(order) do if row <= afterRow then at = at + 1 end end
    table.insert(order, at, from)
    local map = {}
    for i, row in ipairs(order) do map[row] = i end
    for _, part in ipairs(layout.items) do part.row = map[part.row] or part.row end
end

-- Removes a row. With `into`, its elements move to the end of that row instead of leaving the tracker.
local function RemoveRow(layout, row, into)
    Flatten(layout)
    local kept, moved = {}, {}
    for _, part in ipairs(layout.items) do
        if part.row ~= row then kept[#kept + 1] = part
        elseif into then part.row = into; moved[#moved + 1] = part end
    end
    for _, part in ipairs(moved) do kept[#kept + 1] = part end
    layout.items = kept
    local map = {}
    for i, stored in ipairs(StoredRows(layout)) do map[stored] = i end
    for _, part in ipairs(layout.items) do part.row = map[part.row] end
end

local function Arrange(layout, id, destination)
    local L = A.TrackerLayout
    if destination.kind == "new" then return NewRow(layout, id, destination.afterRow) end
    local _, part = L.Index(layout, id)
    local row = layout.single and (part and part.row or 1) or destination.row
    local moved = L.Move(layout, id, destination.before, row)
    local _, updated = L.Index(layout, id)
    if updated and destination.align and (updated.align or layout.align) ~= destination.align then
        updated.align = destination.align
        moved = true
    end
    if not moved then return false end
end

---------------------------------------------------------------------------
-- The workspace
---------------------------------------------------------------------------
local HOSTS = { "Painted layout", "Standard text", "Inline icons" }
local SURFACES = { floating = "On-screen tracker", broker = "Data bar tracker" }
local LOOK_PAGE = "adventureTrackerLook"
-- Temporary palette pictures from existing art, so no two elements look alike. The tracker and data feed keep
-- the components' own icons. Replace these when the utility artwork arrives (docs/design-system/shared-api.md).
local PALETTE_ICON = {
    name = R.PATH .. [[media\loot\door-small]],
    nextBoss = R.PATH .. [[media\loot\crown-small]],
}
local function PaletteIcon(id, own)
    if id == "portraits" then return A.UI.Art("groupFinder", 16) end
    if id == "route" then return A.UI.Art("overview", 16) end
    return PALETTE_ICON[id] or own
end
local WHITE = [[Interface\Buttons\WHITE8X8]]

local function RGB(hex)
    local r, g, b = tostring(hex):match("^%x%x(%x%x)(%x%x)(%x%x)$")
    if not r then return 1, 1, 1 end
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end
local function Hex(r, g, b)
    return ("ff%02x%02x%02x"):format(math.floor(r * 255 + .5), math.floor(g * 255 + .5), math.floor(b * 255 + .5))
end

local function Build(w)
    local L, Store, Look = A.TrackerLayout, A.Store, A.Tracker.Look
    w.hasWorkspace = true
    C.UseAccountColorLibrary(w.ctx)

    local width, HEIGHT, TOP = w.width, 644, 40   -- under the presets and sample run
    local left, right, gap = 200, 254, V.GUTTER
    local middle, bodyHeight = width - left - right - gap * 2, HEIGHT - TOP

    local target, scenario, host = "floating", "During run", HOSTS[1]
    local editing, maximized = true, false
    -- selection: { kind = "none" | "tracker" | "background" | "row" | "slot" | "element" | "part", row, id, part }
    local sel = { kind = "none" }
    local pending                     -- an empty row waiting for its first element: "end", or the stored row above it
    local draft, fixture              -- a layout being resized; an isolated layout for review captures
    local clipboard                   -- a copied element style
    local layout = L.Get(target)
    local stage, surface, drag, library, bar, stack, presets
    local rowsShown, shownDestination, sync = {}, nil, {}
    local brokerText, classic, inspector, context
    local panels = {}   -- the context bar's drop-down panels
    local refreshing, again = false, false
    local refresh

    local function Floating() return target == "floating" end
    local function TextMode() return target == "broker" and host ~= HOSTS[1] end
    local function Current() return draft or fixture or L.Get(target) end
    local function Find(id) local _, part = L.Index(layout, id); return part end
    local function Name(id) return L.BY_ID[id][2] end
    local function KeyOf(s)
        if s.kind == "row" then return "row:" .. s.row end
        if s.kind == "element" then return "element:" .. s.id end
        if s.kind == "part" then return "part:" .. s.id .. ":" .. s.part end
        return s.kind ~= "none" and s.kind or nil
    end
    local function RowIndex(row)
        for i, info in ipairs(rowsShown) do if info.row == row then return i, info end end
    end
    local function Select(nextSelection)
        local changed = KeyOf(sel) ~= KeyOf(nextSelection)
        sel = nextSelection
        refresh()
        if changed then
            stack:Top()
            if S.ReflowText then S.ReflowText() end
        end
        return true
    end
    local function SelectNode(node)
        if not node then return Select({ kind = "none" }) end
        return Select({ kind = node.kind, row = node.row, id = node.id, part = node.part })
    end

    -----------------------------------------------------------------------
    -- Writes
    -----------------------------------------------------------------------
    local function Do(change, merge)
        if fixture then return false end
        local changed = history.Do(target, change, merge)
        refresh()
        return changed
    end
    local function Commit(value, merge)
        return Do(function() return L.Save(target, L.Normalize(value)) end, merge)
    end
    -- change(layout) edits a copy; returning false abandons it. fill: the change uses the empty row.
    local function Save(change, merge, fill)
        if fixture then return false end
        local value = L.Get(target)
        if change(value) == false then refresh(); return false end
        if Signature(L.Normalize(value)) == Signature(L.Get(target)) then refresh(); return false end
        value.preset = "Custom"
        -- Rows may have been renumbered, so an empty row between others does not survive another change.
        if fill or pending ~= "end" then pending = nil end
        return Commit(value, merge)
    end
    local function Option(key, value, merge) return Do(function() return Store.Set(key, value) end, merge) end
    -- Choosing any part of a custom frame turns the custom frame on in the same step.
    local function Style(key, value, merge)
        return Do(function()
            if not Store.Get("trackerCustomLook") then Store.Set("trackerCustomLook", true) end
            return Look.Set(key, value)
        end, merge)
    end
    local function Configure(id, key, value, merge)
        return Save(function(copy)
            local _, part = L.Index(copy, id)
            if not part or part[key] == value then return false end
            part[key] = value
        end, merge)
    end

    -----------------------------------------------------------------------
    -- Commands shared by the canvas, the inspector and the context menu
    -----------------------------------------------------------------------
    local function Undo()
        drag.Cancel()
        if pending then pending = nil; if sel.kind == "slot" then sel = { kind = "background" } end
        else history.Undo(target) end
        refresh()
    end
    local function Redo() drag.Cancel(); pending = nil; history.Redo(target); refresh() end
    local function PendingAfter()
        if pending == "end" then local rows = StoredRows(layout); return rows[#rows] or 0 end
        return pending
    end
    local function CanAddRow() return pending == nil and not TextMode() and #StoredRows(layout) < 4 end
    local function AddRow(after)
        if not pending and not CanAddRow() then return false end
        if not pending then pending = after or "end" end
        return Select({ kind = "slot" })
    end
    local function InsertRow(row, below)
        local rows = StoredRows(layout)
        if below and row == rows[#rows] then return AddRow("end") end
        return AddRow(below and row or row - 1)
    end
    local function Remove(id)
        if sel.id == id then sel = { kind = "background" } end
        return Save(function(copy)
            local index = L.Index(copy, id)
            if not index then return false end
            table.remove(copy.items, index)
        end)
    end
    local function Add(id)
        local destination
        if pending then destination = { kind = "new", afterRow = PendingAfter() }
        else
            local row = sel.kind == "row" and sel.row
            local near = sel.id and Find(sel.id)
            local last = layout.items[#layout.items]
            destination = { kind = "row", row = row or near and near.row or last and last.row or 1 }
        end
        sel = { kind = "element", id = id }
        return Save(function(copy) return Arrange(copy, id, destination) end, nil, destination.kind == "new")
    end
    local function ToNewRow(id)
        return Save(function(copy)
            local rows = StoredRows(copy)
            return NewRow(copy, id, rows[#rows] or 0)
        end)
    end
    local function Neighbour(id, delta)
        local index = L.Index(layout, id)
        if not index then return end
        for i = index + delta, delta < 0 and 1 or #layout.items, delta do
            local other = layout.items[i]
            if layout.single or other.row == layout.items[index].row then return i, index end
        end
    end
    local function Shift(id, delta)
        local other, index = Neighbour(id, delta)
        if not other then return false end
        return Save(function(copy) copy.items[other], copy.items[index] = copy.items[index], copy.items[other] end)
    end
    local function RowItems(row)
        local out = {}
        for _, part in ipairs(layout.items) do if layout.single or part.row == row then out[#out + 1] = part end end
        return out
    end
    local function RowAlign(row)
        local value
        for _, part in ipairs(RowItems(row)) do
            local align = part.align or layout.align
            if value and value ~= align then return nil end
            value = align
        end
        return value
    end
    local function AlignRow(row, align)
        return Save(function(copy)
            for _, part in ipairs(copy.items) do if copy.single or part.row == row then part.align = align end end
        end)
    end
    -- Rows are renumbered when they move: select the one that now holds this element.
    local function FollowRow(id)
        local part = Find(id)
        if part then Select({ kind = "row", row = layout.single and 1 or part.row }) end
    end
    local function PlaceRow(row, after)
        local first = RowItems(row)[1]
        sel = { kind = "background" }
        local moved = Save(function(copy) return MoveRow(copy, row, after) end)
        if first then FollowRow(first.id) end
        return moved
    end
    local function ShiftRow(row, delta)
        local index = RowIndex(row)
        local other = index and rowsShown[index + delta]
        if not other then return false end
        local after = delta > 0 and other.row or (rowsShown[index - 2] and rowsShown[index - 2].row or 0)
        return PlaceRow(row, after)
    end
    -- A row with elements is never dropped silently: they are moved or removed by name, and Undo restores them.
    local function DeleteRow(row)
        local items = RowItems(row)
        if #items == 0 or fixture then return false end
        local index = RowIndex(row)
        local names = {}
        for i, part in ipairs(items) do
            if i <= 6 then names[#names + 1] = Name(part.id) .. (part.visible and "" or " (hidden)") end
        end
        if #items > 6 then names[#names + 1] = (#items - 6) .. " more" end
        local into = index and (rowsShown[index - 1] or rowsShown[index + 1])
        local function Finish(destination)
            sel = { kind = "background" }
            Save(function(copy) RemoveRow(copy, row, destination) end)
            if destination then FollowRow(items[1].id) end
        end
        U.Confirm(w, table.concat(names, ", ") .. ".\nYou can undo either choice.", function() Finish(nil) end, {
            title = "Remove row " .. (index or 1) .. "?", accept = "Remove all",
            alt = into and "Move to row " .. (RowIndex(into.row)) or nil,
            onAlt = into and function() Finish(into.row) end or nil,
        })
        return true
    end
    local function ResetFrame(everything)
        return Do(function()
            local keys = Floating() and { "trackerCustomLook", "trackerOpacity", "trackerPadding", "trackerFrameScale" } or { "trackerBrokerOpacity" }
            if everything and Floating() then
                for _, key in ipairs({ "trackerFont", "trackerTextScale", "trackerTextColorOn", "trackerTextColor", "trackerStrata" }) do
                    keys[#keys + 1] = key
                end
            end
            for _, key in ipairs(keys) do Store.Set(key, Store.DEFAULTS[key]) end
            if Floating() and Look then Look.Reset() end
        end)
    end
    local function CopySurface()
        local copy = L.Get(Floating() and "broker" or "floating")
        copy.preset = "Custom"; pending = nil
        return Commit(copy)
    end
    local function SetTarget(value)
        drag.Cancel()
        target, pending, sel = value, nil, { kind = "none" }
        stage.factor = nil
        refresh()
    end

    -----------------------------------------------------------------------
    -- What an element supports
    -----------------------------------------------------------------------
    local WHOLE = { emblem = true, map = true, bar = true, portraits = true }
    local function HasText(id) return not WHOLE[id] end
    local function HasLabel(id) return HasText(id) and id ~= "name" end
    local function HasIcon(id) return HasText(id) and id ~= "route" end
    local function CopyStyle(id)
        local part = Find(id)
        if part then clipboard = { from = id, size = part.size, icon = part.icon, label = part.label, count = part.count } end
    end
    local function PasteStyle(id)
        return Save(function(copy)
            local _, part = L.Index(copy, id)
            if not part or not clipboard then return false end
            part.size = clipboard.size
            if HasIcon(id) and HasIcon(clipboard.from) then part.icon = clipboard.icon end
            if HasLabel(id) and HasLabel(clipboard.from) then part.label = clipboard.label end
        end)
    end
    local function ResetElement(id)
        return Save(function(copy)
            local _, part = L.Index(copy, id)
            if not part then return false end
            part.size, part.icon, part.label, part.visible, part.count, part.align = 100, true, false, true, 5, nil
        end)
    end

    -----------------------------------------------------------------------
    -- Context menu
    -----------------------------------------------------------------------
    local function Menu(node)
        local kind, out = node and node.kind or "tracker", {}
        local function Item(label, action, options)
            local entry = options or {}
            entry.label, entry.action = label, action
            out[#out + 1] = entry
        end
        local function Rule() out[#out + 1] = { label = "", separator = true } end
        if kind == "element" or kind == "part" then
            local id = node.id
            local part = Find(id)
            if not part then return out end
            Item("Edit appearance", function() Select({ kind = "element", id = id }) end)
            Item("Visible", function(on) Configure(id, "visible", on) end, { checked = part.visible })
            Item("Select its row", function() Select({ kind = "row", row = layout.single and 1 or part.row }) end)
            Rule()
            Item("Move earlier", function() Shift(id, -1) end, { disabled = Neighbour(id, -1) == nil })
            Item("Move later", function() Shift(id, 1) end, { disabled = Neighbour(id, 1) == nil })
            Item("Move to a new row", function() ToNewRow(id) end, { disabled = #StoredRows(layout, id) >= 4 or #RowItems(part.row) < 2 })
            Rule()
            Item("Copy style", function() CopyStyle(id) end)
            Item("Paste style", function() PasteStyle(id) end, { disabled = clipboard == nil or clipboard.from == id })
            Item("Reset element", function() ResetElement(id) end)
            Rule()
            Item("Remove", function() Remove(id) end, { destructive = true })
        elseif kind == "row" then
            local row = node.row
            local index = RowIndex(row)
            Item("Edit row", function() Select({ kind = "row", row = row }) end)
            Item("Insert row above", function() InsertRow(row, false) end, { disabled = not CanAddRow() })
            Item("Insert row below", function() InsertRow(row, true) end, { disabled = not CanAddRow() })
            Rule()
            Item("Move up", function() ShiftRow(row, -1) end, { disabled = index == 1 })
            Item("Move down", function() ShiftRow(row, 1) end, { disabled = index == #rowsShown })
            for _, align in ipairs(L.ALIGN) do
                Item("Align " .. align:lower(), function() AlignRow(row, align) end, { disabled = RowAlign(row) == align })
            end
            Rule()
            Item("Remove row", function() DeleteRow(row) end, { destructive = true })
        elseif kind == "slot" then
            Item("Remove empty row", function() pending = nil; Select({ kind = "background" }) end, { disabled = pending == nil })
        else
            if kind == "background" or kind == "border" then
                Item("Edit background", function() Select({ kind = "background" }) end)
                if Floating() and Look then
                    Item("Custom frame", function(on) Option("trackerCustomLook", on) end, { checked = Store.Get("trackerCustomLook") })
                end
                Item("Select whole tracker", function() Select({ kind = "tracker" }) end)
            else
                Item("Edit whole tracker", function() Select({ kind = "tracker" }) end)
                Item("Select background", function() Select({ kind = "background" }) end)
            end
            Rule()
            Item("Add row", function() AddRow() end, { disabled = not CanAddRow() })
            Item(Floating() and "Copy layout from the data bar" or "Copy layout from the on-screen tracker", CopySurface)
            Rule()
            if kind == "background" or kind == "border" then Item("Reset background", function() ResetFrame(false) end)
            else Item("Reset appearance", function() ResetFrame(true) end) end
        end
        return out
    end

    -----------------------------------------------------------------------
    -- Nodes: what can be selected on the canvas
    -----------------------------------------------------------------------
    local function Nodes(scale)
        if TextMode() then return {} end
        local fw, fh = stage.contentWidth, stage.contentHeight
        local out = {
            { key = "background", kind = "background", title = "Background", x = 0, y = 0, w = fw, h = fh },
            { key = "tracker", kind = "tracker", title = "Whole tracker", tab = SURFACES[target], x = 0, y = 0, w = fw, h = fh },
        }
        -- The frame's edge is its own object where the frame can be styled: four thin targets, one outline.
        if Floating() and Look then
            local t, whole = 9 / scale, { x = 0, y = 0, w = fw, h = fh }
            for side, edge in ipairs({ { -t * .6, -t * .6, fw + t * 1.2, t }, { -t * .6, fh - t * .4, fw + t * 1.2, t },
                { -t * .6, 0, t, fh }, { fw - t * .4, 0, t, fh } }) do
                out[#out + 1] = { key = side == 1 and "border" or "border:" .. side, kind = "border", title = "Border", outline = whole,
                    x = edge[1], y = edge[2], w = edge[3], h = edge[4], level = 9 }
            end
        end
        for i, info in ipairs(rowsShown) do
            out[#out + 1] = { key = "row:" .. info.row, kind = "row", row = info.row, title = "Row " .. i, handle = tostring(i), tools = true,
                x = 0, y = info.top - 1, w = fw, h = info.bottom - info.top + 2,
                drag = #rowsShown > 1 and "row:" .. info.row or nil }
        end
        for _, info in ipairs(rowsShown) do
            for _, entry in ipairs(info.parts) do
                local id, item = entry.id, entry.item
                out[#out + 1] = { key = "element:" .. id, kind = "element", id = id, title = Name(id), x = entry.x, y = entry.top,
                    w = entry.w, h = entry.h, drag = id,
                    resize = { value = item.size, min = 75, max = 140, step = 5, label = "Size %d%%" } }
                -- Click a selected element again to reach the icon or the text inside it.
                if sel.id == id and HasText(id) and entry.part.icon:IsShown() then
                    local iw, ih = entry.part.icon:GetWidth(), entry.part.icon:GetHeight()
                    out[#out + 1] = { key = "part:" .. id .. ":icon", kind = "part", id = id, part = "icon", title = Name(id) .. " icon",
                        x = entry.x, y = entry.top + (entry.h - ih) / 2, w = iw, h = ih, drag = id, level = 12 }
                    out[#out + 1] = { key = "part:" .. id .. ":text", kind = "part", id = id, part = "text", title = Name(id) .. " text",
                        x = entry.x + iw + 4, y = entry.top, w = math.max(1, entry.w - iw - 4), h = entry.h, drag = id, level = 12 }
                end
            end
        end
        if #rowsShown == 0 then
            out[#out + 1] = { key = "slot", kind = "slot", title = "Empty tracker", slot = "Drop elements here, or click one in the library",
                x = 8, y = 8, w = fw - 16, h = fh - 16, level = 12 }
        elseif pending then
            local after, above, below = PendingAfter(), nil, nil
            for _, info in ipairs(rowsShown) do
                if info.row <= after then above = info elseif not below then below = info end
            end
            local h = 34 / scale
            local y = above and below and (above.bottom + below.top) / 2 - h / 2 or below and -h - 36 / scale or fh + 6 / scale
            out[#out + 1] = { key = "slot", kind = "slot", title = "Empty row", slot = "Empty row: drop elements here", x = 0, y = y, w = fw, h = h, level = 12 }
        end
        return out
    end

    -----------------------------------------------------------------------
    -- Drag destinations, in content units
    -----------------------------------------------------------------------
    local function RowDrag(id) return type(id) == "string" and tonumber(id:match("^row:(%d)$")) or nil end
    local function CanGoOnNewRow(id) return #StoredRows(layout, id) < 4 end
    local function NewRowDestination(position)
        local above, below = rowsShown[position - 1], rowsShown[position]
        local y = above and below and (above.bottom + below.top) / 2 or above and above.bottom + 3 or below and below.top - 3 or 0
        return { kind = "new", afterRow = above and above.row or 0, line = "h", y = y, text = "Release to start a new row here." }
    end
    local function BesideDestination(info, entry, id, after)
        local index = L.Index(layout, entry.id)
        if not index then return end
        local before = entry.id
        if after then
            before = nil
            for i = index + 1, #layout.items do
                if layout.items[i].id ~= id then before = layout.items[i].id; break end
            end
        end
        return { kind = "row", row = info.row, before = before, align = entry.align, other = entry.id, line = "v",
            x = after and entry.x + entry.w + layout.spacing / 2 or entry.x - layout.spacing / 2,
            y = info.top, h = info.bottom - info.top,
            text = "Release to place it " .. (after and "after " or "before ") .. Name(entry.id) .. "." }
    end
    local function RowDestination(info, id, cx)
        local best, distance
        for _, entry in ipairs(info.parts) do
            if entry.id ~= id then
                local d = math.max(entry.x - cx, cx - entry.x - entry.w, 0)
                if not distance or d < distance then best, distance = entry, d end
            end
        end
        if best and distance <= 24 then return BesideDestination(info, best, id, cx > best.x + best.w / 2) end
        -- Open space snaps to the left, center or right third of the row.
        local inner = math.max(1, surface.width)
        local third = math.max(1, math.min(3, math.floor((cx - surface.padX) / inner * 3) + 1))
        return { kind = "row", row = info.row, align = L.ALIGN[third],
            zone = { surface.padX + inner * (third - 1) / 3, info.top, inner / 3, info.bottom - info.top },
            text = "Release to place it in this row, aligned " .. L.ALIGN[third]:lower() .. "." }
    end
    local function SlotDestination(id)
        local node = stage.byKey.slot
        if not node then return end
        local d = { zone = { node.x, node.y, node.w, node.h }, text = "Release to place it here." }
        if CanGoOnNewRow(id) then d.kind, d.afterRow = "new", pending and PendingAfter() or 0
        else d.kind, d.row = "row", 1 end
        return d
    end
    local function FindDestination(id)
        local from = RowDrag(id)
        if not from and library.frame:IsMouseOver() then
            -- Only a drag that began on the tracker removes: a short slip on a library tile must not.
            local origin = drag.Origin()
            local mine = origin and (origin == stage:Hit("element:" .. id) or origin == stage:Hit("part:" .. id .. ":icon")
                or origin == stage:Hit("part:" .. id .. ":text"))
            return mine and { kind = "remove", text = "Release to remove it from the tracker." } or nil
        end
        local cx, cy, inside = stage:Cursor()
        if not inside then return end
        if TextMode() then
            return not from and not Find(id) and { kind = "append", text = "Release to add it to the tracker." } or nil
        end
        local rows = rowsShown
        if #rows == 0 then return not from and SlotDestination(id) or nil end
        if from then
            -- A row lands on the nearest boundary between rows.
            local position = 1
            for _, info in ipairs(rows) do if cy > (info.top + info.bottom) / 2 then position = position + 1 end end
            local destination = NewRowDestination(position)
            destination.kind, destination.text = "moveRow", "Release to move the row here."
            return destination
        end
        local slot = stage.byKey.slot
        if slot and cy >= slot.y and cy <= slot.y + slot.h then return SlotDestination(id) end
        local position, nearest, distance
        if cy < rows[1].top - 2 then position = 1 elseif cy > rows[#rows].bottom + 2 then position = #rows + 1 end
        for i, info in ipairs(rows) do
            local below = rows[i + 1]
            if below and cy > info.bottom - 2 and cy < below.top + 2 then position = i + 1 end
            local d = math.max(info.top - cy, cy - info.bottom, 0)
            if not distance or d < distance then nearest, distance = info, d end
        end
        if position and CanGoOnNewRow(id) then return NewRowDestination(position) end
        return RowDestination(nearest, id, cx)
    end

    drag = V.Drag(w, {
        describe = function(id)
            local row = RowDrag(id)
            if row then return "Row " .. (RowIndex(row) or row), nil end
            return Name(id), PaletteIcon(id, L.BY_ID[id][4])
        end,
        start = function(id)
            local row = RowDrag(id)
            Select(row and { kind = "row", row = row } or { kind = "element", id = id })
        end,
        stamp = function() local s = Snapshot(target); s.surface = target; return s end,
        same = function(a, b) return a.surface == b.surface and SameSnapshot(a, b) end,
        find = FindDestination,
        show = function(destination, id)
            shownDestination = destination
            library.highlight(destination ~= nil and destination.kind == "remove")
            stage:ShowDestination(destination, id)
        end,
        drop = function(id, destination)
            local row = RowDrag(id)
            if destination.kind == "remove" then Remove(id)
            elseif destination.kind == "append" then Add(id)
            elseif row then PlaceRow(row, destination.afterRow)
            else
                sel = { kind = "element", id = id }
                Save(function(copy) return Arrange(copy, id, destination) end, nil, destination.kind == "new")
            end
        end,
    })

    -----------------------------------------------------------------------
    -- Panels and stage
    -----------------------------------------------------------------------
    local items = {}
    for _, component in ipairs(L.COMPONENTS) do
        items[#items + 1] = { component[1], component[2], PaletteIcon(component[1], component[4]), component[2], component[3] }
    end
    library = V.Library(w, w, 0, TOP, left, bodyHeight, items, {
        click = function(id)
            drag.Cancel()
            if Find(id) then Select({ kind = "element", id = id }) else Add(id) end
        end,
        bind = function(button, id) drag.Bind(button, id) end,
        used = "On the tracker. Click to select it.",
    })

    w.keepClear = function() if stage then return stage:SelectionRect() end end
    stage = V.Stage(w, w, left + gap, TOP, middle, bodyHeight, {
        measure = function()
            local actual = Store.Get(Floating() and "trackerScale" or "trackerBrokerScale")
                * UIParent:GetEffectiveScale() / stage.frame:GetEffectiveScale()
            if TextMode() then rowsShown = {}; return 480, 60, actual end
            local fw, fh = surface:Render(layout, Scenario(scenario), target)
            rowsShown = surface:Rows(layout)
            -- An empty tracker is drawn at a size that can be selected and filled; the game draws it 24 wide.
            if #rowsShown == 0 and editing then fw, fh = 300, 56 end
            return fw, fh, actual
        end,
        placed = function() if not TextMode() then surface:Dress(); surface:SetMouse(not editing) end end,
        nodes = Nodes,
        select = SelectNode,
        menu = Menu,
        resize = function(node, value, done)
            if done then
                draft = nil
                if not Configure(node.id, "size", value) then refresh() end
                return
            end
            draft = draft or L.Normalize(fixture or L.Get(target))
            local _, part = L.Index(draft, node.id)
            if part then part.size = value end
            layout = draft
            stage:Refresh()
        end,
        zoomed = function() bar:Paint() end,
        idle = function()
            if TextMode() then return "Text for data bars that cannot draw the layout. Choose Painted layout to arrange elements directly." end
            if #rowsShown == 0 then return "This tracker is empty. Drag elements in, click one in the library, or pick a preset." end
            return "Click any part of the tracker to edit it. Drag elements and rows to arrange them."
        end,
        add = { label = "Add row", click = function() AddRow() end, enabled = CanAddRow, why = function()
            if pending then return "Fill the empty row first." end
            return #StoredRows(layout) >= 4 and "The tracker holds up to four rows." or "Adds an empty row. It is saved once it holds an element."
        end },
    })
    stage:SetDrag(drag)
    surface = Surface(stage.box)
    brokerText = U.Text(stage.frame, "", "body", 24, 0, middle - 64)
    brokerText:ClearAllPoints(); brokerText:SetPoint("CENTER"); brokerText:SetJustifyH("CENTER")

    -- Until a layout is saved, the game draws the classic tracker instead of this one.
    classic = CreateFrame("Frame", nil, stage.overlay); classic:SetFrameLevel(stage.overlay:GetFrameLevel() + 37)
    U.Place(classic, stage.overlay, 4, 4, middle - 8, 34)
    S.Surface(classic, "raised", "BACKGROUND", -2)
    U.Text(classic, "In game you still see the classic tracker. Any layout change here switches to this one.", "supporting", 10, 10, middle - 130)
    U.Button(classic, "Use it now", middle - 116, 3, 100, function() Commit(L.Get(target)) end, "primary", 28)

    -----------------------------------------------------------------------
    -- Toolbar
    -----------------------------------------------------------------------
    -- which surface is edited is chosen in the workspace selector above the page
    w.workspaceState = function() return target end
    w.SetWorkspace = function(value) if value ~= target then SetTarget(value) end end
    local presetButton
    presetButton = U.Button(w, "Presets", 0, 0, 126, function() drag.Cancel(); presets.popover:Toggle(); refresh() end, "dropdown", 32)
    local chevron = C.Art(w.ctx, presetButton, "Controls/dropdown_chevron", "OVERLAY"); chevron:SetSize(14, 10); chevron:SetPoint("RIGHT", -8, 0)
    local scenarios = C.Dropdown(w.ctx, w, 152, SCENARIOS, scenario, function(value) drag.Cancel(); scenario = value; refresh() end, { menuWidth = 230 })
    U.Place(scenarios, w, 134, 0, 152, 32)
    C.Tooltip(w.ctx, scenarios, { title = "Sample run", text = "Example data for this preview. It never changes your run history.", width = 220 })
    local hosts = C.Dropdown(w.ctx, w, 160, HOSTS, host, function(value) drag.Cancel(); host = value; stage.factor = nil; refresh() end)
    U.Place(hosts, w, 294, 0, 160, 32)
    C.Tooltip(w.ctx, hosts, { title = "How the data bar shows it", text = "Bars that support it draw the painted layout. Others show text.", width = 220 })
    -- the on-screen tracker's on/off switch sits above the canvas; the data bar tracker keeps its own
    local shownSwitch = C.Check(w.ctx, w, "On-screen tracker", Store.Get("trackerShown"), function(v) Option("trackerShown", v) end,
        true, { width = 240 })
    U.Place(shownSwitch, w, 466, 0, 240, 32)
    C.Tooltip(w.ctx, shownSwitch, { title = "On-screen tracker", text = "Show the tracker in dungeons and raids. Turning it off keeps your design and leaves the data bar tracker alone.", width = 240 })
    shownSwitch:SetShown(Floating())
    sync[#sync + 1] = function() shownSwitch:SetValue(Store.Get("trackerShown")); shownSwitch:SetShown(Floating()) end
    -- the canvas takes the side panels' room while previewing or maximized
    local function Arrange()
        local full = maximized or not editing
        library.frame:SetShown(not full); inspector:SetShown(not full); context.frame:SetShown(editing)
        stage:SetArea(full and 0 or left + gap, full and width or middle)
        context:SetArea(stage:Chrome(2))
        refresh()
    end
    bar = V.Toolbar(w, w, width, 0, stage, {
        undo = Undo, redo = Redo,
        depth = function() local h = history.Sync(target); return #h.undo + (pending and 1 or 0), #h.redo end,
        preview = function(on)
            editing = not on
            stage:SetEditing(editing)
            Arrange()
        end,
        maximize = function(on)
            maximized = on
            Arrange()
        end,
    })

    -----------------------------------------------------------------------
    -- Preset popover
    -----------------------------------------------------------------------
    local popover = V.Popover(w, presetButton, 640, 392)
    U.Section(popover, "Presets", 14, 11, 300)
    U.Text(popover, "Replaces this tracker's layout. Colors, text and frame stay as they are.", "supporting", 14, 37, 420)
    local copyButton = U.Button(popover, "", 640 - 14 - 190, 12, 190, CopySurface, "secondary", 30)
    local function Candidate(name)
        if name ~= "Custom" then return L.Preset(name) end
        return layout.preset == "Custom" and layout or L.Custom(target)
    end
    presets = { popover = popover, cards = V.PresetCards(popover, 14, 64, 612, L.PRESETS, 2, 100, function(art, aw, ah)
        return S.TrackerSample(w, art, aw, ah, { thumbnail = true })
    end, function(name)
        local value = Candidate(name)
        if value then
            pending = nil
            if sel.kind ~= "tracker" then sel = { kind = "background" } end
            stage.factor = nil
            Commit(value)
        end
    end) }
    local function PaintPresets()
        presetButton:SetLabel(layout.preset == "Custom" and "Presets" or layout.preset)
        if not popover:IsShown() then return end
        copyButton:SetLabel(Floating() and "Copy from data bar" or "Copy from on-screen")
        for name, preset in pairs(presets.cards) do
            local value = Candidate(name)
            preset.card:SetSelected(name == layout.preset)
            preset.card:SetEnabled(value ~= nil)
            preset.label:SetText(name == "Custom" and not value and "No saved custom" or name)
            preset.paint:Paint(value or { items = {}, spacing = 8, align = "Left" }, Scenario(scenario), target)
        end
    end

    -----------------------------------------------------------------------
    -- Inspector
    -----------------------------------------------------------------------
    inspector = V.Panel(w.ctx, w, width - right, TOP, right, bodyHeight)
    w.inspectorFrame = inspector
    local inner = right - 34
    local title = U.Text(inspector, "", "sectionTitle", 12, 9, right - 90); title:SetMaxLines(2); title:SetWordWrap(true)
    local crumbs = V.Breadcrumb(w, inspector, 12, 8, right - 24)
    local divide = C.Divider(w.ctx, inspector)
    local art = inspector:CreateTexture(nil, "ARTWORK"); art:SetSize(30, 30); art:Hide()
    local detail = U.Text(inspector, "", "supporting", 12, 58, right - 24); detail:SetMaxLines(5)
    stack = V.Stack(w, inspector, 10, 100, inner, bodyHeight - 110)

    local fields, rowTarget = {}, {}  -- registered setting id -> its control; registered setting or section id -> selection that shows its control
    local panelOf, building = {}, nil  -- registered setting id -> the drop-down panel holding it
    local function Own(field, kind, rowId)
        if field and rowId then
            w.focus[rowId], fields[rowId] = field, field
            rowTarget[rowId] = kind
            panelOf[rowId] = building
        end
        return field
    end
    local function Is(...)
        local wanted = {}
        for _, kind in ipairs({ ... }) do wanted[kind] = true end
        return function() return wanted[sel.kind] == true end
    end
    local function All(...)
        local tests = { ... }
        return function() for _, test in ipairs(tests) do if not test() then return false end end; return true end
    end
    local function Present() return sel.id ~= nil and Find(sel.id) ~= nil end
    local OnElement = All(Is("element"), Present)
    local OnPart = All(Is("part"), Present)
    local function PartValue(key, fallback) local part = sel.id and Find(sel.id); if part then return part[key] end; return fallback end

    -- One slider drag, one typed value or one color session is one undo step.
    local function Slider(caption, lo, hi, get, write, shown, unit)
        return stack:Field(caption, shown, function(f)
            local live = V.Live(caption .. lo .. hi, get, write)
            local control = C.NumericSlider(w.ctx, f, inner, lo, hi, 1, get(), live.Commit, live.Preview, unit)
            sync[#sync + 1] = function() if not live.Active() then control:SetValue(get()) end end
            return control
        end)
    end
    local function Color(caption, get, write, shown)
        return stack:Field(caption, shown, function(f)
            local live = V.Live(caption, get, write)
            local last = get()
            local control = C.ColorPicker(w.ctx, f, inner, { value = { RGB(last) }, alpha = false,
                preview = function(r, g, b) live.Preview(Hex(r, g, b)) end,
                commit = function(r, g, b) live.Commit(Hex(r, g, b)) end, onClose = live.Done })
            sync[#sync + 1] = function()
                local value = get()
                -- Setting the swatch closes an open color session, so only a change made elsewhere does it.
                if value ~= last and not live.Active() then control:SetValue(RGB(value)) end
                if not live.Active() then last = value end
            end
            return control
        end)
    end
    local function Check(caption, get, write, shown)
        local f = stack:Frame(28, shown)
        f.control = C.Check(w.ctx, f, caption, get(), write, false, { plain = true })
        U.Place(f.control, f, 0, 0, inner, 28)
        sync[#sync + 1] = function() f.control:SetValue(get()) end
        return f
    end
    -- The registered media choices in the shared browser.
    local function Media(caption, rowId, get, write, shown)
        local row = K.rowsById[rowId]
        local media = row and U.MediaForRow(row)
        if not row then return end
        return stack:Field(caption, shown, function(f)
            local control
            if media then control = C.MediaSelector(w.ctx, f, inner, media.kind, get(), write, media.options)
            else control = C.Dropdown(w.ctx, f, inner, row.choices, get(), write, { maxRows = 7, searchable = true }) end
            local last = get()
            sync[#sync + 1] = function()
                local value = get()
                if value ~= last then last = value; control:SetValue(value) end
            end
            return control
        end)
    end
    local function Buttons(shown, ...)
        local specs = { ... }
        local f = stack:Frame(32, shown)
        local each = math.floor((inner - (#specs - 1) * 6) / #specs)
        for i, item in ipairs(specs) do
            local b = U.Button(f, item[1], (i - 1) * (each + 6), 0, each, item[2], item.variant or "secondary", 30)
            if item.enabled then sync[#sync + 1] = function() b:SetEnabled(item.enabled()) end end
        end
        return f
    end
    local function Align(caption, get, write, shown)
        return stack:Field(caption, shown, function(f)
            local control = V.AlignButtons(w, f, inner, write)
            sync[#sync + 1] = function() control:SetValue(get()) end
            return control
        end)
    end

    -- What the context bar does not hold
    stack:Text("This element is not on the tracker.", "body", All(Is("element"), function() return not Present() end))
    stack:Field("Most portraits shown", All(OnElement, function() return sel.id == "portraits" end), function(f)
        local control = C.Stepper(w.ctx, f, inner, 1, 7, 1, PartValue("count", 5), function(v) Configure(sel.id, "count", v) end)
        sync[#sync + 1] = function() control:SetValue(PartValue("count", 5)) end
        return control
    end)
    stack:Text("Defeated bosses are always dimmed and crossed out.", "supporting", All(OnElement, function() return sel.id == "portraits" end))

    -- Whole tracker
    local function Key(suffix) return (Floating() and "tracker" or "trackerBroker") .. suffix end
    local OnTracker = Is("tracker")
    Slider("Scale", 60, 160, function() return math.floor(Store.Get(Key("Scale")) * 100 + .5) end,
        function(v, merge) Option(Key("Scale"), v / 100, merge) end, OnTracker, "%")
    stack:Heading("Layout for every row", All(Is("tracker", "row")))
    Slider("Space between elements", 2, 24, function() return layout.spacing end,
        function(v, merge) Save(function(copy) copy.spacing = v end, merge) end, Is("tracker", "row"), "px")
    Align("Default alignment", function() return layout.align end,
        function(v) Save(function(copy) copy.align = v end) end, OnTracker)
    Check("Keep everything on one row", function() return layout.single end,
        function(v) pending = nil; Save(function(copy) copy.single = v end) end, OnTracker)
    stack:Heading("Visibility", OnTracker)
    for i, pair in ipairs({ { "trackerHoverOnly", "Show on mouseover" }, { "trackerLocked", "Lock in place" }, { "trackerBrokerShown", "Enable tracker feed" },
        { "trackerBrokerOutside", "Show outside runs" }, { "trackerBrokerRich", "Icons in text hosts" } }) do
        local key, floating = pair[1], i <= 2
        Check(pair[2], function() return Store.Get(key) end, function(v) Option(key, v) end,
            All(OnTracker, function() return Floating() == floating end))
    end

    -- Background
    local OnBackground = Is("background")
    local OnSurface = Is("background", "border")
    local OnFrame = All(OnSurface, function() return Floating() and Look ~= nil end)
    local function Custom() return Store.Get("trackerCustomLook") == true end
    local function Forged(id) return R.FrameLook ~= nil and id == R.FrameLook.QUIET_BORDER end
    -- The forged frame has its own artwork, so color, thickness and opacity do not apply to it.
    local function BorderDrawn()
        local border = Look and Look.Get("borderTexture")
        return Custom() and border ~= "none" and not Forged(border)
    end
    -- The settings material is dark already, so it takes a neutral fill instead of the walnut tint.
    local function Fill(id)
        if id ~= "Quiet Forged" then return Style("bgTexture", id) end
        return Do(function()
            if not Store.Get("trackerCustomLook") then Store.Set("trackerCustomLook", true) end
            Look.Set("bgColor", "ffd4d4d4")
            Look.Set("bgOpacity", 98)
            return Look.Set("bgTexture", id)
        end)
    end

    -----------------------------------------------------------------------
    -- The context bar: what is edited often, in one place. Its panels reuse the inspector's controls.
    -----------------------------------------------------------------------
    local sideStack, sideInner = stack, inner
    local chromeX, chromeY, chromeWidth = stage:Chrome(2)
    context = V.ContextBar(w, w, chromeX, chromeY, chromeWidth, 0)
    context:Scope(function()
        local kind = sel.kind
        if kind == "tracker" then return "Whole tracker"
        elseif kind == "background" then return "Background"
        elseif kind == "border" then return "Border"
        elseif kind == "slot" then return "Empty row"
        elseif kind == "row" then return "Row " .. (RowIndex(sel.row) or sel.row)
        elseif sel.id then return Name(sel.id) .. (kind == "part" and " · " .. sel.part or "") end   -- the inspector's own name
        return "Select"   -- the inspector already says that nothing is selected
    end)
    local function Action(id, text, shown, click, options, group)
        options = options or {}
        options.text = text
        local b = V.ToolButton(w.ctx, w, id, click, options)
        return context:Add(b, { shown = shown, group = group, paint = options.paint, enabled = options.enabled, side = options.side })
    end
    local function Toggle(text, shown, available, get, write, title)
        local b
        b = Action("toggle", text, shown, function() write(not get()) end,
            { label = title, enabled = available, paint = function() b:SetSelected(available() and get() == true) end }, "show")
        return b
    end
    -- A drop-down panel under a bar button; build() adds its controls with the inspector's helpers.
    local function Panel(text, art, shown, group, title, build, options)
        local anchor
        local popover
        options = options or {}
        options.art, options.chevron, options.label = art, true, title
        anchor = Action("panel", text, shown, function() popover:Toggle(); refresh() end, options, group)
        popover = V.Popover(w, anchor, sideInner + 34, 200)
        local body = V.Stack(w, popover, 12, 12, sideInner, 176)
        local panel = { popover = popover, stack = body }
        panels[#panels + 1] = panel
        stack, building = body, popover
        build()
        stack, building = sideStack, nil
        return popover
    end

    Action("add", "Add to tracker", All(Is("element"), function() return not Present() end), function() Add(sel.id) end, { art = "add", variant = "primary" })
    Action("removeSlot", "Remove empty row", All(Is("slot"), function() return pending ~= nil end),
        function() pending = nil; Select({ kind = "background" }) end)

    -- Elements and their parts
    local ShowsIcon = All(Present, function() return HasIcon(sel.id) and (sel.kind == "element" or sel.kind == "part" and sel.part == "icon") end)
    local ShowsLabel = All(Present, function() return HasLabel(sel.id) and (sel.kind == "element" or sel.kind == "part" and sel.part == "text") end)
    do
        -- an open eye while the element shows, a struck one while it is hidden
        local eye
        eye = Action("toggle", nil, Present, function() Configure(sel.id, "visible", not PartValue("visible", true)) end,
            { art = "preview", label = "Show or hide this element", enabled = OnElement, paint = function()
                eye:SetArtName(PartValue("visible", true) and "preview" or "hide")
            end }, "show")
    end
    -- Offered for every element and disabled where it has none, so the rest of the bar stays put.
    Toggle("Icon", Present, ShowsIcon, function() return PartValue("icon", true) end, function(v)
        local id = sel.id
        if not v and sel.kind == "part" then sel = { kind = "element", id = id } end
        Configure(id, "icon", v)
    end, "Show its icon")
    Toggle("Label", Present, ShowsLabel, function() return PartValue("label", false) end,
        function(v) Configure(sel.id, "label", v) end, "Show its label")
    do
        local f = CreateFrame("Frame", nil, w); f:SetSize(150, 30)
        local caption = C.Text(w.ctx, f, "supporting", "Size", "supportText"); caption:SetPoint("LEFT")
        local control = C.Stepper(w.ctx, f, 104, 75, 140, 5, 100, function(v) if sel.id then Configure(sel.id, "size", v) end end)
        control:SetPoint("RIGHT")
        context:Add(f, { group = "size", shown = Present, width = 150, paint = function() control:SetValue(PartValue("size", 100)) end })
    end
    local function AlignControl(shown, get, write, title, available)
        local control = V.AlignButtons(w, w, 98, write)
        control:SetSize(98, 30)
        context:Add(control, { group = "align", shown = shown, width = 98, paint = function()
            control:SetEnabled(not available or available() == true)
            control:SetValue(get())
        end })
        return title
    end
    AlignControl(Present, function() local part = sel.id and Find(sel.id); return part and (part.align or layout.align) end,
        function(v) Configure(sel.id, "align", v) end, nil, OnElement)
    Action("earlier", nil, Present, function() Shift(sel.id, -1) end,
        { enabled = function() return OnElement() and Neighbour(sel.id, -1) ~= nil end }, "align")
    Action("later", nil, Present, function() Shift(sel.id, 1) end,
        { enabled = function() return OnElement() and Neighbour(sel.id, 1) ~= nil end }, "align")

    -- Rows
    local OnRow = Is("row")
    AlignControl(OnRow, function() return sel.kind == "row" and RowAlign(sel.row) or nil end, function(v) AlignRow(sel.row, v) end)
    local function CanAdd(b) b:SetEnabled(CanAddRow()) end
    Action("insertAbove", "Insert above", OnRow, function() InsertRow(sel.row, false) end, { art = "add_row", paint = CanAdd }, "rows")
    Action("insertBelow", "Insert below", OnRow, function() InsertRow(sel.row, true) end, { art = "add_row", paint = CanAdd }, "rows")
    Action("rowUp", nil, OnRow, function() ShiftRow(sel.row, -1) end,
        { paint = function(b) b:SetEnabled(sel.kind == "row" and (RowIndex(sel.row) or 1) > 1) end }, "move")
    Action("rowDown", nil, OnRow, function() ShiftRow(sel.row, 1) end,
        { paint = function(b) b:SetEnabled(sel.kind == "row" and (RowIndex(sel.row) or #rowsShown) < #rowsShown) end }, "move")
    Action("removeRow", nil, OnRow, function() DeleteRow(sel.row) end, { side = "end" }, "destroy")

    -- Background
    local frames
    do
        local f = CreateFrame("Frame", nil, w); f:SetSize(160, 30)
        local control = C.Segmented(w.ctx, f, 160, { { value = "walnut", label = "Walnut" }, { value = "custom", label = "Custom" } },
            Custom() and "custom" or "walnut", function(v) Option("trackerCustomLook", v == "custom") end)
        control:SetAllPoints()
        frames = context:Add(f, { group = "frame", shown = OnFrame, width = 160,
            paint = function() control:SetValue(Custom() and "custom" or "walnut") end })
    end
    Own(frames, "background", "adventureTrackerCustomLook")
    local function Choices(kind, list)
        return function()
            local out = {}
            for _, choice in ipairs(list()) do
                local path, state = Look.Resolve(kind, choice[1])
                -- Borders another addon draws have no file to picture; the browser below still lists them.
                local forged = kind == "border" and Forged(choice[1])
                if state == "ok" or state == "none" or forged then
                    out[#out + 1] = { value = choice[1], label = choice[2], path = path, border = kind == "border",
                        thin = choice[1] == "solid", flat = path == WHITE, forged = forged }
                end
            end
            return out
        end
    end
    local function Thumbs(count, entries, get, pick, shown)
        local size = math.floor((sideInner - (count - 1) * 4) / count)
        local f = stack:Frame(size, shown)
        f.control = V.Thumbnails(w, f, sideInner, count, { entries = entries, pick = pick })
        U.Place(f.control, f, 0, 0)
        sync[#sync + 1] = function() if not shown or shown() then f.control:SetValue(get()) end end
    end
    Panel("Fill", "fill", OnBackground, "frame", "Background fill", function()
        local opacity = Slider("Background opacity", 0, 100, function()
            if Floating() and Custom() and Look then return Look.Get("bgOpacity") end
            return Store.Get(Key("Opacity"))
        end, function(v, merge)
            if Floating() and Custom() and Look then Style("bgOpacity", v, merge) else Option(Key("Opacity"), v, merge) end
        end, OnBackground, "%")
        stack:Text("The data bar always uses the walnut frame. Only its opacity can be changed.", "supporting",
            All(OnBackground, function() return not Floating() end))
        if not Look then return end
        Own(opacity, "background", LOOK_PAGE .. "BgOpacity")
        local function Texture() return Custom() and Look.Get("bgTexture") or nil end
        Thumbs(4, Choices("background", Look.BackgroundChoices), Texture, Fill, OnFrame)
        Own(Media("All textures", LOOK_PAGE .. "BgTexture", function() return Look.Get("bgTexture") end,
            Fill, OnFrame), "background", LOOK_PAGE .. "BgTexture")
        Own(Color("Fill color", function() return Look.Get("bgColor") end, function(v, merge) Style("bgColor", v, merge) end, OnFrame),
            "background", LOOK_PAGE .. "BgColor")
    end)
    if Look then
        Panel("Border", "border", OnFrame, "frame", "Background border", function()
            local function Border() return Custom() and Look.Get("borderTexture") or nil end
            Thumbs(4, Choices("border", Look.BorderChoices), Border, function(v) Style("borderTexture", v) end, OnFrame)
            Own(Media("All borders", LOOK_PAGE .. "BorderTexture", function() return Look.Get("borderTexture") end,
                function(v) Style("borderTexture", v) end, OnFrame), "background", LOOK_PAGE .. "BorderTexture")
            Slider("Frame corner size", 25, 150, function() return Store.Get("trackerFrameScale") end,
                function(v, merge) Option("trackerFrameScale", v, merge) end,
                All(OnFrame, function() return Custom() and Forged(Look.Get("borderTexture")) end), "%")
            local OnBorder = All(OnFrame, BorderDrawn)
            Own(Color("Border color", function() return Look.Get("borderColor") end, function(v, merge) Style("borderColor", v, merge) end, OnBorder),
                "background", LOOK_PAGE .. "BorderColor")
            local limits = Look.LIMITS
            Own(Slider("Border thickness", limits.borderSize[1], limits.borderSize[2], function() return Look.Get("borderSize") end,
                function(v, merge) Style("borderSize", v, merge) end, OnBorder, "px"), "background", LOOK_PAGE .. "BorderSize")
            Own(Slider("Border opacity", limits.borderOpacity[1], limits.borderOpacity[2], function() return Look.Get("borderOpacity") end,
                function(v, merge) Style("borderOpacity", v, merge) end, OnBorder, "%"), "background", LOOK_PAGE .. "BorderOpacity")
        end)
    end

    -- Text belongs to the whole tracker, so the button says so wherever it appears.
    local OnText = All(Floating, function()
        return sel.kind == "tracker" or sel.kind == "part" and sel.part == "text" or OnElement() and HasText(sel.id)
    end)
    local textHeading
    local textPanel = Panel("Tracker text", "text", OnText, "text", "Font, size and color for the whole tracker", function()
        textHeading = stack:Heading("Text of the whole tracker", OnText)
        Own(Media("Font", "adventureTrackerFont", function() return Store.Get("trackerFont") end,
            function(v) Option("trackerFont", v) end, OnText), "tracker", "adventureTrackerFont")
        Own(Slider("Text size", 60, 160, function() return Store.Get("trackerTextScale") end,
            function(v, merge) Option("trackerTextScale", v, merge) end, OnText, "%"), "tracker", "adventureTrackerTextScale")
        Own(Check("Use one text color", function() return Store.Get("trackerTextColorOn") end,
            function(v) Option("trackerTextColorOn", v) end, OnText), "tracker", "adventureTrackerTextColorOn")
        Own(Color("Text color", function() return Store.Get("trackerTextColor") end, function(v, merge)
            Do(function()
                if not Store.Get("trackerTextColorOn") then Store.Set("trackerTextColorOn", true) end
                return Store.Set("trackerTextColor", v)
            end, merge)
        end, OnText), "tracker", "adventureTrackerTextColor")
    end, { side = "end" })

    Action("reset", nil, Present, function() ResetElement(sel.id) end, { side = "end", enabled = OnElement }, "destroy")
    Action("remove", nil, Present, function() Remove(sel.id) end, { side = "end", enabled = OnElement }, "destroy")
    Action("reset", nil, OnSurface, function() ResetFrame(false) end, { label = "Reset background", side = "end" }, "destroy")

    -- with nothing selected the inspector offers what is not an element, so it is never a blank column
    Buttons(Is("none"), { "Whole tracker", function() Select({ kind = "tracker" }) end })
    Buttons(Is("none"), { "Background", function() Select({ kind = "background" }) end })
    Buttons(All(Is("none"), function() return Floating() and Look ~= nil end), { "Border", function() Select({ kind = "border" }) end })
    Buttons(All(OnBackground, function() return Floating() and Look ~= nil end), { "Edit its border", function() Select({ kind = "border" }) end })
    Buttons(Is("border"), { "Edit the fill behind it", function() Select({ kind = "background" }) end })
    stack:Heading("Space", All(OnBackground, Floating))
    Own(Slider("Padding", 0, 32, function() return Store.Get("trackerPadding") end,
        function(v, merge) Option("trackerPadding", v, merge) end, All(OnBackground, Floating), "px"), "background", "adventureTrackerPadding")

    -- Position and layer: the registered controls. The position is saved at once and is not part of undo.
    local OnPlace = All(OnTracker, Floating)
    local placeHeading = stack:Heading("Position and layer", OnPlace)
    local page = K.pages[LOOK_PAGE]
    local strata = K.rowsById.adventureTrackerStrata
    if strata then
        Own(stack:Field("Layer", OnPlace, function(f)
            local control = C.Dropdown(w.ctx, f, inner, strata.choices, Store.Get("trackerStrata"), function(v) Option("trackerStrata", v) end)
            sync[#sync + 1] = function() control:SetValue(Store.Get("trackerStrata")) end
            return control
        end), "tracker", "adventureTrackerStrata")
    end
    local places = { slider = true, button = true }
    local resetRow
    for _, row in ipairs(page and page.rows or {}) do
        if row.reset then resetRow = row
        elseif places[row.kind] and not w.focus[row.id] then
            local field = U.Field(stack.body, row.id, 0, 0, inner, { stacked = true })
            if field then
                stack:Add(field, 58, All(OnPlace, function() return row:Shown() == true end))
                rowTarget[row.id] = "tracker"
            end
        end
    end
    local resets = Buttons(OnTracker, { "Reset appearance", function() ResetFrame(true) end })
    if resetRow then Own(resets, "tracker", resetRow.id) end
    for _, row in ipairs(page and page.rows or {}) do
        if row.kind == "header" then
            local name = row:GetName()
            local kind = name == "Frame" and "background" or "tracker"
            Own(kind == "background" and frames or name == "Text" and textHeading or placeHeading, kind, row.id)
            if kind == "tracker" and name == "Text" then panelOf[row.id] = textPanel end
        end
    end

    -- Tracker > Row 1 > Gold looted: each step selects what contains the next.
    local function Trail()
        local kind = sel.kind
        if kind == "none" or kind == "tracker" then return {} end
        local steps = { { "Tracker", function() Select({ kind = "tracker" }) end } }
        local function RowStep(row)
            steps[#steps + 1] = { "Row " .. (RowIndex(row) or row), function() Select({ kind = "row", row = row }) end }
        end
        if kind == "background" or kind == "border" then steps[#steps + 1] = { kind == "border" and "Border" or "Background" }
        elseif kind == "row" then RowStep(sel.row)
        elseif kind == "slot" then steps[#steps + 1] = { "Empty row" }
        elseif sel.id then
            local part = Find(sel.id)
            if part then RowStep(layout.single and 1 or part.row) end
            local id = sel.id
            steps[#steps + 1] = { Name(id), function() Select({ kind = "element", id = id }) end }
            if kind == "part" then steps[#steps + 1] = { sel.part == "icon" and "Icon" or "Text" } end
        end
        return steps
    end
    local function PaintHeader()
        local kind, name, words = sel.kind, "Nothing selected", "Click any part of the tracker to edit it."
        local picture
        if kind == "tracker" then name, words = SURFACES[target], "Scale, visibility and shared text"
        elseif kind == "background" then name, words = "Background", Floating() and "The fill behind the tracker" or "The frame behind the data bar tracker"
        elseif kind == "border" then name, words = "Border", "The frame around the tracker"
        elseif kind == "slot" then name, words = pending and "Empty row" or "Empty tracker", "Drag elements into it, or click one in the library."
        elseif kind == "row" then
            local count, hidden = 0, 0
            for _, part in ipairs(RowItems(sel.row)) do count = count + 1; if not part.visible then hidden = hidden + 1 end end
            name = "Row " .. (RowIndex(sel.row) or sel.row)
            words = count .. (count == 1 and " element" or " elements") .. (hidden > 0 and ", " .. hidden .. " hidden" or "")
        elseif sel.id then
            local part = Find(sel.id)
            name = Name(sel.id)
            picture = PaletteIcon(sel.id, L.BY_ID[sel.id][4])
            words = L.BY_ID[sel.id][3]
            if part then
                if not part.visible then words = "Hidden. Turn it on with the eye above."
                elseif not TextMode() and not stage.byKey["element:" .. sel.id] then words = "This sample run has nothing to show for it."
                elseif kind == "part" then words = sel.part == "icon" and "The icon follows the element's size." or "The text follows the element's size." end
            end
        end
        local top = 8 + crumbs:Set(Trail())
        local left = picture and 50 or 12
        art:SetShown(picture ~= nil)
        if picture then art:SetTexture(picture); art:ClearAllPoints(); art:SetPoint("TOPLEFT", inspector, "TOPLEFT", 12, -(top + 2)) end
        title:SetWidth(right - left - 10); title:SetText(name)
        U.Place(title, inspector, left, top + 4, right - left - 10)
        local below = top + 8 + math.max(30, math.ceil(title:GetStringHeight() or 20))
        detail:SetText(words)
        U.Place(detail, inspector, 12, below, right - 24)
        below = below + math.ceil(detail:GetStringHeight() or 14) + 10
        U.Place(divide, inspector, 10, below - 5, right - 20, 1)
        U.Place(stack.scroll, inspector, 10, below, inner, bodyHeight - below - 10)
    end

    -----------------------------------------------------------------------
    -- Painting
    -----------------------------------------------------------------------
    local function Paint()
        layout = Current()
        history.Sync(target)
        if drag.Stale() then drag.Cancel() end
        -- A selection that no longer exists falls back to what contained it.
        if sel.kind == "slot" and not pending and #StoredRows(layout) > 0 then sel = { kind = "background" } end
        if sel.kind == "part" and not Find(sel.id) then sel = { kind = "background" } end
        if sel.kind == "border" and not (Floating() and Look) then sel = { kind = "background" } end
        local textMode = TextMode()
        stage:Select(KeyOf(sel))
        stage.box:SetShown(not textMode)
        stage:Refresh()
        if sel.kind == "row" and not textMode and not RowIndex(sel.row) then
            sel = { kind = "background" }
            stage:Select("background"); stage:Refresh()
        end
        brokerText:SetShown(textMode)
        if textMode then
            brokerText:SetText(A.Broker.TrackerText(layout, Scenario(scenario), host == HOSTS[3] and Store.Get("trackerBrokerRich")))
        end
        local _, saved = L.Get(target)
        classic:SetShown(Floating() and not saved and not fixture)
        if S.PaintWorkspaces then S.PaintWorkspaces() end
        scenarios:SetValue(scenario)
        hosts:SetShown(not Floating()); hosts:SetValue(host)
        bar:Paint()
        PaintPresets()
        library:Paint(function(id)
            local part = Find(id)
            if not part then return false, nil, false end
            return true, not part.visible and "On the tracker but hidden. Click to select it." or nil, part.visible
        end, sel.id)
        if editing then
            PaintHeader()
            context:Paint()
            for _, fn in ipairs(sync) do fn() end
            stack:Layout()
            for _, panel in ipairs(panels) do
                local tall = math.min(430, panel.stack:Layout() + 24)
                panel.popover:SetHeight(tall); panel.stack.scroll:SetHeight(tall - 24)
            end
        end
    end
    refresh = function()
        -- Hiding a control can end a color session, which writes and asks for another paint.
        if refreshing then again = true; return end
        refreshing = true
        for _ = 1, 3 do
            again = false
            local ok, err = pcall(Paint)
            if not ok then refreshing = false; error(err, 0) end
            if not again then break end
        end
        refreshing = false
    end
    U.OnRefresh(w, refresh)
    w:SetHeight(HEIGHT)
    refresh()
    w:HookScript("OnHide", function()
        fixture, draft, pending = nil, nil, nil
        stage:CloseMenu(); popover:Hide()
        for _, panel in ipairs(panels) do panel.popover:Hide() end
        if not editing then bar:SetPreview(false) end
        if bar:Maximized() then bar:SetMaximized(false) end
    end)

    -----------------------------------------------------------------------
    -- Routes and search
    -----------------------------------------------------------------------
    local function Show(kind)
        if not editing then bar:SetPreview(false) end
        if not Floating() then SetTarget("floating") end
        return Select({ kind = kind })
    end
    function w:SetRoute(key)
        if key == LOOK_PAGE then Show("background") end
    end
    w.selectRow = function(id)
        local kind = rowTarget[id]
        if not kind then return end
        Show(kind)
        if panelOf[id] then panelOf[id]:Open(); refresh() end
        -- A border control is only drawn for a frame that has one.
        if fields[id] then w.focus[id] = fields[id]:IsVisible() and fields[id] or kind == "background" and frames or fields[id] end
    end
    function w:RevealSetting(frame) stack:Reveal(frame) end

    -----------------------------------------------------------------------
    -- Review poses. Layouts shown for a capture are never saved.
    -----------------------------------------------------------------------
    local function Pose(value)
        drag.Cancel(); stage:CloseMenu(); popover:Hide()
        for _, panel in ipairs(panels) do panel.popover:Hide() end
        if not editing then bar:SetPreview(false) end
        if bar:Maximized() then bar:SetMaximized(false) end
        if target ~= "floating" then SetTarget("floating") end
        host, stage.factor, fixture = HOSTS[1], nil, value
        layout = Current()
    end
    local function Sample(rows)
        local list = {}
        for row, ids in ipairs(rows) do
            for _, spec in ipairs(ids) do list[#list + 1] = { id = spec[1], row = row, align = spec[2], count = spec[3] } end
        end
        return L.Normalize({ version = 1, preset = "Custom", spacing = 8, align = "Left", items = list })
    end
    local function OneRow() return Sample({ { { "name" }, { "portraits", "Left", 7 }, { "deaths", "Right" }, { "time", "Right" } } }) end
    local function TwoRows()
        return Sample({ { { "emblem" }, { "name" }, { "bosses", "Right" }, { "time", "Right" } },
            { { "portraits", "Left", 7 }, { "gold", "Right" }, { "wipes", "Right" }, { "deaths", "Right" } } })
    end
    local review = w.review
    function review.selectBackground() Pose(TwoRows()); return Select({ kind = "background" }) end
    function review.selectTracker() Pose(TwoRows()); return Select({ kind = "tracker" }) end
    function review.selectRow(index) Pose(TwoRows()); return Select({ kind = "row", row = tonumber(index) or 2 }) end
    function review.selectElement(id) Pose(TwoRows()); return L.BY_ID[id or "portraits"] ~= nil and Select({ kind = "element", id = id or "portraits" }) end
    function review.selectPortraits() return review.selectElement("portraits") end
    function review.selectBossProgress() return review.selectElement("bosses") end
    function review.selectText() Pose(TwoRows()); return Select({ kind = "part", id = "time", part = "text" }) end
    function review.selectFrame() return review.selectBackground() end
    -- Outlines and the context bar's panels, posed for review captures.
    function review.hoverElement() review.selectElement("portraits"); stage:Hover("element:time"); return true end
    local function OpenPanel(index)
        local panel = panels[index]
        if panel then panel.popover:Open(); refresh() end
        return panel ~= nil
    end
    function review.backgroundFormatting() review.selectBackground(); return OpenPanel(1) end
    function review.textFormatting() review.selectText(); return OpenPanel(#panels) end
    function review.borderFormatting() Pose(TwoRows()); Select({ kind = "border" }); return OpenPanel(2) end
    function review.twoRows() Pose(TwoRows()); return Select({ kind = "none" }) end
    function review.addRow() Pose(OneRow()); return AddRow() end
    function review.maximized() Pose(TwoRows()); Select({ kind = "none" }); return bar:SetMaximized(true) end
    function review.narrowTools()
        review.selectElement("portraits")
        context:Constrain(330)
        return context:OpenOverflow()
    end
    function review.emptyTracker() Pose(Sample({})); return Select({ kind = "slot" }) end
    function review.openMenu(id)
        if not review.selectElement(id) then return false end
        local node = stage.byKey[stage:Selected()]
        return node ~= nil and stage:OpenMenu(node, true)
    end
    function review.openPresets() Pose(nil); Select({ kind = "background" }); popover:Open(); refresh(); return true end
    function review.floating() SetTarget("floating"); return true end
    function review.databar() SetTarget("broker"); return true end
    function review.previewMode() Pose(TwoRows()); Select({ kind = "none" }); bar:SetPreview(true); return true end
    function review.sampleComplete() Pose(TwoRows()); scenario = "Final boss defeated"; return Select({ kind = "none" }) end
    function review.zoomDetail() review.selectElement("portraits"); stage:SetZoom(stage.scale / stage.actual * 1.75); refresh(); return true end
    function review.zoomFit() Pose(nil); return Select({ kind = "none" }) end
    function review.zoomActual() Pose(nil); stage:SetZoom(1); refresh(); return true end
    function review.trackerView(key)
        if key == "presets" then return review.openPresets() end
        if key == "visibility" then return review.selectTracker() end
        return review.twoRows()
    end
    function review.combatTab(key)
        if key == "layout" or key == "text" or key == "screen" or key == "position" then return review.selectTracker() end
        return key == "frame" and review.selectBackground()
    end
    function review.dragComponent(id, other, after)
        id = id or "time"; other = other or "gold"
        Pose(TwoRows())
        if not L.BY_ID[id] or id == other or not Select({ kind = "element", id = id }) then return false end
        for _, info in ipairs(rowsShown) do
            for _, entry in ipairs(info.parts) do
                if entry.id == other then
                    local destination = BesideDestination(info, entry, id, after == true)
                    if not destination then return false end
                    drag.Pose(id, destination, stage.mark)
                    return true
                end
            end
        end
        return false
    end
    function review.dragToRow(id)
        id = id or "time"
        Pose(OneRow())
        if not L.BY_ID[id] or not Select({ kind = "element", id = id }) then return false end
        drag.Pose(id, NewRowDestination(#rowsShown + 1), stage.mark)
        return true
    end
    function review.cancelDrag() drag.Cancel(); return true end
    function w:TrackerReviewDetails()
        local h = history.Sync(target)
        local d = shownDestination
        return { surface = target, selected = KeyOf(sel) or "", layoutSignature = h.current.signature,
            undo = #h.undo, redo = #h.redo, dragging = drag.Source() ~= nil, source = drag.Source() or "",
            ghost = drag.GhostShown(), insertion = stage.mark:IsShown(), rows = #rowsShown, preview = not editing,
            destination = d and (d.other or d.row or d.kind) or "" }
    end
end

S.Register("adventureTracker", Build)
S.Register("adventureTrackerLook", Build)
