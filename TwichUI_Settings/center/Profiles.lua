-- Profile presentation. Selection and inspection are local to the window.
-- The Profiles service owns all profile changes and existing recovery workflows.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local P = R.Profiles

local function Label(value, kind, aliases)
    if value == nil then return "Unknown" end
    if S.reviewPrivacy then
        local map = aliases[kind]
        if not map.names[value] then
            map.count = map.count+1
            map.names[value] = (kind == "character" and "Character " or "Profile ")..map.count
        end
        value = map.names[value]
    elseif kind == "character" then value = P.CharacterDisplayName(value) end
    return tostring(value or ""):gsub("[%c]", "?"):gsub("|", "||")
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

S.Register("profiles", function(w)
    local width = w.width
    local aliases = { profile = {count = 0, names = {}}, character = {count = 0, names = {}} }
    local function Display(value, kind) return Label(value, kind or "profile", aliases) end
    U.Text(w, "Profiles", "title", 0, 0, width-206)
    U.Text(w, "Manage saved configurations and character assignments.", "body", 0, 38, width-206)
    U.Button(w, "Configuration sharing ›", width-196, 0, 196, function() U.Go("sharing") end, "secondary", 34)

    local banner = U.Panel(w, 0, 72, width, 77)
    U.Icon(banner, "profiles", 16, 10, 56)
    U.Section(banner, "Active profile", 88, 11, math.floor(width*.44)-100)
    local activeName = U.Text(banner, "", "heading", 88, 37, math.floor(width*.44)-100)
    activeName:SetMaxLines(1)
    local activeDetails = U.Text(banner, "", "muted", math.floor(width*.44), 29, math.floor(width*.56)-334)
    local actionWidth = 146
    local new = U.Button(banner, "New profile…", width-actionWidth*2-28, 21, actionWidth, function()
        ExistingAction("profiles:new-profile")
    end, "secondary", 35)
    local duplicate = U.Button(banner, "Duplicate current…", width-actionWidth-14, 21, actionWidth, function()
        ExistingAction("profiles:duplicate-current")
    end, "primary", 35)

    local left = math.floor((width-14)*.57)
    local rightX, right = left+14, width-left-14
    local panelY, panelH = 161, 328
    local listPanel = U.Panel(w, 0, panelY, left, panelH)
    local details = U.Panel(w, rightX, panelY, right, panelH)
    U.Section(listPanel, "Saved profiles", 13, 12, left-26)
    U.Section(details, "Selected profile", 13, 12, right-26)
    local name = U.Text(details, "", "heading", 13, 43, right-26)
    name:SetMaxLines(1)
    local status = U.Text(details, "", "body", 13, 72, right-26)
    local users = U.Text(details, "", "body", 13, 104, right-26)
    local selected
    local half = math.floor((right-34)/2)
    local use = U.Button(details, "Use selected profile", 13, 202, right-26, function()
        if selected then SwitchProfile(selected) end
    end, "primary", 34)
    local rename = U.Button(details, "Rename…", 13, 244, half, function() ManagementAction("rename",selected,function(name) selected=name; w:Refresh() end) end, "secondary", 30)
    local copy = U.Button(details, "Copy into active…", 21+half, 244, right-34-half, function()
        if selected and selected ~= P.Current() and not InCombatLockdown() then ProfileChoice("profileCopyFrom",selected) end
    end, "secondary", 30)

    local delete = U.Button(details, "Delete…", 13, 284, half, function()
        ProfileChoice("profileDelete",selected)
    end, "destructive", 30)
    local reset = U.Button(details, "Reset active…", 21+half, 284, right-34-half, function()
        ExistingAction("profiles:reset-current-profile")
    end, "secondary", 30)

    -- search and links land on the control that does the job
    for id, control in pairs({ profileCurrent = use, ["profiles:new-profile"] = new, ["profiles:duplicate-current"] = duplicate,
        profileCopyFrom = copy, ["profiles:rename"] = rename, profileDelete = delete, ["profiles:reset-current-profile"] = reset }) do
        w.focus[id] = control
    end
    local function Inspect(item)
        selected = item and item.id
        local writable=not S.reviewPrivacy and selected ~= nil and P.Available()
        if not selected then
            name:SetText("Choose a profile")
            status:SetText("")
            users:SetText("")
        else
            local assigned = P.UsedBy(selected)
            name:SetText(Display(selected))
            status:SetText((selected == P.Current() and "Active on this character" or "Saved profile")..
                (selected == P.NewCharacterProfile() and " · Default for new characters" or ""))
            local lines = {("Assigned characters · %d"):format(#assigned)}
            for i = 1, math.min(3, #assigned) do lines[#lines+1] = Display(assigned[i], "character") end
            if #assigned > 3 then lines[#lines+1] = ("and %d more"):format(#assigned-3) end
            if #assigned == 0 then lines[#lines+1] = "No characters assigned" end
            users:SetText(table.concat(lines, "\n"))
        end
        use:SetEnabled(writable and selected ~= P.Current() and not InCombatLockdown())
        rename:SetEnabled(writable)
        copy:SetEnabled(writable and selected ~= P.Current() and not InCombatLockdown())
        delete:SetEnabled(writable and selected~=P.Current() and selected~=P.NewCharacterProfile() and #P.UsedBy(selected)==0)
        reset:SetEnabled(writable and selected==P.Current() and not InCombatLockdown())
    end
    local tableView = C.Table(w.ctx, listPanel, {
        { key="name", label="Profile", fraction=2, min=120 },
        { key="status", label="Assignment", fraction=1, min=87 },
        { key="default", label="New characters", shortLabel="Default", fraction=1, min=100 },
        { key="count", label="Characters", shortLabel="Chars", fraction=1, min=80, numeric=true },
    }, 4, Inspect)
    U.Place(tableView, listPanel, 12, 37, left-24)
    tableView:SetDense(true)

    local backupY = 505
    U.Section(w, "Recovery snapshots", 0, backupY, width)
    local snaps = U.Panel(w, 0, backupY+34, width, 202)
    local snapshotWidth = math.floor(width*.61)
    local snapshotID, reviewFixture
    local restore = U.Button(snaps, "Review restore…", snapshotWidth+13, 160, width-snapshotWidth-28, function()
        if not reviewFixture and not InCombatLockdown() then ManagementAction("restore",snapshotID) end
    end, "primary", 34)
    local snapshotName = U.Text(snaps,"","heading",snapshotWidth+13,12,width-snapshotWidth-28)
    local snapshotDetail = U.Text(snaps,"","body",snapshotWidth+13,42,width-snapshotWidth-28)

    local function InspectSnapshot(item)
        snapshotID=item and item.id
        snapshotName:SetText(item and item.name or "Restore a saved snapshot")
        snapshotDetail:SetText(item and ("Captured before "..item.kind:lower().."\n"..item.at..
            "\n\nReview changes before creating a recovered profile.") or "Select a snapshot to review a restore. The review keeps your current and original profiles.")
        restore:SetEnabled(not S.reviewPrivacy and not reviewFixture and snapshotID ~= nil and P.Available() and not InCombatLockdown())
    end
    local backupTable = C.Table(w.ctx,snaps,{
        { key="name",label="Profile",fraction=2,min=120 },
        { key="kind",label="Captured before",fraction=1,min=126 },
        { key="at",label="Captured",fraction=1,min=136 },
    },3,InspectSnapshot,{sortKey="at",ascending=false})
    U.Place(backupTable,snaps,12,9,snapshotWidth-18)
    backupTable:SetDense(true)
    local empty = CreateFrame("Frame",nil,snaps)
    U.Place(empty,snaps,0,0,width,202)
    U.Icon(empty,"reviewChanges",22,31,77)
    local emptyTitle = U.Text(empty,"","heading",118,35,width-142)
    local emptyText=U.Text(empty,"","body",118,71,width-150)
    local fixtureTitle = U.Text(w,"Synthetic review snapshots · sample data","muted",width-290,backupY+3,290)
    fixtureTitle:SetJustifyH("RIGHT"); fixtureTitle:Hide()
    local backups = U.Button(w,"Open local backups ›",width-190,755,190,function() OpenCapability("backup") end,"secondary",32)

    local unavailable = U.Panel(w,0,panelY,width,130)
    local why=U.Text(unavailable,"","body",12,14,width-24)
    local recover=U.Button(unavailable,"Open profile recovery guide",12,78,244,function()
        if not S.reviewPrivacy and R:OpenProfileRecovery() then S.Close() end
    end,"primary",34)

    local function RecoveryRows()
        local records, reason=R.ProfileRecovery.List()
        local rows={}
        for _, record in ipairs(records) do
            rows[#rows+1]={id=record.id,name=Display(record.name),
                kind=tostring(record.kind):gsub("-"," "):gsub("^%l",string.upper),
                at=type(date)=="function" and date("%Y-%m-%d %H:%M",record.at) or tostring(record.at)}
        end
        if reviewFixture and S.reviewPrivacy then
            rows={
                {id="sample-a",name="Example profile A",kind="Copy settings",at="2026-12-19 14:30"},
                {id="sample-b",name="Example profile B",kind="Reset",at="2026-12-18 10:15"},
                {id="sample-c",name="Example profile C",kind="Delete",at="2026-12-17 09:45"},
            }
        end
        local hasSnapshot = #rows>0
        backupTable:SetCapacity(math.max(1,math.min(#rows,3)))
        local selectedSnapshot
        for _, item in ipairs(rows) do if item.id == snapshotID then selectedSnapshot = snapshotID; break end end
        backupTable:SetItems(rows)
        backupTable:SetSelection(selectedSnapshot or (rows[1] and rows[1].id))
        backupTable:SetShown(hasSnapshot)
        empty:SetShown(not hasSnapshot)
        restore:SetShown(hasSnapshot)
        snapshotName:SetShown(hasSnapshot); snapshotDetail:SetShown(hasSnapshot)
        fixtureTitle:SetShown(not not (reviewFixture and S.reviewPrivacy))
        emptyTitle:SetText(reason and "Recovery snapshots are unavailable" or "No recovery snapshots yet")
        emptyText:SetText(reason and "Check local backups and profile recovery availability." or
            "Automatic snapshots protect your settings before supported profile changes. When a snapshot exists, select it here and review restoration as a new profile.")
    end

    local function Refresh()
        reviewFixture=nil
        local available, reason=P.Available()
        local current=P.Current()
        local writable=available and not S.reviewPrivacy and not InCombatLockdown()
        activeName:SetText(current and Display(current) or "Profile unavailable")
        activeDetails:SetText(current and (("%d assigned characters"):format(#P.UsedBy(current))..(current==P.NewCharacterProfile() and " · Default for new characters" or "")) or "")
        new:SetEnabled(writable); duplicate:SetEnabled(writable)
        listPanel:SetShown(available); details:SetShown(available); unavailable:SetShown(not available)
        local recovering=not available and P.NeedsRecovery and P.NeedsRecovery()
        if not available then why:SetText(recovering and "Reconnect this character to your saved settings using the recovery guide." or P.Explain(reason)) end
        recover:SetShown(not not recovering)
        recover:SetEnabled(not S.reviewPrivacy and not InCombatLockdown())
        local rows,keep,wanted={},false,selected
        if available then
            for _, profile in ipairs(P.List()) do
                rows[#rows+1]={id=profile,name=Display(profile),status=profile==current and "Active" or "Saved",default=profile==P.NewCharacterProfile() and "Default" or "—",count=#P.UsedBy(profile)}
                if selected==profile then keep=true end
            end
        end
        tableView:SetCapacity(math.max(3,math.min(#rows,4)))
        tableView:SetItems(rows)
        tableView:SetSelection(keep and wanted or current)
        RecoveryRows()
        backups:SetEnabled(not S.reviewPrivacy and K.Capability("sharing","sharing","backup")~=nil)
    end
    U.OnRefresh(w,Refresh)
    w:HookScript("OnHide",function()
        if reviewFixture then reviewFixture=nil; RecoveryRows() end
    end)
    w.review=w.review or {}
    w.review.selected=function()
        for _, candidate in ipairs(P.List()) do
            if candidate~=P.Current() then tableView:SetSelection(candidate); return end
        end
        tableView:SetSelection(P.Current())
    end
    w.review.snapshots=function()
        local records=R.ProfileRecovery.List()
        if records[1] then backupTable:SetSelection(records[1].id) end
    end
    w.review.sampleSnapshots=function()
        if not S.reviewPrivacy then return false end
        reviewFixture=true; snapshotID=nil; RecoveryRows()
    end
    Refresh()
    w:SetHeight(796)
end)

S.Register("sharing", function(w)
    local width = w.width
    U.Text(w, "Configuration sharing", "title", 0, 0, width)
    U.Text(w, "Share and receive supported addon configurations using the existing review workflows.", "body", 0, 39, width)
    U.Button(w, "Profiles ›", width-116, 0, 116, function() U.Go("profiles") end, "secondary", 34)
    local switch = U.Field(w, "setupSharing", 0, 78, width)
    local accepts = U.Field(w, "acceptSetups", 0, 120, width)
    local cardW = math.floor((width-14)/2)
    local function Card(x, y, title, description, icon, caption, action)
        local card = U.Panel(w, x, y, cardW, 159)
        U.Icon(card, icon, 14, 14, 48)
        U.Text(card, title, "heading", 76, 14, cardW-90)
        local body=U.Text(card, description, "body", 76, 44, cardW-90)
        local button = U.Button(card, caption, 14, 111, cardW-28, function()
            if not S.reviewPrivacy then action() end
        end, "primary", 33)
        return button, body
    end
    local send = Card(0, 179, "Share configuration", "Choose the addon configuration and recipient in the sharing window.", "profilesSharing", "Choose scope…", function() OpenCapability("configuration") end)
    local received, inboxText = Card(cardW+14, 179, "Review received setups", "Inspect incoming configurations before applying them.", "profiles", "Review received…", function() OpenCapability("received") end)
    w.focus["sharing:configuration-sharing"] = send
    local reminder = Card(0, 352, "Share a reminder", "Select a reminder to offer to another player.", "reminders", "Choose reminder…", function()
        local capability = K.Capability("reminders", "sharing", "reminder")
        if capability then capability.open() end
    end)
    local backup = Card(cardW+14, 352, "Local backups", "Open saved backups, import or export text, and review restores.", "profilesSharing", "Open backups…", function() OpenCapability("backup") end)
    local statusPanel=U.Panel(w,0,526,width,68)
    U.Section(statusPanel,"Latest outgoing transfer",14,12,width-28)
    local status=U.Text(statusPanel,"","body",14,38,width-28)
    local share=R.Share
    local function TransferState()
        local count=R.Setups and R.Setups.Sources and #R.Setups.Sources() or 0
        local offers,active=0,0
        for _,incoming in pairs(share and share.incoming or {}) do
            if incoming.stage=="asking" then offers=offers+1
            elseif incoming.stage=="receiving" or incoming.stage=="unpacking" or incoming.stage=="checking" then active=active+1 end
        end
        inboxText:SetText(offers>0 and ("%d offers awaiting review."):format(offers)
            or active>0 and ("%d incoming transfers in progress."):format(active)
            or ("%d saved configurations available to review."):format(count))
        if share then
            local stage,label,fraction=share.OutgoingStatus(share.outgoing)
            status:SetText(stage=="sending" and ("%s · %d%%"):format(label,fraction*100) or label)
        else status:SetText("Sharing service unavailable") end
    end
    if share then share:OnChange(function()
        if S.IsShown() and S.Selected()=="sharing" and not S.reviewPrivacy then TransferState() end
    end) end
    U.Button(w, "Transport and compatibility ›", 0, 606, 260, function() U.Legacy("sharing") end, "secondary", 34)
    U.OnRefresh(w, function()
        TransferState()
        send:SetEnabled(not S.reviewPrivacy and K.Capability("sharing", "sharing", "configuration") ~= nil)
        received:SetEnabled(not S.reviewPrivacy and K.Capability("sharing", "sharing", "received") ~= nil)
        reminder:SetEnabled(not S.reviewPrivacy and K.Capability("reminders", "sharing", "reminder") ~= nil)
        backup:SetEnabled(not S.reviewPrivacy and K.Capability("sharing", "sharing", "backup") ~= nil)
        if S.reviewPrivacy then
            if switch then switch.control:SetEnabled(false) end
            if accepts then accepts.control:SetEnabled(false) end
        end
    end)
    w:Refresh()
    w:SetHeight(650)
end)
