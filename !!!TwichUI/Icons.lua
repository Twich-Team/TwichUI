-- TwichUI: feature icons
-- One registry of the small pictures TwichUI's own windows put beside a feature's name (the settings window's
-- list, its feature cards and its Home page). An icon is artwork only: it never decides anything about a feature,
-- and a label is always shown beside it. Nothing here makes a texture until a window asks for one.
--
--   Icons.Get(id)                         the entry, or nil: { file, small, coords, tint, size, pad, source }
--   Icons.Path(id, size)                  the texture path for an icon shown `size` UI units square (the 32 px file
--                                         at about 26 and under, where it has one), or the fallback's
--   Icons.Apply(texture, id, size)        sets a texture to it (coordinates and tint too); falls back to the addon's
--                                         emblem when the id is unknown or the game refuses the file. Returns the
--                                         id drawn ("fallback" when it fell back).
--
-- Sheet icons come from six sheets (assets/settings-icons-source.png, -2-, -3-, -4-, -5- and -6-source.png),
-- cut and cleaned by tools/make_settings_icons.py into media/icons/<id>.tga (64 px, for cards and Home) and
-- <id>-small.tga (32 px, for list rows). Standalone feature art is noted below. docs/settings-icons.md lists every icon.

local R = TwichUI
local Icons = {}
R.Icons = Icons

local ICONS = R.PATH .. [[media\icons\]]

-- The addon's own emblem: shipped with TwichUI and drawn by every TwichUI window's header, so it is there
-- whenever an icon file isn't.
Icons.FALLBACK = R.ICON

