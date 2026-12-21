-- TwichUI settings: semantic preview elements (V2.5 shared visual configuration contract).
-- A preview part is named by a stable id (feature.part, optionally with a scope and instance), never by a frame.
-- An element lists the page and setting ids that configure it, so a click on the part reveals its settings, a
-- hover on a setting highlights its part, and the accessible component list reaches the same route.
-- Descriptions and a selection only: no frames, no timers, no writes to any setting or saved data.
--
--   E.Register(id, { label, page, settings = { settingId, ... }, group (list heading), scope, order, available() })
--   E.Get(id) / E.List(page) / E.ForSetting(settingId)
--   E.Select(id) -> true when it routed; E.Selected(page); E.Hover(id) / E.Unhover(); E.Hovered()
--   E.OnSelect(fn) / E.OnHover(fn): subscribers (the window, previews); returns a function that removes it
--   E.Bind(frame, id): makes a preview frame click-selectable and hover-highlighting (adds scripts only)

local R = TwichUI
local E = { defs = {}, byPage = {}, bySetting = {}, selected = {}, selectSubs = {}, hoverSubs = {} }
R.SettingsElements = E

function E.Register(id, def)
    assert(type(id) == "string" and id ~= "" and type(def) == "table" and type(def.page) == "string", "an element needs an id and a page")
    local old = E.defs[id]
    if old then
        for _, setting in ipairs(old.settings or {}) do
            local list = E.bySetting[setting]
            for i = #(list or {}), 1, -1 do if list[i] == id then table.remove(list, i) end end
        end
    else
        local list = E.byPage[def.page] or {}
        E.byPage[def.page] = list
        list[#list + 1] = id
    end
    def.id = id
    def.label = def.label or id
    def.settings = def.settings or {}
    E.defs[id] = def
    for _, setting in ipairs(def.settings) do
        local list = E.bySetting[setting] or {}
        E.bySetting[setting] = list
        list[#list + 1] = id
    end
end

function E.Get(id) return id and E.defs[id] or nil end

local function Available(def)
    if not def.available then return true end
    local ok, v = pcall(def.available)
    return ok and v and true or false
end

-- The accessible component list for a page: every available part, hidden-in-preview ones included.
function E.List(page)
    local out = {}
    for _, id in ipairs(E.byPage[page] or {}) do
        local def = E.defs[id]
        if Available(def) then out[#out + 1] = def end
    end
    table.sort(out, function(a, b)
        if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
        return a.label < b.label
    end)
    return out
end

function E.ForSetting(setting)
    local out = {}
    for _, id in ipairs(E.bySetting[setting] or {}) do out[#out + 1] = id end
    return out
end

local function Fire(subs, ...)
    for _, fn in pairs(subs) do
        local ok, err = pcall(fn, ...)
        if not ok and R.Fault then R.Fault("settings element", err) end
    end
end

local nextSub = 0
local function Subscribe(subs, fn)
    nextSub = nextSub + 1
    local key = nextSub
    subs[key] = fn
    return function() subs[key] = nil end
end
function E.OnSelect(fn) return Subscribe(E.selectSubs, fn) end
function E.OnHover(fn) return Subscribe(E.hoverSubs, fn) end

-- Routes to the element's first setting through the window; never changes scope, profile or any value.
function E.Select(id)
    local def = E.defs[id]
    if not def or not Available(def) then return false end
    E.selected[def.page] = id
    local UI = R.SettingsUI
    if UI and UI.Navigate then UI.Navigate(def.page, def.settings[1]) end
    Fire(E.selectSubs, id, def)
    return true
end

function E.Selected(page) return E.selected[page] end

function E.Hover(id)
    if E.hovered == id then return end
    E.hovered = id
    Fire(E.hoverSubs, id, id and E.defs[id] or nil)
end
function E.Unhover() E.Hover(nil) end
function E.Hovered() return E.hovered end

-- Makes a frame in a preview a part. Only scripts are set: clicking selects, pointing highlights.
function E.Bind(frame, id)
    frame.twichuiElement = id
    frame:EnableMouse(true)
    frame:SetScript("OnMouseUp", function() E.Select(id) end)
    frame:SetScript("OnEnter", function() E.Hover(id) end)
    frame:SetScript("OnLeave", function() E.Unhover() end)
end

-- Forgets the selection (profile switch or window close); nothing else is touched.
function E.Reset()
    E.selected = {}
    E.hovered = nil
end

-- Builds clickable regions over parts of a drawn preview, plus one outline that follows the hovered part.
--   stage: the preview's frame; parts: { { id = elementId, region = frame or fontstring } }
-- Regions only read the parts' positions; they hold no state and are reused when called again with the same stage.
function E.BindParts(stage, parts)
    stage.elementHits = stage.elementHits or {}
    if not stage.elementOutline and stage.CreateTexture and CreateFrame then
        local o = CreateFrame("Frame", nil, stage, "BackdropTemplate")
        o:EnableMouse(false)
        o:SetFrameLevel((stage:GetFrameLevel() or 0) + 20)
        local t = o:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints(o)
        t:SetColorTexture(0.76, 0.63, 0.41, 0.18)   -- selection accent #C3A16A, restrained
        o:Hide()
        stage.elementOutline = o
        E.OnHover(function(id)
            local hit = id and stage.elementHits[id]
            if hit and stage:IsVisible() then
                o:ClearAllPoints(); o:SetPoint("TOPLEFT", hit, "TOPLEFT", -2, 2); o:SetPoint("BOTTOMRIGHT", hit, "BOTTOMRIGHT", 2, -2)
                o:Show()
            else o:Hide() end
        end)
    end
    for _, part in ipairs(parts) do
        local hit = stage.elementHits[part.id]
        if not hit then
            hit = CreateFrame("Button", nil, stage)
            hit:SetFrameLevel((stage:GetFrameLevel() or 0) + 10)
            E.Bind(hit, part.id)
            stage.elementHits[part.id] = hit
        end
        hit:ClearAllPoints()
        hit:SetPoint("TOPLEFT", part.region, "TOPLEFT", 0, 0)
        hit:SetPoint("BOTTOMRIGHT", part.region, "BOTTOMRIGHT", 0, 0)
        hit:Show()
    end
end

-- The accessible component list as a dropdown: `host` is the frame it sits on, `page` the page key. Picking a part
-- is the same route as clicking it. Returns the dropdown; call picker:Sync() when the page redraws to show the
-- part now selected. Writes nothing.
function E.PartPicker(host, page, width)
    local Wg = R.SettingsWidgets
    local dd = Wg.Dropdown(host, width or 150, function(value)
        if value ~= "" then E.Select(value) end
    end)
    dd:SetChoices(function()
        local list = {}
        for _, def in ipairs(E.List(page)) do list[#list + 1] = { def.id, def.label } end
        return list
    end)
    function dd:Sync()
        local picked = E.Selected(page)
        local def = picked and E.Get(picked)
        self:SetValue(picked or "", def and def.label or "Choose a part")
    end
    if R.Interact then
        R.Interact.Tip(dd, "Parts of the sample", "Pick a part of the sample to go to its settings. This is the same route as clicking the part, for keyboard use or when a part is not shown.")
    end
    return dd
end
