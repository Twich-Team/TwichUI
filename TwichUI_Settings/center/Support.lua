-- Support Center workspace: Overview, Error Journal, Received Reports, Performance and Settings.
-- support/ owns the data; this only draws it. Every string that came from an error or another player is shown
-- with its escape characters neutralised.

local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components
local SP = R.Support
if not SP then return end
local P = SP.Report

local HEIGHT = 720
local ROWS = 9

local function Plain(v) return (tostring(v == nil and "" or v):gsub("|", "||")) end
local function Line1(v, max) return Plain((tostring(v or ""):gsub("%c", " "):sub(1, max or 140))) end
local function When(t)
    if not t or t <= 0 then return "not recorded" end
    return date("%b %d, %H:%M", t)
end
local function Short(name) return Plain(R.Share.Short(name)) end
local function Plural(n, one) return n == 1 and ("1 " .. one) or (n .. " " .. one .. "s") end

local TABS = { { value = "overview", label = "Overview" }, { value = "journal", label = "Error Journal" },
    { value = "received", label = "Received Reports" }, { value = "performance", label = "Performance" }, { value = "settings", label = "Settings" } }

S.Register("support", function(w)
    w.hasWorkspace = true
    local ctx, width = w.ctx, w.width
    local tab, views, painters = "overview", {}, {}
    local Refresh, Show

    local function Text(parent, text, role, x, y, wide, lines)
        local t = U.Text(parent, text, role, x, y, wide)
        if lines == 1 then t:SetWordWrap(false) elseif lines then t:SetMaxLines(lines) end
        return t
    end

    -- Selectable, read-only text in a scrolling area, set in the Design Studio's supporting type. The Design Studio
    -- has no multi-line text box, so this is a plain EditBox; its height is measured, as it doesn't size itself.
    local function ReadOnly(scroll, wide, escape)
        local content = scroll:GetScrollChild()
        local measure = C.Text(ctx, content, "supporting", "", "supportText")
        measure:SetPoint("TOPLEFT"); measure:SetWidth(wide); measure:SetJustifyH("LEFT"); measure:SetWordWrap(true)
        measure:SetAlpha(0)
        local edit = CreateFrame("EditBox", nil, content)
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetMaxLetters(0)
        edit:SetFont(measure:GetFont()); edit:SetTextColor(measure:GetTextColor())
        edit:SetPoint("TOPLEFT"); edit:SetWidth(wide); edit:SetJustifyH("LEFT")
        local fixed = ""
        edit:SetScript("OnEscapePressed", function(e) e:ClearFocus(); e:HighlightText(0, 0); if escape then escape() end end)
        edit:SetScript("OnTextChanged", function(e, user) if user then e:SetText(fixed); e:HighlightText() end end)
        function edit:Show_(text)
            fixed = text
            measure:SetText(text)
            local height = math.max(1, measure:GetStringHeight() + 24)
            content:SetSize(wide, height); self:SetHeight(height)
            self:SetText(text); self:SetCursorPosition(0); scroll:SetVerticalScroll(0)
        end
        return edit
    end

    -----------------------------------------------------------------------
    -- The copy box: the whole report, selected, for Ctrl+C
    -----------------------------------------------------------------------
    local copy
    local function Copy(title, body)
        if S.reviewPrivacy then return end
        if not copy then
            local mw, mh = math.min(680, width - 40), 480
            local modal = C.Modal(ctx, w, mw, mh, {})
            local head = Text(modal, "", "heading", 18, 16, mw - 36, 1)
            Text(modal, "Press Ctrl+C to copy, then paste it where you want it.", "note", 18, 44, mw - 36, 1)
            local scroll = C.Scroll(ctx, modal)
            U.Place(scroll, modal, 18, 72, mw - 52, mh - 134)
            local edit = ReadOnly(scroll, mw - 60, function() modal:Close() end)
            U.Button(modal, "Select all", 18, mh - 48, 130, function() edit:SetFocus(); edit:HighlightText() end)
            U.Button(modal, "Close", mw - 148, mh - 48, 130, function() modal:Close() end)
            copy = function(t, text)
                head:SetText(t)
                modal:Open()
                edit:Show_(Plain(text)); edit:SetFocus(); edit:HighlightText()
            end
        end
        copy(title, body)
    end

    local function View(key)
        local f = C.Frame(ctx, "Frame", w)
        U.Place(f, w, 0, 42, width, HEIGHT - 42)
        views[key] = f
        return f
    end
    local tabs = C.Tabs(ctx, w, width, TABS, "overview", function(value) Show(value) end)
    U.Place(tabs, w, 0, 0)

    -----------------------------------------------------------------------
    -- Overview
    -----------------------------------------------------------------------
    do
        local v = View("overview")
        local hero = U.Panel(v, 0, 10, width, 150)
        local art = U.Icon(hero, "troubleshooting", 22, 22, 72)
        local title = Text(hero, "", "title", 116, 30, width - 140, 1)
        local body = Text(hero, "", "body", 116, 64, width - 140, 3)
        local third = math.floor((width - 24) / 3)
        local function Card(i, heading, label, go)
            local p = U.Panel(v, (i - 1) * (third + 12), 172, third, 150)
            Text(p, heading, "sectionTitle", 16, 14, third - 32, 1)
            local value = Text(p, "", "body", 16, 44, third - 32, 3)
            U.Button(p, label, 16, 104, third - 32, go)
            return value
        end
        local incidents = Card(1, "Error journal", "Open the journal", function() Show("journal") end)
        local received = Card(2, "Received reports", "Open the inbox", function() Show("received") end)
        local recipient = Card(3, "Reports go to", "Reporting settings", function() Show("settings") end)
        U.Button(v, "Performance", 0, 336, 180, function() Show("performance") end)
        U.Button(v, "Raise a test error", 192, 336, 200, function()
            if S.reviewPrivacy then return end
            R.SettingsKit.CloseOptions()   -- so the notice is in view
            SP.RaiseTestError()
        end)
        painters.overview = function()
            local list = SP.Incidents()
            local unread, inbox = SP.Unread(), SP.InboxUnread()
            local capturing = SP.Get("capture") or SP.Get("others")
            local on = capturing and SP.source ~= "none"
            art:SetAlpha(on and 1 or .5)
            if not capturing then
                title:SetText("Error capture is off")
                body:SetText("Nothing is being recorded. Turn it on under Settings.")
            elseif SP.source == "none" then
                title:SetText("Error capture is limited")
                body:SetText(SP.grabber and "BugGrabber takes the game's errors and TwichUI couldn't listen to it, so only blocked actions are recorded."
                    or "TwichUI couldn't attach to the client's error window, so only blocked actions are recorded.")
            elseif #list == 0 then
                title:SetText("No errors captured")
                body:SetText("Capture is active" .. (SP.source == "buggrabber" and " (listening through BugGrabber)" or "")
                    .. ". This only means no " .. (SP.Get("others") and "" or "TwichUI ") .. "error has been recorded, not that every feature was checked.")
            else
                title:SetText(unread > 0 and Plural(unread, "new incident") or "Nothing new")
                body:SetText(Plural(#list, "incident") .. " kept. Capture is active"
                    .. (SP.source == "buggrabber" and " (listening through BugGrabber)." or "."))
            end
            local last
            for _, inc in ipairs(list) do if not last or inc.last > last.last then last = inc end end
            incidents:SetText(last and (Line1(last.feature, 40) .. "\nLast: " .. When(last.last)) or "Nothing recorded yet.")
            received:SetText(#SP.Inbox() == 0 and "No reports from other players." or (Plural(inbox, "unread report") .. ", " .. #SP.Inbox() .. " kept."))
            local to = SP.Recipient()
            recipient:SetText(to and (Short(to) .. "\nNothing is sent until you press Send.") or "No recipient chosen yet.")
        end
    end

    -----------------------------------------------------------------------
    -- A list with a details pane, shared by the journal and the inbox
    -----------------------------------------------------------------------
    local listW = math.floor(width * .42)
    local paneX, paneW = listW + 14, width - listW - 14
    local function List(v, top, paint, select, count, menu)
        local ROWS = count or ROWS
        local rows, scroll, entries = {}, 0, {}
        local holder = C.Frame(ctx, "Frame", v)
        U.Place(holder, v, 0, top, listW, ROWS * 62)
        local empty = Text(holder, "", "note", 14, 20, listW - 28, 6)
        for i = 1, ROWS do
            local row = U.QuietCard(holder, 0, (i - 1) * 62, listW, 58, function() if rows[i].entry then select(rows[i].entry) end end)
            if menu then
                row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                row:SetScript("OnClick", function(self, button)
                    if not self.entry then return end
                    if R.UIFeedback then R.UIFeedback.Play("select") end
                    if button == "RightButton" then menu(self, self.entry) else select(self.entry) end
                end)
            end
            row.title = Text(row, "", "controlLabel", 14, 8, listW - 110, 1)
            row.sub = Text(row, "", "supporting", 14, 32, listW - 28, 1)
            row.side = Text(row, "", "supporting", listW - 96, 8, 82, 1)
            row.side:SetJustifyH("RIGHT")
            rows[i] = row
        end
        local function Draw()
            scroll = math.max(0, math.min(scroll, #entries - ROWS))
            for i, row in ipairs(rows) do
                local e = entries[scroll + i]
                row.entry = e
                row:SetShown(e ~= nil)
                if e then paint(row, e) end
            end
        end
        holder:EnableMouseWheel(true)
        holder:SetScript("OnMouseWheel", function(_, delta) scroll = scroll - delta; Draw() end)
        return function(list, nothing)
            entries = list
            empty:SetShown(#list == 0); empty:SetText(nothing or "")
            Draw()
        end
    end

    -----------------------------------------------------------------------
    -- Error journal
    -----------------------------------------------------------------------
    do
        local v = View("journal")
        local selected, query, filter, technical = nil, "", "all", true
        local note, to, problem = "", "", nil
        local toFor, traceFor
        local search = C.Input(ctx, v, listW, "", function(value, _, user) if user then query = value:lower(); Refresh() end end)
        U.Place(search, v, 0, 10, listW); U.Hint(search, "Search feature or message")
        local filters = C.Segmented(ctx, v, listW, { { value = "all", label = "All" }, { value = "new", label = "New" }, { value = "other", label = "Other addons" },
            { value = "unclear", label = "Unclear" } }, "all", function(value) filter = value; Refresh() end)
        U.Place(filters, v, 0, 48)

        local pane = U.Panel(v, paneX, 10, paneW, HEIGHT - 62)
        local hint = Text(pane, "Choose an incident to see what happened.", "note", 18, 20, paneW - 36, 3)
        local body = C.Frame(ctx, "Frame", pane)
        body:SetAllPoints(pane)
        local inner = paneW - 36
        local half = math.floor((inner - 10) / 2)

        local function Selected() return selected and SP.Find(selected) end
        local function Choose(fp)
            selected, problem, note = fp, nil, ""
            SP.MarkRead(fp)
        end
        local function CopyReport(fp)
            local inc = SP.Find(fp)
            if inc then Copy("Error report", P.Format(P.Build(inc, fp == selected and note or nil))) end
        end
        -- One set of actions for an incident: the right-click menu on its row and the button beside its name
        local function Actions(fp)
            local inc = fp and SP.Find(fp)
            if not inc or S.reviewPrivacy then return {} end
            return {
                { label = "Copy report", action = function() CopyReport(fp) end },
                { label = inc.read and "Mark as new" or "Mark as read", action = function() SP.MarkRead(fp, not inc.read); Refresh() end },
                { label = SP.ignored[fp] and "Ignored this session" or "Ignore this session", disabled = SP.ignored[fp] == true,
                    action = function() SP.Ignore(fp); Refresh() end },
                { label = "Delete", destructive = true, action = function()
                    U.Confirm(w, "Delete this incident from the journal?", function() SP.Remove(fp); Refresh() end,
                        { title = "Delete incident", accept = "Delete" })
                end },
            }
        end

        -- What happened
        local title = Text(body, "", "title", 18, 16, inner - 40, 1)
        local moreMenu
        local moreButton = C.IconButton(ctx, body, 28, "overflow", "Actions", function() moreMenu:OpenMenu() end)
        U.Place(moreButton, body, paneW - 46, 14)
        moreMenu = C.ContextMenu(ctx, moreButton, 220, function() return Actions(selected) end)
        local summary = Text(body, "", "body", 18, 50, inner, 2)
        local FACTS = { "First seen", "Last seen", "Occurrences", "Source", "TwichUI", "Build" }
        local values = {}
        for i, label in ipairs(FACTS) do
            local x = 18 + ((i - 1) % 2) * (half + 10)
            local y = 96 + math.floor((i - 1) / 2) * 24
            Text(body, label, "note", x, y, 100, 1)
            values[i] = Text(body, "", "body", x + 104, y, half - 104, 1)
        end

        -- Sending it
        local rule = C.Divider(ctx, body); U.Place(rule, body, 18, 176, inner)
        Text(body, "Send this report", "sectionTitle", 18, 188, half, 1)
        local delivery = Text(body, "", "supporting", 28 + half, 192, half, 2)
        delivery:SetJustifyH("RIGHT")
        local noteBox = C.Input(ctx, body, inner, "", function(value, _, user) if user then note = value end end)
        U.Place(noteBox, body, 18, 224, inner); U.Hint(noteBox, "Add a short note about what you were doing (optional)")
        noteBox:SetMaxLetters(500)
        local toBox = C.Input(ctx, body, half, "", function(value, _, user) if user then to, problem = value, nil; Refresh() end end)
        U.Place(toBox, body, 18, 264, half); U.Hint(toBox, "Who to send it to")
        local remember = U.Button(body, "Remember as my recipient", 28 + half, 264, half, function()
            local ok, why = SP.SetRecipient(to)
            problem = not ok and why or nil
            if ok then toFor = nil end
            Refresh()
        end)
        local send = U.Button(body, "Send", 18, 304, half, function()
            if S.reviewPrivacy or not Selected() then return end
            local ok, why = SP.Send(selected, to, note)
            problem = not ok and why or nil
            Refresh()
        end, "primary")
        U.Button(body, "Copy report", 28 + half, 304, half, function() CopyReport(selected) end)
        Text(body, "Sends: the error and its stack, addon and game versions, times, counts, what TwichUI was doing just before, and your note. No chat, friends, settings or account details.",
            "note", 18, 344, inner, 2)

        -- The technical details, in their own scrolling box whose text can be selected and copied
        local rule2 = C.Divider(ctx, body); U.Place(rule2, body, 18, 394, inner)
        local toggle = C.Disclosure(ctx, body, half, "Technical details", technical, function(on) technical = on; Refresh() end)
        U.Place(toggle, body, 18, 404)
        local wellH = HEIGHT - 62 - 456
        local well = U.Panel(body, 18, 440, inner, wellH, "worked_iron")
        local scroll = C.Scroll(ctx, well)
        U.Place(scroll, well, 10, 8, inner - 34, wellH - 16)
        local trace = ReadOnly(scroll, inner - 44)
        local selectAll = U.Button(body, "Select all to copy", paneW - 18 - 190, 404, 190, function()
            trace:SetFocus(); trace:HighlightText()
        end, "secondary", 28)

        local clearAll = U.Button(v, "Clear all errors", 0, 0, listW, function()
            if S.reviewPrivacy then return end
            U.Confirm(w, "Remove every recorded incident from your journal? Received reports are kept.",
                function() selected = nil; SP.Clear(); Refresh() end, { title = "Clear all errors", accept = "Clear all" })
        end, "destructive")
        U.Place(clearAll, v, 0, HEIGHT - 84)

        local Fill = List(v, 86, function(row, inc)
            row.title:SetText(Line1(inc.feature, 60) .. (inc.ownership == "other" and " (other addon)" or ""))
            row.sub:SetText(Line1((inc.message:gsub("Interface[/\\]AddOns[/\\]", "")), 90))
            row.side:SetText((inc.read and "" or "New · ") .. "×" .. inc.count)
            row:SetSelected(inc.fp == selected)
        end, function(inc) Choose(inc.fp); Refresh() end, 8, function(row, inc)
            Choose(inc.fp); Refresh()
            row.menu = row.menu or C.ContextMenu(ctx, row, 220, function() return Actions(row.entry and row.entry.fp) end)
            row.menu:CloseMenu(); row.menu:OpenMenu()
        end)

        painters.journal = function()
            if SP.focus then
                selected, SP.focus, note, problem = SP.focus, nil, "", nil
                local inc = SP.Find(selected)
                if inc then inc.read = true end
            end
            local list = {}
            for _, inc in ipairs(SP.Incidents()) do
                if (filter == "all" or (filter == "new" and not inc.read) or (filter == "unclear" and inc.ownership == "unknown")
                    or (filter == "other" and inc.ownership == "other"))
                    and (query == "" or (inc.feature .. " " .. inc.message):lower():find(query, 1, true)) then
                    list[#list + 1] = inc
                end
            end
            table.sort(list, function(a, b) return a.last > b.last end)
            Fill(list, #SP.Incidents() == 0 and (SP.Get("others") and "Nothing has been recorded." or "Nothing has been recorded. Errors from TwichUI appear here.")
                or "Nothing matches.")
            clearAll:SetEnabled(#SP.Incidents() > 0 and not S.reviewPrivacy)
            local inc = Selected()
            hint:SetShown(not inc); body:SetShown(inc ~= nil)
            if not inc then traceFor = nil; return end
            title:SetText(Line1(inc.feature, 60))
            summary:SetText(Plain(P.Summary(inc)) .. (inc.ownership == "unknown" and " TwichUI was involved, but it isn't certain it caused this." or ""))
            local facts = { When(inc.first), When(inc.last), Plural(inc.count, "time") .. (inc.combat and ", first in combat" or ""),
                Plain(inc.file or inc.module or "") .. (inc.line and (":" .. inc.line) or ""),
                Plain(inc.version) .. (inc.addonVersion and (" (addon " .. Plain(inc.addonVersion) .. ")") or ""), Plain(inc.build) }
            for i, value in ipairs(values) do value:SetText(facts[i]) end

            local saved = SP.Recipient()
            if toFor ~= (selected .. "\1" .. (saved or "")) then
                toFor, to = selected .. "\1" .. (saved or ""), saved or ""
                toBox:SetText(to); noteBox:SetText(note)
            end
            local named = to:match("%S") ~= nil
            local d = SP.outgoing and SP.outgoing.fp == inc.fp and SP.outgoing or inc.delivery
            -- a send that was still open when the game closed was never confirmed
            if d and d ~= SP.outgoing and (d.stage == "sending" or d.stage == "waiting") then
                d = { stage = "failed", to = d.to, reason = "It was never confirmed." }
            end
            delivery:SetText(problem and Plain(problem) or (Plain(SP.DeliveryText(d)) .. (d and d.reason and ("\n" .. Plain(d.reason)) or "")))
            if d and d.stage == "delivered" then delivery:SetTextColor(.56, .72, .36)
            elseif problem or d and d.stage == "failed" then delivery:SetTextColor(.90, .68, .30)
            else delivery:SetTextColor(ctx:Color("supportText")) end
            local busy = SP.outgoing and (SP.outgoing.stage == "sending" or SP.outgoing.stage == "waiting")
            send:SetLabel(named and ("Send to " .. Short(to)) or "Send report")
            send:SetEnabled(named and not busy and not S.reviewPrivacy)
            remember:SetLabel(saved and to == saved and "Your recipient" or "Remember as my recipient")
            remember:SetEnabled(named and to ~= saved and not S.reviewPrivacy)

            well:SetShown(technical); selectAll:SetShown(technical)
            if technical then
                local text = Plain(inc.message) .. "\n\n" .. Plain(inc.stack or "No stack was available.")
                local key = selected .. "\1" .. text
                if traceFor ~= key then
                    traceFor = key
                    trace:ClearFocus(); trace:Show_(text)
                end
            end
        end
    end

    -----------------------------------------------------------------------
    -- Received reports
    -----------------------------------------------------------------------
    do
        local v = View("received")
        local selected, filter, index = nil, "open", 1
        local filters = C.Segmented(ctx, v, listW, { { value = "open", label = "Open" }, { value = "unread", label = "Unread" }, { value = "archived", label = "Archived" } },
            "open", function(value) filter, selected = value, nil; Refresh() end)
        U.Place(filters, v, 0, 10)
        local function Groups()
            return SP.InboxGroups(function(e)
                if filter == "archived" then return e.archived == true end
                return not e.archived and (filter ~= "unread" or not e.read)
            end)
        end
        local copyAll = U.Button(v, "Copy all as one report", 0, HEIGHT - 82, listW, function()
            local list = {}
            for _, g in ipairs(Groups()) do
                for _, e in ipairs(g.entries) do list[#list + 1] = { report = e.report, from = R.Share.Short(e.from) } end
            end
            if #list > 0 then Copy("Consolidated report", P.FormatAll(list)) end
        end)

        local pane = U.Panel(v, paneX, 10, paneW, HEIGHT - 62)
        local hint = Text(pane, "Reports other players send you arrive here.", "note", 18, 20, paneW - 36, 3)
        local body = C.Frame(ctx, "Frame", pane)
        body:SetAllPoints(pane)
        local title = Text(body, "", "title", 18, 14, paneW - 36, 1)
        local counts = Text(body, "", "body", 18, 48, paneW - 36, 2)
        local who = Text(body, "", "controlLabel", 18, 96, paneW - 36, 1)
        local facts = Text(body, "", "supporting", 18, 122, paneW - 36, 7)
        local half = math.floor((paneW - 46) / 2)
        local third = math.floor((paneW - 52) / 3)
        local shownGroup
        local function Entry() return shownGroup and shownGroup.entries[index] end
        local prev = U.Button(body, "‹ Previous report", 18, 240, half, function() index = index - 1; Refresh() end)
        local nxt = U.Button(body, "Next report ›", 28 + half, 240, half, function() index = index + 1; Refresh() end)
        U.Button(body, "Copy this report", 18, 280, half, function()
            local e = Entry()
            if e then Copy("Report from " .. Short(e.from), P.Format(e.report, R.Share.Short(e.from))) end
        end, "primary")
        U.Button(body, "Copy this problem", 28 + half, 280, half, function()
            if not shownGroup then return end
            local list = {}
            for _, e in ipairs(shownGroup.entries) do list[#list + 1] = { report = e.report, from = R.Share.Short(e.from) } end
            Copy("Every report of this problem", P.FormatAll(list))
        end)
        local read = U.Button(body, "Mark as unread", 18, 320, third, function()
            local e = Entry()
            if e then e.read = not e.read; SP.Changed("inbox") end
        end)
        local archive = U.Button(body, "Archive", 26 + third, 320, third, function()
            local e = Entry()
            if e then e.archived = not e.archived; SP.Changed("inbox") end
        end)
        U.Button(body, "Delete", 34 + third * 2, 320, third, function()
            local e = Entry()
            if e then U.Confirm(w, "Delete this report?", function() SP.RemoveReport(e) end, { title = "Delete report", accept = "Delete" }) end
        end, "destructive")
        local block = U.Button(body, "Stop accepting from this player", 18, 360, paneW - 36, function()
            local e, store = Entry(), SP.Store()
            if e and store then
                store.blocked[e.from] = not store.blocked[e.from] or nil
                SP.Changed("inbox")
            end
        end)
        local scroll = C.Scroll(ctx, body)
        U.Place(scroll, body, 18, 400, paneW - 52, HEIGHT - 62 - 412)
        local content = scroll:GetScrollChild()
        local trace = C.Text(ctx, content, "supporting", "", "supportText")
        trace:SetPoint("TOPLEFT"); trace:SetWidth(paneW - 60); trace:SetJustifyH("LEFT"); trace:SetWordWrap(true)

        local Fill = List(v, 48, function(row, g)
            local r = g.latest.report
            row.title:SetText(Line1(r.feature, 60))
            row.sub:SetText(Line1((g.reporterCount == 1 and R.Share.Short(g.latest.from) or (g.reporterCount .. " players")) .. " · " .. When(g.last), 90))
            row.side:SetText((g.unread > 0 and "New · " or "") .. "×" .. g.occurrences)
            row:SetSelected(g.fp == selected)
        end, function(g)
            selected, index = g.fp, #g.entries
            for _, e in ipairs(g.entries) do e.read = true end
            scroll:SetVerticalScroll(0)
            SP.Changed("inbox")
        end)

        painters.received = function()
            local groups = Groups()
            Fill(groups, not SP.Get("receive") and "You aren't accepting reports. Turn it on under Settings."
                or filter == "open" and "Nothing here. When a friend sends you an error report, it appears here." or "Nothing here.")
            shownGroup = nil
            for _, g in ipairs(groups) do if g.fp == selected then shownGroup = g end end
            hint:SetShown(not shownGroup); body:SetShown(shownGroup ~= nil)
            copyAll:SetEnabled(#groups > 0 and not S.reviewPrivacy)
            if not shownGroup then return end
            index = math.max(1, math.min(index, #shownGroup.entries))
            local e = Entry()
            local r = e.report
            title:SetText(Line1(r.feature, 60))
            counts:SetText(("%s, %s, %s in all."):format(Plural(shownGroup.reporterCount, "reporter"),
                Plural(shownGroup.submissions, "submission"), Plural(shownGroup.occurrences, "occurrence")))
            who:SetText(("Report %d of %d, from %s"):format(index, #shownGroup.entries, Short(e.from)))
            facts:SetText(table.concat({
                "Received " .. When(e.received),
                "TwichUI " .. Line1(r.version) .. "   Build " .. Line1(r.build),
                "Game " .. Line1(r.client),
                Plural(r.count, "occurrence") .. ", first " .. When(r.first) .. ", last " .. When(r.last),
                r.note and ("Note: " .. Line1(r.note, 300)) or "",
            }, "\n"))
            prev:SetShown(#shownGroup.entries > 1); nxt:SetShown(#shownGroup.entries > 1)
            prev:SetEnabled(index > 1); nxt:SetEnabled(index < #shownGroup.entries)
            read:SetLabel(e.read and "Mark as unread" or "Mark as read")
            archive:SetLabel(e.archived and "Restore" or "Archive")
            local store = SP.Store()
            block:SetLabel(store and store.blocked[e.from] and ("Accept from " .. Short(e.from) .. " again") or ("Stop accepting from " .. Short(e.from)))
            trace:SetText(Plain(r.message) .. "\n\n" .. Plain(r.stack or "No stack was available."))
            content:SetSize(paneW - 60, math.max(1, trace:GetStringHeight() + 8))
        end
    end

    -----------------------------------------------------------------------
    -- Performance: read when asked, never watched in the background
    -----------------------------------------------------------------------
    do
        local v = View("performance")
        local measured, session, ticker
        local ADDONS = { "!!!TwichUI", "TwichUI_Settings", "TwichUI_Workshop", "TwichUI_Fishing", "TwichUI_Layouts",
            "TwichUI_LayoutWizard", "TwichUI_Diagnostics", "TwichUI_NavData", "TwichUI_DeveloperLab", "TwichUI_TestLab" }
        local function Loaded(name)
            return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name)
        end
        local function Metric(name, key)
            local Pr, E = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
            if not (Pr and Pr.GetAddOnMetric and E and E[key]) then return nil end
            if Pr.IsEnabled and not Pr.IsEnabled() then return nil end
            local ok, value = pcall(Pr.GetAddOnMetric, name, E[key])
            return ok and type(value) == "number" and value or nil
        end
        local function Ms(v2) return v2 and ("%.3f ms"):format(v2) or "unavailable" end
        local function Measure()
            if UpdateAddOnMemoryUsage then pcall(UpdateAddOnMemoryUsage) end
            local rows, total = {}, 0
            for _, name in ipairs(ADDONS) do
                if Loaded(name) then
                    local kb = GetAddOnMemoryUsage and GetAddOnMemoryUsage(name) or nil
                    total = total + (kb or 0)
                    rows[#rows + 1] = { name = name, kb = kb, recent = Metric(name, "RecentAverageTime"),
                        average = Metric(name, "SessionAverageTime"), peak = Metric(name, "PeakTime"), slow = Metric(name, "CountTimeOver5Ms") }
                end
            end
            return { at = time(), rows = rows, total = total }
        end
        local function Summary()
            local out = { "## TwichUI performance summary", "TwichUI " .. SP.Version() .. ", game " .. SP.Client() }
            if measured then
                out[#out + 1] = "Measured " .. P.When(measured.at)
                for _, r in ipairs(measured.rows) do
                    out[#out + 1] = ("- %s: memory now %s; CPU per frame recent %s, session average %s, peak %s; frames over 5 ms this session %s"):format(
                        r.name, r.kb and ("%.0f KB"):format(r.kb) or "unavailable", Ms(r.recent), Ms(r.average), Ms(r.peak), r.slow and tostring(r.slow) or "unavailable")
                end
            end
            if session and session.done then
                out[#out + 1] = ("Sampled %d seconds: memory %.0f KB at the start, %.0f KB at the end, %.0f KB highest."):format(session.seconds, session.first, session.last, session.max)
            end
            local listeners = R.ListenerCounts and R.ListenerCounts({})
            if listeners then
                local events = 0
                for _ in pairs(listeners) do events = events + 1 end
                out[#out + 1] = "TwichUI core is listening to " .. events .. " game events."
            end
            return table.concat(out, "\n")
        end
        Text(v, "Read when you press Measure. Memory is what each TwichUI addon holds now. CPU figures come from the game's own addon profiler and show as unavailable when it doesn't offer them.",
            "note", 0, 10, width, 2)
        local heads = { { "Addon", 14, .34 }, { "Memory now", .36, .13 }, { "Recent", .49, .12 }, { "Session average", .61, .14 }, { "Peak", .75, .12 }, { "Over 5 ms", .87, .12 } }
        for _, h in ipairs(heads) do
            Text(v, h[1], "note", h[2] == 14 and 14 or math.floor(width * h[2]), 96, math.floor(width * h[3]), 1)
        end
        local lines = {}
        for i = 1, #ADDONS do
            local row = U.Panel(v, 0, 118 + (i - 1) * 34, width, 30)
            row.cells = {}
            for j, h in ipairs(heads) do
                row.cells[j] = Text(row, "", "body", h[2] == 14 and 14 or math.floor(width * h[2]), 7, math.floor(width * h[3]), 1)
            end
            lines[i] = row
        end
        local y = 118 + #ADDONS * 34 + 10
        local status = Text(v, "", "body", 0, y + 44, width, 2)
        local function Stop()
            if ticker then ticker:Cancel(); ticker = nil end
        end
        U.Button(v, "Measure now", 0, 48, 170, function() measured = Measure(); Refresh() end, "primary")
        local sample = U.Button(v, "Sample for 30 seconds", 182, 48, 220, function()
            if ticker then return end
            measured = Measure()
            session = { n = 0, seconds = 30, first = measured.total, last = measured.total, max = measured.total }
            ticker = C_Timer.NewTicker(3, function()
                if not v:IsVisible() then Stop(); session = nil; return end
                measured = Measure()
                session.n, session.last, session.max = session.n + 1, measured.total, math.max(session.max, measured.total)
                if session.n >= 10 then session.done = true; Stop() end
                Refresh()
            end, 10)
            Refresh()
        end)
        U.Button(v, "Copy summary", 414, 48, 170, function() Copy("Performance summary", Summary()) end)
        U.Button(v, "Full diagnostics", 596, 48, 190, function()
            if R.DiagnosticsLauncher then R.SettingsKit.CloseOptions(); R.DiagnosticsLauncher.Open() end
        end)
        v:HookScript("OnHide", function() Stop(); if session and not session.done then session = nil end end)
        painters.performance = function()
            sample:SetEnabled(ticker == nil)
            for i, row in ipairs(lines) do
                local r = measured and measured.rows[i]
                row:SetShown(r ~= nil)
                if r then
                    local cells = { r.name == "!!!TwichUI" and "TwichUI" or r.name, r.kb and ("%.0f KB"):format(r.kb) or "unavailable",
                        Ms(r.recent), Ms(r.average), Ms(r.peak), r.slow and tostring(r.slow) or "unavailable" }
                    for j, c in ipairs(row.cells) do c:SetText(cells[j]) end
                end
            end
            status:SetText(ticker and ("Sampling… " .. (session.n * 3) .. " of 30 seconds. Play as usual; leaving this tab stops it.")
                or session and session.done and ("Over 30 seconds, memory went from %.0f KB to %.0f KB (highest %.0f KB)."):format(session.first, session.last, session.max)
                or measured and ("Measured at " .. When(measured.at) .. ".") or "Nothing measured yet.")
        end
    end

    -----------------------------------------------------------------------
    -- Settings
    -----------------------------------------------------------------------
    do
        local v = View("settings")
        local half = math.floor((width - 14) / 2)
        local rows = SP.rows or {}
        local function Fields(panel, keys, y)
            for _, key in ipairs(keys) do
                if rows[key] then
                    local f, h = U.Field(panel, rows[key].id, 16, y, half - 32)
                    if f then y = y + h + 8 end
                end
            end
            return y
        end
        local left = U.Panel(v, 0, 10, half, 520)
        Text(left, "Who reports go to", "sectionTitle", 16, 14, half - 32, 1)
        local name = C.Input(ctx, left, half - 32, "", function() end)
        U.Place(name, left, 16, 44, half - 32); U.Hint(name, "First and last name")
        local result = Text(left, "", "supporting", 16, 120, half - 32, 3)
        local function Save(value)
            local ok, why = SP.SetRecipient(value)
            Refresh()
            if not ok then result:SetText(why) end
        end
        local third = math.floor((half - 48) / 3)
        U.Button(left, "Save", 16, 82, third, function() Save(name:GetText()) end, "primary")
        U.Button(left, "Use target", 24 + third, 82, third, function()
            local n = UnitExists("target") and UnitIsPlayer("target") and GetUnitName and GetUnitName("target", true)
            if n then Save(n) else result:SetText("Target a player first.") end
        end)
        U.Button(left, "Remove", 32 + third * 2, 82, third, function() Save(nil) end)
        local under = Fields(left, { "capture", "others", "keep", "receive" }, 180)
        U.Button(left, "Clear history", 16, under + 4, half - 32, function()
            U.Confirm(w, "Remove every recorded incident from your journal? Received reports are kept.", SP.Clear, { title = "Clear history", accept = "Clear" })
        end, "destructive")
        Text(left, "History and the recipient are kept for the whole account. Changing profiles doesn't touch them.", "note", 16, under + 46, half - 32, 3)
        local right = U.Panel(v, half + 14, 10, half, 520)
        Text(right, "Notifications", "sectionTitle", 16, 14, half - 32, 1)
        Fields(right, { "notify", "combat", "place", "sound", "soundName", "test", "mute" }, 46)
        local shownFor
        painters.settings = function()
            local to = SP.Recipient()
            if shownFor ~= (to or "") then shownFor = to or ""; name:SetText(to or "") end
            result:SetText(to and ("Send reports to " .. Short(to) .. ". Nothing is sent until you press Send.")
                or "No recipient yet. You can still send to a name, or copy a report.")
        end
    end

    function Refresh()
        if SP.focusTab then tab, SP.focusTab = SP.focusTab, nil end
        for key, v in pairs(views) do v:SetShown(key == tab) end
        tabs:SetValue(tab)
        local unread = SP.Unread()
        tabs.buttons[2].label:SetText(unread > 0 and ("Error Journal (%d)"):format(unread) or "Error Journal")
        local inbox = SP.InboxUnread()
        tabs.buttons[3].label:SetText(inbox > 0 and ("Received Reports (%d)"):format(inbox) or "Received Reports")
        painters[tab]()
    end
    function Show(value)
        tab = value
        Refresh()
        U.Settle(w)
    end

    local queued
    SP.OnChange(function()
        if queued or not w:IsVisible() then return end
        queued = true
        C_Timer.After(0, function() queued = nil; if w:IsVisible() then Refresh() end end)
    end)
    w:SetHeight(HEIGHT)
    U.OnRefresh(w, Refresh)
end)
