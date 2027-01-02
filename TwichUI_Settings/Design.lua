-- Settings presentation only. Stable page/row IDs, setters, defaults and full help belong to Kit/the feature.
-- The reference editor keeps its finished custom controls. Other pages share the same art and materials.
local R = TwichUI
local K, W, M = R.SettingsKit, R.SettingsWidgets, R.SettingsMaterial
local D = { pages = {} }
R.SettingsDesign = D

local function Page(key, intro, secondary)
    D.pages[key] = { intro = intro, secondary = secondary or {} }
end
Page("overview", "Make yourself at home.", { "Interface layout", "General" })
Page("explore", "Browse available features by workspace.")
Page("whatsNew", "Review changes and open the settings they affect.")
Page("globalAppearance", "Customize the shared Quiet Forged theme for this profile.", { "Typography", "Materials", "Interface sounds and accessibility" })
Page("notifications", "Choose the moments you want to hear about.", { "Notification previews" })
Page("notificationsLook", "Preview a card, then make it your own.", { "Divider", "Accent and backdrop", "Reset" })
Page("notificationCenter", "Choose what waits for you on your data bar.", { "Notification Center", "What to list" })
Page("reminders", "Your reminders, your way.")
Page("ammoCustom", "Teach reminders which ammunition your character can use.")
Page("healerWatch", "Keep your healer's mana and messages in view.", { "Mana thresholds", "Chat channels and sound", "Colors", "Mana bar", "Attention effects", "Position" })
Page("buffBack", "Choose which friendly buffs you want to return.")
Page("lootRolls", "Beautiful loot cards and simple automatic rolling rules.", { "Size and place", "What a card shows" })
Page("lootRules", "Choose when rules apply, roll choices, and card display.")
Page("qol", "Small conveniences. Choose what works for you.")
Page("echoesOfFaith", "Follow your own Prayer of Mending.")
Page("timeflow", "See when your tracked abilities will be ready.")
Page("auraweave", "Shape compact ink bars for your current target.")
Page("executeRange", "Your health threshold on EllesmereUI target frames and enemy nameplates.")
Page("markers", "Mark targets and places with your own shortcuts.")
Page("markersTarget", "Choose your target sequence and keys.", { "Target marker keys" })
Page("markersWorld", "Choose your world marker sequence and keys.", { "World marker keys" })
Page("markersBar", "Put your markers within easy reach.", { "Size and look" })
Page("chatClean", "Keep the conversations you want to read.", { "Built-in filters", "Live view and test" })
Page("chatCleanChannels", "Choose which channels your filters cover.")
Page("chatCleanRules", "Build filters and try them before using them.")
Page("chatCleanLive", "See what was filtered and test a message.")
Page("food", "Keep food and water ready to use.", { "Appearance" })
Page("camping", "Your camp essentials in one place.", { "Appearance" })
Page("campingRest", "Watch your Sleeping Bag rest progress.", { "Notches", "Border", "Text", "When it ends" })
Page("hazard", "Choose sounds for the auras you want to notice.", { "Volume", "Built-in rules", "Reset" })
Page("hazardRules", "Choose an aura, an event and an alert sound.")
Page("restock", "Choose what to keep stocked at merchants.", { "Question window appearance" })
Page("restockItems", "Set a target quantity for each item you keep stocked.")
Page("magicInventory", "Choose where your items belong, then review the moves.")
Page("goldLedger", "Follow the gold your character gains and spends.")
Page("junkMarking", "Choose which Vendor recommendations may be marked as junk, using rules you build.", { "Marking rules", "Protections" })
Page("workshop", "Experimental crafting, shopping and market research. Enable it when you want to try it.")
Page("fishing", "One key to fish with, and a calmer screen while you do.")
Page("fishingHud", "Arrange what you see while fishing.")
Page("chronicle", "Keep a journal of your adventures.")
Page("chronicleLook", "Make your journal comfortable to read.", { "Border", "Controls and accents" })
Page("adventure", "Plan a dungeon, follow the run, and remember who you played with.")
Page("adventureTracker", "Arrange the in-game tracker and the Dungeon Tracker data feed.")
Page("adventureTrackerLook", "Style the in-game tracker's frame, text and layer.")
Page("cozyBag", "Follow your progress toward the Cozy Sleeping Bag.", { "Previews" })
Page("pins", "Save places and share a destination with your group.", { "Data bar", "Sound", "Appearance" })
Page("pings", "Point out a place to your group.")
Page("pinsLook", "Choose how your pins, labels and windows look.", { "Data bar menu appearance", "New pin window appearance" })
Page("mapToolbar", "Keep your map tools and filters together.")
Page("worldMap", "Make the world map easier to explore.", { "Detail" })
Page("worldMapPlaces", "Choose the places shown on your map.")
Page("navigation", "Choose how you follow a route.", { "Getting there", "Arriving and leaving the route" })
Page("navigationLook", "Preview your route display while you adjust it.", { "Frame theme", "Frame background and border" })
Page("npcs", "Remember the vendors and trainers you discover.", { "How they show" })
Page("npcsList", "Manage and share your discovered services.", { "Checking what the game reports", "Remove" })
Page("npcsKnowledge", "Browse known services and find one on the map.")
Page("guildLocations", "Choose whether guildmates can see your location.")
Page("gear", "Choose where you see estimated gear upgrades.")
Page("statWeights", "Choose a talent tree for your class, then a priority or numeric weights.")
Page("tooltips", "Choose what TwichUI adds to tooltips, and design how it looks.")
Page("mage", "Keep travel, conjuring and refreshments ready.", { "Broker menu appearance", "Refreshments panel appearance" })
Page("refreshmentShares", "Plan the refreshments you want to share with your group.")
Page("classBars", "Choose your resources and when to show them.", { "Reset" })
Page("classBarsLayout", "Arrange your resource bars.", { "Reset" })
Page("classBarsLook", "Choose the shared look, then customize individual resources.", { "Background and border", "Reset" })
Page("classBarsEffects", "Choose the moments your resource bars emphasize.", { "Reset" })
Page("actionBars", "TwichUI's own action bars: which ones, where and how they look.")
Page("personalVitals", "Design your health, resource and cast bar on samples, and show them on screen.")
Page("databars", "Build information bars for your HUD.")
Page("databarDesigner", "Build and style your information bars with a live layout preview.")
Page("databarPresets", "Preview, apply and share Databar arrangements.")
Page("barGlows", "Make the action buttons you care about stand out.")
Page("barGlowsSpells", "Choose spells and customize their glow.")
Page("skins", "Make supported addons feel at home with TwichUI.")
Page("livingForge", "How much TwichUI moves, lights up and makes itself heard.")
Page("restedxp", "Choose your guide's behavior and appearance.", { "Window background and border", "Current step", "Header and footer", "Text size", "Spacing", "Scroll bar", "Waypoint arrow", "Timer bars", "Timer bar background and border" })
Page("classPortrait", "Add class artwork around your EllesmereUI player portrait.", { "Placement and layering" })
Page("targetArt", "Decorate your target portrait by enemy classification.", { "Fine-tune each artwork", "Reset" })
Page("sharing", "Share selected configurations and review incoming changes.", { "Sending options", "Inspect saved data", "Local backups", "Transport and compatibility" })
Page("profiles", "Choose the settings this character uses.", { "Delete or reset" })
Page("troubleshooting", "Check status, then open the tools you need.", { "Optional integrations", "Temporary tracing" })
Page("layoutStudio", "See your layout, keep the ones you like and share them.")
Page("interfaceOwnership", "Choose which addon draws each part of your interface.")
Page("bindings", "Give keys spells, items and macros, and see exactly what each press will do.")
Page("radial", "Hold one key, move towards a choice and let go.")
Page("support", "Errors TwichUI ran into, and sending them on.")

