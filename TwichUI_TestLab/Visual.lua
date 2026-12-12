-- Owner-started navigation and native screenshot evidence. Only registered, local addon views.
local R = TwichUI
local TL, V = R.TestLab, {}
TL.Visual = V
local suites, active, observer, badge = {}, nil, nil, nil
local ID = "^[a-z0-9][a-z0-9%-]*$"

-- One bounded string in this development addon's own SavedVariables. The host reads it as data.
local function Encode(value)
    return (tostring(value):gsub("[^a-zA-Z0-9_.%-]", function(char)
        return ("%s%02X"):format("%", char:byte())
    end))
end

local function Add(lines, ...)
    local fields = { ... }
    for i, field in ipairs(fields) do fields[i] = Encode(field) end
    lines[#lines + 1] = table.concat(fields, "|")
end

local function ErrorSnapshot()
    local grab = BugGrabber
    if not (grab and type(grab.GetDB) == "function" and type(grab.GetSessionId) == "function") then return end
    local ok, session, errors = pcall(function()
        local current, counts = grab:GetSessionId(), {}
        for _, err in ipairs(grab:GetDB() or {}) do
            local message = err.message
            if err.session == current and type(message) == "string"
                and (message:find("!!!TwichUI", 1, true) or message:find("TwichUI_", 1, true)) then
                local key = message:match("^[^\r\n]*"):sub(1, 500)
                counts[key] = (counts[key] or 0) + (tonumber(err.counter) or 1)
            end
        end
        return current, counts
    end)
    if ok and type(session) == "number" and session > 0 then return session, errors end
end

function V.CheckLayout(t, frame)
    if not t:Check(frame and frame:IsVisible(), "expected frame is visible") then return false end
    local x, y, width, height = frame:GetRect()
    local left, bottom, screenWidth, screenHeight = UIParent:GetRect()
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if not t:Check(x and y and width and height and left and bottom and screenWidth and screenHeight
        and width > 0 and height > 0 and scale > 0, "frame has usable geometry") then return false end
    t:Fact("frame.size", ("%.0f x %.0f"):format(width, height))
    return t:Check(x * scale >= left - 1 and y * scale >= bottom - 1
        and (x + width) * scale <= left + screenWidth + 1
        and (y + height) * scale <= bottom + screenHeight + 1, "frame fits the client viewport")
end

local function Capture(t, key, pose)
    local fr, why = pose.open(t)
    if not fr then t:Skip(why or "view unavailable") end
    -- Allow the expected page to settle and keep native, second-resolution names distinct.
    local gap = active.lastShot and active.lastShot + 1.3 - TL.Runner.Now() or 0
    t:Wait(math.max(.45, gap))
    if pose.visible and not t:Check(pose.visible(), "expected page is still selected") then return end
    if not fr:IsVisible() then t:Skip("view closed during navigation") end
    V.CheckLayout(t, fr)
    if pose.check then pose.check(t, fr) end
    if type(Screenshot) ~= "function" then
        t:Check(false, "native screenshot API is available")
        return
    end
    badge.text:SetText(("TwichUI %s / %s"):format(active.token, key))
    badge:Show()
    t:Wait(.12)
    if not fr:IsVisible() or pose.visible and not pose.visible() then
        badge:Hide()
        t:Skip("view changed before capture")
    end
    active.shot, active.shotStatus = key, "waiting"
    active.lastShot = TL.Runner.Now()
    Screenshot()
    for _ = 1, 25 do
        if active.shotStatus ~= "waiting" then break end
        t:Wait(.2)
    end
    local status = active.shotStatus
    active.shot = nil
    badge:Hide()
    t:Fact("capture", status)
    t:Check(status == "saved", "client acknowledged native screenshot")
    if status == "waiting" then TL.Runner.Stop("native screenshot acknowledgement timed out") end
end

-- A suite is loaded via the TOC, never from slash arguments or data files. A manual record can
-- describe the remaining gameplay; it cannot run it. Max 40 poses keeps the sweep bounded.
function V.Register(id, spec)
    assert(type(id) == "string" and #id <= 32 and id:match(ID) and not suites[id], "invalid or duplicate visual suite")
    assert(type(spec.poses) == "table" and #spec.poses > 0 and #spec.poses <= 40, "invalid visual pose count")
    local cat = "visual-" .. id
    assert(TL.Category{ id = cat, label = spec.label, optin = true, manual = true })
    spec.cases = {}
    for _, pose in ipairs(spec.poses) do
        local key = pose.id
        assert(type(key) == "string" and #key <= 60 and key:match(ID) and type(pose.open) == "function", "invalid visual pose")
        local case = TL.Case{ id = cat .. "." .. key, cat = cat, class = "readonly", budget = 12,
            about = "Start the native sweep via the collector’s /tuilab visual command.", run = function(t)
            if not active or active.spec ~= spec then t:Skip("Start this suite via /tuilab visual.") end
            Capture(t, key, pose)
        end }
        assert(case, "duplicate visual pose: " .. key)
        spec.cases[#spec.cases + 1] = case
    end
    suites[id] = spec
end

local function Event(_, event, name)
    if not active then return end
    if event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then
        if active.shot and active.shotStatus == "waiting" then
            active.shotStatus = event == "SCREENSHOT_SUCCEEDED" and "saved" or "failed"
            if active.shotStatus == "saved" then active.images[#active.images + 1] = active.shot end
        else
            active.extra = active.extra + 1
        end
    elseif type(name) == "string" and (name == "!!!TwichUI" or name:match("^TwichUI_")) then
        active.blocked = active.blocked + 1
    end
end

local function Done(sum)
    local s = active
    active = nil
    badge:Hide()
    observer:UnregisterAllEvents()
    local cleanup
    if s.spec.finish then
        if InCombatLockdown() then cleanup = "Close the tested panel when out of combat."
        else
            local ok, err = pcall(s.spec.finish)
            if not ok then cleanup = tostring(err):sub(1, 500) end
        end
    end
    local _, build = GetBuildInfo()
    local lines = {}
    local session, errors = ErrorSnapshot()
    local errorSource = session and session == s.session and "BugGrabber" or "unavailable"
    Add(lines, "run", s.token, s.id, sum.ended, build or "unknown", errorSource, s.blocked, s.extra)
    if cleanup then Add(lines, "issue", cleanup) end
    for _, result in ipairs(sum.results) do
        Add(lines, "case", result.id, result.status, (result.detail or ""):sub(1, 500))
        for _, fact in ipairs(result.facts or {}) do Add(lines, "fact", result.id, fact[1], fact[2]) end
    end
    for _, key in ipairs(s.images) do Add(lines, "image", key) end
    if errorSource == "BugGrabber" then
        local retained = 0
        for message, count in pairs(errors) do
            local delta = count - (s.errors[message] or 0)
            if delta > 0 then
                Add(lines, "error", delta, message)
                retained = retained + 1
                if retained == 25 then Add(lines, "issue", "Lua error evidence limit reached."); break end
            end
        end
    end
    for _, item in ipairs(s.spec.manual or {}) do Add(lines, "manual", item) end
    TwichUITestLabEvidence = "TWL1;" .. table.concat(lines, ";")
    TL.Window.Show()
    TL.Window.OnDone(sum)
    R.Print("Visual sweep finished. Log out or /reload normally to flush evidence to the waiting collector.")
end

function V.Command(message)
    if message == "stop" then
        if active then TL.Runner.Stop("user") end
        return
    end
    local id, token = message:match("^(%S+)%s+(%S+)%s*$")
    local spec = id and suites[id]
    if not spec or not token or #token ~= 16 or not token:match("^[0-9a-f]+$") then
        R.Print("Use /tuilab visual <registered suite> <collector token>, or /tuilab visual stop.")
        return
    end
    if TL.Runner.Active() or InCombatLockdown() then R.Print("Wait until out of combat and the Test Lab is idle."); return end
    if spec.ready then
        local ok, why = spec.ready()
        if not ok then R.Print(why); return end
    end
    if not badge then
        badge = CreateFrame("Frame", nil, UIParent)
        badge:SetSize(650, 30)
        badge:SetPoint("TOP", UIParent, "TOP", 0, -4)
        badge:SetFrameStrata("TOOLTIP")
        badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        badge.text:SetPoint("CENTER")
        badge:Hide()
    end
    observer = observer or CreateFrame("Frame")
    observer:SetScript("OnEvent", Event)
    for _, event in ipairs({ "SCREENSHOT_SUCCEEDED", "SCREENSHOT_FAILED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        observer:RegisterEvent(event)
    end
    local session, errors = ErrorSnapshot()
    active = { spec = spec, id = id, token = token, session = session, errors = errors, blocked = 0, extra = 0, images = {} }
    if TL.Window.Frame() then TL.Window.Frame():Hide() end
    local started = TL.Runner.Start(spec.cases, { cats = { "visual-" .. id }, onDone = Done })
    if not started then
        active = nil
        observer:UnregisterAllEvents()
        TL.Window.Show()
    end
end
