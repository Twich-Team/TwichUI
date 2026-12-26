-- Only synthetic timers enter the preview. All three columns share a spell
-- state and an ambient time, with no saved choice or live aura binding.
local R=TwichUI
local C,A,P=R.DesignComponents,R.AuraweaveAppearance,R.AuraweavePainted
local Review={}
R.TestLab.AuraComparison=Review

local columns={
    {"contained","A   Contained Energy","Fixed track and soft light"},
    {"living","B   Living Edge","Short fade and school accents"},
    {"ethereal","C   Ethereal","Borderless with a longer fade"},
}
-- Board names, duration, stagger. One refresh per lifetime, then a clear
-- interval between expiration and the next application.
local spells={
    {"Holy Blessing",12,0}, {"Shadow Veil",14,18}, {"Flamebrand",9,4},
    {"Frostward",16,5}, {"Verdant Gift",18,15}, {"Arcane Flow",11,2},
    {"Blood Pact",10,14}, {"Venom Mist",13,7},
}
local restored=.62
local function Phase(spell,elapsed)
    local duration=spell[2]
    local refresh=duration*restored
    local t=(elapsed+spell[3])%(duration+refresh+.65)
    local renewed=t>=refresh
    local age=renewed and t-refresh or t
    return duration-age,age,renewed
end

