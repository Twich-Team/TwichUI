-- Support Center > Performance. Records a check with TwichUI Diagnostics (TwichUI_Diagnostics/, loaded the first
-- time this tab is shown), says in plain words what it found, charts what was really collected, and copies it for
-- an AI. TwichUI_Diagnostics owns every measurement; this file only asks for them and draws them.
-- Charts are the Design Studio's: C.LineChart for change over the recording, C.Progress bars for rankings.

local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local CHECKS = {
    { key = "general", name = "Everyday play", line = "Stutter or low frame rate while you play.",
        cost = "Very light. Reading memory every 30 seconds can show as a tiny hitch.",
        how = "Press Start, close this window and play normally for a few minutes. Do whatever usually feels slow." },
    { key = "memory", name = "Memory leak", line = "Memory that keeps growing the longer you play.",
        cost = "May cause a small hitch every 5 seconds, and a brief pause at the start and the end.",
        how = "Press Start, then do one thing several times: open and close a window, change pages, visit a vendor. Then press Stop." },
    { key = "group", name = "Group combat", line = "Hitches during pulls and boss fights.",
        cost = "Very light. Reading memory every 30 seconds can show as a tiny hitch.",
        how = "Press Start before a pull and fight as usual. Nothing is sent to your group." },
    { key = "map", name = "World map", line = "Slow opening, panning or searching the map.",
        cost = "Very light. Reading memory every 30 seconds can show as a tiny hitch.",
        how = "Press Start, open the world map, move around, search for vendors and trainers, close it and repeat." },
    { key = "settings", name = "Settings window", line = "Slow pages or search in TwichUI's settings.",
        cost = "Very light. Reading memory every 20 seconds can show as a tiny hitch.",
        how = "Press Start, then move between settings pages and search. Close and reopen the window a few times." },
    { key = "auction", name = "Auction House", line = "Slow opening or switching at the auctioneer.",
        cost = "May cause a small hitch every 5 seconds.",
        how = "Stand at an auctioneer, press Start, then open, switch and close the Auction House." },
}

local HELP = {
    { "What a check does", "While it records, TwichUI watches its own work: how long each job takes, how often it runs, how long each game frame took and how much memory TwichUI holds. When you stop, nothing keeps running." },
    { "Does it cost anything?", "Not when stopped. While recording, a little per frame. Reading memory is the expensive part and can show as a tiny hitch every few seconds, more often during the memory check." },
    { "Frames", "A frame under 16.7 ms is 60 frames a second or better. Over 50 ms you can feel it. A long frame is only blamed on TwichUI when TwichUI's measured time was a large part of it." },
    { "Memory", "A normal memory reading includes waste the game has not cleared yet, so it rises and falls on its own. The memory check clears it fully at the start and the end, and compares what is left. Growth that repeats from one check to the next is a leak." },
    { "Unavailable", "Some figures depend on the game client. Where it does not give one, it says unavailable. Nothing is estimated to fill a gap." },
    { "What it cannot see", "Other addons, and parts of TwichUI that have no timing point yet. Those still count in TwichUI's total but are not named." },
    { "Getting help", "Copy for AI is a short brief with the findings and main numbers: paste it in one go. Copy everything adds every number collected, in numbered parts to paste in order. Neither holds names, chat or item links. Nothing is sent anywhere." },
}

local function Plain(v) return (tostring(v == nil and "" or v):gsub("|", "||")) end
local function Size(kb)
    if not kb then return "unavailable" end
    if math.abs(kb) >= 1024 then return ("%.1f MB"):format(kb / 1024) end
    return ("%.0f KB"):format(kb)
end

-- A finding in the player's words: what it is, what it means, and what to do next. The measured detail (operation
-- ids, thresholds, call figures) stays in the export for whoever fixes it.
local SEVERITY = { high = "Needs attention", medium = "Worth a look", low = "Minor", info = "Good to know" }
local SEND = "Press Copy for AI and paste it to whoever is fixing TwichUI."

