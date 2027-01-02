-- The shared Canvas editing experience for features that are a small composition: a frame drawn by the feature's own
-- renderer, clicked and dragged to edit. The framework owns selection and its hierarchy, the context bar and menu,
-- adding, removing and dragging elements, insertion cues, undo and redo, and the Design and Behavior views. It adds
-- no settings of its own: every control is a registered row, so saved values, limits and guards are the feature's.
-- An adapter supplies the drawing, the data, what can be done with each element and how it is saved.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U, V = S.Components, S.Canvas

local KINDS = { checkbox = true, dropdown = true, slider = true, swatch = true, button = true, status = true, link = true }
local TOP = 40   -- under the row for the Design and Behavior tabs

-- Which surface a row styles, from its id. An adapter's classify() decides first.
local function Surface(id)
    local key = id:lower()
    if key:find("border", 1, true) then return "border" end
    if key:find("bgtexture", 1, true) or key:find("bgcolor", 1, true) or key:find("bgopacity", 1, true) or key:find("background", 1, true) then return "background" end
end

-- Formatting tools, in the order every editor shows them. A row's id says which tool holds it; an adapter's
-- tool(row) decides first. What fits none stays in the inspector.
local TOOLS = {
    { key = "text", art = "text", title = "Text", words = { "font", "outline", "textcolor", "titlecolor", "bodycolor", "detailcolor", "textsize", "textscale", "textopacity", "resttimer", "restlabel" } },
    { key = "fill", art = "fill", title = "Fill and background", words = { "bgtexture", "bgcolor", "bgopacity", "background", "restfill", "restdone", "restback", "resttexture", "padding" } },
    { key = "border", art = "border", title = "Border", words = { "border" } },
    { key = "layout", art = "spacing", title = "Size and arrangement", words = { "size", "spacing", "width", "height", "scale", "perline", "layout", "zoom", "opacity", "offset" } },
}
local function ToolFor(row)
    if row.kind ~= "checkbox" and row.kind ~= "dropdown" and row.kind ~= "slider" and row.kind ~= "swatch" then return nil end
    local id = row.id:lower()
    -- text words first, so a text size is not read as a size
    for _, i in ipairs({ 3, 1, 2, 4 }) do
        for _, word in ipairs(TOOLS[i].words) do
            if id:find(word, 1, true) then return TOOLS[i].key end
        end
    end
end

