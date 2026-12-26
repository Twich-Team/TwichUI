-- Opt-in native observation of one action. Artwork and timers live on Test Lab frames.
-- The live duration goes directly to the widgets. The probe never reads timing from it or from them.
local R = TwichUI
local TL, C, K, B = R.TestLab, R.DesignComponents, R.ActionBarLook, R.ActionButtons
local Probe = {}
TL.SpellcraftProbe = Probe

local VARIANT, SIZE = "spellcraft", 40
local FIXTURE_ICON = 135846
local MAX_ROWS, SECONDS = 80, 180
local EVENTS = { "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "ACTIONBAR_PAGE_CHANGED", "ACTIONBAR_SLOT_CHANGED",
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
local panel, session

local function Plain(value, kind)
    if type(value) ~= kind or (issecretvalue and issecretvalue(value)) then return nil end
    if kind == "table" and issecrettable and issecrettable(value) then return nil end
    return value
end

local function Read(fn, slot, kind)
    if not fn then return nil end
    local ok, value = pcall(fn, slot)
    if ok then return Plain(value, kind) end
end

local function ConfigureSwipe(widget)
    local clear = C.TRIM_CLEAR
    local warm = C.TrimArt("iron", "slim", VARIANT, "warm")
    widget:SetSwipeTexture(warm, 1, 1, 1, 1)
    widget:SetTexCoordRange({ x = clear, y = clear }, { x = 1 - clear, y = 1 - clear })
    widget:SetReverse(true)
    widget:SetDrawSwipe(true)
    widget:SetDrawEdge(false)
    widget:SetDrawBling(false)
    widget:SetHideCountdownNumbers(true)
end

local function MakePanel()
    local ctx = R.DesignTheme.New()
    local view = C.Panel(ctx, UIParent, true)
    view:SetSize(406, 208)
    view:SetPoint("TOP", UIParent, "TOP", 0, -112)
    view:SetFrameStrata("HIGH")
    view:Hide()

    local title = C.Text(ctx, view, "sectionTitle", "Spellcraft · native probe")
    title:SetPoint("TOPLEFT", 16, -12)
    view.status = C.Text(ctx, view, "body", "")
    view.status:SetPoint("TOPLEFT", 16, -34)
    view.status:SetWidth(374)
    local values = {}
    for key, spec in pairs(R.ActionBars.SETTINGS) do values[key] = spec.default end
    values.size, values.frame, values.trimWeight = SIZE, "iron", "slim"

    local function Specimen(label, x, y, sweep)
        local cell = K.Cell(view)
        cell:SetSize(SIZE, SIZE)
        cell:SetPoint("TOPLEFT", view, "TOPLEFT", x, -y)
        K.Fit(cell, values, sweep and VARIANT or nil)
        cell.icon:SetTexture(FIXTURE_ICON)
        if sweep then
            cell.twichSocket:SetTexture(C.TrimArt("iron", "slim", VARIANT, "cold"))
            cell.cooldown:ClearAllPoints()
            cell.cooldown:SetAllPoints(cell.twichSocket)
            ConfigureSwipe(cell.cooldown)
        end
        local caption = C.Text(ctx, view, "supporting", label)
        caption:SetPoint("LEFT", cell, "RIGHT", 6, 0)
        return cell
    end

    view.rim = Specimen("Native rim", 16, 78, true)
    view.reference = Specimen("Native swipe", 176, 78, false)
    view.reference.cooldown:SetDrawBling(false)
    local start = GetTime()
    for i, percent in ipairs({ 0, 25, 50, 75, 100 }) do
        local cell = Specimen(percent .. "%", 16 + (i - 1) * 77, 144, true)
        if percent == 100 then
            cell.twichSocket:SetTexture(C.TrimArt("iron", "slim", VARIANT, "warm"))
        elseif percent > 0 then
            -- Same native reverse swipe as the live specimen, paused at a known fixture position.
            cell.cooldown:Pause()
            cell.cooldown:SetCooldown(start - percent / 100 * 120, 120)
        end
    end
    local fixtureLabel = C.Text(ctx, view, "supporting", "Paused artwork references")
    fixtureLabel:SetPoint("TOPLEFT", 16, -123)
    return view
end

local function ClearSwipe()
    panel.rim.cooldown:Clear()
    panel.reference.cooldown:Clear()
end

local function CooldownState(active, global, enabled)
    if enabled == false then return "held" end
    if enabled == nil then return "unknown" end
    if active == false then return "inactive" end
    if active == true and global == false then return "own" end
    if active == true and global == true then return "GCD" end
    return "unknown"
end

local function AssignDuration(slot)
    if not C_ActionBar.GetActionCooldownDuration then return "unavailable" end
    local got, duration = pcall(C_ActionBar.GetActionCooldownDuration, slot, true)
    if not got or type(duration) == "nil" then return "unavailable" end
    local rim = pcall(panel.rim.cooldown.SetCooldownFromDurationObject, panel.rim.cooldown, duration)
    local native = pcall(panel.reference.cooldown.SetCooldownFromDurationObject, panel.reference.cooldown, duration)
    return rim and native and "accepted" or "rejected"
end

local function Record(event, state)
    if #session.rows == MAX_ROWS then table.remove(session.rows, 1) end
    session.rows[#session.rows + 1] = { event, state }
end

local function Observe(event, eventSlot, _, castSpell)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addon = Plain(eventSlot, "string")
        if addon and (addon == "!!!TwichUI" or addon:match("^TwichUI_")) then
            Record(event, addon)
        end
        return
    end
    local record = B.live and B.Get(session.target)
    local slot = session.slot or (record and B.Slot(record))
    local changedSlot = Plain(eventSlot, "number")
    if event == "ACTIONBAR_SLOT_CHANGED" and changedSlot and changedSlot ~= 0 and changedSlot ~= slot then return end
    local found, kind, spell = false, nil, nil
    if slot and GetActionInfo then found, kind, spell = pcall(GetActionInfo, slot) end
    kind = found and Plain(kind, "string") or nil
    spell = kind == "spell" and Plain(spell, "number") or nil
    local newContent = session.lastSlot ~= slot or session.kind ~= kind or session.spell ~= spell
    if newContent or event == "ACTIONBAR_SLOT_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        ClearSwipe()
        session.lastSlot, session.kind, session.spell = slot, kind, spell
        session.cooldown, session.assignment = "awaiting event", nil
        local texture = slot and Read(C_ActionBar.GetActionTexture, slot, "number")
        panel.rim.icon:SetTexture(texture or FIXTURE_ICON)
        panel.reference.icon:SetTexture(texture or FIXTURE_ICON)
    end
    if event == "SPELL_UPDATE_COOLDOWN" then
        local info = slot and Read(C_ActionBar.GetActionCooldown, slot, "table")
        session.cooldown = CooldownState(info and Plain(info.isActive, "boolean"), info and Plain(info.isOnGCD, "boolean"),
            info and Plain(info.isEnabled, "boolean"))
        session.assignment = session.cooldown == "own" and AssignDuration(slot) or nil
        if session.assignment ~= "accepted" then ClearSwipe() end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local id = Plain(castSpell, "number")
        if spell and id == spell then Record(event, "matching readable spell ID") end
        if not id then Record(event, "spell ID unavailable") end
        return
    end

    local charges = slot and Read(C_ActionBar.GetActionCharges, slot, "table")
    local current = charges and Plain(charges.currentCharges, "number")
    local maximum = charges and Plain(charges.maxCharges, "number")
    local restricted = slot and C_Secrets and Read(C_Secrets.ShouldActionCooldownBeSecret, slot, "boolean")
    local state = ("Slot %s · %s · duration %s\nCharges %s/%s · charge widget %s\nRestricted %s · combat %s · spell ID %s")
        :format(slot or "unavailable", session.cooldown, session.assignment or "—", current or "?", maximum or "?",
            not record and "n/a" or (record.button.chargeCooldown and "present" or "missing"),
            restricted == nil and "unknown" or tostring(restricted), tostring(InCombatLockdown()),
            spell and "readable" or "unavailable")
    if state ~= session.status or newContent then
        session.status = state
        panel.status:SetText(state)
        Record(event, state:gsub("\n", " | "))
    end
end

local function Stop()
    if not session then return end
    panel:UnregisterAllEvents()
    ClearSwipe()
    panel:Hide()
    session.timer:Cancel()
    local rows = { "TWICHUI-TESTLAB REPORT spellcraft-probe 1", "run: spellcraft-probe",
        "Live event observation. Widget acceptance does not verify the rendered appearance." }
    local version, build, _, interface = GetBuildInfo()
    rows[#rows + 1] = ("client %s build %s interface %s"):format(version, build, interface)
    rows[#rows + 1] = "target: " .. session.target
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata
    rows[#rows + 1] = "revision: " .. (metadata and metadata("TwichUI_TestLab", "X-TwichUI-Revision") or "unavailable")
    for _, row in ipairs(session.rows) do rows[#rows + 1] = row[1] .. " " .. row[2] end
    TL.Live.Export({ cats = { "spellcraft-probe" } }, table.concat(rows, "\n"))
    session = nil
    R.Print("Spellcraft probe stopped. /reload saves its observations.")
end

function Probe.Command(input)
    local command, target = input:match("^%s*(%S+)%s*(%S*)%s*$")
    if command == "stop" then return Stop() end
    if command == "status" then return R.Print("%s", session and session.status or "Spellcraft probe is idle.") end
    if command ~= "watch" then return R.Print("/tuilab spellcraft watch <slot or bar1.1> · status · stop") end
    local slot = target:match("^%d+$") and tonumber(target) or nil
    if slot and (slot < 1 or slot > 180) then slot = nil end
    local record = B.live and B.Get(target)
    if not slot and not (record and not record.reads) then
        return R.Print("Choose a numeric action slot or a live TwichUI action button such as bar1.1.")
    end
    if InCombatLockdown() then return R.Print("Start the Spellcraft probe outside combat.") end
    if not (C_ActionBar and C.TRIM_CLEAR and C.TrimArt("iron", "slim", VARIANT, "warm")) then
        return R.Print("The Spellcraft artwork or action API is unavailable on this build.")
    end
    Stop()
    panel = panel or MakePanel()
    session = { target = target, slot = slot, rows = {}, cooldown = "awaiting event" }
    panel:SetScript("OnEvent", function(_, event, ...) Observe(event, ...) end)
    for _, event in ipairs(EVENTS) do panel:RegisterEvent(event) end
    panel:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    panel:Show()
    session.timer = C_Timer.NewTimer(SECONDS, Stop)
    Observe("started")
end
