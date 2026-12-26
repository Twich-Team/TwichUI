-- Timeflow's time scale and class themes. Pure: no frames, no game state. A theme is tokens over one shared
-- renderer and one set of white artwork (media\timeflow, tools/make_timeflow_art.py).
local R = TwichUI
local S = {}
R.TimeflowStyle = S

---------------------------------------------------------------------------
-- Time scale: seconds remaining -> 0..1 of the future part of the rail
---------------------------------------------------------------------------
function S.Points(mode, horizon)
    horizon = tonumber(horizon) or 120
    if mode == "linear" or horizon <= 15 then return { { 0, 0 }, { horizon, 1 } } end
    if horizon <= 60 then return { { 0, 0 }, { 15, 0.6 }, { horizon, 1 } } end
    return { { 0, 0 }, { 15, 0.5 }, { 60, 0.8 }, { horizon, 1 } }
end

-- the same piecewise line the client's curve draws, for plain numbers (ticks and previews only)
function S.Fraction(points, seconds)
    if seconds <= points[1][1] then return points[1][2] end
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        if seconds <= b[1] then return a[2] + (b[2] - a[2]) * (seconds - a[1]) / (b[1] - a[1]) end
    end
    return points[#points][2]
end

local function Label(seconds)
    if seconds >= 60 and seconds % 60 == 0 then
        if seconds >= 300 then return (seconds / 60) .. "m" end
    end
    return seconds .. "s"
end

-- { seconds, label, at } for the marks that fit: none closer than minGap (a fraction) to the one before
-- hidden: { [seconds] = true, finish = true } marks the player has switched off
function S.Ticks(mode, horizon, minGap, hidden)
    horizon = tonumber(horizon) or 120
    local points, out, last = S.Points(mode, horizon), {}, 0
    for _, seconds in ipairs({ 5, 10, 15, 30, 60, 120, 180, 300 }) do
        if seconds < horizon and not (hidden and hidden[seconds]) then
            local at = S.Fraction(points, seconds)
            if at - last >= (minGap or 0.08) and 1 - at >= (minGap or 0.08) then
                out[#out + 1] = { seconds = seconds, label = Label(seconds), at = at }
                last = at
            end
        end
    end
    if not (hidden and hidden.finish) then out[#out + 1] = { seconds = horizon, label = Label(horizon) .. "+", at = 1 } end
    return out
end

---------------------------------------------------------------------------
-- Themes. r, g, b in 0..1: rail (the thread), now (the beacon), glow (bursts), mote (particles)
---------------------------------------------------------------------------
local function T(name, rail, now, glow, mote, particle, drift)
    return { name = name, rail = rail, now = now, glow = glow, mote = mote, particle = particle, drift = drift }
end
S.THEMES = {
    neutral = T("Quiet Forged", { .80, .62, .34 }, { 1, .90, .66 }, { 1, .80, .46 }, { .95, .82, .55 }, "mote", 0),
    chronomancy = T("Chronomancy", { .86, .66, .39 }, { 1, .91, .70 }, { 1, .78, .43 }, { .96, .83, .54 }, "mote", 0),
    priest = T("Priest", { .94, .88, .70 }, { 1, .97, .86 }, { 1, .92, .64 }, { 1, .96, .82 }, "mote", 10),
    druid = T("Druid", { .56, .66, .30 }, { .84, 1, .58 }, { .46, .86, .44 }, { .60, .86, .34 }, "leaf", -12),
    mage = T("Mage", { .52, .50, .92 }, { .82, .88, 1 }, { .52, .60, 1 }, { .72, .60, 1 }, "mote", 6),
    warrior = T("Warrior", { .72, .48, .34 }, { 1, .78, .52 }, { 1, .48, .22 }, { 1, .56, .26 }, "mote", 14),
    rogue = T("Rogue", { .52, .52, .56 }, { .92, .90, .74 }, { .56, .54, .66 }, { .46, .44, .56 }, "mote", -4),
    warlock = T("Warlock", { .58, .34, .64 }, { .84, .72, 1 }, { .48, .86, .32 }, { .56, .92, .34 }, "mote", 8),
    paladin = T("Paladin", { .98, .76, .42 }, { 1, .93, .72 }, { 1, .82, .40 }, { 1, .86, .52 }, "mote", 8),
    hunter = T("Hunter", { .54, .62, .38 }, { .90, .96, .70 }, { .66, .80, .40 }, { .70, .80, .44 }, "leaf", -6),
    shaman = T("Shaman", { .34, .60, .82 }, { .80, .96, 1 }, { .30, .74, .96 }, { .50, .88, 1 }, "mote", 10),
}
S.THEMES.painted = S.THEMES.chronomancy
S.LANE_COLORS = { core = { .95, .76, .40 }, defensive = { .42, .66, .98 }, utility = { .62, .86, .46 } }

-- setting "auto" follows the class, unless class artwork is off
function S.Theme(setting, class, classArt)
    if setting == "auto" then setting = classArt and class and class:lower() or "neutral" end
    return S.THEMES[setting] or S.THEMES.neutral, S.THEMES[setting] and setting or "neutral"
end
