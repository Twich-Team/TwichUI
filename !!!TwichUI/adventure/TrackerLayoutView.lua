local R, A = TwichUI, TwichUI.Adventure
local UI, L = A.UI, A.TrackerLayout

local function Part(parent, id, actions)
    local entry = CreateFrame("Frame", nil, parent)
    local spec = L.BY_ID[id]
    entry:EnableMouse(true)
    entry.text = UI.Text(entry, id == "name" and 19 or 13, id == "name")
    entry.text:SetWordWrap(false)
    entry.icon = entry:CreateTexture(nil, "ARTWORK")
    entry.icon:SetTexture(spec[4])
    entry.icon:SetPoint("LEFT")
    if id ~= "bar" and id ~= "portraits" and id ~= "route" and id ~= "map" then
        UI.Tip(entry, spec[2], function() return entry.text:GetText() end)
    end
    if id == "bar" then
        entry.bar = UI.Progress(entry, 112, 8)
        entry.bar:SetPoint("LEFT")
        UI.Tip(entry, function() return entry.value end, "Required encounters defeated.")
    elseif id == "route" then
        entry.note = UI.Text(entry, 12, false, UI.MUTED, true)
        entry.note:SetPoint("TOPLEFT", 0, actions and -24 or -19)
        entry.note:SetMaxLines(2)
        UI.Tip(entry, function() return entry.text:GetText() end, function() return entry.note:GetText() end)
        if actions then
            entry.back = UI.Button(entry, "<", nil, nil, 25, 23, function() actions.step(-1) end)
            entry.next = UI.Button(entry, ">", nil, nil, 25, 23, function() actions.step(1) end)
            entry.map = UI.Button(entry, "Map", nil, nil, 42, 23, actions.map)
            entry.map:SetPoint("TOPRIGHT", 0, 1)
            entry.next:SetPoint("RIGHT", entry.map, "LEFT", -3, 0)
            entry.back:SetPoint("RIGHT", entry.next, "LEFT", -3, 0)
        end
    elseif id == "map" then
        -- The addon's map art as a button: shows or hides the popped-out map for this dungeon. A gold bar under it says it is open.
        entry.button = UI.IconButton(entry, "", 30, function() if actions and actions.toggleMap then actions.toggleMap() end end)
        UI.Icon(entry.button.icon, "mapsNavigation", 30); UI.Icon(entry.button.hl, "mapsNavigation", 30)
        entry.button:SetPoint("LEFT")
        entry.lit = entry:CreateTexture(nil, "OVERLAY")
        entry.lit:SetColorTexture(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 1)
        entry.lit:SetHeight(2); entry.lit:SetPoint("BOTTOMLEFT", entry.button, "BOTTOMLEFT", 3, -1)
        entry.lit:SetPoint("BOTTOMRIGHT", entry.button, "BOTTOMRIGHT", -3, -1)
        UI.Tip(entry.button, function() return entry.open and "Hide dungeon map" or "Show dungeon map" end,
            "The popped-out map for this dungeon.")
    elseif id == "portraits" then
        entry.medals = {}
        for i = 1, 7 do
            local tile = UI.Panel(entry, "espresso")
            tile.portrait = tile:CreateTexture(nil, "ARTWORK")
            tile.portrait:SetPoint("TOPLEFT", 3, -3)
            tile.portrait:SetPoint("BOTTOMRIGHT", -3, 3)
            tile.fallback = tile:CreateTexture(nil, "ARTWORK")
            tile.fallback:SetSize(19, 19)
            tile.fallback:SetPoint("CENTER")
            UI.Icon(tile.fallback, "targetArt", 19)
            tile.defeat = tile:CreateTexture(nil, "OVERLAY")
            tile.defeat:SetPoint("CENTER")
            tile.defeat:SetTexture(R.PATH .. [[media\guides\status-failed.tga]])
            tile.defeat:SetVertexColor(1, .65, .64)
            tile.defeat:SetAlpha(.76)
            tile:EnableMouse(true)
            UI.Tip(tile, function() return tile.boss and tile.boss.name end, function()
                return tile.defeated and "Defeated" or "Encounter pending"
            end)
            entry.medals[i] = tile
        end
        entry.more = UI.Button(entry, "", nil, nil, 33, 26, actions and actions.bosses)
        UI.Tip(entry.more, "More encounters", "See the full encounter list in Adventure Journal.")
    end
    if actions and actions.context then
        actions.context(entry)
        if entry.medals then
            for _, tile in ipairs(entry.medals) do actions.context(tile) end
            actions.context(entry.more)
        elseif entry.button then
            actions.context(entry.button)
        elseif entry.back then
            for _, button in ipairs({ entry.back, entry.next, entry.map }) do actions.context(button) end
        end
    end
    return entry
