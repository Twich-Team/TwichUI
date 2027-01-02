-- Optional timings from Voyager: Forever's public, read-only API, if the player runs it. Nothing of that add-on is
-- bundled and TwichUI works without it. Every value is checked here, and the service still ranks it below a
-- sighting of our own.
local R = TwichUI
local W = R.Wayfarer
local P = {}
W.Provider = P

-- our route id = their service id; their sides "a" and "b" are our stops 1 and 2
local SERVICES = {
    ["orgrimmar-undercity"] = "zeppelin-orgrimmar-undercity", ["orgrimmar-gromgol"] = "zeppelin-orgrimmar-gromgol",
    ["undercity-gromgol"] = "zeppelin-undercity-gromgol", ["ratchet-bootybay"] = "boat-bootybay-ratchet",
    ["menethil-theramore"] = "boat-menethil-theramore", ["stormwind-auberdine"] = "boat-stormwind-auberdine",
    ["ruttheran-auberdine"] = "boat-auberdine-ruttheran", ["zephras-mulgore"] = "airship-zephras-mulgore",
    ["zephras-dalaran"] = "airship-zephras-dalaran", ["powderfuse-steamwheedle"] = "boat-tanaris-powderfuse",
}
local REVERSED = { ["ratchet-bootybay"] = true, ["ruttheran-auberdine"] = true, ["powderfuse-steamwheedle"] = true }

local function Number(v, limit)
    if issecretvalue and issecretvalue(v) then return nil end
    return type(v) == "number" and v >= 0 and v <= limit and v or nil
end

-- An anchor for this stop of this route, in our own shape, or nil.
function P.Observation(route, index, now)
    local api, service = _G.VoyagerForeverAPI, SERVICES[route.id]
    if type(api) ~= "table" or not service or #route.stops ~= 2 then return end
    local side = (index == 1) ~= (REVERSED[route.id] == true) and "a" or "b"
    local ok, arrive, depart, timed, _, _, age = pcall(api.GetNextArrival, api, service, side)
    if not ok or (issecretvalue and issecretvalue(timed)) or timed ~= true then return end
    arrive, depart, age = Number(arrive, route.period), Number(depart, route.period), Number(age, 86400) or 0
    if not arrive or not depart then return end
    -- docked (arrive 0): the departure fixes the loop; otherwise the arrival does
    local stop = route.stops[index]
    local anchor = arrive == 0 and now + depart - stop.depart or now + arrive - stop.arrive
    return { anchor = anchor, seen = now - age, source = "provider" }
end
