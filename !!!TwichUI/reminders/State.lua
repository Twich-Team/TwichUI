-- TwichUI: Reminders, reading the game
-- The live observations the enabled reminders' conditions read, kept as plain facts (the same shape a simulation
-- builds): obs.slots[n] = { empty = true } or { id, classID, subClassID, equipLoc } (no details yet: classID nil),
-- obs.combat = true | false, obs.life = "alive" | "dead" | "ghost", obs.mounted = true | false, obs.resting = true | false,
-- obs.place = "none" | "dungeon" | "raid" | "other", obs.class = the class
-- token ("WARRIOR"; UnitClassBase), obs.talent = the leading talent tree ("WARRIOR:257", "tied", "none"), obs.ammo = the facts
-- about the ranged weapon's ammunition (Ammunition.lua says which and judges them), obs.enchant = whether each weapon hand
-- has a temporary enchant ({ mainHand = "enchanted" | "bare" | "noWeapon" | nil, offHand = ... }), obs.wellFed = whether a
-- Well Fed buff is on the player (true | false | nil). A key nobody wants
-- is not read and not listened for. Nothing here decides anything, and nothing here ever changes the game: no item is
-- equipped, used or moved, nothing is cast, nothing is sent.
--
-- Sources (ST.Source(kind, def) adds one): an observation key is "<kind>" or "<kind>:<arg>" ("slot:17", "combat").
--   def.events = { EVENT = function(...) -> true (every key of this kind) | an arg (that key) | nil (none) }
--   def.Read(arg, obs) -> true when the value in obs changed (writes it into obs: the live table, or a peek's own)
--   def.units = { EVENT = "player" } (optional) listens for that event for that unit only (RegisterUnitEvent)
--   def.Forget(arg, obs) (optional) drops what one key keeps, for a kind whose keys share one table in obs
--     (obs.aura.HELPFUL / obs.aura.HARMFUL); without it a kind's whole obs[kind] goes when its last key is unwanted.
--   def.Reset() (optional) forgets what the source keeps of its own (what an event last said) when Reminders stop.
-- A source can live in a file of its own loaded after this one (reminders/Auras.lua and the others): ST.Plain,
-- ST.Number and ST.Set are the helpers below, ST.Counted() counts a read for /tui diagnostics.
-- Events only mark keys as due; one short timer later (COALESCE) each due key is read once, and the controller is
-- told which ones actually changed (so a burst of equipment events, or swapping gear, is one decision, after it has
-- settled). No OnUpdate, no polling.
--
-- Item details: C_Item.GetItemInfoInstant answers from the client's own data without waiting. When it has no answer
-- for an equipped item (a server's own item), the slot reads as "no details yet" (conditions about its kind are then
-- unknown, never true), the game is asked to load it at most MAX_ASK times per item per session, and
-- GET_ITEM_INFO_RECEIVED / ITEM_DATA_LOAD_RESULT are listened for only while such an item is equipped in a wanted slot.
-- If the game answers that there is no such item, it stays unknown and says so.
--
-- Game APIs (each documented in the Forever UI source; docs/reminders.md has the list): GetInventoryItemID,
-- GetInventoryItemCount, UnitUsesAmmo, C_Container.GetContainerNumSlots / GetContainerItemID,
-- C_Item.GetItemInfoInstant, C_Item.RequestLoadItemDataByID, C_Item.GetItemNameByID, UnitAffectingCombat,
-- UnitIsDeadOrGhost, UnitIsGhost, IsMounted, IsResting, IsInInstance, UnitClassBase, C_UnitAuras.GetAuraDataByIndex, C_Secrets.ShouldAurasBeSecret, C_Spell.GetSpellName, C_Item.GetWeaponEnchantInfo,
-- C_PaperDollInfo.GetTemporaryEnchantmentInfo; events PLAYER_ENTERING_WORLD, UNIT_AURA (player), WEAPON_ENCHANT_CHANGED, WEAPON_SLOT_CHANGED,
-- PLAYER_EQUIPMENT_CHANGED (slot, hasCurrent), BAG_UPDATE_DELAYED, UNIT_INVENTORY_CHANGED (unit),
-- PLAYER_REGEN_DISABLED / _ENABLED, PLAYER_DEAD, PLAYER_ALIVE, PLAYER_UNGHOST, PLAYER_MOUNT_DISPLAY_CHANGED, PLAYER_UPDATE_RESTING,
-- GET_ITEM_INFO_RECEIVED and ITEM_DATA_LOAD_RESULT (itemID, success).

local R = TwichUI
local Perf = R.Perf
local C = R.ReminderConditions
local ST = {}
R.ReminderState = ST

local COALESCE = 0.1
local SETTLE = { 1, 3 }   -- seconds after entering the world when everything wanted is read once more (see OnEvent)
local MAX_ASK = 2

local obs = { slots = {} }   -- the live observations
local want = {}              -- [key] = true: what the enabled reminders read
local evf                    -- the event frame, made when first needed
local registered = {}        -- [event] = true
local dirty = {}             -- [key] = true: due to be read
local changed = {}           -- reused for each telling; the listener must not keep it
local queued = false
local token = 0              -- bumped by Stop: a timer from before does nothing
local settleToken = 0        -- bumped by each world entry (and Stop): an older settle look does nothing
local started = false        -- the controller wants the world event (Reminders on)
local listener               -- fn(changed or nil): nil means "everything" (the world was entered)
local combat                 -- what the combat events last said (nil until one is seen in this world)
local asked, missing = {}, {}   -- [itemID] = times asked to load; [itemID] = true once the game said there is none
local stats = { reads = 0, tellings = 0, events = 0, asked = 0 }

local EMPTY = { empty = true }   -- an empty slot (shared, never written)

local function Plain(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Number(v)
    v = Plain(v)
    if type(v) == "number" and v == v then return v end
    return nil
end

-- The world is there once the game said so; our own hearing of the event counts too, so the order in which two frames
-- hear PLAYER_ENTERING_WORLD does not matter.
local worldSeen = false
function ST.InWorld() return worldSeen or (R.Life ~= nil and R.Life.InWorld()) end

-- Names come from the game when it has them ready; this never asks for one to be loaded.
C.ItemName = function(id)
    if not (C_Item and C_Item.GetItemNameByID) then return nil end
    local name = Plain(C_Item.GetItemNameByID(id))
    return type(name) == "string" and name or nil
end
C.SpellName = function(id)
    if not (C_Spell and C_Spell.GetSpellName) then return nil end
    local ok, name = pcall(C_Spell.GetSpellName, id)
    name = ok and Plain(name) or nil
    return type(name) == "string" and name ~= "" and name or nil
end

---------------------------------------------------------------------------
-- Sources
---------------------------------------------------------------------------
local SOURCES = {}

function ST.Source(kind, def)
    assert(type(kind) == "string" and type(def) == "table" and type(def.Read) == "function", "a source needs Read")
    SOURCES[kind] = def
end

local SyncEvents

local function Ask(id)
    if missing[id] or (asked[id] or 0) >= MAX_ASK then return end
    if not (C_Item and C_Item.RequestLoadItemDataByID) then return end
    asked[id] = (asked[id] or 0) + 1
    stats.asked = stats.asked + 1
    C_Item.RequestLoadItemDataByID(id)
end

local function ReadSlot(n, into)
    stats.reads = stats.reads + 1
    into.slots = into.slots or {}
    local id = GetInventoryItemID and Number(GetInventoryItemID("player", n)) or nil
    local old = into.slots[n]
    if not id then
        if old == EMPTY then return false end
        into.slots[n] = EMPTY
        return true
    end
    if old and old ~= EMPTY and old.id == id and old.classID ~= nil then return false end
    local classID, subClassID, equipLoc
    if C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, loc, _, class, sub = C_Item.GetItemInfoInstant(id)
        classID, subClassID, equipLoc = Number(class), Number(sub), Plain(loc)
    end
    if classID == nil then
        if into == obs then Ask(id) end
        if old and old ~= EMPTY and old.id == id then return false end   -- still no details: nothing new
    end
    into.slots[n] = { id = id, classID = classID, subClassID = subClassID, equipLoc = type(equipLoc) == "string" and equipLoc or nil }
    return true
end

local function Set(into, key, value)
    if into[key] == value then return false end
    into[key] = value
    return true
end

ST.Plain, ST.Number, ST.Set = Plain, Number, Set
function ST.Counted() stats.reads = stats.reads + 1 end

ST.Source("slot", {
    events = {
        PLAYER_EQUIPMENT_CHANGED = function(slot) return Number(slot) end,
        -- the game's answer about an item: the slots holding it are read again
        GET_ITEM_INFO_RECEIVED = "item", ITEM_DATA_LOAD_RESULT = "item",
    },
    Read = function(n, into) return ReadSlot(tonumber(n), into) end,
})

ST.Source("combat", {
    events = {
        PLAYER_REGEN_DISABLED = function() combat = true return true end,
        PLAYER_REGEN_ENABLED = function() combat = false return true end,
    },
    Read = function(_, into)
        local v = combat
        if v == nil and UnitAffectingCombat then v = Plain(UnitAffectingCombat("player")) == true end
        return Set(into, "combat", v)
    end,
})

ST.Source("life", {
    events = { PLAYER_DEAD = true, PLAYER_ALIVE = true, PLAYER_UNGHOST = true },
    Read = function(_, into)
        local v
        if UnitIsDeadOrGhost then
            if UnitIsGhost and Plain(UnitIsGhost("player")) == true then v = "ghost"
            elseif Plain(UnitIsDeadOrGhost("player")) == true then v = "dead"
            else v = "alive" end
        end
        return Set(into, "life", v)
    end,
})

ST.Source("mounted", {
    events = { PLAYER_MOUNT_DISPLAY_CHANGED = true },
    Read = function(_, into)
        local v
        if IsMounted then v = Plain(IsMounted()) == true end
        return Set(into, "mounted", v)
    end,
})

ST.Source("resting", {
    events = { PLAYER_UPDATE_RESTING = true },
    Read = function(_, into)
        local v
        if IsResting then v = Plain(IsResting()) == true end
        return Set(into, "resting", v)
    end,
})

-- Moving (obs.moving): the start / stop events say it outright; the game is asked when there has been none in this world.
local moving
ST.Source("moving", {
    events = {
        PLAYER_STARTED_MOVING = function() moving = true return true end,
        PLAYER_STOPPED_MOVING = function() moving = false return true end,
    },
    Read = function(_, into)
        local v = moving
        if v == nil and IsPlayerMoving then v = Plain(IsPlayerMoving()) == true end
        return Set(into, "moving", v)
    end,
    Reset = function() moving = nil end,
})

-- On a flight path (obs.taxi): UnitOnTaxi, read again when the game takes control of the character or hands it back
-- (boarding and landing; qol/GuideAutoHide.lua listens the same way).
ST.Source("taxi", {
    events = { PLAYER_CONTROL_LOST = true, PLAYER_CONTROL_GAINED = true },
    Read = function(_, into)
        local v
        if UnitOnTaxi then v = Plain(UnitOnTaxi("player")) end
        if type(v) ~= "boolean" then v = nil end
        return Set(into, "taxi", v)
    end,
})

-- Where the player is: obs.place = "none" (the open world), "dungeon" (instance type "party"), "raid" or "other" (a
-- battleground, arena or scenario). The kind of place only changes across a loading screen, so there is no event of its
-- own: the entering-the-world look (and the settle looks after it) read it.
ST.Source("place", {
    Read = function(_, into)
        local v
        if IsInInstance then
            local inside, kind = IsInInstance()
            inside, kind = Plain(inside), Plain(kind)
            if inside == false then v = "none"
            elseif inside == true then
                v = kind == "party" and "dungeon" or kind == "raid" and "raid" or "other"
            end
        end
        return Set(into, "place", v)
    end,
})

-- The character's class never changes while playing, so there is nothing to listen for: it is read when wanted and again
-- on entering the world (ST.ReadAll), and only a different answer is a change.
ST.Source("class", {
    Read = function(_, into)
        local v
        if UnitClassBase then v = Plain(UnitClassBase("player")) end
        if type(v) ~= "string" or v == "" then v = nil end
        return Set(into, "class", v)
    end,
})

-- Where the talent points are (obs.talent: "<CLASS>:<skillLine>", "tied", "none" or nil; Conditions.lua's TalentLeader says
-- which). Read once per talent event, never polled; when the game can't say yet it stays nil (unknown). Events as the
-- upgrade hints listen to (gear/Hints.lua): spending or resetting points, changing the active talent group.
ST.Source("talent", {
    events = {
        PLAYER_TALENT_UPDATE = true, CHARACTER_POINTS_CHANGED = true, ACTIVE_TALENT_GROUP_CHANGED = true,
        TRAIT_CONFIG_UPDATED = true,
    },
    Read = function(_, into)
        local v
        local data = R.GearData
        local class = UnitClassBase and Plain(UnitClassBase("player")) or nil
        if data and data.TalentSpent and type(class) == "string" then
            local ok, spent = pcall(data.TalentSpent, class)
            if ok and type(spent) == "table" then
                local rows = {}
                for i, row in ipairs(spent) do rows[i] = { row[1], Number(row[2]) } end
                v = C.TalentLeader(class, rows)
            end
        end
        return Set(into, "talent", v)
    end,
})

local function Split(key)
    local kind, arg = key:match("^([%w_]+):(.+)$")
    if kind then return kind, arg end
    return key, nil
end

local function Read(key, into)
    local kind, arg = Split(key)
    local src = SOURCES[kind]
    if not src then return false end
    local ok, result = pcall(src.Read, arg, into)
    if not ok then
        R.Fault("reminders state", result)
        return false
    end
    return result and true or false
end

---------------------------------------------------------------------------
-- Telling the controller
---------------------------------------------------------------------------
local function Flush()
    queued = false
    for k in pairs(changed) do changed[k] = nil end
    local any = false
    for key in pairs(dirty) do
        dirty[key] = nil
        if want[key] and Read(key, obs) then
            changed[key] = true
            any = true
        end
    end
    SyncEvents()   -- an item's details may have arrived (or another may be missing now)
    if any and listener then
        stats.tellings = stats.tellings + 1
        local ok, err = pcall(listener, changed)
        if not ok then R.Fault("reminders", err) end
    end
end

local function Mark(key)
    if not want[key] then return end
    dirty[key] = true
    if queued then return end
    queued = true
    local mine = token
    C_Timer.After(COALESCE, function()
        if mine ~= token then return end
        Flush()
    end)
end

local function MarkKind(kind)
    for key in pairs(want) do
        if Split(key) == kind then Mark(key) end
    end
end

-- The slots holding an item the game just answered about.
local function MarkItem(id, success)
    id = Number(id)
    if not id then return end
    if success == false then missing[id] = true end
    for key in pairs(want) do
        local kind, arg = Split(key)
        local f = kind == "slot" and obs.slots[tonumber(arg)]
        if f and f ~= EMPTY and f.id == id then Mark(key) end
    end
end

---------------------------------------------------------------------------
-- Ranged ammunition (key "ammo": obs.ammo, judged by Ammunition.lua)
---------------------------------------------------------------------------
-- A read is up to six values from the character, and the bags only when the weapon takes ammunition and nothing is
-- selected (to tell "carrying some" from "none"), stopping at the first stack that fits. Bag and unit events matter
-- only while the weapon takes ammunition (or the game hasn't said); with a weapon that takes none, only a change of
-- the ranged or ammo slot is noticed, which is all it takes to see one that does being equipped.
local AMMO_RETRY, AMMO_RETRIES = 1.0, 3   -- seconds before looking again at data that wasn't there, and how many times
local ammoWatch = true
local ammoRetries = 0
local ammoFields = { "uses", "ranged", "needs", "id", "kind", "count", "carries" }
local ammoNew = {}

local function LastBag() return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 end

-- Whether the carried bags (the backpack and the equipped bags, quivers and pouches included; never the bank, mail or
-- the auction house) hold ammunition the weapon can use. true / false / nil (unreadable).
local function Carries(needs)
    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID) then return nil end
    local AI = R.AmmoItems
    for bag = 0, LastBag() do
        local slots = Number(C_Container.GetContainerNumSlots(bag))
        if slots then
            for slot = 1, slots do
                local id = Number(C_Container.GetContainerItemID(bag, slot))
                if id then
                    local kind = AI.Kind(id)
                    if (kind == "arrow" or kind == "bullet") and (needs == nil or kind == needs) then return true end
                end
            end
        end
    end
    return false
end

local function ReadAmmo(into)
    stats.reads = stats.reads + 1
    local A, AI = R.ReminderAmmo, R.AmmoItems
    local n = ammoNew
    for _, k in ipairs(ammoFields) do n[k] = nil end

    local uses
    if UnitUsesAmmo then uses = Plain(UnitUsesAmmo("player")) end
    if type(uses) ~= "boolean" then uses = nil end
    n.uses = uses

    local rangedId = GetInventoryItemID and Number(GetInventoryItemID("player", A.RANGED_SLOT)) or nil
    n.ranged = rangedId ~= nil
    if rangedId and C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(rangedId)
        n.needs = A.NeedsFor(Number(class), Number(sub))
    end

    local ammoId = GetInventoryItemID and Number(GetInventoryItemID("player", A.AMMO_SLOT)) or nil
    n.id = ammoId
    if ammoId then
        n.kind = AI.Kind(ammoId)
        if GetInventoryItemCount then n.count = Number(GetInventoryItemCount("player", A.AMMO_SLOT)) end
    elseif uses and n.ranged then
        n.carries = Carries(n.needs)
    end

    local f, differs = into.ammo, false
    if not f then f = {}; into.ammo = f; differs = true end
    for _, k in ipairs(ammoFields) do
        if f[k] ~= n[k] then f[k] = n[k]; differs = true end
    end
    if into == obs then ammoWatch = uses ~= false end   -- a settings-window look at a draft doesn't steer the live events

    -- data that wasn't there (just after login): look again shortly, a few times, then give up until the game says more
    if A.Judge(f) == "unknown" then
        if into == obs and ammoRetries < AMMO_RETRIES then
            ammoRetries = ammoRetries + 1
            local mine = token
            C_Timer.After(AMMO_RETRY, function()
                if mine == token then Mark("ammo") end
            end)
        end
    else
        ammoRetries = 0
    end
    return differs
end

ST.Source("ammo", {
    events = {
        PLAYER_EQUIPMENT_CHANGED = function(slot)
            slot = Number(slot)
            local A = R.ReminderAmmo
            if slot == A.AMMO_SLOT or slot == A.RANGED_SLOT then return true end
        end,
        BAG_UPDATE_DELAYED = function() if ammoWatch then return true end end,
        UNIT_INVENTORY_CHANGED = function(unit) if ammoWatch and unit == "player" then return true end end,
    },
    Read = function(_, into) return ReadAmmo(into) end,
})

-- Temporary weapon enchants (key "enchant": obs.enchant = { mainHand = state, offHand = state }; Conditions.lua lists the
-- states). Read the way the game's own buff frame does: C_Item.GetWeaponEnchantInfo(weaponSlot) answers a list per hand
-- (Blizzard_BuffFrame/BuffFrame.lua), and C_PaperDollInfo.GetTemporaryEnchantmentInfo(inventorySlot) is the older form of
-- the same question. A hand whose item can't be told (no details yet) or whose enchants can't be read is nil (unknown),
-- never "bare": only a weapon the game has described, with nothing on it, counts as having no enchant.
-- When it ends: obs.enchant.ends[hand] = the GetTime at which an enchant on that hand runs out, from the list's
-- timeLeft (milliseconds: the buff frame divides it by 1000), nil when it isn't given plainly (the older form never
-- gives it). A later read that differs by under ENDS_SLACK seconds is the same end, so reading again is not a change.
-- charges is in the same list but not read: 0 there can't be told apart from "doesn't use charges".
local WEAPON_CLASS, FISHING_POLE = 2, 20
do
    local E = rawget(_G, "Enum")
    if E and E.ItemClass and E.ItemClass.Weapon then WEAPON_CLASS = E.ItemClass.Weapon end
    if E and E.ItemWeaponSubclass and E.ItemWeaponSubclass.Fishingpole then FISHING_POLE = E.ItemWeaponSubclass.Fishingpole end
end
-- hand key, inventory slot, Enum.WeaponSlot name and its documented value
local ENCHANT_HANDS = {
    { "mainHand", rawget(_G, "INVSLOT_MAINHAND") or 16, "MainHand", 0 },
    { "offHand", rawget(_G, "INVSLOT_OFFHAND") or 17, "OffHand", 1 },
}

local ENDS_SLACK = 1.5

-- Whether a hand has one (true / false / nil), and the seconds it has left when the game says plainly.
local function HasTempEnchant(invSlot, enumName, enumValue)
    if C_Item and C_Item.GetWeaponEnchantInfo then
        local ws = rawget(_G, "Enum") and Enum.WeaponSlot
        local ok, list = pcall(C_Item.GetWeaponEnchantInfo, ws and ws[enumName] or enumValue)
        if ok and type(list) == "table" and not (issecretvalue and issecretvalue(list)) then
            for _, e in pairs(list) do
                if type(e) == "table" and Plain(e.hasEnchant) == true then
                    local ms = Number(e.timeLeft)
                    return true, ms and ms > 0 and ms / 1000 or nil
                end
            end
            return false
        end
    end
    if C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo then
        local ok, info = pcall(C_PaperDollInfo.GetTemporaryEnchantmentInfo, invSlot)
        if not ok or (issecretvalue and issecretvalue(info)) then return nil end
        return info ~= nil
    end
    return nil
end

local function EnchantState(invSlot, enumName, enumValue)
    if not GetInventoryItemID then return nil end
    local id = Number(GetInventoryItemID("player", invSlot))
    if not id then return "noWeapon" end
    if not (C_Item and C_Item.GetItemInfoInstant) then return nil end
    local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
    class, sub = Number(class), Number(sub)
    if class == nil then return nil end
    if class ~= WEAPON_CLASS or sub == FISHING_POLE then return "noWeapon" end
    local has, left = HasTempEnchant(invSlot, enumName, enumValue)
    if has == nil then return nil end
    return has and "enchanted" or "bare", left
end

ST.Source("enchant", {
    events = {
        WEAPON_ENCHANT_CHANGED = true, WEAPON_SLOT_CHANGED = true,
        PLAYER_EQUIPMENT_CHANGED = function(slot)
            slot = Number(slot)
            for _, h in ipairs(ENCHANT_HANDS) do
                if slot == h[2] then return true end
            end
        end,
    },
    Read = function(_, into)
        stats.reads = stats.reads + 1
        local e, differs = into.enchant, false
        if not e then e = { ends = {} }; into.enchant = e; differs = true end
        e.ends = e.ends or {}
        local now = GetTime and GetTime() or nil
        for _, h in ipairs(ENCHANT_HANDS) do
            local v, left = EnchantState(h[2], h[3], h[4])
            if e[h[1]] ~= v then e[h[1]] = v; differs = true end
            local ends = (v == "enchanted" and left and now) and now + left or nil
            local old = e.ends[h[1]]
            if (ends == nil) ~= (old == nil) or (ends and math.abs(ends - old) > ENDS_SLACK) then
                e.ends[h[1]] = ends
                differs = true
            end
        end
        return differs
    end,
})

-- The Well Fed buff (key "wellFed": obs.wellFed = true | false | nil; Conditions.lua's IsWellFed says which aura counts).
-- The helpful auras on the player are listed the way buffback/Watch.lua does (C_UnitAuras.GetAuraDataByIndex, called
-- protected: while auras are hidden from addons it errors or answers secret, and that is unknown, never "not Well Fed").
-- UNIT_AURA is listened for on the player only (src.units); an update that only moves an aura's timer can't change
-- whether Well Fed is there, so only an added or removed aura, or a full update, reads again.
local MAX_AURAS = 40
local function WellFedName()
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, C.WELL_FED_SPELL)
        name = ok and Plain(name) or nil
        if type(name) == "string" and name ~= "" then return name end
    end
    return nil
end

local function ReadWellFed()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and Plain(C_Secrets.ShouldAurasBeSecret()) == true then return nil end
    local known = WellFedName()
    for i = 1, MAX_AURAS do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then return nil end
        if aura == nil then return false end
        if type(aura) ~= "table" or (issecretvalue and issecretvalue(aura)) then return nil end
        local id, name = Number(aura.spellId), Plain(aura.name)
        if id == nil and name == nil then return nil end
        if C.IsWellFed(id, type(name) == "string" and name or nil, known) then return true end
    end
    return nil   -- more auras than are looked at: an answer of "none" would be a guess
end

-- Whether an update could have added or removed an aura. The payload's fields can be secret themselves (in a fight a
-- field such as isFullUpdate is a secret boolean, and comparing or testing one is an error): anything that isn't plain
-- is "can't tell", and that reads, since the read copes with hidden auras by itself.
local function AurasMayHaveChanged(info)
    if type(info) ~= "table" or (issecretvalue and issecretvalue(info)) then return true end
    for _, key in ipairs({ "isFullUpdate", "addedAuras", "removedAuraInstanceIDs" }) do
        local v = info[key]
        if issecretvalue and issecretvalue(v) then return true end
        if v then return true end
    end
    return false
