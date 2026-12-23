-- Profiles and Configuration Sharing presentation. Selection, views and text are local to the window.
-- The Profiles service owns all profile changes and recovery; the Share service and the existing sharing
-- window own all transfers, review and applying. Nothing here assembles a payload or writes a profile.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local P = R.Profiles

local function Clean(value) return (tostring(value or ""):gsub("[%c]", "?"):gsub("|", "||")) end

-- Review captures never show real profile, character or player names.
local function Aliases()
    local seen = {}
    return function(value, kind)
        if value == nil then return "Unknown" end
        kind = kind or "Profile"
        if S.reviewPrivacy then
            local map = seen[kind]
            if not map then map = { count = 0, names = {} }; seen[kind] = map end
            if not map.names[value] then
                map.count = map.count+1
                map.names[value] = kind.." "..map.count
            end
            value = map.names[value]
        elseif kind == "Character" then value = P.CharacterDisplayName(value) end
        return Clean(value)
    end
end

function S.OpenBackups()
    S.Open("profiles")
    local w = S.Workspace()
    if w and w.OpenBackups then w.OpenBackups() end
end

local function ExistingAction(rowId)
    local row = K.rowsById[rowId]
    if not S.reviewPrivacy and P.Available() and row and row:Enabled() and row:Shown() and row.click then row.click() end
end

