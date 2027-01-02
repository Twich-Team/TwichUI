-- Wayfarer timings shared with the guild over TwichUI's own hidden addon channel. Nothing appears in chat.
--   "1 S <route> <anchor> <age>"  one sighting: the loop's anchor in server time, and how many seconds old it is
--   "1 Q"                          someone has just started; answer with what you know
-- Only sightings younger than two hours travel, and their age travels with them, so passing one on never makes it
-- newer. A report is checked field by field, never outranks the player's own recent ride, and never counts as
-- evidence of a server restart.
local R = TwichUI
local W = R.Wayfarer
local G = {}
W.Guild = G

G.PREFIX, G.MAX_AGE = "TwichUIWay", 2 * 3600
local ASK_GAP, ROUTE_GAP, BURST, REFILL = 600, 30, 20, 1
local AceComm, link, enabled, asked, answer
local sent, buckets, heard = {}, {}, {}

local function Plain(v)
    if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return nil end
    return v
end

local function Ready()
    return enabled and AceComm and IsInGuild and Plain(IsInGuild()) and not (R.Share and R.Share.Blocked())
end

local function Route(id)
    for _, route in ipairs(W.routes) do if route.id == id then return route end end
end

local function Send(text)
    if Ready() then link:SendCommMessage(G.PREFIX, text, "GUILD", nil, "BULK") end
end

-- A stored sighting, if it is still worth telling anyone.
function G.Share(route)
    local row = W.Saved(route)
    if not row or row.source == "provider" or row.source == "voyager" then return end
    local now = W.Now()
    local age = now - row.seen
    if age < 0 or age > G.MAX_AGE or sent[route.id] and now - sent[route.id] < ROUTE_GAP then return end
    if not Ready() then return end
    sent[route.id] = now
    Send(("1 S %s %.1f %d"):format(route.id, row.anchor, math.floor(age + .5)))
end

local function Allowed(sender, now)
    local bucket = buckets[sender]
    if not bucket then bucket = { tokens = BURST, at = now }; buckets[sender] = bucket end
    bucket.tokens = math.min(BURST, bucket.tokens + (now - bucket.at) * REFILL)
    bucket.at = now
    if bucket.tokens < 1 then return false end
    bucket.tokens = bucket.tokens - 1
    return true
end

-- Several guildmates hear the same question: each waits a random moment and skips what another has just told.
local function Answer()
    if answer then return end
    answer = true
    local from = W.Now()
    C_Timer.After(2 + math.random() * 8, function()
        answer = nil
        for _, route in ipairs(W.routes) do
            if not heard[route.id] or heard[route.id] < from then G.Share(route) end
        end
    end)
end

function G.Receive(prefix, text, dist, sender)
    text, dist, sender = Plain(text), Plain(dist), Plain(sender)
    if not enabled or prefix ~= G.PREFIX or dist ~= "GUILD" or type(text) ~= "string" or #text > 120
        or type(sender) ~= "string" then return end
    local me = UnitName and Plain(UnitName("player"))
    if me and R.Share and R.Share.SameName(sender, me) then return end
    local now = W.Now()
    if not Allowed(sender, now) then return end
    if text == "1 Q" then return Answer() end
    local id, anchor, age = text:match("^1 S ([%l%-]+) (%d+%.?%d*) (%d+)$")
    local route = id and Route(id)
    anchor, age = tonumber(anchor), tonumber(age)
    if not route or not anchor or not age or age > G.MAX_AGE then return end
    -- a real anchor lies near the sighting it came from
    if anchor > now + route.period or anchor < now - age - 2 * route.period then return end
    heard[id] = now
    W.Heard(route, anchor, now - age, now)
end

-- The service calls this while a centerpiece is showing transport and guild timings are wanted.
function G.Enable(on)
    enabled = on and true or false
    if not enabled then return end
    if not AceComm then
        AceComm = LibStub and LibStub("AceComm-3.0", true)
        if not AceComm then return end
        link = {}
        AceComm:Embed(link)
        link:RegisterComm(G.PREFIX, function(...) G.Receive(...) end)
    end
    local now = W.Now()
    if (not asked or now - asked >= ASK_GAP) and Ready() then asked = now; Send("1 Q") end
end

function G.Reset() asked, answer = nil, nil; wipe(sent); wipe(buckets); wipe(heard) end
