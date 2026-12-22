-- Chat cleaning and hazard alerts: a filter library with its editor, a channel-by-filter matrix, a live
-- view, and one card per alert category. ChatClean.lua and hazard/Config.lua stay the authorities.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local H = U.Quality

local MODES = { { value = "contains", label = "Contains the text" }, { value = "wildcard", label = "Wildcard (* and ?)" },
    { value = "pattern", label = "Lua pattern (expert)" } }
local MODE_HINT = {
    contains = "Every character is literal. Example: cheap gold",
    wildcard = "* is any run, ? one character. Example: wts*boost",
    pattern = "Case matters. At most 2 repeats and 80 characters.",
}

local function Plain(text) return R.ChatCleanMatch and R.ChatCleanMatch.Plain(text) or tostring(text or "") end

local function Watched(w)
    local CC = R.ChatClean
    local routes = { [w.page] = true }
    CC.OnChange(function() if S.IsShown() and routes[S.Selected()] then S.Refresh() end end)
end

---------------------------------------------------------------------------
-- Overview
---------------------------------------------------------------------------
S.Register("chatClean", function(w)
    w.hasWorkspace = true
    local CC = R.ChatClean
    Watched(w)
    local used = {}
    local head = H.Card(w, w, "Chat cleaning", w.width, used)
    head.Add("chatClean", { label = "Clean public channels", controlWidth = 64 })
    local state = U.Text(head.frame, "", "supporting", 0, 0, head.inner)
    head.Block(state, 20)
    local width = H.ColumnWidth(w, 3)
    local tiles = {}
    local function Tile(index, route, title, button)
        local panel = U.Panel(w, (index - 1) * (width + 14), 0, width, 236)
        U.Section(panel, title, 14, 10, width - 28)
        local body = U.Text(panel, "", "body", 14, 46, width - 28)
        body:SetMaxLines(7)
        U.Button(panel, button, 14, 190, width - 28, function() U.Go(route) end, "primary")
        tiles[#tiles + 1] = panel
        for _, row in ipairs(K.pages.chatClean.rows) do
            if row.kind == "status" or row.kind == "button" then
                local id = row.id
                local target = (id:find("your-rules", 1, true) or id:find("custom-rules", 1, true)) and "chatCleanRules"
                    or id:find("live-view", 1, true) and "chatCleanLive" or "chatCleanChannels"
                if target == route then w.focus[id] = panel end
            end
        end
        return body
    end
    local channels = Tile(1, "chatCleanChannels", "Channels and filters", "Choose channels")
    local rules = Tile(2, "chatCleanRules", "Your filters", "Edit filters")
    local live = Tile(3, "chatCleanLive", "Test and watch", "Open live view")
    U.OnRefresh(w, function()
        state:SetText(not CC.Enabled() and "Off · nothing is hidden" or CC.Active() and "On · hiding matches in your chosen channels"
            or "On, but no channel has a filter or rule")
        local names = {}
        for _, channel in ipairs(CC.KnownChannels()) do
            local choice = channel.choice
            if choice and choice.on then
                local filters = {}
                for _, category in ipairs(CC.CATEGORIES) do if choice[category.key] then filters[#filters + 1] = category.short or category.label end end
                names[#names + 1] = Plain(channel.label) .. "  ·  " .. (#filters > 0 and table.concat(filters, ", ") or "your filters only")
            end
        end
        channels:SetText(#names > 0 and table.concat(names, "\n") or "No channel chosen")
        local list, on = CC.Rules(), {}
        for _, rule in ipairs(list) do if rule.enabled then on[#on + 1] = Plain(CC.RuleName(rule)) end end
        rules:SetText(#list == 0 and "No filters of your own yet" or ("%d of %d on\n%s"):format(#on, #list, table.concat(on, "\n")))
        local stats = CC.Stats()
        live:SetText(("%d checked this session\n%d hidden"):format(stats.checked or 0, stats.hidden or 0))
        local y = head.layout() + 14
        for index, tile in ipairs(tiles) do U.Place(tile, w, (index - 1) * (width + 14), y) end
        w:SetHeight(y + 240)
    end)
end)

---------------------------------------------------------------------------
-- Channels: every channel against every built-in filter
---------------------------------------------------------------------------
S.Register("chatCleanChannels", function(w)
    w.hasWorkspace = true
    local CC = R.ChatClean
    Watched(w)
    local width = w.width
    local nameWidth, onWidth, rulesWidth = 250, 90, 80
    local categories = CC.CATEGORIES
    local cell = math.floor((width - 28 - nameWidth - onWidth - rulesWidth) / #categories)
    local panel = U.Panel(w, 0, 0, width, 200)
    U.Section(panel, "Channels and filters", 14, 10, width - 28)
    U.Text(panel, "Channel", "caption", 14, 46, nameWidth)
    U.Text(panel, "Clean", "caption", 14 + nameWidth, 46, onWidth)
    for index, category in ipairs(categories) do
        local x = 14 + nameWidth + onWidth + (index - 1) * cell
        local header = CreateFrame("Frame", nil, panel)
        U.Place(header, panel, x, 40, cell - 4, 24)
        local text = U.Text(header, category.short or category.label, "caption", 0, 6, cell - 4)
        text:SetMaxLines(1)
        header:EnableMouse(true)
        H.Tip(w, header, category.label, category.text)
    end
    U.Text(panel, "Own filters", "caption", width - 14 - rulesWidth, 46, rulesWidth)
    local empty = U.Text(panel, "Channels appear here as you join them.", "supporting", 14, 76, width - 28)
    local rows = {}
    local function Set(row, field, value)
        if S.reviewPrivacy or not row.channel then return end
        local ok, why = CC.SetChannel(row.channel.key, field, value, row.channel.label)
        if not ok and why == "full" then R.Print("TwichUI keeps choices for at most %d channels.", CC.MAX_CHANNELS) end
        S.Refresh()
    end
    local function Row(index)
        if rows[index] then return rows[index] end
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(width - 28, 44)
        U.Place(C.Divider(w.ctx, row), row, 0, 0, width - 28, 1)
        row.name = U.Text(row, "", "body", 0, 6, nameWidth - 10)
        row.status = U.Text(row, "", "caption", 0, 25, nameWidth - 10)
        row.name:SetMaxLines(1); row.status:SetMaxLines(1)
        row.on = U.Place(C.Check(w.ctx, row, "", false, function(on) Set(row, "on", on) end, true, { compact = true, externalState = true }),
            row, nameWidth, 10, 42, 24)
        row.filters = {}
        for i, category in ipairs(categories) do
            local key = category.key
            local check = C.Check(w.ctx, row, "", false, function(on) Set(row, key, on) end, false, { compact = true, externalState = true })
            U.Place(check, row, nameWidth + onWidth + (i - 1) * cell, 10, 24, 24)
            H.Tip(w, check, category.label, category.text)
            row.filters[key] = check
        end
        row.rules = U.Text(row, "", "body", width - 28 - rulesWidth, 12, rulesWidth)
        rows[index] = row
        return row
    end
    local reset = U.Button(panel, "Restore recommended channels", 14, 0, 260, function()
        H.Confirm("CHAT_CHANNEL_RESET", "Restore General and Trade with the spam and repeat filters, and forget other channels' choices? Your own filters are kept.",
            function() CC.ResetChannels(); S.Refresh() end, "Restore")
    end)
    U.OnRefresh(w, function()
        local list, rules = CC.KnownChannels(), CC.Rules()
        empty:SetShown(#list == 0)
        for index, channel in ipairs(list) do
            local row = Row(index)
            row.channel = channel
            local choice = channel.choice or {}
            row.name:SetText(Plain(channel.label))
            row.status:SetText(channel.joined and (channel.number and "/" .. channel.number .. " · joined" or "Joined") or "Not joined · choice kept")
            row.on:SetValue(choice.on == true)
            for key, check in pairs(row.filters) do
                check:SetValue(choice[key] == true)
                check:SetEnabled(choice.on == true)
            end
            local count = 0
            for _, rule in ipairs(rules) do if rule.enabled and (rule.all or rule.channels[channel.key]) then count = count + 1 end end
            row.rules:SetText(tostring(count))
            U.Place(row, panel, 14, 68 + (index - 1) * 46)
            row:Show()
        end
        for i = #list + 1, #rows do rows[i].channel = nil; rows[i]:Hide() end
        local y = 68 + math.max(1, #list) * 46 + 10
        U.Place(reset, panel, 14, y)
        reset:SetEnabled(CC.Customized())
        panel:SetHeight(y + 46); w:SetHeight(y + 50)
    end)
    -- joining and leaving channels redraws the matrix, only while it is on screen
    local events = CreateFrame("Frame", nil, panel)
    events:SetScript("OnEvent", function() w:Refresh() end)
    local names = { "CHANNEL_UI_UPDATE", "CHANNEL_LEFT", "CHAT_MSG_CHANNEL_NOTICE", "ZONE_CHANGED_NEW_AREA" }
    w:HookScript("OnShow", function() for _, e in ipairs(names) do events:RegisterEvent(e) end end)
    w:HookScript("OnHide", function() events:UnregisterAllEvents() end)
end)

---------------------------------------------------------------------------
-- Your filters: an ordered library beside one editor
---------------------------------------------------------------------------
-- The reorder list proposes a whole new order; find the one move it stands for.
local function FindMove(before, after)
    if #before ~= #after then return end
    local first
    for i, item in ipairs(before) do
        if item.id ~= after[i].id then first = i; break end
    end
    if not first then return end
    local function Matches(from, to)
        local copy = {}
        for i, item in ipairs(before) do copy[i] = item.id end
        table.insert(copy, to, table.remove(copy, from))
        for i, id in ipairs(copy) do if id ~= after[i].id then return false end end
        return true
    end
    for i = first + 1, #before do
        if after[i].id == before[first].id and Matches(first, i) then return first, i end
        if before[i].id == after[first].id and Matches(i, first) then return i, first end
    end
end

S.Register("chatCleanRules", function(w)
    w.hasWorkspace = true
    local CC = R.ChatClean
    local width = w.width
    local listWidth = math.floor(width * .48)
    local editWidth = width - listWidth - 14
    local generation = R.Profiles.Generation()
    local selected, mode, channels, reviewSample = nil, "contains", {}, nil
    local height = 560

    local library = U.Panel(w, 0, 0, listWidth, height)
    U.Section(library, "Your filters, checked in order", 14, 10, listWidth - 150)
    local summary = U.Text(library, "", "caption", listWidth - 120, 14, 106)
    summary:SetJustifyH("RIGHT")
    local empty = U.Text(library, "No filters yet. Write one on the right.", "supporting", 14, 52, listWidth - 28)
    local scroll, content = C.Scroll(w.ctx, library)
    U.Place(scroll, library, 14, 46, listWidth - 28, height - 60)
    content:SetWidth(listWidth - 28)

    local editor = U.Panel(w, listWidth + 14, 0, editWidth, height)
    local heading = U.Section(editor, "New filter", 14, 10, editWidth - 28)
    local inner = editWidth - 28
    U.Text(editor, "Text to hide", "controlLabel", 14, 44, inner)
    local pattern = U.Place(C.Input(w.ctx, editor, inner, ""), editor, 14, 66)
    local modeChoice, modeHint, matchCase, all, channelBoxes, problem, nameBox, test, testResult
    local function PaintEditor()
        modeHint:SetText(MODE_HINT[mode])
        matchCase:SetShown(mode ~= "pattern")
        local known = CC.KnownChannels()
        local columns = 3
        local shown = 0
        for index, channel in ipairs(known) do
            if index > 12 then break end
            local box = channelBoxes[index]
            if not box then
                box = C.Check(w.ctx, editor, " ", false, function(on)
                    local key = channelBoxes[index].key
                    if key then channels[key] = on or nil; PaintEditor() end
                end, false, { compact = true, externalState = true })
                box.label = U.Text(editor, "", "body", 0, 0, inner / columns - 34)
                box.label:SetMaxLines(1)
                local col, line = (index - 1) % columns, math.floor((index - 1) / columns)
                U.Place(box, editor, 14 + col * (inner / columns), 270 + line * 28, 22, 22)
                U.Place(box.label, editor, 42 + col * (inner / columns), 273 + line * 28, inner / columns - 34)
                channelBoxes[index] = box
            end
            box.key = channel.key
            box.label:SetText(Plain(channel.label))
            box:SetValue(channels[channel.key] == true)
            box:SetShown(not all:GetValue()); box.label:SetShown(not all:GetValue())
            shown = index
        end
        for i = shown + 1, #channelBoxes do channelBoxes[i].key = nil; channelBoxes[i]:Hide(); channelBoxes[i].label:Hide() end
    end
    modeChoice = U.Place(C.Dropdown(w.ctx, editor, 220, MODES, "contains", function(value) mode = value; PaintEditor() end), editor, 14, 108)
    matchCase = U.Place(C.Check(w.ctx, editor, "Match case", false, nil, false), editor, 246, 110, inner - 232, 27)
    modeHint = U.Text(editor, "", "caption", 14, 144, inner)
    U.Text(editor, "Name (optional)", "controlLabel", 14, 168, inner)
    nameBox = U.Place(C.Input(w.ctx, editor, inner, ""), editor, 14, 190)
    all = U.Place(C.Check(w.ctx, editor, "All cleaned channels", true, function() PaintEditor() end, false), editor, 14, 232, inner, 27)
    channelBoxes = {}
    problem = U.Text(editor, "", "caption", 14, 416, inner)
    problem:SetMaxLines(2)

    local function Load(id)
        local rule = id and CC.Rule(id)
        selected = rule and rule.id
        mode = rule and rule.mode or "contains"
        channels = {}
        for key in pairs(rule and rule.channels or {}) do channels[key] = true end
        heading:SetText(rule and "Edit filter" or "New filter")
        pattern:SetText(rule and rule.text or ""); nameBox:SetText(rule and rule.name or "")
        modeChoice:SetValue(mode)
        matchCase:SetValue(rule and rule.case or false)
        all:SetValue(not rule or rule.all)
        problem:SetText("")
        PaintEditor()
    end
    local function Save(force)
        if reviewSample or S.reviewPrivacy then return end
        local old = selected and CC.Rule(selected)
        local fields = { name = nameBox:GetText(), text = pattern:GetText(), mode = mode, case = matchCase:GetValue(),
            enabled = not old or old.enabled, all = all:GetValue(), channels = channels }
        local ok, result, code
        if old then ok, result, code = CC.UpdateRule(old.id, fields, force) else ok, result, code = CC.AddRule(fields, force) end
        if ok then
            Load(result); problem:SetText("Saved."); S.Refresh()
        else
            problem:SetText(tostring(result or "Could not save that filter."))
            if code and not force then H.Confirm("CHAT_RULE_WARNING", tostring(result), function() Save(true) end, "Save anyway") end
        end
    end
    U.Button(editor, "Save filter", 14, 452, 120, function() Save(false) end, "primary")
    U.Button(editor, "New", 142, 452, 70, function() Load(nil); S.Refresh() end)
    local remove = U.Button(editor, "Remove", 220, 452, 90, function()
        local id = selected
        if id and not S.reviewPrivacy then
            H.Confirm("CHAT_RULE_REMOVE", "Remove this filter?", function() CC.RemoveRule(id); Load(nil); S.Refresh() end)
        end
    end)
    test = U.Place(C.Input(w.ctx, editor, inner - 92, ""), editor, 14, 496)
    testResult = U.Text(editor, "Try a message against your saved filters", "caption", 14, 532, inner)
    testResult:SetMaxLines(1)
    local function Test()
        local key
        for _, channel in ipairs(CC.KnownChannels()) do
            if channel.choice and channel.choice.on and (all:GetValue() or channels[channel.key]) then key = channel; break end
        end
        if not key then testResult:SetText("Choose a channel to clean first."); return end
        local answer = CC.Test(test:GetText(), key.key)
        testResult:SetText(answer.hidden and ("Would hide in %s · %s"):format(Plain(key.label), Plain(answer.reason or ""))
            or ("Would show in %s"):format(Plain(key.label)))
    end
    U.Button(editor, "Try it", editWidth - 98, 496, 84, Test)

    local list, entries, signature
    list = C.ReorderList(w.ctx, content, listWidth - 28, {}, function(proposed)
        local from, to = FindMove(entries or {}, proposed)
        if from and not S.reviewPrivacy and not reviewSample then
            local id = entries[from].id
            for _ = 1, math.abs(to - from) do if not CC.MoveRule(id, to > from and 1 or -1) then break end end
        end
        signature = nil; S.Refresh()
    end, {
        editorWidth = 154,
        createEditor = function(cell)
            cell.edit = U.Button(cell, "Edit", 0, 4, 66, function()
                if cell.item and not cell.item.sample then Load(cell.item.id); S.Refresh() end
            end, nil, 26)
            cell.toggle = U.Button(cell, "", 72, 4, 82, function()
                if cell.item and not cell.item.sample and not S.reviewPrivacy then
                    H.Report(CC.SetRuleEnabled(cell.item.id, not cell.item.enabled))
                end
            end, nil, 26)
        end,
        bindEditor = function(cell, item)
            cell.item = item
            cell.edit:SetLabel(item.id == selected and "Editing" or "Edit")
            cell.toggle:SetLabel(item.enabled and "Turn off" or "Turn on")
            cell.edit:SetEnabled(not item.sample); cell.toggle:SetEnabled(not item.sample)
        end,
    })
    U.Place(list, content, 0, 0)
    local function Render()
        local rules = reviewSample or CC.Rules()
        local next, parts, on = {}, {}, 0
        for i, rule in ipairs(rules) do
            local label = Plain(CC.RuleName(rule))
            next[i] = { id = rule.id, label = label, enabled = rule.enabled, sample = reviewSample ~= nil }
            if rule.enabled then on = on + 1 end
            parts[i] = tostring(rule.id) .. label .. tostring(rule.enabled)
        end
        local key = table.concat(parts, "|") .. "/" .. tostring(selected)
        if key ~= signature then signature = key; entries = next; list:SetEntries(next) end
        content:SetHeight(math.max(1, list:GetHeight()))
        scroll:RequestLayout()
        empty:SetShown(#rules == 0)
        summary:SetText(reviewSample and "Sample" or ("%d · %d on"):format(#rules, on))
        remove:SetEnabled(selected ~= nil and CC.Rule(selected) ~= nil)
    end
    U.OnRefresh(w, function()
        if generation ~= R.Profiles.Generation() then generation = R.Profiles.Generation(); Load(nil) end
        if selected and not CC.Rule(selected) then Load(nil) end
        Render()
    end)
    Watched(w)
    local function ClearReview()
        list:EndDrag(false)
        if reviewSample then reviewSample, signature = nil, nil; Render() end
        return true
    end
    w.review.drag = function()
        if #CC.Rules() < 2 or S.reviewPrivacy then
            reviewSample = {
                { id = "review-1", name = "Boost advertisements", text = "boost", mode = "contains", enabled = true },
                { id = "review-2", name = "Guild recruitment", text = "Guild * recruiting", mode = "wildcard", enabled = true },
                { id = "review-3", name = "Sale offers", text = "WTS", mode = "contains", enabled = false },
            }
            signature = nil; Render()
        end
        S.Reveal(list.rows[1])
        return list:BeginDrag(1) and list:MoveDrag(2, true)
    end
    w.review.dragClear = ClearReview
    w:HookScript("OnHide", ClearReview)
    function w:ReorderReviewDetails()
        local details = list:ReviewDetails()
        details.sample = reviewSample ~= nil
        local ids = {}
        for i, rule in ipairs(CC.Rules()) do ids[i] = tostring(rule.id) end
        details.savedOrder = table.concat(ids, ",")
        return details
    end
    Load(nil)
    w:SetHeight(height + 4)
end)

---------------------------------------------------------------------------
-- Live view: what is hidden while this is open. Nothing is kept once it closes.
---------------------------------------------------------------------------
S.Register("chatCleanLive", function(w)
    w.hasWorkspace = true
    local CC = R.ChatClean
    local width = w.width
    local left = math.floor(width * .34)
    local right = width - left - 14
    local height = 560
    local selected
    local tester = U.Panel(w, 0, 0, left, height)
    U.Section(tester, "Try a message", 14, 10, left - 28)
    local options = {}
    for _, channel in ipairs(CC.KnownChannels()) do
        options[#options + 1] = { value = channel.key, label = Plain(channel.label) }
        if not selected and channel.choice and channel.choice.on then selected = channel.key end
    end
    selected = selected or options[1] and options[1].value
    U.Place(C.Dropdown(w.ctx, tester, left - 28, function()
        local list = {}
        for _, channel in ipairs(CC.KnownChannels()) do list[#list + 1] = { value = channel.key, label = Plain(channel.label) } end
        return list
    end, selected, function(value) selected = value end), tester, 14, 46)
    local input = U.Place(C.Input(w.ctx, tester, left - 28, ""), tester, 14, 88)
    input:SetMaxLetters(255)
    local result = U.Text(tester, "Checked here only; nothing is sent.", "body", 14, 172, left - 28)
    local function Test()
        if not selected then result:SetText("No channel to try it in yet."); return end
        if input:GetText():match("^%s*$") then result:SetText("Type a message to try."); return end
        local answer = CC.Test(input:GetText(), selected)
        if not answer.cleaned then result:SetText("Would show: this channel isn't cleaned.")
        elseif answer.hidden then result:SetText("Would hide · " .. Plain(answer.reason or "") .. (answer.enabled and "" or " (once cleaning is on)"))
        else result:SetText("Would show: no filter matches.") end
    end
    input:SetScript("OnEnterPressed", function(self) Test(); self:ClearFocus() end)
    U.Button(tester, "Try it", 14, 128, 110, Test, "primary")
    local stats = U.Text(tester, "", "supporting", 14, 250, left - 28)

    local entries, paused = {}, false
    local feed = U.Panel(w, left + 14, 0, right, height)
    U.Section(feed, "Hidden while this view is open", 14, 10, right - 220)
    local empty = U.Text(feed, "Nothing hidden since you opened this view.", "supporting", 14, 52, right - 28)
    local scroll, content = C.Scroll(w.ctx, feed)
    U.Place(scroll, feed, 14, 48, right - 28, height - 62)
    content:SetWidth(right - 44)
    local rows, pause = {}, nil
    local function Capture(entry)
        if paused or S.reviewPrivacy or S.Selected() ~= "chatCleanLive" or not S.IsShown() then return end
        local sender = type(entry.sender) == "string" and entry.sender or ""
        if Ambiguate then sender = Ambiguate(sender, "none") or sender end
        table.insert(entries, 1, { time = date("%H:%M", entry.when or time()), channel = Plain(entry.channel or "?"),
            sender = Plain(sender), text = Plain(entry.text or ""),
            reason = Plain((entry.kind == "rule" and "Your filter: " or "") .. (entry.reason or "")) })
        entries[101] = nil
        S.Refresh()
    end
    local function Start() if not paused and not S.reviewPrivacy then CC.SetCapture(Capture) end end
    pause = U.Button(feed, "Pause", right - 196, 6, 90, function()
        paused = not paused
        if paused then CC.SetCapture(nil) else Start() end
        pause:SetLabel(paused and "Resume" or "Pause")
    end, nil, 28)
    U.Button(feed, "Clear", right - 100, 6, 86, function() wipe(entries); S.Refresh() end, nil, 28)
    U.OnRefresh(w, function()
        local v = CC.Stats()
        stats:SetText(("This session: %d checked, %d hidden"):format(v.checked or 0, v.hidden or 0))
        empty:SetShown(#entries == 0)
        empty:SetText(not CC.Enabled() and "Chat cleaning is off, so nothing is hidden." or paused and "Paused." or "Nothing hidden since you opened this view.")
        for i, entry in ipairs(entries) do
            local row = rows[i]
            if not row then
                row = CreateFrame("Frame", nil, content)
                row:SetSize(right - 44, 46)
                row.head = U.Text(row, "", "caption", 0, 4, right - 44)
                row.text = U.Text(row, "", "body", 0, 24, right - 44)
                row.head:SetMaxLines(1); row.text:SetMaxLines(1)
                row:EnableMouse(true)
                H.Tip(w, row, function() return row.entry and row.entry.channel end, function() return row.entry and row.entry.text end)
                rows[i] = row
            end
            row.entry = entry
            row.head:SetText(("%s  ·  %s  ·  %s  ·  %s"):format(entry.time, entry.channel, entry.sender, entry.reason))
            row.text:SetText(entry.text)
            U.Place(row, content, 0, (i - 1) * 50); row:Show()
        end
        for i = #entries + 1, #rows do rows[i].entry = nil; rows[i]:Hide() end
        content:SetHeight(math.max(1, #entries * 50)); scroll:RequestLayout()
    end)
    w:HookScript("OnShow", Start)
    w:HookScript("OnHide", function() CC.SetCapture(nil); wipe(entries); paused = false; pause:SetLabel("Pause") end)
    w:SetHeight(height + 4)
end)

---------------------------------------------------------------------------
-- Hazard alerts
---------------------------------------------------------------------------
local TEST_WORDS = {
    none = "That category's sound is set to None.",
    missing = "That sound isn't available, so nothing played.",
    unavailable = "The game offers no way to play it right now.",
    refused = "The game refused to play that sound.",
}

S.Register("hazard", function(w)
    w.hasWorkspace = true
    local HZ = R.Hazard
    local used = {}
    HZ.Subscribe(function() if S.IsShown() and S.Selected() == "hazard" then S.Refresh() end end)
    local head = H.Card(w, w, "Hazard alerts", w.width, used)
    head.Add("hazardAlerts", { label = "Play sounds for the auras I list", controlWidth = 64 })
    for _, row in ipairs(K.pages.hazard.rows) do
        if row.id == "hazard:state" then head.Add(row.id) end
    end
    head.Add("hazardChannel", { label = "Volume follows" })
    local count = #HZ.CATEGORIES
    local width = H.ColumnWidth(w, count)
    local cards = {}
    for index, category in ipairs(HZ.CATEGORIES) do
        local key, label, meaning = category[1], category[2], category[3]
        local cap = key:sub(1, 1):upper() .. key:sub(2)
        local card = H.Card(w, w, label .. " alerts", width, used)
        card.Add("hazard" .. cap .. "On", { label = "Enabled" })
        card.Add("hazard" .. cap .. "Sound", { label = "Sound", stacked = true })
        local row = CreateFrame("Frame", nil, card.frame)
        row:SetSize(card.inner, 32)
        local play = U.Button(row, "Play sample", 0, 0, card.inner, function()
            local ok, why = R.HazardAlerts.TestSound(key)
            if not ok then R.Print(TEST_WORDS[why] or "Nothing played.") end
        end)
        H.Tip(w, play, label, meaning .. " The sample follows the chosen volume channel.")
        card.Block(row, 32)
        -- the page's own test button is the sample button above
        for _, found in ipairs(K.pages.hazard.rows) do
            if found.kind == "button" and found:GetName() == label .. " test" then used[found.id] = true; w.focus[found.id] = play end
        end
        card.column = index
        cards[#cards + 1] = card
    end
    local rules = U.Panel(w, 0, 0, w.width, 62)
    local ruleText = U.Text(rules, "", "body", 14, 22, w.width - 260)
    U.Button(rules, "Edit aura rules", w.width - 214, 15, 200, function() U.Go("hazardRules") end, "primary")
    local rest = H.Card(w, w, "Built-in rules and reset", w.width, used)
    for _, id in ipairs(H.Rest("hazard", used)) do rest.Add(id) end
    U.OnRefresh(w, function()
        local y = head.layout()
        U.Place(head.frame, w, 0, 0)
        y = H.Columns(w, cards, y + 14, count)
        U.Place(rules, w, 0, y)
        local on = 0
        for _, rule in ipairs(HZ.List()) do if rule.enabled then on = on + 1 end end
        ruleText:SetText(("Your aura rules: %d, %d on"):format(#HZ.List(), on))
        y = y + 76
        U.Place(rest.frame, w, 0, y)
        w:SetHeight(y + rest.layout() + 4)
    end)
end)
