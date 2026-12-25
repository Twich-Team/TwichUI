-- Versioned account-wide release discovery, independent of character profiles and backups.
-- Only immutable, implemented destinations enter the manifest. Retired IDs are discarded
-- on the next explicit write so persistent data remains bounded by the manifest.
local R = TwichUI
local D = { VERSION = 1, RELEASE = "2.8" }
R.SettingsDiscovery = D

D.entries = {
    { id = "2.8-living-forge", kind = "New", page = "livingForge", icon = "appearance", title = "Living Forge",
        description = "Lit metal, gentle movement and bars that follow where you are." },
    { id = "2.7-action-bars", kind = "New", page = "actionBars", icon = "reminderShow", title = "Action Bars",
        description = "TwichUI's own action bars, with your spells and keys as they are. Off until you choose them." },
    { id = "2.7-bindings", kind = "New", page = "bindings", icon = "quickKeybind", title = "Key bindings",
        description = "Give a key a spell, item or macro and choose who it goes to. Your game bindings stay as they are." },
    { id = "2.7-radial", kind = "New", page = "radial", icon = "diagOperations", title = "Radial menu",
        description = "Hold one key, move towards a choice and let go. Off until you turn it on." },
    { id = "2.6-support", kind = "New", page = "support", icon = "troubleshooting", title = "Support Center",
        description = "See errors TwichUI ran into and send one to a friend with a single click." },
    { id = "2.6-timeflow", kind = "New", page = "timeflow", icon = "timeflow", title = "Timeflow",
        description = "A timeline of your own cooldowns that flows toward NOW. It only shows them; you do the casting." },
    { id = "2.5-home", kind = "Updated", page = "overview", icon = "workspaceHome", art = "settingsCustomize",
        title = "Settings home", description = "Jump to recent features, customize the interface and manage your active profile." },
    { id = "2.5-explore", kind = "New", page = "explore", icon = "settingsDiscover", art = "settingsExplore",
        title = "Explore TwichUI", description = "Browse illustrated features by workspace and see their current status." },
    { id = "2.5-healer-preview", kind = "Updated", page = "healerWatch", icon = "healerWatch",
        title = "Healer Watch preview", description = "Inspect simulated healer states and select preview elements to configure them." },
    { id = "2.5-tracker-canvas", kind = "Updated", page = "adventureTracker", icon = "navigation",
        title = "Dungeon Tracker editor", description = "Edit the tracker directly on a canvas, with controls for whatever you select and a Quiet Forged frame." },
    { id = "2.5-tooltips", kind = "New", page = "tooltips", icon = "workspaceInterface",
        title = "Tooltips", description = "Tooltip settings, including the Tooltip Designer, have their own page under Interface." },
    { id = "2.5-rules-loot", kind = "Updated", page = "lootRules", icon = "lootRolls",
        title = "Loot roll rules", description = "Rules use one shared editor. Changes are kept when you save the rule." },
    { id = "2.5-rules-junk", kind = "Updated", page = "junkMarking", icon = "lootRolls",
        title = "Junk marking rules", description = "Rules use the shared rule editor." },
    { id = "2.5-rules-transfer", kind = "Updated", page = "magicInventory", icon = "magicInventory",
        title = "Magic Inventory rules", description = "Rules use the shared rule editor." },
    { id = "2.5-rules-hazard", kind = "Updated", page = "hazard", icon = "hazardAlerts",
        title = "Hazard alert rules", description = "Rules use the shared editor. Changes are kept when you save the rule." },
    { id = "2.5-navigation", kind = "Updated", page = "overview", icon = "workspaceHome",
        title = "Navigation", description = "New category artwork, a clearer sidebar and marks for what is new." },
    { id = "2.5-workspaces", kind = "Updated", page = "chatClean", icon = "chatCleaning",
        title = "Feature tabs", description = "Chat filters, world places, aura rules, pins and more are tabs at the top of their feature." },
    { id = "2.5-discovery", kind = "New", page = "whatsNew", icon = "settingsRelease",
        title = "Release discovery", description = "Keep track of new and updated features." },
}

local function Available(entry)
    local page = R.SettingsKit and R.SettingsKit.pages[entry.page]
    return page and not page.failed
end

local function Root()
    if R.Persist and R.Persist.IsHeld("TwichUIDB") then return nil, false end
    local db = TwichUISettingsDiscoveryDB
    if type(db) == "table" and type(db.v) == "number" and db.v > D.VERSION then return nil, false end
    if type(db) ~= "table" or db.v ~= D.VERSION or type(db.seen) ~= "table" then return nil, true end
    return db.seen, true
end

function D.IsSeen(id)
    if D.reviewSample then return false end   -- a review capture shows what unread looks like; nothing is written
    local seen = Root()
    return seen ~= nil and seen[id] == true
end

function D.Entries()
    local out = {}
    for _, entry in ipairs(D.entries) do
        if Available(entry) then out[#out + 1] = entry end
    end
    return out
end

local function Mark(matches)
    local previous, writable = Root()
    if not writable then return false end
    local seen, changed = {}, false
    for _, entry in ipairs(D.entries) do
        local was = previous and previous[entry.id] == true
        if was or (Available(entry) and matches(entry)) then
            seen[entry.id] = true
            changed = changed or not was
        end
    end
    if changed then TwichUISettingsDiscoveryDB = { v = D.VERSION, seen = seen } end
    return changed
end

function D.Visit(pageKey, rowId)
    return Mark(function(entry)
        return entry.page == pageKey and (not entry.row or entry.row == rowId)
    end)
end

function D.MarkAll()
    return Mark(function() return true end)
end

function D.UnreadCount()
    local count = 0
    for _, entry in ipairs(D.Entries()) do
        if not D.IsSeen(entry.id) then count = count + 1 end
    end
    return count
end

local function Badge(matches)
    local updated
    for _, entry in ipairs(D.entries) do
        if Available(entry) and not D.IsSeen(entry.id) and matches(entry) then
            if entry.kind == "New" then return "New" end
            updated = entry.kind
        end
    end
    return updated
end

function D.Badge(pageKey)
    return Badge(function(entry)
        local page = R.SettingsKit.pages[entry.page]
        return entry.page == pageKey or page.parent == pageKey
    end)
end

-- One destination's own mark, without its children's: the workspace selector shows each workspace separately.
function D.PageBadge(pageKey)
    return Badge(function(entry) return entry.page == pageKey end)
end

function D.GroupBadge(groupKey)
    return Badge(function(entry) return R.SettingsKit.pages[entry.page].group == groupKey end)
end

-- What is unseen behind a badge, in words, for its tooltip.
local function Summary(matches)
    local lines = {}
    for _, entry in ipairs(D.entries) do
        if Available(entry) and not D.IsSeen(entry.id) and matches(entry) then lines[#lines + 1] = entry.title .. ": " .. entry.description end
    end
    return table.concat(lines, "\n")
end

function D.Summary(pageKey)
    return Summary(function(entry)
        local page = R.SettingsKit.pages[entry.page]
        return entry.page == pageKey or page.parent == pageKey
    end)
end

function D.GroupSummary(groupKey)
    return Summary(function(entry) return R.SettingsKit.pages[entry.page].group == groupKey end)
end
