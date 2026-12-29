-- Shared development-only native UI evidence for opt-in feature sweeps.
local TL = TwichUI.TestLab
local Live = {}
TL.Live = Live
local active, observer, badge, aside

local function ErrorCount()
    local grab = BugGrabber
    if not (grab and grab.GetDB and grab.GetSessionId) then return nil end
    local ok, n = pcall(function()
        local count, session = 0, grab:GetSessionId()
        for _, err in ipairs(grab:GetDB() or {}) do
            if err.session == session and type(err.message) == "string" and (err.message:find("!!!TwichUI", 1, true) or err.message:find("TwichUI_", 1, true)) then
                count = count + (tonumber(err.counter) or 1)
            end
        end
        return count
    end)
    if ok then return n end
end

-- A representative visual review must never continue to photograph an error
-- window. Preserve the errors and record the interruption in the report.
function Live.Obstruction()
    local window = rawget(_G, "BugSackFrame")
    if window and window:IsShown() then return "BugSack error window visible" end
    if not active then return nil end
    if active.blocked > (active.seenBlocked or 0) then return "new blocked or forbidden TwichUI action" end
    local errors = ErrorCount()
    if errors and active.errors and errors > (active.seenErrors or active.errors) then return "new TwichUI Lua error recorded" end
end

-- The errors BugGrabber has gathered since the last call, written with their stacks on the case that is running.
-- An error seen before only says that it happened again, so a repeating one cannot crowd the report.
function Live.Record(t)
    local grab = BugGrabber
    if not (active and grab and grab.GetDB and grab.GetSessionId) then return 0 end
    local found = 0
    pcall(function()
        local session = grab:GetSessionId()
        for _, err in ipairs(grab:GetDB() or {}) do
            local message = tostring(err.message)
            local ours = message:find("!!!TwichUI", 1, true) or message:find("TwichUI_", 1, true)
            local count = tonumber(err.counter) or 1
            local before = active.noted[err]
            if err.session == session and ours and count > (before or 0) then
                active.noted[err] = count
                found = found + 1
                if before then
                    t:Note("error again: " .. message)
                elseif found <= 4 then
                    t:Note("error: " .. message)
                    local stack = tostring(err.stack or "no stack recorded")
                    t:Note("stack: " .. stack:sub(1, 390))
                    if #stack > 390 then t:Note("stack (more): " .. stack:sub(391, 780)) end
                end
            end
        end
    end)
    local window = rawget(_G, "BugSackFrame")
    if window and window:IsShown() then window:Hide() end
    return found
end

-- One screen's problem must not cost the screens after it: put the error window away (its records stay) and
-- count from here. The run's own totals still report every error.
function Live.Clear()
    local window = rawget(_G, "BugSackFrame")
    if window and window:IsShown() then window:Hide() end
    if active then active.seenErrors, active.seenBlocked = ErrorCount(), active.blocked end
end

