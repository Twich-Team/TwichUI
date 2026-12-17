-- Adventure Center: shared identities. One normalized form for instances, encounters, items and players, used by
-- the Journal, Loot Index, tracker, Player Journal and Group Finder badges alike.
--
-- Instances use the client's instance ID (GetInstanceInfo's 8th return, the same IDs as map/Data.lua and
-- groupfinder/Art.lua). Bosses are "<contentID>:<n>" (their order in Content.lua) so a boss stays one record whether
-- the client reported it by BOSS_KILL, ENCOUNTER_END or both.
-- Players: Forever's UnitName returns a first name and a SURNAME, not a realm (Blizzard_FrameXMLUtil/Camelot/NameUtil.lua),
-- and the Group Finder gives the same full name. A player is keyed by that full name exactly as the client shows it
-- (whitespace collapsed); it is never split to find a realm. The GUID is kept when the client gives one and wins.
local R = TwichUI
local A = R.Adventure or {}
R.Adventure = A
local I = {}
A.Ids = I

-- A value the client keeps secret (issecretvalue) is never compared, stored or shown: it reads as nil.
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
I.Plain = Plain

function I.Boss(instanceID, index) return instanceID .. ":" .. index end

-- The full name as one key. Accepts the display form ("Ezes Bubblydoom") or UnitName's two parts.
function I.Player(name, surname)
    name, surname = Plain(name), Plain(surname)
    if type(name) ~= "string" then return nil end
    if type(surname) == "string" and surname ~= "" then name = name .. " " .. surname end
    name = name:gsub("%s+", " "):match("^%s*(.-)%s*$")
    if name == "" or #name > 80 or name:find("[|%c]") then return nil end
    return name, name:match("^(%S+)")
end

-- The unit's identity as the client gives it. Nil while the client keeps identity secret.
function I.Unit(unit)
    if not (UnitExists and Plain(UnitExists(unit))) then return nil end
    local full = Plain(GetUnitName and GetUnitName(unit, true))
    local key, first = I.Player(full)
    if not key then key, first = I.Player(UnitName(unit)) end
    if not key then return nil end
    local guid = Plain(UnitGUID and UnitGUID(unit))
    local _, class = nil, nil
    if UnitClass then _, class = UnitClass(unit) end
    class = Plain(class)
    return { key = key, name = key, first = first, guid = type(guid) == "string" and guid or nil, class = type(class) == "string" and class or nil }
end

-- First name (lowercased) -> { key, ... } over the Player Journal, built once and rebuilt only after a change.
local byFirst
function I.Invalidate() byFirst = nil end
local function Index()
    if byFirst then return byFirst end
    byFirst = {}
    for key in pairs(A.Store.DB().players) do
        local first = key:match("^(%S+)")
        if first then
            first = first:lower()
            byFirst[first] = byFirst[first] or {}
            table.insert(byFirst[first], key)
        end
    end
    return byFirst
end

-- Finds a Player Journal record for a name the client gave. Returns record, key, how:
--   "guid"  the GUID matched; "exact" the full name matched exactly;
--   "ambiguous" (no record) a name without a surname that one or more records share, or a different full name with
--   the same first name: never treated as the same person; callers show "possible match".
function I.Find(name, guid)
    local db = A.Store.DB()
    guid = Plain(guid)
    if type(guid) == "string" then
        for key, p in pairs(db.players) do if p.guid == guid then return p, key, "guid" end end
    end
    local key, first = I.Player(name)
    if not key then return nil end
    local p = db.players[key]
    if p then
        if type(guid) == "string" and p.guid and p.guid ~= guid then return nil, nil, "ambiguous", { key } end
        return p, key, "exact"
    end
    if key:find(" ", 1, true) then return nil end
    local list = Index()[first:lower()]
    if list and #list > 0 then return nil, nil, "ambiguous", list end
    return nil
end
