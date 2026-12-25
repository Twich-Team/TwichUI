-- Development-only Auraweave capability facts. Never inspect native aura objects or data. Screens are captured
-- by the settings acceptance plan (MigrationReview.lua).
local R = TwichUI
local TL = R.TestLab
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
    if not N or type(N.Status) ~= "function" then t:Unavailable("Auraweave native module is unavailable in this build.") end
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
TL.Category{ id = "auraweave", label = "Auraweave capability facts",
    blurb = "Configuration and public capability summaries only; no aura inspection or gameplay qualification." }
TL.Case{ id = "auraweave.integration.facts", cat = "auraweave", class = "readonly", budget = 3, run = Facts }
