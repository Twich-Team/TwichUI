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
-- Paths are {index,...} from the top level; {} is the top level. An operation the adapter leaves out is not offered.
-- Nothing here reads or writes saved data. docs/design-system/shared-api.md, "Rule Studio".
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local E, V = U.RuleEditor, S.Canvas
local Key, At, Parent = E.Key, E.At, E.Parent

local RS = {}
U.RuleStudio = RS

local ROW_H, ROW_GAP, JOIN_H, INDENT = 46, 6, 22, 16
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
    local studio = { a = a, selected = nil, destination = {}, verdicts = nil, paletteShown = false }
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

---------------------------------------------------------------------------
-- The toolbar: history, then what can be done with the selection
---------------------------------------------------------------------------
local TOOLS = {
    { "undo", "undo", "Undo" }, { "redo", "redo", "Redo" }, false,
    { "addGroup", "add_row", "Add a group", "An ALL or ANY group inside the selected group." },
    { "group", "layers", "Group selection", "Puts the selected condition in a group of its own." },
    { "exclude", "hide", "Exclude (unless)", "The rule then wants this to be false. Some conditions have no opposite." },
    { "duplicate", "duplicate", "Duplicate" }, { "up", "move_up", "Move earlier" }, { "down", "move_down", "Move later" },
    { "remove", "remove", "Remove" },
}
function RS.Toolbar(studio, parent)
    local ctx = E.Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    local buttons, x = {}, 0
    for _, tool in ipairs(TOOLS) do
        if not tool then
            x = x + 8
        else
            local id = tool[1]
            local b = V.ToolButton(ctx, f, id, function()
                if id == "undo" or id == "redo" then studio:Step(id == "redo")
                elseif id == "addGroup" then
                    local ok, path = studio.a.addGroup(studio.destination)
                    studio:After(ok, path)
                else studio:Run(id) end
            end, { art = tool[2], label = tool[3] })
            U.Place(b, f, x, 0, 30, 30)
            C.Tooltip(ctx, b, { title = tool[3], text = tool[4] })
            buttons[id] = b
            x = x + 32
        end
    end
    f:SetSize(x - 2, 30)
    function f:Refresh()
        local _, canUndo, canRedo = studio.a.history()
        local editable = studio:Editable()
        buttons.undo:SetEnabled(editable and canUndo == true)
        buttons.redo:SetEnabled(editable and canRedo == true)
        buttons.addGroup:SetShown(studio.a.addGroup ~= nil)
        buttons.addGroup:SetEnabled(editable)
        local enabled = {}
        for _, action in ipairs(studio.selected and studio:Actions(studio.selected) or {}) do
            if not action.disabled then enabled[action.id] = true end
        end
        for _, id in ipairs({ "group", "exclude", "duplicate", "up", "down", "remove" }) do
            buttons[id]:SetEnabled(enabled[id] == true)
        end
        local node = studio:Node(studio.selected)
        buttons.exclude:SetSelected(node ~= nil and not node.group and studio.a.exclude ~= nil and studio.a.exclude.get(node) == true)
    end
    return f
end