end

ST.Source("wellFed", {
    events = {
        UNIT_AURA = function(unit, info)
            if issecretvalue and issecretvalue(unit) then return true end
            if unit ~= "player" then return nil end
            return AurasMayHaveChanged(info) or nil
        end,
    },
    units = { UNIT_AURA = "player" },
    Read = function(_, into)
        stats.reads = stats.reads + 1
        return Set(into, "wellFed", ReadWellFed())
    end,
})

-- Everything wanted is looked at again, asking the game rather than trusting what its events last said; only what
-- differs is told on (through the usual Mark / Flush).
local function Settle(mine)
    if mine ~= settleToken then return end
    if R.Life and not R.Life.InWorld() then return end   -- another loading screen: its own world entry looks again
    combat, moving = nil, nil
    for key in pairs(want) do Mark(key) end
end

local function OnEvent(_, event, ...)
    stats.events = stats.events + 1
    if event == "PLAYER_ENTERING_WORLD" then
        worldSeen = true
        combat, moving = nil, nil   -- a loading screen: ask the game again
        ammoRetries = 0
        -- The game does not finish settling inside this event (gear, mount, life and combat can still be changing just
        -- after a login, a reload or a dungeon door), and not every change comes with an event of its own: look again
        -- shortly, twice, so what is shown never rests on the first look alone.
        settleToken = settleToken + 1
        local mine = settleToken
        for _, seconds in ipairs(SETTLE) do
            C_Timer.After(seconds, function() Settle(mine) end)
        end
        if listener then
            local ok, err = pcall(listener, nil)
            if not ok then R.Fault("reminders", err) end
        end
        return
    end
    for kind, src in pairs(SOURCES) do
        local handler = src.events and src.events[event]
        if handler == "item" then
            MarkItem(...)
        elseif handler == true then
            MarkKind(kind)
        elseif type(handler) == "function" then
            local which = handler(...)
            if which == true then MarkKind(kind)
            elseif which ~= nil then Mark(kind .. ":" .. tostring(which)) end
        end
    end
