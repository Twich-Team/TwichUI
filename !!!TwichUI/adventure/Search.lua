-- Adventure Center: one search over everything the Adventure Center knows: instances, bosses, items (reference and seen),
-- reference quests and the players in your journal. Logic only; the window's search box draws the results.
local R = TwichUI
local A = R.Adventure
local S = {}
A.Search = S

local KIND_ORDER = { instance = 1, boss = 2, item = 3, quest = 4, player = 5 }
S.KIND_LABEL = { instance = "Instance", boss = "Boss", item = "Item", quest = "Quest", player = "Player" }

-- Returns { { kind, label, detail, instance?, boss?, item?, quest?, key? }, ... } best first. Prefix matches rank above
-- matches inside a word; at most `limit` results (default 14) and at most 5 of one kind.
function S.Find(text, limit)
    text = type(text) == "string" and text:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    if #text < 2 then return {} end
    limit = limit or 14
    local out = {}
    local function Score(name)
        if type(name) ~= "string" then return nil end
        local at = name:lower():find(text, 1, true)
        if not at then return nil end
        return at == 1 and 0 or (name:sub(at - 1, at - 1):match("[%s%-']") and 1 or 2)
    end
    local function Add(kind, name, e)
        local score = Score(name)
        if not score then return end
        e.kind, e.label, e.score = kind, name, score
        out[#out + 1] = e
    end
    local C = A.Content
    for _, inst in ipairs(C.All()) do
        Add("instance", inst.name, { instance = inst, detail = (inst.kind == "raid" and "Raid" or "Dungeon")
            .. (inst.levels and (" · level " .. inst.levels[1] .. (inst.levels[2] > inst.levels[1] and ("–" .. inst.levels[2]) or "")) or "") })
        for _, boss in ipairs(inst.bosses) do Add("boss", boss.name, { instance = inst, boss = boss, detail = inst.name }) end
        for _, q in ipairs(inst.quests or {}) do
            Add("quest", q.name, { instance = inst, quest = q, detail = inst.name .. (q.level and (" · level " .. q.level) or "") })
        end
    end
    for id, entry in pairs(C.Items()) do
        for _, src in ipairs(entry.sources) do
            local inst = src.instance and C.Instance(src.instance)
            if not inst or C.IsAvailable(inst) then
                local name = A.Items.SearchName(id, src.expected or entry.name)
                Add("item", name, { item = id, detail = src.bossName or src.quest or src.factionName or (inst and inst.name) or "" })
                break
            end
        end
    end
    for key, p in pairs(A.Store.DB().players or {}) do
        Add("player", p.name or key, { key = key, detail = p.class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[p.class] or p.class) or "In your Player Journal" })
    end
    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        if a.kind ~= b.kind then return KIND_ORDER[a.kind] < KIND_ORDER[b.kind] end
        return a.label < b.label
    end)
    local final, per = {}, {}
    for _, e in ipairs(out) do
        per[e.kind] = (per[e.kind] or 0) + 1
        if per[e.kind] <= 5 then final[#final + 1] = e end
        if #final >= limit then break end
    end
    table.sort(final, function(a, b)
        if a.kind ~= b.kind then return KIND_ORDER[a.kind] < KIND_ORDER[b.kind] end
        if a.score ~= b.score then return a.score < b.score end
        return a.label < b.label
    end)
    return final
end

-- Where a result goes: page id and its argument.
function S.Target(e)
    if e.kind == "instance" then return "journal", { instance = e.instance.id } end
    if e.kind == "boss" then return "journal", { instance = e.instance.id, tab = "bosses", boss = e.boss.key } end
    if e.kind == "quest" then return "journal", { instance = e.instance.id, tab = "quests", quest = e.quest.name } end
    if e.kind == "item" then return "loot", { item = e.item, reset = true } end
    if e.kind == "player" then return "players", { key = e.key } end
end
