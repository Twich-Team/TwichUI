-- One workspace. Every rail is the production view driven by isolated sample
-- entries. Only explicit setting edits go to Timeflow's configuration.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U, Config, Catalog = S.Components, R.TimeflowConfig, R.TimeflowCatalog
local M, Feedback = R.Experience and R.Experience.Motion, R.TimeflowFeedback
local function Editable()
    return not S.reviewPrivacy and Config.CanEdit() and R.Profiles.Available()
end
local function Choices(list)
    local out = {}
    for i, item in ipairs(list) do out[i] = { value=item[1], label=item[2] } end
    return out
end
local function Visible(parent, paint)
    local function Update() if parent:IsVisible() then paint() end end
    U.OnRefresh(parent, Update)
    parent:HookScript("OnShow", Update)
end
local function Field(parent, key, x, y, width, label, controlWidth)
    return U.Field(parent, R.TimeflowSettings.Id(key), x, y, width, { label=label, controlWidth=controlWidth })
end

-- Pausing an isolated sample must hold the rail, release and icon exits
-- together. Reduced motion changes the paint, never the cooldown clock.
local function Stage(parent, still)
    local holder = C.Frame(U.Context(parent), "Frame", parent)
    local view = R.TimeflowView.New(holder)
    local sample = R.TimeflowSample.New(view)
    local stage = { holder=holder, view=view, sample=sample, playing=not still, scenario="several" }
    local function Advance(_,dt)
        if sample.scenario~="single" and sample.time >= (sample.cycle or 30) then sample:Load(stage.scenario) end
        sample:Advance(dt)
        if stage.onTick then stage.onTick() end
    end
    local function Sync()
        local active = not still and stage.playing and holder:IsVisible() and stage.loaded
        if active then M.Clock(holder,"timeflow-sample",Advance)
        else M.Cancel(holder,"timeflow-sample") end
        M.Pause(view,"timeflow-exit",not active)
        M.Pause(view.frame,"chronomancy-flow",not active)
        M.Pause(view.frame,"chronomancy-ready",not active)
        M.Pause(view.frame,"chronomancy-presence",not active)
        if not active then Feedback.Cancel(view) end
    end
    function stage:Play(on)
        self.playing=on
        Sync()
        if self.controls then self.controls:Refresh() end
    end
    function stage:Seek(seconds)
        Feedback.Cancel(view)
        sample.scenario=self.scenario
        sample:Seek(seconds)
        view:Update(0)
        self.loaded=true
        Sync()
        if self.onTick then self.onTick(true) end
    end
    function stage:Replay()
        local p=view.chronomancy
        if p and p.unfold then
            p.unfold.forced,p.unfold.progress=nil,0
        end
        self:Seek(0)
        self:Play(true)
    end
    function stage:Draw(overrides, entries, single)
        local style = R.Timeflow.Style(overrides)
        if self.scenario=="linger" then
            style.temporal=true
            if style.themeKey=="painted" then style.unfolding={} end
        end
        if still then style.reducedMotion=true end
        view:SetStyle(style)
        if self.borrow then
            local generation=R.Profiles.Generation()
            if self.generation~=generation or self.private~=S.reviewPrivacy then self.loaded=false end
            self.generation,self.private=generation,S.reviewPrivacy
            if not self.loaded then
                -- Use the existing catalog's icons and overrides only. All
                -- sample times still come from the selected synthetic scene.
                sample.tracked={}
                if not S.reviewPrivacy and holder:IsVisible() then
                    if not InCombatLockdown() then Catalog.Build(false) end
                    for _,entry in ipairs(Catalog.Tracked()) do
                        if entry.icon then sample.tracked[#sample.tracked+1]=entry end
                    end
                end
            end
        else sample.tracked=entries end
        if single then
            view:Clear()
            local e = sample:Entry(1,{8,16})
            e.sound=entries and entries[1].sound
            sample.entries,sample.time,sample.scenario={e},0,"single"
            view:Ride(e)
            self.loaded=true
        elseif not self.loaded or sample.scenario~=self.scenario then
            sample:Load(self.scenario)
            self.loaded=true
        end
        view:Update(0)
        local over = view:Overhang()
        self.left = view.g.mirrored and 0 or over
        U.Place(view.frame,holder,self.left,0)
        holder:SetSize(view.g.width+over,view.g.height)
        Sync()
        return view.g.width+over,view.g.height
    end
    function stage:Fit(width,height,limit)
        holder:SetScale(math.min(limit or 1,width/holder:GetWidth(),height/holder:GetHeight()))
    end
    function stage:Complete()
        if not holder:IsVisible() then return end
        local e=sample.entries[1]
        if not e then return end
        local p=view.chronomancy
        if p and p.unfold and p.unfold.forced==false then
            p.unfold.forced=true
            view:ChronomancyActivity()
        end
        self:Play(true)
        e.preview,e.state,e.rest=0,"idle",3
        view:Idle(e)
        if S.reviewPrivacy then view:Complete(e) else Feedback.Complete(view,e) end
        view:Update(0)
    end
    holder:HookScript("OnShow",function()
        if stage.borrow then stage.loaded=false end
        Sync()
    end)
    holder:HookScript("OnHide",function()
        stage.loaded=false
        Sync()
        view:Clear()
    end)
    return stage
end

local function Playback(parent,stage,x,y,width)
    local toolbar, clock, slider, syncing, last
    toolbar=U.PreviewToolbar(parent,x,y,68,{
        playing=function() return stage.playing end,
        play=function() stage:Play(not stage.playing) end,
        replay=function() stage:Replay() end,
    })
    stage.controls=toolbar
    clock=U.Text(parent,"0:00 / 0:30","caption",x+width-99,y+7,99)
    slider=C.Slider(U.Context(parent),parent,width-196,0,30,1,0,function(value)
        if syncing then return end
        stage:Play(false)
        stage:Seek(value*(stage.sample.cycle or 30)/30)
    end)
    U.Place(slider,parent,x+78,y)
    C.Tooltip(U.Context(parent),slider,{title="Sample time",text="Seek through simulated cooldowns. Temporal Linger follows the selected hold duration."})
    function stage.onTick(force)
        local at=math.floor(stage.sample.time or 0)
        if force or last~=at then
            last=at
            local duration=stage.sample.cycle or 30
            syncing=true; slider:SetValue(at*30/duration); syncing=false
            clock:SetText(("0:%02d / 0:%02d"):format(at,duration))
        end
        if stage.updateParts then stage.updateParts(force) end
    end
end

-- Cards are static, with identical sample inputs. No per-card motion clock.
local function Presets(parent,width,w,motion,pick)
    local kind = motion and "presentation" or "preset"
    local each = math.floor((width-16)/3)
    local choices = Config.CHOICES[kind]
    local cards = {}
    w.review[motion and "timeflowPresentations" or "timeflowLayouts"]=cards
    for i,choice in ipairs(choices) do
        local id,label = choice[1],choice[2]:gsub(" %(recommended%)","")
        local tile = U.Card(parent,(i-1)*(each+8),0,each,87,function()
            if Editable() then pick(id) end
        end,function() return Config.Get(kind)==id end)
        local labelWidth=motion and 115 or 108
        U.Text(tile,label,"controlLabel",14,20,labelWidth)
        local note=motion and ({restrained="Still",living="Flowing",ascendant="Luminous"})[id]
            or (Config.PRESETS[id].width.." wide")
        U.Text(tile,note,"caption",14,46,labelWidth)
        local box = U.Place(C.Frame(w.ctx,"Frame",tile),tile,labelWidth,6,each-labelWidth-24,75)
        box:SetClipsChildren(true)
        cards[id]={box=box,tile=tile}
        C.Tooltip(w.ctx,tile,{title=label,text=motion and "Changes the motion preset. Custom tuning stays in effect."
            or "Sets width, icons, labels, rows and ready dock. Keeps your abilities, position and motion. Undo restores the layout."})
        if i==2 then w.focus[R.TimeflowSettings.Id(kind)] = tile end
    end
    Visible(parent,function()
        local fit=1
        for _,choice in ipairs(choices) do
            local id=choice[1]
            local card=cards[id]
            if not card.stage then
                card.stage=Stage(card.box,true)
                card.stage.holder:SetPoint("CENTER")
            end
            local o={preset=motion and "precision" or id,dockSide="above"}
            for k,v in pairs(motion and Config.PRESENTATIONS[id] or Config.PRESETS[id]) do o[k]=v end
            if motion then o.width=360; o.ticks=false; o.nowLabel=false end
            local width,height=card.stage:Draw(o,nil,motion)
            fit=math.min(fit,(card.box:GetWidth()-8)/width,68/height)
            card.tile:SetEnabled(Editable())
        end
        for _,card in pairs(cards) do card.stage.holder:SetScale(fit) end
    end)
end
local TOOL = {
    font = "text", fontSize = "text", textColor = "text", textOutline = "text", textShadow = "text", textShadowColor = "text", nowText = "text", nowSize = "text",
    theme = "fill", background = "fill", nowColor = "fill", iconOpacity = "fill", railOpacity = "fill",
    iconBorder = "border",
    nowOutline = "text", nowShadow = "text", tickOutline = "text", tickShadow = "text",
    dockOutline = "text", dockShadow = "text", laneOutline = "text", laneShadow = "text",
    ticks = "text", tickText = "text", tickFont = "text", tickSize = "text", tickColor = "text", tickOpacity = "fill",
    iconSize = "layout", laneHeight = "layout", iconGap = "layout",
}

local PARTS = { {"now","NOW marker"}, {"rail","Rail and lanes"}, {"icon","Ability icons"},
    {"dock","Ready dock"}, {"ticks","Time marks"} }

function S.CombatBuilders.timeflow(outer,height,w)
    local page = R.TimeflowSettings
    local stage,act,canvas
    local area = U.Place(C.Frame(w.ctx,"Frame",outer),outer,0,94,outer.width,height-46)
    area.ctx,area.width,area.review,area.focus=w.ctx,w.width,outer.review,outer.focus
    area.refreshers,area.allowInactiveConfig=outer.refreshers,outer.allowInactiveConfig
    Presets(outer,w.width,w,false,function(id)
        -- Layout changes include width. Keep their entire edit in one Canvas undo step.
        act(function() Config.ApplyPreset(id) end)
    end)
    local function Scalar(key)
        return {GetValue=function() return Config.Get(key) end, SetValue=function(_,v) Config.Set(key,v) end}
    end
    local function Scene(key)
        if not R.TimeflowSample.SETS[key] then return false end
        stage.scenario=key
        stage:Draw()
        stage:Seek(0)
        return true
    end
    local moving = false
    act,canvas=S.VisualEditor(area,{
        page="timeflow",name="Timeline",whole="Whole display",height=height-138,single=true,
        margins={80,138},maxFit=1.65,parts=PARTS,
        include=function(row)
            return page.objects[row.id] and row.id~="timeflowPreset" and row.id~="timeflowWidth" and row.id~="timeflowFrameScale"
        end,
        values={preset=Scalar("preset"),width=Scalar("width")},
        headings=function(row) return page.headings[row.id] end,
        tool=function(row) return TOOL[page.keys[row.id]] or false end,
        keepTools=true,
        classify=function(row) return page.objects[row.id] end,
        scenarios={list=R.TimeflowSample.SCENARIOS,get=function() return stage.scenario end,set=Scene,noPlay=true},
        render=function(box)
            stage=Stage(box)
            stage.borrow=true
            stage.holder:SetPoint("TOPLEFT")
            return {
                scale=function() return Config.Get("frameScale")/100 end,
                update=function()
                    local width,tall
                    if moving or (stage.view.g and not area:IsVisible()) then width,tall=stage.holder:GetSize()
                    else width,tall=stage:Draw() end
                    local parts=stage.view:Parts()
                    for _,part in ipairs(parts) do part.x=part.x+stage.left end
                    return width,tall,parts
                end,
            }
        end,
    })
    Playback(area,stage,203,4,w.width-203)
    local last
    function stage.updateParts(force)
        -- Hit testing follows the isolated sample. Only update geometry,
        -- never rebuild the inspector or reset the sample while it travels.
        local tick=math.floor(stage.sample.time*10)
        if canvas.editing and (force or last~=tick) and area:IsVisible() then
            last,moving=tick,true
            canvas:Refresh()
            moving=false
        end
    end
    outer.canvasRows,outer.VisualReviewDetails,outer.setScene=area.canvasRows,area.VisualReviewDetails,Scene
    outer.canvasRows.timeflowPreset="whole"
    outer.focus.timeflowPreset=w.focus.timeflowPreset
    outer.selectRow=function(id) return id=="timeflowPreset" or area.selectRow(id) end
    w.review.timeflowScene=function(key)
        local scene,at=tostring(key):match("^(%a+):([%d%.]+)$")
        w:SelectCombatTab("appearance")
        if not Scene(scene or key) then return false end
        stage:Play(false)
        stage:Seek(tonumber(at) or 0)
        w:Refresh()
        return true
    end
    w.review.timeflowActual=function() canvas:SetZoom(1); return true end
    w.review.timeflowUndo=area.review.undo
    w.review.timeflowCanvas=stage
end

local function Detail(parent,width,w)
    local E = U.RuleEditor
    local panel=U.Panel(parent,0,0,width,450)
    local icon=U.Place(C.Icon(w.ctx,panel,38,134400),panel,14,12,38,38)
    local name=U.Text(panel,"","sectionTitle",64,20,width-254)
    name:SetWordWrap(false)
    local current
    local function Change(key,value)
        if current and Editable() then Config.SetRule(current.name,key,value); S.Refresh() end
    end
    local laneChoices=Choices(Config.LANES)
    local lane=U.Place(C.Dropdown(w.ctx,panel,166,laneChoices,"core",function(v) Change("lane",v) end),panel,width-180,15)
    C.Tooltip(w.ctx,lane,{title="Lane",text="Command layout groups abilities into the selected lanes."})
    local function Drop(y,label,choices,field)
        U.Text(panel,label,"body",16,y+6,140)
        return U.Place(C.Dropdown(w.ctx,panel,width-172,choices,"same",function(v)
            if v=="same" then Change(field,nil)
            elseif field=="shadow" then Change(field,v=="on")
            else Change(field,v) end
        end),panel,156,y)
    end
    local ready=Drop(62,"When ready",Choices(Config.BEHAVIORS),"ready")
    U.Text(panel,"Countdown text","body",16,107,width-88)
    local countdown=E.Switch(panel,w.ctx,function(v) Change("countdown",v) end,
        {on="Countdown allowed",off="Countdown hidden",text="Follows the timeline countdown setting when enabled."})
    U.Place(countdown,panel,width-E.SWITCH_W-14,103)
    local outline=Drop(136,"Text outline",Choices({{"same","Inherit from Timeflow"},{"none","None"},{"outline","Outline"},{"thick","Thick outline"}}),"outline")
    local shadow=Drop(174,"Text shadow",Choices({{"same","Inherit from Timeflow"},{"on","Shadow"},{"off","No shadow"}}),"shadow")
    U.Text(panel,"Ready sound","body",16,219,134)
    local sounds=U.Place(C.MediaSelector(w.ctx,panel,width-172,"sound","inherit",function(id)
        if id=="inherit" then Change("sound",nil)
        elseif id=="None" then Change("sound",false)
        else Change("sound",id) end
    end,Feedback.Selector("spell")),panel,156,212)
    local surface=U.Panel(panel,12,258,width-24,126,"worked_iron")
    local stage=Stage(surface)
    stage.holder:SetPoint("CENTER",surface,"CENTER",-88,0)
    local complete=U.Button(surface,"Preview completion",width-204,46,168,function()
        if not current then return end
        stage:Complete()
    end)
    local remove=U.Button(panel,"Remove from list",14,400,176,function()
        if not current or not Editable() then return end
        Catalog.Remove(current.name,not current.removed)
        S.Refresh()
    end)
    C.Tooltip(w.ctx,remove,{title="Catalog membership",text="Removed entries stay in the Removed filter. Switch tracking off to keep an entry in this list."})
    local reset=U.Button(panel,"Reset overrides",width-180,400,166,function()
        if not current or not Editable() then return end
        local selected=current.name
        U.Confirm(w,"Reset this ability's lane, readiness, countdown, text and sound? Tracking stays unchanged.",function()
            if Editable() then Config.ResetAbility(selected); S.Refresh() end
        end)
    end)
    function panel:Paint(entry)
        current=entry
        self:SetShown(entry~=nil)
        if not entry then
            name:SetText(""); icon:SetIcon(134400)
            return
        end
        icon:SetIcon(entry.icon or 134400)
        name:SetText(entry.name)
        for i,choice in ipairs(laneChoices) do choice.label=Config.LaneName(choice.value) end
        lane:SetValue(entry.lane); ready:SetValue(entry.ready)
        countdown:SetValue(entry.countdown)
        outline:SetValue(entry.outline or "same")
        shadow:SetValue(entry.shadow==nil and "same" or entry.shadow and "on" or "off")
        sounds:SetValue(entry.sound==false and "None" or type(entry.sound)=="string" and entry.sound or "inherit")
        remove:SetLabel(entry.removed and "Restore to list" or "Remove from list")
        for _,control in ipairs({lane,ready,countdown,outline,shadow,sounds,remove,reset}) do control:SetEnabled(Editable()) end
        complete:SetEnabled(not S.reviewPrivacy)
        stage:Draw({width=math.max(220,width-242),background=0,dockSide="above",ticks=false}, {entry},true)
        stage:Fit(width-228,103)
    end
    w.review.timeflowAbility={stage=stage,complete=complete,remove=remove,reset=reset,shadow=shadow,lane=lane,sound=sounds}
    return panel
end

local function Abilities(parent,width,w)
    local E = U.RuleEditor
    local generation, reviewing
    local selected,filter,query,paint,add=nil,"all",""
    local left=math.floor((width-18)*.49)
    local right=width-left-18
    local notice=U.Text(parent,"","caption",0,55,width)
    notice:SetWordWrap(false)
    local function CanAdd() return Editable() and not InCombatLockdown() end
    add=U.Place(C.EntitySelector(parent,{ctx=w.ctx,kinds={"spell"},width=width-426,
        prompt="Add a spell",onSelect=function(entity)
            if not entity or not CanAdd() then return end
            selected=Catalog.Add(entity.id)
            notice:SetText(selected and "Added to tracking." or "This spell could not be added.")
            add:SetValue(nil)
            if selected then filter,query="all","" end
            S.Refresh()
        end}),parent,0,0)
    w.focus.timeflowAbilities=add
    local suggest=U.Button(parent,"Use suggested set",width-416,8,184,function()
        if not CanAdd() then return end
        Catalog.Build(false)
        local n=Catalog.Suggest()
        notice:SetText(n>0 and ("%d class cooldowns selected. Existing lanes and removals are preserved."):format(n)
            or "No suggested cooldowns found in your spellbook.")
        S.Refresh()
    end)
    C.Tooltip(w.ctx,suggest,{title="Class suggestions",text="Matches English spell names in your spellbook. Your own lanes and removals stay."})
    local items=U.Button(parent,"Add trinkets and potions",width-222,8,222,function()
        if not CanAdd() then return end
        local found=Catalog.AddItems()
        notice:SetText(#found>0 and ("Added "..table.concat(found,", ")..".") or "No usable trinkets or potions found.")
        S.Refresh()
    end)
    local third=math.floor((width-40)/3)
    Field(parent,"autoTrack",0,76,third,"Automatic tracking")
    Field(parent,"minCooldown",third+20,76,third,"Minimum cooldown (s)",third-182)
    Field(parent,"items",2*third+40,76,third,"Items on action bars")
    local top=124
    local detail=Detail(parent,right,w)
    U.Place(detail,parent,left+18,top)
    local intro=U.Panel(parent,left+18,top,right,450)
    U.Section(intro,"Choose an ability",22,38,right-44)
    U.Text(intro,"Select an ability to edit its lane, countdown and ready sound, or preview its completion.","body",22,79,right-44)
    local search=U.Place(C.Input(w.ctx,parent,left-198,"",function() end),parent,0,top)
    U.Hint(search,"Search abilities or IDs")
    local pick=U.Place(C.Dropdown(w.ctx,parent,188,Choices({{"all","All eligible"},{"tracked","Tracked"},{"off","Not tracked"},{"removed","Removed"}}),filter,
        function(v) filter=v; paint(true) end),parent,left-188,top)
    search:HookScript("OnTextChanged",function(self,user)
        if user then query=self:GetText():lower(); paint(true) end
    end)
    local count=U.Text(parent,"","caption",0,top+44,left-190)
    local laneX,trackX=left-198,left-78
    U.Text(parent,"Lane","tableHeader",laneX,top+44,106)
    U.Text(parent,"Track","tableHeader",trackX,top+44,68)
    local scroll,body=C.Scroll(w.ctx,parent)
    U.Place(scroll,parent,0,top+70,left,299)
    body:SetWidth(left-18)
    local none=U.Text(body,"","body",8,16,left-44)
    local names={}
    U.Text(parent,"Lane names","caption",0,top+383,left)
    local size=math.floor((left-16)/3)
    for i,choice in ipairs(Config.LANES) do
        local key=Config.LaneKey(choice[1])
        local box=U.Place(C.Input(w.ctx,parent,size,Config.Get(key),function() end),parent,(i-1)*(size+8),top+406)
        box:SetMaxLetters(16)
        box:HookScript("OnEditFocusGained",function() box.generation=R.Profiles.Generation() end)
        box:HookScript("OnEditFocusLost",function()
            if not Editable() or box.generation~=R.Profiles.Generation() then return end
            local text=box:GetText():match("^%s*(.-)%s*$")
            if not Config.Valid(key,text) then text=Config.DEFAULTS[key] end
            if text~=Config.Get(key) then Config.Set(key,text); S.Refresh() end
        end)
        names[i]=box
    end
    local rows={}
    local function Row(i)
        local row={}
        local frame=U.Place(C.Frame(w.ctx,"Frame",body),body,0,(i-1)*42,left-20,40)
        row.frame=frame
        row.state=C.RowState(w.ctx,frame,{managed=true})
        row.pick=U.Place(C.Frame(w.ctx,"Button",frame),frame,0,0,trackX-5,40)
        row.pick:SetScript("OnEnter",function() row.state:SetHot(true) end)
        row.pick:SetScript("OnLeave",function() row.state:SetHot(false) end)
        row.pick:SetScript("OnClick",function() selected=row.entry.name; paint() end)
        row.icon=U.Place(C.Icon(w.ctx,frame,30,134400),frame,5,5,30,30)
        row.name=U.Text(frame,"","body",44,10,laneX-52)
        row.name:SetWordWrap(false)
        row.chip=U.Place(C.Chip(w.ctx,frame,111,"",{color="accentText"}),frame,laneX-7,8)
        row.chip.button:EnableMouse(false)
        row.track=E.Switch(frame,w.ctx,function(on)
            if Editable() and row.entry then Config.SetRule(row.entry.name,"track",on); S.Refresh() end
        end,{on="Tracked",off="Not tracked",text="Switching tracking off keeps this ability in the catalog."})
        U.Place(row.track,frame,trackX,8)
        row.restore=U.Button(frame,"Restore",trackX-16,5,72,function()
            if Editable() and row.entry then Catalog.Remove(row.entry.name,false); S.Refresh() end
        end,"secondary",28)
        return row
    end
    paint=function(reset)
        if not parent:IsVisible() then return end
        if generation~=R.Profiles.Generation() or reviewing~=S.reviewPrivacy then
            generation,reviewing=R.Profiles.Generation(),S.reviewPrivacy
            selected,filter,query,reset=nil,"all","",true
            notice:SetText("")
            add:Close(); add:SetValue(nil)
        end
        if query=="" and search:GetText()~="" then search:SetText("") end
        pick:SetValue(filter)
        if reset then scroll:SetVerticalScroll(0) end
        add:SetEnabled(CanAdd()); suggest:SetEnabled(CanAdd()); items:SetEnabled(CanAdd())
        local list=S.reviewPrivacy and {} or Catalog.Build(false)
        local chosen,first,n=nil,nil,0
        for _,e in ipairs(list) do
            if (filter=="removed")==e.removed and (filter=="all" or filter=="removed" or (filter=="tracked")==e.tracked)
                and (query=="" or e.name:lower():find(query,1,true) or tostring(e.id):find(query,1,true)) then
                n=n+1
                first=first or e
                if selected==e.name then chosen=e end
                local row=rows[n] or Row(n)
                rows[n]=row
                row.entry=e
                row.frame:Show()
                row.icon:SetIcon(e.icon or 134400)
                row.name:SetText(e.name)
                row.chip:SetLabel(Config.LaneName(e.lane))
                row.track:SetValue(e.tracked)
                row.track:SetShown(not e.removed); row.track:SetEnabled(Editable())
                row.restore:SetShown(e.removed); row.restore:SetEnabled(Editable())
            end
        end
        chosen=chosen or first
        selected=chosen and chosen.name
        for i=1,n do rows[i].state:SetSelected(rows[i].entry==chosen) end
        for i=n+1,#rows do rows[i].frame:Hide(); rows[i].entry=nil end
        body:SetHeight(math.max(100,n*42))
        scroll:RequestLayout()
        count:SetText(S.reviewPrivacy and "Private catalog" or ("%d shown  ·  %d / %d tracked"):format(n,#Catalog.Tracked(),Catalog.MAX))
        none:SetShown(n==0)
        none:SetText(S.reviewPrivacy and "Your abilities are hidden during review." or filter=="removed" and "No removed abilities match."
            or "No matches. Add a spell above or change the filter.")
        if notice:GetText()=="" then notice:SetText("Automatic tracking follows cooldown length. Individual tracking switches override it.") end
        for i,entry in ipairs(Config.LANES) do
            if not names[i]:HasFocus() then names[i]:SetText(Config.LaneName(entry[1])) end
            names[i]:SetEnabled(Editable())
        end
        detail:Paint(chosen)
        intro:SetShown(not chosen)
    end
    Visible(parent,paint)
    w.review.timeflowList={rows=rows,filter=pick,search=search,add=add}
    return top+456
end

local function Motion(parent,width,w)
    local page=R.TimeflowSettings
    Presets(parent,width,w,true,function(id)
        Config.Set("presentation",id)
        S.Refresh()
    end)
    U.Text(parent,"Custom tuning takes priority. Choose Use preset to clear theme and motion overrides.","caption",0,101,width-166)
    U.Field(parent,page.usePreset,width-146,91,146,{label="",controlWidth=146})
    local surface=U.Panel(parent,0,133,width,153,"worked_iron")
    local stage=Stage(surface)
    stage.holder:SetPoint("CENTER")
    local info=U.Text(parent,"","caption",0,338,width-172)
    local function Describe()
        local supported=Config.Get("theme")=="painted"
        if stage.scenario=="linger" then
            local duration=Config.Get("lingerDuration")
            info:SetText(("Temporal Linger  ·  %d s  ·  %s"):format(duration,
                duration==0 and "Immediate dismissal" or "Watch a return during the hold and another during dismissal."))
        else
            info:SetText(supported and "Unfold and Retract preview the live transitions. Ability ready uses your sound preferences."
                or "Unfold and Retract require Painted Chronomancy. Ability ready uses your sound preferences.")
        end
    end
    local function Draw()
        local o={dockSide="above",previewCurrent=stage.scenario~="linger",background=0}
        if stage.transition and Config.Get("theme")=="painted" then o.unfolding={} end
        stage:Draw(o)
        stage:Fit(width-58,126,1.4)
        Describe()
    end
    -- Reuse the audition rail and playback controls. No secondary sample
    -- clock, sound audition or profile change when demonstrating linger.
    function w:PreviewTimeflowLinger()
        self:SelectCombatTab("behavior")
        stage.scenario,stage.transition="linger",false
        Draw()
        stage:Replay()
    end
    local function Events()
        if stage.scenario=="linger" then
            stage.scenario="several"
            Draw()
            stage:Play(true)
        end
    end
    local function Transition(open)
        Events()
        if not stage.transition then
            stage.transition=true
            Draw()
            stage.view.chronomancy.unfold.progress=open and 0 or 1
        end
        local p=stage.view.chronomancy
        p.busy=nil
        p.unfold.forced=open
        stage:Play(true)
        stage.view:ChronomancyActivity()
    end
    local appear=U.Button(parent,"Unfold",0,297,91,function() Transition(true) end)
    local dismiss=U.Button(parent,"Retract",99,297,92,function() Transition(false) end)
    local ready=U.Button(parent,"Ability ready",202,297,136,function() Events(); stage:Complete() end)
    local linger=U.Button(parent,"Temporal Linger",346,297,158,function() w:PreviewTimeflowLinger() end)
    local settings=U.Button(parent,"Linger settings",width-158,333,158,function()
        w:FocusSetting(page.Id("lingerDuration"))
    end,"secondary",28)
    Playback(parent,stage,522,297,width-522)
    Visible(parent,function()
        local supported=Config.Get("theme")=="painted" and R.TimeflowUnfolding~=nil
        if not supported then stage.transition=false end
        Draw()
        appear:SetEnabled(supported); dismiss:SetEnabled(supported)
    end)
    parent:HookScript("OnHide",function()
        stage.scenario="several"
        stage.transition=false
        local p=stage.view.chronomancy
        if p and p.unfold then p.unfold.forced=nil end
    end)
    local col=math.floor((width-32)/2)
    local x=col+32
    U.Section(parent,"Motion",0,371,col)
    U.Section(parent,"Sound and audition",x,371,col)
    local function Column(left,rows)
        local y=405
        for _,key in ipairs(rows) do
            local _,h=Field(parent,key,left,y,col,nil,col-222)
            y=y+math.max(40,h+4)
        end
        return y
    end
    local a=Column(0,{"currentSpeed","intensity","currentSpread","particles","ambientMotion","flashes","reducedMotion","classArt"})
    local b=Column(x,{"sounds","soundLevel","readySound","importantSound","multipleSound","advanceWarning","warningLead","warningSound","ambientSound"})
    U.Field(parent,page.stopSound,x,b,col)
    w.review.timeflowMotion={stage=stage,appear=appear,dismiss=dismiss,ready=ready,linger=linger,settings=settings}
    return math.max(a,b+42)
end

local function Placement(parent,width,w)
    local page,layout,id=R.TimeflowSettings,R.Unlock,"twichui.timeflow"
    local left=math.floor(width*.57)
    local x,col=left+26,width-left-26
    U.Section(parent,"Screen preview",0,0,left)
    U.Section(parent,"Custom width and position",x,0,col)
    local preview=U.Panel(parent,0,36,left,278,"worked_iron")
    local screen=C.Frame(w.ctx,"Frame",preview)
    screen:SetPoint("CENTER"); screen:SetClipsChildren(true)
    C.Floating(w.ctx,preview,screen)
    -- Context landmarks are illustrative. Only the rail uses actual saved geometry.
    local landmarks={}
    for i,label in ipairs({"Player","Target"}) do
        local plate=U.Panel(screen,0,0,140,43,"worked_iron")
        U.Text(plate,label,"controlLabel",10,5,120)
        U.Place(C.Progress(w.ctx,plate,122,12,{w.ctx:Color(i==1 and "success" or "accentText")},i==1 and 88 or 72,false),plate,9,24)
        landmarks[i]=plate
    end
    local ref = R.TimeflowSample.New()
    for i=1,6 do
        local icon=C.Icon(w.ctx,screen,20,ref:Entry(i,{1,1}).texture)
        icon:SetPoint("BOTTOM",screen,"BOTTOM",(i-3.5)*23,8)
    end
    local stage=Stage(screen,true)
    local summary=U.Text(parent,"", "caption",0,321,left)
    local status=U.Text(parent,"","body",x,214,col)
    local unlock=U.Button(parent,"Unlock & Layout",x,267,math.floor((col-10)/2),function()
        if Editable() and not InCombatLockdown() and layout.Get(id) then layout.Open(id) end
    end)
    local reset=U.Button(parent,"Reset placement",x+math.floor((col-10)/2)+10,267,math.floor((col-10)/2),function()
        if not Editable() or not page.CanPosition() then return end
        U.Confirm(w,"Restore the default width, scale and position? Other settings and tracked abilities stay unchanged.",function()
            if Editable() and page.CanPosition() then Config.ResetPlacement(); S.Refresh() end
        end)
    end)
    for i,key in ipairs({"width","frameScale","x","y"}) do
        Field(parent,key,x,33+(i-1)*43,col,nil,col-164)
    end
    U.Field(parent,page.move,x,309,col,{label="Drag the live timeline"})
    local full=false
    local zoom
    zoom=U.Button(parent,"Full screen",left-133,-4,133,function()
        full=not full
        zoom:SetLabel(full and "Closer view" or "Full screen")
        w:Refresh()
    end,"secondary",28)
    Visible(parent,function()
        local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
        local style=R.Timeflow.Style()
        stage:Draw({dockSide=R.Timeflow.FitDock(style,sw,sh)})
        local g=stage.view.g
        local scale=style.frameScale/100
        local dx,dy=layout.Clamp(style.x,style.y,g.width*scale,g.height*scale,sw,sh)
        -- Fit a crop about the screen centre or the entire display. The
        -- displayed rail and its offset always share the same unit scale.
        local wide=full and sw or math.min(sw,math.max(860,g.width*scale+2*math.abs(dx)+70))
        local tall=full and sh or math.min(sh,math.max(350,g.height*scale+math.abs(dy)+156))
        local ratio=math.min((left-20)/wide,258/tall)
        local screenW,screenH=math.min(left-20,sw*ratio),math.min(258,sh*ratio)
        local _,centerY=layout.Clamp(0,dy/2,screenW/ratio,screenH/ratio,sw,sh)
        screen:SetSize(screenW,screenH)
        for i,plate in ipairs(landmarks) do
            local factor=math.min(1,screenW/390)
            plate:ClearAllPoints()
            plate:SetScale(factor)
            plate:SetPoint("CENTER",screen,"CENTER",(i==1 and -1 or 1)*screenW*.28/factor,screenH*.24/factor)
        end
        stage.holder:SetScale(scale*ratio)
        stage.holder:ClearAllPoints()
        stage.holder:SetPoint("CENTER",screen,"CENTER",dx/scale+(g.mirrored and 1 or -1)*stage.view:Overhang()/2,(dy-centerY)/scale)
        summary:SetText(("%s at %.0f%%  ·  Illustrative frames and action bar%s"):format(full and "Screen" or "Center view",ratio*100,
            (dx~=style.x or dy~=style.y) and "  ·  Clamped to screen" or ""))
        local spec,anchor=layout.Get(id),layout.SavedAnchors()[id]
        local owner=spec and layout.Owner(spec)
        local target=anchor and layout.Get(anchor.to)
        local _,_,point=layout.ScreenTarget(anchor and anchor.to,sw,sh)
        local name=point or target and (not target.available or target.available()) and target.name
        status:SetText(InCombatLockdown() and "Position editing resumes after combat."
            or not spec and "Unlock & Layout is unavailable."
            or owner.locked and ("Position managed by "..owner.position)
            or anchor and (name and ("Anchored to "..name.."  ·  Edit in Unlock & Layout") or "Anchor unavailable. Using saved position.")
            or "Positioned from the center of the screen.")
        unlock:SetEnabled(Editable() and spec~=nil and not InCombatLockdown())
        reset:SetEnabled(Editable() and page.CanPosition())
    end)
    U.Section(parent,"Visibility",0,359,width)
    local half=math.floor((width-30)/2)
    for i,key in ipairs({"visibility","hideMounted","idleOpacity","hideDead","instanceOnly","groupOnly"}) do
        Field(parent,key,((i-1)%2)*(half+30),392+math.floor((i-1)/2)*41,half)
    end
    U.Section(parent,"Temporal Linger",0,524,175)
    local hint=U.Text(parent,"","caption",182,530,width-353)
    local descriptions={
        always="Always keeps the rail open. Change Show to allow dismissal.",
        combat="The rail stays open in combat and hides when combat ends.",
        busy="The rail can close between cooldowns outside combat.",
        linger="The rail can close between cooldowns, even in combat.",
    }
    Visible(parent,function() hint:SetText(descriptions[Config.Get("visibility")]) end)
    local previewLinger=U.Button(parent,"Preview linger",width-158,521,158,function()
        w:PreviewTimeflowLinger()
    end,"secondary",28)
    Field(parent,"lingerDuration",0,558,half)
    Field(parent,"calmEnergy",half+30,558,half)
    w.review.timeflowPlacement={stage=stage,reset=reset,unlock=unlock,status=status,zoom=zoom,linger=previewLinger}
    return 600
end

S.Register("timeflow",function(w)
    local page=R.TimeflowSettings
    local inset=math.min(419,w.width-584)
    U.CombatWorkspace(w,{
        tabInset=inset,
        tabs={
            {key="abilities",label="Abilities",build=Abilities},
            {key="appearance",label="Appearance",canvas=S.CombatDesign("timeflow",w)},
            {key="behavior",label="Motion & Sound",build=Motion,buildFirst=true,groups={
                {title="Painted NOW",collapsed=true,rows=page.sections.convergence},
                {title="Restore appearance and behavior",collapsed=true,rows={page.restore}},
            }},
            {key="visibility",label="Placement",build=Placement},
        },
    })
    local allow=w.allowInactiveConfig
    w.allowInactiveConfig=function(row) return Config.CanEdit() and allow(row) end
    local master=U.Field(w,page.master,w.width-inset+12,0,175,{label="Enable Timeflow"})
    local status=U.Field(w,page.statusRow,w.width-inset+196,0,inset-196,{label="",labelWidth=1,controlWidth=inset-196})
    w.reached={[page.master]=master,[page.statusRow]=status}
    C.Tooltip(w.ctx,status,{title="Timeline",text=R.SettingsKit.rowsById[page.statusRow].detail})
    local aliases={overview="abilities",design="appearance",simulation="appearance",layout="appearance",
        effects="behavior",motion="behavior",placement="visibility"}
    local selectTab=w.SelectCombatTab
    function w:SelectCombatTab(key) return selectTab(self,aliases[key] or key) end
    w.review.combatTab=function(key) return w:SelectCombatTab(key) end
    w:SetScript("OnEvent",function() if w:IsVisible() then w:Refresh() end end)
    for _,event in ipairs({"PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do
        w:RegisterEvent(event)
    end
end)
