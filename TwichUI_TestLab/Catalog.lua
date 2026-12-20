-- Development-only Auraweave evidence. Never inspect native aura objects/data.
-- Owner-started captures traverse only the independent Settings window.
local R = TwichUI
local TL, Review = R.TestLab, {}
TL.AuraweaveReview = Review
local active
local pages = {
    { "auraweave", "Design" }, { "auraweaveAuras", "Auras" },
    { "auraweavePosition", "Position" }, { "auraweaveProfiles", "Profiles" },
}
local parts = { "bars", "background", "fill", "icon", "name", "duration", "stacks", "border", "motion" }
local function Scalar(t, key, value)
    local kind = type(value)
    if kind == "boolean" then t:Fact(key, value)
    elseif kind == "string" then t:Fact(key, value:sub(1, 60))
    elseif kind == "number" and value == value and value > -math.huge and value < math.huge then t:Fact(key, value) end
end
local function Fields(t, prefix, source, keys)
    if type(source) ~= "table" then return end
    for _, key in ipairs(keys) do Scalar(t, prefix .. key, rawget(source, key)) end
end
local function Facts(t)
    local N = R.AuraweaveNative
    if not N or type(N.Status) ~= "function" then t:Skip("Auraweave native module is unavailable in this build.") end
    local status = N.Status() -- Plain configuration summaries only, never dump arbitrary tables.
    if t:Check(type(status) == "table", "public capability summary is available") then
        Fields(t, "auraweave.", status, { "capability", "anchor", "anchorFallback", "pending", "fallback", "reloadRequired", "effectFallback" })
        for _, scope in ipairs({ "helpful", "harmful" }) do
            local motion, duration = rawget(status, "motion"), rawget(status, "duration")
            Fields(t, "auraweave.motion." .. scope .. ".", type(motion) == "table" and rawget(motion, scope),
                { "requestedMode", "mode", "reason", "nativeShownAlpha", "sourceSupported", "clientQualified", "assignmentSupported", "assignmentReason", "fallback", "partialFallback", "fallbackReason" })
            Fields(t, "auraweave.duration." .. scope .. ".", type(duration) == "table" and rawget(duration, scope),
                { "requestedFormat", "format", "formatterCreated", "lowTimeColor", "warningSeconds", "clientQualified", "formatterReason", "warningReason", "fallback", "binderFallback", "partialFallback" })
        end
    end
    local motion = R.AuraweaveMotion
    if motion and type(motion.Counters) == "function" then
        local counts = motion.Counters()
        -- Cumulative initializer work, NOT current visible auras or playing groups.
        for _, entry in ipairs({ {"calls","calls"}, {"groupsCreated","groupsCreated"},
            {"animationsCreated","animationsCreated"}, {"shownGroups","shownRegistrations"},
            {"formattersCreated","formattersCreated"}, {"colorCurvesCreated","colorCurvesCreated"}, {"fallbacks","fallbacks"} }) do
            local value = type(counts) == "table" and rawget(counts, entry[1])
            if type(value) == "number" and value >= 0 and value < 1e12 and value % 1 == 0 then
                t:Fact("auraweave.prepared." .. entry[2], value)
            end
        end
        t:Note("Prepared counters are cumulative configuration allocations/registrations, not active auras, playing animations or measured native CPU/memory.")
    end
    t:Fact("auraweave.live.acceptance", "pending owner gameplay qualification")
    t:Note("Facts and screenshots do not qualify native drain, combat safety, retargeting or EUI anchoring. See docs/auraweave-native-checklist.md.")
end
local function Generation()
    return R.Profiles and R.Profiles.Generation and R.Profiles.Generation()
end
local function RememberStudio()
    local S = R.AuraweaveStudio
    if active and S and not active.studio then
        active.studio, active.scope, active.part = S, S.Scope(), S.Part()
        active.showAll = S.ShowAll and S.ShowAll()
    end
    return S
end
local function Pause(t)
    local S = RememberStudio()
    if not t:Check(S and type(S.Frame) == "function" and type(S.Select) == "function" and type(S.SetScope) == "function",
        "current Studio view APIs are available") then return false end
    local host = S.Frame() -- Owned simulated Settings preview; never a native aura row.
    local preview = host and host.preview
    if not t:Check(preview and type(preview.Stop) == "function", "simulated preview has a stop lifecycle") then return false end
    preview:Stop()
    return t:Check(preview.model and preview.model.playing == false, "simulated preview playback is stopped")
end
local function Visible(page, part)
    local UI, S = R.SettingsUI, R.AuraweaveStudio
    return active and not InCombatLockdown() and R.Profiles == active.profiles and Generation() == active.generation
        and UI and UI.IsPageActive(page) and (not part or S and S.Part() == part and S.Scope() == "all")