-- Shown at or under this many UI units, a sheet icon uses its 32 px file (the game isn't relied on to make
-- smaller copies of an addon's texture when it draws it small).
Icons.SMALL_AT = 26

-- size: the logical size the artwork was cut for (its longer side fills `size - 2 * pad` of the square file).
local function Sheet(id)
    return { file = ICONS .. id, small = ICONS .. id .. "-small", size = 64, pad = 3, source = "sheet" }
end

-- Owner-approved V2.5 settings center supplemental illustrations; feature-specific art above remains canonical.
local function CenterIcon(id)
    return {file = ICONS .. id, small = ICONS .. id .. "-small", size = 64, pad = 0, source = "settingsCenterV25"}
end

-- Owner-approved navigation artwork (media/design-v1/Navigation; docs/design-system/reference-packages).
local NAV = R.PATH .. [[media\design-v1\Navigation\]]
local function NavIcon(name)
    return { file = NAV .. name .. "_64.tga", small = NAV .. name .. "_32.tga", size = 64, pad = 0, source = "navigationArtwork" }
end

local list = {
    workspaceHome = NavIcon("home"),
    workspaceInterface = NavIcon("interface"),
    workspaceCombat = NavIcon("combat"),
    workspaceAdventure = NavIcon("adventure"),
    workspaceEconomy = NavIcon("inventory_economy"),
    workspaceQualityOfLife = NavIcon("quality_of_life"),
    workspaceAppearance = NavIcon("appearance"),
    workspaceProfiles = NavIcon("profiles"),
    workspaceSystem = NavIcon("system"),
    settingsDiscover = CenterIcon("settingsDiscover"),
    settingsLayout = NavIcon("unlock_layout"),
    workspaceAlerts = NavIcon("alerts"),
    workspaceWhatsNew = NavIcon("whats_new"),
    settingsRelease = CenterIcon("settingsRelease"),
    settingsCustomize = {file = ICONS .. "settingsCustomize", size = 512, aspect = 2, source = "settingsCenterV25"},
    settingsExplore = {file = ICONS .. "settingsExplore", size = 512, aspect = 2, source = "settingsCenterV25"},
    settingsWhatsNew = {file = ICONS .. "settingsWhatsNew", size = 512, aspect = 2, source = "settingsCenterV25"},
    -- Owner-supplied Auraweave feature artwork; ready-made 64/32 px textures.
    timeflow = Sheet("timeflow"),                 -- a brass hourglass
    auraweave = Sheet("auraweave"),               -- a bronze weaving ring with three aura bands
    -- the first sheet, row by row
    home = Sheet("home"),                         -- a cottage
    magicInventory = { file = ICONS .. "magicInventory", small = ICONS .. "magicInventory-small", size = 64, pad = 3, source = "settingsHome" }, -- assets/settings-satchel-source.png
    notifications = Sheet("notifications"),       -- a bell
    qualityOfLife = Sheet("qualityOfLife"),       -- a feather and a cog
    markers = Sheet("markers"),                   -- a pennant
    chatCleaning = Sheet("chatCleaning"),         -- a speech bubble and a brush
    foodAndDrink = Sheet("foodAndDrink"),         -- bread and a cup
    hazardAlerts = Sheet("hazardAlerts"),         -- a warning shield
    vendorRestocking = Sheet("vendorRestocking"), -- a supply pouch with vials
    auctionHouse = Sheet("auctionHouse"),         -- merchant's scales and a coin
    journeyChronicle = Sheet("journeyChronicle"), -- an open journal with a ribbon
    sleepingBag = Sheet("sleepingBag"),           -- a rolled bedroll
    mapsNavigation = Sheet("mapsNavigation"),     -- a folded map and a location pin
    gearComparison = Sheet("gearComparison"),     -- a breastplate and an arrow
    classResources = Sheet("classResources"),     -- three resource crystals
    addonSkins = Sheet("addonSkins"),             -- a paintbrush and a frame corner
    profilesSharing = Sheet("profilesSharing"),   -- two portrait medallions
    -- the second sheet (assets/settings-icons-2-source.png)
    classPortrait = { file = R.PATH .. [[media\guildloc\class-WARRIOR]], small = R.PATH .. [[media\guildloc\class-WARRIOR-small]], size = 64, pad = 3, source = "guildLocations" },
    executeRange = { file = ICONS .. "executeRange", small = ICONS .. "executeRange-small", size = 64, pad = 3, source = "executeRange" }, -- assets/execute-range-source.png
    targetArt = Sheet("targetArt"),               -- a dragon head in a bronze corner frame
    mapPins = Sheet("mapPins"),                   -- a red map pin with teal ripple rings
    mapToolbar = Sheet("mapToolbar"),             -- a parchment map with a brass compass
    vendors = Sheet("vendors"),                   -- a merchant stall with a striped awning
    mage = Sheet("mage"),                         -- an arcane staff with a glowing blue orb
    guide = Sheet("guide"),                       -- a blue guidebook with a route arrow
    ammunition = Sheet("ammunition"),             -- a leather quiver of arrows
    troubleshooting = Sheet("troubleshooting"),   -- a magnifying glass over a scroll with a cog
    navigation = Sheet("navigation"),             -- an antique-gold compass rose
    profiles = Sheet("profiles"),                 -- one bronze portrait medallion with a red ribbon
    explore = Sheet("explore"),                   -- a brass spyglass (Home)
    appearance = Sheet("appearance"),             -- a painter's palette and brush (Home)
    reviewChanges = Sheet("reviewChanges"),       -- a ledger with a gold checkmark and quill (Home)
    summons = Sheet("summons"),                   -- a stone portal (Quality of life)
    resurrection = Sheet("resurrection"),         -- angelic wings around a gold ankh (Quality of life)
    releaseSpirit = Sheet("releaseSpirit"),       -- crossed battleground banners and a wisp (Quality of life)
    -- the third sheet (assets/settings-icons-3-source.png: an opaque background, removed by the tool)
    declineDuels = Sheet("declineDuels"),         -- crossed swords behind a red prohibition seal (Quality of life)
    quickKeybind = Sheet("quickKeybind"),         -- a gold key on a dark keyboard key (Quality of life)
    -- the fourth sheet (assets/settings-icons-4-source.png, 3 x 2): Reminders and the parts of its editor
    reminders = Sheet("reminders"),               -- a rolled parchment scroll with a bronze ribbon (the sixth sheet)
    -- Foresight's own mark: the owner's eye talisman (assets/foresight/). `reminders` above stays the generic reminder.
    foresight = { file = ICONS .. "foresight", small = ICONS .. "foresight-small", size = 128, pad = 3, source = "foresight" },
    -- the seventh sheet (assets/settings-icons-7-source.png, 3 x 2), with Timeflow's hourglass
    actionBars = Sheet("actionBars"),             -- a forged bar with three empty sockets
    -- Owner-supplied Personal Vitals art, outside the generated sheets (assets/originals/icons/).
    personalVitals = { file = ICONS .. "personalVitals", small = ICONS .. "personalVitals-small",
        size = 64, pad = 3, source = "personalVitals" },
    radial = Sheet("radial"),                     -- a six-part dial around a brass hub
    livingForge = Sheet("livingForge"),           -- an anvil with a lit ember
    interfaceOwnership = Sheet("interfaceOwnership"), -- two interlocking metal plates
    support = Sheet("support"),                   -- a lantern beside a sealed letter
    reminderShow = Sheet("reminderShow"),         -- a parchment shield in a bronze frame (Show)
    reminderWhen = Sheet("reminderWhen"),         -- three connected nodes (When)
    reminderPlacement = Sheet("reminderPlacement"), -- a panel within four corner marks (Placement)
    reminderPreview = Sheet("reminderPreview"),   -- an eye (Preview)
    reminderTest = Sheet("reminderTest"),         -- a checklist with a checkmark (Test)
    -- the fifth sheet (assets/settings-icons-5-source.png, 4 x 2): TwichUI Diagnostics' views
    diagOverview = Sheet("diagOverview"),         -- a magnifying glass over parchment (Overview)
    diagTimeline = Sheet("diagTimeline"),         -- an hourglass (Timeline)
    diagMemory = Sheet("diagMemory"),             -- a parchment with a trend line (Memory)
    diagOperations = Sheet("diagOperations"),     -- a bar chart (Operations)
    diagEvents = Sheet("diagEvents"),             -- connected nodes (Events and lifecycle)
    diagCompare = Sheet("diagCompare"),           -- a box of filed cards (Compare)
    diagErrors = Sheet("diagErrors"),             -- a torn page under a magnifying glass (Errors)
    diagExport = Sheet("diagExport"),             -- a scroll with an outward arrow (Export)
    -- the Reminders condition designer's emblem (assets/reminder-designer-source.png, cut by tools/make_reminder_designer_art.py);
    -- the editor's When section uses it where it exists and `reminderWhen` where it doesn't
    reminderDesigner = { file = R.PATH .. [[media\reminders\designer]], small = R.PATH .. [[media\reminders\designer-small]], size = 64, pad = 2, source = "reminderDesigner" },   -- a bronze ring with a check mark, joined to two smaller rings
    -- Healer Watch's own artwork (assets/healer-watch-source.png, cut by tools/make_healer_watch_art.py)
    healerWatch = { file = R.PATH .. [[media\healerwatch\vessel]], small = R.PATH .. [[media\healerwatch\vessel-small]], size = 64, pad = 2, source = "healerWatch" },   -- a mana flask
    healerWatchDrink = { file = R.PATH .. [[media\healerwatch\cup]], small = R.PATH .. [[media\healerwatch\cup-small]], size = 64, pad = 2, source = "healerWatch" },   -- a ceramic cup
    echoesOfFaith = { file = R.PATH .. [[media\echoes\DawnweaverGemLit_64]], small = R.PATH .. [[media\echoes\DawnweaverGemLit_32]], size = 64, pad = 2, source = "echoesOfFaith" },
    -- Guild Locations' settings illustration (assets/guild-locations-settings-source.png, cut by tools/make_guild_locations_art.py)
    -- Loot Rolls (tools/make_loot_roll_art.py, cut from assets/LOOT_ROLLS_*_MOCKUP.png)
    lootNeed = { file = R.PATH .. [[media\loot\need]], small = R.PATH .. [[media\loot\need-small]], size = 64, pad = 3, source = "lootRolls" },
    lootGreed = { file = R.PATH .. [[media\loot\greed]], small = R.PATH .. [[media\loot\greed-small]], size = 64, pad = 3, source = "lootRolls" },
    lootPass = { file = R.PATH .. [[media\loot\pass]], small = R.PATH .. [[media\loot\pass-small]], size = 64, pad = 3, source = "lootRolls" },
    lootQuality = { file = R.PATH .. [[media\loot\gem]], small = R.PATH .. [[media\loot\gem-small]], size = 64, pad = 3, source = "lootRolls" },
    lootType = { file = R.PATH .. [[media\loot\chest]], small = R.PATH .. [[media\loot\chest-small]], size = 64, pad = 3, source = "lootRolls" },
    lootSlot = { file = R.PATH .. [[media\loot\chest]], small = R.PATH .. [[media\loot\chest-small]], size = 64, pad = 3, source = "lootRolls" },
    lootRecipe = { file = R.PATH .. [[media\loot\scroll]], small = R.PATH .. [[media\loot\scroll-small]], size = 64, pad = 3, source = "lootRolls" },
    lootItem = { file = R.PATH .. [[media\loot\crystals]], small = R.PATH .. [[media\loot\crystals-small]], size = 64, pad = 3, source = "lootRolls" },
    lootBind = { file = R.PATH .. [[media\loot\scroll-no]], small = R.PATH .. [[media\loot\scroll-no-small]], size = 64, pad = 3, source = "lootRolls" },
    lootUpgrade = { file = R.PATH .. [[media\loot\upgrade]], small = R.PATH .. [[media\loot\upgrade-small]], size = 64, pad = 3, source = "lootRolls" },
    lootWhere = { file = R.PATH .. [[media\loot\door]], small = R.PATH .. [[media\loot\door-small]], size = 64, pad = 3, source = "lootRolls" },
    lootDelay = { file = R.PATH .. [[media\loot\hourglass]], small = R.PATH .. [[media\loot\hourglass-small]], size = 64, pad = 3, source = "lootRolls" },
    lootResult = { file = R.PATH .. [[media\loot\horn]], small = R.PATH .. [[media\loot\horn-small]], size = 64, pad = 3, source = "lootRolls" },
    lootRolls = { file = R.PATH .. [[media\loot\greed]], small = R.PATH .. [[media\loot\greed-small]], size = 64, pad = 3, source = "lootRolls" },   -- the feature's own: a stack of coins
    guildLocations = { file = R.PATH .. [[media\guildloc\settings]], small = R.PATH .. [[media\guildloc\settings-small]], size = 64, pad = 3, source = "guildLocations" },   -- a parchment map with three pins and a pennant
    mapPinsBroker = { file = R.PATH .. [[media\textures\map-pins-broker]], size = 64, source = "mapPins" },
    -- Action bar glows' settings illustration (assets/bar-glows-source.png, cut by tools/make_bar_glows_art.py)
    barGlows = { file = R.PATH .. [[media\barglows\settings]], small = R.PATH .. [[media\barglows\settings-small]], size = 64, pad = 2, source = "barGlows" },   -- a leather action bar strip with three ability icons, the middle one glowing
    camping = { file = R.PATH .. [[media\camping\settings]], small = R.PATH .. [[media\camping\settings-small]], size = 64, pad = 3, source = "camping" },   -- a campfire ringed with stones in a bronze octagonal frame (assets/camping-source.png)
    fishing = { file = R.PATH .. [[media\fishing\settings]], small = R.PATH .. [[media\fishing\settings-small]], size = 64, pad = 3, source = "fishing" },   -- the leaping fish in a bronze frame (TwichUI Fishing's texture pack, branding/feature_icon; tools/make_fishing_art.py)
}
-- Settings card headings from the owner's Quiet Forged packs (sources and references in assets/qol-icons and
-- assets/notification-hazard-icons). One 64 px file each, with its own padding and transparent background.
for id, file in pairs({ qolSummons = "qol-summons", qolResurrection = "qol-resurrection",
    qolBattlegrounds = "qol-battlegrounds", qolDuels = "qol-duels", qolInvitations = "qol-invitations",
    qolUnwantedInvitations = "qol-unwanted-invitations", qolMenus = "qol-menus-group-finder",
    qolErrors = "qol-error-messages", qolSparkles = "qol-sparkles",
    notificationArrival = "notification-zone-arrival", notificationFriend = "notification-friend-login",
    notificationTraining = "notification-new-training", notificationPartyDeath = "notification-party-deaths",
    notificationAll = "notification-all-cards", hazardFire = "hazard-fire", hazardElectricity = "hazard-electricity",
    hazardShadow = "hazard-shadow", hazardGeneral = "hazard-general" }) do
    list[id] = { file = ICONS .. file .. ".tga", size = 64, pad = 0, source = "settingsCards" }
end
Icons.list = list

function Icons.Get(id)
    return id and list[id] or nil
end

function Icons.Path(id, size)
    local e = Icons.Get(id)
    if not e then return Icons.FALLBACK end
    if e.small and size and size <= Icons.SMALL_AT then return e.small end
    return e.file
end

-- Sets texture to icon `id` shown `size` units square. The texture's size and points are the caller's.
function Icons.Apply(texture, id, size)
    local e = Icons.Get(id)
    local drawn = e and id or "fallback"
    local ok = texture:SetTexture(Icons.Path(id, size))
    -- SetTexture reports whether the game took the file (Forever's API documentation: `success`); a refused
    -- file falls back to the emblem rather than leaving an empty or green square beside the label
    if e and ok == false then
        texture:SetTexture(Icons.FALLBACK)
        drawn, e = "fallback", nil
    end
    if e and e.coords then texture:SetTexCoord(unpack(e.coords)) else texture:SetTexCoord(0, 1, 0, 1) end
    local tint = e and e.tint
    if tint then texture:SetVertexColor(tint[1], tint[2], tint[3], tint[4] or 1) else texture:SetVertexColor(1, 1, 1, 1) end
    return drawn
end