local function SwitchProfile(name)
    if S.reviewPrivacy or not P.Available() or InCombatLockdown() or name == P.Current() then return end
    local question = ('Switch this character to profile "%s"?'):format(name:gsub("|", "||"))
    local others = #P.UsedBy(name, true)
    if others > 0 then question = question..(" It is also used by %d other character(s). Changes to it affect them too."):format(others) end
    StaticPopupDialogs.TWICHUI_CENTER_PROFILE_SWITCH = StaticPopupDialogs.TWICHUI_CENTER_PROFILE_SWITCH or {
        text = "%s", button1 = "Use profile", button2 = CANCEL or "Cancel",
        OnAccept = function(_, data)
            if not data or S.reviewPrivacy then return end
            local ok, code, info = P.Switch(data.name)
            if not ok then R.Print("%s", P.Explain(code, info)); return end
            R.Print("Now using profile %s.", P.Current())
            if info and (info.reload or (info.failed and #info.failed > 0)) then R.Print("Some settings take effect after reloading the UI.") end
        end,
        timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
    }
    StaticPopup_Show("TWICHUI_CENTER_PROFILE_SWITCH", question, nil, { name = name })
end

local function ManagementAction(kind, id, changed)
    if S.reviewPrivacy or not P.Available() or not id then return end
    local actions=R.SettingsProfileActions
    if kind=="rename" then actions.Rename(id,changed)
    else actions.Restore(id) end
end

local function ProfileChoice(rowID, name)
    local row = K.rowsById[rowID]
    if S.reviewPrivacy or not P.Available() or not name or not row or not row:Enabled() or not row:Shown() then return end
    local setting = row:GetSetting()
    if setting then setting:SetValue(name) end
end

local function Line(parent, text, role, x, y, width)
    local fs = U.Text(parent, text, role, x, y, width)
    fs:SetMaxLines(1)
    return fs
end

local function Rule(w, parent, x, y, width) U.Place(C.Divider(w.ctx, parent), parent, x, y, width, 1) end

-- A character token: class portrait when the client knows the class (only the character being played),
-- otherwise an initial. Realm identifiers are never shown.
local function CharacterChips(w, parent, x, y, width, rows)
    local holder = C.Frame(w.ctx, "Frame", parent)
    U.Place(holder, parent, x, y, width, rows*30)
    local chips, names = {}, {}
    local more = U.Text(holder, "", "muted", 0, 0, 90)
    local function Chip(i)
        if chips[i] then return chips[i] end
        local chip = C.Frame(w.ctx, "Frame", holder); chip:SetHeight(26)
        local back = C.Fill(w.ctx, chip, "panelBackground", .7)
        local token = chip:CreateTexture(nil, "ARTWORK", nil, 1)
        token:SetPoint("LEFT", 3, 0); token:SetSize(20, 20)
        local initial = C.Text(w.ctx, chip, "controlLabel", "")
        initial:SetPoint("CENTER", token, "CENTER")
        local label = C.Text(w.ctx, chip, "body", "")
        label:SetPoint("LEFT", 29, 0); label:SetWordWrap(false)
        chip.back, chip.token, chip.initial, chip.label = back, token, initial, label
        chips[i] = chip
        return chip
    end
    function holder:Paint(entries, empty)
        wipe(names)
        for _, chip in ipairs(chips) do chip:Hide() end
        local at, row, shown = 0, 0, 0
        for i, entry in ipairs(entries) do
            names[i] = entry.name..(entry.me and " (this character)" or "")
            if shown == i-1 then
                local chip = Chip(i)
                chip.label:SetText(entry.name..(entry.me and "  · you" or ""))
                chip.label:SetWidth(0)
                local cw = math.min(width-96, math.ceil(C.TextWidth(chip.label))+40)
                if at > 0 and at+cw > width-(i < #entries and 80 or 0) then at, row = 0, row+1 end
                if row < rows then
                    chip:SetWidth(cw); chip.label:SetWidth(cw-34)
                    U.Place(chip, holder, at, row*30)
                    local class = entry.me and not S.reviewPrivacy and UnitClass and select(2, UnitClass("player"))
                    local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
                    if coords then
                        chip.token:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
                        chip.token:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
                        chip.token:SetVertexColor(1, 1, 1, 1)
                        chip.initial:SetText("")
                    else
                        local r, g, b = w.ctx:Color("frameAccent")
                        chip.token:SetTexCoord(0, 1, 0, 1)
                        chip.token:SetColorTexture(r, g, b, .35)
                        chip.initial:SetText(entry.name:match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
                    end
                    local color = coords and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                    if color then chip.label:SetTextColor(color.r, color.g, color.b)
                    else chip.label:SetTextColor(w.ctx:Color("bodyText")) end
                    chip:Show()
                    at, shown = at+cw+6, i
                end
            end
        end
        local hidden = #entries-shown
        more:SetShown(hidden > 0 or #entries == 0)
        if #entries == 0 then more:SetWidth(width); U.Place(more, holder, 0, 5); more:SetText(empty or "No characters")
        elseif hidden > 0 then
            more:SetWidth(78); U.Place(more, holder, math.min(at, width-78), math.min(row, rows-1)*30+5)
            more:SetText(("+%d more"):format(hidden))
        end
    end
    holder:EnableMouse(true)
    C.Tooltip(w.ctx, holder, { title = "Characters", text = function()
        return #names > 0 and table.concat(names, "\n", 1, math.min(#names, 30)) or "No character uses this profile."
    end })
    return holder
end

S.Register("profiles", function(w)
    local width = w.width
    local Display = Aliases()
    local selected, offset = nil, 0
    local Refresh

    U.Text(w, "Profiles", "title", 0, 0, width-240)
    U.Text(w, "A profile is a saved set of TwichUI options. Characters on the same profile share changes.", "muted", 0, 36, width-240)
    U.Place(S.Canvas.ToolButton(w.ctx, w, "share", function() U.Go("sharing") end, { text = "Share configuration", minWidth = 220 }), w, width-220, 4)

    -- The active profile and everyone on it.
    local heroLeft = math.floor(width*.40)
    local hero = U.Panel(w, 0, 62, width, 104)
    U.Icon(hero, "profiles", 14, 22, 60)
    U.Section(hero, "Active profile", 88, 14, heroLeft-96)
    local activeName = Line(hero, "", "title", 88, 37, heroLeft-96)
    local activeNote = Line(hero, "", "muted", 88, 72, heroLeft-96)
    local sharedTitle = U.Text(hero, "", "muted", heroLeft+8, 14, width-heroLeft-22)
    local activeChips = CharacterChips(w, hero, heroLeft+8, 38, width-heroLeft-22, 2)

    local function Characters(name)
        local list, me = {}, P.Character()
        for _, key in ipairs(P.UsedBy(name)) do
            local entry = { name = Display(key, "Character"), me = key == me }
            if entry.me then table.insert(list, 1, entry) else list[#list+1] = entry end
        end
        return list
    end

    -- Saved profiles, with creation next to them.
    local panelY, panelH = 176, 286
    local left = math.floor(width*.38)
    local rightX, right = left+12, width-left-12
    local listPanel = U.Panel(w, 0, panelY, left, panelH)
    local details = U.Panel(w, rightX, panelY, right, panelH)
    U.Section(listPanel, "Saved profiles", 12, 10, left-90)
    local pageText = U.Text(listPanel, "", "muted", left-92, 11, 80)
    pageText:SetJustifyH("RIGHT")

    local ROWS, items, cards = 4, {}, {}
    local function PaintList()
        offset = math.max(0, math.min(offset, #items-ROWS))
        for i, card in ipairs(cards) do
            local item = items[offset+i]
            card:SetShown(item ~= nil)
            if item then
                card.id = item.id
                card.name:SetText(item.name)
                card.meta:SetText((item.count == 0 and "Not in use" or item.count == 1 and "1 character" or (item.count.." characters"))..
                    (item.default and " · New characters" or ""))
                card.badge:SetText(item.active and "Active" or "")
                card:SetSelected(item.id == selected)
            end
        end
        pageText:SetText(#items > ROWS and ("%d–%d of %d"):format(offset+1, math.min(#items, offset+ROWS), #items) or "")
    end
    for i = 1, ROWS do
        local card = U.QuietCard(listPanel, 10, 34+(i-1)*49, left-20, 45, function(self) selected = self.id; Refresh() end)
        card.name = Line(card, "", "body", 10, 6, left-106)
        card.meta = Line(card, "", "muted", 10, 25, left-40)
        card.badge = C.Text(w.ctx, card, "supporting", "", "accentText")
        card.badge:SetPoint("TOPRIGHT", -10, -6)
        cards[i] = card
    end
    listPanel:EnableMouseWheel(true)
    listPanel:SetScript("OnMouseWheel", function(_, delta) offset = offset-delta; PaintList() end)

    local half = math.floor((left-26)/2)
    local new = U.Button(listPanel, "New profile…", 10, panelH-44, half, function()
        ExistingAction("profiles:new-profile")
    end, "secondary", 34)
    local duplicate = U.Button(listPanel, "Duplicate active…", 16+half, panelH-44, left-26-half, function()
        ExistingAction("profiles:duplicate-current")
    end, "secondary", 34)

    -- With room to spare under a short list, the two ways to make a profile are cards in it rather than a blank box.
    local makers = {}
    for i, spec in ipairs({ { "New profile", "profiles:new-profile" }, { "Duplicate active", "profiles:duplicate-current" } }) do
        local card = U.QuietCard(listPanel, 10, 0, left-20, 58, function()
            if not S.reviewPrivacy then ExistingAction(spec[2]) end
        end)
        U.Icon(card, i == 1 and "profiles" or "reviewChanges", 10, 9, 40)
        card.name = Line(card, spec[1] .. "…", "body", 60, 10, left-92)
        card.meta = Line(card, "", "muted", 60, 32, left-92)
        makers[i] = card
    end
    local function PaintMakers()
        local roomy = #items <= 2
        new:SetShown(not roomy); duplicate:SetShown(not roomy)
        local current = P.Current()
        makers[1].meta:SetText("Another saved set of options")
        makers[2].meta:SetText(current and ("Starts as a copy of " .. Display(current)) or "Starts as a copy")
        for i, card in ipairs(makers) do
            card:SetShown(roomy)
            card:SetEnabled(new:IsEnabled())
            U.Place(card, listPanel, 10, 34 + #items*49 + 10 + (i-1)*64, left-20, 58)
        end
    end

    -- Selected profile: assignment, copying and housekeeping are kept apart.
    local name = Line(details, "", "heading", 14, 10, right-214)
    local makeDefault = U.Button(details, "Use for new characters", right-194, 8, 180, function()
        if not selected then return end
        local ok, code = P.SetNewCharacterProfile(selected)
        if not ok and code ~= "unchanged" then R.Print("%s", P.Explain(code)) end
        w:Refresh()
    end, "secondary", 26)
    local status = Line(details, "", "body", 14, 35, right-28)
    local chips = CharacterChips(w, details, 14, 58, right-28, 2)
    Rule(w, details, 14, 122, right-28)
    local actionW = 200
    local use = U.Button(details, "Use on this character", 14, 134, actionW, function()
        if selected then SwitchProfile(selected) end
    end, "primary", 34)
    local useNote = U.Text(details, "", "body", actionW+24, 136, right-actionW-36)
    useNote:SetMaxLines(2)
    local copy = U.Button(details, "Copy into active…", 14, 178, actionW, function()
        if selected and selected ~= P.Current() and not InCombatLockdown() then ProfileChoice("profileCopyFrom", selected) end
    end, "secondary", 34)
    local copyNote = U.Text(details, "", "body", actionW+24, 180, right-actionW-36)
    copyNote:SetMaxLines(2)
    Rule(w, details, 14, 224, right-28)
    local third = math.floor((right-40)/3)
    local rename = U.Button(details, "Rename…", 14, 234, third, function()
        ManagementAction("rename", selected, function(newName) selected = newName; w:Refresh() end)
    end, "secondary", 28)
    local delete = U.Button(details, "Delete…", 20+third, 234, third, function()
        ProfileChoice("profileDelete", selected)
    end, "secondary", 28)
    local reset = U.Button(details, "Reset active…", 26+third*2, 234, right-40-third*2, function()
        ExistingAction("profiles:reset-current-profile")
    end, "secondary", 28)
    local housekeeping = Line(details, "", "body", 14, 266, right-28)

    -- search and links land on the control that does the job
    for id, control in pairs({ profileCurrent = use, ["profiles:new-profile"] = new, ["profiles:duplicate-current"] = duplicate,
        profileCopyFrom = copy, ["profiles:rename"] = rename, profileDelete = delete, ["profiles:reset-current-profile"] = reset }) do
        w.focus[id] = control
    end

    local function PaintDetails()
        local current = P.Current()
        local writable = not S.reviewPrivacy and selected ~= nil and P.Available()
        local combat = InCombatLockdown()
        local isActive = selected ~= nil and selected == current
        local users = selected and P.UsedBy(selected) or {}
        local isDefault = selected ~= nil and selected == P.NewCharacterProfile()
        name:SetText(selected and Display(selected) or "Choose a profile")
        status:SetText(not selected and "" or (isActive and "Active on this character" or "Saved profile")..
            (isDefault and " · New characters start with it" or ""))
        -- the banner already lists who shares the active profile
        -- the banner above already lists who shares the active profile
        chips:Paint(selected and not isActive and Characters(selected) or {}, isActive and "" or "No character uses this profile")
        use:SetLabel(isActive and "In use" or "Use on this character")
        use:SetEnabled(writable and not isActive and not combat)
        useNote:SetText(combat and "Profile changes wait until combat ends." or isActive and "This character is using it now."
            or "Switches this character. Neither profile is edited.")
        copy:SetEnabled(writable and not isActive and not combat)
        copyNote:SetText((not selected or isActive) and "Select another profile to copy its settings into this one."
            or ("Copies “%s” into “%s”, replacing its settings."):format(Display(selected), current and Display(current) or "the active profile"))
        makeDefault:SetShown(selected ~= nil and not isDefault)
        makeDefault:SetEnabled(writable)
        rename:SetEnabled(writable)
        delete:SetEnabled(writable and not isActive and not isDefault and #users == 0)
        reset:SetEnabled(writable and isActive and not combat)
        housekeeping:SetText(not selected and "" or isActive and "Reset returns this profile to default settings. You are asked first."
            or isDefault and "Can't be deleted: new characters start with it."
            or #users > 0 and "Can't be deleted while characters use it."
            or "Not in use. Deleting asks first.")
    end

    -- Recovery and backups.
    U.Section(w, "Recovery snapshots", 0, 472, 220)
    local fixtureTitle = U.Text(w, "Sample data", "muted", width-300, 473, 300)
    fixtureTitle:SetJustifyH("RIGHT"); fixtureTitle:Hide()
    local snaps = U.Panel(w, 0, 496, width, 156)
    local snapshotWidth = math.floor(width*.66)
    local snapshotID, reviewFixture
    local restore = U.Button(snaps, "Review restore…", snapshotWidth+12, 84, width-snapshotWidth-24, function()
        if not reviewFixture and not InCombatLockdown() then ManagementAction("restore", snapshotID) end
    end, "primary", 32)
    local snapshotName = Line(snaps, "", "body", snapshotWidth+12, 12, width-snapshotWidth-24)
    local snapshotDetail = U.Text(snaps, "", "muted", snapshotWidth+12, 34, width-snapshotWidth-24)
    snapshotDetail:SetMaxLines(3)
    local function InspectSnapshot(item)
        snapshotID = item and item.id
        snapshotName:SetText(item and item.name or "Choose a snapshot")
        snapshotDetail:SetText(item and ("Before "..item.kind:lower().." · "..item.at..
            "\nRestores as a new profile; yours are kept.") or "Review a restore before anything changes.")
        restore:SetEnabled(not S.reviewPrivacy and not reviewFixture and snapshotID ~= nil and P.Available() and not InCombatLockdown())
    end
    local backupTable = C.Table(w.ctx, snaps, {
        { key="name", label="Profile", fraction=2, min=120 },
        { key="kind", label="Captured before", fraction=1, min=126 },
        { key="at", label="Captured", fraction=1, min=136 },
    }, 3, InspectSnapshot, { sortKey="at", ascending=false })
    U.Place(backupTable, snaps, 10, 6, snapshotWidth-12)
    backupTable:SetDense(true)
    local empty = C.Frame(w.ctx, "Frame", snaps)
    U.Place(empty, snaps, 0, 0, width, 128)
    U.Icon(empty, "reviewChanges", 22, 24, 48)
    local emptyTitle = U.Text(empty, "", "heading", 88, 24, width-108)
    local emptyText = U.Text(empty, "", "muted", 88, 52, width-108)

    local backupCount = Line(w, "", "muted", 0, 693, width-200)
    local OpenBackups
    local backups = U.Button(w, "Local backups…", width-190, 686, 190, function() OpenBackups() end, "secondary", 32)

    local unavailable = U.Panel(w, 0, panelY, width, 130)
    local why = U.Text(unavailable, "", "body", 12, 14, width-24)
    local recover = U.Button(unavailable, "Open profile recovery guide", 12, 78, 260, function()
        if not S.reviewPrivacy and R:OpenProfileRecovery() then S.Close() end
    end, "primary", 34)

    local function RecoveryRows()
        local records, reason = R.ProfileRecovery.List()
        local rows = {}
        for _, record in ipairs(records) do
            rows[#rows+1] = { id=record.id, name=Display(record.name),
                kind=tostring(record.kind):gsub("-"," "):gsub("^%l",string.upper),
                at=type(date)=="function" and date("%Y-%m-%d %H:%M",record.at) or tostring(record.at) }
        end
        if reviewFixture and S.reviewPrivacy then
            rows = {
                {id="sample-a",name="Example profile A",kind="Copy settings",at="2026-12-19 14:30"},
                {id="sample-b",name="Example profile B",kind="Reset",at="2026-12-18 10:15"},
                {id="sample-c",name="Example profile C",kind="Delete",at="2026-12-17 09:45"},
            }
        end
        local hasSnapshot = #rows > 0
        backupTable:SetCapacity(math.max(1, math.min(#rows, 3)))
        local keep
        for _, item in ipairs(rows) do if item.id == snapshotID then keep = snapshotID; break end end
        backupTable:SetItems(rows)
        backupTable:SetSelection(keep or (rows[1] and rows[1].id))
        backupTable:SetShown(hasSnapshot)
        empty:SetShown(not hasSnapshot)
        snaps:SetHeight(hasSnapshot and 156 or 96)   -- an empty store needs a line, not a hall
        restore:SetShown(hasSnapshot)
        snapshotName:SetShown(hasSnapshot); snapshotDetail:SetShown(hasSnapshot)
        fixtureTitle:SetShown(not not (reviewFixture and S.reviewPrivacy))
        emptyTitle:SetText(reason and "Recovery snapshots are unavailable" or "No recovery snapshots yet")
        emptyText:SetText(reason and "Check local backups and profile recovery availability." or
            "A snapshot is taken automatically before switching, copying, resetting and other profile changes.")
    end

    Refresh = function()
        local available, reason = P.Available()
        local current = P.Current()
        local writable = available and not S.reviewPrivacy and not InCombatLockdown()

        hero:SetShown(available); listPanel:SetShown(available); details:SetShown(available)
        unavailable:SetShown(not available)
        local recovering = not available and P.NeedsRecovery and P.NeedsRecovery()
        if not available then why:SetText(recovering and "Reconnect this character to your saved settings using the recovery guide." or P.Explain(reason)) end
        recover:SetShown(not not recovering)
        recover:SetEnabled(not S.reviewPrivacy and not InCombatLockdown())
        new:SetEnabled(writable); duplicate:SetEnabled(writable)

        wipe(items)
        local exists = false
        if available then
            for _, profile in ipairs(P.List()) do
                items[#items+1] = { id=profile, name=Display(profile), active=profile==current,
                    default=profile==P.NewCharacterProfile(), count=#P.UsedBy(profile) }
                if profile == selected then exists = true end
            end
        end
        if not exists then selected = current end
        if available and current then
            local users = Characters(current)
            activeName:SetText(Display(current))
            activeNote:SetText(current == P.NewCharacterProfile() and "New characters start with it" or "This character uses it")
            sharedTitle:SetText(#users > 1 and ("Shared by %d characters · changes affect all of them"):format(#users) or "Used by this character only")
            activeChips:Paint(users)
            PaintList()
            PaintMakers()
            PaintDetails()
        end
        RecoveryRows()
        local saved = not S.reviewPrivacy and R.Restore and R.Restore.List and #R.Restore.List()
        backupCount:SetText("Local backups save, export or import your settings"..
            (saved and (" · %d saved"):format(saved) or "")..". Restoring is reviewed separately.")
        backups:SetEnabled(not S.reviewPrivacy and R.Restore ~= nil)
    end
    -- backups take the page over, then give it back
    local backupsView, hidden
    local function CloseBackups()
        if not hidden then return end
        backupsView:Hide()
        for _, part in ipairs(hidden) do part:Show() end
        hidden = nil
        Refresh()
    end
    w:HookScript("OnHide", function() CloseBackups() end)
    OpenBackups = function()
        if not backupsView then
            backupsView = S.BackupsView(w.ctx, w, width, CloseBackups)
        end
        if not hidden then
            hidden = {}
            for _, set in ipairs({ { w:GetChildren() }, { w:GetRegions() } }) do
                for _, part in ipairs(set) do
                    if part ~= backupsView and part:IsShown() then hidden[#hidden+1] = part; part:Hide() end
                end
            end
        end
        backupsView:Open()
    end
    w.OpenBackups = function() OpenBackups() end
    U.OnRefresh(w, function() if not hidden then Refresh() end end)
    local function Live() if w:IsVisible() and not S.reviewPrivacy and not hidden then Refresh() end end
    P.OnChange(Live)
    R:On("PLAYER_REGEN_DISABLED", Live)
    R:On("PLAYER_REGEN_ENABLED", Live)
    w:HookScript("OnHide", function()
        if reviewFixture then reviewFixture = nil; RecoveryRows() end
    end)
    w.review = w.review or {}
    w.review.backups = function() OpenBackups() end
    w.review.selected = function()
        for _, candidate in ipairs(P.List()) do
            if candidate ~= P.Current() then selected = candidate; Refresh(); return end
        end
        selected = P.Current(); Refresh()
    end
    w.review.snapshots = function()
        local records = R.ProfileRecovery.List()
        if records[1] then backupTable:SetSelection(records[1].id) end
    end
    w.review.sampleSnapshots = function()
        if not S.reviewPrivacy then return false end
        reviewFixture = true; snapshotID = nil; RecoveryRows()
    end
    Refresh()
    w:SetHeight(724)
end)
