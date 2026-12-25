-- Echoes of Faith Dawnweaver theme and Holy Light effects: which texture variant is chosen, and which engine events may
-- start an effect. The rule under test: Lua-driven effects start only from verified readings (or the labelled preview),
-- never from estimates, unknown state, restricted fights or intensity 0. What they look like is checked in the game.
local ROOT = ROOT or "../!!!TwichUI/"
local failures, checks = 0, 0
local function Check(ok, why) checks = checks + 1; if not ok then failures = failures + 1; print("FAIL: " .. why) end end
local c = setmetatable({}, { __index = _G }); c._G = c
local R = { init = {}, Profiles = {}, PATH = "P\\" }
c.TwichUI = R; c.TwichUIDB = { modules = {}, ui = {} }
function R:OnInit() end
function R.Fault(_, e) error(e) end
function R.Print() end
local subs, preview = {}, false
R.Echoes = { Enabled = function() return true end, Available = function() return true end, IsPreview = function() return preview end,
  Subscribe = function(fn) subs[#subs + 1] = fn end, GetState = function() return { status = "idle" } end }
R.EchoesSlots = { Running = function() return true end, status = "ready", Slots = function() return {} end }
c.issecretvalue = function() return false end
c.GetTime = function() return 10 end
c.InCombatLockdown = function() return false end
local ret = { GetWidth = 100, GetHeight = 100, GetEffectiveScale = 1, GetFrameLevel = 5, GetFrameStrata = "MEDIUM" }
local function Stub()
  return setmetatable({}, { __index = function(t, k)
    if ret[k] ~= nil then return function() return ret[k] end end
    if k == "CreateTexture" or k == "CreateFontString" then return function() return Stub() end end
    if k == "IsShown" then return function() return true end end
    if type(k) == "string" and k:match("^%u") then return function() end end
  end })
end
c.UIParent = Stub(); c.CreateFrame = function() return Stub() end
c.C_Timer = { After = function() end }
local function Load(f) local fn = assert(loadfile(ROOT .. f)); setfenv(fn, c); fn() end
Load("echoes/Spell.lua"); Load("echoes/Config.lua"); Load("echoes/Dawnweaver.lua"); Load("echoes/Vfx.lua")
local D, V, Cf = R.EchoesDawn, R.EchoesVfx, R.EchoesConfig

-- texture variants: the smallest that is at least the displayed size, the full file for big sizes
Check(D.Path("border", 140):find("DawnweaverBorder_256$") ~= nil, "a 140 px border uses the 256 variant")
Check(D.Path("border", 60):find("DawnweaverBorder_128$") ~= nil, "a 60 px border uses the 128 variant")
Check(D.Path("border", 900):find("DawnweaverBorder$") ~= nil, "a large border uses the full file")
Check(D.Path("gem", 14):find("DawnweaverGemLit_32$") ~= nil, "a 14 px gem uses the 32 variant")
Check(D.Path("burst", 4 * 168 * 0.14 * 1):find("VFXHolyBurstAtlas_256$") ~= nil, "a small burst uses the small atlas")

-- effects: build the art and the pool once, then feed events
Cf.Set("theme", "dawnweaver"); Cf.Set("slotDisplay", true)
D.PreviewLayout(0); D.previewing = false
D.Place(); V.Layout()
local view = function(conf, charges) return { status = "active", confidence = conf, charges = charges, readable = true, cooldown = { confidence = conf } } end
local function Send(v, ...) for _, fn in ipairs(subs) do fn(v, { ... }) end end
local live = V.started.burst
-- live, but the art is not shown through a running theme in this fake: OnState needs D.Running (set by Apply)
D.Apply()
Send(view("estimated", 4), { type = "jump", charges = 4 })
Check(V.started.burst == live, "an estimated reading never starts a burst")
Send(view("verified", 4), { type = "jump", charges = 4 })
Check(V.started.burst == live + 1, "a verified jump starts a burst at the spent crystal")
Send(view("verified", 0), { type = "consumed" })
Check(V.started.burst == live + 2, "the last verified charge starts a burst")
Send({ status = "unknown", confidence = "unknown" }, { type = "consume", charges = 2 })
Check(V.started.burst == live + 2, "an unknown state starts nothing")
local r = V.started.ready
Send(view("estimated", 3), { type = "cooldownReady" })
Check(V.started.ready == r, "a cooldown that is not verified starts no shimmer")
Send(view("verified", 3), { type = "cooldownReady" })
Check(V.started.ready == r + 1, "a verified cooldown-ready starts the shimmer")
Cf.Set("vfxIntensity", 0)
local b = V.started.burst
Send(view("verified", 3), { type = "consume", charges = 3 })
Check(V.started.burst == b, "intensity 0 starts nothing")
Cf.Set("vfxIntensity", 65); Cf.Set("vfxBurst", false)
Send(view("verified", 3), { type = "consume", charges = 3 })
Check(V.started.burst == b, "the burst toggle turns it off")
Cf.Set("vfxBurst", true)
Cf.ResetVfx(); Check(Cf.Get("vfxIntensity") == 65 and Cf.Get("vfxBurst") == true, "restore defaults")
Check(Cf.Get("theme") == "dawnweaver", "restore defaults keeps the theme")

-- the game's aura buttons are locked once built: they are laid out as they are built, and only our container moves after
do
  local calls, locked = {}, false
  local function Button()
    local b = Stub()
    for _, m in ipairs({ "SetSize", "ClearAllPoints", "SetPoint" }) do
      rawset(b, m, function(self, ...) if locked then error("access denied") end calls[#calls + 1] = { self = self, m = m, args = { ... } } end)
    end
    return b
  end
  local container, scale, parent = Stub(), nil, Stub()
  rawset(parent, "GetEffectiveScale", function() return 1.28 end)
  rawset(container, "GetParent", function() return parent end)
  rawset(container, "SetScale", function(_, v) scale = v end)
  rawset(container, "AddAuraSlot", function(_, _, _, opts) local b = Button(); opts.initializeFrame(b); return b end)
  local entry = { container = container, pips = {} }
  R.EchoesSlots.Slots = function() return { player = entry } end
  c.CreateFrame = function() local f = Stub(); rawset(f, "GetStatusBarTexture", function() return Stub() end); return f end
  Cf.Set("theme", "dawnweaver"); D.Apply()
  local at, size
  for _, k in ipairs(calls) do
    if k.self == entry.dawn.gemBtn[1] then if k.m == "SetPoint" then at = k.args elseif k.m == "SetSize" then size = k.args end end
  end
  Check(at and at[2] == container and at[4] == D.G.pips[1][1] and at[5] == -D.G.pips[1][2] and size[1] == D.G.gem,
    "a crystal is laid out in canvas units as it is built")
  Check(scale and math.abs(scale - D.s / 1.28) < 1e-9, "the container takes the ornament's size")
  local built = #calls
  locked = true; D.Place()
  Check(#calls == built and D.placed.refused == 0, "resizing later touches no locked button")
  local ok, err = pcall(D.Report); Check(ok, "the report never errors: " .. tostring(err))
end

if failures > 0 then print(failures .. " FAILED of " .. checks) os.exit(1) end
print("ECHOES DAWNWEAVER TESTS PASSED (" .. checks .. " checks)")
