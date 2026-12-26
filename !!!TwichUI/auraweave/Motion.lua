-- Initializer-only public native decoration and duration-text configuration.
-- Native owns aura timing and animation lifetime. Nothing here retains UI objects.
local R = TwichUI
local M = {}
R.AuraweaveMotion = M

local counts = { calls = 0, groupsCreated = 0, animationsCreated = 0, shownGroups = 0,
    formattersCreated = 0, colorCurvesCreated = 0, fallbacks = 0 }

local function Number(value, default, low, high)
    if type(value) ~= "number" or value ~= value then value = default end
    return math.max(low, math.min(high, value))
end
local function Methods(object, ...)
    if not object then return false end
    for i = 1, select("#", ...) do
        if type(object[select(i, ...)]) ~= "function" then return false end
    end
    return true
end
local function Fault(phase, err)
    -- Keep actual exceptions in the existing collector, out of capability output.
    if R.Fault then pcall(R.Fault, "Auraweave " .. phase, err) end
end

-- Counters describe prepared configuration, never shown auras or playing groups.
function M.Counters()
    local result = {}
    for key, value in pairs(counts) do result[key] = value end
    return result
end

function M.BindNative(button, regions, immutableStyle, polarity)
    local s = immutableStyle or {}
    local mode = s.motion or "enhanced"
    local intensity = Number(s.motionIntensity, 50, 0, 100) / 100
    local result = { mode = "static", sourceSupported = true, clientQualified = false,
        groups = 0, animations = 0, shownGroups = 0, nativeShownAlpha = false,
        assignmentGroups = 0, assignmentSupported = false,
        assignmentReason = "unqualified-vertex-color-composition",
        requestedMode = mode == "subtle" and "subtle" or mode == "enhanced" and "enhanced" or "static" }
    -- Polarity is trusted group configuration for a future resolved-tint cue;
    -- VertexColor/Alpha composition is not qualified, so no tint is requested
    -- or read here. The optional fourth argument changes no native setup.
    counts.calls = counts.calls + 1
    if s.reducedMotion == true then result.reason = "reduced-motion"; return result end
    if mode ~= "subtle" and mode ~= "enhanced" then result.reason = "static"; return result end
    if intensity == 0 then result.reason = "zero-intensity"; return result end
    if Number(s.opacity, 100, 0, 100) == 0 or (Number(s.fillOpacity, 100, 0, 100) == 0 and (not s.painted or s.effectOpacity == 0)) then
        result.reason = "transparent"
        return result
    end

    local ok, err = pcall(function()
        assert(Methods(button, "AddAuraShownAnimation"), "Native shown animation binder unavailable")
        local E = R.AuraweaveEffects
        assert(E and regions and (E.Layers and E.Layers(regions) or regions.fx), "Ink layers unavailable")
        local groups = E.Animations(regions)
        for _, group in ipairs(groups.shown) do
            button:AddAuraShownAnimation(group)
            if s.painted and regions.painted and regions.painted.style.loop==group then
                local paint=regions.paint
                regions.bar:SetStatusBarColor(paint.r,paint.g,paint.b,0)
            end
            counts.groupsCreated, result.groups = counts.groupsCreated + 1, result.groups + 1
            counts.animationsCreated, result.animations = counts.animationsCreated + 1, result.animations + 1
            counts.shownGroups, result.shownGroups = counts.shownGroups + 1, result.shownGroups + 1
        end
        -- Only the native client can qualify these transitions. No synthetic
        -- refresh, expiration clock or handler runs on an adopted button.
        if groups.active and Methods(button,"AddPandemicRegion","AddPandemicActiveAnimation") then
            for _,group in ipairs(groups.active) do
                local bound, why = pcall(button.AddPandemicActiveAnimation,button,group)
                if not bound then Fault("refresh window",why) end
            end
        end
        if groups.leave and Methods(button,"AddPandemicLeaveAnimation") then
            local bound, why = pcall(button.AddPandemicLeaveAnimation,button,groups.leave[1])
            if not bound then Fault("window exit",why) end
        end
        if Methods(button, "AddAuraAssignedAnimation") then
            for _, group in ipairs(groups.assigned) do
                button:AddAuraAssignedAnimation(group)
                counts.groupsCreated, result.assignmentGroups = counts.groupsCreated + 1, result.assignmentGroups + 1
                result.assignmentSupported, result.assignmentReason = true, "native-assignment"
            end
        end
    end)
    if ok then
        if result.shownGroups > 0 then
            result.mode, result.reason = mode, "native-shown-animation"
            result.nativeShownAlpha = true
        else
            result.reason = "decorative-motion-off"
        end
    else
        -- Restore the full still body if the client declined the flipbook.
        if s.painted and regions and regions.painted and regions.painted.loop then
            regions.painted.loop:Hide()
            local paint=regions.paint
            regions.bar:SetStatusBarColor(paint.r,paint.g,paint.b,paint.fillAlpha)
        end
        counts.fallbacks = counts.fallbacks + 1
        result.sourceSupported, result.reason = false, "native-motion-unavailable"
        Fault("motion initialization", err)
    end
    -- The warm glow near the end: the game decides when (its refresh window) and shows the frame.
    local E = R.AuraweaveEffects
    local layers = regions and (E and E.Layers and E.Layers(regions) or regions.fx)
    local warm = layers and layers.warm
    if warm and (not s.painted or layers.style.ending) and Methods(button, "AddPandemicRegion") then
        local bound, why = pcall(button.AddPandemicRegion, button, warm)
        if not bound then Fault("ending glow", why) end
    end
    return result
end

