-- Opt-in native observation of one action. Artwork and timers live on Test Lab frames.
-- The live duration goes directly to the widgets. The probe never reads timing from it or from them.
local R = TwichUI
local TL, C, K, B = R.TestLab, R.DesignComponents, R.ActionBarLook, R.ActionButtons
local Light = R.ActionBarLight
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
function Probe.Active() return session ~= nil end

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
    local warm = C.TrimArt(kind, weight, variant, "warm")
    Light.ConfigureSweep(widget, cell.twichSocket, warm)
end

function Probe.ClearPose(cell) return Light.ClearPose(cell) end
function Probe.Pose(cell, variant, kind, weight, percent) return Light.Pose(cell, variant, kind, weight, percent) end

local function MakePanel()
    local ctx = R.DesignTheme.New()
    local view = C.Panel(ctx, UIParent, true)
    view:SetSize(406, 230)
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

    view.rim = Specimen("Native rim", 16, 100)
    view.reference = Specimen("Native swipe", 176, 100)
    view.reference.cooldown:SetDrawBling(false)
    local poses = {}
    for i = 1, 5 do poses[i] = Specimen((i - 1) * 25 .. "%", 16 + (i - 1) * 77, 166) end
    local fixtureLabel = C.Text(ctx, view, "supporting", "Paused artwork references")
    fixtureLabel:SetPoint("TOPLEFT", 16, -145)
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
    for _, widget in ipairs({ panel.rim.cooldown, panel.reference.cooldown }) do
        widget:Hide()
        if not InCombatLockdown() then widget:Clear() end
    end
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
    if InCombatLockdown() then return "combat fallback" end
    local restricted = C_Secrets and Read(C_Secrets.ShouldActionCooldownBeSecret, slot, "boolean")
    if restricted ~= false then return restricted and "restricted fallback" or "unknown fallback" end
    if not C_ActionBar.GetActionCooldownDuration then return "unavailable" end
    local got, duration = pcall(C_ActionBar.GetActionCooldownDuration, slot, true)
    if not got or (issecretvalue and issecretvalue(duration)) or duration == nil then return "unavailable" end
    local rim = pcall(panel.rim.cooldown.SetCooldownFromDurationObject, panel.rim.cooldown, duration)
    local native = pcall(panel.reference.cooldown.SetCooldownFromDurationObject, panel.reference.cooldown, duration)
    if not (rim and native) then return "rejected" end
    panel.rim.cooldown:Show()
    panel.reference.cooldown:Show()
    return "accepted"
end

