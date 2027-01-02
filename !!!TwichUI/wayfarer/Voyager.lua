-- Receive-only: picks up the ride timings that Voyager: Forever users send to guild, group and nearby players, so they help before
-- anyone running TwichUI has ridden a route. TwichUI never sends on that channel, so nothing changes for them.
-- This reader is our own; it holds only what is needed to understand a message (their route number, where their
-- loop starts at one dock, their lap time). A new Voyager version may change the format, and then nothing is heard.
local R = TwichUI
local W = R.Wayfarer
local V = {}
W.Voyager = V

V.PREFIX, V.MAX_AGE = "VYF1", 2 * 3600
-- YELL reaches strangers standing nearby, so it only fills a gap (W.Heard)
local CHANNELS = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true, YELL = true }
-- their number = { our route, seconds into their loop when it arrives at our first stop, their lap }
-- Left out: routes whose lap times the two sources disagree on by more than a second, and the tram.
local ROUTES = {
    ["241"] = { "ratchet-bootybay", 66.861, 350.818 }, ["285"] = { "orgrimmar-gromgol", 203.559, 303.463 },
    ["292"] = { "menethil-theramore", 54.297, 329.313 }, ["293"] = { "ruttheran-auberdine", 41.862, 316.251 },
    ["302"] = { "orgrimmar-undercity", 49.775, 356.284 }, ["303"] = { "feathermoon-feralas", 287.026, 317.038 },
    ["11167"] = { "menethil-southshore-auberdine", 43.530, 486.155 },
    ["11391"] = { "powderfuse-steamwheedle", 174.415, 271.091 }, ["11616"] = { "stormwind-auberdine", 162.080, 247.081 },
}
local ESCAPES = { "\000", "\n", "\r", "|", "\255" }
local watching

local function Plain(v)
    if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return nil end
    return v
end

-- "~R" and the text as it is, or "~Z" and the text compressed, with the bytes a message cannot carry escaped.
local function Text(wire)
    local tag, body = wire:sub(1, 2), wire:sub(3)
    if tag == "~R" then return body end
    local method = Enum and Enum.CompressionMethod and (Enum.CompressionMethod.Zlib or Enum.CompressionMethod.Deflate)
    if tag ~= "~Z" or not method or not (C_EncodingUtil and C_EncodingUtil.DecompressString) then return end
    body = body:gsub("\255(.)", function(c) return ESCAPES[c:byte()] or c end)
    local ok, text = pcall(C_EncodingUtil.DecompressString, body, method)
    if ok and type(text) == "string" and #text <= 4000 then return text end
end

function V.Receive(prefix, wire, channel, sender)
    prefix, wire, channel, sender = Plain(prefix), Plain(wire), Plain(channel), Plain(sender)
    if not watching or prefix ~= V.PREFIX or not CHANNELS[channel] or type(wire) ~= "string" or #wire > 255
        or type(sender) ~= "string" then return end
    local text = Text(wire)
    if not text or text:sub(1, 2) ~= "S|" then return end
    local data = text:match("|d=([^|]+)")
    if not data then return end
    local now = W.Now()
    for code, start, age, rider in data:gmatch("(%w+):(%d+):(%d+):(%x+)") do
        local known = ROUTES[code]
        start, age = tonumber(start), tonumber(age)
        -- their loop start is usually server time modulo their lap (a small number), sometimes a full server time
        if known and age <= V.MAX_AGE and start <= now + known[3] then
            for _, route in ipairs(W.routes) do
                if route.id == known[1] then
                    -- the arrival nearest the sighting, so a difference in lap times has no laps to add up over
                    local seen, lap = now - age, known[3]
                    local arrival = start + known[2]
                    arrival = arrival + math.floor((seen - arrival) / lap + .5) * lap
                    local anchor = arrival - route.stops[1].arrive
                    W.Heard(route, anchor, seen, now, "voyager", channel == "YELL")
                    if W.Guild then W.Guild.Vote(route, anchor, seen, sender, rider) end
                end
            end
        end
    end
end

local function OnMessage(...) V.Receive(...) end

function V.Enable(on)
    on = on and true or false
    if on == (watching or false) then return end
    watching = on
    if on and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, V.PREFIX)
    end
    pcall(on and R.On or R.Off, R, "CHAT_MSG_ADDON", OnMessage)
end
