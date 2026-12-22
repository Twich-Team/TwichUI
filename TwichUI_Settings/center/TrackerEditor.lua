-- The Dungeon Tracker builder: one page that arranges and styles both tracker surfaces on the real layout
-- renderer with private sample runs. adventureTracker and adventureTrackerLook are two ways into it.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U, V = S.Components, S.VisualEditor
local A = R.Adventure

---------------------------------------------------------------------------
-- Sample rendering
---------------------------------------------------------------------------
-- A private copy of the tracker drawn by the shipped renderer. spec: select(id), thumbnail, bind(button, id),
-- canvas (a V.Canvas that owns zoom and placement; without one the sample fits its parent)
local function Sample(w, parent, width, height, spec)
    spec = spec or {}
    local L, Store = A.TrackerLayout, A.Store
    local box = CreateFrame("Frame", nil, parent)
    box:SetPoint("CENTER")
    local face = R.CraftLook.PanelFace(box, "walnut")
    local custom = CreateFrame("Frame", nil, box, "BackdropTemplate")
    custom:SetAllPoints()
    local target = "floating"
    local view = L.View(box, nil, function(fs)
        if target == "floating" and A.Tracker.StyleSampleText then
            A.Tracker.StyleSampleText(fs)
        elseif fs.twichColor then
            fs:SetTextColor(unpack(fs.twichColor))
            fs.twichColor = nil
        end
    end)
    view:SetPoint("CENTER")
    local sample = { box = box, view = view, hits = {}, scale = 1, padding = 0 }
    function sample:Paint(layout, data, surface, selected)
        target = surface
        if type(data) ~= "table" then data = L.Preview(data) end
        local sw, sh = view:Paint(layout, data, math.max(320, width - 40))
        local padding = target == "floating" and Store.Get("trackerPadding") or 6
        local fw, fh = sw + 2 * padding, sh + 2 * padding
        local prefix = target == "floating" and "tracker" or "trackerBroker"
        local scale
        if spec.canvas then
            local focus
            local part = selected and view.parts[selected]
            if part and part:IsShown() then
                local _, _, _, x, y = part:GetPoint()
                focus = { x + part:GetWidth() / 2 - sw / 2, -y + part:GetHeight() / 2 - sh / 2 }
            end
            -- "Actual" matches the floating tracker's size on screen, whatever the settings window is scaled to.
            local actual = Store.Get(prefix .. "Scale") * UIParent:GetEffectiveScale() / spec.canvas.frame:GetEffectiveScale()
            scale = spec.canvas:Place(box, fw, fh, actual, focus)
        else
            local inset = spec.thumbnail and 4 or 16
            scale = math.min((width - inset) / math.max(1, fw), (height - inset) / math.max(1, fh), spec.thumbnail and 1.25 or 3)
            box:SetSize(math.max(1, fw * scale), math.max(1, fh * scale))
        end
        view:SetScale(scale)
        self.scale, self.padding, self.width, self.height = scale, padding, sw, sh
        local look = target == "floating" and Store.Get("trackerCustomLook") and A.Tracker.Look
        custom:SetShown(look and true or false)
        if look then look.Apply(custom) end
        L.Backdrop(face, look and 0 or Store.Get(prefix .. "Opacity") / 100)
        for id, part in pairs(view.parts) do
            if spec.select then
                local hit = self.hits[id]
                if not hit then
                    hit = CreateFrame("Button", nil, part)
                    hit:SetAllPoints(part)
                    hit:SetFrameLevel(part:GetFrameLevel() + 5)
                    hit.paintSelected = V.Outline(w.ctx, hit)
                    local component = id
                    hit:SetScript("OnClick", function() spec.select(component) end)
                    if spec.bind then spec.bind(hit, component) end
                    self.hits[id] = hit
                end
                hit.paintSelected(selected == id and part:IsShown())
                hit:SetShown(part:IsShown())
            elseif spec.thumbnail then
                part:EnableMouse(false)
                if part.medals then
                    for _, tile in ipairs(part.medals) do tile:EnableMouse(false) end
                    part.more:EnableMouse(false)
                end
                if part.button then part.button:EnableMouse(false) end
            end
        end
    end
    -- The visible rows as drawn, top to bottom, in the renderer's own units.
    function sample:Rows(layout)
        local out, rows = {}, L.Rows(layout)
        for i = 1, 4 do
            local row = { row = i, parts = {} }
            for _, item in ipairs(rows[i] or {}) do
                local part = view.parts[item.id]
                if part and part:IsShown() then
                    local _, _, _, x, y = part:GetPoint()
                    local entry = { id = item.id, x = x, w = part:GetWidth(), top = -y, bottom = -y + part:GetHeight(),
                        align = item.align or layout.align }
                    row.parts[#row.parts + 1] = entry
                    row.top = math.min(row.top or entry.top, entry.top)
                    row.bottom = math.max(row.bottom or entry.bottom, entry.bottom)
                end
            end
            if #row.parts > 0 then out[#out + 1] = row end
        end
        return out
    end
    return sample
end
S.TrackerSample = Sample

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
-- Layout data, history and row edits
---------------------------------------------------------------------------
local function LayoutKey(target)
    return target == "floating" and "trackerLayout" or "trackerBrokerLayout",
        target == "floating" and "trackerCustomLayout" or "trackerBrokerCustomLayout"
end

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
    return {
        layout = current, saved = saved, custom = custom,
        available = not (type(raw) == "table" and (tonumber(raw.version) or 0) > 1),
        customAvailable = not (type(rawCustom) == "table" and (tonumber(rawCustom.version) or 0) > 1),
        profile = R.Profiles and R.Profiles.Generation() or 0,
        signature = Signature(current) .. "|" .. tostring(saved) .. "|" .. Signature(custom),
    }
end

local function SameSnapshot(a, b)
    return a and b and a.profile == b.profile and a.signature == b.signature and a.available == b.available
        and a.customAvailable == b.customAvailable
end

local function CanWrite()
    return not (S.reviewPrivacy or (R.Profiles and not R.Profiles.Available()) or (R.Persist and R.Persist.IsHeld("TwichUIDB")))
end

-- One history per surface, shared by both routes into the editor.
local history = V.History({
    snapshot = Snapshot, same = SameSnapshot, canWrite = CanWrite,
    unchanged = function(state, value) return Signature(state.layout) == Signature(A.TrackerLayout.Normalize(value)) end,
    save = function(target, value) return A.TrackerLayout.Save(target, A.TrackerLayout.Normalize(value)) end,
    restore = function(target, previous, current)
        local key, customKey = LayoutKey(target)
        -- Store.Set preserves the previous explicit/default layout and its separate custom preset.
        if not A.Store.Set(key, previous.saved and previous.layout or false) then return false end
        if current.customAvailable and previous.customAvailable then
            A.Store.Set(customKey, previous.custom or false)
        end
        return true
    end,
})

-- Distinct stored rows of every element except `skip`, in order (hidden elements keep their rows).
local function StoredRows(layout, skip)
    local seen, out = {}, {}
    for _, part in ipairs(layout.items) do
        if part.id ~= skip and not seen[part.row] then seen[part.row] = true; out[#out + 1] = part.row end
    end
    table.sort(out)
    return out
end

-- Puts an element on a new row below the stored row `afterRow` (0: above everything).
local function NewRow(layout, id, afterRow)
    local L = A.TrackerLayout
    if layout.single then
        for _, part in ipairs(layout.items) do part.row = 1 end
        layout.single = false
        afterRow = math.min(afterRow, 1)
    end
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
-- The editor page
---------------------------------------------------------------------------
local hostKinds = { "Painted layout", "Standard text", "Inline icons" }
local lookTabs = { Frame = "frame", Text = "text", Position = "screen", Layer = "screen" }
local lookKinds = { checkbox = true, dropdown = true, slider = true, swatch = true, button = true, status = true, link = true }

local function Build(w)
    local L, Store = A.TrackerLayout, A.Store
    w.hasWorkspace = true
    local target, stage, hostKind = "floating", "During run", hostKinds[1]
    local mode, tab = "element", "layout"
    local layout = L.Get(target)
    local selected = L.Index(layout, "portraits") and "portraits" or (layout.items[1] and layout.items[1].id or "name")

    local width = w.width
    local left, right, gap = 240, 300, 10
    local middle = width - left - right - gap * 2
    local mx, rx = left + gap, left + middle + gap * 2
    local TOP, HEIGHT = 40, 672

    local drag, canvas, sample, mark, palette
    local rowsShown, shownDestination = {}, nil
    local sync, refresh = {}, nil

    local function TextMode() return target == "broker" and hostKind ~= hostKinds[1] end
    local function SetMode(nextMode, nextTab)
        mode = nextMode
        tab = nextTab or tab
        refresh()
        if S.ReflowText then S.ReflowText() end
    end
    local function Select(id)
        if not L.BY_ID[id] then return false end
        selected = id
        canvas:Recenter()
        SetMode("element")
        return true
    end
    local function Save(change)
        local nextLayout = L.Normalize(L.Get(target))
        if change(nextLayout) == false then return false end
        if Signature(L.Normalize(nextLayout)) == Signature(L.Get(target)) then return false end
        nextLayout.preset = "Custom"
        local changed = history.Commit(target, nextLayout)
        refresh()
        return changed
    end
    local function Append(id)
        return Save(function(value)
            return L.Move(value, id, nil, value.items[#value.items] and value.items[#value.items].row or 1)
        end)
    end
    local function Remove(id)
        return Save(function(value)
            local index = L.Index(value, id)
            if not index then return false end
            table.remove(value.items, index)
        end)
    end
    local function Part()
        local _, item = L.Index(layout, selected)
        return item or { row = 1, size = 100, count = 5, visible = true, icon = true, label = false }
    end
    local function Configure(key, value)
        Save(function(nextLayout)
            local _, part = L.Index(nextLayout, selected)
            if not part then return false end
            if key == "row" then
                if part.row == value and (value == 1 or not nextLayout.single) then return false end
                local before
                for _, other in ipairs(nextLayout.items) do
                    if other.row > value and other.id ~= selected then before = other.id; break end
                end
                L.Move(nextLayout, selected, before, value)
                if value > 1 then nextLayout.single = false end
            elseif part[key] ~= value then part[key] = value
            else return false end
        end)
    end

    -----------------------------------------------------------------------
    -- Dragging: destinations are worked out in the renderer's units
    -----------------------------------------------------------------------
    local function RowDrag(id) return type(id) == "string" and tonumber(id:match("^row:(%d)$")) or nil end

    local function CanAddRow(id) return #StoredRows(layout, id) < 4 end
    local function NewRowDestination(rows, position)
        local above, below = rows[position - 1], rows[position]
        local y = above and below and (above.bottom + below.top) / 2 or above and above.bottom + 4 or below and below.top - 4 or 0
        return { kind = "new", afterRow = above and above.row or 0, y = y }
    end
    local function BesideDestination(rowInfo, entry, id, after)
        local index = L.Index(layout, entry.id)
        if not index then return end
        local before = entry.id
        if after then
            before = nil
            for i = index + 1, #layout.items do
                if layout.items[i].id ~= id then before = layout.items[i].id; break end
            end
        end
        return { kind = "row", row = rowInfo.row, before = before, align = entry.align, other = entry.id, after = after,
            x = after and entry.x + entry.w + layout.spacing / 2 or entry.x - layout.spacing / 2,
            top = rowInfo.top, bottom = rowInfo.bottom }
    end
    local function RowDestination(rowInfo, id, vx)
        local best, distance
        for _, entry in ipairs(rowInfo.parts) do
            if entry.id ~= id then
                local d = math.max(entry.x - vx, vx - entry.x - entry.w, 0)
                if not distance or d < distance then best, distance = entry, d end
            end
        end
        if best and distance <= 24 then return BesideDestination(rowInfo, best, id, vx > best.x + best.w / 2) end
        -- Open space in the row: the third of the tracker under the pointer picks the alignment.
        local third = math.max(1, math.min(3, math.floor(vx / math.max(1, sample.width) * 3) + 1))
        return { kind = "row", row = rowInfo.row, align = L.ALIGN[third],
            x = math.max(0, math.min(sample.width, vx)), top = rowInfo.top, bottom = rowInfo.bottom }
    end
    local function Find(id)
        local from = RowDrag(id)
        if not from and palette.frame:IsMouseOver() then
            -- Only a drag that started on the tracker removes: a short slip on a palette row must not.
            return drag.Origin() == sample.hits[id] and L.Index(layout, id) and { kind = "remove" } or nil
        end
        if not canvas.frame:IsMouseOver() then return end
        if TextMode() then return not from and { kind = "append" } or nil end
        local x, y = GetCursorPosition()
        local scale = sample.view:GetEffectiveScale()
        local vleft, vtop = sample.view:GetLeft(), sample.view:GetTop()
        if not (x and vleft and vtop) then return end
        local vx, vy = x / scale - vleft, vtop - y / scale
        local rows = rowsShown
        if #rows == 0 then return not from and { kind = "new", afterRow = 0, y = 0 } or nil end
        if from then
            -- A row lands on the nearest boundary between rows.
            local position = 1
            for _, info in ipairs(rows) do if vy > (info.top + info.bottom) / 2 then position = position + 1 end end
            local destination = NewRowDestination(rows, position)
            destination.kind = "moveRow"
            return destination
        end
        local position, nearest, distance
        if vy < rows[1].top then position = 1
        elseif vy > rows[#rows].bottom then position = #rows + 1 end
        for i, info in ipairs(rows) do
            local below = rows[i + 1]
            if below and vy > info.bottom - 3 and vy < below.top + 3 then position = i + 1 end
            local d = math.max(info.top - vy, vy - info.bottom, 0)
            if not distance or d < distance then nearest, distance = info, d end
        end
        if position and CanAddRow(id) then return NewRowDestination(rows, position) end
        return RowDestination(nearest, id, vx)
    end
    local function ShowDestination(destination, id)
        shownDestination = destination
        if palette then palette.highlight(destination ~= nil and destination.kind == "remove") end
        if mark then mark:Hide() end
        if destination and sample and sample.width and not TextMode() then
            local scale, pad = sample.scale, sample.padding
            if destination.kind == "new" or destination.kind == "moveRow" then
                mark:Place(sample.box, 0, (pad + destination.y) * scale - 1.5, math.max(1, sample.box:GetWidth()), 3)
            elseif destination.kind == "row" then
                mark:Place(sample.box, (pad + destination.x) * scale - 1.5, (pad + destination.top) * scale - 2,
                    3, (destination.bottom - destination.top) * scale + 4)
            end
        end
        if refresh and w.paintHint then w.paintHint(destination, id) end
    end

    drag = V.Drag(w, {
        describe = function(id)
            local row = RowDrag(id)
            if row then return "Row " .. row, nil end
            return L.BY_ID[id][2], L.BY_ID[id][4]
        end,
        start = function(id) if not RowDrag(id) then Select(id) end end,
        stamp = function() local s = Snapshot(target); s.surface = target; return s end,
        same = function(a, b) return a.surface == b.surface and SameSnapshot(a, b) end,
        find = Find,
        show = ShowDestination,
        drop = function(id, destination)
            local row = RowDrag(id)
            if destination.kind == "remove" then Remove(id)
            elseif destination.kind == "append" then Append(id)
            elseif row then Save(function(value) return MoveRow(value, row, destination.afterRow) end)
            else selected = id; Save(function(value) return Arrange(value, id, destination) end) end
        end,
    })

    -----------------------------------------------------------------------
    -- Toolbar
    -----------------------------------------------------------------------
    local surfaces = C.Segmented(w.ctx, w, 300, { { value = "floating", label = "In-game tracker" }, { value = "broker", label = "Data Broker" } },
        target, function(value)
            drag.Cancel(); target = value; canvas:Recenter(); refresh()
        end)
    U.Place(surfaces, w, 0, 0, 300)
    local scenarios = C.Dropdown(w.ctx, w, 260, SCENARIOS, stage, function(value) drag.Cancel(); stage = value; refresh() end)
    U.Place(scenarios, w, 312, 0, 260, 32)
    local undo = U.Button(w, "Undo", width - 158, 0, 75, function() drag.Cancel(); history.Undo(target); refresh() end)
    local redo = U.Button(w, "Redo", width - 75, 0, 75, function() drag.Cancel(); history.Redo(target); refresh() end)

    palette = V.Palette(w, w, 0, TOP, left, HEIGHT - TOP, L.COMPONENTS, {
        select = Select,
        add = function(id) Select(id); Append(id) end,
        bind = function(button, id) drag.Bind(button, id) end,
    })

    -----------------------------------------------------------------------
    -- Canvas
    -----------------------------------------------------------------------
    local center = U.Panel(w, mx, TOP, middle, 436)
    U.Section(center, "Live tracker", 12, 10, middle - 230)
    canvas = V.Canvas(w, center, 8, 42, middle - 16, 350, {
        repaint = function() refresh() end,
        background = function() if not drag.Source() then SetMode("tracker") end end,
        busy = function() return drag.Source() ~= nil end,
    })
    local fitButton = U.Button(center, "Fit", middle - 204, 7, 52, function() canvas:SetZoom(1) end, "secondary", 28)
    local actualButton = U.Button(center, "Actual", middle - 148, 7, 72, function() canvas:SetZoom(0) end, "secondary", 28)
    U.Button(center, "-", middle - 72, 7, 30, function() canvas:SetZoom(canvas.zoom == 0 and 1 or canvas.zoom - .25) end, "secondary", 28)
    U.Button(center, "+", middle - 38, 7, 30, function() canvas:SetZoom(canvas.zoom == 0 and 1 or canvas.zoom + .25) end, "secondary", 28)
    local zoomLabel = U.Text(canvas.frame, "", "supporting", 10, 8, 180)
    sample = Sample(w, canvas.frame, middle - 16, 350, { select = Select, bind = function(b, id) drag.Bind(b, id) end, canvas = canvas })
    mark = V.Marker(w.ctx, canvas.frame)
    local brokerText = U.Text(canvas.frame, "", "body", 24, 0, middle - 64)
    brokerText:ClearAllPoints(); brokerText:SetPoint("CENTER"); brokerText:SetJustifyH("CENTER")
    local hostPicker = C.Dropdown(w.ctx, canvas.frame, 190, hostKinds, hostKind, function(value)
        drag.Cancel(); hostKind = value; refresh()
    end)
    U.Place(hostPicker, canvas.frame, middle - 16 - 198, 6, 190, 30)
    local hint = U.Text(center, "", "supporting", 12, 399, middle - 24)
    w.paintHint = function(destination, id)
        local text
        if drag.Source() or id then
            if not destination then text = "Move over the tracker. Release elsewhere or press Escape to cancel."
            elseif destination.kind == "remove" then text = "Release to remove from the tracker."
            elseif destination.kind == "new" then text = "Release to start a new row here."
            elseif destination.kind == "moveRow" then text = "Release to move the row here."
            elseif destination.kind == "append" then text = "Release to add it to the tracker."
            elseif destination.other then
                text = "Release to place it " .. (destination.after and "after " or "before ") .. L.BY_ID[destination.other][2] .. "."
            else text = "Release to place it in this row, aligned " .. destination.align:lower() .. "." end
        elseif TextMode() then text = "Text host sample. Choose Painted layout to arrange elements directly."
        else text = "Drag elements or row handles to arrange. Click an element to edit it, or the background for the whole tracker." end
        hint:SetText(text)
    end

    local remove = C.CloseButton(w.ctx, canvas.frame, function() Remove(selected) end, 20)
    remove:SetFrameLevel(canvas.frame:GetFrameLevel() + 70)
    C.Tooltip(w.ctx, remove, { title = "Remove this element" })
    local grips = {}
    for i = 1, 4 do
        local grip = C.DragHandle(w.ctx, canvas.frame, 20)
        grip:SetFrameLevel(canvas.frame:GetFrameLevel() + 40)
        C.Tooltip(w.ctx, grip, { title = "Move this row", text = "Drag up or down to reorder rows." })
        drag.Bind(grip, function() return grip.row and ("row:" .. grip.row) end)
        grips[i] = grip
    end
    local function PaintHandles(item)
        local movable = not TextMode() and not layout.single and #rowsShown > 1
        for i, grip in ipairs(grips) do
            local info = rowsShown[i]
            grip.row = info and info.row
            grip:SetShown(movable and info ~= nil)
            if movable and info then
                local scale, pad = sample.scale, sample.padding
                grip:ClearAllPoints()
                grip:SetPoint("TOPRIGHT", sample.box, "TOPLEFT", -6, -(pad + info.top) * scale)
                grip:SetHeight(math.max(18, (info.bottom - info.top) * scale))
            end
        end
        local hit = item and sample.hits[selected]
        local show = mode == "element" and not TextMode() and not drag.Source() and hit ~= nil and hit:IsShown()
        remove:SetShown(show and true or false)
        if show then remove:ClearAllPoints(); remove:SetPoint("CENTER", hit, "TOPRIGHT", 4, 6) end
    end

    -----------------------------------------------------------------------
    -- Presets
    -----------------------------------------------------------------------
    local presets = U.Panel(w, mx, TOP + 444, middle, HEIGHT - TOP - 444)
    U.Section(presets, "Presets", 12, 9, middle - 200)
    U.Button(presets, "Copy other surface", middle - 170, 5, 160, function()
        drag.Cancel()
        local copy = L.Normalize(L.Get(target == "floating" and "broker" or "floating"))
        copy.preset = "Custom"; history.Commit(target, copy); refresh()
    end, "secondary", 28)
    local function Candidate(name)
        if name ~= "Custom" then return L.Preset(name) end
        return layout.preset == "Custom" and layout or L.Custom(target)
    end
    local strip = V.PresetStrip(presets, 8, 38, middle - 16, L.PRESETS, 3, 70, function(art, aw, ah)
        return Sample(w, art, aw, ah, { thumbnail = true })
    end, function(name)
        drag.Cancel()
        local result = Candidate(name)
        if result then history.Commit(target, result); canvas:Recenter(); refresh() end
    end)

    -----------------------------------------------------------------------
    -- Inspector
    -----------------------------------------------------------------------
    local inspector = U.Panel(w, rx, TOP, right, HEIGHT - TOP)
    local modes = C.Segmented(w.ctx, inspector, right - 20, { { value = "element", label = "Element" }, { value = "tracker", label = "Whole tracker" } },
        mode, function(value) SetMode(value) end)
    U.Place(modes, inspector, 10, 10, right - 20)
    local tabs = C.Segmented(w.ctx, inspector, right - 20, { { value = "layout", label = "Layout" }, { value = "frame", label = "Frame" },
        { value = "text", label = "Text" }, { value = "screen", label = "Screen" } }, tab, function(value)
            if value ~= "layout" and target ~= "floating" then drag.Cancel(); target = "floating" end
            SetMode("tracker", value)
        end)
    U.Place(tabs, inspector, 10, 46, right - 20)

    local inner = right - 32
    local half = math.floor((inner - 8) / 2)
    local function Stack(y) return V.Stack(w, inspector, 10, y, inner, HEIGHT - TOP - y - 10) end
    local element = Stack(48)
    local pages = { layout = Stack(84), frame = Stack(84), text = Stack(84), screen = Stack(84) }

    local function Drop(stack, title, values, getter, changed, shown)
        local f = stack:Frame(54, shown)
        U.Text(f, title, "supporting", 0, 0, inner)
        local control = C.Dropdown(w.ctx, f, inner, values, getter(), changed, { height = 29 })
        U.Place(control, f, 0, 22, inner, 29)
        sync[#sync + 1] = function() control:SetValue(getter()) end
    end
    local function Slider(stack, title, lo, hi, getter, changed, unit, shown)
        local f = stack:Frame(54, shown)
        U.Text(f, title, "supporting", 0, 0, inner)
        local control = C.NumericSlider(w.ctx, f, inner, lo, hi, 1, getter(), changed, nil, unit)
        U.Place(control, f, 0, 22, inner, 30)
        sync[#sync + 1] = function() control:SetValue(getter()) end
    end
    local function Check(stack, title, getter, changed, shown)
        local f = stack:Frame(28, shown)
        local control = C.Check(w.ctx, f, title, getter(), changed)
        U.Place(control, f, 0, 0, inner, 28)
        sync[#sync + 1] = function() control:SetValue(getter()) end
    end

    -- Element page
    local function Present() return L.Index(layout, selected) ~= nil end
    local function Textual()
        return selected ~= "name" and selected ~= "emblem" and selected ~= "map" and selected ~= "bar" and selected ~= "portraits"
    end
    local title = element:Text("", "sectionTitle")
    local state = element:Text("", "supporting")
    element:Text("This element is not on the tracker yet. Drag it onto the preview, or add it below.", "body",
        function() return not Present() end)
    Check(element, "Visible", function() return Part().visible end, function(v) Configure("visible", v) end, Present)
    Check(element, "Show label", function() return Part().label end, function(v) Configure("label", v) end,
        function() return Present() and Textual() end)
    Check(element, "Show icon", function() return Part().icon end, function(v) Configure("icon", v) end,
        function() return Present() and (selected == "name" or Textual() and selected ~= "route") end)
    Slider(element, "Size", 75, 140, function() return Part().size end, function(v) Configure("size", v) end, "%", Present)
    do
        local f = element:Frame(54, function() return Present() and selected == "portraits" end)
        U.Text(f, "Most portraits shown", "supporting", 0, 0, inner)
        local control = C.Stepper(w.ctx, f, inner, 1, 7, 1, Part().count, function(v) Configure("count", v) end)
        U.Place(control, f, 0, 22, inner, 30)
        sync[#sync + 1] = function() control:SetValue(Part().count) end
    end
    element:Text("Position", "controlLabel", Present)
    Drop(element, "Row", { { label = "Row 1", value = 1 }, { label = "Row 2", value = 2 }, { label = "Row 3", value = 3 }, { label = "Row 4", value = 4 } },
        function() return Part().row end, function(v) Configure("row", v) end, Present)
    Drop(element, "Alignment", L.ALIGN, function() return Part().align or layout.align end, function(v) Configure("align", v) end, Present)
    local function Shift(delta)
        Save(function(value)
            local index = L.Index(value, selected)
            if not index then return false end
            for i = index + delta, delta < 0 and 1 or #value.items, delta do
                if value.single or value.items[i].row == value.items[index].row then
                    value.items[i], value.items[index] = value.items[index], value.items[i]
                    return
                end
            end
            return false
        end)
    end
    local order = element:Frame(32, Present)
    local earlier = U.Button(order, "Move earlier", 0, 0, half, function() Shift(-1) end)
    local later = U.Button(order, "Move later", half + 8, 0, half, function() Shift(1) end)
    local membershipRow = element:Frame(34)
    local membership = U.Button(membershipRow, "", 0, 0, inner, function()
        if Present() then Remove(selected) else Append(selected) end
    end)
    local function PaintElement()
        local index, item = L.Index(layout, selected)
        title:SetText(L.BY_ID[selected][2])
        local position, total = 0, 0
        for i, other in ipairs(layout.items) do
            if item and (layout.single or other.row == item.row) then
                total = total + 1
                if i <= index then position = position + 1 end
            end
        end
        state:SetText(item and ((layout.single and "One row" or "Row " .. item.row) .. " · " .. position .. " of " .. total
            .. (item.visible and "" or " · Hidden")) or L.BY_ID[selected][3])
        earlier:SetEnabled(item ~= nil and position > 1)
        later:SetEnabled(item ~= nil and position < total)
        membership:SetLabel(item and "Remove element" or "Add to tracker")
    end

    -- Whole tracker: layout and visibility for the surface being edited
    local page = pages.layout
    local function Key(suffix) return (target == "floating" and "tracker" or "trackerBroker") .. suffix end
    local function SetOption(key, value)
        if not S.reviewPrivacy and (not R.Profiles or R.Profiles.Available()) then Store.Set(key, value) end
        refresh()
    end
    Slider(page, "Scale", 60, 160, function() return math.floor(Store.Get(Key("Scale")) * 100 + .5) end,
        function(v) SetOption(Key("Scale"), v / 100) end, "%")
    Slider(page, "Background opacity", 0, 100, function() return Store.Get(Key("Opacity")) end,
        function(v) SetOption(Key("Opacity"), v) end, "%")
    Slider(page, "Element spacing", 2, 24, function() return layout.spacing end,
        function(v) Save(function(value) value.spacing = v end) end)
    Drop(page, "Default alignment", L.ALIGN, function() return layout.align end,
        function(v) Save(function(value) value.align = v end) end)
    Drop(page, "Layout flow", { "Horizontal", "Multiple rows" }, function() return layout.single and "Horizontal" or "Multiple rows" end,
        function(v) Save(function(value) value.single = v == "Horizontal" end) end)
    page:Text("Visibility", "controlLabel")
    for i, pair in ipairs({ { "trackerShown", "Show during runs" }, { "trackerHoverOnly", "Show on mouseover" },
        { "trackerLocked", "Lock in place" }, { "trackerBrokerShown", "Enable tracker feed" },
        { "trackerBrokerOutside", "Show outside runs" }, { "trackerBrokerRich", "Rich broker details" } }) do
        local key, floating = pair[1], i <= 3
        Check(page, pair[2], function() return Store.Get(key) end, function(v) SetOption(key, v) end,
            function() return (target == "floating") == floating end)
    end

    -- Whole tracker: the registered appearance settings, so search and focus land on real controls
    local rowTab = {}
    local look = K.pages.adventureTrackerLook
    for _, name in ipairs({ "frame", "text", "screen" }) do
        pages[name]:Text("Applies to the in-game tracker.", "supporting")
    end
    local sections = {}
    for _, row in ipairs(look and look.rows or {}) do
        if lookKinds[row.kind] then
            local section = row.section
            local name = section and section:GetName()
            local key = lookTabs[name] or "frame"
            local stack = pages[key]
            if section and not sections[section.id] then
                local heading = stack:Frame(24)
                U.Text(heading, name, "controlLabel", 0, 4, inner)
                sections[section.id] = heading
                w.focus[section.id] = heading
                rowTab[section.id] = key
            end
            local stacked = row.kind ~= "checkbox"
            local field = U.Field(stack.body, row.id, 0, 0, inner, { stacked = stacked })
            if field then
                stack:Add(field, stacked and 58 or 36, function() return row:Shown() == true end)
                rowTab[row.id] = key
            end
        end
    end

    -----------------------------------------------------------------------
    -- Painting
    -----------------------------------------------------------------------
    refresh = function()
        layout = L.Get(target)
        local stack = history.Sync(target)
        if drag.Stale() then drag.Cancel() end
        undo:SetEnabled(#stack.undo > 0); redo:SetEnabled(#stack.redo > 0)
        surfaces:SetValue(target); scenarios:SetValue(stage)
        modes:SetValue(mode); tabs:SetValue(tab)
        local _, item = L.Index(layout, selected)
        palette:Paint(function(id)
            local _, part = L.Index(layout, id)
            if not part then return false end
            local where = layout.single and "On tracker" or ("On tracker · row " .. part.row)
            return true, part.visible and where or "Hidden on tracker"
        end, mode == "element" and selected or nil)

        local data = Scenario(stage)
        local textMode = TextMode()
        hostPicker:SetShown(target == "broker")
        hostPicker:SetValue(hostKind)
        brokerText:SetShown(textMode)
        sample.box:SetShown(not textMode)
        if textMode then
            brokerText:SetText(A.Broker.TrackerText(layout, data, hostKind == hostKinds[3] and Store.Get("trackerBrokerRich")))
            rowsShown = {}
        else
            sample:Paint(layout, data, target, mode == "element" and selected or nil)
            rowsShown = sample:Rows(layout)
        end
        PaintHandles(item)
        if not drag.Source() then mark:Hide() end
        local zoom = canvas.zoom
        zoomLabel:SetShown(not textMode)
        zoomLabel:SetText(zoom == 0 and "In-game size" or (zoom == 1 and "Fit to canvas" or ("%d%% of fit"):format(zoom * 100)))
        fitButton:SetSelected(zoom == 1); actualButton:SetSelected(zoom == 0)

        for name, preset in pairs(strip) do
            local candidate = Candidate(name)
            preset.card:SetSelected(name == layout.preset)
            preset.card:SetEnabled(candidate ~= nil)
            preset.label:SetText(name == "Custom" and not candidate and "No saved custom" or name)
            preset.paint:Paint(candidate or { items = {}, spacing = 8, align = "Left" }, data, target)
        end

        tabs:SetShown(mode == "tracker")
        element:SetShown(mode == "element")
        for name, p in pairs(pages) do p:SetShown(mode == "tracker" and tab == name) end
        PaintElement()
        for _, fn in ipairs(sync) do fn() end
        if mode == "element" then element:Layout() else pages[tab]:Layout() end
        if not drag.Source() then w.paintHint(nil) end
    end
    U.OnRefresh(w, refresh)
    w:SetHeight(HEIGHT)
    refresh()

    -----------------------------------------------------------------------
    -- Routes, search focus and review poses
    -----------------------------------------------------------------------
    local function ShowTab(name)
        if name ~= "layout" then drag.Cancel(); target = "floating" end
        SetMode("tracker", name)
        return true
    end
    function w:SetRoute(key)
        if key == "adventureTrackerLook" then
            if not (mode == "tracker" and tab ~= "layout") then ShowTab("frame") end
        end
    end
    w.selectRow = function(id)
        if rowTab[id] then ShowTab(rowTab[id]) end
    end
    function w:RevealSetting(frame)
        if mode ~= "tracker" then return end
        local parent = frame
        while parent and parent ~= pages[tab].body do parent = parent:GetParent() end
        if parent then pages[tab]:Reveal(frame) end
    end

    local function CanvasView() drag.Cancel(); SetMode("element") end
    w.review.trackerView = function(key)
        if key == "canvas" or key == "presets" then drag.Cancel(); SetMode("element"); return true end
        if key == "visibility" then return ShowTab("layout") end
        return false
    end
    w.review.selectPortraits = function() drag.Cancel(); return Select("portraits") end
    w.review.selectBossProgress = function() drag.Cancel(); return Select("bosses") end
    w.review.selectElement = function(id) drag.Cancel(); return Select(id) end
    w.review.sampleComplete = function() CanvasView(); stage = "Final boss defeated"; refresh(); return true end
    w.review.zoomDetail = function() CanvasView(); canvas:SetZoom(1.75); return true end
    w.review.zoomFit = function() CanvasView(); canvas:SetZoom(1); return true end
    w.review.zoomActual = function() CanvasView(); canvas:SetZoom(0); return true end
    w.review.selectText = function() return ShowTab("text") end
    w.review.selectFrame = function() return ShowTab("frame") end
    w.review.combatTab = function(key)
        if key == "position" then key = "screen" end
        return pages[key] ~= nil and ShowTab(key)
    end
    w.review.dragComponent = function(id, other, after)
        id = id or "bosses"; other = other or "portraits"
        CanvasView(); hostKind = hostKinds[1]
        if not L.BY_ID[id] or not Select(id) then return false end
        local destination
        for _, info in ipairs(rowsShown) do
            for _, entry in ipairs(info.parts) do
                if entry.id == other and other ~= id then destination = BesideDestination(info, entry, id, after == true) end
            end
        end
        if not destination then return false end
        drag.Pose(id, destination, mark)
        return true
    end
    w.review.dragToRow = function(id, row)
        id = id or "bosses"; row = tonumber(row) or 2
        CanvasView(); hostKind = hostKinds[1]
        if not L.BY_ID[id] or row < 1 or row > 4 or not Select(id) then return false end
        local info = rowsShown[row]
        local destination = info and RowDestination(info, id, sample.width) or NewRowDestination(rowsShown, #rowsShown + 1)
        if not destination then return false end
        drag.Pose(id, destination, mark)
        return true
    end
    w.review.cancelDrag = function() drag.Cancel(); return true end
    function w:TrackerReviewDetails()
        local stack = history.Sync(target)
        local d = shownDestination
        return { surface = target, selected = selected, layoutSignature = stack.current.signature,
            undo = #stack.undo, redo = #stack.redo, dragging = drag.Source() ~= nil, source = drag.Source() or "",
            ghost = drag.GhostShown(), insertion = mark:IsShown(),
            destination = d and (d.other or d.row or d.kind) or "" }
    end
end

S.Register("adventureTracker", Build)
S.Register("adventureTrackerLook", Build)
