-- A unit's health and primary power as the client reports them, for on-screen unit frames. No frames or events here.
--
-- WoW: Forever restricts these values: they may be handed to a status bar or to a font string's formatter, and nothing
-- else. So nothing here compares, adds, converts or keeps a restricted value, and a state only says whether a reading
-- exists and whether it is restricted. Percentages of restricted values are the client's own, through a curve.
--
--   U.Health(unit, state) -> state          state: value, max, ok, restricted
--   U.Power(unit, state)  -> state          also powerType and token
--   U.Critical(unit)      -> alpha, restricted   how lit the low health warning is, or nil
--   U.NewCalculator(), U.Prediction(unit, calculator, state) -> state   incoming heal and shield
--   U.Write(fontString, state, format, abbreviate)   the numbers, in the player's format where the client allows it
local R = TwichUI
local V = R.PersonalVitals
local U = {}
V.Unit = U

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end

-- Whether two readings can be shown, and whether either is restricted. type() is safe on a restricted value.
local function Judge(state, value, maximum)
    local restricted = Secret(value) or Secret(maximum)
    local ok = type(value) == "number" and type(maximum) == "number"
    if ok and not Secret(maximum) then ok = maximum > 0 end
    state.ok, state.restricted = ok, restricted
    if ok then state.value, state.max = value, maximum else state.value, state.max = nil, nil end
    return state
end

function U.Health(unit, state)
    state.unit, state.kind = unit, "health"
    return Judge(state, UnitHealth(unit), UnitHealthMax(unit))
end

-- The power the client reports for the unit now, whatever its class is: a shapeshift changes it.
function U.PowerKind(unit)
    local powerType, token = UnitPowerType(unit)
    if Secret(powerType) or type(powerType) ~= "number" then powerType = nil end
    if Secret(token) or type(token) ~= "string" then token = nil end
    return powerType, token
end

function U.Power(unit, state)
    state.unit, state.kind = unit, "power"
    local powerType, token = U.PowerKind(unit)
    state.powerType, state.token = powerType, token
    if not powerType then state.ok, state.restricted, state.value, state.max = false, false, nil, nil; return state end
    return Judge(state, UnitPower(unit, powerType), UnitPowerMax(unit, powerType))
end

-- The pending heal and shield come from the client's calculator, which does the clamping: a heal to the missing
-- health, a shield to maximum health so one on a full bar still shows. One calculator is made once per frame that
-- wants them and reused. nil where the client has none.
function U.NewCalculator()
    if not (CreateUnitHealPredictionCalculator and UnitGetDetailedHealPrediction) then return nil end
    local ok, made = pcall(function()
        local calc = CreateUnitHealPredictionCalculator()
        calc:SetDamageAbsorbClampMode(Enum.UnitDamageAbsorbClampMode.MaximumHealth)
        calc:SetIncomingHealClampMode(Enum.UnitIncomingHealClampMode.MissingHealth)
        calc:SetIncomingHealOverflowPercent(1)
        return calc
    end)
    return ok and made or nil
end

local function Read(unit, calc, state)
    UnitGetDetailedHealPrediction(unit, "player", calc)
    state.max = calc:GetMaximumHealth()
    state.incoming = calc:GetIncomingHeals()
    state.absorb = calc:GetDamageAbsorbs()
    state.total = calc:GetTotalDamageAbsorbs()
end

-- state: max, incoming, absorb, total, ok, restricted. Every amount may be restricted.
function U.Prediction(unit, calc, state)
    state.max, state.incoming, state.absorb, state.total = nil, nil, nil, nil
    local ok = calc ~= nil and pcall(Read, unit, calc, state)
    ok = ok and type(state.max) == "number" and type(state.incoming) == "number" and type(state.absorb) == "number"
    state.ok = ok == true
    state.restricted = ok and (Secret(state.incoming) or Secret(state.absorb)) or false
    return state
end

-- 0 to 100 from the client's own fraction, keeping the design's rule that only empty reads 0% and only full reads 100%.
local POINTS = { { 0, 0 }, { .000001, 1 }, { .01, 1 }, { .99, 99 }, { .999999, 99 }, { 1, 100 } }
local curve
local function Curve()
    if curve == nil then
        curve = false
        if C_CurveUtil and C_CurveUtil.CreateCurve then
            local ok, made = pcall(function()
                local c = C_CurveUtil.CreateCurve()
                for _, point in ipairs(POINTS) do c:AddPoint(point[1], point[2]) end
                return c
            end)
            if ok and made then curve = made end
        end
    end
    return curve or nil
end

-- Last Stand: fully lit at a fifth of health and below, gone above a quarter. The client evaluates the curve
-- against the health it may not show us and hands back only the light level, which goes straight to a texture.
local STAND = { { 0, 1 }, { .2, 1 }, { .25, 0 }, { 1, 0 } }
local stand
function U.Critical(unit)
    if stand == nil then
        stand = false
        if C_CurveUtil and C_CurveUtil.CreateCurve then
            local ok, made = pcall(function()
                local c = C_CurveUtil.CreateCurve()
                for _, point in ipairs(STAND) do c:AddPoint(point[1], point[2]) end
                return c
            end)
            if ok and made then stand = made end
        end
    end
    if not stand or not UnitHealthPercent then return nil end
    local ok, alpha = pcall(UnitHealthPercent, unit, false, stand)
    if ok and type(alpha) == "number" then return alpha, Secret(alpha) end
    return nil
end

-- The percentage of a restricted reading: itself restricted, so only for a formatter. nil where the client has none.
local function Percent(state)
    local c = Curve()
    if not c then return nil end
    local ok, percent
    if state.kind == "health" then
        if not UnitHealthPercent then return nil end
        ok, percent = pcall(UnitHealthPercent, state.unit, false, c)
    else
        if not UnitPowerPercent then return nil end
        ok, percent = pcall(UnitPowerPercent, state.unit, state.powerType, false, c)
    end
    if ok and type(percent) == "number" then return percent end
end

local function Restricted(text, state, format, abbreviate)
    local value, maximum = state.value, state.max
    local word = "%d"
    -- shortened by the client's own formatter: a restricted amount can't be shortened here
    if abbreviate and AbbreviateNumbers then value, maximum, word = AbbreviateNumbers(value), AbbreviateNumbers(maximum), "%s" end
    if format == "percent" or format == "both" then
        local percent = Percent(state)
        if percent == nil then text:SetFormattedText(word, value)   -- no percentage: the amount, which is still true
        elseif format == "percent" then text:SetFormattedText("%.0f%%", percent)
        else text:SetFormattedText(word .. "  %.0f%%", value, percent) end
    elseif format == "current" then text:SetFormattedText(word, value)
    else text:SetFormattedText(word .. " / " .. word, value, maximum) end
end

-- Returns false when the client refused the words; the readout is then left blank, never wrong.
function U.Write(text, state, format, abbreviate)
    if format == "none" or not state.ok then text:SetText("") return true end
    if not state.restricted then text:SetText(V.Format(state.value, state.max, format, abbreviate)) return true end
    if pcall(Restricted, text, state, format, abbreviate) then return true end
    text:SetText("")
    return false
end
