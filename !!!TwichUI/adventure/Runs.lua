-- Adventure Center: dungeon and raid runs (the live tracker's record and the run history).
--
-- One run = one character's visit to one instance, from the first entry to its end. Its identity survives a reload,
-- a disconnect and a corpse run, and a boss is recorded once however often the client reports it:
--   * Resume: the active run continues when the character is back in the same instance ID within RESUME seconds of
--     its last activity (raids: also while the saved lockout ID is the same). A reload resumes regardless of time.
--   * New run: another instance, a reset ("%s has been reset." in system chat for that instance), a lockout ID that
--     changed, or a kill of a boss this run already killed more than REKILL seconds ago (only a reset instance can do
--     that: the run is closed as reset and the kill opens the next run).
--   * End: every required boss defeated ("complete"); otherwise the run is "partial" when it is replaced or expires
--     after leaving, or "abandoned" with no boss killed.
-- Measured values (Forever API audit: docs/adventure-center-api-audit.md): kills (BOSS_KILL, which Forever's own boss
-- banner uses; ENCOUNTER_END with success is also taken and de-duplicated; the combat log is not readable by addons),
-- your deaths (PLAYER_DEAD), money you loot (PLAYER_MONEY increases while a loot window is open or right after a loot
-- money line, never while a merchant, mailbox, trade partner, banker or auctioneer interaction is open), boss loot
-- (ENCOUNTER_LOOT_RECEIVED: encounter, item, recipient) and loot lines (CHAT_MSG_LOOT through the client's own format
-- strings; "You receive item" lines are excluded because vendors and quests produce them). Quests progressed read the
-- quest log's own entries under the instance's header. Nothing is estimated.
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local U = {}
A.Runs = U
local Store, Content, Ids, Loot = A.Store, A.Content, A.Ids, A.Loot
local Plain = Ids.Plain

U.RESUME = 60 * 60          -- seconds after the last activity that re-entering the same instance continues the run
U.REKILL = 10 * 60          -- a second kill of the same boss this long after the first means the instance was reset
U.DUPLICATE = 30            -- the same kill reported again within this long is the same kill
U.LOOT_BOSS = 180           -- loot seen this long after a kill is credited to that boss
U.MONEY_WINDOW = 2          -- seconds after a loot money line in which a money increase is loot
U.stats = { duplicates = 0, inferredResets = 0, events = 0 }

local function Now() return time() end
local function Clock() return GetTime and GetTime() or 0 end
local function Emit(what) if A.Changed then A.Changed(what or "run") end end

---------------------------------------------------------------------------
-- Context: where the character is
---------------------------------------------------------------------------
function U.ReadInstance()
    if not GetInstanceInfo then return nil end
    local ok, name, kind, difficulty, _, maxPlayers, _, _, instanceID = pcall(GetInstanceInfo)
    if not ok then return nil end
    name, kind, difficulty, maxPlayers, instanceID = Plain(name), Plain(kind), Plain(difficulty), Plain(maxPlayers), Plain(instanceID)
    if kind ~= "party" and kind ~= "raid" then return { inside = false, known = type(kind) == "string" } end
    if type(instanceID) ~= "number" then return nil end
    return { inside = true, name = type(name) == "string" and name or "Unknown instance", kind = kind == "raid" and "raid" or "dungeon",
        instance = instanceID, difficulty = type(difficulty) == "number" and difficulty or 0, size = maxPlayers }
end

local function Current()
    local db = Store.DB()
    local id = db.active[Store.CharKey()]
    if not id then return nil end
    for i = #db.runs, 1, -1 do if db.runs[i].id == id then return db.runs[i] end end
    db.active[Store.CharKey()] = nil
end
U.Current = Current

function U.Content(run)
    if not run then return nil end
    return Content.Instance(run.content or -1) or Content.ForInstance(run.instance, run.name)
end

-- Earlier builds could record a second key for a client-name alias.
function U.BossKill(run, boss)
    if not (run and boss) then return nil end
    return run.kills[boss.key] or (boss.legacyKey and run.kills[boss.legacyKey])
end

-- Required bosses: every listed boss but optional and rare ones. Unknown instances have none (no "complete").
function U.Progress(run)
    local inst = U.Content(run)
    local killed, required, total = 0, 0, 0
    if inst then
        for _, boss in ipairs(inst.bosses) do
            total = total + 1
            if not inst.completionUnknown and not boss.optional and not boss.rare then
                required = required + 1
                if U.BossKill(run, boss) then killed = killed + 1 end
            end
        end
    end
    local extra = 0
    for key in pairs(run.kills) do
        local boss = Content.BossByKey(inst, key)
        local counted = boss and key ~= boss.key and run.kills[boss.key]
        if not counted and (not boss or inst.completionUnknown or boss.optional or boss.rare) then
            extra = extra + 1
        end
    end
    return killed, required, total, extra
end

function U.Elapsed(run)
    if not run then return 0 end
    -- The clock starts at the first pull; runs saved before that existed count from entry.
    if run.waiting then return 0 end
    local start = run.pulled or run.started
    local finish = run.ended or run.completedAt or (run.state == "active" and U.inside and Current() == run and Now()) or run.last
    return math.max(0, (finish or start) - start)
end

local function Pulled(run)
    if run and run.waiting then run.waiting, run.pulled = nil, Now(); return true end
end

function U.CombatStarted()
    local run = Current()
    if run and U.inside and run.state == "active" and Pulled(run) then run.last = Now(); Emit("pull") end
end

local function Fallen()
    return UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost("player")) == true