end

-- Whether a wanted slot holds an item the game hasn't given details for (and might still).
local function Unresolved()
    for key in pairs(want) do
        local kind, arg = Split(key)
        local f = kind == "slot" and obs.slots[tonumber(arg)]
        if f and f ~= EMPTY and f.classID == nil and not missing[f.id] then return true end
    end
    return false
end

-- Registers exactly the events wanted now and drops the rest.
function SyncEvents()
    local events = {}
    if started then
        events.PLAYER_ENTERING_WORLD = true
        local kinds = {}
        for key in pairs(want) do kinds[(Split(key))] = true end
        local items = Unresolved()
        for kind in pairs(kinds) do
            local src = SOURCES[kind]
            for event, handler in pairs(src and src.events or {}) do
                -- a source can ask for one unit's event only (src.units), so other units' events never reach us
                if handler ~= "item" or items then events[event] = src.units and src.units[event] or true end
            end
        end
    end
    if not evf then
        if next(events) == nil then return end
        evf = CreateFrame("Frame")
        evf:SetScript("OnEvent", Perf.Wrap("reminders.event", OnEvent))
    end
    for event in pairs(registered) do
        if not events[event] then
            evf:UnregisterEvent(event)
            registered[event] = nil
        end
    end
    for event, unit in pairs(events) do
        if not registered[event] then
            if type(unit) == "string" and evf.RegisterUnitEvent then evf:RegisterUnitEvent(event, unit)
            else evf:RegisterEvent(event) end
            registered[event] = true
        end
    end
