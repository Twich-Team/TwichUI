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

local function OpenCapability(id)
    local capability = K.Capability("sharing", "sharing", id)
    if capability then
        local ok = capability.open()
        if ok then S.Close() end
        return ok
    end
    R.Print("This sharing action is unavailable. Check Configuration sharing.")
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

    -- Selected profile: assignment, copying and housekeeping are kept apart.
    local name = Line(details, "", "heading", 14, 10, right-28)
    local status = Line(details, "", "muted", 14, 35, right-28)
    local chips = CharacterChips(w, details, 14, 58, right-28, 2)
    Rule(w, details, 14, 122, right-28)
    local actionW = 200
    local use = U.Button(details, "Use on this character", 14, 134, actionW, function()
        if selected then SwitchProfile(selected) end
    end, "primary", 34)
    local useNote = U.Text(details, "", "muted", actionW+24, 136, right-actionW-36)
    useNote:SetMaxLines(2)
    local copy = U.Button(details, "Copy into active…", 14, 178, actionW, function()
        if selected and selected ~= P.Current() and not InCombatLockdown() then ProfileChoice("profileCopyFrom", selected) end
    end, "secondary", 34)
    local copyNote = U.Text(details, "", "muted", actionW+24, 180, right-actionW-36)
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
    local housekeeping = Line(details, "", "muted", 14, 266, right-28)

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
        chips:Paint(selected and Characters(selected) or {}, "No character uses this profile")
        use:SetLabel(isActive and "In use" or "Use on this character")
        use:SetEnabled(writable and not isActive and not combat)
        useNote:SetText(combat and "Profile changes wait until combat ends." or isActive and "This character is using it now."
            or "Switches this character. Neither profile is edited.")
        copy:SetEnabled(writable and not isActive and not combat)
        copyNote:SetText((not selected or isActive) and "Select another profile to copy its settings into this one."
            or ("Replaces the settings in “%s” with these."):format(current and Display(current) or "the active profile"))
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
    local fixtureTitle = U.Text(w, "Synthetic review snapshots · sample data", "muted", width-300, 473, 300)
    fixtureTitle:SetJustifyH("RIGHT"); fixtureTitle:Hide()
    local snaps = U.Panel(w, 0, 496, width, 128)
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
    U.Icon(empty, "reviewChanges", 22, 32, 64)
    local emptyTitle = U.Text(empty, "", "heading", 104, 34, width-124)
    local emptyText = U.Text(empty, "", "muted", 104, 62, width-124)

    local backupCount = Line(w, "", "muted", 0, 641, width-200)
    local backups = U.Button(w, "Local backups…", width-190, 634, 190, function() OpenCapability("backup") end, "secondary", 32)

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
            PaintDetails()
        end
        RecoveryRows()
        local saved = not S.reviewPrivacy and R.Restore and R.Restore.List and #R.Restore.List()
        backupCount:SetText("Local backups save, export or import your settings"..
            (saved and (" · %d saved"):format(saved) or "")..". Restoring is reviewed separately.")
        backups:SetEnabled(not S.reviewPrivacy and K.Capability("sharing", "sharing", "backup") ~= nil)
    end
    U.OnRefresh(w, Refresh)
    local function Live() if w:IsVisible() and not S.reviewPrivacy then Refresh() end end
    P.OnChange(Live)
    R:On("PLAYER_REGEN_DISABLED", Live)
    R:On("PLAYER_REGEN_ENABLED", Live)
    w:HookScript("OnHide", function()
        if reviewFixture then reviewFixture = nil; RecoveryRows() end
    end)
    w.review = w.review or {}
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
    w:SetHeight(672)
end)

---------------------------------------------------------------------------
-- Configuration sharing: one place to send, receive and follow progress. Choosing what to save and the
-- review/apply step stay in the existing sharing window, which owns their confirmations and Undo.
---------------------------------------------------------------------------
local BUSY = { offered = true, packing = true, sending = true, delivered = true }
local INCOMING = { waiting = true, receiving = true, unpacking = true, checking = true }

local function Plural(n, one) return n == 1 and ("1 "..one) or (n.." "..one.."s") end