function D.IsReference()
    local UI = R.SettingsUI
    local key = UI and UI.Selected and UI.Selected()
    local page = key and K.pages[key]
    return page and page.def.designReference == true
end
function D.Intro(page)
    return D.pages[page.key] and D.pages[page.key].intro or page.def.description or ""
end
function D.Secondary(page, label)
    for _, name in ipairs(D.pages[page.key] and D.pages[page.key].secondary or {}) do
        if name == label then return true end
    end
    return false
end

-- Long forms expose one player task at a time. The original rows, dependencies and setters stay authoritative.
-- Small forms and already focused card/list editors intentionally have no task strip.
-- Layout policies for the five supported configuration experiences. The page
-- routes and existing feature controllers are the source of truth, including
-- the specialized hosted editors. Unknown current utilities use the compact form.
local patterns = {
    major = { "reminders", "magicInventory", "classBars", "adventure", "workshop", "lootRolls" },
    visual = { "healerWatch", "echoesOfFaith", "classBarsLayout", "classBarsLook", "classBarsEffects", "targetArt", "classPortrait",
        "executeRange", "notificationsLook", "chronicleLook", "adventureTracker", "adventureTrackerLook", "navigationLook",
        "pinsLook", "markersBar", "campingRest", "restedxp", "barGlows", "fishing" },
    collection = { "lootRules", "ammoCustom", "junkMarking",
        "chatCleanRules", "chatCleanLive", "chatCleanChannels", "markersTarget", "markersWorld", "restockItems", "npcsList", "npcsKnowledge",
        "barGlowsSpells", "statWeights", "refreshmentShares" },
    management = { "overview", "explore", "whatsNew", "globalAppearance", "profiles", "sharing", "support", "troubleshooting" },
}
local patternByPage = {}
for pattern, keys in pairs(patterns) do
    for _, key in ipairs(keys) do patternByPage[key] = pattern end
end
function D.Pattern(page) return patternByPage[page.key] or "compact" end

