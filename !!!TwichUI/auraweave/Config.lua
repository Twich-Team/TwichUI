-- Auraweave owns configuration only. No aura, unit, frame or preview data is persisted.
local R = TwichUI
local C = { VERSION = 1, MAX_IMPORT = 16384, HISTORY_LIMIT = 32 }
R.AuraweaveConfig = C
C.DEFAULTS = {
    preset = "living", height = 18, spacing = 2, opacity = 100, track = "charcoal",
    backgroundOpacity = 35, brightness = 65, border = false, icon = true, iconSide = "left",
    name = true, duration = true, stacks = true, fontSize = 11, motion = "subtle", reducedMotion = false,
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
C.SCOPED, C.ENUM = {}, {}
for _, key in ipairs({"preset","height","spacing","opacity","track","backgroundOpacity","brightness","border","icon",
    "iconSide","name","duration","stacks","fontSize","motion","reducedMotion","palette"}) do C.SCOPED[key] = true end
for key, choices in pairs(C.CHOICES) do
    C.ENUM[key] = {}
    for _, choice in ipairs(choices) do C.ENUM[key][choice[1]] = true end
end
local keys = {}
for key in pairs(C.DEFAULTS) do keys[#keys+1] = key end
table.sort(keys)
local listeners, undo, redo, editDepth, editBefore = {}, {}, {}, 0, nil
local function Scope(scope) return scope == nil or scope == "all" or scope == "helpful" or scope == "harmful" end
local function Scoped(scope) return scope == "helpful" or scope == "harmful" end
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
local function Writable()
    local saved = Store(false)
    if saved and saved.version ~= nil and saved.version ~= C.VERSION then return false end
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
    return type(default) ~= "string" or C.ENUM[key][value] == true
end
function C.Get(key, scope)
    if not Scope(scope) then return nil end
    local saved, value = Store(false)
    if saved and (saved.version == nil or saved.version == C.VERSION) then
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
function C.Subscribe(fn) listeners[#listeners+1] = fn end
function C.Notify(key,scope)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn,key,scope or "all")
        if not ok then R.Fault("Auraweave configuration",err) end
    end
end
-- History captures only owned fields; unrelated/future keys are never traversed or erased.
local function Capture()
    local saved, out = Store(false), {all={},helpful={},harmful={}}
    if not saved then return out end
    for _, key in ipairs(keys) do
        if C.Valid(key,saved[key]) then out.all[key] = saved[key] end
        if C.SCOPED[key] then
            for _, scope in ipairs({"helpful","harmful"}) do
                local t = Group(saved,scope,false)
                if type(t) == "table" and C.Valid(key,t[key]) then out[scope][key] = t[key] end
            end
        end
    end
    return out
end
local function Same(a,b)
    for _, scope in ipairs({"all","helpful","harmful"}) do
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
    auras = {helpful=true,harmful=true,onlyMine=true,timedOnly=true,maxDuration=true,helpfulLimit=true,harmfulLimit=true,sort=true,descending=true},
    position = {anchor=true,matchWidth=true,width=true,x=true,y=true,grow=true,scale=true},
}
function C.Reset(section,scope)
    scope=scope or "all"
    if not Scope(scope) or not Writable() or (section ~= "all" and not sections[section]) then return false end
    local saved = Store(false)
    if not saved then return true end
    local before=Capture()
    local targets = section == "all" and scope == "all" and {"all","helpful","harmful"} or {scope}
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
    living={preset="living",track="charcoal",brightness=65,border=false,motion="subtle"},
    static={preset="static",track="charcoal",brightness=65,border=false,motion="static"},
    minimal={preset="minimal",track="graphite",brightness=55,border=false,motion="static"},
    bronze={preset="bronze",track="warm_leather",brightness=65,border=true,motion="subtle"},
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
    for _,scope in ipairs({"all","helpful","harmful"}) do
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
    local out={"TUI-AURAWEAVE:1"}
    local saved=Capture()
    for _,scope in ipairs({"all","helpful","harmful"}) do
        for _,key in ipairs(keys) do
            local value
            if scope=="all" then value=C.Get(key) else value=saved[scope][key] end
            if value~=nil then out[#out+1]=scope.."."..key.."="..tostring(value) end
        end
    end
    return table.concat(out,"\n")
end
local function ValidateImport(data)
    if type(data)~="table" or data.version~=C.VERSION then return nil,"Unsupported Auraweave version." end
    local out={version=C.VERSION,all={},helpful={},harmful={}}
    for key in pairs(data) do if key~="version" and key~="all" and key~="helpful" and key~="harmful" then return nil,"Unknown import section." end end
    for _,scope in ipairs({"all","helpful","harmful"}) do
        local t=data[scope]
        if type(t)~="table" then return nil,"Missing import section." end
        local count=0
        for key,value in pairs(t) do
            count=count+1
            if count>#keys or not C.Valid(key,value) or (scope~="all" and not C.SCOPED[key]) then return nil,"Invalid Auraweave setting." end
            out[scope][key]=value
        end
        if scope=="all" then for _,key in ipairs(keys) do if out.all[key]==nil then return nil,"Incomplete Auraweave profile." end end end
    end
    return out
end
function C.PreviewImport(text)
    if type(text)~="string" or #text>C.MAX_IMPORT or text:find("\r") or text:find("%z") then return nil,"Invalid or oversized import." end
    local first,body=text:match("^([^\n]+)\n(.*)$")
    if first~="TUI-AURAWEAVE:1" then return nil,"Unsupported Auraweave version." end
    local data={version=C.VERSION,all={},helpful={},harmful={}}
    local count=0
    for line in (body.."\n"):gmatch("([^\n]*)\n") do
        if line~="" then
            count=count+1
            if count>#keys*3 then return nil,"Too many settings." end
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
