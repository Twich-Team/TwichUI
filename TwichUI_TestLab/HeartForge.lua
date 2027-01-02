-- Opt-in Forever experiment. Event payloads and widget values never enter its report.
local R = TwichUI
local Theme, Resources = R.DesignTheme, R.ClassBarResources
local V, E = R.TestLab.HeartForgeView, R.TestLab.HeartForgeEffects
local Review = R.TestLab.HeartForgeReview
local X, Perf = R.Experience, R.Perf
local HF = {}
R.TestLab.HeartForge = HF

local view, castView, button, listener, run, activeCast, pendingStop
local castX, castY = 0, V.castBottom
local heldCast
local selectedProfile, liveViews = V.default, {}
local revision = "second-forging"
local marks = { target = true, menu = true, binding = true, coexist = true, health = true, mana = true,
    form = true, combo = true, incoming = true, shield = true, healabsorb = true, overflow = true,
    cast = true, channel = true, finish = true, interrupt = true, cancel = true, critical = true,
    art = true, reduced = true, fallback = true, reload = true, taint = true, ward = true, soul = true,
    castedge = true, predictionedge = true }

local function Plain(value, kind)
    if not issecretvalue(value) and type(value) == kind then return value end
end

local function Count(key, result)
    local phase = InCombatLockdown() and "combat." or "open."
    local entry = phase .. key .. "." .. result
    local counts = run.report.counts
    counts[entry] = (counts[entry] or 0) + 1
end

local function Try(key, fn, ...)
    if not fn then Count(key, "unavailable"); return false end
    if not pcall(fn, ...) then Count(key, "rejected"); return false end
    Count(key, "accepted")
    return true
end

local function Fill(bar, maximum, value)
    if issecretvalue(maximum) then
        bar.plainMaximum = nil
        bar:SetMinMaxValues(0, maximum)
    elseif bar.plainMaximum ~= maximum then
        bar:SetMinMaxValues(0, maximum)
        bar.plainMaximum = maximum
    end
    bar:SetValue(value)
end

local function PaintBar(key, bar, maximum, value)
    local secretMax, secretValue = issecretvalue(maximum), issecretvalue(value)
    local result, visible = "accepted", true
    if type(maximum) ~= "number" or type(value) ~= "number" then
        result, visible = "unavailable", false
    elseif not secretMax and maximum <= 0 then
        result, visible = "empty-range", false
    elseif not pcall(Fill, bar, maximum, value) then
        result, visible = "rejected", false
    elseif secretMax and secretValue then
        result = "restricted-both"
    elseif secretMax then
        result = "restricted-max"
    elseif secretValue then
        result = "restricted-value"
    end
    Count(key, result)
    bar:SetShown(visible)
    return visible
end

local function Make(profile)
    local pair = liveViews[profile]
    if not pair then
        local theme = Theme.New()
        local vitals = V.Vitals(UIParent, theme, true, profile)
        vitals:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, V.bottom)
        pair = { vitals = vitals, cast = V.Cast(UIParent, theme, profile) }
        liveViews[profile] = pair
    end
    view, castView = pair.vitals, pair.cast
    castView:ClearAllPoints()
    castView:SetPoint("BOTTOM", UIParent, "BOTTOM", castX, castY)

    -- Visual frames and caster are independent of the protected player hit area.
    if not button then
        button = CreateFrame("Button", "TwichUIHeartForgeProbeButton", UIParent, "SecureUnitButtonTemplate")
        button:Hide()
    end
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("unit", "player")
    button:SetAttribute("*type1", "target")
    button:SetAttribute("*type2", "togglemenu")
    button:SetSize(view.layout.width, view.layout.height)
    button:ClearAllPoints()
    button:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, V.bottom)
    button:SetFrameLevel(view:GetFrameLevel() + 10)
    listener = listener or CreateFrame("Frame")
end

local function Health()
    local maximum, current = UnitHealthMax("player"), UnitHealth("player", false)
    if not PaintBar("health", view.health, maximum, current) then return false end
    local text = view.healthText
    text:SetShown(Try("health-text", text.SetFormattedText, text, "%d / %d", current, maximum))
    if run.curve then
        local ok = Try("last-stand", function()
            E.LastStand(view, UnitHealthPercent("player", false, run.curve))
        end)
        view.critical:SetShown(ok)
        view.rim:SetShown(ok)
    else
        view.critical:Hide()
        view.rim:Hide()
    end
    return true
