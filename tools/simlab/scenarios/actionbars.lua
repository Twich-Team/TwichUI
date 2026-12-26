-- Simulator lab scenario (docs/simulator-lab.md, docs/action-bars.md): TwichUI's own action bars. Run by
-- tools/simlab/actionbars.sh.
--
-- WHAT IS REAL: actionbars/, the bundled button library, Blizzard's own secure handlers, state drivers and action bars.
-- WHAT IS NOT: whatever the simulator says is on the character's bars, and its idea of combat and taint. This is no
-- evidence that a key press casts, that a stance changes the page or that nothing is blocked in a fight.
local R, view = TwichUI, SIMLAB_PARAMS.view
local Check = Lab.Check
A_Admin.SetManualClock(GetTime())
Lab.Solo()
-- The simulator has no range check; the client documents one (ActionBarFrameDocumentation.lua). nil: no range to check.
for _, name in ipairs({ "IsActionInRange", "EnableActionRangeCheck" }) do
    if not C_ActionBar[name] then Lab.Say("stand-in", name) C_ActionBar[name] = function() end end
end
if not C_Item.GetItemQualityColor then Lab.Say("stand-in", "C_Item.GetItemQualityColor") C_Item.GetItemQualityColor = GetItemQualityColor end
-- Its secure handlers run a snippet as plain Lua and lack a few methods of the client's restricted handles
-- (RestrictedFrames.lua: Run, RunAttribute, RunFor, CallMethod) and of its environment (RestrictedEnvironment.lua). These do
-- what those do minus the security, so the snippets' own logic runs; that the client accepts them is not shown.
do
    local env = setmetatable({}, { __index = function(_, key)
        local own = C_ActionBar[key]
        if own ~= nil then return own end
        return _G[key]
    end })
    local compiled = {}   -- once for each text, as the client does
    local function Run(self, body, ...)
        local fn = compiled[body]
        if not fn then
            fn = assert(loadstring("local self = ... return (function(...) " .. body .. "\nend)(select(2, ...))"))
            setfenv(fn, env)
            compiled[body] = fn
        end
        return fn(self, ...)
    end
    for _, kind in ipairs({ "Frame", "CheckButton" }) do
        local methods = getmetatable(CreateFrame(kind)).__index
        if type(methods) == "table" and not methods.RunAttribute then
            Lab.Say("stand-in", kind, "restricted handle methods")
            methods.Run = Run
            methods.RunAttribute = function(self, name, ...) return Run(self, self:GetAttribute(name), ...) end
            methods.CallMethod = function(self, name, ...) self[name](self, ...) end
        end
    end
    env.control = { RunFor = function(_, frame, body, ...) return Run(frame, body, ...) end }
    control = control or env.control
end
local A, B, S = R.ActionBars, R.ActionButtons, R.ActionBarFrames

Lab.Step("off to begin with", function()
    Check("init", "status", "off", A.status)
    Check("init", "no bar of ours", nil, S.headers.bar1)
end)

Lab.Step("choose TwichUI", function()
    Check("interact", "chosen", true, (A.Choose("twichui")))
    Lab.Settle(0.5)
    Lab.Say("why", tostring(A.why))
    Check("state", "running", "running", A.status)
    Check("state", "verified", true, (S.Verify()))
end)

Lab.Step("the first bar", function()
    local record = B.Get("bar1.1")
    Check("construct", "button is protected", true, (record.button:IsProtected()))
    Check("construct", "type", "action", record.button:GetAttribute("type"))
    Check("construct", "slot", 1, record.button:GetAttribute("action"))
    Check("state", "header on screen", true, S.headers.bar1:IsVisible())
    Check("state", "native bar see-through", 0, MainActionBar:GetAlpha())
    Check("state", "native bar 2 off screen", false, MultiBarBottomLeft:IsVisible())
    local exit = MainMenuBarVehicleLeaveButton
    if exit then
        exit:Show()
        Check("state", "the way out of a vehicle stays", true, exit:IsVisible() and exit:IsMouseEnabled() and exit:GetEffectiveAlpha() > 0.9)
        exit:Hide()
    end
    for _, cast in ipairs({ "checkselfcast", "checkfocuscast", "checkmouseovercast" }) do
        Check("construct", cast, true, record.button:GetAttribute(cast))
    end
    for i = 1, 12 do
        local a = B.Action(B.Get("bar1." .. i))
        Lab.Say("slot", i, a and a.kind or "empty", a and tostring(a.name) or "")
    end
    local key = GetBindingKey("ACTIONBUTTON1")
    Lab.Say("key", tostring(key), tostring(key and GetBindingAction(key, true)))
    if key then Check("state", "the key goes to our button", "CLICK TwichUIActionBar1Button1:Keybind", GetBindingAction(key, true)) end
end)