-- Only peer ordinary sections take a responsive column. A rendered feature
-- card, an anchored host, a custom row, or a reference editor spans the well.
function D.ColumnCount(page, width, sections)
    local pattern = D.Pattern(page)
    local compactMajor = page.key == "workshop" or page.key == "adventure"
    if page.def.designReference or pattern == "major" and not compactMajor or pattern == "collection" or width < 890 then return 1 end
    if pattern == "management" and page.key ~= "globalAppearance" and page.key ~= "troubleshooting" then return 1 end
    if pattern == "compact" and #sections >= 3 and width >= 1130 then
        local simple = true
        for _, sec in ipairs(sections) do
            if #sec.rows > 2 or not D.ColumnSection(page, sec) then simple = false; break end
            for _, view in ipairs(sec.rows) do
                if view.row.kind ~= "checkbox" and view.row.kind ~= "swatch" then simple = false; break end
            end
            if not simple then break end
        end
        if simple then return 3 end
    end
    return 2
end
function D.ColumnSection(page, section)
    if section.isCard or not section.header or section.header.experienceSpan or page.def.hostAfter == section.header:GetName() then return false end
    for _, view in ipairs(section.rows) do
        if view.extra and page.key ~= "globalAppearance" or view.strip and not (page.key == "food" and view.strip.fullWidth) then return false end
    end
    return true
end

-- Ordinary forms keep their labels and values together even in a large window.
-- A specialized editor or reference page retains the full content width.
function D.FormPanelWidth(page, section, width)
    if D.Experience and D.Experience(page) then return width end
    local pattern = D.Pattern(page)
    if page.def.designReference or not D.ColumnSection(page, section) then return width end
    if pattern == "compact" or pattern == "visual" or page.key == "adventure" or page.key == "workshop" then
        return math.min(width, 930)
    end
    return width
end

function D.ControlColumn(width, demand, reserve, indent)
    local preferred = math.max(156, math.min(345, demand or 300))
    return math.max((indent or 0) + 48, math.min(width - reserve, preferred))
end

-- Use the existing selected-button artwork on workspaces and visual choices.
-- The fallback keeps the legacy adapter contract in offline clients.
function D.Segment(parent, label, width, click, height)
    local Q, C = R.QuietForged, R.DesignComponents
    if Q and C and not D.IsReference() then
        return C.Button(Q.Context(parent), parent, label, width, "secondary", click, height or 28)
    end
    return M.Segment(parent, label, width, click, height)
end

-- These role-specific sizes restore the approved hierarchy without rescaling
-- body copy, supporting labels, navigation, or gameplay typography.
function D.Font(text, kind)
    local spec = ({ page = { "windowTitle", 28 }, compactTitle = { "windowTitle", 26 },
        heading = { "sectionTitle", 20 }, control = { "body", 15 } })[kind]
    if not spec then return text end
    local Q = R.QuietForged
    if Q then
        local color = { text:GetTextColor() }
        Q.Font(text, spec[1], spec[2])
        if color[1] then text:SetTextColor(unpack(color)) end
        if kind == "heading" then W.Color(text, Q.Color("accentText")) end
    else
        M.ReminderFont(text, spec[2], kind ~= "control", kind ~= "control" and "serif" or nil)
    end
    return text
end