end

local function Portraits(entry, data, part, size)
    local n = math.min(#data.bosses, part.count)
    local step = math.floor(34 * size + .5)
    for i, tile in ipairs(entry.medals) do
        local row = data.bosses[i]
        tile:SetShown(i <= n)
        if i <= n then
            tile.boss, tile.defeated = row.boss, row.kill
            local source = UI.EncounterPortrait(tile.portrait, row.boss, data.instance)
            tile.portrait:SetShown(source ~= "placeholder")
            tile.fallback:SetShown(source == "placeholder")
            tile.portrait:SetDesaturated(row.kill and true or false)
            if tile.portrait.SetDesaturation then tile.portrait:SetDesaturation(row.kill and .24 or 0) end
            tile.defeat:SetSize(step - 7, step - 7)
            tile.defeat:SetShown(row.kill and true or false)
            tile:ClearAllPoints()
            tile:SetPoint("LEFT", (i - 1) * (step + 3), 0)
            tile:SetSize(step, step)
        end
    end
    local extra = #data.bosses - n
    entry.more:SetShown(extra > 0)
    if extra > 0 then
        entry.more:ClearAllPoints()
        entry.more:SetPoint("LEFT", n * (step + 3), 0)
        entry.more:SetText("+" .. extra)
    end
    return n * (step + 3) + (extra > 0 and 35 or 0), step
end

local function PaintPart(entry, part, data, maxWidth, styleText)
    local id, scale = part.id, part.size / 100
    local value = L.Value(id, data)
    if id == "portraits" and #data.bosses == 0 or id ~= "emblem" and not value then return 0, 0 end
    if id == "emblem" then
        entry.icon:Show()
        entry.icon:SetSize(27 * scale, 27 * scale)
        return 27 * scale, 28 * scale
    end
    if id == "map" then
        entry.icon:Hide(); entry.text:Hide()
        entry.open = data.mapOpen and true or false
        entry.lit:SetShown(entry.open)
        entry.button.icon:SetAlpha(entry.open and 1 or .8)
        local w = math.floor(30 * scale)
        entry.button:SetSize(w, w)
        return w, math.max(26, w + 2)
    end
    entry.text:Show()
    entry.icon:SetShown(part.icon and id ~= "portraits" and id ~= "bar" and id ~= "route")
    local iconSize = entry.icon:IsShown() and math.floor(18 * scale) or 0
    entry.icon:SetSize(math.max(iconSize, 1), math.max(iconSize, 1))
    if id == "portraits" then return Portraits(entry, data, part, scale) end
    if id == "bar" then
        local w = math.floor(114 * scale)
        entry.bar:SetSize(w, 8 * scale)
        entry.bar:SetValue(data.required > 0 and data.killed / data.required or 0,
            data.required > 0 and data.killed >= data.required and UI.GREEN or UI.GOLD)
        entry.value = value
        return w, math.max(20, 22 * scale)
    end
    R.CraftLook.Font(entry.text, math.floor((id == "name" and 18 or 13) * scale), id == "name")
    if styleText then styleText(entry.text) end
    entry.text:SetText((part.label and id ~= "name" and L.BY_ID[id][2] .. " " or "") .. tostring(value))
    entry.text:ClearAllPoints()
    if id == "route" then
        local controls = entry.map and 104 or 0
        if styleText then R.CraftLook.Font(entry.note, 12, false); styleText(entry.note) end
        entry.note:SetText(data.routeNote or "")
        local w = math.min(maxWidth, math.max(290,
            math.min(415, entry.note:GetUnboundedStringWidth() / 2 + 40),
            math.min(445, entry.text:GetUnboundedStringWidth() + controls + 4)))
        local tw = math.max(1, w - controls)
        entry.text:SetPoint("TOPLEFT")
        entry.text:SetWidth(tw)
        entry.note:SetWidth(w)
        if entry.map then
            entry.back:SetEnabled(data.routeIndex > 1)
            entry.next:SetEnabled(data.routeIndex < data.routeTotal)
        end
        return w, math.max(39, (entry.map and 27 or 23) + entry.note:GetStringHeight())
    end
    local offset = iconSize > 0 and iconSize + 4 or 0
    entry.text:SetPoint("LEFT", offset, 0)
    -- The cap grows with the text, and a little slack covers the client measuring a scaled
    -- string slightly narrower than it draws it (which cut the dungeon name short).
    local w = math.min(((id == "name" or id == "nextBoss") and 234 or 184) * math.max(1, scale),
        math.ceil(entry.text:GetUnboundedStringWidth() * 1.04) + 4)
    if id == "time" then w = math.max(w, math.ceil(54 * scale)) end
    entry.text:SetWidth(w)
    return w + offset, math.max(23, 24 * scale, styleText and entry.text:GetStringHeight() + 4 or 0)
end

function L.View(parent, actions, styleText)
    local view = CreateFrame("Frame", nil, parent)
    view.parts = {}
    function view:Paint(layout, data, maxWidth)
        local rows, measured = L.Rows(layout), {}
        local width, y = 1, 0
        for _, entry in pairs(self.parts) do entry:Hide() end
        for i = 1, 4 do
            local row = rows[i]
            if row then
                local groups = { Left = { w = 0 }, Center = { w = 0 }, Right = { w = 0 } }
                local total, height = 0, 0
                for _, part in ipairs(row) do
                    local id = part.id
                    local entry = self.parts[id] or Part(self, id, actions)
                    self.parts[id] = entry
                    local w, h = PaintPart(entry, part, data, maxWidth, styleText)
                    if w > 0 then
                        entry:SetSize(w, h)
                        entry:Show()
                        local group = groups[part.align or layout.align]
                        group[#group + 1] = entry
                        group.w = group.w + w + layout.spacing
                        total, height = total + w + layout.spacing, math.max(height, h)
                    end
                end
                if total > 0 then
                    width = math.max(width, total - layout.spacing)
                    measured[#measured + 1] = { groups = groups, height = height }
                end
            end
        end
        for _, row in ipairs(measured) do
            local left, center, right = row.groups.Left, row.groups.Center, row.groups.Right
            local rightX = width - math.max(0, right.w - layout.spacing)
            local middleWidth = math.max(0, center.w - layout.spacing)
            local centerX = math.max(left.w, math.min(rightX - middleWidth, (width - middleWidth) * .5))
            for i, group in ipairs({ left, center, right }) do
                local x = i == 1 and 0 or i == 2 and centerX or rightX
                for _, entry in ipairs(group) do
                    entry:ClearAllPoints()
                    entry:SetPoint("TOPLEFT", x, -y - (row.height - entry:GetHeight()) * .5)
                    x = x + entry:GetWidth() + layout.spacing
                end
            end
            y = y + row.height + layout.spacing
        end
        self:SetSize(width, math.max(1, y - layout.spacing))
        return width, self:GetHeight()
    end
    function view:SetElapsed(value)
        local entry = self.parts.time
        if not (entry and entry:IsShown()) then return end
        local current = entry.text:GetText()
        local prefix = current and current:match("^(.-)%d[%d:]+$") or ""
        entry.text:SetText(prefix .. value)
    end
    return view
end