end

local function ReleaseInput()
    if not run.bound then return end
    button:Hide()
    Count("unbind", R.BindingClicks.Unregister(button) and "accepted" or "rejected")
    run.bound = false
end

local function Fallback()
    if not run.vitals then return end
    run.vitals = false
    Count("health-fallback", "activated")
    E.ResetVitals(view)
    V.HideVitals(view)
    if InCombatLockdown() then
        -- The native provider remains active. Retain a visible explanation on
        -- the protected click area until the game allows its removal.
        view.fallback:Show()
    else
        ReleaseInput()
        view:Hide()
    end
    R.Print("Heart Forge handed vitals back to the native UI.")
end

local function HealthUpdate()
    local ok, ready = pcall(Health)
    if not ok or not ready then Fallback(); return false end
    return true
end

local function Identity()
    local _, class = UnitClass("player")
    class = Plain(class, "string")
    run.resourceContext.class = class
    V.SetClass(view, class)
    view.awake:SetVertexColor(Resources.ClassColor(class))
    Count("identity", "resolved")
end

local function PowerContext()
    local power, token, r, g, b = UnitPowerType("player")
    local ctx = run.resourceContext
    ctx.powerType, ctx.token = Plain(power, "number"), Plain(token, "string")
    ctx.r, ctx.g, ctx.b = Plain(r, "number"), Plain(g, "number"), Plain(b, "number")
    run.primary = Resources.Resolve("primary", ctx)
    run.combo = Resources.Resolve("secondary", ctx)
    run.offFormMana = Resources.Resolve("tertiary", ctx)
    if run.primary then V.SetPowerColor(view, Resources.Color(ctx.token, ctx)) end
    if run.offFormMana then view.mana:SetStatusBarColor(Resources.Color("MANA", ctx)) end
    Count("power-context", "resolved")
end

local function Combo()
    if run.combo and GetComboPoints and Plain(UnitPowerMax("player", Enum.PowerType.ComboPoints), "number")
        and Plain(GetComboPoints("player", "target"), "number") then
        -- The shared segmented provider does Lua arithmetic on eligible plain inputs.
        local probe = run.comboProvider
        probe.Read = run.combo.Read
        local state = Resources.Read(probe, run.resourceContext)
        if state.ok then PaintBar("combo", view.resource, state.max, state.cur); return end
    end
    if run.combo then Count("combo", "unavailable") end
    view.resource:Hide()
end

local function PowerValues(token)
    local ctx = run.resourceContext
    if not token or token == ctx.token then
        if run.primary then
            local maximum, current = UnitPowerMax("player", ctx.powerType), UnitPower("player", ctx.powerType)
            local ready = PaintBar("power", view.power, maximum, current)
            if view.powerText then
                local text = view.powerText
                text:SetShown(ready and Try("power-text", text.SetFormattedText, text, "%d / %d", current, maximum))
            end
        else
            view.power:Hide()
            if view.powerText then view.powerText:Hide() end
        end
    end
    if not token or token == "COMBO_POINTS" then Combo() end
    if not token or token == "MANA" then
        if run.offFormMana then
            local mana = Enum.PowerType.Mana
            PaintBar("off-form-mana", view.mana, UnitPowerMax("player", mana), UnitPower("player", mana))
        else
            view.mana:Hide()
        end
    end
end

local function DrawPrediction(calc)
    UnitGetDetailedHealPrediction("player", "player", calc)
    local maximum = calc:GetMaximumHealth()
    local amount, _, _, overheal = calc:GetIncomingHeals()
    local shield, overshield = calc:GetDamageAbsorbs()
    local healAbsorb, overhealAbsorb = calc:GetHealAbsorbs()
    -- The compact strips show separate native quantities against max health.
    -- Full-health shielding stays visible because the damage clamp uses max health.
    PaintBar("damage-absorb", view.shield, maximum, shield)
    if run.prediction == "edge" and view.edge and PaintBar("incoming-edge", view.edge, maximum, amount) then
        view.incoming:Hide()
    else
        if view.edge then view.edge:Hide() end
        PaintBar("incoming", view.incoming, maximum, amount)
    end
    if run.prediction ~= "diagnostic" then return end
    PaintBar("diagnostic-incoming", view.debugIncoming, maximum, amount)
    PaintBar("diagnostic-damage-absorb", view.debugShield, maximum, shield)
    PaintBar("heal-absorb", view.healAbsorb, maximum, healAbsorb)
    view.overheal:SetShown(Try("incoming-clamp", view.overheal.SetAlphaFromBoolean, view.overheal, overheal, 1, 0))
    view.overshield:SetShown(Try("shield-clamp", view.overshield.SetAlphaFromBoolean, view.overshield, overshield, 1, 0))
    view.overhealAbsorb:SetShown(Try("heal-absorb-clamp", view.overhealAbsorb.SetAlphaFromBoolean,
        view.overhealAbsorb, overhealAbsorb, 1, 0))
