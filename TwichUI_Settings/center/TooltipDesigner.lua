-- Tooltip Designer: what TwichUI adds to item tooltips, edited on the shared Canvas.
-- It saves nothing of its own. The "What's it worth?" lines go through the existing layout controller
-- (R.WorkshopWorthDesigner, the same draft, Save, Cancel and undo as before) and the upgrade hint through
-- its registered settings. The game's lines and other addons' lines are drawn locked and are never written.
-- Previews use made-up items; nothing is read from the game and no action is performed.
--
-- CONTENT REGISTRY (S.TooltipContent.Register). A provider is one TwichUI part of the tooltip:
--   id, order                 sections are drawn in `order`, the order the game receives them
--   items(env)             -> palette entries { id, label, icon, description, category }
--   owns(id)                  is this palette id the provider's?
--   state(env, id)         -> present, note, drawn
--   add(env, id, before), remove(env, id), removable(env, id)
--   rows(env, editing)     -> preview rows (see Paint); keys begin with "<id>:" or are "section:<id>"
--   idOf(key)              -> the palette id a selected row stands for, or nil
--   describe(env, key)     -> title, words for the inspector
--   optional: move(env, id, before), canShift(env, id, dir), shift(env, id, dir),
--             visibility(env, id), setVisibility(env, id, "always"|"shift"),
--             controls(env, stack, width)   its own inspector fields, built once
local R = TwichUI
local K, S, C = R.SettingsKit, R.SettingsCenter, R.DesignComponents
local U, V = S.Components, S.Canvas
local D = R.DesignTheme

local Content = { providers = {} }
S.TooltipContent = Content
function Content.Register(provider)
    table.insert(Content.providers, provider)
    table.sort(Content.providers, function(a, b) return a.order < b.order end)
end

local TOP, BODY, LEFT, RIGHT, GAP = 42, 500, 200, 300, 10
local BOX, ICON, PAD = 360, 44, 10
local INNER = BOX - ICON - PAD * 2
local NEWER = "These settings were saved by a newer TwichUI, so they are left alone."

-- Made-up items. The keys are the Workshop's preview examples, so both sections describe the same item.
local CHEST = { "Binds when equipped", "Chest", "210 Armor", "+8 Strength", "+6 Stamina", "Requires Level 45" }
local SAMPLES = {
    { key = "ordinary", label = "Ordinary item", name = "Sample Woven Cloth", quality = { 1, 1, 1 },
        icon = "INV_Misc_Note_01", lines = { "Trade goods", "Stacks to 20" } },
    { key = "higher", label = "Crafting material", name = "Sample Dream Dust", quality = { 1, 1, 1 },
        icon = "INV_Misc_Note_01", lines = { "Crafting reagent", "Stacks to 20" } },
    { key = "missing", label = "No market data", name = "Sample Breastplate", quality = { .12, 1, 0 },
        icon = "INV_Chest_Cloth_17", lines = CHEST, gear = true },
    { key = "unavailable", label = "Equipment (bound)", name = "Sample Bound Breastplate", quality = { .12, 1, 0 },
        icon = "INV_Chest_Cloth_17", lines = { "Soulbound", "Chest", "210 Armor", "+8 Strength", "+6 Stamina" }, gear = true },
    { key = "disenchant", label = "Disenchantable equipment", name = "Sample Rare Hauberk", quality = { 0, .44, .87 },
        icon = "INV_Chest_Cloth_17", lines = CHEST, gear = true },
}
local SAMPLE = {}
for _, s in ipairs(SAMPLES) do SAMPLE[s.key] = s end

local function Icon(key) return R.Icons and R.Icons.Path and R.Icons.Path(key, 32) or "Interface\\Icons\\INV_Misc_Note_01" end

---------------------------------------------------------------------------
-- Upgrade hint (gear comparison): one section, switched by its own settings
---------------------------------------------------------------------------
local function GearSetting(id)
    local row = K.rowsById[id]
    return row and row:GetSetting() or nil
end
local function GearValue(id)
    local setting = GearSetting(id)
    if setting then return setting:GetValue() end
end
local judged = {
    result = { verdict = "likely", against = { { name = "Sample Worn Vest", quality = 1 } },
        changes = { { family = "ITEM_MOD_STRENGTH_SHORT", delta = 8, weight = 1 }, { family = "ITEM_MOD_STAMINA_SHORT", delta = 6, weight = 1 } },
        unweighted = {}, notCounted = {} },
    who = { basis = { label = "Fury", reason = "auto", tree = true } },
}
local KEY_WORDS = { compare = "your compare-items key (Shift)", alt = "Alt", ctrl = "Ctrl" }