function Live.Layout(t, frame, host, key, checkText, compact, artOnly)
    local began = TL.Runner.Now()
    local chunkStarted, work, peak = began, 0, 0
    local l, b, width, height = frame:GetRect()
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    t:Check(host:IsVisible() and l and b and width and height and width > 0 and height > 0 and l * scale >= -1 and b * scale >= -1 and
        (l + width) * scale <= UIParent:GetWidth() + 1 and (b + height) * scale <= UIParent:GetHeight() + 1,
        "visible window fits UIParent")
    local frames, cursor = { host }, 1
    local fonts, textures, truncated = 0, 0, 0
    while cursor <= #frames and cursor <= 1000 do
        local node = frames[cursor]
        cursor = cursor + 1
        if node:IsVisible() then
            for _, region in ipairs({ node:GetRegions() }) do
                if region:IsVisible() then
                    if region:IsObjectType("FontString") then
                        fonts = fonts + 1
                        local clipped = region.IsTruncated and region:IsTruncated()
                        if clipped then truncated = truncated + 1 end
                        if checkText then checkText(region:GetText(), clipped, region) end
                    elseif region:IsObjectType("Texture") and region:GetTexture() then textures = textures + 1 end
                end
            end
            for _, child in ipairs({ node:GetChildren() }) do frames[#frames + 1] = child end
        end
        if compact and cursor % 64 == 0 and t.Yield then
            local elapsed = TL.Runner.Now() - chunkStarted
            work, peak = work + elapsed, math.max(peak, elapsed)
            t:Yield()
            chunkStarted = TL.Runner.Now()
        end
    end
    if artOnly then t:Check(textures > 0, "icon-only surface contains textures")
    else t:Check(fonts > 0 and textures > 0, "visible page contains text and textures") end
    if not compact then
        t:Fact("text.regions", fonts)
        t:Fact("texture.regions", textures)
        t:Fact(key .. ".truncated.candidates", truncated)
    end
    if cursor <= #frames then t:Fact(key .. ".layout.bounded", "frame budget reached") end
    local finished = TL.Runner.Now()
    local elapsed = finished - chunkStarted
    return truncated, fonts, textures, { wall = finished - began, work = work + elapsed, peak = math.max(peak, elapsed) }
end

-- A layout is stable only after its sampled state remains ready for a
-- minimum wall time AND several real client update cycles. Coroutine resumes
-- can occur multiple times within one frame, so their count is insufficient.
-- No extra frame, timer or polling survives the runner's current case.
function Live.Settle(t, options)
    options = options or {}
    local seconds = options.seconds or .45
    local frames = options.frames or 3
    local started, firstFrame = TL.Runner.Now(), TL.Runner.FrameNumber()
    local notBefore = options.notBefore or started
    local deadline = math.max(started + (options.timeout or 3), notBefore + seconds)
    local stableAt, stableFrame, previous, wasReady
    local changes, readinessChanges, signatureChanges, samples = 0, 0, 0, 0
    local work, peak, reason = 0, 0
    while true do
        local now, frame = TL.Runner.Now(), TL.Runner.FrameNumber()
        samples = samples + 1
        local visible = not options.visible or options.visible()
        local signature
        local eligible, why = true, nil
        if visible and options.ready then eligible, why = options.ready() end
        if visible and eligible then
            if options.signature then signature = options.signature() else signature = true end
        end
        local ready = not not (visible and eligible and signature ~= nil)
        reason = why or (visible and eligible and signature == nil and "layout unavailable" or visible and not eligible and "feature busy" or nil)
        if ready ~= wasReady or signature ~= previous then
            if wasReady ~= nil then
                changes = changes + 1
                if ready ~= wasReady then readinessChanges = readinessChanges + 1 end
                if ready and wasReady and signature ~= previous then signatureChanges = signatureChanges + 1 end
            end
            stableAt, stableFrame = now, frame
        end
        wasReady, previous = ready, signature
        local stableFrames = ready and frame - stableFrame or 0
        local stable = ready and now - stableAt >= seconds and stableFrames >= frames and now >= notBefore
        local status = not visible and "closed" or stable and "stable" or now >= deadline and "timeout" or nil
        local took = TL.Runner.Now() - now
        work, peak = work + took, math.max(peak, took)
        if status then
            return status == "stable", {
                status = status, elapsed = now - started, frames = frame - firstFrame,
                changes = changes, stableFrames = stableFrames, signature = signature,
                readinessChanges = readinessChanges, signatureChanges = signatureChanges, reason = reason,
                samples = samples, work = work, peak = peak,
            }
        end
        t:Wait(.025)
    end
end

function Live.Capture(t, number, label, truncated, visible, measure, beforeCapture, factPrefix, options)
    active.attempts = active.attempts + 1
    options = options or {}
    local factKey = factPrefix or label
    local caption = ("TWICHUI %s %02d · %s"):format(active.prefix, number, label)
    if truncated ~= nil then caption = caption .. (" · clip candidates %d"):format(truncated) end
    badge.text:SetText(caption)
    local point = options.badgeAtBottom and "BOTTOM" or "TOP"
    badge:ClearAllPoints()
    badge:SetPoint(point, UIParent, point, 0, options.badgeAtBottom and 40 or -6)
    badge:Show()
    -- Forever names screenshots by whole seconds. Keep a unique request epoch
    -- while sampling settled state, rather than sleeping before diagnostics.
    local notBefore = active.lastCapture and active.lastCapture + 1.25 or TL.Runner.Now()
    local settled, metrics = Live.Settle(t, {
        seconds = options.seconds, frames = options.frames, timeout = options.timeout,
        visible = visible, signature = options.signature, ready = options.ready, notBefore = notBefore,
    })
    active.settleCount = (active.settleCount or 0) + 1
    active.settleMax = math.max(active.settleMax or 0, metrics.elapsed)
    active.settleMinFrames = math.min(active.settleMinFrames or metrics.stableFrames, metrics.stableFrames)
    if metrics.status == "timeout" then active.settleTimeouts = (active.settleTimeouts or 0) + 1 end
    if options.report or not settled then
        t:Fact(factKey .. ".settle", ("%s,%.0f,%d,%d,%d"):format(metrics.status, metrics.elapsed * 1000,
            metrics.frames, metrics.changes, metrics.stableFrames))
        t:Fact(factKey .. ".settle.sample.ms", ("%.2f,%.2f,%d"):format(metrics.work * 1000, metrics.peak * 1000, metrics.samples))
        t:Fact(factKey .. ".settle.changes", ("%d,%d,%s"):format(metrics.readinessChanges, metrics.signatureChanges, metrics.reason or "ready"))
    end
    t:Check(settled, "native capture state settled for the configured time and frame count")
    if metrics.status == "closed" or not visible() then
        badge:Hide(); if not options.keepGoing then TL.Runner.Stop("review window closed") end; return false
    end
    -- On timeout retain evidence of the failed state, with its explicit verdict.
    -- The caller may start intentional animation and sample its elapsed phase.
    local finalSignature
    if beforeCapture then
        local ok, sampled = beforeCapture()
        if ok == false then badge:Hide(); if not options.keepGoing then TL.Runner.Stop("review state unavailable") end; return false end
        finalSignature = sampled
    end
    if not visible() then badge:Hide(); if not options.keepGoing then TL.Runner.Stop("review window closed") end; return false end
    if settled and (options.signature or options.ready) then
        local unchanged = (not options.ready or options.ready())
            and (not options.signature or options.signature() == (finalSignature or metrics.signature))
        if not unchanged then
            t:Fact(factKey .. ".state.changed", true)
            t:Check(false, "capture state changed after settling during diagnostics")
        end
    elseif not settled then
        -- A timeout already failed the settle assertion. Its diagnostic image
        -- cannot establish a change after a stable state that never existed.
        t:Fact(factKey .. ".state.unsettled", true)
    end
    if options.requireUnobstructed then
        local obstruction = Live.Obstruction()
        if obstruction then
            t:Fact(factKey .. ".obstruction", obstruction)
            t:Check(false, "native capture obstructed: " .. obstruction)
            if not options.keepGoing then badge:Hide(); return false end
            -- keep the screen: note what happened, clear it out of the way and photograph what is there
            Live.Record(t); Live.Clear()
        end
    end
    active.capture = "waiting"
    local requestedAt = time()
    local started = TL.Runner.Now()
    Screenshot()
    local callMs = (TL.Runner.Now() - started) * 1000
    if measure and not factPrefix then t:Fact(factKey .. ".capture.call.ms", ("%.2f"):format(callMs)) end
    for _ = 1, 20 do
        if active.capture ~= "waiting" then break end
        t:Wait(.2)
    end
    local status = active.capture
    active.capture = nil
    badge:Hide()
    if measure and factPrefix then
        t:Fact(factKey .. ".capture", string.format("%s,%.2f,%s",status,callMs,status=="success" and ("%.2f"):format((active.lastCapture-started)*1000) or "unavailable"))
    else t:Fact(factKey .. ".capture", status) end
    if status == "success" then
        if measure and not factPrefix then t:Fact(factKey .. ".capture.ack.ms", ("%.2f"):format((active.lastCapture - started) * 1000)) end
        active.acknowledged = active.acknowledged + 1
        active.pairs[("capture.pose.%02d"):format(number)] = label:gsub("[%c|]", " "):sub(1, 60)
        active.pairs[("capture.epoch.%02d"):format(number)] = tostring(requestedAt)
        t:Fact(("capture.pose.%02d"):format(number), label)
        t:Fact(("capture.epoch.%02d"):format(number), requestedAt)
    end
    t:Check(status == "success", "client acknowledged native screenshot")
    if status == "waiting" then TL.Runner.Stop("screenshot event timed out") end
end

function Live.Diagnostics(t)
    if not active then t:Skip("No live capture is active.") end
    active.diagnosed = active.acknowledged
    t:Fact("capture.autoreload", active.explicit and active.reload and "confirmation" or "off")
    if active.settleCount then
        t:Fact("capture.settle.count", active.settleCount)
        t:Fact("capture.settle.timeout", active.settleTimeouts or 0)
        t:Fact("capture.settle.max.ms", math.floor(active.settleMax * 1000 + .5))
        t:Fact("capture.settle.min.stable.frames", active.settleMinFrames)
    end
    t:Fact("blocked.twichui", active.blocked)
    t:Check(active.blocked == 0, "no blocked or forbidden TwichUI action")
    local after = ErrorCount()
    if active.errors and after then
        t:Fact("buggrabber.new.twichui", math.max(0, after - active.errors))
        t:Check(after == active.errors, "no new TwichUI error recorded by BugGrabber")
    else
        t:Fact("buggrabber", "unavailable; runner errors still recorded")
    end
end

-- Only an explicit automated sweep can opt into reload. Nothing about a
-- pending countdown is stored in SavedVariables or reconstructed at login.
local hexBytes={}; for byte=0,255 do hexBytes[string.char(byte)]=("%02x"):format(byte) end
local enabled, requested, pending = true, false, nil
local function Say(message) TwichUI.Print("%s", message) end
local function Manual(reason)
    Say("UI reload skipped. " .. reason .. " Use /reload when safe to save available diagnostics.")
end

function Live.Request(start, ...)
    requested = true
    local ok, result = pcall(start, ...)
    requested = false
    if not ok then
        if active and not TL.Runner.Active() then Live.End() end
        Manual("Capture could not start.")
        error(result, 0)
    end
    return result
end

local RELOAD_DIALOG = "TWICHUI_TESTLAB_CAPTURE_SAVED"
local function Disarm()
    local current = pending
    pending = nil
    if current.timer then current.timer:Cancel() end
    if current.prompt then StaticPopup_Hide(RELOAD_DIALOG) end
    observer:UnregisterAllEvents()
    observer:SetScript("OnEvent", nil)
end

function Live.CancelCountdown(reason)
    if not pending then return end
    Disarm()
    Manual(reason)
end

local function ReloadCommand(value)
    if value == "off" or value == "on" then
        enabled = value == "on"
        if not enabled then
            if active then active.reload = false end
            Live.CancelCountdown("Disabled for this session.")
        end
    elseif value == "cancel" then
        if pending then Live.CancelCountdown("Countdown cancelled.")
        elseif active then active.reload = false; Say("This sweep will finish without reloading.")
        else Say("No reload is pending.") end
        return
    elseif value ~= "" and value ~= "status" then
        Say("Use /tuilab autoreload on, off, status or cancel.")
        return
    end
    Say("Automatic reload prompt for screenshot sweeps is " .. (enabled and "on" or "off") .. " for this session.")
end

local function Unsafe(ticket)
    if InCombatLockdown() then return "Combat started." end
    if active or TL.Runner.Active() then return "Another test started." end
    if TwichUI.DiagnosticsKit and TwichUI.DiagnosticsKit.State and TwichUI.DiagnosticsKit.State() ~= "stopped" then
        return "A diagnostic recording is active or finishing."
    end
    if TL.SpellcraftProbe and TL.SpellcraftProbe.Active and TL.SpellcraftProbe.Active() then return "Stop the live probe first." end
    local db = TwichUITestLabEvidenceDB
    if db ~= ticket.db or db.schema ~= 2 or not db.reports or db.reports[1] ~= ticket.row
        or ticket.row.reportHex ~= ticket.hex then return "The saved report changed." end
    if type(ReloadUI) ~= "function" or not (C_Timer and C_Timer.NewTimer) then return "Reload is unavailable." end
end

-- Record the outcome in the specific finalized report. A logout event inside
-- ReloadUI proves the boundary came from this call. An event after it returns
-- has no source payload and must be reported as correlation only.
local function InvokeClientReloadUI(ticket)
    local calling, watch, done = true, nil, false
    local receiptFrame = CreateFrame("Frame")
    local function Receipt(status)
        if TwichUITestLabEvidenceDB ~= ticket.db or ticket.db.reports[1] ~= ticket.row then return end
        local line = "\nreload-receipt: " .. status .. "\n"
        if #ticket.hex / 2 + #line <= TL.Report.MAX_BYTES then
            ticket.row.reportHex = ticket.hex .. line:gsub(".", hexBytes)
        end
    end
    local function FinishReceipt(status, reason)
        if done then return end
        done = true
        if watch then watch:Cancel() end
        receiptFrame:UnregisterAllEvents()
        receiptFrame:SetScript("OnEvent", nil)
        Receipt(status)
        if reason then Manual(reason) end
    end
    Receipt("confirmation-invoked")
    receiptFrame:SetScript("OnEvent", function(_, event, addon)
        if event == "PLAYER_LOGOUT" then
            FinishReceipt(calling and "logout-during-confirmed-call" or "logout-after-confirmed-call")
        elseif event == "PLAYER_REGEN_DISABLED" then
            FinishReceipt("combat-after-call", "Combat started.")
        elseif type(addon) == "string" and (not issecretvalue or not issecretvalue(addon))
            and (addon == "!!!TwichUI" or addon:match("^TwichUI_")) then
            FinishReceipt("client-blocked", "The client reported a blocked action.")
        end
    end)
    receiptFrame:RegisterEvent("PLAYER_LOGOUT")
    receiptFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    receiptFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
    receiptFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    watch = C_Timer.NewTimer(5, function()
        FinishReceipt("client-stayed-running", "The client did not reload.")
    end)
    ReloadUI()
    calling = false
end

-- Forever 71619 rejected ReloadUI from a timer, even outside combat.
-- The countdown may open a prompt. Only the player's click invokes ReloadUI.
local function OfferPrompt(ticket)
    local interact = TwichUI.Interact
    if not (interact and interact.Confirm and StaticPopup_Hide) then
        Live.CancelCountdown("Reload prompt unavailable.")
        return
    end
    local function Accept()
        if pending ~= ticket then return end
        ticket.prompt = nil
        local reason = Unsafe(ticket)
        if reason then Live.CancelCountdown(reason); return end
        Disarm()
        InvokeClientReloadUI(ticket)
    end
    local function Decline()
        if pending ~= ticket then return end
        ticket.prompt = nil
        Live.CancelCountdown("Staying in this session.")
    end
    local ok, popup = pcall(interact.Confirm, RELOAD_DIALOG,
        "Capture complete. Reload the UI to save the matching diagnostics for export?", Accept,
        { accept = "Reload UI", cancel = "Stay", onCancel = Decline })
    if ok and popup then ticket.prompt = true else Live.CancelCountdown("Reload prompt unavailable.") end
end

local function Countdown(ticket)
    if pending ~= ticket or ticket.prompt then return end
    local reason = Unsafe(ticket)
    if reason then Live.CancelCountdown(reason); return end
    if ticket.seconds == 0 then
        ticket.timer = nil
        OfferPrompt(ticket)
        return
    end
    Say(("Reload prompt in %d… /tuilab autoreload cancel to stay."):format(ticket.seconds))
    ticket.seconds = ticket.seconds - 1
    ticket.timer = C_Timer.NewTimer(1, function() Countdown(ticket) end)
end

local function StartCountdown(db, row, hex)
    local ticket = { db = db, row = row, hex = hex, seconds = 3 }
    pending = ticket
    observer:SetScript("OnEvent", function(_, event)
        Live.CancelCountdown(event == "PLAYER_REGEN_DISABLED" and "Combat started." or "Leaving the world.")
    end)
    observer:RegisterEvent("PLAYER_REGEN_DISABLED")
    observer:RegisterEvent("PLAYER_LEAVING_WORLD")
    Countdown(ticket)
end

function Live.Begin(prefix)
    if active or InCombatLockdown() or type(Screenshot) ~= "function" then return false end
    Live.CancelCountdown("Another capture started.")
    local lab = TwichUI.DevLab and TwichUI.DevLab.Window and TwichUI.DevLab.Window.Frame and TwichUI.DevLab.Window.Frame()
    if lab and lab:IsShown() then lab:Hide(); aside = lab end
    observer = observer or CreateFrame("Frame")
    observer:SetScript("OnEvent", function(_, event, name)
        if event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then
            if active and active.capture == "waiting" then
                active.lastCapture = TL.Runner.Now()
                active.capture = event == "SCREENSHOT_SUCCEEDED" and "success" or "failed"
            end
        elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LEAVING_WORLD" then
            if active then active.interrupted = true end
        elseif active and (name == "!!!TwichUI" or type(name) == "string" and name:find("^TwichUI_")) then
            active.blocked = active.blocked + 1
        end
    end)
    for _, event in ipairs({ "SCREENSHOT_SUCCEEDED", "SCREENSHOT_FAILED", "PLAYER_REGEN_DISABLED", "PLAYER_LEAVING_WORLD", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        observer:RegisterEvent(event)
    end
    if not badge then
        badge = CreateFrame("Frame", nil, UIParent)
        badge:SetFrameStrata("TOOLTIP")
        badge:SetSize(370, 26); badge:SetPoint("TOP", UIParent, "TOP", 0, -6)
        local bg = badge:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(); bg:SetColorTexture(.07, .045, .03, .96)
        badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        badge.text:SetPoint("CENTER")
        badge:Hide()
    end
    active = { prefix = prefix, explicit = requested and prefix ~= "POINTER", reload = enabled,
        attempts = 0, acknowledged = 0, pairs = {}, blocked = 0, errors = ErrorCount(), noted = setmetatable({}, { __mode = "k" }) }
    -- errors from before this run are not this run's
    pcall(function() for _, err in ipairs(BugGrabber:GetDB() or {}) do active.noted[err] = tonumber(err.counter) or 1 end end)
    return true
end

function Live.End()
    local run = active
    if run then run.obstructed = Live.Obstruction() end
    if badge then badge:Hide() end
    if observer then observer:UnregisterAllEvents(); observer:SetScript("OnEvent", nil) end
    active = nil
    if aside then aside:Show(); aside = nil end
    return run
end

-- WoW flushes this separate, development-only scratch variable on normal logout or reload.
-- Hex makes the bounded report readable by the local collector without evaluating a Lua file.
local MAX_REPORTS = 4
function Live.Export(summary, report)
    if type(report) ~= "string" or #report > TL.Report.MAX_BYTES then return end
    local suite = table.concat(summary.cats or {}, ","):gsub("[^%w_,%.%-]", "_"):sub(1, 100)
    local previous = TwichUITestLabEvidenceDB
    if type(previous) == "table" and type(previous.schema) == "number" and previous.schema > 2 then return end
    local reports = { {
        finishedAt = time(),
        suite = suite,
        reportHex = report:gsub(".", hexBytes),
    } }
    local prior
    if type(previous) == "table" then
        if previous.schema == 1 then prior = { previous }
        elseif previous.schema == 2 then prior = previous.reports end
    end
    if type(prior) == "table" then
        local retained = { [suite] = true }
        for i = 1, MAX_REPORTS do
            if #reports >= MAX_REPORTS then break end
            local row = prior[i]
            if type(row) == "table" and type(row.suite) == "string" and #row.suite <= 100
                and not row.suite:find("[^%w_,%.%-]") and not retained[row.suite]
                and type(row.finishedAt) == "number" and row.finishedAt >= 0 and row.finishedAt < 1e12 and row.finishedAt % 1 == 0
                and type(row.reportHex) == "string" and #row.reportHex > 0 and #row.reportHex <= 2 * TL.Report.MAX_BYTES
                and #row.reportHex % 2 == 0 and not row.reportHex:find("[^a-f0-9]") then
                retained[row.suite] = true
                reports[#reports + 1] = { suite = row.suite, finishedAt = row.finishedAt, reportHex = row.reportHex }
            end
        end
    end
    TwichUITestLabEvidenceDB = { schema = 2, reports = reports }
    return true, TwichUITestLabEvidenceDB
end

---------------------------------------------------------------------------
-- Screenshot captures: what a capture does when it ends, and the list the Developer Lab offers.
---------------------------------------------------------------------------
-- Pair each acknowledged request with its pose and epoch in this run's
-- results. A partial report is still useful for diagnosis, but cannot reload.
local function Complete(run, summary, report)
    if summary.ended ~= "complete" or #summary.results == 0 then return false, "The capture suite did not finish." end
    if run.cleanupFailed then return false, "Capture cleanup failed." end
    if run.blocked > 0 then return false, "The client blocked a TwichUI action during capture." end
    if run.obstructed then return false, "Capture interrupted by " .. run.obstructed .. "." end
    for _, result in ipairs(summary.results) do
        if result.status ~= "pass" then
            local detail = result.fails and result.fails[1] or result.detail
            local reason = ("Capture check %s (%s)."):format(TL.Report.Clean(result.id, 80), TL.Report.Clean(result.status, 20))
            if detail and detail ~= "" then reason = reason .. " " .. TL.Report.Clean(detail, 160) end
            return false, reason
        end
    end
    if run.attempts == 0 then return false, "The capture suite ended before requesting a screenshot." end
    if run.capture or run.acknowledged ~= run.attempts or run.diagnosed ~= run.attempts then
        return false, ("%d of %d screenshot requests acknowledged, %d diagnosed."):format(run.acknowledged, run.attempts, run.diagnosed or 0)
    end
    if type(report) ~= "string" or not report:match("^TWICHUI%-TESTLAB REPORT schema %d+\n")
        or not report:find(" | ended: complete\n", 1, true)
        or report:find("\n%.%.%. %(cut at %d+ bytes%)") then return false, "The capture report is incomplete." end
    local facts = report:match("\nfacts: ([^\n]+)")
    if not facts or not facts:find("blocked.twichui=0", 1, true) then return false, "The capture report is missing safety diagnostics." end
    local pairError = "Screenshot receipts do not match the capture report."
    for number = 1, run.attempts do
        if not run.pairs[("capture.pose.%02d"):format(number)] or not run.pairs[("capture.epoch.%02d"):format(number)] then return false, pairError end
    end
    local matched, expected = 0, nil
    for _, result in ipairs(summary.results) do
        for _, fact in ipairs(result.facts or {}) do
            local key, value = fact[1], fact[2]
            if key == "capture.expected" then
                if expected or not tonumber(value) then return false, pairError end
                expected = tonumber(value)
            elseif key:match("^capture%.pose%.%d+$") or key:match("^capture%.epoch%.%d+$") then
                if run.pairs[key] ~= value or not facts:find(key .. "=" .. value, 1, true) then return false, pairError end
                run.pairs[key] = nil
                matched = matched + 1
            end
        end
    end
    return matched == run.attempts * 2 and (not expected or expected == run.attempts), pairError
end

function Live.Finish(summary, run)
    local ok, report = pcall(TL.Report.Build, summary)
    local written, saved, db
    if ok and run and run.explicit and type(report) == "string" then
        report = report .. "\ncapture-finalized: pending"
    end
    if ok then written, saved, db = pcall(Live.Export, summary, report) end
    local row = db and db.reports[1]
    local hex = row and row.reportHex
    local notified = true
    if Live.listener then notified = pcall(Live.listener, summary) end
    if not run or not run.explicit then return end
    run.explicit = nil
    if run.interrupted or summary.ended == "combat" then
        Manual("Combat or a world transition interrupted capture.")
        return
    end
    if not written or not saved or not row then
        Manual("The capture report could not be prepared.")
        return
    end
    if not notified then
        Manual("The Test Lab results could not be updated.")
        return
    end
    local complete, reason = Complete(run, summary, report)
    if not complete then
        Manual(reason)
        return
    end
    local finalized = report:gsub("capture%-finalized: pending$", "capture-finalized: complete")
    if #finalized + 80 > TL.Report.MAX_BYTES or TwichUITestLabEvidenceDB ~= db
        or db.reports[1] ~= row or row.reportHex ~= hex then
        Manual("The final report could not be sealed.")
        return
    end
    hex = finalized:gsub(".", hexBytes)
    row.reportHex = hex
    Say(("Capture complete. %d screenshots acknowledged and report ready."):format(run.acknowledged))
    if run.reload and enabled then StartCountdown(db, row, hex) else Manual("Disabled for this sweep.") end
end

-- A feature's own teardown may throw before handing the run back.
function Live.CleanupError(summary)
    if not active then return end
    local run = Live.End()
    run.cleanupFailed = true
    Live.Finish(summary, run)
end

local function Call(module, fn, ...)
    local m = TL[module]
    if m and m[fn] then return m[fn](...) end
end
Live.captures = {
    { id = "acceptance", label = "Visual acceptance set", command = "migration capture acceptance",
        about = "Every page of the acceptance review, photographed in one go.", start = function() Call("MigrationReview", "Start", "acceptance") end },
    { id = "finishing", label = "Finishing set", command = "migration capture finishing",
        about = "The shorter finishing review.", start = function() Call("MigrationReview", "Start", "finishing") end },
    { id = "migration", label = "All migration screens", command = "migration capture",
        about = "The whole migration review. Smaller sets still run from the command.", start = function() Call("MigrationReview", "Start", "") end },
    { id = "modern-reminders", label = "Reminders production capture", command = "modern capture reminders",
        about = "Photographs the Reminders page.", start = function() Call("Modernization", "Start", "reminders", "") end },
    { id = "modern-auction", label = "Auction House production capture", command = "modern capture auction",
        about = "Open the independent Auction House preview first.", start = function() Call("Modernization", "Start", "auction", "") end },
    { id = "design", label = "Design Studio capture", command = "design capture",
        about = "Every Design Studio pose. Keep the mouse outside the gallery.", start = function() Call("DesignStudio", "Capture") end },
    { id = "design-focused", label = "Design Studio focused capture", command = "design capture focused",
        about = "The focused Design Studio poses.", start = function() Call("DesignStudio", "Capture", "focused") end },
    { id = "spellcraft-settings", label = "Spellcraft and Key Bindings settings", command = "design capture spellcraft settings",
        about = "Photographs Action Bars and Key Bindings using read-only settings and action fixtures.",
        start = function() Call("BindingSettingsReview", "Start") end },
    { id = "living-highlights", label = "Living Highlights", command = "design capture highlights",
        about = "Photographs actual-size highlight activation, overlap and expiry.",
        start = function() Call("LivingHighlightsReview", "Start") end },
    { id = "design-spellcraft", label = "Spellcraft socket comparison", command = "design capture spellcraft",
        about = "Socket relief and Awakening comparisons, with live gameplay bars when available.", start = function() Call("DesignStudio", "Capture", "spellcraft") end },
    { id = "design-databars", label = "Data Bars", command = "design capture databars",
        about = "Photographs the production renderer in Design Studio and on the current gameplay scene.",
        start = function() Call("DesignStudio", "Capture", "databars") end },
    { id = "design-databars-interactions", label = "Data Bars interactions", command = "design capture databars interactions",
        about = "Photographs the live Gold, equipment, performance and quick-access panels.",
        start = function() Call("DesignStudio", "Capture", "databars", "interactions") end },
    { id = "design-databars-providers", label = "Databars provider readouts", command = "design capture databars providers",
        about = "Photographs the additional instrument panels and bottom-dock coexistence in live gameplay.",
        start = function() Call("DesignStudio", "Capture", "databars", "providers") end },
    { id = "design-databars-layouts", label = "Databars layout freedom", command = "design capture databars layouts",
        about = "Captures responsive scratch arrangements and the owner's HUD before and after.",
        start = function() Call("DesignStudio", "Capture", "databars", "layouts") end },
    { id = "design-databars-parity", label = "Data Bars placement parity", command = "design capture databars parity",
        about = "Compares the same applied Data Bar on the HUD and in Settings, with physical anchor measurements.",
        start = function() Call("DesignStudio", "Capture", "databars", "parity") end },
    { id = "design-databars-style", label = "Databars floating style", command = "design capture databars style",
        about = "Captures the Gold tooltip and Quick Access menu.",
        start = function() Call("DesignStudio", "Capture", "databars", "style") end },
    { id = "hover", label = "Pointer observation", command = "modern hover",
        about = "Waits for you: move the pointer as the prompt asks.", start = function() Call("NativeHover", "Start") end },
    { id = "auction-inputs", label = "Auction House input states", command = "modern inputs",
        about = "Waits for you: use the fields as the prompt asks.", start = function() Call("NativeHover", "Start", "auction-inputs") end },
    { id = "studio-inputs", label = "Design Studio input states", command = "design inputs",
        about = "Waits for you: use the fields as the prompt asks.", start = function() Call("NativeHover", "Start", "studio-inputs") end },
    { id = "adventure-acceptance", label = "Adventure acceptance", command = "acceptance",
        about = "The Adventure Center and tracker acceptance sweep.", start = function() Call("Adventure", "StartAcceptance") end },
    { id = "adventure", label = "Adventure sweep", command = "adventure",
        about = "Walks the Adventure Center.", start = function() Call("Adventure", "Start") end },
    { id = "tracker", label = "Dungeon Tracker evidence", command = "tracker",
        about = "Needs a current dungeon run.", start = function() Call("Adventure", "StartTracker") end },
    { id = "tracker-designer", label = "Tracker designer evidence", command = "tracker designer",
        about = "Photographs the tracker designer.", start = function() Call("Adventure", "StartDesigner") end },
    { id = "navigation", label = "Dungeon navigation evidence", command = "navigation",
        about = "Needs a current dungeon run.", start = function() Call("Adventure", "StartNavigation") end },
    { id = "atlas", label = "Atlas captures", command = "atlas",
        about = "Start outside a dungeon with both map windows closed.", start = function() Call("Cartography", "Start") end },
}

---------------------------------------------------------------------------
-- /tuilab: the capture and observation commands. Bare /tuilab opens the Developer Lab.
---------------------------------------------------------------------------
local R = TwichUI
SLASH_TWICHUILAB1 = "/tuilab"
if not SlashCmdList then return end
SlashCmdList["TWICHUILAB"] = function(arg)
    local surface,phase=(arg or ""):match("^modern capture (%a+)%s*(%a*)$")
    local migration,batch=(arg or ""):match("^migration capture%s*(%a*)%s*(%d?)$")
    local spellcraft = arg == "spellcraft" and "" or (arg or ""):match("^spellcraft%s+(.+)$")
    if migration and batch~="" then migration=migration..batch end
    local reload = (arg or ""):match("^autoreload%s*(%a*)$")
    if reload then ReloadCommand(reload)
    elseif spellcraft and TL.SpellcraftProbe then TL.SpellcraftProbe.Command(spellcraft)
    elseif migration and TL.MigrationReview then Live.Request(TL.MigrationReview.Start, migration)
    elseif surface and TL.Modernization then Live.Request(TL.Modernization.Start, surface,phase)
    elseif arg=="modern inputs" and TL.NativeHover then TL.NativeHover.Start("auction-inputs")
    elseif arg=="design inputs" and TL.NativeHover then TL.NativeHover.Start("studio-inputs")
    elseif arg=="modern hover" and TL.NativeHover then TL.NativeHover.Start()
    elseif arg=="modern hover stop" and TL.NativeHover then TL.NativeHover.Stop()
    elseif arg == "modern stop" then TL.Runner.Stop("user")
    elseif arg == "design capture highlights" and TL.LivingHighlightsReview then Live.Request(TL.LivingHighlightsReview.Start)
    elseif arg == "design capture highlights stop" then TL.Runner.Stop("user")
    elseif arg == "design capture spellcraft settings stop" then TL.Runner.Stop("user")
    elseif arg == "design stop" and TL.DesignStudio then TL.DesignStudio.StopCapture()
    elseif arg == "design capture spellcraft settings" and TL.BindingSettingsReview then Live.Request(TL.BindingSettingsReview.Start)
    elseif arg == "design capture databars" and TL.DesignStudio then Live.Request(TL.DesignStudio.Capture, "databars")
    elseif arg == "design capture databars interactions" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "interactions")
    elseif arg == "design capture databars providers" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "providers")
    elseif arg == "design capture databars instruments" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "instruments")
    elseif arg == "design capture databars materials" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "materials")
    elseif arg == "design replay databars ember" and TL.DatabarReview then
        TL.DatabarReview.ReplayCenterpiece()
    elseif arg == "design replay databars tempered" and TL.DatabarReview then
        TL.DatabarReview.ReplayCenterpiece("tempered")
    elseif arg == "design replay databars city" and TL.DatabarReview then
        TL.DatabarReview.ReplayCenterpiece("bronze", "city")
    elseif arg == "design replay databars dungeon" and TL.DatabarReview then
        TL.DatabarReview.ReplayCenterpiece("bronze", "dungeon")
    elseif arg == "design capture databars bronzehud" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "bronzehud")
    elseif arg == "design capture databars temperedhud" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "temperedhud")
    elseif arg == "design capture databars emberhud" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "emberhud")
    elseif arg == "design capture databars temperedrims" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "temperedrims")
    elseif arg == "design capture databars awakening" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "awakening")
    elseif arg == "design capture databars instrumentstates" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "instrumentstates")
    elseif arg == "design capture databars layouts" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "layouts")
    elseif arg == "design capture databars parity" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "parity")
    elseif arg == "design capture databars edge" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "edge")
    elseif arg == "design capture databars adaptive" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "adaptive")
    elseif arg == "design capture databars style" and TL.DesignStudio then
        Live.Request(TL.DesignStudio.Capture, "databars", "style")
    elseif arg == "databars mark" and TL.DatabarReview then TL.DatabarReview.Persistence("mark")
    elseif arg == "databars check" and TL.DatabarReview then TL.DatabarReview.Persistence("check")
    elseif arg == "design databars" and TL.DesignStudio then
        TL.DesignStudio.Show()
        TL.DesignStudio.Page("Instruments")
    elseif arg == "design capture spellcraft" and TL.DesignStudio then Live.Request(TL.DesignStudio.Capture, "spellcraft")
    elseif arg == "design capture spellcraft acceptance" and TL.DesignStudio then Live.Request(TL.DesignStudio.Capture, "spellcraft", "acceptance")
    elseif arg == "design capture spellcraft elemental" and TL.DesignStudio then Live.Request(TL.DesignStudio.Capture, "spellcraft", "elemental")
    elseif arg == "design capture spellcraft iron" and TL.DesignStudio then Live.Request(TL.DesignStudio.Capture, "spellcraft", "iron")
    elseif arg == "design spellcraft" and TL.DesignStudio then
        TL.DesignStudio.Show()
        TL.DesignStudio.Page("Spellcraft")
    elseif arg == "design capture focused" and TL.DesignStudio then Live.Request(TL.DesignStudio.Capture, "focused")
    elseif arg == "design capture" and TL.DesignStudio then Live.Request(TL.DesignStudio.Capture)
    elseif arg == "design" and TL.DesignStudio then
        TL.DesignStudio.Show()
    elseif arg == "acceptance" and TL.Adventure then Live.Request(TL.Adventure.StartAcceptance)
    elseif arg == "acceptance stop" and TL.Adventure and TL.Adventure.AcceptanceActive() then TL.Runner.Stop("user")
    elseif arg == "adventure" and TL.Adventure then Live.Request(TL.Adventure.Start)
    elseif arg == "adventure stop" and TL.Adventure and TL.Adventure.Active() then TL.Runner.Stop("user")
    elseif arg == "tracker designer" and TL.Adventure then Live.Request(TL.Adventure.StartDesigner)
    elseif arg == "tracker designer stop" and TL.Adventure and TL.Adventure.DesignerActive() then TL.Runner.Stop("user")
    elseif arg == "tracker" and TL.Adventure then Live.Request(TL.Adventure.StartTracker)
    elseif arg == "tracker stop" and TL.Adventure and TL.Adventure.TrackerActive() then TL.Runner.Stop("user")
    elseif arg == "navigation" and TL.Adventure then Live.Request(TL.Adventure.StartNavigation)
    elseif arg == "navigation stop" and TL.Adventure and TL.Adventure.NavigationActive() then TL.Runner.Stop("user")
    elseif arg == "atlas" and TL.Cartography then Live.Request(TL.Cartography.Start)
    elseif arg == "atlas stop" and TL.Cartography and TL.Cartography.Active() then TL.Runner.Stop("user")
    elseif not (R.OpenDeveloperLab and R.OpenDeveloperLab("")) then
        R.Print("The Developer Lab is not installed.")
    end
end
