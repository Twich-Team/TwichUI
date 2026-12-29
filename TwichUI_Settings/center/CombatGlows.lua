-- Action bar reminder configuration and isolated glow samples.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U = S.Components

local function Writable()
    return not S.reviewPrivacy and (not R.Profiles or R.Profiles.Available())
end
local function Choices(list, allowed)
    local out={}
    for _,e in ipairs(list) do
        if not allowed or allowed(e[1]) then out[#out+1]={value=e[1],label=e[2],tooltip=e[3]} end
    end
    return out
end
local function Seconds(values,zero)
    local out={}
    for _,v in ipairs(values) do out[#out+1]={value=v,label=v==0 and zero or v.." seconds"} end
    return out
end
local function Section(name)
    return function(row) return row.section and row.section:GetName()==name end
end
local function BarPreview(parent,width,height,w)
    local BG,D=R.BarGlows,R.BarGlowDraw
    local owner="settingsCenterBarSample"
    local selected=BG.BARS[1]
    local choices={}
    for _,bar in ipairs(BG.BARS) do choices[#choices+1]={value=bar,label=BG.BarLabel(bar)} end
    local picker=C.Dropdown(w.ctx,parent,width-28,choices,selected,function(bar) selected=bar; w:Refresh() end)
    U.Place(picker,parent,14,12)
    local dim=U.Text(parent,"","caption",14,52,width-28)
    local icons={135932,135987,136048,135995,135940}
    local size=math.min(52,math.floor((width-54)/#icons))
    local bar=CreateFrame("Frame",nil,parent)
    bar:SetSize(#icons*(size+5)-5,size); bar:SetPoint("CENTER",0,0)
    local buttons={}
    for i,texture in ipairs(icons) do
        local b=CreateFrame("Frame",nil,bar); U.Place(b,bar,(i-1)*(size+5),0,size,size)
        local back=b:CreateTexture(nil,"BACKGROUND"); back:SetAllPoints(); back:SetColorTexture(.03,.03,.03,1)
        local icon=b:CreateTexture(nil,"ARTWORK"); icon:SetTexture(texture); icon:SetPoint("TOPLEFT",2,-2); icon:SetPoint("BOTTOMRIGHT",-2,2)
        buttons[i]={frame=b,icon=icon}
    end
    U.Text(parent,"Illustrative action bar. Bar selection and idle fading update here.","caption",14,height-50,width-28)
    local hit=CreateFrame("Button",nil,buttons[3].frame)
    hit:SetAllPoints(); hit:SetFrameLevel(buttons[3].frame:GetFrameLevel()+10)
    local cue=U.PreviewCue(hit,w.ctx); cue(false)
    hit:HookScript("OnEnter",function() cue(true) end)
    hit:HookScript("OnLeave",function() cue(false) end)
    hit:SetScript("OnClick",function()
        if w.FocusSetting then w:FocusSetting("barGlows"..selected:sub(1,1):upper()..selected:sub(2).."On") end
    end)
    R.Interact.Tip(hit,"Action button sample","Click to adjust highlighting for the selected action bar.")
    local function Draw()
        local active=R:Enabled("barGlows") and BG.BarOn(selected) and BG.TypeEnabled("missingBuff")
        local alpha=R:Enabled("barGlows") and BG.BarFaded(selected) and BG.Get("fadedOpacity")/100 or 1
        dim:SetText((active and "Highlight enabled" or "Highlight disabled").."  ·  Idle opacity "..math.floor(alpha*100).."%")
        for i,b in ipairs(buttons) do b.icon:SetAlpha(i==3 and active and 1 or alpha) end
        if active and parent:IsVisible() then D.Request(owner,buttons[3].frame,BG.Style("missingBuff"))
        else D.Release(owner,buttons[3].frame) end
    end
    U.OnRefresh(parent,Draw); parent:HookScript("OnShow",Draw)
    parent:HookScript("OnHide",function() D.Release(owner,buttons[3].frame) end)
    w.review.barSample=function() selected=BG.BARS[1]; picker:SetValue(selected); Draw(); return true end
end
-- The look is edited on the Design tab, and Spells has its own workspace.
local function Behaviour(row)
    return row.section and row.section:GetName()=="Action bar glows" and row.id:sub(1,16)~="barGlowsStyle_"
        and row.id~="barGlows:spells-and-looks"
end
S.Register("barGlows",function(w)
    U.CombatWorkspace(w,{
        selector={"barGlows:spells-and-looks"},
        preview=BarPreview,previewTitle="Action bar sample",previewHeight=260,
        tabs={
            {key="appearance",label="Design",canvas=S.CombatDesign("barGlows",w)},
            {key="general",label="General",groups={
                {title="Action bar reminders",rows={"barGlows","barGlowsQuietInTowns",Behaviour}},
                {title="Message cards",rows={"barGlowsNoticeIcon","barGlowsNoticeFade","barGlowsNoticeSeconds","barGlows:sample-message"}},
            }},
            {key="conditions",label="Conditions",groups={
                {title="Group buffs",rows={"barGlowsPartyBuffs","barGlowsPartyGroupFrom","barGlowsRaidBuffs","barGlowsRaidGroupFrom"}},
                {title="Cooldowns, weapons and supplies",rows={"barGlowsCooldownsAtFightStart","barGlowsWeaponMain","barGlowsWeaponOff","barGlowsReagentBelow","barGlowsStockBelow"}},
            }},
            {key="bars",label="Action bars",groups={
                {title="Bars that glow",rows={Section("Bars that glow")}},
                {title="Fade inactive buttons",rows={Section("Faded until they glow")}},
            }},
        },
    })
end)
function S.HighlightGlowTarget(data)
    if data and data.item then return { item = data.item } end
    if data and data.spell then return { spell = data.spell } end
    local entry = data and data.entry
    return { spells = entry and entry.spells }
end

local function EntryIcon(data)
    if not data.key then return R.Icons.Path("barGlows",64) end
    local e=data.entry
    local spell=data.spell or (e and e.spells and e.spells[1])
    local item=data.item
    return (spell and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell))
        or (item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)) or 134400
end
S.Register("barGlowsSpells",function(w)
    local BG,Cat,D=R.BarGlows,R.BarGlowCatalog,R.BarGlowDraw
    local dataSource=R.BarGlowsSpellsPage
    local ctx,width=w.ctx,w.width
    w.hasWorkspace=true
    local kind=Cat.LIST_ORDER[1]
    local key,selectedData,mode=nil,nil,"look"
    local shelfW=math.floor(width*.30)
    local inspectorW=math.floor(width*.36)
    local canvasW=width-shelfW-inspectorW-24
    local canvasX=shelfW+12
    local inspectorX=canvasX+canvasW+12
    local height=650
    local shelf=U.Panel(w,0,0,shelfW,height)
    local canvas=U.Panel(w,canvasX,0,canvasW,height)
    local inspector=U.Panel(w,inspectorX,0,inspectorW,height)
    w:SetHeight(height+8)
    local Paint,PaintAdd
    local categoryChoices={}
    for _,v in ipairs(Cat.LIST_ORDER) do
        categoryChoices[#categoryChoices+1]={value=v,label=Cat.TYPE_INFO[v].label,tooltip=Cat.TYPE_INFO[v].tip}
    end
    U.Section(shelf,"Reminders",12,12,shelfW-24)
    local scroll,list
    local pick=C.Dropdown(ctx,shelf,shelfW-24,categoryChoices,kind,function(v)
        kind=v; key=nil; selectedData=nil; Paint(); scroll:SetVerticalScroll(0)
    end,{maxRows=9})
    U.Place(pick,shelf,12,48)
    local help=U.Text(shelf,"","caption",12,90,shelfW-24)
    scroll,list=C.Scroll(ctx,shelf); U.Place(scroll,shelf,12,153,shelfW-41,height-211)
    local cards={}
    local function Select(data)
        key=data.key; selectedData=data; if mode=="add" then mode="look" end; Paint()
    end
    local function IsEnabled(data)
        if data.key then return BG.SpellEnabled(kind,data.key) end
        return BG.TypeEnabled(kind)
    end
    local function Row(i)
        if cards[i] then return cards[i] end
        local rowW=shelfW-41
        local row=U.QuietCard(list,0,(i-1)*62,rowW,58,function(self) Select(self.data) end)
        row.icon=row:CreateTexture(nil,"ARTWORK"); U.Place(row.icon,row,7,11,33,33)
        row.name=U.Text(row,"","controlLabel",48,7,rowW-100); row.name:SetMaxLines(1)
        row.detail=U.Text(row,"","caption",48,30,rowW-60); row.detail:SetMaxLines(1)
        C.Tooltip(ctx,row,{title="Reminder",text=function() return row.data and (row.data.label.."\n"..row.detail:GetText()) or "" end})
        row.check=C.Check(ctx,row,"",false,function(v)
            if not Writable() or not row.data then return end
            if row.data.key then BG.SetSpellEnabled(kind,row.data.key,v) else BG.SetTypeEnabled(kind,v) end
            Paint()
        end,true,{compact=true,width=42,height=24}); U.Place(row.check,row,rowW-45,5)
        cards[i]=row; return row
    end
    local function PaintShelf()
        pick:SetValue(kind); help:SetText(Cat.TYPE_INFO[kind].tip)
        local entries=dataSource.EntriesOf(kind)
        local defaults={label="Category defaults"}
        table.insert(entries,1,defaults)
        selectedData=defaults
        for i,data in ipairs(entries) do
            if key==data.key then selectedData=data end
            local row=Row(i); row.data=data; row:Show(); row:SetSelected(key==data.key)
            row.icon:SetTexture(EntryIcon(data)); row.icon:SetAlpha(data.known==false and .5 or 1)
            row.name:SetText(data.label); row.name:SetAlpha(data.known==false and .6 or 1)
            local detail=data.key and (BG.SpellHasOwnLook(kind,data.key) and "Custom look" or "Inherited look") or "Shared appearance and alerts"
            if data.added then detail=detail.." · Added" end
            if data.known==false then detail=detail.." · Unavailable" end
            if data.found then detail=detail.." · On your bars" end
            if data.key and (kind=="lowReagent" or kind=="lowStock") then detail=detail.." · Below "..BG.Below(kind,data.key) end
            row.detail:SetText(detail); row.check:SetValue(IsEnabled(data)); row.check:SetEnabled(Writable())
        end
        if key~=selectedData.key then key=nil; cards[1]:SetSelected(true) end
        for i=#entries+1,#cards do cards[i].data=nil; cards[i]:Hide() end
        list:SetHeight(#entries*62); scroll:RequestLayout()
    end
    local canvasTitle=U.Section(canvas,"",14,12,canvasW-28)
    local caption=U.Text(canvas,"","caption",14,46,canvasW-28)
    local viewport=U.Panel(canvas,12,104,canvasW-24,226,"worked_iron")
    U.Text(viewport,"Appearance sample","caption",12,9,canvasW-48)
    local sample=CreateFrame("Frame",nil,viewport); sample:SetSize(76,76); sample:SetPoint("CENTER",0,4)
    if D.Sample then D.Sample(sample) end
    local actual=false
    local fitButton,actualButton
    local icon=sample:CreateTexture(nil,"ARTWORK"); icon:SetAllPoints(); icon:SetTexture(134400)
    local owner="settingsCenterGlowPreview"
    local sampleLabel=U.Text(viewport,"Sample shown regardless of reminder state","bodySmall",8,177,canvasW-40)
    sampleLabel:SetJustifyH("CENTER")
    fitButton=U.Button(canvas,"Fit",14,340,(canvasW-38)/2,function() actual=false; Paint() end,nil,28)
    actualButton=U.Button(canvas,"Actual size",24+(canvasW-38)/2,340,(canvasW-38)/2,function() actual=true; Paint() end,nil,28)
    local state=U.Text(canvas,"","body",14,388,canvasW-28)
    local hint=U.Text(canvas,"","caption",14,417,canvasW-28)
    local remove=U.Button(canvas,"Remove added reminder",14,504,canvasW-28,function()
        if not Writable() or not (key and selectedData and selectedData.added) then return end
        local targetKind,targetKey,label=kind,key,selectedData.label
        local generation=R.Profiles and R.Profiles.Generation()
        R.Interact.Confirm("TWICHUI_CENTER_GLOW_REMOVE","Remove "..label.." and its custom settings?",function()
            if BG.Remove(targetKind,targetKey) and kind==targetKind and key==targetKey then key=nil end
            Paint()
        end,{accept="Remove",valid=function()
            return Writable() and (not generation or generation==R.Profiles.Generation()) and BG.FindAdded(targetKind,targetKey)~=nil
        end})
    end,"destructive")
    local removeHint=U.Text(canvas,"Removes this added spell or item together with its own settings.","caption",14,542,canvasW-28)
    local add=U.Button(canvas,"Add a spell or item",14,height-46,canvasW-28,function() mode="add"; Paint() end,"primary")
    local function Style()
        return BG.Style(kind,key)
    end
    local test
    if C.HighlightTestButton then
        test = C.HighlightTestButton(ctx, canvas, canvasW-28, function()
            return Style(), S.HighlightGlowTarget(selectedData)
        end)
        U.Place(test, canvas, 14, 464)
    end
    local function PaintCanvas()
        if test then test:SetEnabled(not S.reviewPrivacy and not InCombatLockdown()) end
        canvasTitle:SetText(selectedData.label)
        caption:SetText(key and (BG.SpellHasOwnLook(kind,key) and "Custom settings for this reminder" or "Follows the category defaults") or Cat.TYPE_INFO[kind].label)
        icon:SetTexture(EntryIcon(selectedData))
        local size=actual and 40 or 112
        if sample:GetWidth()~=size then sample:SetSize(size,size) end
        fitButton:SetSelected(not actual); actualButton:SetSelected(actual)
        state:SetText(IsEnabled(selectedData) and "Enabled" or "Disabled")
        hint:SetText(key and (BG.TypeEnabled(kind) and "This reminder uses the category's conditions unless you override them." or "The category is disabled. Enable it to receive reminders.") or "Category settings apply to every reminder that inherits them.")
        remove:SetShown(selectedData.added==true); remove:SetEnabled(Writable()); removeHint:SetShown(selectedData.added==true)
        add:SetEnabled(Writable())
        if viewport:IsVisible() then D.Request(owner,sample,Style()) end
    end
    viewport:HookScript("OnHide",function() D.Release(owner,sample) end)
    viewport:HookScript("OnShow",function() if selectedData then PaintCanvas() end end)
    local hit=CreateFrame("Button",nil,sample); hit:SetAllPoints(); hit:SetFrameLevel(sample:GetFrameLevel()+10)
    hit:SetScript("OnClick",function() BG.sampleKind,BG.sampleKey=kind,key; R:OpenSettings("barGlows","barGlowsStyle_look") end)
    R.Interact.Tip(hit,"Glow sample","Click to edit its look on the canvas.")
    U.Section(inspector,"Reminder inspector",14,12,inspectorW-28)
    local tabW=(inspectorW-38)/2
    local lookBtn=U.Button(inspector,"Appearance",14,48,tabW,function() mode="look"; Paint() end)
    local alertBtn=U.Button(inspector,"Conditions and alerts",24+tabW,48,tabW,function() mode="alerts"; Paint() end)
    local bodyW=inspectorW-28
    local function Body()
        local pane=CreateFrame("Frame",nil,inspector); U.Place(pane,inspector,14,96,bodyW,height-150); return pane
    end
    local look,alerts,adding=Body(),Body(),Body()
    local controls,paintLabels,lastValues,inheritance={},{},{},{}
    local function SetField(field,v)
        if not Writable() then return end
        if key then BG.SetSpellField(kind,key,field,v) else BG.SetTypeField(kind,field,v) end
        Paint()
    end
    local cw=math.floor(bodyW*.59)
    local function Field(pane,field,label,y,control)
        local labelFrame=U.Text(pane,label,"body",24,y+6,bodyW-cw-34)
        U.Place(control,pane,bodyW-cw,y)
        controls[field]=control; paintLabels[field]=labelFrame
        if BG.STYLE_FIELDS[field] then
            local button=U.Button(pane,"",0,y+4,20,function()
                if Writable() and key and BG.SpellField(kind,key,field)~=nil then BG.SetSpellField(kind,key,field,nil);Paint() end
            end,"secondary",23)
            local glyph,setGlyph=C.EditorGlyph(ctx,button,"inherited",13,"supportText");glyph:SetPoint("CENTER")
            C.Tooltip(ctx,button,{title=label,text=function()
                if key and BG.SpellField(kind,key,field)~=nil then return "Customized. Click to restore this field from category defaults." end
                return "Inherited. Change the control to customize this field for the selected reminder."
            end})
            inheritance[field]={button=button,setGlyph=setGlyph}
        end
    end
    local function Drop(pane,field,label,y,choice)
        Field(pane,field,label,y,C.Dropdown(ctx,pane,cw,choice,nil,function(v) SetField(field,v) end,{maxRows=8,searchable=field=="sound"}))
    end
    local function Range(pane,field,label,y,lo,hi,step,change)
        local slider=(cw>=214 and C.NumericSlider or C.Stepper)(ctx,pane,cw,lo,hi,step,lo,change or function(v) SetField(field,v) end)
        Field(pane,field,label,y,slider)
    end
    U.Section(look,"Glow style",0,0,bodyW)
    local summary=U.Text(look,"","body",0,38,bodyW)
    local function Design()
        BG.sampleKind,BG.sampleKey=kind,key
        R:OpenSettings("barGlows","barGlowsStyle_look")
    end
    local edit=U.Button(look,"Edit this look on the canvas",0,74,bodyW,Design,"primary")
    local LOOK_NAMES={look="Artwork",motion="Motion",color="Custom / alert color",opacity="Strength",size="Size",speed="Speed",
        halo="Halo strength",trail="Trail intensity",thickness="Pixel thickness"}
    local own={}
    for i,field in ipairs({"look","motion","color","opacity","size","speed","halo","trail","thickness"}) do
        local row=CreateFrame("Frame",nil,look); row:SetSize(bodyW,28)
        local label=U.Text(row,LOOK_NAMES[field].." · customized","body",0,5,bodyW-100)
        local restore=U.Button(row,"Restore",bodyW-92,1,92,function()
            if Writable() and key then BG.SetSpellField(kind,key,field,nil); Paint() end
        end,"secondary",24)
        C.Tooltip(ctx,restore,{title=LOOK_NAMES[field],text="Follow the category default again."})
        own[i]={field=field,row=row,restore=restore}
    end
    U.Section(alerts,"When to alert",0,0,bodyW)
    Drop(alerts,"when","When to glow",38,function() return Choices(BG.WHENS,function(v) return BG.WhenFits(kind,v) end) end)
    Drop(alerts,"glowTime","Glow duration",84,Seconds(BG.GLOW_TIMES,"Until done"))
    Drop(alerts,"repeat","Repeat",130,Seconds(BG.REPEATS,"Off"))
    Range(alerts,"below","Low quantity below",176,0,1000,1,function(v) if Writable() and key then BG.SetBelow(kind,key,v); Paint() end end)
    U.Section(alerts,"Notification",0,234,bodyW)
    local message=C.Check(ctx,alerts,"Show a message",false,function(v) SetField("message",v) end,true)
    U.Place(message,alerts,0,274,bodyW,30); controls.message=message
    local function Sounds()
        local out={{id=BG.NO_SOUND,name="None",category="Silent"}}
        local sound=key and Style().sound
        for _,c in ipairs(R:SoundChoices(sound and sound~=BG.NO_SOUND and sound or nil)) do
            out[#out+1]={id=c[1],name=c[2],path=R:ResolveSound(c[1]),category="Sounds"}
        end
        return out
    end
    Field(alerts,"sound","Alert sound",320,C.MediaSelector(ctx,alerts,cw,"sound",BG.NO_SOUND,
        function(v) SetField("sound",v) end,{onlyEntries=true,entries=Sounds,default=BG.NO_SOUND}))
    local play=U.Button(alerts,"Play selected sound",0,366,bodyW,function()
        local path=R:ResolveSound(Style().sound)
        if path and PlaySoundFile then PlaySoundFile(path,"SFX") end
    end)
    local reset=U.Button(inspector,"",14,height-46,math.min(bodyW,195),function()
        if not Writable() then return end
        local targetKind,targetKey,generation=kind,key,R.Profiles.Generation()
        R.Interact.Confirm("TWICHUI_CENTER_GLOW_RESTORE",targetKey and "Restore this reminder's inherited appearance and alerts?" or "Restore the shipped defaults for this category?",function()
            if targetKey then BG.ResetSpell(targetKind,targetKey) else BG.ResetType(targetKind) end
            Paint()
        end,{accept="Restore",valid=function()return Writable() and generation==R.Profiles.Generation() end})
    end)
    local resetHint=U.Text(inspector,"","caption",14,height-95,bodyW)
    local function PaintInspector()
        local style=Style(); local enabled=Writable()
        lookBtn:SetSelected(mode=="look"); alertBtn:SetSelected(mode=="alerts")
        look:SetShown(mode=="look"); alerts:SetShown(mode=="alerts"); adding:SetShown(mode=="add")
        reset:SetShown(mode~="add"); resetHint:SetShown(mode~="add")
        for field,control in pairs(controls) do
            local active=enabled
            if field=="color" then
                if lastValues.color~=style.color then
                    local a,r,g,b=style.color:match("^(%x%x)(%x%x)(%x%x)(%x%x)$")
                    control:SetValue(tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255,tonumber(a,16)/255)
                    lastValues.color=style.color
                end
            elseif field=="below" then
                local applies=key~=nil and (kind=="lowReagent" or kind=="lowStock")
                control:SetShown(applies); paintLabels.below:SetShown(applies)
                control:SetValue(applies and BG.Below(kind,key) or 0); active=enabled and applies
            else
                if lastValues[field]~=style[field] then control:SetValue(style[field]); lastValues[field]=style[field] end
                if field=="speed" then active=enabled and style.motion~="still" end
                if field=="thickness" then active=enabled and style.look=="pixel" end
            end
            if control.SetEnabled then control:SetEnabled(active) end
            if paintLabels[field] then paintLabels[field]:SetAlpha(active and 1 or .5) end
            local state=inheritance[field]
            if state then
                local own=key and BG.SpellField(kind,key,field)~=nil
                state.button:SetShown(key~=nil)
                state.button:SetEnabled(enabled and own==true)
                if state.own~=own then state.own=own;state.setGlyph(own and "override" or "inherited",own and "accentText" or "supportText") end
            end
        end
        local customized=0
        for _,entry in ipairs(own) do
            local mine=key~=nil and BG.SpellField(kind,key,entry.field)~=nil
            entry.row:SetShown(mine)
            if mine then
                U.Place(entry.row,look,0,120+customized*30); customized=customized+1
                entry.restore:SetEnabled(enabled)
            end
        end
        summary:SetText(not key and "The starting look for every reminder in this category."
            or customized==0 and "Follows the category's look." or "This reminder has its own look:")
        edit:SetEnabled(enabled)
        play:SetEnabled(style.sound~=BG.NO_SOUND and R:ResolveSound(style.sound)~=nil)
        reset:SetEnabled(enabled and (not key or BG.SpellHasOwnLook(kind,key))); reset:SetLabel(key and "Use category defaults" or "Restore defaults")
        resetHint:SetText(key and "Restores inherited appearance, alerts and quantity limit." or "Restores the shipped style for this category.")
    end
    U.Section(adding,"Add a reminder",0,0,bodyW)
    local addKind,addSlot="readyCooldown","both"
    local addChoices={}
    for _,v in ipairs(BG.ADDABLE_ORDER) do addChoices[#addChoices+1]={value=v,label=Cat.TYPE_INFO[v].label,tooltip=Cat.TYPE_INFO[v].tip} end
    U.Text(adding,"Reminder category","body",0,40,bodyW)
    local addKindControl=C.Dropdown(ctx,adding,bodyW,addChoices,addKind,function(v) addKind=v; PaintAdd() end)
    U.Place(addKindControl,adding,0,63)
    U.Text(adding,"Spell or item","body",0,110,bodyW)
    local picked,buff,notice
    local input=C.EntitySelector(adding,{kinds={"spell","item"},width=bodyW,ctx=ctx,prompt="Choose a spell or item",
        validate=function(entity)
            if not BG.ADDABLE[addKind][entity.kind] then return false,"This category does not accept "..(entity.kind=="item" and "items." or "spells.") end
            return true
        end,
        onSelect=function(entity) picked=entity; notice:SetText(""); PaintAdd() end})
    U.Place(input,adding,0,133)
    local handLabel=U.Text(adding,"Weapon hand","body",0,200,bodyW)
    local hand=C.Dropdown(ctx,adding,bodyW,{{value="both",label="Either hand"},{value="mainHand",label="Main hand"},{value="offHand",label="Off hand"}},addSlot,function(v) addSlot=v end)
    U.Place(hand,adding,0,223)
    local auraLabel=U.Text(adding,"Buff it applies (optional)","body",0,200,bodyW)
    local aura=C.EntitySelector(adding,{kinds={"spell"},width=bodyW,ctx=ctx,prompt="Same as the item's spell",
        onSelect=function(entity) buff=entity end,onClear=function() buff=nil end})
    U.Place(aura,adding,0,223)
    notice=U.Text(adding,"","caption",0,332,bodyW)
    local function Add()
        if not Writable() then return end
        if not picked then notice:SetText("Choose a spell or item first."); return end
        local id,as=picked.id,picked.kind
        if not BG.ADDABLE[addKind][as] then notice:SetText("That reminder category does not accept this kind of entry."); return end
        local entry={kind=addKind}
        if as=="spell" then
            if not R.BarGlowState.Display(id) then notice:SetText("The game does not recognize that spell ID."); return end
            entry.spell=id
        else
            entry.item=id
            if addKind=="missingBuff" and buff then entry.aura=buff.id end
        end
        if addKind=="weaponBuff" then entry.slot=addSlot end
        local ok,result=BG.Add(entry)
        if not ok then
            local reasons={builtin="Already in this category. Use its existing row.",duplicate="Already added to this category.",full="The list is full. Remove an added reminder first.",invalid="The reminder could not be added with those parameters."}
            notice:SetText(reasons[result] or "The reminder could not be added."); return
        end
        picked,buff=nil,nil; input:SetValue(nil); aura:SetValue(nil); notice:SetText("")
        kind,key,mode=addKind,result,"look"; Paint()
        for i,row in ipairs(cards) do
            if row.data and row.data.key==key then scroll:SetVerticalScroll(math.max(0,(i-1)*62-scroll:GetHeight()+62)); break end
        end
    end
    local addConfirm=U.Button(adding,"Add reminder",0,290,bodyW,Add,"primary")
    PaintAdd=function()
        addKindControl:SetValue(addKind); input:Refresh()
        hand:SetShown(addKind=="weaponBuff"); handLabel:SetShown(addKind=="weaponBuff")
        local showAura=addKind=="missingBuff" and picked~=nil and picked.kind=="item"
        aura:SetShown(showAura); auraLabel:SetShown(showAura)
        addConfirm:SetEnabled(Writable() and picked~=nil)
    end
    Paint=function() PaintShelf(); PaintCanvas(); PaintInspector(); PaintAdd() end
    U.OnRefresh(w,Paint); Paint()
    local pending,unsubscribe
    w:HookScript("OnShow",function()
        if not unsubscribe then
            unsubscribe=BG.Subscribe(function()
                if pending or not w:IsVisible() then return end
                pending=C_Timer.NewTimer(0,function() pending=nil; if w:IsVisible() then Paint() end end)
            end)
        end
        Paint()
    end)
    w:HookScript("OnHide",function()
        if pending then pending:Cancel(); pending=nil end
        if unsubscribe then unsubscribe();unsubscribe=nil end
    end)
    w.review.showEntryStyle=function()
        local entry=dataSource.EntriesOf(kind)[1]; if not entry then return false end
        key=entry.key; mode="look"; Paint(); return true
    end
    w.review.showCategoryStyle=function() key=nil; mode="look"; Paint(); return true end
    w.review.actualSample=function() actual=true; Paint(); return true end
    w.review.showConditions=function() mode="alerts"; Paint(); return true end
    w.review.showAdd=function() mode="add"; Paint(); return true end
end)
