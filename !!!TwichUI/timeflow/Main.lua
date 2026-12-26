-- Timeflow's controller: the switch, the live rail, events, visibility, placement and sounds. Display only: it
-- never casts, targets or chooses anything. Its frames are plain (nothing protected), so combat does not stop it
-- showing, but placement by the player is only offered out of combat.
local R = TwichUI
local C, K, P, V, S = R.TimeflowConfig, R.TimeflowCatalog, R.TimeflowProvider, R.TimeflowView, R.TimeflowStyle
local M = {}
R.Timeflow = M

local EVENTS = { "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD",
    "UPDATE_SHAPESHIFT_FORM", "BAG_UPDATE_COOLDOWN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
local ITEM_EVENTS = { "ACTIONBAR_UPDATE_COOLDOWN", "ACTIONBAR_SLOT_CHANGED" }
local POLL = 0.1

local holder, view, events, driver
local active, rescan, moving, needPlace = false, false, false, false
local since = 0
local F = R.TimeflowFeedback

local function Combat() return InCombatLockdown and InCombatLockdown() and true or false end

-- the view's style from the settings; previews pass their own overrides
function M.Style(overrides)
    local style = {}
    for key in pairs(C.DEFAULTS) do style[key] = C.Get(key) end
    for key, value in pairs(overrides or {}) do style[key] = value end
    local class = UnitClass and select(2, UnitClass("player"))
    style.theme, style.themeKey = S.Theme(style.theme, class, style.classArt)
    if (style.themeKey == "chronomancy" or style.themeKey == "painted") and R.Experience then
        style.reducedMotion = style.reducedMotion or R.Experience.Reduced()
    end
    if style.preset == "command" then
        local lanes = {}
        for _, lane in ipairs(C.LANES) do
            if style["lane" .. lane[1]:sub(1, 1):upper() .. lane[1]:sub(2)] then
                lanes[#lanes + 1] = { id = lane[1], label = C.LaneName(lane[1]) }
            end
        end
        style.lanes = lanes
    end
    return style
end

local function UpdateWarning()
    P.warningLead = C.Get("sounds") and C.Get("soundLevel") ~= "off" and C.Get("advanceWarning") and C.Get("warningLead")
    for _, e in ipairs(P.entries) do e.previousLeft = nil end
end

-- the places and moments the player has ruled out
local function RuledOut()
    if C.Get("hideDead") and UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return true end
    if C.Get("hideMounted") and ((IsMounted and IsMounted()) or (UnitOnTaxi and UnitOnTaxi("player"))) then return true end
    if C.Get("instanceOnly") and IsInInstance and not IsInInstance() then return true end
    if C.Get("groupOnly") and IsInGroup and not IsInGroup() then return true end
    return false
end
local PLACE_EVENTS = { "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_DEAD",
    "PLAYER_ALIVE", "PLAYER_UNGHOST", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA" }
local PLACE = {}
for _, e in ipairs(PLACE_EVENTS) do PLACE[e] = true end

local Tick
local function Visibility()
    if not holder then return end
    local mode = C.Get("visibility")
    local combat = Combat()
    -- Only the opt-in cooldown mode lets the conduit rest between casts
    -- during combat. Keep existing profiles and visible ready docks pinned.
    local followsCooldowns = mode == "busy" or mode == "linger"
    local pinned = moving or mode == "always" or (combat and mode ~= "linger")
        or (followsCooldowns and view.dockShown and view.dockShown > 0)
    local busy = P.Busy()
    local show = active and (pinned or followsCooldowns and (busy or view:Retaining()
        or #view.effects > 0 or view.chronomancyActive and view.chronomancy.cooloff > 0))
    if show and not moving and RuledOut() then show = false end
    holder:SetAlpha((moving or combat) and 1 or C.Get("idleOpacity") / 100)
    view.pinned = pinned and true or false
    if not show then
        if view.intake then F.Cancel(view) end
        holder:Hide()
        view:ResetTemporal()
        view:ClearEffects()
        if not busy then driver:SetScript("OnUpdate", nil) end
        return
    end
    holder:Show()
    view:ChronomancyActivity()
    -- Leaving combat can release a pinned, otherwise idle conduit.
    if not pinned and holder:IsVisible() and view:Retaining() then driver:SetScript("OnUpdate", Tick) end
end

local function Step(elapsed)
    -- A hidden HUD still observes provider changes, with no decorative work.
    local busy = holder:IsVisible() and view:Update(elapsed)
    since = since + elapsed
    if since >= POLL then
        since = 0
        if P.Busy() then P.Refresh(nil) end
    end
    if not busy and not P.Busy() and #view.effects == 0 then
        driver:SetScript("OnUpdate", nil)
        Visibility()
    end
end
Tick = function(_, elapsed)
    local ok, err
    if R.Perf and R.Perf.Call then ok, err = pcall(R.Perf.Call, "timeflow.update", Step, elapsed)
    else ok, err = pcall(Step, elapsed) end
    if not ok then
        driver:SetScript("OnUpdate", nil)
        if R.Fault then R.Fault("Timeflow update", err) end
    end
end
local function Wake()
    if active then driver:SetScript("OnUpdate", Tick) end
    Visibility()
end

local sink = {}
local looking = false
function sink.Wait()
    if looking or not (C_Timer and C_Timer.After) then return end
    looking = true
    C_Timer.After(P.SETTLE, function()
        looking = false
        if active then P.Refresh("settled") end
    end)
end
function sink.Ride(e) view:Ride(e) Wake() end
function sink.Held(e) view:Held(e) Visibility() end
function sink.Idle(e)
    view:Idle(e)
    -- Keep a busy-only rail visible through the synchronous completion.
    if not e.completing then Visibility() end
end
function sink.Approach(e) F.Approach(view, e) end
function sink.Complete(e)
    F.Complete(view, e)
    Wake()
end

local function Place()
    local scale = C.Get("frameScale") / 100
    holder:SetScale(scale)
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "CENTER", C.Get("x") / scale, C.Get("y") / scale)
end

-- A side dock must stay on screen: near that edge it moves above the rail (below it at the top edge).
-- Works from the saved position and our own sizes only.
function M.FitDock(style, screenWidth, screenHeight)
    if not (style.dock and style.dockSide == "before") then return style.dockSide end
    local scale = style.frameScale / 100
    local side = style.direction == "right" and 1 or -1
    local lanes = style.lanes and #style.lanes or 1
    local edge = style.x * side + (style.width / 2 + V.Reach(style, lanes)) * scale
    if edge <= screenWidth / 2 then return "before" end
    return style.y + (style.laneHeight * lanes / 2 + style.iconSize + 24) * scale > screenHeight / 2 and "below" or "above"
end

local function Restyle()
    local style = M.Style()
    style.temporal = true
    if style.themeKey == "painted" then style.unfolding = {} end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if width and width > 0 then style.dockSide = M.FitDock(style, width, height) end
    view:SetStyle(style)
    view.frame:ClearAllPoints()
    view.frame:SetPoint("CENTER", holder, "CENTER")
    holder:SetSize(view.g.width, view.g.height)
    Place()
end

-- the catalog, then the provider, then the rail
local function Retrack(scanBook)
    if not active then return end
    if view.intake then F.Cancel(view) end
    K.Build(scanBook)
    local list = K.Tracked()
    local keep = {}
    for _, c in ipairs(list) do keep[c.source .. ":" .. c.name] = true end
    P.SetTracked(list)
    for key in pairs(view.slots) do if not keep[key] then view:Drop(key) end end
    for i = #view.docked, 1, -1 do
        if not keep[view.docked[i].key] then view:Undock(view.docked[i].key) end
    end
    P.Refresh("sweep")
    Visibility()
end

-- These arrive in bursts (a stance change moves many action slots), so one reread answers the whole burst.
local queued = false
local function Reread()
    queued = false
    if not active then return end
    -- the spellbook is only read out of combat
    if Combat() then rescan = true; P.Refresh("sweep") else Retrack(true) end
end

local function OnEvent(_, event, first, _, spell)
    if event == "SPELL_UPDATE_COOLDOWN" then P.Category(first, spell) end   -- spellID, baseSpellID, category
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        P.Cast(spell)
    elseif PLACE[event] then
        if event == "ZONE_CHANGED_NEW_AREA" then F.Cancel(view); view:StopChronomancy() end
        Visibility()
    elseif event == "PLAYER_REGEN_DISABLED" then
        if moving then M.Move(false) end
        Visibility()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if rescan or K.pending then rescan = false; Retrack(true) end
        if needPlace then needPlace = false; Restyle() end
        Visibility()
    elseif event == "SPELLS_CHANGED" or event == "ACTIONBAR_SLOT_CHANGED" then
        if event == "ACTIONBAR_SLOT_CHANGED" and not C.Get("items") then return end
        if not (C_Timer and C_Timer.After) then Reread()
        elseif not queued then queued = true; C_Timer.After(0, Reread) end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "UPDATE_SHAPESHIFT_FORM" then
        F.Cancel(view)
        P.Refresh("sweep")
        Visibility()
    else
        P.stats.events = P.stats.events + 1
        P.Refresh(event)
    end
end

function M.Supported()
    return C_Spell and C_Spell.GetSpellCooldownDuration and C_CurveUtil and C_CurveUtil.CreateCurve
        and C_DurationUtil and C_DurationUtil.CreateDurationTextBinding and true or false
end

local function Build()
    if holder then return end
    holder = CreateFrame("Frame", "TwichUITimeflow", UIParent)
    holder:SetFrameStrata("MEDIUM")
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    holder:Hide()
    view = V.New(holder)
    -- A parent hide (for example, hiding the whole UI) also invalidates
    -- the old hold. Re-evaluate visibility when the parent returns.
    holder:HookScript("OnHide", function()
        if holder:IsShown() then
            view:ResetTemporal()
            view:ClearEffects()
            F.Cancel(view)
        end
    end)
    holder:HookScript("OnShow", function()
        if active and not view.pinned and not P.Busy() and not view:Retaining() then Visibility() end
    end)
    driver = CreateFrame("Frame")
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnEvent)
    M.view, M.holder = view, holder
end

local function Enable()
    Build()
    active = true
    UpdateWarning()
    P.sink = sink
    for _, e in ipairs(EVENTS) do pcall(events.RegisterEvent, events, e) end
    for _, e in ipairs(PLACE_EVENTS) do pcall(events.RegisterEvent, events, e) end
    pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player")
    if C.Get("items") then for _, e in ipairs(ITEM_EVENTS) do pcall(events.RegisterEvent, events, e) end end
    Restyle()
    Retrack(true)
end

local function Disable()
    if not active then return end
    M.Move(false)
    active = false
    events:UnregisterAllEvents()
    driver:SetScript("OnUpdate", nil)
    F.Cancel(view)
    P.Release()
    P.sink = nil
    view:Clear()
    holder:Hide()
end

function M.Refresh()
    if R:Enabled("timeflow") and M.Supported() and TwichUIDB then
        if active then Disable() end
        Enable()
    else
        Disable()
    end
end

function M.Active() return active end

-- Drag to place. Not offered in combat; a combat start ends it where it is.
function M.Move(on)
    if not holder then return false end
    if on == nil then on = not moving end
    if on and (Combat() or not active or not C.CanEdit()) then return false end
    if on == moving then return true end
    moving = on
    if on then
        holder:EnableMouse(true)
        holder:RegisterForDrag("LeftButton")
        holder:SetScript("OnDragStart", holder.StartMoving)
        holder:SetScript("OnDragStop", holder.StopMovingOrSizing)
        holder:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then M.Move(false) end end)
        Visibility()
        R.Print("Drag Timeflow, then right-click it to save.")
    else
        holder:StopMovingOrSizing()
        local x, y = holder:GetCenter()
        local ux, uy = UIParent:GetCenter()
        local s, us = holder:GetEffectiveScale(), UIParent:GetEffectiveScale()
        holder:EnableMouse(false)
        holder:SetScript("OnDragStart", nil)
        if x and ux and us > 0 then
            C.Set("x", math.floor((x * s - ux * us) / us + 0.5))
            C.Set("y", math.floor((y * s - uy * us) / us + 0.5))
        end
        Place()
        Visibility()
    end
    return true
end

function M.Report()
    local s = P.stats
    local version, build = GetBuildInfo()
    local riding = 0
    for _, e in ipairs(P.entries) do if e.state == "riding" then riding = riding + 1 end end
    R.Print("Timeflow report")
    print(("client %s.%s | supported %s | renderer native-statusbar | on %s"):format(tostring(version), tostring(build),
        tostring(M.Supported()), tostring(active)))
    print(("visibility %s | linger %d s | calm energy %s | holding %s"):format(
        C.Get("visibility"), C.Get("lingerDuration"), tostring(C.Get("calmEnergy")),
        tostring(view ~= nil and view.lingerLeft ~= nil)))
    print(("tracked %d | riding %d | events %d | starts %d (in combat %d, already running %d)"):format(
        #P.entries, riding, s.events, s.starts, s.combatStarts, s.adopted))
    print(("completed %d | ended silently %d | held %d | unknown reads %d | durations hidden %d, readable %d"):format(
        s.completed, s.silent, s.held, s.unknown, s.secretDurations, s.plainDurations))
    local function Has(value) return value and "yes" or "no" end
    print(("client has: duration %s | curve %s | text binding %s | formatter %s | charge duration %s"):format(
        Has(C_Spell and C_Spell.GetSpellCooldownDuration), Has(C_CurveUtil and C_CurveUtil.CreateCurve),
        Has(C_DurationUtil and C_DurationUtil.CreateDurationTextBinding),
        Has(C_StringUtil and C_StringUtil.CreateSecondsFormatter), Has(C_Spell and C_Spell.GetSpellChargeDuration)))
    local wanted = 0
    for _, e in ipairs(K.all or {}) do if e.tracked then wanted = wanted + 1 end end
    print(("not shown, over the limit of %d: %d | text binding error: %s"):format(K.MAX,
        math.max(0, wanted - K.MAX), view and view.lastError and "yes" or "no"))
    local noTime = 0
    for _, e in ipairs(P.entries) do if e.unread then noTime = noTime + 1 end end
    print(("abilities the client gave no timing for: %d | items tracked: %d"):format(noTime,
        (function() local n = 0 for _, e in ipairs(P.entries) do if e.source == "item" then n = n + 1 end end return n end)()))
    local charged = 0
    for _, e in ipairs(P.entries) do if e.charges then charged = charged + 1 end end
    print(("item cooldown reads the client hid: %d"):format(s.itemHidden))
    print(("cooldowns left out in combat, not your cast: %d | casts readable: %s"):format(s.notCast,
        P.castsHidden and "no" or P.sawCast and "yes" or "none seen"))
    print(("abilities with charges: %d | charge count in combat: hidden %d, readable %d"):format(charged,
        s.chargeHidden, s.chargeReadable))
    if view and debugprofilestop then
        -- measured on request, on the rail as it is now; /tuidiag records it over real play
        local from = debugprofilestop()
        for _ = 1, 50 do view:Update(0) end
        print(("one update of the rail now: %.3f ms (%d moving) | over time: /tuidiag, timeflow.update"):format(
            (debugprofilestop() - from) / 50, riding))
    end
    print(("errors %d%s"):format(s.errors, P.firstError and (" | first: " .. P.firstError) or ""))
end

function M.Command(arg)
    local word, rest = (arg or ""):match("^(%S*)%s*(.-)$")
    if word == "" then
        R:OpenSettings("timeflow")
    elseif word == "report" then M.Report()
    elseif word == "list" then
        for _, e in ipairs(P.entries) do print(("  %s: %s, %s"):format(e.name, e.lane, e.state)) end
    elseif word == "add" then
        local name = K.Add(rest)
        R.Print(name and ("Timeflow now tracks " .. name .. ".") or "Timeflow found no spell by that name or ID.")
    elseif word == "remove" and rest ~= "" then
        C.SetRule(rest, "track", false)
        R.Print("Timeflow no longer tracks %s.", rest)
    elseif word == "move" then
        if not M.Move() then R.Print("Turn Timeflow on and leave combat to move it.") end
    else
        R.Print("/tui timeflow [add <spell> | remove <spell> | list | move | report]")
    end
end

local audioSettings = { sounds=true, soundLevel=true, readySound=true, importantSound=true,
    multipleSound=true, advanceWarning=true, warningLead=true, warningSound=true, ambientSound=true }
C.Subscribe(function(key)
    if key == "lingerDuration" or key == "calmEnergy" then
        if not active then return end
        if key == "lingerDuration" and view.lingerLeft then
            local remaining = view.lingerLeft + C.Get(key) - view.style[key]
            view.lingerLeft = remaining > 0 and remaining or nil
        end
        view.style[key] = C.Get(key)
        Visibility()
        return
    end
    if R.Experience and R.Experience.Audio then F.Stop() end
    if not active then return end
    F.Cancel(view)
    UpdateWarning()
    if audioSettings[key] then return end
    if key == "items" then M.Refresh() return end
    if Combat() then needPlace = true end
    Restyle()
    if key == nil or key == "spells" or key == "autoTrack" or key == "minCooldown" then Retrack(false)
    else Visibility() end
end)
R:OnInit(function()
    if R.Experience then
        R.Experience.OnChange(function(key)
            if key ~= "preview" then
                F.Stop()
                if active then F.Cancel(view) end
                if active and view.chronomancyActive then Restyle(); Wake() end
            end
        end)
    end
    if R:Enabled("timeflow") then M.Refresh() end
end)
R:On("PLAYER_LOGIN", function() if R:Enabled("timeflow") then M.Refresh() end end)

if R.Perf and R.Perf.Gauge then
    R.Perf.Gauge("timeflow.tracked", { label = "Timeflow tracked abilities", unit = "count", kind = "state",
        read = function() return #P.entries end })
    R.Perf.Gauge("timeflow.updating", { label = "Timeflow update loop running", unit = "count", kind = "listeners",
        read = function() return driver and driver:GetScript("OnUpdate") and 1 or 0 end })
end
