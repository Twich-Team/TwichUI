-- Hosted inside the existing Settings window. The same view renderer paints the floating Tracker.
local R, K = TwichUI, TwichUI.SettingsKit
local A = R.Adventure
if not (A and A.TrackerLayout and A.UI and A.Store) then return end
local L, UI, S = A.TrackerLayout, A.UI, A.Store
local D = {}
R.AdventureTrackerDesigner = D

local groupNames = { "Run information", "Activity", "Progress", "Dungeon Routes", "Quests", "Loot & rewards" }
local hostKinds = { "Painted layout", "Standard text", "Inline icons" }
local ROW_HEIGHT, ROW_STEP = 31, 34
local panel
local target, selected = "floating", nil
local drafts, demoVisible
local function CancelDrag()
    if not (panel and panel.dragging) then return end
    panel.dragging = nil
    R.MagicInventoryPage.Drag.Cancel()
    panel:UpdateDestinations()
end
local function Layout()
    if drafts then return drafts[target] end
    return L.Get(target)
end

local function Change(fn)
    local layout = L.Normalize(Layout())
    if fn(layout) == false then return false end
    if drafts then
        drafts[target] = L.Normalize(layout)
        if layout.preset == "Custom" then drafts.custom[target] = L.Normalize(layout) end
    elseif not L.Save(target, layout) then return false end
    if panel then panel:Paint() end
    return true
end

function D.Target(id)
    if id ~= "floating" and id ~= "broker" then return end
    CancelDrag()
    target, selected = id, nil
    if panel then
        panel.list:SetVerticalScroll(0)
        panel:Paint()
    end
end
function D.Preset(name)
    local layout = L.Preset(name)
    if name == "Custom" then
        if drafts then layout = drafts.custom[target] else layout = L.Custom(target) end
    end
    if not layout and name ~= "Custom" then return false end
    CancelDrag()
    selected = nil
    if panel then panel.list:SetVerticalScroll(0) end
    return Change(function(current)
        local result = layout or current
        result.preset = name
        for key, value in pairs(result) do current[key] = value end
    end)
end

local function OtherTarget()
    return target == "floating" and "broker" or "floating"
end

function D.CopyOther()
    local other = OtherTarget()
    local source = L.Normalize(drafts and drafts[other] or L.Get(other))
    if not source then return false end
    CancelDrag()
    source.preset = "Custom"
    selected = nil
    return Change(function(layout)
        for key, value in pairs(source) do layout[key] = value end
    end)
end
function D.Move(id, before, row)
    return Change(function(layout)
        if not L.Move(layout, id, before, row) then return false end
    end)
end
function D.MoveToRow(id, row)
    if type(row) ~= "number" or row % 1 ~= 0 or row < 1 or row > 4 then return false end
    return Change(function(layout)
        local _, component = L.Index(layout, id)
        if component and component.row == row then
            if row == 1 or not layout.single then return false end
            layout.single, layout.preset = false, "Custom"
            return
        end
        local before
        for _, part in ipairs(layout.items) do
            if part.row > row and part.id ~= id then before = part.id; break end
        end
        if not L.Move(layout, id, before, row) then return false end
        if row > 1 then layout.single = false end
    end)
end
local function Neighbor(layout, index, delta)
    local row = layout.items[index].row
    for i = index + delta, delta < 0 and 1 or #layout.items, delta do
        if layout.single or layout.items[i].row == row then return i end
    end
end
function D.Shift(id, delta)
    if delta ~= -1 and delta ~= 1 then return false end
    return Change(function(layout)
        local index = L.Index(layout, id)
        local neighbor = index and Neighbor(layout, index, delta)
        if not neighbor then return false end
        layout.items[index], layout.items[neighbor] = layout.items[neighbor], layout.items[index]
        layout.preset = "Custom"
    end)
end
function D.Remove(id)
    return Change(function(layout)
        local i = L.Index(layout, id)
        if not i then return false end
        table.remove(layout.items, i)
        layout.preset = "Custom"
        if selected == id then selected = nil end
    end)
end
function D.Configure(id, field, value)
    if field == "row" then
        local _, item = L.Index(Layout(), id)
        return item ~= nil and item.row ~= value and D.MoveToRow(id, value)
    end
    return Change(function(layout)
        local _, item = L.Index(layout, id)
        if not item then return false end
        item[field], layout.preset = value, "Custom"
    end)
end
function D.BeginDemo()
    if drafts then return false end
    demoVisible = target
    drafts = { floating = L.Preset("Compact"), broker = L.Preset("Minimal"), options = {}, custom = {},
        sampleStage = panel and panel.sampleStage, hostKind = panel and panel.hostKind }
    if panel then panel.sampleStage, panel.hostKind = "During run", hostKinds[1]; panel.sampleData = L.Preview() end
    D.Target("floating")
    return true
end
function D.EndDemo()
    if not drafts then return end
    local stage, hostKind = drafts.sampleStage, drafts.hostKind
    drafts = nil
    if panel then
        panel.sampleStage, panel.hostKind = stage or "During run", hostKind or hostKinds[1]
        panel.sampleData = L.Preview(panel.sampleStage)
    end
    D.Target(demoVisible or "floating")
    demoVisible = nil