-- Reuse the existing thin separator edges and add a restrained brass upper
-- edge. The semantic colors follow the player's selected Quiet Forged palette.
function D.Outline(frame, parts)
    local Q, C = R.QuietForged, R.DesignComponents
    if not Q or not C or frame.settingsOutline then return end
    local ctx = Q.Context(frame)
    if not parts then
        parts = {}
        for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
            local line = C.Fill(ctx, frame, "separator", 1, "BORDER")
            line:ClearAllPoints()
            if edge == "TOP" or edge == "BOTTOM" then
                line:SetHeight(1); line:SetPoint(edge.."LEFT"); line:SetPoint(edge.."RIGHT")
            else
                line:SetWidth(1); line:SetPoint("TOP"..edge); line:SetPoint("BOTTOM"..edge)
            end
            parts[#parts + 1] = line
        end
    end
    frame.settingsOutline = parts
    ctx:Bind(frame, function()
        for i, line in ipairs(parts) do
            local r, g, b = ctx:Color(i == 1 and "frameAccent" or "separator")
            line:SetColorTexture(r, g, b, i == 1 and .60 or 1)
        end
    end)
end

local TASKS = {
    lootRolls = { { "Loot cards", "Loot cards", "What a card shows" }, { "Placement", "Size and place" },
        { "Countdown", "Countdown bar" }, { "Celebration", "Victory Celebration" } },
    barGlows = { { "Triggers", "Action bar glows", "Messages", "Group buffs", "Cooldowns, weapons and supplies" },
        { "Choose bars", "Bars that glow" }, { "Fade inactive", "Faded until they glow" } },
    buffBack = { { "Buffs", "Who buffed you", "Where it pauses" }, { "Replies", "Thanking them" }, { "Appearance", "Appearance" } },
    echoesOfFaith = { { "Tracking", "Echoes of Faith", "Portrait display", "What is verified" }, { "Effects", "Holy Light effects (Dawnweaver)" },
        { "Sounds", "Sounds" } },
    markersBar = { { "Choose markers", "Marker bar", "Markers on the bar" }, { "Placement", "Where it appears" },
        { "Appearance", "Size and look" } },
    npcs = { { "Discovery", "Vendors and trainers", "How they show" }, { "Vendors", "Vendors" },
        { "Trainers", "Trainers" }, { "Services", "Services" } },
    worldMapPlaces = { { "Places", "Choose places to show" }, { "Markers", "Marker readability" },
        { "Coverage", "Map actions and coverage" } },
    restock = { { "Shopping list", "Vendor restocking", "Restock items" }, { "Purchase prompt", "Question window appearance" } },
    food = { { "Food and drink", "Food and Drink buttons", "Food selection", "Placement" }, { "Appearance", "Appearance" } },

    workshop = { { "General", "General", "Price preferences" }, { "Auction House", "Auction House" }, { "Tooltip Designer", "Tooltip Designer" },
        { "Market Data", "Market Data" }, { "Crafting & Shopping", "Crafting & Shopping" } },
    fishing = { { "Fishing", "Fishing", "Fishing keys", "Fishing session" }, { "Assistance", "Fishing assistance", "Estimated values" }, { "Fishing Mode", "Fishing Mode" },
        { "Fading", "Interface fading" }, { "HUD", "Fishing HUD" } },
    notifications = { { "Arrivals", "Zone arrival" }, { "Training", "New training" }, { "Friends", "Friend login" }, { "Party", "Party deaths" },
        { "Comfort", "Accessibility" }, { "Try it", "Notification previews", "Appearance" } },
    notificationsLook = { { "Customize", "Notification appearance", "Text" },
        { "Frame", "Divider", "Accent and backdrop" }, { "Try and reset", "Preview", "Reset" } },
    healerWatch = { { "Appearance", "Appearance and testing", "Mana thresholds", "Colors", "Mana bar", "Attention effects", "Position" },
        { "Watch", "Who to watch", "When to show" }, { "Readings", "What to show", "Drinking and messages", "Chat channels and sound" }, { "Try it" } },
    adventure = { { "Overview", "Adventure Center", "After a run" }, { "Group Finder", "Group Finder" }, { "Privacy", "Player Journal" } },
    chronicle = { { "Record", "Automatic entries" }, { "Window", "Appearance" } },
    chronicleLook = { { "Text", "The Chronicle window", "Typography" },
        { "Surfaces", "Background", "Border" }, { "Details", "Controls and accents" } },
    navigation = { { "Follow a route", "Navigation", "How to start", "What it shows" },
        { "Travel options", "Getting there", "Flights" }, { "Arrival", "Arriving and leaving the route" } },
    navigationLook = { { "Display", "Preview", "Frame and arrow", "Text" },
        { "Trail", "The trail" }, { "Surfaces", "Frame theme", "Frame background and border" } },
    camping = { { "On the bar", "Camping bar", "What is on the bar", "Eat button" },
        { "Professions" }, { "Visibility", "When it shows" }, { "Appearance", "Appearance" } },
    campingRest = { { "Progress", "Sleeping bag bar", "The bar", "When it ends" },
        { "Appearance", "Notches", "Border", "Text" } },
    hazard = { { "Sounds", "Hazard alerts", "Alert categories", "Volume" },
        { "Built-ins", "Built-in rules", "Reset" } },
    mage = { { "Travel", "Mage Travel" }, { "Conjure", "Mage Conjuring", "Mage refreshments" },
        { "Selling", "Sell ordinary food and drink" }, { "Appearance", "Broker menu appearance", "Refreshments panel appearance" } },
    pins = { { "Share a place", "Party pins", "Waypoint commands", "Placing and showing" },
        { "Controls", "Data bar", "Sound", "Appearance" } },
    pings = { { "Share a ping", "Map pings" }, { "Marker and sound", "Marker and sound" },
        { "Recent pings", "Recent pings" }, { "Try it", "Try and reset" } },
    pinsLook = { { "Map labels", "Map text" }, { "Windows", "Window appearance", "New pin window appearance" },
        { "Data bar", "Data bar menu appearance" } },
    npcsList = { { "Your list", "Your list", "Sharing" }, { "Inspect and remove", "Checking what the game reports", "Remove" } },
    classBars = { { "Display", "Class resource bars", "When to show" }, { "Placement", "Place and preview", "Reset" } },
    classBarsLook = { { "Bars", "Fill" }, { "Labels", "Text" }, { "Surfaces", "Background and border", "Reset" }, { "Resources" } },
    restedxp = { { "Setup", "RestedXP guide window" },
        { "Guide behavior", "Map waypoint", "Show and hide automatically", "EllesmereUI quest tracker" },
        { "Reading", "Text", "Current step", "Text size", "Spacing" },
        { "Surfaces", "Window background and border", "Header and footer", "Scroll bar" },
        { "Arrow / timers", "Waypoint arrow", "Timer bars", "Timer bar background and border" } },

}
D.tasks = TASKS

-- A feature has one destination list, even when its registered pages include
-- specialized editors. The existing rows remain authoritative.
local EXPERIENCES = {
    healerWatch = {
        { "Overview", "healerWatch", "Who to watch", "Layout choices", "Appearance and testing", "What to show", "Colors", "Typography", "Mana bar", "Borders", "Attention effects", "Position" },
        { "Behavior", "healerWatch", "Mana thresholds", "Drinking and messages", "Chat channels and sound", "Sounds" },
        { "Visibility", "healerWatch", "When to show" },
        { "Try it", "healerWatch" },
    },
    fishing = {
        { "Overview", "fishing", "Fishing", "Fishing Mode", "Fishing keys", "Fishing session" },
        { "Assistance", "fishing", "Fishing assistance", "Lures and containers", "Estimated values" },
        { "Presentation", "fishing", "Camera", "Presentation effects", "Interface fading", "Interface integrations", "Fishing HUD", "HUD sizing and placement" },
    },
    food = {
        { "Overview", "food", "Food and Drink buttons", "Food selection", "Button layout", "Appearance", "Placement" },
    },
    reminders = { { "Overview", "reminders", "Reminders" }, { "Known ammunition", "ammoCustom", auxiliary = true } },
    adventure = {
        { "Overview", "adventure", "Adventure Center", "After a run", "Player Journal" },
        { "Dungeon Tracker", "adventureTracker" },
        { "Tracker appearance", "adventureTrackerLook", "Frame", "Text", "Position", "Layer", "Dungeon Tracker" },
        { "Group Finder", "adventure", "Group Finder", "Recruitment alerts", "Sounds", "Preview listings" },
    },
    globalAppearance = {
        { "Theme", "globalAppearance", "Palette", "Typography", "Materials", "Restore defaults" },
        { "Sounds & motion", "globalAppearance", "Effects", "Interface sounds and accessibility", "Sound preview" },
    },
}

function D.Experience(page)
    local root = K.Root(page.key)
    local plan = root and EXPERIENCES[root.key]
    if not plan then return nil end
    if root.experienceDestinations then return root.experienceDestinations end
    local destinations = {}
    for _, spec in ipairs(plan) do
        local target = K.pages[spec[2]]
        if target then
            local present = #spec == 2 and target.def.host ~= nil
            local entry = { spec[1], route = spec[2], auxiliary = spec.auxiliary }
            for i = 3, #spec do
                entry[#entry + 1] = spec[i]
                for _, row in ipairs(target.rows) do
                    if row.kind == "header" and row:GetName() == spec[i] then present = true; break end
                end
            end
            if present then destinations[#destinations + 1] = entry end
        end
    end
    root.experienceDestinations = destinations
    return destinations
end

function D.ExperienceScope(page, destination)
    local root = K.Root(page.key)
    if not root or not EXPERIENCES[root.key] then return nil end
    if root.key == "fishing" then return "Fishing preferences are account-wide. Catch records belong to each character." end
    if root.key == "adventure" then
        if destination == "Group Finder" or destination == "Sounds" then return "Adventure badges follow your profile. Listing and recruitment preferences are account-wide." end
        return "Tracker and Adventure preferences follow your active profile. Journal records are stored separately."
    end
    if root.key == "healerWatch" then return "Appearance and behavior follow your active profile. Your healer choice lasts for this group session." end
    if root.key == "globalAppearance" and destination == "Sounds & motion" then return "These preferences apply across your account." end
    return "Changes apply to your active profile."
end

local SECTION_NAMES = {
    healerWatch = { ["Appearance and testing"] = "Panel layout", ["Mana bar"] = "Textures", ["Attention effects"] = "Effects", ["Chat channels and sound"] = "Chat channels" },
    fishing = { ["Fishing assistance"] = "Equipment" },
    adventureTrackerLook = { Frame = "Textures and borders", Text = "Typography", Layer = "Layering" },
}
function D.SectionTitle(page, header)
    local names = SECTION_NAMES[page.key]
    return names and names[header] or header
end

function D.Tasks(page)
    local experience = D.Experience(page)
    if experience then
        if page.experienceTasks ~= nil then return page.experienceTasks or nil end
        local localTasks = {}
        for _, entry in ipairs(experience) do
            if entry.route == page.key then localTasks[#localTasks + 1] = entry end
        end
        page.experienceTasks = #localTasks > 0 and localTasks or false
        return page.experienceTasks or nil
    end
    if page.reviewedTasks ~= nil then return page.reviewedTasks or nil end
    local groups = TASKS[page.key]
    if not groups then page.reviewedTasks = false; return nil end
    if D.Pattern(page) == "compact" and #page.rows <= 16 and #K.Tabs(page.key) > 0 then
        page.reviewedTasks = false
        return nil
    end
    local headers, available = {}, {}
    -- Profession and resource sections come from the current class and content catalog.
    -- Resolve them once, on this page only, without changing the shared definitions.
    local dynamic = page.key == "camping" and "Professions" or page.key == "classBarsLook" and "Resources"
    if dynamic then
        page.sectionTasks = {}
        for _, row in ipairs(page.rows) do
            if row.kind == "header" and (page.key == "camping" and row.settingsSecondary
                or page.key == "classBarsLook" and row:GetName():find(": ", 1, true)) then
                page.sectionTasks[row:GetName()] = dynamic
            end
        end
    end
    for _, row in ipairs(page.rows) do if row.kind == "header" then headers[row:GetName()] = true end end
    for _, group in ipairs(groups) do
        local present = page.key == "healerWatch" and group[1] == "Try it"
            or dynamic == group[1] and next(page.sectionTasks) ~= nil
        for i = 2, #group do if headers[group[i]] then present = true end end
        if present then available[#available + 1] = group end
    end
    -- An absent optional integration must not offer empty task buttons.
    page.reviewedTasks = #available > 1 and available or false
    return page.reviewedTasks or nil
end
function D.TaskFor(page, label)
    if page.sectionTasks and page.sectionTasks[label] then return page.sectionTasks[label] end
    local groups = D.Experience(page) and D.Tasks(page) or TASKS[page.key]
    if not groups then return nil end
    for _, group in ipairs(groups) do
        for i = 2, #group do if group[i] == label then return group[1] end end
    end
    return groups[1][1]
end
function D.ExperienceSections(page, task, sections)
    if not D.Experience(page) then return sections end
    for _, entry in ipairs(D.Tasks(page) or {}) do
        if entry[1] == task then
            local ordered, seen = {}, {}
            for i = 2, #entry do
                for _, section in ipairs(sections) do
                    if section.header and section.header:GetName() == entry[i] then
                        ordered[#ordered + 1], seen[section] = section, true
                    end
                end
            end
            for _, section in ipairs(sections) do if not seen[section] then ordered[#ordered + 1] = section end end
            return ordered
        end
    end
    return sections
end

-- Preview metadata resolves to existing setting views. Selection never copies
-- a setting or creates an alternate writer for it.
function D.InspectorPart(page, rowId)
    local definition = page.def.previewInspector
    if not definition then return nil end
    local default
    for _, part in ipairs(definition.parts) do
        if part.id == definition.default then default = part end
        if rowId and part.row == rowId then return part end
        if rowId then
            for _, id in ipairs(part.rows or {}) do if id == rowId then return part end end
        end
    end
    return not rowId and default or nil
end
function D.HostTask(page)
    if page.key == "healerWatch" then return "Try it" end
    return D.TaskFor(page, page.def.hostAfter)
end
function D.HostVisible(page, task)
    if page.def.experienceHost then
        for _, destination in ipairs(page.def.experienceHost) do if destination == task then return true end end
        return false
    end
    return not D.Tasks(page) or D.HostTask(page) == task or D.PreviewFirst(page)
end
-- The real, read-only renderer belongs above the controls it illustrates.
function D.PreviewFirst(page)
    return page.key == "executeRange" or page.key == "globalAppearance" or page.key == "targetArt"
end

-- Only fixed, short, mutually exclusive options belong on a strip. Keep the
-- registered setting as the sole writer and retain the detailed option help.
local quickChoices = { healerWatchPreset = true, classPortraitartwork = true, targetArtStyle = true, echoesTheme = true,
    classBarsFillStyle = true, classBarsTextPlace = true, fishingMode = true, campingLayout = true, foodDrinkLayout = true }

-- Large visual selections use the same restrained row feedback and panel
-- material as the rest of Settings, without stretching a small button's caps.
function D.ChoiceTile(parent, label, width, height, click)
    local Q, C = R.QuietForged, R.DesignComponents
    if not (Q and C) then return D.Segment(parent, label, width, click, height) end
    local ctx = Q.Context(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    Q.Panel(button)
    D.Outline(button)
    local skin = C.RowState(ctx, button)
    button.text = C.Text(ctx, button, "controlLabel", label)
    button.text:SetJustifyH("CENTER")
    function button:SetSelected(on) skin:SetSelected(on) end
    button:SetScript("OnClick", function(self)
        if not self:IsEnabled() then return end
        if R.UIFeedback then R.UIFeedback.Play("select") end
        click(self)
    end)
    return button
end
function D.ChoiceStrip(parent, row)
    if not quickChoices[row.id] then return end
    local choices, setting = row.choices(), row:GetSetting()
    local strip = CreateFrame("Frame", nil, parent)
    strip.buttons = {}
    local tiles = row.choiceTiles
    local height = tiles and (row.choiceHeight or (row.choicePreview and 120 or 86)) or 26
    local tileWidth = row.choiceWidth or 180
    strip.fullWidth = tiles ~= nil
    local x = 0
    for i, choice in ipairs(choices) do
        local function Choose()
            if row:Enabled() then setting:SetValue(choice.value) end
        end
        local button = tiles and D.ChoiceTile(strip, choice.label, tileWidth, height, Choose)
            or D.Segment(strip, choice.label, 88, Choose)
        local width = tiles and tileWidth or math.max(84, button.text:GetStringWidth() + 22)
        button:SetSize(width, height)
        if tiles then
            button.text:ClearAllPoints(); button.text:SetPoint("TOP", 0, -8)
            local detail = R.SettingsWidgets.Text(button, "small")
            detail:SetPoint("BOTTOM", 0, 8)
            detail:SetWidth(width - 16); detail:SetJustifyH("CENTER"); detail:SetWordWrap(true)
            detail:SetText(tiles[choice.value] or "")
            button.choiceDetail = detail
            if row.choicePreview then button.choicePreview = row.choicePreview(button, choice.value) end
        end
        button.choiceWidth = width
        button:SetPoint("TOPLEFT", x, 0)
        R.Interact.Tip(button, choice.label, choice.tooltip or row:GetTooltip())
        strip.buttons[i] = button
        x = x + width + 4
    end
    strip:SetSize(x - 4, height)
    function strip:Fit(maxWidth)
        if self.fitWidth == maxWidth then return end
        self.fitWidth = maxWidth
        local left, top, widest = 0, 0, 0
        local gap = tiles and 8 or 4
        local columns = tiles and math.min(#self.buttons, math.max(1, math.floor((maxWidth + gap) / (math.min(200, tileWidth) + gap))))
        local fitted = columns and math.floor((maxWidth - (columns - 1) * gap) / columns)
        for _, button in ipairs(self.buttons) do
            local width = math.min(maxWidth, fitted and math.min(tileWidth, fitted) or button.choiceWidth)
            if left > 0 and left + width > maxWidth then left, top = 0, top + height + 4 end
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", left, -top)
            button:SetWidth(width); button.text:SetWidth(width - 12)
            if button.choiceDetail then button.choiceDetail:SetWidth(width - 16) end
            widest = math.max(widest, left + width)
            left = left + width + gap
        end
        self:SetSize(widest, top + height)
    end
    function strip:SetValue(value)
        self.value = value
        for i, button in ipairs(self.buttons) do
            button:SetSelected(choices[i].value == value)
            if button.choicePreview then button.choicePreview(button:GetWidth(), height) end
        end
    end
    function strip:SetActive(enabled)
        for _, button in ipairs(self.buttons) do
            button:SetEnabled(enabled)
            if tiles then button:SetAlpha(enabled and 1 or .62) end
        end
    end
    return strip
end

-- An independent visual on/off choice retains its original boolean setting.
-- It is useful for a display element whose icon explains what will appear.
function D.VisualToggle(parent, row)
    local C, Q, setting = R.DesignComponents, R.QuietForged, row:GetSetting()
    if not row.visualToggle or not C or not Q then return nil end
    local button = C.Button(Q.Context(parent), parent, "", 132, "secondary", function()
        if row:Enabled() then setting:SetValue(not setting:GetValue()) end
    end, 42)
    button:SetIcon(row.visualToggle)
    function button:SetChecked(on)
        self:SetLabel(on and "Shown" or "Hidden")
        self:SetSelected(on)
    end
    function button:SetActive(on) self:SetEnabled(on) end
    return button
end

function D.Summary(text)
    return type(text) == "string" and (text:match("^(.-[.!?])%s") or text) or ""
end
local SUMMARIES = {
    mapToolbar = { ["Map tools bar"] = "Pin, ping, or find a route from the world map.",
        ["NPC search"] = "Find vendors, trainers and services you already know.",
        ["NPC filters"] = "Choose which known NPCs appear on the map." },
    executeRange = {
        ["Execute Range"] = "Requires an enabled EllesmereUI target frame or enemy nameplates.",
        ["Protected health and combat"] = "When health is hidden, only the fixed threshold and zone can show. Protected changes wait for combat to end.",
    },
    echoesOfFaith = { ["Echoes of Faith"] = "Tracks your own Prayer of Mending. Only Priests can use it." },
    restedxp = { ["RestedXP guide window"] = "Style the guide window. Guide content and progress stay with RestedXP." },
    guildLocations = { ["Your location"] = "Sharing sends your current position to guildmates running TwichUI. Invisible receives without sending; Off does neither. No location history." },
    mage = { ["Sell ordinary food and drink"] = "Optional merchant selling or EllesmereUI junk marking. Dry run reports only; turn it off to act. Special, conjured and protected items stay in your bags." },
    profiles = { ["Profiles"] = "Characters using the same profile share changes. Duplicate it for an independent setup.",
        ["Make a profile"] = "New starts from defaults. Duplicate copies your current profile. Both switch this character to the new profile." },
    sharing = { ["Addon configurations"] = "Choose what to share or apply in the sharing window. Review incoming changes before applying; Undo restores your previous settings." },
    restock = { ["Vendor restocking"] = "Choose items and target quantities. Merchant purchases follow your existing restocking mode and spending limit.",
        ["Question window appearance"] = "Style the purchase question. Items and prices still need your confirmation in that window." },
    hazard = { ["Hazard alerts"] = "Sounds for listed auras affecting you. TwichUI cannot identify damage sources or avoidable hits on this client.",
        ["Alert categories"] = "Choose each category's sound and channel. Categories describe urgency, not damage." },
    npcsList = { ["Sharing"] = "Share discovered NPCs with your group, guild or a named player. Live finds and whole lists have separate choices.",
        ["Remove"] = "Removal cannot be undone. An NPC is remembered again when you deal with it." },
    workshop = { ["What's it worth?"] = "Design the item tooltip using preview data. Disenchant values are unavailable; auction values are shown before fees." },
}
function D.SectionSummary(page, header, text)
    local summaries = SUMMARIES[page.key]
    return summaries and summaries[header:GetName()] or D.Summary(text)
end

-- Collection and visual headers often repeat their control names. Keep that
-- context on the existing help target; retain explicit safety explanations.
function D.InlineSectionHelp(page, header, section, text)
    if not text or text == "" then return false end
    if page.def.designReference then return true end
    local summaries = SUMMARIES[page.key]
    if summaries and summaries[header:GetName()] then return true end
    if header.badge or text:find("[Cc]ombat") or text:find("[Cc]onfirm") or text:find("[Pp]rivacy") then return true end
    return #section.rows > 1 and #text <= 135
end

-- Wrappers are settings-local. Core Look and all live gameplay surfaces retain their APIs and appearance.
local Text, Button, EditBox, Checkbox, Panel, Dropdown, Slider = W.Text, W.Button, W.EditBox, W.Checkbox, W.Panel, W.Dropdown, W.Slider
local Well, Scroll, Card, Tab = W.Well, W.Scroll, W.Card, W.Tab
function W.Text(parent, kind, layer)
    local text = Text(parent, kind, layer)
    if not D.IsReference() then
        if kind == "brand" or kind == "title" then D.Font(text, "page")
        elseif kind == "heading" then D.Font(text, "heading")
        else
            local size = ({ body = 14, small = 13, meta = 12 })[kind] or 14
            M.ReminderFont(text, size, kind == "body")
        end
    end
    return text
end
function W.Button(parent, label, width, kind, callback)
    local button = Button(parent, label, width, kind, callback)
    if not D.IsReference() then
        M.ReminderControl(button, kind == "danger" and "danger" or kind == "primary" and "confirmation" or "action")
        button.twichSharedDefault = true
    end
    return button
end
function W.EditBox(parent, width, height)
    local field = EditBox(parent, width, height)
    if not D.IsReference() then M.ReminderControl(field, "field") end
    return field
end
function W.Checkbox(parent, callback)
    if D.IsReference() then return Checkbox(parent, callback) end
    return M.Pill(parent, callback, true)
end
function W.Panel(frame)
    local lines = Panel(frame)
    if D.IsReference() then return lines end
    for _, line in pairs(lines or {}) do line:Hide() end
    frame:SetBackdropColor(0, 0, 0, 0)
    frame:SetBackdropBorderColor(0, 0, 0, 0)
    -- A section has exactly the material used by Reminders' Appearance/When/Sound cards.
    local face = M.PanelFace(frame, "walnut")
    frame.twichSettingsPanel = face
    D.Outline(frame, face.rim.parts)
    local parts = {}
    for _, part in ipairs(face.parts) do parts[#parts + 1] = part end
    for _, part in ipairs(face.rim.parts) do parts[#parts + 1] = part end
    return parts
end
function W.Dropdown(parent, width, callback, compact)
    local control = Dropdown(parent, width, callback, compact)
    if not D.IsReference() then M.ReminderControl(control, compact and "action" or "dropdown") end
    return control
end
function W.Slider(parent, width, callback, material)
    return Slider(parent, width, callback, material or not D.IsReference())
end
function W.Tab(parent, label, width, callback)
    if D.IsReference() then return Tab(parent, label, width, callback) end
    return D.Segment(parent, label, width, callback)
end
function W.Well(frame, alpha)
    if D.IsReference() then return Well(frame, alpha) end
    local lines = Well(frame, alpha)
    for _, line in pairs(lines or {}) do line:Hide() end
    frame:SetBackdropColor(0, 0, 0, 0)
    frame:SetBackdropBorderColor(0, 0, 0, 0)
    local face = M.PanelFace(frame, "canvas")
    local parts = {}
    for _, part in ipairs(face.parts) do parts[#parts + 1] = part end
    for _, part in ipairs(face.rim.parts) do parts[#parts + 1] = part end
    return parts
end
function W.Scroll(parent, width)
    local scroll, content = Scroll(parent, width)
    if not D.IsReference() then
        local fit = M.ScrollRail(scroll)
        if fit then
            content:HookScript("OnSizeChanged", function() fit(content:GetHeight()) end)
            fit(content:GetHeight())
        end
    end
    return scroll, content
end
function W.Card(parent, left, top, right, bottom)
    if D.IsReference() then return Card(parent, left, top, right, bottom) end
    -- Draw directly on the host: an extra child frame would cover the host's own icons and labels.
    return R.SettingsCraft.Sheet(parent, "field", { layer = "BACKGROUND", sub = 0,
        bounds = { left, top, right, bottom } })
end
