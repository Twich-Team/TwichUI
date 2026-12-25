-- Shared helpers for the everyday-automation workspaces (Quality*.lua), stat weights (a collection editor) and
-- hazard alert rules (the shared rule editor).
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components
local H = {}
U.Quality = H

local KINDS = { checkbox = true, dropdown = true, slider = true, swatch = true, button = true, status = true }

function H.Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

function H.Report(ok, why)
    if ok == false and why then R.Print("%s", tostring(why)) end
    S.Refresh()
end

function H.Confirm(key, text, action, accept)
    local generation = R.Profiles.Generation()
    R.Interact.Confirm("TWICHUI_CENTER_" .. key, text, function()
        if not S.reviewPrivacy and generation == R.Profiles.Generation() then action() end
    end, { accept = accept or "Remove" })
end

-- Hidden workspaces put away whatever they started (samples, previews, movers).
function H.OnHide(w, fn) w:HookScript("OnHide", fn) end

-- A tooltip for a control made here.
function H.Tip(w, frame, title, text)
    C.Tooltip(w.ctx, frame, { title = title, text = text })
    return frame
end

-- A titled card that stacks real setting rows (by id) and custom blocks, hiding what a row's own
-- predicates hide. Returns the card; card.layout() places everything and returns its height.
-- options.icon pictures the card's subject. options.master names the card's on/off row: its switch moves into
-- the heading, and the picture greys while it is off, so a page of cards reads at a glance.
function H.Card(w, parent, title, width, used, options)
    options = options or {}
    local panel = U.Panel(parent, 0, 0, width, 40)
    local top = 8
    if title then
        local master = options.master and K.rowsById[options.master]
        master = master and master.kind == "checkbox" and master or nil
        local left = 14
        if options.art or options.icon then
            local art = panel:CreateTexture(nil, "ARTWORK")
            art:SetSize(22, 22); U.Place(art, panel, 12, 8, 22, 22)
            -- `art` is TwichUI's own icon by id; `icon` a game texture path, cropped of its border
            if options.art then R.Icons.Apply(art, options.art, 22)
            else art:SetTexture(options.icon); art:SetTexCoord(.08, .92, .08, .92) end
            left = 42
            if master then
                local setting = master:GetSetting()
                U.OnRefresh(panel, function()
                    local on = setting:GetValue() == true
                    art:SetDesaturated(not on); art:SetAlpha(on and 1 or .55)
                end)
            end
        end
        U.Section(panel, title, left, 10, width - left - (master and 66 or 14))
        U.Place(C.Divider(w.ctx, panel), panel, 14, 37, width - 28, 1)
        top = 46
        if master then
            -- the switch keeps its own tooltip and search focus; the heading is its label
            local field = U.Field(panel, master.id, width - 78, 4, 64, { label = "" })
            if field and used then used[master.id] = true end
        end
    end
    local card = { frame = panel, width = width, inner = width - 28 }
    local items = {}
    function card.Add(id, rowOptions)
        local row = K.rowsById[id]
        if not row or not KINDS[row.kind] or id == options.master and row.kind == "checkbox" and title then return end
        local opts = {}
        for k, v in pairs(rowOptions or {}) do opts[k] = v end
        if opts.stacked == nil then opts.stacked = row.kind == "dropdown" and width < 620 end
        local field, height = U.Field(panel, id, 14, top, card.inner - (opts.indent or 0), opts)
        if not field then return end
        if used then used[id] = true end
        local item = { frame = field, height = height, row = row, indent = opts.indent or 0, gap = 4 }
        if row.note then
            item.note = U.Text(panel, "", "caption", 14, top, card.inner)
        end
        items[#items + 1] = item
        return field
    end
    function card.Block(frame, height, shown, gap)
        items[#items + 1] = { frame = frame, height = height, shown = shown, indent = 0, gap = gap or 6, block = true }
        return frame
    end
    function card.layout()
        local y = top
        for _, item in ipairs(items) do
            local visible = true
            if item.row then visible = item.row:Shown()
            elseif item.shown then visible = item.shown() end
            item.frame:SetShown(visible)
            if item.note then item.note:SetShown(visible) end
            if visible then
                local height = type(item.height) == "function" and item.height() or item.height
                U.Place(item.frame, panel, 14 + item.indent, y)
                y = y + height + item.gap
                if item.note then
                    local text, tone = item.row.note()
                    item.note:SetShown(text ~= nil)
                    if text then
                        item.note:SetText(H.Plain(text))
                        item.note:SetTextColor(w.ctx:Color(tone == "warn" and "error" or "supportText"))
                        U.Place(item.note, panel, 14, y, card.inner)
                        y = y + (item.note:GetStringHeight() or 14) + 6
                    end
                end
            end
        end
        panel:SetHeight(y + 8)
        return y + 8
    end
    return card
end

-- Places cards into equal columns, shortest first. Returns the bottom edge.
function H.Columns(w, cards, top, columns, gap, left)
    gap = gap or 14
    local heights = {}
    for i = 1, columns do heights[i] = top end
    for _, card in ipairs(cards) do
        local column = card.column
        if not column then
            column = 1
            for i = 2, columns do if heights[i] < heights[column] then column = i end end
        end
        local height = card.layout()
        U.Place(card.frame, w, (left or 0) + (column - 1) * (card.width + gap), heights[column])
        heights[column] = heights[column] + height + gap
    end
    local bottom = top
    for i = 1, columns do bottom = math.max(bottom, heights[i]) end
    return bottom
end

function H.ColumnWidth(w, columns, gap)
    gap = gap or 14
    return math.floor((w.width - gap * (columns - 1)) / columns)
end

-- Every row of a page that no card has taken: nothing a page describes is ever dropped.
function H.Rest(pageKey, used, skip)
    local out = {}
    local page = K.pages[pageKey]
    for _, row in ipairs(page and page.rows or {}) do
        if KINDS[row.kind] and not used[row.id] and not (skip and skip(row)) then out[#out + 1] = row.id end
    end
    return out
end

S.Register("statWeights", function(w)
    U.Workspace(w, { collection = U.CollectionEditors.stats, fallback = false })
end)

-- Spells that already have alerts; the selector searches the spellbook itself.
local function SpellSuggestions()
    local entries, seen = {}, {}
    local function Add(id, note)
        if id and not seen[id] then seen[id] = true; entries[#entries + 1] = { kind = "spell", id = id, note = note } end
    end
    for _, rule in ipairs(R.Hazard.List()) do Add(rule.spell, "On your alerts") end
    for _, rule in ipairs(R.HazardRules and R.HazardRules.Builtin() or {}) do Add(rule.spell, "Built-in hazard") end
    return { { title = "Hazard spells", entries = entries } }
end
local function Spell(id)
    if not id then return nil end
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    local function Plain(value) if not (issecretvalue and issecretvalue(value)) then return value end end
    return info and Plain(info.name) or "Spell " .. id, info and Plain(info.iconID) or nil
end
local HAZARD_WHY = { duplicate = "An alert for this aura and trigger already exists.", spell = "Choose a spell for this alert.",
    name = "Enter an alert name.", full = "The custom alert list is full.", missing = "That alert is gone.",
    unavailable = "Your settings aren't available right now." }

-- Hazard alert rules: an adapter for the shared rule editor. A rule is one aura and one event, so its single
-- condition is edited in place and there is nothing to add, group or reorder.
S.Register("hazardRules", function(w)
    w.hasWorkspace = true
    local HZ, E = R.Hazard, U.RuleEditor
    local HEIGHT = 620
    local samples = {
        { id = "review-1", name = "Rain of Fire", enabled = true, spell = 19717, trigger = "applied", category = "high", throttle = 2 },
        { id = "review-2", name = "Living Bomb", enabled = false, spell = 20475, trigger = "stacks", category = "low", throttle = 3 },
    }
    local session, ws
    local function List() return S.reviewPrivacy and samples or HZ.List() end
    local function Load(id)
        for _, rule in ipairs(List()) do
            if rule.id == id then
                return { id = rule.id, name = rule.name, enabled = rule.enabled ~= false, spell = rule.spell, trigger = rule.trigger,
                    category = rule.category, throttle = rule.throttle }
            end
        end
    end
    local function Why(code, twin)
        if code == "duplicate" and twin then return ("This overlaps with \"%s\". Choose a different trigger."):format(twin.name) end
        return HAZARD_WHY[code] or "This alert could not be saved (" .. tostring(code) .. ")."
    end
    session = E.Session(w, { noun = "alert", load = Load, writable = function() return R.Profiles.Available() end,
        first = function() local rule = List()[1]; return rule and rule.id end,
        store = function(id, value, base, isNew)
            if not isNew and not E.Same(Load(id), base) then return false, "This alert changed elsewhere. Discard, then edit it again." end
            local ok, code, twin
            if isNew then ok, code, twin = HZ.Add(value) else ok, code, twin = HZ.Update(id, value) end
            if not ok then return false, Why(code, twin) end
            return true, isNew and code or id
        end })
    local function Draft() return session:Value() end
    local function Get(field) return function() local rule = Draft(); return rule and rule[field] end end
    local function Set(field) return function(value) return session:Edit(function(rule) rule[field] = value end) end end
    local function Can() return session:Editable() end
    local function Saved(ok, code) return session:Say(ok, not ok and Why(code) or nil) end
    local function PaintSpell(id) return function(texture, size)
        local _, icon = Spell(id)
        E.Texture(texture, icon, size)
    end end
    local function Event(rule) return HZ.TRIGGER[rule.trigger] and HZ.TRIGGER[rule.trigger][2] or tostring(rule.trigger) end
    local function Choices(list)
        local out = {}
        for _, entry in ipairs(list) do out[#out + 1] = { value = entry[1], label = entry[2] } end
        return out
    end
    local function Duplicate()
        local id = session:Id()
        session:Navigate(function()
            local ok, copy = HZ.DuplicateRule(id)
            if ok then session:Open(copy) end
            Saved(ok, copy)
        end)
    end
    local function Remove()
        local id = session:Id()
        U.Confirm(w, "Remove this custom alert?", function()
            if session:Id() ~= id then return end
            session:Close(); Saved(HZ.Remove(id), "missing")
        end, { title = "Remove alert", accept = "Remove" })
    end
    local function Menu()
        local can = Can() and session:Id() ~= nil
        local rule = Draft()
        return { { label = "Test sound", disabled = not rule, action = function()
                if rule then R.HazardAlerts.TestSound(rule.category) end
            end },
            { label = "Duplicate", disabled = not can, action = Duplicate },
            { label = "Remove alert", destructive = true, disabled = not can, action = Remove } }
    end
    local function Items()
        local out = {}
        local function Put(rule, id, mine, fixed)
            out[#out + 1] = { id = id, name = rule.name, enabled = rule.enabled ~= false, selected = mine, fixed = fixed,
                locked = fixed or S.reviewPrivacy == true, detail = fixed and "Unsaved draft" or (Event(rule):gsub("^Aura (%l)", string.upper)),
                tone = fixed and "accentText" or nil, paint = PaintSpell(rule.spell) }
        end
        for _, saved in ipairs(List()) do
            local mine = saved.id == session:Id()
            Put(mine and Draft() or saved, saved.id, mine)
        end
        if Draft() and session.draft:IsNew() then Put(Draft(), "draft", true, true) end
        return out
    end

    ws = U.RuleStudio.Workspace(w, w.width, HEIGHT, w, { noun = "alert", empty = "Choose an alert, or create one to begin.",
        present = function() return Draft() ~= nil end,
        shelf = { title = "Your aura alerts", noun = "alert", items = Items, empty = "No custom aura alerts yet.",
            create = { label = "+ New alert", click = function()
                if S.reviewPrivacy then return end
                session:Navigate(function()
                    session:OpenNew({ name = "New alert", enabled = true, trigger = "applied", category = "low", throttle = HZ.THROTTLE_DEFAULT })
                    ws:ReviewTab("conditions"); ws.conditions:Review("edit")
                end)
            end },
            select = function(id) session:Choose(id) end,
            toggle = function(id, on)
                if id == session:Id() then Set("enabled")(on) elseif not S.reviewPrivacy then Saved(HZ.SetRuleEnabled(id, on)) end
            end,
            menu = Menu,
            prepareMenu = function(id, open)
                if id == session:Id() then open() else session:Navigate(function() session:Open(id); w:Refresh(); open() end) end
            end },
        header = { noun = "alert", maxLetters = HZ.MAX_NAME, name = Get("name"), detail = function() return Event(Draft()) end,
            paint = function(texture, size) PaintSpell(Draft().spell)(texture, size) end,
            rename = function(text)
                return session:Edit(function(rule)
                    text = text:gsub("^%s+", ""):gsub("%s+$", "")
                    if text == "" or #text > HZ.MAX_NAME or text:find("[%c|]") then return false, HAZARD_WHY.name end
                    rule.name = text
                end)
            end,
            enabled = Get("enabled"), toggle = Set("enabled"), canEdit = Can, menu = Menu },
        conditions = {
            words = { root = "When this happens to me", empty = "Choose an alert to edit it." },
            -- one aura and one event: nothing to add, group or reorder, so the rule is one fixed part
            sections = function() return { { title = "This aura", from = 1, to = 1 } } end,
            short = function() local rule = Draft(); return ((Spell(rule.spell)) or "Choose a spell") .. " · " .. Event(rule) end,
            outcome = { title = function()
                    local category = HZ.CATEGORY[Draft().category]
                    return "Play the " .. (category and category[2] or "chosen") .. " sound"
                end,
                detail = function() return "What you will hear" end, tip = "Click to choose the sound and how often it plays.",
                open = function() ws:ReviewTab("alert") end,
                paint = function(texture, size) E.Texture(texture, R.Icons.Path("hazardAlerts", size), size) end },
            view = function()
                local rule = Draft()
                if not rule then return nil end
                return E.View({ conditions = { { type = "aura" } } }, tostring(rule.id or "new"),
                    { children = function(node) return node.conditions end, match = function() return "all" end })
            end,
            history = function() return session.draft:History() end,
            step = function(redo) return session:Step(redo) end, status = function(words) session:Note(words) end,
            summary = function()
                local rule = Draft()
                if not rule or not rule.spell then return "Choose an aura first." end
                local category = HZ.CATEGORY[rule.category]
                return ("The %s sound for %s (%s), at most once every %d seconds. Change it under Alert sound."):format(
                    category and category[2] or "chosen", (Spell(rule.spell)) or "the aura", Event(rule):lower(), rule.throttle or HZ.THROTTLE_DEFAULT)
            end,
            title = function() return (Spell(Draft().spell)) or "Choose a spell" end,
            sentence = function() return Event(Draft()) end,
            art = function(texture, _, size) PaintSpell(Draft().spell)(texture, size) end,
            help = function() local trigger = HZ.TRIGGER[Draft().trigger]; return trigger and trigger[4] end,
            fields = function()
                return {
                    { kind = "entity", entity = "spell", label = "Aura", value = Draft().spell, suggestions = SpellSuggestions, set = function(id)
                        return session:Edit(function(rule)
                            -- A name nobody typed follows the spell.
                            if rule.name == "New alert" or rule.spell and rule.name == Spell(rule.spell) then
                                rule.name = Spell(id):gsub("[%c|]", ""):sub(1, HZ.MAX_NAME)
                            end
                            rule.spell = id
                        end)
                    end },
                    { kind = "choice", label = "Event", choices = Choices(HZ.TRIGGERS), value = Draft().trigger, set = Set("trigger") },
                }
            end,
        },
        panels = { { key = "alert", label = "Alert sound", build = function(host, pw, ph)
            local form = E.Form(host, pw, ph)
            form:Heading("How it sounds")
            form:Choice("Category", Choices(HZ.CATEGORIES), Get("category"), Set("category"), { enabled = Can })
            form:Note(function() local category = HZ.CATEGORY[Draft().category]; return category and category[3] or "" end)
            form:Stepper("Seconds between sounds", HZ.THROTTLE[1], HZ.THROTTLE[2], 1, Get("throttle"), Set("throttle"), { enabled = Can })
            local row = C.Frame(w.ctx, "Frame", form.content); row:SetSize(form.body, 32)
            local test = U.Button(row, "Test sound", 0, 0, 120, function()
                if R.HazardAlerts and Draft() then
                    local ok = R.HazardAlerts.TestSound(Draft().category)
                    if not ok then session:Note("That sound could not be played. Check the category's sound under Hazard alerts.") end
                end
            end, "secondary", 32)
            E.Fit(test, 120)
            form:Block(row, 32)
            return form
        end } },
        history = function() return session.draft:History() end,
        save = function() session:Save() end, discard = function() session:Discard() end, canSave = Can,
        status = function()
            local rule = Draft()
            return session:Status(rule and not rule.spell and HAZARD_WHY.spell or nil)
        end,
    })
    U.Place(ws, w, 0, 0)
    session.commit = function() ws:Commit() end
    w.review.openPicker = function()
        ws:ReviewTab("conditions")
        return ws.conditions:Review("edit") and ws.conditions:OpenPicker()
    end
    local function Refresh() session:Sync(); ws:Refresh() end
    U.OnRefresh(w, Refresh)
    w:SetHeight(HEIGHT); Refresh()
end)