S.Register("sharing", function(w)
    local width = w.width
    local Display = Aliases()
    local Share, Setups = R.Share, R.Setups
    local view, sourceAt, sendError = "send", 1, nil
    local Refresh, Show

    local function Person(name) return Display(Share and Share.Short(name) or name, "Player") end
    local function On() return R:Enabled("setupSharing") end

    U.Text(w, "Configuration sharing", "title", 0, 0, width-140)
    U.Text(w, "Send your addon settings to a friend, or review what a friend sent you. Nothing is applied without your say-so.", "muted", 0, 36, width-140)
    local profilesLink = U.Button(w, "Profiles ›", width-124, 4, 124, function() U.Go("profiles") end, "secondary", 34)
    local half = math.floor((width-24)/2)
    local switch = U.Field(w, "setupSharing", 0, 62, half)
    local accepts = U.Field(w, "acceptSetups", half+24, 62, half)

    local tabs = C.Segmented(w.ctx, w, 320, { { value="send", label="Send" }, { value="receive", label="Receive" } }, "send",
        function(value) Show(value) end)
    U.Place(tabs, w, 0, 108)
    local notice = Line(w, "", "muted", 334, 116, width-334)
    notice:SetJustifyH("RIGHT")

    local views = {}
    for _, key in ipairs({ "send", "receive", "diagnostics" }) do
        views[key] = C.Frame(w.ctx, "Frame", w)
        U.Place(views[key], w, 0, 148, width, 462)
    end

    -----------------------------------------------------------------------
    -- Send
    -----------------------------------------------------------------------
    local sendView = views.send
    local contentW = math.floor(width*.52)
    local toX, toW = contentW+12, width-contentW-12

    local what = U.Panel(sendView, 0, 0, contentW, 270)
    U.Section(what, "1 · What you send", 14, 10, contentW-28)
    local packTitle = Line(what, "", "heading", 14, 38, contentW-28)
    local packDate = Line(what, "", "muted", 14, 62, contentW-28)
    local parts = {}
    for i, def in ipairs({ { "Addon settings", "profilesSharing" }, { "TwichUI settings", "settingsCustomize" },
        { "EllesmereUI profile", "profiles" }, { "Edit Mode layout", "settingsExplore" } }) do
        local y = 86+(i-1)*34
        U.Icon(what, def[2], 14, y+2, 26)
        U.Text(what, def[1], "body", 50, y+6, 150)
        parts[i] = Line(what, "", "muted", 200, y+7, contentW-214)
        parts[i]:SetJustifyH("RIGHT")
    end
    local addonTip = C.Frame(w.ctx, "Frame", what); U.Place(addonTip, what, 14, 86, contentW-28, 32)
    addonTip:EnableMouse(true)
    local addonNames = {}
    C.Tooltip(w.ctx, addonTip, { title = "Addons in your saved setup", text = function()
        return #addonNames > 0 and table.concat(addonNames, "\n", 1, math.min(#addonNames, 30)) or "No addon settings saved."
    end })
    local bw = math.floor((contentW-38)/2)
    local choose = U.Button(what, "Choose and save…", 14, 226, bw, function() OpenCapability("configuration") end, "secondary", 32)
    local preview = U.Button(what, "Inspect contents…", 24+bw, 226, contentW-38-bw, function()
        if not S.reviewPrivacy and R.ExplorerWindow then R.ExplorerWindow.Show("share:preview"); S.Close() end
    end, "secondary", 32)

    local to = U.Panel(sendView, toX, 0, toW, 270)
    U.Section(to, "2 · Who receives it", 14, 10, toW-28)
    local recipient = C.Input(w.ctx, to, toW-28, "", function(_, _, user)
        if user then sendError = nil end
        if Refresh then Refresh() end
    end)
    U.Place(recipient, to, 14, 40)
    local hint = Line(to, "", "muted", 14, 78, toW-28)
    local target = U.Button(to, "Use my target", 14, 102, 160, function()
        if S.reviewPrivacy then return end
        if UnitIsPlayer("target") then recipient:SetText(GetUnitName("target", true) or "") end
        sendError = nil; Refresh()
    end, "secondary", 30)
    Rule(w, to, 14, 146, toW-28)
    local promise = U.Text(to, "They are asked before anything downloads, then choose what to apply. Nothing of yours changes.", "muted", 14, 156, toW-28)
    promise:SetMaxLines(3)
    local send = U.Button(to, "Send", 14, 226, toW-28, function()
        if S.reviewPrivacy or not On() or not Share then return end
        local ok, reason = Share:SendTo(recipient:GetText())
        sendError = not ok and reason or nil
        recipient:ClearFocus()
        Refresh()
    end, "primary", 32)
    recipient:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if send:IsEnabled() then send:Click() end
    end)
    w.focus["sharing:configuration-sharing"] = send

    local progress = U.Panel(sendView, 0, 282, width, 100)
    U.Section(progress, "3 · Progress", 14, 10, 160)
    local route = Line(progress, "", "body", 180, 12, width-300)
    local bar, barFill = C.Progress(w.ctx, progress, width-28, 14, { w.ctx:Color("accentText") }, 0, false)
    U.Place(bar, progress, 14, 40)
    local phase = U.Text(progress, "", "muted", 14, 62, width-28)
    phase:SetMaxLines(2)
    local stop = U.Button(progress, "Stop", width-94, 6, 80, function()
        if not S.reviewPrivacy and Share and Share.outgoing and BUSY[Share.outgoing.stage] then Share:CancelSend() end
    end, "secondary", 26)

    local single = U.Panel(sendView, 0, 394, width, 66)
    U.Icon(single, "reminders", 14, 14, 36)
    U.Text(single, "Share just one reminder", "body", 62, 13, width-300)
    U.Text(single, "Pick it in Reminders. It is added for them turned off, and nothing is replaced.", "muted", 62, 36, width-300)
    local reminder = U.Button(single, "Choose reminder…", width-204, 17, 190, function()
        local capability = K.Capability("reminders", "sharing", "reminder")
        if not S.reviewPrivacy and capability then capability.open() end
    end, "secondary", 32)

    local function PaintPack()
        local mine = not S.reviewPrivacy and Setups and Setups.Mine()
        wipe(addonNames)
        local twich = mine and type(mine.twichui) == "table" and mine.twichui.status == "ok"
        if mine then
            for _, g in ipairs(Setups.PackByAddon(mine)) do addonNames[#addonNames+1] = Clean(g.title) end
        end
        local has = mine and (next(mine.tables or {}) or mine.eui or mine.twichui)
        packTitle:SetText(S.reviewPrivacy and "Your saved setup" or has and "Your saved setup" or "Nothing saved yet")
        packDate:SetText(has and ("Saved %s · version %d · sent as saved"):format(
            date("%b %d, %H:%M", mine.created or 0), mine.version or 1) or "Choose addons, or parts of them, and save once before sending.")
        local n = #addonNames
        parts[1]:SetText(n > 0 and (Plural(n, "addon").." · "..table.concat(addonNames, ", ", 1, math.min(n, 2))..(n > 2 and "…" or "")) or "Not included")
        parts[2]:SetText(twich and "Included" or "Not included")
        parts[3]:SetText(mine and mine.eui and "Included" or "Not included")
        parts[4]:SetText(mine and mine.editMode and "Included" or "Not included")
        return has
    end
    local hasPack

    local function PaintSend()
        local o = Share and not S.reviewPrivacy and Share.outgoing
        local busy = o and BUSY[o.stage]
        local name = recipient:GetText()
        local blocked = Share and Share.Blocked()
        hint:SetText(Share and Share.NameHint() or "")
        local reason = not On() and "Turn on Configuration sharing to send."
            or blocked and "Sharing is blocked here (instance restrictions). Try in a city."
            or not hasPack and "Save your setup first."
            or busy and "One send at a time."
            or name == "" and "Type your friend's name."
        send:SetEnabled(not S.reviewPrivacy and Share ~= nil and not reason)
        send:SetLabel(name ~= "" and not S.reviewPrivacy and ("Send to "..Clean(name)) or "Send")
        choose:SetEnabled(not S.reviewPrivacy and K.Capability("sharing", "sharing", "configuration") ~= nil)
        preview:SetEnabled(not S.reviewPrivacy and hasPack and R.ExplorerWindow ~= nil)
        target:SetEnabled(not S.reviewPrivacy)
        reminder:SetEnabled(not S.reviewPrivacy and K.Capability("reminders", "sharing", "reminder") ~= nil)

        local stage, label, fraction = "idle", "No transfer", 0
        if o then stage, label, fraction = Share.OutgoingStatus(o) end
        if o then
            route:SetText(("You  ›  %s  ·  %s"):format(Person(o.target), o.kind == "layout" and "layout package" or "saved setup"))
        else route:SetText("") end
        barFill:SetValue(fraction*100)
        stop:SetShown(busy and true or false)
        local text
        if sendError then text = Clean(sendError)
        elseif not o then text = reason or "Ready to send."
        elseif stage == "offered" then text = "Waiting for them to accept…"
        elseif stage == "packing" then text = "They accepted. Preparing your settings…"
        elseif stage == "sending" then text = ("Sending · %d%%"):format(fraction*100)
        elseif stage == "delivered" then text = "All sent. Waiting for them to confirm receipt…"
        elseif stage == "done" then text = "Complete. They received it and decide what to apply."
        else text = label..(o.reason and (" · "..Clean(o.reason)) or "") end
        phase:SetText(text)
    end

    -----------------------------------------------------------------------
    -- Receive
    -----------------------------------------------------------------------
    local receiveView = views.receive
    local offer = U.Panel(receiveView, 0, 0, width, 92)
    U.Section(offer, "Incoming", 14, 10, 160)
    local offerTitle = Line(offer, "", "heading", 14, 36, width-290)
    local offerDetail = Line(offer, "", "muted", 14, 64, width-290)
    local offerSender
    local function Answer(accept)
        if S.reviewPrivacy or not Share or not offerSender then return end
        Share:Respond(offerSender, accept)
        if StaticPopup_Hide then StaticPopup_Hide("TWICHUI_OFFER"); StaticPopup_Hide("TWICHUI_LAYOUT_OFFER") end
        Refresh()
    end
    local accept = U.Button(offer, "Download", width-262, 30, 130, function() Answer(true) end, "primary", 34)
    local decline = U.Button(offer, "Not now", width-124, 30, 110, function() Answer(false) end, "secondary", 34)
    local inBar, inFill = C.Progress(w.ctx, offer, 240, 14, { w.ctx:Color("accentText") }, 0, false)
    U.Place(inBar, offer, width-254, 40)

    local listW = math.floor(width*.36)
    local detailW = width-listW-12
    local list = U.Panel(receiveView, 0, 104, listW, 356)
    U.Section(list, "Received setups", 12, 10, listW-24)
    local cards, sources = {}, {}
    for i = 1, 5 do
        local card = U.QuietCard(list, 10, 36+(i-1)*56, listW-20, 50, function(self) sourceAt = self.index; Refresh() end)
        card.name = Line(card, "", "body", 10, 8, listW-40)
        card.meta = Line(card, "", "muted", 10, 28, listW-40)
        cards[i] = card
    end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        sourceAt = math.max(1, math.min(#sources, sourceAt-delta)); Refresh()
    end)
    local listEmpty = U.Text(list, "Nothing received yet. When a friend sends you a setup, it waits here.", "muted", 14, 44, listW-28)

    local review = U.Panel(receiveView, listW+12, 104, detailW, 356)
    local fromTitle = Line(review, "", "heading", 14, 12, detailW-28)
    local fromMeta = Line(review, "", "muted", 14, 38, detailW-28)
    U.Section(review, "What applying would do", 14, 66, detailW-28)
    local effects = {}
    for i = 1, 4 do
        local y = 94+(i-1)*42
        Rule(w, review, 14, y-4, detailW-28)
        local verb = C.Text(w.ctx, review, "controlLabel", "", "accentText")
        U.Place(verb, review, 14, y+6, 76)
        effects[i] = { verb=verb, title=Line(review, "", "body", 96, y+1, detailW-110),
            detail=Line(review, "", "muted", 96, y+20, detailW-110) }
    end
    local reviewNote = U.Text(review, "", "muted", 14, 266, detailW-28)
    reviewNote:SetMaxLines(3)
    local open = U.Button(review, "Review and apply…", 14, 312, 220, function()
        if not S.reviewPrivacy then OpenCapability("received") end
    end, "primary", 32)

    local function Effect(i, verb, title, detail)
        local row = effects[i]
        row.verb:SetText(verb or ""); row.title:SetText(title or ""); row.detail:SetText(detail or "")
        row.title:SetAlpha(verb == "—" and .55 or 1)
    end

    local function PaintIncoming()
        local asking, moving, last, askingFrom, movingFrom, lastFrom
        for sender, inc in pairs(not S.reviewPrivacy and Share and Share.incoming or {}) do
            if inc.stage == "asking" then asking, askingFrom = inc, sender
            elseif INCOMING[inc.stage] then moving, movingFrom = inc, sender
            elseif inc.stage == "done" or inc.stage == "failed" then last, lastFrom = inc, sender end
        end
        offerSender = askingFrom
        accept:SetShown(asking ~= nil); decline:SetShown(asking ~= nil)
        inBar:SetShown(asking == nil and moving ~= nil)
        if asking then
            local what = asking.kind == "layout" and "a layout package" or "their setup"
            offerTitle:SetText(("%s wants to send you %s"):format(Person(askingFrom), what))
            local o = asking.offer
            offerDetail:SetText(o and asking.kind ~= "layout" and ("%s%s. Downloading changes nothing yet."):format(
                Plural(tonumber(o.addons) or 0, "addon"), type(o.twichui) == "table" and " and TwichUI settings" or "")
                or "It is stored only. Downloading changes nothing.")
        elseif moving then
            offerTitle:SetText("Receiving from "..Person(movingFrom))
            local fraction = (moving.stage == "unpacking" or moving.stage == "checking") and 1
                or (moving.expected or 0) > 0 and math.min(1, (moving.got or 0)/moving.expected) or 0
            inFill:SetValue(fraction*100)
            offerDetail:SetText(moving.stage == "waiting" and "Getting ready…" or moving.stage == "unpacking" and "Unpacking…"
                or moving.stage == "checking" and "Checking the package…" or ("%d%% received"):format(fraction*100))
        elseif last then
            local ok = last.stage == "done"
            offerTitle:SetText(ok and ("Received from "..Person(lastFrom)) or ("Transfer from "..Person(lastFrom).." did not finish"))
            offerDetail:SetText(ok and (last.kind == "layout" and "Stored. Review it with /tui layout." or "Ready to review below.")
                or Clean(last.reason or "Receiving failed."))
        else
            offerTitle:SetText("No offers waiting")
            offerDetail:SetText(On() and "A friend's offer appears here and asks you first." or "Turn on Configuration sharing to receive.")
        end
        return asking ~= nil or moving ~= nil
    end

    local function PaintSources()
        wipe(sources)
        if not S.reviewPrivacy and Setups then for _, s in ipairs(Setups.Sources()) do sources[#sources+1] = s end end
        sourceAt = math.max(1, math.min(sourceAt, #sources))
        local first = math.max(0, math.min(sourceAt-3, #sources-5))
        for i, card in ipairs(cards) do
            local src = sources[first+i]
            card:SetShown(src ~= nil)
            if src then
                card.index = first+i
                card.name:SetText("From "..Clean(src.from))
                card.meta:SetText(date("%b %d, %H:%M", src.pack.received or src.pack.created or 0).." · version "..(src.pack.version or 1))
                card:SetSelected(first+i == sourceAt)
            end
        end
        listEmpty:SetShown(#sources == 0)
        local src = sources[sourceAt]
        open:SetEnabled(not S.reviewPrivacy and src ~= nil and K.Capability("sharing", "sharing", "received") ~= nil)
        if not src then
            fromTitle:SetText("Nothing to review")
            fromMeta:SetText("You always see the changes before applying.")
            Effect(1, "Replace", "Addon settings", "Settings you already have for those addons")
            Effect(2, "Create", "EllesmereUI profile", "Added as a new profile")
            Effect(3, "Choose", "TwichUI settings", "By feature; into a new profile if you prefer")
            Effect(4, "Manual", "Edit Mode layout", "You import the layout text yourself")
            reviewNote:SetText("")
            return
        end
        local pack = src.pack
        local replace, new, missing = {}, {}, {}
        for _, g in ipairs(Setups.PackByAddon(pack)) do
            local effect = Setups.ApplyEffect(g)
            local into = effect == "replace" and replace or effect == "new" and new or missing
            into[#into+1] = Clean(g.title)
        end
        fromTitle:SetText(("%s  ›  this character"):format(Clean(src.from)))
        fromMeta:SetText(("Saved %s · version %d%s"):format(date("%b %d, %H:%M", pack.created or 0), pack.version or 1,
            #sources > 1 and (" · %d of %d"):format(sourceAt, #sources) or ""))
        local function Names(t) return table.concat(t, ", ", 1, math.min(#t, 4))..(#t > 4 and "…" or "") end
        Effect(1, #replace > 0 and "Replace" or "—", #replace > 0 and ("Your settings for "..Plural(#replace, "addon")) or "No addon settings replaced", Names(replace))
        Effect(2, #new > 0 and "Add" or "—", #new > 0 and ("Settings for "..Plural(#new, "addon")) or "No addon settings added", Names(new))
        Effect(3, pack.twichui and "Choose" or "—", pack.twichui and "TwichUI settings" or "No TwichUI settings",
            pack.twichui and "Imported separately, by feature; a new profile is possible" or "")
        Effect(4, pack.eui and "Create" or "—", pack.eui and "EllesmereUI profile" or "No EllesmereUI profile",
            pack.eui and "Added as a new profile; nothing is replaced" or "")
        reviewNote:SetText((#missing > 0 and ("Not installed or turned off: "..Names(missing)..". ") or "")..
            (pack.editMode and "An Edit Mode layout is included to import yourself. " or "")..
            "You tick what to keep and confirm in the review window. Replaced addon settings are backed up for Undo.")
    end

    -----------------------------------------------------------------------
    -- Sending options and diagnostics
    -----------------------------------------------------------------------
    local diag = views.diagnostics
    local options = U.Panel(diag, 0, 0, width, 170)
    U.Section(options, "Sending options", 14, 10, width-28)
    local transport = U.Field(options, "shareTransport", 14, 38, width-28)
    local transportHelp = U.Text(options, "", "muted", 14, 80, width-28)
    transportHelp:SetMaxLines(3)
    local check = U.Field(options, "groupCheck", 14, 130, width-28)
    local tools = U.Panel(diag, 0, 182, width, 206)
    U.Section(tools, "Compatibility and saved data", 14, 10, width-28)
    local blockedText = U.Text(tools, "", "muted", 14, 38, width-28)
    local toolW = math.floor((width-40)/2)
    local toolButtons = {}
    local function Tool(i, label, action)
        local x, y = 14+((i-1)%2)*(toolW+12), 66+math.floor((i-1)/2)*42
        toolButtons[i] = U.Button(tools, label, x, y, toolW, function()
            if not S.reviewPrivacy then action() end
        end, "secondary", 32)
    end
    Tool(1, "Party compatibility check…", function() if R.Window then R.Window:ShowParty(); S.Close() end end)
    Tool(2, "Test on myself", function()
        if not Share or not On() then return end
        local ok, reason = Share:SendToSelf()
        sendError = not ok and reason or nil
        Show("send")
    end)
    Tool(3, "Saved data explorer…", function() if R.ExplorerWindow then R.ExplorerWindow.Show(); S.Close() end end)
    Tool(4, "Addon saved data…", function() if R.StoredDataWindow then R.StoredDataWindow:Show(); S.Close() end end)
    local toolNote = U.Text(tools, "Test on myself sends your saved setup to your own character only. The data windows are read-only.", "muted", 14, 156, width-28)
    toolNote:SetMaxLines(2)

    local more = U.Button(w, "Sending options and diagnostics ›", 0, 618, 310, function()
        Show(view == "diagnostics" and "send" or "diagnostics")
    end, "secondary", 30)

    Refresh = function()
        for key, frame in pairs(views) do frame:SetShown(key == view) end
        more:SetLabel(view == "diagnostics" and "‹ Back to sharing" or "Sending options and diagnostics ›")
        tabs:SetValue(view)
        local offers = 0
        for _, inc in pairs(not S.reviewPrivacy and Share and Share.incoming or {}) do
            if inc.stage == "asking" then offers = offers+1 end
        end
        tabs.buttons[2].label:SetText(offers > 0 and ("Receive (%d)"):format(offers) or "Receive")
        local o = Share and not S.reviewPrivacy and Share.outgoing
        notice:SetText(offers > 0 and view ~= "receive" and "A friend is waiting for your answer."
            or o and BUSY[o.stage] and view ~= "send" and ("Sending to %s…"):format(Person(o.target)) or "")
        if view == "send" then PaintSend()
        elseif view == "receive" then PaintIncoming(); PaintSources()
        else
            local t = Share and Share.Transport()
            transportHelp:SetText(t and Share.TRANSPORT_HELP[t] or "")
            blockedText:SetText(not Share and "Sharing service unavailable." or Share.Blocked()
                and "This area currently blocks addon messages. Sending will work again elsewhere."
                or "Addon messages are not blocked here. Both players need a recent TwichUI.")
            toolButtons[1]:SetEnabled(not S.reviewPrivacy and R.Window ~= nil)
            toolButtons[2]:SetEnabled(not S.reviewPrivacy and On() and Share ~= nil)
            toolButtons[3]:SetEnabled(not S.reviewPrivacy and R.ExplorerWindow ~= nil)
            toolButtons[4]:SetEnabled(not S.reviewPrivacy and R.StoredDataWindow ~= nil)
        end
        if S.reviewPrivacy then
            for _, field in ipairs({ switch, accepts, transport, check }) do
                if field then field.control:SetEnabled(false) end
            end
        end
    end
    Show = function(key)
        view = key
        if key == "send" then hasPack = PaintPack() end
        Refresh()
    end

    local queued
    if Share then Share:OnChange(function()
        if queued or not w:IsVisible() or S.reviewPrivacy then return end
        queued = true
        C_Timer.After(0.25, function()
            queued = false
            if w:IsVisible() and not S.reviewPrivacy then Refresh() end
        end)
    end) end
    if R.Switches and R.Switches.OnChange then R.Switches.OnChange(function(key)
        if (key == "setupSharing" or key == "acceptSetups") and w:IsVisible() then w:Refresh() end
    end) end
    -- Saved contents are read when the page or view is shown, not on each transfer tick.
    U.OnRefresh(w, function() hasPack = PaintPack(); Refresh() end)

    -- The older option rows that only opened windows land on the control that now does the same job.
    local homes = {
        ["Configuration sharing"] = { send, "send" }, ["Received setups"] = { open, "receive" },
        ["Outgoing setup or layout"] = { stop:GetParent(), "send" }, ["Share a reminder"] = { reminder, "send" },
        ["Backups and recovery"] = { profilesLink }, ["What would I send?"] = { preview, "send" },
        ["Addon data"] = { toolButtons[4], "diagnostics" }, ["Saved Data Explorer"] = { toolButtons[3], "diagnostics" },
    }
    local rowView = { shareTransport = "diagnostics", groupCheck = "diagnostics" }
    for _, row in ipairs(K.pages.sharing and K.pages.sharing.rows or {}) do
        local home = row.kind ~= "toggle" and row.kind ~= "checkbox" and homes[row:GetName()]
        if home then w.focus[row.id] = home[1]; rowView[row.id] = home[2] end
    end
    w.focus["sharing:configuration-sharing"] = send; rowView["sharing:configuration-sharing"] = "send"
    w.selectRow = function(id) if rowView[id] then Show(rowView[id]) end end
    w.hasWorkspace = true   -- this page is the whole experience: no appended option list
    w.review = w.review or {}
    w.review.send = function() Show("send") end
    w.review.receive = function() Show("receive") end
    w.review.diagnostics = function() Show("diagnostics") end
    w:Refresh()
    w:SetHeight(656)
end)