end

---------------------------------------------------------------------------
-- What the controller calls
---------------------------------------------------------------------------
function ST.OnChange(fn) listener = fn end

-- Reminders are on: the world event is listened for (keys follow ST.Want).
function ST.Start()
    if started then return end
    started = true
    SyncEvents()
end

-- Off: nothing is wanted, listened for or kept. A timer from before finds itself stale.
function ST.Stop()
    token = token + 1
    settleToken = settleToken + 1
    queued = false
    started = false
    for k in pairs(want) do want[k] = nil end
    for k in pairs(dirty) do dirty[k] = nil end
    for k in pairs(obs) do obs[k] = nil end   -- every source's facts, whichever file it lives in
    obs.slots = {}
    combat, ammoWatch, ammoRetries = nil, true, 0
    for _, src in pairs(SOURCES) do
        if src.Reset then pcall(src.Reset) end
    end
    SyncEvents()
end

-- The keys the enabled reminders read, as a set. Every one is read now (so a decision made right after is current),
-- and what is no longer wanted is forgotten, so an old value is never used later.
function ST.Want(keys)
    for key in pairs(want) do
        if not keys[key] then
            want[key] = nil
            dirty[key] = nil
            local kind, arg = Split(key)
            local src = SOURCES[kind]
            if kind == "slot" then obs.slots[tonumber(arg)] = nil
            elseif src and src.Forget then src.Forget(arg, obs)
            else obs[kind] = nil end
            -- the combat events are no longer heard, so what they last said can't be trusted when it is wanted again
            if kind == "combat" then combat = nil end
            if kind == "moving" then moving = nil end
        end
    end
    for key in pairs(keys) do want[key] = true end
    if ST.InWorld() then
        for key in pairs(want) do Read(key, obs) end
    end
    SyncEvents()