Lab.Step("another page", function()
    -- what the state driver does once its macro condition says 2 (the simulator does not evaluate [bar:2])
    S.headers.bar1:SetAttribute("state-page", "2")   -- looked at before the driver's next pass, which says 1 again
    Check("state", "slot follows the page", 13, B.Slot(B.Get("bar1.1")))
    Check("state", "secure slot follows the page", 13, B.Get("bar1.1").button:GetAttribute("action"))
    Lab.Settle(0.2)
    Check("state", "and back", 1, B.Slot(B.Get("bar1.1")))
end)

Lab.Step("settings", function()
    A.Set("bar1", "size", 48)
    Check("state", "button size", 48, math.floor(B.Get("bar1.1").button:GetWidth() + 0.5))
    A.Set("bar1", "empties", false)
    A.Set("bar1", "empties", true)
    A.Set("bar1", "size", 40)
end)

-- The player's own bindings show on the button that holds what they cast, and a key they took is not shown.
Lab.Step("own bindings", function()
    local Bind, record = R.Bindings, nil
    B.Each(function(one) local a = B.Action(one) if not record and one.bar == "bar1" and GetBindingKey(one.command) and a and a.kind == "spell" then record = one end end)
    if not record then Lab.Say("no bound spell on the first bar") return end
    local own = record.button.HotKey:GetText()
    local a = B.Action(record)
    local mine = Bind.Put({ kind = "spell", value = a.spell, name = a.name, key = "CTRL-X" })
    Check("state", "a slot keeps its own key", own, record.button.HotKey:GetText())
    local taker = Bind.Put({ kind = "text", value = "/wave", key = (GetBindingKey(record.command)) })
    Check("state", "a taken key gives way to the binding's", "CX", record.button.HotKey:GetText())
    Bind.Delete(mine)
    Check("state", "or to nothing", false, record.button.HotKey:IsShown())
    Bind.Delete(taker)
    Check("state", "and comes back", own, record.button.HotKey:GetText())
end)

