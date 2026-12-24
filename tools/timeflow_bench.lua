-- Lua-side cost of Timeflow's live path with a stand-in client: what the addon itself does per frame and per
-- cooldown event at different numbers of tracked abilities. It excludes the client's own drawing, so it is a
-- floor, not the in-game figure (use /tuidiag there). Usage: lua5.1 tools/timeflow_bench.lua
local DIR = (arg[0]:match("^(.*)tools[/\\]") or "./") .. "!!!TwichUI/timeflow/"
local calls = 0
local methods = {}
local function Stub()
    return setmetatable({}, { __index = function(t, k)
        local f = methods[k] or function() calls = calls + 1 end
        return f
    end })
end
methods.CreateTexture = function() return Stub() end
methods.CreateFontString = function() return Stub() end
methods.GetStatusBarTexture = function(s) calls = calls + 1; return s end
methods.GetFrameLevel = function() return 1 end
methods.IsShown = function() return true end
CreateFrame = function() return Stub() end
TwichUI, TwichUIDB = { PATH = "", Fault = function(_, e) error(e) end }, {}
issecretvalue = function() return false end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
InCombatLockdown = function() return true end
GetTime = os.clock
local duration = { HasSecretValues = function() return true end, EvaluateRemainingDuration = function() return 0.4 end }
C_Spell = { GetSpellCharges = function() return nil end,
    GetSpellCooldown = function() return { isActive = true, isEnabled = true, isOnGCD = false } end,
    GetSpellCooldownDuration = function() return duration end }
C_CurveUtil = { CreateCurve = function() return Stub() end }
C_DurationUtil = { CreateDurationTextBinding = function() return Stub() end }
for _, file in ipairs({ "Config", "Style", "Provider", "View" }) do assert(loadfile(DIR .. file .. ".lua"))() end
local C, P, V = TwichUI.TimeflowConfig, TwichUI.TimeflowProvider, TwichUI.TimeflowView

print("abilities | frame update (shown) | frame update (hidden) | cooldown event | Lua memory")
for _, n in ipairs({ 5, 10, 20, 40 }) do
    local view = V.New(Stub())
    local style = {}
    for key in pairs(C.DEFAULTS) do style[key] = C.Get(key) end
    style.theme = TwichUI.TimeflowStyle.THEMES.neutral
    view:SetStyle(style)
    P.sink = { Ride = function(e) view:Ride(e) end, Held = function() end, Idle = function() end, Complete = function() end }
    local list = {}
    for i = 1, n do list[i] = { source = "spell", name = "S" .. i, id = i, icon = 1, ready = "pulse", countdown = true } end
    collectgarbage(); local before = collectgarbage("count")
    P.SetTracked(list); P.Refresh("SPELL_UPDATE_COOLDOWN")
    collectgarbage(); local memory = collectgarbage("count") - before
    local function Time(times, fn)
        local start = os.clock()
        for _ = 1, times do fn() end
        return (os.clock() - start) / times * 1000
    end
    local shown = Time(20000, function() view:Update(0.016) end)
    local hidden = Time(20000, function() view:Update(0.016, true) end)
    local event = Time(2000, function() P.Refresh("SPELL_UPDATE_COOLDOWN") end)
    print(("%9d | %16.4f ms | %17.4f ms | %11.3f ms | %6.0f KB"):format(n, shown, hidden, event, memory))
    view:Clear(); P.SetTracked({})
end
print("off: no events registered and no update script, so no work at all.")
