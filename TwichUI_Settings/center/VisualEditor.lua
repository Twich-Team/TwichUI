-- The lightweight Canvas editor: a frame drawn by the feature's own renderer, clicked to edit. It adds no settings
-- of its own. Every control is the page's registered row, so saved values, limits and guards are the ones the
-- feature already has. An adapter says how to draw, what the objects are and which rows belong to each.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U, V = S.Components, S.Canvas

local KINDS = { checkbox = true, dropdown = true, slider = true, swatch = true, button = true, status = true, link = true }
local TOP = 44

-- Which surface a row styles, from its id. An adapter's classify() decides first.
local function Surface(id)
    local key = id:lower()
    if key:find("border", 1, true) then return "border" end
    if key:find("bgtexture", 1, true) or key:find("bgcolor", 1, true) or key:find("bgopacity", 1, true) or key:find("background", 1, true) then return "background" end
end

-- spec:
--   page               the registered settings page whose rows the editor presents
--   name               what the whole object is called ("Marker bar")
--   render(box)     -> { update() -> width, height, parts { { key, title, object, x, y, w, h } }; scale() -> in-game scale }
--                      a part shows the rows classified as its object ("layout" when it names none)
--   objectName(key)    names an object that is not a part ("background" may be renamed here)
--   shared             words under a selected part whose rows apply to every part
--   values             saved values the canvas edits that have no registered row: { [id] = { GetValue, SetValue } }
--   classify(row)   -> object key ("background", "border", "layout" for a part, or nil)
--   library            optional palette: { title, intro, used, items, state(id) -> present, note, visible, click(id) }
--   partMenu(key)   -> extra context menu entries for a part
--   include(row)       limits the page's rows to the ones this editor presents
--   extra              row ids from other pages shown with the behaviour rows
--   onHide()
function S.VisualEditor(w, spec)
    w.hasWorkspace, w.contextualSettings = true, true
    local width = w.width
    local left = spec.library and 200 or 0
    local gap, right, height = 8, 300, 600
    local stage, view, bar, library, inspector, stack, crumbs, title, detail, refresh
    local parts, partByKey = {}, {}
    local selected, editing = nil, true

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

    local function Setting(row) return row.kind ~= "button" and row.kind ~= "link" and row.kind ~= "status" and row:GetSetting() or nil end
    local history = V.History({
        snapshot = function()
            local values = {}
            for _, row in ipairs(rows) do
                local setting = Setting(row)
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
    local function Write(setting, value)
        history.Do("page", function() setting:SetValue(value) end)
        S.Refresh()
    end

    local function ObjectName(key)
        local named = key and spec.objectName and spec.objectName(key)
        if named then return named end
        if key == "background" then return "Background" elseif key == "border" then return "Border" end
        local part = key and partByKey[key]
        return part and part.title or spec.name
    end
    local function Select(key)
        local changed = selected ~= key
        selected = key
        refresh()
        if changed then stack:Top(); if S.ReflowText then S.ReflowText() end end
        return true
    end

    stage = V.Stage(w, w, left > 0 and left + gap or 0, TOP, width - right - gap - (left > 0 and left + gap or 0), height, {
        measure = function()
            local fw, fh, list = view.update()
            parts, partByKey = list or {}, {}
            for _, part in ipairs(parts) do partByKey[part.key] = part end
            return fw, fh, (view.scale and view.scale() or 1) * UIParent:GetEffectiveScale() / stage.frame:GetEffectiveScale()
        end,
        nodes = function(scale)
            local fw, fh = stage.contentWidth, stage.contentHeight
            local out = {}
            if surfaces.background then
                out[1] = { key = "background", title = ObjectName("background"), tab = spec.name, x = 0, y = 0, w = fw, h = fh }
            end
            local t, whole = 9 / scale, { x = 0, y = 0, w = fw, h = fh }
            for side, edge in ipairs(surfaces.border and { { -t * .6, -t * .6, fw + t * 1.2, t }, { -t * .6, fh - t * .4, fw + t * 1.2, t },
                { -t * .6, 0, t, fh }, { fw - t * .4, 0, t, fh } } or {}) do
                out[#out + 1] = { key = side == 1 and "border" or "border:" .. side, object = "border", title = "Border", outline = whole,
                    x = edge[1], y = edge[2], w = edge[3], h = edge[4], level = 9 }
            end
            for _, part in ipairs(parts) do
                out[#out + 1] = { key = part.key, title = part.title, x = part.x, y = part.y, w = part.w, h = part.h, level = part.level or 12 }
            end
            return out
        end,
        select = function(node) Select(node and (node.object or node.key) or nil) end,
        menu = function(node)
            local key = node and (node.object or node.key)
            local out = {}
            if key then out[#out + 1] = { label = "Edit " .. ObjectName(key):lower(), action = function() Select(key) end } end
            if key and partByKey[key] and spec.partMenu then
                for _, entry in ipairs(spec.partMenu(key, Write)) do out[#out + 1] = entry end
            end
            if surfaces.background then out[#out + 1] = { label = "Edit " .. ObjectName("background"):lower(), action = function() Select("background") end } end
            if surfaces.border then out[#out + 1] = { label = "Edit border", action = function() Select("border") end } end
            return out
        end,
        idle = function() return "Click any part of the preview to edit it." end,
    })
    view = spec.render(stage.box)

    bar = V.Toolbar(w, w, width, 0, stage, {
        undo = function() history.Undo("page"); S.Refresh() end,
        redo = function() history.Redo("page"); S.Refresh() end,
        depth = function() local h = history.Sync("page"); return #h.undo, #h.redo end,
        preview = function(on)
            editing = not on
            stage:SetEditing(editing)
            inspector:SetShown(editing)
            if library then library.frame:SetShown(editing) end
            stage:SetArea(on and 0 or left > 0 and left + gap or 0, on and width or width - right - gap - (left > 0 and left + gap or 0))
            refresh()
        end,
    })

    if spec.library then
        library = V.Library(w, w, 0, TOP, left, height, spec.library.items, {
            title = spec.library.title, intro = spec.library.intro, used = spec.library.used,
            click = function(id) spec.library.click(id, Select, Write) end,
            bind = function() end,
        })
    end

    inspector = U.Panel(w, width - right, TOP, right, height)
    C.Fill(w.ctx, inspector, "hoverBackground", .16, "BORDER")
    crumbs = V.Breadcrumb(w, inspector, 12, 8, right - 24)
    title = U.Text(inspector, "", "sectionTitle", 12, 30, right - 24)
    detail = U.Text(inspector, "", "supporting", 12, 62, right - 24)
    local inner = right - 34
    stack = V.Stack(w, inspector, 10, 100, inner, height - 108)

    -- Every row is built once; the stack shows the ones that belong to what is selected.
    local fields = {}
    local function ObjectOf(key)
        if not key then return "behaviour" end
        local part = partByKey[key]
        if part then return part.object or "layout" end
        return key
    end
    local function Wanted(row) return objects[row.id] == ObjectOf(selected) end
    for _, row in ipairs(rows) do
        local stacked = row.kind == "slider" or row.kind == "dropdown" or row.kind == "swatch"
        local field, tall = U.Field(stack.body, row.id, 0, 0, inner, { stacked = stacked, write = Setting(row) and function(value)
            Write(Setting(row), value)
        end or nil })
        if field then
            fields[row.id] = field
            stack:Add(field, tall, function() return Wanted(row) and row:Shown() == true end)
        end
    end

    refresh = function()
        history.Sync("page")
        stage:Select(selected)
        stage:Refresh()
        if selected and not surfaces[selected] and selected ~= "background" and selected ~= "border" and not partByKey[selected] then
            selected = nil; stage:Select(nil); stage:Refresh()
        end
        bar:Paint()
        if library then library:Paint(spec.library.state, selected) end
        if not editing then return end
        local top = 8 + crumbs:Set(selected and { { spec.name, function() Select(nil) end }, { ObjectName(selected) } } or {})
        title:SetText(selected and ObjectName(selected) or spec.name)
        U.Place(title, inspector, 12, top + 4, right - 24)
        local below = top + 10 + math.max(24, math.ceil(title:GetStringHeight() or 20))
        detail:SetText(not selected and "How it behaves. Click the preview to change how it looks."
            or partByKey[selected] and spec.shared or "")
        U.Place(detail, inspector, 12, below, right - 24)
        below = below + math.ceil(detail:GetStringHeight() or 0) + 10
        U.Place(stack.scroll, inspector, 10, below, inner, height - below - 8)
        stack:Layout()
    end

    w.selectRow = function(id)
        local object = objects[id]
        if not object or not fields[id] then return false end
        local target = object ~= "behaviour" and object or nil
        for _, part in ipairs(parts) do
            if (part.object or "layout") == object then target = part.key; break end
        end
        Select(target)
        return true
    end
    w.review.selectBackground = function() return Select("background") end
    w.review.selectBorder = function() return Select("border") end
    w.review.selectPart = function(key) return Select(type(key) == "string" and partByKey[key] and key or parts[1] and parts[1].key or nil) end
    w.review.canvas = function() return Select(nil) end
    function w:VisualReviewDetails() return { selected = selected, parts = #parts, rows = #rows } end

    U.OnRefresh(w, refresh)
    w:SetHeight(TOP + height + 4)
    refresh()
    w:HookScript("OnHide", function()
        stage:CloseMenu()
        if not editing then bar:SetPreview(false) end
        if spec.onHide then spec.onHide() end
    end)
end
