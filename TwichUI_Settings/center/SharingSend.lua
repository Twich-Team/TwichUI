-- Sending, as guided steps: what, contents, recipient, review. The transfer step is the Sharing page's own
-- transfer view. Nothing is saved or sent until the review step's Send; choices are kept while going back and forth.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Clean(v, max) return (tostring(v or ""):gsub("[%c]", " "):sub(1, max or 200):gsub("|", "||")) end
local function Plural(n, one) return n == 1 and ("1 " .. one) or (n .. " " .. one .. "s") end
local function When(t) return t and date("%b %d, %H:%M", t) or "" end
local function Art(name) return R.DesignTheme.Root .. "Sharing\\" .. name end

S.SharingSteps = { "What", "Contents", "Recipient", "Review", "Transfer" }
local STEPS = { { key = "what", label = "What" }, { key = "contents", label = "Contents" },
    { key = "who", label = "Recipient" }, { key = "review", label = "Review" }, { key = "transfer", label = "Transfer" } }

local function Words(parent, text, role, x, y, width, lines)
    -- the flow's quiet lines are read, not glanced at: body size in the supporting color
    local fs = U.Text(parent, text, role == "muted" and "note" or role, x, y, width)
    fs:SetMaxLines(lines or 1)
    return fs
end

-- A card that can be chosen: the shared card, a check in its corner and its words on the lower band.
local function Choice(ctx, parent, x, y, width, height, click)
    local card = S.CardFrame(parent, x, y, width, height, click)
    card.title = Words(card, "", "heading", 14, 0, width - 28)
    card.title:ClearAllPoints(); card.title:SetPoint("BOTTOMLEFT", 14, 28); card.title:SetPoint("BOTTOMRIGHT", -14, 28)
    card.title:SetShadowColor(0, 0, 0, 1); card.title:SetShadowOffset(1, -1)
    card.text = Words(card, "", "muted", 14, 0, width - 28)
    card.text:ClearAllPoints(); card.text:SetPoint("BOTTOMLEFT", 14, 10); card.text:SetPoint("BOTTOMRIGHT", -14, 10)
    card.text:SetShadowColor(0, 0, 0, 1); card.text:SetShadowOffset(1, -1)
    local tick = C.StatusIcon(ctx, card, "success", 20)
    tick:SetPoint("TOPRIGHT", -10, -10)
    function card:Choose(on) self:SetSelected(on); tick:SetShown(on == true) end
    card:Choose(false)
    return card
end

