-- What Timeflow can track: this character's own spellbook (the Forever client's data, never a shipped spell
-- database), spells the player adds, and optionally items with a use that sit on an action bar. The book is read
-- out of combat only. Base cooldown is used to choose and order, never to time anything.
local R = TwichUI
local C = R.TimeflowConfig
local K = { MAX = 24, ACTION_SLOTS = 180 }
R.TimeflowCatalog = K

local function Secret(v) return issecretvalue and issecretvalue(v) or false end
local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end
local function Number(v) if not Secret(v) and type(v) == "number" then return v end end

-- Starting lanes for names we are sure of; anything else starts in Core. English names only: on another
-- language they start in Core until the player moves them.
local LANES = {
    defensive = { "Power Word: Shield", "Desperate Prayer", "Fear Ward", "Barkskin", "Frenzied Regeneration",
        "Survival Instincts", "Ice Block", "Ice Barrier", "Mana Shield", "Shield Wall", "Last Stand", "Evasion",
        "Vanish", "Divine Shield", "Divine Protection", "Blessing of Protection", "Lay on Hands", "Deterrence",
        "Stoneform", "Shadow Ward" },
    utility = { "Fade", "Psychic Scream", "Dash", "Bash", "Feign Death", "Blink", "Frost Nova", "Sprint", "Kick",
        "Hammer of Justice", "Grounding Totem", "War Stomp", "Will of the Forsaken", "Perception", "Escape Artist",
        "Shadowmeld", "Blood Fury", "Berserking", "Soulshatter", "Howl of Terror", "Enrage", "Innervate",
        "Rebirth", "Levitate" },
}
local DEFAULT_LANE = {}
for lane, names in pairs(LANES) do for _, name in ipairs(names) do DEFAULT_LANE[name] = lane end end
function K.DefaultLane(name) return DEFAULT_LANE[name] or "core" end

local function BaseSeconds(id)
    local ms = Number(Call((C_Spell and C_Spell.GetSpellBaseCooldown) or GetSpellBaseCooldown, id))
    return ms and ms / 1000 or 0
end

