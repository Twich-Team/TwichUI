-- Auraweave owns configuration only. No aura, unit, frame or preview data is persisted.
local R = TwichUI
local C = { VERSION = 2, HISTORY_LIMIT = 32 }
R.AuraweaveConfig = C
C.DEFAULTS = {
    preset = "living", height = 18, spacing = 2, opacity = 100, track = "charcoal",
    backgroundOpacity = 35, brightness = 100, border = false, icon = true, iconSide = "left",
    name = true, duration = true, stacks = true, fontSize = 11, motion = "enhanced", reducedMotion = false,
    palette = "group", helpful = true, harmful = true, onlyMine = true, timedOnly = true,
    maxDuration = 3600, helpfulLimit = 3, harmfulLimit = 3, sort = "expiration", descending = false,
    anchor = "auto", matchWidth = true, width = 240, x = 0, y = 6, grow = "up", scale = 100,
}
C.LIMITS = {
    height = {14,32}, spacing = {0,12}, opacity = {20,100}, backgroundOpacity = {0,100},
    brightness = {20,100}, fontSize = {8,18}, maxDuration = {1,86400},
    helpfulLimit = {1,12}, harmfulLimit = {1,12}, width = {100,700},
    x = {-4096,4096}, y = {-4096,4096}, scale = {50,200},
}
C.CHOICES = {
    preset = {{"living","Living Ink"},{"static","Static Spell Ink"},{"minimal","Minimal"},{"bronze","Fine Bronze"}},
    track = {{"charcoal","Charcoal"},{"graphite","Graphite"},{"warm_leather","Warm leather"},{"brushed_metal","Brushed metal"}},
    iconSide = {{"left","Left"},{"right","Right"}},
    motion = {{"static","Static"},{"subtle","Subtle (preview)"},{"enhanced","Enhanced (preview)"}},
    palette = {{"group","Group color"},{"neutral","Neutral"},{"shadow","Violet"},{"holy","Radiant"},{"fire","Ember"},
        {"nature","Verdant"},{"frost","Glacial"},{"arcane","Mystic"},{"physical","Steel"}},
    sort = {{"expiration","Expiration"},{"name","Name"},{"index","Native default"}},
    anchor = {{"auto","Automatic"},{"ellesmere","EllesmereUI"},{"blizzard","Blizzard target"},{"manual","Manual"}},
    grow = {{"up","Up"},{"down","Down"}},
}
-- The settings TwichUI 2.5 knew. Sharing keeps them in their own group, which that version counts.
local legacyDefaults = {}
for key,value in pairs(C.DEFAULTS) do legacyDefaults[key]=value end
C.LEGACY_DEFAULTS = legacyDefaults
C.DEFAULTS.track, C.DEFAULTS.backgroundOpacity = "graphite", 63
C.DEFAULTS.fontSize = 12 -- after the copy: 2.5's own default stays as it was
C.COLORS, C.STRINGS = {}, {fontFamily=true,fillTexture=true}
local additions = {
    presentation="living",materialTheme="auto",boundaryStyle="living",edgePreset="living",crestSize=100,crestIntensity=100,edgeParticles=1,eventIntensity=75,dissolveOpacity=70,
    groupSpacing=4,fillOpacity=100,iconSize=0,iconGap=2,iconInset=7,borderThickness=1,
    iconBorderThickness=1,motionIntensity=50,motionSpeed=100,effectOpacity=100,warningSeconds=3,
    iconBorder=false,fontShadow=true,edgeGlow=true,wisps=true,motes=true,
    assignmentFlash=true,endFlash=true,lowTimeColorEnabled=true,spellColors=true,
    backgroundColor="FFFFFFFF",fillColor="FFFFFFFF",helpfulColor="FF3CDB1C",harmfulColor="FFB11CF2",
    borderColor="FF70513B",iconBorderColor="FF70513B",fontColor="FFF5F0E0",fontShadowColor="DD000000",
    lowTimeColor="FFE8C88F",fontFamily="readable",fillTexture="auto",fillDirection="normal",
    borderMaterial="bronze",fontOutline="none",fontAlign="left",fxTheme="group",durationFormat="native",
}
for key,value in pairs(additions) do C.DEFAULTS[key]=value end
for _,key in ipairs({"backgroundColor","fillColor","helpfulColor","harmfulColor","borderColor",
    "iconBorderColor","fontColor","fontShadowColor","lowTimeColor"}) do C.COLORS[key]=true end