Content.Register({
    id = "gear", order = 10,
    items = function()
        if not GearSetting("gearHints") then return {} end
        return { { "gear", "Upgrade hint", Icon("guide"), "Says whether an item looks like an upgrade, and why.", "Gear comparison" } }
    end,
    owns = function(id) return id == "gear" end,
    idOf = function(key) if key == "section:gear" or key:match("^gear:") then return "gear" end end,
    state = function(env)
        local on = GearValue("gearHints") == true
        local drawn = env.sample().gear == true
        return on, on and not drawn and "On. Only equipment gets a hint." or nil, drawn
    end,
    add = function(env) env.gear(function() GearSetting("gearHints"):SetValue(true) end) end,
    remove = function(env) env.gear(function() GearSetting("gearHints"):SetValue(false) end) end,
    removable = function() return GearValue("gearHints") == true end,
    rows = function(env, editing)
        if not GearSetting("gearHints") then return {} end
        local on, out = GearValue("gearHints") == true, {}
        if editing then out[1] = { key = "section:gear", kind = "caption", a = "TwichUI · Upgrade hint" .. (on and "" or " (off)"), title = "Upgrade hint" } end
        local function Note(text) if editing then out[#out + 1] = { key = "gear:note", kind = "line", a = text, color = { .55, .55, .55 }, title = "Upgrade hint" } end end
        if not on then Note("Turned off. Add it from the list to show it."); return out end
        if not env.sample().gear then Note("No hint: this is not equipment."); return out end
        local lines = R.GearHints and R.GearHints.DetailLines and R.GearHints.DetailLines(judged)
        if not lines then Note("The hint can't be previewed here."); return out end
        local reveal = GearValue("gearReveal")
        local full = reveal == "always" or reveal == "compare" and env.held() == "shift" or reveal == env.held()
        -- The first detail line is the blank spacer; without the reveal key only the verdict shows.
        local first, last = full and (editing and 2 or 1) or 2, full and #lines or 2
        for i = first, last do
            local l = lines[i]
            out[#out + 1] = { key = "gear:" .. i, kind = "line", a = l[1], color = { l[2], l[3], l[4] }, indent = l[6], title = "Upgrade hint line" }
        end
        return out
    end,
    describe = function(_, key)
        local words = "Wording is worked out from your gear, so lines can't be rewritten or reordered. The hint always sits above the other TwichUI section."
        if key == "section:gear" then return "Upgrade hint", words end
        return "Upgrade hint line", words
    end,
    controls = function(env, stack, width)
        local function Shown() local k = env.selected(); return k ~= nil and env.provider(k) ~= nil and env.provider(k).id == "gear" end
        local toggle = U.Button(stack.body, "", 0, 0, width, function()
            env.gear(function() GearSetting("gearHints"):SetValue(GearValue("gearHints") ~= true) end)
        end)
        stack:Add(toggle, 32, Shown)
        env.painter(function() toggle:SetLabel(GearValue("gearHints") == true and "Turn the hint off" or "Turn the hint on") end)
        local row = K.rowsById.gearReveal
        if not row then return end
        local field = stack:Field("Show the reasoning while holding", Shown, function(f)
            return C.Dropdown(env.w.ctx, f, width, row.choices, GearValue("gearReveal"), function(value)
                env.gear(function() GearSetting("gearReveal"):SetValue(value) end)
            end)
        end)
        env.painter(function() field.control:SetValue(GearValue("gearReveal")) end)
    end,
})

---------------------------------------------------------------------------
-- What's it worth? (Workshop): the player's own lines, in order, each Always or Hold Shift
---------------------------------------------------------------------------
local ART = { recommend = "guide", vendor = "vendors", auction = "auctionHouse", disenchant = "mage", outcomes = "mage",
    recent = "auctionHouse", marketvalue = "auctionHouse", historical = "reviewChanges", supply = "magicInventory",
    advisorwhy = "guide", advisorevidence = "troubleshooting", quality = "troubleshooting", status = "reminders",
    source = "navigation", note = "reviewChanges" }
local CATEGORY = { recommend = "Values", vendor = "Values", auction = "Values", disenchant = "Values", outcomes = "Values",
    recent = "Market", marketvalue = "Market", historical = "Market", supply = "Market", quality = "Market" }
local CATEGORY_ORDER = { "Values", "Market", "Details" }

local function Entry(list, id)
    for i, e in ipairs(list) do if e.id == id then return e, i end end
end

Content.Register({
    id = "worth", order = 20,
    items = function(env)
        local L, out = env.layout(), {}
        if not L then return out end
        for _, category in ipairs(CATEGORY_ORDER) do
            for _, t in ipairs(L.TYPES) do
                if (CATEGORY[t.id] or "Details") == category then
                    out[#out + 1] = { t.id, t.label, Icon(ART[t.id] or "guide"), t.what, category }
                end
            end
        end
        for _, sp in ipairs(L.SEPARATORS) do
            out[#out + 1] = { "new:" .. sp.kind, sp.label, Icon("reviewChanges"), sp.what, "Separators" }
        end
        return out
    end,
    owns = function(id) return id ~= "gear" end,
    idOf = function(key) return key:match("^worth:(.+)$") end,
    state = function(env, id)
        local L = env.layout()
        if not L or id:match("^new:") then return false, "Click to add one, or drag it into place.", true end
        local e = Entry(env.draft().lines, id)
        if not e then return false, L.BY_ID[id] and L.BY_ID[id].what, true end
        local drawn = e.when == "always" or env.shift()
        return true, drawn and "In the tooltip. Click to select it." or "Shows only while you hold Shift. Click to select it.", drawn
    end,
    add = function(env, id, before)
        local L = env.layout()
        if not L then return end
        local kind = id:match("^new:(.+)$")
        if kind then
            local list = env.draft().lines
            if before == nil then
                local chosen = env.selected() and env.selected():match("^worth:(.+)$")
                local _, i = Entry(list, chosen)
                if i then before = i + 1 end
            end
            env.edit(function() env.d.AddSeparator(kind, before) end)
            for _, e in ipairs(env.draft().lines) do
                if not Entry(list, e.id) then env.select("worth:" .. e.id) end
            end
        else
            env.edit(function() env.d.AddLine(id, before) end)
            if Entry(env.draft().lines, id) then env.select("worth:" .. id) end
        end
    end,
    removable = function(env, id) return env.writable() and Entry(env.draft().lines, id) ~= nil end,
    remove = function(env, id) env.edit(function() env.d.RemoveLine(id) end) end,
    move = function(env, id, before) env.edit(function() env.d.MoveLine(id, before) end) end,
    canShift = function(env, id, direction)
        return env.writable() and env.layout().Step(env.draft().lines, id, direction, env.shift()) ~= nil
    end,
    shift = function(env, id, direction) env.edit(function() env.d.StepLine(id, direction) end) end,
    visibility = function(env, id)
        local e = env.layout() and Entry(env.draft().lines, id)
        return e and e.when
    end,
    setVisibility = function(env, id, when)
        env.edit(function() env.d.SetWhen(id, when) end)
        env.syncMode()
    end,
    rows = function(env, editing)
        local L, out = env.layout(), {}
        if not L then
            if editing then
                out[1] = { key = "section:worth", kind = "caption", a = "TwichUI · What's it worth? (not loaded)", title = "What's it worth?" }
                out[2] = { key = "worth-invite", node = "section:worth", kind = "line", a = "Needs the Workshop. Select this to open it.",
                    color = { .55, .55, .55 }, title = "What's it worth?" }
            end
            return out
        end
        local layout = env.draft()
        local r, ctx = L.Example(env.example())
        local function Put(line, row)
            local kind, a, b = L.Style(line)
            local colors = L.COLORS
            if kind == "double" then row.kind, row.a, row.b, row.color, row.rcolor = "double", a, b, colors.left, colors.right
            elseif kind == "custom" then row.kind, row.a, row.color = "line", a, b
            elseif kind == "space" then row.kind = "space"
            elseif kind == "rule" then row.kind = "rule"
            else row.kind, row.a, row.color = "line", a, colors[kind] or colors.plain end
            return row
        end
        if not editing then
            -- exactly what the live tooltip would be given
            local lines = layout.enabled and L.Lines(r, ctx, layout, env.shift())
            if lines then
                out[1] = { kind = "space" }
                for _, line in ipairs(lines) do out[#out + 1] = Put(line, {}) end
            end
            return out
        end
        local section = L.Rows(r, ctx, layout, env.shift(), true)
        out[1] = { key = "section:worth", kind = "caption", title = "What's it worth?",
            a = "TwichUI · What's it worth?" .. (not layout.enabled and " (off)" or section.empty and " (nothing for this item)" or "") }
        for _, line in ipairs(section.rows) do
            local row = { key = "worth:" .. line.id, index = line.index, shiftOnly = line.when == "shift",
                alpha = not layout.enabled and .45 or nil, drag = env.writable() and line.id or nil }
            local t = L.BY_ID[line.id]
            row.title = t and t.label or L.SEPARATOR_BY_KIND[line.separator].label
            if line.separator == "space" then row.kind, row.a, row.color = "line", "blank space", { .4, .4, .4 }
            elseif line.separator == "line" then row.kind = "rule"
            elseif not line.line then row.kind, row.a, row.color = "line", "(" .. row.title .. ": nothing to show for this item)", L.COLORS.quiet
            else Put(line.line, row) end
            out[#out + 1] = row
        end
        if #section.rows == 0 then out[#out + 1] = { kind = "line", a = "Drag lines here.", color = L.COLORS.quiet } end
        if section.hint then out[#out + 1] = { kind = "line", a = section.hint, color = L.COLORS.quiet } end
        return out
    end,
    describe = function(env, key)
        local L = env.layout()
        if not L then return "What's it worth?", "Shows values for items in your bags and bank. " .. env.inviteText() end
        local id = key:match("^worth:(.+)$")
        if not id then
            return "What's it worth?", "Shown for items in your bags and bank, after the upgrade hint. Lines can be added, reordered, removed and set to Always or Hold Shift."
        end
        if L.SeparatorOf(id) then
            local sp = L.SEPARATOR_BY_KIND[L.SeparatorOf(id)]
            return sp.label, sp.what
        end
        return L.BY_ID[id].label, L.BY_ID[id].what
    end,
    controls = function(env, stack, width)
        local function Section()
            local k = env.selected()
            return env.layout() ~= nil and (k == nil or k == "tooltip" or k == "section:worth")
        end
        local enable = U.Button(stack.body, "", 0, 0, width, function()
            env.edit(function() env.d.SetEnabled(not env.draft().enabled) end)
        end)
        stack:Add(enable, 32, Section)
        env.painter(function()
            if not env.layout() then return end
            enable:SetLabel(env.draft().enabled and "Turn \"What's it worth?\" off" or "Turn \"What's it worth?\" on")
            enable:SetEnabled(env.writable())
        end)
        -- heading words and colour
        local current
        local function Heading()
            local id = env.selected() and env.selected():match("^worth:(.+)$")
            return env.layout() ~= nil and id ~= nil and env.layout().SeparatorOf(id) == "text"
        end
        local field = stack:Field("Heading text (Enter to apply)", Heading, function(f)
            local box = C.Input(env.w.ctx, f, width, "")
            box:SetMaxLetters(60)
            box:HookScript("OnEditFocusLost", function(self)
                if current and not self.escaped and env.selected() == "worth:" .. current then
                    local id, text = current, self:GetText()
                    env.edit(function() env.d.SetText(id, text) end)
                end
                self.escaped = nil
            end)
            box:SetScript("OnEscapePressed", function(self) self.escaped = true; self:ClearFocus(); env.refresh() end)
            return box
        end)
        -- the shared colour picker: any colour, with the saved and recent swatches every other colour has
        local picker
        local colors = stack:Field("Heading color", Heading, function(f)
            local holder = CreateFrame("Frame", nil, f); holder:SetSize(width, 32)
            return holder
        end, 32)
        env.painter(function()
            local L = env.layout()
            if not L then return end
            if not picker then
                picker = C.ColorPicker(env.w.ctx, colors.control, width, { value = { 1, .82, 0, 1 }, alpha = false,
                    commit = function(r, g, b)
                        local id = current
                        if id then env.edit(function()
                            env.d.SetText(id, nil, ("%02x%02x%02x"):format(math.floor(r * 255 + .5), math.floor(g * 255 + .5),
                                math.floor(b * 255 + .5)))
                        end) end
                    end })
                picker:SetPoint("TOPLEFT")
            end
            if not Heading() then current = nil; return end
            local id = env.selected():match("^worth:(.+)$")
            local e = Entry(env.draft().lines, id)
            if not e then return end
            if current ~= id or not field.control:HasFocus() then field.control:SetText(e.text or "") end
            current = id
            local rgb = L.Hex(e.color)
            if not (env.w.ctx.colorPicker and env.w.ctx.colorPicker:Owns(picker)) then picker:SetValue(rgb[1], rgb[2], rgb[3], 1) end
            picker:SetEnabled(env.writable())
        end)
    end,
})

---------------------------------------------------------------------------
-- The designer
---------------------------------------------------------------------------
function S.TooltipDesigner(parent, width, w)
    local ctx = w.ctx
    local height = TOP + BODY + 24
    parent:SetHeight(height)
    local built, refresh, editing, held, selected = nil, function() end, true, nil, nil
    local example = "ordinary"
    local ui = {}   -- widgets (one table: a Lua function takes at most 60 upvalues)
    local inner = RIGHT - 34
    local rows, painted, painters = {}, {}, {}
    local journal, redone = {}, {}
    local d = R.WorkshopWorthDesigner and R.WorkshopWorthDesigner.New("tooltip-designer", function() end)
    local Launcher = function() return R.WorkshopLauncher end

    local env = { w = w, d = d }
    function env.layout()
        local launcher = Launcher()
        if not d or launcher and launcher.Enabled and not launcher.Enabled() then return nil end
        return R.Workshop and R.Workshop.WorthLayout
    end
    function env.draft() return d.Draft() end
    function env.writable()
        local L = env.layout()
        return L ~= nil and L.CanWrite() == true and not S.reviewPrivacy
    end
    function env.sample() return SAMPLE[example] end
    function env.example() return example end
    function env.shift() return held == "shift" end
    function env.held() return held end
    function env.selected() return selected end
    function env.refresh() refresh() end
    function env.painter(fn) painters[#painters + 1] = fn end
    function env.syncMode() if d and d.Mode() then held = "shift" end; refresh() end
    function env.provider(key)
        for _, p in ipairs(Content.providers) do
            if key == "section:" .. p.id or key:match("^" .. p.id .. ":") then return p end
        end
    end
    local function Owner(id)
        for _, p in ipairs(Content.providers) do if p.owns(id) then return p end end
    end
    function env.inviteText()
        local launcher = Launcher()
        if launcher and (not launcher.Enabled or launcher.Enabled()) then
            return "Load the Workshop to edit these lines; no window or scan opens."
        end
        return "Enable Workshop — Experimental on the Workshop page to edit these lines. Your saved layout is kept while it is off."
    end

    -- One undo order over two stores: the layout draft and the gear settings.
    local history = V.History({
        snapshot = function() return { available = true, hints = GearValue("gearHints"), reveal = GearValue("gearReveal") } end,
        same = function(a, b) return a.hints == b.hints and a.reveal == b.reveal end,
        restore = function(_, previous, current)
            if previous.hints ~= current.hints then GearSetting("gearHints"):SetValue(previous.hints) end
            if previous.reveal ~= current.reveal then GearSetting("gearReveal"):SetValue(previous.reveal) end
        end,
        canWrite = function() return not S.reviewPrivacy and R.Profiles.Available() end,
    })
    local function Record(kind) journal[#journal + 1] = kind; redone = {} end
    function env.gear(change)
        if history.Do("gear", change) then Record("gear") end
        S.Refresh(); refresh()
    end
    local function Words(enabled, lines)
        local out = { tostring(enabled) }
        for _, e in ipairs(lines) do out[#out + 1] = table.concat({ e.id, e.when, e.text or "", e.color or "" }, "\1") end
        return table.concat(out, "\2")
    end
    local function Signature()
        local v = d and d.Draft()
        return v and Words(v.enabled, v.lines) or ""
    end
    function env.edit(change)
        if not env.writable() then return end
        local before = Signature()
        change()
        if Signature() ~= before then Record("layout") end
        refresh()
    end
    local function Travel(from, to, gearStep, layoutStep)
        while #from > 0 do
            local kind = table.remove(from)
            local done
            if kind == "layout" then done = layoutStep() else done = gearStep("gear") end
            if done then to[#to + 1] = kind; break end
        end
        S.Refresh(); refresh()
    end
    local function Undo() Travel(journal, redone, history.Undo, function() return d.Undo() end) end
    local function Redo() Travel(redone, journal, history.Redo, function() return d.Redo() end) end
    local function ForgetLayout()
        for _, list in ipairs({ journal, redone }) do
            for i = #list, 1, -1 do if list[i] == "layout" then table.remove(list, i) end end
        end
    end

    function env.select(key)
        selected = key
        refresh()
        if ui.stack then ui.stack:Top() end
        return true
    end
    local function Target(key)
        if not key then return end
        local p = env.provider(key)
        return p, p and p.idOf(key)
    end
    local function CanShift(direction)
        local p, id = Target(selected)
        return id ~= nil and p.canShift ~= nil and p.canShift(env, id, direction)
    end
    local function Removable()
        local p, id = Target(selected)
        return id ~= nil and p.removable(env, id) == true
    end
    local function Visibility()
        local p, id = Target(selected)
        if id and p.visibility then return p.visibility(env, id) end
    end
    local function SetVisibility(when)
        local p, id = Target(selected)
        if id and p.setVisibility then p.setVisibility(env, id, when) end
    end
    local function ShiftLine(direction)
        local p, id = Target(selected)
        if id and CanShift(direction) then p.shift(env, id, direction) end
    end
    local function Remove(id, p)
        if not p then p, id = Target(selected) end
        if not id or not p.removable(env, id) then return end
        p.remove(env, id)
        if not selected or not selected:match("^section:") then env.select(nil) end
    end
    local function Actions(key)
        local out = {}
        local p, id = Target(key)
        if id then
            local when = p.visibility and p.visibility(env, id)
            if when then
                out[#out + 1] = { label = when == "shift" and "Show always" or "Show only while holding Shift",
                    action = function() p.setVisibility(env, id, when == "shift" and "always" or "shift") end }
            end
            if p.canShift then
                if p.canShift(env, id, -1) then out[#out + 1] = { label = "Move up", action = function() p.shift(env, id, -1) end } end
                if p.canShift(env, id, 1) then out[#out + 1] = { label = "Move down", action = function() p.shift(env, id, 1) end } end
            end
            if p.removable(env, id) then
                out[#out + 1] = { label = id == "gear" and "Turn the hint off" or "Remove", destructive = true, action = function() Remove(id, p) end }
            end
        end
        if selected then out[#out + 1] = { label = "Clear selection", action = function() env.select(nil) end } end
        return out
    end

    -----------------------------------------------------------------------
    -- The preview tooltip
    -----------------------------------------------------------------------
    local art
    local function Collect()
        local sample, out = SAMPLE[example], {}
        if editing then out[1] = { key = "section:game", kind = "caption", a = "From the game · can't be edited", title = "Game tooltip" } end
        out[#out + 1] = { key = "game:name", kind = "name", a = sample.name, color = sample.quality, locked = true, title = "Item name (game)" }
        for i, text in ipairs(sample.lines) do
            out[#out + 1] = { key = "game:" .. i, kind = "line", a = text, color = { 1, 1, 1 }, locked = true, title = "Game line" }
        end
        out[#out + 1] = { key = "game:sell", kind = "double", a = "Sell Price:", b = "3s", color = { 1, 1, 1 }, rcolor = { 1, 1, 1 },
            locked = true, title = "Game line" }
        for _, p in ipairs(Content.providers) do
            for _, row in ipairs(p.rows(env, editing)) do out[#out + 1] = row end
        end
        if editing then
            out[#out + 1] = { key = "section:addon", node = "section:game", kind = "caption", a = "Another addon · position varies", title = "Another addon" }
            out[#out + 1] = { key = "game:addon", kind = "line", a = "Sample line from another addon", color = { .55, .75, .9 }, locked = true,
                title = "Another addon's line" }
        end
        return out
    end
    local function Row(i)
        local f = rows[i]
        if f then return f end
        f = CreateFrame("Frame", nil, art)
        f.wash = f:CreateTexture(nil, "BACKGROUND"); f.wash:SetAllPoints(); f.wash:SetColorTexture(1, 1, 1, .07)
        f.bar = f:CreateTexture(nil, "ARTWORK"); f.bar:SetColorTexture(.8, .65, .36, .9)
        f.bar:SetPoint("TOPLEFT", -6, -2); f.bar:SetPoint("BOTTOMLEFT", -6, 2); f.bar:SetWidth(2)
        f.left = f:CreateFontString(nil, "OVERLAY", "GameTooltipText"); f.left:SetJustifyH("LEFT")
        f.right = f:CreateFontString(nil, "OVERLAY", "GameTooltipText"); f.right:SetJustifyH("RIGHT")
        f.title = f:CreateFontString(nil, "OVERLAY", "GameTooltipHeaderText"); f.title:SetJustifyH("LEFT")
        f.caption = C.Text(ctx, f, "supporting", "", "accentText"); f.caption:SetPoint("BOTTOMLEFT", 0, 2); f.caption:SetWordWrap(false)
        f.rule = f:CreateTexture(nil, "ARTWORK")
        f.rule:SetTexture("Interface\\COMMON\\UI-TooltipDivider-Transparent"); f.rule:SetHeight(8)
        f.rule:SetPoint("LEFT"); f.rule:SetPoint("RIGHT")
        f.lock = f:CreateTexture(nil, "OVERLAY"); f.lock:SetSize(11, 11); f.lock:SetPoint("RIGHT", 4, 0)
        f.lock:SetTexture(D.Utility("lock", "brass", 16)); f.lock:SetAlpha(.6)
        rows[i] = f
        return f
    end
    local function Paint()
        local list, y = Collect(), PAD
        painted = {}
        for i, row in ipairs(list) do
            local f, indent = Row(i), row.indent or 0
            local wide, tall = INNER - indent, 16
            f:ClearAllPoints(); f:SetPoint("TOPLEFT", art, "TOPLEFT", ICON + PAD + indent, -y)
            f:SetWidth(wide)
            f.left:Hide(); f.right:Hide(); f.title:Hide(); f.caption:Hide(); f.rule:Hide()
            local locked = editing and row.locked == true
            f.wash:SetShown(locked); f.lock:SetShown(locked and row.kind ~= "double")
            f.bar:SetShown(editing and held == "shift" and row.shiftOnly == true)
            local function Text(fs, text, color, w2, x, justify)
                fs:ClearAllPoints(); fs:SetPoint(justify, f, justify, x, 0)
                fs:SetWidth(w2); fs:SetText(text); fs:SetTextColor(color[1], color[2], color[3], 1); fs:Show()
                return math.ceil(fs:GetStringHeight() or 12)
            end
            if row.kind == "caption" then
                f.caption:SetText(row.a); f.caption:Show(); tall = 22
            elseif row.kind == "name" then
                tall = math.max(18, Text(f.title, row.a, row.color, wide - 14, 0, "TOPLEFT") + 3)
            elseif row.kind == "double" then
                local rh = Text(f.right, row.b, row.rcolor, wide * .5, 0, "TOPRIGHT")
                local lw = math.max(wide * .5 - 8, wide - (f.right:GetStringWidth() or 0) - 8)
                tall = math.max(16, rh + 3, Text(f.left, row.a, row.color, lw, 0, "TOPLEFT") + 3)
            elseif row.kind == "rule" then
                f.rule:Show(); tall = 14
            elseif row.kind == "space" then
                tall = 12
            else
                tall = math.max(16, Text(f.left, row.a, row.color, wide - (locked and 14 or 0), 0, "TOPLEFT") + 3)
            end
            f:SetHeight(tall); f:SetAlpha(row.alpha or 1); f:Show()
            row.x, row.y, row.w, row.h = ICON + PAD + indent - 3, y, wide + 6, tall
            painted[#painted + 1] = row
            y = y + tall
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        y = y + PAD
        art.body:SetHeight(y)
        art.icon:SetTexture("Interface\\Icons\\" .. SAMPLE[example].icon)
        return BOX, math.max(y, 120)
    end
    local function Nodes()
        local out = { { key = "tooltip", title = "Tooltip background and border", x = ICON, y = 0, w = BOX - ICON,
            h = art.body:GetHeight(), level = 1 } }
        for _, row in ipairs(painted) do
            if row.key then
                out[#out + 1] = { key = row.key, title = row.title or row.a, x = row.x, y = row.y, w = row.w, h = row.h,
                    drag = row.drag, level = 12 }
            end
        end
        return out
    end
    -- Rows that stand for something else (the second caption of the game's lines, the Workshop invitation).
    local function Resolve(key)
        for _, row in ipairs(painted) do if row.key == key then return row.node or key end end
        return key
    end

    -----------------------------------------------------------------------
    -- Drag: add from the list, reorder in place, drop on the list to remove
    -----------------------------------------------------------------------
    local function Destination(id)
        local p = Owner(id)
        if ui.library.frame:IsMouseOver() then
            return p.removable(env, id) and { kind = "remove", text = "Release to remove it." } or nil
        end
        local x, y, inside = ui.stage:Cursor()
        if not x or not inside then return nil end
        if not p.move then
            return not p.state(env, id) and { kind = "add", text = "Release to turn it on. It keeps its own place." } or nil
        end
        if not env.writable() then return nil end
        local lines, caption = {}, nil
        for _, row in ipairs(painted) do
            if row.key == "section:" .. p.id then caption = row end
            if row.index then lines[#lines + 1] = row end
        end
        if not lines[1] then
            return caption and { kind = "place", text = "Release to add.", line = "h", x = 0, y = caption.y + caption.h } or nil
        end
        local at, edge
        for _, row in ipairs(lines) do
            if y < row.y + row.h / 2 then at, edge = row.index, row.y; break end
        end
        if not at then local last = lines[#lines]; at, edge = last.index + 1, last.y + last.h end
        return { kind = "place", before = at, line = "h", x = 0, y = edge, text = "Release to place it here." }
    end
    local function Describe(id)
        for _, item in ipairs(ui.library.items) do if item[1] == id then return item[2], item[3] end end
        return tostring(id)
    end

    -----------------------------------------------------------------------
    -- Building
    -----------------------------------------------------------------------
    local function BuildLibrary()
        local items = {}
        for _, p in ipairs(Content.providers) do
            for _, item in ipairs(p.items(env)) do items[#items + 1] = item end
        end
        if ui.librarySignature == #items then return end
        ui.librarySignature = #items
        if ui.library then ui.library.frame:Hide() end
        local list = {}
        for i, item in ipairs(items) do list[i] = { item[1], item[2], item[3], item[2], item[5] } end
        ui.library = V.Library(w, parent, 0, TOP, LEFT, BODY, list, {
            title = "Content", intro = "Click or drag into the tooltip.", search = true, groups = true,
            click = function(id)
                ui.drag.Cancel()
                local p = Owner(id)
                if not id:match("^new:") and p.state(env, id) then
                    env.select(id == "gear" and "section:gear" or p.id .. ":" .. id)
                else p.add(env, id) end
            end,
            bind = function(button, id) ui.drag.Bind(button, id) end,
        })
        ui.library.items = list
    end

    local function BuildActions()
        -- actions on the layout draft, the previewed item and the modifier held
        local save = V.ToolButton(ctx, parent, "save", function()
            if d and d.Save() then ForgetLayout() end
            S.Refresh(); refresh()
        end, { text = "Save layout", variant = "primary", label = "Save layout", body = "Applies your \"What's it worth?\" lines to the tooltip." })
        U.Place(save, parent, 0, 1)
        local cancel = V.ToolButton(ctx, parent, "cancel", function()
            if d then d.Cancel(); ForgetLayout(); selected = nil end
            refresh()
        end, { text = "Cancel", label = "Discard unsaved changes" })
        U.Place(cancel, parent, save:Fit() + 4, 1)
        local x = save:Fit() + cancel:Fit() + 14
        local options = {}
        for _, s in ipairs(SAMPLES) do options[#options + 1] = { value = s.key, label = s.label } end
        local samples = C.Dropdown(ctx, parent, 190, options, example, function(value)
            ui.drag.Cancel(); example = value
            if d and env.layout() then d.SetExample(value) end
            ui.stage.factor = nil; refresh()
        end, { menuWidth = 230 })
        U.Place(samples, parent, x, 1, 190, 32)
        C.Tooltip(ctx, samples, { title = "Example item", text = "A made-up item. Nothing is read from your game.", width = 220 })
        local function Hold(value)
            ui.drag.Cancel(); held = value
            if d then d.SetMode(value == "shift") end
            refresh()
        end
        local modes = C.Segmented(ctx, parent, 186, { { value = "none", label = "Normal" }, { value = "shift", label = "Hold Shift" } }, "none",
            function(value) Hold(value == "shift" and "shift" or nil) end)
        U.Place(modes, parent, x + 196, 1, 186)
        local other = V.ToolButton(ctx, parent, "other", function()
            local key = GearValue("gearReveal")
            Hold(held ~= key and key or nil)
        end, { text = "Hold Ctrl", label = "Preview your gear reasoning key" })
        U.Place(other, parent, x + 386, 1)

        ui.save, ui.cancel, ui.samples, ui.modes, ui.other = save, cancel, samples, modes, other
    end
    local function BuildStage(x0, middle)
        ui.stage = V.Stage(w, parent, x0, TOP, middle, BODY, {
            measure = function()
                local fw, fh = Paint()
                local scale = GameTooltip and GameTooltip.GetEffectiveScale and GameTooltip:GetEffectiveScale() or UIParent:GetEffectiveScale()
                return fw, fh, scale / ui.stage.frame:GetEffectiveScale()
            end,
            nodes = Nodes,
            select = function(node) env.select(node and Resolve(node.key) or nil) end,
            menu = function(node) return Actions(node and Resolve(node.key) or selected) end,
            zoomed = function() ui.bar:Paint() end,
            idle = function() return "Click a line to edit it, or drag it to reorder." end,
            -- the tooltip is a small object: keep the chrome allowance tight so it is drawn as large as it can be
            margins = { 60, 110 },
        })
        art = CreateFrame("Frame", nil, ui.stage.box); art:SetAllPoints()
        art.body = CreateFrame("Frame", nil, art, "BackdropTemplate")
        art.body:SetPoint("TOPLEFT", ICON, 0); art.body:SetWidth(BOX - ICON)
        art.body:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        art.body:SetBackdropColor(.07, .07, .12, .96); art.body:SetBackdropBorderColor(.62, .62, .62, 1)
        art.body:SetFrameLevel(art:GetFrameLevel())
        art.icon = art:CreateTexture(nil, "ARTWORK"); art.icon:SetSize(36, 36); art.icon:SetPoint("TOPLEFT", 2, -4)

        ui.drag = V.Drag(w, {
            describe = Describe,
            stamp = function() return (env.layout() and Signature() or "") .. tostring(GearValue("gearHints")) .. example .. tostring(held) end,
            same = function(a, b) return a == b end,
            find = Destination,
            show = function(destination, id)
                if ui.library then ui.library.highlight(destination ~= nil and destination.kind == "remove") end
                ui.stage:ShowDestination(destination, id)
            end,
            drop = function(id, destination)
                local p = Owner(id)
                if destination.kind == "remove" then Remove(id, p)
                elseif id:match("^new:") or not p.state(env, id) then p.add(env, id, destination.before)
                elseif p.move and destination.before then p.move(env, id, destination.before); env.select(p.id .. ":" .. id) end
            end,
        })
        ui.stage:SetDrag(ui.drag)

        local function Arrange()
            local full = ui.maximized or not editing
            ui.stage:SetArea(full and 0 or x0, full and width or middle)
            if ui.context then ui.context:SetArea(ui.stage:Chrome(2)) end
            refresh()
        end
        ui.bar = V.Toolbar(w, parent, width, 0, ui.stage, {
            undo = Undo, redo = Redo,
            depth = function() return #journal, #redone end,
            preview = function(on)
                editing = not on
                ui.drag.Cancel()
                ui.stage:SetEditing(editing)
                ui.stage.factor = nil
                Arrange()
            end,
            maximize = function(on)
                ui.maximized = on
                ui.stage.factor = nil
                Arrange()
            end,
        })

    end
    local function BuildContext()
        local cx, cy, cw = ui.stage:Chrome(2)
        ui.context = V.ContextBar(w, parent, cx, cy, cw, 130)
        ui.context:Scope(function()
            if not selected then return "Nothing selected" end
            if selected == "tooltip" then return "Whole tooltip" end
            local p = env.provider(selected)
            if p then return (p.describe(env, selected)) end
            return "Locked line"
        end)
        local function Button(id, text, group, shown, click, opts)
            opts = opts or {}
            opts.text = text
            local b = V.ToolButton(ctx, parent, id, click, opts)
            ui.context:Add(b, { group = group, shown = shown, enabled = opts.enabled, paint = opts.paint, side = opts.side })
        end
        local function HasVisibility() return Visibility() ~= nil end
        Button("always", "Always", "shows", HasVisibility, function() SetVisibility("always") end,
            { label = "Always show this line", paint = function(b) b:SetSelected(Visibility() == "always") end, enabled = env.writable })
        Button("shiftOnly", "Hold Shift", "shows", HasVisibility, function() SetVisibility("shift") end,
            { label = "Show only while holding Shift", paint = function(b) b:SetSelected(Visibility() == "shift") end, enabled = env.writable })
        Button("rowUp", nil, "move", HasVisibility, function() ShiftLine(-1) end,
            { label = "Move up", enabled = function() return CanShift(-1) end })
        Button("rowDown", nil, "move", HasVisibility, function() ShiftLine(1) end,
            { label = "Move down", enabled = function() return CanShift(1) end })
        Button("remove", nil, "destroy", Removable, function() Remove() end, { label = "Remove", side = "end" })
        Button("deselect", nil, "clear", function() return selected ~= nil end, function() env.select(nil) end,
            { art = "cancel", label = "Clear selection", side = "end" })
        Button("reset", "Reset layout", "reset", function() return env.layout() ~= nil end, function()
            U.Confirm(w, "Restore the default layout? Save applies it to your tooltip.", function()
                env.edit(function() d.ResetLayout(true) end)
                env.select(nil)
            end, { title = "Reset layout", accept = "Restore" })
        end, { side = "end", label = "Reset layout", body = "Puts back the short default: the suggestion and the values, with the details under Hold Shift.",
            enabled = function() return env.writable() and Signature() ~= Words(true, env.layout().DEFAULT_LINES) end })

    end
    local function BuildInspector()
        ui.inspector = V.Panel(ctx, parent, width - RIGHT, TOP, RIGHT, BODY)
        ui.title = U.Text(ui.inspector, "", "sectionTitle", 12, 10, RIGHT - 24)
        ui.detail = U.Text(ui.inspector, "", "supporting", 12, 36, RIGHT - 24)
        ui.stack = V.Stack(w, ui.inspector, 10, 100, inner, BODY - 108)
        for _, p in ipairs(Content.providers) do if p.controls then p.controls(env, ui.stack, inner) end end
        local open = U.Button(ui.stack.body, "Open the Workshop lines", 0, 0, inner, function()
            if S.reviewPrivacy then return end
            local launcher = Launcher()
            if not launcher then return end
            local ok, why = launcher.Load()
            if not ok and ui.status then ui.status:SetText(launcher.Explain(why)); return end
            S.Refresh(); refresh()
        end, "primary")
        ui.stack:Add(open, 32, function() return d ~= nil and env.layout() == nil and (not selected or selected == "tooltip" or selected == "section:worth") end)
        env.painter(function()
            local launcher = Launcher()
            open:SetEnabled(launcher ~= nil and (not launcher.Enabled or launcher.Enabled()) == true)
        end)

        -- the draft's state sits with Save and Cancel, at the end of the toolbar, not loose under the panels
        local after = ui.save:Fit() + ui.cancel:Fit() + 14 + 386 + ui.other:Fit() + 12
        ui.status = U.Text(parent, "", "supporting", math.min(after, width - 150), 9, width - math.min(after, width - 150))
        ui.status:SetMaxLines(2)

    end
    local function Refresh()
        if not parent:IsVisible() then return end
        local save, cancel, samples, modes, other = ui.save, ui.cancel, ui.samples, ui.modes, ui.other
        if d and env.layout() then
            d.Draft()
            d.SetExample(example)
        end
        BuildLibrary()
        ui.library.frame:SetShown(editing and not ui.maximized); ui.inspector:SetShown(editing and not ui.maximized)
        ui.context.frame:SetShown(editing)
        ui.status:SetShown(editing)
        local reveal = GearValue("gearReveal")
        local own = reveal == "alt" or reveal == "ctrl"
        if (held == "alt" or held == "ctrl") and held ~= reveal then held = nil end
        modes:SetValue(held == "shift" and "shift" or held == nil and "none" or nil)
        other:SetShown(own)
        if own then other:SetLabel(reveal == "alt" and "Hold Alt" or "Hold Ctrl"); other:SetSelected(held == reveal) end
        samples:SetValue(example)
        local dirty = d ~= nil and env.layout() ~= nil and d.Dirty()
        save:SetEnabled(dirty and env.writable()); cancel:SetEnabled(dirty)
        ui.stage:Select(selected)
        ui.stage:Refresh()
        if selected and selected ~= "tooltip" and not ui.stage.byKey[selected] and editing then
            selected = nil; ui.stage:Select(nil); ui.stage:Refresh()
        end
        ui.bar:Paint()
        ui.library:Paint(function(id)
            local present, note, drawn = Owner(id).state(env, id)
            return present, note, drawn ~= false
        end, selected and select(2, Target(selected)))
        local L = env.layout()
        if d and L then
            local said, tone = d.Said()
            local _, why = L.CanWrite()
            ui.status:SetText(why == "newer" and NEWER or ((dirty and "Unsaved changes" or "Saved layout") .. (said and (" · " .. said) or "")))
            ui.status:SetTextColor(ctx:Color(tone == "warn" and "error" or "supportText"))
        else
            ui.status:SetText(env.inviteText())
            ui.status:SetTextColor(ctx:Color("supportText"))
        end
        if not editing then return end
        ui.context:Paint()
        local heading, words
        local p = selected and env.provider(selected)
        if p then
            heading, words = p.describe(env, selected)
            local reasonKey = p.id == "gear" and KEY_WORDS[reveal]
            if reasonKey then words = words .. " The reasoning shows while you hold " .. reasonKey .. "." end
        elseif selected == "tooltip" then
            heading, words = "Background and border", "These are the game's tooltip art. TwichUI doesn't restyle them, so there is nothing to format here. Headings, dividers and blank space are under Separators."
        elseif selected == "section:game" or selected and selected:match("^game:") then
            heading, words = "Locked line", "This comes from the game or another addon. TwichUI can't move, change or hide it."
        else
            heading, words = "Nothing selected", "Click a line or a section of the example tooltip.\n\nDrag a line to move it, or drag one in from the list on the left. Right-click a line for its choices.\n\nHold Shift, above, shows the lines kept for when Shift is down."
        end
        ui.title:SetText(heading)
        ui.detail:SetText(words)
        local y = 10 + math.max(18, math.ceil(ui.title:GetStringHeight() or 18)) + 8
        U.Place(ui.detail, ui.inspector, 12, y, RIGHT - 24)
        y = y + math.max(14, math.ceil(ui.detail:GetStringHeight() or 14)) + 10
        U.Place(ui.stack.scroll, ui.inspector, 10, y, inner, math.max(60, BODY - y - 8))
        for _, fn in ipairs(painters) do fn() end
        ui.stack:Layout()
    end
    local function Build()
        if built then return end
        built = true
        local x0, middle = LEFT + GAP, width - LEFT - RIGHT - GAP * 2
        BuildActions()
        BuildStage(x0, middle)
        BuildContext()
        BuildInspector()
        refresh = Refresh
        refresh()
    end

    local queued
    parent:HookScript("OnShow", function()
        if built then refresh(); return end
        if queued then return end
        queued = true
        -- built once it is on screen: a canvas built inside a hidden tab drew nothing in the client
        C_Timer.After(0, function()
            queued = nil
            if parent:IsVisible() then Build() end
        end)
    end)
    parent:HookScript("OnHide", function()
        if not built then return end
        ui.drag.Cancel()
        ui.stage:CloseMenu()
        if not editing then ui.bar:SetPreview(false) end
        selected, held = nil, nil
        if d then d.SetMode(false) end
    end)
    U.OnRefresh(parent, function() refresh() end)
    if R.Profiles and R.Profiles.OnApply then
        R.Profiles.OnApply("views", "tooltip-designer-view", function()
            journal, redone, selected = {}, {}, nil
            refresh()
        end)
    end

    -----------------------------------------------------------------------
    -- Review poses (nothing is written)
    -----------------------------------------------------------------------
    local function Show()
        w:SelectCombatTab("tooltip")
        Build()
        if not editing then ui.bar:SetPreview(false) end
        refresh()
    end
    local function First(test)
        for _, row in ipairs(painted) do if row.key and test(row.key) then return env.select(row.key) end end
        return false
    end
    w.review.canvas = function() Show(); return env.select(nil) end
    w.review.selectPart = function(key)
        Show()
        return First(function(k) return k == key end) or First(function(k) return k:match("^worth:") ~= nil end)
    end
    w.review.openTool = function(key)
        Show()
        if key == "background" or key == "border" then return env.select("tooltip") end
        if key == "text" or key == "heading" then return First(function(k) return k:match("^worth:text#") ~= nil end) end
        if key == "visibility" then return First(function(k) return k:match("^worth:") ~= nil end) end
        if key == "gear" then return env.select("section:gear") end
        return false
    end
    -- the designer has no formatting popover (the art is the game's), so its captures only select
    w.review.selectText = function() return w.review.openTool("text") end
    w.review.tooltipMode = function(shift)
        Show()
        if not (d and env.layout() and d.Draft()) then return false end
        held = (shift == true or shift == "shift") and "shift" or nil
        d.SetMode(held == "shift"); refresh()
        return true
    end
    w.review.tooltipExample = function(key)
        Show()
        if not (d and env.layout() and d.Draft()) then return false end
        example = SAMPLE[key] and key or "ordinary"
        d.SetExample(example); refresh()
        return true
    end
    function w:TooltipReviewDetails()
        local loaded = d ~= nil and env.layout() ~= nil and d.Draft() ~= nil
        local shown = 0
        for _, row in ipairs(painted) do if row.index then shown = shown + 1 end end
        return { loaded = loaded, shift = held == "shift", dirty = loaded and d.Dirty() or false, rows = shown }
    end
    return height
end
