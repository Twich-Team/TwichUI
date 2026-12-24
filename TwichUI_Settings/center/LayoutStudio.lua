-- Settings Center: Layout Studio (saved layouts, feature presets) and Interface ownership. All reading and writing is
-- done by unlock/Studio.lua and unlock/Ownership.lua; these are only their pages.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local function Combat()
    if InCombatLockdown and InCombatLockdown() then R.Print("That has to wait until you're out of combat.") return true end
end
local WHY = { combat = "Wait until you're out of combat.", editing = "Leave Unlock Mode first.", full = "You have 20 already; delete one first.",
    ["not-a-code"] = "That isn't a TwichUI layout or preset code.", damaged = "That code is damaged or incomplete.",
    profile = "The profile changed. Nothing was saved.", failed = "Something couldn't be saved.",
    ["no-ellesmere"] = "EllesmereUI isn't loaded." }
local function Why(code) return WHY[code] or "That couldn't be done." end

local function SwitchName(key)
    local page = R.SettingsKit.pages[key]
    return page and page.name or (key:gsub("(%l)(%u)", "%1 %2"):gsub("^%l", string.upper):gsub(" (%u)", function(c) return " " .. c:lower() end))
end

S.Register("layoutStudio", function(w)
    local Studio, width, ctx = R.LayoutStudio, w.width, w.ctx
    local mode, chosen, notice = "layout", 0, ""
    local Refresh

    local hero = U.Panel(w, 0, 0, width, 92)
    U.Text(hero, "Arrange on your own screen", "heading", 18, 14, width - 620)
    U.Text(hero, "Drag, size and link elements where they really are. Nothing is saved until Save & Lock.", "muted", 18, 46, width - 560)
    U.Button(hero, "Open Unlock Mode", width - 232, 26, 214, function() if not Combat() then R.Unlock.Open() end end, "primary", 40)
    U.Button(hero, "Guided setup", width - 390, 30, 146, function() R.SettingsKit.OpenLayoutSetup() end, "secondary", 32)

    local tabs = {}
    local function Tab(key, label, x)
        tabs[key] = U.Button(w, label, x, 108, 150, function() mode, chosen, notice = key, 0, "" Refresh() end, "secondary", 32)
    end
    Tab("layout", "Layouts", 0)
    Tab("preset", "Presets", 156)
    local undo = U.Button(w, "Undo", width - 300, 108, 300, function()
        local ok, why = Studio.Undo()
        notice = ok and "Put back." or Why(why)
        Refresh()
    end, "secondary", 32)

    local LEFT = 360
    local list = U.Panel(w, 0, 150, LEFT, 500)
    local name = C.Input(ctx, list, LEFT - 24, "", function() end)
    U.Place(name, list, 12, 12)
    local nameHint = U.Hint(name, "Name")
    local save = U.Button(list, "Save current layout", 12, 50, LEFT - 24, function()
        if Combat() then return end
        local entry, why
        if mode == "layout" then
            entry, why = Studio.SaveCurrentLayout(name:GetText())
        else
            -- the switches the shipped presets manage, as they are now
            local switches = {}
            for _, p in ipairs(Studio.BundledPresets()) do
                for key in pairs(p.switches) do switches[key] = R:Enabled(key) and true or false end
            end
            entry, why = Studio.Duplicate("preset", { name = name:GetText() ~= "" and name:GetText() or "My features", switches = switches })
        end
        notice = entry and ("Saved \"" .. entry.name .. "\".") or Why(why)
        name:SetText("")
        chosen = 0
        Refresh()
    end, "primary", 32)
    local scroll, inner = C.Scroll(ctx, list, "compact")
    scroll:SetPoint("TOPLEFT", 12, -94)
    scroll:SetSize(LEFT - 38, 394)
    inner:SetWidth(LEFT - 38)
    local rows = {}

    local detail = U.Panel(w, LEFT + 14, 150, width - LEFT - 14, 500)
    local DW = width - LEFT - 14
    local title = U.Text(detail, "", "heading", 16, 14, DW - 32)
    local hint = U.Text(detail, "", "muted", 16, 44, DW - 32)
    -- a small picture of the screen with the layout's elements where they would sit
    local PW, PH = 384, 216
    local screen = U.Panel(detail, 16, 84, PW, PH, "worked_iron")
    local boxes = {}
    local changes = U.Text(detail, "", "body", PW + 34, 84, DW - PW - 52)
    changes:SetWordWrap(true)
    local status = U.Text(detail, "", "muted", 16, 462, DW - 32)
    local code = C.Input(ctx, detail, DW - 32 - 130, "", function() end)
    code:SetMaxLetters(20000)
    U.Place(code, detail, 16, 414)
    local codeHint = U.Hint(code, "Paste a layout or preset code here")
    U.Button(detail, "Import", DW - 136, 414, 120, function()
        local ok, kind, entry = Studio.Import(code:GetText())
        if ok then mode, chosen, notice = kind, 0, "Imported \"" .. entry.name .. "\"." code:SetText("")
        else notice = Why(kind) end
        Refresh()
    end, "secondary", 32)

    local function Entries()
        local out = {}
        if mode == "preset" then
            for _, p in ipairs(Studio.BundledPresets()) do out[#out + 1] = { entry = p } end
        end
        for i, e in ipairs(Studio.List(mode)) do out[#out + 1] = { entry = e, index = i } end
        return out
    end
    local function Chosen() local e = Entries()[chosen] return e and e.entry, e and e.index end

    local apply, rename, copy, share, delete
    apply = U.Button(detail, "Apply", 16, 362, 130, function()
        local entry = Chosen()
        if not entry or Combat() then return end
        U.Arm(apply, entry, "Apply", "Apply now", function() notice = "Press again to apply. You can undo it." Refresh() end, function()
            local ok, why = (mode == "layout" and Studio.ApplyLayout or Studio.ApplyPreset)(entry)
            notice = ok and "Applied. Use Undo to put things back." or Why(why)
            Refresh()
        end)
    end, "primary", 32)
    rename = U.Button(detail, "Rename", 154, 362, 110, function()
        local _, index = Chosen()
        if index and Studio.Rename(mode, index, name:GetText()) then name:SetText("") notice = "Renamed." else notice = "Type the new name in the box on the left." end
        Refresh()
    end, "secondary", 32)
    copy = U.Button(detail, "Duplicate", 272, 362, 120, function()
        local entry = Chosen()
        if not entry then return end
        local made, why = Studio.Duplicate(mode, entry)
        notice = made and ("Made \"" .. made.name .. "\".") or Why(why)
        Refresh()
    end, "secondary", 32)
    share = U.Button(detail, "Share code", 400, 362, 130, function()
        local entry = Chosen()
        local text = entry and Studio.Export(mode, entry)
        if not text then return end
        code:SetText(text) code:SetFocus() code:HighlightText()
        notice = "Press Ctrl+C to copy the code, then send it to someone."
        Refresh()
    end, "secondary", 32)
    delete = U.Button(detail, "Delete", 538, 362, 110, function()
        local entry, index = Chosen()
        if not index then return end
        U.Arm(delete, entry, "Delete", "Delete now", function() notice = "Press again to delete it." Refresh() end, function()
            Studio.Delete(mode, index) chosen, notice = 0, "Deleted." Refresh()
        end)
    end, "destructive", 32)

    local function DrawScreen(draft)
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        local k = math.min(PW / sw, PH / sh)
        local used = 0
        for _, spec in ipairs(R.Unlock.Elements()) do
            local v = draft.values[spec.id]
            if v and (not spec.enabled or spec.enabled()) then
                used = used + 1
                local box = boxes[used]
                if not box then
                    box = screen:CreateTexture(nil, "ARTWORK")
                    boxes[used] = box
                end
                local r, g, b = ctx:Color(R.Unlock.Owner(spec).locked and "supportText" or "agedBrass")
                box:SetColorTexture(r, g, b, 0.8)
                box:ClearAllPoints()
                box:SetPoint("CENTER", screen, "CENTER", v.x * k, v.y * k)
                box:SetSize(math.max(4, v.w * k), math.max(3, v.h * k))
                box:Show()
            end
        end
        for i = used + 1, #boxes do boxes[i]:Hide() end
    end

    function Refresh()
        if not Studio then return end
        local entries = Entries()
        if chosen > #entries then chosen = 0 end
        tabs.layout:SetSelected(mode == "layout")
        tabs.preset:SetSelected(mode == "preset")
        save:SetLabel(mode == "layout" and "Save current layout" or "Save current features")
        local back = Studio.UndoLabel()
        undo:SetShown(back ~= nil)
        if back then undo:SetLabel("Undo \"" .. back:sub(1, 24) .. "\"") end
        for i = 1, math.max(#rows, #entries) do
            local row = rows[i]
            if not row then
                row = U.Button(inner, "", 0, (i - 1) * 38, LEFT - 38, function() chosen, notice = i, "" Refresh() end, "nav", 34)
                rows[i] = row
            end
            local e = entries[i]
            row:SetShown(e ~= nil)
            if e then
                row:SetLabel(e.entry.name .. (e.entry.bundled and "  ·  TwichUI" or ""))
                row:SetSelected(i == chosen)
            end
        end
        inner:SetHeight(math.max(1, #entries * 38))
        scroll:RefreshLayout()
        local entry, index = Chosen()
        apply:SetEnabled(entry ~= nil)
        copy:SetEnabled(entry ~= nil)
        share:SetEnabled(entry ~= nil)
        rename:SetEnabled(index ~= nil)
        delete:SetEnabled(index ~= nil)
        screen:SetShown(mode == "layout")
        local lines = {}
        if mode == "layout" then
            title:SetText(entry and entry.name or "Your screen now")
            hint:SetText(entry and "Applying changes only what is listed here." or "Pick a layout to see what applying it would change.")
            local draft
            if entry then lines, draft = Studio.LayoutChanges(entry) else draft = R.Unlock.NewDraft(UIParent:GetWidth(), UIParent:GetHeight()) end
            DrawScreen(draft)
            if entry and #lines == 0 then lines[1] = "Matches what you have now." end
        else
            title:SetText(entry and entry.name or "Feature presets")
            hint:SetText(entry and entry.hint or "A preset turns features on or off. It never moves anything or changes their look.")
            if entry then
                local on, off = Studio.PresetChanges(entry)
                for _, key in ipairs(on) do lines[#lines + 1] = "Turns on " .. SwitchName(key) end
                for _, key in ipairs(off) do lines[#lines + 1] = "Turns off " .. SwitchName(key) end
                if #lines == 0 then lines[1] = next(entry.switches) and "Matches what you have now." or "Changes nothing." end
            end
        end
        if #lines > 14 then
            local more = #lines - 13
            while #lines > 13 do table.remove(lines) end
            lines[14] = "and " .. more .. " more"
        end
        changes:ClearAllPoints()
        changes:SetPoint("TOPLEFT", mode == "layout" and PW + 34 or 16, -84)
        changes:SetWidth(mode == "layout" and DW - PW - 52 or DW - 32)
        changes:SetText(table.concat(lines, "\n"))
        status:SetText(notice)
    end
    w.hasWorkspace = true
    w.height = 660
    w:SetHeight(w.height)
    w.refreshers[#w.refreshers + 1] = Refresh
    w:HookScript("OnShow", Refresh)
    Refresh()
end)

S.Register("interfaceOwnership", function(w)
    local O, width, ctx = R.Ownership, w.width, w.ctx
    local rows, Refresh = {}, nil
    local notice
    local y = 0
    local function Heading(text, sub)
        U.Text(w, text, "heading", 0, y, width)
        U.Text(w, sub, "muted", 0, y + 28, width)
        y = y + 58
    end
    local function Row(module)
        local panel = U.Panel(w, 0, y, width, 52)
        U.Text(panel, module.name, "body", 16, 8, 330)
        if module.note then U.Text(panel, module.note, "muted", 16, 29, width - 640) end
        local options = {}
        for _, p in ipairs(module.providers) do options[#options + 1] = { value = p[1], label = p[2] } end
        local drop = C.Dropdown(ctx, panel, 190, options, module.get(), function(value)
            if Combat() then Refresh() return end
            local ok, why = module.set(value)
            notice:SetText(ok and "Changed. It applies now; EllesmereUI may need a /reload to drop its mover." or Why(why))
            Refresh()
        end)
        U.Place(drop, panel, width - 360, 10)
        local state = U.Text(panel, "", "muted", width - 150, 17, 134)
        rows[#rows + 1] = { module = module, drop = drop, state = state }
        y = y + 56
    end
    Heading("Who draws it", "TwichUI's own versions of pieces the game already has.")
    for _, m in ipairs(O.Modules()) do if m.replaces then Row(m) end end
    y = y + 8
    Heading("Who places it", "Position and feature are separate: a TwichUI bar can be placed by EllesmereUI.")
    for _, m in ipairs(O.Modules()) do if m.position then Row(m) end end
    y = y + 8
    local master = U.Panel(w, 0, y, width, 72)
    U.Text(master, "Use the game's own windows", "body", 16, 12, width - 320)
    U.Text(master, "Turns off every TwichUI version above that's on, and remembers which. Your other features stay.", "muted", 16, 38, width - 320)
    local toggle = U.Button(master, "", width - 280, 20, 264, function()
        local ok, why
        if O.Suspended() then ok, why = O.Resume() else ok, why = O.Suspend() end
        notice:SetText(ok and "Done." or Why(why))
        Refresh()
    end, "secondary", 32)
    y = y + 82
    notice = U.Text(w, "", "muted", 0, y, width)
    U.Text(w, O.NotReplaced(), "muted", 0, y + 24, width)
    y = y + 56

    function Refresh()
        for _, r in ipairs(rows) do
            local value = r.module.get()
            r.drop:SetValue(value)
            r.state:SetText(value == "twichui" and "TwichUI" or value == "game" and "Game's own" or "EllesmereUI")
        end
        toggle:SetLabel(O.Suspended() and "Turn TwichUI's back on" or "Use the game's own")
    end
    w.hasWorkspace = true
    w.height = y
    w:SetHeight(y)
    w.refreshers[#w.refreshers + 1] = Refresh
    w:HookScript("OnShow", Refresh)
    Refresh()
end)
