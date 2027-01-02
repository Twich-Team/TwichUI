-- TwichUI: notification center
-- A short list of things waiting for you, kept per character until you dismiss it, and opened from its
-- data bar instrument (databars/Extras.lua). Unlike the cards (modules/Notify.lua), nothing here interrupts: an entry waits.
--
-- A notice is { key, kind, title, text, action, arg, icon }, plain saved values only; what its action does is
-- looked up in ACTIONS below. Posting a key again replaces that entry. Dismissing remembers the key with a
-- mark, so the same thing is not posted again until its source retires it or posts a different mark.
--
-- Sources: a profession cooldown that is ready (the data bar's profession source) and class training waiting
-- at your trainer (modules/Training.lua's data). Each listens only while its switch is on.
local R = TwichUI
local N = {}
R.NotificationCenter = N

local MAX = 20
local KINDS = { cooldown = "notificationCenterCooldowns", training = "notificationCenterTraining" }
local listeners = {}

local function Saved(create)
    local guid = UnitGUID and UnitGUID("player")
    if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) or type(TwichUIDB) ~= "table" then return end
    local all = TwichUIDB.notificationCenter
    if type(all) ~= "table" then
        if not create then return end
        all = {}
        TwichUIDB.notificationCenter = all
    end
    local mine = all[guid]
    if type(mine) ~= "table" then
        if not create then return end
        mine = {}
        all[guid] = mine
    end
    if type(mine.items) ~= "table" then mine.items = {} end
    if type(mine.dismissed) ~= "table" then mine.dismissed = {} end
    return mine
end

local function Enabled(kind)
    return R:Enabled("notificationCenter") and (not KINDS[kind] or R:Enabled(KINDS[kind]))
end

local function IndexOf(mine, key)
    for i, item in ipairs(mine.items) do if item.key == key then return i end end
end

local function Changed()
    for _, fn in pairs(listeners) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end
end

function N.Listen(owner, fn) listeners[owner] = fn end

-- The entries to show, newest first. Read only.
function N.List()
    local mine, out = Saved(), {}
    for _, item in ipairs(mine and mine.items or {}) do
        if Enabled(item.kind) then out[#out + 1] = item end
    end
    return out
end

function N.Count() return #N.List() end

function N.Post(notice)
    if not Enabled(notice.kind) then return false end
    local mine = Saved(true)
    if not mine then return false end
    local mark = notice.mark or true
    if mine.dismissed[notice.key] == mark then return false end
    mine.dismissed[notice.key] = nil
    local at = IndexOf(mine, notice.key)
    if at then
        local old = mine.items[at]
        if old.title == notice.title and old.text == notice.text and old.mark == mark then return false end
        table.remove(mine.items, at)
    end
    table.insert(mine.items, 1, { key = notice.key, kind = notice.kind, title = notice.title, text = notice.text,
        action = notice.action, arg = notice.arg, icon = notice.icon, mark = mark })
    while #mine.items > MAX do table.remove(mine.items) end
    Changed()
    return true
end

-- The thing is no longer true: forget the entry and that it was ever dismissed.
function N.Retire(key)
    local mine = Saved()
    if not mine then return end
    mine.dismissed[key] = nil
    local at = IndexOf(mine, key)
    if at then table.remove(mine.items, at); Changed() end
end

function N.Dismiss(key)
    local mine = Saved()
    local at = mine and IndexOf(mine, key)
    if not at then return end
    mine.dismissed[key] = mine.items[at].mark
    table.remove(mine.items, at)
    Changed()
end

function N.Clear()
    for _, item in ipairs(N.List()) do N.Dismiss(item.key) end
end

-- A made-up entry, for trying the list from Settings.
function N.Sample()
    return N.Post({ key = "sample", kind = "sample", title = "Sample notification",
        text = "Dismiss me, or leave me here to see how the list looks.", mark = GetTime() })
end

---------------------------------------------------------------------------
-- What an entry can take you to
---------------------------------------------------------------------------
local ACTIONS = {
    profession = { label = "Open profession", run = function(skill)
        local open = C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill
        if open and open(skill) then return end
        if ToggleProfessionsBook then ToggleProfessionsBook() end
    end },
    trainer = { label = "Find a trainer",
        available = function() return R.OpenSettings and R:Enabled("npcMap") end,
        run = function()
            local search = R.NpcSearchBar
            if search and search.FocusSearch and search.FocusSearch("trainer") then return end
            R:OpenSettings("npcsList")
        end },
}

function N.Action(item)
    local action = item.action and ACTIONS[item.action]
    if action and (not action.available or action.available()) then return action end
end

---------------------------------------------------------------------------
-- The list: the shared readout panel, one section for each entry
---------------------------------------------------------------------------
function N.Model(close, refresh)
    local items, sections = N.List(), {}
    for _, item in ipairs(items) do
        local section = { title = item.title, { label = item.text } }
        local action = N.Action(item)
        if action then
            section[#section + 1] = { id = "open:" .. item.key, label = action.label, run = function()
                if InCombatLockdown and InCombatLockdown() then return end
                close()
                action.run(item.arg)
            end }
        end
        section[#section + 1] = { id = "dismiss:" .. item.key, label = "Dismiss",
            run = function() N.Dismiss(item.key); refresh() end }
        sections[#sections + 1] = section
    end
    local footer = {}
    if #items > 1 then
        footer[#footer + 1] = { id = "clear", label = "Dismiss all", run = function() N.Clear(); refresh() end }
    end
    footer[#footer + 1] = { id = "settings", label = "Notification settings", run = function()
        close()
        if R.OpenSettings then R:OpenSettings("notificationCenter") end
    end }
    sections[#sections + 1] = footer
    return { title = "Notifications", pattern = "data", sections = sections,
        summary = #items == 0 and "Nothing is waiting for you." or nil }
end

local panels = setmetatable({}, { __mode = "k" })

local function PaintIcon(region, key, size)
    if not key then region:Hide(); return false end
    region:SetSize(size, size)
    region:SetTexture(key)
    region:Show()
    return true
end

function N.Toggle(ctx, anchor)
    local panel = panels[anchor]
    if panel and panel:IsShown() then panel:Close(); return end
    if InCombatLockdown and InCombatLockdown() then return end
    if not panel then
        panel = R.DesignComponents.ReadoutPanel(ctx, anchor, { width = 304, interactive = true, paintIcon = PaintIcon })
        panels[anchor] = panel
    end
    local function Close() panel:Close() end
    local function Show() panel:Open(N.Model(Close, Show)) end
    Show()
end

---------------------------------------------------------------------------
-- Sources
---------------------------------------------------------------------------
-- One entry for each profession with something ready. Unknown readings change nothing.
function N.Cooldowns(data)
    for _, skill in ipairs(data and data.learned or {}) do
        local ready, cooling = {}, false
        for _, row in ipairs(skill.cooldowns or {}) do
            if row.status == "Ready" then ready[#ready + 1] = row.name
            elseif row.status == "Cooling" then cooling = true end
        end
        local key = "cooldown:" .. skill.id
        if #ready > 0 then
            local text = ready[1] .. (#ready > 1 and " and " .. (#ready - 1) .. " more" or "")
            N.Post({ key = key, kind = "cooldown", title = skill.name .. " cooldown ready", text = text,
                action = "profession", arg = skill.id, icon = skill.icon })
        elseif cooling then N.Retire(key) end
    end
end

local function Level()
    local level = UnitLevel and UnitLevel("player")
    if type(level) == "number" and not (issecretvalue and issecretvalue(level)) then return level end
end

-- level: the level just reached, when the client has not caught up yet.
function N.Training(level)
    if not (R.Training and Enabled("training")) then return end
    level = level or Level()
    if not level then return end
    if #R.Training.ForLevel(level) == 0 then return N.Retire("training") end
    N.Post({ key = "training", kind = "training", title = "New training available",
        text = "Your class trainer has something new for you.", action = "trainer", mark = level })
end

local stopCooldowns, watching, reached
local pending
local function Check()
    if pending then return end
    pending = true
    C_Timer.After(3, function()
        pending = nil
        N.Training(reached)
        reached = nil
    end)
end
local function OnLevel(level)
    if type(level) == "number" and not (issecretvalue and issecretvalue(level)) then reached = level end
    Check()
end
-- Spells changing only matters while a training entry is up (it was just learned) or was dismissed.
local function OnSpells()
    local mine = Saved()
    if mine and (IndexOf(mine, "training") or mine.dismissed.training) then Check() end
end

function N.Refresh()
    local D = R.Databars
    if Enabled("cooldown") and D and not stopCooldowns then
        local stop, snapshot = D.SubscribeSource("professions", function(sample)
            if sample.status == "ready" then N.Cooldowns(sample.data) end
        end)
        stopCooldowns = stop
        if snapshot and snapshot.status == "ready" then N.Cooldowns(snapshot.data) end
    elseif not Enabled("cooldown") and stopCooldowns then
        stopCooldowns()
        stopCooldowns = nil
    end
    local on = Enabled("training")
    if on ~= (watching == true) then
        watching = on
        local method = on and R.On or R.Off
        method(R, "PLAYER_LEVEL_UP", OnLevel)
        method(R, "SPELLS_CHANGED", OnSpells)
        if on then Check() end
    end
    Changed()
end

R:On("PLAYER_LOGIN", N.Refresh)