end

local function Prediction()
    if run.calculator and Try("calculator", DrawPrediction, run.calculator) then return end
    E.ResetWard(view)
    view.incoming:Hide()
    view.shield:Hide()
    view.debugIncoming:Hide()
    view.debugShield:Hide()
    view.healAbsorb:Hide()
    view.overheal:Hide()
    view.overshield:Hide()
    view.overhealAbsorb:Hide()
    if view.edge then view.edge:Hide() end
end

-- A bounded cast-only trial can restore alpha from any interruption path
-- because it requires an unprotected stock frame that already ignores clicks.
local function ReleaseCast()
    local lease = heldCast
    if not lease then return end
    heldCast = nil
    lease.timer:Cancel()
    local read, current = pcall(lease.frame.GetAlpha, lease.frame)
    current = read and Plain(current, "number") or nil
    if current and current ~= 0 then Count("cast-hold", "ownership-changed"); return end
    local ok = pcall(lease.frame.SetAlpha, lease.frame, lease.alpha)
    local verified, alpha = pcall(lease.frame.GetAlpha, lease.frame)
    Count("cast-hold", ok and verified and Plain(alpha, "number") == lease.alpha and "restored" or "restore-failed")
end

local function Cast(mode)
    local key = "timer-" .. mode
    local source, info = UnitCastingDuration, UnitCastingInfo
    if mode == "channel" then source, info = UnitChannelDuration, UnitChannelInfo end
    local ok, duration
    if source then ok, duration = pcall(source, "player") end
    E.ClearCast(castView)
    if not source then Count(key, "unavailable")
    elseif not ok then Count(key, "read-rejected")
    elseif issecretvalue(duration) then Count(key, "restricted")
    elseif duration == nil then Count(key, "unavailable")
    else
        local direction = mode == "cast" and Enum.StatusBarTimerDirection.ElapsedTime or Enum.StatusBarTimerDirection.RemainingTime
        if Try(key, castView.bar.SetTimerDuration, castView.bar, duration, Enum.StatusBarInterpolation.Immediate, direction) then
            local caption = castView.caption
            caption:SetText(mode == "cast" and "Casting" or "Channeling")
            if info then
                Try("cast-text", function()
                    local name = info("player")
                    if issecretvalue(name) or type(name) == "string" then caption:SetText(name) end
                end)
            end
            castView.bar:Show()
            castView:Show()
            E.CastEdge(castView, run.flowEdge, run.forceReduced)
            activeCast = mode
            return
        end
    end
    ReleaseCast()
    castView:Hide()
    activeCast = nil
end

local function EndCast(softStop)
    ReleaseCast()
    local wasActive = activeCast ~= nil
    activeCast = nil
    if wasActive then Count("cast-flow", softStop and "neutral-stop" or "clear") end
    E.EndCast(castView, false)
end

local function Save()
    TwichUIDeveloperLabDB = TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.heartForge = run.report
end

local function Stop()
    if not run then return end
    if InCombatLockdown() then
        pendingStop = true
        Count("stop", "deferred")
        return R.Print("Heart Forge will stop when combat ends.")
    end
    listener:UnregisterAllEvents()
    listener:SetScript("OnEvent", nil)
    E.ResetVitals(view)
    EndCast(false)
    ReleaseInput()
    view:Hide()
    Count("stop", pendingStop and "after-combat" or "accepted")
    run.report.stopped = true
    Save()
    run, pendingStop = nil, nil
    R.Print("Heart Forge stopped. /reload or log out to flush the report.")
end

