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
                -- a tile holds a line per channel: a long list of filter names would push the last channels out of sight
                local used = #filters == #CC.CATEGORIES and "every built-in filter"
                    or #filters > 2 and ("%d of %d built-in filters"):format(#filters, #CC.CATEGORIES)
                    or #filters > 0 and table.concat(filters, ", ") or "your filters only"
                names[#names + 1] = Plain(channel.label) .. "  ·  " .. used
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
    U.Text(panel, "Clean turns a channel's filtering on. Each tick hides that kind of message there. Hover a heading for what it catches.",
        "supporting", 14, 38, width - 28):SetMaxLines(1)
    U.Text(panel, "Channel", "caption", 14, 66, nameWidth)
    U.Text(panel, "Clean", "caption", 14 + nameWidth, 66, onWidth)
    for index, category in ipairs(categories) do
        local x = 14 + nameWidth + onWidth + (index - 1) * cell
        local header = CreateFrame("Frame", nil, panel)
        U.Place(header, panel, x, 60, cell - 4, 24)
        local text = U.Text(header, category.short or category.label, "caption", 0, 6, cell - 4)
        text:SetMaxLines(1)
        header:EnableMouse(true)
        H.Tip(w, header, category.label, category.text)
    end
    U.Text(panel, "Own filters", "caption", width - 14 - rulesWidth, 66, rulesWidth)
    local empty = U.Text(panel, "Channels appear here as you join them.", "supporting", 14, 96, width - 28)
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
            U.Place(row, panel, 14, 88 + (index - 1) * 46)
            row:Show()
        end
        for i = #list + 1, #rows do rows[i].channel = nil; rows[i]:Hide() end
        local y = 88 + math.max(1, #list) * 46 + 10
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
-- Your filters: the shared rule library and header beside one filter's settings. A filter is a piece of text, not
-- a set of conditions, so it takes the editor without the condition tree.
---------------------------------------------------------------------------
S.Register("chatCleanRules", function(w)
    w.hasWorkspace = true
    local CC, E = R.ChatClean, U.RuleEditor
    local HEIGHT = 620
    local MODE_SHORT = { contains = "Contains the text", wildcard = "Wildcard", pattern = "Lua pattern" }
    local samples = {
        { id = "review-1", name = "Boost advertisements", text = "boost", mode = "contains", enabled = true, all = true, channels = {} },
        { id = "review-2", name = "Guild recruitment", text = "Guild * recruiting", mode = "wildcard", enabled = true, all = true, channels = {} },
        { id = "review-3", name = "Sale offers", text = "WTS", mode = "contains", enabled = false, all = true, channels = {} },
    }
    local sampled, force = false, false
    local session, ws, tryText, tryWords = nil, nil, "", nil
    local function Sample() return S.reviewPrivacy == true or sampled end
    local function List() return Sample() and samples or CC.Rules() end
    local function Load(id)
        for _, rule in ipairs(List()) do
            if rule.id == id then
                return { id = rule.id, name = rule.name or "", text = rule.text or "", mode = rule.mode, case = rule.case == true,
                    enabled = rule.enabled == true, all = rule.all ~= false, channels = E.Copy(rule.channels or {}) }
            end
        end
    end
    session = E.Session(w, { noun = "filter", load = Load,
        writable = function() return not Sample() and R.Profiles.Available() end,
        first = function() local rule = List()[1]; return rule and rule.id end,
        store = function(id, value, base, isNew)
            if not isNew and not E.Same(Load(id), base) then return false, "This filter changed elsewhere. Discard, then edit it again." end
            local ok, result, code
            if isNew then ok, result, code = CC.AddRule(value, force) else ok, result, code = CC.UpdateRule(id, value, force) end
            if ok then return true, result end
            -- A filter that would hide a lot is saved only after the warning is accepted.
            if code and not force then
                local revision = session.draft:Revision()
                H.Confirm("CHAT_RULE_WARNING", tostring(result), function()
                    if revision ~= session.draft:Revision() then return end
                    force = true; session:Save(); force = false
                end, "Save anyway")
            end
            return false, result or "Could not save that filter."
        end })
    local function Draft() return session:Value() end
    local function Get(field) return function() local rule = Draft(); return rule and rule[field] end end
    local function Set(field, tag) return function(value) return session:Edit(function(rule) rule[field] = value end, tag) end end
    local function Can() return session:Editable() end
    local function Name(rule)
        if rule.name and rule.name:find("%S") then return Plain(rule.name) end
        if not rule.text:find("%S") then return "New filter" end
        return Plain(CC.RuleName({ text = rule.text, mode = rule.mode, case = rule.case, all = rule.all, channels = rule.channels }))
    end
    local function Duplicate()
        local copy = E.Copy(Draft())
        copy.id, copy.enabled = nil, false
        session:Navigate(function() session:OpenNew(copy) end)
    end
    local function Remove()
        local id = session:Id()
        U.Confirm(w, "Remove this filter?", function()
            if session:Id() ~= id then return end
            session:Close(); session:Say(CC.RemoveRule(id), "That filter is gone.")
        end, { title = "Remove filter", accept = "Remove" })
    end
    local function Menu()
        local can = Can() and session:Id() ~= nil
        return { { label = "Duplicate as new draft", disabled = not can, action = Duplicate },
            { label = "Remove filter", destructive = true, disabled = not can, action = Remove } }
    end
    local function Items()
        local out = {}
        for _, saved in ipairs(List()) do
            local mine = saved.id == session:Id()
            local rule = mine and Draft() or saved
            out[#out + 1] = { id = saved.id, name = mine and Name(rule) or Plain(CC.RuleName(saved)), enabled = rule.enabled == true, selected = mine,
                locked = Sample(), detail = MODE_SHORT[rule.mode] }
        end
        if Draft() and session.draft:IsNew() then
            out[#out + 1] = { id = "draft", name = Name(Draft()), enabled = Draft().enabled, selected = true, fixed = true, locked = true,
                detail = "Unsaved draft", tone = "accentText" }
        end
        return out
    end

    -- Channels are chosen in place; each chip is one channel you have joined or cleaned.
    local function ChannelGrid(parent, width)
        local grid = C.Frame(w.ctx, "Frame", parent); grid:SetSize(width, 30)
        local columns = math.max(2, math.floor(width / 190))
        local cell = math.floor((width - (columns - 1) * 6) / columns)
        local chips, tall = {}, 30
        function grid.Update()
            local known = CC.KnownChannels()
            for index, channel in ipairs(known) do
                local chip = chips[index]
                if not chip then
                    chip = U.Button(grid, "", 0, 0, cell, function(self)
                        local key = chips[index].key
                        session:Edit(function(rule) rule.channels[key] = not rule.channels[key] or nil end)
                    end, "secondary", 28)
                    U.Place(chip, grid, ((index - 1) % columns) * (cell + 6), math.floor((index - 1) / columns) * 34, cell, 28)
                    H.Tip(w, chip, function() return chip.words end, "Click to choose or remove this channel.")
                    chips[index] = chip
                end
                chip.key, chip.words = channel.key, Plain(channel.label)
                chip:SetLabel(chip.words); chip:SetSelected(Draft().channels[channel.key] == true); chip:SetEnabled(Can()); chip:Show()
            end
            for i = #known + 1, #chips do chips[i]:Hide() end
            tall = math.max(1, math.ceil(#known / columns)) * 34
            grid:SetHeight(tall)
        end
        function grid.Height() return tall end
        return grid
    end
    -- Reads the filters as they are saved, in the first cleaned channel this filter applies to.
    local function Try()
        local rule, target = Draft(), nil
        for _, channel in ipairs(CC.KnownChannels()) do
            if channel.choice and channel.choice.on and (rule.all or rule.channels[channel.key]) then target = channel; break end
        end
        if not target then tryWords = "Choose a channel to clean first."
        elseif not tryText:find("%S") then tryWords = "Type a message to try."
        else
            local answer = CC.Test(tryText, target.key)
            tryWords = answer.hidden and ("Would hide in %s · %s"):format(Plain(target.label), Plain(answer.reason or ""))
                or ("Would show in %s"):format(Plain(target.label))
        end
        w:Refresh()
    end

    ws = E.Workspace(w, w.width, HEIGHT, w, { noun = "filter", empty = "Choose a filter, or create one to begin.",
        present = function() return Draft() ~= nil end,
        shelf = { title = "Your filters", noun = "filter", icons = false, items = Items, empty = "No filters yet. Create one to begin.",
            create = { label = "+ New filter", click = function()
                if Sample() then return end
                session:Navigate(function()
                    session:OpenNew({ name = "", text = "", mode = "contains", case = false, enabled = true, all = true, channels = {} })
                end)
            end },
            select = function(id) session:Choose(id) end,
            toggle = function(id, on)
                if id == session:Id() then Set("enabled")(on) elseif not Sample() then session:Say(CC.SetRuleEnabled(id, on)) end
            end,
            menu = Menu,
            prepareMenu = function(id, open)
                if id == session:Id() then open() else session:Navigate(function() session:Open(id); w:Refresh(); open() end) end
            end,
            canMove = function() return not Sample() and not (Draft() and session.draft:IsNew()) end,
            move = function(id, position)
                local _, at = CC.Rule(id)
                if Sample() or not at then return end
                for _ = 1, math.abs(position - at) do if not CC.MoveRule(id, position > at and 1 or -1) then break end end
                session:Say(true)
            end },
        header = { noun = "filter", name = function() local rule = Draft(); return rule and Name(rule) end, rawName = Get("name"),
            detail = function()
                local rule, count = Draft(), 0
                for _ in pairs(rule.channels) do count = count + 1 end
                return MODE_SHORT[rule.mode] .. " · " .. (rule.all and "every cleaned channel" or count == 1 and "1 channel" or count .. " channels")
            end,
            -- The name is optional: without one, a filter is listed by its text.
            rename = function(text) return Set("name")(text) end,
            enabled = Get("enabled"), toggle = Set("enabled"), canEdit = Can, menu = Menu },
        panels = { { key = "filter", label = "Filter", build = function(host, pw, ph)
            local form = E.Form(host, pw, ph)
            form:Heading("What to hide")
            form:Input("Text to hide", Get("text"), Set("text", "text"), { enabled = Can })
            form:Choice("How it is read", MODES, Get("mode"), Set("mode"), { enabled = Can })
            form:Note(function() return MODE_HINT[Draft().mode] end)
            form:Switch("Match upper and lower case", Get("case"), Set("case"), { enabled = Can, shown = function() return Draft().mode ~= "pattern" end })
            form:Heading("Where it applies")
            form:Switch("Every cleaned channel", Get("all"), Set("all"), { enabled = Can })
            local function Some() return Draft().all ~= true end
            local grid = ChannelGrid(form.content, form.body)
            form:Block(grid, grid.Height, { shown = Some, update = grid.Update })
            form:Heading("Try a message")
            form:Input("Message", function() return tryText end, function(text) tryText = text end)
            local row = C.Frame(w.ctx, "Frame", form.content); row:SetSize(form.body, 32)
            local try = U.Button(row, "Try it", 0, 0, 100, Try, "secondary", 32)
            E.Fit(try, 100)
            form:Block(row, 32)
            form:Note(function() return tryWords or "Checks your saved filters here only. Nothing is sent." end)
            return form
        end } },
        history = function() return session.draft:History() end,
        save = function() session:Save() end, discard = function() session:Discard() end, canSave = Can,
        status = function()
            local rule = Draft()
            return session:Status(rule and not rule.text:find("%S") and "Enter the text to hide" or nil)
        end,
    })
    U.Place(ws, w, 0, 0)
    session.commit = function() ws:Commit() end
    local function Refresh() session:Sync(); ws:Refresh() end
    U.OnRefresh(w, Refresh)
    Watched(w)
    local function ClearReview()
        ws.shelf:ClearDrag()
        if sampled then sampled = false; session:Close(); Refresh() end
        return true
    end
    w.review.drag = function()
        if not Sample() and #CC.Rules() < 2 then sampled = true; session:Close() end
        Refresh()
        return ws.shelf:ReviewDrag()
    end
    w.review.dragClear = ClearReview
    w:HookScript("OnHide", function() ws.shelf:ClearDrag(); sampled = false; tryWords = nil end)
    function w:ReorderReviewDetails()
        local details = ws.shelf:ReviewDetails()
        details.sample = Sample()
        local ids = {}
        for i, rule in ipairs(CC.Rules()) do ids[i] = tostring(rule.id) end
        details.savedOrder = table.concat(ids, ",")
        return details
    end
    w:SetHeight(HEIGHT); Refresh()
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
    local head = H.Card(w, w, "Hazard alerts", w.width, used, { art = "hazardGeneral" })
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
        local card = H.Card(w, w, label .. " alerts", width, used,
            { art = ({ high = "hazardFire", low = "hazardElectricity", fail = "hazardShadow" })[key] or "hazardGeneral",
                master = "hazard" .. cap .. "On" })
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
