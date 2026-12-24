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
    local selected -- nothing is marked until a bar is clicked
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
    local class = R.ClassBarResources.Plain(select(2,UnitClass("player")))
    local overrides = {}
    for _,resource in ipairs(class and R.ClassBarResources.Offered(class) or {}) do
        local prefix = "classBarsOv"..resource.key:gsub("_","")
        local resetName = ("reset-"..resource.label):lower():gsub("[^%w]+","-"):gsub("-+$","")
        overrides[#overrides+1] = Group(resource.label,{prefix.."Source",prefix.."Color",prefix.."Text",prefix.."Show","classBarsLook:"..resetName})
    end
    w.combatTabByRoute = {classBars="overview",classBarsLayout="appearance",classBarsLook="appearance",classBarsEffects="behavior"}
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
            {key="appearance",label="Design",canvas=S.CombatDesign("classBars",w)},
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

-- The Design canvas's sample target frame and nameplate, so both tabs show the same thing.
local function ExecutePreview(parent,width,height,w)
    local D,E=R.ExecuteRangeDisplay,R.ExecuteRange
    local note=U.Text(parent,"", "caption",0,0,width)
    local stage=CreateFrame("Frame",nil,parent)
    local scale=math.min(2,width/186)
    stage:SetScale(scale); stage:SetSize(186,100); stage:SetPoint("TOP",parent,"TOP",0,-44/scale)
    local sample=S.ExecuteSample(stage)
    local inside=true
    local choices={}
    local function Draw()
        local t=E.Get("threshold")/100
        local fraction=inside and t/2 or math.min(1,math.max(t+.3,.85))
        sample.Set(fraction)
        for _,target in ipairs(sample.samples) do D.Preview(target.record,target.width,target.height,fraction) end
        for _,c in ipairs(choices) do c.button:SetSelected(c.inside==inside) end
        note:SetText(("Sample · execute range at %d%% · target frame %s · nameplates %s"):format(E.Get("threshold"),
            E.Get("target") and "on" or "off",E.Get("nameplates") and "on" or "off"))
    end
    local half=math.floor((width-8)/2)
    for i,entry in ipairs({{true,"Within range"},{false,"Above threshold"}}) do
        local choice={inside=entry[1]}
        choice.button=U.Button(parent,entry[2],(i-1)*(half+8),height-40,half,function() inside=choice.inside;Draw() end,"secondary",30)
        choices[i]=choice
    end
    for i,target in ipairs(sample.samples) do
        local hit=CreateFrame("Button",nil,target.bar)
        hit:SetAllPoints(); hit:SetFrameLevel(target.bar:GetFrameLevel()+10)
        hit:SetScript("OnClick",function() w:FocusSetting(i==1 and "executeRangeTarget" or "executeRangeNameplates") end)
        C.Tooltip(w.ctx,hit,{title="Execute Range sample",text="Click to edit the indicator for this sample."})
    end
    U.OnRefresh(parent,Draw)
end

S.Register("executeRange",function(w)
    U.CombatWorkspace(w,{
        previewTitle="Execute Range sample",previewHeight=330,preview=ExecutePreview,
        tabs={
            {key="range",label="Overview",groups={
                Group("Execute range",{"executeRange"}),
                Group("Locations",{"executeRangeTarget","executeRangeNameplates",{id="executeRange:ellesmereui-health-bars",height=68,controlWidth=220}}),
            },build=ExecuteDetails},
            {key="appearance",label="Design",canvas=S.CombatDesign("executeRange",w)},
        },
    })
end)