local updates = {
    UNIT_HEALTH = "vitals", UNIT_MAXHEALTH = "vitals",
    UNIT_POWER_UPDATE = "power-update", UNIT_POWER_FREQUENT = "power", UNIT_MAXPOWER = "power", UNIT_DISPLAYPOWER = "power-context",
    UNIT_HEAL_PREDICTION = "prediction", UNIT_ABSORB_AMOUNT_CHANGED = "prediction", UNIT_HEAL_ABSORB_AMOUNT_CHANGED = "prediction",
    UNIT_SPELLCAST_START = "cast", UNIT_SPELLCAST_DELAYED = "cast",
    UNIT_SPELLCAST_CHANNEL_START = "channel", UNIT_SPELLCAST_CHANNEL_UPDATE = "channel",
    UNIT_SPELLCAST_STOP = "cast-end", UNIT_SPELLCAST_CHANNEL_STOP = "channel-end",
    UNIT_SPELLCAST_FAILED = "end", UNIT_SPELLCAST_INTERRUPTED = "end", UNIT_SPELLCAST_SUCCEEDED = "signal",
}
local globalEvents = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "UPDATE_SHAPESHIFT_FORM", "PLAYER_TARGET_CHANGED", "COMBO_TARGET_CHANGED", "ADDON_RESTRICTION_STATE_CHANGED",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }

local function Update(kind, event, token, allowChannelSettle)
    if kind == "cast" or kind == "channel" then
        if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then ReleaseCast() end
        Cast(kind)
        return
    end
    if kind == "end" then EndCast(false); return end
    if kind == "cast-end" and activeCast == "cast" or kind == "channel-end" and activeCast == "channel" then
        EndCast(kind == "cast-end" or allowChannelSettle)
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then EndCast(false) end
    if event == "PLAYER_REGEN_DISABLED" then ReleaseCast() end
    if not run.vitals then
        if event == "PLAYER_REGEN_ENABLED" then ReleaseInput(); view:Hide() end
        return
    end
    if kind == "vitals" then
        if HealthUpdate() then Prediction() end
    elseif kind == "power" then
        PowerValues(token)
    elseif kind == "power-update" then
        -- Continuous providers already use UNIT_POWER_FREQUENT. The shared
        -- segmented combo provider also needs the lower-frequency update.
        if token == "COMBO_POINTS" or not token and run.combo then Combo() end
    elseif kind == "prediction" then Prediction()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if not HealthUpdate() then return end
        if event == "PLAYER_ENTERING_WORLD" then Identity() end
        PowerContext(); PowerValues(); Prediction()
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        if HealthUpdate() then Prediction() end
    elseif kind == "power-context" or event == "UPDATE_SHAPESHIFT_FORM" then
        PowerContext(); PowerValues()
    elseif event == "PLAYER_TARGET_CHANGED" or event == "COMBO_TARGET_CHANGED" then
        if run.combo then Combo() end
    end
end

local function OnEvent(_, event, owner, powerToken, ...)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        owner = Plain(owner, "string")
        if owner == "TwichUI_TestLab" or owner == "TwichUI_DeveloperLab" or owner == "!!!TwichUI" then
            Count(event, "twichui")
        else
            Count(event, "other-or-unknown")
        end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" and pendingStop then Stop(); return end
    Count(event, "observed")
    local kind = updates[event]
    local token, allowChannelSettle
    if kind == "power" or kind == "power-update" then token = Plain(powerToken, "string") end
    if kind == "channel-end" then
        -- The fourth channel-stop payload is the interrupting actor, when exposed.
        -- A restricted actor gives us no eligibility for a decorative settle.
        local interruptingActor = select(2, ...)
        allowChannelSettle = not issecretvalue(interruptingActor) and interruptingActor == nil
    end
    if not pcall(Perf.Call, "heartForge.update", Update, kind, event, token, allowChannelSettle) then
        Count(event, "handler-error")
        Stop()
    end
end

local function Register(method, event, ...)
    local ok = Try(event, method, listener, event, ...)
    if ok and not listener:IsEventRegistered(event) then Count(event, "not-registered") end
end