end
local function Continue(t, page, part)
    if not active then return false end
    if t:Check(Visible(page, part), "requested page/inspector remains visible in the same profile outside combat") then return true end
    TL.Runner.Stop("Auraweave review interrupted: page, inspector, profile or combat changed")
    return false
end
local function Capture(t, number, page, label, part)
    if not Continue(t, page, part) then return false end
    local frame = R.SettingsUI.Frame()
    -- The native HUD/container is not a descendant of this independent window.
    local truncated = TL.Live.Layout(t, frame, frame, label)
    TL.Live.Capture(t, number, label, truncated, function() return Visible(page, part) end)
    return Continue(t, page, part)
end

TL.Category{ id = "auraweave", label = "Auraweave capability facts",
    blurb = "Configuration and public capability summaries only; no aura inspection or gameplay qualification." }
TL.Case{ id = "auraweave.integration.facts", cat = "auraweave", class = "readonly", budget = 3, run = Facts }
TL.Category{ id = "auraweave-review", label = "Auraweave Studio native review", optin = true,
    blurb = "Owner-started four-page and nine-inspector capture: TwichUI.TestLab.AuraweaveReview.Start(). No configuration edits." }
TL.Case{ id = "auraweave.review.studio", cat = "auraweave-review", class = "readonly", budget = 60, run = function(t)
    if not active then t:Skip("Start through TwichUI.TestLab.AuraweaveReview.Start().") end
    for number, page in ipairs(pages) do
        if InCombatLockdown() or Generation() ~= active.generation then TL.Runner.Stop("combat or profile changed"); return end
        local ok = R:OpenSettings(page[1])
        if not t:Check(ok == true, "opened " .. page[2] .. " in existing Settings") then return end
        if not Pause(t) then return end
        t:Wait(.7)
        if not Capture(t, number, page[1], "auraweave-" .. page[2]:lower()) then return end
    end
    if not t:Check(R:OpenSettings("auraweave") == true, "returned to Design for contextual inspectors") then return end
    if not Pause(t) then return end
    local S = R.AuraweaveStudio
    if not t:Check(S.SetScope("all") == true, "inspector review uses explicit shared scope") then return end
    for number, part in ipairs(parts) do
        if not Continue(t, "auraweave") then return end
        if not t:Check(S.Select(part) == true, "selected " .. part .. " inspector") then return end
        t:Wait(.7) -- Let Studio's existing coalesced view refresh finish; no polling.
        if not Pause(t) then return end
        if not Capture(t, #pages + number, "auraweave", "auraweave-inspector-" .. part, part) then return end
    end
    t:Fact("auraweave.review.captures.requested", #pages + #parts)
    t:Fact("auraweave.visual.verdict", "pending owner screenshot review; preview values are simulated")
    Facts(t)
    TL.Live.Diagnostics(t)
end }

function Review.Start()
    local UI, Live = R.SettingsUI, TL.Live
    if active or TL.Runner.Active() or InCombatLockdown() or (UI and UI.IsShown()) or not Live then return false end
    if not R.AuraweaveConfig or not Live.Begin("AW") then return false end
    active = { profiles = R.Profiles, generation = Generation() }
    RememberStudio()
    local lab = TL.Window.Frame()
    if lab then lab:Hide() end
    local finished
    local function Done(summary)
        if finished then return end
        finished = true
        local saved = active
        active = nil
        local cleanupError
        local function Clean(fn, ...)
            local ok, err = pcall(fn, ...)
            if not ok and not cleanupError then cleanupError = err end
        end
        if R.SettingsUI and R.SettingsUI.IsShown() then Clean(R.SettingsUI.Close) end
        -- Restore transient selection only in the unchanged profile. Never resume playback.
        if saved and saved.studio then
            local S = saved.studio
            if R.Profiles == saved.profiles and Generation() == saved.generation then
                Clean(S.SetScope, saved.scope); Clean(S.Select, saved.part)
                if S.SetShowAll then Clean(S.SetShowAll, saved.showAll) end
            end
            Clean(S.Stop) -- Leave playback stopped even if another cleanup operation fails.
        end
        Clean(Live.End)
        Clean(TL.Window.Show)
        if summary then Clean(TL.Window.OnDone, summary) end
        if cleanupError then error(cleanupError, 0) end
    end
    local ok = TL.Runner.Start(TL.Select({ ["auraweave-review"] = true }), {
        cats = { "auraweave-review" }, onDone = Done,
    })
    if not ok then Done() end
    return ok
end
