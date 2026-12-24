-- Data-only migration/validation evidence. No Settings, native widget or owner data.
local checks = 0
local function Check(ok, why) checks = checks + 1; assert(ok, why) end
local function Equal(a, b, why) Check(a == b, why) end
local function Fixture(saved)
    local env = setmetatable({TwichUIDB={ui={auraweave=saved, unrelated={keep=true}}}}, {__index=_G})
    env._G = env
    env.TwichUI = {Fault=function(_, err) error(err) end, Profiles={}}
    function env.TwichUI.Profiles.OnApply(_, _, fn) env.profile = fn end
    local chunk = assert(loadfile(ROOT.."auraweave/Config.lua")); setfenv(chunk, env); chunk()
    return env.TwichUI.AuraweaveConfig, env
end
-- Independently pinned v1 wire inventory: adding v2 keys here would hide a
-- migration that accidentally demands newly introduced fields from old exports.
local legacy = {
    preset="bronze", height=23, spacing=0, opacity=20, track="warm_leather",
    backgroundOpacity=0, brightness=80, border=false, icon=false, iconSide="right",
    name=false, duration=true, stacks=false, fontSize=17, motion="enhanced", reducedMotion=true,
    palette="frost", helpful=false, harmful=false, onlyMine=false, timedOnly=false,
    maxDuration=86400, helpfulLimit=12, harmfulLimit=1, sort="name", descending=true,
    anchor="manual", matchWidth=false, width=301, x=-77, y=0, grow="down", scale=150,
}
local function Wire(version, all, helpful, harmful)
    local out={"TUI-AURAWEAVE:"..version}
    for _, scope in ipairs({"all", "helpful", "harmful"}) do
        local values = scope=="all" and all or scope=="helpful" and helpful or harmful
        local keys={}; for key in pairs(values or {}) do keys[#keys+1]=key end; table.sort(keys)
        for _, key in ipairs(keys) do out[#out+1]=scope.."."..key.."="..tostring(values[key]) end
    end
    return table.concat(out, "\n")
end
local C, env = Fixture()
Equal(C.VERSION, 2, "agreed schema v2")
Equal(C.Get("durationFormat"), "native", "native formatter default")
Equal(C.Get("warningSeconds"), 3, "low-time warning default")
Check(C.Get("lowTimeColorEnabled") and C.Get("lowTimeColor")=="FFE8C88F", "native low-time color defaults")
Equal(env.TwichUIDB.ui.auraweave, nil, "default reads do not create a store")

local wire=Wire(1, legacy, {icon=true, backgroundOpacity=0}, {border=true})
local prepared, why=C.PreviewImport(wire)
Check(prepared, why)
Equal(prepared.version, C.VERSION, "legacy prepared import is upgraded")
for key, value in pairs(legacy) do Equal(prepared.all[key], value, "legacy wire preserves "..key) end
Equal(prepared.all.groupSpacing, 4, "legacy wire fills new defaults")
Equal(prepared.all.durationFormat, "native", "legacy wire fills native formatter")
Check(prepared.helpful.icon and prepared.helpful.backgroundOpacity==0 and prepared.harmful.border,
    "legacy wire preserves sparse overrides including zero")
Equal(prepared.helpful.fillColor, nil, "new defaults do not materialize scoped overrides")
Equal(env.TwichUIDB.ui.auraweave, nil, "import review never creates/migrates saved data")
Check(C.Import(prepared), "legacy prepared import applies")
Equal(C.Get("x"), -77, "legacy position preserved")
Check(not C.Get("onlyMine") and not C.Get("helpful") and not C.Get("harmful"), "legacy false filters preserved")
Check(C.Undo(), "whole migrated import is one undo action")
Equal(C.Get("x"), 0, "undo restores old defaults")
Check(not C.CanUndo() and C.Redo(), "single action redo")
local canonical=C.Export()
Check(canonical:match("^TUI%-AURAWEAVE:2\n"), "exports use current wire schema")
Check(C.Import(assert(C.PreviewImport(canonical))), "v2 export round-trips")
Equal(C.Export(), canonical, "round-trip is deterministic")

local old={version=1, appearance={helpful={icon=false,spacing=0}, harmful={border=true}}, futureKey={keep=true}}
for key, value in pairs(legacy) do old[key]=value end
local unknown=old.futureKey
local M, e=Fixture(old)
M.Snapshot(); M.Snapshot("helpful"); M.Export()
Equal(old.version, 1, "v1 reading/export is virtual, no migration write")
Equal(old.groupSpacing, nil, "v1 new defaults not persisted by reading")
Check(not M.Get("helpful") and not M.Get("icon", "helpful") and M.Get("spacing", "helpful")==0,
    "legacy saved false/zero values survive virtual reads")
Check(M.Set("fillOpacity", 45, "harmful"), "first actual edit upgrades old saved data")
Equal(old.version, M.VERSION, "migration stamps current schema on mutation")
Equal(old.appearance.helpful.icon, false, "migration retains scoped false override")
Equal(old.futureKey, unknown, "migration retains unrelated/unknown stored keys")
Check(e.TwichUIDB.ui.unrelated.keep and not M.Get("helpful") and M.Get("x")==-77,
    "migration retains other data, disabled filters and placement")
local once=M.Export(); M.Get("fillOpacity"); M.Snapshot(); M.Set("fillOpacity",45,"harmful")
Equal(M.Export(), once, "repeated migration/read/no-op is idempotent")
Check(M.Undo(), "upgrade edit is undoable")
Equal(M.Get("fillOpacity", "harmful"), 100, "undo restores inherited new default")
Equal(old.futureKey, unknown, "undo does not traverse/delete unknown data")

-- Exercise every new scalar kind at its boundary and across group inheritance.
local ranges={groupSpacing={0,24}, fillOpacity={0,100}, iconSize={0,48}, iconGap={0,16},
    iconInset={0,20}, borderThickness={1,3}, iconBorderThickness={1,3}, motionIntensity={0,100}, warningSeconds={0,10},
    height={14,48}, fontSize={6,32}, opacity={0,100}}
for key, limits in pairs(ranges) do
    Check(C.Set(key, limits[1], "helpful") and C.Set(key, limits[2], "harmful"), "accepted bounds "..key)
    Equal(C.Get(key,"helpful"), limits[1], "scoped lower bound "..key)
    Equal(C.Get(key,"harmful"), limits[2], "scoped upper bound "..key)
    for _, bad in ipairs({limits[1]-1, limits[2]+1, 0/0, math.huge, 1.5}) do
        Check(not C.Set(key,bad,"helpful"), "reject bad numeric "..key)
    end
end
local colors={"backgroundColor","fillColor","helpfulColor","harmfulColor","borderColor",
    "iconBorderColor","fontColor","fontShadowColor","lowTimeColor"}
for _, region in ipairs({"name","duration","stacks"}) do
    colors[#colors+1]=region.."FontColor"; colors[#colors+1]=region.."FontShadowColor"
    Check(C.Set(region.."Style",true,"helpful"), "independent region style "..region)
    Check(C.Set(region.."FontFamily","Known Font","helpful"), "independent media name "..region)
    Check(C.Set(region.."FontSize",32,"helpful"), "independent size "..region)
    Check(C.Set(region.."FontOutline","thick","helpful") and C.Set(region.."FontAlign","center","helpful"),
        "independent outline/alignment "..region)
    Check(C.Set(region.."FontShadow",false,"helpful"), "independent shadow false "..region)
end
for _, key in ipairs(colors) do
    Check(C.Set(key,"aB00ff80","helpful"), "ARGB case-insensitive input "..key)
    for _, bad in ipairs({"#FFFFFFFF","FFFFFF","FFFFFFFFFF","GG000000","1234567\0","FFFFFFFF\n"}) do
        Check(not C.Set(key,bad,"helpful"), "exact ARGB validation "..key)
    end
end
for _, key in ipairs({"fontFamily","fillTexture","nameFontFamily","durationFontFamily","stacksFontFamily"}) do
    Check(C.Set(key,string.rep("x",80),"harmful"), "bounded missing media name is retained "..key)
    for _, bad in ipairs({string.rep("x",81),"x=y","x|y","x\ny","x\0y"}) do
        Check(not C.Set(key,bad,"harmful"), "unsafe media name refused "..key)
    end
end
for key, values in pairs({durationFormat={"native","twoUnits","seconds","decimal"},
    fillDirection={"normal","reverse"}, borderMaterial={"bronze","solid"},
    fontOutline={"none","outline","thick"}, fontAlign={"left","center","right"},
    fxTheme={"group","shadow","holy","fire","nature","frost","arcane","physical"}}) do
    for _, value in ipairs(values) do Check(C.Set(key,value,"helpful"), "supported enum "..key.."="..value) end
    Check(not C.Set(key,"unsupported","helpful"), "unknown enum refused "..key)
end
for _, key in ipairs({"iconBorder","fontShadow","edgeGlow","wisps","motes","assignmentFlash","lowTimeColorEnabled"}) do
    Check(C.Set(key,false,"harmful") and C.Set(key,true,"helpful"), "scoped boolean "..key)
    Check(not C.Set(key,1,"helpful"), "boolean is strict "..key)
end
Check(C.Set("palette","custom","helpful"), "custom palette available")
local v2=assert(C.PreviewImport(C.Export()))
for _, key in ipairs(colors) do Equal(v2.helpful[key],C.Get(key,"helpful"), "ARGB round-trip "..key) end
Check(not C.PreviewImport(wire.."\nall.groupSpacing=4"), "v1 cannot smuggle v2-only fields")
Check(not C.PreviewImport(wire:gsub("all.height=23\n", "")), "v1 must be complete")
Check(not C.PreviewImport(wire.."\nall.icon=false"), "duplicate false field rejected")
Check(not C.PreviewImport(wire.."\nhelpful.x=3"), "global placement cannot enter scope")
local current=C.Export()
Check(not C.PreviewImport(current.."\nall.nameFontColor=loadstring('bad')"), "executable-shaped color rejected")
v2.helpful.lowTimeColor="BAD"
Check(not C.Import(v2), "prepared v2 values revalidated before applying")
Equal(C.Export(), current, "bad prepared import leaves all state unchanged")

local F, f=Fixture()
F.Set("height",25); F.Undo()
f.TwichUIDB.ui.auraweave={version=F.VERSION+1, height=31, helpful=false, foreign={keep=true}}
local held=f.TwichUIDB.ui.auraweave
local exported,exportWhy=F.Export()
Check(exported==nil and type(exportWhy)=="string","future export cannot serialize fallback defaults as held data")
Check(F.CanRedo(),"future export refusal preserves existing history")
for _, fn in ipairs({function() return F.Set("height",18) end, function() return F.Reset("all") end,
    function() return F.Undo() end, function() return F.Redo() end,
    function() return F.ApplyPreset("minimal") end, function() return F.Import(assert(F.PreviewImport(current))) end}) do
    Check(not fn(), "every future-schema mutation path is held")
    Check(f.TwichUIDB.ui.auraweave==held and held.height==31 and held.helpful==false and held.foreign.keep,
        "future data preserved exactly")
end
f.TwichUIDB.ui.auraweave.version=F.VERSION
Check(F.CanRedo() and F.Redo() and F.Get("height")==25,"history remains available after future hold is lifted")
f.TwichUI.Persist={IsHeld=function() return true end}
local persistExport,persistWhy=F.Export()
Check(persistExport==nil and type(persistWhy)=="string","global persistence hold refuses export")
Check(F.CanUndo(),"held export does not consume undo history")
Check(not F.PreviewImport(current:gsub("TUI%-AURAWEAVE:2", "TUI-AURAWEAVE:"..(F.VERSION+1))), "future wire refused")

-- Bounded exact spell IDs are user configuration only. Conditional native
-- exclusion support never requires discovering/reading a spell from an aura.
local lists=Fixture()
Equal(lists.Get("helpfulHiddenSpells"),"none","optional exact-ID exclusion defaults off")
for _,key in ipairs({"helpfulHiddenSpells","harmfulHiddenSpells"}) do
    Check(lists.Set(key,"17,139"),"valid exact IDs "..key)
    local map=lists.SpellMap(lists.Get(key))
    Check(map[17] and map[139] and not map[18],"exact sparse ID map "..key)
    Check(not lists.Set(key,"17","helpful"),"spell lists remain global module data "..key)
    for _,bad in ipairs({"17,17","0","-1","10000000","1.5","1,,2",",1","1,","spell",string.rep("1",101)}) do
        Check(not lists.Set(key,bad),"reject malformed/duplicate/range exact IDs "..key..":"..bad)
    end
    for _,lineBreak in ipairs({"17\n","17\r","17,\n139"}) do
        local accepted=lists.Set(key,lineBreak)
        Check(not accepted or lists.PreviewImport(lists.Export()),"accepted exact-ID text must remain module-wire round-trippable "..key)
    end
    Check(lists.Set(key,"1,2,3,4,5,6,7,8,9,10,11,12"),"twelve unique IDs supported "..key)
    Check(not lists.Set(key,"1,2,3,4,5,6,7,8,9,10,11,12,13"),"thirteen IDs rejected "..key)
    Check(lists.Set(key,"") and lists.Get(key)=="none","empty editing normalizes to none "..key)
end
local emptySaved=Fixture({version=C.VERSION,helpfulHiddenSpells="",harmfulHiddenSpells=""})
Check(emptySaved.Get("helpfulHiddenSpells")=="none" and emptySaved.PreviewImport(emptySaved.Export()),
    "invalid saved empty spell list falls back virtually to round-trippable none")
lists.Set("helpfulHiddenSpells","17,139"); lists.Set("harmfulHiddenSpells","589")
local exportedLists=lists.Export()
local importedLists=assert(lists.PreviewImport(exportedLists))
Equal(importedLists.all.helpfulHiddenSpells,"17,139","module wire includes helpful exclusions")
Equal(importedLists.all.harmfulHiddenSpells,"589","module wire includes harmful exclusions")
Check(lists.Reset("auras") and lists.Get("helpfulHiddenSpells")=="none" and lists.Get("harmfulHiddenSpells")=="none",
    "Auras reset clears both optional exclusion lists")
Check(lists.Undo() and lists.Export()==exportedLists,"one undo restores exclusion list reset")
Check(lists.ApplyPreset("minimal") and lists.Get("harmfulHiddenSpells")=="589","appearance preset preserves exclusion rules")

-- Every preset changes appearance only, and is a single reversible transaction.
for _, preset in ipairs({"living","static","minimal","bronze"}) do
    local T=Fixture()
    for _, key in ipairs({"x","y","width","scale"}) do T.Set(key,legacy[key]) end
    T.Set("onlyMine",false); T.Set("helpful",false); T.Set("timedOnly",false)
    T.Set("motionIntensity",99,"helpful")
    local before=T.Export()
    Check(T.ApplyPreset(preset,"helpful"), "preset applies "..preset)
    Check(T.Get("x")==legacy.x and T.Get("y")==legacy.y and T.Get("width")==legacy.width and T.Get("scale")==legacy.scale,
        "preset keeps placement "..preset)
    Check(not T.Get("onlyMine") and not T.Get("helpful") and not T.Get("timedOnly"), "preset keeps filters "..preset)
    Equal(T.Get("motionIntensity","harmful"),35,"preset leaves other group "..preset)
    if T.Export()~=before then Check(T.Undo() and T.Export()==before,"one undo restores preset "..preset) end
end
local history,h=Fixture()
for i=1,history.HISTORY_LIMIT+8 do history.Set("x",i) end
local undos=0
while history.Undo() do undos=undos+1; Check(undos<=history.HISTORY_LIMIT,"undo remains bounded") end
Equal(undos,history.HISTORY_LIMIT,"history drops only oldest transactions")
Equal(history.Get("x"),8,"bounded undo retains oldest available state")
Check(history.Redo(),"redo remains available after bounded history")
history.Set("x",99)
Check(not history.CanRedo(),"new edit invalidates redo")
history.BeginEdit(); history.BeginEdit(); history.Set("x",101); history.Set("y",202)
Check(not history.Undo(),"nested transaction cannot be undone mid-edit")
history.EndEdit(); Check(not history.Undo(),"outer edit remains open")
history.EndEdit(); Check(history.Undo() and history.Get("x")==99 and history.Get("y")==6,"nested drag commits one whole transaction")
history.BeginEdit(); history.Set("x",234); h.profile()
Check(not history.CanUndo() and not history.CanRedo(),"profile apply clears open transaction/history")
Check(history.Set("x",235) and history.Undo() and history.Get("x")==234,"profile invalidation releases stale edit depth")
print("PASSED Auraweave v1/v2 migration and refinement validation: "..checks.." checks (unit-tested)")
