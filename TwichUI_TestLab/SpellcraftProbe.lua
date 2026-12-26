-- Opt-in native observation of one action. Artwork and timers live on Test Lab frames.
-- The live duration goes directly to the widgets. The probe never reads timing from it or from them.
local R = TwichUI
local TL, C, K, B = R.TestLab, R.DesignComponents, R.ActionBarLook, R.ActionButtons
local Probe = {}
TL.SpellcraftProbe = Probe

local PREVIOUS, R3, SIZE = "spellcraft-refined", "spellcraft-r3", 40
local STYLES = { previous = PREVIOUS, refined = PREVIOUS, r3 = R3 }
local FIXTURE_ICON = 135846
local MAX_ROWS, SECONDS = 80, 180
local EVENTS = { "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "ACTIONBAR_PAGE_CHANGED", "ACTIONBAR_SLOT_CHANGED",
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
local panel, session, gameplayReview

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

local function ConfigureSwipe(widget, cell, variant, kind, weight)
    local clear = C.TRIM_CLEAR
    local warm = C.TrimArt(kind, weight, variant, "warm")
    widget:ClearAllPoints()
    widget:SetAllPoints(cell.twichSocket)
    widget:SetSwipeTexture(warm, 1, 1, 1, 1)
    widget:SetTexCoordRange({ x = clear, y = clear }, { x = 1 - clear, y = 1 - clear })
    widget:SetReverse(true)
    widget:SetDrawSwipe(true)
    widget:SetDrawEdge(false)
    widget:SetDrawBling(false)
    widget:SetHideCountdownNumbers(true)
end

function Probe.ClearPose(cell)
    local widget = cell.twichAwakeningPose
    if widget then widget:Clear(); widget:Hide() end
    if cell.twichAwakeningRest then
        cell.twichSocket:SetTexture(cell.twichAwakeningRest)
        cell.twichAwakeningRest = nil
    end
end

-- Only the supplied fixture has an explicit percentage. Live uses an opaque duration in AssignDuration.
function Probe.Pose(cell, variant, kind, weight, percent)
    Probe.ClearPose(cell)
    cell.twichAwakeningRest = C.TrimArt(kind, weight, variant)
    cell.twichSocket:SetTexture(C.TrimArt(kind, weight, variant, percent == 100 and "warm" or "cold"))
    if percent <= 0 or percent >= 100 then return true end
    local widget = cell.twichAwakeningPose
    if not widget then
        widget = CreateFrame("Cooldown", nil, cell, "CooldownFrameTemplate")
        cell.twichAwakeningPose = widget
    end
    ConfigureSwipe(widget, cell, variant, kind, weight)
    widget:Pause()
    widget:SetCooldown(GetTime() - percent / 100 * 120, 120)
    widget:Show()
    return true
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

    local function Specimen(label, x, y)
        local cell = K.Cell(view)
        cell:SetSize(SIZE, SIZE)
        cell:SetPoint("TOPLEFT", view, "TOPLEFT", x, -y)
        K.Fit(cell, values)
        cell.icon:SetTexture(FIXTURE_ICON)
        local caption = C.Text(ctx, view, "supporting", label)
        caption:SetPoint("LEFT", cell, "RIGHT", 6, 0)
        return cell
    end

    view.rim = Specimen("Native rim", 16, 78)
    view.reference = Specimen("Native swipe", 176, 78)
    view.reference.cooldown:SetDrawBling(false)
    local poses = {}
    for i = 1, 5 do poses[i] = Specimen((i - 1) * 25 .. "%", 16 + (i - 1) * 77, 144) end
    local fixtureLabel = C.Text(ctx, view, "supporting", "Paused artwork references")
    fixtureLabel:SetPoint("TOPLEFT", 16, -123)
    function view:Art(variant)
        K.Fit(self.rim, values, variant)
        self.rim.twichSocket:SetTexture(C.TrimArt("iron", "slim", variant, "cold"))
        ConfigureSwipe(self.rim.cooldown, self.rim, variant, "iron", "slim")
        for i, cell in ipairs(poses) do
            Probe.ClearPose(cell)
            K.Fit(cell, values, variant)
            Probe.Pose(cell, variant, "iron", "slim", (i - 1) * 25)
        end
    end
    function view:ClearPoses()
        for _, cell in ipairs(poses) do Probe.ClearPose(cell) end
    end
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
    panel:ClearPoses()
    panel:Hide()
    session.timer:Cancel()
    local rows = { "TWICHUI-TESTLAB REPORT spellcraft-probe 1", "run: spellcraft-probe",
        "Live event observation. Widget acceptance does not verify the rendered appearance." }
    local version, build, _, interface = GetBuildInfo()
    rows[#rows + 1] = ("client %s build %s interface %s"):format(version, build, interface)
    rows[#rows + 1] = "target: " .. session.target
    rows[#rows + 1] = "rim: " .. session.variant
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata
    rows[#rows + 1] = "revision: " .. (metadata and metadata("TwichUI_TestLab", "X-TwichUI-Revision") or "unavailable")
    for _, row in ipairs(session.rows) do rows[#rows + 1] = row[1] .. " " .. row[2] end
    TL.Live.Export({ cats = { "spellcraft-probe" } }, table.concat(rows, "\n"))
    session = nil
    R.Print("Spellcraft probe stopped. /reload saves its observations.")
end

local function VisibleRecords()
    local visible = {}
    if B.live then
        B.Each(function(record)
            local button = record.button
            if not record.reads and button.twichSocket and button:IsVisible() and button:GetEffectiveAlpha() > 0
                and R.ActionBars.Get(record.bar, "frame") ~= "none" then
                visible[#visible + 1] = record
            end
        end)
    end
    return visible
end

function Probe.CanCaptureGameplay()
    return not session and not InCombatLockdown() and #VisibleRecords() > 0
end

local function DressGameplay(variant)
    K.LiveSocketVariant = variant
    local bars = {}
    B.Each(function(record)
        if record.reads or not record.button.twichSocket then return end
        local v = bars[record.bar]
        if not v then v = R.ActionBars.Values(record.bar); bars[record.bar] = v end
        K.FitSocket(record.button, v, variant)
        K.Letters(record.button, v)
    end)
    R.ActionBarLight.Refresh()
end

function Probe.RestoreGameplay()
    if not gameplayReview then return end
    if InCombatLockdown() then
        R:On("PLAYER_REGEN_ENABLED", Probe.RestoreGameplay)
        return
    end
    R:Off("PLAYER_REGEN_ENABLED", Probe.RestoreGameplay)
    local original = gameplayReview.original
    gameplayReview = nil
    DressGameplay(original)
end

local function Geometry(records)
    local rects = {}
    for _, record in ipairs(records) do
        local x, y, width, height = record.button:GetRect()
        if not (Plain(x, "number") and Plain(y, "number") and Plain(width, "number") and Plain(height, "number")) then return nil end
        rects[#rects + 1] = ("%s:%.2f,%.2f,%.2f,%.2f"):format(record.id, x, y, width, height)
    end
    return table.concat(rects, ";")
end

function Probe.CaptureGameplay(t, first)
    if gameplayReview or not Probe.CanCaptureGameplay() then
        t:Check(false, "visible TwichUI-owned action bars are required for the live capture")
        return false
    end
    gameplayReview = { original = K.LiveSocketVariant }
    local records = VisibleRecords()
    local original = Geometry(records)
    local function Visible()
        return gameplayReview ~= nil and B.live and not InCombatLockdown() and records[1].button:IsVisible()
    end
    for i, style in ipairs({ "previous", "r3" }) do
        if not Visible() then Probe.RestoreGameplay(); return false end
        local variant, number = STYLES[style], first + i - 1
        local fact = ("p%02d"):format(number)
        DressGameplay(variant)
        local function BeforeCapture()
            local matching, measured = 0, {}
            for _, record in ipairs(records) do
                if record.button.twichSocketVariant == variant then matching = matching + 1 end
                local width = Plain(record.button:GetWidth(), "number")
                if width then
                    local pixels = width * R.DesignTheme.PixelsPerUnit(record.button)
                    measured[("%.2f→%.2f"):format(width, pixels)] = true
                end
            end
            local sizes = {}
            for size in pairs(measured) do sizes[#sizes + 1] = size end
            table.sort(sizes)
            t:Fact(fact .. ".evidence", "live TwichUI action bars with current slots and settings")
            t:Fact(fact .. ".variant", variant)
            t:Fact(fact .. ".visible.buttons", matching)
            t:Fact(fact .. ".socket.widths.logical.to.physical", table.concat(sizes, ","))
            t:Check(matching == #records, "visible live buttons use the expected shared renderer variant")
            t:Check(original and Geometry(VisibleRecords()) == original, "live action button rectangles held fixed")
            return true
        end
        if TL.Live.Capture(t, number, "spellcraft-gameplay-" .. style, nil, Visible, true, BeforeCapture, fact) == false then
            Probe.RestoreGameplay()
            return false
        end
    end
    Probe.RestoreGameplay()
    return true
end

function Probe.Command(input)
    local command, target, appearance = input:match("^%s*(%S+)%s*(%S*)%s*(%S*)%s*$")
    if command == "stop" then return Stop() end
    if command == "status" then return R.Print("%s", session and session.status or "Spellcraft probe is idle.") end
    if command == "style" and (STYLES[target] or target == "off") then
        if InCombatLockdown() or TL.Runner.Active() then return R.Print("Change Spellcraft review art outside combat and capture.") end
        if not B.live then return R.Print("The live preview requires TwichUI-owned action bars.") end
        DressGameplay(STYLES[target])
        return R.Print("Spellcraft live art: %s", target)
    end
    if command ~= "watch" or (appearance ~= "" and not STYLES[appearance]) then
        return R.Print("/tuilab spellcraft watch <slot or bar1.1> [r3|previous] · style <r3|previous|off> · status · stop")
    end
    local slot = target:match("^%d+$") and tonumber(target) or nil
    if slot and (slot < 1 or slot > 180) then slot = nil end
    local record = B.live and B.Get(target)
    if not slot and not (record and not record.reads) then
        return R.Print("Choose a numeric action slot or a live TwichUI action button such as bar1.1.")
    end
    if InCombatLockdown() then return R.Print("Start the Spellcraft probe outside combat.") end
    local variant = STYLES[appearance] or R3
    if not (C_ActionBar and C.TRIM_CLEAR and C.TrimArt("iron", "slim", variant, "warm")) then
        return R.Print("The Spellcraft artwork or action API is unavailable on this build.")
    end
    Stop()
    panel = panel or MakePanel()
    panel:Art(variant)
    session = { target = target, slot = slot, rows = {}, cooldown = "awaiting event", variant = variant }
    panel:SetScript("OnEvent", function(_, event, ...) Observe(event, ...) end)
    for _, event in ipairs(EVENTS) do panel:RegisterEvent(event) end
    panel:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    panel:Show()
    session.timer = C_Timer.NewTimer(SECONDS, Stop)
    Observe("started")
end
