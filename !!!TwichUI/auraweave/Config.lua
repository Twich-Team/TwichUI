-- Auraweave owns configuration only. No aura, unit, frame or preview data is persisted.
local R = TwichUI
local C = { VERSION = 2, MAX_IMPORT = 16384, HISTORY_LIMIT = 32 }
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
-- Keep the development v1 wire contract for validated, lossless import migration.
local legacyDefaults, legacyLimits, legacyEnums = {}, {}, {}
for key,value in pairs(C.DEFAULTS) do legacyDefaults[key]=value end
for key,range in pairs(C.LIMITS) do legacyLimits[key]={range[1],range[2]} end
for key,choices in pairs(C.CHOICES) do
    legacyEnums[key]={}
    for _,choice in ipairs(choices) do legacyEnums[key][choice[1]]=true end
end
C.LEGACY_DEFAULTS = legacyDefaults
C.DEFAULTS.fontSize = 12 -- after the copy: an old profile being brought over keeps the size it was made with
C.COLORS, C.STRINGS = {}, {fontFamily=true,fillTexture=true}
local additions = {
    groupSpacing=4,fillOpacity=100,iconSize=0,iconGap=2,iconInset=7,borderThickness=1,
    iconBorderThickness=1,motionIntensity=50,warningSeconds=3,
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
local extraLimits={groupSpacing={0,24},fillOpacity={0,100},iconSize={0,48},iconGap={0,16},iconInset={0,20},
    borderThickness={1,3},iconBorderThickness={1,3},motionIntensity={0,100},warningSeconds={0,10}}
for key,range in pairs(extraLimits) do C.LIMITS[key]=range end
C.LIMITS.height,C.LIMITS.fontSize,C.LIMITS.opacity={14,48},{6,32},{0,100}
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
    {"arcane","Arcane"},{"physical","Physical"},{"custom","My color"}}
