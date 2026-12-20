-- Cross-workstream acceptance wiring only. Engine, appearance and Studio
-- behavior are deliberately owned by their respective regression modules.
local checks = 0
local function Check(ok, message)
    checks = checks + 1
    assert(ok, message)
end
local repo = REPO or "../"
local function Read(path)
    local f = assert(io.open(repo .. path, "rb"), path)
    local text = f:read("*a"); f:close(); return text
end
local catalog = "TwichUI_TestLab/Catalog.lua"

local function Setup()
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.TwichUI = {}
    local R = env.TwichUI
    local categories, cases = {}, {}
    local TL = {
        Category = function(def) categories[def.id] = def end,
        Case = function(def) cases[def.id] = def end,
        Select = function(chosen)
            local list = {}
            for _, case in pairs(cases) do if chosen[case.cat] then list[#list + 1] = case end end
            return list
        end,
    }
    R.TestLab = TL
    local state = { captures = 0, layouts = 0, diagnostics = 0, begins = 0, ends = 0, closed = 0, opened = {}, facts = {}, failures = {} }
    env.InCombatLockdown = function() return state.combat == true end
    local frame = { Hide = function() state.labHidden = true end }
    R.SettingsUI = {
        IsShown = function() return state.shown == true end,
        IsPageActive = function(key) return state.shown and state.page == key end,
        Frame = function() return frame end,
        Close = function() state.closed = state.closed + 1; state.shown = false end,
    }
    function R:OpenSettings(page)
        state.page, state.shown = page, true
        state.opened[#state.opened + 1] = page
        return true
    end
    -- Any attempt to mutate module/profile/config state fails this harness.
    R.AuraweaveConfig = setmetatable({}, { __index = function() error("review must not touch config") end })
    R.SetEnabled = function() error("review must not enable feature") end
    R.AuraweaveNative = { Status = function()
        return { anchor = "manual", pending = false, fallback = "static", reloadRequired = true,
            privateAuraPayload = setmetatable({}, { __tostring = function() error("aura dump") end }) }
    end }
    TL.Live = {
        Begin = function() state.begins = state.begins + 1; return not state.beginFail end,
        End = function() state.ends = state.ends + 1 end,
        Layout = function(_, window, host)
            Check(window == frame and host == frame, "only addon Settings geometry is inspected")
            state.layouts = state.layouts + 1; return 0
        end,
        Capture = function(_, number, label, _, visible)
            Check(visible(), "capture requires correct visible tab")
            Check(number == state.captures + 1, "capture numbering is contiguous")
            state.captures = state.captures + 1
        end,
        Diagnostics = function() state.diagnostics = state.diagnostics + 1 end,
    }
    TL.Window = { Frame = function() return frame end, Show = function() state.labHidden = false end,
        OnDone = function(summary) state.summary = summary end }
    local t = {
        Check = function(_, ok, why) if not ok then state.failures[#state.failures + 1] = why end; return ok end,
        Fact = function(_, key, value) state.facts[key] = value end,
        Note = function() end,
        Skip = function(_, why) state.skip = why; error("SKIP") end,
        Wait = function() if state.interrupt then state.combat = true end end,
    }
    TL.Runner = {
        Active = function() return state.running == true end,
        Start = function(list, opts) state.list, state.opts = list, opts; return not state.startFail end,
        Stop = function(reason) state.stopped = reason end,
    }
    local chunk = assert(loadfile(repo .. catalog)); setfenv(chunk, env); chunk()
    return R, TL, categories, cases, state, t
end

do
    local R, TL, cats, cases, s, t = Setup()
    Check(cats["auraweave-review"].optin == true, "native UI capture is opt-in")
    Check(cases["auraweave.integration.facts"].class == "readonly", "facts use existing readonly class")
    cases["auraweave.integration.facts"].run(t)
    Check(s.facts["auraweave.pending"] == false, "false public facts are preserved")
    Check(s.facts["auraweave.privateAuraPayload"] == nil, "status has a bounded public allowlist")
    Check(TL.AuraweaveReview.Start(), "owner can start review")
    Check(s.opts.cats[1] == "auraweave-review", "collector suite has stable identity")
    Check(#s.list == 1, "only dedicated UI review is selected")
    s.list[1].run(t)
    Check(#s.failures == 0, table.concat(s.failures, "; "))
    Check(s.captures == 4 and s.layouts == 4 and s.diagnostics == 1, "four tabs capture and collect diagnostics")
    Check(table.concat(s.opened, ",") == "auraweave,auraweaveAuras,auraweavePosition,auraweaveProfiles", "existing shell navigation covers four tabs")
    s.opts.onDone({ pass = 1 })
    Check(s.ends == 1 and s.closed == 1 and not s.labHidden, "completion releases review and restores Lab")
    Check(s.summary.pass == 1, "completion uses existing report window")
end
for _, key in ipairs({ "combat", "running", "shown", "beginFail" }) do
    local _, TL, _, _, s = Setup(); s[key] = true
    Check(not TL.AuraweaveReview.Start(), "start refuses " .. key)
    Check(s.list == nil, "refusal schedules no review")
end
do
    local _, TL, _, _, s = Setup(); s.startFail = true
    Check(not TL.AuraweaveReview.Start(), "runner refusal propagates")
    Check(s.ends == 1 and not s.labHidden, "runner refusal releases capture observer")
end
do
    local _, TL, _, _, s, t = Setup()
    TL.AuraweaveReview.Start(); s.interrupt = true; s.list[1].run(t)
    Check(s.captures == 0, "combat interruption takes no stale screenshot")
    Check(#s.failures == 1, "combat invalidation cannot be reported as a clean UI review")
    s.opts.onDone({ stopped = 1 })
    Check(s.ends == 1, "interrupted run releases observer")
end
do
    local R, _, _, cases, s, t = Setup(); R.AuraweaveNative = nil
    Check(not pcall(cases["auraweave.integration.facts"].run, t) and s.skip ~= nil,
        "unavailable native module is skipped, never passed as native proof")
end

local runner = Read("tools/test_runner.py")
Check(runner:find("'auraweave':", 1, true) ~= nil, "runner classifies Auraweave selection")
Check(Read("tools/simlab/run.sh"):find("|auraweave)", 1, true) ~= nil, "read-only runner accepts Auraweave")
Check(Read(".pkgmeta"):find("- TwichUI_TestLab", 1, true) ~= nil, "native review is excluded from production")
print("PASSED Auraweave acceptance contract: " .. checks .. " checks (synthetic wiring only)")
