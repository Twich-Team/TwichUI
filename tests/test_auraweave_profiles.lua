-- Real profile/sharing integration without ever loading Settings or a native aura widget.
dofile(TESTS.."harness.lua")
local env=MakeClient("AuraweaveProfile",{})
local faults={}
env.geterrorhandler=function() return function(err) faults[#faults+1]=err end end
local chunk=assert(loadfile(ROOT.."auraweave/Config.lua")); setfenv(chunk,env); chunk()
env.combat=false; env.InCombatLockdown=function() return env.combat end
env.FireEvent("ADDON_LOADED","!!!TwichUI"); env.FireEvent("PLAYER_LOGIN")
local R,C=env.TwichUI,env.TwichUI.AuraweaveConfig
local checks=0
local function Check(v,msg) checks=checks+1; assert(v,msg) end
Check(not env.LOADED.TwichUI_Settings,"settings stays unloaded")
Check(not R:Enabled("auraweave"),"module defaults off")
local original=R.Profiles.Current()
Check(C.Set("height",22,"helpful"),"set scoped style before opening settings")
Check(C.Set("x",87),"set placement")
Check(C.Set("onlyMine",false),"set aura filter")
Check(C.Set("fontColor","80123456") and C.Set("nameStyle",true) and C.Set("nameFontFamily","Personal Font"),
    "set complete module-owned typography")
Check(C.Set("durationFontColor","FF79CDEB","helpful"),"set sparse independent duration color")
Check(C.Set("helpfulHiddenSpells","17,139") and C.Set("harmfulHiddenSpells","589"),"set optional module-only exclusions")
local group=R.TwichConfig.Group("auraweave")
Check(group and group.complete and R.TwichConfig.Usable(group),"sharing registry complete")
local entry=R.TwichConfig.Build({all=true}).groups.auraweave
Check(entry.modules.auraweave==false,"shared enable remains opt-in choice")
Check(entry.auraweave.onlyMine==false,"common filters shared")
Check(entry.auraweave.x==nil and entry.auraweave.anchor==nil,"sharing retains recipient positioning")
Check(entry.auraweave.helpfulHiddenSpells==nil and entry.auraweave.harmfulHiddenSpells==nil,
    "common sharing excludes exact spell-ID module-only lists")
Check(entry.helpful==nil,"common sharing does not materialize sparse group overrides")
Check(C.Export():find("helpful.height=22",1,true),"module export carries sparse group override")
Check(R.Profiles.Duplicate("Auraweave copy"),"duplicate existing profile path")
Check(not C.CanUndo(),"duplicate clears prior profile history")
Check(C.Get("height","helpful")==22,"duplicate includes group appearance")
Check(C.Get("fontColor")=="80123456" and C.Get("nameFontFamily")=="Personal Font" and C.Get("nameStyle")
    and C.Get("durationFontColor","helpful")=="FF79CDEB","normal profiles duplicate complete root and scoped typography")
Check(C.Get("helpfulHiddenSpells")=="17,139" and C.Get("harmfulHiddenSpells")=="589","profile duplicate preserves optional exclusions")
Check(C.Set("height",24,"helpful"),"edit duplicate")
Check(R.Profiles.Switch(original),"switch existing profile path")
Check(C.Get("height","helpful")==22,"original appearance isolated")
Check(C.Get("fontColor")=="80123456" and C.Get("nameFontFamily")=="Personal Font"
    and C.Get("durationFontColor","helpful")=="FF79CDEB","profile switch preserves full typography independently of common transport")
Check(not C.CanUndo(),"switch clears unrelated history")
Check(R.Profiles.Switch("Auraweave copy"),"return to copy")
Check(C.Get("height","helpful")==24,"copy retains independent values")
Check(C.Get("x")==87 and C.Get("onlyMine")==false,"profile retains placement/filter values")
env.combat=true
Check(not R.Profiles.Switch(original),"existing profile combat guard preserved")
Check(not env.LOADED.TwichUI_Settings,"profiles/config never require settings addon")
env.combat=false
-- Whole-setup sharing deliberately carries the original basic scalar
-- inventory. New Studio data remains local there, but complete in module wire.
local common=R.TwichConfig.Build({all=true}).groups.auraweave.auraweave
local module=assert(C.PreviewImport(C.Export()))
Check(module.all.fontColor=="80123456" and module.all.nameFontFamily=="Personal Font"
    and module.helpful.durationFontColor=="FF79CDEB","complete module export preserves advanced typography and sparse colors")
for key in pairs(C.DEFAULTS) do
    if C.LEGACY_DEFAULTS[key]==nil then
        Check(common[key]==nil and R.TwichConfig.LOCAL["ui.auraweave."..key]~=nil,
            "new Studio field classified module-only in common sharing: "..key)
    end
end
for _,key in ipairs({"height","border","onlyMine","helpfulLimit","fontSize","motion"}) do
    Check(common[key]==C.Get(key),"common transport retains basic field: "..key)
end
for _,key in ipairs({"fontFamily","fillTexture","nameFontFamily","durationFontFamily","stacksFontFamily"}) do
    for _,value in ipairs({string.rep("f",80),string.rep("f",81),"unregistered=font"}) do
        local raw=R.TwichConfig.Build({all=true})
        raw.groups.auraweave.auraweave[key]=value
        local accepted=R.TwichConfig.CleanEntry(raw)
        Check(accepted.status=="ok" and accepted.groups.auraweave and accepted.groups.auraweave.auraweave[key]==nil,
            "common transport ignores module-only media without rejecting basic settings: "..key)
    end
end
local rules=R.TwichConfig.Build({all=true})
rules.groups.auraweave.auraweave.helpfulHiddenSpells="17"
rules.groups.auraweave.auraweave.harmfulHiddenSpells="589"
local cleanRules=R.TwichConfig.CleanEntry(rules)
Check(cleanRules.groups.auraweave and cleanRules.groups.auraweave.auraweave.helpfulHiddenSpells==nil
    and cleanRules.groups.auraweave.auraweave.harmfulHiddenSpells==nil,"global imports cannot override module-only exact ID lists")
R.TwichConfig.Apply(rules)
Check(C.Get("helpfulHiddenSpells")=="17,139" and C.Get("harmfulHiddenSpells")=="589","common import preserves recipient exact ID configuration")
local incoming=R.TwichConfig.Build({all=true})
incoming.groups.auraweave.auraweave.height=31
env.TwichUIDB.ui.auraweave={version=C.VERSION+1,height=28,helpful=false}
Check(not C.CanEdit() and not R.TwichConfig.Usable(group),"newer module schema is held across global sharing")
Check(R.TwichConfig.Build({all=true}).groups.auraweave==nil,"unsupported module schema is not exported as old configuration")
local clean=R.TwichConfig.CleanEntry(incoming)
Check(clean.status=="ok" and clean.groups.auraweave==nil and clean.unknown>0,"incoming global setup skips an unsupported module schema")
R.TwichConfig.Apply(incoming)
Check(env.TwichUIDB.ui.auraweave.version==C.VERSION+1 and env.TwichUIDB.ui.auraweave.height==28
    and env.TwichUIDB.ui.auraweave.helpful==false,"global import cannot overwrite newer module data")
local undoCopy={profile=R.Profiles.Current(),fields={{g="auraweave",s="auraweave",k="height",had=true,v=19}},weights={},custom={}}
R.Setups.db.twichUndo=undoCopy
local restored,why=R.TwichConfig.Undo()
Check(not restored and why=="held" and R.Setups.db.twichUndo==undoCopy,"global undo preserves its restore point while a module schema is held")
Check(env.TwichUIDB.ui.auraweave.height==28,"global undo never overwrites future module data")
env.TwichUIDB.ui.auraweave.version=C.VERSION
Check(R.TwichConfig.Undo() and env.TwichUIDB.ui.auraweave.height==19,"compatible module undo still restores through the existing path")
Check(#faults==0,"profile and sharing operations report no addon errors")
-- The expanded schema must still fit TwichUI's actual combined transport.
-- A core-only profile fixture cannot expose exhaustion of the global value cap.
dofile(TESTS.."settings_mock.lua")
local full=SettingsClient({name="AuraweaveFullTransport"})
local FT,FC=full.TwichUI.TwichConfig,full.TwichUI.AuraweaveConfig
local combined=FT.Build({all=true})
local cleanCombined=FT.CleanEntry(combined)
Check(cleanCombined.status=="ok" and cleanCombined.groups.auraweave~=nil,
    "full settings export cleans its own expanded Auraweave transport: "..tostring(cleanCombined.why))
Check(cleanCombined.groups.auraweave.auraweave.fontColor==nil and FT.LOCAL["ui.auraweave.fontColor"]~=nil,
    "combined transport explicitly leaves advanced ARGB typography module-only")
Check(cleanCombined.groups.auraweave.auraweave.height==FC.Get("height"),"combined transport preserves basic appearance")
Check(FT.Plan(combined).ok,"combined transport can be reviewed")
FC.Set("x",88); FC.Set("helpfulHiddenSpells","17,139")
FC.Set("fontColor","80402010"); FC.Set("nameStyle",true); FC.Set("nameFontFamily","Recipient Font")
FC.Set("nameFontSize",14,"harmful")
combined.groups.auraweave.auraweave.fontColor="FFFF0000"
combined.groups.auraweave.auraweave.nameFontFamily="untrusted=font"
local incomingQuiet=not full.TwichUI:Enabled("quietLogin")
combined.groups.general.modules.quietLogin=incomingQuiet
local applied,applyWhy=FT.Apply(combined)
Check(applied,"combined transport still applies through actual sharing: "..tostring(applyWhy))
Check(FC.Get("x")==88 and FC.Get("helpfulHiddenSpells")=="17,139","combined import retains local position and exact ID exclusions")
Check(full.TwichUI:Enabled("quietLogin")==incomingQuiet,"another common group still applies when module-only Auraweave values arrive")
Check(FC.Get("fontColor")=="80402010" and FC.Get("nameFontFamily")=="Recipient Font" and FC.Get("nameStyle")
    and FC.Get("nameFontSize","harmful")==14,"common import cannot overwrite advanced root/scoped typography")
local complete=assert(FC.PreviewImport(FC.Export()))
Check(complete.all.fontColor=="80402010" and complete.all.nameFontFamily=="Recipient Font"
    and complete.harmful.nameFontSize==14,"complete module wire retains advanced fields after common import")
print("PASSED: Auraweave profile integration: "..checks.." checks")
