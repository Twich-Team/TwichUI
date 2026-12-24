-- Auraweave's workspace. The samples are drawn by the bars' own appearance renderer on an isolated surface:
-- no units, no live effects, no native aura objects, and nothing about the sample is saved.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local SAMPLES = {
    harmful = { { "Shadow Word: Pain", "Spell_Shadow_ShadowWordPain", 18, 12, 1, 589 }, { "Holy Fire", "Spell_Holy_SearingLight", 10, 5, 1, 14914 } },
    helpful = { { "Renew", "Spell_Holy_Renew", 15, 11, 3, 139 }, { "Power Word: Shield", "Spell_Holy_PowerWordShield", 30, 17, 1, 17 } },
}
local SCENES = { { "mixed", "Both kinds" }, { "harmful", "Harmful effects" }, { "helpful", "Helpful effects" }, { "expiring", "About to expire" } }
local NAMES = { icon = "Spell icon", name = "Spell name", duration = "Time left", stacks = "Stack count", fill = "Bar fill" }
local ZONES = { icon = "icon", name = "name", duration = "time", stacks = "stacks" }

local function Icon(name) return "Interface\\Icons\\" .. name end

local function Time(seconds, format)
    if format == "decimal" then return ("%.1f"):format(seconds) end
    local whole = math.ceil(seconds)
    if format == "seconds" then return tostring(whole) end
    if format == "twoUnits" then return ("%dm %ds"):format(math.floor(whole / 60), whole % 60) end
    return whole .. "s"
end

