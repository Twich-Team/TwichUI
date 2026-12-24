-- Echoes of Faith configuration. Local scenarios use the tracking model and
-- Dawnweaver assets without starting the on-screen simulator or reading a unit.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local scenes = S.EchoesScenes
local Sample = S.EchoesView

local function Preview(parent,width,height,w)
    local D, cfg, E = R.EchoesDawn, R.EchoesConfig, R.Echoes
    local chosen, scenePicker, toolbar = scenes[2], nil,nil
    local fit, playing, landscape = false,false,false
    local title=U.Text(parent,"", "controlLabel",12,4,width-24); title:SetJustifyH("CENTER")
    local sub=U.Text(parent,"", "caption",12,27,width-24); sub:SetJustifyH("CENTER")
    local canvas=U.Panel(parent,0,56,width,342,"worked_iron")
    local sceneArt=canvas:CreateTexture(nil,"BACKGROUND",nil,2);sceneArt:SetAllPoints();sceneArt:SetTexture(R.PATH..[[media\reminders\preview-landscape.tga]]);sceneArt:SetVertexColor(.34,.34,.34);sceneArt:Hide()
    local sample=S.EchoesSample(canvas)
    local group,portrait,holder=sample.frame,sample.portrait,sample.holder
    group:SetPoint("TOP",-60,-6)
    -- the tracker panel, shown in game only while neither native display is on
    local tracker=R.EchoesDisplay.Create(canvas)
    local debugText=""
    tracker:EnableMouse(true)
    C.Tooltip(w.ctx,tracker,{title="Tracker diagnostics",text=function()return debugText end})
    local hit=CreateFrame("Button",nil,group); hit:SetFrameLevel(group:GetFrameLevel()+5)
    hit:SetPoint("TOPLEFT",portrait); hit:SetPoint("BOTTOMRIGHT",portrait)
    hit:SetScript("OnClick",function() w:FocusSetting(cfg.Get("theme")=="dawnweaver" and "echoesVfx" or "echoesTheme") end)
    R.Interact.Tip(hit,"Prayer of Mending appearance","Click to edit the displayed theme or Holy Light effects.")
    local inline=true
    local function Draw()
        local view=inline and Sample(chosen) or E.GetState()
        local c=cfg.Snapshot()
        local dawn=c.theme=="dawnweaver" or (not inline and D.force==true)
        local native=c.slotDisplay or c.nativeDisplay
        local verified=view.confidence=="verified" and not view.stale and view.readable~=false
        -- the game draws the native displays itself, so they keep the true count while auras are hidden from addons
        local charges
        if dawn or native then
            if inline then charges=chosen.charges or (chosen.key=="idle" and 0 or nil)
            else charges=view.status=="active" and view.charges or (view.status=="idle" and 0 or nil) end
        end
        sceneArt:SetShown(landscape)
        title:SetText(dawn and "Dawnweaver ornament" or c.slotDisplay and "Game aura slots" or c.nativeDisplay and "Portrait icon" or "Prayer of Mending tracker")
        sub:SetText(inline and "Sample · your portrait" or "On-screen simulation state")
        if dawn and not c.slotDisplay and inline then sub:SetText("Sample · needs the game's aura slots") end

        -- geometry: under Dawnweaver the portrait sits in the art's register; otherwise a plain portrait, icon beside it
        local artSize=200
        if not fit then
            local CP=R.ClassPortraitDisplay
            local real=CP and CP.Find and select(2,CP.Find())
            local rw=real and real:GetWidth() or 64
            artSize=math.min(200,D.G.canvas*rw/D.G.reg.size)
        end
        sample.Draw(c,dawn,native,charges,artSize,fit,chosen.left)

        local L=R.EchoesDisplay.Lines(view,c)
        tracker:SetShown(not native)
        if not native then
            R.EchoesDisplay.Render(tracker,view,c)
            local scale=fit and 1 or math.min(c.scale/100,(width-16)/252)
            tracker:SetScale(scale); tracker:SetAlpha(c.opacity/100)
            tracker:ClearAllPoints(); tracker:SetPoint("TOP",canvas,"TOP",0,-214/scale)
        end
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
    w.review.unknownCharge=function() Select(scenes[#scenes]); return true end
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
            },build=StatusDetail},
            {key="appearance",label="Design",canvas=S.CombatDesign("echoesOfFaith",w)},
            {key="messenger",label="Party sprite",canvas=function(pane,height)
                pane.allowInactiveConfig=w.allowInactiveConfig
                S.CombatBuilders.echoesMessenger(pane,height-48)
            end},
            {key="effects",label="Effects",groups={
                {title="Dawnweaver preview",rows={"echoesOfFaith:dawnweaver-preview","echoesOfFaith:holy-light-effects"}},
            }},
            {key="tracker",label="Visibility & layout",groups={
                {title="Visibility",rows={"echoesVisibility","echoesHideIdle","echoesDebug"}},
                {title="Placement",rows={"echoesUnlocked","echoesOfFaith:tracker-position"}},
                {title="Reset settings",rows={"echoesOfFaith:echoes-of-faith-settings"}},
            }},
            {key="simulation",label="Simulation",groups={
                {title="On-screen simulated Prayer of Mending",rows=actions},
            }},
        },
    })
end)
