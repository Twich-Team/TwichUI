-- TwichUI Developer Lab: Echoes of Faith. Drives a PRIVATE instance of the production model (echoes/Model.lua) with
-- the observations the production tracker (echoes/Tracker.lua) would build, on the Lab's clock. The live tracker, its
-- displays and settings are never touched. Offline, tools/devlab/client.lua also runs the real Tracker.lua against a
-- fake client with the same scenarios, so this file and the tracker cannot drift apart unnoticed.
local R = TwichUI
local DL = R.DevLab

local SPELL = "mending"
local function Ticks(seconds) return math.floor(seconds * DL.TICK + 0.5) end

local function New(run)
    local M = assert(R.EchoesModel, "Echoes of Faith model is not loaded")
    local world = run.world
    local m = M.New()
    local self = { model = m, events = {}, cues = {} }
    local queue, nextPoll = {}, 5

    local function Out(events)
        local cue = M.Cue(events, M.View(m, world.now))
        if cue then
            self.cues[#self.cues + 1] = cue
            run:Log("feature", "sound cue: " .. cue, { event = "cue" })
        end
        for _, ev in ipairs(events or {}) do
            self.events[#self.events + 1] = ev
            local who = ev.to and (ev.to.name or "recipient hidden") or ev.from and (ev.from.name or "recipient hidden")
            run:Log("feature", ev.type .. (who and (" · " .. who) or "") .. (ev.charges and (" · " .. ev.charges .. " charges") or ""),
                { event = ev.type })
        end
    end

    local function Scan()
        if world.restrict.auras then return { readable = false, reason = "restricted" } end
        local obs = { readable = true, ownCount = 0, others = 0, roster = {} }
        local best
        for _, token in ipairs(world.order) do
            local who = world:Who(token)
            if who.guid then obs.roster[who.guid] = true end
            for _, a in ipairs(world:Auras(token)) do
                if a.spell == SPELL then
                    if not a.mine then obs.others = obs.others + 1
                    else
                        obs.ownCount = obs.ownCount + 1
                        if not best or (a.expiresAt or 0) > (best.expiresAt or 0) then
                            best = { guid = who.guid, name = who.name, unit = token, charges = a.charges,
                                duration = a.duration, expiresAt = a.expiresAt, instance = a.instance }
                        end
                    end
                end
            end
        end
        obs.own = best
        return obs
    end

    local function Rescan() Out(M.Observe(m, world.now, Scan())) end

    local function Cooldown()
        local c = world.cooldowns[SPELL]
        local info = { readable = not world.restrict.cooldowns }
        if info.readable then
            info.start, info.duration, info.gcd, info.known = c and c.start or 0, c and c.duration or 0, c and c.gcd or nil, true
        end
        Out(M.Cooldown(m, world.now, info))
    end

    local function CheckRecipient()
        local rec = m.recipient
        if m.status ~= "active" or not (rec and rec.guid) then return end
        local unit, unreadable
        for _, token in ipairs(world.order) do
            local guid = world:Who(token).guid
            if guid == rec.guid then unit = token break end
            if not guid then unreadable = true end
        end
        if not unit then
            if not unreadable then Out(M.Gone(m, world.now, rec.guid, "departed")) end
        elseif world.units[unit].dead then Out(M.Gone(m, world.now, rec.guid, "died"))
        else M.Alive(m, rec.guid) end
    end

    local function After(seconds, fn) queue[#queue + 1] = { tick = run.tick + Ticks(seconds), fn = fn } end

    local scanPending = false
    local function ScanSoon()
        if scanPending then return end
        scanPending = true
        After(0.1, function() scanPending = false; Rescan() end)
    end

    function self.apply(_, e)
        local k = e.kind
        if k == "cast" and e.spell == SPELL then
            -- as the tracker: a hidden target name means the recipient is not known; no name at all means yourself
            local who
            if e.target then
                who = world:Who(e.target)
                if not who.name then who = nil end
            else who = world:Who("player") end
            Out(M.Cast(m, world.now, who))
            Cooldown()
            After(0.3, Rescan); After(1.0, Rescan)
        elseif k == "aura" or k == "unaura" or k == "death" or k == "revive" then
            if not (m.status == "idle" and m.confidence == "verified") then ScanSoon() end
        elseif k == "cooldown" and e.spell == SPELL then Cooldown()
        elseif k == "unit" or k == "leave" then CheckRecipient(); ScanSoon()
        elseif k == "combat" or k == "restrict" then Rescan(); Cooldown()
        elseif k == "reload" then
            queue, scanPending = {}, false
            Out(M.Reset(m, world.now, "start"))
            Rescan(); Cooldown()
        end
    end

    function self.tick()
        local i = 1
        while i <= #queue do
            if queue[i].tick <= run.tick then
                local job = table.remove(queue, i)
                job.fn()
            else i = i + 1 end
        end
        if run.tick >= nextPoll then
            nextPoll = run.tick + 5
            Out(M.Tick(m, world.now))
            if m.status == "active" then CheckRecipient() end
        end
    end

    function self.state()
        local v = M.View(m, world.now)
        v.cues = table.concat(self.cues, " ")
        return v
    end

    -- what a reader needs at a glance
    function self.describe(_, v)
        local tone = v.confidence == "verified" and "success" or v.confidence == "estimated" and "warning" or "supportText"
        local function n(x, fmt) return x and (fmt or "%d"):format(x) or "not known" end
        return {
            { "Status", v.status, v.status == "active" and "accentText" or "bodyText" },
            { "Confidence", v.confidence .. (v.stale and " (last read)" or ""), tone },
            { "Source", v.source },
            { "Recipient", v.recipient and (v.recipient.name or "hidden by the game") or v.status == "active" and "unknown" or "none" },
            { "Charges", v.status == "active" and (n(v.charges) .. " of " .. n(v.maxCharges)) or "none" },
            { "Time left", n(v.remaining, "%.1f s") },
            { "Cooldown", v.cooldown.confidence ~= "verified" and "not known" or v.cooldown.ready and "ready" or n(v.cooldownLeft, "%.1f s") },
            { "Last ending", v.lastEnd and (v.lastEnd.type .. " (" .. v.lastEnd.reason .. ")") or "none" },
        }
    end

    -- first reading, as the tracker does when it starts
    Rescan(); Cooldown()
    return self
end

DL.Adapter{ id = "echoes", title = "Echoes of Faith", spell = SPELL, new = New }
