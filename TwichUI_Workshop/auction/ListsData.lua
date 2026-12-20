-- Saved item lists for the Auction House (Browse bookmarks and the Lists tab).
-- Presentation data only: stable item identities (item ID + random-suffix ID),
-- optional target quantity and target unit price. Never auction IDs, names or
-- prices. Stored in the Workshop view table beside the other AH preferences;
-- unknown/older data is kept and writes are refused while saved data is held.
local R, W = TwichUI, TwichUI.Workshop
local L = { MAX_LISTS = 50, MAX_ITEMS = 200, NAME_MAX = 40, VERSION = 1 }
W.AuctionLists = L
L.quotes = {} -- session-only live quote cache: key -> {state, unit, at}

local function View(create)
    if W.Queue and W.Queue.Held() and create then return nil end
    local db = type(TwichUIDB) == "table" and TwichUIDB.workshop
    if type(db) ~= "table" then
        if not create or type(TwichUIDB) ~= "table" then return nil end
        db = { v = W.SAVED_VERSION }; TwichUIDB.workshop = db
    end
    if type(db.view) ~= "table" then if not create then return nil end db.view = {} end
    return db.view
end
local function Store(create)
    local v = View(create)
    if not v then return nil end
    local s = v.ahLists
    if type(s) ~= "table" then
        if not create then return nil end
        s = { v = L.VERSION, seq = 0, lists = {} }; v.ahLists = s
    end
    if type(s.lists) ~= "table" then if not create then return nil end s.lists = {} end
    return s
end

-- Identity: item ID plus random-suffix ID (0 = the base item / any variant).
function L.Key(item, suffix)
    item = W.Int(item, 1, W.MAX_ID)
    if not item then return nil end
    return item .. ":" .. (W.Int(suffix, 0, W.MAX_ID) or 0)
end
function L.Ident(key)
    local item, suffix = tostring(key):match("^(%d+):(%d+)$")
    return tonumber(item), tonumber(suffix)
end
local function CleanName(name)
    name = W.Text(name, L.NAME_MAX)
    name = name and name:gsub("^%s+", ""):gsub("%s+$", "")
    return name ~= "" and name or nil
end

