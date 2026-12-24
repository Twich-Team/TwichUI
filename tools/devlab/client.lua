-- Developer Lab, offline only: the adapter "echoes.client" runs the REAL Echoes of Faith tracker (Config, Spell, Model,
-- Engine, Tracker) against a fake game client built from the Lab world. It checks the event and restriction handling
-- the in-game Lab cannot exercise, because there it must never replace the game's functions.
-- The fake client is our reading of the API, not the game: passing here is not proof of native behaviour.
return function(DL, root)
    local FILES = { "Config", "Spell", "Model", "Engine", "Tracker" }
    local SPELL_ID, CAST_ID = 1240848, 1240826

    local function New(run)
        local world = run.world
        local SECRET = setmetatable({}, { __name = "secret" })
        local timers, frames, serial = {}, {}, 0
        local self = {}
        local env, R
        local cues = {}

        local function Hidden(unit) return world.restrict.identity and unit ~= "player" end

        local function Build()
            timers, frames = {}, {}
            R = { PATH = "", Fault = function(where, err) error(where .. ": " .. tostring(err), 0) end, Print = function() end,
                Enabled = function() return true end, OnInit = function() end }
            env = setmetatable({ TwichUI = R, TwichUIDB = {} }, { __index = _G })
            env._G = env
            env.issecretvalue = function(v) return rawequal(v, SECRET) end
            env.GetTime = function() return world.now end
            env.InCombatLockdown = function() return world.combat end
            env.UnitClass = function() return "Priest", "PRIEST" end
            env.UnitExists = function(u) return world.units[u] ~= nil end
            env.UnitGUID = function(u)
                if not world.units[u] then return nil end
                if Hidden(u) then return SECRET end
                return world.units[u].guid
            end
            env.UnitName = function(u)
                if not world.units[u] then return nil end
                if Hidden(u) then return SECRET end
                return world.units[u].name
            end
            env.UnitIsDeadOrGhost = function(u) return world.units[u] and world.units[u].dead or false end
            env.UnitCanAssist = function() return false end
            env.IsInRaid = function() return false end
            env.IsInGroup = function() return #world.order > 1 end
            env.C_Secrets = { ShouldAurasBeSecret = function() return world.restrict.auras end }
            env.C_UnitAuras = { GetUnitAuras = function(unit, filter)
                if world.restrict.auras then return SECRET end
                local out = {}
                for _, a in ipairs(world:Auras(unit)) do
                    if a.mine or not filter:find("PLAYER") then
                        out[#out + 1] = { spellId = a.spell == "mending" and SPELL_ID or 0, name = a.name,
                            applications = a.charges or 0, duration = a.duration or 0, expirationTime = a.expiresAt or 0,
                            auraInstanceID = a.instance }
                    end
                end
                return out
            end }
            env.C_Spell = {
                GetSpellInfo = function(id)
                    if id == CAST_ID or id == 401859 or id == SPELL_ID then return { name = "Prayer of Mending", iconID = 1 } end
                end,
                GetSpellCooldown = function()
                    if world.restrict.cooldowns then return { startTime = SECRET, duration = SECRET } end
                    local c = world.cooldowns.mending
                    return { startTime = c and c.start or 0, duration = c and c.duration or 0, isOnGCD = c and c.gcd or false }
                end,
            }
            env.C_SpellBook = { IsSpellKnown = function() return true end }
            local function Schedule(delay, fn, repeats)
                local job = { tick = run.tick + math.max(1, math.floor(delay * DL.TICK + 0.5)), fn = fn,
                    every = repeats and math.max(1, math.floor(delay * DL.TICK + 0.5)) or nil }
                timers[#timers + 1] = job
                return { Cancel = function() job.dead = true end }
            end
            env.C_Timer = { After = function(d, fn) Schedule(d, fn) end, NewTicker = function(d, fn) return Schedule(d, fn, true) end }
            env.CreateFrame = function()
                local f = { events = {} }
                function f:SetScript(name, fn) self[name] = fn end
                function f:RegisterEvent(e) self.events[e] = true end
                function f:RegisterUnitEvent(e) self.events[e] = true end
                function f:UnregisterEvent(e) self.events[e] = nil end
                function f:UnregisterAllEvents() self.events = {} end
                frames[#frames + 1] = f
                return f
            end
            for _, name in ipairs(FILES) do
                local chunk = assert(loadfile(root .. "!!!TwichUI/echoes/" .. name .. ".lua"))
                setfenv(chunk, env)
                chunk()
            end
            R.Echoes.Subscribe(function(view, events)
                local cue = R.EchoesModel.Cue(events, view)
                if cue then cues[#cues + 1] = cue end
                for _, ev in ipairs(events) do run:Log("feature", ev.type, { event = ev.type }) end
            end)
            R.EchoesTracker.Refresh()
        end

        local function Fire(event, ...)
            for _, f in ipairs(frames) do
                if f.events[event] and f.OnEvent then f.OnEvent(f, event, ...) end
            end
        end

        function self.apply(_, e)
            local k = e.kind
            if k == "cast" and e.spell == "mending" then
                serial = serial + 1
                local guid = "Cast-" .. serial
                local u = e.target and world.units[e.target]
                local name = u and (Hidden(e.target) and SECRET or u.name) or nil
                Fire("UNIT_SPELLCAST_SENT", "player", name, guid, CAST_ID)
                Fire("UNIT_SPELLCAST_SUCCEEDED", "player", guid, CAST_ID)
            elseif k == "aura" or k == "unaura" or k == "death" or k == "revive" then Fire("UNIT_AURA", e.unit)
            elseif k == "cooldown" then Fire("SPELL_UPDATE_COOLDOWN")
            elseif k == "unit" or k == "leave" then Fire("GROUP_ROSTER_UPDATE")
            elseif k == "combat" then Fire(e.on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
            elseif k == "restrict" then Fire("ADDON_RESTRICTION_STATE_CHANGED")
            elseif k == "reload" then Build()
            end
        end

        function self.tick()
            local due = {}
            for i = #timers, 1, -1 do
                local job = timers[i]
                if job.dead then table.remove(timers, i)
                elseif job.tick <= run.tick then
                    table.insert(due, 1, job)
                    if job.every then job.tick = run.tick + job.every else table.remove(timers, i) end
                end
            end
            for _, job in ipairs(due) do if not job.dead then job.fn() end end
        end

        function self.state()
            local v = R.Echoes.GetState()
            v.cues = table.concat(cues, " ")
            return v
        end
        Build()
        return self
    end

    DL.Adapter{ id = "echoes.client", title = "Echoes of Faith (real tracker, fake client)", new = New }
end
