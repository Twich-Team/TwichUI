-- Held samples and deterministic gameplay rehearsals on the production renderers.
local R = TwichUI
local Gallery, C = R.TestLab.LivingInterface, R.DesignComponents
local A, Media = R.AuraweaveAppearance, R.AuraweaveMedia
local samples = {
    -- name, client icon, polarity, fill, remaining, optional comparison
    {"Holy",   "Spell_Holy_PowerWordShield", "helpful", .76, "12.4s"},
    {"Shadow", "Spell_Shadow_ShadowBolt",    "harmful", .62, "8.7s"},
    {"Fire",   "Spell_Fire_FlameBolt",       "harmful", .71, "9.8s"},
    {"Frost",  "Spell_Frost_FrostBolt02",    "harmful", .80, "14.2s"},
    {"Nature", "Spell_Nature_Rejuvenation",  "helpful", .77, "18.6s"},
    {"Arcane", "Spell_Nature_StarFall",      "helpful", .68, "11.3s"},
    {"Blood",  "Ability_Rogue_Rupture",      "harmful", .59, "15.0s"},
    {"Poison", "Ability_Poisons",            "harmful", .61, "13.5s"},
    {"Holy",   "Spell_Holy_PowerWordShield", "helpful", .76, "12.4s", "legacy"},
    {"Poison", "Ability_Poisons",            "harmful", .61, "13.5s", "blue"},
}

Gallery.Samples=samples

local function Option(label, value) return {label=label,value=value} end
local function Sizes(label, ...)
    local out = {}
    for i, n in ipairs({...}) do out[i] = Option(label .. " " .. n,n) end
    return out
end

