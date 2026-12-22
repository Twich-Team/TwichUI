-- Echoes of Faith configuration. Local scenarios use the tracking model and
-- Dawnweaver assets without starting the on-screen simulator or reading a unit.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local scenes = {
    {key="full",label="Five charges",charges=5},
    {key="partial",label="Three charges",charges=3},
    {key="last",label="Last charge",charges=1},
    {key="hidden",label="Hidden auras",charges=3,hidden=true},
    {key="unknown",label="Unknown"},
    {key="idle",label="Idle"},
}

local function Sample(scene)
    local M, Sim = R.EchoesModel, R.EchoesSim
    local model, now = M.New(), 100
    if scene.charges then
        local person = Sim.PEOPLE[1]
        M.Cast(model,now-5,person)
        local aura={guid=person.guid,name=person.name,unit=person.unit,charges=scene.charges,duration=30,expiresAt=now+25}
        M.Observe(model,now,{readable=true,own=aura,ownCount=1,others=0})
        M.Cooldown(model,now,{readable=true,start=now-5,duration=12,known=true})
        if scene.hidden then M.Observe(model,now,{readable=false}) end
    elseif scene.key=="idle" then
        M.Observe(model,now,{readable=true,ownCount=0,others=0})
        M.Cooldown(model,now,{readable=true,start=0,duration=0,known=true})
    else
        M.Observe(model,now,{readable=false})
    end
    return M.View(model,now)
end

