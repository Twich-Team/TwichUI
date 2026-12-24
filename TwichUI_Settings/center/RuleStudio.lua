-- Rule Studio: the shared visual rule editor, the counterpart of TwichUI Canvas for behaviour. A condition palette,
-- the rule drawn as ALL / ANY groups leading to its outcome, and (RuleStudioSide.lua) the inspector and test panel.
--
-- It owns interaction and presentation only. A feature adapter owns the rule: the same contract as the shared
-- condition editor (RuleConditions.lua: view, identity, history, step, title, sentence, art, fields, entries, add,
-- setMatch, addGroup, move, canMove, canAdd, duplicate, remove, incomplete, summary ...), plus:
--   outcome = {title(view), detail(view), paint(texture,size), open(), tip}
--   exclude = {get(entry) -> true|false|nil (nil: this condition has no opposite), set(entry,on) -> ok, why}
--   group(path) -> ok, newPath      wraps one condition or group in a new group, as one undo step
--   ungroup(path) -> ok             the group's conditions take its place, as one undo step
--   scenario, preview               see RuleStudioSide.lua
--   words = {root,add,addGroup,empty,emptyConditions,reaches,stops}  (all optional)
--   addGroup(path) -> ok, newPath   for features without group(): an empty group, offered beside "Add condition"
--   sections() -> {{title,from,to,add,scope,empty},...}  a fixed rule shape instead of groups: each run of top-level
--     conditions under its own heading, its own add button (entries(scope) then lists what it takes), no dragging.
--     The "exception" scope is drawn without AND between its conditions. A section with click() does that instead
--     of opening the condition list.
-- Paths are {index,...} from the top level; {} is the top level. An operation the adapter leaves out is not offered.
-- Nothing here reads or writes saved data. docs/design-system/shared-api.md, "Rule Studio".
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local E, V = U.RuleEditor, S.Canvas
local Key, At, Parent = E.Key, E.At, E.Parent

local RS = {}
U.RuleStudio = RS

local MATCH_WORDS = { all = "All of these", any = "Any of these" }
RS.MATCH_WORDS = MATCH_WORDS

-- Widgets by kind, handed out afresh on every draw.
local function Pool()
    local kinds, used, pool = {}, {}, {}
    function pool.Begin() for kind in pairs(used) do used[kind] = 0 end end
    function pool.Take(kind, make)
        local list = kinds[kind]
        if not list then list = {}; kinds[kind] = list end
        local n = (used[kind] or 0) + 1
        used[kind] = n
        if not list[n] then list[n] = make() end
        list[n]:Show()
        return list[n]
    end
    function pool.Finish()
        for kind, list in pairs(kinds) do
            for i = (used[kind] or 0) + 1, #list do list[i]:Hide() end
        end
    end
    function pool.Each(kind, fn) for i = 1, used[kind] or 0 do fn(kinds[kind][i]) end end
    return pool
end
RS.Pool = Pool

