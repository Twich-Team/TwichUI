-- TwichUI Developer Lab: the Support Center. The real capture, grouping, report checks and transfer rules (support/)
-- on made-up errors, in a private copy of the service: the real journal and notice are untouched, and the stand-in
-- transport reaches nobody, so nothing here can be sent or shown as delivered to a real player.
local R = TwichUI
local DL = R.DevLab

local ME, FRIEND = "Lab Tester", "Lab Friend"
local function Path(file) return "Interface/AddOns/" .. file end
for _, kind in ipairs({ "error", "send", "deliver", "timeout", "incoming", "dismiss", "ignore", "clear", "others" }) do DL.World.KINDS[kind] = true end

local function New(run)
    local S = assert(R.Support, "the Support Center is not loaded")
    local queue, timers, offline = {}, {}, false
    local notices, pending = 0, {}
    local box
    local transport = {
        PROTOCOL = 2,
        FullName = function(n) if type(n) == "string" and n ~= "" then return n end end,
        SameName = function(a, b) return a ~= nil and a == b end,
        SelfName = function() return ME end,
        Short = function(n) return tostring(n) end,
        Realmless = function() return false end,
        Blocked = function() return false end,
        Route = function(to) return { "WHISPER", to } end,
        After = function(_, fn) timers[#timers + 1] = fn end,
        SendControl = function(to, msg, _, _, refused, progress)
            if offline then if refused then refused() end return end
            queue[#queue + 1] = { to = to, msg = msg }
            if progress then progress(1) end
        end,
    }
    box = S.Sandbox(transport)
    local function In(fn) return S.In(box, fn) end
    In(function()
        S.OnChange(function(kind, inc)
            if kind == "new" and S.ShouldNotify(inc) then pending[#pending + 1] = inc.fp end
        end)
        S.SetRecipient(FRIEND)
    end)

    local function Flush()
        if run.world.combat and not In(function() return S.NoticeReady(true) end) then return end
        notices = notices + #pending
        for i = #pending, 1, -1 do pending[i] = nil end
    end
    local function First() return S.Incidents()[1] end

    local self = {}
    function self.apply(_, e)
        In(function()
            if e.kind == "error" then
                -- hidden data: a value that can't be turned into text, as a restricted one can't
                local message = e.secret and setmetatable({}, { __tostring = function() error("hidden") end })
                    or Path(e.file) .. ": " .. (e.text or "attempt to index a nil value")
                for _ = 1, e.times or 1 do S.Capture(message, "[" .. Path((e.stack or e.file):gsub(":%d+$", "")) .. "]:10: in function <x>", {}) end
            elseif e.kind == "send" then
                offline = e.offline == true
                S.Send(First().fp, nil, e.note)
            elseif e.kind == "deliver" then
                -- the friend receives what is waiting and answers; "lost" drops the answer
                local waiting = queue
                queue = {}
                for _, m in ipairs(waiting) do
                    if m.msg.t == "errreport" then
                        R.Share.handlers.errreport(FRIEND, m.msg, "WHISPER")
                    end
                end
                if not e.lost then
                    for _, m in ipairs(queue) do
                        if m.msg.t == "errack" then R.Share.handlers.errack(FRIEND, m.msg) end
                    end
                end
                queue = {}
            elseif e.kind == "timeout" then
                for _, fn in ipairs(timers) do fn() end
                timers = {}
            elseif e.kind == "incoming" then
                local good = S.Report.Build(First())
                if e.bad == "schema" then good.schema = 99 elseif e.bad == "id" then good.id = "../x"
                elseif e.bad == "text" then good.message = 42 end
                R.Share.handlers.errreport(FRIEND, { id = good.id, report = e.bad == "shape" and "nonsense" or good }, "WHISPER")
                queue = {}
            elseif e.kind == "dismiss" then
                pending = {}
            elseif e.kind == "ignore" then
                S.Ignore(First().fp)
            elseif e.kind == "others" then
                S.Set("others", true)
            elseif e.kind == "clear" then
                S.Clear()
            end
        end)
        Flush()
    end
    function self.tick() Flush() end
    function self.state()
        return In(function()
            local list, inc = S.Incidents(), First()
            local inbox = S.Inbox()
            return {
                incidents = #list, count = inc and inc.count or 0, unclear = inc and inc.ownership == "unknown" or false,
                other = inc and inc.ownership == "other" or false, feature = inc and inc.feature or "",
                restricted = inc and inc.hidden == true or false, notices = notices, waiting = #pending,
                delivery = S.outgoing and S.outgoing.stage or "none", inbox = #inbox,
                submissions = inbox[1] and inbox[1].submissions or 0,
            }
        end)
    end
    function self.describe(_, v)
        return { { "Incidents", v.incidents }, { "Occurrences", v.count }, { "Notices shown", v.notices },
            { "Notice waiting", v.waiting }, { "Delivery", v.delivery }, { "Reports in inbox", v.inbox } }
    end
    return self
end

DL.Adapter{ id = "support", title = "Support Center", new = New }