local function UnitFor(name)
    if not name or name == "" then return nil end
    local units = { "target" }
    for i = 1, 4 do units[#units + 1] = "party" .. i end
    if IsInRaid() then for i = 1, 40 do units[#units + 1] = "raid" .. i end end
    for _, unit in ipairs(units) do
        if UnitExists(unit) and UnitIsPlayer(unit) and R.Share.SameName(GetUnitName(unit, true), name) then return unit end
    end
end
local function Portrait(texture, unit)
    if unit and SetPortraitTexture then texture:SetTexCoord(0, 1, 0, 1); SetPortraitTexture(texture, unit)
    else texture:SetTexture(R.DesignTheme.Utility("share", "brass", 64)) end
end

-- People the game knows about right now: your target, your group, friends who are online.
local function People()
    local SH, out, seen = R.Share, {}, {}
    local function Add(name, where, unit)
        name = name and SH.FullName(name)
        if not name or seen[name:lower()] or SH.SameName(name, SH.SelfName()) then return end
        seen[name:lower()] = true
        out[#out + 1] = { name = name, where = where, unit = unit }
    end
    if UnitExists("target") and UnitIsPlayer("target") then Add(GetUnitName("target", true), "Your target", "target") end
    if IsInGroup() then
        local prefix, n = IsInRaid() and "raid" or "party", IsInRaid() and 40 or 4
        for i = 1, n do
            if UnitExists(prefix .. i) then Add(GetUnitName(prefix .. i, true), "In your group", prefix .. i) end
        end
    end
    if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, math.min(C_FriendList.GetNumFriends() or 0, 100) do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and info.connected then Add(info.name, "Friend, online") end
        end
    end
    return out
end

-- api = { done() after a send, leave() on Cancel, back to home }
function S.SharingSend(ctx, view, width, api)
    local SH, ST, TC, ES = R.Share, R.Setups, R.TwichConfig, R.Ellesmere
    local scope, features, reminder, recipient, audience, failure
    local one   -- { kind, name }: one saved layout or preset to send, when Layout Studio asked for it by name
    local include, owners = {}, {}
    local search, featureSearch, listAt, featureAt, peopleAt = "", "", 0, 0, 0
    local flow
    local function Repaint() if flow then flow:Paint() end end

    local function Reset(preset)
        scope, features, reminder, recipient, audience, failure = nil, {}, nil, "", "player", nil
        one = preset and (preset.layout and { "layout", preset.layout } or preset.saved and { "preset", preset.saved }
            or preset.databar and { "databar", preset.databar })
        include = { twichui = true, eui = false, editMode = false, addons = false }
        owners, search, featureSearch, listAt, featureAt, peopleAt = {}, "", "", 0, 0, 0
        flow.skipped = {}
        local at = 1
        if preset and preset.feature then
            scope, features[preset.feature], at = "features", true, 3
            -- a page whose settings travel in several groups shares all of them
            local page
            for _, g in ipairs(TC.GroupList()) do if g.id == preset.feature then page = g.page end end
            for _, g in ipairs(TC.GroupList()) do if not one and page and g.page == page and g.usable then features[g.id] = true end end
        elseif preset and preset.reminder then scope, reminder, at = "reminder", preset, 3 end
        if at == 3 then flow.skipped = { true, true } end
        flow:Go(at, true)
    end

    -- the owners in the saved snapshot, or in this session's scan: { owner, title, note, on, locked }
    local function Addons(savedOnly)
        local list = {}
        local mine = ST.Mine()
        if ST.capture and not savedOnly then
            for _, g in ipairs(ST:DetectedByAddon()) do
                list[#list + 1] = { owner = g.owner, title = g.title, on = g.selected > 0 and not g.backupOnly, locked = g.backupOnly,
                    note = g.backupOnly and "Shared as its own profile" or g.selected > 0 and ST.FormatSize(g.bytes) or "" }
            end
        else
            for _, g in ipairs(mine and ST.PackByAddon(mine) or {}) do
                list[#list + 1] = { owner = g.owner, title = g.title, on = owners[g.owner] ~= false,
                    note = (g.state == "missing" or g.state == "disabled") and "Not active here" or Plural(#g.tables, "part") }
            end
        end
        table.sort(list, function(a, b) return tostring(a.title):lower() < tostring(b.title):lower() end)
        return list
    end

    -- what this send would carry, exactly
    local function Pack()
        if scope == "features" then
            TC.only = one and { [one[1]] = one[2] }
            local ok, pack = pcall(ST.Compose, ST, { features = features })
            TC.only = nil
            return ok and pack or nil
        end
        if scope == "saved" then
            local mine = ST.Mine()
            if not mine then return nil end
            local copy = {}
            for k, v in pairs(mine) do copy[k] = v end
            copy.tables = {}
            for name, e in pairs(mine.tables or {}) do
                if owners[e.owner] ~= false then copy.tables[name] = e end
            end
            return (next(copy.tables) or copy.twichui or copy.eui or copy.editMode) and copy or nil
        end
        if scope == "all" then
            return ST:Compose({ twichui = include.twichui, eui = include.eui, editMode = include.editMode, addons = include.addons, owners = owners })
        end
    end

    local function Summary()
        local out = {}
        if scope == "reminder" then
            out[1] = { "Reminder: " .. Clean(reminder.name or "", 60), "Added for them turned off." }
        elseif scope == "features" then
            for _, g in ipairs(TC.GroupList()) do
                if features[g.id] and one then
                    out[#out + 1] = { (one[1] == "layout" and "Layout: " or "Preset: ") .. Clean(one[2], 60),
                        "Added to their saved " .. one[1] .. "s. Nothing changes until they apply it." }
                elseif features[g.id] then out[#out + 1] = { Clean(g.label, 60), "Your current settings for this feature" } end
            end
        else
            local pack = not S.reviewPrivacy and Pack()
            if not pack then return out end
            if pack.twichui then out[#out + 1] = { "TwichUI settings", "Every feature you share, as set now" } end
            if pack.eui then out[#out + 1] = { "EllesmereUI profile", "Added for them as a new profile" } end
            if pack.editMode then out[#out + 1] = { "Edit Mode layout", "They import it themselves" } end
            local titles = {}
            for _, g in ipairs(ST.PackByAddon(pack)) do titles[#titles + 1] = Clean(g.title, 40) end
            if #titles > 0 then
                out[#out + 1] = { Plural(#titles, "addon"), table.concat(titles, ", ", 1, math.min(#titles, 6)) .. (#titles > 6 and "…" or "") }
            end
        end
        return out
    end

    local function Stop(key)
        if S.reviewPrivacy then return nil end
        if not R:Enabled("setupSharing") then return "Turn on Sharing to send." end
        if key == "what" then return not scope and "Choose what to share." end
        if key == "contents" then
            if scope == "features" then return not next(features) and "Choose at least one feature." end
            return not Pack() and "Nothing is selected to send."
        end
        if key == "who" then
            if scope == "reminder" and audience ~= "player" then return nil end
            if recipient == "" then return "Choose who receives it." end
            if SH.SameName(SH.FullName(recipient), SH.SelfName()) then return "That's you. Choose someone else." end
            return nil
        end
        if key == "review" then
            if SH.Blocked() then return "Sharing is blocked here (instance restrictions)." end
            local busy = SH.outgoing and SH.outgoing.stage ~= "done" and SH.outgoing.stage ~= "failed"
            if busy and scope ~= "reminder" then return "One setup send at a time. Wait for the current one." end
            if failure then return Clean(failure, 300) end
        end
    end

    local function Send()
        if S.reviewPrivacy or Stop("review") and not failure then return end
        failure = nil
        if scope == "reminder" then
            local RS = R.ReminderShare
            local target = audience == "group" and RS.GROUP or audience == "guild" and RS.GUILD or recipient
            local function Offer()
                local ok, why = RS.Send(reminder.reminder, target)
                if ok then api.done("activity") else failure = why; Repaint() end
            end
            if audience ~= "player" then
                R.Interact.Confirm("TWICHUI_SHARE_AUDIENCE", "Offer this reminder to every online member of your " .. audience .. "?", Offer, { accept = "Send" })
            else Offer() end
            return
        end
        local pack = Pack()
        if not pack then failure = "Nothing is selected to send."; Repaint() return end
        local ok, why = SH:SendTo(recipient, false, pack)
        if ok then api.done("transfer") else failure = why; Repaint() end
    end

    local bodyH = 800 - 114
    local painters = {}
    flow = S.Workflow(ctx, view, {
        width = width, height = 800, steps = STEPS, final = "review",
        message = Stop,
        note = function(key)
            if key == "review" then return "They are asked before anything downloads." end
        end,
        primary = function(key) return key == "review" and "Send invitation" or "Continue" end,
        finish = Send,
        cancel = function() api.leave() end,
        entered = function(key) if painters[key] then painters[key]() end end,
    })

    -----------------------------------------------------------------------
    -- 1 · What
    -----------------------------------------------------------------------
    local what = flow:Body("what")
    Words(what, "What are you sharing?", "title", 0, 8, width)
    local bigW = math.floor((width - 32) / 3)
    local bigs = {}
    for i, def in ipairs({ { "all", "My entire setup", "TwichUI, addon profiles and layout", Art("ShareSetup-1024") },
        { "features", "Selected features", "One or more parts of TwichUI", Art("ShareFeature-1024") },
        { "saved", "A saved setup", "The one you saved earlier", S.CardArt("profiles") } }) do
        local card = Choice(ctx, what, (i - 1) * (bigW + 16), 58, bigW, 340, function() scope = def[1]; failure = nil; Repaint() end)
        card:SetArtPath(def[4])
        card.title:SetText(def[2]); card.text:SetText(def[3])
        card.scope = def[1]
        bigs[i] = card
    end
    painters.what = function()
        local mine = not S.reviewPrivacy and ST.Mine()
        for _, card in ipairs(bigs) do card:Choose(scope == card.scope) end
        bigs[3]:SetEnabled(mine and true or false)
        bigs[3]:SetAlpha(mine and 1 or .45)
        bigs[3].text:SetText(mine and ("Saved " .. When(mine.created)) or "Nothing saved yet")
    end

    -----------------------------------------------------------------------
    -- 2 · Contents
    -----------------------------------------------------------------------
    local contents = flow:Body("contents")
    local heading = Words(contents, "", "title", 0, 8, width - 320)

    -- features: the feature art itself, chosen or not
    local pick = C.Frame(ctx, "Frame", contents); U.Place(pick, contents, 0, 50, width, bodyH - 50)
    local featureInput = C.Input(ctx, contents, 260, "", function(text, _, user)
        if user then featureSearch = text:lower(); Repaint() end
    end)
    U.Place(featureInput, contents, width - 260, 10)
    -- features in rows under their workspace, so sixty of them can be scanned and none repeats a picture
    local COLS = 3
    local rowW = math.floor((width - 20 - (COLS - 1) * 12) / COLS)
    local scroll, body = C.Scroll(ctx, pick)
    U.Place(scroll, pick, 0, 0, width - 14, bodyH - 50 - 30)
    body:SetWidth(width - 20)
    local rows, headers = {}, {}
    local function Row(i)
        if rows[i] then return rows[i] end
        -- one tile per feature: the whole of it is the choice, and a chosen one reads at a glance
        local row
        row = U.QuietCard(body, 0, 0, rowW, 32, function()
            if row.id then features[row.id] = (not features[row.id]) or nil; Repaint() end
        end)
        row.icon = U.Icon(row, "workspaceSystem", 8, 4, 24)
        local label = U.Text(row, "", "supporting", 0, 0, rowW - 68)
        label:ClearAllPoints(); label:SetPoint("LEFT", 40, 0); label:SetPoint("RIGHT", -28, 0)
        label:SetJustifyH("LEFT"); label:SetMaxLines(2)
        -- an empty box shows that a tile can be ticked; the tick fills it
        local box = C.Art(ctx, row, "Controls/checkbox", "ARTWORK"); box:SetSize(18, 18); box:SetPoint("RIGHT", -7, 0)
        local tick = row:CreateTexture(nil, "OVERLAY", nil, 2)
        tick:SetTexture(R.PATH .. [[media\guides\status-done-small.tga]]); tick:SetPoint("RIGHT", -8, 0); tick:SetSize(16, 16)
        row.check = {
            SetLabel = function(_, text) label:SetText(text); label:SetTextColor(ctx:Color("titleText")) end,
            SetValue = function(_, on) tick:SetShown(on); row:SetSelected(on) end,
        }
        rows[i] = row
        return row
    end
    local function Header(i)
        if not headers[i] then headers[i] = U.Section(body, "", 0, 0, width - 20) end
        return headers[i]
    end
    local more = Words(pick, "", "muted", 0, bodyH - 50 - 24, width)

    -- the whole setup: what kinds of thing go, on the left
    local kinds = U.Panel(contents, 0, 50, 420, 340)
    local KIND = { { "twichui", "TwichUI settings" }, { "eui", "EllesmereUI profile" }, { "editMode", "Edit Mode layout" }, { "addons", "Other addons" } }
    local checks = {}
    for i, def in ipairs(KIND) do
        local key, y = def[1], 16 + (i - 1) * 76
        local check = C.Check(ctx, kinds, def[2], false, function(value) include[key] = value == true; Repaint() end, false, { plain = true })
        U.Place(check, kinds, 14, y, 390)
        check.note = Words(kinds, "", "muted", 46, y + 32, 360, 2)
        checks[key] = check
    end
    local function Profiles()
        local out = { { value = "", label = "No EllesmereUI profile" } }
        for _, name in ipairs(not S.reviewPrivacy and ES.ProfileNames() or {}) do out[#out + 1] = { value = name, label = Clean(name, 40) } end
        return out
    end
    local euiPick = C.Dropdown(ctx, kinds, 180, Profiles, "", function(value)
        ES.Choose(value ~= "" and value or nil)
        include.eui = value ~= ""
        Repaint()
    end, { maxRows = 8 })
    U.Place(euiPick, kinds, 226, 92)
    local savedNote = Words(kinds, "", "body", 14, 16, 392, 8)

    -- and which addons, on the right
    local list = U.Panel(contents, 432, 50, width - 432, bodyH - 50)
    local listTitle = Words(list, "Addon settings", "heading", 14, 12, width - 720)
    local input = C.Input(ctx, list, 230, "", function(text, _, user)
        if user then search, listAt = text:lower(), 0; Repaint() end
    end)
    U.Place(input, list, width - 432 - 244, 10)
    local searchLabel = U.Text(list, "Search", "supporting", width - 432 - 300, 18, 52)
    local age = Words(list, "", "muted", 14, 44, width - 660)
    -- one direct click: the label says it reloads, and nothing is sent or changed by scanning
    local scan = U.Button(list, "Scan and reload", width - 432 - 214, 40, 200, function()
        if S.reviewPrivacy or InCombatLockdown() then return end
        ST:FindSettings()
    end, "secondary", 28)
    local ROWS, rows = 14, {}
    for i = 1, ROWS do
        local row
        row = C.Check(ctx, list, "", false, function(value)
            if S.reviewPrivacy or not row.owner then return end
            if ST.capture and scope == "all" then ST:SetAddonSelected(row.owner, value == true)
            else owners[row.owner] = (value ~= true) and false or nil end
            if value and scope == "all" then include.addons = true end
            Repaint()
        end, false, { plain = true })
        U.Place(row, list, 14, 76 + (i - 1) * 38, width - 620)
        row.note = Words(list, "", "muted", width - 432 - 214, 84 + (i - 1) * 38, 200)
        row.note:SetJustifyH("RIGHT")
        rows[i] = row
    end
    local none = Words(list, "", "muted", 14, 84, width - 460, 3)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) listAt = math.max(0, listAt - delta * 3); Repaint() end)

    painters.contents = function()
        local whole, saved = scope == "all", scope == "saved"
        heading:SetText(scope == "features" and "Choose features" or saved and "What the saved setup holds" or "Customize your package")
        pick:SetShown(scope == "features"); featureInput:SetShown(scope == "features")
        kinds:SetShown(whole or saved); list:SetShown(whole or saved)
        if scope == "features" then
            local found = {}
            for _, g in ipairs(TC.GroupList()) do
                if g.usable and (featureSearch == "" or g.label:lower():find(featureSearch, 1, true)) then found[#found + 1] = g end
            end
            local y, used, heads = 0, 0, 0
            for _, category in ipairs(K.GROUPS) do
                local column = 0
                for _, g in ipairs(found) do
                    local page = K.pages[g.page]
                    if (page and page.group or "system") == category.key then
                        if column == 0 then
                            heads = heads + 1
                            local head = Header(heads)
                            head:SetText(category.label); U.Place(head, body, 0, y + 4, width - 20); head:Show()
                            y = y + 30
                        end
                        used = used + 1
                        local row = Row(used)
                        row.id = g.id
                        local root = page and K.Root(page.key)
                        R.Icons.Apply(row.icon, page and page.def.icon or root and root.def.icon or "workspaceSystem", 22)
                        row.check:SetLabel(Clean(g.label, 48)); row.check:SetValue(features[g.id] == true)
                        U.Place(row, body, (column % COLS) * (rowW + 12), y + math.floor(column / COLS) * 36)
                        row:Show()
                        column = column + 1
                    end
                end
                if column > 0 then y = y + math.ceil(column / COLS) * 36 + 8 end
            end
            for i = used + 1, #rows do rows[i].id = nil; rows[i]:Hide() end
            for i = heads + 1, #headers do headers[i]:Hide() end
            body:SetHeight(math.max(1, y)); scroll:RequestLayout()
            local n = 0
            for _ in pairs(features) do n = n + 1 end
            more:SetText(Plural(n, "feature") .. " chosen" .. (#found == 0 and " · nothing matches your search" or ""))
            return
        end
        local mine = not S.reviewPrivacy and ST.Mine()
        local entries = not S.reviewPrivacy and Addons(saved) or {}
        for _, check in pairs(checks) do check:SetShown(whole); check.note:SetShown(whole) end
        savedNote:SetShown(saved)
        if saved and mine then
            savedNote:SetText(("Saved %s\n\n%s\n%s\n%s\n\nThis is sent as it was saved. Untick addons on the right to leave them out."):format(When(mine.created),
                mine.twichui and "TwichUI settings included" or "No TwichUI settings",
                mine.eui and "EllesmereUI profile included" or "No EllesmereUI profile",
                mine.editMode and "Edit Mode layout included" or "No Edit Mode layout"))
        end
        local euiName = not S.reviewPrivacy and ES.ChosenProfile and ES.ChosenProfile()
        checks.twichui.note:SetText("Your shared features, as set right now.")
        checks.eui.note:SetText(euiName and ("Profile \"" .. Clean(euiName, 40) .. "\"") or "No profile is chosen to share.")
        checks.editMode.note:SetText("The game layout you are using.")
        local on = 0
        for _, e in ipairs(entries) do if e.on then on = on + 1 end end
        euiPick:SetShown(whole and not S.reviewPrivacy and ES.Api() ~= nil)
        if euiPick:IsShown() then euiPick:SetValue(euiName or "") end
        checks.addons.note:SetText(Plural(on, "addon") .. " ticked on the right.")
        checks.eui:SetEnabled(euiName and true or false)
        if not euiName then include.eui = false end
        for key, check in pairs(checks) do check:SetValue(include[key] == true) end
        local shown = {}
        for _, e in ipairs(entries) do
            if search == "" or tostring(e.title):lower():find(search, 1, true) then shown[#shown + 1] = e end
        end
        listAt = math.min(listAt, math.max(0, #shown - ROWS))
        for i, row in ipairs(rows) do
            local e = shown[listAt + i]
            row:SetShown(e ~= nil); row.note:SetShown(e ~= nil)
            if e then
                row.owner = e.owner
                row:SetLabel(Clean(e.title, 48)); row.note:SetText(e.note)
                row:SetValue(e.on and (saved or include.addons) and true or false)
                row:SetEnabled(not e.locked and (saved or include.addons or ST.capture ~= nil))
            end
        end
        -- the panel ends with its rows, not at the foot of the page
        list:SetHeight(math.max(340, math.min(bodyH - 50, 92 + math.min(ROWS, #shown) * 38)))
        none:SetShown(#shown == 0)
        -- nothing to search until something has been found
        input:SetShown(#entries > 0); searchLabel:SetShown(#entries > 0)
        none:SetText(#entries == 0 and (saved and "This saved setup has no other addon settings."
            or ST.capture and "The scan found no other addon with settings to share."
            or "Scan once to find which addons have settings you can share.") or "No addon matches your search.")
        local fighting = InCombatLockdown()
        scan:SetEnabled(not fighting and not S.reviewPrivacy)
        scan:SetShown(whole)
        scan:SetLabel(ST.capture and "Scan again and reload" or "Scan and reload")
        age:SetText(saved and "" or fighting and "Scanning reloads, so it waits until you're out of combat."
            or ST.capture and ("Current: read this session · " .. Plural(#entries, "addon") .. " found")
            or mine and next(mine.tables or {}) and ("From your save of " .. When(mine.created) .. " · scan for current settings")
            or "Not scanned yet. Scanning reloads once and brings you back.")
    end

    -----------------------------------------------------------------------
    -- 3 · Recipient
    -----------------------------------------------------------------------
    local who = flow:Body("who")
    Words(who, "Who receives it?", "title", 0, 8, width - 460)
    local audienceRow = C.Segmented(ctx, who, 420, { { value = "player", label = "One player" }, { value = "group", label = "My group" }, { value = "guild", label = "My guild" } }, "player",
        function(value) audience = value; failure = nil; Repaint() end)
    U.Place(audienceRow, who, width - 420, 10)
    local peopleBox = C.Frame(ctx, "Frame", who); U.Place(peopleBox, who, 0, 58, width, 4 * 78)
    local cardW = math.floor((width - 12) / 2)
    local people = {}
    for i = 1, 8 do
        local card
        card = S.CardFrame(peopleBox, ((i - 1) % 2) * (cardW + 12), math.floor((i - 1) / 2) * 78, cardW, 68, function()
            recipient, failure = card.name, nil; Repaint()
        end)
        card.face = card:CreateTexture(nil, "ARTWORK"); card.face:SetSize(46, 46); card.face:SetPoint("LEFT", 12, 0)
        card.label = Words(card, "", "heading", 70, 12, cardW - 110)
        card.where = Words(card, "", "muted", 70, 40, cardW - 110)
        card.tick = C.StatusIcon(ctx, card, "success", 18); card.tick:SetPoint("RIGHT", -12, 0)
        people[i] = card
    end
    local nobody = Words(peopleBox, "No one is targeted, grouped with you or on your friends list and online. Type a name below.", "muted", 0, 4, width, 3)
    peopleBox:EnableMouseWheel(true)
    peopleBox:SetScript("OnMouseWheel", function(_, delta) peopleAt = math.max(0, peopleAt - delta * 2); Repaint() end)
    local manual = U.Panel(who, 0, 58, width, 116)
    Words(manual, "Someone else", "heading", 14, 12, 332)
    -- the name field follows the people, so the two ways of choosing sit together
    local nameInput = C.Input(ctx, manual, 332, "", function(text, _, user)
        if user then recipient, failure = text, nil; Repaint() end
    end)
    U.Place(nameInput, manual, 14, 48)
    local hint = Words(manual, "", "muted", 362, 46, width - 378, 2)
    local chosenLine = Words(manual, "", "body", 14, 90, width - 28)

    painters.who = function()
        local single = scope ~= "reminder" or audience == "player"
        audienceRow:SetShown(scope == "reminder"); audienceRow:SetValue(audience)
        peopleBox:SetShown(single); manual:SetShown(single)
        local found = S.reviewPrivacy and { { name = "Sample friend", where = "Sample data" } } or People()
        peopleAt = math.min(peopleAt, math.max(0, math.ceil((#found - #people) / 2) * 2))
        for i, card in ipairs(people) do
            local p = found[peopleAt + i]
            card:SetShown(p ~= nil)
            if p then
                card.name = p.name
                Portrait(card.face, p.unit)
                card.label:SetText(Clean(SH.Short(p.name), 40)); card.where:SetText(p.where)
                local chosen = recipient ~= "" and SH.SameName(recipient, p.name)
                card:SetSelected(chosen); card.tick:SetShown(chosen)
            end
        end
        nobody:SetShown(#found == 0)
        local shownRows = #found == 0 and 1 or math.min(4, math.ceil(#found / 2))
        U.Place(manual, who, 0, 58 + shownRows * 78 + 8, width, 116)
        if nameInput:GetText() ~= recipient then nameInput:SetText(recipient) end
        hint:SetText(Clean(SH.NameHint()) .. ". It is sent directly to them.")
        chosenLine:SetText(recipient ~= "" and ("Sending to " .. Clean(recipient, 60)) or "")
    end

    -----------------------------------------------------------------------
    -- 4 · Review
    -----------------------------------------------------------------------
    local review = flow:Body("review")
    Words(review, "Review and send", "title", 0, 8, width)
    local to = U.Panel(review, 0, 58, 340, bodyH - 58)
    U.Section(to, "To", 14, 12, 312)
    local face = to:CreateTexture(nil, "ARTWORK"); face:SetSize(72, 72); face:SetPoint("TOPLEFT", 18, -52)
    local toName = Words(to, "", "title", 104, 60, 222)
    local toNote = Words(to, "", "muted", 104, 96, 222, 2)
    local size = Words(to, "", "muted", 18, 150, 308, 6)
    local included = U.Panel(review, 352, 58, width - 352, bodyH - 58)
    local includedHead = U.Section(included, "Included", 14, 12, width - 380)
    local lines = {}
    for i = 1, 7 do
        local y = 46 + (i - 1) * 52
        local icon = included:CreateTexture(nil, "ARTWORK"); icon:SetSize(26, 26); icon:SetPoint("TOPLEFT", 14, -(y + 4)); icon:SetTexture(Art("SharingVerified-64"))
        lines[i] = { icon = icon, title = Words(included, "", "body", 52, y, width - 430), detail = Words(included, "", "muted", 52, y + 22, width - 430) }
    end
    local rest = Words(included, "", "muted", 14, 46 + 7 * 52, width - 380)

    painters.review = function()
        if audience ~= "player" then
            Portrait(face); toName:SetText(audience == "group" and "Your group" or "Your guild"); toNote:SetText("Each online member is asked separately.")
        else
            local unit = not S.reviewPrivacy and UnitFor(recipient) or nil
            Portrait(face, unit)
            toName:SetText(S.reviewPrivacy and "Sample friend" or Clean(SH.Short(recipient), 30))
            toNote:SetText(unit == "target" and "Your target" or unit and "In your group" or "Online status unknown")
        end
        local items = S.reviewPrivacy and { { "TwichUI settings", "Sample data" }, { "2 addons", "Sample data" } } or Summary()
        for i, line in ipairs(lines) do
            local item = items[i]
            line.icon:SetShown(item ~= nil); line.title:SetText(item and item[1] or ""); line.detail:SetText(item and item[2] or "")
        end
        rest:SetText(#items > #lines and ("and " .. (#items - #lines) .. " more") or "")
        includedHead:SetText("Included · " .. Plural(#items, "part"))
        local tall = math.max(300, math.min(bodyH - 58, 86 + math.min(#items, #lines) * 52))
        to:SetHeight(tall); included:SetHeight(tall)
        local pack = not S.reviewPrivacy and scope ~= "reminder" and Pack()
        local bytes = pack and next(pack.tables) and ST.PackBytes(pack)
        local route = not S.reviewPrivacy and audience == "player" and recipient ~= "" and select(2, SH.Route(SH.FullName(recipient)))
        local amount = bytes and ("Addon settings: about " .. ST.FormatSize(bytes) .. " before compression.")
            or "No addon settings, so it is a small transfer."
        local out = {}
        if pack and scope ~= "features" then
            if not pack.twichui then out[#out + 1] = "TwichUI settings" end
            if not pack.eui then out[#out + 1] = "EllesmereUI profile" end
            if not pack.editMode then out[#out + 1] = "Edit Mode layout" end
        end
        local left = #out > 0 and ("\nNot included: " .. table.concat(out, ", ") .. ".") or ""
        size:SetText(S.reviewPrivacy and "Sample data" or (route and Clean(route, 200) or amount) .. left)
    end

    local send = {}
    function send.Start(preset)
        input:SetText(""); featureInput:SetText(""); nameInput:SetText("")
        Reset(preset)
    end
    function send.Resume() Reset(); scope, include.addons = "all", true; flow:Go(2, true) end
    function send.Paint() flow:Paint() end
    -- back to the review step with what was chosen still chosen
    function send.Again()
        failure = nil
        if scope then flow:Go(4, true) else Reset() end
    end
    function send.ReviewStep(key)
        Reset()
        scope = key == "features" and "features" or "all"
        local at = { what = 1, contents = 2, features = 2, who = 3, review = 4 }
        flow:Go(at[key] or 1, true)
    end
    Reset()
    return send
end