local function Formatter(mode)
    assert(C_StringUtil and Methods(C_StringUtil, "CreateSecondsFormatter"), "Native seconds formatter unavailable")
    local interval = Enum and Enum.SecondsFormatterInterval
    local abbreviation = Enum and Enum.SecondsFormatterAbbreviation
    local rounding = Enum and Enum.SecondsFormatterRounding
    assert(interval and interval.Seconds ~= nil and interval.Days ~= nil
        and abbreviation and abbreviation.OneLetter ~= nil and rounding and rounding.Truncate ~= nil,
        "Native seconds formatter constants unavailable")
    local formatter = C_StringUtil.CreateSecondsFormatter()
    counts.formattersCreated = counts.formattersCreated + 1
    assert(Methods(formatter, "SetDefaultAbbreviation", "SetDesiredUnitCount", "SetMinInterval", "SetMaxInterval",
        "SetRounding", "SetCanRoundUpIntervals", "SetCanRoundUpLastUnit", "SetMillisecondsThreshold"),
        "Native seconds formatter configuration unavailable")
    formatter:SetDefaultAbbreviation(abbreviation.OneLetter)
    formatter:SetDesiredUnitCount(mode == "twoUnits" and 2 or 1)
    formatter:SetMinInterval(interval.Seconds)
    formatter:SetMaxInterval(mode == "seconds" and interval.Seconds or interval.Days)
    formatter:SetRounding(rounding.Truncate)
    formatter:SetCanRoundUpIntervals(mode ~= "seconds")
    formatter:SetCanRoundUpLastUnit(true)
    formatter:SetMillisecondsThreshold(mode == "decimal" and 10 or 0)
    -- Leave native locale whitespace/case defaults intact.
    return formatter
end

local function Color(argb, fallback)
    if type(argb) ~= "string" or #argb ~= 8 or not argb:match("^%x+$") then argb = fallback end
    -- Saved colors use TwichUI's ARGB convention; native ColorMixin uses RGBA.
    return CreateColor(tonumber(argb:sub(3, 4), 16) / 255, tonumber(argb:sub(5, 6), 16) / 255,
        tonumber(argb:sub(7, 8), 16) / 255, tonumber(argb:sub(1, 2), 16) / 255)
end
local function WarningCurve(s, seconds)
    assert(C_CurveUtil and Methods(C_CurveUtil, "CreateColorCurve") and type(CreateColor) == "function",
        "Native duration color curve unavailable")
    local property = Enum and Enum.DurationTextBindingProperty
    local curveType = Enum and Enum.LuaCurveType
    assert(property and property.RemainingDuration ~= nil and curveType and curveType.Linear ~= nil,
        "Native duration color constants unavailable")
    local curve = C_CurveUtil.CreateColorCurve()
    counts.colorCurvesCreated = counts.colorCurvesCreated + 1
    assert(Methods(curve, "SetType", "AddPoint"), "Native color curve configuration unavailable")
    local base = Color(s.durationStyle == true and s.durationFontColor or s.fontColor, "FFF5F0E0")
    local warning = Color(s.lowTimeColor, "FFE8C88F")
    curve:SetType(curveType.Linear)
    -- Native remaining-duration sampling warms progressively below the configured
    -- threshold; above it, endpoint color stays at the configured duration color.
    curve:AddPoint(0, warning)
    curve:AddPoint(seconds, base)
    return { curve = curve, property = property.RemainingDuration }
end

-- Returned options contain temporary native config objects for SetDurationText;
-- only the second return is a plain capability summary. Caller discards options.
function M.DurationOptions(immutableStyle)
    local s = immutableStyle or {}
    local requested = s.durationFormat
    if requested ~= "twoUnits" and requested ~= "seconds" and requested ~= "decimal" then requested = "native" end
    local seconds = Number(s.warningSeconds, 3, 0, 10)
    local options = {}
    local result = { requestedFormat = requested, format = "native", formatterCreated = false,
        lowTimeColor = false, warningSeconds = seconds, clientQualified = false,
        formatterReason = "native-default", warningReason = "disabled" }
    if requested ~= "native" then
        local ok, formatter = pcall(Formatter, requested)
        if ok then
            options.textFormatter, result.format = formatter, requested
            result.formatterCreated, result.formatterReason = true, "native-seconds-formatter"
        else
            counts.fallbacks = counts.fallbacks + 1
            result.formatterReason = "native-formatter-unavailable"
            Fault("duration formatter", formatter)
        end
    end
    if s.lowTimeColorEnabled ~= false and seconds > 0 then
        local ok, color = pcall(WarningCurve, s, seconds)
        if ok then
            options.textColor = color
            result.lowTimeColor, result.warningReason = true, "native-remaining-duration-color"
        else
            counts.fallbacks = counts.fallbacks + 1
            result.warningReason = "native-color-curve-unavailable"
            Fault("duration color", color)
        end
    end
    return options, result
end

-- Scalar cumulative preparation counts only; readers build nothing and never
-- visit native objects. The existing outer configure scope covers this setup.
if R.Perf and type(R.Perf.Gauge) == "function" then
    R.Perf.Gauge("auraweave.motionGroupsPrepared", {
        label = "Auraweave cumulative prepared group allocations", unit = "count", kind = "pool",
        read = function() return counts.groupsCreated end,
    })
    R.Perf.Gauge("auraweave.motionAnimationsPrepared", {
        label = "Auraweave cumulative prepared animation allocations", unit = "count", kind = "pool",
        read = function() return counts.animationsCreated end,
    })
    R.Perf.Gauge("auraweave.motionFallbacks", {
        label = "Auraweave cumulative optional visual fallbacks", unit = "count", kind = "state",
        read = function() return counts.fallbacks end,
    })
end