function C.CustomList(value)
    if value=="none" then return {} end
    if type(value)~="string" or #value>1200 then return nil end
    local themes,out,seen={},{},{}
    for _,theme in ipairs(C.CUSTOM_THEMES) do themes[theme[1]]=true end
    for part in (value..";"):gmatch("(.-);") do
        local list,kind,theme,color=part:match("^([%d%.]+)/([hda])/(%a+)/(%x%x%x%x%x%x%x%x)$")
        if not list or not themes[theme] or #out>=C.CUSTOM_LIMIT then return nil end
        local ids={}
        for token in (list.."."):gmatch("(.-)%.") do
            local id=tonumber(token)
            if not id or id<1 or id>9999999 or seen[id] or #ids>=24 then return nil end
            seen[id]=true
            ids[#ids+1]=id
        end
        out[#out+1]={ids=ids,kind=kind,theme=theme,color=color}
    end
    return out
end
function C.SetCustomList(list)
    local parts={}
    for _,entry in ipairs(list) do
        parts[#parts+1]=table.concat(entry.ids,".").."/"..entry.kind.."/"..entry.theme.."/"..entry.color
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
        saved = {version=C.VERSION}; db.ui.auraweave = saved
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
    if key=="customSpells" then return C.CustomList(value)~=nil end
    if C.COLORS[key] then return #value==8 and value:match("^%x+$")~=nil end
    if C.STRINGS[key] then return #value>0 and #value<=80 and value:match("%S")~=nil and not value:find("[%c=|]") end
    return C.ENUM[key] and C.ENUM[key][value] == true or false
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
            if C.Valid(key,group[key]) then out[key] = group[key] end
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
    if not saved then return out end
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
    if C.Get(key,scope) == value then return true end
    local before = Capture()
    local saved = Store(true)
    if not saved then return false end
    saved.version = C.VERSION
    local dest = saved
    if Scoped(scope) then
        dest=Group(saved,scope,true)
    end
    dest[key]=value
    if editDepth > 0 then editBefore=editBefore or before else Push(before) end
    C.Notify(key,scope)
    return true
end
local sections = {
    design = C.SCOPED,
    auras = {helpful=true,harmful=true,onlyMine=true,timedOnly=true,maxDuration=true,helpfulLimit=true,harmfulLimit=true,sort=true,descending=true,helpfulHiddenSpells=true,harmfulHiddenSpells=true,defaultsShown=true},
    position = {anchor=true,matchWidth=true,width=true,x=true,y=true,grow=true,scale=true},
    player = {playerHelpful=true,playerHarmful=true,playerOnlyMine=true,playerTimedOnly=true,playerMaxDuration=true,
        playerHelpfulLimit=true,playerHarmfulLimit=true,playerAnchor=true,playerMatchWidth=true,playerWidth=true,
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
    if editDepth>0 then editBefore=editBefore or before else Push(before) end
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
-- A tiny bounded data-only format. Every key/type/value is validated; no executable deserializer.
-- Export includes effective defaults and sparse per-group overrides, never the enable switch.
function C.Export()
    if not Writable() then return nil,"This Auraweave profile is read-only; export was not created." end
    local out={"TUI-AURAWEAVE:"..C.VERSION}
    local saved=Capture()
    for _,scope in ipairs(SCOPES) do
        for _,key in ipairs(keys) do
            local value
            if scope=="all" then value=C.Get(key) else value=saved[scope][key] end
            if value~=nil then out[#out+1]=scope.."."..key.."="..tostring(value) end
        end
    end
    return table.concat(out,"\n")
end
local function ValidLegacy(key,value)
    local default=legacyDefaults[key]
    if default==nil or type(value)~=type(default) then return false end
    if type(default)=="number" then
        local lim=legacyLimits[key]
        return value==value and value%1==0 and value>=lim[1] and value<=lim[2]
    end
    return type(default)~="string" or (legacyEnums[key] and legacyEnums[key][value]==true) or false
end
local function ValidateImport(data)
    if type(data)~="table" or (data.version~=1 and data.version~=C.VERSION) then return nil,"Unsupported Auraweave version." end
    local legacy=data.version==1
    local expected=legacy and legacyDefaults or C.DEFAULTS
    local out={version=C.VERSION,all={},helpful={},harmful={},player={}}
    for key in pairs(data) do if key~="version" and key~="all" and key~="helpful" and key~="harmful" and key~="player" then return nil,"Unknown import section." end end
    for _,scope in ipairs(SCOPES) do
        local t=data[scope]
        if t==nil and scope=="player" then t={} end
        if type(t)~="table" then return nil,"Missing import section." end
        local count=0
        for key,value in pairs(t) do
            count=count+1
            local valid=legacy and ValidLegacy(key,value) or (not legacy and C.Valid(key,value))
            if count>#keys or not valid or (scope~="all" and not C.SCOPED[key]) then return nil,"Invalid Auraweave setting." end
            out[scope][key]=value
        end
        if scope=="all" then
            for key in pairs(expected) do if out.all[key]==nil then return nil,"Incomplete Auraweave profile." end end
            if legacy then for key,value in pairs(C.DEFAULTS) do if out.all[key]==nil then out.all[key]=value end end end
        end
    end
    return out
end
function C.PreviewImport(text)
    if type(text)~="string" or #text>C.MAX_IMPORT or text:find("\r") or text:find("%z") then return nil,"Invalid or oversized import." end
    local first,body=text:match("^([^\n]+)\n(.*)$")
    local version=first and tonumber(first:match("^TUI%-AURAWEAVE:(%d+)$"))
    if version~=1 and version~=C.VERSION then return nil,"Unsupported Auraweave version." end
    local data={version=version,all={},helpful={},harmful={},player={}}
    local count=0
    for line in (body.."\n"):gmatch("([^\n]*)\n") do
        if line~="" then
            count=count+1
            if count>#keys*4 then return nil,"Too many settings." end
            local scope,key,raw=line:match("^(%a+)%.(%a+)=(.+)$")
            if not scope or not data[scope] or type(data[scope])~="table" or data[scope][key]~=nil then return nil,"Invalid or duplicate setting." end
            local default=C.DEFAULTS[key]
            local value=raw
            if type(default)=="boolean" then if raw=="true" then value=true elseif raw=="false" then value=false else return nil,"Invalid boolean." end
            elseif type(default)=="number" then if not raw:match("^%-?%d+$") then return nil,"Invalid number." end; value=tonumber(raw) end
            if not C.Valid(key,value) or (scope~="all" and not C.SCOPED[key]) then return nil,"Invalid Auraweave setting." end
            data[scope][key]=value
        end
    end
    return ValidateImport(data)
end
function C.Import(prepared)
    local data,err=ValidateImport(prepared)
    if not data then return false,err end
    if not Writable() then return false,"This saved configuration is read-only." end
    local before=Capture()
    if not Restore(data) then return false,"Settings are not loaded." end
    Push(before)
    return true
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
