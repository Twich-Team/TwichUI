-- Trusted historical source only. Supply a temporary directory with versioned extracted test harnesses and production source.
local work=assert(arg[1])
local SV={"TwichUIDB","TwichUIBackupDB","TwichUIShareDB","TwichUIRestoreDB","TwichUIChronicleDB","TwichUILedgerDB","TwichUIAdventureDB"}
local function copy(t)
    if type(t)~="table" then return t end
    local r={};for k,v in pairs(t) do r[copy(k)]=copy(v) end;return r
end
local function stable(v)
    local kind=type(v)
    if kind=="table" then
        local keys={};for k in pairs(v) do keys[#keys+1]=k end
        table.sort(keys,function(a,b) if type(a)==type(b) then return a<b end return type(a)<type(b) end)
        local chunks={"{"};for _,k in ipairs(keys) do chunks[#chunks+1]="["..stable(k).."]="..stable(v[k]).."," end
        chunks[#chunks+1]="}";return table.concat(chunks)
    elseif kind=="string" then return ("%q"):format(v)
    elseif kind=="number" or kind=="boolean" or kind=="nil" then return tostring(v)
    else error("not plain data: "..kind) end
end
local function loadRelease(tag)
    ROOT=work.."/"..tag.."/!!!TwichUI/"
    dofile(work.."/"..tag.."/tests/harness.lua")
end
local function boot(name,realm,sv,guid)
    local c=MakeClient(name,{"!!!TwichUI"})
    c.GetRealmName=function() return realm end
    c.GetNormalizedRealmName=function() return realm end
    c.UnitGUID=function() return guid end
    c.time=function(t) if t then return os.time(t) end return 1700000000 end
    c.print=function() end
    c.geterrorhandler=function() return function(e) error(e,0) end end
    for k,v in pairs(sv or {}) do c[k]=copy(v) end
    c.LOADED["!!!TwichUI"]=true
    c.FireEvent("ADDON_LOADED","!!!TwichUI");c.FireEvent("PLAYER_LOGIN");c.FireEvent("PLAYER_ENTERING_WORLD",true,false)
    return c
end
local function save(c)
    c.FireEvent("PLAYER_LOGOUT")
    local r={};for _,k in ipairs(SV) do r[k]=copy(c[k]) end;return r
end
local function emit(name,tag,steps,sv)
    local commits={ ["v2.2.7"]="3ec9793db8c603c50ab9aa73d2d6ba208837c1fa", ["v2.3.0"]="be8ec1339acebdfd528fba6f617a7460087ac4bc" }
    local f=assert(io.open(work.."/"..name..".lua","w"));f:write("-- GENERATED synthetic SavedVariables from "..tag.." ("..commits[tag]..") in that release's test harness. No real player data.\n-- "..steps.."\nreturn "..stable(sv).."\n");f:close()
end
loadRelease("v2.2.7")
local a=boot("Sample","Realm A",nil,"Player-1-1001")
assert(a.TwichUI.Profiles.Duplicate("Traveler A"))
a.TwichUIDB.modules.foodDrink=true
a.TwichUIDB.modules.arrival=false
a.TwichUIDB.ui=a.TwichUIDB.ui or {}
a.TwichUIDB.ui.foodDrink={size=43,showCount=false,borderSize=0}
a.TwichUIDB.ui.arrivalHold=""
a.TwichUIDB.ui.futureFeature={empty={},flag=false,number=0}
a.TwichUIDB.ui.reduceSettingsMotion=true
a.TwichUIDB.ui.barGlowsMemory={sample={known=false}}
a.TwichUIDB.gear={strictness="eager",weights={MAGE={[6]={INT=2.5}}}}
local s=save(a)
local b=boot("Sample","Realm B",s,"Player-2-2001")
assert(b.TwichUI.Profiles.Duplicate("Traveler B"))
b.TwichUIDB.ui.foodDrink={size=51,showCount=true,borderSize=2}
b.TwichUIDB.ui.arrivalHold="long"
b.TwichUIDB.gear.strictness="balanced"
s=save(b)
local c=boot("Companion","Realm A",s,"Player-1-1002")
assert(c.TwichUI.Profiles.Switch("Traveler A"));assert(c.TwichUIDB.ui.foodDrink.size==43)
s=save(c)
b=boot("Sample","Realm B",s,"Player-2-2001");assert(b.TwichUI.Profiles.Current()=="Traveler B")
local before=save(b)
emit("released_v2.2.7_profiles","v2.2.7","Sample on Realm A and Companion share Traveler A; Sample on Realm B independently uses Traveler B and was last active.",before)
loadRelease("v2.3.0")
local ambiguous=boot("Sample","",before,"Player-1-1001")
assert(ambiguous.TwichUI.Profiles.Current()=="Traveler B")
assert(ambiguous.TwichUI.Profiles.Character()=="Sample - Realm B")
assert(ambiguous.TwichUIDB.ui.foodDrink.size==51)
local afterAmbiguous=save(ambiguous)
emit("released_v2.3.0_ambiguous_realm","v2.3.0","Input released_v2.2.7_profiles. Sample on Realm A boots with realm unavailable; released code selects Realm B's live mapping.",afterAmbiguous)
local bare=boot("Fresh","",before,"Player-1-1003")
assert(bare.TwichUI.Profiles.Duplicate("Bare-name custom"))
bare.TwichUIDB.ui.foodDrink={size=67,showCount=false,borderSize=0}
bare.TwichUIDB.ui.arrivalHold="short"
assert(bare.TwichUIDB.profileKeys.Fresh=="Bare-name custom")
local bareSnapshot=save(bare)
emit("released_v2.3.0_bare_realm","v2.3.0","Input released_v2.2.7_profiles. New Fresh boots without realm, duplicates a profile and saves custom settings under its bare identity.",bareSnapshot)
local complete=boot("Fresh","Realm A",bareSnapshot,"Player-1-1003")
assert(complete.TwichUI.Profiles.Current()=="Default")
assert(complete.TwichUIDB.profiles["Bare-name custom"].ui.foodDrink.size==67)
local after=save(complete)
emit("released_v2.3.0_reassigned","v2.3.0","Input released_v2.3.0_bare_realm. Fresh boots with complete realm; released code creates Default assignment, old customized profile remains stored under the bare mapping.",after)
print("Historical writer fixtures generated. Reproduced ambiguous realm selecting the other character's profile and bare-key configuration becoming inactive when realm returns.")