local function Record(event, state)
    if #session.rows == MAX_ROWS then
        table.remove(session.rows, 1)
        session.dropped = session.dropped + 1
    end
    session.rows[#session.rows + 1] = { event, state }
end

-- Read the actual header after the context listeners have applied their policy.
-- The alpha is a frame readback, not a measurement of the interpolated fade.
local function Sample(event)
    local record = B.live and B.Get(session.target)
    local bar = record and record.bar
    local header = bar and R.ActionBarFrames.headers[bar]
    local alpha = header and Read(header.GetAlpha, header, "number")
    local config = R.Experience.Resolve("actionbars")
    local context = R.Experience.Context.State()
    local line = ("%s · fade %s · header alpha %s · preset %s · reduced %s · intensity %.0f%%")
        :format(context.presentation, bar and R.ActionBars.Get(bar, "fade") or "n/a", alpha or "n/a",
            config.preset, tostring(config.reduced), R.SpellcraftConfig.Intensity() * 100)
    if line ~= session.settings then
        session.settings = line
        Record(event, line)
    end
end

local function ContextChanged(payload)
    if not session then return end
    Record("context.changed", payload.presentation)
    if session.sample then session.sample:Cancel() end
    local current = session
    session.sample = C_Timer.NewTimer(.2, function()
        if session == current then Sample("context.readback") end
    end)
end

-- An assigned cooldown and a charge action need not share a slot. Only read
-- public counts on the second button while its direct spell still matches.
local function Charges()
    local target = session.charge
    if not target then return end
    local record = B.live and B.Get(target.id)
    local slot = record and B.Slot(record)
    local state = "unavailable"
    if slot and B.DirectSpell(slot) == target.spell then
        local info = Read(C_ActionBar.GetActionCharges, slot, "table")
        local current = info and Plain(info.currentCharges, "number")
        local maximum = info and Plain(info.maxCharges, "number")
        state = ("%s/%s · Embers %s"):format(current or "?", maximum or "?",
            R.ActionBarCharges.Visible(record.button) and "shown" or "hidden")
    end
    if state ~= target.state then target.state = state; Record("charges " .. target.id, state) end
end

-- Presentation events are observations only. A proc event precedes its
-- decorative playback, while Ready is emitted after the recipe decision.
local function Presentation(payload, event)
    if not session or not payload then return end
    if payload.component ~= session.target then
        if session.charge and payload.component == session.charge.id and payload.charge then Charges() end
        return
    end
    Sample("settings")
    if event == "ability.proc" then
        Record(event, payload.on and "began" or "ended")
        return
    end
    local active, count = "no active Imbuement", 0
    R.Experience.Effects.Each(function(handle)
        if type(handle.key) == "string" and handle.key:match("^spellcraft%.button%.") then count = count + 1 end
        if handle.key == "spellcraft.button." .. session.target then active = handle.recipe end
    end)
    Record(event, (payload.charge and "charge" or "own cooldown") .. " · " .. active .. " · live button effects " .. count)
end

local function Observe(event, eventSlot, _, castSpell)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addon = Plain(eventSlot, "string")
        if addon and (addon == "!!!TwichUI" or addon:match("^TwichUI_")) then
            Record(event, addon)
        end
        return
    end
    if event == "SPELL_UPDATE_CHARGES" or event == "started" then Charges() end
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
        if newContent and spell then
            local choice = R.SpellcraftConfig.Get(spell)
            Record("assignment", choice and (choice.recipe .. " · " .. (choice.trigger or "off")) or "unassigned")
        end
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
    elseif event == "PLAYER_REGEN_DISABLED" then
        ClearSwipe()
        session.assignment = "combat fallback"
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
    local state = ("Slot %s · %s · duration %s\nCharges %s/%s · charge widget %s\nRestricted %s · combat %s · spell ID %s\nLive rim %s · Embers %s")
        :format(slot or "unavailable", session.cooldown, session.assignment or "—", current or "?", maximum or "?",
            not record and "n/a" or (record.button.chargeCooldown and "present" or "missing"),
            restricted == nil and "unknown" or tostring(restricted), tostring(InCombatLockdown()),
            spell and "readable" or "unavailable",
            not record and "n/a" or (Light.IsSweeping(record.button) and "progressing" or "inactive"),
            not record and "n/a" or (R.ActionBarCharges.Visible(record.button) and "shown" or "hidden"))
    if state ~= session.status or newContent then
        session.status = state
        panel.status:SetText(state)
        Record(event, state:gsub("\n", " | "))
    end
end

local function Stop()
    if not session then return end
    if session.sample then session.sample:Cancel() end
    R.Experience.Events.Off("context.changed", ContextChanged)
    R.Experience.Events.Off("ability.ready", Presentation)
    R.Experience.Events.Off("ability.proc", Presentation)
    panel:UnregisterAllEvents()
    ClearSwipe()
    panel:ClearPoses()
    panel:Hide()
    session.timer:Cancel()
    panel:SetScript("OnEvent", nil)
    Sample("stopped")
    Charges()
    local rows = { "TWICHUI-TESTLAB REPORT spellcraft-probe 1", "run: spellcraft-probe",
        "Live event observation. Widget acceptance does not verify the rendered appearance." }
    local version, build, _, interface = GetBuildInfo()
    rows[#rows + 1] = ("client %s build %s interface %s"):format(version, build, interface)
    rows[#rows + 1] = "target: " .. session.target
    rows[#rows + 1] = "rim: " .. session.variant
    rows[#rows + 1] = "older observations dropped: " .. session.dropped
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata
    rows[#rows + 1] = "revision: " .. (metadata and metadata("TwichUI_TestLab", "X-TwichUI-Revision") or "unavailable")
    local stats = R.Experience.Effects.Stats()
    rows[#rows + 1] = ("shared pool at stop: %d active, %d free, %d peak, %d budget refusals, %d misses")
        :format(stats.inUse, stats.free, stats.peak, stats.budget, stats.misses)
    for _, row in ipairs(session.rows) do rows[#rows + 1] = row[1] .. " " .. row[2] end
    local saved = TL.Live.Export({ cats = { "spellcraft-probe" } }, table.concat(rows, "\n"))
    session = nil
    R.Print(saved and "Spellcraft probe ready. The next successful sweep can save it with /reload." or "Spellcraft probe stopped. Report could not be saved.")
end

local function TextureIdentity(socket)
    local file = socket.GetTextureFilePath and Plain(socket:GetTextureFilePath(), "string")
    if file and file ~= "" then return file end
    local texture = socket:GetTexture()
    return Plain(texture, "string") or Plain(texture, "number")
end

local function UsesTexture(identity, file)
    if type(identity) == "string" then
        local actual = identity:lower():gsub("/", [[\]]):gsub("%.tga$", "")
        local expected = file:lower():gsub("/", [[\]]):gsub("%.tga$", "")
        return actual == expected
    end
    return type(identity) == "number" and identity > 0
end

local function NeutralIron(record)
    local button = record.button
    local socket = button.twichSocket
    if record.reads or not socket or not button:IsVisible() then return nil, "hidden" end
    if button.twichSocketVariant ~= R3 then return nil, "variant" end
    if R.ActionBars.Get(record.bar, "frame") ~= "iron" then return nil, "material" end
    if button.twichOver or not Light.IsNeutral(button) then return nil, "lighting" end
    local alpha = Plain(button:GetEffectiveAlpha(), "number")
    if not alpha or alpha <= .2 then return nil, "opacity" end
    if button.GetChecked and Plain(button:GetChecked(), "boolean") ~= false then return nil, "checked" end
    if (button.twichQuality and button.twichQuality:IsShown()) or (R.BarGlowDraw and R.BarGlowDraw.IsShown(button)) then
        return nil, "overlay"
    end
    local weight = R.ActionBars.Get(record.bar, "trimWeight")
    local art = C.TrimArt("iron", weight, R3)
    if not art or socket.designArtKey ~= art then return nil, "art" end
    if socket.GetBlendMode and socket:GetBlendMode() ~= "BLEND" then return nil, "blend" end
    return socket, art, weight
end

local function NeutralRecords()
    local records, exclusions = {}, {}
    if B.live then
        B.Each(function(record)
            local socket, art, weight = NeutralIron(record)
            local identity = socket and TextureIdentity(socket)
            if socket and UsesTexture(identity, art) then
                records[#records + 1] = { record = record, socket = socket, art = art, weight = weight, identity = identity }
            else
                local reason = socket and (identity and "texture-mismatch" or "texture-unreadable") or art
                exclusions[reason] = (exclusions[reason] or 0) + 1
            end
        end)
    end
    return records, exclusions
end

function Probe.CanCaptureGameplay()
    return not session and not InCombatLockdown() and #NeutralRecords() > 0
end

-- If no neutral Dark Iron socket qualifies, the elemental sweep can still
-- document the user's actual bar. Never label this as a before/after pair.
function Probe.CurrentButton()
    if session or not B.live or InCombatLockdown() then return end
    local first
    B.Each(function(record)
        local button = record.button
        if first or record.reads or not button.twichSocket or not button:IsVisible() then return end
        local alpha = Read(button.GetEffectiveAlpha, button, "number")
        if alpha and alpha > .2 then first = record end
    end)
    return first
end

function Probe.CaptureCurrent(t, number)
    local key = ("p%02d"):format(number)
    local function Visible() return Probe.CurrentButton() ~= nil end
    local function SampleButton()
        local record = Probe.CurrentButton()
        if not record then return false end
        t:Fact(key .. ".evidence", "live current bar only, no Dark Iron comparison")
        t:Fact(key .. ".button", record.id)
        t:Fact(key .. ".material", R.ActionBars.Get(record.bar, "frame"))
        local records, excluded = NeutralRecords()
        t:Fact(key .. ".eligible", #records)
        for reason, count in pairs(excluded) do t:Fact(key .. ".excluded." .. reason, count) end
        Probe.NoteSocket(t, key, record.button)
        return true
    end
    return TL.Live.Capture(t, number, "spellcraft-gameplay-current", nil, Visible, true, SampleButton, key)
end

local function DressGameplay(variant)
    K.LiveSocketVariant = variant
    local bars = {}
    B.Each(function(record)
        if record.reads or not record.button.twichSocket then return end
        local v = bars[record.bar]
        if not v then v = R.ActionBars.Values(record.bar); bars[record.bar] = v end
        K.FitSocket(record.button, v, variant or K.DefaultSocketVariant)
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
    local records = gameplayReview
    gameplayReview = nil
    for _, entry in ipairs(records) do
        -- If gameplay refreshed this socket during the sweep, its new art takes precedence.
        if entry.applied and entry.socket.designArtKey == entry.art and TextureIdentity(entry.socket) == entry.before then
            entry.socket:SetTexture(entry.art)
        end
    end
end

local function Rect(object, scale)
    if not object.GetRect then return nil end
    local x, y, width, height = object:GetRect()
    if Plain(x, "number") and Plain(y, "number") and Plain(width, "number") and Plain(height, "number") then
        return ("%.2f,%.2f,%.2f,%.2f"):format(x * scale, y * scale, width * scale, height * scale)
    end
end

local function SocketTint(socket)
    local r, g, b = socket:GetVertexColor()
    if Plain(r, "number") and Plain(g, "number") and Plain(b, "number") then
        return ("%.3f,%.3f,%.3f"):format(r, g, b)
    end
end

function Probe.NoteSocket(t, key, button)
    local socket = button.twichSocket
    local scale = R.DesignTheme.PixelsPerUnit(button)
    t:Fact(key .. ".rect.px", Rect(socket, scale) or "unavailable")
    t:Fact(key .. ".rgb.multiplier", SocketTint(socket) or "unavailable")
    t:Fact(key .. ".opacity", Plain(button:GetEffectiveAlpha(), "number") or "unavailable")
    t:Fact(key .. ".blend", socket.GetBlendMode and socket:GetBlendMode() or "unavailable")
end

function Probe.CaptureGameplay(t, first)
    if gameplayReview or session or InCombatLockdown() then return false end
    local records = NeutralRecords()
    if #records == 0 then
        t:Check(false, "a visible, resting Dark Iron action button is required")
        return false
    end
    gameplayReview = records
    for _, entry in ipairs(records) do
        local button = entry.record.button
        entry.rect = Rect(button, R.DesignTheme.PixelsPerUnit(button))
        local previous = TL.SpellcraftReview.PreviousIron(entry.weight)
        entry.applied = true
        entry.socket:SetTexture(previous)
        entry.before = TextureIdentity(entry.socket)
        local loaded = UsesTexture(entry.before, previous) and entry.before ~= entry.identity
        t:Check(loaded, "the matching previous Dark Iron texture loaded")
        if not loaded then Probe.RestoreGameplay(); return false end
    end
    local function Visible()
        return B.live and not InCombatLockdown() and records[1].record.button:IsVisible()
    end
    for i, style in ipairs({ "previous", "r3" }) do
        local previous, number = i == 1, first + i - 1
        local fact = ("p%02d"):format(number)
        if not previous then Probe.RestoreGameplay() end
        local function BeforeCapture()
            local matching, fixed, sameLighting, bars, sizes = 0, true, true, {}, {}
            local sampled = {}
            for _, entry in ipairs(records) do
                local record, socket = entry.record, entry.socket
                local button = record.button
                local scale = R.DesignTheme.PixelsPerUnit(button)
                local identity = TextureIdentity(socket)
                local width = Plain(button:GetWidth(), "number")
                local tint = SocketTint(socket)
                local alpha = Plain(button:GetEffectiveAlpha(), "number")
                if previous then entry.tint, entry.alpha = tint, alpha end
                sameLighting = sameLighting and tint and alpha and tint == entry.tint and math.abs(alpha - entry.alpha) <= .01
                local neutral, art, weight = NeutralIron(record)
                if neutral == socket and art == entry.art and identity == (previous and entry.before or entry.identity) then
                    matching = matching + 1
                    bars[record.bar] = (bars[record.bar] or 0) + 1
                    if width then sizes[("%.2f→%.2f"):format(width, width * scale)] = true end
                    if not sampled[weight] then
                        Probe.NoteSocket(t, fact .. "." .. weight, button)
                        sampled[weight] = true
                    end
                end
                fixed = fixed and entry.rect and entry.rect == Rect(button, scale)
            end
            local sizesSeen = {}
            for size in pairs(sizes) do sizesSeen[#sizesSeen + 1] = size end
            table.sort(sizesSeen)
            for bar, count in pairs(bars) do t:Fact(fact .. ".dark.iron." .. bar, count) end
            t:Fact(fact .. ".evidence", "resting Dark Iron on live TwichUI action bars")
            t:Fact(fact .. ".material", "iron")
            t:Fact(fact .. ".variant", R3)
            t:Fact(fact .. ".neutral.art", previous and "previous" or "recalibrated")
            t:Fact(fact .. ".overlays", "rim, proc and quality overlays absent")
            t:Fact(fact .. ".visible.buttons", matching)
            t:Fact(fact .. ".socket.widths.logical.to.physical", table.concat(sizesSeen, ","))
            t:Check(matching == #records, "all sampled live buttons use the expected resting Dark Iron texture")
            t:Check(fixed, "all sampled live action button rectangles held fixed")
            t:Check(sameLighting, "native trim tint and effective opacity match in both shots")
            return matching == #records and fixed and sameLighting
        end
        if TL.Live.Capture(t, number, "spellcraft-gameplay-" .. style, nil, Visible, true, BeforeCapture, fact) == false then
            Probe.RestoreGameplay()
            return false
        end
    end
    return true
end

-- Pick a real, visible assignment. Never substitute an inherited button or
-- infer a macro's spell. Prefer an own cooldown for the Awakening comparison.
local function Assigned()
    local best, charge, rank
    local order = { ready = 1, charge = 2, proc = 3 }
    if B.live then B.Each(function(record)
        if record.reads or not record.button:IsVisible() then return end
        local slot = B.Slot(record)
        local spell = B.DirectSpell(slot)
        if not spell then return end
        local choice = R.SpellcraftConfig.Get(spell)
        local score = choice and order[choice.trigger]
        if score and (not rank or score < rank) then best, rank = record.id, score end
        if not charge then
            local info = Read(C_ActionBar.GetActionCharges, slot, "table")
            local maximum = info and Plain(info.maxCharges, "number")
            if maximum and maximum > 1 then charge = { id = record.id, spell = spell } end
        end
    end) end
    return best, charge
end

function Probe.Command(input)
    local command, target, appearance = input:match("^%s*(%S+)%s*(%S*)%s*(%S*)%s*$")
    if command == "stop" then return Stop() end
    if command == "status" then
        if session then return R.Print("%s", session.status) end
        if InCombatLockdown() then return R.Print("Check resting bars outside combat.") end
        local records, excluded = NeutralRecords()
        local reasons = {}
        for reason, count in pairs(excluded) do reasons[#reasons + 1] = reason .. " " .. count end
        table.sort(reasons)
        return R.Print("Spellcraft probe idle. Resting Dark Iron buttons %d. Exclusions · %s", #records, table.concat(reasons, ", "))
    end
    local review = TL.SpellcraftReview
    if review and not review.Available() then return R.Print(review.Unavailable) end
    if command == "style" and (STYLES[target] or target == "off") then
        if InCombatLockdown() or TL.Runner.Active() then return R.Print("Change Spellcraft review art outside combat and capture.") end
        if not B.live then return R.Print("The live preview requires TwichUI-owned action bars.") end
        DressGameplay(STYLES[target])
        return R.Print("Spellcraft live art: %s", target)
    end
    if command ~= "watch" or (appearance ~= "" and not STYLES[appearance]) then
        return R.Print("/tuilab spellcraft watch <assigned, slot or bar1.1> [r3|previous] · style <r3|previous|off> · status · stop")
    end
    if InCombatLockdown() or (TL.Runner and TL.Runner.Active()) then
        return R.Print("Start the Spellcraft probe outside combat and capture.")
    end
    local charge
    if target == "assigned" then
        target, charge = Assigned()
        if not target then
            return R.Print("No assigned direct spell on a visible TwichUI bar. Choose an effect and trigger in Action Bars → Spellcraft → On bars.")
        end
        if charge and charge.id == target then charge = nil end
    end
    local slot = target:match("^%d+$") and tonumber(target) or nil
    if slot and (slot < 1 or slot > 180) then slot = nil end
    local record = B.live and B.Get(target)
    if not slot and not (record and not record.reads) then
        return R.Print("Choose a numeric action slot or a live TwichUI action button such as bar1.1.")
    end
    local variant = STYLES[appearance] or R3
    if not (C_ActionBar and C.TRIM_CLEAR and C.TrimArt("iron", "slim", variant, "warm")) then
        return R.Print("The Spellcraft artwork or action API is unavailable on this build.")
    end
    Stop()
    panel = panel or MakePanel()
    panel:Art(variant)
    session = { target = target, slot = slot, rows = {}, dropped = 0, charge = charge, cooldown = "awaiting event", variant = variant }
    panel:SetScript("OnEvent", function(_, event, ...) Observe(event, ...) end)
    for _, event in ipairs(EVENTS) do panel:RegisterEvent(event) end
    panel:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    R.Experience.Events.On("context.changed", ContextChanged)
    R.Experience.Events.On("ability.ready", Presentation)
    R.Experience.Events.On("ability.proc", Presentation)
    panel:Show()
    session.timer = C_Timer.NewTimer(SECONDS, Stop)
    Observe("started")
    Sample("settings")
    local choice = session.spell and R.SpellcraftConfig.Get(session.spell)
    R.Print("Watching %s · %s. Use the action normally, then /tuilab spellcraft stop.", target,
        choice and choice.trigger and (choice.recipe .. " · " .. choice.trigger) or "no active assignment")
    if charge then R.Print("Also watching charges on %s.", charge.id) end
end
