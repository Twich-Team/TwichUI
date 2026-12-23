-- TwichUI: Setup Sharing, core
--
-- A "setup" is a copy of the saved settings of the addons you pick.
--
-- Because TwichUI loads before other addons, our ADDON_LOADED handler runs
-- right after the game has read an addon's saved settings from disk and
-- before that addon's own code looks at them. That one moment is used to:
--   * find settings  (scan): note which new data tables each addon brings in,
--                            and keep a copy of them exactly as saved on disk
--   * apply a setup:         swap in the setup's copy (keeping a backup), so
--                            the addon starts as if the files were copied in
--   * undo:                  swap the backup back in
-- Anything that needs that moment is queued and runs after a UI reload.

local R = TwichUI
local ST = {}
R.Setups = ST

local LibSerialize = LibStub("LibSerialize")
local LibDeflate = LibStub("LibDeflate")

local db                     -- TwichUIDB.setup
ST.capture = nil             -- copies taken during a find-settings session (memory only)
ST.report = nil              -- result of the last apply/undo this session
ST.loadedBefore = {}         -- addons that loaded before TwichUI

function ST.CharKey()
    return (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
end
local CharKey = ST.CharKey

---------------------------------------------------------------------------
-- Data helpers
---------------------------------------------------------------------------
local VALUE_OK = { string = true, number = true, boolean = true, table = true }

local function DeepCopy(src, seen)
    if type(src) ~= "table" then return src end
    seen = seen or {}
    if seen[src] then return seen[src] end
    local dst = {}
    seen[src] = dst
    for k, v in next, src do
        local kt, vt = type(k), type(v)
        if (kt == "string" or kt == "number" or kt == "boolean") and VALUE_OK[vt] then
            dst[k] = (vt == "table") and DeepCopy(v, seen) or v
        end
    end
    return dst
end
ST.DeepCopy = DeepCopy

local NODE_CAP = 3000000
local function Inspect(t)
    local nodes, bytes, pure = 0, 0, true
    local seen = {}
    local function walk(x)
        if seen[x] or not pure or nodes > NODE_CAP then return end
        seen[x] = true
        for k, v in next, x do
            nodes = nodes + 1
            local kt, vt = type(k), type(v)
            if kt ~= "string" and kt ~= "number" and kt ~= "boolean" then pure = false return end
            if not VALUE_OK[vt] then pure = false return end
            bytes = bytes + (kt == "string" and #k + 6 or 10)
            if vt == "string" then bytes = bytes + #v + 4
            elseif vt == "table" then bytes = bytes + 4; walk(v)
            else bytes = bytes + 8 end
        end
    end
    walk(t)
    return pure, bytes, nodes > NODE_CAP
end

function ST.FormatSize(b)
    b = b or 0
    if b >= 1048576 then return ("%.1f MB"):format(b / 1048576) end
    if b >= 1024 then return ("%.0f KB"):format(b / 1024) end
    return b .. " B"
end

-- Fingerprint of a settings table: identical settings give identical hashes
-- on every machine, so updates only send what changed.
function ST.Hash(data)
    local ok, str = pcall(LibSerialize.SerializeEx, LibSerialize, { stable = true }, data)
    if not ok then return nil end
    return LibDeflate:Adler32(str) .. ":" .. #str
end

-- Settings-looking names are ticked by default; data stores are not.
local LIKELY = { "db", "setting", "config", "option", "profile", "saved", "vars", "pref", "layout" }
local UNLIKELY = { "price", "cache", "log", "history", "bug", "data$", "stats", "scan", "database", "inventory", "items" }
local SUGGEST_MAX = 2 * 1048576
function ST.Suggest(name, bytes)
    local n = name:lower()
    for _, p in ipairs(UNLIKELY) do if n:find(p) then return false end end
    if (bytes or 0) > SUGGEST_MAX then return false end
    for _, p in ipairs(LIKELY) do if n:find(p) then return true end end
    return false
end

function ST.AddonTitle(owner)
    if not owner then return "?" end
    local ok, _, title = pcall(C_AddOns.GetAddOnInfo, owner)
    title = ok and title or owner
    return (title and title ~= "" and title or owner):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

function ST.AddonState(owner)
    if not owner then return "unknown" end
    if C_AddOns.IsAddOnLoaded(owner) then return "ready" end
    local exists = C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist(owner)
    if exists == false then return "missing" end
    local ok, _, _, _, loadable, reason = pcall(C_AddOns.GetAddOnInfo, owner)
    if ok and reason == "MISSING" then return "missing" end
    -- GetAddOnInfo answers for all characters: an addon turned off for this
    -- character alone still reads as loadable there, so ask about this one.
    local okState, state = pcall(C_AddOns.GetAddOnEnableState, owner, UnitGUID("player"))
    if okState and state == 0 then return "disabled" end
    -- A load-on-demand addon that hasn't loaded yet reads as not loadable
    -- ("DEMAND_LOADED"); it isn't off, its settings apply when it loads.
    if ok and not loadable and reason ~= "DEMAND_LOADED" and reason ~= "DEP_DEMAND_LOADED" then return "disabled" end
    return "ready"
end

---------------------------------------------------------------------------
-- Setups on this machine: the one you made, ones friends sent, and one
-- installed as a file.
---------------------------------------------------------------------------
function ST.Mine() return TwichUIShareDB and TwichUIShareDB.pack end

function ST.Sources()
    local out = {}
    if TwichUI_PackFile and TwichUI_PackFile.pack then
        out[#out + 1] = { key = "file", pack = TwichUI_PackFile.pack, from = TwichUI_PackFile.pack.sourceName or "a file" }
    end
    for sender, pack in pairs(db and db.received or {}) do
        out[#out + 1] = { key = "recv:" .. sender, pack = pack, from = pack.sourceName or Ambiguate(sender, "short") }
    end
    table.sort(out, function(a, b) return (a.pack.created or 0) > (b.pack.created or 0) end)
    return out
end

function ST.SourcePack(key)
    if key == "file" then return TwichUI_PackFile and TwichUI_PackFile.pack end
    local sender = key and key:match("^recv:(.+)$")
    return sender and db.received[sender]
end

---------------------------------------------------------------------------
-- Find settings (you)
---------------------------------------------------------------------------
local known

local function SnapshotGlobals()
    known = {}
    for k in next, _G do known[k] = true end
end

local function ScanNewGlobals(owner)
    local blizzard = owner:find("^Blizzard_") ~= nil
    for k, v in next, _G do
        if not known[k] then
            known[k] = true
            if not blizzard and type(k) == "string" and type(v) == "table"
                and not k:find("^TwichUI") then
                local pure, bytes, huge = Inspect(v)
                if pure and next(v) ~= nil then
                    -- Tables past the size cap are listed but not copied: far too
                    -- big to send, and the copy would sit in memory all session.
                    if not huge then ST.capture[k] = { owner = owner, data = DeepCopy(v) } end
                    db.detected[k] = { owner = owner, bytes = bytes, huge = huge or nil }
                    if huge then db.selection[k] = false
                    elseif db.selection[k] == nil then db.selection[k] = ST.Suggest(k, bytes) end
                end
            end
        end
    end
end

-- forBackup: come back to the backup's addon choice rather than to the send steps.
function ST:FindSettings(forBackup)
    db.scanNext = true
    db.scanBackup = forBackup == true or nil
    ReloadUI()
    R.Print("if your interface did not reload, type /reload to finish.")
end

-- Grouped for the window: { owner, title, tables = { {name, bytes, selected, huge} }, bytes, selectedCount }
function ST:DetectedByAddon()
    local groups = {}
    for name, e in pairs(db.detected) do
        local g = groups[e.owner]
        if not g then
            g = { owner = e.owner, title = ST.AddonTitle(e.owner), tables = {}, bytes = 0, selected = 0 }
            groups[e.owner] = g
        end
        local sel = db.selection[name] and true or false
        g.tables[#g.tables + 1] = { name = name, bytes = e.bytes or 0, selected = sel, huge = e.huge }
        if sel then g.bytes = g.bytes + (e.bytes or 0); g.selected = g.selected + 1 end
    end
    local list = {}
    for _, g in pairs(groups) do
        table.sort(g.tables, function(a, b) return a.name:lower() < b.name:lower() end)
        -- EllesmereUI's saved tables are kept in backups but never shared as tables:
        -- its profiles are shared one at a time (see setup\Ellesmere.lua).
        g.backupOnly = true
        for _, t in ipairs(g.tables) do if not R.Ellesmere.IsTable(t.name) then g.backupOnly = false end end
        list[#list + 1] = g
    end
    table.sort(list, function(a, b) return a.title:lower() < b.title:lower() end)
    return list
end

-- Ticking an addon includes its settings-looking tables (or everything
-- reasonable if none look like settings); unticking removes them all.
function ST:SetAddonSelected(owner, on)
    local any = false
    for name, e in pairs(db.detected) do
        if e.owner == owner then
            local want = on and ST.Suggest(name, e.bytes)
            db.selection[name] = want and true or false
            any = any or want
        end
    end
    if on and not any then
        for name, e in pairs(db.detected) do
            if e.owner == owner and (e.bytes or 0) <= SUGGEST_MAX then db.selection[name] = true end
        end
    end
end

function ST:SetTableSelected(name, on)
    local e = db.detected[name]
    db.selection[name] = (on and not (e and e.huge)) and true or false
end

function ST:SelectSuggested()
    for name, e in pairs(db.detected) do db.selection[name] = ST.Suggest(name, e.bytes) end
end

-- Every part of every scanned addon, except tables too big to share (those can never be ticked).
function ST:SelectAll()
    for name, e in pairs(db.detected) do db.selection[name] = not e.huge end
end

function ST:CanSave() return ST.capture ~= nil end

local function ActiveEditModeString()
    if not (C_EditMode and C_EditMode.ConvertLayoutInfoToString) then return nil end
    local ok, info = pcall(function()
        return EditModeManagerFrame and EditModeManagerFrame.GetActiveLayoutInfo
            and EditModeManagerFrame:GetActiveLayoutInfo()
    end)
    if not ok or not info then return nil end
    local ok2, str = pcall(C_EditMode.ConvertLayoutInfoToString, info)
    if ok2 and type(str) == "string" and #str > 0 then return str, info.layoutName end
end

-- Saves your setup: the ticked addon settings of this session's scan, an EllesmereUI profile if one is chosen,
-- and TwichUI's own settings if they are included. TwichUI's settings and the EllesmereUI profile are live
-- data and need no scan: with none this session, a save keeps the addon settings already saved and renews the
-- live parts.
function ST:SaveMine(includeEditMode)
    local TC = R.TwichConfig
    local withTwichUI = TC and TC.WillInclude()
    if not ST.capture and not withTwichUI then return 0 end
    local tables, count = {}, 0
    local old = ST.Mine()
    if ST.capture then
        for name, sel in pairs(db.selection) do
            local cap = ST.capture[name]
            if sel and cap and not R.Ellesmere.IsTable(name) then
                tables[name] = { owner = cap.owner, data = DeepCopy(cap.data), hash = ST.Hash(cap.data) }
                count = count + 1
            end
        end
    elseif old and type(old.tables) == "table" then
        for name, e in pairs(old.tables) do
            tables[name] = { owner = e.owner, data = DeepCopy(e.data), hash = e.hash }
            count = count + 1
        end
    end
    local eui, euiWhy = R.Ellesmere.Build()
    ST.euiError = euiWhy
    local mine = {
        format = 2,
        created = time(),
        version = ((old and old.version) or 0) + 1,
        source = CharKey(),
        sourceName = (GetUnitName and GetUnitName("player", true)) or UnitName("player"),
        tables = tables,
        eui = eui,
        addons = ST:BuildAddonList(),
    }
    if withTwichUI then mine.twichui = TC.Build() end
    if includeEditMode then
        mine.editMode, mine.editModeName = ActiveEditModeString()
        mine.editModeHash = mine.editMode and LibDeflate:Adler32(mine.editMode) or nil
    end
    TwichUIShareDB.pack = mine
    return count + (eui and 1 or 0) + (mine.twichui and 1 or 0)
end

---------------------------------------------------------------------------
-- What one send carries, built without saving anything. opts = { addons, twichui, eui, editMode } (booleans) takes
-- the addon settings as last saved and reads the live parts now; opts.feature = a TwichUI settings group id takes
-- that one group only. nil when nothing would be carried.
---------------------------------------------------------------------------
function ST:Compose(opts)
    local TC = R.TwichConfig
    local old = ST.Mine()
    local mine = {
        format = 2, created = time(), version = (old and old.version) or 1, source = CharKey(),
        sourceName = (GetUnitName and GetUnitName("player", true)) or UnitName("player"), tables = {},
    }
    -- one or several TwichUI features on their own (opts.features = { [group id] = true })
    local features = opts.features or (opts.feature and { [opts.feature] = true })
    if features then
        local selection, labels, ids = {}, {}, {}
        for _, g in ipairs(TC and TC.Groups() or {}) do
            selection[g.id] = features[g.id] == true
            if features[g.id] then labels[#labels + 1], ids[#ids + 1] = g.label, g.id end
        end
        if #ids == 0 then return nil end
        mine.twichui = TC.Build({ selection = selection })
        mine.scope = #ids == 1 and ids[1] or "features"
        mine.label = #ids == 1 and labels[1] or (#ids .. " features")
        return mine.twichui and mine or nil
    end
    if opts.addons then
        -- this session's scan is the current data; without one, what was last saved
        if ST.capture then
            for name, sel in pairs(db.selection) do
                local cap = ST.capture[name]
                if sel and cap and not R.Ellesmere.IsTable(name) then
                    mine.tables[name] = { owner = cap.owner, data = cap.data, hash = ST.Hash(cap.data) }
                end
            end
            mine.addons = ST:BuildAddonList()
        elseif old then
            for name, e in pairs(old.tables or {}) do
                if not (opts.owners and opts.owners[e.owner] == false) then mine.tables[name] = e end
            end
            mine.addons = old.addons
        end
    end
    if opts.twichui and TC then mine.twichui = TC.Build() end
    if opts.eui then mine.eui = R.Ellesmere.Build() end
    if opts.editMode then
        mine.editMode, mine.editModeName = ActiveEditModeString()
        mine.editModeHash = mine.editMode and LibDeflate:Adler32(mine.editMode) or nil
    end
    mine.addons = mine.addons or {}
    return (next(mine.tables) or mine.twichui or mine.eui or mine.editMode) and mine or nil
end

---------------------------------------------------------------------------
-- Addon list: which addons you have, grouped into "one download" each, with
-- where to get them. Sent along with your configuration so friends get a
-- checklist of what to install.
---------------------------------------------------------------------------
local function Meta(name, field)
    local ok, v = pcall(C_AddOns.GetAddOnMetadata, name, field)
    if ok and type(v) == "string" and v ~= "" then return v end
end

local function CleanTitle(t)
    return (t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function FolderExists(folder)
    if C_AddOns.DoesAddOnExist then
        local ok, e = pcall(C_AddOns.DoesAddOnExist, folder)
        if ok then return e end
    end
    local ok, _, _, _, _, reason = pcall(C_AddOns.GetAddOnInfo, folder)
    return ok and reason ~= "MISSING"
end

local function FolderEnabled(folder)
    local ok, state = pcall(C_AddOns.GetAddOnEnableState, folder, UnitGUID("player"))
    if ok and type(state) == "number" then return state > 0 end
    return true
end

-- Returns a sorted list of groups:
-- { key, title, version, curse, wago, wowi, website, folders = {...}, enabled }
function ST.InstalledAddons()
    local info, order = {}, {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local name, title, _, _, _, security = C_AddOns.GetAddOnInfo(i)
        if name and name ~= R.ADDON and not name:find("^Blizzard_") and security ~= "SECURE" then
            local deps = { pcall(C_AddOns.GetAddOnDependencies, i) }
            table.remove(deps, 1)
            info[name] = {
                folder = name, title = CleanTitle(title ~= "" and title or name),
                version = Meta(name, "Version"),
                curse = Meta(name, "X-Curse-Project-ID"), wago = Meta(name, "X-Wago-ID"),
                wowi = Meta(name, "X-WoWI-ID"), website = Meta(name, "X-Website"),
                lod = C_AddOns.IsAddOnLoadOnDemand(i), enabled = FolderEnabled(name), deps = deps,
            }
            order[#order + 1] = name
        end
    end

    -- Folders that ship together become one entry: same project ID, or a
    -- module like "BigWigs_Plugins" that belongs to an installed "BigWigs".
    local function Parent(name, seen)
        local e = info[name]
        seen = seen or {}
        if seen[name] then return name end
        seen[name] = true
        local prefix = name:match("^(.-)[_%-]") 
        if prefix and prefix ~= name and info[prefix] then return Parent(prefix, seen) end
        if e.lod then
            for _, d in ipairs(e.deps) do
                if type(d) == "string" and info[d] and d ~= name then return Parent(d, seen) end
            end
        end
        return name
    end

    local groups, list = {}, {}
    for _, name in ipairs(order) do
        local e = info[name]
        local root = Parent(name)
        local r = info[root]
        local key = (e.curse and "cf:" .. e.curse) or (r.curse and "cf:" .. r.curse)
            or (e.wago and "wago:" .. e.wago) or (r.wago and "wago:" .. r.wago) or root
        local g = groups[key]
        if not g then
            g = { key = key, folders = {}, enabled = false }
            groups[key] = g
            list[#list + 1] = g
        end
        g.folders[#g.folders + 1] = name
        g.enabled = g.enabled or e.enabled
        -- The main folder (the root, or the shortest name) names the entry.
        local main = (name == root) and (not g.main or #name < #g.main)
        if main or not g.title then
            g.main, g.title, g.version = name, e.title, e.version
        end
        g.curse = g.curse or e.curse
        g.wago = g.wago or e.wago
        g.wowi = g.wowi or e.wowi
        g.website = g.website or e.website
    end
    for _, g in ipairs(list) do table.sort(g.folders) end
    table.sort(list, function(a, b) return a.title:lower() < b.title:lower() end)
    return list
end

local function UrlEncode(s)
    return (s:gsub("[^%w%-_%.~ ]", ""):gsub(" ", "%%20"))
end

-- Best place to download an entry, and what to call that place.
function ST.AddonLink(g)
    if g.curse then return "https://www.curseforge.com/projects/" .. g.curse, "CurseForge" end
    if g.wago then return "https://addons.wago.io/addons/" .. g.wago, "Wago" end
    if g.wowi then return "https://www.wowinterface.com/downloads/info" .. g.wowi, "WoWInterface" end
    if g.website and g.website:find("^https?://") then return g.website, "Website" end
    return "https://www.curseforge.com/wow/search?search=" .. UrlEncode(g.title or ""), "Search"
end

-- On the receiving side: installed / off / missing, for a recommended entry.
function ST.AddonInstallState(entry)
    local anyExists, anyOn = false, false
    for _, folder in ipairs(entry.folders or {}) do
        if FolderExists(folder) then
            anyExists = true
            if FolderEnabled(folder) then anyOn = true end
        end
    end
    if anyOn then return "installed" end
    if anyExists then return "off" end
    return "missing"
end

function ST:IsRecommended(g)
    local v = db.recommend[g.key]
    if v == nil then return g.enabled end
    return v
end

function ST:SetRecommended(key, on) db.recommend[key] = on and true or false end

function ST:BuildAddonList()
    local out = {}
    for _, g in ipairs(ST.InstalledAddons()) do
        if ST:IsRecommended(g) then
            out[g.key] = {
                title = g.title, version = g.version, curse = g.curse, wago = g.wago,
                wowi = g.wowi, website = g.website, folders = g.folders,
            }
        end
    end
    return out
end

-- Update just the addon list in your saved configuration (no reload needed).
function ST:UpdateSavedAddonList()
    local mine = ST.Mine()
    if not mine then return false end
    mine.addons = ST:BuildAddonList()
    mine.created = time()
    mine.version = (mine.version or 0) + 1
    return true
end

function ST.SortedRecommended(pack)
    local list = {}
    for key, e in pairs(pack and pack.addons or {}) do
        local item = ST.DeepCopy(e)
        item.key = key
        item.state = ST.AddonInstallState(item)
        list[#list + 1] = item
    end
    local rank = { missing = 1, off = 2, installed = 3 }
    table.sort(list, function(a, b)
        if rank[a.state] ~= rank[b.state] then return rank[a.state] < rank[b.state] end
        return (a.title or ""):lower() < (b.title or ""):lower()
    end)
    return list
end

-- Backups (restore points, which carry an id) keep EllesmereUI's tables and put
-- them back as a whole. A setup from someone else never applies them: it offers
-- an EllesmereUI profile instead (see setup\Ellesmere.lua).
local function SharedTable(pack, name)
    return not (pack and pack.id) and R.Ellesmere.IsTable(name)
end

function ST.CountAddons(pack)
    local owners, n = {}, 0
    for name, e in pairs(pack and pack.tables or {}) do
        if e.owner and not owners[e.owner] and not SharedTable(pack, name) then owners[e.owner] = true; n = n + 1 end
    end
    return n
end

function ST.PackBytes(pack)
    local total = pack and pack.eui and type(pack.eui.str) == "string" and #pack.eui.str or 0
    if pack and type(pack.twichui) == "table" and R.TwichConfig then total = total + R.TwichConfig.Bytes(pack.twichui) end
    for _, e in pairs(pack and pack.tables or {}) do
        local _, b = Inspect(e.data or {})
        total = total + b
    end
    return total
end

---------------------------------------------------------------------------
-- Apply / use on alt / undo (queued for the next load)
---------------------------------------------------------------------------
local pending, results

local function PointProfiles(t, packData, source, me)
    if type(t) ~= "table" or type(packData) ~= "table" then return end
    if type(t.profileKeys) == "table" and type(t.profiles) == "table" then
        local pk = type(packData.profileKeys) == "table" and packData.profileKeys or {}
        local prof = pk[source]
        if not (prof and t.profiles[prof]) and t.profiles.Default then prof = "Default" end
        if prof and t.profiles[prof] then t.profileKeys[me] = prof end
    end
    if type(t.namespaces) == "table" and type(packData.namespaces) == "table" then
        for ns, sub in pairs(t.namespaces) do PointProfiles(sub, packData.namespaces[ns], source, me) end
    end
end

local function Replace(name, newData)
    local cur = rawget(_G, name)
    if newData == nil then
        _G[name] = nil
    elseif type(cur) == "table" then
        wipe(cur)
        for k, v in pairs(DeepCopy(newData)) do cur[k] = v end
    else
        _G[name] = DeepCopy(newData)
    end
end

local function Backup(name, stamp)
    local me = CharKey()
    TwichUIBackupDB[me] = TwichUIBackupDB[me] or {}
    local b = TwichUIBackupDB[me]
    if b.stamp ~= stamp then b.stamp = stamp; b.created = time(); b.tables = {} end
    if b.tables[name] == nil then
        local cur = rawget(_G, name)
        b.tables[name] = { present = cur ~= nil, data = type(cur) == "table" and DeepCopy(cur) or cur }
    end
end

local function PendingPack() return pending and ST.SourcePack(pending.source) end

local function OwnerOf(name)
    local pack = PendingPack()
    local entry = pack and type(pack.tables) == "table" and pack.tables[name]
    local o = type(entry) == "table" and entry.owner
    if o then return o end
    local b = TwichUIBackupDB[CharKey()]
    return b and b.owners and b.owners[name]
end

-- A setup only ever replaces addon settings tables. Names come from whoever
-- made the setup (a friend, a pasted backup, a file), so they are checked the
-- same way wherever they arrive: ValidName is about the name alone; SafeName
-- also looks at what that name is in the game right now.
local NEVER = { _G = true, _ENV = true }
function ST.ValidName(name)
    return type(name) == "string" and #name <= 128 and name:find("^[%a_][%w_]*$") ~= nil
        and not name:find("^TwichUI") and not NEVER[name]
end

-- Never touch TwichUI's own data, the global table, or anything in the game that
-- holds code: saved settings are plain data, so a name that is already taken by a
-- table with functions in it (string, SlashCmdList, ...) is not a settings table.
function ST.SafeName(name)
    if not ST.ValidName(name) then return false end
    local cur = rawget(_G, name)
    if cur == nil then return true end
    if type(cur) ~= "table" then return false end
    return (Inspect(cur))
end

-- One entry of a setup or backup: { owner = addon folder, data = table }.
function ST.ValidEntry(name, e)
    return ST.ValidName(name) and type(e) == "table" and type(e.owner) == "string"
        and #e.owner > 0 and #e.owner <= 128 and type(e.data) == "table"
end

-- Settings from outside are plain data of bounded depth and size before they go anywhere.
-- Returns true, or false and a short reason code.
ST.LIMITS = { depth = 64, nodes = 3000000, string = 2 * 1048576, key = 4096 }
function ST.CheckData(root)
    if type(root) ~= "table" then return false, "not-a-table" end
    local L = ST.LIMITS
    local nodes, onPath, seen = 0, {}, {}
    local function walk(t, depth)
        if depth > L.depth then return "too-deep" end
        onPath[t], seen[t] = true, true
        for k, v in next, t do
            nodes = nodes + 1
            if nodes > L.nodes then return "too-large" end
            local kt, vt = type(k), type(v)
            if kt == "string" then
                if #k > L.key then return "key-too-long" end
            elseif kt ~= "number" and kt ~= "boolean" then
                return "bad-key"
            end
            if vt == "string" then
                if #v > L.string then return "string-too-long" end
            elseif vt == "table" then
                if onPath[v] then return "cycle" end
                if not seen[v] then
                    local why = walk(v, depth + 1)
                    if why then return why end
                end
            elseif vt ~= "number" and vt ~= "boolean" then
                return "bad-value"
            end
        end
        onPath[t] = nil
    end
    local why = walk(root, 1)
    if why then return false, why end
    return true
end

local function Skip(name)
    results.skipped[#results.skipped + 1] = name
    pending.tables[name] = nil
end

local function ApplyOne(name)
    local mode = pending.mode
    if mode == "undo" then
        local b = TwichUIBackupDB[CharKey()]
        local e = b and type(b.tables) == "table" and b.tables[name]
        if type(e) == "table" and ST.ValidName(name) and (not e.present or ST.CheckData(e.data)) then
            Replace(name, e.present and e.data or nil)
        end
    else
        local pack = PendingPack()
        local entry = pack and type(pack.tables) == "table" and pack.tables[name]
        if not entry then pending.tables[name] = nil return end
        if not ST.SafeName(name) then Skip(name) return end
        -- The same rules whether the setup came from a friend, a pasted backup, a restore point or a file.
        if not ST.ValidEntry(name, entry) or not ST.CheckData(entry.data) then
            R.Persist.Repair("apply-entry-rejected")
            Skip(name)
            return
        end
        -- Never replace EllesmereUI's whole saved table with someone else's.
        if R.Ellesmere.Blocked(pending.source, name) then Skip(name) return end
        if mode == "apply" then
            Backup(name, pending.stamp)
            -- nothing is replaced unless a separate copy of what was there is now stored
            local mine = TwichUIBackupDB[CharKey()]
            local kept = mine and mine.tables and mine.tables[name]
            local cur = rawget(_G, name)
            if not kept or (type(cur) == "table" and (kept.data == nil or rawequal(kept.data, cur))) then
                Skip(name)
                return
            end
            Replace(name, entry.data)
        end
        PointProfiles(rawget(_G, name), entry.data, pack.source, CharKey())
    end
    results.done[#results.done + 1] = name
    pending.tables[name] = nil
end

local function ProcessOwner(owner)
    if not pending then return end
    for name in pairs(pending.tables) do
        if OwnerOf(name) == owner then ApplyOne(name) end
    end
    -- Load-on-demand addons get here after login; finish up once they're all in.
    if pending.announced and next(pending.tables) == nil then
        db.pending = nil
        pending = nil
    end
end

-- mode: "apply" | "alt" | "undo"; names: settings tables; sourceKey: which setup
function ST:Queue(mode, names, sourceKey)
    local t = {}
    for _, n in ipairs(names) do t[n] = true end
    local pack = ST.SourcePack(sourceKey)
    db.pending = { mode = mode, tables = t, source = sourceKey, stamp = pack and pack.created or 0, char = CharKey() }
    if mode == "apply" and pack then
        local me = CharKey()
        -- With its tables from the start: a slot holding only owners would not read as an Undo copy next load.
        TwichUIBackupDB[me] = TwichUIBackupDB[me] or { tables = {} }
        local owners = TwichUIBackupDB[me].owners or {}
        for _, n in ipairs(names) do owners[n] = pack.tables[n] and pack.tables[n].owner end
        TwichUIBackupDB[me].owners = owners
    end
    ReloadUI()
    R.Print("if your interface did not reload, type /reload to finish.")
end

function ST:HasBackup()
    local b = TwichUIBackupDB and TwichUIBackupDB[CharKey()]
    return b and b.tables and next(b.tables) ~= nil
end

function ST:BackupNames()
    local b = TwichUIBackupDB[CharKey()]
    local out = {}
    if b and b.tables then for n in pairs(b.tables) do out[#out + 1] = n end end
    return out
end

-- For the window: a setup grouped by addon, with install state.
function ST.PackByAddon(pack)
    local groups = {}
    for name, e in pairs(pack and pack.tables or {}) do
        if not SharedTable(pack, name) then
            local g = groups[e.owner or "?"]
            if not g then
                g = { owner = e.owner, title = ST.AddonTitle(e.owner), state = ST.AddonState(e.owner), tables = {} }
                groups[e.owner or "?"] = g
            end
            g.tables[#g.tables + 1] = name
        end
    end
    local list = {}
    for _, g in pairs(groups) do table.sort(g.tables); list[#list + 1] = g end
    table.sort(list, function(a, b) return a.title:lower() < b.title:lower() end)
    return list
end

-- What applying one addon's settings (a PackByAddon group) would do here:
-- "replace" the settings you have, add "new" ones (the addon is loaded and
-- has none yet), or nothing yet because it's "missing" or "disabled".
-- An addon that hasn't loaded can't be checked, so it counts as "replace".
function ST.ApplyEffect(g)
    if g.state == "missing" or g.state == "disabled" then return g.state end
    if not (g.owner and C_AddOns.IsAddOnLoaded(g.owner)) then return "replace" end
    for _, name in ipairs(g.tables) do
        local cur = rawget(_G, name)
        if type(cur) == "table" and next(cur) ~= nil then return "replace" end
    end
    return "new"
end

function ST:RemoveReceived(sender)
    if db.received then db.received[sender] = nil end
end

---------------------------------------------------------------------------
-- Stored data: everything TwichUI keeps between sessions, with sizes, so it
-- can be cleaned up. The game loads all saved data at every login.
---------------------------------------------------------------------------
function ST.SizeOf(t)
    if type(t) ~= "table" then return 0 end
    local _, b = Inspect(t)
    return b
end

function ST:DeleteMine() TwichUIShareDB.pack = nil end

function ST:DeleteBackup(charKey) TwichUIBackupDB[charKey] = nil end

function ST:ClearSearch()
    wipe(db.detected)
    wipe(db.selection)
    ST.capture = nil
end

-- { key, kind, label, detail, bytes, remove = fn }
function ST.StorageItems()
    local items = {}
    local mine = ST.Mine()
    if mine then
        items[#items + 1] = {
            key = "mine", kind = "Your configuration",
            label = "Your saved configuration",
            detail = ("version %d, %d addons with settings%s"):format(mine.version or 1, ST.CountAddons(mine),
                type(mine.twichui) == "table" and mine.twichui.status == "ok" and ", TwichUI settings" or ""),
            bytes = ST.SizeOf(mine), remove = function() ST:DeleteMine() end,
            warn = "Friends keep the copy they already have. You can save a new one any time.",
        }
    end
    for sender, pack in pairs(db.received or {}) do
        items[#items + 1] = {
            key = "recv:" .. sender, kind = "Shared with you",
            label = ("From %s"):format(pack.sourceName or sender),
            detail = ("version %d, received %s"):format(pack.version or 1, date("%b %d", pack.received or pack.created or 0)),
            bytes = ST.SizeOf(pack), remove = function() ST:RemoveReceived(sender) end,
            warn = "Settings you already applied stay. They can send it again if you want it back.",
        }
    end
    for charKey, b in pairs(TwichUIBackupDB or {}) do
        if type(b) == "table" and b.tables and next(b.tables) then
            items[#items + 1] = {
                key = "backup:" .. charKey, kind = "Undo backup",
                label = ("Undo backup for %s"):format(charKey),
                detail = ("from %s"):format(date("%b %d", b.created or 0)),
                bytes = ST.SizeOf(b), remove = function() ST:DeleteBackup(charKey) end,
                warn = "Without it, Undo can't restore that character's earlier settings.",
            }
        end
    end
    local tc = R.TwichConfig and R.TwichConfig.StorageItem()
    if tc then items[#items + 1] = tc end
    if next(db.detected or {}) then
        items[#items + 1] = {
            key = "search", kind = "Settings search",
            label = "Last \"Find my addon settings\" results",
            detail = "the list of addons and what you ticked",
            bytes = ST.SizeOf(db.detected) + ST.SizeOf(db.selection),
            remove = function() ST:ClearSearch() end,
            warn = "Your saved configuration isn't affected. Search again next time you want to change it.",
        }
    end
    table.sort(items, function(a, b) return a.bytes > b.bytes end)
    return items
end

---------------------------------------------------------------------------
-- Checking what was saved (structure only; contents are the sender's or the addon's)
-- Run once at load. A repair removes only what cannot be used, and says so by code (R.Persist.Repair).
-- Received setups, your own setup and undo backups can all be had again, so a damaged one is dropped
-- rather than guessed at; restore points are looked after by setup/Restore.lua.
---------------------------------------------------------------------------
local function Repair(code, n) R.Persist.Repair(code, n) end

-- Drops entries of t that fail ok(key, value); returns how many.
local function DropIf(t, bad, code)
    local n = 0
    for k, v in pairs(t) do
        if bad(k, v) then t[k] = nil; n = n + 1 end
    end
    if n > 0 then Repair(code, n) end
    return n
end

-- What the windows and the apply code need of an entry before they can look at it. Whether the name
-- may be applied is ST.ValidEntry's question, asked when applying (a refused name is reported as skipped).
function ST.EntryShape(name, e)
    return type(name) == "string" and type(e) == "table" and type(e.owner) == "string" and type(e.data) == "table"
end

-- Tables of a setup or backup: an entry that cannot be read goes.
local function CleanTables(tables, code)
    return DropIf(tables, function(name, e) return not ST.EntryShape(name, e) end, code)
end

local function Text(v) return type(v) == "string" and v or nil end
local function Num(v) return type(v) == "number" and v == v and v or nil end

-- A setup (yours, or one received): the labels and numbers around its tables.
local function CleanPackFields(pack)
    local reset = 0
    local function Field(key, clean)
        if pack[key] ~= nil and clean(pack[key]) == nil then pack[key] = nil; reset = reset + 1 end
    end
    for _, key in ipairs({ "created", "version", "received" }) do Field(key, Num) end
    for _, key in ipairs({ "source", "sourceName", "sender", "editMode", "editModeName", "scope", "label" }) do Field(key, Text) end
    if pack.eui ~= nil and type(pack.eui) ~= "table" then pack.eui = nil; reset = reset + 1 end
    -- TwichUI's own settings (setup/TwichConfig.lua): its contents were checked when they arrived and are
    -- checked again when reviewed and applied; here only the shape the windows read.
    if pack.twichui ~= nil then
        local t = pack.twichui
        if type(t) ~= "table" or (t.status == "ok" and type(t.groups) ~= "table") then
            pack.twichui = nil; reset = reset + 1
        end
    end
    if pack.addons ~= nil then
        if type(pack.addons) ~= "table" then
            pack.addons = nil; reset = reset + 1
        else
            reset = reset + DropIf(pack.addons, function(k, e) return type(k) ~= "string" or type(e) ~= "table" end, "pack-field-reset")
        end
    end
    if reset > 0 then Repair("pack-field-reset", reset) end
end

ST.CleanPackFields = CleanPackFields

function ST.NormalizeStores()
    -- Your own shareable setup.
    local pack = TwichUIShareDB.pack
    if pack ~= nil then
        if type(pack) ~= "table" or type(pack.tables) ~= "table" then
            TwichUIShareDB.pack = nil
            Repair("share-pack-dropped")
        else
            CleanTables(pack.tables, "setup-table-dropped")
            CleanPackFields(pack)
        end
    end
    -- Undo backups, one per character: { stamp, created, tables = { [name] = { present, data } }, owners }.
    for charKey, b in pairs(TwichUIBackupDB) do
        -- A slot with no tables yet (a first apply queued by an earlier build) keeps its owners: Undo needs them.
        if type(b) == "table" and b.tables == nil then b.tables = {} end
        if type(charKey) ~= "string" or type(b) ~= "table" or type(b.tables) ~= "table" then
            TwichUIBackupDB[charKey] = nil
            Repair("backup-dropped")
        else
            DropIf(b.tables, function(name, e)
                return type(name) ~= "string" or type(e) ~= "table" or (e.present and type(e.data) ~= "table")
            end, "setup-table-dropped")
            if b.owners ~= nil then
                if type(b.owners) ~= "table" then b.owners = nil
                else DropIf(b.owners, function(name, owner) return type(name) ~= "string" or type(owner) ~= "string" end, "pack-field-reset") end
            end
            if b.created ~= nil and not Num(b.created) then b.created = nil end
        end
    end
end

local SETUP_TABLES = { "detected", "selection", "received", "trusted", "recommend" }
local PENDING_MODES = { apply = true, alt = true, undo = true }

function ST.NormalizeDb(d)
    for _, key in ipairs(SETUP_TABLES) do
        if d[key] ~= nil and type(d[key]) ~= "table" then Repair("container-not-table") end
        if type(d[key]) ~= "table" then d[key] = {} end
    end
    -- The last "find my addon settings" result: names, owners and sizes. Searching again rebuilds it.
    DropIf(d.detected, function(name, e) return type(name) ~= "string" or type(e) ~= "table" or type(e.owner) ~= "string" end, "list-entry-dropped")
    DropIf(d.selection, function(name, v) return type(name) ~= "string" or type(v) ~= "boolean" end, "list-entry-dropped")
    DropIf(d.recommend, function(key, v) return type(key) ~= "string" or type(v) ~= "boolean" end, "list-entry-dropped")
    DropIf(d.trusted, function(sender, v) return type(sender) ~= "string" or v ~= true end, "list-entry-dropped")
    -- Setups received from friends.
    DropIf(d.received, function(sender, pack)
        return type(sender) ~= "string" or type(pack) ~= "table" or type(pack.tables) ~= "table"
    end, "received-pack-dropped")
    for _, pack in pairs(d.received) do
        CleanTables(pack.tables, "setup-table-dropped")
        CleanPackFields(pack)
    end
    -- One-shot flags and jobs handed from one load to the next.
    if d.scanNext ~= nil and d.scanNext ~= true then d.scanNext = nil end
    if d.restoreNext ~= nil and type(d.restoreNext) ~= "string" then d.restoreNext = nil end
    if d.scanBackup ~= nil and d.scanBackup ~= true then d.scanBackup = nil end
    if d.lastScan ~= nil and not Num(d.lastScan) then d.lastScan = nil end
    local p = d.pending
    if p ~= nil then
        -- An undo has no source (it puts back this character's Undo copy), so only an apply needs one.
        if type(p) ~= "table" or not PENDING_MODES[p.mode] or type(p.tables) ~= "table"
            or (p.mode ~= "undo" and type(p.source) ~= "string") or type(p.char) ~= "string" then
            d.pending = nil
            Repair("pending-dropped")
        else
            DropIf(p.tables, function(name, v) return type(name) ~= "string" or v ~= true end, "pending-dropped")
            if Num(p.stamp) == nil then p.stamp = 0 end
        end
    end
    -- Which of TwichUI's own settings go into your setup (setup/TwichConfig.lua), and the Undo copy of the last
    -- import of someone else's.
    local tw = d.twichui
    if tw ~= nil then
        if type(tw) ~= "table" then d.twichui = nil
        else
            if type(tw.included) ~= "boolean" then tw.included = false end
            if type(tw.skip) ~= "table" then tw.skip = {} end
            DropIf(tw.skip, function(id, v) return type(id) ~= "string" or v ~= true end, "list-entry-dropped")
        end
    end
    local undo = d.twichUndo
    if undo ~= nil then
        if type(undo) ~= "table" or type(undo.profile) ~= "string" or type(undo.fields) ~= "table" then
            d.twichUndo = nil
            Repair("backup-dropped")
        else
            if type(undo.weights) ~= "table" then undo.weights = {} end
            if undo.custom ~= nil and type(undo.custom) ~= "table" then undo.custom = nil end
            DropIf(undo.fields, function(_, u) return type(u) ~= "table" or type(u.g) ~= "string" or type(u.s) ~= "string"
                or type(u.k) ~= "string" or type(u.had) ~= "boolean" end, "list-entry-dropped")
        end
    end
    -- EllesmereUI profile bookkeeping (setup/Ellesmere.lua).
    local eui = d.eui
    if eui ~= nil then
        if type(eui) ~= "table" then d.eui = nil
        else
            for _, key in ipairs({ "imports", "ids", "last" }) do
                if eui[key] ~= nil and type(eui[key]) ~= "table" then eui[key] = nil end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Load-time work
---------------------------------------------------------------------------
R:OnInit(function()
    if type(TwichUIDB.setup) ~= "table" then TwichUIDB.setup = {} end
    db = TwichUIDB.setup
    ST.NormalizeDb(db)
    ST.NormalizeStores()
    ST.db = db

    for i = 1, C_AddOns.GetNumAddOns() do
        local name = C_AddOns.GetAddOnInfo(i)
        if name ~= R.ADDON and C_AddOns.IsAddOnLoaded(i) then ST.loadedBefore[name] = true end
    end

    if not R:Enabled("setupSharing") then db.scanNext = nil; return end

    if db.scanNext then
        db.scanNext = nil
        wipe(db.detected)
        db.lastScan = time()
        SnapshotGlobals()
        ST.capture = {}
    end

    local p = db.pending
    if p and p.char == CharKey() then
        pending = p
        results = { mode = p.mode, done = {}, skipped = {}, late = {} }
        for name in pairs(p.tables) do
            local owner = OwnerOf(name)
            if owner and ST.loadedBefore[owner] then
                ApplyOne(name)
                results.late[#results.late + 1] = name
            elseif p.mode ~= "undo" and rawget(_G, name) ~= nil then
                -- Its addon hasn't loaded yet, so a global that already exists
                -- isn't that addon's saved settings. Leave it alone.
                Skip(name)
            end
        end
    end
end)

R:On("ADDON_LOADED", function(name)
    if name == R.ADDON or not db then return end
    if known then ScanNewGlobals(name) end
    if pending then ProcessOwner(name) end
end)

R:On("PLAYER_LOGIN", function()
    if not db then return end
    if db.receiveDone then
        -- the guided receive finished with a reload: show its last step
        C_Timer.After(1, function() if R.OpenSettings then R:OpenSettings("sharing") end end)
    end
    if known then
        known = nil
        local groups = ST:DetectedByAddon()
        R.Print("found settings for %d addons. Pick what to share in the window.", #groups)
        if db.scanBackup then
            db.scanBackup = nil
            C_Timer.After(1, function()
                R.BackupResume = true
                if R.OpenSettings and R:OpenSettings("profiles") and R.SettingsCenter then R.SettingsCenter.OpenBackups() end
            end)
        elseif not db.restoreNext then
            C_Timer.After(1, function()
                -- back to the send steps in the Settings Center, where the scan was asked for
                R.SharingResume = "send"
                if not (R.OpenSettings and R:OpenSettings("sharing")) and R.Window then R.Window:Show("share") end
            end)
        end
    end
    if pending then
        for name in pairs(pending.tables) do
            local owner = OwnerOf(name)
            local lod = owner and C_AddOns.IsAddOnLoadOnDemand(owner)
            if not (lod and ST.AddonState(owner) ~= "missing") then
                results.skipped[#results.skipped + 1] = name
                pending.tables[name] = nil
            end
        end
        local finished = next(pending.tables) == nil
        if finished then db.pending = nil end
        ST.report = results
        -- Say it once. What's left waits for a load-on-demand addon and is
        -- applied when it loads (this session or a later one).
        if not pending.announced then
            pending.announced = true
            local n = #results.done
            if results.mode == "undo" then
                R.Print("restored your previous settings (%d).", n)
            elseif results.mode == "alt" then
                R.Print("this character now uses the shared addon configuration (%d).", n)
            else
                R.Print("addon configuration applied (%d settings). Sharing in Settings can put your previous settings back.", n)
            end
            if #results.skipped > 0 then
                R.Print("skipped %d: the addon isn't installed or enabled, or it isn't a settings table.", #results.skipped)
            end
            if #results.late > 0 then
                R.Print("some addons load before TwichUI; /reload once more to be sure they picked it up.")
            end
        end
        if finished then pending = nil end
    end
end)
