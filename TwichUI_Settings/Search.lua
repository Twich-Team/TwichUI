-- TwichUI Settings: search across every page
-- Reads the pages' descriptions (Kit.lua), never their frames: searching builds no page. The index is made once,
-- the first time something is searched for, and holds each page, section and setting with the words that find
-- it: its label, its page and section, a few other words players use for it, and its tooltip (a match only in
-- the tooltip ranks below the rest). The query is plain text: no patterns, nothing evaluated.

local R = TwichUI
local K = R.SettingsKit
local Perf = R.Perf
local Search = {}
R.SettingsSearch = Search

Search.LIMIT = 60
Search.SEP = "  \194\183  "   -- a middle dot between a page and its section

-- Other words for things, by row id (a setting's name) or page key.
local ALIASES = {
    classPortrait = "portrait portraits character player target avatar",
    targetArt = "target portrait frame artwork",
    healerWatch = "healing healer health hp mana party preview",
    executeRange = "execute enemy health hp nameplate",
    echoesOfFaith = "prayer of mending pom priest",
    arrival = "zone text banner title",
    arrivalReducedMotion = "animation motion",
    friendLogin = "battle.net bnet toast popup online",
    friendLoginChime = "sound volume",
    pinsSound = "volume chime",
    mapPings = "ping pings alert world map group party raid",
    pinsPingGesture = "ctrl alt click shortcut key modifier",
    pinsPingSound = "volume chime",
    pinsPingReduced = "animation motion accessibility",
    pinsWayAlso = "tomtom waypointui /way",
    pinsMinimap = "minimap",
    foodDrinkUnlock = "move position anchor /unlock",
    navigationUnlockMode = "move position anchor /unlock ellesmere mover",
    qolQuickKeybind = "keybind bindings hotkey game menu escape",
    qolGroupFinderZones = "group finder lfg looking for group listing zone location where nearby leader invite",
    qolHerbSparkles = "gather gathering herbalism herb herbs plant plants node nodes sparkle sparkles loot",
    qolOreSparkles = "gather gathering mining mine mineral ore vein veins node nodes sparkle sparkles loot",
    qolHideErrors = "error errors red text message messages hide quiet mute not enough rage mana out of range spell not ready ui errors frame",
    qolHideErrorsKeep = "important bags full inventory quest log exceptions",
    qolHideErrorSpeech = "voice speech spoken say i can't do that yet mute sound audio",
    qolSummons = "summon portal warlock meeting stone auto accept teleport",
    qolSummonsFrom = "trust who friends guild group strangers",
    qolSummonsWait = "delay how long countdown",
    qolResurrect = "res rez revive auto accept",
    qolResurrectCombat = "battle res brez combat rez",
    qolReleasePvP = "auto release spirit ghost graveyard bg pvp",
    qolReleaseWait = "delay how long",
    qolDuels = "block refuse auto decline duel spam",
    qolDuelsFrom = "exceptions allow friends guild",
    qolDuelsToDeath = "lethal death duel",
    qolInvites = "party group invite invitation auto accept join friends guild",
    qolDeclineInvites = "block refuse auto decline party group invite invitation spam",
    qolDeclineInvitesFrom = "exceptions allow friends guild",
    qolInvitesFrom = "trust who friends guild only",
    mageTravel = "teleport portal",
    mageConjure = "water bread conjure",
    mageSell = "vendor merchant junk",
    mageSellMode = "junk ellesmere bags mark sell marker",
    quietLogin = "chat spam login messages",
    media = "fonts sounds libsharedmedia lsm",
    chronicleClock = "24-hour 12-hour time clock",
    gearBagStyle = "icon marker",
    shareTransport = "whisper direct transport",
    restedxpArrowShape = "arrow pointer",
    welcomeBack = "login bookmark",
}

local function Plain(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower())
end

local function Clean(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s%s+.*$", ""))
end

-- A result's one line about what it is: a feature card's own sentence for the card and the settings in it, else
-- the first sentence of the row's description. nil when there is none.
local function FirstSentence(text)
    if type(text) ~= "string" or text == "" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*$", "")
    return text:match("^(.-[%.!?])%s") or text
end
local function Describe(row, tip)
    local card = row.card and row or row.primaryOf or row.ruleOf
    if card then return card.card.what end
    return FirstSentence(tip)
end

local index

-- Builds the index (once). Only ever called after the pages are described.
function Search.Build()
    if index then return index end
    local pt = Perf.on and Perf.Start("settings.search.index")
    index = {}
    local groupLabel = {}
    for _, group in ipairs(K.GROUPS) do groupLabel[group.key] = group.label end
    local order = 0
    local function Add(entry)
        order = order + 1
        entry.order = order
        entry.labelLow = Plain(entry.label)
        entry.aliasLow = Plain(entry.aliases)
        entry.hay = Plain(table.concat({ entry.label, entry.context or "", entry.words or "" }, " "))
        local page = K.pages[entry.page]
        local root = K.Root(entry.page)
        entry.icon = root and root.def.icon
        local workspace = groupLabel[page.group] or "TwichUI"
        if entry.kind=="page" and not page.parent then entry.breadcrumb=workspace
        else entry.breadcrumb=workspace .. Search.SEP .. (entry.context or page.name) end
        index[#index + 1] = entry
    end
    for _, page in ipairs(K.NavOrder()) do
        local def = page.def
        local parent = page.parent and K.pages[page.parent]
        local design = R.SettingsDesign
        local experience = design and design.Experience(page)
        Add({
            kind = "page", page = page.key, label = page.name, desc = FirstSentence(def.description),
            context = parent and parent.name or groupLabel[page.group] or "TwichUI",
            aliases = table.concat({ page.nav or "", def.keywords or "", ALIASES[page.key] or "" }, " "),
            words = table.concat({ page.nav or "", def.keywords or "", def.description or "", ALIASES[page.key] or "" }, " "),
        })
        for _, row in ipairs(page.rows) do
            -- a card whose switch has the card's own name is found through the switch (one result, not two)
            local duplicate = row.card and row.primary and Clean(row.primary:GetName()) == Clean(row:GetName())
            if row.kind ~= "link" and not duplicate then
                local label = Clean(row:GetName())
                if label ~= "" then
                    local section = row.section and Clean(row.section:GetName()) or nil
                    -- a page under another is a tab of it: "Mage . Refreshment shares . Section"
                    local context = parent and (parent.name .. Search.SEP .. K.TabLabel(page)) or page.name
                    local oldLabel = label
                    if experience then
                        local header = row.kind == "header" and label or section
                        local destination = design.TaskFor(page, header)
                        context = (parent or page).name .. (destination and Search.SEP .. destination or "")
                        if row.kind == "header" then label = design.SectionTitle(page, label) end
                        if section then section = design.SectionTitle(page, section) end
                    end
                    if row.kind ~= "header" and section and section ~= "" and section:lower() ~= page.name:lower() then
                        context = context .. Search.SEP .. section
                    end
                    local ok, tip = pcall(row.GetTooltip, row)
                    Add({
                        kind = row.kind == "header" and "section" or "setting", page = page.key, row = row,
                        label = label, context = context, aliases = (ALIASES[row.id] or "") .. (oldLabel ~= label and " " .. oldLabel or ""), words = ALIASES[row.id] or "",
                        tip = ok and Plain(tip) or "", desc = Describe(row, ok and tip or nil),
                    })
                end
            end
        end
        if page.key=="reminders" then
            for _,field in ipairs({{"name","Reminder name"},{"text","Reminder text"},{"artwork","Reminder artwork"},{"font","Reminder font"},{"textColor","Reminder text color"},{"sound","Reminder sound"},{"scope","Reminder scope"},{"placement","Reminder placement"}}) do
                Add({kind="setting",page=page.key,destination="foresight:"..field[1],label=field[2],context="Foresight"..Search.SEP.."Appearance",aliases="reminders foresight "..field[1],words="reminders appearance",desc="Edit the selected reminder's "..field[1].."."})
            end
        end
    end
    if pt then Perf.Stop(pt) end
    return index
end

-- Forgets the index (the pages were described again; only tests do that).
function Search.Reset() index = nil end

-- Whether the index has been made this session (for /tui diagnostics).
function Search.Built() return index ~= nil end

local function Words(query)
    local list = {}
    for word in query:lower():gmatch("%S+") do list[#list + 1] = word end
    return list
end

local function HasPrefix(text, word)
    local from = 1
    while true do
        local i = text:find(word, from, true)
        if not i then return false end
        if i == 1 or not text:sub(i - 1, i - 1):match("%w") then return true end
        from = i + 1
    end
end

local function AllIn(words, text, more)
    for _, word in ipairs(words) do
        if not (HasPrefix(text, word) or more and HasPrefix(more, word)) then return false end
    end
    return true
end

-- One edit, including adjacent transposition, on meaningful title words only.
local function Near(a, b)
    if #a < 4 or math.abs(#a - #b) > 1 then return false end
    if #a > #b then a, b = b, a end
    local i = 1
    while i <= #a and a:sub(i,i) == b:sub(i,i) do i = i + 1 end
    if #a ~= #b then return a:sub(i) == b:sub(i+1) end
    return a:sub(i+1) == b:sub(i+1) or
        (a:sub(i,i) == b:sub(i+1,i+1) and a:sub(i+1,i+1) == b:sub(i,i) and a:sub(i+2) == b:sub(i+2))
end

function Search.Run(query)
    query = (query or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if query == "" then return {} end
    local words = Words(query)
    local low = query:lower()
    local results = {}
    for _, e in ipairs(Search.Build()) do
        local score
        if (e.destination and e.destination:lower()==low) or (e.row and (e.row.id:lower()==low or ("twichui_"..e.row.id:lower())==low)) then score=130
        elseif e.kind=="page" and e.page=="reminders" and low=="reminders" then score=120
        elseif e.labelLow == low then score = 120
        elseif e.labelLow:sub(1, #low) == low then score = 100
        elseif AllIn(words, e.labelLow) then score = 85
        elseif AllIn(words, e.aliasLow) then score = 70
        elseif AllIn(words, e.hay) then score = 50
        elseif e.tip and AllIn(words, e.hay, e.tip) then score = 10 end
        if score then
            local group = score < 50 and "Related" or e.kind == "page" and score >= 70 and "Features" or e.kind == "page" and "Related" or "Settings"
            if e.kind == "page" then score = score + 5 elseif e.kind == "section" then score = score + 2 end
            results[#results + 1] = { entry = e, score = score, group = group, tipOnly = group == "Related" }
        end
    end
    if #results == 0 and #words == 1 and #low >= 4 and #low <= 24 then
        for _, e in ipairs(Search.Build()) do
            for titleWord in e.labelLow:gmatch("%w+") do
                if #titleWord >= 4 and Near(low, titleWord) then
                    results[#results + 1] = { entry = e, score = 1, group = "Related", tipOnly = true }
                    break
                end
            end
        end
    end
    local groups = { Features = 1, Settings = 2, Related = 3 }
    table.sort(results, function(a, b)
        -- The exact query remains first, even if it names a setting.
        if (a.score >= 120) ~= (b.score >= 120) then return a.score >= 120 end
        if a.group ~= b.group then return groups[a.group] < groups[b.group] end
        if a.score ~= b.score then return a.score > b.score end
        return a.entry.order < b.entry.order
    end)
    for i = #results, Search.LIMIT + 1, -1 do results[i] = nil end
    return results
end

-- Partition already-ranked hits so each result type has one heading and smaller groups remain discoverable.
function Search.Groups(results, expanded)
    local buckets, order = {}, {}
    local caps = {Features=3, Settings=5, Related=2}
    for _, result in ipairs(results) do
        local name=result.group
        if not buckets[name] then
            buckets[name]={name=name,results={},count=0}
            order[#order+1]=buckets[name]
        end
        local bucket=buckets[name]
        bucket.count=bucket.count+1
        if expanded or #bucket.results<caps[name] then bucket.results[#bucket.results+1]=result end
    end
    return order
end

-- Highlight title prefixes that actually match, keeping queries plain text.
function Search.Highlight(text, query)
    text=text or ""
    local low=Plain(text)
    local spans={}
    for _,word in ipairs(Words(query or "")) do
        local from=1
        while true do
            local first,last=low:find(word,from,true)
            if not first then break end
            if first==1 or not low:sub(first-1,first-1):match("%w") then
                for i=first,last do spans[i]=true end
            end
            from=last+1
        end
    end
    local out={}
    for i=1,#text do
        if spans[i] and not spans[i-1] then out[#out+1]="|cffffd497" end
        out[#out+1]=text:sub(i,i)
        if spans[i] and not spans[i+1] then out[#out+1]="|r" end
    end
    return table.concat(out)
end

-- A short note for a result that can't be used as it is: greyed out, or not shown with the current
-- choices. Read when the results are drawn, so it is current.
function Search.Note(entry)
    local row = entry.row
    if not row then return nil end
    if row.kind ~= "header" and not row:Enabled() then return row:DisabledReason() end
    if row.kind ~= "header" and not row:Shown() then return "Shown only with some of the choices above it." end
    return nil
end
