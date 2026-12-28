-- Behavior and Presets share the Databars layout and use isolated production readouts in their previews.
local R = TwichUI
local D, S, C = R.Databars, R.SettingsCenter, R.DesignComponents
local U, V, studio = S.Components, S.Canvas, R.LayoutStudio

local function Find(items, id)
    for index, item in ipairs(items or {}) do
        if item.id == id then return item, index end
    end
end

local function ChoiceList(items)
    local out = {}
    for index, item in ipairs(items) do out[index] = { value = item[1], label = item[2] } end
    return out
end

local function CanWrite()
    return not (S.reviewPrivacy or (InCombatLockdown and InCombatLockdown())) and R.Profiles.Available()
end

local function BarOptions(layout)
    local options = {}
    for _, bar in ipairs(layout and layout.bars or {}) do options[#options + 1] = { value = bar.id, label = bar.name } end
    return options
end

local function Preview(w, parent, x, y, width, height, scene)
    local panel = V.Panel(w.ctx, parent, x, y, width, height)
    panel:SetClipsChildren(true)
    local art = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetPoint("TOPLEFT", 3, -3); art:SetPoint("BOTTOMRIGHT", -3, 3)
    art:SetTexture(R.PATH .. "media\\adventure\\" .. scene)
    S.CoverArt(art, width, height)
    U.IllustratedShade(panel, 3, 3, width - 6, height - 6, "VERTICAL", .48)
    local view = D.CreateView(panel, w.ctx, { review = true })
    local function Paint(bar, readings, alpha, target, aspect, dock)
        if not bar then view.frame:Hide(); return end
        local screenWidth = (aspect or 16 / 9) * 405
        local barWidth = math.min(screenWidth, bar.fullWidth and screenWidth
            or bar.width or (bar.orientation == "vertical" and 180 or 620))
        local barHeight = D.Layout.Height(bar)
        local usableWidth = width - 18
        local scale = math.min(1.08, usableWidth / barWidth, (height - 14) / barHeight)
        if aspect then scale = math.min(scale, usableWidth / screenWidth) end
        local offset = (height - math.min(height, width / (aspect or 16 / 9))) / 2
        view.frame:ClearAllPoints()
        if dock == "top" then view.frame:SetPoint("TOP", panel, "TOP", 0, -(offset + 8) / scale)
        elseif dock == "bottom" then view.frame:SetPoint("BOTTOM", panel, "BOTTOM", 0, (offset + 8) / scale)
        else view.frame:SetPoint("CENTER", panel) end
        view.frame:SetScale(scale)
        view.frame:SetSize(barWidth, barHeight)
        view:SetDock(dock)
        view:SetBar(bar)
        view:SetSamples(readings or S.DatabarSamples)
        view.frame:Show()
        view.frame:SetAlpha(alpha or 1)
        for _, instance in ipairs(bar.instances) do
            local cell = view:Find(instance.id)
            if cell then cell.frame:SetAlpha(target and target(instance) or 1) end
        end
    end
    return Paint, view
end

local modes = { {"inherit", "Inherit"}, {"never", "Always visible"}, {"living", "Living presence"},
    {"combat", "In combat"}, {"outcombat", "Out of combat"}, {"mouse", "Mouseover reveal"},
    {"dungeon", "Dungeon or raid"}, {"group", "In a group"}, {"relevant", "When relevant"}, {"rule", "Custom context rule"} }

local function Behavior(w)
    local ctx, width = w.ctx, w.width
    local gap, height = V.GUTTER, 530
    local left = math.floor((width - gap) * .53)
    local right = width - left - gap
    local barID, scope = nil, "bar"
    local layout, bar, selection, reviewLayout
    local refresh
    w.hasWorkspace = true
    w:SetHeight(height + 48)
    local function Writable() return not reviewLayout and CanWrite() end
    local function CurrentPolicy()
        if not bar then return end
        if scope == "bar" then return bar.presence end
        if selection then return selection.presence end
        return bar.groupPresence and bar.groupPresence[scope]
    end
    local function Snapshot()
        return { profile = R.Profiles.Current(), raw = TwichUIDB and TwichUIDB.ui and TwichUIDB.ui.databars, bar = barID, scope = scope }
    end
    local function Same(a, b)
        return a.profile == b.profile and a.raw == b.raw and a.bar == b.bar and a.scope == b.scope
    end
    local function Write(key, value)
        if not Writable() then return end
        local draft = D.GetLayout()
        local target = Find(draft and draft.bars, barID)
        if not target then return end
        if scope == "bar" then target[key] = value
        elseif selection then
            local instrument = Find(target.instances, scope)
            if not instrument then return end
            instrument[key] = value
        elseif key == "presence" then
            target.groupPresence = target.groupPresence or {}
            target.groupPresence[scope] = value
        end
        if D.SetLayout(draft) then refresh() end
    end
    local function UpdatePolicy(key, value)
        local policy = R.Persist.DeepCopy(CurrentPolicy() or D.InstrumentPresence(bar, selection)
            or bar and bar.presence or { mode = "never", opacity = 70 })
        policy[key] = value
        Write("presence", policy)
    end
    local barMenu = C.Dropdown(ctx, w, math.min(220, left), function() return BarOptions(layout) end, nil,
        function(value) barID, scope = value, "bar"; refresh() end, { emptyLabel = "Select a bar" })
    U.Place(barMenu, w, 0, 0)
    local function ScopeOptions()
        local result = ChoiceList({ {"bar", "Whole bar"}, {"left", "Left group"}, {"center", "Center group"}, {"right", "Right group"} })
        for _, item in ipairs(bar and bar.instances or {}) do
            local provider = D.providers[item.provider]
            result[#result + 1] = { value = item.id, label = (provider and provider.label or item.provider) .. " · " .. item.group }
        end
        return result
    end
    local scopeMenu = C.Dropdown(ctx, w, math.min(250, right), ScopeOptions, scope,
        function(value) scope = value; refresh() end)
    U.Place(scopeMenu, w, left + gap, 0)
    local panel = V.Panel(ctx, w, 0, 48, left, height)
    local display = V.Panel(ctx, w, left + gap, 48, right, height)
    local stack = V.Stack(w, panel, 14, 12, left - 34, height - 26)
    local paints = {}
    local function Control(label, visible, make, paint)
        local row = stack:Field(label, visible, make)
        paints[#paints + 1] = function()
            if not visible or visible() then
                paint(row.control)
                row.control:SetEnabled(Writable() and bar ~= nil)
            end
        end
        return row
    end
    local function GetModeChoices()
        local choices = {}
        for _, mode in ipairs(modes) do
            if (mode[1] ~= "inherit" or scope ~= "bar") and (mode[1] ~= "relevant" or selection) then
                choices[#choices + 1] = { value = mode[1], label = mode[2] }
            end
        end
        return choices
    end
    stack:Heading("Presence & visibility")
    Control("Visibility", nil, function(holder)
        return C.Dropdown(ctx, holder, stack.width, GetModeChoices, nil, function(value)
            if value == "inherit" then Write("presence", nil) else UpdatePolicy("mode", value) end
        end)
    end, function(control)
        local policy = CurrentPolicy()
        control:Refresh(); control:SetValue(policy and policy.mode or "inherit")
    end)
    local function Opacity(label, key)
        local row = Control(label, nil, function(holder)
            return C.NumericSlider(ctx, holder, stack.width, 0, 100, 1, 100, function(value) UpdatePolicy(key, value) end, nil, "%")
        end, function(control)
            local policy = CurrentPolicy() or D.InstrumentPresence(bar, selection) or bar and bar.presence
            local states = { restOpacity = { facts = { resting = true } },
                combatOpacity = { combat = true }, hoverOpacity = { over = true } }
            local value = key == "opacity" and (policy and policy.opacity or 70)
                or math.floor(D.ContextAlpha(policy, states[key], true) * 100 + .5)
            control:SetValue(value)
        end)
        return row
    end
    Opacity("Opacity outside the active context", "opacity")
    Opacity("Sanctuary opacity", "restOpacity")
    Opacity("Combat opacity", "combatOpacity")
    Opacity("Mouseover opacity", "hoverOpacity")
    local clearOpacity = stack:Frame(32, function()
        local policy = CurrentPolicy()
        return policy and (policy.restOpacity ~= nil or policy.combatOpacity ~= nil or policy.hoverOpacity ~= nil) or false
    end)
    C.Button(ctx, clearOpacity, "Restore contextual opacity", stack.width, "secondary", function()
        local policy = R.Persist.DeepCopy(CurrentPolicy())
        if not policy then return end
        policy.restOpacity, policy.combatOpacity, policy.hoverOpacity = nil, nil, nil
        Write("presence", policy)
    end):SetPoint("TOPLEFT")
    stack:Heading("Context rules")
    local rulesDialog, rulesEditor, ruleDraft, ruleStamp
    local function OpenRule()
        if not (Writable() and CurrentPolicy()) then return end
        ruleDraft = R.Persist.DeepCopy(CurrentPolicy().rule or { match = "all", conditions = {} })
        ruleStamp = Snapshot()
        if not rulesDialog then
            local E = U.RuleEditor
            local all = {}
            for _, state in ipairs(R.ReminderConditions.STATES) do
                if D.Config.presenceStates[state[1]] and R.ReminderConditions.StateSupported(state[1]) then
                    all[#all + 1] = { value = state[1], label = state[3]:gsub("^%l", string.upper) }
                end
            end
            local function Title(entry)
                local state = R.ReminderConditions.State(entry.raw.state)
                return state and state[entry.raw.negate and 4 or 3]:gsub("^%l", string.upper) or ""
            end
            local function Art(texture) R.Icons.Apply(texture, "workspaceAdventure", 24) end
            rulesDialog = C.Modal(ctx, w, 548, 420)
            U.Text(rulesDialog, "Visibility rule", "heading", 18, 14, 500)
            rulesEditor = E.Conditions(rulesDialog, 514, 306, {
                hostHistory = true,
                view = function()
                    return E.View(ruleDraft, "databar", {
                        match = function(node) return node.match end,
                        children = function(node) return node.conditions end,
                    })
                end,
                history = function() return false, false, false end,
                title = Title, sentence = function() return "Player context" end, art = Art,
                entries = function() return all end, entryTitle = function(entry) return entry.label end,
                entryArt = Art,
                add = function(_, entry)
                    if #ruleDraft.conditions >= 12 then return false end
                    table.insert(ruleDraft.conditions, { state = entry.value, type = "player" })
                    return true, #ruleDraft.conditions
                end,
                setMatch = function(_, match) ruleDraft.match = match; rulesEditor:Refresh(); return true end,
                remove = function(path)
                    table.remove(ruleDraft.conditions, path[1]); rulesEditor:Refresh(); return true
                end,
                fields = function(entry)
                    return { { kind = "choice", label = "Match when", value = entry.raw.negate and "no" or "yes",
                        choices = { { value = "yes", label = "Condition is true" }, { value = "no", label = "Condition is false" } },
                        set = function(value) entry.raw.negate = value == "no"; rulesEditor:Refresh() end } }
                end,
            })
            U.Place(rulesEditor, rulesDialog, 18, 50, 514, 306)
            U.Button(rulesDialog, "Cancel", 18, 370, 110, function() rulesDialog:Close() end, "secondary")
            U.Button(rulesDialog, "Apply rule", 410, 370, 120, function()
                local policy = CurrentPolicy()
                if Writable() and policy and Same(ruleStamp, Snapshot()) then
                    local next = R.Persist.DeepCopy(policy); next.mode, next.rule = "rule", ruleDraft
                    Write("presence", next)
                    rulesDialog:Close()
                end
            end, "primary")
        end
        rulesEditor:Refresh()
        rulesDialog:Open()
    end
    local function HasPolicy() return CurrentPolicy() ~= nil end
    local ruleHolder = stack:Frame(32, HasPolicy)
    local rule = C.Button(ctx, ruleHolder, "Edit in Rule Studio", stack.width, "secondary", OpenRule)
    rule:SetPoint("TOPLEFT")
    paints[#paints + 1] = function() rule:SetEnabled(Writable() and HasPolicy()) end
    local function HasAttention()
        return selection and (selection.provider == "durability" or selection.provider == "bags") or false
    end
    stack:Heading("Attention & interaction", function() return selection ~= nil end)
    local function Threshold(label, key, durability, bags)
        Control(label, HasAttention, function(holder)
            return C.NumericSlider(ctx, holder, stack.width, 0, 100, 1, durability, function(value)
                if not HasAttention() then return end
                local defaults = selection.provider == "bags" and { warning = 4, critical = 1 } or { warning = 30, critical = 10 }
                local next = R.Persist.DeepCopy(selection.attention or defaults)
                next[key] = value
                if key == "critical" then next.warning = math.max(next.warning, value)
                else next.critical = math.min(next.critical, value) end
                Write("attention", next)
            end)
        end, function(control)
            control:SetValue(selection.attention and selection.attention[key] or (selection.provider == "bags" and bags or durability))
        end)
    end
    stack:Text("Durability uses percent remaining. Bags use free slots.", "supporting", HasAttention)
    Threshold("Warning at or below", "warning", 30, 4)
    Threshold("Critical at or below", "critical", 10, 1)
    local function IsSelected() return selection ~= nil end
    Control("Tooltip detail", IsSelected, function(holder)
        return C.Dropdown(ctx, holder, stack.width, ChoiceList({ {"normal", "Details"}, {"compact", "Compact"}, {"off", "Off"} }),
            "normal", function(value) Write("tooltip", value) end)
    end, function(control) control:SetValue(selection.tooltip or "normal") end)
    local function ClickOptions()
        local out = ChoiceList({ {"default", "Default"}, {"none", "No action"}, {"menu", "Open instrument menu"} })
        for _, id in ipairs(selection and D.Actions(selection) or {}) do
            out[#out + 1] = { value = id, label = D.ActionInfo(id).label }
        end
        return out
    end
    for _, click in ipairs({ { "Left click", "leftClick" }, { "Right click", "rightClick" } }) do
        local label, field = click[1], click[2]
        Control(label, IsSelected, function(holder)
            return C.Dropdown(ctx, holder, stack.width, ClickOptions, "default",
                function(value) Write(field, value ~= "default" and value or nil) end)
        end, function(control) control:Refresh(); control:SetValue(selection[field] or "default") end)
    end
    stack:Heading("Shared preferences")
    local motion = C.Check(ctx, stack.body, "Reduce motion globally", false, function(value)
        if Writable() and R.Experience.Set then R.Experience.Set("reducedMotion", value) end
    end, true, { width = stack.width })
    stack:Add(motion, 32)
    paints[#paints + 1] = function()
        motion:SetValue(R.Experience.Get and R.Experience.Get("reducedMotion") == true)
        motion:SetEnabled(Writable() and R.Experience.Set ~= nil)
    end
    local show = C.Check(ctx, stack.body, "Show Databars", false, function(value)
        if Writable() then R:SetEnabled("databars", value) end
    end, true, { width = stack.width })
    stack:Add(show, 32)
    paints[#paints + 1] = function() show:SetValue(R:Enabled("databars")); show:SetEnabled(Writable()) end
    local unlock = C.Button(ctx, stack.body, "Position in Unlock Mode", stack.width, "secondary", function() R.Unlock.Open() end)
    stack:Add(unlock, 32)
    U.Section(display, "Live preview", 14, 12, right - 28)
    local scenarios = {
        { "Sanctuary", { facts = { resting = true, place = "world" } }, 82, "scene-camp" },
        { "Adventure", { facts = { resting = false, place = "world" } }, 28, "scene-hyjal" },
        { "Combat", { combat = true, facts = { combat = true, place = "world" } }, 8, "banner-ragefire-chasm" },
        { "Mouseover", { over = true, facts = { place = "world" } }, 82, "scene-camp" },
    }
    local previews = {}
    for index, scenario in ipairs(scenarios) do
        local y = 46 + (index - 1) * 116
        local caption = U.Text(display, scenario[1], "controlLabel", 14, y, right - 28)
        local paint, view = Preview(w, display, 14, y + 24, right - 28, 80, scenario[4])
        previews[index] = function()
            local alpha = D.ContextAlpha(bar and bar.presence, scenario[2], true)
            local representative = CurrentPolicy()
            local localAlpha = scope ~= "bar" and D.ContextAlpha(representative, scenario[2], true) or 1
            caption:SetText(("%s · %d%% opacity"):format(scenario[1], 100 * alpha * localAlpha))
            local readings = setmetatable({ durability = { status = "ready", data = {
                lowest = scenario[3], amount = scenario[3], total = 100,
            } } }, { __index = S.DatabarSamples })
            paint(bar, readings, alpha, function(item)
                local policy = D.InstrumentPresence(bar, item)
                return D.ContextAlpha(policy, scenario[2], true)
            end)
            if index == 4 and bar then
                for _, item in ipairs(bar.instances) do
                    if scope == "bar" or item == selection or item.group == scope then
                        local cell = view:Find(item.id)
                        if cell then cell:Review("hover") end
                        break
                    end
                end
            end
        end
    end
    function refresh()
        local fromDesign = S.DatabarSelection
        if fromDesign and not reviewLayout then
            barID, scope = fromDesign.bar, fromDesign.instrument or "bar"
            S.DatabarSelection = nil
        end
        layout = reviewLayout or D.GetLayout()
        bar = Find(layout and layout.bars, barID) or layout and layout.bars[1]
        barID = bar and bar.id
        selection = bar and Find(bar.instances, scope)
        if scope ~= "bar" and not selection and scope ~= "left" and scope ~= "center" and scope ~= "right" then scope = "bar" end
        barMenu:Refresh(); barMenu:SetValue(barID)
        scopeMenu:Refresh(); scopeMenu:SetValue(scope); scopeMenu:SetEnabled(bar ~= nil)
        for _, paint in ipairs(paints) do paint() end
        for _, paint in ipairs(previews) do paint() end
        stack:Layout()
    end
    w.review.behaviorWorkspace = function()
        reviewLayout = D.CombatLens()
        barID, scope = reviewLayout.bars[1].id, "bar"
        refresh(); stack:Top()
        return true
    end
    w.review.instrumentBehavior = function()
        w.review.behaviorWorkspace()
        scope = "instrument-7"; refresh()
        stack:Top()
        return selection ~= nil
    end
    w:HookScript("OnHide", function() reviewLayout = nil; if rulesDialog then rulesDialog:Close() end end)
    w.refreshers[#w.refreshers + 1] = refresh
    refresh()
end

local function Presets(w)
    local ctx, width = w.ctx, w.width
    local gap = V.GUTTER
    local left = math.floor((width - gap) * .53)
    local right = width - left - gap
    local previewX = left + gap
    local layout, bar, barID, chosen, custom, reviewLayout, reviewCustom
    local aspect, keepComponents, keepPositions = 16 / 9, false, true
    local query, rows, refresh = "", {}, nil
    w.hasWorkspace = true
    w:SetHeight(565)
    local function Writable() return not reviewLayout and CanWrite() end
    local function CustomList() return reviewCustom or studio.List("databar") end
    local function Chosen()
        if not custom then return chosen end
        for index, entry in ipairs(CustomList()) do
            if entry == chosen then return entry, index end
        end
    end
    local function Pick(entry, isCustom)
        chosen, custom = entry, isCustom
        refresh()
    end
    U.Section(w, "Preset library", 0, 0, left)
    local names, entries = {}, {}
    local scenes = { "scene-hyjal", "scene-progression", "scene-reputation", "scene-camp" }
    for index, entry in ipairs(D.Presets) do
        names[index], entries[entry.name] = entry.name, entry
    end
    local cardIndex = 0
    local cards = V.PresetCards(w, 0, 35, left, names, 2, 114, function(card, pw, ph)
        cardIndex = cardIndex + 1
        local paint = Preview(w, card, 0, 0, pw, ph, scenes[cardIndex] or "scene-camp")
        local entry = D.Presets[cardIndex]
        local sample = D.PresetBar(entry)
        paint(sample, nil, 1, nil, nil, sample.fullWidth and "top" or nil)
        return paint
    end, function(name) Pick(entries[name], false) end)
    U.Section(w, "My presets", 0, 291, left - 140)
    local save = U.Button(w, "Save current bar", left - 126, 287, 126, function()
        if Writable() and bar then
            local saved = studio.SaveDatabarArrangement(bar)
            if saved then Pick(saved, true) else R.Print("The preset could not be saved.") end
        end
    end, "secondary")
    local search = C.Input(ctx, w, left, "", function(text)
        query = text:lower():sub(1, 100)
        if refresh then refresh() end
    end)
    U.Place(search, w, 0, 324, left)
    U.Hint(search, "Search my presets")
    local scroll, body = C.Scroll(ctx, w, "compact")
    U.Place(scroll, w, 0, 365, left - 16, 188)
    body:SetWidth(left - 16)
    local empty = U.Text(body, "", "supporting", 6, 5, left - 24)
    local function CustomRows()
        local shown = 0
        for _, entry in ipairs(CustomList()) do
            if entry.name:lower():find(query, 1, true) then
                shown = shown + 1
                local row = rows[shown]
                if not row then
                    row = C.Navigation(ctx, body, "", left - 16, function(button) Pick(button.entry, true) end, { height = 34 })
                    rows[shown] = row
                end
                row.entry = entry
                row:SetLabel(entry.name:gsub("|", "||"))
                row:SetSelected(chosen == entry and custom)
                U.Place(row, body, 0, (shown - 1) * 36, left - 16, 34)
                row:Show()
            end
        end
        for i = shown + 1, #rows do rows[i]:Hide(); rows[i].entry = nil end
        body:SetHeight(math.max(1, shown * 36))
        empty:SetText(query == "" and "Save your current bar to start a preset library." or "No presets match this search.")
        empty:SetShown(shown == 0)
    end
    U.Section(w, "Preview", previewX, 0, right)
    local preview = Preview(w, w, previewX, 35, right, 213, "banner-ragefire-chasm")
    local picked = U.Text(w, "", "controlLabel", previewX, 256, right)
    local resolution = C.Segmented(ctx, w, right, ChoiceList({ {"1080", "1920 × 1080"}, {"wide", "3440 × 1440"} }),
        "1080", function(value) aspect = value == "wide" and 3440 / 1440 or 16 / 9; refresh() end)
    U.Place(resolution, w, previewX, 281)
    local target = C.Dropdown(ctx, w, right, function() return BarOptions(layout) end, nil,
        function(id) barID = id; refresh() end, { emptyLabel = "Select a bar" })
    U.Place(target, w, previewX, 324)
    local components = C.Check(ctx, w, "Keep existing instruments", keepComponents, function(value)
        keepComponents = value; refresh()
    end, false, { width = right })
    local positions = C.Check(ctx, w, "Keep custom position", keepPositions, function(value) keepPositions = value; refresh() end, false,
        { width = right })
    U.Place(components, w, previewX, 362); U.Place(positions, w, previewX, 393)

    local function Combined(source, draft, replace)
        local current = replace and Find(draft.bars, replace)
        local copy = D.Config.CopyBar(draft, source, replace)
        if not copy then return end
        if current and keepComponents then
            local seen = {}
            for index, item in ipairs(copy.instances) do seen[item.id] = index end
            for _, item in ipairs(current.instances) do
                copy.instances[seen[item.id] or (#copy.instances + 1)] = item
            end
        end
        return copy
    end
    local function Apply(replace)
        if not Writable() then return end
        local entry = Chosen()
        local draft = D.GetLayout()
        local source = entry and D.PresetBar(entry)
        local targetID = replace and barID or nil
        local copy = source and draft and Combined(source, draft, targetID)
        if not copy then return end
        local _, index = Find(draft.bars, targetID)
        draft.bars[index or (#draft.bars + 1)] = copy
        if D.SetLayout(draft, replace and not keepPositions and targetID or nil) then
            chosen, custom, barID = nil, nil, copy.id
            refresh()
        end
    end
    local half = math.floor((right - 8) / 2)
    local apply = U.Button(w, "Apply to bar", previewX, 434, half, function() Apply(true) end, "primary")
    local new = U.Button(w, "Add as new bar", previewX + half + 8, 434, half, function() Apply(false) end, "secondary")
    local names = C.Input(ctx, w, right - 98, "")
    U.Place(names, w, previewX, 480)
    names:SetScript("OnEnterPressed", function(self)
        local _, index = Chosen()
        if Writable() and index then studio.Rename("databar", index, self:GetText()) end
        self:ClearFocus(); refresh()
    end)
    local function EditOptions()
        local entry, index = Chosen()
        return {
            { label = "Rename", disabled = not index or not Writable(), action = function() names:SetFocus(); names:HighlightText() end },
            { label = "Duplicate", disabled = not index or not Writable(), action = function()
                if Writable() and index then local copy = studio.Duplicate("databar", entry); if copy then Pick(copy, true) end end
            end },
            { label = "Share or export", disabled = not index or not Writable(), action = function()
                S.ShareDialog({ feature = "databarArrangements", databar = entry.name })
            end },
            { label = "Delete", destructive = true, disabled = not index or not Writable(), action = function()
                if not Writable() or not index then return end
                w.databarDeleteIndex = index
                w.databarDeleteEntry = entry
                w.databarDelete:Open()
            end },
        }
    end
    local actions = U.Button(w, "Actions", previewX + right - 90, 480, 90, function(button)
        button.menu:OpenMenu()
    end, "secondary")
    actions.menu = C.ContextMenu(ctx, actions, 200, EditOptions)
    w.databarDelete = C.Popover(ctx, actions, { title = "Delete saved preset?", destructive = true,
        text = "Existing bars retain their current arrangements.", onAction = function()
            local index = w.databarDeleteIndex
            if Writable() and index and CustomList()[index] == w.databarDeleteEntry then
                studio.Delete("databar", index); Pick(nil)
            end
        end })
    local cancel = U.Button(w, "Clear preview", previewX, 523, half, function() Pick(nil) end, "secondary")
    U.Button(w, "Import or restore", previewX + half + 8, 523, half, function()
        R:OpenSettings("sharing")
    end, "secondary")
    function refresh()
        layout = reviewLayout or D.GetLayout()
        bar = Find(layout and layout.bars, barID) or layout and layout.bars[1]
        barID = bar and bar.id
        target:Refresh(); target:SetValue(barID)
        for _, entry in ipairs(D.Presets) do cards[entry.name].card:SetSelected(not custom and entry == chosen) end
        local entry, index = Chosen()
        local source = entry and D.PresetBar(entry)
        local painted = source and layout and Combined(source, R.Persist.DeepCopy(layout), barID)
        local dock = painted and painted.fullWidth and "top" or nil
        local positionsByID = not reviewLayout and TwichUIDB and TwichUIDB.ui and TwichUIDB.ui.databarPositions
        local saved = keepPositions and D.PlainTable(positionsByID) and positionsByID[barID]
        if D.PlainTable(saved) and painted and D.Layout.HasHorizontalCenterpiece(painted) then
            dock = (saved.dock == "top" or saved.dock == "bottom") and saved.dock or nil
        end
        preview(painted, nil, 1, nil, aspect, dock)
        picked:SetText(entry and entry.name:gsub("|", "||") or "Select a preset to preview")
        apply:SetEnabled(Writable() and source ~= nil and bar ~= nil)
        new:SetEnabled(Writable() and source ~= nil)
        save:SetEnabled(Writable() and bar ~= nil)
        components:SetEnabled(source ~= nil and bar ~= nil)
        positions:SetEnabled(source ~= nil and bar ~= nil)
        cancel:SetEnabled(entry ~= nil)
        names:SetShown(index ~= nil); actions:SetShown(index ~= nil)
        names:SetEnabled(Writable())
        if index and not names:HasFocus() then names:SetText(entry.name) end
        CustomRows()
    end
    w.review.presetLibrary = function(mode)
        reviewLayout = D.CombatLens()
        local saved = { name = "Exploration instruments", bar = D.PresetBar(D.Presets[2]) }
        reviewCustom = { saved }
        if mode == "ultrawide" then
            aspect = 3440 / 1440; resolution:SetValue("wide"); Pick(saved, true)
        else
            aspect = 16 / 9; resolution:SetValue("1080"); Pick(D.Presets[1])
        end
        return true
    end
    w:HookScript("OnHide", function()
        if reviewLayout then chosen, custom, reviewLayout, reviewCustom = nil, nil, nil, nil end
        w.databarDelete:Close()
    end)
    w.refreshers[#w.refreshers + 1] = refresh
    refresh()
end

S.Register("databars", Behavior)
S.Register("databarPresets", Presets)
