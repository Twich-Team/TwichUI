-- Echoes of Faith (echoes/): the tracking model, the game reader, the simulated preview, the settings and the debug
-- tracker's text. A fake world stands in for the game (a group, auras with the game's secret values, a cooldown, casts),
-- so this checks our logic, not the game: what has to be confirmed in the game is listed in docs/echoes-of-faith.md.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why) checks = checks + 1; if not ok then failures = failures + 1; print("FAIL: " .. why) end end

local NOW = 1000
local function NewWorld()
  local w = { units = {}, secretAuras = false, pending = {}, timers = {}, tickers = {}, frames = {}, class = "PRIEST", enabled = true, printed = {} }
  local c = setmetatable({}, { __index = _G }); c._G = c
  w.c = c
  c.TwichUIDB = { modules = {}, ui = {} }
  local R = { init = {}, on = {}, Profiles = {} }
  c.TwichUI = R
  function R:Enabled() return w.enabled end
  function R:OnInit(fn) self.init[#self.init + 1] = fn end
  function R:On(event, fn) self.on[event] = fn end
  function R.Fault(_, err) error(err) end
  function R.Print(...) w.printed[#w.printed + 1] = { ... } end
  R.Profiles.OnChange = function() end
  R.PATH = "Interface\\AddOns\\!!!TwichUI\\"
  c.issecretvalue = function(v) return type(v) == "table" and v.secret == true end
  c.GetTime = function() return NOW end
  c.UnitClass = function() return "Priest", w.class end
  c.UnitExists = function(u) return w.units[u] ~= nil end
  c.UnitGUID = function(u) return w.units[u] and w.units[u].guid end
  c.UnitName = function(u) return w.units[u] and w.units[u].name end
  c.UnitIsDeadOrGhost = function(u) return w.units[u] and w.units[u].dead or false end
  c.UnitCanAssist = function() return true end
  c.IsInRaid = function() return w.raid == true end
  c.IsInGroup = function() return w.grouped ~= false end
  c.GetNumGroupMembers = function() local n = 0 for u in pairs(w.units) do if u:find("^raid%d+$") then n = n + 1 end end return n end
  c.IsPlayerSpell = function() return w.known ~= false end
  c.C_Spell = {
    GetSpellInfo = function(id) if id == 401859 then return { name = "Prayer of Mending", iconID = 135944 } end end,
    GetSpellCooldown = function() return w.cooldown end,
  }
  c.C_Secrets = { ShouldAurasBeSecret = function() return w.restricted == true end }
  c.C_UnitAuras = {
    GetUnitAuras = function(unit, filter)
      local u = w.units[unit]
      if not u then return nil end
      if w.errorUnit == unit then error("boom") end
      local list = {}
      for _, a in ipairs(u.auras or {}) do
        if filter == "HELPFUL" or (filter == "HELPFUL|PLAYER" and a.mine) then list[#list + 1] = a end
      end
      return list
    end,
  }
  c.C_Timer = {
    After = function(delay, fn) w.timers[#w.timers + 1] = { at = NOW + delay, fn = fn } end,
    NewTicker = function(_, fn) local t = { fn = fn }; function t:Cancel() self.cancelled = true end; w.tickers[#w.tickers + 1] = t; return t end,
  }
  local function Stub(kind)
    local f = { events = {}, scripts = {}, shown = false, kind = kind }
    return setmetatable(f, { __index = function(t, k)
      if k == "RegisterEvent" or k == "RegisterUnitEvent" then return function(self, e) self.events[e] = true end end
      if k == "UnregisterEvent" then return function(self, e) self.events[e] = nil end end
      if k == "SetScript" then return function(self, n, fn) self.scripts[n] = fn end end
      if k == "Show" then return function(self) self.shown = true end end
      if k == "Hide" then return function(self) self.shown = false end end
      if k == "SetShown" then return function(self, v) self.shown = v and true or false end end
      if k == "IsShown" then return function(self) return self.shown end end
      if k == "CreateTexture" or k == "CreateFontString" then return function() return Stub("region") end end
      if k == "GetScale" then return function() return 1 end end
      return function() end
    end })
  end
  c.CreateFrame = function() local f = Stub("frame"); w.frames[#w.frames + 1] = f; return f end
  R.SpellMenu = { Palette = function() return setmetatable({}, { __index = function() return { 1, 1, 1 } end }) end,
    Solid = function() return Stub("region") end, Text = function() return Stub("region") end, FONTS = {} }
  R.MenuStyle = {}
  c.UIParent = { GetWidth = function() return 1920 end, GetHeight = function() return 1080 end }
  return w
end

local function Load(w, files)
  for _, f in ipairs(files) do
    local chunk = assert(loadfile(ROOT .. f)); setfenv(chunk, w.c); chunk("!!!TwichUI", {})
  end
end
local ALL = { "echoes/Config.lua", "echoes/Spell.lua", "echoes/Model.lua", "echoes/Engine.lua", "echoes/Simulate.lua", "echoes/Tracker.lua", "echoes/Display.lua" }

local function Aura(w, unit, opts)
  local u = w.units[unit]
  u.auras = u.auras or {}
  local a = { spellId = 41635, name = "Prayer of Mending", applications = opts.charges or 5, duration = 30, expirationTime = opts.ends or (NOW + 30),
    auraInstanceID = opts.id or (#u.auras + 100), mine = opts.mine ~= false }
  for k, v in pairs(opts.fields or {}) do a[k] = v end
  u.auras[#u.auras + 1] = a
  return a
end
local function ClearAuras(w) for _, u in pairs(w.units) do u.auras = {} end end

local function Group(w)
  w.units = {
    player = { guid = "G-me", name = "Rich", auras = {} },
    party1 = { guid = "G-1", name = "Brannock", auras = {} },
    party2 = { guid = "G-2", name = "Sorrel", auras = {} },
    party3 = { guid = "G-3", name = "Elyndra", auras = {} },
    partypet1 = { guid = "P-1", name = "Ash", auras = {} },
  }
end

local function Flush(w)
  local run = w.timers; w.timers = {}
  for _, t in ipairs(run) do t.fn() end
end
local function Fire(w, event, ...)
  for _, f in ipairs(w.frames) do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end end
end
local function Tick(w) for _, t in ipairs(w.tickers) do if not t.cancelled then t.fn() end end end
local function Types(events) local t = {} for _, e in ipairs(events) do t[#t + 1] = e.type end return table.concat(t, ",") end

-- A world with the engine loaded, the tracker running, and a recorder on the engine's events.
local function Start(configure)
  local w = NewWorld()
  Group(w)
  w.cooldown = { startTime = 0, duration = 0, isOnGCD = false }
  if configure then configure(w) end
  Load(w, ALL)
  local R = w.c.TwichUI
  w.R, w.E, w.M, w.T = R, R.Echoes, R.EchoesModel, R.EchoesTracker
  w.log = {}
  w.E.Subscribe(function(view, events) for _, e in ipairs(events) do w.log[#w.log + 1] = e end end)
  w.T.Refresh()
  w.state = function() return w.E.GetState() end
  w.seen = function() local t = {} for _, e in ipairs(w.log) do t[#t + 1] = e.type end return table.concat(t, ",") end
  w.cast = function(target, castGUID)
    castGUID = castGUID or ("Cast-" .. (#w.log + 1))
    Fire(w, "UNIT_SPELLCAST_SENT", "player", target, castGUID, 401859)
    Fire(w, "UNIT_SPELLCAST_SUCCEEDED", "player", castGUID, 401859)
  end
  return w
end

---------------------------------------------------------------------------
-- 1. Config
---------------------------------------------------------------------------
do
  local w = NewWorld(); Load(w, { "echoes/Config.lua" })
  local C = w.c.TwichUI.EchoesConfig
  Check(C.Get("scale") == 100 and C.Get("opacity") == 100 and C.Get("debug") == false and C.Get("visibility") == "always", "defaults")
  Check(C.Set("scale", 150) and C.Get("scale") == 150, "a valid scale is kept")
  Check(not C.Set("scale", 10) and C.Get("scale") == 150, "an out-of-range scale is refused")
  Check(not C.Set("visibility", "never") and not C.Set("debug", "yes") and not C.Set("nonsense", 1), "bad values and unknown keys are refused")
  Check(not C.Set("scale", { secret = true }), "a secret value is refused")
  w.c.TwichUIDB.ui.echoes.opacity = "lots"
  Check(C.Get("opacity") == 100, "an unusable stored value reads as its default")
  C.SetPlace("TOPLEFT", 10, -20)
  Check(C.Get("point") == "TOPLEFT" and C.Get("x") == 10 and C.Get("y") == -20, "the place is stored")
  Check(not C.SetPlace("MIDDLE", 1, 1), "a bad anchor is refused")
  local told = {}
  C.Subscribe(function(what) told[#told + 1] = what end)
  C.Set("debug", true); C.Set("debug", true); C.SetPlace("CENTER", 0, 0)
  Check(#told == 2 and told[1] == "debug" and told[2] == "place", "subscribers hear changes once, with what changed")
  C.ResetSettings()
  Check(C.Get("scale") == 100 and C.Get("debug") == false and C.Get("point") == "CENTER", "reset keeps the place and restores the rest")
  C.SetPlace("TOP", 5, 5); C.ResetPlace()
  Check(C.Get("point") == "CENTER" and C.Get("y") == C.DEFAULTS.y, "reset place")
end

---------------------------------------------------------------------------
-- 2. Spell identity
---------------------------------------------------------------------------
do
  local w = NewWorld(); Load(w, { "echoes/Config.lua", "echoes/Spell.lua" })
  local S = w.c.TwichUI.EchoesSpell
  Check(S.Matches(401859) and S.Matches(41635) and S.Matches(1240826) and S.Matches(1240827), "the candidate IDs match")
  Check(not S.Matches(1234), "another spell does not match")
  Check(S.Matches(1234, "Prayer of Mending"), "the spell's own name matches")
  Check(not S.Matches({ secret = true }) and not S.Matches(nil, { secret = true }), "a hidden ID or name never matches")
  Check(S.Name() == "Prayer of Mending" and S.Icon() == 135944, "name and icon come from the game when it knows the spell")
end

do
  local w = NewWorld(); Load(w, { "echoes/Model.lua" })
  local M = w.c.TwichUI.EchoesModel
  local ok = { confidence = "verified" }
  Check(M.Cue({ { type = "jump", charges = 3 } }, ok) == "jump", "a verified jump is heard")
  Check(M.Cue({ { type = "jump", charges = 1 } }, ok) == "last" and M.Cue({ { type = "consume", charges = 1 } }, ok) == "last", "the last charge")
  Check(M.Cue({ { type = "jump", charges = 1 } }, { confidence = "estimated" }) == nil, "a guess is silent")
  Check(M.Cue({ { type = "expired" } }, { confidence = "verified", lastEnd = { confidence = "verified" } }) == "expired", "running out, read")
  Check(M.Cue({ { type = "expired" } }, { confidence = "estimated", lastEnd = { confidence = "estimated" } }) == nil, "an estimated end is silent")
  Check(M.Cue({ { type = "lost" } }, { confidence = "estimated" }) == "lost" and M.Cue({ { type = "cast" } }, ok) == nil, "lost is heard, a cast is not")
end

---------------------------------------------------------------------------
-- 3. The model, directly
---------------------------------------------------------------------------
do
  local w = NewWorld(); Load(w, { "echoes/Model.lua" })
  local M = w.c.TwichUI.EchoesModel
  local m = M.New()
  local v = M.View(m, 0)
  Check(v.status == "unknown" and v.confidence == "unknown" and v.charges == nil, "a new model knows nothing")
  local ev = M.Cast(m, 10, { guid = "a", name = "A", unit = "party1" })
  v = M.View(m, 10)
  Check(Types(ev) == "cast" and v.status == "active" and v.confidence == "estimated" and v.source == "cast", "a cast is active but only estimated")
  Check(v.assumed.charges and v.assumed.duration and v.charges == 5 and v.remaining == 30, "cast values are marked as assumed")
  -- no aura visible yet inside the confirm window
  ev = M.Observe(m, 10.5, { readable = true, roster = { a = true } })
  Check(#ev == 0 and M.View(m, 10.5).status == "active", "an aura not yet visible just after a cast is not an end")
  ev = M.Observe(m, 11, { readable = true, own = { guid = "a", name = "A", unit = "party1", charges = 5, duration = 28, expiresAt = 38 }, roster = { a = true } })
  v = M.View(m, 11)
  Check(Types(ev) == "confirmed" and v.confidence == "verified" and v.source == "aura" and v.duration == 28 and not v.assumed.charges, "the aura confirms the cast and replaces assumed values")
  Check(v.assumed.maxCharges == true and v.maxCharges == 5, "the maximum stays assumed: the aura does not give it")
  -- learned duration is used for the next estimate
  ev = M.Cast(m, 20, { guid = "b", name = "B" })
  Check(Types(ev) == "replaced,cast" and M.View(m, 20).duration == 28, "recasting replaces, and reuses the duration last verified")
  M.Observe(m, 20.2, { readable = true, own = { guid = "b", name = "B", unit = "party2", charges = 5, duration = 28, expiresAt = 48 }, roster = { a = true, b = true } })
  -- a jump with a skipped charge
  ev = M.Observe(m, 22, { readable = true, own = { guid = "a", name = "A", unit = "party1", charges = 3, duration = 28, expiresAt = 48 }, roster = { a = true, b = true } })
  Check(Types(ev) == "jump" and ev[1].from.guid == "b" and ev[1].to.guid == "a" and ev[1].missed == 1, "a jump that lost two charges says one was missed")
  ev = M.Observe(m, 23, { readable = true, own = { guid = "a", name = "A", unit = "party1", charges = 2, duration = 28, expiresAt = 48 }, roster = { a = true } })
  Check(Types(ev) == "consume", "a charge used on the same person")
  ev = M.Observe(m, 24, { readable = true, own = { guid = "a", name = "A", unit = "party1", charges = 4, duration = 28, expiresAt = 48 }, roster = { a = true } })
  Check(Types(ev) == "refreshed", "more charges on the same person without a cast is a refresh")
  -- hidden auras
  ev = M.Observe(m, 25, { readable = false })
  v = M.View(m, 25)
  Check(Types(ev) == "degraded" and v.confidence == "estimated" and v.stale and v.source == "last-verified" and v.status == "active", "hidden auras degrade verified to estimated and keep the last values")
  Check(#M.Observe(m, 26, { readable = false }) == 0, "degraded is announced once")
  ev = M.Observe(m, 27, { readable = true, own = { guid = "a", name = "A", unit = "party1", charges = 4, duration = 28, expiresAt = 48 }, roster = { a = true } })
  Check(Types(ev) == "restored" and M.View(m, 27).confidence == "verified", "readable again restores verified")
  -- the end, by reason
  local function EndedBy(setup, obs, now)
    local mm = M.New()
    M.Cast(mm, 0, { guid = "a", name = "A" })
    M.Observe(mm, 1, { readable = true, own = { guid = "a", name = "A", charges = 5, duration = 30, expiresAt = 31 }, roster = { a = true } })
    setup(mm)
    return M.Observe(mm, now, obs), mm
  end
  local ev1 = EndedBy(function(mm) M.Observe(mm, 2, { readable = true, own = { guid = "a", name = "A", charges = 1, duration = 30, expiresAt = 31 }, roster = { a = true } }) end, { readable = true, roster = { a = true } }, 5)
  Check(Types(ev1) == "consumed", "the last charge used")
  local ev2 = EndedBy(function() end, { readable = true, roster = { a = true } }, 31)
  Check(Types(ev2) == "expired" and ev2[1].unused == 5, "expired with unused charges")
  local ev3, m3 = EndedBy(function() end, { readable = true, roster = {} }, 10)
  Check(Types(ev3) == "lost" and ev3[1].reason == "departed" and M.View(m3, 10).status == "idle" and M.View(m3, 10).confidence == "verified", "the recipient left the group")
  local ev4 = EndedBy(function(mm) M.Gone(mm, 6, "a", "died") end, { readable = true, roster = { a = true } }, 7)
  Check(#ev4 == 0, "after a death the prayer is already over")
  local ev5 = EndedBy(function() end, { readable = true, roster = { a = true } }, 10)
  Check(Types(ev5) == "ended" and ev5[1].reason == "unknown", "gone for no known reason is said to be unexplained")
  -- a cast whose aura never shows
  local mm = M.New()
  M.Cast(mm, 0, { guid = "a", name = "A" })
  ev = M.Observe(mm, 5, { readable = true, roster = { a = true } })
  Check(Types(ev) == "ended" and ev[1].reason == "not-seen", "a cast that never shows an aura is reported, not trusted")
  -- an estimated prayer runs out on its own
  mm = M.New()
  M.Cast(mm, 0, { guid = "a", name = "A" })
  Check(#M.Tick(mm, 10) == 0 and M.View(mm, 10).status == "active", "an estimated prayer lasts until its assumed end")
  ev = M.Tick(mm, 31)
  Check(Types(ev) == "expired" and M.View(mm, 31).status == "idle" and M.View(mm, 31).confidence == "estimated", "an estimated expiry stays estimated")
  -- unknown stays unknown while nothing can be read
  mm = M.New()
  M.Observe(mm, 1, { readable = false })
  Check(M.View(mm, 1).status == "unknown", "nothing read, nothing claimed")
  M.Observe(mm, 2, { readable = true, roster = {} })
  Check(M.View(mm, 2).status == "idle" and M.View(mm, 2).confidence == "verified", "a readable group with none is a verified idle")
  M.Observe(mm, 3, { readable = false })
  Check(M.View(mm, 3).status == "idle" and M.View(mm, 3).confidence == "estimated", "idle becomes estimated when auras are hidden")
  -- another Priest's prayer is counted, never followed
  M.Observe(mm, 4, { readable = true, others = 2, roster = {} })
  Check(M.View(mm, 4).others == 2 and M.View(mm, 4).status == "idle", "other Priests' prayers are counted and not followed")
  -- cooldown
  Check(Types(M.Cooldown(mm, 10, { readable = true, start = 10, duration = 12, known = true })) == "" and M.View(mm, 10).castable == false and M.View(mm, 10).castReason == "cooldown", "on cooldown")
  Check(math.abs(M.View(mm, 15).cooldownLeft - 7) < 1e-6, "cooldown left")
  Check(Types(M.Tick(mm, 22.1)) == "cooldownReady" and M.View(mm, 23).castable == true, "the cooldown finishing is announced")
  M.Cooldown(mm, 30, { readable = true, start = 29.5, duration = 1.5, gcd = true, known = true })
  Check(M.View(mm, 30).castable == true and M.View(mm, 30).cooldown.ready, "the global cooldown is not a cooldown")
  M.Cooldown(mm, 30, { readable = false })
  Check(M.View(mm, 30).castable == nil and M.View(mm, 30).cooldown.confidence == "unknown" and M.View(mm, 30).cooldownLeft == nil, "an unreadable cooldown is unknown, not ready")
  M.Cooldown(mm, 30, { readable = true, start = 0, duration = 0, known = false })
  Check(M.View(mm, 30).castable == false and M.View(mm, 30).castReason == "not-known", "a spell you do not know cannot be cast")
  -- the view is a copy
  v = M.View(m, 27); v.recipient.name = "X"; v.assumed = nil
  Check(M.View(m, 27).recipient.name ~= "X", "a renderer cannot change the model through a view")
  local before = m.seq
  M.Reset(m, 30, "test")
  Check(M.View(m, 30).status == "unknown" and m.seq == before + 1, "reset")
end

---------------------------------------------------------------------------
-- 4. The tracker against a fake world
---------------------------------------------------------------------------
do   -- initial cast, successive jumps, last charge
  local w = Start()
  Check(w.state().status == "idle" and w.state().confidence == "verified", "start: a readable group with no prayer is a verified idle")
  Check(w.state().castable == true and w.state().cooldown.ready, "start: the cooldown is read")
  NOW = 1000
  w.cast("Brannock")
  local s = w.state()
  Check(s.status == "active" and s.confidence == "estimated" and s.recipient.guid == "G-1" and s.recipient.name == "Brannock", "a cast is seen at once, with the recipient from the group")
  Aura(w, "party1", { charges = 5, ends = NOW + 30 })
  NOW = NOW + 0.3; Flush(w)
  s = w.state()
  Check(s.confidence == "verified" and s.charges == 5 and s.recipient.unit == "party1" and math.abs(s.remaining - 29.7) < 0.01, "the aura confirms it")
  Check(w.seen():find("cast,") and w.seen():find("confirmed"), "cast then confirmed")
  -- jump to Sorrel
  w.log = {}
  ClearAuras(w); Aura(w, "party2", { charges = 4, ends = NOW + 25 })
  NOW = NOW + 3; Fire(w, "UNIT_AURA", "party2"); Flush(w)
  s = w.state()
  Check(w.seen() == "jump" and s.recipient.guid == "G-2" and s.charges == 4, "a jump to another person")
  -- jump to a pet
  w.log = {}
  ClearAuras(w); Aura(w, "partypet1", { charges = 3, ends = NOW + 20 })
  NOW = NOW + 2; Fire(w, "UNIT_AURA", "partypet1"); Flush(w)
  Check(w.seen() == "jump" and w.state().recipient.name == "Ash" and w.state().recipient.unit == "partypet1", "pets can hold it")
  -- the same person again
  w.log = {}
  ClearAuras(w); Aura(w, "partypet1", { charges = 2, ends = NOW + 18 })
  NOW = NOW + 2; Fire(w, "UNIT_AURA", "partypet1"); Flush(w)
  Check(w.seen() == "consume" and w.state().charges == 2, "a charge used on the same unit")
  -- the last charge
  ClearAuras(w); Aura(w, "party3", { charges = 1, ends = NOW + 15 })
  NOW = NOW + 2; Fire(w, "UNIT_AURA", "party3"); Flush(w)
  w.log = {}
  ClearAuras(w)
  NOW = NOW + 2; Fire(w, "UNIT_AURA", "party3"); Flush(w)
  s = w.state()
  Check(w.seen() == "consumed" and s.status == "idle" and s.confidence == "verified" and s.lastEnd.type == "consumed", "the last charge used ends it")
  -- idle and verified: auras elsewhere cause no scans
  local scans = w.T.stats.scans
  Fire(w, "UNIT_AURA", "party1"); Flush(w)
  Check(w.T.stats.scans == scans and w.T.stats.scansSkipped > 0, "while nothing is out, aura changes cost nothing")
  Check(not w.E.GetState().recipient, "idle has no recipient")
end

do   -- expiry with unused charges, and the timer
  local w = Start()
  NOW = 2000
  w.cast("Sorrel"); Aura(w, "party2", { charges = 3, ends = NOW + 30 }); NOW = NOW + 0.3; Flush(w)
  w.log = {}
  ClearAuras(w)
  NOW = NOW + 30; Tick(w); Fire(w, "UNIT_AURA", "party2"); Flush(w)
  local s = w.state()
  Check(w.seen():find("expired") and s.status == "idle" and w.log[#w.log].unused == 3, "expired with three unused charges")
end

do   -- recasting while active, and the old one being lost
  local w = Start()
  NOW = 3000
  w.cast("Brannock"); Aura(w, "party1", { charges = 5, ends = NOW + 30 }); NOW = NOW + 0.3; Flush(w)
  w.log = {}
  w.cast("Sorrel")
  Check(w.seen():find("replaced") and w.state().recipient.name == "Sorrel" and w.state().confidence == "estimated", "recasting replaces the old prayer")
  ClearAuras(w); Aura(w, "party2", { charges = 5, ends = NOW + 30 })
  NOW = NOW + 0.3; Flush(w)
  Check(w.state().confidence == "verified" and w.state().recipient.guid == "G-2" and w.state().ownCount == 1, "the new one is confirmed on the new person")
end

do   -- more than one Priest
  local w = Start()
  NOW = 4000
  Aura(w, "party3", { charges = 4, ends = NOW + 20, mine = false, id = 900 })   -- another Priest's
  NOW = NOW + 1; Fire(w, "GROUP_ROSTER_UPDATE"); w.T.Rescan()
  local s = w.state()
  Check(s.status == "idle" and s.others == 1, "another Priest's prayer is counted and not mine")
  w.cast("Brannock"); Aura(w, "party1", { charges = 5, ends = NOW + 30, id = 901 }); NOW = NOW + 0.3; Flush(w)
  s = w.state()
  Check(s.status == "active" and s.recipient.guid == "G-1" and s.others == 1 and s.ownCount == 1, "mine is followed while theirs is only counted")
  w.log = {}
  ClearAuras(w); Aura(w, "party3", { charges = 3, ends = NOW + 10, mine = false, id = 900 })
  NOW = NOW + 2; Fire(w, "UNIT_AURA", "party1"); Flush(w)
  Check(w.state().status == "idle" and w.seen() ~= "jump", "their jump is never mistaken for mine")
  -- two of mine at once: the later-ending one is followed and the count says so
  ClearAuras(w)
  Aura(w, "party1", { charges = 2, ends = NOW + 5, id = 910 }); Aura(w, "party2", { charges = 5, ends = NOW + 25, id = 911 })
  w.T.Rescan()
  Check(w.state().ownCount == 2 and w.state().recipient.guid == "G-2", "two of my own: the newer is followed and the count shows it")
end

do   -- recipient death and departure
  local w = Start()
  NOW = 5000
  w.cast("Brannock"); Aura(w, "party1", { charges = 4, ends = NOW + 30 }); NOW = NOW + 0.3; Flush(w)
  w.units.party1.dead = true
  w.log = {}
  Tick(w)
  Check(w.seen() == "lost" and w.log[1].reason == "died" and w.state().status == "idle", "the recipient died")
  w.units.party1.dead = false; ClearAuras(w)
  NOW = NOW + 5; w.cast("Sorrel"); Aura(w, "party2", { charges = 4, ends = NOW + 30 }); NOW = NOW + 0.3; Flush(w)
  w.log = {}
  w.units.party2 = nil
  Fire(w, "GROUP_ROSTER_UPDATE")
  Check(w.seen():find("lost") and w.log[1].reason == "departed", "the recipient left")
end

do   -- combat restrictions
  local w = Start()
  NOW = 6000
  w.cast("Brannock"); Aura(w, "party1", { charges = 4, ends = NOW + 30 }); NOW = NOW + 0.3; Flush(w)
  w.log = {}
  w.restricted = true
  Fire(w, "PLAYER_REGEN_DISABLED")
  local s = w.state()
  Check(w.seen() == "degraded" and s.status == "active" and s.confidence == "estimated" and s.stale and s.charges == 4 and s.readable == false, "auras hidden: last values kept, marked estimated and stale")
  -- a cast made in combat is still seen (the player's own casts are never hidden)
  w.log = {}
  NOW = NOW + 4; w.cast("Sorrel")
  s = w.state()
  Check(w.seen():find("replaced") and s.recipient.name == "Sorrel" and s.confidence == "estimated" and s.source == "cast", "a cast in combat is tracked as an estimate")
  -- with the fight over, the truth comes back
  w.restricted = false; ClearAuras(w); Aura(w, "party2", { charges = 5, ends = NOW + 26 })
  NOW = NOW + 2; Fire(w, "PLAYER_REGEN_ENABLED"); Flush(w)
  s = w.state()
  Check(s.confidence == "verified" and s.source == "aura" and not s.stale and s.recipient.guid == "G-2", "verified again after combat")
  -- hidden for the whole life of a prayer: it runs out as an estimate
  w.restricted = true; Fire(w, "PLAYER_REGEN_DISABLED")
  NOW = NOW + 40; Tick(w)
  s = w.state()
  Check(s.status == "idle" and s.confidence == "estimated" and s.lastEnd.type == "expired", "expired while hidden stays an estimate")
end

do   -- reload while a prayer is out
  local w = NewWorld(); Group(w)
  w.cooldown = { startTime = 0, duration = 0 }
  NOW = 7000
  Aura(w, "party1", { charges = 3, ends = NOW + 12 })
  Load(w, ALL)
  local R = w.c.TwichUI
  R.Echoes.Subscribe(function(_, events) for _, e in ipairs(events) do w.last = e.type end end)
  R.EchoesTracker.Refresh()
  local s = R.Echoes.GetState()
  Check(s.status == "active" and s.confidence == "verified" and s.charges == 3 and s.recipient.name == "Brannock" and w.last == "recovered", "after a reload the prayer is found again and verified")
  -- reload while auras are hidden
  local w2 = NewWorld(); Group(w2); w2.restricted = true; w2.cooldown = { startTime = 0, duration = 0 }
  Load(w2, ALL); w2.c.TwichUI.EchoesTracker.Refresh()
  s = w2.c.TwichUI.Echoes.GetState()
  Check(s.status == "unknown" and s.confidence == "unknown", "after a reload with auras hidden nothing is claimed")
end

do   -- missing or inaccessible aura information
  local w = Start()
  NOW = 8000
  w.cast("Brannock")
  Aura(w, "party1", { charges = 5, ends = NOW + 30, fields = { spellId = { secret = true } } })
  NOW = NOW + 2; Flush(w)
  local s = w.state()
  Check(s.status == "active" and s.confidence == "estimated" and s.readable == false, "a hidden spell ID is unreadable, not 'no prayer'")
  ClearAuras(w)
  Aura(w, "party1", { charges = 5, ends = NOW + 30, fields = { applications = { secret = true } } })
  w.T.Rescan()
  Check(w.state().confidence ~= "verified", "a hidden charge count is never presented as verified")
  w.units.party1.auras = {}
  w.c.C_UnitAuras = nil
  w.T.Rescan()
  Check(w.state().readable == false and w.state().status == "active", "no aura API at all: unreadable")
  w.c.C_UnitAuras = { GetUnitAuras = function() error("x") end }
  w.T.Rescan()
  Check(w.state().readable == false, "an aura API that errors: unreadable")
  -- a cast whose aura never appears
  local w3 = Start()
  NOW = 9000
  w3.cast("Brannock")
  NOW = NOW + 3; Flush(w3); Fire(w3, "UNIT_AURA", "party1"); Flush(w3)
  Check(w3.state().status == "idle" and w3.state().lastEnd.reason == "not-seen", "a cast whose aura never shows is reported as not seen")
  -- an unreadable event name from a hidden cast target
  local w4 = Start()
  NOW = 9100
  Fire(w4, "UNIT_SPELLCAST_SENT", "player", { secret = true }, "c1", 401859)
  Fire(w4, "UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 401859)
  Check(w4.state().status == "active" and w4.state().recipient == nil, "a hidden target name starts tracking with the recipient unknown, not guessed")
  -- casts of other spells and other units' casts are ignored
  -- a different ID for the same spell is still the prayer, by its name
  local w6 = Start()
  w6.c.C_Spell.GetSpellInfo = function(id) if id == 999001 then return { name = "Prayer of Mending" } end end
  Fire(w6, "UNIT_SPELLCAST_SENT", "player", "Brannock", "c9", 999001)
  Fire(w6, "UNIT_SPELLCAST_SUCCEEDED", "player", "c9", 999001)
  Check(w6.state().status == "active" and w6.T.lastCast.matched and w6.T.lastCast.id == 999001, "a cast with another ID but the spell's name is counted")
  local w5 = Start()
  Fire(w5, "UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 12345)
  Fire(w5, "UNIT_SPELLCAST_SUCCEEDED", "party1", "c3", 401859)
  Check(w5.state().status == "idle", "other spells and other players' casts are ignored")
end

do   -- the cooldown
  local w = Start()
  NOW = 10000
  w.cooldown = { startTime = NOW - 2, duration = 12, isOnGCD = false }
  Fire(w, "SPELL_UPDATE_COOLDOWN")
  local s = w.state()
  Check(s.castable == false and s.castReason == "cooldown" and math.abs(s.cooldownLeft - 10) < 0.01, "cooldown left")
  NOW = NOW + 10.5; Flush(w)
  Check(w.state().castable == true and w.state().cooldown.ready, "ready again")
  w.cooldown = { startTime = { secret = true }, duration = { secret = true } }
  Fire(w, "SPELL_UPDATE_COOLDOWN")
  Check(w.state().castable == nil and w.state().cooldownLeft == nil, "a hidden cooldown is unknown")
  w.cooldown = { startTime = NOW, duration = 1.5 }
  Fire(w, "SPELL_UPDATE_COOLDOWN")
  Check(w.state().castable == true, "the global cooldown alone does not block")
  w.known = false; Fire(w, "SPELLS_CHANGED")
  Check(w.state().castable == false and w.state().castReason == "not-known", "not known")
end

do   -- who it runs for
  local w = Start(function(w) w.class = "WARRIOR" end)
  Check(not w.T.Running() and #w.frames == 0, "a character that is not a Priest registers nothing")
  local w2 = Start(function(w) w.enabled = false end)
  Check(not w2.T.Running(), "off, it registers nothing")
  local w3 = Start()
  w3.enabled = false; w3.T.Refresh()
  Check(not w3.T.Running() and w3.state().status == "unknown", "turned off, it stops and forgets")
  for _, f in ipairs(w3.frames) do for e in pairs(f.events) do Check(false, "event left registered: " .. e) end end
  w3.enabled = true; w3.T.Refresh()
  Check(w3.T.Running(), "turned on again")
end

---------------------------------------------------------------------------
-- 5. The simulation
---------------------------------------------------------------------------
do
  local w = Start()
  local Sim, E = w.R.EchoesSim, w.E
  Check(not E.IsPreview(), "no preview at first")
  local live = w.state()
  Sim.Start()
  Check(E.IsPreview() and w.state().status == "idle" and w.state().cooldown.confidence == "verified", "the preview starts empty")
  w.log = {}
  Check(Sim.Do("cast"), "cast")
  local s = w.state()
  Check(s.status == "active" and s.confidence == "verified" and s.charges == 5 and s.recipient.name == "Elyndra", "simulated cast, confirmed by the same path as live")
  Check(s.cooldown.ready == false and s.castable == false, "simulated cooldown starts")
  Check(Sim.Do("jump") and w.state().charges == 4 and w.state().recipient.name == "Brannock", "jump")
  Check(Sim.Do("consume") and w.state().charges == 3, "consume")
  Check(Sim.Do("recast") and w.state().charges == 5, "recast")
  Check(Sim.Do("hide") and w.state().confidence == "estimated" and w.state().stale, "simulated hidden auras")
  Check(Sim.Do("show") and w.state().confidence == "verified", "simulated visible auras")
  Check(Sim.Do("ready") and w.state().castable == true, "cooldown completes")
  Check(Sim.Do("expire") and w.state().status == "idle" and w.state().lastEnd.type == "expired", "expiry")
  Sim.Do("cast"); Check(Sim.Do("lose") and w.state().lastEnd.type == "lost" and w.state().lastEnd.reason == "died", "the recipient dies")
  Sim.Do("cast")
  for _ = 1, 4 do Sim.Do("consume") end
  Check(w.state().charges == 1, "down to the last charge")
  Check(Sim.Do("final") and w.state().lastEnd.type == "consumed", "the last charge")
  Check(not Sim.Do("jump"), "nothing to jump when nothing is active")
  Check(w.seen():find("cast") and w.seen():find("jump") and w.seen():find("consume") and w.seen():find("replaced") and w.seen():find("degraded")
    and w.seen():find("restored") and w.seen():find("cooldownReady") and w.seen():find("expired") and w.seen():find("lost") and w.seen():find("consumed"), "every kind of event can be seen")
  Check(live.status == "idle" and w.E.live.status == "idle", "the live model is untouched by the simulation")
  Sim.Stop()
  Check(not E.IsPreview() and E.simOffset == 0 and w.state().status == "idle", "stopping returns to the live state")
  -- live events during a preview are not shown
  Sim.Start(); w.log = {}
  w.cast("Brannock")
  Check(#w.log == 0 and w.state().status == "idle", "live events stay out of the preview")
  Sim.Stop()
  Check(w.state().status == "active", "and are there when it ends")
end

---------------------------------------------------------------------------
-- 6. The debug tracker's words
---------------------------------------------------------------------------
do
  local w = Start()
  local D, E, M = w.R.EchoesDisplay, w.E, w.M
  local cfg = { debug = true, visibility = "always", hideIdle = false, unlocked = false }
  local L = D.Lines(w.state(), cfg)
  Check(L.recipient == "No prayer active" and L.state == "Idle | Verified" and L.cooldown == "Cooldown: ready", "idle words")
  NOW = 11000
  w.cast("Brannock")
  L = D.Lines(w.state(), cfg)
  Check(L.recipient == "Brannock" and L.chargeText == "~5/5*" and L.duration == "Ends in ~30s" and L.state == "Active | Estimated", "estimated words say they are estimates")
  Aura(w, "party1", { charges = 4, ends = NOW + 20 }); NOW = NOW + 0.3; Flush(w)
  L = D.Lines(w.state(), cfg)
  Check(L.chargeText == "4/5*" and L.state == "Active | Verified" and L.duration == "Ends in 20s", "verified words do not hedge, except the assumed maximum")
  Check(L.debug:find("source aura") and L.debug:find("readable") and L.debug:find("others 0"), "debug says where it came from")
  Check(D.Lines(w.state(), { debug = false }).debug == nil, "no debug line when not asked")
  w.restricted = true; Fire(w, "PLAYER_REGEN_DISABLED"); Check(E.inCombat == true, "combat is tracked while on")
  L = D.Lines(w.state(), cfg)
  Check(L.state:find("auras hidden") and L.duration:find("~"), "stale words say the auras are hidden")
  -- visibility
  local idle = M.View(M.New(), 0)
  local ready = true
  Check(D.Visible(idle, { visibility = "always" }, false, ready), "always")
  Check(not D.Visible(idle, { visibility = "combat" }, false, ready) and D.Visible(idle, { visibility = "combat" }, true, ready), "only in combat")
  Check(D.Visible(idle, { visibility = "outOfCombat" }, false, ready) and not D.Visible(idle, { visibility = "outOfCombat" }, true, ready), "only out of combat")
  Check(not D.Visible(idle, { visibility = "always", hideIdle = true }, false, ready), "hidden while idle when asked")
  Check(D.Visible(idle, { visibility = "always", hideIdle = true, unlocked = true }, false, ready), "unlocked always shows so it can be moved")
  Check(not D.Visible(idle, { visibility = "always" }, false, false), "not shown when the feature is off")
  E.StartPreview()
  Check(D.Visible(idle, { visibility = "combat", hideIdle = true }, false, ready) and D.Lines(E.GetState(), {}).debug == "SIMULATED", "the preview always shows, and says it is simulated")
  E.StopPreview()
end

if failures > 0 then print(failures .. " FAILED of " .. checks) os.exit(1) end
print("ECHOES OF FAITH TESTS PASSED (" .. checks .. " checks)")
