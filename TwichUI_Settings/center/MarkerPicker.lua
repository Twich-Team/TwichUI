-- One illustrated picker for "which kinds of marker show". Each tile is the marker's own artwork, its name and
-- whether it is on; the whole tile toggles the feature's existing setting. A feature passes its sections:
--   { label, items = { { row = settings row id, art = texture path, label, tip }, ... }, extra = row id }
-- and lists the same ids in its workspace's `claimed`, so they are not drawn a second time as switches.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local TILE, GAP = 58, 8

function U.MarkerPicker(parent, width, w, sections)
    local columns = width >= 900 and 4 or width >= 620 and 2 or 1
    local each = math.floor((width - (columns - 1) * GAP) / columns)
    local y = 0
    local function Set(item, on)
        local row = K.rowsById[item.row]
        local setting = row and row:GetSetting()
        if setting and row:Enabled() and not S.reviewPrivacy then setting:SetValue(on) end
    end
    for _, section in ipairs(sections) do
        local items = section.items
        -- a short set shares one row instead of leaving a hole in a grid
        local columns = (#items <= 3 and width >= 560) and #items or columns
        local each = math.floor((width - (columns - 1) * GAP) / columns)
        U.Section(parent, section.label, 0, y + 4, width - 200)
        for i, bulk in ipairs({ { section.states and "All on" or "Show all", true }, { section.states and "All off" or "Hide all", false } }) do
            local button = U.Button(parent, bulk[1], width - 188 + (i - 1) * 96, y, 92, function()
                for _, item in ipairs(items) do Set(item, bulk[2]) end
                w:Refresh()
            end, "secondary", 28)
            U.OnRefresh(parent, function()
                local row = K.rowsById[items[1].row]
                button:SetEnabled(row ~= nil and row:Enabled())
            end)
        end
        y = y + 36
        for i, item in ipairs(items) do
            local row = K.rowsById[item.row]
            local x = ((i - 1) % columns) * (each + GAP)
            local top = y + math.floor((i - 1) / columns) * (TILE + GAP)
            local function On()
                local setting = row and row:GetSetting()
                return setting ~= nil and setting:GetValue() == true
            end
            local tile = U.QuietCard(parent, x, top, each, TILE, function()
                Set(item, not On())
                w:Refresh()
            end)
            local mark = C.Art(w.ctx, tile, "Controls/checkmark", "OVERLAY")
            mark:SetSize(16, 16); mark:SetPoint("TOPRIGHT", -9, -9)
            local art = tile:CreateTexture(nil, "ARTWORK")
            art:SetTexture(item.art); U.Place(art, tile, 10, 8, 42, 42)
            local name = U.Text(tile, item.label, "controlLabel", 60, 10, each - 94)
            name:SetWordWrap(false)
            local state = U.Text(tile, "", "muted", 60, 32, each - 94)
            R.Interact.Tip(tile, item.label, item.tip or "Click to show or hide these on the map.")
            U.OnRefresh(parent, function()
                local on, can = On(), row ~= nil and row:Enabled()
                tile:SetEnabled(can)
                tile:SetSelected(on)
                mark:SetShown(on); mark:SetVertexColor(w.ctx:Color("accentText"))
                -- chosen keeps its colour even while the whole feature is off; only an unchosen one greys
                art:SetDesaturated(not on)
                art:SetAlpha(on and (can and 1 or .75) or .62)
                name:SetAlpha(can and 1 or .5)
                state:SetText(on and (section.states or {})[1] or on and "Shown" or (section.states or {})[2] or "Hidden")
            end)
            w.focus[item.row] = tile
        end
        y = y + math.ceil(#items / columns) * (TILE + GAP)
        if section.extra then
            local field, height = U.Field(parent, section.extra, 0, y, math.min(width, 460))
            if field then
                local top = y
                U.OnRefresh(parent, function() U.Place(field, parent, 0, top) end)
                y = y + height + GAP
            end
        end
        y = y + 10
    end
    parent:SetHeight(y)
    return y
end
