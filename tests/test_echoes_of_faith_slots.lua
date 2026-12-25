-- Echoes of Faith native aura slots (echoes/Slots.lua) against a fake AuraContainer: what is asked of the game, and that
-- an unsupported client or combat never breaks anything. Proves our wiring only; what the slot draws is checked in the game.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why) checks = checks + 1; if not ok then failures = failures + 1; print("FAIL: " .. why) end end
local w = { combat = false, containers = {}, supported = true }
local c = setmetatable({}, { __index = _G }); c._G = c
local R = { init = {}, Profiles = {} }
c.TwichUI = R; c.TwichUIDB = { modules = {}, ui = {} }
function R:OnInit(fn) end
function R.Fault(_, e) error(e) end
function R.Print() end
R.Echoes = { Enabled = function() return true end, Available = function() return true end }
R.EchoesTracker = {}
c.issecretvalue = function(v) return type(v) == "table" and v.secret end
c.GetTime = function() return 1 end
c.UnitName = function(u) return "N" .. u end
c.InCombatLockdown = function() return w.combat end
local function Stub(extra)
  return setmetatable(extra or {}, { __index = function(t, k) if type(k) == "string" and k:match("^%u") then return function() end end end })
end
c.C_Timer = { NewTicker = function() return { Cancel = function() end } end, After = function() end }
c.UIParent = Stub(); c.PlayerFrame = Stub()
c.CreateFrame = function(kind, name, parent, tpl)
  if name == "TwichUIEchoesSlots" then w.holder = Stub({ SetScale = function(s, v) s.scale = v end }); return w.holder end
  if kind == "Frame" and not name then w.frame = Stub({ SetScript = function(s, _, fn) s.fn = fn end }); return w.frame end
  if kind == "AuraContainer" then
    if not w.supported then w.tries = (w.tries or 0) + 1; error("unknown frame type") end
    local f = Stub({ tpl = tpl })
    f.SetUnit = function(s, u) s.unit = u end
    f.SetEnabled = function(s, v) s.on = v end
    f.AddAuraSlot = function(s, key, filter, opts) s.filter, s.opts = filter, opts; s.keys = (s.keys or {}); s.keys[#s.keys + 1] = key; s.slotFrame = Stub({ IsShown = function() return { secret = true } end }); return s.slotFrame end
    w.containers[#w.containers + 1] = f
    return f
  end
  return Stub({ CreateTexture = function() return Stub() end, CreateFontString = function() return Stub() end })
end
local function Load(f) local fn = assert(loadfile(ROOT .. f)); setfenv(fn, c); fn() end
Load("echoes/Spell.lua"); Load("echoes/Config.lua"); Load("echoes/Slots.lua")
local X = R.EchoesSlots
w.combat = true
R.EchoesConfig.Set("slotDisplay", true)
Check(X.status == "waiting" and #w.containers == 0, "in combat nothing is built, status waiting")
w.combat = false; X.Refresh()
Check(X.status == "ready" and #w.containers == 5, "out of combat builds you and four party containers")
local k = w.containers[2]
Check(k.unit == "party1" and k.filter == "HELPFUL|PLAYER" and k.opts.candidateFilters.includeSpellIDs[1240848] and not k.opts.candidateFilters.includeSpellIDs[41635], "own helpful auras filtered by spell ID")
Check(#k.keys == 6 and k.keys[2] == "pip1" and k.keys[6] == "pip5", "one main slot and five plain pips per unit (Dawnweaver layers are built on demand)")
Check(k.tpl == "CustomAuraContainerTemplate", "uses the game's template")
local anchored
local b = c.CreateFrame("Button"); rawset(b, "SetPoint", function(_, ...) anchored = { ... } end); k.opts.initializeFrame(b)
Check(anchored and anchored[2] == w.holder, "a button is anchored as it is built, not afterwards")
local d = X.Diagnostics(); Check(d.units.party1 == "secret", "a hidden slot state is reported as secret, not shown or hidden")
-- a raid (a battleground): all forty are watched, the party containers are switched off
local raid = false
c.IsInRaid = function() return raid end
raid, w.combat = true, true; X.Refresh()
w.combat = false; X.Refresh()
local function Unit(u) for _, f in ipairs(w.containers) do if f.unit == u then return f end end end
c.IsInRaid = function() return raid end
R.EchoesConfig.Set("slotDisplay", false); R.EchoesConfig.Set("slotDisplay", true)
Check(X.status == "ready" and #w.containers == 45 and Unit("raid40") ~= nil, "a raid gets a container for all forty")
Check(X.Slots().party1.container.on == false and X.Slots().raid17.container.on == true, "only the raid containers are on")
w.combat = true; X.Refresh(); Check(X.status == "ready", "a roster change in combat keeps the built display ready")
w.combat, raid = false, false
R.EchoesConfig.Set("slotDisplay", false); Check(X.status == "off", "opt-out")
-- the crystals sit in the ornament's own units: the display's Scale must not move them off their sockets
R.EchoesConfig.Set("scale", 125); R.EchoesConfig.Set("slotDisplay", true)
Check(w.holder.scale == 1.25, "the plain slots follow the Scale setting")
R.EchoesDawn = { Wanted = function() return true end, Apply = function() end }
X.Refresh(); Check(w.holder.scale == 1, "under Dawnweaver the crystals keep the ornament's scale")
R.EchoesDawn = nil; R.EchoesConfig.Set("slotDisplay", false); R.EchoesConfig.Set("scale", 100)
-- unsupported client: reported, no error
w.supported = false; w.containers = {}; R.EchoesSlots.Refresh()
Load("echoes/Slots.lua"); X = R.EchoesSlots
R.EchoesConfig.Set("slotDisplay", true); X.Refresh(); X.Refresh()
Check(X.status == "unsupported" and w.tries == 1, "a refused build is tried once, not on every group change")
w.frame.fn(w.frame, "PLAYER_REGEN_ENABLED"); w.frame.fn(w.frame, "PLAYER_REGEN_ENABLED")
Check(w.tries == 2, "the end of a fight allows exactly one more try")
if failures > 0 then print(failures .. " FAILED of " .. checks) os.exit(1) end
print("ECHOES SLOTS TESTS PASSED (" .. checks .. " checks)")
