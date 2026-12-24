-- Support Center > Performance. Records a check with TwichUI Diagnostics (TwichUI_Diagnostics/, loaded the first
-- time this tab is shown), says in plain words what it found, charts what was really collected, and copies it for
-- an AI. TwichUI_Diagnostics owns every measurement; this file only asks for them and draws them.
-- Charts are the Design Studio's: C.LineChart for change over the recording, C.Progress bars for rankings.

local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local CHECKS = {
    { key = "general", name = "Everyday play", line = "Stutter or low frame rate while you play.",
        how = "Press Start, close this window and play normally for a few minutes. Do whatever usually feels slow." },
    { key = "memory", name = "Memory leak", line = "Memory that keeps growing the longer you play.",
        how = "Press Start, then do one thing several times: open and close a window, change pages, visit a vendor. Then press Stop." },
    { key = "group", name = "Group combat", line = "Hitches during pulls and boss fights.",
        how = "Press Start before a pull and fight as usual. Nothing is sent to your group." },
    { key = "map", name = "World map", line = "Slow opening, panning or searching the map.",
        how = "Press Start, open the world map, move around, search for vendors and trainers, close it and repeat." },
    { key = "settings", name = "Settings window", line = "Slow pages or search in TwichUI's settings.",
        how = "Press Start, then move between settings pages and search. Close and reopen the window a few times." },
    { key = "auction", name = "Auction House", line = "Slow opening or switching at the auctioneer.",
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
            cost:SetText(("Stops by itself after %d minutes.\n%s"):format(preset.minutes, preset.cost))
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
    local function Strip(p)
        local older = U.Button(p, "‹ Older", 0, 0, 100, function()
            local _, i, list = Picked()
            if i > 1 then picked = list[i - 1].uid; Paint() end
        end)
        local newer = U.Button(p, "Newer ›", 108, 0, 100, function()
            local _, i, list = Picked()
            if i < #list then picked = list[i + 1].uid; Paint() end
        end)
        local label = Text(p, "", "controlLabel", 222, 8, width - 222, 1)
        return function()
            local rec, i, list = Picked()
            older:SetEnabled(i > 1); newer:SetEnabled(i < #list)
            older:SetShown(rec ~= nil); newer:SetShown(rec ~= nil)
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
        local scroll = C.Scroll(ctx, p)
        U.Place(scroll, p, 0, 208, width - 16, 412)
        local content = scroll:GetScrollChild()
        local body = C.Text(ctx, content, "body", "", "bodyText")
        body:SetPoint("TOPLEFT"); body:SetWidth(width - 30); body:SetJustifyH("LEFT"); body:SetWordWrap(true)
        local shownUid
        local SEVERITY = { high = "Fix this", medium = "Worth a look", low = "Minor", info = "For information" }
        painters.findings = function()
            local rec = strip()
            for _, b in ipairs({ brief, all, keep, delete }) do b:SetShown(rec ~= nil) end
            if not rec or rec.uid ~= shownUid then parts = nil; scroll:SetVerticalScroll(0) end
            shownUid = rec and rec.uid
            nextPart:SetShown(parts ~= nil)
            if parts then nextPart:SetLabel(("Copy part %d of %d"):format(part % #parts + 1, #parts)) end
            scroll:SetShown(rec ~= nil)
            if not rec then verdict:SetText(""); summary:SetText(""); return end
            keep:SetLabel(rec.saved and "Stop keeping" or "Keep after reload")
            local count, serious, lines = 0, 0, {}
            for _, f in ipairs(rec.findings or {}) do
                if f.severity == "high" or f.severity == "medium" then serious = serious + 1 end
                if f.severity ~= "info" then count = count + 1 end
                lines[#lines + 1] = (SEVERITY[f.severity] or f.severity) .. ": " .. Plain(f.title)
                -- the findings name their threshold settings for the export; players don't need those here
                for _, e in ipairs(f.evidence or {}) do lines[#lines + 1] = "    " .. Plain((e:gsub(" %(prefs%.[^%)]*%)", ""))) end
                if f.verify then lines[#lines + 1] = "    How to check: " .. Plain(f.verify) end
                lines[#lines + 1] = " "
            end
            if serious > 0 then verdict:SetText(serious == 1 and "1 thing is worth a look" or (serious .. " things are worth a look"))
            elseif count > 0 then verdict:SetText("Only minor points")
            else verdict:SetText("No problem found in this recording") end
            summary:SetText((rec.duration or 0) < DX.prefs.thresholds.minSeconds
                and "This recording is very short, so treat it with care. Record again for longer."
                or "This covers only what happened while it recorded.")
            body:SetText(#lines > 0 and table.concat(lines, "\n") or "Nothing crossed a limit.")
            content:SetSize(width - 30, math.max(1, body:GetStringHeight() + 12))
        end
    end

    -----------------------------------------------------------------------
    -- Charts
    -----------------------------------------------------------------------
    do
        local p = Pane("charts")
        local strip = Strip(p)
        local view = C.Scroll(ctx, p)
        U.Place(view, p, 0, 42, width - 16, 578)
        local content = view:GetScrollChild()
        local full = width - 30
        local cw = math.floor((full - 14) / 2)
        local ROWS = 8
        local function Card(x, y, wide, tall, heading, explain)
            local panel = U.Panel(content, x, y, wide, tall)
            Text(panel, heading, "sectionTitle", 14, 10, wide - 28, 1)
            Text(panel, explain, "supporting", 14, 34, wide - 28, 2)
            return panel
        end
        local function Trend(y, heading, explain)
            local chart = C.LineChart(ctx, Card(0, y, full, 250, heading, explain), full - 28, 168)
            U.Place(chart, chart:GetParent(), 14, 72, full - 28, 168)
            return chart
        end
        local function Bars(x, y, heading, explain)
            local panel = Card(x, y, cw, 284, heading, explain)
            local empty = Text(panel, "", "note", 14, 86, cw - 28, 4)
            local labelW, valueW = math.floor(cw * .36), 72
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
        local frameTime = Trend(264, "Frame time over the recording", "Second by second, for the whole game. Higher is slower; tall spikes are hitches.")
        local work = Bars(0, 528, "Where TwichUI's time went", "The named jobs that took longest, in total.")
        local frames = Bars(cw + 14, 528, "How long frames took", "Every frame recorded, counted by length.")
        local addons = Bars(0, 826, "TwichUI addons right now", "Memory held this moment, read when you open Charts.")
        content:SetSize(full, 1110)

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
            if ok then DX = R.Diagnostics else why = L.Explain(code) end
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