local extraLimits={
    crestSize={65,130},crestIntensity={0,120},edgeParticles={0,2},eventIntensity={0,100},dissolveOpacity={0,100},
    groupSpacing={0,24},fillOpacity={0,100},iconSize={0,48},iconGap={0,16},iconInset={0,20},
    borderThickness={1,3},iconBorderThickness={1,3},motionIntensity={0,100},motionSpeed={25,200},effectOpacity={0,100},warningSeconds={0,10}}
for key,range in pairs(extraLimits) do C.LIMITS[key]=range end
C.LIMITS.height,C.LIMITS.fontSize,C.LIMITS.opacity={14,48},{6,32},{0,100}
C.CHOICES.boundaryStyle={{"contained","Contained Energy"},{"living","Living Edge"},{"ethereal","Ethereal"}}
C.CHOICES.edgePreset={{"restrained","Restrained"},{"living","Living"},{"ascendant","Ascendant"}}
C.CHOICES.presentation=C.CHOICES.edgePreset
C.CHOICES.materialTheme={{"legacy","Use fill texture"},{"auto","By spell and aura type"},
    {"holy","Holy"},{"shadow","Shadow"},{"fire","Fire"},{"frost","Frost"},
    {"nature","Nature"},{"arcane","Arcane"},{"blood","Blood"},{"poison","Poison"}}
