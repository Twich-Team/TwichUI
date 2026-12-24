-- Integrated workspace using the native Reminders draft controller. Its library and header are the shared rule editor
-- (RuleEditor.lua); its rules are drawn by Rule Studio (RuleStudio.lua), with Foresight's side in ForesightStudio.lua.
local R=TwichUI
local S,K,C=R.SettingsCenter,R.SettingsKit,R.DesignComponents
local U,RM=S.Components,R.Reminders
local E=U.RuleEditor
local function Safe(value) return tostring(value or ""):gsub("[%c]"," "):gsub("|","||") end
local function Thumb(parent,x,y,size)
    local art=parent:CreateTexture(nil,"ARTWORK")
    art:SetPoint("CENTER",parent,"TOPLEFT",x+size/2,-y-size/2);art:SetSize(size,size)
    return art
end
local function Paint(art,view,size)
    if view and view.display then R.RemindersEditor.Thumb(art,view.display,size)
    else R.Icons.Apply(art,"reminders",size) end
end
local function Available() return RM.Writable() and R.Profiles.Available() end
S.Register("reminders",function(w)
    w.hasWorkspace=true
    local width,height=w.width,w.height or 754
    local shelfW,inspectW=234,314
    local edW=width-shelfW-inspectW-52
    local TOP=142                       -- below the page header and the tab row
    local bodyH=height-TOP-5
    local ammoH=height-83
    local selected,handle,fixtures,lastId,generation,notice,pending,priorMode
    local mode="conditions"
    local ammoOpen,priorAmmo=false,false
    local templateHandle,templateKey,ammoRoundTrip
    local refreshing,saving=false,false
    local env,views={},{}
    local shelf,header
    local function Current()
        if handle then return RM.RuleEditView(handle) end
        if not S.reviewPrivacy and selected then return RM.Get(selected) end
    end
    local function History() if handle then return RM.RuleEditState(handle) end;return false,false,false end
    local function Fixture() return S.reviewPrivacy and fixtures~=nil end
    local function Writable() return handle~=nil and (Fixture() or (not S.reviewPrivacy and Available() and not RM.RuleEditConflict(handle))) end
    local function Say(message) notice=message;if not refreshing then w:Refresh() end end
    local function Release() if handle then RM.CancelRuleEdit(handle) end;handle=nil end
    local function Start(id,template)
        Release()
        handle,notice=RM.BeginForesightEdit(id,template,Fixture())
        selected=id;lastId=id or lastId;mode="conditions"
        return handle~=nil
    end
    local function Change(method,...)
        if not Writable() then return false,"This reminder cannot be edited." end
        local ok,why,extra=RM.ChangeRuleEdit(handle,method,...)
        notice=not ok and why or nil;w:Refresh();return ok,why,extra
    end
    env.view=Current;env.identity=function() return handle end;env.change=Change;env.history=History;env.status=Say;env.canEdit=Writable
    env.step=function(redo) if not Writable() then return false end;local ok=RM.StepRuleEdit(handle,redo);if ok then notice=nil;w:Refresh() end;return ok end
    env.canMove=function(...) if Writable() then return RM.CanMoveNode(handle,...) end;return false end
    env.reviewPrivacy=function() return S.reviewPrivacy==true end
    env.reveal=S.Reveal
    local function ClearTemplate()
        if templateHandle then RM.CancelRuleEdit(templateHandle) end
        templateHandle,templateKey=nil,nil
    end
    local function PreviewTemplate(key)
        if key==templateKey then return end
        ClearTemplate()
        if key then templateHandle=RM.BeginForesightEdit(nil,key,true);templateKey=key end
    end
    env.templatePreview=function() return mode=="new" and not ammoOpen end
    env.previewView=function()
        if env.templatePreview() then return templateHandle and RM.RuleEditView(templateHandle) end
        return Current()
    end
    U.Icon(w,"foresight",4,8,62)
    U.Text(w,"Foresight","title",80,12,330)
    U.Text(w,"Build alerts that appear when you need them. Combine conditions and choose what happens when they are met.","body",80,46,width-260)
    local shareButton,master
    local function Line(parent,x,y,ww,hh) return U.Place(C.Divider(w.ctx,parent),parent,x,y,ww,hh) end
    Line(w,0,80,width,1)
    local tabRow=U.Place(C.Frame(w.ctx,"Frame",w),w,0,90,width,36)
    local editor=U.Place(C.Frame(w.ctx,"Frame",w),w,shelfW+28,TOP,edW,bodyH)
    local inspector=U.Place(C.Frame(w.ctx,"Frame",w),w,width-inspectW,TOP,inspectW,bodyH)
    Line(w,0,134,width,1)
    local shelfRule=Line(w,shelfW+12,135,1,bodyH+10)
    local inspectorRule=Line(w,width-inspectW-13,135,1,bodyH+10)
    local tabs={}
    local HEAD=74
    local pageBody=U.Place(C.Frame(w.ctx,"Frame",editor),editor,0,HEAD,edW,bodyH-HEAD)
    local function Tab(name) mode=name;pending=nil;w:Refresh() end
    tabs.conditions=U.Button(tabRow,"Rules",0,0,148,function() Tab("conditions") end,"nav",36)
    tabs.appearance=U.Button(tabRow,"Appearance",154,0,148,function() Tab("appearance") end,"nav",36)
    Line(editor,0,64,edW,1)
    env.hostHistory=true
    local ui={left="library"}   -- Rule Studio's pieces; one table keeps the refresh within Lua's upvalue limit
    -- Appearance: the reminder on the shared Canvas in the middle, what only Foresight has in the right column
    local appearance=U.ForesightAppearance.Build(inspector,inspectW,bodyH,env,U.ForesightAppearance.TOOLBAR)
    ui.canvas=U.Place(U.ForesightAppearance.Canvas(pageBody,edW,bodyH-HEAD,env,function(key) appearance:Focus(key) end),
        pageBody,0,0,edW,bodyH-HEAD)
    env.openArtwork=function() appearance:OpenArtwork(w) end
    local preview=U.ForesightAppearance.Inspector(inspector,inspectW,bodyH,env)
    local previewEmpty=U.Text(inspector,"Select a reminder to preview its appearance and conditions.","body",8,12,inspectW-16)
    ui.studio=U.RuleStudio.New(U.ForesightStudio.Adapter(env,w),function() w:Refresh() end)
    ui.composition=U.Place(U.RuleStudio.Composition(ui.studio,pageBody,edW,bodyH-HEAD),pageBody,0,0,edW,bodyH-HEAD)
    ui.history=U.RuleStudio.History(ui.studio,tabRow)
    U.Place(ui.history,tabRow,width-314,1)
    ui.previewButton=U.Place(S.Canvas.ToolButton(w.ctx,tabRow,"preview",function() ui.studio.a.preview.screen() end,
        {text="Preview",label="Preview on screen",minWidth=116}),tabRow,width-228,1,118,34)
    ui.toolbar=U.RuleStudio.Toolbar(ui.studio,tabRow)
    U.Place(ui.toolbar,tabRow,width-326-ui.toolbar:GetWidth(),1)
    ui.side=U.Place(U.RuleStudio.Side(ui.studio,inspector,inspectW,bodyH),inspector,0,0,inspectW,bodyH)
    U.Place(appearance,inspector,0,0,inspectW,bodyH)
    U.Place(preview,inspector,0,0,inspectW,bodyH)
    local ammunition
    if K.pages.ammoCustom then
        local ammoWidth=width-shelfW-15
        ammunition=U.CollectionEditors.ammoWorkspace(w,ammoWidth,ammoH,w,{back=function() S.Open("reminders") end,share=function() S.Open("sharing") end})
        U.Place(ammunition,w,shelfW+15,88,ammoWidth,ammoH);ammunition:Hide()
    end
    function w:SetRoute(key)
        local nextAmmo=key=="ammoCustom"
        if nextAmmo~=ammoOpen then
            if nextAmmo then header:Commit();appearance:CommitFocused() end
            ammoOpen=nextAmmo
        end
    end
    views.conditions,views.appearance=ui.composition,ui.canvas
    env.showAppearance=function(key)
        mode="appearance";w:Refresh()
        if key and appearance.Focus then return appearance:Focus(key) end
    end
    local footer=w.footer or w
    local fy=w.footer and 3 or height-39
    local fw=w.footer and 1440 or width
    local profileLabel=U.Text(footer,"","supporting",8,fy+9,math.floor(fw*.37))
    local status=U.Text(footer,"","supporting",math.floor(fw*.37),fy+9,fw-math.floor(fw*.37)-242)
    status:SetJustifyH("RIGHT");status:SetMaxLines(1)
    local function Save()
        header:Commit();appearance:CommitFocused()
        if not handle or Fixture() or not Writable() then return false end
        local view=Current()
        if not view or not view.valid then Say("Complete the reminder before saving.");return false end
        saving=true
        local ok,id=RM.SaveRuleEdit(handle)
        saving=false
        if not ok then Say(id);return false end
        local keep=mode=="appearance" and "appearance" or "conditions"
        handle=nil;selected=id or selected
        if selected then Start(selected);mode=keep end
        notice="Reminder saved";w:Refresh();return true
    end
    local function Discard()
        header:Cancel()
        local id=selected or lastId
        local keep=mode=="appearance" and "appearance" or "conditions"
        Release()
        if not Fixture() and id and RM.Get(id) then Start(id);mode=keep
        else selected=nil;mode="conditions" end
        notice=nil;w:Refresh()
    end
    local save=U.Button(footer,"Save reminder",fw-132,fy,124,Save,"primary",34)
    local discard=U.Button(footer,"Discard",fw-223,fy,84,Discard,"secondary",34)
    local resolution=U.Panel(pageBody,math.floor((edW-500)/2),110,500,190)
    U.Text(resolution,"Save your changes?","title",16,16,468):SetJustifyH("CENTER")
    U.Text(resolution,"Your current reminder has unsaved changes. Choose what to do before leaving it.","body",24,62,452):SetJustifyH("CENTER")
    local resolutionSave=U.Button(resolution,"Save & continue",20,134,156,function()
        local nextAction=pending
        if Save() then pending=nil;if nextAction then nextAction() end end
    end,"primary",34)
    U.Button(resolution,"Discard changes",186,134,150,function()
        local nextAction=pending;pending=nil;Discard();if nextAction then nextAction() end
    end,"secondary",34)
    U.Button(resolution,"Keep editing",346,134,134,function() pending=nil;mode=priorMode or "conditions";ammoOpen=priorAmmo;w:Refresh() end,"secondary",34)
    views.confirm=resolution
    local function Request(action)
        header:Commit();appearance:CommitFocused()
        local dirty=History()
        if dirty and not Fixture() then
            pending=action;if mode~="confirm" then priorMode=mode;priorAmmo=ammoOpen end;ammoOpen=false;mode="confirm";w:Refresh();return false
        end
        return true
    end
    function w:RequestLeave(action) return Request(action) end
    local function Navigate(action) if Request(action) then action() end end
    local function Select(id)
        if ammoOpen then S.Open("reminders") end
        if id==selected and handle then return end
        Navigate(function() Start(id);w:Refresh() end)
    end
    function w:SelectReminder(id) if RM.Get(id) then Select(id);return true end;return false end
    local function Rules() return Fixture() and fixtures or RM.List() end
    local function CanMutate() return not S.reviewPrivacy and Available() end
    local function WithSaved(action)
        local id,gen=selected,R.Profiles.Generation()
        if not CanMutate() or not id or not RM.Get(id) then return end
        Navigate(function() if gen==R.Profiles.Generation() and RM.Get(id) then action(id) end end)
    end
    local function Duplicate()
        WithSaved(function(id)
            local ok,newId=RM.Duplicate(id)
            if ok then Start(newId);w:Refresh() else Say(newId) end
        end)
    end
    local function Remove()
        WithSaved(function(id)
            local view=RM.Get(id);if not view then return end
            local gen=R.Profiles.Generation()
            R.Interact.Confirm("TWICHUI_FORESIGHT_DELETE","Delete "..Safe(view.name).."? This removes the reminder from this profile.",function()
                if gen~=R.Profiles.Generation() or not CanMutate() then return end
                local ok,why=RM.Delete(id)
                if ok then Release();selected=nil;w:Refresh() else Say(why) end
            end,{accept="Delete"})
        end)
    end
    local function SetEnabled(id,value)
        if not CanMutate() then return end
        if id==selected and handle then Change(RM.SetEnabled,value)
        else local ok,why=RM.SetEnabled(id,value);if not ok then Say(why) else w:Refresh() end end
    end
    local function NewChooser()
        if ammoOpen then S.Open("reminders") end
        Navigate(function() mode="new";w:Refresh() end)
    end
    local chooser=U.Place(C.Frame(w.ctx,"Frame",editor),editor,0,0,edW,bodyH)
    views.new=chooser
    U.Text(chooser,"New reminder","title",0,0,edW-100)
    U.Text(chooser,"Choose a starting point. Every template can be customized.","body",0,37,edW)
    U.Button(chooser,"Cancel",edW-86,0,86,function() Tab("conditions") end,"secondary",34)
    local templateQuery=""
    local templateSearch=U.Place(C.Input(w.ctx,chooser,edW-14,"",function(text,_,user)
        if user then templateQuery=text:lower();w:Refresh() end
    end),chooser,0,70)
    local tHint=C.Text(w.ctx,templateSearch,"supporting","Search templates","supportText");tHint:SetPoint("LEFT",12,0)
    templateSearch:HookScript("OnTextChanged",function(self) tHint:SetShown(self:GetText()=="") end)
    local templateScroll,templateContent=C.Scroll(w.ctx,chooser)
    U.Place(templateScroll,chooser,0,115,edW-14,bodyH-158)
    local templateCards={}
    local cardW=math.floor((edW-24)/2)
    for i,template in ipairs(RM.TEMPLATES) do
        local key=template[1]
        local b=U.QuietCard(templateContent,0,0,cardW,88,function() Start(nil,key);w:Refresh() end)
        local pic=U.Place(U.RuleStudio.FramedIcon(w.ctx,b,44),b,10,22,44,44)
        pic:Paint(function(texture,size) Paint(texture,{display=RM.TemplateDisplay(key)},size) end)
        U.Text(b,template[2],"controlLabel",62,11,cardW-73):SetMaxLines(2)
        U.Text(b,template[4] or template[3],"supporting",62,48,cardW-73):SetMaxLines(2)
        C.Tooltip(w.ctx,b,{title=template[2],text=template[3],width=290})
        b:HookScript("OnEnter",function()
            if mode=="new" and not ammoOpen then
                PreviewTemplate(key)
                for _,entry in ipairs(templateCards) do entry.frame:SetSelected(entry.key==templateKey) end
                preview:Refresh()
            end
        end)
        templateCards[i]={frame=b,key=key,label=template[2],description=template[3]}
    end
    local noTemplates=U.Text(templateContent,"No matching templates.","body",8,12,edW-30)
    U.Text(chooser,"Templates are local drafts until you save.","supporting",1,bodyH-31,edW-8)
    local function UpdateTemplates()
        local n,first,hasPreview=0,nil,false
        for _,entry in ipairs(templateCards) do
            local match=(entry.label.." "..entry.description):lower():find(templateQuery,1,true)~=nil
            entry.frame:SetShown(match)
            if match then
                first=first or entry.key;hasPreview=hasPreview or entry.key==templateKey
                U.Place(entry.frame,templateContent,(n%2)*(cardW+10),math.floor(n/2)*96,cardW,88)
                n=n+1
            end
        end
        if not hasPreview then PreviewTemplate(first) end
        for _,entry in ipairs(templateCards) do entry.frame:SetSelected(entry.key==templateKey) end
        noTemplates:SetShown(n==0);templateContent:SetHeight(math.max(48,math.ceil(n/2)*96-8));templateScroll:RequestLayout()
    end
    local share=U.Place(C.Frame(w.ctx,"Frame",pageBody),pageBody,0,0,edW,bodyH-HEAD)
    views.share=share
    U.Text(share,"Share reminder","heading",0,5,edW)
    local shareIntro=U.Text(share,"","body",0,39,edW)
    local shareCard=U.Panel(share,0,83,edW,79)
    local shareIcon=Thumb(shareCard,12,16,44)
    local shareName=U.Text(shareCard,"","heading",68,10,edW-81)
    U.Text(shareCard,"Conditions, appearance, placement, feedback and class","supporting",68,43,edW-81)
    local recipientMode="player"
    U.Text(share,"Recipient","body",0,181,120)
    local recipient=U.Place(C.Dropdown(w.ctx,share,edW-140,function() return {{value="player",label="One player"},{value="group",label="My group",disabled=not IsInGroup()},{value="guild",label="My guild",disabled=not IsInGuild()}} end,recipientMode,function(value)
        recipientMode=value;w:Refresh()
    end),share,140,174)
    local player=U.Place(C.Input(w.ctx,share,edW-140,""),share,140,215)
    local playerLabel=U.Text(share,"Player name","body",0,222,134)
    local explanation=U.Panel(share,0,266,edW,94)
    U.Section(explanation,"Recipient review",12,11,edW-24)
    U.Text(explanation,"The recipient reviews the offer before importing it disabled. Your character assignments are excluded.","body",12,42,edW-24)
    local transfer=U.Text(share,"","body",0,374,edW)
    local recentTransfers={}
    local function OpenShare()
        if Fixture() then Tab("share");return end
        WithSaved(function() S.ShareDialog({reminder=selected,name=(RM.Get(selected) or {}).name}) end)
    end
    local send=U.Button(share,"Send reminder",0,427,150,function()
        if not CanMutate() or not selected or History() then return end
        local RS=R.ReminderShare
        local target=recipientMode=="group" and RS.GROUP or recipientMode=="guild" and RS.GUILD or player:GetText()
        local id,gen=selected,R.Profiles.Generation()
        local function Offer()
            if S.reviewPrivacy or gen~=R.Profiles.Generation() or selected~=id or History() then return end
            local before={};for _,o in ipairs(RS.out) do before[o.id]=true end
            local ok,result=RS.Send(id,target)
            recentTransfers={}
            if ok then for _,o in ipairs(RS.out) do if not before[o.id] then recentTransfers[#recentTransfers+1]=o end end end
            transfer:SetText(result or "");Say(result)
        end
        if recipientMode~="player" then R.Interact.Confirm("TWICHUI_FORESIGHT_SHARE","Offer this saved reminder to online members of your "..recipientMode.."?",Offer,{accept="Send"})
        else Offer() end
    end,"primary",34)
    U.Button(share,"Cancel",162,427,100,function() Tab("conditions") end,"secondary",34)
    shareButton=U.Place(S.Canvas.ToolButton(w.ctx,tabRow,"share",OpenShare,{text="Share",label="Share reminder",minWidth=100}),tabRow,width-102,1,100,34)
    master=U.Place(E.Switch(w,w.ctx,function(value)
        if CanMutate() then R:SetEnabled("reminders",value) end
    end,{on="Foresight is on",off="Foresight is off",text="Shows your enabled reminders while you play."}),w,width-54,28,E.SWITCH_W,E.SWITCH_H)
    local masterLabel=U.Text(w,"Foresight on","body",width-176,31,114);masterLabel:SetJustifyH("RIGHT")
    w.focus.reminders=master
    local function RuleMenu()
        return {
            {label="Edit name & appearance",action=function() env.showAppearance("name") end},
            {label="Duplicate reminder",disabled=not selected or not CanMutate(),action=Duplicate},
            {label="Share reminder",icon=R.DesignTheme.Utility("share","brass",32),disabled=not selected or not R:Enabled("setupSharing"),action=OpenShare},
            {label="Delete reminder",disabled=not selected or not CanMutate(),action=Remove},
        }
    end
    local function PaintRule(view) return function(texture,size) Paint(texture,view,size) end end
    local function Items()
        local out,current={},Current()
        for _,saved in ipairs(Rules()) do
            local mine=saved.id==selected
            local v=mine and current or saved
            local n=v.counts and v.counts.conditions or #(v.leaves or {})
            out[#out+1]={id=saved.id,name=v.name,enabled=v.enabled==true,selected=mine,locked=not CanMutate(),
                detail=v.valid==false and "Needs attention" or n==1 and "1 condition" or n.." conditions",
                tone=v.valid==false and "warning" or nil,paint=PaintRule(v),template=saved.fixtureTemplate}
        end
        if current and selected==nil then
            out[#out+1]={id="draft",name=current.name,enabled=current.enabled==true,selected=true,locked=true,fixed=true,
                detail="Unsaved draft",tone="accentText",paint=PaintRule(current)}
        end
        return out
    end
    shelf=U.Place(U.RuleStudio.Library(w,shelfW,bodyH,{title="Rules",items=Items,
        select=function(id,item)
            if not Fixture() then Select(id)
            elseif item.template then Start(nil,item.template);selected=id;w:Refresh() end
        end,
        menu=function(id)
            local choices=RuleMenu()
            local on=false
            for _,item in ipairs(Items()) do if item.id==id then on=item.enabled end end
            table.insert(choices,1,{label=on and "Turn off" or "Turn on",disabled=not CanMutate(),action=function() SetEnabled(id,not on) end})
            return choices
        end,
        prepareMenu=function(id,open)
            if Fixture() then return end
            if ammoOpen then S.Open("reminders") end
            if selected==id then open() else Navigate(function() Start(id);w:Refresh();open() end) end
        end,
        create={label="+  New rule",click=NewChooser},
        empty="No rules yet. Choose New rule to begin.",
        footer={label="Manage ammunition",click=function() S.Open("ammoCustom") end}}),w,0,TOP)
    ui.palette=U.Place(C.Frame(w.ctx,"Frame",w),w,0,TOP,shelfW,bodyH)
    local paletteTitle=U.Text(ui.palette,"Conditions","heading",0,8,shelfW-90);paletteTitle:SetTextColor(w.ctx:Color("accentText"))
    U.Button(ui.palette,"Done",shelfW-72,2,70,function() ui.left="library";w:Refresh() end,"secondary",30)
    ui.paletteList=U.Place(U.RuleStudio.Palette(ui.studio,ui.palette,shelfW,bodyH-44,ui.composition),ui.palette,0,44,shelfW,bodyH-44)
    ui.studio.openPalette=function() ui.left="palette" end
    header=U.Place(E.Header(editor,edW,{noun="reminder",large=true,maxLetters=RM.NAME_MAX,
        name=function() local v=Current();return v and v.name end,
        detail=function()
            local v=Current()
            if v.scope.who=="all" and not v.scope.class then return "" end
            if Fixture() and v.scope.who=="characters" then return "Only sample character" end
            return R.ReminderEval.ScopeSentence(v,RM.CharacterKey()) or ""
        end,
        paint=function(texture,size) Paint(texture,Current(),size) end,
        openArtwork=function() appearance:OpenArtwork(w) end,
        rename=function(text) return Change(RM.SetName,text) end,
        enabled=function() return Current().enabled==true end,
        toggle=function(value) Change(RM.SetEnabled,value) end,
        canEdit=Writable}),editor,0,0)
    local function TransferStatus()
        local stages={}
        for _,o in ipairs(recentTransfers) do
            local stage,label,fraction=R.Share.OutgoingStatus(o)
            stages[#stages+1]=stage=="sending" and ("%s %d%%"):format(label,fraction*100) or (o.reason or label)
        end
        if #stages>0 then transfer:SetText(table.concat(stages," · ")) end
    end
    local function SetSample(template,name,enabled,nested)
        local h=RM.BeginForesightEdit(nil,template,true)
        if not h then return end
        RM.ChangeRuleEdit(h,RM.SetName,name)
        if nested then
            RM.ChangeRuleEdit(h,RM.SetDisplay,"text","Mana Oil")
            RM.ChangeRuleEdit(h,RM.SetScope,"who","all")
            local ok,path=RM.ChangeRuleEdit(h,RM.AddGroup,{},"any")
            if ok then
                RM.ChangeRuleEdit(h,RM.AddCondition,"player",path,{type="player",state="dungeon"})
                RM.ChangeRuleEdit(h,RM.AddCondition,"player",path,{type="player",state="raid"})
            end
        end
        RM.ChangeRuleEdit(h,RM.SetEnabled,enabled)
        return h
    end
    local function SetupFixture()
        Release();fixtures={}
        local specs={{"enchant","Wizard Oil Missing",true,true},{"wellFed","Well Fed",true},{"shield","Shield reminder",false},{"ammo","Ammunition Low",true},{"realLoot","Undermine Real",true}}
        for i,spec in ipairs(specs) do
            local h=SetSample(unpack(spec))
            if h then
                local v=RM.RuleEditView(h)
                v.id="fixture-"..i;v.fixtureTemplate=spec[1]
                fixtures[#fixtures+1]=v;RM.CancelRuleEdit(h)
            end
        end
        handle=SetSample(unpack(specs[1]));selected="fixture-1";mode="conditions";notice="Sample data"
    end
    E.WatchData(w,function() w:Refresh() end)
    local function Refresh()
        if refreshing then return end
        refreshing=true
        local gen=R.Profiles.Generation()
        if S.reviewPrivacy and not fixtures then SetupFixture() end
        if generation~=gen then
            generation=gen
            if not Fixture() and not History() then Release();selected=nil;lastId=nil end
        end
        if not Fixture() and not handle and not selected and mode~="new" and mode~="confirm" then
            local list=RM.List()
            local id=lastId and RM.Get(lastId) and lastId or (list[1] and list[1].id)
            if id then Start(id) end
        end
        local v=Current()
        local dirty=History()
        local conflict=handle and not Fixture() and RM.RuleEditConflict(handle)
        shelf:Refresh()
        header:SetShown(mode~="new");header:Refresh()
        tabs.conditions:SetShown(mode~="new");tabs.appearance:SetShown(mode~="new")
        tabs.appearance:SetEnabled(v~=nil)
        tabs.conditions:SetSelected(mode~="appearance");tabs.appearance:SetSelected(mode=="appearance")
        local studying=not ammoOpen and mode=="conditions"
        if mode=="new" or mode=="appearance" or ammoOpen then ui.left="library" end
        shelf:SetShown(ui.left=="library");ui.palette:SetShown(ui.left=="palette")
        tabRow:SetShown(not ammoOpen)
        ui.history:SetShown(mode=="conditions" or mode=="appearance");ui.history:Refresh()
        ui.previewButton:SetShown(mode=="conditions" or mode=="appearance")
        ui.previewButton:SetEnabled(not S.reviewPrivacy and Current()~=nil)
        ui.toolbar:Hide()
        editor:SetShown(not ammoOpen);inspector:SetShown(not ammoOpen);inspectorRule:SetShown(not ammoOpen)
        if ammunition then ammunition:SetShown(ammoOpen) end
        for name,frame in pairs(views) do frame:SetShown(not ammoOpen and mode==name) end
        if mode~="new" then ClearTemplate() end
        if ammoOpen then
            if ammunition then ammunition:Refresh() end
        elseif mode=="conditions" then
            ui.studio:Sync()
            ui.side:Refresh();ui.composition:Refresh();ui.toolbar:Refresh()
            if ui.left=="palette" then ui.paletteList:Refresh() end
        elseif mode=="appearance" then appearance:Refresh();ui.canvas:Refresh()
        elseif mode=="new" then UpdateTemplates()
        elseif mode=="share" then
            shareIntro:SetText("Only the selected saved reminder will be shared.")
            shareName:SetText(v and Safe(v.name) or "Choose a reminder")
            Paint(shareIcon,v,44);player:SetShown(recipientMode=="player");playerLabel:SetShown(recipientMode=="player")
            send:SetEnabled(CanMutate() and selected~=nil and not dirty and v and v.valid and R:Enabled("setupSharing"))
            TransferStatus()
        end
        local previewView=env.previewView()
        preview:SetShown(not ammoOpen and mode~="conditions" and mode~="appearance" and previewView~=nil)
        appearance:SetShown(not ammoOpen and mode=="appearance" and v~=nil)
        ui.side:SetShown(studying and previewView~=nil)
        previewEmpty:SetShown(not ammoOpen and previewView==nil)
        previewEmpty:SetText(mode=="new" and "Choose a template to see its preview." or "Select a reminder to preview its appearance and conditions.")
        if not ammoOpen and mode~="conditions" and mode~="appearance" and previewView then preview:Refresh() end
        master:SetValue(Fixture() or R:Enabled("reminders"));master:SetEnabled(CanMutate())
        shelf.create:SetEnabled(Fixture() or Available())
        shelf.footerButton:SetEnabled(K.pages.ammoCustom~=nil)
        shelf.footerButton:SetSelected(ammoOpen)
        shareButton:SetShown(not ammoOpen)
        shareButton:SetEnabled(v~=nil and (Fixture() or (selected~=nil and R:Enabled("setupSharing"))))
        profileLabel:SetText("Profile: "..(S.reviewPrivacy and "Active profile" or Safe(R.Profiles.Current() or "Unavailable")))
        status:SetText(Safe(ammoOpen and (dirty and "Unsaved reminder draft preserved" or "Ammunition changes apply immediately") or conflict or notice or (dirty and "Unsaved changes" or "No unsaved changes")))
        save:SetShown(not ammoOpen);discard:SetShown(not ammoOpen)
        save:SetEnabled(not Fixture() and Writable() and dirty and v and v.valid==true)
        resolutionSave:SetEnabled(not Fixture() and Writable() and dirty and v and v.valid==true)
        discard:SetEnabled(not Fixture() and dirty)
        refreshing=false
    end
    U.OnRefresh(w,Refresh)
    w:SetHeight(height)
    w:HookScript("OnHide",function()
        Release();ClearTemplate();fixtures=nil;selected=nil;pending=nil;notice=nil;mode="conditions";ammoOpen=false;ammoRoundTrip=nil;recentTransfers={}
        ui.left="library";ui.composition:ClearDrag()
    end)
    RM.Subscribe(function(id)
        if type(id)~="table" and not saving and w:IsVisible() and not S.reviewPrivacy then
            if (id==nil or id==selected) and handle and not History() and selected and RM.Get(selected) then
                local keep=mode;Start(selected);mode=keep
            end
            w:Refresh()
        end
    end)
    if R.ReminderShare then R.ReminderShare:OnChange(function()
        if w:IsVisible() and mode=="share" and not S.reviewPrivacy then TransferStatus() end
    end) end
    function w.selectRow(id)
        if id=="reminders" then w.focus[id]=master;return end
        local key=id and id:match("^foresight:(.+)$")
        if key then
            local target=env.showAppearance(key)
            if target then w.focus[id]=target end
        end
    end
    local function Studying(left)
        Tab("conditions");ui.left=left or "library";ui.studio.selected,ui.studio.destination=nil,{};w:Refresh()
        return true
    end
    w.review.conditions=function() return Studying() end
    w.review.library=function() return Studying("palette") end
    w.review.ruleLibrary=w.review.library
    w.review.drag=function() Studying();return ui.composition:ReviewDrag() end
    w.review.edit=function()
        Studying()
        local v=Current()
        local leaf=v and v.leaves[1]
        if not leaf then return false end
        ui.studio:Select(leaf.path);return true
    end
    w.review.templates=function() Tab("new");return true end
    w.review.newDraft=function()
        if not Fixture() then return false end
        Start(nil,"wellFed");Tab("conditions");return true
    end
    w.review.appearance=function() Tab("appearance");appearance:Focus("text");return true end
    w.review.artwork=function() Tab("appearance");return appearance:Review("artwork") end
    w.review.scenarioMatch=function() Studying();ui.side:Test():Choose("success");return true end
    w.review.scenarioMiss=function() Studying();ui.side:Test():Choose("failure");return true end
    w.review.scenarioUnknown=function() Studying();ui.side:Test():Choose("unknown");return true end
    w.review.share=function() Tab("share");return true end
    w.review.dirty=function() priorMode="conditions";Tab("confirm");return true end
    w.review.compact=function() Tab("conditions");return S.ReviewForesight1080() end
    w.review.ammoPicker=function()
        if not (ammunition and ammoOpen and Fixture()) then return false end
        local priorHandle,priorSelection,priorTab=handle,selected,mode
        S.Open("reminders");S.Open("ammoCustom")
        ammoRoundTrip=handle==priorHandle and selected==priorSelection and mode==priorTab
        return ammoRoundTrip and ammunition:OpenPicker()
    end
    function w:ForesightReviewDetails()
        local v=Current()
        local d=ui.composition:DragDetails()
        return {mode=ammoOpen and "ammunition" or mode,fixture=Fixture(),shelf=#Rules(),conditions=v and #v.leaves or 0,
            valid=v and v.valid==true,dirty=History(),drag=d.dragging,drop=d.valid,
            treeMode=ui.left=="palette" and "library" or ui.studio.selected and "edit" or "tree",
            group=table.concat(ui.studio.destination,"."),scenario=mode=="conditions" and ({success="showing",failure="hidden",unknown="waiting"})[ui.studio.result] or preview.reviewStatus,revision=RM.Rev(),generation=R.Profiles.Generation(),saved=RM.Count(),ammoRoundTrip=ammoRoundTrip,
            artworkOpen=R.SettingsArtworkPicker and R.SettingsArtworkPicker.Shown() or false}
    end
end)

-- The child route is presented by the same persistent Foresight workspace.
S.Register("ammoCustom",S.pages.reminders)
