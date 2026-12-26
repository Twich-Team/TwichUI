-- No provider subscriptions or settings writes. Both timelines are TimeflowView
-- instances with the same synthetic cooldowns and production completion path.
local R = TwichUI
local C, M, F = R.DesignComponents, R.Experience and R.Experience.Motion, R.TimeflowFeedback
local Review = {}
R.TestLab.TimeflowReview = Review

local originalDurations = {2.6,3.72,3.60,2.4}
local widths = { short=240, standard=440, wide=1120 }
local function Option(value,label) return {value=value,label=label} end
local function Anchors()
    local out = { Option("PlayerFrame","Player frame"), Option("TargetFrame","Target frame"),
        Option("screen:LEFT","Screen left"), Option("screen:RIGHT","Screen right"), Option("screen:CENTER","Screen center") }
    for _,spec in ipairs(R.Unlock.Elements()) do
        if spec.id~="twichui.timeflow" and not spec.id:find("auraweave",1,true) then
            out[#out+1] = Option(spec.id,spec.name)
        end
    end
    return out
end

local function Pause(view, paused)
    for _,channel in ipairs({"chronomancy-flow","chronomancy-ready","chronomancy-presence"}) do
        M.Pause(view.frame,channel,paused)
    end
    M.Pause(view,"timeflow-exit",paused)
    M.Pause(view,"timeflow-intake",paused)
    if paused then F.Stop(view) end
end

function Review.Build(ctx,page)
    local cfg = R.TimeflowConfig
    local d = { page=page, rails={}, elapsed=0, playing=true, audio=false, mode="custom",
        width=440, margin=32, left="PlayerFrame", right="TargetFrame", open=.52, close=.42,
        actual=false, linger=true }
    Review.demo = d
    local function Place(child,x,y)
        child:ClearAllPoints()
        child:SetPoint("TOPLEFT",page,"TOPLEFT",x,-y)
        return child
    end
    local function Text(label,role,x,y) return Place(C.Text(ctx,page,role,label),x,y) end
    local function Button(label,x,y,width,action)
        return Place(C.Button(ctx,page,label,width,"secondary",action),x,y)
    end
    local function Rail()
        local view = R.TimeflowView.New(page)
        local sample = R.TimeflowSample.New(view)
        local rail = {view=view,entries={}}
        for i,seconds in ipairs(originalDurations) do
            rail.entries[i] = sample:Entry(i,{seconds,seconds})
        end
        d.rails[#d.rails+1]=rail
        return rail
    end
    local main, reference = Rail(), Rail()
    local full = C.Frame(ctx,"Frame",UIParent)
    full:SetFrameStrata("FULLSCREEN_DIALOG")
    full:SetAllPoints(UIParent); full:EnableMouse(false); full:Hide()
    local readout = Text("","supporting",0,0)
    local note = Text("","supporting",0,0)
    local status = Text("","body",0,0)
    local primary = Text("Adaptive rail","sectionTitle",0,0)
    local standard = Text("Standard  ·  440","sectionTitle",0,0)
    local caption = Text("Same cooldowns and time scale","supporting",0,0)
    local controls, SetWidth = {}, nil
    local function Audio()
        d.level = cfg.Get("sounds") and cfg.Get("soundLevel") or "off"
        return d.audio and d.level~="off"
    end
    local function Settle()
        for _,rail in ipairs(d.rails) do
            local view = rail.view
            local u = view.chronomancy.unfold
            u.forced = d.forced
            view:ChronomancyActivity()
            Pause(view,not d.playing)
        end
    end
    local function Arrive(index)
        for _,rail in ipairs(d.rails) do
            local e = rail.entries[index]
            e.preview,e.state = e.start,"riding"
            rail.view:Ride(e)
        end
    end
    local function Clear()
        for _,rail in ipairs(d.rails) do
            local view = rail.view
            F.Cancel(view)
            view:Clear()
            local p = view.chronomancy
            local u = p.unfold
            u.progress,u.travel,p.artTime,p.orbitTime = 0,0,0,0
            for _,e in ipairs(rail.entries) do e.state="idle" end
            R.TimeflowUnfolding.Draw(p,view.frame,view.g)
        end
    end
    local function Ignite()
        if d.playing and not d.cued and Audio() then
            d.cued = true
            F.Preview(main.view,cfg.Get("ambientSound"),d)
        end
    end
    local function Start(continuing)
        -- During a manual Show, cycle only the samples. The open rail
        -- keeps its current phase and does not replay the entrance cue.
        if not continuing or d.forced~=true then Clear() end
        d.elapsed,d.returnAt = 0,5.1+d.close*.49
        if d.linger then
            d.arrivals,d.cycle=R.TimeflowSample.LingerTimes(cfg.Get("lingerDuration"),d.close)
            d.returnAt=d.arrivals[4]
        else
            d.arrivals,d.cycle=nil,nil
        end
        for _,rail in ipairs(d.rails) do
            for i,seconds in ipairs(originalDurations) do
                local spec=R.TimeflowSample.SETS.linger[i]
                local e=rail.entries[i]
                e.start,e.length=d.linger and spec[1] or seconds,d.linger and spec[2] or seconds
            end
        end
        Arrive(1)
        Settle()
        if d.forced~=false then Ignite() end
    end
    local function ArrivalTime(index)
        if d.arrivals then return d.arrivals[index] end
        if index==1 then return 0 end
        if index==2 then return .18 end
        if index==3 then return 1.5 end
        return d.returnAt
    end
    local function Tick(_,dt)
        local old = d.elapsed
        d.elapsed = old+dt
        if d.elapsed>(d.cycle or d.returnAt+2.4+d.close+.95) then Start(true); return end
        for j=2,4 do
            local at = ArrivalTime(j)
            if old<at and d.elapsed>=at then Arrive(j) end
        end
        for _,rail in ipairs(d.rails) do
            local view = rail.view
            for j,e in ipairs(rail.entries) do
                if e.state=="riding" then
                    local at = ArrivalTime(j)
                    e.preview = math.max(0,at+e.start-d.elapsed)
                    if e.preview<=0 then
                        e.state="idle"
                        view:Idle(e)
                        if rail==main and d.forced~=false and Audio() then F.Complete(view,e,d)
                        else view:Complete(e) end
                    else view:Place(view.slots[e.key]) end
                end
            end
            view:Update(dt)
        end
        local u = main.view.chronomancy.unfold
        local state = main.view.lingerLeft and d.forced==nil and "Lingering"
            or u.target==0 and (u.progress>0 and "Retracting" or "Inactive")
            or (u.progress<1 and (d.elapsed>=d.returnAt and "Reactivating" or "Opening") or "Flowing")
        local tenth = math.floor(d.elapsed*10)
        if d.state~=state or d.tenth~=tenth then
            status:SetText(("%s  ·  %.1f s"):format(state,tenth/10))
            d.state,d.tenth = state,tenth
        end
    end
    function d:Play(on)
        self.playing=on
        controls.play:SetEnabled(not on); controls.pause:SetEnabled(on)
        if on and page:IsVisible() then M.Clock(page,"timeflow-review",Tick)
        else M.Cancel(page,"timeflow-review") end
        Settle()
    end
    function d:Action(action)
        if action=="replay" then
            self.forced,self.cued,self.playing=nil,false,true
            Start()
            self:Play(true)
        elseif action=="play" or action=="pause" then self:Play(action=="play")
        else
            self.forced=action=="show"
            if not self.forced then F.Cancel(main.view) end
            self:Play(true)
            if self.forced and main.view.chronomancy.unfold.progress==0 then Ignite() end
        end
    end

    local function Position(rail, width, y, onScreen)
        local view = rail.view
        local style = R.Timeflow.Style({theme="painted",preset="precision",width=width,nowLabel=true,
            temporal=d.linger,unfolding={open=d.open,close=d.close},direction=d.reverse and "right" or "left"})
        local actualScale = d.scale*UIParent:GetEffectiveScale()/page:GetEffectiveScale()
        local fit = math.min(actualScale,(page:GetWidth()-36)/width)
        local scale = onScreen and d.scale or fit
        local frame = view.frame
        local parent = onScreen and full or page
        frame:ClearAllPoints()
        if frame:GetParent()~=parent then frame:SetParent(parent) end
        frame:SetScale(scale)
        view:SetStyle(style)
        local height = math.max(104,view.g.height*fit+6)
        if onScreen then
            frame:SetPoint("TOP",full,"TOP",d.center/scale,-26/scale)
        else
            frame:SetPoint("CENTER",page,"TOP",0,-(y+height/2)/scale)
        end
        rail.fit = onScreen and 1 or fit/actualScale
        return height
    end
    function d:Refresh()
        local sw,sh = UIParent:GetWidth(),UIParent:GetHeight()
        self.scale = cfg.Get("frameScale")/100
        self.x = cfg.Get("x")
        local width,x,reason = R.TimeflowUnfolding.Resolve(self,sw,sh,self.scale)
        self.resolved,self.center,self.fallback = width,x,reason
        local y = self.top
        Place(primary,0,y); Place(readout,166,y+5)
        full:SetShown(self.actual and page:IsVisible())
        local h = Position(main,width,y+(reason and 57 or 32),self.actual)
        readout:SetText(("%.0f units  ·  %d%% view%s"):format(width,math.floor(100*main.fit+.5),self.actual and "  ·  on screen" or ""))
        note:SetShown(reason~=nil or self.actual or (main.fit<.999 and page:GetWidth()>775))
        if reason then
            note:SetText(reason .. ". Using custom width.")
            Place(note,0,y+30)
        elseif self.actual then
            note:SetText("The adaptive rail is at gameplay size above the window.")
            Place(note,0,y+30)
        else
            note:SetText("Actual size moves the rail above the window.")
            Place(note,435,y+5)
        end
        y = y+(self.actual and 68 or h+(reason and 60 or 34))
        Place(standard,0,y); Place(caption,198,y+6)
        local refHeight = Position(reference,440,y+32,false)
        page:SetHeight(y+refHeight+36)
        Settle()
    end

    local title=Text("Temporal Linger","sectionTitle",0,4)
    local actions = {{"show","Show"},{"hide","Hide"},{"replay","Replay"},{"play","Play"},{"pause","Pause"}}
    for _,pair in ipairs(actions) do
        local key = pair[1]
        controls[key]=Button(pair[2],0,0,78,function() d:Action(key) end)
    end
    local explain=Text("Replay simulates arrivals, staggered finishes and a return during dismissal.","supporting",0,0)
    local function Describe()
        title:SetText(d.linger and "Temporal Linger" or "Temporal Unfolding")
        local seconds=cfg.Get("lingerDuration")
        local summary=seconds==0 and "No hold  ·  Watch the immediate dismissal and return."
            or ("Hold %d s  ·  Return during linger, then during dismissal."):format(seconds)
        explain:SetText(d.linger and summary or "Replay simulates arrivals, staggered finishes and a return during dismissal.")
    end
    controls.linger=C.Check(ctx,page,"Temporal Linger",d.linger,function(on)
        d.linger=on
        Describe()
        d:Refresh()
        d:Action("replay")
    end)
    Describe()
    local modes = { Option("custom","Custom width"),Option("anchors","Between anchors"),Option("screen","Screen width") }
    controls.mode=C.Segmented(ctx,page,475,modes,d.mode,function(mode) SetWidth(mode) end)
    local examples = {{"short","Short"},{"standard","Standard"},{"wide","Wide"},{"screen","Screen"}}
    for _,pair in ipairs(examples) do
        local key=pair[1]
        controls[key]=Button(pair[2],0,0,87,function() SetWidth(key) end)
    end
    local function Slider(label,key,lo,hi,step,value,unit,fn)
        controls[key.."Label"]=Text(label,"controlLabel",0,0)
        controls[key]=C.NumericSlider(ctx,page,252,lo,hi,step,value,fn,nil,unit)
    end
    Slider("Custom width","width",220,8192,10,d.width,nil,function(v) d.width=v; SetWidth("custom") end)
    Slider("Margin per side","margin",0,400,2,d.margin,nil,function(v) d.margin=v; d:Refresh() end)
    local function Duration(key,value)
        d[key]=value/1000
        for _,rail in ipairs(d.rails) do rail.view.chronomancy.unfold[key]=d[key] end
        if key=="close" and d.linger then
            local arrivals,cycle=R.TimeflowSample.LingerTimes(cfg.Get("lingerDuration"),d.close)
            if d.elapsed<math.min(d.returnAt,arrivals[4]) then
                d.arrivals,d.returnAt,d.cycle=arrivals,arrivals[4],cycle
            end
        elseif key=="close" and d.elapsed<5.1 then d.returnAt=5.1+d.close*.49 end
    end
    Slider("Entrance","open",200,1500,10,520,"ms",function(v) Duration("open",v) end)
    Slider("Dismissal","close",200,1500,10,420,"ms",function(v) Duration("close",v) end)
    local anchors=Anchors()
    for _,key in ipairs({"left","right"}) do
        controls[key.."Label"]=Text(key=="left" and "From" or "To","controlLabel",0,0)
        controls[key]=C.Dropdown(ctx,page,190,anchors,d[key],function(value) d[key]=value; d:Refresh() end)
    end
    controls.actual=C.Check(ctx,page,"Actual size",false,function(on) d.actual=on; d:Refresh() end)
    d.reverse = cfg.Get("direction")=="right"
    controls.reverse=C.Check(ctx,page,"Mirror",d.reverse,function(on) d.reverse=on; d:Refresh() end)
    controls.audio=C.Check(ctx,page,"Sound",false,function(on)
        d.audio=on
        d.cued=false
        if not on then F.Cancel(main.view)
        elseif main.view.chronomancy.unfold.target==1 then Ignite() end
    end)
    controls.audio:SetEnabled(cfg.Get("sounds") and cfg.Get("soundLevel")~="off")
    controls.actual:SetWidth(142); controls.audio:SetWidth(105); controls.reverse:SetWidth(102)
    controls.measure=Button("Recheck anchors",0,0,154,function() d:Refresh() end)
    SetWidth=function(mode)
        if widths[mode] then d.width=widths[mode]; controls.width:SetValue(d.width); mode="custom" end
        d.mode=mode; controls.mode:SetValue(mode)
        local pair=mode=="anchors"
        controls.measure:SetShown(pair)
        controls.left:SetShown(pair); controls.right:SetShown(pair)
        controls.leftLabel:SetShown(pair); controls.rightLabel:SetShown(pair)
        controls.width:SetShown(not pair); controls.widthLabel:SetShown(not pair)
        controls.width:SetEnabled(mode=="custom")
        controls.margin:SetEnabled(mode~="custom")
        d:Refresh()
    end
    d.SetWidth, d.controls = SetWidth,controls
    local line=C.Divider(ctx,page)
    local previous
    local function Layout()
        local w=math.floor(page:GetWidth())
        if previous==w then return end
        previous=w
        local compact=w<818
        local y=w<670 and 38 or 0
        for i,pair in ipairs(actions) do Place(controls[pair[1]],w-422+(i-1)*86,y) end
        Place(explain,0,y+43); explain:SetWidth(w-182)
        Place(status,w-170,y+43)
        y=y+(compact and 87 or 70)
        controls.mode:SetWidth(math.min(compact and w or w-384,475))
        Place(controls.mode,0,y)
        if compact then y=y+controls.mode:GetHeight()+10 end
        for i,pair in ipairs(examples) do Place(controls[pair[1]],(compact and 0 or w-372)+(i-1)*95,y) end
        y=y+math.max(43,controls.mode:GetHeight()+11)
        local col=math.floor((w-22)/2)
        local function Field(key,x,top)
            Place(controls[key.."Label"],x,top)
            controls[key]:SetWidth(col)
            Place(controls[key],x,top+22)
        end
        Field("width",0,y); Field("margin",col+22,y)
        Field("open",0,y+62); Field("close",col+22,y+62)
        for i,key in ipairs({"left","right"}) do
            local span=math.floor((col-8)/2)
            Place(controls[key.."Label"],(i-1)*(span+8),y)
            controls[key]:SetWidth(span)
            Place(controls[key],(i-1)*(span+8),y+22)
        end
        y=y+126
        Place(controls.actual,0,y); Place(controls.reverse,174,y); Place(controls.audio,309,y)
        if w<776 then y=y+34 end
        Place(controls.linger,w<776 and 0 or 436,y)
        controls.linger:SetWidth(175)
        Place(controls.measure,w-154,y-4)
        Place(line,0,y+36); line:SetSize(w,1)
        d.top=y+49
        SetWidth(d.mode)
    end
    Layout()
    page:HookScript("OnSizeChanged",Layout)
    page:HookScript("OnHide",function()
        M.Cancel(page,"timeflow-review")
        full:Hide()
        for _,rail in ipairs(d.rails) do
            F.Cancel(rail.view)
            M.Cancel(rail.view,"timeflow-exit")
            rail.view:StopChronomancy()
        end
    end)
    page:HookScript("OnShow",function()
        Describe()
        d:Refresh()
        Start()
        d:Play(d.playing)
    end)
    page:SetScript("OnEvent",function(_,event)
        if page:IsVisible() and (event~="PLAYER_REGEN_ENABLED" or d.mode=="anchors") then d:Refresh() end
    end)
    for _,event in ipairs({"DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","PLAYER_REGEN_ENABLED"}) do page:RegisterEvent(event) end
    R.Experience.OnChange(function() if page:IsVisible() then d:Refresh() end end)
    d:Action("replay")
    return page:GetHeight()
end
