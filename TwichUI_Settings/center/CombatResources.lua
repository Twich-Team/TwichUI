-- Resource bar and execute range workspaces. The samples use the core drawing
-- code with synthetic values; only the canonical screen-preview actions touch
-- the addon-owned gameplay display.
local R = TwichUI
local S, K, C = R.SettingsCenter, R.SettingsKit, R.DesignComponents
local U = S.Components

local function Group(title, rows)
    return {title=title,rows=rows}
end

local function ClassBarsPreview(parent, width, height, w)
    local CB, Resources, FX = R.ClassBars, R.ClassBarResources, R.ClassBarEffects
    local class = Resources.Plain(select(2,UnitClass("player")))
    local primaryKey = Resources.Plain(select(2,UnitPowerType("player"))) or "MANA"
    local bars, choices = {}, {}
    local selected = "primary"
    local level, points = CB.PreviewLevels()
    local group = CreateFrame("Frame",nil,parent)
    group:SetPoint("CENTER",parent,"CENTER",0,0)
    local empty = U.Text(parent,"All sample bars are hidden", "caption",12,math.floor(height/2)-12,width-24)
    empty:SetJustifyH("CENTER")
    local selection = U.Text(parent,"", "controlLabel",12,height-90,width-24)
    selection:SetJustifyH("CENTER")
    local Draw
    local function Select(slot, reveal)
        selected = slot
        Draw(false)
        if not reveal then return end
        local part = slot:sub(1,1):upper()..slot:sub(2)
        local id = "classBars"..part.."Width"
        if w.combatActiveTab == "appearance" then id = "classBars"..part.."Text" end
        if w.combatActiveTab == "overrides" then
            local key = slot == "secondary" and "COMBO_POINTS" or (slot == "tertiary" and "MANA" or primaryKey)
            local override = "classBarsOv"..key:gsub("_","").."Source"
            if K.rowsById[override] then id = override end
        end
        w:FocusSetting(id)
    end
    for _,slot in ipairs(CB.SlotsFor(class)) do
        local bar = R.ClassBarFrame.New(group,slot)
        local hit = CreateFrame("Button",nil,bar.frame)
        hit:SetAllPoints(); hit:SetFrameLevel(bar.frame:GetFrameLevel()+10)
        bar.cue = U.PreviewCue(hit,w.ctx)
        hit:SetScript("OnClick",function() Select(slot,true) end)
        R.Interact.Tip(hit,slot == "primary" and "Main resource" or slot == "secondary" and "Combo points" or "Mana", "Select to edit this resource bar.")
        bars[#bars+1] = bar
    end
    function Draw(transition)
        if CB.PreviewActive() then level, points = CB.PreviewLevels() end
        local placement = CB.Get("placement")
        local maxW, totalH, gap, visible = 1, 0, CB.Get("gap"), 0
        for i=1,#bars do
            local bar = bars[placement == "above" and (#bars+1-i) or i]
            local slot = bar.slot
            local key = slot == "secondary" and "COMBO_POINTS" or (slot == "tertiary" and "MANA" or primaryKey)
            local kind = slot == "secondary" and "segmented" or "continuous"
            local maximum, current = 100, level
            if kind == "segmented" then maximum, current = Resources.COMBO_CAP, points end
            local view = {key=key,token=key,kind=kind,max=maximum,cur=current,ok=true}
            if bar.sampleKey ~= key then
                bar:Clear(); FX.Reset(bar); bar.sampleKey = key
            end
            bar:Configure(CB.Style(slot,view,class))
            bar:SetState(current,maximum,not transition)
            local shown = CB.Get(slot.."On")
            bar:SetShown(shown)
            bar.sample = view
            if shown then
                if visible > 0 then totalH = totalH + (placement == "separate" and slot == "secondary" and 18 or gap) end
                bar.frame:ClearAllPoints(); bar.frame:SetPoint("TOP",group,"TOP",0,-totalH)
                maxW = math.max(maxW,bar.frame:GetWidth()); totalH = totalH + bar.frame:GetHeight()
                visible = visible + 1
                if parent:IsVisible() then FX.Update(bar,view,{class=class},not transition) end
            else FX.Stop(bar) end
            bar.cue(shown and selected == slot)
        end
        empty:SetShown(visible == 0)
        group:SetSize(maxW,math.max(1,totalH))
        group:SetScale(math.min(CB.Get("scale")/100*1.6,(width-30)/maxW,math.max(25,height-170)/math.max(1,totalH)))   -- magnified for reading
        group:SetAlpha(CB.Get("opacity")/100)
        for _,choice in ipairs(choices) do choice.button:SetSelected(choice.level == level and choice.points == points) end
        local resource = selected == "secondary" and "COMBO_POINTS" or (selected == "tertiary" and "MANA" or primaryKey)
        selection:SetText(Resources.Label(resource).."  ·  "..(selected == "secondary" and (points.." / "..Resources.COMBO_CAP) or (level.."%"))
            ..(R:Enabled("classBars") and "" or "\nOff: this is how the bars will look"))
    end
    local function SetSample(l,p)
        level, points = l,p
        if CB.PreviewActive() then CB.PreviewSet(l,p) end
        Draw(true)
    end
    local offered = {}
    for _,resource in ipairs(class and Resources.Offered(class) or {}) do
        if resource.kind == "continuous" then offered[#offered+1] = {value=resource.key,label=resource.label} end
    end
    local found = false
    for _,entry in ipairs(offered) do if entry.value == primaryKey then found = true end end
    if not found then offered[#offered+1] = {value=primaryKey,label=Resources.Label(primaryKey)} end
    U.Text(parent,"Main resource sample", "caption",12,4,width-24)
    local picker = C.Dropdown(w.ctx,parent,width-24,offered,primaryKey,function(key) primaryKey=key; Draw(false) end,{maxRows=6})
    U.Place(picker,parent,12,23)
    local samples = {{0,0,"Empty"},{70,3,"Partial"},{100,Resources.COMBO_CAP,"Full"}}
    local bw=math.floor((width-36)/3)
    for i,sample in ipairs(samples) do
        local choice = {level=sample[1],points=sample[2]}
        choice.button = U.Button(parent,sample[3],12+(i-1)*(bw+6),62,bw,function() SetSample(choice.level,choice.points) end,"secondary",28)
        choices[#choices+1] = choice
    end
    local effects = U.Button(parent,"Play sample effects",12,height-42,width-24,function()
        for _,bar in ipairs(bars) do
            if bar:IsShown() and bar.sample then FX.Test(bar,bar.sample,{class=class}) end
        end
    end)
    U.OnRefresh(parent,function() Draw(false); effects:SetEnabled(CB.Get("effects")) end)
    parent:HookScript("OnShow",function() Draw(false) end)
    parent:HookScript("OnHide",function()
        for _,bar in ipairs(bars) do FX.Stop(bar); bar:Clear() end
    end)
    w.review.selectPrimary = function() Select("primary",true); return true end
    w.review.selectSecondary = function()
        for _,bar in ipairs(bars) do if bar.slot == "secondary" then Select("secondary",true); return true end end
        return false
    end
    w.review.full = function() SetSample(100,Resources.COMBO_CAP); return true end
    w.review.empty = function() SetSample(0,0); return true end
end

local function ClassBars(w)
    local layout = {Group("Whole display",{"classBarsScale","classBarsOpacity","classBarsSegmentGap","classBarsGap","classBarsPlacement"})}
    local class = R.ClassBarResources.Plain(select(2,UnitClass("player")))
    local names = {primary="Main resource",secondary="Combo points",tertiary="Druid mana"}
    local texts = {}
    for _,slot in ipairs(R.ClassBars.SlotsFor(class)) do
        local prefix = "classBars"..slot:sub(1,1):upper()..slot:sub(2)
        layout[#layout+1] = Group(names[slot],{prefix.."On",prefix.."Width",prefix.."Height"})
        texts[#texts+1] = prefix.."Text"
    end
    layout[#layout+1] = Group("Reset layout",{"classBarsLayout:layout"})
    for _,id in ipairs({"classBarsFont","classBarsFontSize","classBarsFontOutline","classBarsTextColor","classBarsTextPlace"}) do texts[#texts+1] = id end
    local overrides = {}
    for _,resource in ipairs(class and R.ClassBarResources.Offered(class) or {}) do
        local prefix = "classBarsOv"..resource.key:gsub("_","")
        local resetName = ("reset-"..resource.label):lower():gsub("[^%w]+","-"):gsub("-+$","")
        overrides[#overrides+1] = Group(resource.label,{prefix.."Source",prefix.."Color",prefix.."Text",prefix.."Show","classBarsLook:"..resetName})
    end
    w.combatTabByRoute = {classBars="overview",classBarsLayout="layout",classBarsLook="appearance",classBarsEffects="behavior"}
    U.CombatWorkspace(w,{
        pages={"classBars","classBarsLayout","classBarsLook","classBarsEffects"},
        defaultTab=w.combatTabByRoute[w.page], previewTitle="Resource bar sample",previewHeight=300,preview=ClassBarsPreview,
        actions={
            {id="classBars:preview",label=function() return R.ClassBars.PreviewActive() and "Hide on screen" or "Show on screen" end},
            {id="classBars:move-the-bars",label=function() return R.ClassBars.PositioningActive() and "Finish moving" or "Move bars" end},
            {id="classBars:reset-position",label="Reset place"},
        },
        tabs={
            {key="overview",label="General",groups={
                Group("Display",{"classBars","classBars:showing-now","classBarsShow","classBarsFadeIdle","classBarsHideDead","classBarsHideMounted","classBarsHideVehicle"}),
                Group("On-screen preview values",{"classBarsSampleLevel","classBarsSamplePoints"}),
                Group("Reset visibility",{"classBars:when-to-show-2"}),
            }},
            {key="layout",label="Layout",groups=layout},
            {key="appearance",label="Appearance",groups={
                Group("Fill",{"classBarsTexture","classBarsFillStyle","classBarsColorSource","classBarsColor","classBarsColor2","classBarsGradientDir","classBarsShade","classBarsSmoothing"}),
                Group("Text",texts),Group("Reset fill and text",{"classBarsLook:fill-and-text"}),
            }},
            {key="border",label="Border",groups={
                Group("Background",{"classBarsLookBgTexture","classBarsLookBgColor","classBarsLookBgOpacity"}),
                Group("Border",{"classBarsLookBorderTexture","classBarsLookBorderSize","classBarsLookBorderColor","classBarsLookBorderOpacity"}),
                Group("Reset background and border",{"classBarsLook:background-and-border-2"}),
            }},
            {key="overrides",label="Resources",groups=overrides},
            {key="behavior",label="Effects",groups={
                Group("Effects",{"classBarsEffects","classBarsEffectsThreshold","classBarsEffectsAccent","classBarsEffectsClass","classBarsEffectsPoison","classBarsEffectsReducedMotion"}),
                Group("In-game test",{"classBarsEffects:test-the-effects","classBarsEffects:effects-2"}),
            }},
        },
    })
end

for _,key in ipairs({"classBars","classBarsLayout","classBarsLook","classBarsEffects"}) do S.Register(key,ClassBars) end

local function ExecuteDetails(parent,width)
    local row=K.rowsById["executeRange:ellesmereui-health-bars"]
    local status=U.Text(parent,"", "supporting",0,0,width)
    U.Text(parent,"If the game hides an enemy's health, the marker and execute zone stay and the active highlight hides.", "supporting",0,60,width)
    U.OnRefresh(parent,function() status:SetText(row.detail()) end)
    return 110
end

local function ExecutePreview(parent,width,height,w)
    local D,E=R.ExecuteRangeDisplay,R.ExecuteRange
    local ctx=w.ctx
    local target=U.Panel(parent,0,0,width,150,"worked_iron")
    local plates=U.Panel(parent,0,162,width,202,"worked_iron")
    local targetTitle=U.Section(target,"Target frame",14,12,width-28)
    local location=U.Text(target,"", "caption",14,39,width-28)
    local portrait=target:CreateTexture(nil,"ARTWORK");portrait:SetTexture([[Interface\Icons\INV_Misc_MonsterHead_03]]);U.Place(portrait,target,14,67,46,46)
    local samples={}
    local function Bar(p,x,y,bw,bh,label,setting)
        local bar=CreateFrame("Button",nil,p);U.Place(bar,p,x,y,bw,bh)
        local back=bar:CreateTexture(nil,"BACKGROUND");back:SetAllPoints();back:SetColorTexture(.10,.07,.06,1)
        local health=bar:CreateTexture(nil,"BORDER");health:SetPoint("LEFT");health:SetHeight(bh);health:SetColorTexture(.34,.15,.12,1)
        local sample={health=health,decoration=D.CreateDecoration(bar),label=label,width=bw,height=bh}
        bar:SetScript("OnClick",function() w:FocusSetting(setting) end)
        C.Tooltip(ctx,bar,{title="Execute Range sample",text="Click to edit the indicator for this sample."})
        samples[#samples+1]=sample
    end
    local targetHealth=U.Text(target,"", "body",70,65,width-85)
    Bar(target,70,91,width-85,22,targetHealth,"executeRangeTarget")
    U.Section(plates,"Enemy nameplates",14,12,width-28)
    local plateStatus=U.Text(plates,"", "caption",14,39,width-28)
    for i=1,2 do
        local y=67+(i-1)*62
        local label=U.Text(plates,"", "body",40,y,width-80);label:SetJustifyH("CENTER")
        Bar(plates,44,y+23,width-88,18,label,"executeRangeNameplates")
    end
    local note=U.Text(parent,"", "caption",14,376,width-28)
    U.OnRefresh(parent,function()
        local t=E.Get("threshold")/100;local values={t,math.min(1,t+.15),t/2}
        local labels={"Sample enemy · at threshold",t==1 and "Sample enemy · full health" or "Sample enemy · above threshold","Sample enemy · below threshold"}
        location:SetText(E.Get("target") and "Configured location · sample" or "Location disabled · sample")
        plateStatus:SetText(E.Get("nameplates") and "Configured location · sample" or "Location disabled · sample")
        for i,sample in ipairs(samples) do
            sample.health:SetWidth(math.max(.01,sample.width*values[i]))
            sample.label:SetText(("%s  ·  %g%%"):format(labels[i],values[i]*100))
            D.Preview(sample.decoration,sample.width,sample.height,values[i])
        end
        note:SetText("Isolated health samples · click a location to configure it. Appearance remains editable while disabled.")
    end)
end

S.Register("executeRange",function(w)
    U.CombatWorkspace(w,{
        previewTitle="Gameplay locations",previewHeight=430,preview=ExecutePreview,
        tabs={
            {key="range",label="Overview",groups={
                Group("Execute range",{"executeRange","executeRangeThreshold"}),
                Group("Locations",{"executeRangeTarget","executeRangeNameplates",{id="executeRange:ellesmereui-health-bars",height=68,controlWidth=220}}),
            },build=ExecuteDetails},
            {key="appearance",label="Appearance",groups={
                Group("Indicator",{"executeRangeAppearance","executeRangeColor","executeRangeOpacity","executeRangeTexture"}),
                Group("Reset",{"executeRange:execute-range-settings"}),
            }},
        },
    })
end)