end

-- Back on your feet inside the instance: the corpse run is over.
function U.Revived()
    local run = Current()
    if run and U.inside and not Fallen() then run.fallen = nil end
end

---------------------------------------------------------------------------
-- Starting, resuming and ending
---------------------------------------------------------------------------
local function Finish(run, why)
    if not run or run.ended then return end
    local killed, required = U.Progress(run)
    local any = next(run.kills) ~= nil
    run.ended = run.ended or run.completedAt or run.last
    if run.completedAt or (required > 0 and killed >= required) then run.state = "complete"
    elseif any then run.state = "partial"
    else run.state = "abandoned" end
    run.endReason = why
    if A.NavigationEvidence then A.NavigationEvidence.Finished(run.instance, run.state) end
    local db = Store.DB()
    if db.active[run.char] == run.id then db.active[run.char] = nil end
    if A.Players and A.Players.RecordRun then A.Players.RecordRun(run) end
end
U.Finish = Finish

local function NewRun(ctx, reason)
    local db = Store.DB()
    local id = db.nextRun
    db.nextRun = id + 1
    local inst = Content.ForInstance(ctx.instance, ctx.name)
    local run = { id = id, char = Store.CharKey(), instance = ctx.instance, content = inst and inst.id or nil, name = ctx.name,
        kind = ctx.kind, difficulty = ctx.difficulty, started = Now(), last = Now(), state = "active", kills = {}, loot = {},
        party = {}, gold = 0, deaths = 0, groupDeaths = 0, xp = 0, startReason = reason, flags = {}, waiting = true }
    if UnitAffectingCombat and Plain(UnitAffectingCombat("player")) == true then Pulled(run) end
    db.runs[#db.runs + 1] = run
    db.active[run.char] = id
    Store.Prune(db)
    U.SnapshotQuests(run)
    U.UpdateParty(run)
    Emit("start")
    return run
end

local resumedThisSession = {}
-- Called on entering the world and on zone changes. reload: this PLAYER_ENTERING_WORLD is a UI reload.
function U.Check(reload)
    local ctx = U.ReadInstance()
    if not ctx then return end
    local run = Current()
    if not ctx.inside then U.discardedHere = nil end
    if ctx.inside and U.discardedHere and not run then U.inside = true; return end
    if not ctx.inside then
        if U.inside and run and run.state == "active" then run.last = Now() end
        if run and run.state == "active" and not run.fallen and Now() - run.last > U.RESUME then Finish(run, "expired"); Emit("end") end
        U.inside = false
        Emit("context")
        return
    end
    U.inside = true
    if run then
        -- A corpse run never starts a new run. An unreported difficulty (0) is not a different one.
        local difficulty = run.difficulty == ctx.difficulty or run.difficulty == 0 or ctx.difficulty == 0 or run.fallen
        local same = run.instance == ctx.instance and difficulty and not run.reset
        local recent = reload or run.fallen or Now() - run.last <= U.RESUME
        local lockMatch = run.lockout and U.lockouts and U.lockouts[ctx.name] == run.lockout
        local lockChanged = run.lockout and U.lockouts and U.lockouts[ctx.name] and U.lockouts[ctx.name] ~= run.lockout
        if same and not lockChanged and (recent or lockMatch) then
            if not resumedThisSession[run.id] then
                resumedThisSession[run.id] = true
                run.resumes = (run.resumes or 0) + 1
                run.flags.resumed = reload and "reload" or "re-entry"
            end
            run.last = Now()
            if not Fallen() then run.fallen = nil end
            Emit("resume")
            return run
        end
        Finish(run, same and "expired" or "left")
    end
    resumedThisSession = {}
    local new = NewRun(ctx, reload and "reload" or "entry")
    -- Kept with the run so an unexpected restart can be explained from the saved history.
    if run and run.instance == ctx.instance then
        new.flags.replaced = ("%s, difficulty %s to %s"):format(tostring(run.endReason), tostring(run.difficulty), tostring(ctx.difficulty))
    end
    return new
end

-- A reset the client reported for an instance (system chat). The run ends; re-entry starts a new one.
function U.OnReset(instanceName)
    local run = Current()
    if not run or type(instanceName) ~= "string" then return end
    local inst = U.Content(run)
    if Content.Normalize(instanceName) == Content.Normalize(run.name) or (inst and Content.Normalize(instanceName) == Content.Normalize(inst.name)) then
        run.reset = true
        Finish(run, "reset")
        Emit("end")
    end
end

---------------------------------------------------------------------------
-- Encounters
---------------------------------------------------------------------------
-- The boss a kill means: by an encounter ID already seen with a name, else by name; Upper/Lower Blackrock Spire and
-- other shared instance IDs pick the reference entry that lists the boss.
function U.MatchBoss(run, encounterID, name)
    if encounterID and not name then name = Loot.EncounterName(encounterID) end
    local inst = U.Content(run)
    local boss = Content.Boss(inst, name) or Content.BossByEncounter(inst, encounterID)
    if boss then return boss, inst end
    for _, other in ipairs(Content.All()) do
        if other.instance == run.instance and other ~= inst then
            boss = Content.Boss(other, name) or Content.BossByEncounter(other, encounterID)
            if boss then return boss, other end
        end
    end
    return nil, inst
end

function U.Kill(encounterID, name, source)
    local run = Current()
    -- The group can finish a boss while you are still running back.
    if not run or not (U.inside or run.fallen) then return nil end
    U.stats.events = U.stats.events + 1
    encounterID = type(encounterID) == "number" and encounterID or nil
    name = type(name) == "string" and name:sub(1, 80) or nil
    if not name and not encounterID then return nil end
    local boss, inst = U.MatchBoss(run, encounterID, name)
    if not U.inside and not boss then return nil end
    Pulled(run)
    if boss and inst and run.content ~= inst.id then
        -- The first kill decides which entry of a shared instance this run is (Lower or Upper Blackrock Spire).
        if next(run.kills) == nil or inst.id == 1229 then run.content = inst.id end
    end
    local key = boss and boss.key or ("e:" .. (encounterID or Content.Normalize(name) or "?"))
    local previous = boss and U.BossKill(run, boss) or run.kills[key]
    local now = Now()
    if previous then
        if now - previous.t <= U.DUPLICATE or previous.source ~= source and now - previous.t <= U.REKILL then
            U.stats.duplicates = U.stats.duplicates + 1
            if encounterID and name then Loot.ObserveEncounter(encounterID, run.instance, name) end
            if source == "encounter" and previous.source ~= "encounter" then previous.source, previous.encounter = "encounter", encounterID end
            return previous, "duplicate"
        end
        if now - previous.t > U.REKILL then
            -- Only a reset instance lets a boss die twice: close this run and open the next with this kill.
            U.stats.inferredResets = U.stats.inferredResets + 1
            run.reset, run.flags.inferredReset = true, true
            Finish(run, "reset")
            local ctx = U.ReadInstance()
            if not ctx or not ctx.inside then return nil end
            run = NewRun(ctx, "reset")
            run.flags.afterInferredReset = true
            if boss and inst then run.content = inst.id end
        end
    end
    local kill = { t = now, source = source, encounter = encounterID, name = name, known = boss ~= nil }
    run.kills[key] = kill
    run.last = now
    run.lastKill = { key = key, at = Clock() }
    if encounterID and name then Loot.ObserveEncounter(encounterID, run.instance, name) end
    local killed, required = U.Progress(run)
    local completed = required > 0 and killed >= required and not run.completedAt
    if A.NavigationEvidence then A.NavigationEvidence.Encounter(run.instance, boss ~= nil, completed) end
    if completed then
        run.completedAt = now
        run.flags.complete = true
        Emit("complete")
    else
        Emit("kill")
    end
    return kill
end

function U.EncounterStart(encounterID, name)
    local run = Current()
    if not run then return end
    run.encounter = { id = Plain(encounterID), name = Plain(name), at = Now() }
    run.last = Now()
end
function U.EncounterEnd(encounterID, name, _, _, success)
    encounterID, name, success = Plain(encounterID), Plain(name), Plain(success)
    local run = Current()
    if run then run.encounter = nil end
    if success == 1 or success == true then return U.Kill(encounterID, name, "encounter") end
    if run then run.wipes = (run.wipes or 0) + 1; run.last = Now(); Emit("wipe") end
end

---------------------------------------------------------------------------
-- Party, deaths, money, loot, quests, experience
---------------------------------------------------------------------------
function U.UpdateParty(run)
    run = run or Current()
    if not run then return end
    local n = GetNumGroupMembers and Plain(GetNumGroupMembers()) or 0
    local raid = IsInRaid and Plain(IsInRaid()) == true
    local seen = {}
    for _, member in ipairs(run.party) do seen[member.key] = member end
    local count = 0
    for i = 1, math.min(type(n) == "number" and n or 0, 40) do
        local unit = raid and ("raid" .. i) or (i == 1 and "player" or "party" .. (i - 1))
        local who = Ids.Unit(unit)
        if who and not (UnitIsUnit and Plain(UnitIsUnit(unit, "player"))) then
            count = count + 1
            local member = seen[who.key]
            if not member and #run.party < Store.LIMITS.runParty then
                member = { key = who.key, name = who.name, class = who.class, guid = who.guid,
                    joined = Now(), late = next(run.kills) ~= nil or nil }
                run.party[#run.party + 1] = member
                seen[who.key] = member
            end
            if member then member.lastSeen = Now(); member.guid = member.guid or who.guid end
        end
    end
    run.groupSize = count + 1
end

function U.PlayerDied()
    local run = Current()
    if not run or not U.inside then return end
    run.deaths = math.min(run.deaths + 1, 100000)
    run.fallen = true
    run.last = Now()
    Emit("death")
end

local blocked = { merchant = false, mail = false, trade = false, bank = false, auction = false }
function U.SetBlocked(what, on) blocked[what] = on and true or false end
local function Blocked() for _, on in pairs(blocked) do if on then return true end end return false end
local money, lootOpen, moneyLineAt = nil, false, -100
local held = nil            -- { amount, at }: an increase not yet explained by a loot window or a loot money line
local function AddGold(run, delta)
    run.gold = math.min(run.gold + delta, 2 ^ 50)
    run.last = Now()
    Emit("gold")
end
function U.MoneyBaseline() money = Plain(GetMoney and GetMoney()) end
function U.LootWindow(open) lootOpen = open end
-- The loot money line can come before or after PLAYER_MONEY: either order counts once.
function U.LootMoneyLine()
    moneyLineAt = Clock()
    local run = Current()
    if held and run and U.inside and Clock() - held.at <= U.MONEY_WINDOW then AddGold(run, held.amount) end
    held = nil
end
function U.MoneyChanged()
    local now = Plain(GetMoney and GetMoney())
    if type(now) ~= "number" then return end
    local before = money
    money = now
    local run = Current()
    if not run or not U.inside or type(before) ~= "number" then return end
    local delta = now - before
    if delta <= 0 or Blocked() then return end
    if lootOpen or Clock() - moneyLineAt <= U.MONEY_WINDOW then
        moneyLineAt = -100
        AddGold(run, delta)
    else
        held = { amount = delta, at = Clock() }
    end
end

-- Loot line patterns from the client's own (localized) format strings.
local patterns
local function Pattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end
local function Patterns()
    if patterns then return patterns end
    patterns = {}
    local function Add(name, self, multiple)
        local p = Pattern(rawget(_G, name))
        if p then patterns[#patterns + 1] = { p = p, self = self, multiple = multiple } end
    end
    -- Order matters: the multiple forms first.
    Add("LOOT_ITEM_SELF_MULTIPLE", true, true); Add("LOOT_ITEM_SELF", true, false)
    Add("LOOT_ITEM_MULTIPLE", false, true); Add("LOOT_ITEM", false, false)
    return patterns
end
U.Pattern = Pattern
function U.ParseLoot(text)
    if type(text) ~= "string" then return nil end
    for _, entry in ipairs(Patterns()) do
        local a, b, c = text:match(entry.p)
        if a then
            local who, link, count
            if entry.self then link, count = a, b else who, link, count = a, b, c end
            local id = tonumber(link:match("|Hitem:(%d+)"))
            if id then return { item = id, self = entry.self, who = who, count = tonumber(count) or 1, link = link } end
        end
    end
end

local function AddLoot(run, entry)
    if #run.loot < Store.LIMITS.runLoot then run.loot[#run.loot + 1] = entry end
    run.last = Now()
    Emit("loot")
end

-- A loot line from chat. A boss drop that ENCOUNTER_LOOT_RECEIVED already reported for you is confirmed, not added twice.
function U.LootLine(text)
    text = Plain(text)
    local run = Current()
    if not run or not U.inside then return end
    local loot = U.ParseLoot(text)
    if not loot then return end
    local now = Now()
    if loot.self then
        for i = #run.loot, math.max(1, #run.loot - 20), -1 do
            local e = run.loot[i]
            if e.item == loot.item and e.self and e.encounter and not e.chat and now - e.t <= 120 then e.chat = true; return end
        end
    end
    local boss
    if run.lastKill and Clock() - run.lastKill.at <= U.LOOT_BOSS and not run.lastKill.key:find("^e:") then boss = run.lastKill.key end
    AddLoot(run, { item = loot.item, count = math.min(loot.count, 1000), self = loot.self or nil,
        who = loot.who and loot.who:sub(1, 80) or nil, boss = boss, t = now, chat = true })
end

-- ENCOUNTER_LOOT_RECEIVED(encounterID, itemID, itemLink, quantity, playerName, className): a boss's drop and who got it.
function U.EncounterLoot(encounterID, itemID, _, quantity, playerName)
    encounterID, itemID, quantity, playerName = Plain(encounterID), Plain(itemID), Plain(quantity), Plain(playerName)
    local run = Current()
    if not run or not U.inside or type(itemID) ~= "number" then return end
    local boss
    for key, kill in pairs(run.kills) do
        if kill.encounter == encounterID and encounterID then boss = key end
    end
    if not boss and run.lastKill and Clock() - run.lastKill.at <= U.LOOT_BOSS then boss = run.lastKill.key end
    if boss and boss:find("^e:") then boss = nil end
    local me = Ids.Unit("player")
    local who = type(playerName) == "string" and Ids.Player(playerName) or nil
    local self = who ~= nil and me ~= nil and (who == me.key or who == me.first)
    AddLoot(run, { item = itemID, count = type(quantity) == "number" and math.min(quantity, 1000) or 1, self = self or nil,
        who = who, boss = boss, encounter = encounterID, t = Now() })
    if boss then Loot.ObserveDrop(run.instance, itemID, boss) end
end

-- Experience: increases only, including across a level-up.
local xp, xpMax
function U.XPBaseline() xp, xpMax = Plain(UnitXP and UnitXP("player")), Plain(UnitXPMax and UnitXPMax("player")) end
function U.XPChanged()
    local now, max = Plain(UnitXP and UnitXP("player")), Plain(UnitXPMax and UnitXPMax("player"))
    local run = Current()
    if type(now) == "number" and type(xp) == "number" and run and U.inside then
        local gain = now - xp
        if gain < 0 and type(xpMax) == "number" then gain = (xpMax - xp) + now end
        if gain > 0 then run.xp = (run.xp or 0) + gain; run.xpKnown = true; Emit("xp") end
    end
    xp, xpMax = now, max
end

-- The quest log's quests under the instance's own header. Their completion is the client's.
local function QuestsUnder(name)
    local out = {}
    if type(name) ~= "string" then return out end
    local want = Content.Normalize(name)
    local CQ = C_QuestLog
    local n = CQ and CQ.GetNumQuestLogEntries and Plain(CQ.GetNumQuestLogEntries()) or (GetNumQuestLogEntries and Plain(GetNumQuestLogEntries()))
    if type(n) ~= "number" then return nil end
    local header = nil
    for i = 1, math.min(n, 200) do
        local title, isHeader, questID, complete
        if CQ and CQ.GetInfo then
            local info = Plain(CQ.GetInfo(i))
            if type(info) == "table" then title, isHeader, questID = Plain(info.title), Plain(info.isHeader), Plain(info.questID) end
            if questID and CQ.IsComplete then complete = Plain(CQ.IsComplete(questID)) end
        elseif GetQuestLogTitle then
            local t, _, _, h, _, c, _, id = GetQuestLogTitle(i)
            title, isHeader, complete, questID = Plain(t), Plain(h), Plain(c), Plain(id)
            complete = complete == 1 or complete == true
        end
        if isHeader then header = Content.Normalize(title)
        elseif header == want and type(title) == "string" then
            out[#out + 1] = { id = type(questID) == "number" and questID or nil, title = title:sub(1, 120), complete = complete == true }
        end
    end
    return out
end
U.QuestsUnder = QuestsUnder
function U.SnapshotQuests(run)
    local inst = U.Content(run)
    local list = QuestsUnder(inst and inst.name or run.name)
    if list == nil then run.quests = nil; return end
    run.quests = { total = #list, done = 0, list = {} }
    for _, q in ipairs(list) do
        run.quests.list[#run.quests.list + 1] = { id = q.id, title = q.title, was = q.complete, complete = q.complete }
    end
end
function U.QuestsChanged()
    local run = Current()
    if not run or not run.quests then return end
    local inst = U.Content(run)
    local list = QuestsUnder(inst and inst.name or run.name)
    if not list then return end
    local now = {}
    for _, q in ipairs(list) do if q.id then now[q.id] = q.complete end end
    local done = 0
    for _, q in ipairs(run.quests.list) do
        if q.id and now[q.id] ~= nil then q.complete = now[q.id] end
        if q.turnedIn then q.complete = true end
        if q.complete and not q.was then done = done + 1 end
    end
    run.quests.done = done
    Emit("quests")
end
function U.QuestTurnedIn(questID)
    local run = Current()
    if not run or not run.quests then return end
    for _, q in ipairs(run.quests.list) do if q.id == questID then q.turnedIn, q.complete = true, true end end
    U.QuestsChanged()
end

-- Raid lockouts: name -> lockout ID, read on UPDATE_INSTANCE_INFO.
function U.ReadLockouts()
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then return end
    local n = Plain(GetNumSavedInstances())
    if type(n) ~= "number" then return end
    U.lockouts = {}
    U.lockoutList = {}
    for i = 1, math.min(n, 100) do
        local name, lockID, reset, _, locked, _, _, isRaid, _, _, numEncounters, progress = GetSavedInstanceInfo(i)
        name, lockID, reset, locked = Plain(name), Plain(lockID), Plain(reset), Plain(locked)
        if type(name) == "string" and lockID ~= nil and locked then
            U.lockouts[name] = lockID
            U.lockoutList[#U.lockoutList + 1] = { name = name, reset = reset, raid = Plain(isRaid), encounters = Plain(numEncounters), progress = Plain(progress) }
        end
    end
    local run = Current()
    if run and run.kind == "raid" and U.lockouts[run.name] and not run.lockout then run.lockout = U.lockouts[run.name] end
end

-- History, newest first. filter: { char, instance, player (key) }
function U.History(filter, limit)
    local db, out = Store.DB(), {}
    filter = filter or {}
    for i = #db.runs, 1, -1 do
        local run = db.runs[i]
        local ok = (not filter.char or run.char == filter.char) and (not filter.instance or run.instance == filter.instance or run.content == filter.instance)
        if ok and filter.player then
            ok = false
            for _, m in ipairs(run.party) do if m.key == filter.player then ok = true break end end
        end
        if ok then out[#out + 1] = run; if limit and #out >= limit then break end end
    end
    return out
end
function U.ByID(id)
    for _, run in ipairs(Store.DB().runs) do if run.id == id then return run end end
end

function U.CanDelete(run)
    if not run or Store.held or InCombatLockdown and InCombatLockdown() then return false end
    local attached
    for character, id in pairs(Store.DB().active) do
        if id == run.id then
            if character ~= run.char or character ~= Store.CharKey() then return false end
            attached = true
        end
    end
    if attached then
        local context = U.ReadInstance()
        return context and context.known and context.inside == false and U.inside == false or false
    end
    return run.state ~= "active"
end

function U.Delete(id)
    local db = Store.DB()
    for index, run in ipairs(db.runs) do
        if run.id == id then
            if not U.CanDelete(run) then return false end
            table.remove(db.runs, index)
            if db.active[run.char] == id then db.active[run.char] = nil end
            resumedThisSession[id] = nil
            if A.Players then A.Players.RemoveSharedRun(run) end
            Emit("runDeleted")
            return true
        end
    end
    return false
end

-- Keep protects a run from retention pruning; Discard drops a run the player does not want, even while they are
-- still inside the instance (the player entered for something other than a run). No new run opens until they leave.
function U.Keep(id, on)
    local run = U.ByID(id)
    if not run or Store.held then return false end
    run.kept = on ~= false or nil
    Emit("runKept")
    return true
end

function U.CanDiscard(run)
    if not run or Store.held or InCombatLockdown and InCombatLockdown() then return false end
    return U.CanDelete(run) or Store.DB().active[run.char] == run.id and run.char == Store.CharKey()
end

function U.Discard(id)
    local run = U.ByID(id)
    if not run or not U.CanDiscard(run) then return false end
    if run.state == "active" then
        local inside = U.inside
        Finish(run, "discarded")
        if inside then U.discardedHere = true end
    end
    return U.Delete(id)
end

-- Wishlist drops left in this run: wished items whose source boss is not yet killed (or with no boss known).
function U.WishRemaining(run)
    if not run then return 0, {} end
    local inst = U.Content(run)
    local count, t = Loot.WishedCount(inst and inst.id or run.instance)
    if not t then return 0, {} end
    local left, items = 0, {}
    for item in pairs(t.items) do
        local open, anyBoss = false, false
        for bossKey, set in pairs(t.bosses) do
            if set[item] then
                anyBoss = true
                if not (run.kills[bossKey] or U.BossKill(run, Content.BossByKey(inst, bossKey))) then open = true end
            end
        end
        if open or not anyBoss then left = left + 1; items[#items + 1] = item end
    end
    return left, items, count
end