end
function D.Sample(stage)
    if not panel then return false end
    for _, option in ipairs(L.SAMPLE_STAGES) do
        if stage == option then
            panel.sampleStage = stage
            panel.sampleData = L.Preview(stage)
            panel:Paint()
            return true
        end
    end
    return false
end
function D.BrokerPreview(kind)
    if not panel or target ~= "broker" then return false end
    for _, option in ipairs(hostKinds) do
        if kind == option then
            panel.hostKind = kind
            panel:Paint()
            return true
        end
    end
    return false
end
function D.Layout() return L.Normalize(Layout()) end

function D.SelectComponent(id)
    if id and not L.Index(Layout(), id) then return false end
    selected = id
    if panel then panel:Paint(true) end
    return true
end

function D.DropScroll(offset, limit, distanceFromTop, height)
    local edge = math.min(22, height / 4)
    local delta = distanceFromTop <= edge and -24 or distanceFromTop >= height - edge and 24 or 0
    return math.max(0, math.min(limit, offset + delta))
end

function D.DropPosition(distanceFromTop, offset, count)
    if count == 0 then return end
    local position = math.max(0, distanceFromTop + offset)
    local index = math.min(count, math.floor(position / ROW_STEP) + 1)
    return index, position >= (index - 1) * ROW_STEP + ROW_HEIGHT / 2
end

local function SaveOption(key, value)
    if drafts then drafts.options[key] = value else S.Set(key, value) end
    panel:Paint(true)
end
local function Option(key)
    local value = drafts and drafts.options[key]
    if value ~= nil then return value end
    return S.Get(key)
end
local function Header(parent, text, x, y, size)
    local label = UI.Text(parent, size or 17, true, UI.GOLD)
    label:SetPoint("TOPLEFT", x or 10, -(y or 10))
    label:SetText(text)
    return label
end
local function Label(parent, text, size, strong)
    local label = UI.Text(parent, size or 13, strong and "strong" or false)
    label:SetText(text)
    return label
end
local function Dock(widget, parent, x, y)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end
local function Scroll(parent, width, height)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetSize(width, height)
    local bar = scroll.ScrollBar
    if bar then
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -1, -14)
        bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", -1, 14)
    end
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(width - 16, height)
    scroll:SetScrollChild(child)
    local rail = R.SettingsMaterial.ScrollRail(scroll)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange(), scroll:GetVerticalScroll() - 38 * delta)))
    end)
    function scroll:Fit(w, h)
        self:SetWidth(w)
        local viewHeight = self:GetHeight()
        child:SetSize(w - 16, math.max(h, viewHeight))
        if rail then rail(h) end
        if bar then bar:SetShown(h > viewHeight + 1) end
        self:SetVerticalScroll(math.min(self:GetVerticalScroll(), math.max(0, h - viewHeight)))
    end
    return scroll, child