local function Start(requested)
    if run then return R.Print("Heart Forge is already active.") end
    if InCombatLockdown() then return R.Print("Heart Forge starts out of combat.") end
    local version, build, _, interface = GetBuildInfo()
    if interface ~= 16001 or not issecretvalue then return R.Print("Heart Forge needs the audited Forever API.") end
    if not (V and Resources and R.BindingClicks and X and X.Motion and Perf) then
        return R.Print("Heart Forge needs the shared 2.10 services.")
    end
    local profileKey = requested ~= "" and requested or selectedProfile
    local profile = V.profiles[profileKey]
    if not profile then return R.Print("Heart Forge profiles: compact, signature, expanded.") end
    selectedProfile = profileKey
    local w, h = GetPhysicalScreenSize()
    run = { report = { revision = revision, profile = profileKey, version = version, build = build,
        interface = interface, width = w, height = h, scale = UIParent:GetEffectiveScale(), counts = {}, observations = {} },
        profile = profile, comboProvider = { state = {} }, resourceContext = {}, vitals = true, prediction = "compact" }
    if not Try("view-init", Make, profile) then
        Count("start", "native-fallback")
        Save()
        run = nil
        return R.Print("Heart Forge: panel initialization failed. Native UI is available.")
    end
    if CreateUnitHealPredictionCalculator then
        Try("calculator-init", function()
            local calc = CreateUnitHealPredictionCalculator()
            calc:SetDamageAbsorbClampMode(Enum.UnitDamageAbsorbClampMode.MaximumHealth)
            calc:SetIncomingHealClampMode(Enum.UnitIncomingHealClampMode.MissingHealth)
            calc:SetIncomingHealOverflowPercent(1)
            run.calculator = calc
        end)
    end
    if C_CurveUtil and C_CurveUtil.CreateCurve and UnitHealthPercent then
        Try("last-stand-init", function()
            local curve = C_CurveUtil.CreateCurve()
            curve:AddPoint(0, 1)
            curve:AddPoint(.20, 1)
            curve:AddPoint(.25, 0)
            curve:AddPoint(1, 0)
            run.curve = curve
        end)
    end
    local ok, healthReady = pcall(Health)
    if not ok or not healthReady then
        Count("start", "native-fallback")
        Save()
        run = nil
        return R.Print("Heart Forge: health initialization failed. Native UI is available.")
    end
    if not R.BindingClicks.Register(button) then
        Count("start", "binding-fallback")
        Save()
        run = nil
        return R.Print("Heart Forge: the shared click compiler did not register the button.")
    end
    run.bound = true
    view.fallback:Hide()
    view.diagnostics:Hide()
    Try("identity-init", Identity)
    if not Try("power-init", function() PowerContext(); PowerValues() end) then
        view.power:Hide(); view.resource:Hide(); view.mana:Hide()
    end
    Prediction()
    for event in pairs(updates) do Register(listener.RegisterUnitEvent, event, "player") end
    for _, event in ipairs(globalEvents) do Register(listener.RegisterEvent, event) end
    listener:SetScript("OnEvent", OnEvent)
    Count("start", "accepted")
    Save()
    if view.readout then view.readout:Show() end
    view:Show()
    button:Show()
    R.Print("Heart Forge %s is active beside native frames. /tui dev heartforge help", profile.name)
end

-- Same-stack reversible suppression. Refuse a hierarchy shared with other units or the player cast bar.
local function Under(child, ancestor)
    while child do
        if child == ancestor then return true end
        child = child:GetParent()
    end
    return false
end

local function HasNativeDependents(stock)
    return Under(PetFrame, stock) or Under(PetCastingBarFrame, stock) or Under(TargetFrame, stock)
        or Under(PartyFrame, stock) or Under(CompactRaidFrameContainer, stock)
end

local function HoldCast()
    if not run or heldCast or not activeCast or InCombatLockdown() then
        return R.Print("Heart Forge cast hold needs an active cast out of combat.")
    end
    local stock = PlayerCastingBarFrame
    if not stock or stock:IsForbidden() or not stock:IsVisible() or HasNativeDependents(stock)
        or Plain(stock:IsProtected(), "boolean") ~= false
        or Plain(stock:IsMouseClickEnabled(), "boolean") ~= false
        or not (C_Timer and C_Timer.NewTimer) then
        Count("cast-hold", "not-eligible")
        return R.Print("Heart Forge cast hold needs a visible, unprotected stock cast bar with mouse clicks off.")
    end
    local alpha = Plain(stock:GetAlpha(), "number")
    if not alpha or alpha <= 0 then
        Count("cast-hold", "ownership-unknown")
        return R.Print("Heart Forge: stock cast bar ownership is uncertain.")
    end
    heldCast = { frame = stock, alpha = alpha, timer = C_Timer.NewTimer(1.25, ReleaseCast) }
    if not pcall(stock.SetAlpha, stock, 0) or Plain(stock:GetAlpha(), "number") ~= 0 then
        Count("cast-hold", "rejected")
        ReleaseCast()
        return R.Print("Heart Forge: native cast hold was rejected.")
    end
    Count("cast-hold", "applied")
    R.Print("Heart Forge: native cast bar held for up to 1.25 seconds.")