function Gallery.Review(ctx, page)
    local E = R.AuraweaveEffects
    local pose = {width=240, height=18, reverse=false, detail=false, cooldowns=true, scene="studio",
        moving=true, low=false, strength=70, speed=100, track=35, fill=95, magic=100, spread=18}
    local edgeControls={
        {"crestSize","Edge size"},{"crestIntensity","Edge light"},{"edgeParticles","Motes"},
        {"eventIntensity","Event light"},{"dissolveOpacity","Dissolve"},
    }
    local auraConfig=R.AuraweaveConfig
    pose.edgePreset=auraConfig.Get("edgePreset")
    for _,option in ipairs(edgeControls) do pose[option[1]]=auraConfig.Get(option[1]) end
    local controls={
        {"convergenceSize","NOW size"}, {"convergenceIntensity","NOW light"},
        {"orbitalMotion","Orbit speed"}, {"convergenceParticles","Spirals"}, {"convergenceRelease","Release"},
        {"rippleIntensity","Ripple"},{"idleIntensity","Empty rail"},{"timerGap","Timer gap"},
    }
    for _,choice in ipairs(controls) do pose[choice[1]]=R.TimeflowConfig.Get(choice[1]) end
    local layers, checks = {}, {}
    local focusLayers={{"core","Core"},{"arcs","Arcs"},{"haze","Glow"},{"infall","Infall"},{"feeds","Strands"}}
    local auraLayers={{"body","Body"},{"loop","Loop"},{"detailArt","Detail"},{"light","Light"},{"crest","Rim"},
        {"particle","Particles"}}
    local edgeLayers={{"mote1","Mote A"},{"mote2","Mote B"},{"events","Events"},{"apply","Application"},
        {"refresh","Refresh"},{"stack","Stack"},{"window","Ending"},{"dissolve","Dissolve"}}
    local railLayers = {{"woven","Weave"},{"silk","Silk"},{"secondary","Veil"},{"packets","Packets"},
        {"dust","Dust"},{"wake","Wake"},{"focus","NOW"},{"ready","Ready"}}
    local scenes = {bright=[[media\reminders\preview-landscape.blp]],dark=[[media\adventure\scene-camp.blp]]}
    local function Scene()
        local art = page:CreateTexture(nil,"BACKGROUND")
        art:Hide()
        return art
    end
    local auraScene, railScene = Scene(), Scene()
    local function Backdrop(art,x,y,width,height)
        if not scenes[pose.scene] then art:Hide(); return end
        art:ClearAllPoints()
        art:SetPoint("TOPLEFT",page,"TOPLEFT",x,-y)
        art:SetSize(width,height)
        art:SetTexture(R.PATH .. scenes[pose.scene])
        local span = math.min(1,height/width*(pose.scene=="dark" and 2 or 1))
        local top = pose.scene=="bright" and .08 or .26
        top = math.min(top,1-span)
        art:SetTexCoord(0,1,top,top+span)
        art:Show()
    end
    local rows, rails, choices = {}, {}, {}
    local function Place(region, x, y)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT",page,"TOPLEFT",x,-y)
        return region
    end
    local function Text(label, role, x, y)
        return Place(C.Text(ctx,page,role,label),x,y)
    end
    Text("Living Interface", "sectionTitle", 0, 0)
    local status=Text("","supporting",0,42)
    Text("Auraweave", "sectionTitle", 0, 91)
    local title = Text("Timeflow", "sectionTitle", 0, 0)
    local comparison = {Text("Original Holy","supporting",0,0), Text("Poison with blue tint","supporting",0,0)}
    for i, data in ipairs(samples) do
        rows[i] = {host=C.Frame(ctx,"Frame",page), label=Text(data[1],"body",0,0)}
    end
    for i, label in ipairs({"Painted Chronomancy","Quiet Forged"}) do
        local host = C.Frame(ctx,"Frame",page)
        local view = R.TimeflowView.New(host)
        view.frame:SetPoint("TOPLEFT",host,"TOPLEFT")
        rails[i] = {host=host, view=view, sample=R.TimeflowSample.New(view), label=Text(label,"supporting",0,0)}
    end

    local demo=R.TestLab.LivingSimulation.New(page,rows,rails,samples,pose)
    function Gallery.Density(dense)
        if dense then
            for i=1,8 do
                local id=i+10
                samples[id]=samples[i]
                rows[id]=rows[id] or {host=C.Frame(ctx,"Frame",page),label=Text(samples[i][1],"body",0,0)}
            end
        end
        demo:SetDensity(dense)
        choices.density:SetValue(dense)
        demo.redraw()
    end
    page.livingDemo=demo
    Gallery.Simulation=demo
    local function DrawBar(i, x, y)
        local data, row = samples[i], rows[i]
        local name, icon, polarity, fraction, time, variant = unpack(data)
        if pose.low then fraction,time=.07,"1.0s" end
        local theme = variant == "legacy" and "holy" or "painted" .. name:lower()
        local style = Media.CustomStyle(R.AuraweaveConfig.Snapshot(polarity),
            {theme=theme, color="FF71B9FF", tinted=variant=="blue"})
        style.height, style.fillDirection = pose.height, pose.reverse and "reverse" or "normal"
        style.motion = pose.moving and variant~="legacy" and "enhanced" or "static"
        style.reducedMotion = not pose.moving
        style.motionIntensity, style.motionSpeed = pose.strength, pose.speed
        style.backgroundOpacity, style.effectOpacity = pose.track, pose.magic
        style.name, style.duration, style.icon, style.stacks = not pose.detail, not pose.detail, true, not variant and not pose.detail
        style.opacity, style.fillOpacity, style.brightness = 100, pose.fill, 100
        style.edgeGlow, style.wisps, style.border, style.borderThickness = true, true, true, 1
        if style.painted then
            style.previewLayers = layers
            style.edgePreset=pose.edgePreset
            for _,option in ipairs(edgeControls) do style[option[1]]=pose[option[1]] end
            style.motes, style.assignmentFlash, style.endFlash = true, true, true
            local preset=pose.presentation and auraConfig.PRESENTATIONS[pose.presentation]
            if preset then style.motion,style.wisps,style.motes=preset.motion,preset.wisps,preset.motes end
            if not layers.body then style.fillOpacity,style.fillBackOpacity=0,0 end
        end
        row.label:SetShown(pose.detail and not variant)
        local inset = pose.detail and 76 or 0
        Place(row.label,x,y+(pose.height-row.label:GetStringHeight())/2)
        Place(row.host,x+inset,y)
        if row.regions then A.RestylePreview(row.regions,pose.width,style,polarity)
        else row.regions = A.Create(row.host,pose.width,style,polarity,"preview") end
        local regions = row.regions
        regions.icon:SetTexture("Interface\\Icons\\" .. icon)
        regions.name:SetText(name)
        regions.bar:SetMinMaxValues(0,1)
        if variant then
            regions.time:SetText(time)
            regions.stacks:SetText("")
            A.SetPreviewValue(regions,fraction)
            if style.painted and page:IsVisible() then E.Play(regions); E.Ending(regions,pose.low) end
        else
            if page:IsVisible() and row.host:IsShown() then E.Play(regions) end
            demo:Paint(i,true)
        end
    end

    local function DrawRail(i, y, available)
        local rail = rails[i]
        local width = math.min(pose.railWidth or 520, available)
        local view = rail.view
        if rail.width ~= width or rail.cooldowns ~= pose.cooldowns or rail.speed~=pose.speed
            or rail.strength~=pose.strength or rail.moving~=pose.moving or rail.spread~=pose.spread then
            view:Clear()
            local visible=layers
            if pose.cooldowns=="now" then
                visible=setmetatable({woven=false,silk=false,secondary=false,packets=false,dust=false,
                    solo=true},{__index=layers})
            end
            local settings={
                theme=i==1 and "painted" or "neutral", preset="precision", width=width, horizon="30",
                reducedMotion=not pose.moving, intensity=pose.strength, currentSpeed=pose.speed, previewCurrent=i==1 and (pose.cooldowns==false or pose.cooldowns=="now"),
                currentSpread=pose.spread, previewLayers=i==1 and visible or nil, particles=true,
                iconSize=pose.iconSize or 28, layering="flat", nowColor="theme", railOpacity=100, background=0,
                ticks=false, nowLabel=true, countdown=true, scale="adaptive", history=0,
            }
            for _,option in ipairs(controls) do settings[option[1]]=pose[option[1]] end
            if pose.presentation and i==1 then
                local preset=R.TimeflowConfig.PRESENTATIONS[pose.presentation]
                settings.ambientMotion,settings.particles,settings.wakeIntensity=preset.ambientMotion,preset.particles,preset.wakeIntensity
            end
            view:SetStyle(R.Timeflow.Style(settings))
            demo:Populate(rail)
            rail.width, rail.cooldowns = width, pose.cooldowns
            rail.spread = pose.spread
            rail.speed, rail.strength, rail.moving = pose.speed, pose.strength, pose.moving
        end
        local x = available >= width+180 and 180 or 0
        Place(rail.label,0,x==0 and y or y+view.g.railY[1]-9)
        if x==0 then y=y+24 end
        if i==1 then
            Backdrop(railScene,x,y,width,view.g.height)
            view:ChronomancyActivity()
        end
        Place(rail.host,x,y)
        rail.host:SetSize(width,view.g.height)
        return y+view.g.height+8
    end

    local function LayerRow(options, available, y)
        local count = math.min(#options,math.floor(available/100))
        count=math.max(count,1)
        local step = math.min(128,available/count)
        for i, option in ipairs(options) do
            local box=checks[option[1]]
            box:SetWidth(step-2)
            Place(box,((i-1)%count)*step,y+math.floor((i-1)/count)*34)
        end
        return y+math.ceil(#options/count)*34
    end
    local lastWidth
    local function Draw()
        local available = page:GetWidth()
        lastWidth = available
        local cell = pose.width + (pose.detail and 76 or 0)
        local columns = available >= 2*cell+32 and 2 or 1
        local step = math.min(available/2, math.max(cell+36,340))
        local y = 231
        for n,i in ipairs(demo.auraIDs) do
            DrawBar(i,((n-1)%columns)*step,y)
            if n%columns==0 then y=y+pose.height+9 end
        end
        Backdrop(auraScene,0,221,available,y-221)
        y=LayerRow(auraLayers,available,y+3)
        y=LayerRow(edgeLayers,available,y)
        Place(choices.presentationLabel,0,y+2)
        Place(choices.edgePreset,0,y+23)
        for i,option in ipairs(edgeControls) do
            local x=145+(i-1)*138
            Place(choices[option[1].."Label"],x,y+2)
            Place(choices[option[1]],x,y+23)
        end
        y=y+53
        y=y+14
        Place(title,0,y)
        Place(choices.density,0,y+38)
        Place(choices.cooldowns,133,y-2)
        Place(choices.spell,293,y-2)
        Place(choices.important,507,y-2)
        Place(choices.spreadLabel,651,y-3)
        Place(choices.spread,651,y+15)
        Place(choices.start,0,y+76)
        Place(choices.complete,174,y+76)
        Place(choices.multiple,377,y+76)
        Place(choices.ready,652,y+76)
        y=DrawRail(1,y+117,available)
        y=LayerRow(railLayers,available,y)
        y=LayerRow(focusLayers,available,y)
        for i,option in ipairs(controls) do
            local x=((i-1)%5)*166
            local top=y+math.floor((i-1)/5)*51
            Place(choices[option[1].."Label"],x,top+4)
            Place(choices[option[1]],x,top+24)
        end
        Place(choices.approach,498,y+61)
        Place(choices.audio,670,y+62)
        y=y+109
        Place(choices.level,0,y)
        Place(choices.cue,158,y)
        Place(choices.listen,504,y)
        Place(choices.stop,654,y)
        Place(choices.ambientLabel,0,y+49)
        Place(choices.conduit,158,y+41)
        Place(choices.ambience,504,y+41)
        y=DrawRail(2,y+88,available)
        y=y+10
        for i=1,2 do
            local x = (i-1)%columns*step
            Place(comparison[i],x+(pose.detail and 76 or 0),y)
            DrawBar(i+8,x,y+24)
            if i%columns==0 then y=y+pose.height+40 end
        end
        page:SetHeight(y)
        demo:Sync()
        return y
    end
    local adjusting
    local function Toggle(key,value)
        layers[key]=value
        for _,list in ipairs({railLayers,focusLayers}) do
            for _,option in ipairs(list) do
                if key==option[1] then rails[1].width=nil; break end
            end
        end
        if not adjusting then Draw() end
    end
    for _,list in ipairs({auraLayers,edgeLayers,railLayers,focusLayers}) do
        for _,option in ipairs(list) do
            local key=option[1]
            layers[key]=true
            checks[key]=C.Check(ctx,page,option[2],true,function(on) Toggle(key,on) end,false,{plain=true})
        end
    end
    local function Choice(key, x, width, options)
        choices[key] = Place(C.Dropdown(ctx,page,width,options,pose[key],function(v)
            pose[key]=v
            if key=="low" then demo:LoadAuras() end
            Draw()
        end),x,88)
    end
    Choice("width",148,124,Sizes("Width",120,180,240,320,420))
    Choice("height",280,118,Sizes("Height",12,14,16,18,24,32))
    Choice("reverse",406,132,{Option("Normal fill",false),Option("Reverse fill",true)})
    Choice("detail",546,136,{Option("Gameplay",false),Option("Art detail",true)})
    Choice("cooldowns",0,152,{Option("With cooldowns",true),Option("Rail only",false),Option("NOW only","now"),Option("Empty timeline","empty")})
    function demo.showCooldowns()
        pose.cooldowns=true
        choices.cooldowns:SetValue(true)
        Draw()
    end
    choices.density=C.Dropdown(ctx,page,200,{Option("Standard workload",false),Option("Dense workload",true)},false,Gallery.Density)
    function Gallery.Presentation(id)
        local auraPreset,flowPreset=auraConfig.PRESENTATIONS[id],R.TimeflowConfig.PRESENTATIONS[id]
        if not auraPreset or not flowPreset then return end
        pose.presentation=id
        local values={edgePreset=auraPreset.edgePreset,spread=flowPreset.currentSpread or R.TimeflowConfig.DEFAULTS.currentSpread}
        for _,option in ipairs(edgeControls) do
            local key=option[1]
            values[key]=auraPreset[key] or auraConfig.DEFAULTS[key]
        end
        for _,option in ipairs(controls) do
            local key=option[1]
            values[key]=flowPreset[key] or R.TimeflowConfig.DEFAULTS[key]
        end
        rails[1].width=nil
        Gallery.StaticPose(values)
    end
    choices.presentationLabel=Text("Presentation","supporting",0,0)
    choices.edgePreset=C.Dropdown(ctx,page,134,{Option("Restrained","restrained"),Option("Living","living"),
        Option("Ascendant","ascendant")},pose.edgePreset,Gallery.Presentation)
    Choice("moving",0,115,{Option("Motion on",true),Option("Static art",false)})
    Place(choices.moving,720,178)
    Choice("scene",0,136,{Option("Studio","studio"),Option("Daylight","bright"),Option("Night","dark")})
    Choice("low",0,139,{Option("Mixed fills",false),Option("Near expiry",true)})
    Place(choices.scene,547,0)
    Place(choices.low,691,0)
    local function Button(key,label,width,x,y)
        choices[key]=Place(C.Button(ctx,page,label,width,"secondary",function() demo:Action(key) end),x,y)
    end
    local function Check(key,label,width,x)
        local box=C.Check(ctx,page,label,demo[key],function(on) demo[key]=on; demo:Sync() end,false,{plain=true})
        box:SetWidth(width)
        choices[key]=Place(box,x,42)
    end
    choices.mode=Place(C.Dropdown(ctx,page,174,{Option("Held Timers",false),Option("Live Simulation",true)},false,function(v)
        demo.live=v
        demo.frozen=false
        demo:Reset()
        Draw()
    end),208,0)
    local presets={compact={180,14,360,22},balanced={240,18,520,28},showcase={420,32,580,36}}
    function Gallery.Preset(v)
        local sizes=presets[v]
        if not sizes then return end
        choices.preset:SetValue(v)
        pose.railWidth,pose.iconSize=sizes[3],sizes[4]
        Gallery.StaticPose({width=sizes[1],height=sizes[2]})
    end
    choices.preset=Place(C.Dropdown(ctx,page,149,{Option("Compact","compact"),Option("Balanced","balanced"),
        Option("Showcase","showcase")},"balanced",Gallery.Preset),390,0)
    Button("play","Play",87,0,42)
    Button("reset","Restart",91,94,42)
    choices.rate=Place(C.Dropdown(ctx,page,93,{Option("0.25x",.25),Option("0.5x",.5),Option("1x",1),Option("2x",2)},1,
        function(v) demo.rate=v end),193,42)
    Check("loop","Loop",90,298)
    Check("ambient","Ambient animation",188,392)
    Check("frozen","Freeze all motion",173,582)
    Place(status,756,50)
    local materials={Option("All materials",0)}
    for i=1,8 do materials[i+1]=Option(samples[i][1],i) end
    choices.selection=Place(C.Dropdown(ctx,page,141,materials,0,function(v) demo.selection=v end),690,88)
    Button("apply","Add aura",126,0,129)
    Button("refresh","Refresh aura",140,134,129)
    Button("stack","Increase stacks",158,282,129)
    Button("expire","Expire aura",133,448,129)
    Button("target","Switch target",151,589,129)
    local target=Text("","supporting",748,137)
    choices.spell=C.Dropdown(ctx,page,205,{Option("Prayer of Mending",1),Option("Power Word: Shield",2),Option("Smite",3)},1,
        function(v) demo.spell=v; choices.important:SetValue(demo.important[v],false) end)
    choices.important=C.Check(ctx,page,"Important",false,function(v)
        demo.important[demo.spell]=v
        demo.entries[demo.spell].ready=v and "important" or "pulse"
    end,false,{plain=true})
    choices.important:SetWidth(141)
    Button("start","Start cooldown",166,0,0)
    Button("complete","Complete cooldown",195,0,0)
    Button("multiple","Complete multiple cooldowns",267,0,0)
    local F=R.TimeflowFeedback
    local soundOwner=rails[1].view
    Button("approach","Approaching",161,0,0)
    Check("audio","Review audio",164,0)
    local levels={}
    for _,v in ipairs(R.TimeflowConfig.CHOICES.soundLevel) do levels[#levels+1]=Option(v[2],v[1]) end
    choices.level=C.Dropdown(ctx,page,149,levels,demo.level,function(v)
        F.Cancel(soundOwner)
        demo.level=v
        demo:Sync()
    end)
    local function Picker(key)
        local selected=R.TimeflowConfig.Get(key)
        choices[key]=C.MediaSelector(ctx,page,337,"sound",selected,function(v)
            F.Cancel(soundOwner)
            selected=v
        end,F.Selector(key,demo))
        return function() if not demo.frozen then F.Preview(soundOwner,selected,demo) end end
    end
    local listen=Picker("readySound")
    local ambience=Picker("ambientSound")
    choices.cue,choices.conduit=choices.readySound,choices.ambientSound
    choices.listen=C.Button(ctx,page,"Play cue",141,"secondary",listen)
    choices.stop=C.Button(ctx,page,"Stop audio",170,"secondary",function() F.Cancel(soundOwner) end)
    choices.ambientLabel=Text("Ambient sample","supporting",0,0)
    choices.ambience=C.Button(ctx,page,"Play once",141,"secondary",ambience)
    function Gallery.Converge()
        local view=rails[1].view
        if view.chronomancyActive and not demo.frozen then
            -- Preview a cosmetic release even with the simulation timer held.
            -- Leave a paused gameplay completion exactly where it was.
            local motion=R.Experience.Motion
            if motion.Running(view.frame,"chronomancy-ready") then return end
            view:ChronomancyReady(demo.entries[demo.spell])
            demo.previewReady=motion.Running(view.frame,"chronomancy-ready")
            demo:Sync()
        end
    end
    choices.ready=C.Button(ctx,page,"Preview ready",174,"secondary",Gallery.Converge)
    function Gallery.AddAura() demo:Action("apply") end
    demo.redraw=Draw
    local oldStatus, oldTimer, oldAudio
    function demo.status()
        local timer=math.floor(demo.elapsed*10+.00001)
        if timer~=oldTimer then
            oldTimer=timer
            status:SetText(("%.1fs"):format(timer/10))
        end
        local audioEnabled=demo.audio and not demo.frozen and demo.level~="off"
        if oldAudio~=audioEnabled then
            oldAudio=audioEnabled
            choices.listen:SetEnabled(audioEnabled)
            choices.ambience:SetEnabled(audioEnabled)
        end
        local state=(demo.live and 1 or 0)+(demo.playing and 2 or 0)+(demo.frozen and 4 or 0)
            +(demo.finished and 8 or 0)+16*demo.target
        if state==oldStatus then return end
        oldStatus=state
        choices.mode:SetEnabled(not demo.frozen)
        choices.play:SetLabel(demo.playing and "Pause" or (demo.live and not demo.finished and "Resume" or "Play"))
        choices.mode:SetValue(demo.live)
        choices.frozen:SetValue(demo.frozen,false)
        target:SetText(demo.target==1 and "Target A" or "Target B")
        for _,key in ipairs({"play","reset","apply","refresh","stack","expire","target","start","complete","multiple","ready","approach"}) do
            choices[key]:SetEnabled(not demo.frozen)
        end
    end
    local function Tune(option,config,width)
        local key,label=option[1],option[2]
        local limits=config.LIMITS[key]
        local count=key=="convergenceParticles" or key=="edgeParticles" or key=="timerGap"
        local function Caption() return label.."  "..pose[key]..(count and "" or "%") end
        local caption=Text(Caption(),"supporting",0,0)
        choices[key.."Label"]=caption
        choices[key]=C.Slider(ctx,page,width,limits[1],limits[2],count and 1 or 5,pose[key],function(value)
            pose[key]=math.floor(value+.5)
            caption:SetText(Caption())
            if config==R.TimeflowConfig then rails[1].width=nil end
            if not adjusting then Draw() end
        end)
    end
    for _,option in ipairs(controls) do Tune(option,R.TimeflowConfig,151) end
    for _,option in ipairs(edgeControls) do Tune(option,auraConfig,126) end
    choices.spreadLabel=Text("Vertical spread  "..pose.spread,"supporting",0,0)
    choices.spread=C.Slider(ctx,page,170,6,32,1,pose.spread,function(value)
        pose.spread=math.floor(value+.5)
        choices.spreadLabel:SetText("Vertical spread  "..pose.spread)
        if not adjusting then Draw() end
    end)
    for i, option in ipairs({{"track","Track"},{"fill","Material"},{"magic","Magic"},{"strength","Intensity"},{"speed","Speed"}}) do
        local key, label = option[1], option[2]
        local x = (i-1)*145
        local caption = Text(label .. "  " .. pose[key] .. "%","supporting",x,170)
        local speed = key=="speed"
        choices[key] = Place(C.Slider(ctx,page,134,speed and 25 or 0,speed and 200 or 100,5,pose[key],function(value)
            pose[key]=math.floor(value+.5)
            caption:SetText(label .. "  " .. pose[key] .. "%")
            if not adjusting then Draw() end
        end),x,189)
    end
    function Gallery.StaticPose(values)
        local reload=values.low~=nil and values.low~=pose.low
        adjusting=true
        for key, value in pairs(values) do
            if checks[key] then
                checks[key]:SetValue(value,false)
                Toggle(key,value)
            else
                pose[key]=value
                choices[key]:SetValue(value)
                if R.TimeflowConfig.LIMITS[key] and choices[key.."Label"] then rails[1].width=nil end
            end
        end
        adjusting=false
        if reload then demo:LoadAuras() end
        return Draw()
    end
    demo:Reset()
    page:HookScript("OnHide",function()
        R.Experience.Motion.Cancel(page,"living-simulation")
        for _, row in ipairs(rows) do if row.regions then E.Stop(row.regions) end end
        F.Cancel(soundOwner)
        rails[1].view:StopChronomancy()
    end)
    R.Experience.OnChange(function()
        rails[1].width=nil
        if page:IsVisible() then Draw() end
    end)
    page:HookScript("OnShow",Draw)
    page:HookScript("OnSizeChanged",function(_,width)
        if width ~= lastWidth then Draw() end
    end)
    return Draw()
end