local function Explain(DX, rec, f)
    local id = f.ids and f.ids[1]
    local op
    for _, o in ipairs(rec.ops or {}) do if o.id == id then op = o break end end
    local label = id and DX.Op(id).label or ""
    local k = f.id
    if k == "memory-retained" and rec.retained then
        return "TwichUI is holding more memory than when it started",
            ("%s more was still in use after the game cleared its waste."):format(Size(rec.retained.growthKB)),
            "Run Memory leak again without reloading, doing the same things. If it grows again it is probably a leak. " .. SEND
    elseif k == "memory-rose" or k == "memory-with-cache" then
        if rec.retained and rec.retained.growthKB < DX.prefs.thresholds.memoryGrowthKB then
            return "Memory climbed, then cleared", "It rose while recording, but a full cleanup gave it back. That is normal.", "Nothing to do."
        end
        return "Memory climbed during the recording", "A rise alone is normal: waste builds up until the game clears it.",
            "Run the Memory leak check to find out whether TwichUI keeps it."
    elseif (k == "dominant-operation" or k == "single-expensive-call") and op then
        local felt = (op.max or 0) >= 50
        if k == "single-expensive-call" then
            return "Slow once: " .. label, ("It took %s. This is often a first-time cost, such as building a window."):format(DX.Ms(op.max)),
                "Record again and do the same thing twice. If the second time is just as slow: " .. SEND
        end
        return "Most of TwichUI's time went on one job: " .. label,
            ("It ran %d times; the slowest took %s.%s"):format(op.calls, DX.Ms(op.max), felt and " That is long enough to feel as a hitch." or " That is too quick to feel."),
            felt and SEND or "Nothing to do unless the game stutters when this happens."
    elseif k == "profiler-over-5ms" then
        return "TwichUI sometimes took a large part of a frame", "The game itself counted this.", SEND
    elseif k == "long-frames-with-twichui" then
        local n, top, count = 0, nil, {}
        for _, sp in ipairs(rec.frames and rec.frames.spikes or {}) do
            if sp.top then
                count[sp.top] = (count[sp.top] or 0) + 1
                if count[sp.top] > n then n, top = count[sp.top], sp.top end
            end
        end
        return "The game hitched while TwichUI was working",
            top and ("Most often during: %s."):format(DX.Op(top).label) or "TwichUI's share of those slow frames was large.", SEND
    elseif k == "long-frames-unattributed" then
        return "Some hitches were not TwichUI's", "The game had slow frames while TwichUI did very little.",
            "Nothing to fix in TwichUI. Other addons or the game itself cause these."
    elseif k == "long-frames-from-diagnostics" then
        return "The recording itself caused some hitches", "Reading memory pauses the game for a moment.", "Ignore those hitches."
    elseif k == "frequent-rebuild" or k == "frequent-handler" then
        return k == "frequent-rebuild" and ("Runs very often: " .. label) or "TwichUI reacts to one game event very often",
            "Running often is not a fault by itself.", "Nothing to do if the game feels smooth. If it doesn't: " .. SEND
    elseif k == "listener-growth" or k == "pool-growth" then
        return "Something piles up each time you use a window", "A count kept rising and never came down.",
            "Record again doing the same thing. If it rises again: " .. SEND
    elseif k == "hidden-work" then
        return "Some work ran while its window was closed", label .. ". This may be a coincidence.",
            "Nothing to do unless it shows up in several recordings."
    elseif k == "unattributed-cpu" then
        return "Part of TwichUI's work has no name yet", "This recording can't say which feature it was.", "If the game feels slow: " .. SEND
    elseif k == "errors-seen" or k == "blocked-actions" then
        return k == "errors-seen" and "TwichUI hit errors while recording" or "The game blocked a TwichUI action",
            "These can cause trouble on their own.", "Open the Error Journal tab to see and send them."
    elseif k == "coverage" then
        return "What this recording could not tell", (table.concat(f.evidence or {}, "; "):gsub(" %(prefs%.[^%)]*%)", "")) .. ".", "Record again for longer if that matters."
    end
    return Plain(f.title), Plain((f.evidence and f.evidence[1] or ""):gsub(" %(prefs%.[^%)]*%)", "")), "For the details: " .. SEND
end

