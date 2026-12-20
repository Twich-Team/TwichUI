-- Isolated Studio samples. No units, native aura objects or protected values enter here.
local R = TwichUI
local P = { MAX_ROWS=6, LENGTH=24, HEIGHT=470 }
R.AuraweavePreview = P
local catalog={
    enemy={
        {"Shadow Word: Pain","Spell_Shadow_ShadowWordPain","harmful",18},
        {"Immolate","Spell_Fire_Immolation","harmful",15},
        {"Serpent Sting","Ability_Hunter_Quickshot","harmful",12},
        {"Corruption","Spell_Shadow_AbominationExplosion","harmful",18},
    },
    friendly={
        {"Renew","Spell_Holy_Renew","helpful",15},
        {"Rejuvenation","Spell_Nature_Rejuvenation","helpful",12},
        {"Regrowth","Spell_Nature_ResistNature","helpful",21},
        {"Lifebloom","INV_Misc_Herb_Felblossom","helpful",7},
    },
}
catalog.demo={catalog.enemy[1],catalog.enemy[2],catalog.friendly[1],catalog.friendly[2],catalog.enemy[3],catalog.friendly[3]}
-- Prefix once, not on every animation tick.
for _,list in pairs(catalog) do
    for _,s in ipairs(list) do if not s[5] then s[5]="Interface\\Icons\\"..s[2] end end
end
local function Clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
local function Number(n) return type(n)=="number" and n==n and n>-math.huge and n<math.huge end
function P.New()
    local m={scenario="enemy",count=3,elapsed=0,playing=false,revision=0,
        offsets={},stacks={},seeds={},cues={},cueTimes={},slots={},buffer={}}
    for i=1,P.MAX_ROWS do m.slots[i]={slot=i} end
    local function Reset(self)
        for i=1,P.MAX_ROWS do
            self.offsets[i],self.stacks[i],self.seeds[i],self.cues[i],self.cueTimes[i]=nil,nil,nil,nil,nil
        end
    end
    function m:Replay(play)
        self.elapsed,self.playing=0,play==true; Reset(self); self.revision=self.revision+1
    end
    function m:Scenario(id)
        if id=="mixed" then id="demo" end
        if not catalog[id] then return false end
        self.scenario=id; self:Replay(false); return true
    end
    function m:Count(n)
        if not Number(n) then return false end
        self.count=Clamp(math.floor(n),1,P.MAX_ROWS); self.revision=self.revision+1; return true
    end
    function m:Scrub(n)
        if not Number(n) then return false end
        self.elapsed,self.playing=Clamp(n,0,P.LENGTH),false; Reset(self)
        self.revision=self.revision+1; return true
    end
    function m:Advance(dt)
        if not self.playing or not Number(dt) or dt<=0 then return false end
        self.elapsed=math.min(P.LENGTH,self.elapsed+dt)
        if self.elapsed>=P.LENGTH then self.playing=false end
        return true
    end
    function m:FillRows(out)
        out=out or self.buffer
        local list=catalog[self.scenario]
        for i=1,self.count do
            local seed=self.seeds[i] or i
            local idx=(seed-1)%#list+1
            local t=math.max(0,self.elapsed+(self.offsets[i] or (i-1)*2))
            local original=list[idx]
            -- A short empty interval makes expiration/removal visible before the next sample.
            while t>=original[4]+.45 do
                t=t-original[4]-.45; idx=idx%#list+1; original=list[idx]
            end
            local s=self.slots[i]
            s.name,s.icon,s.polarity,s.duration=original[1],original[5],original[3],original[4]
            s.remaining=math.max(0,s.duration-t); s.fraction=s.remaining/s.duration
            s.stacks=self.stacks[i] or (original[1]=="Lifebloom" and 3 or 1)
            s.source,s.expired=idx,t>=s.duration
            s.cue,s.cueAge="active",math.huge
            if s.remaining>0 and s.remaining<=3 then s.cue,s.cueAge="expire",3-s.remaining end
            if t<.65 then s.cue,s.cueAge="apply",t end
            local stamp=self.cueTimes[i]
            if stamp and self.elapsed-stamp<.65 then s.cue,s.cueAge=self.cues[i],self.elapsed-stamp end
        end
        if self.scenario=="demo" then
            -- Stable partition of the existing records, not a sort or a cloned row list.
            -- Keep the native group order even as simulated replacement changes polarity.
            local nextRow=1
            for group=1,2 do
                local polarity=group==1 and "harmful" or "helpful"
                for i=1,self.count do
                    local s=self.slots[i]
                    if s.polarity==polarity then out[nextRow]=s; nextRow=nextRow+1 end
                end
            end
        else
            for i=1,self.count do out[i]=self.slots[i] end
        end
        for i=self.count+1,P.MAX_ROWS do out[i]=nil end
        return out
    end
    function m:Rows() return self:FillRows(self.buffer) end
    function m:Event(event)
        if event~="apply" and event~="refresh" and event~="stacks" and event~="expire" then return false end
        local i=1
        if event=="apply" then
            i=math.min(self.count+1,P.MAX_ROWS); self.count=i
            self.seeds[i]=i; self.offsets[i]=-self.elapsed; self.stacks[i]=nil
        elseif event=="stacks" then
            local current=self:Rows()[1]
            i=current.slot; self.stacks[i]=(current.stacks%5)+1
        else
            local current=self:Rows()[1]
            i=current.slot; self.seeds[i]=current.source
            self.offsets[i]=(event=="expire" and math.max(0,current.duration-1.8) or 0)-self.elapsed
        end
        self.cues[i],self.cueTimes[i]=event,self.elapsed
        self.revision=self.revision+1; return true
    end
    return m