end
local function Choices(options, current, choose)
    local entries = {}
    for _, option in ipairs(options) do
        entries[#entries + 1] = { text = option, checked = current == option, action = function() choose(option) end }
    end
    return entries
end
local function Choose(parent, title, width, getter, options, setter)
    return UI.Dropdown(parent, nil, nil, width, getter, function() return Choices(options, getter(), setter) end, title)
end
local function ButtonIcon(button, art, size, x)
    local icon = button:CreateTexture(nil, "OVERLAY")
    icon:SetSize(size, size)
    icon:SetPoint("LEFT", x, 0)
    icon:SetTexture(art)
    return icon
end
local function Mark(parent, label, callback, icon)
    local item = UI.Button(parent, "", nil, nil, 200, 24, callback, "segment")
    local check = item:CreateTexture(nil, "OVERLAY")
    check:SetSize(14, 14); check:SetPoint("LEFT", 7, 0)
    check:SetTexture(UI.DONE)
    local mark = R.Look.Solid(item, "ARTWORK", { .36, .28, .17 }, .75)
    mark:SetSize(13, 13); mark:SetPoint("CENTER", check)
    if icon then
        item.picture = ButtonIcon(item, icon, 20, 26)
    end
    item.text:ClearAllPoints()
    item.text:SetPoint("LEFT", icon and 47 or 26, 0)
    item.text:SetPoint("RIGHT", -5, 0)
    item.text:SetJustifyH("LEFT")
    item:SetText(label)
    function item:Mark(on) check:SetShown(on); self:SetSelected(on) end
    return item
end

local function AppearanceOptions(p)
    local box = p.appearance
    local mapping = {
        floating = { scale = "trackerScale", opacity = "trackerOpacity",
            options = { { "trackerShown", "Show in dungeons and raids" }, { "trackerHoverOnly", "Show on mouseover" },
                { "trackerLocked", "Lock in place" } } },
        broker = { scale = "trackerBrokerScale", opacity = "trackerBrokerOpacity",
            options = { { "trackerBrokerShown", "Enable Dungeon Tracker feed" }, { "trackerBrokerOutside", "Show idle status outside runs" },
                { "trackerBrokerRich", "Rich broker details" } } },
    }
    local function Slider(text, low, high, callback)
        local label = Label(box, text)
        local slider = R.SettingsWidgets.Slider(box, 188, callback, true)
        slider:SetRange(low, high)
        return label, slider
    end
    box.opacityLabel, box.opacity = Slider("Opacity (%)", 0, 100, function(v) SaveOption(mapping[target].opacity, v) end)
    box.scaleLabel, box.scale = Slider("Scale (%)", 60, 160, function(v) SaveOption(mapping[target].scale, v / 100) end)
    box.spaceLabel, box.space = Slider("Spacing", 2, 24, function(v)
        Change(function(layout) layout.spacing, layout.preset = v, "Custom" end)
    end)
    box.align = Choose(box, "Layout alignment", 146, function() return Layout().align end, L.ALIGN, function(v)
        Change(function(layout) layout.align, layout.preset = v, "Custom" end)
    end)
    box.dir = Choose(box, "Layout flow", 146, function() return Layout().single and "Horizontal" or "Multiple rows" end,
        { "Horizontal", "Multiple rows" }, function(v)
            Change(function(layout) layout.single, layout.preset = v == "Horizontal", "Custom" end)
        end)
    box.menuHint = UI.Text(box, 12, false, UI.MUTED)
    box.menuHint:SetText("Right-click the tracker for its menu.")
    box.switches = {}
    for destination, data in pairs(mapping) do
        box.switches[destination] = {}
        for i, row in ipairs(data.options) do
            local key = row[1]
            local switch = Mark(box, row[2], function() SaveOption(key, not Option(key)) end)
            box.switches[destination][i] = { key, switch }
        end
    end
    function box:Paint(layout, width)
        local data = mapping[target]
        local controlsX = math.max(272, math.floor(width * .47))
        local flow = math.max(102, width - controlsX - 22)
        Dock(self.menuHint, self, controlsX + 5, 103)
        self.menuHint:SetShown(target == "floating")
        for i, pair in ipairs({ { self.opacityLabel, self.opacity }, { self.scaleLabel, self.scale }, { self.spaceLabel, self.space } }) do
            local y = 28 + (i - 1) * 23
            Dock(pair[1], self, 13, y + 4)
            Dock(pair[2], self, 139, y)
            pair[2]:SetWidth(controlsX - 156)
        end
        self.opacity:SetValue(Option(data.opacity)); self.scale:SetValue(math.floor(Option(data.scale) * 100 + .5))
        self.space:SetValue(layout.spacing)
        for i, control in ipairs({ self.dir, self.align }) do
            Dock(control, self, 13 + (i - 1) * 134, 99)
            control:SetWidth(127)
            control:Refresh()
        end
        for destination, options in pairs(self.switches) do
            for i, row in ipairs(options) do
                local control = row[2]
                Dock(control, self, controlsX, 27 + (i - 1) * 23)
                control:SetWidth(flow)
                control:SetShown(target == destination)
                control:Mark(Option(row[1]))
            end
        end
        return Option(data.opacity), Option(data.scale)
    end
end

local function DragPart(p, button, getID, fromPreview)
    local drag = R.MagicInventoryPage and R.MagicInventoryPage.Drag
    if not drag then return end
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function()
        local id = getID()
        if not id then return end
        local nextScroll = 0
        local insertion = {}
        local function Find()
            if p.sample:IsShown() then
                for otherID, hit in pairs(p.sampleHits) do
                    if otherID ~= id and hit:IsVisible() and hit:IsMouseOver() then
                        local layout = Layout()
                        local index, part = L.Index(layout, otherID)
                        if not part then return end
                        local x = GetCursorPosition()
                        local after = x / hit:GetEffectiveScale() > hit:GetLeft() + hit:GetWidth() / 2
                        local nextPart = layout.items[index + 1]
                        insertion.before = otherID
                        if after then insertion.before = nextPart and nextPart.id end
                        insertion.part, insertion.preview = part, true
                        insertion.dropLine = hit.dropLine
                        hit.dropLine:ClearAllPoints()
                        hit.dropLine:SetPoint(after and "TOPRIGHT" or "TOPLEFT")
                        hit.dropLine:SetPoint(after and "BOTTOMRIGHT" or "BOTTOMLEFT")
                        return insertion
                    end
                end
            end
            if p.add:IsMouseOver() then return p.add end
            for _, destination in ipairs(p.destinations) do
                if destination:IsMouseOver() then return destination end
            end
            if not p.list:IsMouseOver() or p.list.ScrollBar and p.list.ScrollBar:IsMouseOver() then return end
            local _, y = GetCursorPosition()
            local top = p.list:GetTop()
            if not top or not y then return end
            local distance = top - y / p.list:GetEffectiveScale()
            local offset = p.list:GetVerticalScroll()
            local now = GetTime()
            if p.dragging and now >= nextScroll then
                local scroll = D.DropScroll(offset, p.list:GetVerticalScrollRange(), distance, p.list:GetHeight())
                if scroll ~= offset then p.list:SetVerticalScroll(scroll); offset = scroll end
                nextScroll = now + .09
            end
            if p.partCount == 0 then return p.add end
            local index, after = D.DropPosition(distance, offset, p.partCount)
            local row = index and p.rows[index]
            if row then
                local edge = after and "BOTTOMLEFT" or "TOPLEFT"
                row.dropLine:ClearAllPoints()
                row.dropLine:SetPoint(edge, row, edge, 1, after and -1 or 0)
                local following = p.rows[after and index + 1 or index]
                insertion.dropLine, insertion.part, insertion.preview = row.dropLine, row.part, false
                insertion.before = following and following.part and following.part.id
                return insertion
            end
        end
        drag.Start({ src = id, label = L.BY_ID[id][2], find = Find,
            hover = function(row)
                if p.drop then p.drop:SetAlpha(0) end
                p.drop = row and row.dropLine
                if p.drop then p.drop:SetAlpha(1) end
            end,
            drop = function(id, drop) p:DropComponent(id, drop) end,
            cancel = function()
                p.dragging = nil
                p:UpdateDestinations()
            end,
        })
        p.dragging = button
        for _, destination in ipairs(p.destinations) do destination:SetEnabled(true) end
    end)
    button:SetScript("OnDragStop", function()
        if p.dragging ~= button then return end
        p.dragging = nil
        drag.Stop()
        p:UpdateDestinations()
    end)
    if not fromPreview then
        UI.Tip(button, "Drag component", "Drop on the preview to arrange the tracker, or on a numbered row to move between rows.")
    end