-- host: the Support Center page (for confirmations). v: this tab's frame. copy(title, text): the page's copy box.
-- Returns the tab's painter.
function S.PerformanceView(host, v, ctx, width, copy)
    local DX                                  -- R.Diagnostics, once loaded
    local section, check, picked, note = "record", "general", nil, ""
    local listening, ticker, Paint
    local panes, painters = {}, {}

    local function Text(parent, text, role, x, y, wide, lines)
        local t = U.Text(parent, text, role, x, y, wide)
        if lines == 1 then t:SetWordWrap(false) elseif lines then t:SetMaxLines(lines) end
        return t
    end
    local function Pane(key)
        local f = C.Frame(ctx, "Frame", v)
        U.Place(f, v, 0, 46, width, 620)
        panes[key] = f
        return f
    end
    local nav = C.Segmented(ctx, v, math.min(560, width), { { value = "record", label = "Record" }, { value = "findings", label = "Findings" },
        { value = "charts", label = "Charts" }, { value = "help", label = "How it works" } }, "record",
        function(value) section = value; Paint() end)
    U.Place(nav, v, 0, 6)
    local unavailable = Text(v, "", "note", 0, 60, width, 4)

    local function Records()
        local list = DX and DX.Sessions() or {}
        return list
    end
    local function Picked()
        local list = Records()
        for i, rec in ipairs(list) do if rec.uid == picked then return rec, i, list end end
        return list[#list], #list, list
    end

    -----------------------------------------------------------------------
    -- Record
    -----------------------------------------------------------------------
    do
        local p = Pane("record")
        local leftW = math.floor(width * .42)
        local cards = {}
        for i, c in ipairs(CHECKS) do
            local card = U.QuietCard(p, 0, (i - 1) * 66, leftW, 62, function() check = c.key; Paint() end)
            Text(card, c.name, "controlLabel", 14, 9, leftW - 28, 1)
            Text(card, c.line, "supporting", 14, 34, leftW - 28, 1)
            cards[i] = card
        end
        local rx, rw = leftW + 14, width - leftW - 14
        local pane = U.Panel(p, rx, 0, rw, 394)
        local title = Text(pane, "", "title", 18, 14, rw - 36, 1)
        local how = Text(pane, "", "body", 18, 52, rw - 36, 4)
        local cost = Text(pane, "", "supporting", 18, 140, rw - 36, 4)
        local noteBox = C.Input(ctx, pane, rw - 36, "", function(value, _, user) if user then note = value; if DX then DX.SetNote(value) end end end)
        U.Place(noteBox, pane, 18, 226, rw - 36); U.Hint(noteBox, "What feels wrong? (optional, included in the report)")
        noteBox:SetMaxLetters(200)
        local half = math.floor((rw - 46) / 2)
        local start = U.Button(pane, "Start recording", 18, 270, half, function()
            if not DX or S.reviewPrivacy then return end
            if DX.Recording() then DX.Stop("manual"); return end
            local ok, why = DX.Start(check, { note = note })
            if not ok then unavailable:SetText(DX.WHY[why] or why) end
            picked = nil
            Paint()
        end, "primary")
        local mark = U.Button(pane, "Mark this moment", 28 + half, 270, half, function()
            if DX and DX.Mark("marked from settings") then R.Print("performance: moment marked.") end
        end)
        local status = Text(pane, "", "controlLabel", 18, 314, rw - 36, 2)
        local bar, fill = C.Progress(ctx, pane, rw - 36, 14, { ctx:Color("accentText") }, 0, false)
        U.Place(bar, pane, 18, 362, rw - 36, 14)
        painters.record = function()
            local recording = DX.Recording()
            local live = recording and DX.Live() or nil
            local shown = live and live.preset or check
            local chosen = CHECKS[1]
            for i, c in ipairs(CHECKS) do
                cards[i]:SetSelected(c.key == shown)
                cards[i]:SetEnabled(not recording)
                if c.key == shown then chosen = c end
            end
            local preset = DX.Preset(chosen.key)
            title:SetText(chosen.name)
            how:SetText(chosen.how)
            cost:SetText(("Stops by itself after %d minutes.\n%s"):format(preset.minutes, chosen.cost))
            start:SetLabel(recording and "Stop and show findings" or "Start recording")
            mark:SetEnabled(recording)
            bar:SetShown(recording)
            if live then
                local elapsed, total = math.max(0, DX.Now() - live.t0 / 1000), live.minutes * 60
                fill:SetValue(math.min(100, elapsed / total * 100))
                status:SetText(("Recording %s of %s. You can close this window; a small badge stays on screen."):format(DX.Clock2(elapsed), DX.Clock2(total)))
            elseif DX.State() == "finishing" then
                status:SetText(DX.InCombat() and "Stopped. The results are put together when combat ends." or "Stopped. Putting the results together.")
            else
                local n = #Records()
                status:SetText(n == 0 and "Nothing recorded yet this session." or (n .. (n == 1 and " recording" or " recordings") .. " ready under Findings."))
            end
        end
    end

    -----------------------------------------------------------------------
    -- A strip naming the recording being looked at, shared by Findings and Charts
    -----------------------------------------------------------------------
    local function Strip(p, labelWidth)
        local older = U.Button(p, "‹ Older", 0, 0, 100, function()
            local _, i, list = Picked()
            if i > 1 then picked = list[i - 1].uid; Paint() end
        end)
        local newer = U.Button(p, "Newer ›", 108, 0, 100, function()
            local _, i, list = Picked()
            if i < #list then picked = list[i + 1].uid; Paint() end
        end)
        local label = Text(p, "", "controlLabel", 222, 8, labelWidth or width - 222, 1)
        return function()
            local rec, i, list = Picked()
            older:SetEnabled(i > 1); newer:SetEnabled(i < #list)
            older:SetShown(rec ~= nil); newer:SetShown(rec ~= nil)
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", p, "TOPLEFT", rec and 222 or 0, -8)
            label:SetText(rec and ("%s, %s long, started %s%s"):format(rec.presetName, DX.Clock2(rec.duration), Plain(rec.startedAt), rec.saved and " (kept)" or "")
                or "No recording yet. Start one under Record.")
            return rec
        end
    end

    -----------------------------------------------------------------------
    -- Findings
    -----------------------------------------------------------------------
    do
        local p = Pane("findings")
        local strip = Strip(p)
        local verdict = Text(p, "", "title", 0, 46, width, 1)
        local summary = Text(p, "", "body", 0, 80, width, 2)
        local third = math.floor((width - 36) / 4)
        local parts, part = nil, 1
        local function Export(kind, heading)
            local rec = Picked()
            if not rec or S.reviewPrivacy then return end
            local out, why = DX.Export.Build(kind, rec)
            if not out then summary:SetText(why == "combat" and "Copying waits until combat ends." or "That can't be copied right now."); return end
            if kind == "ai" and #out.pieces > 1 then
                parts, part = out.pieces, 1
                copy(("%s, part 1 of %d"):format(heading, #parts), parts[1].text)
                Paint()
            else
                parts = nil
                copy(heading, out.text)
            end
        end
        local brief = U.Button(p, "Copy for AI", 0, 130, third, function() Export("prompt", "For an AI") end, "primary")
        local all = U.Button(p, "Copy everything", third + 12, 130, third, function() Export("ai", "Everything collected") end)
        local keep = U.Button(p, "Keep after reload", (third + 12) * 2, 130, third, function()
            local rec = Picked()
            if not rec then return end
            if rec.saved then DX.Unsave(rec.uid)
            else
                local ok, why = DX.Save(rec.uid)
                if not ok then summary:SetText(why == "full" and ("You can keep %d recordings. Remove one first."):format(DX.prefs.saveLimit) or "It couldn't be kept.") return end
            end
            Paint()
        end)
        local delete = U.Button(p, "Delete", (third + 12) * 3, 130, third, function()
            local rec = Picked()
            if not rec then return end
            U.Confirm(host, "Delete this recording?", function() DX.Discard(rec.uid, true); picked = nil; Paint() end, { title = "Delete recording", accept = "Delete" })
        end, "destructive")
        local nextPart = U.Button(p, "Copy next part", third + 12, 168, third, function()
            if not parts then return end
            part = part % #parts + 1
            copy(("Everything collected, part %d of %d"):format(part, #parts), parts[part].text)
            Paint()
        end)
        local record = U.Button(p, "Start a recording", 0, 46, third, function() section = "record"; Paint() end, "primary")
        local scroll = C.Scroll(ctx, p)
        U.Place(scroll, p, 0, 208, width - 16, 412)
        local content = scroll:GetScrollChild()
        local cards, wide = {}, width - 30
        local function Card(i)
            local c = cards[i]
            if not c then
                c = { panel = U.Panel(content, 0, 0, wide, 80) }
                c.title = Text(c.panel, "", "sectionTitle", 14, 10, wide - 180, 1)
                c.kind = Text(c.panel, "", "supporting", wide - 154, 12, 140, 1)
                c.kind:SetJustifyH("RIGHT")
                c.means = Text(c.panel, "", "body", 14, 36, wide - 28, 3)
                c.todo = Text(c.panel, "", "body", 14, 60, wide - 28, 3)
                cards[i] = c
            end
            return c
        end
        local shownUid
        painters.findings = function()
            local rec = strip()
            for _, b in ipairs({ brief, all, keep, delete }) do b:SetShown(rec ~= nil) end
            if not rec or rec.uid ~= shownUid then parts = nil; scroll:SetVerticalScroll(0) end
            shownUid = rec and rec.uid
            nextPart:SetShown(parts ~= nil)
            if parts then nextPart:SetLabel(("Copy part %d of %d"):format(part % #parts + 1, #parts)) end
            scroll:SetShown(rec ~= nil); record:SetShown(rec == nil)
            if not rec then verdict:SetText(""); summary:SetText(""); return end
            keep:SetLabel(rec.saved and "Stop keeping" or "Keep after reload")
            local list, serious, minor, retained = {}, 0, 0, false
            local short = (rec.duration or 0) < DX.prefs.thresholds.minSeconds
            for _, f in ipairs(rec.findings or {}) do if f.id == "memory-retained" then retained = true end end
            for _, f in ipairs(rec.findings or {}) do
                if f.severity == "high" or f.severity == "medium" then serious = serious + 1
                elseif f.severity == "low" then minor = minor + 1 end
                -- the plain rise in memory says nothing more once the cleanup has measured what was kept
                -- a short recording is already said by the verdict
                if not (short and f.id == "coverage") and not (retained and (f.id == "memory-rose" or f.id == "memory-with-cache")) then list[#list + 1] = f
                elseif f.severity == "low" then minor = minor - 1 end
            end
            if serious > 0 then
                verdict:SetText(serious == 1 and "1 thing is worth a look" or (serious .. " things are worth a look"))
                summary:SetText("Start with the first item below. It covers only what happened while it recorded.")
            elseif short then
                verdict:SetText("Too short to judge")
                summary:SetText("Record again for a few minutes, doing what usually feels slow.")
            else
                verdict:SetText(minor > 0 and "Nothing serious found" or "No problem found in this recording")
                summary:SetText("Nothing needs doing. If it still feels slow, record again and press Mark this moment when it happens.")
            end
            local y = 0
            for i, f in ipairs(list) do
                local c = Card(i)
                local title, means, todo = Explain(DX, rec, f)
                c.title:SetText(Plain(title))
                c.kind:SetText(SEVERITY[f.severity] or "")
                c.means:SetText(Plain(means))
                c.todo:SetText("Next: " .. Plain(todo))
                local mh = math.max(16, c.means:GetStringHeight())
                c.todo:ClearAllPoints(); c.todo:SetPoint("TOPLEFT", c.panel, "TOPLEFT", 14, -(36 + mh + 8))
                local h = 36 + mh + 8 + math.max(16, c.todo:GetStringHeight()) + 12
                U.Place(c.panel, content, 0, y, wide, h)
                c.panel:Show()
                y = y + h + 10
            end
            for i = #list + 1, #cards do cards[i].panel:Hide() end
            content:SetSize(wide, math.max(1, y))
        end
    end

    -----------------------------------------------------------------------
    -- Charts
    -----------------------------------------------------------------------
    do
        local p = Pane("charts")
        local strip = Strip(p, width - 222 - 250)
        local full = width
        local cw = math.floor((full - 14) / 2)
        local ROWS = 8
        local views, shownView = {}, "time"
        for _, key in ipairs({ "time", "breakdown" }) do
            views[key] = C.Frame(ctx, "Frame", p)
            U.Place(views[key], p, 0, 42, width, 578)
        end
        local which = C.Segmented(ctx, p, 236, { { value = "time", label = "Over time" }, { value = "breakdown", label = "Breakdown" } }, "time",
            function(value) shownView = value; Paint() end)
        U.Place(which, p, width - 236, 0)
        local function Card(parent, x, y, wide, tall, heading, explain)
            local panel = U.Panel(parent, x, y, wide, tall)
            Text(panel, heading, "sectionTitle", 14, 10, wide - 28, 1)
            Text(panel, explain, "supporting", 14, 34, wide - 28, 2)
            return panel
        end
        local function Trend(y, heading, explain)
            local chart = C.LineChart(ctx, Card(views.time, 0, y, full, 282, heading, explain), full - 28, 200)
            U.Place(chart, chart:GetParent(), 14, 72, full - 28, 200)
            return chart
        end
        local function Bars(x, y, wide, heading, explain)
            local cw = wide
            local panel = Card(views.breakdown, x, y, cw, 284, heading, explain)
            local empty = Text(panel, "", "note", 14, 86, cw - 28, 4)
            local labelW, valueW = math.floor(cw * .5), 72
            local barW = cw - labelW - valueW - 44
            local rows = {}
            for i = 1, ROWS do
                local y2 = 76 + (i - 1) * 25
                local label = Text(panel, "", "supporting", 14, y2, labelW, 1)
                local bar, fill = C.Progress(ctx, panel, barW, 14, { ctx:Color("accentText") }, 0, false)
                U.Place(bar, panel, 22 + labelW, y2 + 1, barW, 14)
                local value = Text(panel, "", "supporting", cw - valueW - 14, y2, valueW, 1)
                value:SetJustifyH("RIGHT")
                rows[i] = { label = label, bar = bar, fill = fill, value = value }
            end
            -- data: { { label, value, text } }; bars are lengths against the largest value
            return function(data, nothing)
                local max = 0
                for _, d in ipairs(data) do if d[2] > max then max = d[2] end end
                empty:SetShown(#data == 0); empty:SetText(nothing or "")
                for i, row in ipairs(rows) do
                    local d = data[i]
                    row.label:SetShown(d ~= nil); row.bar:SetShown(d ~= nil); row.value:SetShown(d ~= nil)
                    if d then
                        row.label:SetText(Plain(d[1])); row.value:SetText(d[3])
                        row.fill:SetValue(max > 0 and d[2] / max * 100 or 0)
                    end
                end
            end
        end
        local memory = Trend(0, "Memory over the recording", "TwichUI and its settings window. It saws up and down as waste builds and clears; a floor that keeps rising is the warning sign.")
        local frameTime = Trend(294, "Frame time over the recording", "Second by second, for the whole game. Higher is slower; tall spikes are hitches.")
        local work = Bars(0, 0, cw, "Where TwichUI's time went", "The named jobs that took longest, in total.")
        local frames = Bars(cw + 14, 0, cw, "How long frames took", "Every frame recorded, counted by length.")
        local addons = Bars(0, 294, cw, "TwichUI addons right now", "Memory held this moment, read when you open Charts.")

        local function Now()
            local data = {}
            if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage and pcall(UpdateAddOnMemoryUsage)) then return data end
            for _, name in ipairs({ "!!!TwichUI", "TwichUI_Settings", "TwichUI_Workshop", "TwichUI_Fishing", "TwichUI_Layouts",
                "TwichUI_LayoutWizard", "TwichUI_Diagnostics", "TwichUI_NavData", "TwichUI_DeveloperLab", "TwichUI_TestLab" }) do
                if DX.IsLoaded(name) then
                    local ok, kb = pcall(GetAddOnMemoryUsage, name)
                    kb = ok and DX.Num(kb) or nil
                    if kb then data[#data + 1] = { name == "!!!TwichUI" and "TwichUI" or (name:gsub("TwichUI_", "")), kb, Size(kb) } end
                end
            end
            table.sort(data, function(a, b) return a[2] > b[2] end)
            return data
        end
        local now
        painters.chartsReset = function() now = nil end
        painters.charts = function()
            local rec = strip()
            which:SetValue(shownView)
            for key, f in pairs(views) do f:SetShown(key == shownView) end
            now = now or Now()
            addons(now, "The game doesn't give memory figures here.")
            local m, mean, worst, f, w = {}, {}, {}, {}, {}
            if rec then
                for _, s in ipairs(rec.memory or {}) do
                    if s.core then m[#m + 1] = { s.t, s.core + (s.settings or 0) } end
                end
                local tl = rec.timeline or {}
                for i = 1, tl.n or 0 do
                    local n, sum = tl.frames[i] or 0, tl.dtSum[i] or 0
                    if n > 0 and sum > 0 then
                        mean[#mean + 1] = { tl.t[i], sum / n }
                        worst[#worst + 1] = { tl.t[i], tl.dtMax[i] }
                    end
                end
                local fr = rec.frames or {}
                local over, total = fr.over or {}, fr.count or 0
                if total > 0 and #over >= 5 then
                    local bands = { { "under 17 ms", total - over[1] }, { "17 to 33 ms", over[1] - over[2] }, { "33 to 50 ms", over[2] - over[3] },
                        { "50 to 100 ms", over[3] - over[4] }, { "100 to 250 ms", over[4] - over[5] }, { "over 250 ms", over[5] } }
                    for i, b in ipairs(bands) do f[i] = { b[1], b[2], tostring(b[2]) } end
                end
                local ops = {}
                for _, op in ipairs(rec.ops or {}) do if (op.self or 0) > 0 then ops[#ops + 1] = op end end
                table.sort(ops, function(a, b) return a.self > b.self end)
                for i = 1, math.min(ROWS, #ops) do
                    w[i] = { DX.Op(ops[i].id).label, ops[i].self, DX.Ms(ops[i].self) }
                end
            end
            memory:SetData(#m > 0 and { { points = m } } or {}, { zero = false, formatX = DX.Clock2, formatY = Size,
                empty = rec and "No memory reading in this recording." or "No recording yet." })
            frameTime:SetData(#mean > 0 and { { points = worst, role = "supportText", label = "Worst" }, { points = mean, label = "Average" } } or {},
                { formatX = DX.Clock2, formatY = function(n) return n == 0 and "0 ms" or DX.Ms(n) end, empty = rec and "No frames were recorded." or "No recording yet." })
            frames(f, rec and "No frames were recorded." or "No recording yet.")
            work(w, rec and "No named job took measurable time." or "No recording yet.")
        end
    end

    -----------------------------------------------------------------------
    -- How it works
    -----------------------------------------------------------------------
    do
        local p = Pane("help")
        local scroll = C.Scroll(ctx, p)
        U.Place(scroll, p, 0, 0, width - 16, 620)
        local content = scroll:GetScrollChild()
        local y = 0
        local blocks = {}
        for i, h in ipairs(HELP) do
            local head = C.Text(ctx, content, "sectionTitle", h[1], "accentText")
            local body = C.Text(ctx, content, "body", h[2], "bodyText")
            body:SetWidth(width - 40); body:SetJustifyH("LEFT"); body:SetWordWrap(true)
            blocks[i] = { head, body }
        end
        painters.help = function()
            y = 0
            for _, b in ipairs(blocks) do
                U.Place(b[1], content, 0, y); y = y + 24
                U.Place(b[2], content, 0, y, width - 40); y = y + math.max(18, b[2]:GetStringHeight()) + 18
            end
            content:SetSize(width - 30, y)
        end
    end

    -- Once a second while recording and this tab is in view, for the clock; nothing otherwise.
    local function Tick()
        local want = v:IsVisible() and DX and DX.Recording() and section == "record"
        if want and not ticker then
            ticker = C_Timer.NewTicker(1, function()
                if v:IsVisible() and DX.Recording() and section == "record" then painters.record() else ticker:Cancel(); ticker = nil; Paint() end
            end)
        elseif not want and ticker then
            ticker:Cancel(); ticker = nil
        end
    end

    function Paint()
        if not v:IsShown() then return end
        local L = R.DiagnosticsLauncher
        local why
        if not DX and L then
            local ok, code = L.Load()
            if ok then DX = R.Diagnostics else why = (L.Explain(code):gsub("^%l", string.upper)) end   -- chat prefixes it; a page does not
        end
        for key, f in pairs(panes) do f:SetShown(DX ~= nil and key == section) end
        nav:SetShown(DX ~= nil)
        nav:SetValue(section)
        if not DX then unavailable:SetText(why or "Performance checks aren't available."); return end
        unavailable:SetText("")
        if not listening then
            listening = true
            DX.OnChange(function(what)
                if not v:IsVisible() then return end
                if what == "finished" then picked, section = nil, "findings" end
                Paint()
            end)
        end
        if section ~= "charts" then painters.chartsReset() end
        painters[section]()
        Tick()
    end
    v:HookScript("OnHide", function()
        if ticker then ticker:Cancel(); ticker = nil end
        painters.chartsReset()
    end)
    return Paint
end