local function Preview(parent,width,height,w)
    local D, cfg, E = R.EchoesDawn, R.EchoesConfig, R.Echoes
    local chosen, scenePicker, toolbar = scenes[2], nil,nil
    local fit, playing, landscape = true,false,false
    local title=U.Text(parent,"", "controlLabel",12,4,width-24); title:SetJustifyH("CENTER")
    local sub=U.Text(parent,"", "caption",12,27,width-24); sub:SetJustifyH("CENTER")
    local canvas=U.Panel(parent,0,56,width,342,"worked_iron")
    local sceneArt=canvas:CreateTexture(nil,"BACKGROUND",nil,2);sceneArt:SetAllPoints();sceneArt:SetTexture(R.PATH..[[media\reminders\preview-landscape.tga]]);sceneArt:SetVertexColor(.34,.34,.34);sceneArt:Hide()
    local group=CreateFrame("Frame",nil,canvas); group:SetSize(200,200); group:SetPoint("TOP",0,-6)
    local border=group:CreateTexture(nil,"ARTWORK"); border:SetAllPoints()
    local icon=group:CreateTexture(nil,"ARTWORK",nil,1); icon:SetTexture(R.EchoesSpell.Icon()); icon:SetSize(56,56)
    local iconCount=U.Text(group,"", "sectionTitle",0,0,50)
    iconCount:SetJustifyH("RIGHT")
    local artUnknown=C.StatusIcon(w.ctx,group,"unknown",24)
    local gems={}
    for i=1,5 do
        local gem=group:CreateTexture(nil,"OVERLAY")
        local radiance=group:CreateTexture(nil,"OVERLAY",nil,1)
        radiance:SetBlendMode("ADD")
        gems[i]={gem=gem,radiance=radiance}
    end
    local tracker=U.Panel(canvas,8,214,width-16,120)
    local recipient=U.Text(tracker,"", "controlLabel",14,10,width-48)
    local count=U.Text(tracker,"", "body",14,34,width-48); count:SetJustifyH("RIGHT")
    local pips={}
    for i=1,5 do
        local p=tracker:CreateTexture(nil,"ARTWORK")
        U.Place(p,tracker,14+(i-1)*20,36,16,13); pips[i]=p
    end
    local duration=U.Text(tracker,"", "caption",14,56,width-48)
    local cooldown=U.Text(tracker,"", "caption",14,76,width-48)
    local state=U.Text(tracker,"", "caption",14,96,width-48)
    local debugText=""
    tracker:EnableMouse(true)
    C.Tooltip(w.ctx,tracker,{title="Tracker diagnostics",text=function()return debugText end})
    local hit=CreateFrame("Button",nil,group); hit:SetAllPoints(); hit:SetFrameLevel(group:GetFrameLevel()+5)
    hit:SetScript("OnClick",function() w:FocusSetting(cfg.Get("theme")=="dawnweaver" and "echoesVfx" or "echoesTheme") end)
    R.Interact.Tip(hit,"Prayer of Mending appearance","Click to edit the displayed theme or Holy Light effects.")
    local inline=true
    local function Draw()
        local view=inline and Sample(chosen) or E.GetState()
        local c=cfg.Snapshot()
        local dawn=c.theme=="dawnweaver" or (not inline and D.force==true)
        local verified=view.confidence=="verified" and not view.stale and view.readable~=false
        local active=view.status=="active"
        local lit=active and view.charges or 0
        local scale=fit and math.min((width-20)/200,1) or math.min(c.scale/100,(width-20)/200,1)
        sceneArt:SetShown(landscape)
        group:SetScale(scale); group:SetAlpha(c.opacity/100)
        title:SetText(dawn and "Dawnweaver ornament" or c.slotDisplay and "Native aura slots" or c.nativeDisplay and "Portrait icon" or "Prayer of Mending tracker")
        sub:SetText(inline and "Isolated sample" or "On-screen simulation state")
        if dawn and not c.slotDisplay and inline then sub:SetText("Sample · native aura slots required in game") end
        local L=R.EchoesDisplay.Lines(view,c)
        local artSize=200
        local g=D.G
        border:SetShown(dawn); artUnknown:SetShown(dawn and (not verified or (active and view.charges==nil)))
        iconCount:SetShown(not dawn)
        if dawn then
            border:SetTexture(D.Path("border",artSize*D.Ppu(group)))
            icon:SetSize(g.reg.size*artSize/g.canvas,g.reg.size*artSize/g.canvas)
            icon:ClearAllPoints(); icon:SetPoint("CENTER",group,"TOPLEFT",(g.reg.x+g.reg.size/2)*artSize/g.canvas,-(g.reg.y+g.reg.size/2)*artSize/g.canvas)
            artUnknown:ClearAllPoints(); artUnknown:SetPoint("CENTER",icon,"CENTER")
            for i,entry in ipairs(gems) do
                local pt, size = g.pips[i],g.gem*artSize/g.canvas
                entry.gem:SetSize(size,size); entry.gem:ClearAllPoints(); entry.gem:SetPoint("CENTER",group,"TOPLEFT",pt[1]*artSize/g.canvas,-pt[2]*artSize/g.canvas)
                entry.gem:SetTexture(D.Path("gem",size*D.Ppu(group)))
                entry.gem:SetShown(verified and i<=lit)
                local glow=entry.radiance
                glow:SetSize(g.radiance*artSize/g.canvas,g.radiance*artSize/g.canvas); glow:ClearAllPoints(); glow:SetPoint("CENTER",entry.gem,"CENTER")
                glow:SetTexture(D.Path("radiance",g.radiance*artSize/g.canvas*D.Ppu(group)))
                glow:SetAlpha(c.vfxIntensity/100*.22)
                glow:SetShown(c.vfx and c.vfxIntensity>0 and c.vfxAmbient and verified and i<=lit)
            end
        else
            icon:SetSize(72,72); icon:ClearAllPoints(); icon:SetPoint("CENTER")
            iconCount:ClearAllPoints(); iconCount:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",-4,4); iconCount:SetText(L.chargeText)
            for _,entry in ipairs(gems) do entry.gem:Hide(); entry.radiance:Hide() end
        end
        for i,p in ipairs(pips) do
            if active and i<=lit then p:SetColorTexture(.82,.74,.52,verified and 1 or .55)
            else p:SetColorTexture(.16,.14,.12,1) end
        end
        tracker:SetAlpha(c.opacity/100)
        recipient:SetText(L.recipient); count:SetText(L.chargeText)
        duration:SetText(L.duration); cooldown:SetText(L.cooldown); state:SetText(L.state)
        local color=verified and "success" or view.confidence=="estimated" and "accentText" or "supportText"
        state:SetTextColor(w.ctx:Color(color))
        debugText=c.debug and (L.debug or "") or L.state
        if scenePicker then scenePicker:SetValue(chosen.key) end
        if toolbar then toolbar:Refresh() end
    end
    local function Select(scene)
        chosen,inline=scene,true
        Draw()
    end
    local entries={};for _,scene in ipairs(scenes) do entries[#entries+1]={value=scene.key,label=scene.label} end
    scenePicker=C.Dropdown(w.ctx,parent,width,entries,chosen.key,function(key)
        playing=false;canvas:SetScript("OnUpdate",nil)
        for _,scene in ipairs(scenes) do if scene.key==key then Select(scene);break end end
    end)
    U.Place(scenePicker,parent,0,418)
    local function Play()
        playing=not playing;inline=true
        if playing then
            local elapsed=0
            canvas:SetScript("OnUpdate",function(_,dt)
                elapsed=elapsed+dt
                if elapsed>=1.6 then
                    elapsed=0;local index=1;for i,scene in ipairs(scenes) do if scene==chosen then index=i;break end end
                    Select(scenes[index%#scenes+1])
                end
            end)
        else canvas:SetScript("OnUpdate",nil) end
        toolbar:Refresh()
    end
    toolbar=U.PreviewToolbar(parent,0,459,width,{play=Play,playing=function()return playing end,
        replay=function()playing=false;canvas:SetScript("OnUpdate",nil);Select(scenes[1])end,
        controls={{label=function()return landscape and "Scene" or "Dark" end,title="Background",width=70,click=function()landscape=not landscape;Draw()end},
            {label=function()return fit and "Fit" or "Actual" end,title="Preview sizing",width=70,click=function()fit=not fit;Draw()end}},
        menu=function()return {{label="Follow on-screen simulation",disabled=not E.IsPreview(),action=function()playing=false;canvas:SetScript("OnUpdate",nil);inline=false;Draw()end},
            {label="Simulation controls",action=function()w:SelectCombatTab("simulation")end}}end})
    local function Refresh()
        if not E.IsPreview() then inline=true end
        Draw()
    end
    local unsubscribe
    parent:HookScript("OnShow",function()
        if not unsubscribe then
            unsubscribe=E.Subscribe(function()
                if parent:IsVisible() then Refresh() end
            end)
        end
        Refresh()
    end)
    parent:HookScript("OnHide",function()
        if unsubscribe then unsubscribe(); unsubscribe=nil end
        playing=false;canvas:SetScript("OnUpdate",nil)
        D.force=false
        if E.IsPreview() then R.EchoesSim.Stop() end
        inline=true
    end)
    U.OnRefresh(parent,Refresh)
    w.review.lastCharge=function() Select(scenes[3]); return true end
    w.review.unknownCharge=function() Select(scenes[5]); return true end
end

local function StatusDetail(parent,width)
    local row=K.rowsById["echoesOfFaith:tracking-now"]
    local text=U.Text(parent,"", "supporting",0,0,width)
    U.OnRefresh(parent,function() text:SetText(row.detail()) end)
    return 72
end

S.Register("echoesOfFaith",function(w)
    local actions={"echoesOfFaith:preview"}
    for _,action in ipairs(R.EchoesSim.ACTIONS) do
        local slug=action[2]:lower():gsub("[^%w]+","-"):gsub("^-+",""):gsub("-+$","")
        actions[#actions+1]="echoesOfFaith:"..slug
    end
    U.CombatWorkspace(w,{
        previewTitle="Prayer of Mending sample",previewHeight=510,preview=Preview,
        tabs={
            {key="display",label="Display",groups={
                {title="Tracking",rows={"echoesOfFaith",{id="echoesOfFaith:tracking-now",height=66,controlWidth=225}}},
                {title="Portrait and native aura slots",rows={"echoesNativeDisplay","echoesSlotDisplay","echoesTheme"}},
            },build=StatusDetail},
            {key="effects",label="Effects",groups={
                {title="Animation",rows={"echoesVfx","echoesVfxIntensity","echoesReducedMotion"}},
                {title="Crystal and crest effects",rows={"echoesVfxAmbient","echoesVfxDust","echoesVfxCast","echoesVfxBurst","echoesVfxFinal","echoesVfxReady"}},
                {title="Dawnweaver preview",rows={"echoesOfFaith:dawnweaver-preview","echoesOfFaith:holy-light-effects"}},
            }},
            {key="tracker",label="Visibility & layout",groups={
                {title="Visibility",rows={"echoesVisibility","echoesHideIdle","echoesDebug"}},
                {title="Placement",rows={"echoesScale","echoesOpacity","echoesUnlocked","echoesOfFaith:tracker-position"}},
                {title="Reset settings",rows={"echoesOfFaith:echoes-of-faith-settings"}},
            }},
            {key="simulation",label="Simulation",groups={
                {title="On-screen simulated Prayer of Mending",rows=actions},
            }},
        },
    })
end)
