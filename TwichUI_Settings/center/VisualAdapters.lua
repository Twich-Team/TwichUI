-- Adapters that put a feature's own rendering on the lightweight Canvas (VisualEditor.lua). Loaded after the
-- pages they replace, so each registration here is the one the Settings Center opens.
local R = TwichUI
local S = R.SettingsCenter

---------------------------------------------------------------------------
-- Marker bar: the bar as the game draws it, without the secure buttons. Nothing here can mark anything.
---------------------------------------------------------------------------
S.Register("markersBar", function(w)
    local M, B = R.Markers, R.MarkerBar
    local REMOVE = [[Interface\Buttons\UI-GroupLoot-Pass-Up]]
    local function Part(id)
        return id == 0 and "Remove button" or M.Name("target", id)
    end
    -- the Remove button has its own registered row; the eight ticks are the bar's saved switches
    local shows = {}
    for id = 1, M.COUNT do
        shows["show" .. id] = { GetValue = function() return B.Get("show" .. id) end, SetValue = function(_, on) B.Set("show" .. id, on) end }
    end
    local function Saved(id)
        if id ~= 0 then return shows["show" .. id] end
        local row = R.SettingsKit.rowsById.markerBarRemove
        return row and row:GetSetting()
    end
    local items = {}
    for id = 1, M.COUNT do items[#items + 1] = { id, M.Name("target", id), M.Texture("target", id), M.Name("target", id) } end
    items[#items + 1] = { 0, "Remove button", REMOVE, "Remove button" }

    S.VisualEditor(w, {
        page = "markersBar", name = "Marker bar", values = shows,
        classify = function(row)
            local id = row.id:lower()
            if id:find("iconsize", 1, true) or id:find("spacing", 1, true) or id:find("scale", 1, true) then return "layout" end
        end,
        render = function(box)
            local sample = B.Sample(box)
            return {
                scale = function() return B.Get("scale") / 100 end,
                update = function()
                    local fw, fh = sample.Update()
                    local size, gap, parts = B.Get("iconSize"), B.Get("spacing"), {}
                    local pad = (fh - size) / 2
                    for i, id in ipairs(B.Items()) do
                        parts[#parts + 1] = { key = "marker:" .. id, title = Part(id),
                            x = pad + (i - 1) * (size + gap), y = pad, w = size, h = size }
                    end
                    return math.max(fw, size + pad * 2), fh, parts
                end,
            }
        end,
        library = {
            title = "Markers", intro = "Click to put one on the bar.", used = "On the bar. Click to select it.", items = items,
            state = function(id)
                local on = id == 0 and B.Get("remove") or id ~= 0 and B.Get("show" .. id)
                return on == true, nil, true
            end,
            click = function(id, select, write)
                local on = id == 0 and B.Get("remove") or id ~= 0 and B.Get("show" .. id)
                if on then return select("marker:" .. id) end
                local setting = Saved(id)
                if setting then write(setting, true) end
            end,
        },
        partMenu = function(key, write)
            local id = tonumber(key:match("^marker:(%d+)$"))
            local setting = id and Saved(id)
            if not setting then return {} end
            return { { label = "Take off the bar", destructive = true, action = function() write(setting, false) end } }
        end,
        onHide = function() if B.ShowPreview then B.ShowPreview(false) end end,
    })
end)
