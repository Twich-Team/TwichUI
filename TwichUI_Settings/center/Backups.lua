-- Local backups inside Profiles & Recovery: create, restore, undo, delete, export and import. The work is done by
-- setup\Restore.lua and setup\Portable.lua; this is only their page. It replaces the old backups window.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local function Clean(v, max) return (tostring(v or ""):gsub("[%c]", " "):sub(1, max or 200):gsub("|", "||")) end
local function Plural(n, one) return n == 1 and ("1 " .. one) or (n .. " " .. one .. "s") end
local function Combat()
    if InCombatLockdown() then R.Print("that has to wait until you're out of combat.") return true end
end

-- Returns a frame covering the page; Open() shows it, leave() is called by its back button.
function S.BackupsView(ctx, parent, width, leave)
    local RS, ST, PT, SH = R.Restore, R.Setups, R.Portable, R.Share
    local view = C.Frame(ctx, "Frame", parent)
    U.Place(view, parent, 0, 0, width, 660)
    view:Hide()
    local Paint
    local notice, scroll, mode, exported, checked = nil, 0, "list", nil, nil
    local search, pickAt = "", 0

    local function Line(frame, text, role, x, y, w, lines)
        local fs = U.Text(frame, text, role, x, y, w)
        fs:SetMaxLines(lines or 1)
        return fs
    end
    Line(view, "Local backups", "title", 0, 0, width - 140)
    Line(view, "Your own settings and the addons you chose, as they are now. Restoring saves your current settings first.", "muted", 0, 36, width - 140)
    U.Button(view, "‹ Back", width - 120, 4, 120, function()
        if mode ~= "list" then mode = "list"; PT.Cancel(); Paint() else leave() end
    end, "secondary", 32)

    -----------------------------------------------------------------------
    -- The list
    -----------------------------------------------------------------------
    local list = C.Frame(ctx, "Frame", view)
    U.Place(list, view, 0, 70, width, 590)
    local name = C.Input(ctx, list, 320, "", function() end)
    U.Place(name, list, 0, 2)
    U.Hint(name, "Name your new backup")
    U.Button(list, "Create backup…", 332, 0, 160, function()
        if S.reviewPrivacy then return end
        mode, notice, pickAt = "choose", nil, 0
        Paint()
    end, "primary", 32)
    local import = U.Button(list, "Import…", 504, 0, 120, function() mode = "import"; notice = nil; Paint() end, "secondary", 32)
    local undo
    undo = U.Button(list, "Undo last change", width - 200, 0, 200, function()
        if S.reviewPrivacy or Combat() then return end
        U.Arm(undo, "undo", "Undo last change", "Undo and reload", function()
            notice = "Click again to put back what you had before the last restore or apply. Your interface reloads."
            Paint()
        end, function()
            local ok, why = RS:UndoLast()
            if not ok then notice = Clean(why, 200); Paint() end
        end)
    end, "secondary", 32)
    local ROWS, rows = 9, {}
    local function Restore(point, button)
        if S.reviewPrivacy or Combat() then return end
        local text = ("Click again to go back to \"%s\". What you have now is saved first. Your interface reloads."):format(Clean(point.name, 60))
        for table in pairs(point.tables or {}) do
            if R.Ellesmere.IsTable(table) then text = text .. " It replaces all of your EllesmereUI profiles and settings."; break end
        end
        if RS.HasOwn(point) then
            local blocked = RS.OwnBlocked(point)
            text = text .. (blocked and (" TwichUI's settings in it won't be restored: " .. blocked)
                or " TwichUI's own settings are replaced too, including your profiles, what acts for you and whom you accept setups from.")
        end
        U.Arm(button, point.id, "Restore…", "Restore now", function() notice = Clean(text, 600); Paint() end, function()
            if not RS.Get(point.id) then notice = "That backup is no longer there, so nothing was restored." Paint() return end
            local ok, why = RS:Restore(point.id)
            if not ok then notice = Clean(why or "That couldn't be restored. Nothing was restored.", 200); Paint() end
        end)
    end
    for i = 1, ROWS do
        local row = U.Panel(list, 0, 44 + (i - 1) * 56, width, 52)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            local point = self.point
            if not point then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
            GameTooltip:SetText(Clean(point.name, 60))
            if RS.HasOwn(point) then GameTooltip:AddLine("TwichUI's settings", 1, 1, 1) end
            local names = RS.AddonNames(point)
            for _, title in ipairs(names) do GameTooltip:AddLine(Clean(title, 60), 1, 1, 1) end
            if #names == 0 then GameTooltip:AddLine("No other addons' settings", .7, .7, .7) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.title = Line(row, "", "body", 14, 8, width - 444)
        row.detail = Line(row, "", "muted", 14, 30, width - 444)
        U.Button(row, "Delete", width - 108, 10, 96, function()
            local point = row.point
            if S.reviewPrivacy or not point then return end
            U.Confirm(S.Workspace(), ("Delete backup \"%s\"? You won't be able to go back to it."):format(Clean(point.name, 60)),
                function() RS:Delete(point.id); Paint() end, { title = "Delete backup", accept = "Delete" })
        end, "secondary", 32)
        local back
        back = U.Button(row, "Restore…", width - 248, 10, 108, function() if row.point then Restore(row.point, back) end end, "secondary", 32)
        U.Button(row, "Export", width - 364, 10, 108, function()
            local point = row.point
            if S.reviewPrivacy or not point then return end
            mode, exported, notice = "export", nil, "Preparing…"
            Paint()
            PT.Export(point, function(text)
                if mode ~= "export" then return end
                exported, notice = text, ("%s · %s of text. Click the box, press Ctrl+A then Ctrl+C."):format(Clean(point.name, 60), ST.FormatSize(#text))
                Paint()
            end, function(why) notice = Clean(why, 200); Paint() end)
        end, "secondary", 32)
        rows[i] = row
    end
    local empty = Line(list, "No backups yet. Create one before you change things and you can come back to it.", "muted", 14, 60, width - 28, 2)
    local status = Line(list, "", "muted", 0, 556, width, 2)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) scroll = math.max(0, scroll - delta); Paint() end)

    -----------------------------------------------------------------------
    -- Choosing what a new backup holds
    -----------------------------------------------------------------------
    local choose = C.Frame(ctx, "Frame", view)
    U.Place(choose, view, 0, 70, width, 590)
    Line(choose, "What goes in this backup", "heading", 0, 0, width)
    Line(choose, "TwichUI's own settings are always included. Tick the other addons to keep with them (sharing uses the same choice).", "muted", 0, 28, width, 2)
    local finder = C.Input(ctx, choose, 260, "", function(box, _, user)
        if user then search, pickAt = box:GetText():lower(), 0; Paint() end
    end)
    U.Place(finder, choose, 0, 62)
    local function Tick(on)
        if S.reviewPrivacy then return end
        for _, g in ipairs(ST:DetectedByAddon()) do ST:SetAddonSelected(g.owner, on) end
        Paint()
    end
    local all = U.Button(choose, "Tick all", 272, 60, 110, function() Tick(true) end, "secondary", 32)
    local none = U.Button(choose, "Untick all", 394, 60, 110, function() Tick(false) end, "secondary", 32)
    local scan = U.Button(choose, "Scan and reload", width - 220, 60, 220, function()
        if S.reviewPrivacy or Combat() then return end
        ST:FindSettings(true)
    end, "secondary", 32)
    local PICKS, picks = 11, {}
    local well2 = U.Panel(choose, 0, 100, width, 396)
    for i = 1, PICKS do
        local row
        row = C.Check(ctx, well2, "", false, function(value)
            if S.reviewPrivacy or not row.owner then return end
            ST:SetAddonSelected(row.owner, value == true)
            Paint()
        end, false, { plain = true })
        U.Place(row, well2, 14, 10 + (i - 1) * 34, width - 260)
        row.note = Line(well2, "", "muted", width - 234, 18 + (i - 1) * 34, 220)
        row.note:SetJustifyH("RIGHT")
        picks[i] = row
    end
    local unscanned = Line(well2, "", "muted", 14, 18, width - 28, 3)
    well2:EnableMouseWheel(true)
    well2:SetScript("OnMouseWheel", function(_, delta) pickAt = math.max(0, pickAt - delta * 3); Paint() end)
    local summary = Line(choose, "", "body", 0, 506, width - 240, 3)
    local create
    local function Create()
        local function Run()
            local status, why = RS:Create(name:GetText())
            if status == "created" then
                local names = RS.AddonNames(why)
                notice = ("Saved \"%s\" with TwichUI's settings%s."):format(Clean(why.name, 60),
                    #names > 0 and (" and " .. Clean(table.concat(names, ", "), 200)) or " only")
                name:SetText(""); mode = "list"
            elseif not status then notice = Clean(why, 200) end
            Paint()
        end
        if S.reviewPrivacy or Combat() then return end
        if not RS.NeedsReload() then Run() return end
        U.Arm(create, "create", "Create backup", "Back up and reload", function()
            notice = "Click again. Your interface reloads once to read your addons' settings. Nothing is changed or sent."
            Paint()
        end, Run)
    end
    create = U.Button(choose, "Create backup", width - 220, 506, 220, Create, "primary", 34)

    local function PaintChoose()
        local safe = S.reviewPrivacy
        local groups = safe and { { title = "Sample addon", selected = 1, tables = { {} }, bytes = 2048 } } or ST:DetectedByAddon()
        local shown, ticked = {}, {}
        for _, g in ipairs(groups) do
            if g.selected > 0 then ticked[#ticked + 1] = g.title end
            if search == "" or tostring(g.title):lower():find(search, 1, true) then shown[#shown + 1] = g end
        end
        pickAt = math.min(pickAt, math.max(0, #shown - PICKS))
        for i, row in ipairs(picks) do
            local g = shown[pickAt + i]
            row:SetShown(g ~= nil); row.note:SetShown(g ~= nil)
            if g then
                local huge = 0
                for _, t in ipairs(g.tables) do if t.huge then huge = huge + 1 end end
                row.owner = not safe and g.owner or nil
                row:SetLabel(Clean(g.title, 60))
                row:SetValue(g.selected > 0)
                row:SetEnabled(not safe and huge < #g.tables)
                row.note:SetText(huge == #g.tables and "Too large to copy"
                    or g.selected == 0 and ""
                    or g.selected < #g.tables and ("%d of %d parts · %s"):format(g.selected, #g.tables, ST.FormatSize(g.bytes))
                    or ST.FormatSize(g.bytes))
            end
        end
        local canScan = not safe and R:Enabled("setupSharing")
        unscanned:SetShown(#shown == 0)
        unscanned:SetText(#groups > 0 and "No addon matches your search."
            or canScan and "Your addons haven't been scanned yet. Scan to list them: your interface reloads once and brings you back here."
            or "Turn on setup sharing to scan your addons. Without it a backup holds TwichUI's settings only.")
        all:SetEnabled(not safe and #groups > 0); none:SetEnabled(not safe and #groups > 0)
        scan:SetEnabled(canScan and true or false)
        scan:SetLabel(#groups > 0 and "Scan again and reload" or "Scan and reload")
        summary:SetText(notice or (#ticked == 0 and "This backup will hold TwichUI's settings only."
            or ("This backup will hold TwichUI's settings and %s: %s."):format(Plural(#ticked, "addon"), Clean(table.concat(ticked, ", "), 220))))
        create:SetEnabled(not safe)
    end

    -----------------------------------------------------------------------
    -- Export and import
    -----------------------------------------------------------------------
    local transfer = C.Frame(ctx, "Frame", view)
    U.Place(transfer, view, 0, 70, width, 590)
    local heading = Line(transfer, "", "heading", 0, 0, width)
    local help = Line(transfer, "", "muted", 0, 28, width, 2)
    local well = U.Panel(transfer, 0, 70, width, 300)
    -- export: the string, ready to copy
    local sf = CreateFrame("ScrollFrame", nil, well)
    sf:SetPoint("TOPLEFT", 10, -10); sf:SetPoint("BOTTOMRIGHT", -10, 10)
    local out = CreateFrame("EditBox", nil, sf)
    out:SetMultiLine(true); out:SetAutoFocus(false); out:SetFontObject("ChatFontNormal"); out:SetWidth(width - 20)
    out:SetScript("OnEscapePressed", out.ClearFocus)
    out:SetScript("OnEditFocusGained", out.HighlightText)
    out:SetScript("OnTextChanged", function(e, user)
        if user and exported and e:GetText() ~= exported then e:SetText(exported); e:HighlightText() end
    end)
    sf:SetScrollChild(out)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 40)))
    end)
    -- import: a paste is collected character by character so the box never holds it (a long string locks the client)
    local paste = C.Input(ctx, well, width - 28, "", function() end)
    U.Place(paste, well, 14, 14)
    paste:SetMaxBytes(1)
    local pasted = Line(well, "", "muted", 14, 56, width - 28)
    local preview = Line(well, "", "body", 14, 90, width - 28, 9)
    local chars, n, seen, text = {}, 0, 0, nil
    local function ResetPaste()
        paste:SetScript("OnUpdate", nil)
        chars, n, seen, text, checked = {}, 0, 0, nil, nil
        paste:SetText("")
    end
    paste:HookScript("OnChar", function(_, c)
        if n == 0 then
            text, checked = nil, nil
            paste:SetScript("OnUpdate", function()
                if n ~= seen then seen = n return end
                paste:SetScript("OnUpdate", nil)
                text = table.concat(chars, "", 1, n)
                chars, n, seen = {}, 0, 0
                Paint()
            end)
        end
        n = n + 1
        chars[n] = c
    end)
    local check = U.Button(transfer, "Check backup", width - 420, 384, 200, function()
        if S.reviewPrivacy or not text then return end
        notice, checked = "Checking…", nil
        Paint()
        PT.Check(text, function(result) checked, notice = result, nil; Paint() end,
            function(why) notice = Clean(why, 200) .. " Nothing was changed."; Paint() end)
    end, "secondary", 34)
    local add = U.Button(transfer, "Add to my backups", width - 208, 384, 208, function()
        if S.reviewPrivacy or not checked or checked.blocked then return end
        local point, why = PT.Commit(checked)
        if not point then notice = Clean(why or "That couldn't be imported.", 200)
        else notice, mode = ("Added \"%s\". It isn't applied until you restore it."):format(Clean(point.name, 60)), "list" end
        Paint()
    end, "primary", 34)

    Paint = function()
        list:SetShown(mode == "list"); choose:SetShown(mode == "choose"); transfer:SetShown(mode == "export" or mode == "import")
        local safe = S.reviewPrivacy
        if mode == "choose" then PaintChoose() return end
        if mode == "list" then
            local points = safe and { { name = "Sample backup", created = time(), sourceName = "Sample", tables = {} } } or RS.List()
            scroll = math.min(scroll, math.max(0, #points - ROWS))
            for i, row in ipairs(rows) do
                local point = points[scroll + i]
                row.point = not safe and point or nil
                row:SetShown(point ~= nil)
                if point then
                    row.title:SetText(Clean(point.name, 80))
                    local names = not safe and RS.AddonNames(point) or {}
                    local holds = safe and "" or RS.Contents(point)
                    if #names > 0 then holds = (RS.HasOwn(point) and "TwichUI, " or "") .. table.concat(names, ", ") end
                    row.detail:SetText(safe and "Sample data" or ("%s · %s · %s · %s"):format(date("%b %d, %H:%M", point.created),
                        Clean(SH.Short(point.sourceName or "?"), 30), ST.FormatSize(RS.Size(point)), Clean(holds, 160)))
                end
            end
            empty:SetShown(#points == 0)
            undo:SetShown(not safe and RS.CanUndo() and true or false)
            import:SetEnabled(not safe)
            status:SetText(notice or (#points > ROWS and "Scroll for older backups." or ""))
            return
        end
        local exporting = mode == "export"
        heading:SetText(exporting and "Export backup" or "Import backup")
        help:SetText(notice or exporting and "Keep the text in a file to move it to another computer. Nothing is sent to anyone."
            or "Click the box and press Ctrl+V with a backup string you exported earlier, then check it.")
        sf:SetShown(exporting); paste:SetShown(not exporting); pasted:SetShown(not exporting); preview:SetShown(not exporting)
        check:SetShown(not exporting); add:SetShown(not exporting)
        if exporting then
            if out:GetText() ~= (exported or "") then out:SetText(exported or "") end
            return
        end
        pasted:SetText(text and ("%s of text pasted."):format(ST.FormatSize(#text)) or "Nothing pasted yet.")
        if checked then
            local p = checked.point
            local lines = { Clean(p.name, 80), ("%s with %s settings, about %s"):format(Plural(checked.addons, "addon"), checked.own and "TwichUI's" or "no TwichUI", ST.FormatSize(checked.bytes)) }
            if checked.own then lines[#lines + 1] = "Restoring it replaces your switches, layout, profiles and whom you accept setups from." end
            if #checked.missing > 0 then lines[#lines + 1] = "Not installed or off here: " .. Clean(table.concat(checked.missing, ", "), 160) end
            if checked.skipped > 0 then lines[#lines + 1] = Plural(checked.skipped, "settings table") .. " can't be applied here and would be skipped." end
            lines[#lines + 1] = checked.blocked and Clean(checked.blocked, 200) or "Adding it changes nothing until you restore it."
            preview:SetText(table.concat(lines, "\n"))
        else preview:SetText("") end
        check:SetEnabled(not safe and text ~= nil)
        add:SetEnabled(not safe and checked ~= nil and not checked.blocked)
    end

    function view:Open()
        mode, notice, scroll, exported = "list", nil, 0, nil
        search, pickAt = "", 0; finder:SetText("")
        if R.BackupResume then R.BackupResume, mode = nil, "choose" end
        ResetPaste()
        view:Show()
        Paint()
    end
    view:SetScript("OnHide", function() PT.Cancel(); exported = nil; ResetPaste() end)
    return view
end