end
function P.Reduced(style)
    local motion=R.SettingsWidgets and R.SettingsWidgets.Motion
    return style.reducedMotion or (motion and motion.Enabled and not motion.Enabled()) or false
end
local active,pooled=nil,0
function P.PooledRows() return pooled end
if R.Perf and R.Perf.Gauge then
    R.Perf.Gauge("auraweave.previewRows",{label="Studio sample rows",kind="pool",unit="count",group="auraweave",read=P.PooledRows})
end
local ALIASES={text="name",time="duration",track="background"}
local HIT_KEYS={icon="icon",name="name",time="duration",stacks="stacks",fill="fill",track="background",border="border"}
local function HexColor(hex,fallback)
    if type(hex)~="string" or #hex~=8 or not hex:match("^%x+$") then hex=fallback end
    return tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255,
        tonumber(hex:sub(7,8),16)/255,tonumber(hex:sub(1,2),16)/255
end
local function Duration(remaining,mode)
    if mode=="decimal" and remaining<10 then return ("%.1fs"):format(remaining) end
    if mode=="twoUnits" and remaining>=60 then return ("%dm %ds"):format(math.floor(remaining/60),math.ceil(remaining%60)) end
    return ("%ds"):format(math.ceil(remaining))
end
function P.Create(parent,onSelect,options)
    local G,M,C=R.SettingsWidgets,R.SettingsMaterial,R.AuraweaveConfig
    local A,E=R.AuraweaveAppearance,R.AuraweaveEffects
    local canvasOnly=options and options.canvasOnly
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(640,canvasOnly and 340 or P.HEIGHT)
    local m,rows,styles,samples=P.New(),{},{},{}
    local dirty,drawing,stepElapsed,zoom,selected=true,false,0,"fit","bars"
    local cachedWidth,cachedHeight=0,0
    local Draw,Schedule,Arrange
    f.model,f.rows=m,rows
    f.transport=options and options.onTransport
    local function Text(host,role,value)
        local t=G.Text(host,role); t:SetText(value); return t
    end
    local function Tip(host,title,body) if M and M.ContextTip then M.ContextTip(host,title,body) end end
    local function Button(label,width,action) return G.Button(f,label,width,"secondary",action) end
    local function Pick(width,choices,fn)
        local b=G.Dropdown(f,width,fn); local opts={}
        for _,c in ipairs(choices) do opts[#opts+1]={value=c[1],label=c[2]} end
        b:SetChoices(opts); return b
    end
    local canvas=CreateFrame("Frame",nil,f,"BackdropTemplate")
    -- The existing quiet viewport face keeps the ink clear of competing leather grain.
    if M and M.Slice then M.Slice(canvas,"quiet-viewport","BACKGROUND",0) else G.Well(canvas) end
    canvas:SetClipsChildren(true); f.canvas=canvas
    local caption=Text(canvas,"meta","SIMULATED · Enemy target")
    caption:SetPoint("TOPLEFT",12,-10); f.caption=caption
    local scene=CreateFrame("Frame",nil,canvas); f.scene=scene
    local target=CreateFrame("Frame",nil,scene,"BackdropTemplate")
    G.Surface(target,G.pal.well,1,G.pal.bronze or G.pal.teal,1)
    target:SetSize(240,46); f.target=target
    local targetMaterial=target:CreateTexture(nil,"BACKGROUND")
    targetMaterial:SetAllPoints(); targetMaterial:SetTexture(R.PATH..[[media\auraweave\track\charcoal.tga]])
    local portrait=target:CreateTexture(nil,"ARTWORK"); portrait:SetPoint("TOPLEFT",3,-3); portrait:SetSize(40,40)
    portrait:SetTexCoord(.08,.92,.08,.92)
    local targetName=Text(target,"meta","Ragefire Trogg"); targetName:SetPoint("TOPLEFT",48,-4); targetName:SetWidth(154)
    targetName:SetJustifyH("LEFT")
    local targetLevel=Text(target,"meta","18"); targetLevel:SetPoint("TOPRIGHT",-5,-4)
    local health=CreateFrame("StatusBar",nil,target); health:SetPoint("TOPLEFT",48,-20); health:SetSize(186,12)
    health:SetStatusBarTexture(R.PATH..[[media\auraweave\fill\minimal.tga]])
    health:SetMinMaxValues(0,100); health:SetValue(73)
    local healthTrack=health:CreateTexture(nil,"BACKGROUND"); healthTrack:SetAllPoints(); healthTrack:SetColorTexture(.09,.07,.06,1)
    local healthValue=Text(health,"meta","73%"); healthValue:SetPoint("CENTER"); healthValue:SetTextColor(.96,.94,.88,1)
    local power=CreateFrame("StatusBar",nil,target); power:SetPoint("TOPLEFT",48,-35); power:SetSize(186,5)
    power:SetStatusBarTexture(R.PATH..[[media\auraweave\fill\minimal.tga]])
    power:SetMinMaxValues(0,100); power:SetValue(60); power:SetStatusBarColor(.21,.39,.66,1)
    local powerTrack=power:CreateTexture(nil,"BACKGROUND"); powerTrack:SetAllPoints(); powerTrack:SetColorTexture(.06,.065,.09,1)
    local stack=CreateFrame("Frame",nil,scene); f.stack=stack
    local outline=CreateFrame("Frame",nil,stack,"BackdropTemplate")
    G.Surface(outline,G.pal.well,0,G.pal.teal,1); outline:Hide(); f.outline=outline
    if not canvasOnly then
        f.scenario=Pick(126,{{"enemy","Enemy"},{"friendly","Friendly"},{"demo","Mixed"}},function(v) m:Scenario(v); f:Invalidate() end)
        f.play=Button("Play",66,function()
            if m.elapsed>=P.LENGTH then m:Replay(true) else m.playing=not m.playing end; f:Invalidate()
        end)
        f.replay=Button("Replay",74,function() m:Replay(true); f:Invalidate() end)
        f.count=Pick(98,{{1,"1 sample"},{2,"2 samples"},{3,"3 samples"},{4,"4 samples"},{5,"5 samples"},{6,"6 samples"}},function(v) m:Count(v); f:Invalidate() end)
        f.zoom=Pick(124,{{"fit","Fit"},{1,"Actual size"},{1.5,"Zoom 1.5x"},{2,"Zoom 2x"}},function(v) f:SetZoom(v) end)
        f.scrub=G.Slider(f,160,function(v) m:Scrub(v); f:Invalidate() end); f.scrub:SetRange(0,P.LENGTH,1)
        Tip(f.scrub,"Preview time","Scrub the isolated 24-second example. No gameplay data is read.")
        f.apply=Button("Apply",72,function() m:Event("apply"); f:Invalidate() end)
        f.refresh=Button("Refresh",76,function() m:Event("refresh"); f:Invalidate() end)
        f.stacks=Button("+ Stack",76,function() m:Event("stacks"); f:Invalidate() end)
        f.expire=Button("Expire",72,function() m:Event("expire"); f:Invalidate() end)
        f.geometry=Text(f,"meta","")
        f.note=Text(f,"meta","Select a part in the preview or use the inspector selector.")
    end
    local function Select(part,row,hit)
        selected=ALIASES[part] or part; f.selectedHit,f.selectedRow=hit,row
        if onSelect then onSelect(selected) end
        f:Invalidate()
    end
    local function Hit(row,part,title)
        local hit=CreateFrame("Button",nil,row.frame)
        hit:SetFrameLevel(row.frame:GetFrameLevel()+5)
        hit:SetScript("OnClick",function() Select(part,row,hit) end)
        Tip(hit,title,"Select "..title:lower()..". Your editing scope stays unchanged.")
        return hit
    end
    local function BuildRows()
        if #rows>0 then return true end
        A,E=R.AuraweaveAppearance,R.AuraweaveEffects
        if not A or not A.Create or not A.Apply then return false end
        for i=1,P.MAX_ROWS do
            local row={frame=CreateFrame("Frame",nil,stack),hits={}}
            row.regions=A.Create(row.frame,240,styles.harmful,"harmful","preview")
            row.regions.preview=true
            if E then E.Create(row.regions,240,styles.harmful,"harmful") end
            for zone,part in pairs(HIT_KEYS) do row.hits[zone]=Hit(row,part,part:sub(1,1):upper()..part:sub(2)) end
            row.hits.bars=row.hits.track
            rows[i]=row; pooled=pooled+1
        end
        return true
    end
    local function Point(control,x,y,width)
        control:ClearAllPoints(); control:SetPoint("TOPLEFT",x,-y)
        if width then control:SetWidth(width) end
    end
    Arrange=function()
        local width,height=math.max(260,f:GetWidth()),math.max(160,f:GetHeight())
        if width==cachedWidth and height==cachedHeight then return end
        cachedWidth,cachedHeight=width,height
        canvas:ClearAllPoints()
        if canvasOnly then
            canvas:SetPoint("TOPLEFT",0,0); canvas:SetPoint("BOTTOMRIGHT",0,0)
        else
            local narrow=width<570
            Point(f.scenario,4,2); Point(f.play,138,2); Point(f.replay,212,2)
            Point(f.count,narrow and 4 or 294,narrow and 34 or 2)
            Point(f.zoom,narrow and 110 or 400,narrow and 34 or 2)
            local top=narrow and 70 or 38
            canvas:SetPoint("TOPLEFT",4,-top); canvas:SetPoint("TOPRIGHT",-4,-top)
            canvas:SetHeight(math.max(168,height-top-104))
            local y=height-92
            Point(f.scrub,4,y,math.max(100,width-332))
            local x=math.max(108,width-320)
            Point(f.apply,x,y); Point(f.refresh,x+78,y); Point(f.stacks,x+160,y); Point(f.expire,x+242,y)
            if width<460 then
                Point(f.scrub,4,height-124,math.max(100,width-8)); y=height-92
                Point(f.apply,4,y); Point(f.refresh,82,y); Point(f.stacks,164,y); Point(f.expire,246,y)
                canvas:SetHeight(math.max(100,height-top-134))
            end
            Point(f.geometry,8,height-44,width-16); Point(f.note,8,height-24,width-16)
        end
    end
    local function Target(scenario,cropped)
        local friendly=scenario=="friendly"
        portrait:SetTexture("Interface\\Icons\\"..(friendly and "Spell_Nature_Rejuvenation" or "Ability_Warrior_OffensiveStance"))
        targetName:SetText(friendly and "Elowen" or (scenario=="demo" and "Training target" or "Ragefire Trogg"))
        targetLevel:SetText(friendly and "60" or "18")
        health:SetStatusBarColor(friendly and .26 or .53,friendly and .46 or .20,.16,1)
        local hint=cropped and "\ncropped view; choose Fit" or ""
        caption:SetText("SIMULATED · "..(friendly and "Friendly" or (scenario=="demo" and "Mixed" or "Enemy")).." target"..hint)
    end
    local function Layout()
        Arrange()
        styles.helpful,styles.harmful=C.Snapshot("helpful"),C.Snapshot("harmful")
        if not BuildRows() then return false end
        local w=C.Get("matchWidth") and 240 or C.Get("width")
        local h,lastPolarity,lastStyle=0,nil,nil
        for _,s in ipairs(samples) do
            if not s.expired then
                local st=styles[s.polarity]
                if lastStyle then
                    h=h+(s.polarity~=lastPolarity and (st.groupSpacing or 4) or lastStyle.spacing)
                end
                h=h+st.height; lastPolarity,lastStyle=s.polarity,st
            end
        end
        local px,py=Clamp(C.Get("x") or 0,-120,120),Clamp(C.Get("y") or 6,-100,100)
        local up=C.Get("grow")~="down"
        local configuredScale=(C.Get("scale") or 100)/100
        local logicalWidth=math.max(240,w*configuredScale+math.abs(px))
        local logicalHeight=h*configuredScale+46+28+math.abs(py)
        local availableW=math.max(80,canvas:GetWidth()-40)
        local canvasHeight=canvas:GetHeight()
        -- Compact canvases reserve 32px; grow toward 64px without a resize zoom jump.
        local verticalPadding=32+Clamp(canvasHeight-210,0,32)
        local availableH=math.max(80,canvasHeight-verticalPadding)
        local fit=math.min(2,availableW/logicalWidth,availableH/logicalHeight)
        local scale=zoom=="fit" and fit or zoom
        scene:ClearAllPoints(); scene:SetPoint("CENTER",canvas,"CENTER",0,-4)
        scene:SetSize(logicalWidth,logicalHeight); scene:SetScale(scale)
        -- All positions below are known design/synthetic dimensions, never native geometry.
        target:ClearAllPoints(); target:SetPoint("TOP",scene,"TOP",-px/2,up and -(h*configuredScale+math.max(0,py)+8) or -8)
        stack:ClearAllPoints()
        if up then stack:SetPoint("BOTTOM",target,"TOP",px,py)
        else stack:SetPoint("TOP",target,"BOTTOM",px,py) end
        stack:SetSize(w,h); stack:SetScale(configuredScale)
        if not canvasOnly then
            f.scenario:SetValue(m.scenario,m.scenario=="demo" and "Mixed" or (m.scenario=="enemy" and "Enemy" or "Friendly"))
            f.count:SetValue(m.count,m.count.." sample"..(m.count==1 and "" or "s"))
            f.zoom:SetValue(zoom,zoom=="fit" and "Fit" or (zoom==1 and "Actual size" or ("Zoom "..zoom.."x")))
            f.geometry:SetText(("%d × %d px · %.2fx view · target-relative placement"):format(w,h,scale))
        end
        Target(m.scenario,zoom~="fit" and scale>fit)
        local y=0; lastPolarity,lastStyle=nil,nil
        for i,row in ipairs(rows) do
            local s=samples[i]
            row.inUse=s~=nil
            if s then
                local st=styles[s.polarity]
                if not s.expired and lastStyle then
                    y=y+(s.polarity~=lastPolarity and (st.groupSpacing or 4) or lastStyle.spacing)
                end
                row.expired=s.expired
                local point=up and "BOTTOMLEFT" or "TOPLEFT"
                row.frame:ClearAllPoints(); row.frame:SetPoint(point,stack,point,0,up and y or -y)
                row.frame:SetSize(w,st.height)
                A.Apply(row.regions,w,st,s.polarity)
                if E then E.Create(row.regions,w,st,s.polarity) end
                row.style,row.polarity,row.geometry=st,s.polarity,row.regions.geometry
                row.reduced=P.Reduced(st)
                row.decorative=not s.expired and E and E.Enabled(st,row.reduced) or false
                local base=st.durationStyle and st.durationFontColor or st.fontColor
                row.tr,row.tg,row.tb,row.ta=HexColor(base,"FFF5F0E0")
                row.lr,row.lg,row.lb,row.la=HexColor(st.lowTimeColor,"FFE8C88F")
                for zone,part in pairs(HIT_KEYS) do
                    local hit=row.hits[zone]
                    local z=row.geometry.zones[zone]
                    hit:ClearAllPoints()
                    if zone=="border" then
                        hit:SetPoint("BOTTOMLEFT",row.frame,"BOTTOMLEFT",row.geometry.barX,0)
                        hit:SetSize(row.geometry.barWidth,3); hit:SetShown(st.border==true)
                    elseif z then
                        hit:SetPoint("TOPLEFT",z.x,-z.y); hit:SetSize(math.max(1,z.w),z.h); hit:SetShown(z.shown)
                    end
                    local level=zone=="track" and 1 or (zone=="fill" and 2 or (zone=="border" and 3 or 6))
                    hit:SetFrameLevel(row.frame:GetFrameLevel()+level)
                end
                if not s.expired then y=y+st.height; lastPolarity,lastStyle=s.polarity,st end
            elseif E then E.Stop(row.regions) end
        end
        return true
    end
    local function Selection()
        local row=f.selectedRow or rows[1]
        local key=selected=="duration" and "time" or (selected=="background" and "track" or selected)
        local hit=row and row.hits[key]
        if selected=="bars" or selected=="motion" then hit=row and row.frame end
        if row and row.frame:IsShown() and hit and hit:IsShown() then
            outline:ClearAllPoints(); outline:SetPoint("TOPLEFT",hit,"TOPLEFT",-1,1)
            outline:SetPoint("BOTTOMRIGHT",hit,"BOTTOMRIGHT",1,-1)
            outline:SetFrameLevel(row.frame:GetFrameLevel()+9); outline:Show()
        else outline:Hide() end
    end
    Draw=function(full)
        if drawing then return end
        drawing=true
        m:FillRows(samples)
        -- Sample polarity changes at a deterministic simulated replacement, requiring a new style.
        if not full then
            for i,s in ipairs(samples) do if not rows[i] or rows[i].polarity~=s.polarity or rows[i].expired~=s.expired then full=true; break end end
        end
        if full and not Layout() then drawing=false; return end
        for i,row in ipairs(rows) do
            local s=samples[i]
            row.frame:SetShown(s~=nil and not s.expired)
            if s and not s.expired then
                local reg,st=row.regions,row.style
                reg.bar:SetMinMaxValues(0,1); reg.bar:SetValue(s.fraction)
                if row.icon~=s.icon then reg.icon:SetTexture(s.icon); row.icon=s.icon end
                if row.name~=s.name then reg.name:SetText(s.name); row.name=s.name end
                local time=Duration(s.remaining,st.durationFormat)
                if row.time~=time then reg.time:SetText(time); row.time=time end
                if row.stackCount~=s.stacks then reg.stacks:SetText(s.stacks>1 and tostring(s.stacks) or ""); row.stackCount=s.stacks end
                local threshold=st.warningSeconds or 3
                local blend=st.lowTimeColorEnabled~=false and threshold>0 and 1-Clamp(s.remaining/threshold,0,1) or 0
                if row.lowBlend~=blend or full then
                    -- Match the native linear RemainingDuration curve using known samples only.
                    reg.time:SetTextColor(row.tr+(row.lr-row.tr)*blend,row.tg+(row.lg-row.tg)*blend,
                        row.tb+(row.lb-row.tb)*blend,row.ta+(row.la-row.ta)*blend)
                    row.lowBlend=blend
                end
                -- Full-width typography/track stays legible in the depleted portion.
                local z=row.geometry.zones.fill
                local fillHit=row.hits.fill
                fillHit:ClearAllPoints()
                fillHit:SetPoint("TOPLEFT",z.x+(st.fillDirection=="reverse" and z.w*(1-s.fraction) or 0),-z.y)
                fillHit:SetSize(math.max(.001,z.w*s.fraction),z.h); fillHit:SetShown(s.fraction>0)
                if row.decorative then E.Update(reg,s,m.elapsed) end
            end
        end
        if not canvasOnly then
            if full or f.displayPlaying~=m.playing then
                f.play:SetText(m.playing and "Pause" or "Play"); f.displayPlaying=m.playing
            end
            local scrubSecond=math.floor(m.elapsed)
            if full or f.scrubSecond~=scrubSecond then f.scrub:SetValue(scrubSecond); f.scrubSecond=scrubSecond end
        end
        local second=math.floor(m.elapsed)
        if f.transport and (full or f.reportedSecond~=second or f.reportedPlaying~=m.playing) then
            f.reportedSecond,f.reportedPlaying=second,m.playing
            f.transport(m.elapsed,m.playing)
        end
        Selection(); drawing=false
    end
    local function Tick(_,dt)
        stepElapsed=stepElapsed+dt
        if stepElapsed<.033 then return end
        local step=math.min(.25,stepElapsed); stepElapsed=0
        m:Advance(step)
        if R.Perf and R.Perf.Call then R.Perf.Call("auraweave.preview",Draw,dirty) else Draw(dirty) end
        dirty=false
        if not m.playing then f:SetScript("OnUpdate",nil) end
    end
    Schedule=function()
        if f:IsVisible() and m.playing and not f:GetScript("OnUpdate") then f:SetScript("OnUpdate",Tick) end
        if not m.playing then f:SetScript("OnUpdate",nil) end
    end
    function f:Invalidate()
        dirty=true
        if self:IsVisible() and not drawing then Draw(true); dirty=false; Schedule() end
    end
    function f:Refresh() self:Invalidate() end
    function f:SetTransportCallback(fn)
        if fn~=nil and type(fn)~="function" then return false end
        self.transport=fn
        self.reportedSecond,self.reportedPlaying=math.floor(m.elapsed),m.playing
        if fn then fn(m.elapsed,m.playing) end
        return true
    end
    function f:SetZoom(value)
        if value~="fit" and value~=1 and value~=1.5 and value~=2 then return false end
        zoom=value; self:Invalidate(); return true
    end
    function f:SetCanvasHeight(height)
        if not Number(height) then return false end
        self:SetHeight(math.max(160,height)); self:Invalidate(); return true
    end
    function f:Select(part)
        selected=ALIASES[part] or part; self.selectedHit=nil; self:Invalidate()
    end
    function f:Stop()
        m.playing=false; stepElapsed=0; self:SetScript("OnUpdate",nil); self.selectedHit=nil; outline:Hide()
        if E then for _,row in ipairs(rows) do E.Stop(row.regions) end end
        if self.transport then self.transport(m.elapsed,false); self.reportedPlaying=false end
    end
    f:SetScript("OnShow",function() f:Invalidate() end)
    f:SetScript("OnHide",function() f:Stop() end)
    f:SetScript("OnSizeChanged",function() f:Invalidate() end)
    f:Invalidate(); active=f; return f
end
function P.Stop() if active then active:Stop() end end
