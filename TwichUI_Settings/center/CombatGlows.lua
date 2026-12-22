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
S.Register("barGlows",function(w)
    U.CombatWorkspace(w,{
        preview=BarPreview,previewTitle="Action bar sample",previewHeight=260,
        tabs={
            {key="general",label="General",groups={
                {title="Action bar reminders",rows={"barGlows","barGlowsQuietInTowns","barGlows:spells-and-looks",Section("Action bar glows")}},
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
local function EntryIcon(data)
    if not data.key then return R.Icons.Path("barGlows",64) end
    local e=data.entry
    local spell=data.spell or (e and e.spells and e.spells[1])
    local item=data.item
    return (spell and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell))
        or (item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)) or 134400
end
local function TakeCursor(box)
    if not GetCursorInfo then return end
    local what,a,_,c=GetCursorInfo()
    if what=="spell" and c then box:SetText("spell:"..c)
    elseif what=="item" and a then box:SetText("item:"..a)
    else return end
    if ClearCursor then ClearCursor() end
end
S.Register("barGlowsSpells",function(w)
    local BG,Cat,D=R.BarGlows,R.BarGlowCatalog,R.BarGlowDraw
    local dataSource=R.BarGlowsSpellsPage
    local ctx,width=w.ctx,w.width
    w.hasWorkspace=true
    local kind=Cat.LIST_ORDER[1]
    local key,selectedData,mode=nil,nil,"look"
    local shelfW=math.floor(width*.25)
    local inspectorW=math.floor(width*.37)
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
    U.Button(shelf,"General settings",12,height-46,shelfW-24,function() U.Go("barGlows") end)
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
        if key then return BG.Style(kind,key) end
        local out={}; for _,field in ipairs(BG.STYLE_ORDER) do out[field]=BG.TypeField(kind,field) end
        return out
    end
    local function PaintCanvas()
        canvasTitle:SetText(selectedData.label)
        caption:SetText(key and (BG.SpellHasOwnLook(kind,key) and "Custom settings for this reminder" or "Follows the category defaults") or Cat.TYPE_INFO[kind].label)
        icon:SetTexture(EntryIcon(selectedData))
        local size=actual and 40 or 76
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
    hit:SetScript("OnClick",function() mode="look"; Paint() end)
    R.Interact.Tip(hit,"Glow sample","Click to edit its appearance.")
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
    Drop(look,"look","Artwork",38,Choices(BG.LOOKS))
    Drop(look,"motion","Motion",84,Choices(BG.MOTIONS))
    Field(look,"color","Color",130,C.ColorPicker(ctx,look,cw,{value={1,1,1,1},commit=function(r,g,b,a)
        SetField("color",("%02x%02x%02x%02x"):format(math.floor((a or 1)*255+.5),math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5)))
    end}))
    Range(look,"opacity","Strength (%)",176,10,100,5)
    Range(look,"size","Size (%)",222,70,170,5)
    Range(look,"speed","Speed (%)",268,25,300,5)
    Range(look,"thickness","Pixel thickness",314,1,6,1)
    U.Text(look,"Speed applies to moving and breathing glows. Thickness applies to pixel borders.","caption",0,370,bodyW)
    U.Section(alerts,"When to alert",0,0,bodyW)
    Drop(alerts,"when","When to glow",38,function() return Choices(BG.WHENS,function(v) return BG.WhenFits(kind,v) end) end)
    Drop(alerts,"glowTime","Glow duration",84,Seconds(BG.GLOW_TIMES,"Until done"))
    Drop(alerts,"repeat","Repeat",130,Seconds(BG.REPEATS,"Off"))
    Range(alerts,"below","Low quantity below",176,0,1000,1,function(v) if Writable() and key then BG.SetBelow(kind,key,v); Paint() end end)
    U.Section(alerts,"Notification",0,234,bodyW)
    local message=C.Check(ctx,alerts,"Show a message",false,function(v) SetField("message",v) end,true)
    U.Place(message,alerts,0,274,bodyW,30); controls.message=message
    Drop(alerts,"sound","Alert sound",320,function()
        local out={{value=BG.NO_SOUND,label="None"}}
        local sound=Style().sound
        for _,c in ipairs(R:SoundChoices(sound~=BG.NO_SOUND and sound or nil)) do out[#out+1]={value=c[1],label=c[2]} end
        return out
    end)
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
        play:SetEnabled(style.sound~=BG.NO_SOUND and R:ResolveSound(style.sound)~=nil)
        reset:SetEnabled(enabled and (not key or BG.SpellHasOwnLook(kind,key))); reset:SetLabel(key and "Use category defaults" or "Restore defaults")
        resetHint:SetText(key and "Restores inherited appearance, alerts and quantity limit." or "Restores the shipped style for this category.")
    end
    U.Section(adding,"Add a reminder",0,0,bodyW)
    local addKind,addAs,addSlot="readyCooldown","spell","both"
    local addChoices={}
    for _,v in ipairs(BG.ADDABLE_ORDER) do addChoices[#addChoices+1]={value=v,label=Cat.TYPE_INFO[v].label,tooltip=Cat.TYPE_INFO[v].tip} end
    U.Text(adding,"Reminder category","body",0,40,bodyW)
    local addKindControl=C.Dropdown(ctx,adding,bodyW,addChoices,addKind,function(v) addKind=v; PaintAdd() end)
    U.Place(addKindControl,adding,0,63)
    U.Text(adding,"Spell or item","body",0,108,bodyW)
    local asControl=C.Dropdown(ctx,adding,bodyW,{{value="spell",label="Spell"},{value="item",label="Item"}},addAs,function(v) addAs=v; PaintAdd() end)
    U.Place(asControl,adding,0,131)
    U.Text(adding,"ID, link or drag from your spellbook or bags","body",0,175,bodyW)
    local input=C.Input(ctx,adding,bodyW,"",nil,function(v) return v=="" or dataSource.ParseId(v)~=nil end)
    U.Place(input,adding,0,201); input:SetMaxLetters(200)
    input:SetScript("OnReceiveDrag",TakeCursor); input:HookScript("OnMouseDown",function(self) if GetCursorInfo and GetCursorInfo() then TakeCursor(self) end end)
    local handLabel=U.Text(adding,"Weapon hand","body",0,247,bodyW)
    local hand=C.Dropdown(ctx,adding,bodyW,{{value="both",label="Either hand"},{value="mainHand",label="Main hand"},{value="offHand",label="Off hand"}},addSlot,function(v) addSlot=v end)
    U.Place(hand,adding,0,270)
    local auraLabel=U.Text(adding,"Buff spell ID (optional)","body",0,247,bodyW)
    local aura=C.Input(ctx,adding,bodyW,""); U.Place(aura,adding,0,270)
    R.Interact.Tip(aura,"Buff spell","If the item applies a different spell, enter that buff's ID. Leave blank for the item's own spell.")
    local notice=U.Text(adding,"","caption",0,365,bodyW)
    local function Add()
        if not Writable() then return end
        local id,as=dataSource.ParseId(input:GetText()); as=as or addAs
        if not id then notice:SetText("Enter a spell or item ID, paste a link, or drag it here."); return end
        if not BG.ADDABLE[addKind][as] then notice:SetText("That reminder category does not accept this kind of entry."); return end
        local entry={kind=addKind}
        if as=="spell" then
            if not R.BarGlowState.Display(id) then notice:SetText("The game does not recognize that spell ID."); return end
            entry.spell=id
        else
            if not (C_Item and C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(id)) then notice:SetText("The game does not recognize that item ID."); return end
            entry.item=id
            if addKind=="missingBuff" and aura:GetText()~="" then
                entry.aura=dataSource.ParseId(aura:GetText())
                if not entry.aura then notice:SetText("Enter a valid buff spell ID or leave it blank."); return end
            end
        end
        if addKind=="weaponBuff" then entry.slot=addSlot end
        local ok,result=BG.Add(entry)
        if not ok then
            local reasons={builtin="Already in this category. Use its existing row.",duplicate="Already added to this category.",full="The list is full. Remove an added reminder first.",invalid="The reminder could not be added with those parameters."}
            notice:SetText(reasons[result] or "The reminder could not be added."); return
        end
        input:SetText(""); aura:SetText(""); input:ClearFocus(); notice:SetText("")
        kind,key,mode=addKind,result,"look"; Paint()
        for i,row in ipairs(cards) do
            if row.data and row.data.key==key then scroll:SetVerticalScroll(math.max(0,(i-1)*62-scroll:GetHeight()+62)); break end
        end
    end
    local addConfirm=U.Button(adding,"Add reminder",0,321,bodyW,Add,"primary")
    input:SetScript("OnEnterPressed",Add)
    PaintAdd=function()
        local can=BG.ADDABLE[addKind]
        if not can[addAs] then addAs=can.spell and "spell" or "item" end
        addKindControl:SetValue(addKind); asControl:SetValue(addAs); asControl:SetEnabled(can.spell and can.item and Writable())
        hand:SetShown(addKind=="weaponBuff"); handLabel:SetShown(addKind=="weaponBuff")
        local showAura=addKind=="missingBuff" and addAs=="item"
        aura:SetShown(showAura); auraLabel:SetShown(showAura)
        addConfirm:SetEnabled(Writable())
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
