-- Echoes of Faith native aura slots (echoes/Slots.lua) against a fake AuraContainer: what is asked of the game, and that
-- an unsupported client or combat never breaks anything. Proves our wiring only; what the slot draws is checked in the game.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why) checks = checks + 1; if not ok then failures = failures + 1; print("FAIL: " .. why) end end
local w = { combat = false, containers = {}, supported = true, frames = {}, tickers = 0, visibilityReads = 0, rebuilds = 0 }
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
c.C_Timer = { NewTicker = function() w.tickers = w.tickers + 1; return { Cancel = function() end } end, After = function() end }
c.UIParent = Stub(); c.PlayerFrame = Stub()
c.CreateFrame = function(kind, name, parent, tpl)
  if kind == "AuraContainer" then
    if not w.supported then error("unknown frame type") end
    local f = Stub({ tpl = tpl, slotEnabled = {} })
    f.SetUnit = function(s, u) s.unit = u end
    f.SetEnabled = function(s, on) s.enabled = on end
    f.SetAuraSlotEnabled = function(s, key, on) s.slotEnabled[key] = on end
    f.UpdateAllAuras = function() w.rebuilds = w.rebuilds + 1 end
    f.AddAuraSlot = function(s, key, filter, opts) s.filter, s.opts = filter, opts; s.keys = (s.keys or {}); s.keys[#s.keys + 1] = key; s.slotFrame = Stub({ IsShown = function() w.visibilityReads = w.visibilityReads + 1; error("native aura visibility must not be inspected") end }); return s.slotFrame end
    w.containers[#w.containers + 1] = f
    return f
  end
  local f = Stub({ events = {}, scripts = {}, CreateTexture = function() return Stub() end, CreateFontString = function() return Stub() end })
  f.RegisterEvent = function(s, event) s.events[event] = true end
  f.UnregisterAllEvents = function(s) s.events = {} end
  f.SetScript = function(s, name, fn) s.scripts[name] = fn end
  w.frames[#w.frames + 1] = f
  return f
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
local d = X.Diagnostics(); Check(d.units.party1 == "native-owned" and w.visibilityReads == 0, "diagnostics describe configuration without reading native aura visibility")
Check(w.tickers == 0, "native aura updates do not create an addon polling timer")
local ev
for _, frame in ipairs(w.frames) do if frame.events.PLAYER_REGEN_ENABLED then ev = frame end end
Check(ev and not ev.events.UNIT_AURA, "native container retains ownership of incremental aura events")
local before = w.rebuilds
w.combat = true; ev.scripts.OnEvent(ev, "PLAYER_REGEN_DISABLED")
Check(w.rebuilds == before and w.visibilityReads == 0, "combat start does not rebuild assignments or inspect aura render state")
ev.scripts.OnEvent(ev, "GROUP_ROSTER_UPDATE")
Check(w.rebuilds == before, "combat roster changes defer setup refreshes and leave native aura events intact")
local log = X.Diagnostics().log
Check(log[#log].shown == nil, "lifecycle ring stores no inferred recipient states")
R.EchoesConfig.Set("slotDisplay", false); Check(X.status == "off" and not k.enabled and k.slotEnabled.prayer == false and k.slotEnabled.pip5 == false, "opt-out clears native assignments before hiding and disables subscriptions")
local frames = #w.containers
w.combat = false; R.EchoesConfig.Set("slotDisplay", true)
Check(X.status == "ready" and k.enabled and k.slotEnabled.prayer and k.slotEnabled.pip5 and #w.containers == frames, "re-enable restores existing native slots without growing containers")
ev.scripts.OnEvent(ev, "GROUP_ROSTER_UPDATE")
Check(w.rebuilds == before + 5 and #w.containers == frames, "roster changes request one native refresh per unit without growing frames")
R.EchoesConfig.Set("slotDisplay", false)
-- unsupported client: reported, no error
w.supported = false; w.containers = {}
Load("echoes/Config.lua"); Load("echoes/Slots.lua")
R.EchoesConfig.Set("slotDisplay", true)
Check(R.EchoesSlots.status == "unsupported" and #w.containers == 0, "missing AuraContainer capability is reported without an uncaught error")
if failures > 0 then print(failures .. " FAILED of " .. checks) os.exit(1) end
print("ECHOES SLOTS TESTS PASSED (" .. checks .. " checks)")
