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
    local create
    local function Create()
        local function Run()
            local status, why = RS:Create(name:GetText())
            if status == "created" then notice = ("Saved \"%s\"."):format(Clean(why.name, 60)); name:SetText("")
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
    create = U.Button(list, "Create backup", 332, 0, 160, Create, "primary", 32)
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
        row.title = Line(row, "", "body", 14, 8, width - 420)
        row.detail = Line(row, "", "muted", 14, 30, width - 420)
        U.Button(row, "Delete", width - 108, 10, 96, function()
            local point = row.point
            if S.reviewPrivacy or not point then return end
            U.Confirm(S.Workspace(), ("Delete backup \"%s\"? You won't be able to go back to it."):format(Clean(point.name, 60)),
                function() RS:Delete(point.id); Paint() end, { title = "Delete backup", accept = "Delete" })
        end, "secondary", 32)
        local back
        back = U.Button(row, "Restore…", width - 224, 10, 108, function() if row.point then Restore(row.point, back) end end, "secondary", 32)
        U.Button(row, "Export", width - 340, 10, 108, function()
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
        list:SetShown(mode == "list"); transfer:SetShown(mode ~= "list")
        local safe = S.reviewPrivacy
        if mode == "list" then
            local points = safe and { { name = "Sample backup", created = time(), sourceName = "Sample", tables = {} } } or RS.List()
            scroll = math.min(scroll, math.max(0, #points - ROWS))
            for i, row in ipairs(rows) do
                local point = points[scroll + i]
                row.point = not safe and point or nil
                row:SetShown(point ~= nil)
                if point then
                    row.title:SetText(Clean(point.name, 80))
                    row.detail:SetText(safe and "Sample data" or ("%s · %s · %s · %s"):format(date("%b %d, %H:%M", point.created),
                        Clean(SH.Short(point.sourceName or "?"), 30), RS.Contents(point), ST.FormatSize(RS.Size(point))))
                end
            end
            empty:SetShown(#points == 0)
            undo:SetShown(not safe and RS.CanUndo() and true or false)
            create:SetEnabled(not safe); import:SetEnabled(not safe)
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
        ResetPaste()
        view:Show()
        Paint()
    end
    view:SetScript("OnHide", function() PT.Cancel(); exported = nil; ResetPaste() end)
    return view
end