-- A stack of sample bars. Draw(scene) lays them out and returns width, height and the clickable parts.
local function Sample(parent)
    local Config, A, E = R.AuraweaveConfig, R.AuraweaveAppearance, R.AuraweaveEffects
    local frame = CreateFrame("Frame", nil, parent)
    local rows, live, elapsed = {}, {}, 0
    local function Row(i, style, polarity)
        if not rows[i] then
            local host = CreateFrame("Frame", nil, frame)
            rows[i] = { host = host, regions = A.Create(host, 240, style, polarity, "preview") }
        end
        return rows[i]
    end
    local function Animate(row)
        local data, style, regions = row.data, row.style, row.regions
        local remaining = data.start - elapsed % data.start
        regions.bar:SetValue(remaining / data.length)
        regions.time:SetText(Time(remaining, style.durationFormat))
        local warn = style.lowTimeColorEnabled and remaining <= style.warningSeconds
        local text = A.TextStyle(style, "time")
        if warn then regions.time:SetTextColor(R.AuraweaveMedia.Color(style.lowTimeColor))
        else regions.time:SetTextColor(text.r, text.g, text.b, text.a) end
        if E then E.Ending(regions, remaining / data.length <= .3) end
        -- a sample that starts over has just been applied again
        if E and row.last and remaining > row.last + .5 then E.Flash(regions) end
        row.last = remaining
    end
    local function Still()
        local motion = R.SettingsWidgets and R.SettingsWidgets.Motion
        return motion and motion.Enabled and not motion.Enabled()
    end
    frame:SetScript("OnUpdate", function(_, step)
        elapsed = elapsed + step
        for _, row in ipairs(live) do Animate(row) end
    end)
    local function Draw(scene)
        local player = R.AuraweaveSettings.scope == "player"
        local Look = player and Config.PlayerSnapshot or Config.Snapshot
        local styles = { harmful = Look("harmful"), helpful = Look("helpful") }
        local prefix = player and "player" or ""
        local matched = Config.Get(player and "playerMatchWidth" or "matchWidth")
        local width = matched and 240 or Config.Get(player and "playerWidth" or "width")
        local wanted = {}
        -- The sample leads with the player's own colored spells, so their colors show without a fight.
        local function Samples(polarity)
            local out, media = {}, R.AuraweaveMedia
            for _, entry in ipairs(media and media.CustomSpells and media.CustomSpells(polarity) or {}) do
                local id = entry.ids[1]
                local name = #out < 2 and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
                if name then out[#out + 1] = { name, C_Spell.GetSpellTexture and id or "INV_Misc_QuestionMark", 18, 12, 0, id } end
            end
            for _, s in ipairs(SAMPLES[polarity]) do
                if #out < 2 then out[#out + 1] = s end
            end
            return out
        end
        for _, polarity in ipairs({ "harmful", "helpful" }) do
            local asked = scene == polarity
            local key = player and (polarity == "harmful" and "playerHarmful" or "playerHelpful") or polarity
            if asked or (scene == "mixed" or scene == "expiring") and Config.Get(key) then
                local samples = Samples(polarity)
                for i = 1, math.min(#samples, Config.Get(key .. "Limit")) do
                    local s = samples[i]
                    wanted[#wanted + 1] = { polarity = polarity, name = s[1], icon = type(s[2]) == "number" and C_Spell.GetSpellTexture(s[2]) or Icon(s[2]), length = s[3],
                        start = scene == "expiring" and 2.5 + i * .4 or s[4], stacks = s[5], spell = s[6] }
                end
            end
        end
        local tall, previous = 0, nil
        for i, data in ipairs(wanted) do
            local style = styles[data.polarity]
            if previous then tall = tall + (previous == data.polarity and style.spacing or style.groupSpacing) end
            data.y, previous = tall, data.polarity
            tall = tall + style.height
        end
        local up = Config.Get(prefix == "" and "grow" or "playerGrow") == "up"
        wipe(live)
        local parts = {}
        for i, data in ipairs(wanted) do
            local style = styles[data.polarity]
            local media = R.AuraweaveMedia
            if media and media.ForSpell then style = media.ForSpell(style, data.polarity, data.spell) end
            local row = Row(i, style, data.polarity)
            local landed = row.name ~= data.name or not row.host:IsShown()
            row.data, row.style, row.slot, row.name, row.last = data, style, i, data.name, nil
            local y = up and tall - data.y - style.height or data.y
            row.host:ClearAllPoints()
            row.host:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
            row.host:Show()
            local regions = row.regions
            A.Apply(regions, width, style, data.polarity)
            regions.bar:SetMinMaxValues(0, 1)
            regions.icon:SetTexture(data.icon)
            regions.name:SetText(data.name)
            local joined = regions.geometry.joined
            local count = joined == "before" and "(%d) " or joined and "(%d)" or "%d"
            regions.stacks:SetText(data.stacks > 1 and count:format(data.stacks) or "")
            live[#live + 1] = row
            if E then
                if Still() then E.Stop(regions)
                else
                    E.Play(regions)
                    if landed then E.Flash(regions) end
                end
            end
            Animate(row)
            local g = regions.geometry
            parts[#parts + 1] = { key = "fill:" .. i, object = "fill", title = NAMES.fill, x = g.barX, y = y,
                w = g.barWidth, h = g.height, level = 11 }
            for key, zone in pairs(ZONES) do
                local z = g.zones[zone]
                if z and z.shown ~= false and style[key] and z.w > 0
                    and (key ~= "stacks" or data.stacks > 1) then
                    local x, wide = z.x, z.w
                    local counted = data.stacks > 1 and regions.stacks:GetStringWidth() or 0
                    if g.joined == "before" then
                        if key == "name" then x, wide = x + counted, math.min(wide - counted, regions.name:GetStringWidth() + 2)
                        elseif key == "stacks" then wide = counted end
                    elseif g.joined then
                        if key == "name" then wide = math.min(wide, regions.name:GetStringWidth() + 2)
                        elseif key == "stacks" then x, wide = x + regions.name:GetStringWidth() + 3, counted end
                    end
                    parts[#parts + 1] = { key = key .. ":" .. i, object = key, element = key, title = NAMES[key],
                        x = x, y = y + z.y, w = wide, h = z.h, level = 13 }
                end
            end
        end
        for i = #wanted + 1, #rows do rows[i].host:Hide() end
        frame:SetSize(width, math.max(1, tall))
        return width, math.max(1, tall), parts
    end
    return frame, Draw
end

---------------------------------------------------------------------------
-- Design canvas
---------------------------------------------------------------------------
-- Which toolbar panel holds a setting; false leaves it beside the preview. As in a word processor, the toolbar has
-- what any design has (text, color, border, size and spacing) and the side has what only aura bars have.
local LAYOUT = { auraweaveHeight = true, auraweaveSpacing = true, auraweaveGroupSpacing = true, auraweaveOpacity = true,
    auraweaveIconSide = true, auraweaveIconSize = true, auraweaveIconGap = true, auraweaveIconInset = true }
local FILL = { auraweaveFillTexture = true, auraweavePalette = true, auraweaveFillColor = true, auraweaveHelpfulColor = true,
    auraweaveHarmfulColor = true, auraweaveBrightness = true, auraweaveFillOpacity = true, auraweaveTrack = true }
local function Tool(id, object)
    if id:find("Font") or id:find("Style$") and not id:find("BorderMaterial") or id == "auraweaveLowTimeColor" then return "text" end
    if object == "border" or id:find("IconBorder") then return "border" end
    if FILL[id] or id:find("Background") or id:find("FillBack") then return "fill" end
    if LAYOUT[id] then return "layout" end
    return false
end
function S.CombatBuilders.auraweave(pane, height, w)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    local function Scene(scope) return scope == "all" and "mixed" or scope == "player" and "helpful" or scope end
    local scene = Scene(Page.scope)
    local picker = C.Dropdown(pane.ctx, pane, 180, { { value = "all", label = "Style: all bars" },
        { value = "helpful", label = "Style: helpful only" }, { value = "harmful", label = "Style: harmful only" }, { value = "player", label = "Style: player bars" } },
        Page.scope, function(value) Page.SetScope(value) end)
    U.Place(picker, pane, 286, 4)
    C.Tooltip(pane.ctx, picker, { title = "Style applies to",
        text = "Helpful and harmful bars inherit the shared style until you change something for one of them." })
    Page.OnScope = function(scope)
        scene = Scene(scope)
        picker:SetValue(scope)
    end
    local items = {
        { "icon", NAMES.icon, Icon("Spell_Holy_Renew") }, { "name", NAMES.name, Icon("INV_Scroll_03") },
        { "duration", NAMES.duration, Icon("INV_Misc_PocketWatch_01") }, { "stacks", NAMES.stacks, Icon("INV_Misc_Herb_Felblossom") },
    }
    local function Show(id, on) K.rowsById[Page.Id(id)]:GetSetting():SetValue(on) end
    S.VisualEditor(pane, {
        page = "auraweave", name = "Aura bars", whole = "All bars", height = height, single = true,
        margins = { 70, 70 }, maxFit = 3,
        include = function(row) return Page.objects[row.id] ~= nil end,
        headings = function(row) return Page.headings[row.id] end,
        -- text and color settings open from the toolbar, as on the Dungeon Tracker; the rest sits beside the preview
        tool = function(row) return Tool(row.id, Page.objects[row.id]) end,
        keepTools = true,
        align = { name = "auraweaveNameFontAlign", duration = "auraweaveDurationFontAlign", stacks = "auraweaveStacksFontAlign" },
        classify = function(row) return Page.objects[row.id] end,
        objectName = function(key) return NAMES[key] end,
        surfaceNote = "These settings apply to every bar in the chosen style.",
        partNote = "These settings apply to every bar in the chosen style.",
        -- a change of style view starts a new undo history, so an undo never lands in another group
        values = { auraweaveScopeView = { GetValue = function() return Page.scope end, SetValue = function() end } },
        scenarios = { list = SCENES, get = function() return scene end, set = function(key) scene = key end },
        elements = {
            items = items, title = "On each bar", intro = "Click to add or edit.", used = "Shown",
            addLabel = "Show", removeLabel = "Hide",
            state = function(id) return Config.Get(id, Page.scope) == true, nil, true end,
            name = function(id) return NAMES[id] end, object = function(id) return id end,
            add = function(id) Show(id, true) end, remove = function(id) Show(id, false) end,
        },
        render = function(box)
            local sample, Draw = Sample(box)
            sample:SetPoint("TOPLEFT")
            return {
                scale = function() return Config.Get("scale") / 100 end,
                update = function() return Draw(scene) end,
            }
        end,
    })
end

---------------------------------------------------------------------------
-- The sample beside the other tabs, the presets, hidden spells and import
---------------------------------------------------------------------------
local function Preview(parent, width, height)
    local note = U.Text(parent, "Sample effects on your target. Not live timers.", "caption", 0, 0, width)
    local stage = U.Panel(parent, 0, 28, width, math.min(230, height - 40), "worked_iron")
    local holder = CreateFrame("Frame", nil, stage)
    holder:SetPoint("CENTER")
    local sample, Draw = Sample(holder)
    sample:SetPoint("CENTER")
    U.OnRefresh(parent, function()
        local w, h = Draw("mixed")
        local scale = math.min(1.5, (width - 28) / w, (stage:GetHeight() - 28) / h)
        holder:SetScale(scale); holder:SetSize(w, h)
        note:SetText(R:Enabled("auraweave") and "Sample effects on your target. Not live timers."
            or "Auraweave is off: this is how the bars will look.")
    end)
end

local function Presets(parent, width, w)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    local A = R.AuraweaveAppearance
    U.Section(parent, "Presets", 0, 0, width)
    local each = math.floor((width - 8) / 2)
    local looks = {
        living = { track = "charcoal", fillTexture = "auto", brightness = 100, border = false, edgeGlow = true, wisps = true, motes = true },
        static = { track = "charcoal", fillTexture = "auto", brightness = 100, border = false, edgeGlow = true, wisps = true, motes = true },
        minimal = { track = "graphite", fillTexture = "minimal", brightness = 55, border = false, edgeGlow = false, wisps = false, motes = false },
        bronze = { track = "warm_leather", fillTexture = "auto", brightness = 100, border = true, borderMaterial = "bronze", iconBorder = true, edgeGlow = true, wisps = true, motes = true },
    }
    for i, choice in ipairs(Config.CHOICES.preset) do
        local id = choice[1]
        local x, y = (i - 1) % 2 * (each + 8), 30 + math.floor((i - 1) / 2) * 88
        local tile = U.Tile(parent, x, y, each, 80, choice[2], "", nil, function()
            local row = K.rowsById.auraweavePreset
            if not S.reviewPrivacy and Config.CanEdit() then row:GetSetting():SetValue(id); S.Refresh() end
        end, function() return Config.Get("preset", Page.scope) == id end)
        if i == 1 then w.focus.auraweavePreset = tile end
        local host = CreateFrame("Frame", nil, tile)
        host:SetPoint("BOTTOMLEFT", 14, 14); host:SetSize(each - 28, 20)
        local regions
        U.OnRefresh(parent, function()
            local polarity = (Page.scope == "helpful" or Page.scope == "player") and "helpful" or "harmful"
            local style = Config.Snapshot(Page.scope)
            for key, value in pairs(looks[id]) do style[key] = value end
            style.preset, style.height, style.opacity = id, 20, 100
            regions = regions or A.Create(host, each - 28, style, polarity, "preview")
            A.Apply(regions, each - 28, style, polarity)
            local s = SAMPLES[polarity][1]
            regions.bar:SetMinMaxValues(0, 1); regions.bar:SetValue(.7)
            regions.icon:SetTexture(Icon(s[2])); regions.name:SetText(s[1]); regions.time:SetText(s[4] .. "s"); regions.stacks:SetText("")
            tile:SetEnabled(Config.CanEdit())
        end)
    end
    return 30 + 2 * 88
end

local CLASSES = { { "ALL", "Everyone" }, { "PRIEST", "Priest" }, { "DRUID", "Druid" }, { "MAGE", "Mage" },
    { "PALADIN", "Paladin" }, { "WARLOCK", "Warlock" }, { "HUNTER", "Hunter" }, { "SHAMAN", "Shaman" },
    { "WARRIOR", "Warrior" }, { "ROGUE", "Rogue" } }

-- The buffs left out by default, each with its icon and a switch. On means it shows on the bars.
local function DefaultIgnores(parent, width, w, top)
    local Ignores, Config, E = R.AuraweaveIgnores, R.AuraweaveConfig, U.RuleEditor
    U.Section(parent, "Hidden by default", 0, top, width)
    local note = U.Text(parent, "Long buffs you rarely need to watch are left off helpful bars. Switch one on to show it. This works on your own and friendly players' buffs.",
        "caption", 0, top + 30, width)
    local y = top + 30 + math.max(30, note:GetStringHeight()) + 8
    local order = {}
    local mine = UnitClass and select(2, UnitClass("player"))
    for _, class in ipairs(CLASSES) do
        if class[1] == "ALL" or class[1] ~= mine then order[#order + 1] = class
        else table.insert(order, 1, class) end
    end
    local columns = width >= 520 and 2 or 1
    local cell = math.floor((width - (columns - 1) * 24) / columns)
    for _, class in ipairs(order) do
        local n = 0
        for _, group in ipairs(Ignores.GROUPS) do
            if group[2] == class[1] then
                if n == 0 then U.Text(parent, class[2], "controlLabel", 0, y, width); y = y + 24 end
                local x, row = (n % columns) * (cell + 24), y + math.floor(n / columns) * 34
                local icon = parent:CreateTexture(nil, "ARTWORK")
                icon:SetTexture(group[4]); icon:SetTexCoord(.07, .93, .07, .93)
                U.Place(icon, parent, x, row, 26, 26)
                U.Text(parent, group[3], "body", x + 36, row + 6, cell - 36 - E.SWITCH_W - 8)
                local key = group[1]
                local switch = E.Switch(parent, w.ctx, function(value)
                    if not S.reviewPrivacy then Ignores.SetShown(key, value) end
                end, { on = "Shown on the bars", off = "Hidden from the bars", text = group[3] })
                U.Place(switch, parent, x + cell - E.SWITCH_W, row + 1)
                local function Paint()
                    switch:SetValue(Ignores.IsShown(key))
                    switch:SetEnabled(Config.CanEdit())
                end
                U.OnRefresh(parent, Paint)
                Paint()
                n = n + 1
            end
        end
        if n > 0 then y = y + math.ceil(n / columns) * 34 + 10 end
    end
    return y
end

local function HiddenSpells(parent, width, w)
    local Page, Config = R.AuraweaveSettings, R.AuraweaveConfig
    U.Section(parent, "Also hide by spell ID", 0, 0, width)
    local note = U.Text(parent, "Up to 12 exact spell IDs, separated by commas. The game may not match helpful effects on enemies or harmful effects on friends.",
        "caption", 0, 30, width)
    local top = 30 + math.max(30, note:GetStringHeight()) + 10
    for i, entry in ipairs(Page.spells) do
        local y = top + (i - 1) * 62
        U.Text(parent, entry.label, "controlLabel", 0, y, width)
        local box
        box = C.Input(w.ctx, parent, width, "", function() end)
        box:SetMaxLetters(100)
        U.Place(box, parent, 0, y + 22)
        w.focus[entry.id] = box
        local function Paint()
            local v = Config.Get(entry.key)
            if not box:HasFocus() then box:SetText(v == "none" and "" or v) end
            box:SetEnabled(Config.CanEdit())
        end
        box:SetScript("OnEnterPressed", function()
            if not S.reviewPrivacy and not Config.Set(entry.key, box:GetText() or "") then
                R.Print("Use unique spell IDs separated by commas, 12 at most.")
            end
            box:ClearFocus(); Paint()
        end)
        box:SetScript("OnEscapePressed", function() box:ClearFocus(); Paint() end)
        U.OnRefresh(parent, Paint)
        Paint()
    end
    return DefaultIgnores(parent, width, w, top + #Page.spells * 62 + 8)
end

-- Spells with their own look. Drag one from the spellbook onto the card, or search for it.
local function SpellColors(parent, width, w)
    local Config, Media = R.AuraweaveConfig, R.AuraweaveMedia
    U.Section(parent, "Spell colors", 0, 0, width)
    local note = U.Text(parent, "Give a spell its own bar color. Drag it from your spellbook onto the box below, or choose it by name. The game applies this to debuffs on enemies and buffs on friends.",
        "caption", 0, 30, width)
    local top = 30 + math.max(30, note:GetStringHeight()) + 10
    local selector
    local said = U.Text(parent, "", "supporting", 0, top + 62, width)
    local function Add(entity)
        if S.reviewPrivacy or not entity or not Config.CanEdit() then return end
        local list = Config.CustomList(Config.Get("customSpells")) or {}
        for _, entry in ipairs(list) do
            for _, id in ipairs(entry.ids) do
                if id == entity.id then said:SetText("That spell is already in the list."); return end
            end
        end
        if #list >= Config.CUSTOM_LIMIT then said:SetText("The list is full. Remove one first."); return end
        local kind = "a"
        if C_Spell and C_Spell.IsSpellHarmful and C_Spell.IsSpellHarmful(entity.id) then kind = "d"
        elseif C_Spell and C_Spell.IsSpellHelpful and C_Spell.IsSpellHelpful(entity.id) then kind = "h" end
        list[#list + 1] = { ids = { entity.id }, kind = kind, theme = "custom", color = "FF3FB8FF" }
        said:SetText(Config.SetCustomList(list) and "Added. Pick its theme or color." or "That spell could not be added.")
        S.Refresh()
    end
    selector = U.Place(C.EntitySelector(parent, { ctx = w.ctx, kinds = { "spell" }, width = math.min(width, 360),
        prompt = "Drag or choose a spell", onSelect = function(entity) Add(entity); selector:SetValue(nil) end }), parent, 0, top)
    w.focus.auraweaveSpellColors = selector

    local listTop = top + 90
    local rows = {}
    local function Change(index, field, value)
        if S.reviewPrivacy then return end
        local list = Config.CustomList(Config.Get("customSpells")) or {}
        local entry = list[index]
        if not entry then return end
        if field == "remove" then table.remove(list, index)
        else
            entry[field] = value
            if field == "color" then entry.theme = "custom" end
        end
        Config.SetCustomList(list); S.Refresh()
    end
    local options = {}
    for i, theme in ipairs(Config.CUSTOM_THEMES) do options[i] = { label = theme[2], value = theme[1] } end
    local function Row(index)
        local f = C.Frame(w.ctx, "Frame", parent)
        U.Place(f, parent, 0, listTop + (index - 1) * 48, width, 40)
        f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetTexCoord(.07, .93, .07, .93)
        U.Place(f.icon, f, 0, 6, 28, 28)
        local nameWidth = math.max(80, width - 38 - 150 - 140 - 90 - 24)
        f.name = U.Text(f, "", "body", 38, 12, nameWidth)
        local x = 38 + nameWidth + 8
        f.theme = U.Place(C.Dropdown(w.ctx, f, 150, options, "custom", function(value) Change(index, "theme", value) end), f, x, 4)
        f.color = U.Place(C.ColorPicker(w.ctx, f, 140, { value = { 1, 1, 1, 1 }, alpha = false, commit = function(r, g, b)
            Change(index, "color", ("FF%02X%02X%02X"):format(r * 255 + .5, g * 255 + .5, b * 255 + .5))
        end }), f, x + 158, 4)
        U.Button(f, "Remove", x + 306, 4, 90, function() Change(index, "remove") end)
        return f
    end
    local function Paint()
        local list = Config.CustomList(Config.Get("customSpells")) or {}
        for i = 1, Config.CUSTOM_LIMIT do
            local entry = list[i]
            if entry then
                rows[i] = rows[i] or Row(i)
                local f, id = rows[i], entry.ids[1]
                f.name:SetText(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or ("Spell " .. id))
                f.icon:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or 134400)
                f.theme:SetValue(entry.theme)
                local r, g, b = Media.Color(entry.color)
                f.color:SetValue(r, g, b, 1)
                f:Show()
            elseif rows[i] then rows[i]:Hide() end
        end
    end
    U.OnRefresh(parent, Paint)
    Paint()
    return listTop + Config.CUSTOM_LIMIT * 48
end

-- A module export carries the whole design, including group overrides. It is reviewed before it is applied.
local function Transfer(parent, width, w)
    local Config = R.AuraweaveConfig
    local prepared, generation
    local function Generation() return R.Profiles and R.Profiles.Generation and R.Profiles.Generation() or 0 end
    U.Section(parent, "Export and import", 0, 0, width)
    U.Text(parent, "Design, filters and position of these bars. The enable switch is not included.", "caption", 0, 30, width)
    local G = R.SettingsWidgets
    local well = CreateFrame("ScrollFrame", nil, parent, "BackdropTemplate")
    U.Place(well, parent, 0, 62, width, 120)
    G.Well(well); well:EnableMouseWheel(true)
    local input = G.EditBox(well, width, 120)
    input:SetMultiLine(true); input:SetMaxLetters(Config.MAX_IMPORT); input:SetAutoFocus(false)
    input:SetPoint("TOPLEFT"); input:SetTextInsets(8, 8, 8, 8); input:SetJustifyH("LEFT"); input:SetJustifyV("TOP")
    input:SetFontObject("GameFontHighlightSmall"); well:SetScrollChild(input)
    well:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 24)))
    end)
    local summary = U.Text(parent, "Paste an export, then review it.", "body", 0, 236, width)
    local apply
    local function Clear(message)
        prepared, generation = nil, nil
        if apply then apply:SetEnabled(false) end
        summary:SetText(message or "Paste an export, then review it.")
    end
    input:SetScript("OnTextChanged", function(_, user) if user then Clear() end end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local bw = math.floor((width - 16) / 3)
    U.Button(parent, "Copy export", 0, 194, bw, function()
        if S.reviewPrivacy then return end
        local text, why = Config.Export()
        if not text then Clear(why); return end
        input:SetText(text); input:SetFocus(); input:HighlightText()
        Clear("Export selected. Press Ctrl+C to copy it.")
    end)
    U.Button(parent, "Review import", bw + 8, 194, bw, function()
        local data, why = Config.PreviewImport(input:GetText())
        if not data then Clear(why or "That is not an Auraweave export."); return end
        local changes = 0
        for _, group in ipairs({ "all", "helpful", "harmful" }) do
            for key in pairs(Config.DEFAULTS) do
                if group == "all" or Config.SCOPED[key] then
                    local value = data[group][key]
                    if value == nil then value = data.all[key] end
                    if value ~= Config.Get(key, group) then changes = changes + 1 end
                end
            end
        end
        prepared, generation = data, Generation()
        apply:SetEnabled(true)
        summary:SetText(("Checked. %d settings would change. Applying replaces your Auraweave settings."):format(changes))
    end)
    apply = U.Button(parent, "Apply import", 2 * (bw + 8), 194, bw, function()
        if S.reviewPrivacy then return end
        if not prepared or generation ~= Generation() then Clear("Review the import again for this profile."); return end
        local ok, why = Config.Import(prepared)
        Clear(ok and "Import applied." or why or "The import was not applied.")
        S.Refresh()
    end, "primary")
    apply:SetEnabled(false)
    parent:HookScript("OnHide", function() input:ClearFocus(); Clear() end)
    return 280
end

S.Register("auraweave", function(w)
    local Page = R.AuraweaveSettings
    local ids = {}
    for _, spell in ipairs(Page.spells) do ids[#ids + 1] = spell.id end
    U.CombatWorkspace(w, {
        previewTitle = "Aura bar sample", previewWidth = 380, preview = Preview,
        tabs = {
            { key = "overview", label = "Overview", build = Presets, groups = {
                { title = "Display", rows = { Page.master, Page.statusRow } },
                { title = "Player bars", rows = Page.sections.player,
                    description = "A second set above your own unit frame, for effects on you. Style them under Design with \"Player bars\"." },
                { title = "Style", rows = { "auraweaveScope", Page.restoreStyle },
                    description = "Presets and the design apply to all bars, or to one group." },
            } },
            { key = "appearance", label = "Design", canvas = S.CombatDesign("auraweave", w) },
            { key = "behavior", label = "Effects", build = HiddenSpells, ids = ids, groups = {
                { title = "Effects to show", rows = Page.sections.show },
                { title = "Filters and order", rows = Page.sections.filter },
                { title = "Reset", rows = { Page.restoreFilters } },
            } },
            { key = "spells", label = "Spell colors", build = SpellColors },
            { key = "visibility", label = "Position", groups = {
                { title = "Placement", rows = Page.sections.place },
                { title = "Player bar placement", rows = Page.sections.playerPlace,
                    description = "The bars above your own unit frame." },
            } },
            { key = "sharing", label = "Import & export", build = Transfer },
        },
    })
end)