-- spec:
--   tool(row)          -> "text", "fill", "border", "layout", or false to keep a row in the inspector
--   keepTools          keeps those panels in the toolbar even where the inspector is then nearly empty
--   page               the registered settings page whose rows the editor presents
--   name               what the composition is called ("Marker bar")
--   render(box)     -> { update() -> width, height, parts; scale() -> in-game scale }
--       part: { key, title, x, y, w, h,
--               object   the rows a selection of this part shows (none when nil),
--               element  the id in spec.elements it draws,
--               parent   the name of the group it belongs to }
--   classify(row)   -> object: "whole" (the composition), "background", "border", a part's object, or "behaviour"
--   elements           optional, for compositions made of parts the player chooses:
--       items          { { id, label, icon, tooltip }, ... }  the catalogue
--       state(id)   -> included, note, drawn (false: included but nothing to draw)
--       name(id), object(id)
--       add(id, before)     include it, before the given id when order can be set (nil: at the end)
--       remove(id)          optional
--       move(id, before)    optional: only when the runtime keeps an order
--       movable(id)         optional
--       removable(id)       optional: false keeps a remove control off an element that must stay
--       current()           optional: the element the list marks when a part without one of its own is selected
--       listed(id)          optional catalogue filter; with filterLabel
--       title, intro, used, addLabel, removeLabel, filterLabel
--   vertical()         true when the composition runs top to bottom
--   quick              { [object] = { { rowId, caption }, ... } }  sliders that also sit in the context bar
--   toolTitles         { [tool] = title }  renames a formatting tool where its rows are something narrower
--   align              { [object] = rowId }  a LEFT/CENTER/RIGHT dropdown row shown as alignment buttons in the bar
--   alignSnaps         { [object] = rowId }  an offset set back to 0, in the same undo step, by an alignment button
--   objectName(key)    names an object ("background" may be renamed here)
--   whole              the composition's name on its tab and button ("Whole bar")
--   shared             words under a selected part that has nothing of its own
--   values             saved values the canvas edits that have no registered row: { [id] = { GetValue, SetValue } }
--   partMenu(part, Write) -> extra context menu entries
--   include(row)       limits the page's rows to the ones this editor presents
--   extra              row ids from other pages shown with the behaviour rows
--   scenarios          optional sample situations to look at: { list = { { key, label }, ... }, get(), set(key) }
--   parts              { { object, label }, ... }  objects with settings that are not always drawn; "Select part" lists them
--   stableParts        true: the whole design's part list names every entry of "parts", drawn or not
--   offer(object)      for the inspected object: a button's label, what it does, and words to show instead of the usual
--   actualSize         true: a button that shows the design at the size it has in game
--   previewOnly        true: the scenario, sample and size controls go away where there is no preview (Behavior)
--   choose             several objects edited as one subject: { label, list = { { object, label }, ... } }; any of
--                       them selected shows a list to move between them. None needs to be drawn.
--   links              { [object] = { { object, label }, ... } } buttons that go from an object to a related one
--   standalone(row)    true: not part of the design (a feature switch); written directly, outside undo and redo
--   tabbed             true: keeps a Behavior view even for fewer than three behaviour rows
--   partRows           how many entries that list shows before it scrolls (6 when left out)
--   samples            optional session-only choices about the sample itself (a class, a role), beside the scenarios:
--       { { key, list = { { value, label }, ... }, get(), set(value), width }, ... }  never saved, never in history
--   onSelect(key, element)  after every selection, before anything is redrawn
--   onHide()
function S.VisualEditor(w, spec)
    w.hasWorkspace, w.contextualSettings = true, true
    local ctx, width, E = w.ctx, w.width, spec.elements
    -- how long each part of building the editor takes, for the performance review
    local mark, built = debugprofilestop and debugprofilestop() or 0, {}
    local function Lap(name)
        local now = debugprofilestop and debugprofilestop() or 0
        built[name], mark = now - mark, now
    end
    local left = E and 200 or 0
    local gap, right, height = V.GUTTER, 300, (spec.height or 560) + 44
    local wholeName = spec.whole or "Whole design"
    local stage, view, bar, context, library, inspector, stack, behaviour, tabs, crumbs, title, detail, refresh, drag
    local parts, partByKey, popovers = {}, {}, {}
    local selected, editing, mode, maximized = nil, true, "design", false
    local standing = {}
    for _, entry in ipairs(spec.parts or {}) do standing[entry[1]] = entry[2] end
    local chosen = {}
    for _, entry in ipairs(spec.choose and spec.choose.list or {}) do
        chosen[entry[1]] = true
        standing[entry[1]] = standing[entry[1]] or entry[2]
    end

    local rows, objects, surfaces = {}, {}, {}
    for _, row in ipairs(K.pages[spec.page] and K.pages[spec.page].rows or {}) do
        if KINDS[row.kind] and (not spec.include or spec.include(row)) then
            local object = spec.classify and spec.classify(row) or Surface(row.id) or "behaviour"
            rows[#rows + 1] = row
            objects[row.id] = object
            surfaces[object] = true
        end
    end
    for _, id in ipairs(spec.extra or {}) do
        local row = K.rowsById[id]
        if row then rows[#rows + 1] = row; objects[id] = "behaviour" end
    end
    w.canvasRows = objects   -- what this canvas edits, for a workspace that hosts it in a tab
    local behaviourCount = 0
    for _, row in ipairs(rows) do if objects[row.id] == "behaviour" then behaviourCount = behaviourCount + 1 end end
    -- A feature with a switch or two needs no second view, and one whose behaviour has its own workspace
    -- (spec.single) must not offer a second one. Those rows then belong to the whole design.
    local tabbed = (spec.tabbed or behaviourCount >= 3) and behaviourCount > 0 and not spec.single
    if not tabbed then
        for _, row in ipairs(rows) do if objects[row.id] == "behaviour" then objects[row.id] = "whole" end end
    end

    local function Setting(row) return row.kind ~= "button" and row.kind ~= "link" and row.kind ~= "status" and row:GetSetting() or nil end
    -- a setting that is not part of the design (spec.standalone, such as a feature's switch): outside undo and redo
    local function Standalone(row) return spec.standalone ~= nil and spec.standalone(row) == true end
    local history = V.History({
        snapshot = function()
            local values = {}
            for _, row in ipairs(rows) do
                local setting = not Standalone(row) and Setting(row)
                if setting then values[row.id] = setting:GetValue() end
            end
            for id, setting in pairs(spec.values or {}) do values[id] = setting:GetValue() end
            return { available = true, values = values }
        end,
        same = function(a, b)
            for id, value in pairs(a.values) do if b.values[id] ~= value then return false end end
            return true
        end,
        restore = function(_, previous, current)
            for _, row in ipairs(rows) do
                local setting, value = Setting(row), previous.values[row.id]
                if setting and value ~= nil and current.values[row.id] ~= value then setting:SetValue(value) end
            end
            for id, setting in pairs(spec.values or {}) do
                local value = previous.values[id]
                if value ~= nil and current.values[id] ~= value then setting:SetValue(value) end
            end
        end,
        canWrite = function() return not S.reviewPrivacy and R.Profiles.Available() end,
    })
    -- One undo step, however many values it writes.
    local function Act(change)
        history.Do("page", change)
        S.Refresh()
    end
    local function Write(setting, value) Act(function() setting:SetValue(value) end) end
    local slid   -- the saved value under a sideways drag in progress

    -----------------------------------------------------------------------
    -- Selection: nil, "whole", "background", "border", a part's key, or "element:<id>" for one that is not drawn
    -----------------------------------------------------------------------
    local function ElementOf(key)
        local part = key and partByKey[key]
        if part then return part.element, part end
        local id = key and key:match("^element:(.+)$")
        if id and E then return tonumber(id) or id end
    end
    local function ObjectOf(key)
        if not key then return nil end
        local part = partByKey[key]
        if part then return part.object or "part" end
        local id = ElementOf(key)
        if id ~= nil then return E.object and E.object(id) or "part" end
        return key
    end
    local function ObjectName(key)
        if not key then return spec.name end
        local part = partByKey[key]
        if part then return part.title end
        local id = ElementOf(key)
        if id ~= nil then return E.name(id) end
        local named = spec.objectName and spec.objectName(key) or standing[key]
        if named then return named end
        if key == "whole" then return wholeName elseif key == "background" then return "Background" elseif key == "border" then return "Border" end
        return spec.name
    end
    local function Select(key)
        local changed = selected ~= key
        selected = key
        if spec.onSelect then spec.onSelect(key, ElementOf(key)) end
        if changed then for _, p in pairs(popovers) do p.popover:Hide() end end
        refresh()
        if changed then stack:Top(); if S.ReflowText then S.ReflowText() end end
        return true
    end
    local function PartOf(id)
        for _, part in ipairs(parts) do if part.element == id then return part end end
    end
    local function SelectElement(id)
        local part = PartOf(id)
        return Select(part and part.key or "element:" .. tostring(id))
    end

    -----------------------------------------------------------------------
    -- Elements: what is included, where each sits, and moving them
    -----------------------------------------------------------------------
    local function Included(id) return (E.state(id)) == true end
    local function Movable(id) return E.move ~= nil and (not E.movable or E.movable(id)) end
    local function Removable(id) return E.remove ~= nil and Included(id) and (not E.removable or E.removable(id)) end
    -- The movable elements on the canvas, in the order drawn, each with the rectangle its parts cover.
    local function Units()
        local units, byId = {}, {}
        for _, part in ipairs(parts) do
            local id = part.element
            if id ~= nil and Movable(id) then
                local u = byId[id]
                if not u then
                    u = { id = id, x = part.x, y = part.y, x2 = part.x + part.w, y2 = part.y + part.h }
                    byId[id] = u; units[#units + 1] = u
                else
                    u.x, u.y = math.min(u.x, part.x), math.min(u.y, part.y)
                    u.x2, u.y2 = math.max(u.x2, part.x + part.w), math.max(u.y2, part.y + part.h)
                end
            end
        end
        return units, byId
    end
    local function Position(id)
        local units = Units()
        for i, u in ipairs(units) do if u.id == id then return i, units end end
        return nil, units
    end
    local function CanShift(id, direction)
        if id == nil or not Movable(id) then return false end
        local i, units = Position(id)
        return i ~= nil and units[i + direction] ~= nil
    end
    local function Shift(id, direction)
        if not CanShift(id, direction) then return end
        local i, units = Position(id)
        -- earlier: before the previous one; later: before the one after the next
        local before = units[direction < 0 and i - 1 or i + 2]
        Act(function() E.move(id, before and before.id or nil) end)
        SelectElement(id)
    end
    local function Add(id, before)
        Act(function() E.add(id, before) end)
        SelectElement(id)
    end
    local function Remove(id)
        if not Removable(id) then return end
        Act(function() E.remove(id) end)
        Select(nil)
    end

    local function Actions(key)
        local out, id = {}, ElementOf(key)
        if id == nil then return out end
        if not Included(id) then
            out[#out + 1] = { label = E.addLabel or "Add", action = function() Add(id) end }
            return out
        end
        if Movable(id) then
            if CanShift(id, -1) then out[#out + 1] = { label = "Move earlier", action = function() Shift(id, -1) end } end
            if CanShift(id, 1) then out[#out + 1] = { label = "Move later", action = function() Shift(id, 1) end } end
        end
        if Removable(id) then out[#out + 1] = { label = E.removeLabel or "Remove", destructive = true, action = function() Remove(id) end } end
        return out
    end

    -----------------------------------------------------------------------
    -- Stage
    -----------------------------------------------------------------------
    local x0 = left > 0 and left + gap or 0
    local middle = width - right - gap - x0
    stage = V.Stage(w, w, x0, TOP, middle, height, {
        margins = spec.margins, maxFit = spec.maxFit,
        zoomed = function() if bar then bar:Paint() end end,   -- the percentage and Fit follow every zoom
        measure = function()
            local fw, fh, list = view.update(ObjectOf(selected))
            parts, partByKey = list or {}, {}
            for _, part in ipairs(parts) do partByKey[part.key] = part end
            return fw, fh, (view.scale and view.scale() or 1) * UIParent:GetEffectiveScale() / stage.frame:GetEffectiveScale()
        end,
        nodes = function(scale)
            local fw, fh = stage.contentWidth, stage.contentHeight
            local out = {}
            -- the surface under everything, then a labelled tab for the composition as a whole
            out[1] = { key = "background", object = surfaces.background and "background" or "whole",
                title = surfaces.background and ObjectName("background") or wholeName, x = 0, y = 0, w = fw, h = fh }
            local tab, on = wholeName, selected and ObjectOf(selected)
            if on and on ~= "whole" then tab = wholeName .. " › " .. ObjectName(selected) end
            out[2] = { key = "whole", title = wholeName, tab = tab, x = 0, y = 0, w = fw, h = fh }
            local t, all = 9 / scale, { x = 0, y = 0, w = fw, h = fh }
            for side, edge in ipairs(surfaces.border and { { -t * .6, -t * .6, fw + t * 1.2, t }, { -t * .6, fh - t * .4, fw + t * 1.2, t },
                { -t * .6, 0, t, fh }, { fw - t * .4, 0, t, fh } } or {}) do
                out[#out + 1] = { key = side == 1 and "border" or "border:" .. side, object = "border", title = "Border", outline = all,
                    x = edge[1], y = edge[2], w = edge[3], h = edge[4], level = 9 }
            end
            for _, part in ipairs(parts) do
                local id = part.element
                out[#out + 1] = { key = part.key, title = part.title, x = part.x, y = part.y, w = part.w, h = part.h,
                    level = part.level or 12, drag = E and id ~= nil and (Movable(id) or E.remove ~= nil) and id or nil,
                    slide = part.slide }
            end
            return out
        end,
        -- a part with its own sideways setting: shown as it moves, and one step of history when it is let go
        slide = function(node, value, done)
            local row = node.slide and K.rowsById[node.slide.row]
            if not (row and row:Enabled()) then return end
            local setting = row:GetSetting()
            if not slid then slid = { saved = setting:GetValue() } end
            if not done then setting:SetValue(value); S.Refresh(); return end
            local saved = slid.saved
            slid = nil
            if saved == value then return end
            setting:SetValue(saved)
            Write(setting, value)
        end,
        select = function(node, button)
            local key = node and (node.object == "border" and "border" or node.key == "background" and node.object or node.key) or nil
            -- parts can cover the whole background: clicking the selected part again reaches what is under it
            if button == "LeftButton" and key and key == selected and surfaces.background
                and key ~= "background" and key ~= "border" and key ~= "whole" then
                key = "background"
            end
            Select(key)
        end,
        menu = function(node)
            local key = node and (node.object == "border" and "border" or node.key == "background" and node.object or node.key)
            local out = Actions(key)
            local part = key and partByKey[key]
            if part and spec.partMenu then
                for _, entry in ipairs(spec.partMenu(part, Write)) do out[#out + 1] = entry end
            end
            if surfaces.background and key ~= "background" then out[#out + 1] = { label = "Select " .. ObjectName("background"):lower(), action = function() Select("background") end } end
            if surfaces.border and key ~= "border" then out[#out + 1] = { label = "Select border", action = function() Select("border") end } end
            if key ~= "whole" then out[#out + 1] = { label = "Select " .. wholeName:lower(), action = function() Select("whole") end } end
            if selected then out[#out + 1] = { label = "Clear selection", action = function() Select(nil) end } end
            return out
        end,
        idle = function()
            if E and E.move then return "Click a part to select it. Drag parts to arrange them; drag one onto the list to remove it." end
            if surfaces.background then return "Click any part to edit it. Click it again for the background." end
            return "Click any part of the preview to edit it."
        end,
    })
    Lap("canvas")
    view = spec.render(stage.box)
    Lap("renderer")
    w.keepClear = function() return stage:SelectionRect() end

    -----------------------------------------------------------------------
    -- The library and dragging
    -----------------------------------------------------------------------
    local showAll = false
    if E then
        local function Destination(id)
            if library.frame:IsMouseOver() then
                return Removable(id) and { kind = "remove", text = "Release to " .. (E.removeLabel or "remove"):lower() .. "." } or nil
            end
            local x, y, inside = stage:Cursor()
            if not x or not inside then return nil end
            if not Movable(id) then
                return not Included(id) and { kind = "add", text = "Release to add." } or nil
            end
            local units = Units()
            if #units == 0 then return { kind = "add", text = "Release to add." } end
            local nearest, index, best
            for i, u in ipairs(units) do
                local d = (x - (u.x + u.x2) / 2) ^ 2 + (y - (u.y + u.y2) / 2) ^ 2
                if not best or d < best then nearest, index, best = u, i, d end
            end
            local vertical = spec.vertical and spec.vertical()
            local after = vertical and y > (nearest.y + nearest.y2) / 2 or not vertical and x > (nearest.x + nearest.x2) / 2
            local before = units[after and index + 1 or index]
            local at = { kind = "place", before = before and before.id or nil,
                text = before and before.id == id and "It is already here." or "Release to place it here." }
            if vertical then at.line, at.x, at.y = "h", 0, after and nearest.y2 or nearest.y
            else at.line, at.x, at.y, at.h = "v", after and nearest.x2 or nearest.x, nearest.y, nearest.y2 - nearest.y end
            return at
        end
        local function Stamp()
            local out = {}
            for _, item in ipairs(E.items) do out[#out + 1] = tostring(Included(item[1])) end
            for _, part in ipairs(parts) do out[#out + 1] = part.key end
            return table.concat(out, ",")
        end
        drag = V.Drag(w, {
            describe = function(id)
                for _, item in ipairs(E.items) do if item[1] == id then return item[2], item[3] end end
                return tostring(id)
            end,
            stamp = Stamp,
            same = function(a, b) return a == b end,
            find = Destination,
            show = function(destination, id)
                library.highlight(destination ~= nil and destination.kind == "remove")
                stage:ShowDestination(destination, id)
            end,
            drop = function(id, destination)
                if destination.kind == "remove" then Remove(id)
                elseif not Included(id) then Add(id, destination.before)
                elseif destination.kind == "place" and destination.before ~= id then
                    Act(function() E.move(id, destination.before) end)
                    SelectElement(id)
                end
            end,
        })
        drag.Find = Destination
        stage:SetDrag(drag)
        library = V.Library(w, w, 0, TOP, left, height, E.items, {
            title = E.title, intro = E.intro, used = E.used,
            click = function(id)
                drag.Cancel()
                if Included(id) then SelectElement(id) else Add(id) end
            end,
            bind = function(button, id) drag.Bind(button, id) end,
        })
        if E.listed then
            local toggle
            toggle = U.Button(library.frame, E.filterLabel, 8, height - 34, left - 16, function()
                showAll = not showAll
                toggle:SetSelected(showAll)
                refresh()
            end, "secondary", 26)
            library:Reserve(38)
        end
    end

    -----------------------------------------------------------------------
    -- Toolbar and context bar
    -----------------------------------------------------------------------
    -- the canvas takes the side panels' room while previewing or maximized
    local function Arrange()
        local full = maximized or not editing
        stage:SetArea(full and 0 or x0, full and width or middle)
        context:SetArea(stage:Chrome(2))
        for _, p in pairs(popovers) do p.popover:Hide() end
        refresh()
    end
    bar = V.Toolbar(w, w, width, 0, stage, {
        undo = function() history.Undo("page"); S.Refresh() end,
        redo = function() history.Redo("page"); S.Refresh() end,
        depth = function() local h = history.Sync("page"); return #h.undo, #h.redo end,
        preview = function(on)
            editing = not on
            for _, p in pairs(popovers) do p.popover:Hide() end
            stage:SetEditing(editing)
            Arrange()
        end,
        maximize = function(on)
            maximized = on
            Arrange()
        end,
    })
    local chromeX, chromeY, chromeWidth = stage:Chrome(2)
    context = V.ContextBar(w, w, chromeX, chromeY, chromeWidth, 0)
    context:Scope(function() return selected and ObjectName(selected) or "Nothing selected" end)
    local function Button(id, text, group, shown, click, options)
        options = options or {}
        options.text = text
        local b = V.ToolButton(ctx, w, id, click, options)
        context:Add(b, { group = group, shown = shown, enabled = options.enabled, side = options.side })
    end
    local function Selected() return ElementOf(selected) end
    if E then
        Button("add", E.addLabel or "Add", "element", function() local id = Selected(); return id ~= nil and not Included(id) end,
            function() Add(Selected()) end, { art = "add", variant = "primary" })
        if E.move then
            local function Has() local id = Selected(); return id ~= nil and Included(id) and Movable(id) end
            Button("earlier", nil, "move", Has, function() Shift(Selected(), -1) end,
                { enabled = function() return CanShift(Selected(), -1) end })
            Button("later", nil, "move", Has, function() Shift(Selected(), 1) end,
                { enabled = function() return CanShift(Selected(), 1) end })
        end
    end
    local quickIds = {}
    for object, list in pairs(spec.quick or {}) do
        for _, entry in ipairs(list) do
            local row = K.rowsById[entry[1]]
            if row and row.options then
                quickIds[row.id] = true
                local f = CreateFrame("Frame", nil, w); f:SetSize(176, 30)
                local caption = C.Text(ctx, f, "supporting", entry[2], "supportText"); caption:SetPoint("LEFT")
                local control = C.Stepper(ctx, f, 108, row.options.min, row.options.max, row.options.step or 1, row:GetSetting():GetValue(),
                    function(value) if row:Enabled() then Write(row:GetSetting(), value) end end)
                control:SetPoint("RIGHT")
                w.focus[row.id] = f   -- search lands on the stepper in the context bar
                context:Add(f, { group = "size", width = 176, shown = function() return ObjectOf(selected) == object and row:Shown() == true end,
                    paint = function() control:SetValue(row:GetSetting():GetValue()) end })
            end
        end
    end
    -- text alignment reads as three pictures in the bar, like the tracker's
    for object, id in pairs(spec.align or {}) do
        local row = K.rowsById[id]
        if row then
            quickIds[row.id] = true
            local values = {}
            for _, choice in ipairs(row.choices and row.choices() or {}) do
                local value = choice[1] or choice.value
                values[tostring(value):upper()] = value
            end
            -- the buttons name their sides "Left", "Center" and "Right"; the saved values are capitals
            local snap = spec.alignSnaps and K.rowsById[spec.alignSnaps[object]]
            local control = V.AlignButtons(w, w, 98, function(side)
                local value = values[side:upper()]
                if not row:Enabled() or value == nil then return end
                Act(function()
                    row:GetSetting():SetValue(value)
                    -- a side means that side: the sideways nudge starts again from it
                    if snap then snap:GetSetting():SetValue(0) end
                end)
            end)
            control:SetSize(98, 30)
            w.focus[row.id] = control
            context:Add(control, { group = "align", width = 98,
                shown = function() return ObjectOf(selected) == object and row:Shown() == true end,
                paint = function()
                    control:SetEnabled(row:Enabled() and true or false)
                    local value = tostring(row:GetSetting():GetValue())
                    control:SetValue(value:sub(1, 1):upper() .. value:sub(2):lower())
                end })
        end
    end
    -- which tool holds each row, and whether the selection has anything for it
    local held, natural = {}, {}
    for _, row in ipairs(rows) do
        if objects[row.id] ~= "behaviour" and not quickIds[row.id] then
            local key = spec.tool and spec.tool(row)
            if key == nil then key = ToolFor(row) end
            if key then held[row.id], natural[row.id] = key, key end
        end
    end
    -- Where a tool panel would leave the inspector all but empty, its settings are shown in the inspector
    -- instead: a part with a handful of settings reads as one property panel.
    local beside, tooled = {}, {}
    for _, row in ipairs(rows) do
        local object = objects[row.id]
        if held[row.id] then tooled[object] = (tooled[object] or 0) + 1
        elseif not quickIds[row.id] then beside[object] = (beside[object] or 0) + 1 end
    end
    for _, row in ipairs(rows) do
        local object = objects[row.id]
        if not spec.keepTools and held[row.id] and (beside[object] or 0) < 3 and tooled[object] + (beside[object] or 0) <= 14 then held[row.id] = nil end
    end
    local function Has(key)
        local object = ObjectOf(selected)
        for _, row in ipairs(rows) do
            if held[row.id] == key and objects[row.id] == object and row:Shown() then return true end
        end
        return false
    end
    for _, tool in ipairs(TOOLS) do
        local popover
        local button = V.ToolButton(ctx, w, tool.key, function() popover:Toggle() end, { art = tool.art, chevron = true,
            label = spec.toolTitles and spec.toolTitles[tool.key] or tool.title })
        context:Add(button, { group = "format", shown = function() return Has(tool.key) end })
        popover = V.Popover(w, button, 334, 200)
        popovers[tool.key] = { popover = popover, stack = V.Stack(w, popover, 12, 12, 300, 176) }
    end
    local choose
    local chooser = CreateFrame("Frame", nil, w); chooser:SetSize(1, 1)
    local selectButton = V.ToolButton(ctx, w, "choose", function()
        choose = choose or C.ContextMenu(ctx, chooser, 210, function()
            local out = { { label = wholeName, action = function() Select("whole") end } }
            if surfaces.background then out[#out + 1] = { label = ObjectName("background"), action = function() Select("background") end } end
            if surfaces.border then out[#out + 1] = { label = "Border", action = function() Select("border") end } end
            for _, entry in ipairs(spec.parts or {}) do out[#out + 1] = { label = entry[2], action = function() Select(entry[1]) end } end
            return out
        end, { maxRows = spec.partRows })
        choose:CloseMenu(); choose:OpenMenu()
    end, { art = "select", text = "Select part", chevron = true, label = "Select part of the design" })
    chooser:SetParent(selectButton); chooser:ClearAllPoints(); chooser:SetPoint("BOTTOMLEFT", selectButton, "BOTTOMLEFT", 0, 0)
    context:Add(selectButton, { group = "select", first = true })
    -- Reset sits at the end of the bar, before Remove, as in the tracker editor: the selection's own settings
    -- go back to their defaults in one step, which Undo takes back.
    local function Changed()
        local object, out = ObjectOf(selected), {}
        if not object then return out end
        for _, row in ipairs(rows) do
            local setting = objects[row.id] == object and Setting(row)
            local default = setting and setting.GetDefaultValue and setting:GetDefaultValue()
            if setting and default ~= nil and type(default) ~= "table" and setting:GetValue() ~= default and row:Shown() == true and row:Enabled() then
                out[#out + 1] = setting
            end
        end
        return out
    end
    local reset = V.ToolButton(ctx, w, "reset", function()
        local list = Changed()
        if #list > 0 then Act(function() for _, setting in ipairs(list) do setting:SetValue(setting:GetDefaultValue()) end end) end
    end, { label = "Reset to default", body = "Puts the selected item's settings back to how they shipped. Undo takes it back." })
    context:Add(reset, { group = "destroy", side = "end", shown = function() return ObjectOf(selected) ~= nil end,
        enabled = function() return #Changed() > 0 end })
    if E and E.remove then
        local remove = V.ToolButton(ctx, w, "remove", function() Remove(Selected()) end, { label = E.removeLabel or "Remove" })
        context:Add(remove, { group = "destroy", side = "end", shown = function() local id = Selected(); return id ~= nil and Removable(id) end })
    end

    -----------------------------------------------------------------------
    -- Design inspector and Behavior view. Every row is built once, in the one place it belongs.
    -----------------------------------------------------------------------
    inspector = V.Panel(ctx, w, width - right, TOP, right, height)
    w.inspectorFrame = inspector
    crumbs = V.Breadcrumb(w, inspector, 12, 8, right - 24)
    local divide = C.Divider(ctx, inspector)
    title = U.Text(inspector, "", "sectionTitle", 12, 30, right - 24)
    detail = U.Text(inspector, "", "supporting", 12, 62, right - 24)
    local inner = right - 34
    stack = V.Stack(w, inspector, 10, 100, inner, height - 108)

    local fields = {}
    local function Build(into, row, fieldWidth, stacked)
        local field, tall = U.Field(into.body, row.id, 0, 0, fieldWidth, { stacked = stacked, origin = spec.origin and function() return spec.origin(row) end, write = Setting(row) and function(value)
            if Standalone(row) then Setting(row):SetValue(value); S.Refresh() else Write(Setting(row), value) end
        end or nil })
        if field then fields[row.id] = field end
        return field, tall
    end
    -- stands in for a field not built yet (spec.lazyFields): the row is here, its control is not
    local UNBUILT = { IsVisible = function() return false end }
    local function Field(into, row, fieldWidth, stacked, shown)
        if row.kind == "button" then row.around = Act end   -- a button that writes is one undo step
        if spec.lazyFields and into == stack then
            fields[row.id] = UNBUILT
            into:Lazy(shown, function() return Build(into, row, fieldWidth, stacked) end)
            return
        end
        local field, tall = Build(into, row, fieldWidth, stacked)
        if field then into:Add(field, tall, shown) end
    end
    local function Stacked(row) return row.kind == "slider" or row.kind == "dropdown" or row.kind == "swatch" or row.kind == "button" end
    -- with nothing selected the inspector describes the whole design, so it is never a blank column
    local function Inspected() return selected and ObjectOf(selected) or "whole" end
    -- Without an element library, the whole design also lists its parts, so each is one click away.
    local partList, partSlots = {}, {}
    local subject
    if spec.choose then
        local holder = stack:Frame(36, function() return chosen[Inspected()] == true end)
        local choices = {}
        for i, entry in ipairs(spec.choose.list) do choices[i] = { value = entry[1], label = entry[2] } end
        local caption = C.Text(ctx, holder, "supporting", spec.choose.label, "supportText")
        caption:SetPoint("LEFT", 2, 0)
        subject = C.Dropdown(ctx, holder, inner - 74, choices, spec.choose.list[1][1], function(value) Select(value) end, { maxRows = 8 })
        subject:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
        w.subjectPicker = subject
    end
    for object, list in pairs(spec.links or {}) do
        for _, link in ipairs(list) do
            local holder = stack:Frame(32, function() return selected ~= nil and Inspected() == object end)
            U.Button(holder, link[2], 0, 0, inner, function() Select(link[1]) end, "secondary", 28)
        end
    end
    local offerLabel, offerAction
    if spec.offer then
        local holder = stack:Frame(36, function() return offerLabel ~= nil end)
        w.offerButton = U.Button(holder, "", 0, 0, inner, function()
            if offerAction then offerAction(); refresh() end
        end, "primary", 28)
    end
    if not E then
        local function Listed() return (selected == nil or selected == "whole") and #partList > 0 end
        stack:Heading("Parts", Listed)
        for i = 1, 8 do
            -- a list that names every part sits a little closer, so the settings below it stay on screen
            local holder = stack:Frame(spec.stableParts and 29 or 32, function() return Listed() and partList[i] ~= nil end)
            partSlots[i] = U.Button(holder, "", 0, 0, inner, function()
                if partList[i] then Select(partList[i].key) end
            end, "secondary", spec.stableParts and 26 or 28)
        end
    end
    local function ListParts()
        if E then return end
        wipe(partList)
        for _, key in ipairs({ "background", "border" }) do
            if surfaces[key] then partList[#partList + 1] = { key = key, title = key == "border" and "Border" or ObjectName(key) } end
        end
        -- several parts can stand for one thing (every sample icon): the list names it once
        local listed = {}
        if spec.stableParts then
            local drawn = {}
            for _, part in ipairs(parts) do
                drawn[part.object or part.key] = true
                if part.group then drawn[part.group] = true end
            end
            for _, entry in ipairs(spec.parts or {}) do
                partList[#partList + 1] = { key = entry[1], title = entry[2] .. (drawn[entry[1]] and "" or " (not in this sample)") }
            end
        end
        for _, part in ipairs(spec.stableParts and {} or parts) do
            if part.key ~= "whole" and part.key ~= "background" and part.key ~= "border" then
                local same = (part.object or part.key) .. "\0" .. (part.title or "")
                if not listed[same] then listed[same] = true; partList[#partList + 1] = part end
            end
        end
        for i, slot in ipairs(partSlots) do
            local entry = partList[i]
            if entry then slot:SetLabel(entry.title or ObjectName(entry.key)) end
        end
    end
    Lap("toolbar")
    local lastHeading, collapsed, headings = nil, {}, {}
    for _, row in ipairs(rows) do
        -- a long list for the whole design is split under the design's own headings
        local heading = spec.headings and objects[row.id] == "whole" and not quickIds[row.id] and not held[row.id] and spec.headings(row)
        if heading and heading ~= lastHeading then
            lastHeading = heading
            if spec.collapseHeadings then
                local control = C.Disclosure(ctx, stack.body, stack.width, heading, true, function(open)
                    collapsed[heading] = not open
                    refresh()
                end)
                stack:Add(control, 32, function() return Inspected() == "whole" end)
                headings[heading] = control
            else stack:Heading(heading, function() return Inspected() == "whole" end) end
        end
        local function Current() return ObjectOf(selected) == objects[row.id] and row:Shown() == true end
        local function Beside() return Inspected() == objects[row.id] and not (heading and collapsed[heading]) and row:Shown() == true end
        if held[row.id] then
            Field(popovers[held[row.id]].stack, row, 286, Stacked(row), Current)
        elseif quickIds[row.id] then
            fields[row.id] = false   -- in the context bar
        elseif objects[row.id] ~= "behaviour" then
            Field(stack, row, inner, Stacked(row), Beside)
        end
    end
    if tabbed then
        local wide = math.min(width, 660)
        behaviour = V.Stack(w, w, 0, 44, wide, height + 40)
        behaviour.scroll:Hide()
        local order, sections = {}, {}
        for _, row in ipairs(rows) do
            if objects[row.id] == "behaviour" then
                local name = row.section and row.section:GetName() or spec.name
                if not sections[name] then sections[name] = {}; order[#order + 1] = name end
                table.insert(sections[name], row)
            end
        end
        for _, name in ipairs(order) do
            behaviour:Heading(name, function()
                for _, row in ipairs(sections[name]) do if row:Shown() then return true end end
                return false
            end)
            for _, row in ipairs(sections[name]) do
                Field(behaviour, row, wide - 14, false, function() return row:Shown() == true end)
            end
        end
        tabs = C.Tabs(ctx, w, 220, { { value = "design", label = "Design" }, { value = "behaviour", label = "Behavior" } }, "design",
            function(value) mode = value; if drag then drag.Cancel() end; refresh() end)
        U.Place(tabs, w, 0, 2, 220)
    end

    Lap("inspector")
    -- Sample situations: chosen from a list or played in turn. Nothing here is saved.
    local scenes, play = spec.scenarios, nil
    local player, scenePicker, playButton
    if scenes then
        local choices = {}
        for i, entry in ipairs(scenes.list) do choices[i] = { value = entry[1], label = entry[2] } end
        local at = tabbed and 232 or 0
        scenePicker = C.Dropdown(ctx, w, 190, choices, scenes.get(), function(value) play(false); scenes.set(value); refresh() end)
        U.Place(scenePicker, w, at, 4)
        player = CreateFrame("Frame", nil, w)
        player:Hide()
        -- a page with its own playback controls (scenarios.noPlay) does not get a second Play button
        if not scenes.noPlay then
            playButton = U.Button(w, "Play", at + 198, 4, 76, function() play(not player:IsShown()) end, "secondary", 28)
        end
        local elapsed = 0
        player:SetScript("OnUpdate", function(_, step)
            elapsed = elapsed + step
            if elapsed < 1.8 then return end
            elapsed = 0
            local current, nextAt = scenes.get(), 1
            for i, entry in ipairs(scenes.list) do if entry[1] == current then nextAt = i % #scenes.list + 1 end end
            scenes.set(scenes.list[nextAt][1]); refresh()
        end)
        play = function(on)
            elapsed = 0
            player:SetShown(on)
            if playButton then playButton:SetLabel(on and "Stop" or "Play") end
        end
        w:HookScript("OnHide", function() play(false) end)
    end

    -- What the sample is (a class, a role): picked beside the scenarios, and forgotten with the session.
    local sampleX = (tabbed and 232 or 0) + (scenes and 198 or 0) + (playButton and 84 or 0)
    local samplePickers = {}
    for _, sample in ipairs(spec.samples or {}) do
        local choices = {}
        for i, entry in ipairs(sample.list) do choices[i] = { value = entry[1], label = entry[2] } end
        local wide = sample.width or 150
        local picker = C.Dropdown(ctx, w, wide, choices, sample.get(), function(value) sample.set(value); refresh() end, { maxRows = 12 })
        U.Place(picker, w, sampleX, 4)
        sampleX = sampleX + wide + 8
        samplePickers[sample.key] = { picker = picker, sample = sample }
    end
    w.samplePickers = samplePickers
    local actualButton = spec.actualSize and U.Button(w, "Actual size", sampleX, 4, 96,
        function() stage:SetZoom(1) end, "secondary", 28)

    refresh = function()
        history.Sync("page")
        if scenePicker then scenePicker:SetValue(scenes.get()) end
        for _, entry in pairs(samplePickers) do entry.picker:SetValue(entry.sample.get()) end
        local design = mode == "design"
        if spec.previewOnly then
            if scenePicker then scenePicker:SetShown(design) end
            for _, entry in pairs(samplePickers) do entry.picker:SetShown(design) end
            if actualButton then actualButton:SetShown(design) end
        end
        stage.frame:SetShown(design)
        context.frame:SetShown(design and editing)
        inspector:SetShown(design and editing and not maximized)
        if library then library.frame:SetShown(design and editing and not maximized) end
        bar:SetShown(design)
        if behaviour then
            behaviour.scroll:SetShown(not design)
            tabs:SetValue(mode)
            if not design then behaviour:Layout(); return end
        end
        stage:Select(selected)
        stage:Refresh()
        -- a part that is no longer drawn gives way to its element, or to nothing
        if selected and not partByKey[selected] and not selected:match("^element:")
            and selected ~= "whole" and selected ~= "background" and selected ~= "border" and not standing[selected] then
            selected = nil; stage:Select(nil); stage:Refresh()
        end
        bar:Paint()
        if library then
            local id = ElementOf(selected)
            if id == nil and E.current then id = E.current() end
            library:Paint(function(item)
                local included, note, drawn = E.state(item)
                local unavailable = E.listed ~= nil and not E.listed(item)
                -- "hidden by you" is marked only where every unused item is one the player switched off
                return included, note, drawn ~= false, unavailable, E.markHidden and not included and not unavailable
            end, id, E.listed and function(item) return showAll or E.listed(item) end or nil)
        end
        if not editing then return end
        context:Paint()
        local element, part = ElementOf(selected)
        local steps = {}
        if selected then
            steps[1] = { spec.name, function() Select("whole") end }
            if part and part.parent then steps[#steps + 1] = { part.parent, function() Select(selected) end } end
            steps[#steps + 1] = { ObjectName(selected) }
        end
        local top = 8 + crumbs:Set(steps) + 4
        local object, any, here = Inspected(), false, false
        ListParts()
        for _, row in ipairs(rows) do
            if objects[row.id] == object and row:Shown() then
                any = true
                if not held[row.id] and fields[row.id] ~= false then here = true end
            end
        end
        title:SetText(selected and ObjectName(selected) or wholeName)
        if subject and chosen[object] then subject:SetValue(object) end
        local words = ""
        if (object == "background" or object == "border") and selected and spec.surfaceNote then words = spec.surfaceNote
        elseif selected and any and spec.partNote and object ~= "whole" and object ~= "background" and object ~= "border" then words = spec.partNote
        elseif not selected then words = "Click a part of the preview to edit it."
        elseif element ~= nil and not any then words = spec.shared or ("It has no settings of its own. Choose " .. wholeName .. " for size and spacing.")
        elseif element ~= nil then
            local _, note = E.state(element)
            words = note or ""
        end
        if words == "" and any and not here then words = "Format it with the tools above." end
        if spec.inspectorNote then
            local note = spec.inspectorNote()
            if note then words = note end
        end
        if spec.offer then
            local note
            offerLabel, offerAction, note = spec.offer(object)
            if offerLabel then w.offerButton:SetLabel(offerLabel) end
            if note then words = note end
        end
        detail:SetText(words)
        U.Place(title, inspector, 12, top, right - 24)
        local y = top + math.max(20, math.ceil(title:GetStringHeight() or 16)) + 8
        U.Place(detail, inspector, 12, y, right - 24)
        if words ~= "" then y = y + math.max(14, math.ceil(detail:GetStringHeight() or 14)) + 10 end
        U.Place(divide, inspector, 10, y - 5, right - 20, 1)
        U.Place(stack.scroll, inspector, 10, y, inner, height - y - 8)
        stack:Layout()
        for _, p in pairs(popovers) do
            local tall = math.min(430, p.stack:Layout() + 24)
            p.popover:SetHeight(tall); p.stack.scroll:SetHeight(tall - 24)
        end
    end

    -- Search and links land on the object, or the view, that holds the row.
    w.selectRow = function(id)
        local object = objects[id]
        if not object or fields[id] == nil then return false end
        if spec.collapseHeadings and spec.headings then
            local row = K.rowsById[id]
            local heading = row and spec.headings(row)
            if heading and collapsed[heading] then
                collapsed[heading] = nil
                headings[heading]:SetExpanded(true)
            end
        end
        if object == "behaviour" and tabbed then mode = "behaviour"; refresh(); return true end
        mode = "design"
        if object == "behaviour" then Select(nil); return true end
        local function Reveal()
            if held[id] then popovers[held[id]].popover:Open() end
        end
        for _, part in ipairs(parts) do
            if part.object == object then Select(part.key); Reveal(); return true end
        end
        if E then
            for _, item in ipairs(E.items) do
                if E.object and E.object(item[1]) == object then SelectElement(item[1]); Reveal(); return true end
            end
        end
        Select(object)
        Reveal()
        return true
    end
    w.review = w.review or {}
    w.review.built = function() return built end
    w.review.click = function(id)
        local control = fields[id] and fields[id].control
        if not (control and control.Click and control:IsVisible() and control:IsEnabled()) then return false end
        control:Click()
        return true
    end
    local function Design(key) mode = "design"; return Select(key) end
    w.review.selectBackground = function() return surfaces.background and Design("background") or false end
    w.review.selectBorder = function() return surfaces.border and Design("border") or false end
    w.review.selectWhole = function() return Design("whole") end
    if E then w.review.selectElement = function(id) mode = "design"; return SelectElement(id) end end
    w.review.selectPart = function(key) return Design(type(key) == "string" and partByKey[key] and key or parts[1] and parts[1].key or nil) end
    w.review.canvas = function() return Design(nil) end
    w.review.maximized = function() Design(nil); return bar:SetMaximized(true) end
    w.review.narrowTools = function()
        Design(parts[1] and parts[1].key or "whole")
        context:Constrain(150)
        return context:OpenOverflow()
    end
    -- "fill", or "background:fill" to select first
    w.review.openTool = function(key)
        local object, tool = tostring(key):match("^(%a+):(%a+)$")
        if object then
            if (object == "background" or object == "border") and not surfaces[object] then return false end
            Design(object == "part" and parts[1] and parts[1].key or object)
            key = tool
        end
        if not popovers[key] then return false end
        -- With no tool panel for it, the settings are in the inspector: count the ones actually on screen.
        w.toolInline = nil
        if not Has(key) then
            local shown, object = 0, ObjectOf(selected)
            for _, row in ipairs(rows) do
                if natural[row.id] == key and objects[row.id] == object and fields[row.id] and fields[row.id]:IsVisible() then
                    shown = shown + 1
                end
            end
            w.toolInline = shown
            return shown > 0
        end
        popovers[key].popover:Open()
        return popovers[key].popover:IsShown()
    end
    -- the composition alone, as Preview shows it
    w.review.clean = function() Design(nil); bar:SetPreview(true); return true end
    w.review.behaviour = function() if not behaviour then return false end mode = "behaviour"; refresh(); return true end
    w.review.actions = function(key) return Actions(key) end
    w.review.destination = function(id) return drag and drag.Find(id) end
    w.review.depth = function() local h = history.Sync("page"); return #h.undo end
    w.review.undo = function() history.Undo("page"); S.Refresh() end
    w.review.redo = function() history.Redo("page"); S.Refresh() end
    -- a change made as the inspector makes it, so Undo takes it back
    w.review.write = function(id, value)
        local row = K.rowsById[id]
        local setting = row and Setting(row)
        if not setting then return false end
        Write(setting, value)   -- refreshes, as the field's own write does
        return true
    end
    w.review.openField = function(id)
        local control = fields[id] and fields[id].control
        if not (control and control.OpenMenu and control:IsVisible()) then return false end
        control:OpenMenu()
        return true
    end
    w.review.openSample = function(key)
        local entry = samplePickers[key]
        if not entry then return false end
        entry.picker:OpenMenu()
        return true
    end
    -- what "Select part" does: it reaches a part that is not drawn, which selectPart cannot
    w.review.targetAt = function(x, y) return stage:TargetAt(x, y) end
    -- what is actually on screen, so a capture can check it rather than trust the call that asked for it
    w.review.view = function()
        local shown = 0
        for _, row in ipairs(rows) do
            if objects[row.id] == "behaviour" and fields[row.id] and fields[row.id]:IsVisible() then shown = shown + 1 end
        end
        local samples = 0
        for _, entry in pairs(samplePickers) do if entry.picker:IsVisible() then samples = samples + 1 end end
        local percent, fitted = bar:Zoom()
        return {
            percent = percent, fitted = fitted, mode = mode, tabs = tabs ~= nil and tabs:IsVisible() or false, design = stage.frame:IsVisible() and true or false,
            rows = shown, scenario = scenePicker ~= nil and scenePicker:IsVisible() or false, samples = samples,
            actual = actualButton ~= nil and actualButton:IsVisible() or false, zoom = stage.scale / stage.actual,
        }
    end
    w.review.openSubject = function()
        if not (w.subjectPicker and w.subjectPicker:IsVisible()) then return false end
        w.subjectPicker:OpenMenu()
        return true
    end
    w.review.openPicker = function(id)
        local control = fields[id] and fields[id].control
        if not (control and control.Picker and control:IsVisible()) then return false end
        control:Open()
        return true
    end
    w.review.selectObject = function(key) return Design(key) end
    -- what the inspector says it is showing, so a capture can refuse a screen that shows something else
    w.review.heading = function(text) return title:GetText() == text and inspector:IsVisible() end
    w.review.fit = function() stage:Fit(); return true end
    w.review.actualSize = function() stage:SetZoom(1); return true end
    w.review.offer = function()
        if not (w.offerButton and w.offerButton:IsVisible()) then return false end
        w.offerButton:Click(); return true
    end
    w.review.openParts = function() selectButton:Click(); return true end
    w.review.scrollInspector = function(share)
        stack.scroll:SetVerticalScroll((stack.scroll:GetVerticalScrollRange() or 0) * share)
        return true
    end
    function w:VisualReviewDetails() return { selected = selected, parts = #parts, rows = #rows } end

    U.OnRefresh(w, refresh)
    w:SetHeight(TOP + height + 4)
    refresh()
    w:HookScript("OnHide", function()
        stage:CloseMenu()
        for _, p in pairs(popovers) do p.popover:Hide() end
        if not editing then bar:SetPreview(false) end
        if bar:Maximized() then bar:SetMaximized(false) end
        selected, mode = nil, "design"   -- the next visit starts clean
        if spec.onHide then spec.onHide() end
    end)
    -- An adapter with preset cards can use this same undo history. A
    -- moving sample can also update its hit targets without rebuilding the UI.
    return Act, stage
end