end

local function Roundtrip(kind)
    local key = "roundtrip-" .. kind
    if not run or (kind == "player" and not run.vitals) or InCombatLockdown() then
        if run then Count(key, "not-eligible") end
        return R.Print("Heart Forge roundtrip requires an eligible probe out of combat.")
    end
    local stock = kind == "player" and PlayerFrame or nil
    if kind == "cast" then stock = PlayerCastingBarFrame end
    if not stock or stock:IsForbidden() or not stock:IsVisible() then
        Count(key, "unavailable"); return R.Print("Heart Forge: native frame is unavailable or hidden.")
    end
    if HasNativeDependents(stock) or (kind == "player" and Under(PlayerCastingBarFrame, stock)) then
        Count(key, "shared-hierarchy"); return R.Print("Heart Forge: this frame shares its hierarchy with a native dependent.")
    end
    local alpha = Plain(stock:GetAlpha(), "number")
    local mouse = Plain(stock:IsMouseClickEnabled(), "boolean")
    if alpha == nil or alpha <= 0 or mouse == nil then
        Count(key, "ownership-unknown"); return R.Print("Heart Forge: native frame ownership is uncertain.")
    end
    local applied = pcall(function()
        stock:SetAlpha(0)
        stock:SetMouseClickEnabled(false)
        assert(Plain(stock:GetAlpha(), "number") == 0 and Plain(stock:IsMouseClickEnabled(), "boolean") == false)
    end)
    local restoredAlpha = pcall(stock.SetAlpha, stock, alpha)
    local restoredMouse = pcall(stock.SetMouseClickEnabled, stock, mouse)
    local restored = restoredAlpha and restoredMouse and Plain(stock:GetAlpha(), "number") == alpha
        and Plain(stock:IsMouseClickEnabled(), "boolean") == mouse
    Count(key, restored and (applied and "restored" or "rejected") or "restore-failed")
    R.Print(restored and (applied and "Heart Forge: suppression and restoration readback passed."
        or "Heart Forge: suppression rejected; stock state restored.") or "Heart Forge: restoration failed. Reload out of combat.")
end

local function SetPrediction(mode)
    if not run or not run.vitals then return end
    if mode == "edge" then
        if view.reconstructed then return R.Print("Preview Signature's health-edge candidate in the static Overlays review.") end
        if not view.edge and InCombatLockdown() then return R.Print("Arm the Heart Forge edge probe out of combat.") end
        if not Try("edge-anchor", V.Edge, view) then return end
    end
    run.prediction = mode
    view.diagnostics:SetShown(mode == "diagnostic")
    if mode ~= "edge" and view.edge then view.edge:Hide() end
    Count("prediction-mode", mode)
    Prediction()
end

local function SetFlow(mode)
    if not run then return R.Print("Start Heart Forge before selecting a cast flow mode.") end
    if mode == "edge" and castView.reconstructed then
        return R.Print("Preview Signature's cast-edge candidate in the static Casting review.")
    end
    if mode == "edge" and not castView.flowEdge then
        if InCombatLockdown() then return R.Print("Arm the Heart Forge cast edge probe out of combat.") end
        if not Try("flow-anchor", V.CastEdge, castView) then return R.Print("Heart Forge cast edge is unavailable.") end
    end
    run.flowEdge = mode == "edge"
    E.CastEdge(castView, run.flowEdge and activeCast ~= nil, run.forceReduced)
    Count("flow-mode", mode)
end

local function Assets()
    if InCombatLockdown() then return R.Print("Check Heart Forge artwork out of combat.") end
    local results = V.CheckAssets()
    local accepted, rejected = 0, 0
    for name, result in pairs(results) do
        if result == "assigned" then accepted = accepted + 1
        else rejected = rejected + 1; R.Print("Heart Forge texture rejected: %s", name) end
    end
    local _, build = GetBuildInfo()
    local w, h = GetPhysicalScreenSize()
    TwichUIDeveloperLabDB = TwichUIDeveloperLabDB or {}
    TwichUIDeveloperLabDB.heartForgeArtwork = { revision = revision, build = build, width = w, height = h, results = results }
    R.Print("Heart Forge texture assignments: %d accepted, %d rejected. Inspect the preview for visible decoding.", accepted, rejected)