end

local function Build()
    if panel then return panel end
    local p = CreateFrame("Frame", nil, UIParent)
    panel = p
    p:SetSize(770, 434)
    Header(p, "Tracker layout", 1, 8, 17)
    local surfaces = { "In-game tracker", "Data Broker" }
    p.target = Choose(p, "Edit tracker surface", 190,
        function() return target == "floating" and surfaces[1] or surfaces[2] end,
        surfaces, function(v) D.Target(v == surfaces[1] and "floating" or "broker") end)
    p.target:SetPoint("TOPRIGHT", -2, -2)
    UI.Tip(p.target, "Tracker surface", "The floating in-game tracker and data feed each have their own layout.")

    p.preview = UI.Panel(p, "chestnut")
    Header(p.preview, "Preview", 10, 10)
    p.preview.hint = Label(p.preview, "Click to edit. Drag to rearrange.", 13)
    p.preview.hint:SetTextColor(unpack(UI.MUTED))
    p.preview.empty = Label(p.preview, "Add a component to start your layout.", 13)
    p.preview.empty:SetTextColor(unpack(UI.MUTED))
    p.preset = Choose(p.preview, "Tracker presets", 146, function() return Layout().preset end, L.PRESETS, D.Preset)
    p.copy = UI.Button(p.preview, "Copy", nil, nil, 48, 26, function(self)
        local from = OtherTarget() == "broker" and "Data Broker" or "In-Game Tracker"
        UI.Menu(self, "Copy into this layout", { { text = "Copy from " .. from, action = D.CopyOther } }, 210)
    end, "segment")
    p.copy:SetPoint("TOPRIGHT", -10, -5)
    UI.Tip(p.copy, "Copy from the other target", "Copies the components, order and layout. Each target keeps its own scale, opacity and visibility.")
    p.preset:SetPoint("RIGHT", p.copy, "LEFT", -6, 0)
    p.sampleBox = CreateFrame("Frame", nil, p.preview)
    p.sampleBox.face = R.CraftLook.PanelFace(p.sampleBox, "walnut")
    p.sampleBox.custom = CreateFrame("Frame", nil, p.sampleBox, "BackdropTemplate")
    p.sampleBox.custom:SetAllPoints()
    p.sampleStage = "During run"
    p.sampleData = L.Preview(p.sampleStage)
    p.stage = Choose(p.preview, "Sample run stage", 145, function() return p.sampleStage end, L.SAMPLE_STAGES, D.Sample)
    Dock(p.stage, p.preview, 10, 35)
    UI.Tip(p.stage, "Sample run stage", "Preview the start, the middle, or the completed run with isolated demonstration data.")
    p.sample = L.View(p.sampleBox, nil, function(fs)
        if target == "floating" and A.Tracker.StyleSampleText then
            A.Tracker.StyleSampleText(fs)
        elseif fs.twichColor then
            fs:SetTextColor(unpack(fs.twichColor))
            fs.twichColor = nil
        end
    end)
    p.sample:SetPoint("CENTER")
    p.sampleHits = {}
    p.hostKind = hostKinds[1]
    p.hostView = Choose(p.preview, "Data Broker preview", 124, function() return p.hostKind end, hostKinds, D.BrokerPreview)
    p.hostView:SetPoint("TOPRIGHT", -10, -35)
    UI.Tip(p.hostView, "Data Broker preview", "Standard text works in ordinary hosts. Inline icons and painted layouts require compatible hosts.")
    p.samplePlainFrame = CreateFrame("Frame", nil, p.sampleBox)
    p.samplePlainFrame:SetPoint("CENTER")
    p.samplePlain = UI.Text(p.samplePlainFrame, 14, false, UI.IVORY, true)
    p.samplePlain:SetPoint("CENTER"); p.samplePlain:SetJustifyV("MIDDLE")

    p.builder = UI.Panel(p, "espresso")
    p.builderTitle = Header(p.builder, "Components")
    p.list, p.listBody = Scroll(p.builder, 300, 205)
    Dock(p.list, p.builder, 9, 35)
    p.rows = {}
    p.destinations = {}
    for i = 1, 4 do
        local number = i
        local destination = UI.Button(p.builder, "Row " .. number, nil, nil, 60, 26, function()
            if selected then D.MoveToRow(selected, number) end
        end, "segment")
        destination.rowNumber = number
        destination.dropLine = UI.Rule(destination, 4, 0, 60)
        destination.dropLine:SetColorTexture(.94, .65, .24, 1)
        destination.dropLine:SetHeight(2)
        destination.dropLine:SetAlpha(0)
        UI.Tip(destination, "Layout row " .. number, "Drop a component here, or select a component and click to move it.")
        p.destinations[i] = destination
    end
    function p:UpdateDestinations()
        local layout = Layout()
        local _, current = L.Index(layout, selected)
        for i, destination in ipairs(self.destinations) do
            destination:SetEnabled(current ~= nil or self.dragging ~= nil)
            destination:SetSelected(current ~= nil and i == (layout.single and 1 or current.row))
        end
    end
    function p:DropComponent(id, drop)
        if drop.rowNumber then
            local moved = D.MoveToRow(id, drop.rowNumber)
            if moved then
                local index = L.Index(Layout(), id)
                self.list:SetVerticalScroll(math.min((index - 1) * ROW_STEP, self.list:GetVerticalScrollRange()))
            end
            return moved
        end
        local layout = Layout()
        local _, current = L.Index(layout, id)
        local row = layout.single and (current and current.row or 1) or (drop.part and drop.part.row)
        local moved
        if drop.preview and drop.part then
            moved = Change(function(nextLayout)
                local changed = L.Move(nextLayout, id, drop.before, row)
                local _, part = L.Index(nextLayout, id)
                local alignment = drop.part.align or nextLayout.align
                if part and (part.align or nextLayout.align) ~= alignment then
                    part.align, nextLayout.preset = alignment, "Custom"
                    changed = true
                end
                if not changed then return false end
            end)
        else
            moved = D.Move(id, drop.before, row)
        end
        if moved and drop == self.add then self.list:SetVerticalScroll(self.list:GetVerticalScrollRange()) end
        return moved
    end
    p.add = UI.Button(p.builder, "+  Add component", nil, nil, 280, 28, function(self)
        local layout, entries = Layout(), {}
        for _, part in ipairs(L.COMPONENTS) do
            local id = part[1]
            if not L.Index(layout, id) then
                entries[#entries + 1] = { text = part[2], action = function() D.Move(id) end }
            end
        end
        if #entries > 0 then UI.Menu(self, "Components", entries, 205) end
    end, "segment")
    p.add.dropLine = UI.Rule(p.add, 3, 0, 230)
    p.add.dropLine:SetColorTexture(.94, .65, .24, 1)
    p.add.dropLine:SetAlpha(0)
    local function BuilderRow(i)
        local row = UI.Button(p.listBody, "", nil, nil, 290, ROW_HEIGHT, function()
            selected = p.rows[i].part.id
            p:Paint(true)
        end, "segment")
        row.text:Hide()
        row.icon = row:CreateTexture(nil, "OVERLAY")
        row.icon:SetSize(24, 24); row.icon:SetPoint("LEFT", 34, 0)
        row.name = Label(row, "", 14, true); row.name:SetPoint("LEFT", 66, 0); row.name:SetWordWrap(false)
        row.rowLabel = Label(row, "", 12); row.rowLabel:SetTextColor(unpack(UI.GOLD))
        row.rowLabel:SetJustifyH("RIGHT"); row.rowLabel:SetWidth(40)
        row.grip = UI.Button(row, "", nil, nil, 26, 28, function() selected = row.part.id; p:Paint(true) end, "segment")
        row.grip:SetPoint("LEFT", 4, 0)
        for dot = 1, 6 do
            local pip = R.Look.Solid(row.grip, "OVERLAY", UI.MUTED, .9)
            pip:SetSize(2, 2); pip:SetPoint("CENTER", (dot - 1) % 2 * 5 - 2.5, 5 - math.floor((dot - 1) / 2) * 5)
        end
        DragPart(p, row.grip, function() return row.part and row.part.id end)
        row.remove = UI.Button(row, "×", nil, nil, 25, 26, function() D.Remove(row.part.id) end, "segment")
        UI.Tip(row.remove, "Remove component")
        row.remove:SetPoint("RIGHT", -3, 0)
        row.rowLabel:SetPoint("RIGHT", row.remove, "LEFT", -7, 0)
        row.dropLine = UI.Rule(row, 1, 0, 270); row.dropLine:SetHeight(2); row.dropLine:SetAlpha(0)
        row.dropLine:SetColorTexture(.94, .65, .24, 1)
        p.rows[i] = row
        return row
    end

    p.library = UI.Panel(p, "espresso")
    Header(p.library, "Component library")
    local libraryScroll, libraryBody = Scroll(p.library, 245, 333)
    Dock(libraryScroll, p.library, 9, 35)
    p.libraryList = libraryScroll
    p.groups, p.libraryItems = {}, {}
    for _, group in ipairs(groupNames) do
        local section = Label(libraryBody, group, 13, true)
        section:SetTextColor(unpack(UI.GOLD))
        p.groups[group] = section
    end
    local function LibraryItem(part)
        local id = part[1]
        local line = Mark(libraryBody, part[2], function()
            if L.Index(Layout(), id) then D.Remove(id) else D.Move(id) end
        end, part[4])
        DragPart(p, line, function() return id end)
        p.libraryItems[id] = line
        return line
    end

    p.editor = UI.Panel(p, "espresso")
    p.editor:SetFrameLevel(p.builder:GetFrameLevel() + 12)
    p.editor.title = Header(p.editor, "Component", 36, 10)
    local editor = p.editor
    editor.title:SetMaxLines(2)
    editor.titleIcon = ButtonIcon(editor, UI.Art("tracker", 24), 23, 9)
    editor.titleIcon:ClearAllPoints(); editor.titleIcon:SetPoint("TOPLEFT", 9, -7)
    editor:EnableMouse(true)
    editor.close = UI.Button(editor, "×", nil, nil, 27, 25, function()
        selected = nil
        p:Paint(true)
    end, "segment")
    editor.close:SetPoint("TOPRIGHT", -8, -5)
    UI.Tip(editor.close, "Close component editor")
    local function Part() local _, part = L.Index(Layout(), selected); return part end
    editor.row = Choose(editor, "Component row", 88, function() return Part() and "Row " .. Part().row or "Row 1" end,
        { "Row 1", "Row 2", "Row 3", "Row 4" }, function(v) D.Configure(selected, "row", tonumber(v:sub(-1))) end)
    editor.size = Choose(editor, "Component size", 88, function() return Part() and Part().size .. "%" or "100%" end,
        { "75%", "90%", "100%", "115%", "125%", "140%" }, function(v) D.Configure(selected, "size", tonumber(v:sub(1, -2))) end)
    editor.count = Choose(editor, "Portrait count", 88, function() return Part() and Part().count .. " portraits" or "5 portraits" end,
        { "1 portraits", "2 portraits", "3 portraits", "4 portraits", "5 portraits", "6 portraits", "7 portraits" },
        function(v) D.Configure(selected, "count", tonumber(v:sub(1, 1))) end)
    editor.alignLabel = Label(editor, "Alignment", 13, true)
    editor.align = Choose(editor, "Component alignment", 88, function()
        return Part() and (Part().align or Layout().align) or "Left"
    end, L.ALIGN, function(v) D.Configure(selected, "align", v) end)
    editor.remove = UI.Button(editor, "Remove from layout", nil, nil, 150, 26, function() D.Remove(selected) end, "segment")
    editor.rowLabel = Label(editor, "Layout row", 13, true)
    editor.scaleLabel = Label(editor, "Component scale", 13, true)
    editor.label = Mark(editor, "Label", function() D.Configure(selected, "label", not Part().label) end)
    editor.icon = Mark(editor, "Icon", function() D.Configure(selected, "icon", not Part().icon) end)
    editor.visible = Mark(editor, "Visible", function() D.Configure(selected, "visible", not Part().visible) end)
    editor.up = UI.Button(editor, "Earlier", nil, nil, 84, 26, function() D.Shift(selected, -1) end, "segment")
    editor.down = UI.Button(editor, "Later", nil, nil, 84, 26, function() D.Shift(selected, 1) end, "segment")
    UI.Tip(editor.up, "Move earlier", "Reorder within the current row.")
    UI.Tip(editor.down, "Move later", "Reorder within the current row.")
    p.appearance = UI.Panel(p, "espresso")
    Header(p.appearance, "Layout and visibility")
    AppearanceOptions(p)

    function p:Paint(reuseSample)
        local layout = Layout()
        self.partCount = #layout.items
        local width = self:GetWidth()
        if width < 500 then return end
        self.paintWidth, self.paintHeight = width, self:GetHeight()
        local left = math.floor(width - math.max(208, math.min(270, width * .31)) - 9)
        local libraryW = width - left - 9
        self.target:Refresh()
        local textPreview = target == "broker" and self.hostKind ~= hostKinds[1]
        local rich = textPreview and self.hostKind == hostKinds[3] and Option("trackerBrokerRich")
        self.hostView:SetShown(target == "broker"); self.hostView:Refresh()
        self.sample:SetShown(not textPreview); self.samplePlain:SetShown(textPreview)
        if not reuseSample or not self.sampleW or textPreview and self.sampleRich ~= rich then
            self.sampleRich = rich
            if textPreview then
                self.samplePlain:SetWidth(left - 40)
                self.samplePlain:SetHeight(0)
                self.samplePlain:SetText(A.Broker.TrackerText(layout, self.sampleData, rich))
                self.sampleW, self.sampleH = self.samplePlain:GetWidth(), self.samplePlain:GetStringHeight() + 7
            else
                self.sampleW, self.sampleH = self.sample:Paint(layout, self.sampleData, left - 34)
            end
        end
        -- Selecting a displayed component opens the same inspector as its builder row.
        for id, component in pairs(self.sample.parts) do
            local hit = self.sampleHits[id]
            if not hit then
                hit = CreateFrame("Button", nil, component)
                hit:SetAllPoints(component); hit:SetFrameLevel(component:GetFrameLevel() + 5)
                R.SettingsMaterial.MaterialHover(hit)
                hit.selection = R.SettingsCraft.Sheet(hit, "hover-rim", { layer = "OVERLAY", corner = 3 })
                hit:SetScript("OnClick", function()
                    D.SelectComponent(id)
                end)
                hit.dropLine = R.Look.Solid(hit, "OVERLAY", UI.GOLD, 1)
                hit.dropLine:SetWidth(2)
                hit.dropLine:SetAlpha(0)
                DragPart(self, hit, function() return id end, true)
                UI.Tip(hit, L.BY_ID[id][2], "Click to edit, or drag before or after another component.")
                self.sampleHits[id] = hit
            end
            hit.selection:SetShown(selected == id)
            hit:SetShown(not textPreview and component:IsShown())
        end
        self.preset:Refresh()
        self.stage:Refresh()
        local appearanceY = math.max(376, self:GetHeight() - 132)
        local opacity, scale = self.appearance:Paint(layout, width)
        self.preset:SetWidth(left < 460 and 92 or 146)
        local previewTop = 70
        Dock(self.stage, self.preview, 10, 36)
        self.hostView:ClearAllPoints()
        self.hostView:SetPoint("TOPRIGHT", -10, -36)
        self.stage:SetWidth(left < 350 and 128 or 145)
        self.hostView:SetWidth(left < 350 and 112 or 124)
        local padding = target == "floating" and S.Get("trackerPadding") or 6
        local fullW, fullH = self.sampleW + padding * 2, self.sampleH + padding * 2
        local previewLimit = math.min(180, math.max(64, appearanceY - 196 - previewTop - 32))
        local fit = math.min(textPreview and 1 or scale, (left - 24) / math.max(1, fullW), previewLimit / math.max(1, fullH))
        local previewH = math.max(170, math.ceil(fullH * fit) + previewTop + 32)
        previewH = math.min(previewH, appearanceY - 196)
        self.preview:SetSize(left, previewH); Dock(self.preview, self, 0, 43)
        self.sampleBox:ClearAllPoints()
        self.sampleBox:SetPoint("CENTER", self.preview, "TOPLEFT", left / 2, -(previewH + previewTop - 25) / 2)
        self.sampleBox:SetSize(math.max(16, fullW * fit), math.max(12, fullH * fit))
        local custom = target == "floating" and S.Get("trackerCustomLook") and A.Tracker.Look
        self.sampleBox.custom:SetShown(custom ~= nil and custom ~= false)
        if custom then custom.Apply(self.sampleBox.custom) end
        L.Backdrop(self.sampleBox.face, custom and 0 or textPreview and 1 or opacity / 100)
        self.sample:SetScale(fit)
        self.samplePlainFrame:SetSize(self.sampleW, self.sampleH)
        self.samplePlainFrame:SetScale(fit)
        self.samplePlain:SetHeight(self.sampleH)
        self.preview.empty:ClearAllPoints()
        self.preview.empty:SetPoint("CENTER", self.sampleBox)
        self.preview.empty:SetShown(not textPreview and self.sampleW <= 1)
        self.preview.hint:ClearAllPoints()
        self.preview.hint:SetPoint("BOTTOMLEFT", 10, 9)
        self.preview.hint:SetWidth(left - 20)
        self.preview.hint:SetText(textPreview and "Choose Painted layout to edit components visually." or "Click to edit. Drag to rearrange.")
        local buildY = 51 + previewH
        local builderH = appearanceY - buildY - 7
        self.builder:SetSize(left, builderH); Dock(self.builder, self, 0, buildY)
        local headingSpace = math.ceil(self.builderTitle:GetStringWidth()) + 23
        self.builderTitle:SetShown(left >= 335)
        if left < 335 then headingSpace = 0 end
        local destinationW = math.max(36, math.min(70, math.floor((left - headingSpace - 27) / 4)))
        for i, destination in ipairs(self.destinations) do
            Dock(destination, self.builder, left - 9 - (5 - i) * destinationW - (4 - i) * 6, 5)
            destination:SetWidth(destinationW)
            destination.dropLine:SetWidth(destinationW - 8)
        end
        self:UpdateDestinations()
        self.list:SetHeight(math.max(42, builderH - 68))
        Dock(self.add, self.builder, 9, builderH - 32); self.add:SetWidth(left - 18)
        self.add.dropLine:SetWidth(left - 24)
        for i = 1, math.max(#self.rows, #layout.items) do
            local part = layout.items[i]
            local row = self.rows[i] or BuilderRow(i)
            row.part = part
            row:SetShown(part ~= nil)
            if part then
                row:SetWidth(left - 36)
                Dock(row, self.listBody, 0, (i - 1) * ROW_STEP)
                row:SetSelected(part.id == selected)
                if row.iconPart ~= part.id then
                    row.iconPart = part.id
                    if part.id == "portraits" and self.sampleData.bosses[1].boss then
                        UI.EncounterPortrait(row.icon, self.sampleData.bosses[1].boss, self.sampleData.instance)
                    else
                        row.icon:SetTexture(L.BY_ID[part.id][4])
                    end
                end
                local name = L.BY_ID[part.id][2]
                if part.id == "portraits" then name = name .. " (" .. part.count .. ")" end
                row.name:SetText(name)
                row.rowLabel:SetText("Row " .. part.row)
                row.rowLabel:SetShown(not layout.single and left >= 300)
                row.name:SetWidth(math.max(30, left - (row.rowLabel:IsShown() and 166 or 116)))
                row.name:SetAlpha(part.visible and 1 or .55)
                row.dropLine:SetWidth(left - 38)
            end
        end
        self.list:Fit(left - 18, #layout.items * ROW_STEP)
        self.library:SetSize(libraryW, appearanceY - 50); Dock(self.library, self, left + 9, 43)
        self.libraryList:SetHeight(appearanceY - 92)
        for _, item in pairs(self.libraryItems) do item:Hide() end
        local y = 0
        for _, group in ipairs(groupNames) do
            local button = self.groups[group]
            button:SetText(group)
            button:SetWidth(libraryW - 25); Dock(button, libraryBody, 0, y)
            y = y + 23
            for _, spec in ipairs(L.COMPONENTS) do
                if spec[3] == group then
                    local item = self.libraryItems[spec[1]] or LibraryItem(spec)
                    item:Show()
                    item:SetWidth(libraryW - 31); Dock(item, libraryBody, 3, y)
                    item:Mark(L.Index(layout, spec[1]) ~= nil)
                    y = y + 26
                end
            end
            y = y + 8
        end
        self.libraryList:Fit(libraryW - 15, y)
        local index, current = L.Index(layout, selected)
        self.library:SetShown(current == nil)
        self.editor:SetSize(libraryW, appearanceY - 50); Dock(self.editor, self, left + 9, 43)
        self.editor:SetShown(current ~= nil)
        self.editor.title:SetWidth(libraryW - 76)
        self.editor.title:SetText(current and L.BY_ID[current.id][2] or "")
        editor.titleIcon:SetTexture(current and L.BY_ID[current.id][4] or nil)
        editor.up:SetEnabled(current ~= nil and Neighbor(layout, index, -1) ~= nil)
        editor.down:SetEnabled(current ~= nil and Neighbor(layout, index, 1) ~= nil)
        local column = math.floor((libraryW - 28) / 2)
        Dock(editor.rowLabel, editor, 10, 40)
        Dock(editor.scaleLabel, editor, 16 + column, 40)
        for i, b in ipairs({ editor.row, editor.size, editor.count, editor.up, editor.down }) do
            local x = (i == 2 or i == 5) and 16 + column or 10
            local y = i <= 2 and 57 or i == 3 and 126 or 214
            Dock(b, self.editor, x, y)
            b:SetWidth(i == 3 and libraryW - 20 or column)
            b:SetShown(current ~= nil and (i ~= 3 or current.id == "portraits"))
            if b.Refresh then b:Refresh() end
        end
        for i, row in ipairs({ { editor.label, "label" }, { editor.icon, "icon" }, { editor.visible, "visible" } }) do
            local b = row[1]
            local x = i == 2 and 16 + column or 10
            Dock(b, self.editor, x, i == 3 and 181 or 153); b:SetWidth(column)
            local id = current and current.id
            local iconOrLabel = id and id ~= "name" and id ~= "emblem" and id ~= "portraits" and id ~= "bar" and id ~= "route" and id ~= "map"
            b:SetShown(current ~= nil and (row[2] == "visible" or iconOrLabel))
            if current then b:Mark(current[row[2]]) end
        end
        Dock(editor.alignLabel, editor, 10, 88)
        Dock(editor.align, editor, 10, 103)
        editor.align:SetWidth(libraryW - 20)
        editor.align:Refresh()
        Dock(editor.remove, editor, 10, 248)
        editor.remove:SetWidth(libraryW - 20)
        self.appearance:SetSize(width, 128); Dock(self.appearance, self, 0, appearanceY)
    end

    p:SetScript("OnSizeChanged", function(self, w, h)
        if self:IsVisible() and (self.paintWidth ~= w or self.paintHeight ~= h) then self:Paint() end
    end)
    p:SetScript("OnShow", function() p:Paint() end)
    p:SetScript("OnHide", CancelDrag)
    return p
end

function D.Frame() return Build() end

local function Height()
    local settings = R.SettingsUI and R.SettingsUI.Frame()
    -- Scroll the outer Settings area at compact heights instead of collapsing the builder to one row.
    return settings and math.max(530, math.min(710, settings:GetHeight() - 248)) or 530
end

K.Page({
    key = "adventureTracker", name = "Dungeon Tracker", icon = "navigation", group = "journey", order = 63, compact = true,
    description = "Arrange the in-game tracker and the Dungeon Tracker data feed.",
    keywords = "dungeon tracker layout designer drag components boss portraits run stats presets opacity scale broker data dungeon routes route guide tank assist",
    host = D.Frame, hostHeight = Height, layoutOnHeightChange = true, hidePageReset = true,
})