-- One editor's shared state: which rule is open, what is selected and where an added condition goes. The pieces built
-- from it (composition, toolbar, palette, side panel) redraw together through changed().
function RS.New(a, changed)
    local studio = { a = a, selected = nil, destination = {}, verdicts = nil, paletteShown = false,
        picks = {}, preset = "first" }
    -- What the test scenario says about the open rule right now; the rule and the side column show the same answer.
    function studio:Trial()
        local view = a.view()
        if not (view and a.scenario) then return nil end
        if self.preset == "now" and a.scenario.now then return a.scenario.now(view) end
        return a.scenario.run(view, self.picks)
    end
    local identity
    function studio:View() return a.view() end
    function studio:Node(path)
        local view = a.view()
        return view and path and E.Node(view, path) or nil
    end
    function studio:Editable() return a.view() ~= nil and (not a.canEdit or a.canEdit() == true) end
    -- Another rule opened: nothing of the last one stays selected.
    function studio:Sync()
        local view = a.view()
        local nextIdentity = view and (a.identity and a.identity() or view.id) or nil
        if nextIdentity ~= identity then
            identity = nextIdentity
            self.selected, self.destination, self.verdicts = nil, {}, nil
            self.picks, self.preset, self.scope = {}, "first", nil
        end
        if self.selected and not self:Node(self.selected) then self.selected = nil end
        local group = #self.destination > 0 and self:Node(self.destination)
        if #self.destination > 0 and not (group and group.group) then self.destination = {} end
    end
    function studio:Changed() if changed then changed() end end
    function studio:Select(path)
        self.selected = path
        if path then
            local node = self:Node(path)
            self.destination = node and node.group and path or Parent(path)
        end
        if self.onSelect then self.onSelect(path) end
        self:Changed()
    end
    function studio:Status(words) if words and a.status then a.status(words) end end
    function studio:GroupName(path)
        if #path == 0 then
            local view = a.view()
            return "Whole rule · " .. (view and view.match == "any" and "ANY" or "ALL")
        end
        local node = self:Node(path)
        return (MATCH_WORDS[node and node.match or "all"]) .. " (group " .. Key(path) .. ")"
    end
    -- The result of a structural change: keep hold of what was changed, or say why not.
    function studio:After(ok, result, fallback)
        if not ok then self:Status(type(result) == "string" and result or "That change was refused."); return false end
        self.selected = type(result) == "table" and result or fallback
        if self.selected and not self:Node(self.selected) then self.selected = nil end
        self.destination = self.selected and Parent(self.selected) or {}
        self:Changed()
        return true
    end
    function studio:Add(entry, path, index)
        if not a.add then return false end
        path = path or self.destination
        local group = #path == 0 and a.view() or self:Node(path)
        if not group then return false end
        local count = #path == 0 and #group.conditions or #group.children
        local ok, at = a.add(path, entry, index)
        if not ok then self:Status(type(at) == "string" and at or "There is no room for that here."); return false end
        self.destination = path
        self.selected = At(path, type(at) == "number" and at or index or count + 1)
        if self.onSelect then
            local node = self:Node(self.selected)
            -- a condition that still needs something opens in the inspector at once
            if node and a.incomplete and a.incomplete(node) then self.onSelect(self.selected) end
        end
        self:Changed()
        return true
    end
    -- Another condition in the same place, as one undo step.
    function studio:Replace(path, entry)
        if not (a.replace and path and self:Editable()) then return false end
        local ok, why = a.replace(path, entry)
        if not ok then self:Status(type(why) == "string" and why or "That condition can't go there."); return false end
        self.selected = path
        local node = self:Node(path)
        if node and a.incomplete and a.incomplete(node) and self.onSelect then self.onSelect(path) end
        self:Changed()
        return true
    end
    function studio:Move(path, group, index) return self:After(a.move(path, group, index)) end
    function studio:CanMove(path, group, index)
        if not a.canMove then return false, "Destination unavailable" end
        return a.canMove(path, group, index)
    end
    function studio:Step(forward)
        if a.step(forward) == false then return end
        self.selected = nil
        self:Changed()
    end
    -- Everything that can be done to one node, for the toolbar and the right-click menu.
    function studio:Actions(path)
        local node = self:Node(path)
        if not node or not self:Editable() then return {} end
        local view = a.view()
        local from, index = Parent(path), path[#path]
        local list = #from == 0 and view.conditions or self:Node(from).children
        local out = {}
        local function Put(id, label, fn, enabled)
            out[#out + 1] = { id = id, label = label, value = #out + 1, action = fn, disabled = enabled == false }
        end
        if a.move then
            Put("up", "Move earlier", function() self:Move(path, from, index - 1) end, index > 1)
            Put("down", "Move later", function() self:Move(path, from, index + 1) end, index < #list)
            if #from > 0 then
                Put("out", "Move out of group", function() self:Move(path, Parent(from), from[#from] + 1) end,
                    self:CanMove(path, Parent(from), from[#from] + 1) == true)
            end
            for _, group in ipairs(view.groups or {}) do
                if Key(group.path) ~= Key(from) and Key(group.path) ~= Key(path) then
                    local target = group.path
                    Put("into", "Move into " .. self:GroupName(target), function() self:Move(path, target, nil) end,
                        self:CanMove(path, target, #group.children + 1) == true)
                end
            end
        end
        if a.group then Put("group", "Group", function() self:After(a.group(path)) end) end
        if a.ungroup and node.group then Put("ungroup", "Ungroup", function() self:After(a.ungroup(path)) end) end
        if a.exclude and not node.group then
            local on = a.exclude.get(node)
            if on ~= nil then
                Put("exclude", on and "Stop excluding this" or "Exclude this (unless)",
                    function() self:After(a.exclude.set(node, not on), nil, path) end)
            end
        end
        if a.duplicate then Put("duplicate", "Duplicate", function() self:After(a.duplicate(path)) end) end
        if a.remove and (not a.canRemove or a.canRemove(node)) then
            Put("remove", node.group and "Remove group" or "Remove condition", function()
                if a.remove(path) then self.selected, self.destination = nil, {}; self:Changed() end
            end)
        end
        return out
    end
    function studio:Run(id)
        for _, action in ipairs(self.selected and self:Actions(self.selected) or {}) do
            if action.id == id and not action.disabled then action.action(); return true end
        end
        return false
    end
    return studio
end

-- The decision over the rule's shape. trial = studio:Trial(); each path node names its place ("2.1") in node.at.
--   states[at]  "success" | "failure" | "unknown"
--   lit[at]     true where it is met and so is every group around it: the path that reaches the outcome
function RS.Lights(trial)
    local states, lit = {}, {}
    for _, node in ipairs(trial and trial.path or {}) do
        local at = node.at
        if at and at ~= "" then
            local parent = at:match("^(.*)%.[^%.]+$")
            states[at] = node.state
            lit[at] = node.state == "success" and (parent == nil or lit[parent] ~= false) or false
        end
    end
    return states, lit
end
local TONE = { success = "success", failure = "error", unknown = "warning" }
RS.TONE = TONE

---------------------------------------------------------------------------
-- Framed icon: the design gallery's antique brass socket, around every Rule Studio row, card and header picture
---------------------------------------------------------------------------
local BRASS = "Gameplay/icon_socket_antique_brass"
function RS.Brass(ctx, frame)
    local rim = C.Art(ctx, frame, BRASS, "OVERLAY")
    local function Layout() C.SquareArt(ctx, rim, frame, BRASS, false) end
    frame:HookScript("OnSizeChanged", Layout); ctx:Bind(frame, Layout)
    return rim
end
function RS.FramedIcon(ctx, parent, size)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(size, size)
    local inset = math.ceil(size * 6 / 64)   -- the socket's rim, as C.Icon measures it
    local back = C.Fill(ctx, f, "windowBackground", 1, "BACKGROUND")
    back:ClearAllPoints(); back:SetPoint("TOPLEFT", 2, -2); back:SetPoint("BOTTOMRIGHT", -2, 2)
    local art = f:CreateTexture(nil, "ARTWORK"); art:SetPoint("CENTER")
    RS.Brass(ctx, f)
    -- A game icon by path or file id, its own square border trimmed away. false: the client has no such picture.
    function f:Game(path)
        if not path or art:SetTexture(path) == false then return false end
        art:SetVertexColor(1, 1, 1, 1); art:SetTexCoord(.08, .92, .08, .92); art:SetSize(size - 2 * inset, size - 2 * inset)
        return true
    end
    -- TwichUI's own art, drawn by paint(texture, size).
    function f:Paint(paint)
        art:SetTexCoord(0, 1, 0, 1); art:SetVertexColor(1, 1, 1, 1)
        paint(art, size - 2 * inset)
    end
    function f:Dim(on) art:SetAlpha(on and .45 or 1) end
    return f
end

-- A faint theme colour. The window's own fill painter is opaque, so washes and hairlines paint themselves.
local function Tint(ctx, f, role, alpha, layer)
    local t = f:CreateTexture(nil, layer or "BACKGROUND")
    t:SetAllPoints()
    ctx:Bind(f, function() local r, g, b = ctx:Color(role); t:SetColorTexture(r, g, b, alpha) end)
    return t
end
RS.Tint = Tint

-- A thin outline around a surface, in a theme colour.
local function Outline(ctx, f, role, alpha)
    local lines = {}
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local line = Tint(ctx, f, role, alpha, "BORDER")
        line:ClearAllPoints(); line:SetPoint(edge[1]); line:SetPoint(edge[2])
        if edge[3] then line:SetHeight(1.2) else line:SetWidth(1.2) end   -- a 1 unit line can fall between pixels
        lines[#lines + 1] = line
    end
    return lines
end
RS.Outline = Outline

local function Chevron(ctx, parent)
    local tip = C.Art(ctx, parent, "Controls/dropdown_chevron", "OVERLAY")
    tip:SetSize(13, 10)
    return tip
end

---------------------------------------------------------------------------
-- The rules list: tall cards, one mark for enabled, everything else on right-click
---------------------------------------------------------------------------
-- a.title, a.items() -> {{id,name,enabled,tone,detail,paint(texture,size),selected,locked,fixed}}, a.select(id,item),
-- a.menu(id) -> choices, a.prepareMenu(id,open), a.create = {label,click}, a.footer = {label,click}, a.empty,
-- a.search = true adds a box that narrows the list by name, a.details = true shows each item's detail under its name,
-- a.move(id,position) lets rules be dragged into another order (a.canMove() may refuse for now),
-- a.toggle(id,on) puts a switch on each card, a.filter = true adds All / Enabled / Disabled and a count
function RS.Library(parent, width, height, a)
    local ctx = E.Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(width, height)
    local heading = U.Text(f, a.title, "heading", 0, 8, width - 4)
    heading:SetTextColor(ctx:Color("accentText"))
    local footerH = a.footer and 38 or 0
    local query, show, top = "", "all", 44
    if a.search then
        local search = U.Place(C.Input(ctx, f, width - 4, "", function(text, _, user)
            if user then query = text:lower(); f:Refresh() end
        end), f, 0, 42, width - 4, 30)
        U.Hint(search, "Search rules")
        top = 80
    end
    local totals
    if a.filter then
        U.Place(C.Dropdown(ctx, f, width - 4, { { value = "all", label = "All rules" }, { value = "on", label = "Enabled" },
            { value = "off", label = "Disabled" } }, "all", function(value) show = value; f:Refresh() end,
            { height = 30 }), f, 0, top - 2, width - 4, 30)
        top = top + 36
        totals = U.Text(f, "", "caption", 2, height - footerH - 16, width - 4)
        footerH = footerH + 20
    end
    local scroll, content = C.Scroll(ctx, f)
    U.Place(scroll, f, 0, top, width, height - top - footerH - 4)
    content:SetWidth(width - 4)
    local listW = width - 8
    local empty = U.Text(content, a.empty or "", "body", 2, 8, listW - 4)
    f.create = U.Button(content, a.create.label, 0, 0, listW, a.create.click, "primary", 40)
    if a.footer then
        f.footerButton = U.Button(f, a.footer.label, 0, height - 32, listW, a.footer.click, "secondary", 30)
    end
    local rows, order = {}, {}
    local CARD, STEP = 56, 62
    if a.move then
        -- priority is the list's own order, so it only changes while every rule is in view
        function f.Movable() return query == "" and show == "all" and #order > 1 and not S.reviewPrivacy and (not a.canMove or a.canMove() == true) end
        f.drag = E.Drag(ctx, f, scroll, content, width - 4, height - top - footerH - 4, {
            targets = function()
                local out = {}
                for i = 1, #order + 1 do out[i] = { index = i, x = 2, y = math.max(0, (i - 1) * STEP - 3) } end
                return out
            end,
            resolve = function(payload, target)
                local index = target.index > payload.source and target.index - 1 or target.index
                return index, ("Priority %d of %d"):format(index, #order)
            end,
            drop = function(payload, index)
                if index ~= payload.source and f.Movable() and order[payload.source] and order[payload.source].id == payload.id then
                    a.move(payload.id, index)
                end
                f:Refresh()
            end,
        })
        function f:ReviewDrag()
            if #order < 2 then return false end
            local ok = self.drag:Review({ id = order[1].id, source = 1, label = order[1].name }, { index = 3, x = 2, y = 2 * STEP - 3 })
            return ok and self.drag:Details().dragging
        end
        function f:ClearDrag() self.drag:Cancel(); return true end
        function f:ReviewDetails()
            local d, ids = self.drag:Details(), {}
            for i, item in ipairs(order) do ids[i] = tostring(item.id) end
            d.order, d.dragSource, d.dragTarget = table.concat(ids, ","), d.source, d.valid and 2 or 0
            return d
        end
    end
    local function Row(i)
        local row = U.QuietCard(content, 0, 0, listW, CARD)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.icon = RS.FramedIcon(ctx, row, 42); row.icon:SetPoint("LEFT", 8, 0)
        row.name = U.Text(row, "", "controlLabel", 60, 0, listW - 92); row.name:SetMaxLines(2)
        row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row, "LEFT", 60, a.details and 9 or 0); row.name:SetJustifyV("MIDDLE")
        if a.details then
            row.name:SetMaxLines(1); row.name:SetWordWrap(false)
            row.detail = U.Text(row, "", "caption", 60, 0, listW - 92); row.detail:SetMaxLines(1); row.detail:SetWordWrap(false)
            row.detail:ClearAllPoints(); row.detail:SetPoint("LEFT", row, "LEFT", 60, -11)
        end
        if a.move then
            row:RegisterForDrag("LeftButton")
            row:SetScript("OnDragStart", function()
                if row.item and not row.item.fixed and f.Movable() then
                    f.drag:Start({ id = row.item.id, source = i, label = row.item.name })
                end
            end)
            row:SetScript("OnDragStop", function() f.drag:Stop() end)
        end
        row.mark = C.StatusIcon(ctx, row, "success", 18); row.mark:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        if a.toggle then
            row.toggle = E.Switch(row, ctx, function(value)
                if row.item and not row.item.locked then a.toggle(row.item.id, value) end
            end, { on = "Enabled", off = "Disabled", text = "Switches this rule on or off." })
            row.toggle:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 4)
            row.toggle:SetSize(E.SWITCH_W, E.SWITCH_H)
        end
        if a.menu then row.menu = C.ContextMenu(ctx, row, 228, function() return row.item and a.menu(row.item.id) or {} end, { maxRows = 8 }) end
        C.Tooltip(ctx, row, { title = function() return row.item and E.Safe(row.item.name) end,
            text = function() return row.item and row.item.detail end, secondary = "Right-click for more." })
        row:SetScript("OnClick", function(_, button)
            local item = row.item
            if not item or item.fixed then return end
            if R.UIFeedback then R.UIFeedback.Play("select") end
            if button == "RightButton" and row.menu and a.prepareMenu then a.prepareMenu(item.id, function() row.menu:OpenMenu() end)
            else a.select(item.id, item) end
        end)
        rows[i] = row
        return row
    end
    function f:Refresh()
        local items, shown = a.items(), {}
        local saved, enabled = 0, 0
        for _, item in ipairs(items) do
            if not item.fixed then saved = saved + 1; if item.enabled then enabled = enabled + 1 end end
            if (query == "" or tostring(item.name):lower():find(query, 1, true))
                and (show == "all" or item.fixed or (show == "on") == (item.enabled == true)) then shown[#shown + 1] = item end
        end
        for i, item in ipairs(shown) do
            local row = rows[i] or Row(i)
            row.item = item
            order[i] = item
            if row.detail then
                row.detail:SetText(E.Safe(item.detail)); row.detail:SetTextColor(ctx:Color(item.tone or "supportText"))
            end
            row.name:SetWidth(listW - 92); row.name:SetText(E.Safe(item.name))
            row.name:SetTextColor(ctx:Color(item.enabled and "bodyText" or "supportText"))
            if item.paint then row.icon:Paint(item.paint) end
            row.icon:Dim(not item.enabled)
            local warn = item.tone == "warning"
            row.mark:SetStatus(warn and "warning" or "success")
            row.mark:SetShown(warn or item.enabled == true)
            if row.toggle then
                -- the switch says on or off; the mark is kept for a rule that needs attention
                row.mark:SetShown(warn)
                row.mark:ClearAllPoints(); row.mark:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -7)
                row.toggle:SetValue(item.enabled == true); row.toggle:SetEnabled(not item.locked)
                row.name:SetWidth(listW - (warn and 92 or 68))
                if row.detail then row.detail:SetWidth(listW - 56 - E.SWITCH_W) end
            elseif row.detail then
                local room = listW - ((warn or item.enabled == true) and 92 or 68)
                row.name:SetWidth(room); row.detail:SetWidth(room)
            end
            row:SetSelected(item.selected == true)
            U.Place(row, content, 0, (i - 1) * STEP, listW, CARD); row:Show()
        end
        for i = #shown + 1, #order do order[i] = nil end
        for i = #shown + 1, #rows do rows[i].item = nil; rows[i]:Hide() end
        local y = #shown * STEP
        empty:SetShown(#shown == 0)
        empty:SetText(#items == 0 and (a.empty or "") or "No rules match your search.")
        if totals then totals:SetText(("%d enabled · %d disabled"):format(enabled, saved - enabled)) end
        if #shown == 0 then y = empty:GetStringHeight() + 20 end
        U.Place(self.create, content, 0, y + 4, listW, 40)
        content:SetHeight(y + 48)
        scroll:RequestLayout()
        return saved, enabled
    end
    return f
end

---------------------------------------------------------------------------
-- The toolbar: what can be done with the selection (shown only while something is selected)
---------------------------------------------------------------------------
local TOOLS = {
    { "group", "layers", "Group selection", "Puts the selected condition in a group of its own." },
    { "exclude", "hide", "Exclude (unless)", "The rule then wants this to be false. Some conditions have no opposite." },
    { "duplicate", "duplicate", "Duplicate" }, { "up", "move_up", "Move earlier" }, { "down", "move_down", "Move later" },
    { "remove", "remove", "Remove" },
}
function RS.Toolbar(studio, parent)
    local ctx = E.Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    local buttons, i = {}, 0
    local needs = { group = "group", exclude = "exclude", duplicate = "duplicate", up = "move", down = "move", remove = "remove" }
    for _, tool in ipairs(TOOLS) do
        local id = tool[1]
        if studio.a[needs[id]] then
        i = i + 1
        local b = V.ToolButton(ctx, f, id, function() studio:Run(id) end, { art = tool[2], label = tool[3] })
        U.Place(b, f, (i - 1) * 38, 0, 34, 34)
        C.Tooltip(ctx, b, { title = tool[3], text = tool[4] })
        buttons[id] = b
        end
    end
    f:SetSize(math.max(1, i * 38 - 4), 34)
    function f:Refresh()
        local enabled = {}
        for _, action in ipairs(studio.selected and studio:Actions(studio.selected) or {}) do
            if not action.disabled then enabled[action.id] = true end
        end
        for id, b in pairs(buttons) do b:SetEnabled(enabled[id] == true) end
        local node = studio:Node(studio.selected)
        if buttons.exclude then buttons.exclude:SetSelected(node ~= nil and not node.group and studio.a.exclude.get(node) == true) end
        self:SetShown(node ~= nil)
    end
    return f
end

-- Undo and redo, as one pair for a workspace's tab row.
function RS.History(studio, parent)
    local ctx = E.Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(76, 34)
    local buttons = {}
    for i, id in ipairs({ "undo", "redo" }) do
        local b = V.ToolButton(ctx, f, id, function() studio:Step(id == "redo") end, {})
        U.Place(b, f, (i - 1) * 40, 0, 36, 34)
        C.Tooltip(ctx, b, { title = id == "undo" and "Undo" or "Redo" })
        buttons[id] = b
    end
    function f:Refresh()
        local _, canUndo, canRedo = studio.a.history()
        buttons.undo:SetEnabled(studio:Editable() and canUndo == true)
        buttons.redo:SetEnabled(studio:Editable() and canRedo == true)
    end
    return f
end

---------------------------------------------------------------------------
-- The composition: the rule from top to bottom, ending in what it does
---------------------------------------------------------------------------
-- Conditions that must all be true each sit in a panel of their own with AND between them. A group is a panel with
-- its ALL / ANY choice on its top edge and a connector to each of its conditions.
local LINE_H, LINE_GAP, BAND = 40, 14, 38

function RS.Composition(studio, parent, width, height)
    local a = studio.a
    local ctx = E.Context(parent)
    local words = a.words or {}
    local frame = C.Frame(ctx, "Frame", parent)
    frame:SetSize(width, height)
    local scroll, content = C.Scroll(ctx, frame)
    U.Place(scroll, frame, 0, 0, width - 12, height)
    local w = width - 12
    content:SetWidth(w)
    local pool = Pool()
    local targets = {}
    local drag
    drag = E.Drag(ctx, frame, scroll, content, w, height, {
        targets = function() return targets end,
        resolve = function(payload, target)
            local index, valid, why = target.index, nil, nil
            if payload.path then
                if Key(Parent(payload.path)) == Key(target.group) and payload.path[#payload.path] < index then index = index - 1 end
                valid, why = studio:CanMove(payload.path, target.group, index)
            else
                valid = true
                if a.canAdd then valid, why = a.canAdd(target.group) end
            end
            if not valid then return nil, why end
            return { group = target.group, index = index }, "Drop in " .. studio:GroupName(target.group)
        end,
        drop = function(payload, result)
            if payload.path then studio:Move(payload.path, result.group, result.index)
            elseif payload.entry then studio:Add(payload.entry, result.group, result.index) end
        end,
    })
    local function Target(path, index, x, y) targets[#targets + 1] = { group = path, index = index, x = x, y = y } end
    local function Menu(anchor)
        return C.ContextMenu(ctx, anchor, 240, function() return anchor.path and studio:Actions(anchor.path) or {} end, { maxRows = 10 })
    end
    local function Level(kind, frameObject, up) frameObject:SetFrameLevel(content:GetFrameLevel() + up); return frameObject end
    local states, lit = {}, {}   -- the test scenario's answers, by place in the rule
    local function Rule(x, y, rw, rh, role)
        local line = pool.Take("line", function()
            local f = C.Frame(ctx, "Frame", content); f:EnableMouse(false); f.art = Tint(ctx, f, "frameAccent", 1)
            ctx:Bind(f, function() local r, g, b = ctx:Color(f.role or "frameAccent"); f.art:SetColorTexture(r, g, b, 1) end)
            return f
        end)
        line.role = role
        local r, g, b = ctx:Color(role or "frameAccent"); line.art:SetColorTexture(r, g, b, 1)
        -- a lit path is heavier as well as colored
        if role then if rw == 1 then rw = 3; x = x - 1 end; if rh == 1 then rh = 3; y = y - 1 end end
        Level("line", line, role and 7 or 6); U.Place(line, content, x, y, rw, rh)
    end
    -- the answer's mark, so it never rests on color alone
    local function Mark(x, y, size, state, up)
        local mark = pool.Take("mark", function()
            local f = C.Frame(ctx, "Frame", content); f:EnableMouse(false)
            f.icon = C.StatusIcon(ctx, f, "unknown", size); f.icon:SetPoint("CENTER")
            return f
        end)
        mark.icon:SetStatus(state)
        Level("mark", mark, up or 11); U.Place(mark, content, x, y, size, size)
    end
    local function Ring(box, state)
        if not box.ring then box.ring = S.Surface(box, "rim", "OVERLAY", 2) end
        box.ring:SetShown(state ~= nil)
        if state then local r, g, b = ctx:Color(TONE[state]); box.ring:Color(r, g, b, 1) end
    end
    local function MatchPicker(path, match, x, y)
        local picker = pool.Take("match", function()
            local d
            d = C.Dropdown(ctx, content, 156, {
                { value = "all", label = MATCH_WORDS.all }, { value = "any", label = MATCH_WORDS.any },
            }, "all", function(value)
                if d.path and not a.setMatch(d.path, value) then frame:Refresh() else studio:Changed() end
            end, { height = 34 })
            C.Tooltip(ctx, d, { title = "How these combine", text = "All of these: every one must be true. Any of these: one is enough." })
            return d
        end)
        picker.path = path
        picker:SetValue(match)
        picker:SetEnabled(studio:Editable() and a.setMatch ~= nil)
        Level("match", picker, 12)
        U.Place(picker, content, x, y, 156, 34)
    end

    -- One condition: a single line in a dropdown-shaped control, its framed icon, and a plain X outside it.
    local function Line(entry, x, y, lw)
        local row = pool.Take("row", function()
            local p = C.Frame(ctx, "Button", content)
            p.skin = C.Slice(ctx, p, "Controls/text_field", LINE_H)
            p.state = C.RowState(ctx, p, {})
            p:RegisterForClicks("LeftButtonUp", "RightButtonUp"); p:RegisterForDrag("LeftButton")
            p.menu = Menu(p)
            -- the row is a dropdown: the searchable list of conditions, to put another one in this place
            p.swap = a.replace and C.ContextMenu(ctx, p, 320, function()
                local out = {}
                for _, choice in ipairs(a.entries and a.entries() or {}) do
                    out[#out + 1] = { label = a.entryTitle and a.entryTitle(choice) or choice.name, value = #out + 1,
                        icon = a.entryIcon and a.entryIcon(choice) or nil,
                        action = function() studio:Replace(p.path, choice) end }
                end
                return out
            end, { searchable = true, maxRows = 10, maxEntries = 128, placeholder = "Search conditions…" })
            p:SetScript("OnClick", function(_, button)
                if not p.path then return end
                if R.UIFeedback then R.UIFeedback.Play("select") end
                studio:Select(p.path)
                if button == "RightButton" then p.menu:OpenMenu()
                elseif p.swap and studio:Editable() then p.swap:OpenMenu() end
            end)
            p:SetScript("OnDragStart", function()
                if p.path and a.move and studio:Editable() then drag:Start({ path = p.path, label = p.words:GetText() }) end
            end)
            p:SetScript("OnDragStop", function() drag:Stop() end)
            p.icon = RS.FramedIcon(ctx, p, 32); p.icon:SetPoint("LEFT", 8, 0)
            p.words = U.Text(p, "", "controlLabel", 0, 0, 100); p.words:SetMaxLines(1); p.words:SetWordWrap(false)
            p.words:ClearAllPoints(); p.words:SetPoint("LEFT", p, "LEFT", 52, 0)
            p.badge = U.Text(p, "", "caption", 0, 0, 56); p.badge:SetJustifyH("RIGHT")
            p.badge:ClearAllPoints(); p.badge:SetPoint("RIGHT", p, "RIGHT", -34, 0)
            p.chevron = Chevron(ctx, p); p.chevron:SetPoint("RIGHT", p, "RIGHT", -13, 0)
            p.chevron:SetShown(p.swap ~= nil)   -- an arrow only where the row opens a list
            C.Tooltip(ctx, p, { title = function() return p.words:GetText() end, text = function() return p.tip end,
                secondary = "Click to change it. Drag to move it. Right-click for more.",
                canOpen = function() return not drag:Active() end })
            return p
        end)
        local x2 = x + lw
        row.path = entry.path
        Level("row", row, 8)
        U.Place(row, content, x, y, lw, LINE_H)
        if a.icon then a.icon(row.icon, entry) else row.icon:Paint(function(texture, size) a.art(texture, entry, size) end) end
        local chosen = studio.selected ~= nil and Key(studio.selected) == Key(entry.path)
        row.state:SetSelected(chosen)
        local excluded = a.exclude and a.exclude.get(entry) == true
        local parentNode = #entry.path > 1 and studio:Node(Parent(entry.path))
        local parentMatch = parentNode and parentNode.match or a.view().match
        row.badge:SetText(excluded and (parentMatch == "all" and "UNLESS" or "NOT") or "")
        row.badge:SetTextColor(ctx:Color("warning"))
        row.words:SetWidth(lw - 52 - 36 - (excluded and 58 or 0))
        row.words:SetText(a.short and a.short(entry) or a.sentence(entry))
        row.words:SetTextColor(ctx:Color(entry.why and "warning" or "bodyText"))
        row.tip = entry.why or a.sentence(entry)
        local at = table.concat(entry.path, ".")
        local state = states[at]
        Ring(row, state)
        row.badge:ClearAllPoints(); row.badge:SetPoint("RIGHT", row, "RIGHT", state and -56 or -34, 0)
        row.words:SetWidth(lw - 52 - 36 - (excluded and 58 or 0) - (state and 22 or 0))
        if state then Mark(x + lw - 52, y + math.floor((LINE_H - 16) / 2), 16, state) end
        local cross = pool.Take("cross", function()
            local b = C.Frame(ctx, "Button", content); b:SetSize(30, 30)
            b.glyph = C.Art(ctx, b, "Controls/status_failure", "OVERLAY"); b.glyph:SetPoint("CENTER"); b.glyph:SetSize(13, 13)
            local function Tint(role) b.glyph:SetVertexColor(ctx:Color(role)) end
            b:SetScript("OnEnter", function() Tint("error") end); b:SetScript("OnLeave", function() Tint("supportText") end)
            b:HookScript("OnShow", function() Tint("supportText") end); Tint("supportText")
            b:SetScript("OnClick", function()
                if b.path and a.remove(b.path) then studio.selected, studio.destination = nil, {}; studio:Changed() end
            end)
            C.Tooltip(ctx, b, { title = "Remove condition" })
            return b
        end)
        cross.path = entry.path
        Level("cross", cross, 8)
        U.Place(cross, content, x2 + 10, y + 5, 30, 30)
        cross:SetShown(a.remove ~= nil and (not a.canRemove or a.canRemove(entry)))
        cross:SetEnabled(studio:Editable())
    end

    local function Surface(y, h, x, pw, depth, path, state)
        local box = pool.Take("box", function()
            local p = C.Frame(ctx, "Frame", content)
            p.face = S.Surface(p, "raised", "BACKGROUND", -4)   -- rounded, and lifted off the page
            p.state = C.RowState(ctx, p, {})
            p:EnableMouse(true)
            p.menu = Menu(p)
            p:SetScript("OnMouseUp", function(_, button)
                if not p.path then return end
                studio:Select(p.path)
                if button == "RightButton" then p.menu:OpenMenu() end
            end)
            p:RegisterForDrag("LeftButton")
            p:SetScript("OnDragStart", function()
                if p.path and a.move and studio:Editable() then drag:Start({ path = p.path, label = studio:GroupName(p.path) }) end
            end)
            p:SetScript("OnDragStop", function() drag:Stop() end)
            return p
        end)
        box.path = path
        Level("box", box, depth)
        U.Place(box, content, x, y, pw, h)
        local chosen = path and studio.selected ~= nil and Key(studio.selected) == Key(path)
        box.state:SetSelected(chosen == true)
        Ring(box, state)
    end

    local Group
    local canGroup = a.addGroup and not a.group
    local function AddGroup(path)
        if not studio:Editable() then return end
        local ok, at = a.addGroup(path)
        -- the next condition from the list goes into the new group
        if studio:After(ok, at) then studio.destination = at; studio:Changed() end
    end
    -- The members of one group: each connected to the group's choice on its top edge.
    -- A rounded corner of the bracket: down into the row (top), or out of it (bottom). y is the row's middle.
    local ELBOW, STEPS = 9, 5
    local function Elbow(x, y, top, role)
        local elbow = pool.Take("elbow", function()
            local f = C.Frame(ctx, "Frame", content); f:EnableMouse(false); f:SetSize(ELBOW, ELBOW)
            f.parts = {}
            for n = 1, STEPS do f.parts[n] = f:CreateLine(nil, "ARTWORK"); f.parts[n]:SetThickness(1.2) end
            ctx:Bind(f, function()
                local r, g, b = ctx:Color(f.role or "frameAccent")
                for _, part in ipairs(f.parts) do part:SetColorTexture(r, g, b, 1) end
            end)
            return f
        end)
        elbow.role = role
        local r, g, b = ctx:Color(role or "frameAccent")
        for _, part in ipairs(elbow.parts) do part:SetColorTexture(r, g, b, 1); part:SetThickness(role and 3 or 1.2) end
        Level("elbow", elbow, role and 7 or 6)
        U.Place(elbow, content, x, top and y or y - ELBOW, ELBOW, ELBOW)
        for n, part in ipairs(elbow.parts) do
            local function At(k)
                local turn = k / STEPS * math.pi / 2
                local across, along = ELBOW - ELBOW * math.cos(turn), ELBOW * math.sin(turn)
                return across, -(top and ELBOW - along or along)
            end
            part:SetStartPoint("TOPLEFT", elbow, At(n - 1)); part:SetEndPoint("TOPLEFT", elbow, At(n))
        end
    end

    local function Members(list, path, x, y, pw, depth)
        local stem, first, last = x + 30, nil, y
        local open = #path == 0 or lit[table.concat(path, ".")] == true
        local litFirst, litLast
        for i, entry in ipairs(list) do
            if i > 1 then y = y + LINE_GAP end
            Target(path, i, x + 54, y - 6)
            local mid
            if entry.group then
                mid = y + 17
                y = Group(entry, x + 46, y + 17, pw - 56, depth + 1)
            else
                mid = y + LINE_H / 2
                Line(entry, x + 54, y, pw - 54 - 52)
                y = y + LINE_H
            end
            first, last = first or mid, mid
            local role = open and lit[table.concat(entry.path, ".")] and "success" or nil
            if role then litFirst, litLast = litFirst or mid, mid end
            local tip = entry.group and x + 46 or x + 54
            local corner = #list > 1 and (i == 1 or i == #list)
            if corner then Elbow(stem, mid, i == 1, role) end
            local from = corner and stem + ELBOW or stem
            Rule(from, mid, tip - from - 5, 1, role)
            local head = pool.Take("tip", function()
                local f = C.Frame(ctx, "Frame", content); f:SetSize(9, 9)
                local art = Chevron(ctx, f); art:SetAllPoints(); art:SetRotation(math.rad(90))
                return f
            end)
            Level("tip", head, 8); U.Place(head, content, tip - 9, mid - 4, 9, 9)
            head.art = head.art or head:GetRegions()
            if role then head.art:SetVertexColor(ctx:Color(role)) else head.art:SetVertexColor(1, 1, 1) end
        end
        Target(path, #list + 1, x + 54, y + 6)
        if #list > 1 then
            Rule(stem, first + ELBOW, 1, last - first - 2 * ELBOW + 1)
            if litFirst and litLast > litFirst then
                Rule(stem, math.max(litFirst, first + ELBOW), 1, math.min(litLast, last - ELBOW) - math.max(litFirst, first + ELBOW) + 1, "success")
            end
        end
        return y
    end
    -- A group (the whole rule when entry is nil and it needs any one of its conditions). y is its top edge.
    Group = function(entry, x, y, pw, depth)
        local path = entry and entry.path or {}
        local list = entry and entry.children or a.view().conditions
        local match = entry and entry.match or a.view().match
        local inner = Members(list, path, x, y + BAND - 4, pw, depth)
        local chosenInside = studio.selected ~= nil and (Key(studio.selected) == Key(path)
            or Key(Parent(studio.selected)) == Key(path))
        if #list == 0 or entry and chosenInside then
            local add = pool.Take("groupadd", function()
                local b
                b = U.Button(content, "+ Add here", 0, 0, 110, function()
                    if not b.path then return end
                    studio.destination = b.path
                    if studio.openPalette then studio.openPalette() end
                    studio:Changed()
                end, "secondary", 28)
                return b
            end)
            add.path = path
            add:SetEnabled(studio:Editable())
            Level("groupadd", add, 9)
            inner = inner + (#list > 0 and 10 or 0)
            U.Place(add, content, x + 54, inner, 110, 28)
            if canGroup then
                local more = pool.Take("groupgroup", function()
                    local b
                    b = U.Button(content, "+ Add group", 0, 0, 110, function() if b.path then AddGroup(b.path) end end, "secondary", 28)
                    return b
                end)
                more.path = path
                more:SetEnabled(studio:Editable())
                Level("groupgroup", more, 9)
                U.Place(more, content, x + 172, inner, 110, 28)
            end
            inner = inner + 28
        end
        local state = entry and states[table.concat(path, ".")] or nil
        Surface(y, inner - y + 16, x, pw, depth, entry and path or nil, state)
        MatchPicker(path, match, x + 14, y - 17)
        if state then Mark(x + 14 + 156 + 8, y - 9, 18, state, 14) end
        return inner + 16
    end

    -- The pill between two panels of the whole rule; clicking it switches AND and OR.
    local function Join(match, y, flow)
        local join = pool.Take("join", function()
            local f = C.Frame(ctx, "Frame", content); f:SetHeight(28)
            f.pill = U.Button(f, "AND", 0, 0, 72, function()
                if a.setMatch and studio:Editable() and a.setMatch({}, f.match == "any" and "all" or "any") then studio:Changed() end
            end, "secondary", 28)
            f.left = Tint(ctx, f, "separator", 1); f.right = Tint(ctx, f, "separator", 1)
            C.Tooltip(ctx, f.pill, { title = "How the rule combines", text = "AND: every part must be true. OR: one is enough. Click to switch." })
            return f
        end)
        join.match = match
        Level("join", join, 6)
        U.Place(join, content, 0, y, w, 28)
        local mid = math.floor(w / 2)
        join.pill:SetLabel(match == "any" and "OR" or "AND")
        U.Place(join.pill, join, mid - 36, 0, 72, 28)
        local reach = math.floor(w * .22)
        join.left:ClearAllPoints(); join.left:SetPoint("LEFT", join, "LEFT", mid - 44 - reach, 0); join.left:SetSize(reach, 1)
        join.right:ClearAllPoints(); join.right:SetPoint("LEFT", join, "LEFT", mid + 44, 0); join.right:SetSize(reach, 1)
        local r, g, b = ctx:Color(flow and TONE[flow] or "separator")
        for _, side in ipairs({ join.left, join.right }) do
            side:SetColorTexture(r, g, b, 1); side:SetHeight(flow and 3 or 1)
        end
    end

    local function Arrow(y, result)
        local role = result and TONE[result]
        Rule(math.floor(w / 2), y, 1, 30, role)
        local head = pool.Take("arrow", function()
            local f = C.Frame(ctx, "Frame", content); f:SetSize(11, 9)
            Chevron(ctx, f):SetAllPoints()
            return f
        end)
        Level("arrow", head, 8); U.Place(head, content, math.floor(w / 2) - 5, y + 26, 11, 9)
        head.art = head.art or head:GetRegions()
        if role then head.art:SetVertexColor(ctx:Color(role)) else head.art:SetVertexColor(1, 1, 1) end
        -- say where it ends, beside the line
        if result then
            Mark(math.floor(w / 2) + 12, y + 7, 18, result)
            local said = pool.Take("said", function() return U.Text(content, "", "controlLabel", 0, 0, 200) end)
            said:SetText(result == "success" and (words.reaches or "Reaches the reminder")
                or result == "failure" and (words.stops or "Stops here") or "Not known yet")
            said:SetTextColor(ctx:Color(role))
            U.Place(said, content, math.floor(w / 2) + 36, y + 9, 200)
        end
    end

    local function Outcome(view, y)
        local card = pool.Take("outcome", function()
            local p = U.QuietCard(content, 0, 0, 100, 60, function() if a.outcome.open then a.outcome.open() end end)
            p.icon = RS.FramedIcon(ctx, p, 40); p.icon:SetPoint("CENTER", p, "LEFT", 38, 0)
            p.title = U.Text(p, "", "heading", 74, 0, 200); p.title:SetMaxLines(1); p.title:SetWordWrap(false)
            p.title:ClearAllPoints(); p.title:SetPoint("LEFT", p, "LEFT", 74, 0)
            p.chevron = Chevron(ctx, p); p.chevron:SetPoint("RIGHT", p, "RIGHT", -20, 0)
            p.chevron:SetShown(a.outcome.open ~= nil)   -- no arrow where there is nothing to open
            C.Tooltip(ctx, p, { title = function() return a.outcome.detail(a.view()) end, text = a.outcome.tip })
            return p
        end)
        local cw = math.min(w - 60, 460)
        Level("outcome", card, 8)
        U.Place(card, content, math.floor((w - cw) / 2), y, cw, 60)
        card.title:SetWidth(cw - 120); card.title:SetText(a.outcome.title(view))
        card.icon:Paint(a.outcome.paint)
        return y + 60, card
    end

    function frame:Refresh()
        studio:Sync()
        local view = a.view()
        pool.Begin(); targets = {}
        local y = 2
        if not view then
            local t = pool.Take("empty", function() return U.Text(content, "", "body", 0, 8, w) end)
            t:SetText(words.empty or "Choose a rule to edit its conditions.")
            y = 40
        else
            local title = pool.Take("title", function()
                local t = U.Text(content, "", "heading", 0, 0, w); t:SetTextColor(ctx:Color("accentText")); return t
            end)
            title:SetText(words.root or "When"); U.Place(title, content, 2, 4, w)
            local trial = studio:Trial()
            states, lit = RS.Lights(trial)
            local result = trial and trial.result or nil
            y = 50
            local x, pw = 22, w - 30
            local list = view.conditions
            if a.sections then
                -- A fixed shape: each run of conditions under its own heading, with its own way to add to it.
                for _, section in ipairs(a.sections()) do
                    local head = pool.Take("section", function() return U.Text(content, "", "controlLabel", 0, 0, w) end)
                    head:SetText(section.title); head:SetTextColor(ctx:Color("supportText")); U.Place(head, content, x, y, pw)
                    y = y + 24
                    if section.to < section.from then
                        local none = pool.Take("none", function() return U.Text(content, "", "caption", 0, 0, w) end)
                        none:SetText(section.empty or ""); U.Place(none, content, x + 4, y, pw - 8)
                        y = y + none:GetStringHeight() + 8
                    end
                    local failed = false
                    for i = section.from, section.to do
                        local entry = list[i]
                        if i > section.from then
                            if section.scope == "exception" then y = y + LINE_GAP
                            else Join("all", y + 10, trial and (failed and "failure" or "success") or nil); y = y + 48 end
                        end
                        failed = failed or states[table.concat(entry.path, ".")] == "failure"
                        Surface(y, LINE_H + 24, x, pw, 1, nil, nil)
                        Line(entry, x + 54, y + 12, pw - 54 - 52)
                        y = y + LINE_H + 24
                    end
                    if section.add then
                        local add = pool.Take("sectionadd", function()
                            local b
                            b = U.Button(content, "", 0, 0, 190, function()
                                if b.run then b.run(); return end
                                studio.scope = b.scope
                                if studio.openPalette then studio.openPalette() end
                                studio:Changed()
                            end, "secondary", 30)
                            return b
                        end)
                        add.scope, add.run = section.scope, section.click; add:SetLabel("+  " .. section.add)
                        add:SetEnabled(studio:Editable())
                        Level("sectionadd", add, 8)
                        U.Place(add, content, math.floor(w / 2) - 95, y + 8, 190, 30)
                        y = y + 38
                    end
                    y = y + 16
                end
            elseif #list == 0 then
                local t = pool.Take("empty", function() return U.Text(content, "", "body", 0, 8, w) end)
                t:SetText(words.emptyConditions or "No conditions yet. Choose Add condition to say when this should show.")
                U.Place(t, content, x, y, pw); Target({}, 1, x, y)
                y = y + t:GetStringHeight() + 16
            else
                -- the whole rule keeps the same panels either way; the pill between them reads AND or OR
                local any, met, failed = view.match == "any", false, false
                for i, entry in ipairs(list) do
                    if i > 1 then
                        local flow = trial and (any and (met and "success") or not any and (failed and "failure" or "success")) or nil
                        Join(view.match, y + 10, flow or nil); y = y + 48
                    end
                    local state = states[table.concat(entry.path, ".")]
                    met, failed = met or state == "success", failed or state ~= "success"
                    Target({}, i, x, y - 4)
                    if entry.group then y = Group(entry, x, y + 17, pw, 1)
                    else
                        Surface(y, LINE_H + 24, x, pw, 1, nil, nil)
                        Line(entry, x + 54, y + 12, pw - 54 - 52)
                        y = y + LINE_H + 24
                    end
                end
                Target({}, #list + 1, x, y + 4)
            end
            if a.entries and not a.sections then
                local add = pool.Take("add", function()
                    return U.Button(content, "+  " .. (words.add or "Add condition"), 0, 0, 180, function()
                        studio.destination = {}
                        if studio.openPalette then studio.openPalette() end
                        studio:Changed()
                    end, "primary", 36)
                end)
                add:SetEnabled(studio:Editable())
                Level("add", add, 8)
                y = y + 16
                local left = math.floor(w / 2) - 90
                if canGroup then
                    left = math.floor(w / 2) - 163
                    local more = pool.Take("addgroup", function()
                        return U.Button(content, "+  " .. (words.addGroup or "Add group"), 0, 0, 138, function() AddGroup({}) end, "secondary", 36)
                    end)
                    more:SetEnabled(studio:Editable())
                    Level("addgroup", more, 8)
                    U.Place(more, content, left + 188, y, 138, 36)
                end
                U.Place(add, content, left, y, 180, 36)
                y = y + 36
            end
            if a.outcome then
                Arrow(y, result)
                local bottom, card = Outcome(view, y + 40)
                card.visualState:SetSelected(result == nil or result == "success")
                card:SetAlpha((result == nil or result == "success") and 1 or .55)
                y = bottom
            end
            if a.summary then
                local t = pool.Take("summary", function()
                    local t = U.Text(content, "", "caption", 0, 0, w - 60); t:SetJustifyH("CENTER"); return t
                end)
                t:SetWidth(w - 60); t:SetText(a.summary(view))
                U.Place(t, content, 30, y + 14, w - 60)
                y = y + 14 + t:GetStringHeight()
            end
        end
        pool.Finish()
        content:SetHeight(math.max(1, y + 8))
        scroll:RefreshLayout()
    end

    -- A drag started elsewhere (the palette) ends here.
    function frame:StartEntry(entry, label) drag:Start({ entry = entry, label = label }, true) end
    function frame:StopDrag() drag:Stop() end
    function frame:ClearDrag() drag:Cancel(); return true end
    function frame:Dragging() return drag:Active() end
    function frame:DragDetails() return drag:Details() end
    function frame:ReviewDrag()
        local view = a.view()
        local leaf = view and view.leaves[1]
        if not leaf or not a.move then return false end
        local chosen
        for _, target in ipairs(targets) do
            if #target.group > 0 and studio:CanMove(leaf.path, target.group, target.index) then chosen = target; break end
        end
        chosen = chosen or targets[math.min(3, #targets)]
        return drag:Review({ path = leaf.path, label = a.title(leaf), source = 1 }, chosen)
    end
    return frame
end

---------------------------------------------------------------------------
-- The condition palette: search, pick a category, click to add or drag to a place
---------------------------------------------------------------------------
function RS.Palette(studio, parent, width, height, composition)
    local a = studio.a
    local ctx = E.Context(parent)
    local words = a.words or {}
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(width, height)
    local query, category = "", "all"
    local search = U.Place(C.Input(ctx, f, width - 12, "", function(text, _, user)
        if user then query = text:lower(); f:Refresh() end
    end), f, 4, 0, width - 12, 30)
    U.Hint(search, "Search conditions")
    local y = 38
    if a.categories then
        local options = { { value = "all", label = "Every kind" } }
        for _, name in ipairs(a.categories) do options[#options + 1] = { value = name, label = name } end
        U.Place(C.Dropdown(ctx, f, width - 12, options, "all", function(value) category = value; f:Refresh() end,
            { height = 30, maxRows = 9 }), f, 4, y, width - 12, 30)
        y = y + 40
    end
    local into = U.Text(f, "", "caption", 4, y, width - 12); into:SetMaxLines(1); into:SetWordWrap(false)
    y = y + 22
    local scroll, content = C.Scroll(ctx, f)
    local listW = width - 18
    U.Place(scroll, f, 0, y, listW, height - y)
    content:SetWidth(listW)
    local rows = {}
    local empty = U.Text(content, "No conditions match.", "body", 6, 8, listW - 12)
    local function Row(i)
        local row = U.QuietCard(content, 0, 0, listW, 46, function(self)
            if self.entry and studio:Editable() then studio:Add(self.entry) end
        end)
        row.icon = RS.FramedIcon(ctx, row, 30); row.icon:SetPoint("LEFT", 6, 0)
        row.title = U.Text(row, "", "controlLabel", 42, 7, listW - 48); row.title:SetMaxLines(1); row.title:SetWordWrap(false)
        row.brief = U.Text(row, "", "caption", 42, 26, listW - 48); row.brief:SetMaxLines(1); row.brief:SetWordWrap(false)
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function(self)
            if self.entry and a.move and studio:Editable() then composition:StartEntry(self.entry, a.entryTitle(self.entry)) end
        end)
        row:SetScript("OnDragStop", function() composition:StopDrag() end)
        C.Tooltip(ctx, row, { title = function() return row.entry and a.entryTitle(row.entry) end,
            text = function() return row.entry and (a.entryBlurb and a.entryBlurb(row.entry) or row.entry.blurb) end,
            secondary = function() return row.entry and (row.entry.note or "Click to add, or drag to a place in the rule.") end,
            canOpen = function() return not composition:Dragging() end })
        rows[i] = row
        return row
    end
    function f:Refresh()
        local where = studio:GroupName(studio.destination)
        if a.sections then
            where = "the rule"
            for _, section in ipairs(a.sections()) do if section.scope == studio.scope then where = section.title end end
        end
        into:SetText("Adds to: " .. where)
        into:SetTextColor(ctx:Color("supportText"))
        local n = 0
        for _, entry in ipairs(a.entries and a.entries(studio.scope) or {}) do
            if (category == "all" or entry.category == category) and (query == "" or a.entryMatches(entry, query)) then
                n = n + 1
                local row = rows[n] or Row(n)
                row.entry = entry
                if not row.icon:Game(a.entryIcon and a.entryIcon(entry)) then
                    row.icon:Paint(function(texture, size) a.entryArt(texture, entry, size) end)
                end
                row.title:SetText(a.entryTitle(entry))
                row.brief:SetText(entry.note and "Unavailable on this client" or a.entryBrief and a.entryBrief(entry) or entry.category or "")
                row.brief:SetTextColor(ctx:Color(entry.note and "warning" or "supportText"))
                row:SetEnabled(studio:Editable())
                U.Place(row, content, 0, (n - 1) * 50, listW, 46); row:Show()
            end
        end
        for i = n + 1, #rows do rows[i].entry = nil; rows[i]:Hide() end
        empty:SetText(words.noEntries or "No conditions match.")
        empty:SetShown(n == 0)
        content:SetHeight(math.max(40, n * 50))
        scroll:RequestLayout()
    end
    return f
end
