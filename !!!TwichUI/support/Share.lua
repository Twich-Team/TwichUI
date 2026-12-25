-- TwichUI Support Center: sending and receiving reports over TwichUI's sharing engine (setup/Share.lua):
-- the same prefix, routes, names, encoding and chunking. Two message types of its own:
--   you    -> them : errreport  one bounded report
--   them   -> you  : errack     stored (ok) or why not
-- A report is only ever sent by a click, and is "delivered" only once errack arrives.

local R = TwichUI
local S, SH = R.Support, R.Share
local P = S.Report

local ACK_TIMEOUT = 60
local MAX_INBOX, PER_SENDER, SENDER_WINDOW = 100, 10, 600

SH.REPORT_TYPES.errreport, SH.REPORT_TYPES.errack = true, true

-- The delivery in progress or last finished: { fp, to, id, stage = "sending"|"waiting"|"delivered"|"failed", reason, fraction }
S.outgoing = nil
S.reportListeners, S.rate = {}, {}
function S.OnReport(fn) S.reportListeners[#S.reportListeners + 1] = fn end

-- The sharing engine, or the stand-in a Developer Lab run uses (S.Sandbox).
local function Engine() return S.transport or SH end
local function After(seconds, fn)
    local t = S.transport
    if t then t.After(seconds, fn) else C_Timer.After(seconds, fn) end
end

local STAGE_TEXT = { sending = "Sending", waiting = "Waiting for confirmation", delivered = "Report delivered", failed = "Not delivered" }
function S.DeliveryText(d)
    if not d then return "Not sent" end
    local text = STAGE_TEXT[d.stage] or "Not sent"
    local SH = Engine()
    if d.to then
        if d.stage == "delivered" then text = text .. " to " .. SH.Short(d.to)
        elseif d.stage == "failed" then text = "Not delivered to " .. SH.Short(d.to)
        else text = text .. " (" .. SH.Short(d.to) .. ")" end
    end
    return text
end

function S.Recipient() return S.Get("recipient") end

-- Returns true, or false and why.
function S.SetRecipient(name)
    local SH = Engine()
    if name == nil or name:match("^%s*$") then S.Set("recipient", nil) return true end
    local full = SH.FullName(name)
    if not full then return false, "Type a character name." end
    if full:find("#", 1, true) then return false, "That looks like a Battle.net name. Type the character's name instead." end
    if #full > 60 or full:find("[%c|]") then return false, "That isn't a character name." end
    if SH.Realmless() and not full:find(" ", 1, true) then
        return false, "Forever needs the full name, first and last."
    end
    S.Set("recipient", full)
    return true
end

-- A delivery is kept with its incident, so a later session knows what was sent.
local function Keep(o)
    local inc = S.Find(o.fp)
    if inc then inc.delivery = { to = o.to, id = o.id, stage = o.stage, reason = o.reason, when = S.Now() } end
    S.Changed("delivery", inc)
end

local function Fail(o, reason)
    if o.stage == "delivered" then return end
    o.stage, o.reason = "failed", reason
    Keep(o)
end

-- name: who to send to (default the configured recipient). Returns true, or false and why.
function S.Send(fp, name, note)
    local SH = Engine()
    local inc = S.Find(fp)
    if not inc then return false, "That report is no longer kept." end
    local target = SH.FullName(name or S.Recipient())
    if not target then return false, "Choose who to send it to first." end
    if SH.SameName(target, SH.SelfName()) and not SH.reportSelfTest then return false, "That's you." end
    if SH.Blocked() then return false, "The game is blocking addon messages here. It's kept; send it after this encounter." end
    local cur = S.outgoing
    if cur and (cur.stage == "sending" or cur.stage == "waiting") then
        return false, "Still sending the last report."
    end
    local route, why = SH.Route(target)
    if not route then return false, why end
    local report = P.Build(inc, note)
    local o = { fp = fp, to = target, id = report.id, stage = "sending", fraction = 0 }
    S.outgoing = o
    Keep(o)
    local ok, err = pcall(SH.SendControl, target, { t = "errreport", p = SH.PROTOCOL, id = report.id, report = report }, "NORMAL", route,
        function() Fail(o, "The game wouldn't send it. Check they're online, then try again.") end,
        function(fraction)
            if S.outgoing ~= o or o.stage ~= "sending" then return end
            o.fraction = fraction
            if fraction >= 1 then o.stage = "waiting"; Keep(o) else S.Changed("progress") end
        end)
    if not ok then
        Fail(o, "It couldn't be packaged.")
        R.Fault("sending an error report", err)
        return false, o.reason
    end
    After(ACK_TIMEOUT, function()
        if o.stage == "sending" or o.stage == "waiting" then
            Fail(o, ("No confirmation from %s. They may be offline or on a TwichUI without the Support Center. The report is kept; try again."):format(SH.Short(o.to)))
        end
    end)
    return true
end

function S.Cancel()
    local o = S.outgoing
    if o and (o.stage == "sending" or o.stage == "waiting") then Fail(o, "Cancelled. They may still receive it.") end
end

-- The game said nobody of that name is playing (setup/Share.lua's filter).
function S.PlayerNotFound(who)
    local SH = Engine()
    local o = S.outgoing
    if o and (o.stage == "sending" or o.stage == "waiting") and SH.SameName(o.to, who) then
        Fail(o, ("Couldn't find %s. Check the name and that they're online."):format(SH.Short(o.to)))
        return true
    end
    return false
end

local REFUSED = {
    off = "They aren't taking error reports.",
    version = "Their TwichUI reads a different report version. One of you needs to update.",
    malformed = "Their TwichUI couldn't read it.",
    busy = "They've had too many reports from you just now. Try again later.",
}

SH.handlers.errack = function(sender, msg)
    local SH = Engine()
    local o = S.outgoing
    -- a late confirmation still counts: it says the report is there
    if o and o.id == msg.id and SH.SameName(o.to, sender) then
        if msg.ok == true then
            o.stage, o.reason, o.fraction = "delivered", nil, 1
            Keep(o)
        else
            Fail(o, REFUSED[msg.code] or "They couldn't take it.")
        end
    elseif msg.ok == true and type(msg.id) == "string" then
        -- the answer to an earlier send, after another one was started
        for _, inc in ipairs(S.Incidents()) do
            local d = inc.delivery
            if d and d.id == msg.id and d.stage ~= "delivered" and SH.SameName(d.to, sender) then
                d.stage, d.reason, d.when = "delivered", nil, S.Now()
                S.Changed("delivery", inc)
            end
        end
    end
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
local function TooMany(sender)
    local now = S.Now()
    local r = S.rate[sender]
    if not r or now - r.at > SENDER_WINDOW then r = { at = now, n = 0 }; S.rate[sender] = r end
    r.n = r.n + 1
    return r.n > PER_SENDER
end

function S.Inbox()
    local store = S.Store()
    return store and store.inbox or {}
end

function S.InboxUnread()
    local n = 0
    for _, e in ipairs(S.Inbox()) do
        if not e.read and not e.archived then n = n + 1 end
    end
    return n
end

local function Trim(inbox)
    while #inbox > MAX_INBOX do
        local drop = 1
        for i = 1, #inbox do
            if inbox[i].archived then drop = i break end
        end
        table.remove(inbox, drop)
    end
end

SH.handlers.errreport = function(sender, msg, dist)
    local route = dist == "WHISPER" and { "WHISPER", sender } or { dist }
    local function Answer(ok, code)
        Engine().SendControl(sender, { t = "errack", id = msg.id, ok = ok, code = code }, "ALERT", route)
    end
    if type(msg.id) ~= "string" or #msg.id > 40 then return end
    local store = S.Store()
    if not store or not S.Get("receive") or store.blocked[sender] then return Answer(false, "off") end
    local report, why = P.Clean(msg.report)
    if not report then return Answer(false, why) end
    if report.id ~= msg.id then return Answer(false, "malformed") end
    local inbox = store.inbox
    for _, e in ipairs(inbox) do
        if e.from == sender and e.report.id == report.id then
            -- the same report again (a retry, or it happened more since): one entry, the newer counts
            local more = (report.count or 1) > (e.report.count or 1)
            e.report, e.received = report, S.Now()
            if more then e.read, e.submissions = false, (e.submissions or 1) + 1 end
            S.Changed("inbox")
            return Answer(true)
        end
    end
    if TooMany(sender) then return Answer(false, "busy") end
    local entry = { from = sender, received = S.Now(), report = report, submissions = 1 }
    inbox[#inbox + 1] = entry
    Trim(inbox)
    Answer(true)
    S.Changed("inbox")
    for _, fn in ipairs(S.reportListeners) do pcall(fn, entry) end
end

function S.RemoveReport(entry)
    local inbox = S.Inbox()
    for i = #inbox, 1, -1 do
        if inbox[i] == entry then table.remove(inbox, i) end
    end
    S.Changed("inbox")
end

-- Matching reports across friends. Each keeps its own report; the group only counts them.
function S.InboxGroups(filter)
    local groups, byFp = {}, {}
    for _, e in ipairs(S.Inbox()) do
        if not filter or filter(e) then
            local g = byFp[e.report.fp]
            if not g then
                g = { fp = e.report.fp, entries = {}, reporters = {}, reporterCount = 0, occurrences = 0, submissions = 0, last = 0, unread = 0 }
                byFp[g.fp] = g
                groups[#groups + 1] = g
            end
            g.entries[#g.entries + 1] = e
            if not g.reporters[e.from] then g.reporters[e.from] = true; g.reporterCount = g.reporterCount + 1 end
            g.occurrences = g.occurrences + (e.report.count or 1)
            g.submissions = g.submissions + (e.submissions or 1)
            if (e.received or 0) >= g.last then g.last, g.latest = e.received or 0, e end
            if not e.read then g.unread = g.unread + 1 end
        end
    end
    table.sort(groups, function(a, b) return a.last > b.last end)
    return groups
end
