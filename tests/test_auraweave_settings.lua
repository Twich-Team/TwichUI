-- Unit evidence: actual Kit, configuration, search and profile lifecycle; no game claims.
dofile(TESTS.."harness.lua")
dofile(TESTS.."settings_mock.lua")
local function Load(c,path) local f=assert(loadfile(path)); setfenv(f,c); f() end
local c,settings=SettingsClient({
    beforeInit=function(env)
        -- Isolated worktrees may not have the integration TOCs yet. Never load config twice.
        if not env.TwichUI.AuraweaveConfig then Load(env,ROOT.."auraweave/Config.lua") end
    end,
    beforeDescribe=function(env)
        if not env.TwichUI.AuraweavePreview then Load(env,REPO.."TwichUI_Settings/pages/AuraweavePreview.lua") end
        if not env.TwichUI.AuraweaveStudio then Load(env,REPO.."TwichUI_Settings/pages/AuraweaveStudio.lua") end
        local found=false
        for _,def in ipairs(env.TwichUI.SettingsKit.definitions) do if def.key=="auraweave" then found=true end end
        if not found then Load(env,REPO.."TwichUI_Settings/pages/Auraweave.lua") end
    end,
})
local R,K,C,S=c.TwichUI,settings.K,c.TwichUI.AuraweaveConfig,c.TwichUI.AuraweaveStudio
local count=0
local function Check(value,message) count=count+1; assert(value,message) end
Check(c.TwichUIDB.ui.auraweave==nil,"describing/searching Studio does not persist defaults")
local tabs=K.Tabs("auraweave")
Check(#tabs==4,"one module with four native shell tabs")
for i,name in ipairs({"Design","Auras","Position","Profiles"}) do Check(K.TabLabel(tabs[i])==name,"correct tab order") end
for _,page in ipairs(tabs) do Check(not page.failed,"page describes without errors") end
Check(K.pages.auraweave.def.hostedControls==true,"Studio uses existing shell opt-in hosted controls")
Check(K.rowsById.auraweave.sort==nil,"stable setting identifiers")
local height=assert(K.variables.TWICHUI_auraweaveHeight)
Check(height.slider.min==14 and height.slider.max==48,"actual config limits are reused")
Check(K.rowsById.auraweaveHeight.edit~=nil,"Kit slider drag hooks are wired")
for _,query in ipairs({"auraweave","fixed palette","only my auras","target anchor","module import"}) do
    local found=false
    for _,result in ipairs(R.SettingsSearch.Run(query)) do if result.entry.page:find("^auraweave") then found=true end end
    Check(found,"search finds "..query)
end
Check(S.SetScope("helpful"),"select explicit helpful scope")
height:SetValue(22); S.FinishEdit()
Check(C.Get("height","helpful")==22 and C.Get("height","harmful")==18,"appearance edits affect only selected scope")
S.SetScope("all"); height:SetValue(20); S.FinishEdit()
Check(C.Get("height","helpful")==22 and C.Get("height","harmful")==20,"shared style preserves group override")
Check(S.Select("fill") and K.rowsById.auraweavePalette:Shown() and not K.rowsById.auraweaveHeight:Shown(),"click selection changes contextual inspector")
K.pages.auraweave.def.onShow()
Check(K.rowsById.auraweaveHeight:Shown(),"navigation/search makes requested controls reachable")
Check(not S.Select("spell") and not S.SetScope("per-spell"),"unsupported contexts rejected")
local selectionBefore=C.Export()
for _,part in ipairs({"bars","background","fill","icon","name","duration","stacks","border","motion"}) do
    Check(S.Select(part) and S.Part()==part,"all nine inspector contexts are reachable: "..part)
    Check(C.Export()==selectionBefore,"selection does not persist synthetic state: "..part)
end
Check(S.Select("text") and S.Part()=="name","legacy text alias selects name")
Check(S.Select("time") and S.Part()=="duration","legacy time alias selects duration")
Check(S.Select("track") and S.Part()=="background","legacy track alias selects background")

local before=C.Get("height")
local hooks=K.rowsById.auraweaveHeight.edit
hooks.start(); height:SetValue(24); FlushTimers(); height:SetValue(26); FlushTimers()
Check(not C.Undo(),"long paused drag remains an open transaction")
hooks.finish(); Check(C.Undo() and C.Get("height")==before,"one completed drag undoes as one action")
Check(C.Redo() and C.Get("height")==26,"redo completed drag")
hooks.start(); height:SetValue(28); S.Stop()
Check(C.Undo() and C.Get("height")==26,"hiding Studio commits a drag and unblocks undo")
height:SetValue(29); S.Stop(); FlushTimers()
Check(C.Undo() and C.Get("height")==26,"close commits typed edit and cancels delayed work")
local beforeFilter=C.Get("onlyMine")
K.variables.TWICHUI_auraweaveOnlyMine:SetValue(not beforeFilter)
Check(C.Get("onlyMine")==not beforeFilter,"aura filters remain global")
C.Set("icon",false,"helpful")
local export=C.Export()
C.Set("icon",true,"helpful")
local current=C.Export()
local incoming,changes=S.ReviewImport(export)
Check(incoming and C.Export()==current,"dry review is mutation-free")
local falseFound=false
for _,change in ipairs(changes) do if change.scope=="helpful" and change.key=="icon" and change.value==false then falseFound=true end end
Check(falseFound,"scoped false values survive import diff")
Check(S.ApplyImport() and not C.Get("icon","helpful"),"explicit Apply imports reviewed snapshot")
Check(C.Undo() and C.Get("icon","helpful"),"import undoes as one action")
Check(not S.ReviewImport("TUI-AURAWEAVE:1\nall.height=loadstring('bad')"),"import rejects executable-shaped data")
Check(not S.ApplyImport(),"invalid review cannot leave old snapshot armed")
S.ReviewImport(export); S.ClearImport(); Check(not S.ApplyImport(),"editing/closing invalidates review")
S.ReviewImport(export)
local original=R.Profiles.Current()
Check(R.Profiles.Duplicate("Auraweave Studio test"),"reuse actual global profiles")
Check(not S.ApplyImport(),"profile change invalidates reviewed import")
Check(S.Scope()=="all" and S.Part()=="bars","profile lifecycle clears editor selection")
Check(not C.CanUndo(),"profile lifecycle clears module history")
Check(R.Profiles.Switch(original),"return to original fixture profile")
C.Set("height",23,"helpful"); S.SetScope("helpful"); S.Reset("design")
local popup=assert(settings.popup)
Check(popup.text:find("helpful",1,true),"reset confirmation names exact scope")
c.StaticPopupDialogs[popup.key].OnAccept()
Check(C.Get("height","helpful")==C.Get("height"),"group reset restores shared inheritance")
S.SetScope("all"); C.Set("x",42); local filter=C.Get("onlyMine")
Check(S.Preset("minimal") and C.Get("x")==42 and C.Get("onlyMine")==filter,"preset retains filters and placement")
local nativeStatus
for _,row in ipairs(K.pages.auraweave.rows) do if row:GetName()=="Native display" then nativeStatus=row end end
R.AuraweaveNative={Status=function() return {pending=true,reloadRequired=true,fallback="Static live",lastError="capability unavailable"} end}
Check(nativeStatus.value():find("combat",1,true) and nativeStatus.detail():lower():find("reload",1,true),"truthful pending/reload explanation")
S.Stop()
print("PASSED Auraweave settings: "..count.." checks")
