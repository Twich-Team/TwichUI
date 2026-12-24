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
    profile = "The profile changed. Nothing was saved.", failed = "Something couldn't be saved." }
local function Why(code) return WHY[code] or "That couldn't be done." end

local function SwitchName(key)
    local page = R.SettingsKit.pages[key]
    return page and page.name or (key:gsub("(%l)(%u)", "%1 %2"):gsub("^%l", string.upper):gsub(" (%u)", function(c) return " " .. c:lower() end))
end

local function Deaden(frame)
    if frame.EnableMouse then frame:EnableMouse(false) end
    for _, child in ipairs({ frame:GetChildren() }) do Deaden(child) end
end

-- A small copy of the screen: each element drawn by its own renderer where a draft puts it. Draw(draft) repaints.
local function Miniature(parent, x, y, width, height, ctx)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local k = math.min(width / sw, height / sh)
    local frame = U.Panel(parent, x, y, math.floor(sw * k), math.floor(sh * k), "worked_iron")
    if frame.SetClipsChildren then frame:SetClipsChildren(true) end
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    art:SetPoint("TOPLEFT", 2, -2) art:SetPoint("BOTTOMRIGHT", -2, 2)
    art:SetTexture(R.PATH .. [[media\reminders\preview-landscape.tga]])
    art:SetVertexColor(0.45, 0.45, 0.45)
    local screen = CreateFrame("Frame", nil, frame)
    screen:SetSize(sw, sh)
    screen:SetScale(k)
    screen:SetPoint("CENTER")
    local items = {}
    local function Item(spec)
        local item = items[spec.id]
        if item then return item end
        item = CreateFrame("Frame", nil, screen)
        item.art = CreateFrame("Frame", nil, item)
        item.art:SetPoint("TOPLEFT")
        item.art:SetSize(1, 1)
        if spec.preview then
            local ok, sample = pcall(spec.preview, item.art)
            item.sample = ok and sample or nil
        end
        item.box = item:CreateTexture(nil, "ARTWORK")
        item.box:SetAllPoints()
        items[spec.id] = item
        return item
    end
    local function Draw(draft)
        for _, item in pairs(items) do item:Hide() end
        for _, spec in ipairs(R.Unlock.Elements()) do
            local v = draft.values[spec.id]
            if v and (not spec.enabled or spec.enabled()) then
                local item = Item(spec)
                item:SetSize(v.w, v.h)
                item:ClearAllPoints()
                item:SetPoint("CENTER", screen, "CENTER", v.x, v.y)
                item:Show()
                local drawn = item.sample and pcall(item.sample.Update, item.sample, v)
                if drawn then Deaden(item.art) end
                item.art:SetShown(drawn and true or false)
                local r, g, b = ctx:Color("agedBrass")
                item.box:SetColorTexture(r, g, b, drawn and 0 or 0.8)
            end
        end
        if U.Settle then U.Settle(frame) end
    end
    return { frame = frame, Draw = Draw }
end

local FINISHES = { { "charcoal_panel", "Charcoal", "The original, a cool dark grey." },
    { "charcoal_leather", "Leather", "The darkest, close to black." }, { "worked_iron", "Worked Iron", "Neutral, between the two above." },
    { "warm_charcoal_bronze", "Warm Bronze", "Brown-tinted, the lightest." } }