function Review.Build(ctx,page)
    local motion=R.Experience.Motion
    local d={page=page,rows={},playing=true,above=true,elapsed=0,ambient=0,tint="FF71B9FF"}
    Review.demo=d
    local function Place(item,x,y)
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT",page,"TOPLEFT",x,-y)
        return item
    end
    local function Text(label,role,x,y)
        return Place(C.Text(ctx,page,role,label),x,y)
    end
    Text("Auraweave","sectionTitle",0,0)
    local readout=Text("","supporting",0,36)
    local event=Text("","body",0,0)
    local scenes={bright=[[media\reminders\preview-landscape.blp]],dark=[[media\adventure\scene-camp.blp]]}
    local backdrop=page:CreateTexture(nil,"BACKGROUND")
    local background
    backdrop:Hide()
    function d:Scene(key)
        self.scene=key
        background:SetValue(key)
        if not scenes[key] then backdrop:Hide(); return end
        backdrop:SetTexture(R.PATH..scenes[key])
        local span=math.min(1,backdrop:GetHeight()/backdrop:GetWidth()*(key=="dark" and 2 or 1))
        local top=math.min(1-span,key=="bright" and .08 or .26)
        backdrop:SetTexCoord(0,1,top,top+span)
        backdrop:Show()
    end
    background=C.Dropdown(ctx,page,156,{{label="Studio",value="studio"},{label="Bright scene",value="bright"},
        {label="Dark scene",value="dark"}},"studio",function(value) d:Scene(value) end)
    local headings={}
    for i,col in ipairs(columns) do
        headings[i]={Text(col[2],"sectionTitle",0,0),Text(col[3],"supporting",0,0)}
    end

    local function Bind(row,index)
        local data=R.TestLab.LivingInterface.Samples[index]
        local name,icon,polarity=data[1],data[2],data[3]
        row.fade,row.tenth=nil,nil
        for j,col in ipairs(columns) do
            local style=R.AuraweaveMedia.CustomStyle(R.AuraweaveConfig.DEFAULTS,
                {theme="painted"..name:lower(),tinted=row.tinted,color=d.tint})
            style.previewTreatment=col[1]
            style.stacks,style.fontOutline=false,"outline"
            style.reducedMotion=R.AuraweaveConfig.Get("reducedMotion",polarity)
            style.motionIntensity,style.fillOpacity=65,95
            style.border,style.backgroundOpacity=j~=3,j~=3 and 45 or 0
            if col[1]=="living" then style.track,style.backgroundOpacity="graphite",63 end
            style.borderColor="99"..style.borderColor:sub(3)
            local q=row[j]
            if q then A.RestylePreview(q,d.width,style,polarity)
            else
                q=A.Create(C.Frame(ctx,"Frame",page),d.width,style,polarity,"preview")
                row[j]=q
                q.icon:SetTexture("Interface\\Icons\\"..icon)
                q.name:SetText(spells[index][1])
                q.bar:SetMinMaxValues(0,1)
            end
            if d.above then
                -- Board layout uses the real text slots, clear of the paint.
                q.name:ClearAllPoints()
                q.time:ClearAllPoints()
                q.name:SetPoint("BOTTOMLEFT",q.bar,"TOPLEFT",1,0)
                q.time:SetPoint("BOTTOMRIGHT",q.bar,"TOPRIGHT",-1,0)
            end
            Place(q.parent,(j-1)*d.step,row.y)
        end
    end

    local function Rebind()
        for i,row in ipairs(d.rows) do Bind(row,i) end
        d.policy=R.Experience.Resolve("auraweave")
    end
    local lastMessage,lastTenth
    function d:Draw()
        if self.policy~=R.Experience.Resolve("auraweave") then Rebind() end
        local latest,message=1,nil
        for i,spec in ipairs(spells) do
            local left,age,renewed=Phase(spec,self.elapsed)
            local row=self.rows[i]
            local tenth=math.ceil(left*10-1e-7)
            local changed=tenth~=row.tenth
            local label=changed and left>0 and ("%.1fs"):format(math.max(1,tenth)/10)
            local visibilityChanged=row.fade==nil or (row.left>0)~=(left>0)
            row.left,row.tenth,row.age,row.renewed=left,tenth,age,renewed
            local since=left<=0 and -left or age
            if since<latest then
                latest=since
                message=spec[1]..(left<=0 and " expired" or renewed and " refreshed" or " applied")
            end
            local fade=math.min(1,math.max(0,left/.28))
            if not renewed then fade=math.min(fade,age/.14) end
            for j,q in ipairs(row) do
                if visibilityChanged then q.parent:SetShown(left>0) end
                if left>0 then
                    if row.fade~=fade then
                        if columns[j][1]=="living" then
                            -- Retire the text and track gently, but keep the
                            -- remaining material readable up to expiration.
                            local exit=math.min(1,left/.12)
                            local alpha=exit*exit*(3-2*exit)
                            q.parent:SetAlpha(renewed and 1 or fade)
                            q.icon:SetAlpha(alpha)
                            q.top:SetAlpha(alpha)
                            q.track:SetAlpha(q.paint.backgroundOpacity*alpha)
                        else q.parent:SetAlpha(fade) end
                    end
                    if changed then q.time:SetText(label) end
                    A.SetPreviewValue(q,left/spec[2])
                    P.Inspect(q,self.ambient+i*.73,age,renewed and restored,1/spec[2])
                end
            end
            row.fade=fade
        end
        -- Keep the previous event visible between transitions.
        if message and lastMessage~=message then event:SetText(message); lastMessage=message end
        local tenth=math.floor(self.elapsed*10+1e-7)
        if lastTenth~=tenth then
            lastTenth=tenth
            readout:SetText(("%d × 18   ·   1× speed   ·   %.1fs"):format(self.width,tenth/10))
        end
    end

    local function Advance(_,dt)
        d.ambient=d.ambient+dt
        d.elapsed=d.elapsed+dt
        d:Draw()
    end
    function d:Play(on)
        self.playing=on
        self.play:SetEnabled(not on)
        self.pause:SetEnabled(on)
        if on and page:IsVisible() then motion.Clock(page,"aura-comparison",Advance)
        else motion.Cancel(page,"aura-comparison") end
    end
    function d:Replay()
        self.ambient,self.elapsed=0,0
        self:Draw()
        self:Play(true)
    end
    d.play=C.Button(ctx,page,"Play",78,"secondary",function() d:Play(true) end)
    d.pause=C.Button(ctx,page,"Pause",78,"secondary",function() d:Play(false) end)
    d.replay=C.Button(ctx,page,"Replay",82,"secondary",function() d:Replay() end)
    local function Tint(r,g,b,a)
        local function Byte(v) return math.floor(v*255+.5) end
        local tint=("%02X%02X%02X%02X"):format(Byte(a),Byte(r),Byte(g),Byte(b))
        if tint==d.tint then return end
        d.tint=tint
        if d.rows[8].tinted then Bind(d.rows[8],8); d:Draw() end
    end
    local tint=C.Check(ctx,page,"Recolor Venom Mist",false,function(on)
        d.rows[8].tinted=on
        Bind(d.rows[8],8)
        d:Draw()
        d.picker:SetEnabled(on)
    end,false,{plain=true})
    d.picker=C.ColorPicker(ctx,page,166,{value={R.AuraweaveMedia.Color(d.tint)},alpha=true,preview=Tint,commit=Tint})
    d.picker:SetEnabled(false)
    d.tintToggle=tint
    local labels=C.Check(ctx,page,"Text above bars",true,function(on)
        d.above=on
        Rebind()
        d:Draw()
    end,false,{plain=true})
    labels:SetWidth(172)
    tint:SetWidth(200)
    d.labels=labels
    local previous
    local function Layout()
        local available=math.floor(page:GetWidth())
        if available==previous then return end
        previous=available
        d.width=math.max(100,math.min(240,math.floor((available-24)/3)))
        d.step=math.floor((available-d.width)/2)
        local compact=available<770
        local y=compact and 114 or 76
        if available<430 then y=y+38 end
        local x=compact and 0 or available-254
        local controlsY=compact and 64 or 0
        Place(d.play,x,controlsY); Place(d.pause,x+86,controlsY); Place(d.replay,x+172,controlsY)
        Place(background,available-156-(compact and 0 or 268),available<430 and 101 or controlsY)
        Place(backdrop,0,y+63)
        backdrop:SetSize(available,350)
        d:Scene(d.scene or "studio")
        for j,head in ipairs(headings) do
            local offset=(j-1)*d.step
            Place(head[1],offset,y)
            Place(head[2],offset,y+31)
            head[1]:SetText(d.width<190 and string.char(64+j) or columns[j][2])
            head[2]:SetText(d.width<190 and columns[j][2]:sub(5) or columns[j][3])
            for _,label in ipairs(head) do label:SetWidth(d.width); label:SetWordWrap(false) end
        end
        for i=1,#spells do
            local row=d.rows[i] or {}
            d.rows[i]=row
            row.y=y+85+(i-1)*43
            Bind(row,i)
        end
        local bottom=y+434
        Place(event,0,bottom+6)
        local line=compact and bottom+40 or bottom
        Place(labels,math.max(0,available-560),line)
        if available<560 then line=line+36 end
        Place(tint,math.max(0,available-375),line)
        Place(d.picker,available-166,line)
        d.policy=R.Experience.Resolve("auraweave")
        lastTenth=nil
        d:Draw()
        d.height=line+50
        page:SetHeight(d.height)
    end
    Layout()
    page:HookScript("OnSizeChanged",Layout)
    page:HookScript("OnHide",function() motion.Cancel(page,"aura-comparison") end)
    R.Experience.OnChange(function() if page:IsVisible() then d:Draw() end end)
    page:HookScript("OnShow",function() d:Draw(); d:Play(d.playing) end)
    d:Play(true)
    return d.height
end
