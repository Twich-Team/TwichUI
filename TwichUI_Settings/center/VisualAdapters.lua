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
        page = "markersBar", name = "Marker bar", values = shows, shared = "Size and spacing apply to every marker.",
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

local function Has(id, ...)
    id = id:lower()
    for i = 1, select("#", ...) do
        if id:find((select(i, ...)), 1, true) then return true end
    end
    return false
end
local UNKNOWN = [[Interface\Icons\INV_Misc_QuestionMark]]
local function ItemIcon(item)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
    if issecretvalue and issecretvalue(icon) then icon = nil end
    if not icon and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item) end
    return icon or UNKNOWN
end

---------------------------------------------------------------------------
-- Camping bar: what the settings choose, as an example full bar (not what is in your bags). Professions are in the
-- list at the left; clicking a button shows its profession's switches.
---------------------------------------------------------------------------
S.Register("camping", function(w)
    local CB, D = R.Camping, R.CampingData
    local groupOf, items, names = {}, {}, {}
    for _, group in ipairs(D.GROUPS) do
        local look = R.CampingProfessions and R.CampingProfessions[group.key]
        for _, object in ipairs(group.objects) do groupOf[object.item] = group.key end
        items[#items + 1] = { group.key, group.name, look and look.icon or UNKNOWN, group.name }
        names["group:" .. group.key] = group.name
    end
    items[#items + 1] = { "showFire", "Campfire", ItemIcon(D.FIRES[#D.FIRES].item), "Campfire button" }
    items[#items + 1] = { "showBag", "Sleeping bag", ItemIcon(D.SLEEPING_BAG), "Cozy Sleeping Bag" }
    local rowOf = { showFire = "campingFire", showBag = "campingBag" }

    local function Entries()
        local out = {}
        if CB.Get("showFire") then out[#out + 1] = { item = D.FIRES[#D.FIRES].item, title = "Campfire" } end
        for _, group in ipairs(D.GROUPS) do
            if CB.Get("grp_" .. group.key) then
                local chosen = {}
                for _, object in ipairs(group.objects) do
                    if CB.Get("obj_" .. object.item) then chosen[#chosen + 1] = object end
                end
                if CB.Get("best") then chosen = { chosen[#chosen] } end
                for _, object in ipairs(chosen) do
                    out[#out + 1] = { item = object.item, title = group.name .. ": " .. object.name, object = "group:" .. group.key }
                end
            end
        end
        if CB.Get("showBag") then out[#out + 1] = { item = D.SLEEPING_BAG, title = "Sleeping bag" } end
        return out
    end
    S.VisualEditor(w, {
        page = "camping", name = "Camping bar",
        objectName = function(key) return key == "background" and "Bar" or names[key] end,
        classify = function(row)
            local group = row.id:match("^campingGroup_(.+)$")
            if group then return "group:" .. group end
            local item = tonumber(row.id:match("^campingObject_(%d+)$"))
            if item and groupOf[item] then return "group:" .. groupOf[item] end
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "size", "spacing", "zoom", "perline", "layout", "opacity") then return "background" end
        end,
        library = {
            title = "On the bar", intro = "Click to add or edit.", used = "On the bar. Click to see its choices.", items = items,
            state = function(id)
                local on
                if rowOf[id] then on = CB.Get(id) else on = CB.Get("grp_" .. id) end
                return on == true, nil, true
            end,
            click = function(id, select, write)
                local row = R.SettingsKit.rowsById[rowOf[id] or "campingGroup_" .. id]
                if not row then return end
                local setting = row:GetSetting()
                if rowOf[id] then write(setting, not CB.Get(id)); return select(nil) end
                if not CB.Get("grp_" .. id) then write(setting, true) end
                select("group:" .. id)
            end,
        },
        render = function(box)
            local sample = CB.Sample(box)
            return {
                scale = function() return 1 end,
                update = function()
                    local list = Entries()
                    for _, entry in ipairs(list) do entry.icon = ItemIcon(entry.item) end
                    local fw, fh, places = sample.Update(list)
                    local parts = {}
                    for i, at in ipairs(places) do
                        parts[i] = { key = "button:" .. i, title = list[i].title, object = list[i].object or "background",
                            x = at.x, y = at.y, w = at.size, h = at.size }
                    end
                    return math.max(fw, CB.Get("size")), math.max(fh, CB.Get("size")), parts
                end,
            }
        end,
    })
end)

---------------------------------------------------------------------------
-- Sleeping bag bar: the bar part way through a rest
---------------------------------------------------------------------------
S.Register("campingRest", function(w)
    S.VisualEditor(w, {
        page = "campingRest", name = "Sleeping bag bar",
        classify = function(row)
            if Has(row.id, "border") then return "border" end
            if Has(row.id, "restback") then return "background" end
            if Has(row.id, "resticon") then return "icon" end
            if Has(row.id, "font", "outline", "text", "label", "timer") then return "words" end
            if Has(row.id, "fill", "done", "texture", "smooth", "notch") then return "fill" end
            if Has(row.id, "width", "height", "opacity") then return "background" end   -- the whole bar
        end,
        render = function(box)
            local sample = R.CampingRest.Sample(box)
            return {
                scale = function() return 1 end,
                update = function()
                    local fw, fh, left = sample.Update()
                    local parts = {}
                    if left > 0 then parts[1] = { key = "rest:icon", object = "icon", title = "Icon", x = 0, y = 0, w = fh, h = fh } end
                    local track = math.max(1, fw - left)
                    parts[#parts + 1] = { key = "rest:fill", object = "fill", title = "Progress", x = left, y = 0, w = track, h = fh }
                    parts[#parts + 1] = { key = "rest:words", object = "words", title = "Words and timer", x = left + 2, y = fh * .2,
                        w = math.max(1, track * .4), h = fh * .6 }
                    return fw, fh, parts
                end,
            }
        end,
        onHide = function() if R.CampingRest.StopMove then R.CampingRest.StopMove() end end,
    })
end)