end

local function CastPosition(x, y)
    if not castView or InCombatLockdown() or not (x and y) then return end
    local profile = run and run.profile or V.profiles[selectedProfile]
    local limit = math.max(0, (UIParent:GetWidth() - profile.castWidth) / 2)
    castX = math.max(-limit, math.min(limit, x))
    castY = math.max(0, math.min(UIParent:GetHeight() - profile.castHeight, y))
    castView:ClearAllPoints()
    castView:SetPoint("BOTTOM", UIParent, "BOTTOM", castX, castY)
end

local function SelectProfile(key)
    local profile = V.profiles[key]
    if not profile then
        R.Print("Heart Forge profile: %s. Choose compact, signature, or expanded.", V.profiles[selectedProfile].name)
        return
    end
    selectedProfile = key
    R.Print("Heart Forge profile for the next start: %s.", profile.name)
end

function HF.Command(arg)
    local cmd, a, b = arg:match("^(%S*)%s*(%S*)%s*(%S*)$")
    if cmd == "start" then Start(a)
    elseif cmd == "stop" then Stop()
    elseif cmd == "profile" then SelectProfile(a)
    elseif cmd == "compare" and not InCombatLockdown() then V.Compare(SelectProfile, selectedProfile)
    elseif cmd == "preview" and not InCombatLockdown() then V.Preview(V.profiles[a] or V.profiles[selectedProfile])
    elseif cmd == "review" and not InCombatLockdown() then
        if a ~= "capture" then return Review.Show(a) end
        if b == "vitals" then return R.TestLab.PersonalVitalsReview.Capture() end
        if b == "live" then return R.TestLab.PersonalVitalsLiveReview.Capture() end
        if b == "ward" or b == "stand" then return R.TestLab.PersonalVitalsLiveReview.Capture(b) end
        if b == "cast" then return R.TestLab.PersonalCastReview.Capture() end
        if run then return R.Print("Stop the live Heart Forge probe before capturing the material fixtures.") end
        Review.Capture(b)
    elseif cmd == "playback" then
        R.Print("Heart Forge motion playback is paused for material review. Use /tui dev heartforge review.")
    elseif cmd == "assets" then Assets()
    elseif cmd == "castpos" then CastPosition(tonumber(a), tonumber(b))
    elseif cmd == "holdcast" then HoldCast()
    elseif cmd == "flow" and (a == "simple" or a == "edge") then SetFlow(a)
    elseif cmd == "prediction" and (a == "compact" or a == "diagnostic" or a == "edge") then SetPrediction(a)
    elseif cmd == "fallback" and run and run.vitals then
        Count("health-fallback", "manual-test")
        Fallback()
    elseif cmd == "roundtrip" and (a == "player" or a == "cast") then Roundtrip(a)
    elseif cmd == "motion" and run and (a == "reduced" or a == "normal") then
        run.forceReduced = a == "reduced"
        if run.forceReduced then
            if run.vitals then E.ResetWard(view) end
            if activeCast then E.ClearCast(castView) else E.EndCast(castView, false, true) end
        elseif activeCast then
            E.CastEdge(castView, run.flowEdge, false)
        end
        Count("motion", a)
        R.Print("Heart Forge motion: %s.", a)
    elseif cmd == "mark" and run and marks[a] and (b == "pass" or b == "fail" or b == "skip") then
        local key = (InCombatLockdown() and "combat." or "open.") .. a
        run.report.observations[key] = b
        R.Print("Heart Forge observation recorded.")
    elseif cmd == "status" then
        local report = TwichUIDeveloperLabDB and TwichUIDeveloperLabDB.heartForge
        if not report then return R.Print("Heart Forge: no report.") end
        local keys = {}
        for key in pairs(report.counts) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do R.Print("%s %d", key, report.counts[key]) end
    else
        R.Print("/tui dev heartforge review [vitals|r31|r3|v2|assembly|endpoints|overlays|type|sigils|casting|gameplay|capture [vitals|r31|r3|v2]] | start [compact|signature|expanded] | stop | profile | compare | preview | assets | status")
        R.Print("castpos <x> <y> | flow simple/edge | prediction compact/diagnostic/edge | fallback | roundtrip player/cast | holdcast | motion reduced/normal | mark <case> pass/fail/skip")
    end
end