function L.Lists()
    local s = Store(false)
    local out = {}
    for _, list in ipairs(s and s.lists or {}) do
        if type(list) == "table" and W.Int(list.id, 1, W.MAX_ID) and type(list.name) == "string" then out[#out + 1] = list end
    end
    return out
end
function L.Get(id)
    for _, list in ipairs(L.Lists()) do if list.id == id then return list end end
end
function L.Create(name, icon)
    name = CleanName(name)
    if not name then return nil, "Enter a list name." end
    local s = Store(true)
    if not s then return nil, "Saved data is read-only right now." end
    if #s.lists >= L.MAX_LISTS then return nil, "List limit reached." end
    s.seq = (W.Int(s.seq, 0, W.MAX_ID) or 0) + 1
    local list = { id = s.seq, name = name, items = {} }
    s.lists[#s.lists + 1] = list
    if icon then L.SetIcon(list.id, icon) end
    return list.id
end
-- Optional list icon: the shared artwork picker's own reference ({kind, id}), validated by R.Artwork. Nothing else
-- about a list depends on it; a missing or unreadable reference just shows the default.
function L.Icon(list)
    local ref = list and list.icon
    if type(ref) ~= "table" or not R.Artwork then return nil end
    local checked = R.Artwork.Check(ref)
    return checked and checked.kind ~= "automatic" and checked or nil
end
function L.SetIcon(id, ref)
    local list = L.Get(id)
    if not (list and Store(true)) then return false end
    if ref == nil or (type(ref) == "table" and ref.kind == "automatic") then list.icon = nil; return true end
    local checked = R.Artwork and R.Artwork.Check(ref)
    if not checked then return false end
    list.icon = { kind = checked.kind, id = checked.id }
    return true
end
function L.Rename(id, name)
    name = CleanName(name)
    local list = L.Get(id)
    if not (name and list and Store(true)) then return false end
    list.name = name
    return true
end
function L.Delete(id)
    local s = Store(true)
    if not s then return false end
    for i, list in ipairs(s.lists) do
        if list.id == id then table.remove(s.lists, i); return true end
    end
    return false
end
local function Find(list, key)
    for i, e in ipairs(list and list.items or {}) do if e.key == key then return e, i end end
end
function L.Has(id, key) return Find(L.Get(id), key) ~= nil end
-- Saved in any list? With exact=false, any variant of the same item counts.
function L.InAny(item, suffix, exact)
    local key = L.Key(item, suffix)
    for _, list in ipairs(L.Lists()) do
        for _, e in ipairs(list.items or {}) do
            if e.key == key or (not exact and e.item == item) then return true end
        end
    end
    return false
end
-- One name per matching list, including any variants when exact is false.
function L.MembershipNames(item, suffix, exact)
    local key, names = L.Key(item, suffix), {}
    for _, list in ipairs(L.Lists()) do
        for _, entry in ipairs(list.items or {}) do
            if entry.key == key or (not exact and entry.item == item) then
                names[#names+1] = list.name
                break
            end
        end
    end
    return names
end
-- Toggle membership; returns the new membership state (or nil, reason).
function L.Toggle(id, item, suffix)
    local key = L.Key(item, suffix)
    local list = L.Get(id)
    if not (key and list and Store(true)) then return nil, "Saved data is read-only right now." end
    local e, i = Find(list, key)
    if e then table.remove(list.items, i); return false end
    if #list.items >= L.MAX_ITEMS then return nil, "That list is full." end
    list.items[#list.items + 1] = { key = key, item = W.Int(item, 1, W.MAX_ID), suffix = W.Int(suffix, 0, W.MAX_ID) or 0 }
    return true
end
function L.Remove(id, key)
    local list = L.Get(id)
    local _, i = Find(list, key)
    if i and Store(true) then table.remove(list.items, i); return true end
    return false
end
function L.Items(id) local list = L.Get(id); return list and list.items or {} end
function L.SetQty(id, key, qty)
    local e = Find(L.Get(id), key)
    if not (e and Store(true)) then return false end
    e.qty = qty ~= nil and W.Int(qty, 1, 100000) or nil
    return qty == nil or e.qty ~= nil
end
function L.SetPrice(id, key, copper)
    local e = Find(L.Get(id), key)
    if not (e and Store(true)) then return false end
    e.price = copper ~= nil and W.Int(copper, 1, W.Prices.MAX_COPPER) or nil
    return copper == nil or e.price ~= nil
end

-- Bags-only count (never bank or alts). All variants of an item ID count.
function L.BagCount(item)
    item = W.Int(item, 1, W.MAX_ID)
    if not item then return nil end
    local fn = C_Item and C_Item.GetItemCount or GetItemCount
    if type(fn) ~= "function" then return nil end
    local ok, n = pcall(fn, item, false)
    return ok and W.Int(n, 0, W.MAX_ID) or nil
end
-- Item ID and random-roll (suffix) from a link: "item:ID:ench:g1:g2:g3:g4:suffix:...". Rolls are negative in links
-- and positive in auction keys; both mean the same roll here (matched by magnitude).
function L.LinkSuffix(link)
    local body = type(link) == "string" and link:match("item:([%-%d:]*)")
    if not body then return nil end
    local f = {}
    for part in (body .. ":"):gmatch("([^:]*):") do f[#f + 1] = part end
    return tonumber(f[7]) or 0
end
-- Exact-roll count in bags. Returns count, verified. A slot of that item whose link can't be read makes the count
-- a lower bound only (verified = false); it is never guessed.
function L.ExactCount(item, suffix)
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil, false end
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    local total, verified = 0, true
    for bag = 0, last do
        local ok, slots = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, ok and W.Int(slots, 0, 200) or 0 do
            local read, info = pcall(C.GetContainerItemInfo, bag, slot)
            if read and type(info) == "table" and info.itemID == item then
                local roll = L.LinkSuffix(info.hyperlink)
                if roll == nil then verified = false
                elseif math.abs(roll) == suffix then total = total + (W.Int(info.stackCount, 1, W.MAX_ID) or 1) end
            end
        end
    end
    return total, verified
end
-- Bags for one entry: "any roll" entries count every copy of the item; exact entries count only that roll.
function L.Bags(entry)
    if (entry.suffix or 0) == 0 then
        local n = L.BagCount(entry.item)
        return n, n ~= nil
    end
    return L.ExactCount(entry.item, entry.suffix)
end
-- nil = unknown (no goal, or an exact roll that can't be verified). Enough known copies always count as covered.
function L.Shortfall(entry, bags, verified)
    if not entry.qty or bags == nil then return nil end
    if bags >= entry.qty then return 0 end
    if verified == false then return nil end
    return entry.qty - bags
end
-- Still needed: a goal is set and the bags don't (or can't be shown to) cover it.
function L.Needs(entry)
    if not entry.qty then return false end
    local bags, verified = L.Bags(entry)
    local short = L.Shortfall(entry, bags, verified)
    return short == nil or short > 0
end
function L.Missing(id)
    local out = {}
    for _, e in ipairs(L.Items(id)) do if L.Needs(e) then out[#out + 1] = e end end
    return out
end
function L.HasTargets(id)
    for _, e in ipairs(L.Items(id)) do if e.qty then return true end end
    return false
end

-- Quotes are session-only and are recorded by the read layer's Finish hook, so
-- a search started from Browse, Lists or anywhere else is remembered. A quote is
-- "live" (buyable context) only while its snapshot is fresh; afterwards it is
-- shown as "last seen" with its age and is never offered as buyable.
local FRESH = 30
-- Real auction keys seen this session (browse and item results). A key built from an item ID alone has the wrong item
-- level for gear, so a request made with it is never answered; only keys the game itself returned are searched.
L.keys = {}
local function Remember(k)
    if type(k) ~= "table" or not W.Int(k.itemID, 1, W.MAX_ID) then return end
    local id = k.itemID .. ":" .. (W.Int(k.itemSuffix, 0, W.MAX_ID) or 0)
    L.keys[id] = { itemID = k.itemID, itemLevel = k.itemLevel or 0, itemSuffix = k.itemSuffix or 0, battlePetSpeciesID = k.battlePetSpeciesID or 0 }
end
function L.KnownKey(item, suffix)
    local k = L.keys[tostring(item) .. ":" .. (suffix or 0)]
    return k and { itemID = k.itemID, itemLevel = k.itemLevel, itemSuffix = k.itemSuffix, battlePetSpeciesID = k.battlePetSpeciesID } or nil
end
-- A Lists price check is a browse by name (the same request Browse makes); the cheapest matching row is the quote.
-- L.awaiting = {query=, item=, suffix=, key=} names the one request whose answer belongs to an entry.
local function Lowest(rows, item, suffix)
    local low
    for _, r in ipairs(rows or {}) do
        local k = r.itemKey
        if k and k.itemID == item and (suffix == 0 or (k.itemSuffix or 0) == suffix) and type(r.unit) == "number" and r.unit > 0 and (not low or r.unit < low) then low = r.unit end
    end
    return low
end
function L.Observe(snapshot)
    if type(snapshot) ~= "table" then return end
    local wall = time and time() or 0
    if snapshot.kind == "browse" or snapshot.kind == "item" then
        for _, r in ipairs(snapshot.rows or {}) do Remember(r.itemKey) end
    end
    local want = L.awaiting
    if want and snapshot.kind == "browse" and snapshot.arg == want.query then
        L.awaiting = nil
        local low = Lowest(snapshot.rows, want.item, want.suffix)
        if low then L.quotes[want.key] = { unit = low, at = snapshot.at, wall = wall, epoch = snapshot.epoch }
        elseif snapshot.complete and #(snapshot.rows or {}) == 0 then L.quotes[want.key] = { none = true, at = snapshot.at, wall = wall, epoch = snapshot.epoch } end
        return
    end
    if snapshot.kind ~= "item" and snapshot.kind ~= "commodity" then return end
    local arg, key = snapshot.arg, nil
    if snapshot.kind == "item" and type(arg) == "table" then key = L.Key(arg.itemID, arg.itemSuffix)
    elseif snapshot.kind == "commodity" then key = L.Key(arg, 0) end
    if not key then return end
    local low
    for _, r in ipairs(snapshot.rows or {}) do
        if type(r.unit) == "number" and r.unit > 0 and (not low or r.unit < low) then low = r.unit end
    end
    if low then L.quotes[key] = { unit = low, at = snapshot.at, wall = wall, epoch = snapshot.epoch }
    elseif snapshot.complete and #(snapshot.rows or {}) == 0 then
        L.quotes[key] = { none = true, at = snapshot.at, wall = wall, epoch = snapshot.epoch }
    end
end
function L.Quote(key) return L.quotes[key] end
-- state: "live" | "none" (live, no listings) | "last" (price + age) | "none-old" | "unchecked".
-- stored = {unit, at} from saved market data (wall-clock at). Pure: all clocks are passed in.
function L.Status(key, stored, now, wall, epoch)
    local q = L.quotes[key]
    if q and q.epoch == epoch and now - q.at >= 0 and now - q.at < FRESH then
        return { state = q.none and "none" or "live", unit = q.unit, at = q.wall }
    end
    local sq = stored and stored.unit and stored.at and stored or nil
    if q and (not sq or q.wall >= sq.at) then
        return { state = q.none and "none-old" or "last", unit = q.unit, at = q.wall, age = math.max(0, wall - q.wall) }
    end
    if sq then return { state = "last", unit = sq.unit, at = sq.at, age = math.max(0, wall - sq.at), market = true } end
    return { state = "unchecked" }
end
-- Does a live price meet the target? Only live quotes count, never cached ones.
function L.AtTarget(entry, status)
    return status and status.state == "live" and entry.price ~= nil and status.unit <= entry.price or false
end
-- Parse "12", "12.5", "12g", "1g 20s", "50s", "5c" into copper. nil, true = blank (clear); false = invalid.
function L.ParseMoney(text)
    text = tostring(text or ""):lower():gsub("[,%s]", "")
    if text == "" then return nil, true end
    local total, rest = 0, text
    if rest:match("^%d*%.?%d+$") then return math.floor(tonumber(rest) * 10000 + 0.5) end
    local unit = { g = 10000, s = 100, c = 1 }
    while rest ~= "" do
        local n, u, tail = rest:match("^(%d*%.?%d+)([gsc])(.*)$")
        if not n then return false end
        total = total + tonumber(n) * unit[u]; rest = tail
    end
    return math.floor(total + 0.5)
end
return L
