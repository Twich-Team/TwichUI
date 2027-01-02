-- The Living Forge (experience/, design/Illumination.lua): settings and their precedence, easing and its limits, the
-- context and its delays, presence rules, sound gaps, anchors, pooled effects and the light on a component. The client
-- is a stand-in; how it looks is for the simulator and the game.
local ROOT = arg and arg[0] and (arg[0]:match("^(.*)[/\\]") or ".") .. "/../!!!TwichUI/" or "../!!!TwichUI/"
local checks = 0
local function Check(cond, msg)
  checks = checks + 1
  if not cond then error("FAILED: " .. msg, 2) end
end

local now, timers, events, played = 100, {}, {}, {}
GetTime = function() return now end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
issecretvalue = function(v) return v == "SECRET" end
C_Timer = { After = function(s, fn) timers[#timers + 1] = { at = now + s, fn = fn } end }
local function Wait(seconds)
  now = now + seconds
  local due = timers
  timers = {}
  for _, t in ipairs(due) do if t.at <= now then t.fn() else timers[#timers + 1] = t end end
end
PlaySoundFile = function(path) played[#played + 1] = path end
local world = { combat = false, resting = true, instance = nil, mounted = false, target = false }
UnitAffectingCombat = function() return world.combat end
UnitIsDeadOrGhost = function() return false end
UnitIsGhost = function() return false end
IsMounted = function() return world.mounted end
IsResting = function() return world.resting end
IsInInstance = function() return world.instance ~= nil, world.instance or "none" end
UnitExists = function() return world.target end
IsInGroup = function() return world.group == true end

local function Region()
  local r = { shown = true, scripts = {}, x = 100, y = 100, w = 40, h = 40, alpha = 1 }
  function r:Show() self.shown = true end
  function r:Hide() self.shown = false end
  function r:SetShown(on) self.shown = on end
  function r:IsVisible() return self.shown end
  function r:IsShown() return self.shown end
  function r:SetAlpha(a) self.alpha = a end
  function r:GetCenter() return self.x, self.y end
  function r:GetWidth() return self.w end
  function r:GetHeight() return self.h end
  function r:GetEffectiveScale() return self.scale or 1 end
  function r:SetScript(name, fn) self.scripts[name] = fn end
  function r:CreateTexture() return Region() end
  function r:SetTexture(t) self.texture = t end
  function r:SetBlendMode(blend) self.blend = blend end
  function r:SetPoint(_, _, _, x, y) self.drawX, self.drawY = x, y end
  return setmetatable(r, { __index = function(_, key) if key:find("^Set") or key == "ClearAllPoints" or key == "EnableMouse" then return function() end end end })
end
local made = {}
CreateFrame = function() local f = Region() made[#made + 1] = f return f end
UIParent = Region()

local faults = {}
local R = { PATH = "", Look = { Motion = { Enabled = function() return true end } }, DesignComponents = {},
  DesignTheme = { Asset = function(k) return k end }, Perf = { on = false, Gauge = function() end, Describe = function() end } }
TwichUI = R
function R:On(event, fn) events[event] = events[event] or {} events[event][fn] = true end
function R:Off(event, fn) if events[event] then events[event][fn] = nil end end
function R.Fault(what, err) faults[#faults + 1] = what .. ": " .. tostring(err) end
function R:ResolveSound(name) return name end
R.UIFeedback = { Play = function(e) played[#played + 1] = "ui:" .. e return true end }
local function Fire(event, ...) local list = {} for fn in pairs(events[event] or {}) do list[#list + 1] = fn end
  for _, fn in ipairs(list) do fn(...) end end -- as Core does: no event name
TwichUIDB = { ui = {} }

local function Load(file) assert(loadfile(ROOT .. file))() end
Load("design/Tokens.lua")
R.DesignTheme.Tokens = R.DesignTokens
for _, file in ipairs({ "Config", "Events", "Motion", "Context", "Presence", "Audio", "Anchors", "Assets", "Effects", "Observe" }) do
  Load("experience/" .. file .. ".lua")
end
Load("experience/Recipes.lua")
Load("design/Illumination.lua")
R.Reminders = {}
Load("reminders/Conditions.lua")
Load("reminders/Evaluate.lua")
local X = R.Experience
local M, K, P, A, N, F, V = X.Motion, X.Context, X.Presence, X.Audio, X.Anchors, X.Effects, X.Events

-- settings: defaults cost nothing saved, bad values are refused, accessibility wins over a preset
Check(X.Get("preset") == "refined" and TwichUIDB.ui.experience == nil, "nothing is written for a default")
Check(not X.Set("preset", "loud") and not X.Set("flash", 500) and not X.Set("nope", true), "bad values are refused")
Check(X.Resolve().travel == 4 and X.Set("preset", "cinematic") and X.Resolve().travel == 8, "the preset decides, and a change is seen")
Check(X.Set("reducedMotion", true) and X.Resolve().travel == 0 and X.Resolve().loops == 0 and X.Resolve().particles == 0,
  "reduced motion wins over the richest preset")
X.Set("reducedMotion", false)
X.Set("decorative", false)
Check(X.Resolve().particles == 0 and X.Resolve().illumination > 0, "no decoration still lights what you touch")
X.Set("decorative", true)
Check(X.ModuleSet("actionbars", "illumination", false) and X.Resolve("actionbars").illumination == 0
  and X.Resolve().illumination > 0, "a module's switch is its own")
X.ModuleSet("actionbars", "illumination", true)
Check(TwichUIDB.ui.experience.modules == nil, "turning it back on leaves nothing behind")
X.Set("preset", "refined")

-- motion
local owner, got, ends = {}, {}, {}
local function Apply(_, v) got[#got + 1] = v end
M.Play(owner, "light", { from = 0, to = 1, duration = 0.2, apply = Apply, done = function(_, ok) ends[#ends + 1] = ok end })
Check(M.Count() == 1 and made[#made].scripts.OnUpdate, "one driver while something moves")
M.Advance(0.1)
Check(got[#got] > 0 and got[#got] < 1, "it eases")
Check(not M.Play(owner, "light", { rank = M.RANK.decorative, apply = Apply }), "a lower rank can't take the channel")
M.Play(owner, "light", { rank = M.RANK.warning, from = 1, to = 0, duration = 0.1, apply = Apply })
Check(ends[1] == false and M.Count() == 1, "a replaced tween is told it did not finish")
M.Advance(1)
local driver
for _, f in ipairs(made) do if f.scripts.OnUpdate ~= nil then driver = f end end
Check(M.Count() == 0 and got[#got] == 0 and not driver, "it ends where it was going and the driver stops")
local order = {}
M.Sequence(owner, "s", { { duration = 0.1, apply = function() end, done = function() order[#order + 1] = 1 end },
  { duration = 0.1, apply = function() end, done = function() order[#order + 1] = 2 end } })
M.Advance(1)
Check(order[1] == 1 and order[2] == 2, "a sequence runs in order")
local hidden = { IsVisible = function() return false end }
local last
M.Play(hidden, "a", { to = 1, duration = 5, apply = function(_, v) last = v end })
M.Advance(0.1)
Check(M.Count() == 0 and last == 1, "out of sight it is simply where it was going")
X.Set("preset", "competitive")
Check(M.Play({}, "loop", { loop = true, apply = function() end }) and not M.Play({}, "loop", { loop = true, apply = function() end }),
  "loops are budgeted")
M.StopAll()
X.Set("preset", "refined")
X.Set("reducedMotion", true)
last = nil
M.Play({}, "m", { to = 7, duration = 1, moves = true, apply = function(_, v) last = v end })
Check(last == 7 and M.Count() == 0, "with reduced motion nothing travels")
X.Set("reducedMotion", false)

-- context
Check(next(events) == nil, "nothing is listened to until somebody asks")
local seen = {}
K.Listen("test", function(state) seen[#seen + 1] = state.presentation end)
Check(seen[1] == "sanctuary", "the first answer is immediate")
world.combat = true
Fire("PLAYER_REGEN_DISABLED")
Check(seen[#seen] == "battle", "combat counts at once")
world.combat = false
Fire("PLAYER_REGEN_ENABLED")
Check(seen[#seen] == "battle", "leaving combat waits")
world.combat = true
Fire("PLAYER_REGEN_DISABLED")
Wait(5)
Check(seen[#seen] == "battle" and #seen == 2, "a new fight cancels the wait, with no flicker")
world.combat = false
Fire("PLAYER_REGEN_ENABLED")
Wait(K.LEAVE_COMBAT)
Check(seen[#seen] == "sanctuary", "then it settles")
world.resting, world.instance = false, "party"
local before = #seen
Fire("ZONE_CHANGED_NEW_AREA")
Fire("PLAYER_ENTERING_WORLD")
Wait(K.SETTLE)
Check(seen[#seen] == "delve" and #seen == before + 1, "several events make one change")
world.instance = nil
Fire("ZONE_CHANGED_NEW_AREA")
Wait(K.SETTLE)
Check(seen[#seen] == "adventure", "the open world")
before = #seen
world.group = true
Fire("GROUP_ROSTER_UPDATE")
Wait(K.SETTLE)
Check(#seen == before + 1 and K.State().group == true, "group rules refresh without changing the environment")
before = #seen
world.mounted = true
Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
Wait(K.SETTLE)
Check(#seen == before + 1 and K.State().mounted == true, "mounted rules refresh without changing the environment")
K.Forget("test")
for event, list in pairs(events) do Check(next(list) == nil, "forgetting the last listener leaves " .. event) end

-- presence: the rules are the reminders' own player conditions
local policy = { mode = "living", full = 1, rest = 0, quiet = 0.3, primary = false }
local function Alpha(facts, live) live = live or {} live.facts = facts return P.Alpha(policy, live) end
Check(Alpha({ resting = true, place = "none" }) == 0.3, "resting is quiet")
Check(math.abs(Alpha({ resting = false, place = "none" }) - 0.65) < 1e-9, "exploring is between")
Check(Alpha({ resting = false, place = "dungeon" }) == 1 and Alpha({ resting = true, combat = true }, { combat = true }) == 1, "a dungeon or a fight shows it")
Check(Alpha({ resting = true, target = true }) == 1, "so does a target")
Check(Alpha({ resting = true }, { over = true }) == 1 and Alpha({ resting = true }, { held = true }) == 1, "and the pointer, or an item carried")
Check(Alpha({}) == 1, "what the game has not said never hides a bar")
policy.primary = true
Check(Alpha({ resting = false, place = "none" }) == 1, "the main bar stays while exploring")
Check(P.Alpha({ mode = "combat", full = 1, rest = 0.2 }, { combat = false }) == 0.2 and P.Alpha({ mode = "never", full = 0.9, rest = 0 }, {}) == 0.9,
  "the older choices answer as before")

-- sound
A.Reset() played = {}
TwichUITestSounds = played
Check(A.Play("proc", "x") and not A.Play("proc", "x") and #played == 1, "a category keeps its gap")
Check(not A.Play("ready", "none") and A.Play("click") and played[2] == "ui:select", "silence is silence, and clicks stay the interface's")
now = now + 10
X.Set("preset", "competitive")
Check(not A.Play("ready", "x") and A.Play("warning", "x"), "Competitive keeps only what tells you something")
X.Set("preset", "refined")
X.Set("sounds", false)
now = now + 10
Check(not A.Play("warning", "x"), "sounds off is off")
X.Set("sounds", true)

-- events
local heard
V.On("ability.ready", function(p) heard = p.component end)
Check(V.Emit("ability.ready", { component = "bar1.1", charge = false }) and heard == "bar1.1", "an event reaches its listener")
Check(not V.Emit("ability.cast", {}) and not V.Emit("ability.ready", { component = 3 })
  and not V.Emit("ability.ready", { secret = "x" }), "unknown names and fields are refused")

-- anchors
local bag, gold = Region(), Region()
gold.x, gold.y, gold.scale = 200, 50, 2
Check(N.Register("datatext.bags", { owner = "bar", frame = bag }) and N.Register("datatext.gold", { owner = "bar", frame = gold })
  and not N.Register("no good!", { frame = bag }), "stable ids only")
local at = N.Resolve("datatext.gold")
Check(at.x == 400 and at.y == 100 and at.width == 80, "coordinates are the screen's, whatever the frame's scale")
bag.shown = false
local nothing, why = N.Resolve("datatext.bags")
Check(not nothing and why == "hidden", "a hidden destination is not one")
local found, id = N.First({ "datatext.bags", "datatext.gold" })
Check(found and id == "datatext.gold", "a fallback chain")
N.Register("datatext.gold", { owner = "bar", frame = bag })
Check(not N.Resolve("datatext.gold"), "registering again replaces")

-- effects
N.Register("a", { owner = "t", frame = Region() })
local arrived
local function Spark(extra)
  local o = { from = "a", to = "a", unit = 40 }
  for k, v in pairs(extra or {}) do o[k] = v end
  return F.Play("spark", o)
end
Check(Spark({ to = "datatext.bags" }) == nil and F.Stats().inUse == 0, "nowhere to go draws nothing")
local handle = Spark({ to = "datatext.bags", fallback = { "a" }, onArrive = function(to) arrived = to end })
Check(handle and F.Stats().inUse == 6, "a sprite, its trail and the light where it lands")
M.Advance(3)
Check(arrived == "a" and F.Stats().inUse == 0 and F.Stats().made <= 6, "it arrives and returns to the pool")
local count = 0
for _ = 1, 20 do if Spark() then count = count + 1 end end
Check(count == X.Resolve().travel and F.Stats().budget > 0, "the budget holds")
F.CancelAll()
Check(F.Stats().inUse == 0 and M.Count() == 0, "cancelling leaves nothing")
local madeBefore = F.Stats().made
Spark()
Check(F.Stats().made == madeBefore, "the pool is reused")
X.Set("preset", "competitive")
Check(F.Stats().inUse == 0, "a changed setting clears what was in flight")
arrived = nil
Check(Spark({ onArrive = function() arrived = true end }) == nil and arrived, "with no travel the destination still answers")
M.StopAll() F.CancelAll()
X.Set("preset", "refined")

-- recipes: layers on one tween, from the same pool, within the budget, cancellable, chainable
N.Register("r.one", { owner = "t", frame = Region() })
N.Register("r.two", { owner = "t", frame = Region() })
N.Register("r.three", { owner = "t", frame = Region() })
for _, id in ipairs(F.ORDER) do Check(#F.RECIPES[id].layers > 0 and F.RECIPES[id].name, id .. " is a named recipe") end
local landed, finished, started = {}, 0, 0
local h = F.Play("coins", { from = "r.one", to = "r.two", onStart = function() started = started + 1 end,
  onArrive = function(at) landed[#landed + 1] = at end, onDone = function() finished = finished + 1 end })
Check(h and started == 1 and F.Stats().inUse == #h.textures, "a recipe takes pooled sprites")
F.Pause(h, true) M.Advance(5)
Check(finished == 0, "paused, it waits")
F.Pause(h, false) M.Advance(5)
Check(finished == 1 and #landed == 1 and landed[1] == "r.two" and F.Stats().inUse == 0, "it lands once and gives everything back")
h = F.Play("orb", { from = "r.one", to = "r.two", chain = { "r.three" }, onArrive = function(at) landed[#landed + 1] = at end })
M.Advance(1.2) M.Advance(3)
Check(landed[#landed] == "r.three" and F.Stats().inUse == 0, "a chain carries on to the next anchor")
h = F.Play("ability", { at = "r.one", key = "k" })
local second = F.Play("ability", { at = "r.one", key = "k" })
Check(second and F.Stats().inUse == #second.textures, "the same key interrupts the one before")
F.Cancel(second)
Check(F.Stats().inUse == 0, "cancelled, nothing is left out")
local played = 0
for _ = 1, 20 do if F.Play("ready.sparks", { at = "r.one" }) then played = played + 1 end end
Check(played > 0 and played < 20 and F.Particles() <= X.Resolve().particles, "many at once stay within the preset's particles")
F.CancelAll()
-- moving destinations, sequences, owners, sprite sheets, layer choice, sound cues
local S = X.Assets
local target = Region()
N.Register("r.move", { owner = "t", frame = target })
h = F.Play("orb", { from = "r.one", to = "r.move", unit = 40 })
M.Advance(0.2)
target.x = 700
M.Advance(0.2)
Check(h.to.x == 700, "a destination that moves takes the effect with it")
F.Cancel(h)
h = F.Play("orb", { from = "r.one", to = "r.move", unit = 40, follow = false })
target.x = 300
M.Advance(0.2)
Check(h.to.x == 700, "unless following is turned off")
F.CancelAll()
local order = {}
local seq = F.Sequence({ { "ready.flare", { at = "r.one", onDone = function() order[#order + 1] = 1 end } },
  { "ready.sparks", { at = "r.one", onDone = function() order[#order + 1] = 2 end } } })
M.Advance(0.6) M.Advance(1)
Check(order[1] == 1 and order[2] == 2 and F.Stats().inUse == 0, "a sequence plays one after the other")
seq = F.Sequence({ { "ready.flare", { at = "r.one" } }, { "ready.sparks", { at = "r.one" } } })
F.Cancel(seq) M.Advance(3)
Check(F.Stats().inUse == 0 and M.Count() == 0, "a cancelled sequence goes no further")
F.Play("ability", { at = "r.one", owner = "mine" })
F.Play("ready.flare", { at = "r.two", owner = "theirs" })
F.CancelOwner("mine")
Check(F.Stats().inUse == 3, "an owner takes away only its own")
F.CancelAll()
h = F.Play("ability", { at = "r.one", without = { [3] = true, [4] = true } })
Check(#h.textures == 2, "layers can be left out")
F.CancelAll()
Check(S.Define("later", { status = "missing", fallback = "glow" }) and S.Get("later") == S.LIST.glow,
  "a missing picture draws its fallback")
Check(S.Define("flip", { file = "Interface\\x", width = 512, height = 64, status = "provisional",
  sheet = { columns = 8, rows = 1, fps = 16 } }) and not S.Define("bad", { status = "nope" }), "assets are checked")
local l, r = S.Coords(S.LIST.flip.sheet, 9)
Check(l == 0.125 and r == 0.25, "frames wrap round the sheet")
Check(S.Frame(S.LIST.flip.sheet, 0.5, 1) == 0 and S.Frame(S.LIST.flip.sheet, 0.25, 1) == 4
  and S.Frame(S.LIST.flip.sheet, 0.5, 1, 1.25) == 5, "paced by its own speed, or by turns in the sprite's life")
h = F.Play("coins", { from = "r.one", to = "r.two", unit = 40, art = { coin = "flip" } })
Check(h.sprites[1].sheet == S.LIST.flip.sheet, "swapped art brings its sheet")
M.Advance(0.3)
Check(h.sprites[1].frame ~= nil, "and it animates")
F.CancelAll()
A.Reset()
local function Heard() return TwichUITestSounds end
local heardBefore = #Heard()
F.Play("coins", { from = "r.one", to = "r.two", unit = 40 })
M.Advance(0.3)
Check(#Heard() == heardBefore, "no sound before the coins land")
M.Advance(3)
Check(Heard()[#Heard()] == "ui:confirm", "one cue as they land")
heardBefore = #Heard()
F.Play("coins", { from = "r.one", to = "r.two", unit = 40, silent = true })
M.Advance(3)
Check(#Heard() == heardBefore, "silent when asked")
for _, rid in ipairs(F.ORDER) do
  for _, layer in ipairs(F.RECIPES[rid].layers) do Check(S.Get(layer.art), rid .. " has art for " .. layer.art) end
  local sprites = F.Cost(rid)
  Check(sprites > 0 and F.RECIPES[rid].description and F.RECIPES[rid].status ~= "approved", rid .. " is described, and unapproved")
end
Check(#F.StandIn("coins") == 0, "supplied art is no stand-in")
S.LIST.coin.status = "provisional"
Check(F.StandIn("coins")[1] == "coin" and #F.StandIn("coins") == 1, "stand-in art is named")
S.LIST.coin.status = "candidate"
local last
M.Number(Region(), "count", 0, 40, 0.2, function(v) last = v end)
M.Advance(1)
Check(last == 40, "a number counts to its end")

X.Set("reducedMotion", true)
Check(F.Play("ready.sparks", { at = "r.one" }) == nil and F.Stats().inUse == 0, "reduced motion throws nothing")
X.Set("reducedMotion", false)
F.CancelAll()

-- light on a component
local C = R.DesignComponents
local host = Region()
local light = C.Illumination(host, host)
Check(C.IlluminationCount() == 0, "nothing is made until something lights")
light:SetState("hover", 0.1)
M.Advance(1)
Check(C.IlluminationCount() == 1 and light.over.shown and light.over.texture:find("glow_iron_warm", 1, true), "hover warms the trim itself")
Check(math.abs(light.over.alpha - C.LIGHT_STATES.hover.mix) < 1e-6, "as far as the state says")
light:SetState("selected", 0.1)
M.Advance(1)
Check(light.over.texture:find("forged", 1, true) and not light.under.shown, "checked is muted blue, and the bronze is gone")
light:Flash("ready")
M.Advance(2)
Check(light:GetState() == "selected" and light.over.texture:find("forged", 1, true), "a flash comes back")
light:SetState("dormant", 0.1)
M.Advance(1)
Check(not light.over.shown, "resting is the trim as it was")
light:Flash("pressed")
M.Advance(0.02)
light:Snap("dormant")
M.Advance(1)
Check(light:GetState() == "dormant" and light.mix == 0 and not light.over.shown, "a button hidden mid-press comes back unlit")
light:SetState("hover", 0.1)
M.Advance(1)
light:SetLook("brass")
Check(light.over.texture:find("glow_brass_warm", 1, true), "each trim has its own")
light:SetLook("brass", "broad")
Check(light.over.texture:find("glow_brass_warm_b", 1, true) and C.TrimArt("iron", "medium"):find("trim_iron_m", 1, true)
    and not C.TrimArt("iron", "slim"), "a broader border has its own pictures, the slim one stays the approved art")
light:SetLook("brass", "broad", "spellcraft")
Check(light.over.texture == C.TrimArt("brass", "broad", "spellcraft", "warm")
    and light.over.texture == "Light/Spellcraft/brass_broad_warm", "candidate illumination follows the selected material and weight")
light:Kindle("SECRET")
light:SetLook("brass", "broad", "spellcraft-refined")
Check(light.over.texture == "Light/Spellcraft/Refined/brass_broad_warm" and light.kindled.texture == light.over.texture
    and light.kindled.alpha == "SECRET", "refinement switches an in-flight warm layer without reading or resetting its alpha")
light:SetLook("brass", "broad", "spellcraft-r3")
Check(light.over.texture == "Light/Spellcraft/R3/brass_broad_warm" and light.kindled.texture == light.over.texture
    and light.kindled.alpha == "SECRET", "R3 recolors the same warm layer with the original native alpha")
light:SetLook("brass", "broad")
Check(light.over.texture:find("glow_brass_warm_b", 1, true), "restoring the approved variant also restores its illumination")
light:Kindle(nil)
for _, kind in ipairs({ "iron", "brass", "minimal", "active" }) do
    for _, weight in ipairs({ "medium", "broad" }) do
        local path = C.TrimArt(kind, weight):match("media\\.*"):gsub("\\", "/")
        local file = io.open(ROOT .. path, "rb")
        Check(file, "ships " .. path)
        if file then file:close() end
    end
end
light:SetLook("brass", "slim")
light:SetLook("none")
Check(not light.over.shown, "no trim, no glow")
light:SetLook("iron")
X.Set("flash", 0)
Check(not light:Flash("ready"), "flashing can be taken away")
X.Set("illumination", 0)
light:Refresh()
Check(not light.over.shown, "and so can the glow")
X.Set("illumination", 100) X.Set("flash", 100)
for _, name in ipairs(C.LIGHT_ORDER) do Check(C.LIGHT_STATES[name] and C.LIGHT_STATES[name].mix, name .. " is defined") end

-- the bars: cold on its own cooldown, warmed by the client's hidden time left, flashing when ready
local button = Region()
button.icon, button.twichSocket, button.metal = Region(), Region(), nil
function button.twichSocket:SetVertexColor(r) button.metal = r end
function button:GetChecked() return false end
function button:HookScript() end
local record = { id = "bar1.1", bar = "bar1", button = button }
local look = { frame = "iron", trimWeight = "medium", light = true, cooldownLight = true }
R.ActionBars = { Values = function() return look end, Get = function(_, key) return look[key] end, OnChange = function() end }
R.ActionButtons = { Of = function() return record end, Each = function(fn) fn(record) end, Slot = function() return 1 end,
  OnChange = function() end }
R.ActionBarFrames = { headers = {} }
local evaluated, ticking, refuses = 0, nil, false
C_Timer.NewTicker = function(_, fn) ticking = fn return { Cancel = function() ticking = nil end } end
Enum = { LuaCurveType = { Linear = 0 } }
C_CurveUtil = { CreateCurve = function() return { SetType = function() end, AddPoint = function() end } end }
C_ActionBar = { GetActionCooldownDuration = function() return { EvaluateRemainingDuration = function()
  if refuses then error("not allowed") end
  evaluated = evaluated + 1
  return "SECRET" end } end }
Load("actionbars/Light.lua")
local G = R.ActionBarLight
X.Set("context", false)
G.Start()
G.Cooling(record, true)
M.Advance(1)
Check(math.abs(button.metal - G.COLD[1]) < 0.01 and ticking, "on cooldown the metal goes cold")
ticking()
Check(evaluated == 1, "the client's own time left drives the warm-up")
G.Cooling(record, false)
M.Advance(1)
Check(button.metal > 0.9 and not ticking, "ready: warm metal again, and nothing left ticking")
refuses = true
G.Cooling(record, true)
ticking()
Check(not ticking, "a client that will not say stays cold, and is not asked again")
G.Cooling(record, false, true)
look.cooldownLight = false
G.Cooling(record, true, true)
Check(button.metal > 0.7, "switched off, a cooldown changes nothing")

local create, wedge = CreateFrame, nil
local locked, restricted, assigned = false, false, 0
InCombatLockdown = function() return locked end
C_Secrets = { ShouldActionCooldownBeSecret = function() return restricted end }
local opaque = setmetatable({}, { __index = function() error("the rim must not inspect timing") end })
C_ActionBar.GetActionCooldownDuration = function(slot, ignoreGCD)
  Check(slot == 1 and ignoreGCD, "only the own cooldown duration is supplied")
  return opaque
end
CreateFrame = function(kind, ...)
  local frame = create(kind, ...)
  if kind == "Cooldown" then
    wedge = frame
    function frame:SetAllPoints(region) self.anchor = region end
    function frame:SetSwipeTexture(art) self.swipeArt = art end
    function frame:SetReverse(on) self.reverse = on end
    function frame:SetCooldownFromDurationObject(object)
      Check(not locked and not restricted and object == opaque, "only the native widget gets the untouched duration object")
      assigned = assigned + 1
    end
    function frame:Clear() Check(not locked, "clearing the timer is also gated outside combat") end
  end
  return frame
end
button.twichSocketVariant = "spellcraft-r3"
look.cooldownAwakening = true
G.Cooling(record, true, true)
Check(assigned == 1 and G.Snapshot().nativeSweeps == 1 and G.Snapshot().warming == 0, "the opt-in native swipe needs no shared warming tick")
Check(wedge.anchor == button.twichSocket and wedge.reverse and wedge.swipeArt:find("iron_medium_warm", 1, true)
  and button.twichSocket.texture:find("iron_medium_cold", 1, true), "the matching warm texture covers the original cold rim, in the approved direction")
locked = true
look.cooldownLight = true
G.Cooling(record, true, true)
Check(assigned == 1 and not wedge.shown and button.twichSocket.texture:find("iron_medium_neutral", 1, true)
  and button.metal == G.COLD[1], "entering combat hides the protected presentation and retains the whole-rim fallback")
locked, restricted = false, true
G.Cooling(record, true, true)
Check(assigned == 1 and not wedge.shown, "a restricted action cannot bind a custom rim timer")
G.Stop()
CreateFrame = create

-- Imbuement previews freeze the production draw path and release the same bounded pool.
do
  local assignment, intensity = { recipe = "fire", trigger = "ready" }, 1
  local contentChanged, layoutChanged, settingChanged
  R.ActionButtons.OnChange = function(fn) contentChanged = fn end
  R.ActionBars.OnChange = function(fn) layoutChanged = fn end
  R.SpellcraftConfig = { Get = function(id) if id == 42 then return assignment end end,
    Intensity = function() return intensity end, OnChange = function(fn) settingChanged = fn end }
  R.ActionButtons.live = true
  R.ActionButtons.DirectSpell = function(slot) if slot == 1 then return 42 end end
  function button:GetEffectiveAlpha() return 1 end
  N.Register("actionbar.button." .. record.id, { frame = button })
  Load("experience/Spellcraft.lua")
  Load("actionbars/Imbuement.lua")
  local W, held, used = R.Spellcraft, {}, {}
  local durations = { holy = .62, fire = .50, frost = .52, shadow = .78, nature = .72, arcane = .60, blood = .54, poison = .78 }
  local blends = { smoke_wisp_a = "BLEND", smoke_wisp_b = "BLEND", vapor_cloud = "BLEND", venom_droplet = "BLEND" }
  for i, choice in ipairs(W.Recipes) do
    held[i] = assert(W.Preview(Region(), choice.id, i, 1, { time = choice.peak }))
    local stable = held[i].textures[1]
    Check(stable.alpha > .5 and stable.texture:find("corner_bloom.tga", 1, true), "the socket gathers light")
    Check(stable.blend == "BLEND", "colored rim retains its tint on a bright background")
    Check(choice.recipe == "spellcraft." .. choice.id and math.abs(choice.duration - durations[choice.id]) < .00001,
      "stable assignment and authored duration")
    local origins = {}
    for j, sprite in ipairs(held[i].sprites) do
      local layer, texture = sprite.layer, sprite.texture
      local name = layer.art:match("^spellcraft%.effects%.([%w_]+)$")
      Check(name and not name:find("accent") and texture.alpha > 0, "only independent energy textures at release")
      local spec = X.Assets.Get(layer.art)
      Check(spec.tint and spec.blend == (blends[name] or "ADD") and texture.blend == (layer.blend or spec.blend),
        "source blend and per-layer overrides reach the shared pool")
      Check((j <= 2 and not layer.moves) or (j > 2 and layer.moves), "only stationary light survives reduced motion")
      if j <= 2 then
        Check(name == "corner_bloom" and math.max(unpack(layer.stretch)) >= .78
          and math.min(unpack(layer.stretch)) <= .34, "feather the lip without covering the icon")
      end
      if layer.particle then
        local x, y = layer.move[1], layer.move[2]
        Check(math.max(math.abs(x), math.abs(y)) >= .42, "particles originate near the lip")
        origins[math.abs(x) > math.abs(y) and "side" or y > 0 and "top" or "bottom"] = true
      end
      if not used[name] then
        local file = assert(io.open(ROOT .. spec.file:gsub("\\", "/"), "rb"))
        local bytes = file:read("*a")
        file:close()
        local n = spec.width
        Check((n == 32 or n == 64 or n == 128) and n == spec.height and #bytes == 18 + n * n * 4
          and bytes:byte(3) == 2 and bytes:byte(13) == n and bytes:byte(15) == n
          and bytes:byte(17) == 32 and bytes:byte(18) == 40, "BGRA with eight alpha bits, top origin")
        used[name] = true
      end
    end
    local first = next(origins)
    Check(first and next(origins, first), choice.id .. " has multiple particle edges")
  end
  local sprites, firstAlpha = F.Stats().inUse, held[1].textures[1].alpha
  M.Advance(1)
  local usedCount = 0
  for _ in pairs(used) do usedCount = usedCount + 1 end
  Check(usedCount == 14 and sprites == 55 and F.Particles() == 22, "all supplied art fits the Refined gallery")
  Check(#held == 8 and sprites <= X.HARD_LIMIT and F.Particles() <= 24 and F.Stats().inUse == sprites
    and M.Count() == 0 and held[1].textures[1].alpha == firstAlpha, "all eight fixed phases hold within one pool without a ticker")
  for i = 1, #held do W.StopPreview(i) end
  local reduced = assert(W.Preview(button, "arcane", button, 1, { time = .2, reduced = true }))
  Check(#reduced.textures == 2 and reduced.particles == 0, "reduced motion keeps only the two fixed edge lights")
  F.CancelAll()
  Check(not N.Has("spellcraft.preview.9") and F.Stats().inUse == 0, "cancelling a still releases its texture and anchor")
  Check(not W.Preview(button, "blood", button, 0) and not W.Cue(record, "charge"), "zero-preview intensity and mismatched triggers stay quiet")
  -- Probe actual shared Draw output on translated and scaled cells. A common
  -- center must preserve the independent rim coordinates of each sprite.
  for _, size in ipairs({ 28, 32, 40, 70 }) do
    local cell = Region()
    cell.w, cell.h, cell.x, cell.y, cell.scale = size, size, 320, 175, size == 28 and .8 or 1.2
    for _, choice in ipairs(W.Recipes) do
      local sample = assert(W.Preview(cell, choice.id, cell, 1, { time = choice.peak }))
      local left, right, low, high = 1, -1, 1, -1
      for i, sprite in ipairs(sample.sprites) do
        local texture, move = sprite.texture, sprite.layer.move
        local x = (texture.drawX / cell.scale - cell.x) / size
        local y = (texture.drawY / cell.scale - cell.y) / size
        if i <= 2 then
          Check(math.abs(x - move[1]) < .001 and math.abs(y - move[2]) < .001 and texture.alpha > .3,
            "registered center preserves both physical edge offsets")
        elseif sprite.layer.particle then
          left, right = math.min(left, x), math.max(right, x)
          low, high = math.min(low, y), math.max(high, y)
        end
      end
      Check(math.max(right - left, high - low) > .32, choice.id .. " separates particles at actual scale")
      W.StopPreview(cell)
    end
  end
  button.twichAwakeningRest = "neutral"
  local protected = assert(W.Preview(button, "fire", button, 1, { time = .23 }))
  Check(protected.intensity == .5 and #protected.textures == 5, "Awakening preview preserves the rim")
  W.StopPreview(button)
  button.twichAwakeningRest = nil
  R.BarGlowDraw = { WinnerOf = function(frame) if frame == button then return "procs" end end }
  protected = assert(W.Preview(button, "fire", button, 1, { time = .23 }))
  Check(protected.intensity == .5 and #protected.textures == 5, "proc preview reserves both edge lights")
  W.StopPreview(button)
  R.BarGlowDraw = nil
  Check(W.Cue(record, "ready", true) and F.Stats().inUse == 5, "functional rim takes priority on live cues")
  W.Clear(record)
  local madeAtPeak = F.Stats().made
  for _, choice in ipairs(W.Recipes) do
    for _, percent in ipairs({ 0, 16, 32, 46, 60, 76, 91, 100 }) do
      local handle = assert(W.Preview(button, choice.id, button, 1, { time = choice.duration * percent / 100 }))
      local visible = 0
      for _, t in ipairs(handle.textures) do
        if t.alpha > .0001 then
          visible = visible + 1
          local dx, dy = (t.drawX - handle.from.x) / handle.unit, (t.drawY - handle.from.y) / handle.unit
          Check(math.abs(dx) <= .56 and math.abs(dy) <= .69 and math.max(math.abs(dx), math.abs(dy)) > .35
            and dx < .28, "sprite centers stay at the owning rim, clear of the center and right-side text")
        end
      end
      Check((visible == 0) == (percent == 0 or percent == 100), "dark endpoints and visible intermediate phases")
    end
    W.StopPreview(button)
    local live = assert(W.Preview(button, choice.id, button, 1))
    M.Advance(choice.peak)
    Check(live.textures[1].alpha > .5, "shared animation reaches release")
    local release = {}
    for i, texture in ipairs(live.textures) do release[i] = { texture.drawX, texture.drawY } end
    M.Advance(.08)
    local shifted = 0
    for i, texture in ipairs(live.textures) do
      if texture.alpha > 0 and (texture.drawX ~= release[i][1] or texture.drawY ~= release[i][2]) then
        Check(i > 2, "gather light stays on the socket")
        shifted = shifted + 1
      end
    end
    Check(shifted >= 2, choice.id .. " releases multiple moving sprites on the shared clock")
    M.Advance(1)
    Check(F.Stats().inUse == 0 and M.Count() == 0, "animation releases everything")
  end
  Check(F.Stats().made == madeAtPeak, "replays reuse the pool")
  X.Set("particles", 10)
  local thin = assert(W.Preview(button, "fire", button, 1))
  Check(thin.particles == 2 and F.Particles() == X.Resolve().particles, "single-particle layers respect remaining capacity")
  Check(not W.Preview(button, "nature", record, 1), "another burst yields at capacity")
  X.Set("particles", 100)
  X.Set("preset", "competitive")
  Check(not W.Cue(record, "ready") and not W.Preview(button, "fire"), "competitive leaves functional feedback alone")
  X.Set("preset", "refined")
  X.Set("reducedMotion", true)
  Check(not W.Cue(record, "ready", true) and F.Stats().inUse == 0, "reduced motion leaves a busy rim alone")
  Check(W.Cue(record, "ready") and F.Stats().inUse == 2 and F.Particles() == 0, "reduced live burst")
  M.Advance(.13)
  Check(F.Stats().inUse == 0, "brief reduced light ends")
  X.Set("reducedMotion", false)
  for _, invalidate in ipairs({
    function() contentChanged("content", record) end, function() contentChanged("gone") end,
    function() layoutChanged("position", record.bar) end, settingChanged,
  }) do
    Check(W.Cue(record, "ready"), "new signal after reset")
    invalidate()
    Check(F.Stats().inUse == 0 and M.Count() == 0, "invalidation clears the shared handle")
  end
  X.Set("preset", "cinematic")
  for i = 1, 30 do W.Preview(Region(), "fire", i, 1) end
  Check(F.Stats().inUse == X.HARD_LIMIT and F.Stats().misses > 0, "Cinematic reaches but never exceeds pool capacity")
  X.Set("preset", "refined")
  Check(F.Stats().free == X.HARD_LIMIT and F.Running() == 0, "preset change releases every handle")
  R.TestLab = {}
  Load("../TwichUI_TestLab/SpellcraftBefore.lua")
  for _, choice in ipairs(W.Recipes) do
    local old = R.TestLab.SpellcraftBefore[choice.id]
    local reference = assert(W.Preview(button, old, button, 1, { time = old.peak }))
    Check(reference.textures[1].texture:find("TwichUI_TestLab", 1, true) and
      reference.textures[1].texture:find(choice.id .. "_accent.tga", 1, true), "matching before artwork lives in Test Lab")
    W.StopPreview(button)
  end
  local starts = M.stats.started
  for _ = 1, 50 do Check(W.Cue(record, "ready"), "verified notification handled") end
  Check(M.stats.started == starts + 1, "rapid duplicates cannot continually restart a burst")
  Check(F.Running() == 1 and M.Count() == 1, "rapid events keep one recipe on one button")
  M.Advance(1)
  intensity = 0
  Check(not W.Cue(record, "ready") and F.Stats().inUse == 0 and M.Count() == 0, "finished and disabled effects leave the pool idle")
  W.Clear(record)
end

-- the Studio's Layers tab asks its shared controls only for what they have (the client errors on anything else)
do
  local function Only(...)
    local o = {}
    for _, name in ipairs({ "SetPoint", ... }) do o[name] = function() end end
    return o
  end
  local function Control() return Only("SetValue", "SetShown") end
  R.DesignComponents.Dropdown = Control
  R.TestLab = { LivingForge = { pages = {}, kit = {
    UI = { Panel = Region, Fill = Region, Frame = Region, Context = function() end },
    Label = function() return Only("SetText", "SetShown", "SetHeight") end,
    Button = Control, Toggle = Control, Still = function() end } } }
  assert(loadfile(ROOT .. "../TwichUI_TestLab/LivingForgeLayers.lua"))()
  local page = Region()
  page.HookScript = function() end
  R.TestLab.LivingForge.pages.layers(page)
  page.refresh()
  Check(true, "the Layers tab refreshes")
  F.CancelAll()
end

do
  local owner, other = {}, {}
  local latest, finished = nil, 0
  local function Draw(phase) latest = phase end
  local function Done() finished = finished + 1 end
  local forge = "databars.obsidian.awakening2"
  Check(F.Cost(forge) == 6, "two crossfade slots per shaped piece")
  local phase = F.ObsidianState(.135)
  Check(math.abs(phase.mix - .5) < .001 and not phase.previous.center and phase.following.center,
    "the center fades from transparent between the first two maps")
  Check(not F.ObsidianState(.23).incoming and F.ObsidianState(.25).incoming, "Obsidian reading exchange")
  Check(F.ObsidianState(.42).reading == 1 and not F.ObsidianState(.42).following.shoulder_left, "resolve on center only")
  assert(F.Play(forge, { owner = owner, preview = true, previewTime = .345, surface = Draw, onDone = Done }))
  Check(latest.time == .345 and latest.mix == 1 and M.Count() == 0, "held pulse has no motion driver")
  F.CancelOwner(owner)
  Check(finished == 1 and F.Running() == 0, "held pulse releases its surface on interruption")
  finished = 0
  local ember = "databars.living-ember.v1"
  local sprites, motes, duration = F.Cost(ember)
  Check(sprites == 26 and motes == 9 and duration == 1.2, "Living Ember has an explicit sprite and particle budget")
  local hot = F.LivingEmberState(.46)
  Check(math.abs(hot.mix - .5) < .00001 and hot.previous.heat.center and hot.following.magic.center,
    "heat and magic interpolate independently at the convergence")
  Check(not F.LivingEmberState(.319).incoming and F.LivingEmberState(.320).incoming
    and F.LivingEmberState(.470).reading == 1, "Living Ember exchanges the reading during ignition")
  local fixture = CreateFrame("Frame")
  assert(F.Play(ember, { owner = owner, preview = true, previewTime = .5, onDone = Done,
      surface = function(state, _, handle)
          local art = F.SurfaceTexture(handle, fixture, 1, state.following.heat.center, 3)
          Check(art and F.Stats().inUse == 1 and handle.particles == 9, "Living Ember uses the shared texture pool")
      end }))
  F.CancelOwner(owner)
  Check(F.Stats().inUse == 0 and finished == 1 and M.Count() == 0, "cancelling a held pose returns its shared textures")
  finished = 0
  local tempered = "databars.tempered-awakening.v1"
  local layers, particles, duration = F.Cost(tempered)
  Check(layers == 6 and particles == 0 and duration == 1.1, "Tempered has six heat slots and no particle budget")
  local heat = F.TemperedState(.49)
  Check(math.abs(heat.mix - .5) < .00001, "Tempered uses complementary weights at the midpoint")
  local spec = X.Assets.Get(heat.following.center)
  Check(spec and spec.blend == "BLEND" and spec.tint == false, "Tempered uses source-alpha color")
  Check(not F.TemperedState(.324).incoming and F.TemperedState(.325).incoming
    and F.TemperedState(.44).reading == 1, "Tempered reading timings")
  Check(not F.TemperedState(0).previous.center and not F.TemperedState(1.1).following.center,
    "Tempered begins and ends at rest")
  local pose = assert(F.Play(tempered, { owner = owner, preview = true, previewTime = .56, onDone = Done,
      surface = function(_, _, handle)
          for i = 1, 6 do assert(F.SurfaceTexture(handle, fixture, i, heat.following.center, 3)) end
      end }))
  Check(F.Stats().inUse == 6 and M.Count() == 0, "held Tempered preview uses the shared pool without a driver")
  F.Cancel(pose)
  Check(F.Stats().inUse == 0 and finished == 1 and F.Running() == 0, "cancelled Tempered preview releases all six textures")
  finished = 0
  local id = "databars.awakening"
  Check(F.AwakeningState(.12).kindle == 1 and not F.AwakeningState(.224).incoming, "kindle leads the exchange")
  Check(F.AwakeningState(.225).incoming and F.AwakeningState(.48).reading == 1, "readout swaps once and resolves")
  local endState = F.AwakeningState(.85)
  Check(endState.reading == 1 and endState.filament == 0 and endState.resolve == 0, "the final pose leaves no residual light")
  local a = assert(F.Play(id, { owner = owner, surface = Draw, onDone = Done }))
  local b = assert(F.Play(id, { owner = other, surface = function() end }))
  Check(F.Running() == 2 and M.Count() == 2, "separate bars share one driver and keep separate effects")
  M.Advance(.30)
  Check(latest.incoming and latest.sweep > 0, "native clock reaches the incoming reading")
  F.Cancel(a)
  Check(finished == 1 and F.Running() == 1 and M.Count() == 1, "interrupting one bar settles it without affecting its sibling")
  F.Cancel(b)
  local h = assert(F.Play(id, { owner = owner, surface = Draw, preview = true, previewTime = .33 }))
  Check(latest.time == .33 and M.Count() == 0, "held review frames do not start the motion driver")
  F.Cancel(h)
  X.Set("reducedMotion", true)
  Check(F.Play(id, { owner = owner, surface = Draw }) == nil and F.Running() == 0, "reduced motion suppresses the surface recipe")
  X.Set("reducedMotion", false)
end

-- the effect catalog and the art list are the code's own
LIVING_FORGE_ROOT, LIVING_FORGE_CHECK = ROOT, true
for path, text in pairs(assert(loadfile(ROOT .. "../tools/living_forge_catalog.lua"))()) do
  local file = io.open(ROOT .. "../" .. path, "rb")
  Check(file and file:read("*a"):gsub("\r\n", "\n") == text, path .. " is current (lua5.1 tools/living_forge_catalog.lua)")
  if file then file:close() end
end
Check(#faults == 0, faults[1] or "no faults")
print(("test_living_forge: %d checks"):format(checks))
print("PASSED")
