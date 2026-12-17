-- Shared development-only native UI evidence for opt-in feature sweeps.
local TL = TwichUI.TestLab
local Live = {}
TL.Live = Live
local active, observer, badge

local function ErrorCount()
    local grab = BugGrabber
    if not (grab and grab.GetDB and grab.GetSessionId) then return nil end
    local ok, n = pcall(function()
        local count, session = 0, grab:GetSessionId()
        for _, err in ipairs(grab:GetDB() or {}) do
            if err.session == session and type(err.message) == "string" and err.message:find("!!!TwichUI", 1, true) then
                count = count + (tonumber(err.counter) or 1)
            end
        end
        return count
    end)
    if ok then return n end
end

function Live.Layout(t, frame, host, key, checkText)
    local l, b, width, height = frame:GetRect()
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    t:Check(host:IsVisible() and l and l * scale >= -1 and b * scale >= -1 and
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
    end
    t:Check(fonts > 0 and textures > 0, "visible page contains text and textures")
    t:Fact("text.regions", fonts)
    t:Fact("texture.regions", textures)
    t:Fact(key .. ".truncated.candidates", truncated)
    if cursor <= #frames then t:Fact("layout", "frame budget reached") end
    return truncated
end

function Live.Capture(t, number, label, truncated, visible, measure)
    badge.text:SetText(("TWICHUI %s %02d · %s · clip candidates %d"):format(active.prefix, number, label, truncated))
    badge:Show()
    -- Forever's native screenshot filenames use whole seconds. Wait past the previous capture's second boundary.
    local delay = active.lastCapture and active.lastCapture + 1.25 - TL.Runner.Now() or 0
    t:Wait(math.max(.4, delay))
    if not visible() then TL.Runner.Stop("review window closed"); return end
    active.capture = "waiting"
    local requestedAt = time()
    local started = TL.Runner.Now()
    Screenshot()
    if measure then t:Fact(label .. ".capture.call.ms", ("%.2f"):format((TL.Runner.Now() - started) * 1000)) end
    for _ = 1, 20 do
        if active.capture ~= "waiting" then break end
        t:Wait(.2)
    end
    local status = active.capture
    active.capture = nil
    badge:Hide()
    t:Fact(label .. ".capture", status)
    if status == "success" then
        if measure then t:Fact(label .. ".capture.ack.ms", ("%.2f"):format((active.lastCapture - started) * 1000)) end
        t:Fact(("capture.pose.%02d"):format(number), label)
        t:Fact(("capture.epoch.%02d"):format(number), requestedAt)
    end
    t:Check(status == "success", "client acknowledged native screenshot")
    if status == "waiting" then TL.Runner.Stop("screenshot event timed out") end
end

function Live.Diagnostics(t)
    if not active then t:Skip("No live capture is active.") end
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

function Live.Begin(prefix)
    if active or InCombatLockdown() or type(Screenshot) ~= "function" then return false end
    observer = observer or CreateFrame("Frame")
    observer:SetScript("OnEvent", function(_, event, name)
        if event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then
            if active and active.capture == "waiting" then
                active.lastCapture = TL.Runner.Now()
                active.capture = event == "SCREENSHOT_SUCCEEDED" and "success" or "failed"
            end
        elseif active and (name == "!!!TwichUI" or name == "TwichUI_TestLab") then
            active.blocked = active.blocked + 1
        end
    end)
    for _, event in ipairs({ "SCREENSHOT_SUCCEEDED", "SCREENSHOT_FAILED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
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
    active = { prefix = prefix, blocked = 0, errors = ErrorCount() }
    return true
end

function Live.End()
    if badge then badge:Hide() end
    if observer then observer:UnregisterAllEvents() end
    active = nil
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
        reportHex = report:gsub(".", function(byte) return ("%02x"):format(byte:byte()) end),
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
end