-- every active spell of this spec; a later rank of the same name replaces an earlier one
local function ScanBook()
    local byName, order = {}, {}
    local book = C_SpellBook
    if not book or not book.GetNumSpellBookSkillLines then return byName, order end
    local bank = Enum.SpellBookSpellBank.Player
    for line = 1, Number(Call(book.GetNumSpellBookSkillLines)) or 0 do
        local info = Call(book.GetSpellBookSkillLineInfo, line)
        if info and not info.shouldHide then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local item = Call(book.GetSpellBookItemInfo, slot, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and item.spellID
                    and not item.isPassive and not item.isOffSpec and item.name then
                    if not byName[item.name] then order[#order + 1] = item.name end
                    local id = Number(item.actionID) or item.spellID
                    byName[item.name] = { name = item.name, id = id, icon = item.iconID, base = BaseSeconds(id),
                        source = "spell" }
                end
            end
        end
    end
    return byName, order
end

-- items with a use effect placed on an action bar (trinkets, potions, consumables). Not yet confirmed in game.
local function ScanItems()
    local out, seen = {}, {}
    if not (GetActionInfo and C_ActionBar and C_ActionBar.GetActionCooldownDuration) then return out end
    for slot = 1, K.ACTION_SLOTS do
        local ok, kind, item, sub = pcall(GetActionInfo, slot)
        if not ok or Secret(kind) then kind = nil end
        if kind == "macro" then
            -- a macro that uses an item: the slot shows that item's cooldown
            if sub ~= "item" then
                local _, link = Call(GetMacroItem, item)
                item = type(link) == "string" and not Secret(link) and tonumber(link:match("item:(%d+)")) or nil
            end
            if item then kind = "item" end
        end
        if kind == "item" and Number(item) and not seen[item] then
            seen[item] = true
            local use = C_Item and Call(C_Item.GetItemSpell, item)
            local name = C_Item and Call(C_Item.GetItemNameByID, item)
            if use and type(name) == "string" then
                out[#out + 1] = { name = name, id = item, slot = slot, base = 0, source = "item",
                    icon = Call(C_Item.GetItemIconByID, item) }
            end
        end
    end
    return out
end

K.all = {}        -- every candidate, tracked or not (the settings list)
local book = {}

local function Decorate(e)
    local rule = C.Rule(e.name, "track")
    e.removed = C.Rule(e.name, "removed") == true
    if e.removed then e.tracked = false
    elseif rule ~= nil then e.tracked = rule
    elseif e.source == "item" then e.tracked = C.Get("items")
    else e.tracked = e.added or (C.Get("autoTrack") and e.base >= C.Get("minCooldown")) or false end
    e.lane = C.Rule(e.name, "lane") or (e.source == "item" and "utility") or K.DefaultLane(e.name)
    e.ready = C.Rule(e.name, "ready") or "pulse"
    local countdown = C.Rule(e.name, "countdown")
    e.countdown = countdown == nil or countdown
    -- nil: the countdown text follows the setting for all abilities
    e.outline, e.shadow = C.Rule(e.name, "outline"), C.Rule(e.name, "shadow")
    e.sound = C.Rule(e.name, "sound") == true or e.ready == "sound"
end

-- Rebuilds K.all. rescan reads the spellbook and bars again (never in combat).
function K.Build(rescan)
    if rescan or not book.names then
        if InCombatLockdown and InCombatLockdown() then
            K.pending = true   -- a reload mid-fight: read it when the fight ends (Main.lua)
        else
            book.names, book.order = ScanBook()
            book.items = ScanItems()
            K.pending = false
        end
    end
    local all, seen = {}, {}
    for _, name in ipairs(book.order or {}) do
        local b = book.names[name]
        -- only spells that have a cooldown of their own are worth listing
        if b.base > 1.5 or C.Rule(name, "track") or C.Rule(name, "id") or C.Rule(name, "removed") then
            seen[name] = true
            all[#all + 1] = { name = b.name, id = b.id, icon = b.icon, base = b.base, source = b.source }
        end
    end
    for name, rule in pairs(C.Rules()) do
        if not seen[name] and type(rule.id) == "number" then
            local known = book.names and book.names[name]
            local id = known and known.id or rule.id
            seen[name] = true
            all[#all + 1] = { name = name, id = id, base = BaseSeconds(id), source = "spell", added = true,
                icon = C_Spell and Call(C_Spell.GetSpellTexture, id) }
        end
    end
    -- trinkets and potions you added: followed by the item itself, on an action bar or not
    local mine = {}
    for name, rule in pairs(C.Rules()) do
        if type(rule.item) == "number" and not seen[name] then
            mine[name] = true
            local _, spell = Call(C_Item and C_Item.GetItemSpell, rule.item)
            all[#all + 1] = { name = name, id = rule.item, base = 0, source = "item", useSpell = Number(spell),
                icon = C_Item and Call(C_Item.GetItemIconByID, rule.item) }
        end
    end
    if C.Get("items") then
        for _, item in ipairs(book.items or {}) do
            if not mine[item.name] then
            all[#all + 1] = { name = item.name, id = item.id, slot = item.slot, base = 0, source = "item", icon = item.icon }
            end
        end
    end
    for _, e in ipairs(all) do Decorate(e) end
    table.sort(all, function(a, b)
        if a.tracked ~= b.tracked then return a.tracked end
        if a.base ~= b.base then return a.base < b.base end
        return a.name < b.name
    end)
    K.all = all
    return all
end

function K.Tracked()
    local out = {}
    for _, e in ipairs(K.all) do
        if e.tracked and #out < K.MAX then out[#out + 1] = e end
    end
    return out
end

-- Takes an ability off the list and the timeline, or puts it back
function K.Remove(name, gone)
    if gone then C.SetRule(name, "track", nil) end
    return C.SetRule(name, "removed", gone and true or nil)
end

-- Each class's cooldowns worth watching, by lane. English names, as the Era spellbook writes them; only the ones
-- this character has learned are used.
local function Set(core, defensive, utility) return { core = core, defensive = defensive, utility = utility } end
K.SUGGESTED = {
    PRIEST = Set({ "Mind Blast", "Prayer of Mending", "Devouring Plague", "Inner Focus", "Power Infusion", "Shadowfiend" },
        { "Power Word: Shield", "Desperate Prayer", "Fear Ward", "Elune's Grace" },
        { "Psychic Scream", "Fade", "Silence", "Lightwell" }),
    DRUID = Set({ "Swiftmend", "Nature's Swiftness", "Faerie Fire (Feral)", "Hurricane" },
        { "Barkskin", "Frenzied Regeneration", "Survival Instincts", "Nature's Grasp" },
        { "Bash", "Feral Charge", "Dash", "Innervate", "Rebirth", "Tranquility" }),
    MAGE = Set({ "Fire Blast", "Cone of Cold", "Blast Wave", "Combustion", "Arcane Power", "Presence of Mind" },
        { "Ice Barrier", "Ice Block", "Fire Ward", "Frost Ward", "Cold Snap" },
        { "Frost Nova", "Blink", "Counterspell", "Evocation" }),
    WARRIOR = Set({ "Mortal Strike", "Bloodthirst", "Whirlwind", "Overpower", "Shield Slam", "Revenge", "Death Wish",
        "Recklessness", "Bloodrage" }, { "Shield Wall", "Last Stand", "Retaliation", "Shield Block" },
        { "Charge", "Intercept", "Pummel", "Shield Bash", "Intimidating Shout", "Berserker Rage", "Disarm" }),
    ROGUE = Set({ "Adrenaline Rush", "Blade Flurry", "Cold Blood", "Preparation" }, { "Evasion", "Vanish" },
        { "Kick", "Gouge", "Blind", "Kidney Shot", "Sprint" }),
    WARLOCK = Set({ "Shadowburn", "Conflagrate", "Amplify Curse", "Soul Fire", "Fel Domination" }, { "Shadow Ward" },
        { "Death Coil", "Howl of Terror" }),
    PALADIN = Set({ "Judgement", "Holy Shock", "Consecration", "Exorcism", "Hammer of Wrath", "Holy Wrath", "Divine Favor" },
        { "Divine Shield", "Divine Protection", "Blessing of Protection", "Lay on Hands" },
        { "Hammer of Justice", "Blessing of Freedom", "Repentance" }),
    HUNTER = Set({ "Aimed Shot", "Multi-Shot", "Arcane Shot", "Rapid Fire", "Bestial Wrath" },
        { "Deterrence", "Feign Death", "Disengage" },
        { "Concussive Shot", "Scatter Shot", "Intimidation", "Freezing Trap", "Flare" }),
    SHAMAN = Set({ "Earth Shock", "Flame Shock", "Chain Lightning", "Stormstrike", "Elemental Mastery", "Nature's Swiftness" },
        {}, { "Frost Shock", "Grounding Totem", "Earthbind Totem", "Fire Nova Totem", "Mana Tide Totem" }),
}

-- Tracks the suggested abilities this character knows. A lane you chose stays, and so does anything you removed.
-- Returns how many are on the list because of it.
function K.Suggest()
    local class = UnitClass and select(2, UnitClass("player"))
    local set, known = K.SUGGESTED[class or ""], 0
    if not set then return 0 end
    for _, lane in ipairs(C.LANES) do
        for _, name in ipairs(set[lane[1]]) do
            if book.names and book.names[name] and not C.Rule(name, "removed") then
                known = known + 1
                if C.Rule(name, "lane") == nil then C.SetRule(name, "lane", lane[1]) end
                if C.Rule(name, "track") ~= true then C.SetRule(name, "track", true) end
            end
        end
    end
    return known
end

local function Usable(item)
    if not (C_Item and Number(item)) then return end
    local use = Call(C_Item.GetItemSpell, item)
    local name = Call(C_Item.GetItemNameByID, item)
    if use and type(name) == "string" and not Secret(name) then return name end
end
local function Potion(item, name)
    local ok, _, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, item)
    return ok and class == 0 and (sub == 1 or name:find("Potion") ~= nil or name:find("Healthstone") ~= nil)
end

-- Adds the on-use trinkets you are wearing and the potions in your bags; returns their names
function K.AddItems()
    local found, seen = {}, {}
    local function Add(item)
        local name = Usable(item)
        if not name or seen[name] then return end
        seen[name] = true
        C.SetRule(name, "removed", nil)
        C.SetRule(name, "item", item)
        C.SetRule(name, "track", true)
        found[#found + 1] = name
    end
    for _, slot in ipairs({ 13, 14 }) do Add(Call(GetInventoryItemID, "player", slot)) end
    local bags = C_Container
    for bag = 0, 4 do
        for slot = 1, bags and Number(Call(bags.GetContainerNumSlots, bag)) or 0 do
            local item = Call(bags.GetContainerItemID, bag, slot)
            local name = Usable(item)
            if name and Potion(item, name) then Add(item) end
        end
    end
    return found
end

-- Adds a spell by name or ID; returns its name
function K.Add(text)
    local info = C_Spell and Call(C_Spell.GetSpellInfo, tonumber(text) or text)
    if not info or Secret(info.name) or not info.name or not Number(info.spellID) then return nil end
    C.SetRule(info.name, "removed", nil)
    C.SetRule(info.name, "id", info.spellID)
    C.SetRule(info.name, "track", true)
    return info.name
end