end

-- Reads every wanted key again (after entering the world). Returns nothing; the controller decides afresh.
function ST.ReadAll()
    for key in pairs(want) do Read(key, obs) end
    SyncEvents()
end

function ST.Observations() return obs end

-- Reads these keys again now (those still wanted), for a reminder whose answer can change with time alone (a buff
-- running down): an expiry the game sends no event for is still seen. What changed is told on as usual; returns
-- whether anything did.
function ST.Recheck(keys)
    for k in pairs(changed) do changed[k] = nil end
    local any = false
    for _, key in ipairs(keys) do
        if want[key] and Read(key, obs) then changed[key] = true; any = true end
    end
    if any and listener then
        stats.tellings = stats.tellings + 1
        local ok, err = pcall(listener, changed)
        if not ok then R.Fault("reminders", err) end
    end
    return any
end

-- The observations one reminder's conditions need, read now into a table of their own: for the settings window's
-- look at a reminder that isn't running (a draft, or one for another character). The live table is not touched,
-- nothing is listened for and no item is asked for.
function ST.Peek(view)
    local into = { slots = {}, now = GetTime and GetTime() or nil }
    if not ST.InWorld() then return into end
    for _, entry in ipairs(view.leaves) do
        if entry.provider and entry.cond then
            entry.provider.Needs(entry.cond, function(key) Read(key, into) end)
        end
    end
    return into
end

-- Who is playing: { character = "Name - Realm" or nil, class = token or nil }. Reused table.
local ctx = {}
function ST.Context()
    ctx.character = R.Reminders.CharacterKey()
    ctx.isMe = R.Profiles and R.Profiles.IsThisCharacter or nil
    ctx.class = UnitClassBase and Plain(UnitClassBase("player")) or nil
    return ctx
end

-- Whether the game said there is no item with this ID (so it stays without details).
function ST.ItemMissing(id) return missing[id] == true end

-- For /tui diagnostics and the tests: counts only.
function ST.Snapshot()
    local events, keys = 0, 0
    for _ in pairs(registered) do events = events + 1 end
    for _ in pairs(want) do keys = keys + 1 end
    return { started = started, events = events, keys = keys, reads = stats.reads, tellings = stats.tellings,
        eventsSeen = stats.events, asked = stats.asked, unresolved = Unresolved() }
end

function ST.Registered(event) return registered[event] == true end