-- Every state of every look at the size it is played at, over a dark and a bright place. Drawn by the bars' own renderer.
if view == "states" then
    Lab.Step("states", function()
        local L, board = R.ActionBarLook, CreateFrame("Frame", nil, UIParent)
        board:SetAllPoints() board:SetFrameStrata("FULLSCREEN_DIALOG")
        local dark, bright = board:CreateTexture(nil, "BACKGROUND"), board:CreateTexture(nil, "BACKGROUND")
        dark:SetPoint("TOPLEFT") dark:SetPoint("BOTTOMRIGHT", board, "BOTTOM") dark:SetColorTexture(0.05, 0.06, 0.07)
        bright:SetPoint("TOPRIGHT") bright:SetPoint("BOTTOMLEFT", board, "BOTTOM") bright:SetColorTexture(0.86, 0.83, 0.74)
        local half, drawn = board:GetWidth() / 2, 0
        for side = 0, 1 do
            for column, style in ipairs(A.STYLES) do
                for row, scene in ipairs(L.SCENES) do
                    local v = A.Trim("bar1", A.Values("bar1"))
                    for key, value in pairs(style.values) do v[key] = value end
                    v.plate, v.buttons, v.perLine, v.numbers = "none", 4, 4, "on"
                    local holder = CreateFrame("Frame", nil, board)
                    holder:SetSize(4 * 44, 40)
                    holder:SetPoint("TOPLEFT", side * half + 40 + (column - 1) * 210, -60 - (row - 1) * 70)
                    L.Sample(holder, "bar1", true):Update(v, scene[1])
                    drawn = drawn + 1
                end
            end
        end
        Check("construct", "samples drawn", 2 * #A.STYLES * #L.SCENES, drawn)
        Lab.Settle(1)
        CloseSpecialWindows()
        Lab.Settle(0.2)
    end)
    Lab.Finish()
    return
end

-- What a new character sees: nothing chosen but TwichUI's bars.
if view == "default" then
    Lab.Step("as shipped", function()
        Check("state", "nothing of its own", 0, A.Overrides("bar1") + A.Overrides("bar2"))
        Check("state", "bar 2 hides its empty slots", false, A.Get("bar2", "empties"))
        Lab.Settle(1)
        CloseSpecialWindows()   -- the welcome window
        Lab.Settle(0.3)
    end)
    Lab.Finish()
    return
end

Lab.Step("every kind of bar", function()
    A.Set("bar9", "enabled", "on")
    Check("construct", "an extra bar is made when turned on", true, S.headers.bar9 ~= nil and S.headers.bar9:IsShown())
    Check("construct", "its slots", 13, B.Slot(B.Get("bar9.1")))
    Lab.Say("stances", GetNumShapeshiftForms(), "pet bar", tostring(PetHasActionBar and PetHasActionBar()))
    if GetNumShapeshiftForms() > 0 then
        Check("construct", "stance buttons are protected", true, (B.Get("stance.1").button:IsProtected()))
    end
    Check("construct", "pet bar is made", 10, #B.Bar("pet"))
    -- the simulator's macro conditions do not know every word; where it knows this one, the bar must follow it
    if SecureCmdOptionParse("[nopet] none; some") == (UnitExists("pet") and "some" or "none") then
        Check("state", "no pet, no pet bar", UnitExists("pet") and true or false, S.headers.pet:IsShown())
    else Lab.Say("not known to the simulator", "[nopet]") end
    A.Set("bar2", "enabled", "on")
    A.Set("bar2", "frame", "brass")
    A.Set("bar2", "plate", "panel")
    A.Set("bar9", "frame", "minimal")
    A.Set("bar9", "fade", "mouse")
    A.Set("bar9", "restOpacity", 40)
    Check("state", "a bar that waits for the pointer is dim", 40, math.floor(S.headers.bar9:GetAlpha() * 100 + 0.5))
    A.Set("bar2", "show", "combat")
    Check("state", "a combat bar is away in peace", false, S.headers.bar2:IsShown())
    A.Set("bar2", "show", "always")
    Lab.Settle(0.3)
    Check("state", "and back", true, S.headers.bar2:IsShown())
end)

Lab.Step("effects", function()
    local E, D = R.ActionBarEffects, R.BarGlowDraw
    local record, spell
    B.Each(function(one) local a = B.Action(one) if not record and one.bar == "bar1" and a and a.spell then record, spell = one, a.spell end end)
    if not record then Lab.Say("no spell on the first bar") return end
    local overlayed = true
    C_SpellActivationOverlay = C_SpellActivationOverlay or {}
    C_SpellActivationOverlay.IsSpellOverlayed = function(id) return overlayed and id == spell end
    R.frame:GetScript("OnEvent")(R.frame, "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", spell)
    Check("state", "a proc lights its button", "procs", D.WinnerOf(record.button))
    if view == "play" then return end
    overlayed = false
    R.frame:GetScript("OnEvent")(R.frame, "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", spell)
    Check("state", "and lets go", nil, D.WinnerOf(record.button))
end)

if view == "back" then
    Lab.Step("and back to the game's", function()
        Check("interact", "chosen", true, (A.Choose("game")))
        Lab.Settle(0.5)
        Check("state", "off", "off", A.status)
        Check("state", "native bar visible", 1, MainActionBar:GetAlpha())
        Check("state", "ours hidden", false, S.headers.bar1:IsVisible())
        Check("state", "native bar 2 back", UIParent, MultiBarBottomLeft:GetParent())
        local key = GetBindingKey("ACTIONBUTTON1")
        if key then Check("state", "the key has left our button", false, GetBindingAction(key, true):find("^CLICK") ~= nil) end
        StaticPopup_Hide("TWICHUI_RELOAD")
    end)
elseif view == "perf" then
    -- What the bars cost here, in the simulator's own Lua: for comparing one version with the next, not for the game.
    Lab.Step("cost", function()
        local onEvent = R.frame:GetScript("OnEvent")
        local clock = debugprofilestop or function() return os.clock() * 1000 end
        local realTime, tick = GetTime, GetTime()
        GetTime = function() return tick end
        local function Cost(name, times, fn)
            collectgarbage() collectgarbage("stop")
            local memory, began = collectgarbage("count"), clock()
            for i = 1, times do tick = tick + 0.02 fn(i) end
            local spent = clock() - began
            Lab.Say("cost", name, ("%.4f ms each"):format(spent / times), ("%.2f KB each"):format((collectgarbage("count") - memory) / times))
            collectgarbage("restart")
        end
        for i = 2, 10 do A.Set("bar" .. i, "enabled", "on") end
        Lab.Settle(0.3)
        local shown = 0
        B.Each(function(r) if r.button:IsVisible() then shown = shown + 1 end end)
        Lab.Say("cost", "buttons on screen", shown)
        Check("construct", "every bar is there", true, shown >= 120)
        Cost("cooldown event", 200, function() onEvent(R.frame, "SPELL_UPDATE_COOLDOWN") end)
        local first = B.Bar("bar1")[1].button
        local press, enter, leave = first:GetScript("PostClick"), first:GetScript("OnEnter"), first:GetScript("OnLeave")
        Cost("press", 200, function() if press then press(first, "LeftButton", true) end end)
        Cost("pointer in and out", 100, function() if enter then enter(first) leave(first) end end)
        if R.Experience then   -- 2.8: the same work, plus what only the Living Forge does
            local M, K = R.Experience.Motion, R.Experience.Context
            M.StopAll()
            Cost("context change, every bar", 20, function(i) onEvent(R.frame, i % 2 == 1 and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED") end)
            Lab.Settle(3)
            M.StopAll()
            -- what normal play does: one button under the pointer
            Cost("one motion step, one button lighting", 20, function()
                if enter then enter(first) end
                M.Advance(0.02)
                if leave then leave(first) end
                M.Advance(0.02)
            end)
            -- stress: every button at once, first with no textures made yet, then with them made
            local function All(over)
                B.Each(function(r) r.button.twichOver = over end)
                R.ActionBarLight.Refresh()
            end
            All(true)
            Lab.Say("cost", "tweens in the step below", M.Count())
            Cost("first step ever of those (makes textures)", 1, function() M.Advance(0.02) end)
            M.StopAll()
            All(nil)
            M.StopAll()
            All(true)
            Cost("one motion step with those", 4, function() M.Advance(0.02) end)
            All(nil)
            M.StopAll()
            Lab.Say("cost", "tweens left running", M.Count())
        end
        Cost("proc on and off", 100, function(i) onEvent(R.frame, i % 2 == 1 and "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 133) end)
        Cost("page change", 40, function(i) S.headers.bar1:SetAttribute("state-page", tostring(i % 2 + 1)) end)
        do   -- what of that is TwichUI's: the same change with nobody told
            local E, page = R.ActionBarEffects, 0
            for _, how in ipairs({ "with effects off", "without the glow owners" }) do
                if how == "with effects off" then E.Stop() else B.SetLive(false) end
                Cost("page change " .. how, 40, function() page = page + 1 S.headers.bar1:SetAttribute("state-page", tostring(page % 2 + 1)) end)
            end
            B.SetLive(true) E.Start()
        end
        local lab = LibStub("LibActionButton-1.0").eventFrame
        local onLab = lab:GetScript("OnEvent")
        Cost("library cooldown event, every bar on screen", 40, function() onLab(lab, "SPELL_UPDATE_COOLDOWN") end)
        for i = 2, 10 do A.Set("bar" .. i, "show", "never") end
        Lab.Settle(0.3)
        Cost("library cooldown event, one bar on screen", 40, function() onLab(lab, "SPELL_UPDATE_COOLDOWN") end)
        Cost("cooldown event, one bar on screen", 200, function() onEvent(R.frame, "SPELL_UPDATE_COOLDOWN") end)
        for i = 2, 10 do A.Set("bar" .. i, "show", "always") end
        Lab.Settle(0.3)
        Cost("one bar laid out", 20, function() S.Layout("bar1") end)
        Cost("every bar laid out", 5, function() S.Layout() end)
        Cost("keys looked over", 50, function() S.Keys(true) end)
        A.Choose("game")
        Lab.Settle(0.3)
        StaticPopup_Hide("TWICHUI_RELOAD")
        Cost("cooldown event, bars off", 200, function() onEvent(R.frame, "SPELL_UPDATE_COOLDOWN") end)
        GetTime = realTime
    end)
elseif view == "unlock" then
    Lab.Step("Unlock Mode", function()
        R.Unlock.Toggle()
        Lab.Settle(1)
        Check("state", "bar 1 is an element", true, R.Unlock.Get("twichui.actionBar1").available())
    end)
elseif view == "owner" then
    Lab.Step("Interface ownership", function()
        R:OpenSettings("interfaceOwnership")
        Lab.Settle(1)
        Check("state", "provider", "twichui", R.ActionBars.status == "running" and "twichui" or "?")
    end)
elseif view == "settings" or view == "design" then
    Lab.Step("settings", function()
        A.Set("bar9", "enabled", "off")
        R:OpenSettings("actionBars")
        Lab.Settle(1)
        if view == "design" then
            local w = R.SettingsCenter.Workspace()
            Check("interact", "designer opens", true, w ~= nil and w.review.design("whole") and true or false)
            if w.review.designScene then w.review.designScene("proc:button:1") end
            Lab.Settle(1)
        end
    end)
end
Lab.Finish()
