-- The Action Bars workspace: button trims, arrangements and the bar designer. Every
-- picture is the gameplay renderer (actionbars/Look.lua) on cells of its own: nothing here can cast, bind or move an action.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Write(change)
    if S.reviewPrivacy or not R.Profiles.Available() then return end
    change()
    S.Refresh()
end

-- A sample bar on a surface, scaled down to fit, never up.
local function Mini(parent, id, overrides)
    local holder = CreateFrame("Frame", nil, parent)
    local sample = R.ActionBarLook.Sample(holder, id, true)
    function holder.Draw(width, height, scene)
        local A = R.ActionBars
        local v = A.Trim(id, A.Values(id))
        for key, value in pairs(overrides or {}) do v[key] = value end
        local w, h = sample:Update(v, scene)
        holder:SetSize(w, h)
        holder:SetScale(math.min(1, width / w, height / h))
    end
    return holder
end

---------------------------------------------------------------------------
-- Overview: ready-made the button trims and arrangements
---------------------------------------------------------------------------
-- The proposed positions, drawn in the same proportions as the player's screen.
local function Map(ctx, parent, width, height, plan)
    local A = R.ActionBars
    local screen = U.Panel(parent, 0, 0, width, height, "worked_iron")
    local show = C.ScreenMap(ctx, screen)
    return screen, function()
        local blocks = {}
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        local scale = math.min(width / sw, height / sh)
        for _, bar in ipairs(A.ArrangementPreview(plan, sw, sh)) do
            blocks[#blocks + 1] = { bar.x * scale, bar.y * scale, math.max(2, bar.width * scale), math.max(2, bar.height * scale) }
        end
        show(blocks)
    end
end

local function Tiles(parent, y, width, tall, across, list, inUse, choose, draw)
    local each = math.floor((width - 12 * (across - 1)) / across)
    for i, entry in ipairs(list) do
        local column, row = (i - 1) % across, math.floor((i - 1) / across)
        local tile = U.Tile(parent, column * (each + 12), y + row * (tall + 10), each, tall, entry.name, entry.note, nil,
            function() choose(entry.id, entry) end, function() return inUse() == entry.id end)
        draw(tile, entry, each)
    end
    return y + math.ceil(#list / across) * (tall + 10)
end

local function Overview(parent, width, w)
    local A = R.ActionBars
    U.Section(parent, "Look", 0, 0, width)
    U.Text(parent, "The trim around every button. A bar with a trim of its own in the Bar Designer keeps it.", "supporting", 0, 28, width)
    local function ApplyStyle(id) Write(function() A.ApplyStyle(id) end) end
    local y = Tiles(parent, 52, width, 152, 3, A.STYLES, A.StyleInUse, ApplyStyle, function(tile, style, each)
        local values = { buttons = 3, perLine = 3, spacing = 8, size = 60, opacity = 100, plate = "none" }
        for key, value in pairs(style.values) do values[key] = value end
        local mini = Mini(tile, "bar1", values)
        mini:SetPoint("BOTTOM", 0, 14)
        U.OnRefresh(w, function() mini.Draw(each - 28, 62) end)
    end)
    y = y + 14
    U.Section(parent, "Arrangement", 0, y, width)
    local undo = U.Button(parent, "Undo arrangement", width - 140, y - 1, 140, function()
        if A.CanUndoArrangement() then
            Write(function()
                local ok, why = R.LayoutStudio.Undo()
                if not ok then R.Print(why == "combat" and "Undo the arrangement outside combat." or "Finish editing the layout before undoing.") end
            end)
        end
    end)
    U.OnRefresh(w, function() undo:SetEnabled(A.CanUndoArrangement()) end)
    U.Text(parent, "Choose a preview to review its bar positions before applying.", "supporting", 0, y + 28, width)
    local function Arrange(id, plan)
        local bars = A.ArrangementPreview(plan)
        local text = ("Apply %s and place %d action %s as shown? You can restore the previous arrangement with Undo."):format(
            plan.name, #bars, #bars == 1 and "bar" or "bars")
        U.Confirm(w, text, function()
            Write(function()
                local ok, why = A.Arrange(id)
                if not ok then R.Print(why == "combat" and "Apply the arrangement outside combat." or "Finish editing the layout before applying an arrangement.") end
            end)
        end, { title = plan.name, accept = "Apply" })
    end
    y = Tiles(parent, y + 52, width, 170, 2, A.ARRANGEMENTS, A.ArrangementInUse, Arrange, function(tile, plan)
        local screen, draw = Map(w.ctx, tile, 152, 86, plan)
        screen:ClearAllPoints(); screen:SetPoint("BOTTOM", 0, 12)
        U.OnRefresh(w, draw)
    end)
    return y
end

local function Beside(parent, width, height, w)
    local A = R.ActionBars
    U.Text(parent, "The main bar with these settings.", "supporting", 0, 0, width)
    local surface = U.Panel(parent, 0, 44, width, 210, "worked_iron")
    local scene = "idle"
    local main = Mini(surface, "bar1", { buttons = 12, perLine = 6 })
    main:SetPoint("CENTER")
    local choices = {}
    for i, entry in ipairs(R.ActionBarLook.SCENES) do choices[i] = { value = entry[1], label = entry[2] } end
    local pick = C.Dropdown(w.ctx, parent, width, choices, scene, function(value) scene = value; main.Draw(width - 40, 170, scene) end)
    U.Place(pick, parent, 0, 264)
    U.OnRefresh(w, function()
        main.Draw(width - 40, 170, scene)
    end)
end

---------------------------------------------------------------------------
-- Bar designer
---------------------------------------------------------------------------
local NAMES = { icon = "Buttons", cooldown = "Cooldowns", proc = "Procs", key = "Key", count = "Count", name = "Macro name", background = "Behind the bar" }
-- what a word processor keeps in its toolbar; the rest stays beside the canvas
local TOOL = { font = "text", outline = "text" }
for _, label in ipairs({ "key", "count", "name" }) do TOOL[label .. "Font"], TOOL[label .. "Outline"] = "text", "text" end
local QUICK = { "size", "spacing" }

function S.CombatBuilders.actionBars(pane, height)
    local A, Page, L = R.ActionBars, R.ActionBarSettings, R.ActionBarLook
    local scene = "idle"
    local socket = R.DesignTheme.Asset("Gameplay/icon_socket_antique_brass")
    local items, enabled = { { A.SHARED, "Shared look", socket, "Shared look" } }, {}
    for _, bar in ipairs(A.BARS) do
        items[#items + 1] = { bar.id, bar.name, L.First(bar.id) or socket, bar.name }
        enabled["enabled:" .. bar.id] = { GetValue = function() return A.Get(bar.id, "enabled") end,
            SetValue = function(_, value) A.Set(bar.id, "enabled", value) end }
    end
    local function Shared() return Page.bar == A.SHARED end
    pane.setScene = function(key) scene = key end   -- for captures
    local quick = {}
    for i, key in ipairs(QUICK) do quick[i] = { Page.Id(key), key == "size" and "Size" or "Space" } end
    S.VisualEditor(pane, {
        page = "actionBars", name = "Action bars", whole = "Whole bar", height = height - 62, single = true, values = enabled,
        margins = { 60, 60 }, maxFit = 2, keepTools = true, toolTitles = { text = "Font" },
        include = function(row) return Page.objects[row.id] ~= nil end,
        classify = function(row) return Page.objects[row.id] end,
        headings = function(row) return Page.headings[row.id] end,
        tool = function(row) return TOOL[Page.keys[row.id]] or false end,
        objectName = function(key)
            if key == "whole" then return Shared() and "Shared look" or A.byId[Page.bar].name end
            return NAMES[key]
        end,
        surfaceNote = "Drawn behind every button of the bar.",
        partNote = "These settings apply to every button of the bar.",
        parts = { { "icon", "Buttons" }, { "cooldown", "Cooldowns" }, { "proc", "Procs" }, { "key", "Key" }, { "count", "Count" }, { "name", "Macro name" } },
        quick = { whole = quick },
        onSelect = function(_, element) if element ~= nil then Page.bar = element end end,
        scenarios = { list = L.SCENES, get = function() return scene end, set = function(key) scene = key end },
        elements = {
            title = "Bars", intro = "Click a bar to edit it.", used = "In use. Click to edit it.", items = items,
            addLabel = "Turn on", removeLabel = "Turn off",
            name = function(id) return id == A.SHARED and "Shared look" or A.byId[id].name end,
            object = function() return "whole" end,
            current = function() return Page.bar end,
            state = function(id)
                if id == A.SHARED then return true, "Every bar uses this look, except where a bar has its own.", true end
                if not A.Shown(id) then return false, "Off. Click to turn it on.", false end
                local own = A.Overrides(id)
                local note = own == 0 and "Uses the shared look." or own == 1 and "Has 1 look setting of its own." or ("Has " .. own .. " look settings of its own.")
                if A.byId[id].kind == "stance" then note = "For stances, forms and auras. " .. note end
                if A.byId[id].kind == "pet" then note = "Shown while you have a pet. " .. note end
                return true, note, true
            end,
            add = function(id) A.Set(id, "enabled", "on") end,
            remove = function(id) A.Set(id, "enabled", "off") end,
            removable = function(id) return id ~= A.SHARED and id ~= "bar1" end,
        },
        render = function(box)
            local sample = L.Sample(box, "bar1", true)
            return { update = function()
                local id = Shared() and "bar1" or Page.bar
                -- the shared look on a bar of plain shape, so nothing a bar has of its own is mistaken for it
                local v = A.Values(Page.bar)
                sample:SetBar(id)
                local w, h = sample:Update(v, scene)
                local parts = {}
                for n = 1, v.buttons do
                    local x, y = A.Cell(n, v)
                    local cell = sample.cells[n]
                    local cooling = cell.cooldown:IsShown()
                    parts[#parts + 1] = { key = "button:" .. n, object = cooling and "cooldown" or "icon",
                        title = cooling and "Cooldowns" or "Buttons", x = x, y = -y, w = v.size, h = v.size }
                    -- the labels are small: each is a part on the first buttons that show one
                    for _, label in ipairs({ { "key", cell.HotKey }, { "count", cell.Count }, { "name", cell.Name } }) do
                        local region = label[2]
                        if region:IsShown() and (region:GetText() or "") ~= "" then
                            local corner = v[label[1] .. "Corner"]
                            local tall = math.max(10, region:GetStringHeight() or 10)
                            local wide = math.min(v.size, math.max(10, region:GetStringWidth() or 10))
                            local px = corner:find("LEFT") and 3 or corner:find("RIGHT") and v.size - wide - 3 or (v.size - wide) / 2
                            local py = corner:find("TOP") and 3 or corner:find("BOTTOM") and v.size - tall - 3 or (v.size - tall) / 2
                            parts[#parts + 1] = { key = label[1] .. ":" .. n, object = label[1], title = NAMES[label[1]], level = 16,
                                x = x + px, y = -y + py, w = wide, h = tall }
                        end
                    end
                end
                return w, h, parts
            end }
        end,
    })
    -- going back to the shared look is one click, offered only for a bar that has left it
    local back = U.Button(pane, "Use the shared look", 208, height + 32, 190, function()
        Write(function() A.UseShared(Page.bar) end)
    end, "secondary", 28)
    -- what one reset takes with it is said on the button: this bar, or the look they share
    local reset = U.Button(pane, "", 406, height + 32, 220, function()
        local id = Page.bar
        local text = Shared() and "Put the look every bar shares back to how it shipped? A bar's own look, its shape and your keys stay."
            or ("Put the look and shape of %s back to how they shipped? Its place, your spells and keys stay."):format(A.byId[id].name)
        R.Interact.Confirm("TWICHUI_ACTION_BAR_RESET", text, function() Write(function() A.Reset(id) end) end, { accept = "Reset" })
    end, "secondary", 28)
    U.OnRefresh(pane, function()
        back:SetShown(not Shared() and A.Overrides(Page.bar) > 0)
        reset:SetLabel(Shared() and "Reset the shared look" or "Reset this bar")
    end)
end

S.Register("actionBars", function(w)
    local Page = R.ActionBarSettings
    U.CombatWorkspace(w, {
        previewTitle = "", previewWidth = 340, height = 716, preview = Beside,
        tabs = {
            { key = "overview", label = "Overview", build = Overview, buildFirst = true, groups = {
                { title = "Position, keys and reset", rows = { Page.move, Page.bind, Page.adopt, Page.reset } },
            } },
            { key = "appearance", label = "Bar Designer", canvas = S.CombatDesign("actionBars", w) },
            { key = "spellcraft", label = "Spellcraft", full = true, build = S.SpellcraftWorkshop },
        },
    })
end)
