-- Echoes of Faith native tracker (echoes/Native.lua) against a fake world: identification by spell ID or by a held
-- instance, hidden fields, unverified vs inactive, native timer/count widgets, no values kept. Proves our logic only.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why) checks = checks + 1; if not ok then failures = failures + 1; print("FAIL: " .. why) end end
local SECRET = { secret = true }
local w = { units = { player = { name = "Rich", auras = {} }, party1 = { name = "Ally", auras = {} } }, widgets = {} }
local c = setmetatable({}, { __index = _G }); c._G = c
local R = { init = {}, Profiles = {} }
c.TwichUI = R; c.TwichUIDB = { modules = {}, ui = {} }
function R:OnInit(fn) self.init[#self.init + 1] = fn end
function R.Fault(_, e) error(e) end
function R.Print() end
R.Echoes = { Enabled = function() return true end, Available = function() return true end }
R.EchoesTracker = { Roster = function() return { "player", "party1" } end }
c.issecretvalue = function(v) return v == SECRET end
c.GetTime = function() return 100 end
c.UnitExists = function(u) return w.units[u] ~= nil end
c.UnitName = function(u) return w.units[u].name end
c.C_Spell = { GetSpellInfo = function() return { name = "Prayer of Mending", iconID = 1 } end }
c.C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end }
c.C_Secrets = {}
c.C_UnitAuras = {
  GetUnitAuraInstanceIDs = function(u) if w.errIds then error("restricted") end if w.hideIds then return SECRET end local t = {} for id in pairs(w.units[u].auras) do t[#t + 1] = id end table.sort(t) return t end,
  GetAuraDataByAuraInstanceID = function(u, id) local a = w.units[u].auras[id]; if a and a.hidden then return { spellId = SECRET, name = SECRET } end return a and { spellId = a.spellId, name = a.name } end,
  GetAuraDuration = function(u, id) if w.gone then error("invalid") end w.durCalls = (w.durCalls or 0) + 1; if w.noDur then error("refused") end return { dur = id } end,
  GetAuraApplicationDisplayCount = function(u, id) if w.noCount then error("refused") end return SECRET end,
}
local function Stub()
  return setmetatable({ shown = false, text = nil }, { __index = function(t, k)
    if k == "Show" then return function(s) s.shown = true end end
    if k == "Hide" then return function(s) s.shown = false end end
    if k == "SetText" then return function(s, v) s.text = v end end
    if k == "SetCooldownFromDurationObject" then return function(s, d) s.dur = d end end
    if k == "Clear" then return function(s) s.dur = nil end end
    if k == "CreateTexture" or k == "CreateFontString" then return function() return Stub() end end
    if k == "RegisterEvent" or k == "UnregisterAllEvents" then return function() end end
    if type(k) == "string" and k:match("^%u") then return function() end end
  end })
end
c.CreateFrame = function(kind) local f = Stub(); w.widgets[#w.widgets + 1] = f; return f end
c.UIParent = Stub(); c.PlayerFrame = Stub()
local function Load(f) local fn = assert(loadfile(ROOT .. f)); setfenv(fn, c); fn() end
Load("echoes/Spell.lua"); Load("echoes/Config.lua"); Load("echoes/Native.lua")
local N = R.EchoesNative

local function Frame() for _, f in ipairs(w.widgets) do if f.cd then return f end end end
-- nothing out, everything readable: a confirmed absence, nothing shown
local res = N.Scan(); Check(res.status == "inactive", "nothing out reads inactive")
-- own prayer, spell ID readable
w.units.party1.auras[7] = { spellId = 41635, name = "Prayer of Mending" }
res = N.Scan(); Check(res.status == "active" and res.unit == "party1" and res.id == 7, "readable prayer is active")
-- a different readable aura of ours is not the prayer
w.units.party1.auras[7] = nil; w.units.player.auras[3] = { spellId = 139, name = "Renew" }
Check(N.Scan().status == "inactive", "another readable aura of ours is not the prayer")
-- a hidden aura we cannot identify: cannot verify, never "inactive"
w.units.player.auras[3] = { hidden = true }
res = N.Scan(); Check(res.status == "unverified", "an unidentifiable aura is unverified, not inactive")
-- hidden ids list
w.units.player.auras[3] = nil; w.hideIds = true
Check(N.Scan().status == "unverified", "hidden id list is unverified")
w.hideIds = false
-- identified earlier, fields hidden later (combat): still ours via the held instance
w.units.party1.auras[7] = { spellId = 41635, name = "Prayer of Mending" }
R.EchoesConfig.Set("nativeDisplay", true)
Check(N.Diagnostics().running == true, "opt-in turns it on")
Check(N.state.status == "active", "draws active")
local f = Frame()
Check(f and f.shown and f.cd.dur ~= nil, "timer goes to the native cooldown")
Check(f.count.text == SECRET, "count goes to the font string as the game's string")
Check(N.state.hasTimer and N.state.hasCount and N.state.holder == "Ally", "timer, count and holder reported")
w.units.party1.auras[7] = { hidden = true }
N.Rescan(); Check(N.state.status == "active" and f.shown, "held instance stays identified while its fields are hidden")
-- confirmed expiry clears
w.units.party1.auras[7] = nil
N.Rescan(); Check(N.state.status == "inactive" and not f.shown and f.cd.dur == nil, "confirmed expiry clears the display")
-- a new hidden aura is not adopted by guesswork
w.units.player.auras[9] = { hidden = true }
N.Rescan(); Check(N.state.status == "unverified" and f.shown and f.count.text == "", "unknown aura shows only a question mark, no timer or count")
-- timer refused: charges alone is not claimed; count refused: timer alone
w.units.player.auras[9] = nil; w.units.party1.auras[7] = { spellId = 41635 }
w.noDur = true; N.Rescan(); Check(N.state.status == "active" and not N.state.hasTimer and N.state.hasCount, "timer refused leaves the timer off")
w.noDur = false; w.noCount = true; N.Rescan(); Check(N.state.hasTimer and not N.state.hasCount and f.count.text == "", "count refused leaves the charges off")
-- A refused list cannot confirm a held recipient through success of an opaque duration-object request.
w.noCount = false; w.noDur = false; N.Rescan(); Check(N.state.status == "active", "setup active")
local durationCalls = w.durCalls
w.errIds = true; N.Rescan(); Check(N.state.status == "unverified" and f.shown and f.count.text == "", "list refused: recipient becomes unverified")
Check(w.durCalls == durationCalls, "refused list does not attempt duration-object identification")
w.gone = true; N.Rescan(); Check(N.state.status == "unverified", "list refused and instance not confirmed: unverified, not stale")
w.errIds = false; w.gone = false; w.units.party1.auras[7] = nil; N.Rescan()
-- opt-out clears
R.EchoesConfig.Set("nativeDisplay", false)
Check(N.state.status == "off" and not f.shown, "opt-out hides it")
-- preview is mock and does not touch tracking
Check(N.Preview(true) == true and f.shown and f.note.text == "TEST (mock)", "preview shows the mock layout")
N.Preview(false); Check(not f.shown, "preview off clears")

if failures > 0 then print(failures .. " FAILED of " .. checks) os.exit(1) end
print("ECHOES NATIVE TESTS PASSED (" .. checks .. " checks)")