-- Features, layout and window finish, each optional, then a plain list of what will change before anything does.
local function Assistant(w, parent, width, done)
    local Studio, ctx = R.LayoutStudio, w.ctx
    local STEPS = { "Features", "Layout", "Finish", "Review" }
    local step, pick = 1, {}
    local root = U.Panel(parent, 0, 150, width, 500)
    local tabs, choices, Refresh = {}, {}, nil
    local tabWidth = math.floor((width - 32 - 3 * 8) / 4)
    for i, name in ipairs(STEPS) do
        tabs[i] = U.Button(root, i .. "  " .. name, 16 + (i - 1) * (tabWidth + 8), 12, tabWidth, function() step = i Refresh() end, "nav", 32)
    end
    local LEFT = math.floor(width * 0.4)
    local heading = U.Text(root, "", "heading", 16, 60, LEFT)
    local about = U.Text(root, "", "muted", 16, 88, LEFT)
    local scroll, inner = C.Scroll(ctx, root, "compact")
    scroll:SetPoint("TOPLEFT", 16, -118)
    scroll:SetSize(LEFT - 14, 320)
    inner:SetWidth(LEFT - 14)
    U.Text(root, "Preview", "heading", LEFT + 34, 60, width - LEFT - 50)
    local mini = Miniature(root, LEFT + 34, 92, width - LEFT - 50, 270, ctx)
    local changes = U.Text(root, "", "body", LEFT + 34, 372, width - LEFT - 50)
    changes:SetWordWrap(true)
    local status = U.Text(root, "", "muted", LEFT + 34, 462, width - LEFT - 320)
    local back = U.Button(root, "Back", 16, 452, 130, function() step = math.max(1, step - 1) Refresh() end, "secondary", 32)
    local next
    next = U.Button(root, "Next", width - 216, 452, 200, function()
        if step < #STEPS then step = step + 1 Refresh() return end
        if Combat() then return end
        U.Arm(next, "setup", "Apply setup", "Apply now", function() status:SetText("Press again to apply. You can undo it.") end, function()
            local ok, why = Studio.ApplySetup(pick[1], pick[2], pick[3])
            local message = ok and "Applied. Use Undo to put things back." or Why(why)
            if ok then pick, step = {}, 1 end
            done(message)
        end)
    end, "primary", 32)

    local function Options()
        local out = { { label = "Keep what I have", hint = "Nothing changes in this step." } }
        if step == 1 then
            for _, p in ipairs(Studio.BundledPresets()) do out[#out + 1] = { label = p.name, hint = p.hint, value = p } end
            for _, p in ipairs(Studio.List("preset")) do out[#out + 1] = { label = p.name, hint = "Your own preset.", value = p } end
        elseif step == 2 then
            for _, p in ipairs(Studio.List("layout")) do out[#out + 1] = { label = p.name, hint = "A saved layout.", value = p } end
        elseif step == 3 then
            for _, f in ipairs(FINISHES) do out[#out + 1] = { label = f[2], hint = f[3], value = f[1] } end
        end
        return out
    end
    local HEAD = { { "Features", "Which TwichUI helpers are on." }, { "Layout", "Where your elements sit. Save one first to see it here." },
        { "Window finish", "The background of TwichUI's windows. The differences are subtle." },
        { "Review", "Nothing has changed yet." } }

    local function Lines()
        local lines = {}
        if pick[1] then
            local on, off = Studio.PresetChanges(pick[1])
            for _, key in ipairs(on) do lines[#lines + 1] = "Turns on " .. SwitchName(key) end
            for _, key in ipairs(off) do lines[#lines + 1] = "Turns off " .. SwitchName(key) end
        end
        if pick[2] then
            for _, line in ipairs((Studio.LayoutChanges(pick[2]))) do lines[#lines + 1] = line end
        end
        if pick[3] then
            for _, f in ipairs(FINISHES) do if f[1] == pick[3] then lines[#lines + 1] = "Window finish: " .. f[2] end end
        end
        if #lines == 0 then lines[1] = "No changes chosen." end
        return lines
    end

    function Refresh()
        heading:SetText(HEAD[step][1])
        about:SetText(HEAD[step][2])
        for i, tab in ipairs(tabs) do tab:SetSelected(i == step) end
        local options = step < 4 and Options() or {}
        for i = 1, math.max(#choices, #options) do
            local row = choices[i]
            if not row then
                row = { button = U.Button(inner, "", 0, (i - 1) * 58, LEFT - 14, function()
                    pick[step] = choices[i].value
                    Refresh()
                end, "nav", 34) }
                row.hint = U.Text(inner, "", "muted", 10, (i - 1) * 58 + 36, LEFT - 30)
                row.hint:SetWordWrap(false)
                choices[i] = row
            end
            local o = options[i]
            row.button:SetShown(o ~= nil) row.hint:SetShown(o ~= nil)
            if o then
                row.value = o.value
                row.button:SetLabel(o.label)
                row.hint:SetText(o.hint or "")
                row.button:SetSelected(pick[step] == o.value or pick[step] ~= nil and o.value ~= nil and type(o.value) == "table"
                    and pick[step].name == o.value.name)
            end
        end
        inner:SetHeight(math.max(1, #options * 58))
        scroll:RefreshLayout()
        local lines = Lines()
        local most = step == 4 and 14 or 4
        changes:ClearAllPoints()
        if step == 4 then
            U.Place(changes, root, 16, 118)
            changes:SetWidth(LEFT - 14)
        else
            U.Place(changes, root, LEFT + 34, 372)
            changes:SetWidth(width - LEFT - 50)
        end
        if #lines > most then
            local more = #lines - most + 1
            while #lines > most - 1 do table.remove(lines) end
            lines[most] = "and " .. more .. " more"
        end
        changes:SetText(table.concat(lines, "\n"))
        local draft
        if pick[2] then local _, d = Studio.LayoutChanges(pick[2]) draft = d
        else draft = R.Unlock.NewDraft(UIParent:GetWidth(), UIParent:GetHeight()) end
        mini.Draw(draft)
        back:SetEnabled(step > 1)
        next:SetLabel(step < #STEPS and "Next" or "Apply setup")
        next:SetEnabled(step < #STEPS or pick[1] ~= nil or pick[2] ~= nil or pick[3] ~= nil)
        status:SetText("")
    end
    return root, Refresh
end

S.Register("layoutStudio", function(w)
    local Studio, width, ctx = R.LayoutStudio, w.width, w.ctx
    local mode, chosen, notice = "layout", 0, ""
    local Refresh

    local hero = U.Panel(w, 0, 0, width, 92)
    U.Text(hero, "Arrange on your own screen", "heading", 18, 14, width - 620)
    U.Text(hero, "Drag, size and link elements where they really are. Nothing is saved until Save & Lock.", "muted", 18, 46, width - 560)
    U.Button(hero, "Open Unlock Mode", width - 232, 26, 214, function() if not Combat() then R.Unlock.Open() end end, "primary", 40)

    local tabs = {}
    local function Tab(key, label, x)
        tabs[key] = U.Button(w, label, x, 108, 150, function() mode, chosen, notice = key, 0, "" Refresh() end, "secondary", 32)
    end
    Tab("layout", "Layouts", 0)
    Tab("preset", "Presets", 156)
    Tab("setup", "Setup assistant", 312)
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
    -- the screen in small, with the layout's elements where they would sit
    local PW, PH = math.min(480, DW - 280), 270
    local mini = Miniature(detail, 16, 84, PW, PH, ctx)
    local screen = mini.frame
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

    local assistant, repaint = Assistant(w, w, width, function(message) notice = message mode = "layout" Refresh() end)

    function Refresh()
        if not Studio then return end
        local entries = Entries()
        if chosen > #entries then chosen = 0 end
        tabs.layout:SetSelected(mode == "layout")
        tabs.preset:SetSelected(mode == "preset")
        tabs.setup:SetSelected(mode == "setup")
        local setup = mode == "setup"
        assistant:SetShown(setup) list:SetShown(not setup) detail:SetShown(not setup)
        local back = Studio.UndoLabel()
        undo:SetShown(back ~= nil)
        if back then undo:SetLabel("Undo \"" .. back:sub(1, 24) .. "\"") end
        if setup then repaint() return end
        save:SetLabel(mode == "layout" and "Save current layout" or "Save current features")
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
            mini.Draw(draft)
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
            notice:SetText(ok and "Changed. It applies now." or Why(why))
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
            r.state:SetText(value == "twichui" and "TwichUI" or "Game's own")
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