---------------------------------------------------------------------------
-- The composition: the rule from top to bottom, ending in what it does
---------------------------------------------------------------------------
function RS.Composition(studio, parent, width, height)
    local a = studio.a
    local ctx = E.Context(parent)
    local words = a.words or {}
    local frame = C.Frame(ctx, "Frame", parent)
    frame:SetSize(width, height)
    local scroll, content = C.Scroll(ctx, frame)
    U.Place(scroll, frame, 0, 0, width - 14, height)
    local w = width - 14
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
    local function Paint(text, role) text:SetTextColor(ctx:Color(role)) end

    local function Label(text, role, x, y, rw)
        local t = pool.Take("label:" .. role, function() return U.Text(content, "", role, 0, 0, rw) end)
        t:SetText(text); U.Place(t, content, x, y, rw)
        return t
    end
    local function MatchPicker(path, match, x, y)
        local picker = pool.Take("match", function()
            local d
            d = C.Dropdown(ctx, content, 150, {
                { value = "all", label = MATCH_WORDS.all }, { value = "any", label = MATCH_WORDS.any },
            }, "all", function(value)
                if d.path and not a.setMatch(d.path, value) then frame:Refresh() else studio:Changed() end
            end, { height = 28 })
            C.Tooltip(ctx, d, { title = "How these combine", text = "All of these: every one must be true. Any of these: one is enough." })
            return d
        end)
        picker.path = path
        picker:SetValue(match)
        picker:SetEnabled(studio:Editable() and a.setMatch ~= nil)
        picker:SetFrameLevel(content:GetFrameLevel() + 8)
        U.Place(picker, content, x, y, 150, 28)
        return picker
    end
    local function Menu(anchor)
        return C.ContextMenu(ctx, anchor, 240, function() return anchor.path and studio:Actions(anchor.path) or {} end, { maxRows = 10 })
    end

    local function Row(entry, x, y)
        local row = pool.Take("row", function()
            local p = U.QuietCard(content, 0, 0, w, ROW_H)
            p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            p.menu = Menu(p)
            p:SetScript("OnClick", function(_, button)
                if not p.path then return end
                if R.UIFeedback then R.UIFeedback.Play("select") end
                studio:Select(p.path)
                if button == "RightButton" then p.menu:OpenMenu() end
            end)
            p.grip = C.DragHandle(ctx, p, 24); p.grip:SetPoint("LEFT", 4, 0); p.grip:RegisterForDrag("LeftButton")
            p.grip:SetScript("OnDragStart", function()
                if p.path and studio:Editable() then drag:Start({ path = p.path, label = p.words:GetText() }) end
            end)
            p.grip:SetScript("OnDragStop", function() drag:Stop() end)
            C.Tooltip(ctx, p.grip, { title = "Move", text = "Drag to an insertion line, or right-click for every move." })
            p.icon = p:CreateTexture(nil, "ARTWORK"); p.icon:SetPoint("CENTER", p, "LEFT", 46, 0)
            p.words = U.Text(p, "", "controlLabel", 66, 7, 100); p.words:SetMaxLines(1); p.words:SetWordWrap(false)
            p.sub = U.Text(p, "", "caption", 66, 26, 100); p.sub:SetMaxLines(1); p.sub:SetWordWrap(false)
            p.badge = U.Text(p, "", "caption", 0, 0, 52); p.badge:SetJustifyH("RIGHT")
            p.verdict = E.Verdict(p, ctx, 18)
            p.remove = V.ToolButton(ctx, p, "remove", function()
                if p.path and a.remove(p.path) then studio.selected, studio.destination = nil, {}; studio:Changed() end
            end)
            p.remove:SetQuiet()
            C.Tooltip(ctx, p.remove, { title = "Remove condition" })
            C.Tooltip(ctx, p, { title = function() return p.words:GetText() end, text = function() return p.tip end,
                canOpen = function() return not drag:Active() end })
            return p
        end)
        local path = entry.path
        local rw = w - x
        row.path = path
        row:SetFrameLevel(content:GetFrameLevel() + 6)
        row.visualState:SetSelected(studio.selected ~= nil and Key(studio.selected) == Key(path))
        U.Place(row, content, x, y, rw, ROW_H)
        a.art(row.icon, entry, 28)
        local excluded = a.exclude and a.exclude.get(entry) == true
        local parentNode = #path > 1 and studio:Node(Parent(path))
        local parentMatch = parentNode and parentNode.match or (a.view().match)
        row.badge:SetText(excluded and (parentMatch == "all" and "UNLESS" or "NOT") or "")
        Paint(row.badge, "warning")
        local textW = rw - 66 - 62 - (excluded and 58 or 0)
        row.words:SetText(a.sentence(entry)); row.words:SetWidth(textW)
        row.sub:SetText(entry.why or a.title(entry)); row.sub:SetWidth(textW)
        Paint(row.sub, entry.why and "warning" or "supportText")
        row.tip = entry.why or a.sentence(entry)
        row.badge:ClearAllPoints(); row.badge:SetPoint("RIGHT", row, "RIGHT", -64, 0)
        row.verdict:ClearAllPoints(); row.verdict:SetPoint("RIGHT", row, "RIGHT", -40, 0)
        U.Place(row.remove, row, rw - 34, 8, 30, 30)
        row.remove:SetShown(a.remove ~= nil and (not a.canRemove or a.canRemove(entry)))
        row.remove:SetEnabled(studio:Editable())
        row.grip:SetShown(a.move ~= nil); row.grip:SetEnabled(studio:Editable())
        row.entryKey = Key(path)
    end

    -- "AND" / "OR" between two neighbours of one group
    local function Join(match, x, y)
        local join = pool.Take("join", function()
            local f = C.Frame(ctx, "Frame", content); f:SetHeight(JOIN_H - 4)
            f.text = U.Text(f, "", "caption", 0, 2, 44); f.text:SetJustifyH("CENTER")
            f.left = C.Fill(ctx, f, "frameAccent", .35); f.right = C.Fill(ctx, f, "frameAccent", .35)
            return f
        end)
        join:SetFrameLevel(content:GetFrameLevel() + 6)
        local jw = w - x
        U.Place(join, content, x, y + 1, jw, JOIN_H - 4)
        local mid = math.floor(jw / 2)
        U.Place(join.text, join, mid - 22, 2, 44)
        join.text:SetText(match == "any" and "OR" or "AND"); Paint(join.text, "accentText")
        join.left:ClearAllPoints(); join.left:SetPoint("LEFT", join, "LEFT", mid - 92, 0); join.left:SetSize(64, 1)
        join.right:ClearAllPoints(); join.right:SetPoint("LEFT", join, "LEFT", mid + 28, 0); join.right:SetSize(64, 1)
    end

    local function AddLink(path, x, y, label)
        local b = pool.Take("add", function()
            local button
            button = C.InsertionButton(ctx, content, 160, "", function()
                if not button.path then return end
                studio.destination = button.path
                if studio.openPalette then studio.openPalette() end
                studio:Changed()
            end, true)
            return button
        end)
        b.path = path
        b:SetLabel(label)
        b:SetEnabled(studio:Editable())
        b:SetFrameLevel(content:GetFrameLevel() + 6)
        U.Place(b, content, x, y, w - x); b:SetWidth(w - x)
        return y + b:GetHeight() + 4
    end

    local List
    local function Group(entry, x, y, depth)
        local box = pool.Take("box", function()
            local p = U.Panel(content, 0, 0, w, 40)
            p:EnableMouse(true)
            p.menu = Menu(p)
            p:SetScript("OnMouseUp", function(_, button)
                if not p.path then return end
                studio:Select(p.path)
                if button == "RightButton" then p.menu:OpenMenu() end
            end)
            p.grip = C.DragHandle(ctx, p, 24); p.grip:RegisterForDrag("LeftButton")
            p.grip:SetScript("OnDragStart", function()
                if p.path and studio:Editable() then drag:Start({ path = p.path, label = studio:GroupName(p.path) }) end
            end)
            p.grip:SetScript("OnDragStop", function() drag:Stop() end)
            p.grip:SetScript("OnClick", function() if p.path then studio:Select(p.path) end end)
            p.words = U.Text(p, "", "caption", 190, 13, 100); p.words:SetMaxLines(1); p.words:SetWordWrap(false)
            p.verdict = E.Verdict(p, ctx, 18)
            p.more = V.ToolButton(ctx, p, "more", function() p.menu:OpenMenu() end)
            p.more:SetQuiet()
            C.Tooltip(ctx, p.more, { title = "Group actions" })
            p.chosen = C.Fill(ctx, p, "focus", .9, "ARTWORK")
            p.chosen:ClearAllPoints(); p.chosen:SetPoint("TOPLEFT", 1, -5); p.chosen:SetPoint("BOTTOMLEFT", 1, 5); p.chosen:SetWidth(2)
            return p
        end)
        local path = entry.path
        box.path = path
        box:SetFrameLevel(content:GetFrameLevel() + depth)
        local bw = w - x
        U.Place(box.grip, box, 5, 8, 24, 30)
        box.grip:SetEnabled(studio:Editable())
        box.words:SetText(entry.match == "any" and "one is enough" or "every one is needed")
        box.words:SetWidth(bw - 190 - 62)
        Paint(box.words, "supportText")
        U.Place(box.more, box, bw - 36, 8, 30, 30)
        box.verdict:ClearAllPoints(); box.verdict:SetPoint("TOPRIGHT", box, "TOPRIGHT", -42, -14)
        box.chosen:SetShown(studio.selected ~= nil and Key(studio.selected) == Key(path))
        box.entryKey = Key(path)
        MatchPicker(path, entry.match, x + 32, y + 9)
        local inner = y + 44
        inner = List(entry.children, path, entry.match, x + INDENT, inner, depth + 1)
        inner = AddLink(path, x + INDENT, inner + 2, "Add to this group")
        U.Place(box, content, x, y, bw, inner - y + 4)
        return inner + 4
    end

    List = function(list, path, match, x, y, depth)
        for i, entry in ipairs(list) do
            if i > 1 then Join(match, x, y - 3); y = y + JOIN_H - 6 end
            Target(path, i, x, y - 3)
            if entry.group then y = Group(entry, x, y, depth)
            else Row(entry, x, y); y = y + ROW_H end
            y = y + ROW_GAP
        end
        Target(path, #list + 1, x, y - 3)
        return y
    end

    local function Outcome(view, y)
        if not a.outcome then return y end
        local line = pool.Take("arrow", function()
            local f = C.Frame(ctx, "Frame", content); f:SetSize(12, 26)
            local stem = C.Fill(ctx, f, "frameAccent", .8)
            stem:ClearAllPoints(); stem:SetPoint("TOP", 0, 0); stem:SetSize(1, 18)
            local tip = C.Art(ctx, f, "Controls/dropdown_chevron", "OVERLAY"); tip:SetSize(12, 9); tip:SetPoint("BOTTOM", 0, 0)
            return f
        end)
        U.Place(line, content, math.floor(w / 2) - 6, y, 12, 26)
        y = y + 30
        local card = pool.Take("outcome", function()
            local p = U.QuietCard(content, 0, 0, w, 60, function() if a.outcome.open then a.outcome.open() end end)
            p.icon = p:CreateTexture(nil, "ARTWORK"); p.icon:SetPoint("CENTER", p, "LEFT", 34, 0)
            p.title = U.Text(p, "", "heading", 66, 8, 200); p.title:SetMaxLines(1); p.title:SetWordWrap(false)
            p.detail = U.Text(p, "", "caption", 66, 36, 200); p.detail:SetMaxLines(1); p.detail:SetWordWrap(false)
            C.Tooltip(ctx, p, { title = function() return p.title:GetText() end, text = a.outcome.tip })
            return p
        end)
        local cw = math.min(w, 420)
        U.Place(card, content, math.floor((w - cw) / 2), y, cw, 60)
        card.title:SetWidth(cw - 78); card.detail:SetWidth(cw - 78)
        card.title:SetText(a.outcome.title(view)); card.detail:SetText(a.outcome.detail(view))
        a.outcome.paint(card.icon, 36)
        card.visualState:SetSelected(true)
        return y + 66
    end

    function frame:PaintVerdicts()
        local marks = studio.verdicts
        local function Mark(widget)
            local found = marks and widget.entryKey and marks[widget.entryKey]
            widget.verdict:SetShown(found ~= nil)
            if found then widget.verdict:SetVerdict(found.state, found.words) end
        end
        pool.Each("row", Mark); pool.Each("box", Mark)
    end

    function frame:Refresh()
        studio:Sync()
        local view = a.view()
        pool.Begin(); targets = {}
        local y = 0
        if not view then
            Label(words.empty or "Choose a rule to edit its conditions.", "caption", 0, 8, w)
            y = 40
        else
            if a.summary then
                local panel = pool.Take("summary", function()
                    local p = U.Panel(content, 0, 0, w, 60)
                    local rail = C.Fill(ctx, p, "frameAccent", .9, "ARTWORK")
                    rail:ClearAllPoints(); rail:SetPoint("TOPLEFT", 1, -5); rail:SetPoint("BOTTOMLEFT", 1, 5); rail:SetWidth(2)
                    p.words = U.Text(p, "", "body", 12, 9, w - 24)
                    return p
                end)
                U.Place(panel, content, 0, y, w, 60)
                panel.words:SetWidth(w - 24); panel.words:SetText(a.summary(view))
                local ph = math.max(36, 18 + (panel.words:GetStringHeight() or 18))
                panel:SetHeight(ph)
                y = y + ph + 10
            end
            Label(words.root or "When", "heading", 0, y + 4, 150)
            MatchPicker({}, view.match, 160, y)
            y = y + 38
            if #view.conditions == 0 then
                Label("No conditions yet. Pick one from the Conditions list on the left, or drag it here.", "body", 0, y, w)
                Target({}, 1, 0, y)
                y = y + 40
            else
                y = List(view.conditions, {}, view.match, 0, y, 1)
            end
            if a.entries then y = AddLink({}, 0, y, words.add or "Add condition") end
            y = Outcome(view, y + 2)
        end
        pool.Finish()
        content:SetHeight(math.max(1, y + 6))
        scroll:RefreshLayout()
        self:PaintVerdicts()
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
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetPoint("CENTER", row, "LEFT", 21, 0)
        row.title = U.Text(row, "", "controlLabel", 40, 7, listW - 46); row.title:SetMaxLines(1); row.title:SetWordWrap(false)
        row.brief = U.Text(row, "", "caption", 40, 26, listW - 46); row.brief:SetMaxLines(1); row.brief:SetWordWrap(false)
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
        into:SetText("Adds to: " .. studio:GroupName(studio.destination))
        into:SetTextColor(ctx:Color("supportText"))
        local n = 0
        for _, entry in ipairs(a.entries and a.entries() or {}) do
            if (category == "all" or entry.category == category) and (query == "" or a.entryMatches(entry, query)) then
                n = n + 1
                local row = rows[n] or Row(n)
                row.entry = entry
                a.entryArt(row.icon, entry, 26)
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