C.PRESENTATIONS={
    restrained={materialTheme="auto",edgePreset="restrained",motion="subtle",wisps=false,motes=false,
        edgeParticles=0,eventIntensity=50,dissolveOpacity=35},
    living={materialTheme="auto",edgePreset="living",motion="enhanced",wisps=true,motes=true,
        edgeParticles=1,eventIntensity=75,dissolveOpacity=70},
    ascendant={materialTheme="auto",edgePreset="ascendant",motion="enhanced",wisps=true,motes=true,
        edgeParticles=2,eventIntensity=92,dissolveOpacity=84},
}
C.CHOICES.motion={{"static","Static"},{"subtle","Subtle"},{"enhanced","Enhanced"}}
C.CHOICES.palette[#C.CHOICES.palette+1]={"custom","Custom color"}
C.CHOICES.fillDirection={{"normal","Drain toward left"},{"reverse","Drain toward right"}}
C.CHOICES.borderMaterial={{"bronze","Fine bronze"},{"solid","Solid color"}}
C.CHOICES.fontOutline={{"none","None"},{"outline","Outline"},{"thick","Thick outline"}}
C.CHOICES.fontAlign={{"left","Left"},{"center","Center"},{"right","Right"}}
C.CHOICES.fxTheme={{"group","Group theme"},{"shadow","Shadow threads"},{"holy","Holy rays"},
    {"fire","Fire embers"},{"nature","Nature veins"},{"frost","Frost crystals"},{"arcane","Arcane threads"},{"physical","Physical sheen"}}
C.CHOICES.durationFormat={{"native","Compact"},{"twoUnits","Two units"},{"seconds","Whole seconds"},{"decimal","Decimal seconds"}}
-- The dark behind the glowing art on the filled side of a bar. 0 leaves only the light.
additions.fillBackOpacity,additions.fillBackColor=0,"FF000000"
C.COLORS.fillBackColor,C.LIMITS.fillBackOpacity=true,{0,100}
-- The stack count sits in its own place, or reads after the spell name as "(4)".
additions.stackPlace="own"
C.CHOICES.stackPlace={{"own","Its own place on the bar"},{"name","After the name, as (4)"},{"before","Before the name, as (4)"}}
-- A soft plate behind a piece of text: opacity 0 is off.
additions.fontPlate,additions.fontPlateColor=0,"FF000000"
C.COLORS.fontPlateColor,C.LIMITS.fontPlate=true,{0,100}
for _,prefix in ipairs({"name","duration","stacks"}) do
    additions[prefix.."FontPlate"],additions[prefix.."FontPlateColor"]=0,"FF000000"
    C.COLORS[prefix.."FontPlateColor"],C.LIMITS[prefix.."FontPlate"]=true,{0,100}
    additions[prefix.."Style"]=false
    additions[prefix.."FontFamily"]="readable"
    additions[prefix.."FontSize"]=12
    additions[prefix.."FontColor"]="FFF5F0E0"
    additions[prefix.."FontOutline"]="none"
    additions[prefix.."FontShadow"]=true
    additions[prefix.."FontShadowColor"]="DD000000"
    additions[prefix.."FontAlign"]=prefix=="name" and "left" or "right"
    C.STRINGS[prefix.."FontFamily"]=true
    C.COLORS[prefix.."FontColor"],C.COLORS[prefix.."FontShadowColor"]=true,true
    C.LIMITS[prefix.."FontSize"]={6,32}
    C.CHOICES[prefix.."FontOutline"]=C.CHOICES.fontOutline
    C.CHOICES[prefix.."FontAlign"]=C.CHOICES.fontAlign
end
for key,value in pairs(additions) do C.DEFAULTS[key]=value end
-- Optional user-authored exclusions go directly to native candidate filtering.
-- They remain module-only and never depend on observing live aura identity.
C.DEFAULTS.helpfulHiddenSpells,C.DEFAULTS.harmfulHiddenSpells="none","none"
C.SPELL_LISTS={helpfulHiddenSpells=true,harmfulHiddenSpells=true}
-- Default ignore groups the player turned back on (see Ignores.lua).
C.DEFAULTS.defaultsShown="none"
local function ValidNames(value)
    if value=="none" then return true end
    return #value<=600 and value:match("^[%a,]+$")~=nil and not value:find(",,",1,true)
        and not value:find("^,") and not value:find(",$")
end
-- The player's own colors: up to 8 entries of "id.id/h/theme/AARRGGBB", joined by ";". The letter is h for a
-- buff, d for a debuff, a for either.
C.DEFAULTS.customSpells="none"
C.CUSTOM_LIMIT=8
C.CUSTOM_THEMES={{"shadow","Shadow"},{"holy","Holy"},{"fire","Fire"},{"nature","Nature"},{"frost","Frost"},
    {"arcane","Arcane"},{"physical","Physical"},{"custom","My color"},
    {"livingholy","Living Holy"},{"livingblood","Living Blood"},{"livingpoison","Living Poison"}}
local PILOT = { livingholy = true, livingblood = true, livingpoison = true }
function C.IsPilot(theme) return PILOT[theme] == true end

-- Separate IDs keep the original inks and v0.1 overrides selectable.
C.PAINTED = {}
for _, name in ipairs({"Holy","Shadow","Fire","Frost","Nature","Arcane","Blood","Poison"}) do
    local id = "painted" .. name:lower()
    C.PAINTED[id] = name:lower()
    C.CUSTOM_THEMES[#C.CUSTOM_THEMES+1] = {id,"Painted " .. name}
end
function C.CanTint(theme) return PILOT[theme] or C.PAINTED[theme] ~= nil end
function C.CustomList(value)
    if value=="none" then return {} end
    if type(value)~="string" or #value>1200 then return nil end
    local themes,out,seen={},{},{}
    for _,theme in ipairs(C.CUSTOM_THEMES) do themes[theme[1]]=true end
    for part in (value..";"):gmatch("(.-);") do
        local list,kind,theme,color=part:match("^([%d%.]+)/([hda])/(%a+)/(%x%x%x%x%x%x%x%x)$")
        local tinted
        if not list then
            list,kind,theme,color=part:match("^([%d%.]+)/([hda])/(%a+)/(%x%x%x%x%x%x%x%x)/t$")
            if not C.CanTint(theme) then return nil end
            tinted = true
        end
        if not list or not themes[theme] or #out>=C.CUSTOM_LIMIT then return nil end
        local ids={}
        for token in (list.."."):gmatch("(.-)%.") do
            local id=tonumber(token)
            if not id or id<1 or id>9999999 or seen[id] or #ids>=24 then return nil end
            seen[id]=true
            ids[#ids+1]=id
        end
        out[#out+1]={ids=ids,kind=kind,theme=theme,color=color,tinted=tinted}
    end
    return out
end
function C.SetCustomList(list)
    local parts={}
    for _,entry in ipairs(list) do
        parts[#parts+1]=table.concat(entry.ids,".").."/"..entry.kind.."/"..entry.theme.."/"..entry.color
            .. (entry.tinted and "/t" or "")
    end
    return C.Set("customSpells",#parts>0 and table.concat(parts,";") or "none")
end
function C.SpellMap(value)
    if value=="none" or value=="" then return {} end
    if type(value)~="string" or #value>100 or value:find("%c") then return nil end
    local map,count={},0
    for token in (value..","):gmatch("(.-),") do
        local text=token:match("^%s*(%d+)%s*$")
        local id=text and tonumber(text)
        if not id or id<1 or id>9999999 or map[id] then return nil end
        count=count+1;if count>12 then return nil end
        map[id]=true
    end
    return count>0 and map or nil
end
C.SCOPED, C.ENUM = {}, {}
for key in pairs(additions) do C.SCOPED[key]=true end
for _, key in ipairs({"preset","height","spacing","opacity","track","backgroundOpacity","brightness","border","icon",
    "iconSide","name","duration","stacks","fontSize","motion","reducedMotion","palette"}) do C.SCOPED[key] = true end
for key, choices in pairs(C.CHOICES) do
    C.ENUM[key] = {}
    for _, choice in ipairs(choices) do C.ENUM[key][choice[1]] = true end
end
-- Bars above the player's own frame: off until asked for, with their own filters and place. Their design
-- follows the target bars until "Player bars" changes something.
for key,value in pairs({playerEnabled=false,playerHelpful=true,playerHarmful=false,playerOnlyMine=false,
    playerTimedOnly=true,playerMaxDuration=3600,playerHelpfulLimit=4,playerHarmfulLimit=3,playerAnchor="auto",
    playerMatchWidth=true,playerWidth=240,playerX=0,playerY=6,playerGrow="up",playerScale=100}) do
    C.DEFAULTS[key]=value
end
for _,name in ipairs({"MaxDuration","HelpfulLimit","HarmfulLimit","Width","X","Y","Scale"}) do
    local from=name:sub(1,1):lower()..name:sub(2)
    C.LIMITS["player"..name]=C.LIMITS[from]
end
C.CHOICES.playerAnchor={{"auto","Automatic"},{"ellesmere","EllesmereUI"},{"blizzard","Blizzard player frame"},{"manual","Manual"}}
C.CHOICES.playerGrow=C.CHOICES.grow
for _,key in ipairs({"playerAnchor","playerGrow"}) do
    C.ENUM[key]={}
    for _,choice in ipairs(C.CHOICES[key]) do C.ENUM[key][choice[1]]=true end
end
local SCOPES={"all","helpful","harmful","player"}
-- The player bar's own choices, apart from the target bars': effects it always shows, and effects taken off it.
C.PLAYER_LIST_LIMIT = 40
C.DEFAULTS.playerAddedSpells,C.DEFAULTS.playerRemovedSpells="none","none"
C.ID_LISTS={playerAddedSpells=true,playerRemovedSpells=true}
-- "id,id" or "none", as an ordered list; nil for anything else.
function C.IdList(value)
    if value=="none" then return {} end
    if type(value)~="string" or #value>400 or not value:match("^[%d,]+$") then return nil end
    local out,seen={},{}
    for token in (value..","):gmatch("(.-),") do
        local id=tonumber(token)
        if not id or id<1 or id>9999999 or seen[id] or #out>=C.PLAYER_LIST_LIMIT then return nil end
        seen[id]=true;out[#out+1]=id
    end
    return out
end
local keys = {}
for key in pairs(C.DEFAULTS) do keys[#keys+1] = key end
table.sort(keys)
local listeners, undo, redo, editDepth, editBefore = {}, {}, {}, 0, nil
local function Scope(scope) return scope == nil or scope == "all" or scope == "helpful" or scope == "harmful" or scope == "player" end
local function Scoped(scope) return scope == "helpful" or scope == "harmful" or scope == "player" end
local function Store(create)
    local db = TwichUIDB
    if type(db) ~= "table" then return nil end
    if type(db.ui) ~= "table" then if not create then return nil end; db.ui = {} end
    local saved = db.ui.auraweave
    if type(saved) ~= "table" then
        if not create then return nil end
        saved = {version=C.VERSION,presentation=C.DEFAULTS.presentation}; db.ui.auraweave = saved
    end
    return saved
end
local function Compatible(version) return version == nil or version == 1 or version == C.VERSION end
local function Writable()
    local saved = Store(false)
    if saved and not Compatible(saved.version) then return false end
    return not (R.Persist and R.Persist.IsHeld and R.Persist.IsHeld("TwichUIDB"))
end
function C.CanEdit() return Writable() end
-- Root polarity toggles are booleans. Scoped appearance has its own namespace
-- so an override never replaces a filter, including during undo and import.
local function Group(saved,scope,create)
    if not saved then return nil end
    local groups=saved.appearance
    if type(groups)~="table" then
        if not create then return nil end
        groups={}; saved.appearance=groups
    end
    local group=groups[scope]
    if type(group)~="table" then
        if not create then return nil end
        group={}; groups[scope]=group
    end
    return group
end
function C.Valid(key, value)
    local default = C.DEFAULTS[key]
    if default == nil or type(value) ~= type(default) then return false end
    if type(default) == "number" then
        local lim = C.LIMITS[key]
        return value == value and value % 1 == 0 and value >= lim[1] and value <= lim[2]
    end
    if type(default) ~= "string" then return true end
    if C.SPELL_LISTS[key] then return value~="" and C.SpellMap(value)~=nil end
    if key=="defaultsShown" then return ValidNames(value) end
    if C.ID_LISTS[key] then return C.IdList(value)~=nil end
    if key=="customSpells" then return C.CustomList(value)~=nil end
    if C.COLORS[key] then return #value==8 and value:match("^%x+$")~=nil end
    if C.STRINGS[key] then return #value>0 and #value<=80 and value:match("%S")~=nil and not value:find("[%c=|]") end
    return C.ENUM[key] and C.ENUM[key][value] == true or false
end
function C.HasOverride(key,scope)
    local saved=Store(false)
    local group=saved and Compatible(saved.version) and Scoped(scope) and Group(saved,scope,false)
    return group and C.Valid(key,group[key]) or false
end
function C.Get(key, scope)
    if not Scope(scope) then return nil end
    local saved, value = Store(false)
    if saved and Compatible(saved.version) then
        local group=Scoped(scope) and C.SCOPED[key] and Group(saved,scope,false)
        if group then value=group[key] end
        if not C.Valid(key,value) then value = saved[key] end
    end
    if C.Valid(key,value) then return value end
    if C.SCOPED[key] and saved and Compatible(saved.version) then
        local group = Scoped(scope) and Group(saved,scope,false)
        local preset = C.PRESENTATIONS[group and group.presentation or saved.presentation]
        if preset and preset[key] ~= nil then return preset[key] end
        -- Profiles saved before the appearance presets keep their old fill.
        if key=="materialTheme" then return "legacy" end
        if not preset and (key=="track" or key=="backgroundOpacity") then return legacyDefaults[key] end
    end
    return C.DEFAULTS[key]
end
function C.Snapshot(scope)
    local out = {}
    for _, key in ipairs(keys) do out[key] = C.Get(key,scope) end
    return out
end
-- A player bar's look: the target bars' look for its kind, then anything changed for the player bars.
function C.PlayerSnapshot(polarity)
    local out = C.Snapshot(polarity)
    local saved = Store(false)
    local group = saved and Compatible(saved.version) and Group(saved,"player",false)
    if group then
        for key in pairs(C.SCOPED) do
            if C.Valid(key,group[key]) then
                out[key] = group[key]
            elseif group.presentation and not (C.Valid(key,saved[key]) or C.HasOverride(key,polarity)) then
                local preset = C.PRESENTATIONS[group.presentation]
                if preset and preset[key] ~= nil then out[key] = preset[key] end
            end
        end
    end
    return out
end
function C.Subscribe(fn) listeners[#listeners+1] = fn end
function C.Notify(key,scope)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn,key,scope or "all")
        if not ok then R.Fault("Auraweave configuration",err) end
    end
end
-- History captures only owned fields; unrelated/future keys are never traversed or erased.
local function Capture()
    local saved, out = Store(false), {all={},helpful={},harmful={},player={}}
    if not saved then out.all.presentation=C.DEFAULTS.presentation; return out end
    for _, key in ipairs(keys) do
        if C.Valid(key,saved[key]) then out.all[key] = saved[key] end
        if C.SCOPED[key] then
            for _, scope in ipairs({"helpful","harmful","player"}) do
                local t = Group(saved,scope,false)
                if type(t) == "table" and C.Valid(key,t[key]) then out[scope][key] = t[key] end
            end
        end
    end
    return out
end
local function Same(a,b)
    for _, scope in ipairs(SCOPES) do
        for _, key in ipairs(keys) do if a[scope][key] ~= b[scope][key] then return false end end
    end
    return true
end
local function Push(before)
    local after = Capture()
    if Same(before,after) then return end
    undo[#undo+1] = {before=before,after=after}
    if #undo > C.HISTORY_LIMIT then table.remove(undo,1) end
    redo = {}
end
function C.BeginEdit() editDepth = editDepth+1 end
function C.EndEdit()
    if editDepth == 0 then return false end
    editDepth = editDepth-1
    if editDepth == 0 and editBefore then local before=editBefore; editBefore=nil; Push(before) end
    return true
end
function C.Set(key,value,scope)
    if C.SPELL_LISTS[key] and type(value)=="string" and value:match("^%s*$") then value="none" end
    scope = scope or "all"
    if not Scope(scope) or (Scoped(scope) and not C.SCOPED[key]) or not C.Valid(key,value) or not Writable() then return false end
    if key ~= "presentation" and C.Get(key,scope) == value then return true end
    local before = Capture()
    local saved = Store(true)
    if not saved then return false end
    saved.version = C.VERSION
    local dest = saved
    if Scoped(scope) then
        dest=Group(saved,scope,true)
    end
    if dest[key] == value then return true end
    dest[key]=value
    if editDepth > 0 then editBefore=editBefore or before else Push(before) end
    C.Notify(key,scope)
    return true
end
local function SetIds(key,list) return C.Set(key,#list>0 and table.concat(list,",") or "none") end
local function Without(list,id)
    local out={}
    for _,other in ipairs(list) do if other~=id then out[#out+1]=other end end
    return out
end
-- Moves a spell onto the player bar ("add"), off it ("remove"), or back to the ordinary filters ("restore").
-- One undo step; the target bars' lists are never touched.
function C.PlayerEffect(id,what)
    if type(id)~="number" or (what~="add" and what~="remove" and what~="restore") then return false end
    local added=Without(C.IdList(C.Get("playerAddedSpells")),id)
    local removed=Without(C.IdList(C.Get("playerRemovedSpells")),id)
    if what=="add" then added[#added+1]=id elseif what=="remove" then removed[#removed+1]=id end
    if #added>C.PLAYER_LIST_LIMIT or #removed>C.PLAYER_LIST_LIMIT then return false end
    C.BeginEdit()
    local ok=SetIds("playerAddedSpells",added)
    ok=SetIds("playerRemovedSpells",removed) and ok
    C.EndEdit()
    return ok
end
local sections = {
    design = C.SCOPED,
    auras = {helpful=true,harmful=true,onlyMine=true,timedOnly=true,maxDuration=true,helpfulLimit=true,harmfulLimit=true,sort=true,descending=true,helpfulHiddenSpells=true,harmfulHiddenSpells=true,defaultsShown=true},
    position = {anchor=true,matchWidth=true,width=true,x=true,y=true,grow=true,scale=true},
    playerPosition = {playerAnchor=true,playerMatchWidth=true,playerWidth=true,playerX=true,playerY=true,playerGrow=true,playerScale=true},
    player = {playerHelpful=true,playerHarmful=true,playerOnlyMine=true,playerTimedOnly=true,playerMaxDuration=true,
        playerHelpfulLimit=true,playerHarmfulLimit=true,playerAddedSpells=true,playerRemovedSpells=true,playerAnchor=true,playerMatchWidth=true,playerWidth=true,
        playerX=true,playerY=true,playerGrow=true,playerScale=true},
}
function C.Reset(section,scope)
    scope=scope or "all"
    if not Scope(scope) or not Writable() or (section ~= "all" and not sections[section]) then return false end
    local saved = Store(false)
    if not saved then return true end
    local before=Capture()
    saved.version=C.VERSION
    local targets = section == "all" and scope == "all" and SCOPES or {scope}
    for _, target in ipairs(targets) do
        local dest=target == "all" and saved or Group(saved,target,false)
        if type(dest)=="table" then
            for _,key in ipairs(keys) do
                if (section=="all" or sections[section][key]) and (target=="all" or C.SCOPED[key]) then dest[key]=nil end
            end
        end
    end
    if scope=="all" and (section=="design" or section=="all") then saved.presentation=C.DEFAULTS.presentation end
    if editDepth>0 then editBefore=editBefore or before else Push(before) end
    C.Notify(nil,scope)
    return true
end
function C.InheritPresentation(scope)
    scope=scope or "all"
    if not Scope(scope) or not Writable() then return false end
    local saved=Store(false)
    local dest=saved and (scope=="all" and saved or Group(saved,scope,false))
    if not dest then return true end
    local before=Capture()
    for _,preset in pairs(C.PRESENTATIONS) do
        for key in pairs(preset) do dest[key]=nil end
    end
    if scope=="all" and not dest.presentation then dest.presentation=C.DEFAULTS.presentation end
    Push(before)
    C.Notify(nil,scope)
    return true
end

local presets={
    living={preset="living",track="charcoal",fillTexture="auto",brightness=100,border=false,motion="enhanced",edgeGlow=true,wisps=true,motes=true},
    static={preset="static",track="charcoal",fillTexture="auto",brightness=100,border=false,motion="static",edgeGlow=true,wisps=true,motes=true},
    minimal={preset="minimal",track="graphite",fillTexture="minimal",brightness=55,border=false,motion="static",edgeGlow=false,wisps=false,motes=false,iconBorder=false},
    bronze={preset="bronze",track="warm_leather",fillTexture="auto",brightness=100,border=true,borderMaterial="bronze",borderThickness=1,motion="enhanced",edgeGlow=true,wisps=true,motes=true,iconBorder=true},
}
function C.ApplyPreset(id,scope)
    local preset=presets[id]
    if not preset or not Scope(scope) or not Writable() then return false end
    C.BeginEdit()
    for key,value in pairs(preset) do C.Set(key,value,scope) end
    C.EndEdit()
    return true
end
local function Restore(snapshot)
    local saved=Store(true)
    if not saved then return false end
    saved.version=C.VERSION
    for _,scope in ipairs(SCOPES) do
        local dest=scope=="all" and saved or Group(saved,scope,true)
        for _,key in ipairs(keys) do if scope=="all" or C.SCOPED[key] then dest[key]=snapshot[scope][key] end end
    end
    C.Notify(nil,"all")
    return true
end
function C.CanUndo() return #undo>0 end
function C.CanRedo() return #redo>0 end
function C.Undo()
    if not Writable() or editDepth>0 or #undo==0 then return false end
    local entry=table.remove(undo)
    if not Restore(entry.before) then undo[#undo+1]=entry; return false end
    redo[#redo+1]=entry; return true
end
function C.Redo()
    if not Writable() or editDepth>0 or #redo==0 then return false end
    local entry=table.remove(redo)
    if not Restore(entry.after) then redo[#redo+1]=entry; return false end
    undo[#undo+1]=entry; return true
end
local function ProfileChanged()
    undo,redo,editBefore,editDepth={},{},nil,0
    C.Notify(nil,"all")
end
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("look","auraweave",function()
        ProfileChanged()
    end)
end
if R.Profiles and R.Profiles.OnChange then
    -- Duplicate changes profile identity without an apply phase. History belongs
    -- to the profile where the edit happened, even when the values were copied.
    R.Profiles.OnChange(function(kind) if kind=="duplicate" then ProfileChanged() end end)
end
