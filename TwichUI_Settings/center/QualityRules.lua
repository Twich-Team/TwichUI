-- Shared helpers for the everyday-automation workspaces (Quality*.lua), and the two that reuse the
-- collection editors (stat weights and hazard rules).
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
function H.Card(w, parent, title, width, used)
    local panel = U.Panel(parent, 0, 0, width, 40)
    local top = 8
    if title then
        U.Section(panel, title, 14, 10, width - 28)
        U.Place(C.Divider(w.ctx, panel), panel, 14, 35, width - 28, 1)
        top = 44
    end
    local card = { frame = panel, width = width, inner = width - 28 }
    local items = {}
    function card.Add(id, options)
        local row = K.rowsById[id]
        if not row or not KINDS[row.kind] then return end
        local opts = {}
        for k, v in pairs(options or {}) do opts[k] = v end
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

S.Register("hazardRules", function(w)
    U.Workspace(w, { collection = U.CollectionEditors.hazard, fallback = false })
end)
