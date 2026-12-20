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
local group=R.TwichConfig.Group("auraweave")
Check(group and group.complete and R.TwichConfig.Usable(group),"sharing registry complete")
local entry=R.TwichConfig.Build({all=true}).groups.auraweave
Check(entry.modules.auraweave==false,"shared enable remains opt-in choice")
Check(entry.auraweave.onlyMine==false,"common filters shared")
Check(entry.auraweave.x==nil and entry.auraweave.anchor==nil,"sharing retains recipient positioning")
Check(entry.helpful==nil,"common sharing does not materialize sparse group overrides")
Check(C.Export():find("helpful.height=22",1,true),"module export carries sparse group override")
Check(R.Profiles.Duplicate("Auraweave copy"),"duplicate existing profile path")
Check(not C.CanUndo(),"duplicate clears prior profile history")
Check(C.Get("height","helpful")==22,"duplicate includes group appearance")
Check(C.Set("height",24,"helpful"),"edit duplicate")
Check(R.Profiles.Switch(original),"switch existing profile path")
Check(C.Get("height","helpful")==22,"original appearance isolated")
Check(not C.CanUndo(),"switch clears unrelated history")
Check(R.Profiles.Switch("Auraweave copy"),"return to copy")
Check(C.Get("height","helpful")==24,"copy retains independent values")
Check(C.Get("x")==87 and C.Get("onlyMine")==false,"profile retains placement/filter values")
env.combat=true
Check(not R.Profiles.Switch(original),"existing profile combat guard preserved")
Check(not env.LOADED.TwichUI_Settings,"profiles/config never require settings addon")
env.combat=false
local incoming=R.TwichConfig.Build({all=true})
incoming.groups.auraweave.auraweave.height=31
env.TwichUIDB.ui.auraweave={version=2,height=28,helpful=false}
Check(not C.CanEdit() and not R.TwichConfig.Usable(group),"newer module schema is held across global sharing")
Check(R.TwichConfig.Build({all=true}).groups.auraweave==nil,"unsupported module schema is not exported as old configuration")
local clean=R.TwichConfig.CleanEntry(incoming)
Check(clean.status=="ok" and clean.groups.auraweave==nil and clean.unknown>0,"incoming global setup skips an unsupported module schema")
R.TwichConfig.Apply(incoming)
Check(env.TwichUIDB.ui.auraweave.version==2 and env.TwichUIDB.ui.auraweave.height==28
    and env.TwichUIDB.ui.auraweave.helpful==false,"global import cannot overwrite newer module data")
local undoCopy={profile=R.Profiles.Current(),fields={{g="auraweave",s="auraweave",k="height",had=true,v=19}},weights={},custom={}}
R.Setups.db.twichUndo=undoCopy
local restored,why=R.TwichConfig.Undo()
Check(not restored and why=="held" and R.Setups.db.twichUndo==undoCopy,"global undo preserves its restore point while a module schema is held")
Check(env.TwichUIDB.ui.auraweave.height==28,"global undo never overwrites future module data")
env.TwichUIDB.ui.auraweave.version=1
Check(R.TwichConfig.Undo() and env.TwichUIDB.ui.auraweave.height==19,"compatible module undo still restores through the existing path")
Check(#faults==0,"profile and sharing operations report no addon errors")
print("PASSED: Auraweave profile integration: "..checks.." checks")
