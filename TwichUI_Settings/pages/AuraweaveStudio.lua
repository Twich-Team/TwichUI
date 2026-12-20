-- Local Studio coordination: transient selection, bounded edits and explicit import review.
-- Feature configuration and history belong to AuraweaveConfig; the large Kit shell owns navigation.
local R = TwichUI
local S = { HEIGHT = 630, AURAS_HEIGHT = 620, POSITION_HEIGHT = 630, PROFILES_HEIGHT = 860 }
R.AuraweaveStudio = S
local scope, part, showAll = "all", "bars", true
local frame, profiles, position, auras, edit, dragging, editTimer, refreshTimer, prepared, importGeneration
local generation = 0
local inspector, RefreshPanel, LayoutDesign, LayoutPosition, LayoutAuras, LayoutProfiles
local PARTS = {{"bars","Bars"},{"background","Background"},{"fill","Fill"},{"icon","Icon"},{"name","Name"},{"duration","Duration"},{"stacks","Stacks"},{"border","Border"},{"motion","Motion"}}
S.PARTS = PARTS
local validParts = {}; for _,v in ipairs(PARTS) do validParts[v[1]]=true end
local function CancelColor()
    local G=R.SettingsWidgets
    if G and G.ColorPicker then G.ColorPicker.Cancel() end
end
local function C() return R.AuraweaveConfig end
local function ProfileGeneration() return R.Profiles and R.Profiles.Generation and R.Profiles.Generation() or 0 end
function S.Scope() return scope end
function S.Part() return part end
function S.ShowAll() return showAll end
function S.Visible(id) return showAll or id == part end

function S.FinishEdit()
    dragging=false
    if editTimer then editTimer:Cancel(); editTimer=nil end
    if edit then edit=false; C().EndEdit() end
end
function S.BeginDrag()
    if dragging then return end
    S.FinishEdit(); dragging=true; edit=true; C().BeginEdit()
end
function S.EndDrag() dragging=false; S.FinishEdit() end
function S.Set(key,value,scoped,continuous)
    local target = scoped and scope or "all"
    if continuous then
        if not edit then edit=true; C().BeginEdit() end
        if editTimer then editTimer:Cancel() end
        if not dragging then
            local pg=ProfileGeneration()
            editTimer=C_Timer.NewTimer(.35,function()
                editTimer=nil
                if pg == ProfileGeneration() then S.FinishEdit() else edit=false end
            end)
        end
    else S.EndDrag() end
    return C().Set(key,value,target)
end

local function RefreshOwned()
    local K = R.SettingsKit
    for _,setting in ipairs(K.settings) do
        if setting.id and setting.id:find("^auraweave") then setting:NotifyUpdate() end
    end
    K.RefreshOverview()
end
function S.QueueRefresh()
    if refreshTimer then return end
    local token=generation
    refreshTimer=C_Timer.NewTimer(0,function()
        refreshTimer=nil
        if token~=generation then return end
        if frame and frame:IsVisible() then
            frame.preview:Invalidate(); S.RefreshFrame(); RefreshOwned()
        end
        if profiles and profiles:IsVisible() then S.RefreshProfiles(); RefreshOwned() end
        if position and position:IsVisible() then S.RefreshPosition(); RefreshOwned() end
        if auras and auras:IsVisible() then S.RefreshAuras(); RefreshOwned() end
    end)
end
function S.Select(id)
    if id=="text" then id="name" end
    if id=="time" then id="duration" end
    if id=="track" then id="background" end
    if not validParts[id] then return false end
    CancelColor(); S.EndDrag(); part,showAll=id,false
    if frame then
        frame.preview:Select(id)
        if inspector then inspector.scroll:SetVerticalScroll(0) end
    end
    S.QueueRefresh(); return true
end
function S.SetScope(id)
    if id~="all" and id~="helpful" and id~="harmful" then return false end
    CancelColor(); S.EndDrag(); scope=id; S.QueueRefresh(); return true
end
function S.SetShowAll(value) showAll=value==true; S.QueueRefresh() end
function S.OnShow()
    -- Search targets the hosted control; normal navigation preserves context.
    showAll=true
end
function S.Stop()
    CancelColor(); S.EndDrag(); generation=generation+1
    if refreshTimer then refreshTimer:Cancel(); refreshTimer=nil end
    if frame then frame.preview:Stop() end
end
function S.Preset(id) CancelColor(); S.FinishEdit(); return C().ApplyPreset(id,scope) end
function S.Undo() CancelColor(); S.FinishEdit(); return C().Undo() end
function S.Redo() CancelColor(); S.FinishEdit(); return C().Redo() end
function S.Reset(section)
    CancelColor(); S.FinishEdit()
    local target = section=="design" and scope or "all"
    local pg=ProfileGeneration()
    local what = section=="all" and "all Auraweave settings (design, filters and position)" or (section .. " settings for " .. target)
    R.Interact.Confirm("TWICHUI_AURAWEAVE_RESET","Restore " .. what .. "? The enable switch stays unchanged.",function()
        if pg~=ProfileGeneration() then return end
        C().Reset(section,target)
    end,{accept="Restore defaults"})
end


-- UI implementation follows.
-- Control metadata is shared by the hosted editor and Kit's searchable/resettable proxies.
-- Configuration remains in core; describing or opening this editor never writes defaults.
local controls, byKey = {}, {}
S.Controls, S.ControlByKey = controls, byKey
local function Control(context,key,label,kind,tip,advanced,choices,when)
    local d={context=context,key=key,label=label,kind=kind,tip=tip,advanced=advanced,choices=choices,when=when,
        scoped=context~="auras" and context~="position"}
    controls[#controls+1]=d; byKey[key]=d
    return d
end
local function Add(context,key,label,kind,advanced,tip,choices,when)
    return Control(context,key,label,kind,tip,advanced,choices,when)
end
Add("bars","preset","Appearance preset","preset",false,"Changes appearance only. Filters and position stay as configured.")
Add("bars","height","Height · px","slider",false,"Text and icons fit within the configured row.")
Add("bars","spacing","Between bars · px","slider",false)
Add("bars","groupSpacing","Between groups · px","slider",false)
Add("bars","opacity","Overall opacity · %","slider",false,"Includes icons and text. Keep enough contrast for gameplay.")
Add("background","track","Background texture","track",false)
Add("background","backgroundColor","Background color","color",false)
Add("background","backgroundOpacity","Background opacity · %","slider",false)
Add("background","border","Subtle border","check",true,"Edit its material, color and thickness in Border.")
Add("fill","fillTexture","Fill texture","fill",false,"Built-in ink includes configured static detail layers. Minimal and external shared media keep their selected art without baked wisps, motes or luminous edges; moving overlays are preview effects.")
Add("fill","palette","Fixed palette","palette",false,"A fixed artistic palette. Group uses helpful/harmful colors; no spell-school inference.")
Add("fill","brightness","Brightness · %","slider",false)
Add("fill","fillOpacity","Fill opacity · %","slider",false)
Add("fill","fillColor","Custom fill color","color",true,nil,nil,function() return C().Get("palette",scope)=="custom" end)
Add("fill","helpfulColor","Helpful group color","color",true)
Add("fill","harmfulColor","Harmful group color","color",true)
Add("fill","fillDirection","Fill direction","choice",true)
Add("icon","icon","Show spell icon","check",false)
Add("icon","iconSide","Position","choice",false)
Add("icon","iconSize","Icon size · px","slider",false,"0 matches the bar height. The effective icon stays within the row.")
Add("icon","iconGap","Icon spacing · px","slider",true)
Add("icon","iconInset","Crop inset · %","slider",true)
Add("icon","iconBorder","Frame icon","check",true)
Add("icon","iconBorderThickness","Frame thickness · px","slider",true)
Add("icon","iconBorderColor","Frame color","color",true)
Add("name","name","Show spell name","check",false)
Add("duration","duration","Show duration","check",false)
Add("stacks","stacks","Show stack count","check",false)
-- Shared typography is available under Name; each region can opt into its own complete style.
Add("name","fontFamily","Shared font","font",false)
Add("name","fontSize","Shared size · px","slider",false)
Add("name","fontColor","Shared text color","color",false)
Add("name","fontAlign","Shared alignment","choice",true)
Add("name","fontOutline","Shared outline","choice",true)
Add("name","fontShadow","Shared shadow","check",true)
Add("name","fontShadowColor","Shared shadow color","color",true)
for _,region in ipairs({"name","duration","stacks"}) do
    local label=region=="name" and "Name" or (region=="duration" and "Duration" or "Stack count")
    Add(region,region.."Style","Style "..label:lower().." independently","check",region=="name",
        "Off inherits shared typography. Name holds the shared font controls.")
    local function Independent() return C().Get(region.."Style",scope)==true end
    for _,field in ipairs({{"FontFamily","Font","font"},{"FontSize","Size · px","slider"},{"FontColor","Text color","color"},
        {"FontAlign","Alignment","choice"},{"FontOutline","Outline","choice"},{"FontShadow","Shadow","check"},{"FontShadowColor","Shadow color","color"}}) do
        Add(region,region..field[1],label.." · "..field[2]:lower(),field[3],true,nil,nil,Independent)
    end
end
Add("duration","durationFormat","Duration format","choice",false,"Uses the native formatter. Preview samples illustrate the selected format.")
Add("duration","lowTimeColorEnabled","Low-time text color","check",false,"The native remaining-duration color curve can emphasize the duration text.")
Add("duration","warningSeconds","Low-time threshold · sec","slider",true)
Add("duration","lowTimeColor","Low-time color","color",true)
Add("border","borderMaterial","Material","choice",false)
-- Border visibility is registered once, and also shown at the top of the Border inspector.
Add("border","borderColor","Border color","color",false)
Add("border","borderThickness","Thickness · px","slider",false)
Add("motion","motion","Motion","choice",false,"Static, Subtle or Enhanced. Live effects use source-supported native facilities; client qualification is pending.")
Add("motion","reducedMotion","Reduce motion","check",false,"Stops the native pulse and preview decoration. Settings’ Reduce window motion affects the preview only; sample playback remains controllable.")
Add("motion","motionIntensity","Intensity · %","slider",false)
Add("motion","assignmentFlash","Assignment cue · unavailable","check",true,
    "The native assignment interface exists, but independent color composition is not qualified. The preview demonstrates application cues.",nil,function()
        local N=R.AuraweaveNative
        local status=N and N.Status and N.Status() or {}
        local motion=status.motion and (status.motion[scope] or status.motion.harmful)
        return motion and motion.assignmentSupported==true or false
    end)
Add("motion","fxTheme","Ink theme","choice",true,"A fixed artistic choice; Group uses the configured aura group. Native static details apply to built-in ink. Minimal and external shared media keep their selected art.")
Add("motion","edgeGlow","Luminous edge","check",true,"A static detail in built-in native ink; animated in the preview. Minimal and external shared media keep their selected artwork.")
Add("motion","wisps","Flowing ink","check",true,"Static wisps in built-in native ink; moving wisps in the preview. Minimal and external shared media keep their selected artwork.")
Add("motion","motes","Sparse motes","check",true,"Static motes in built-in native ink; moving motes in the preview. Minimal and external shared media keep their selected artwork.")
Add("auras","onlyMine","Only my auras","check",false,"Includes your character, pet and vehicle through the native PLAYER filter.")
Add("auras","helpful","Helpful effects","check",false)
Add("auras","harmful","Harmful effects","check",false)
Add("auras","timedOnly","Timed effects only","check",false,"Turn off to include permanent effects without invented timers.")
Add("auras","maxDuration","Maximum original duration · sec","slider",true,"Caps the original duration, not the remaining time.",nil,function() return C().Get("timedOnly") end)
Add("auras","harmfulLimit","Harmful limit","slider",false)
Add("auras","helpfulLimit","Helpful limit","slider",false)
Add("auras","sort","Native sort","choice",false,"The native engine sorts each group independently.")
Add("auras","descending","Reverse sort","check",false)
Add("auras","helpfulHiddenSpells","Helpful · hidden spell IDs","spells",true,
    "Up to 12 unique exact spell IDs, separated by commas. Use exact rank IDs where applicable. Native identity matching is conditional, especially for helpful effects on hostile targets.")
Add("auras","harmfulHiddenSpells","Harmful · hidden spell IDs","spells",true,
    "Up to 12 unique exact spell IDs, separated by commas. Use exact rank IDs where applicable. Native identity matching is conditional, especially for harmful effects on friendly targets.")
Add("position","anchor","Target anchor","choice",false,"Automatic prefers an available safe target provider, with a manual fallback.")
Add("position","matchWidth","Match target width","check",false,"Uses safe configured target width; no protected geometry is measured.")
Add("position","width","Manual / fallback width · px","slider",false)
Add("position","grow","Grow bars","choice",false)
Add("position","x","Horizontal offset · px","slider",false)
Add("position","y","Vertical offset · px","slider",false)
Add("position","scale","Scale · %","slider",false)

local function ScopeLabel() return scope=="all" and "All · shared style" or (scope=="helpful" and "Helpful" or "Harmful") end
local function Label(parent,role,value)
    local G,M=R.SettingsWidgets,R.SettingsMaterial
    local t=G.Text(parent,role or "small"); t:SetText(value or "")
    if M.ReminderFont then M.ReminderFont(t,role=="heading" and 18 or (role=="meta" and 11 or 13),true,role=="heading" and "serif" or nil) end
    return t
end
local function Tip(host,title,body)
    if body then R.SettingsMaterial.ContextTip(host,title,body) end
end
local function Button(parent,label,width,x,y,fn)
    local b=R.SettingsWidgets.Button(parent,label,width,"secondary",fn)
    if x then b:SetPoint("TOPLEFT",x,y) end
    return b
end
local function Panel(parent,kind)
    local p=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    R.SettingsMaterial.PanelFace(p,kind or "editor")
    return p
end
local function Value(d) return C().Get(d.key,d.scoped and scope or "all") end
local function Enabled(d) return (not C().CanEdit or C().CanEdit()) and (not d.when or d.when()) end
local function Normalize(list)
    local out={}
    for _,v in ipairs(list or {}) do
        out[#out+1]={value=v.value or v[1],label=v.label or v[2] or v.value or v[1],font=v.font,texture=v.texture,color=v.color}
    end
    return out
end
function S.Choices(key)
    local d=byKey[key]
    if d and d.choices then return Normalize(type(d.choices)=="function" and d.choices() or d.choices) end
    local media=R.AuraweaveMedia
    if d and media then
        local choose=({font=media.FontChoices,fill=media.FillChoices,track=media.TrackChoices,palette=media.PaletteChoices})[d.kind]
        if choose then return Normalize(choose(Value(d))) end
    end
    if d and d.kind=="font" then
        local fonts=R.MenuStyle and R.MenuStyle.Fonts
        return Normalize(fonts and fonts.Choices(Value(d),{{"readable","TwichUI readable"}}) or {{"readable","TwichUI readable"}})
    end
    if key:find("FontAlign$") then key="fontAlign"
    elseif key:find("FontOutline$") then key="fontOutline" end
    return Normalize(C().CHOICES[key])
end
local PALETTE={group={.68,.43,.83},neutral={.78,.70,.56},shadow={.68,.28,.87},holy={.91,.74,.37},fire={.94,.43,.14},
    nature={.40,.76,.22},frost={.32,.73,.91},arcane={.63,.47,.91},physical={.66,.57,.51},custom={.8,.64,.48}}
-- Media adapter entry points are supplied by the appearance owner. Standard MenuStyle APIs remain the fallback.
local function GalleryChoices(d)
    local Media=R.AuraweaveMedia
    if Media then
        local method=({font=Media.FontChoices,fill=Media.FillChoices,track=Media.TrackChoices,palette=Media.PaletteChoices})[d.kind]
        if method then return Normalize(method(Value(d))) end
    end
    if d.kind=="font" then
        local fonts=R.MenuStyle and R.MenuStyle.Fonts
        return Normalize(fonts and fonts.Choices(Value(d),{{"readable","TwichUI readable"}}) or {{"readable","TwichUI readable"}})
    elseif d.kind=="fill" then
        local list={{"auto","Automatic"},{"living","Living Ink"},{"minimal","Minimal"},{"shadow","Violet"},{"holy","Radiant"},
            {"fire","Ember"},{"nature","Verdant"},{"frost","Glacial"},{"arcane","Mystic"},{"physical","Steel"}}
        local bars=R.MenuStyle and R.MenuStyle.StatusBars
        if bars and bars.Choices then
            local known={}; for _,v in ipairs(list) do known[v[1]]=true end
            for _,v in ipairs(bars.Choices(Value(d),{})) do if not known[v[1]] then list[#list+1]=v end end
        end
        return Normalize(list)
    end
    return S.Choices(d.key)
end
local function GalleryTexture(d,value)
    local Media=R.AuraweaveMedia
    if Media then
        if d.kind=="track" then return Media.Track(value) end
        if d.kind=="fill" then return Media.Fill(value,C().Snapshot(scope),scope=="helpful" and "helpful" or "harmful") end
        if d.kind=="palette" then
            local style=C().Snapshot(scope); style.palette=value
            return Media.Fill("auto",style,scope=="helpful" and "helpful" or "harmful")
        end
    end
    local A=R.AuraweaveAppearance
    local path=A and A.MEDIA or (R.PATH.."media\\auraweave\\")
    if d.kind=="track" then return path.."track\\"..value..".tga" end
    local known=PALETTE[value] and value~="group" and value~="custom" and value~="neutral"
    return path.."fill\\"..(value=="minimal" and "minimal" or (known and (value.."_ink") or "living_ink"))..".tga"
end
local function FontPath(value)
    local Media=R.AuraweaveMedia
    if Media and Media.Font then return Media.Font(value) end
    local fonts=R.MenuStyle and R.MenuStyle.Fonts
    return fonts and fonts.Path and fonts.Path(value) or STANDARD_TEXT_FONT
end
local function NewGallery(parent,d)
    local row=CreateFrame("Frame",nil,parent); row:SetHeight(d.kind=="font" and 204 or 188)
    row.label=Label(row,"small",d.label); row.label:SetPoint("TOPLEFT",0,0); row.label:SetPoint("TOPRIGHT",-70,0); row.label:SetHeight(20); row.label:SetMaxLines(1)
    row.page=1; row.tiles={}; row.pageSize=d.kind=="font" and 4 or 6
    row.prev=Button(row,"‹",26,nil,nil,function() row.page=math.max(1,row.page-1); row:Refresh() end)
    row.next=Button(row,"›",26,nil,nil,function() row.page=row.page+1; row:Refresh() end)
    row.prev:SetPoint("TOPRIGHT",-32,4); row.next:SetPoint("TOPRIGHT",0,4)
    for i=1,row.pageSize do
        local b=R.SettingsMaterial.Segment(row,"",130,function()
            local item=row.tiles[i].choice
            if item then S.Set(d.key,item.value,d.scoped); row:Refresh() end
        end)
        b.content=CreateFrame("Frame",nil,b); b.content:SetAllPoints(); b.content:SetFrameLevel(b:GetFrameLevel()+1); b.content:EnableMouse(false)
        b.title=Label(b.content,"meta","")
        b.title:SetPoint("BOTTOMLEFT",8,7); b.title:SetPoint("BOTTOMRIGHT",-7,7); b.title:SetMaxLines(1)
        if b.text then b.text:Hide() end
        b.art=b.content:CreateTexture(nil,"ARTWORK"); b.art:SetPoint("TOPLEFT",8,-8); b.art:SetPoint("TOPRIGHT",-8,-8); b.art:SetHeight(d.kind=="font" and 0 or 18)
        b.sample=Label(b.content,"small","Aa · 12s"); b.sample:SetPoint("TOPLEFT",8,-9); b.sample:SetPoint("TOPRIGHT",-8,-9); b.sample:SetMaxLines(1)
        Tip(b,d.label,function() return (b.choice and b.choice.label or "")..". "..(d.tip or "Use this appearance.") end)
        row.tiles[i]=b
    end
    row.current=Label(row,"meta",""); row.current:SetPoint("BOTTOMLEFT",0,0); row.current:SetPoint("BOTTOMRIGHT",0,0); row.current:SetMaxLines(1)
    function row:Refresh()
        local choices=GalleryChoices(d)
        local pages=math.max(1,math.ceil(#choices/self.pageSize)); self.page=math.min(self.page,pages)
        self.prev:SetEnabled(self.page>1); self.next:SetEnabled(self.page<pages)
        local columns=self:GetWidth()>=500 and (d.kind=="font" and 2 or 3) or 2
        local width=math.max(100,(self:GetWidth()-(columns-1)*8)/columns)
        local h=d.kind=="font" and 62 or 42
        self:SetHeight(26+math.ceil(math.min(#choices,self.pageSize)/columns)*(h+6)+20)
        for i,b in ipairs(self.tiles) do
            local item=choices[(self.page-1)*self.pageSize+i]; b.choice=item; b:SetShown(item~=nil)
            if item then
                b:ClearAllPoints(); b:SetPoint("TOPLEFT",((i-1)%columns)*(width+8),-26-math.floor((i-1)/columns)*(h+6)); b:SetSize(width,h)
                b:SetSelected(Value(d)==item.value); b:SetEnabled(Enabled(d)); b.title:SetText(item.label)
                b.sample:SetShown(d.kind=="font"); b.art:SetShown(d.kind~="font")
                if d.kind=="font" then
                    local font=item.font or FontPath(item.value)
                    if font then pcall(b.sample.SetFont,b.sample,font,16,"") end
                else
                    b.art:SetTexture(item.texture or GalleryTexture(d,item.value))
                    local A=R.AuraweaveAppearance
                    if A and A.Resolve and (d.kind=="fill" or d.kind=="palette") then
                        local style=C().Snapshot(scope)
                        if d.kind=="fill" then style.fillTexture=item.value else style.palette=item.value end
                        local paint=A.Resolve(style,scope=="helpful" and "helpful" or "harmful","preview")
                        b.art:SetTexture(paint.fill); b.art:SetVertexColor(paint.r,paint.g,paint.b,paint.fillAlpha*paint.opacity)
                    else b.art:SetVertexColor(1,1,1,1) end
                end
            end
        end
        local label=tostring(Value(d)); for _,v in ipairs(choices) do if v.value==Value(d) then label=v.label; break end end
        self.current:SetText(label..(#choices>self.pageSize and (" · "..self.page.." / "..pages) or ""))
    end
    return row
end
local function NewControl(parent,d)
    if d.kind=="font" or d.kind=="fill" or d.kind=="track" or d.kind=="palette" then return NewGallery(parent,d) end
    local G=R.SettingsWidgets
    local row=CreateFrame("Frame",nil,parent); row:SetHeight(d.kind=="check" and 34 or 58)
    row.label=Label(row,"small",d.label); row.label:SetPoint("TOPLEFT",0,-2); row.label:SetPoint("TOPRIGHT",0,-2); row.label:SetHeight(20); row.label:SetMaxLines(1)
    local function Change(v,continuous) S.Set(d.key,v,d.scoped,continuous) end
    if d.kind=="check" then
        row.control=G.Checkbox(row,function(v) Change(v) end); row.control:SetPoint("TOPRIGHT",0,0)
        row.label:SetPoint("TOPRIGHT",row.control,"TOPLEFT",-10,-2)
    elseif d.kind=="slider" then
        row.control=G.Slider(row,270,function(v) Change(v,true) end,true)
        row.control:SetPoint("TOPLEFT",0,-24); row.control:SetPoint("TOPRIGHT",0,-24)
        local limits=C().LIMITS[d.key]; row.control:SetRange(limits[1],limits[2],1)
        row.control.slider:HookScript("OnMouseDown",S.BeginDrag); row.control.slider:HookScript("OnMouseUp",S.EndDrag)
    elseif d.kind=="spells" then
        row:SetHeight(94)
        row.control=G.EditBox(row,270,26); row.control:SetPoint("TOPLEFT",0,-25); row.control:SetPoint("TOPRIGHT",0,-25)
        row.control:SetMaxLetters(100); row.control:SetAutoFocus(false)
        row.hint=Label(row,"meta","Exact IDs · comma separated · up to 12 · empty clears")
        row.hint:SetPoint("TOPLEFT",0,-58); row.hint:SetPoint("TOPRIGHT",0,-58)
        row.control:SetScript("OnEnterPressed",function(self)
            local text=self:GetText() or ""
            if text:match("^%s*$") then text="none" end
            if C().SpellMap(text) then Change(text); row.hint:SetText("Exact IDs · comma separated · up to 12 · empty clears")
            else row.hint:SetText("Use unique IDs 1–9999999, separated by commas (max 12).") end
            self:ClearFocus(); row:Refresh()
        end)
        row.control:SetScript("OnEscapePressed",function(self) self:ClearFocus(); row:Refresh() end)
    elseif d.kind=="color" then
        row:SetHeight(76)
        row.control=G.Swatch(row,function(hex)
            -- Shared picker uses opaque ARGB. Preserve this field's alpha; Cancel supplies its original RGB.
            Change(Value(d):sub(1,2)..hex:sub(3),true)
        end)
        row.control:SetSize(42,24); row.control:SetPoint("TOPLEFT",0,-25)
        row.hex=G.EditBox(row,102,24); row.hex:SetPoint("TOPLEFT",50,-25); row.hex:SetMaxLetters(8)
        row.hex:SetScript("OnEnterPressed",function(self)
            local text=self:GetText(); self:ClearFocus()
            if type(text)=="string" and text:match("^%x%x%x%x%x%x%x%x$") then Change(text:upper()) end
            row:Refresh()
        end)
        row.hex:SetScript("OnEscapePressed",function(self) self:ClearFocus(); row:Refresh() end)
        row.alphaControl=G.Slider(row,122,function(v)
            Change(("%02X"):format(math.floor(v*255/100+.5))..Value(d):sub(3),true)
        end,true)
        row.alphaControl:SetPoint("TOPLEFT",160,-25); row.alphaControl:SetPoint("TOPRIGHT",0,-25); row.alphaControl:SetRange(0,100,1)
        row.alphaControl.slider:HookScript("OnMouseDown",S.BeginDrag); row.alphaControl.slider:HookScript("OnMouseUp",S.EndDrag)
        Tip(row.alphaControl,"Color opacity","The first byte is opacity. The remaining six digits are red, green and blue.")
        row.caption=Label(row,"meta","ARGB / opacity %"); row.caption:SetPoint("TOPLEFT",50,-53); row.caption:SetPoint("TOPRIGHT",0,-53); row.caption:SetHeight(16)
    else
        row.control=G.Dropdown(row,270,function(v) Change(v) end)
        row.control:SetPoint("TOPLEFT",0,-24); row.control:SetPoint("TOPRIGHT",0,-24)
    end
    Tip(row.control,d.label,d.tip)
    function row:Refresh()
        local enabled=Enabled(d); local v=Value(d)
        self:SetAlpha(enabled and 1 or .5)
        if d.kind=="check" then self.control:SetChecked(v); self.control:SetActive(enabled)
        elseif d.kind=="slider" then self.control:SetValue(v); self.control:SetActive(enabled)
        elseif d.kind=="spells" then
            if not self.control:HasFocus() then self.control:SetText(v=="none" and "" or v) end
            self.control:SetEnabled(enabled)
        elseif d.kind=="color" then
            self.control:SetValue(v); self.control:SetActive(enabled)
            if not self.hex:HasFocus() then self.hex:SetText(v) end
            self.hex:SetEnabled(enabled); self.alphaControl:SetValue(math.floor(tonumber(v:sub(1,2),16)*100/255+.5)); self.alphaControl:SetActive(enabled)
        else
            local choices=S.Choices(d.key); self.control:SetChoices(choices)
            local label=tostring(v); for _,item in ipairs(choices) do if item.value==v then label=item.label; break end end
            self.control:SetValue(v,label); self.control:SetActive(enabled)
        end
    end
    return row
end

local function NewInspector(parent,context)
    local G,M=R.SettingsWidgets,R.SettingsMaterial
    local f=Panel(parent,"editor"); f:SetSize(330,530); f:SetClipsChildren(true)
    f.context=context; f.panels={}; f.advanced={}
    f.title=Label(f,"heading",""); f.title:SetPoint("TOPLEFT",14,-12)
    f.scope=Label(f,"meta",""); f.scope:SetPoint("TOPLEFT",14,-39); f.scope:SetPoint("TOPRIGHT",-14,-39)
    f.visibility=G.Checkbox(f,function(v) S.Set(f.visibilityKey,v,true) end)
    f.visibility:SetPoint("TOPRIGHT",-146,-8)
    Tip(f.visibility,"Visibility",function() return f.visibilityKey and byKey[f.visibilityKey].label or "Show this element." end)
    f.scroll,f.content=G.Scroll(f,294)
    f.scroll:SetPoint("TOPLEFT",14,-64); f.scroll:SetPoint("BOTTOMRIGHT",-28,14)
    f.scroll:EnableMouseWheel(true)
    f.scroll:SetScript("OnMouseWheel",function(self,delta)
        G.CloseMenu(); local maximum=math.max(0,f.content:GetHeight()-self:GetHeight())
        self:SetVerticalScroll(math.max(0,math.min(maximum,self:GetVerticalScroll()-delta*36)))
    end)
    function f:Build(id)
        if self.panels[id] then return self.panels[id] end
        local p=CreateFrame("Frame",nil,self.content); p:SetPoint("TOPLEFT"); p.rows={}; p.byKey={}; p.id=id
        local list={}
        if id=="border" and byKey.border and C().DEFAULTS.border~=nil then
            list[#list+1]={context="border",key="border",label="Show border",kind="check",scoped=true}
        end
        for _,d in ipairs(controls) do if d.context==id and C().DEFAULTS[d.key]~=nil and d.kind~="preset" then list[#list+1]=d end end
        for _,d in ipairs(list) do
            local row=NewControl(p,d); row.definition=d; p.rows[#p.rows+1]=row; p.byKey[d.key]=row
        end
        p.more=Button(p,"Advanced  ›",150,nil,nil,function()
            CancelColor(); S.FinishEdit(); self.advanced[id]=not self.advanced[id]; RefreshPanel(self)
        end)
        if id=="name" or id=="duration" or id=="stacks" then
            p.shared=Button(p,"Shared typography",160,nil,nil,function() S.Select("name") end)
            Tip(p.shared,"Shared typography","Name contains the font inherited by all three text regions.")
        end
        if id=="bars" then
            p.presets=Button(p,"Appearance presets",174,nil,nil,function() R:OpenSettings("auraweaveProfiles") end)
            p.position=Button(p,"Width & placement",174,nil,nil,function() R:OpenSettings("auraweavePosition") end)
        end
        if id=="motion" then
            p.capability=Label(p,"meta",""); p.capability:SetJustifyH("LEFT")
        end
        self.panels[id]=p; return p
    end
    f:SetScript("OnSizeChanged",function() RefreshPanel(f) end)
    return f
end
local function MotionDetail()
    local N=R.AuraweaveNative
    local status=N and N.Status and N.Status() or {}
    local capabilities=status.motion and (status.motion[scope] or status.motion.harmful)
    local loop="Native fill breathing · source-supported"
    if capabilities and capabilities.nativeShownAlpha==false then
        loop="Fill breathing · "..(capabilities.reason=="static" and "off" or "unavailable in this session")
    end
    if C().Get("motion",scope)=="static" or C().Get("reducedMotion",scope) then loop="Decorative loops off" end
    local assignment=capabilities and capabilities.assignmentSupported and "Assignment cue · native" or "Assignment cue · preview only; live composition unqualified"
    return "LIVE  ·  "..loop.."; low-time text uses a native curve where available. Built-in ink includes static details; Minimal and external media keep their art.\n"..assignment..".\nPREVIEW  ·  Moving wisps, motes, tip glints, refresh & expiration cues.\nNative-client qualification pending."
end
RefreshPanel=function(f)
    if not f then return end
    local id=f.context or part
    local p=f:Build(id)
    for key,other in pairs(f.panels) do other:SetShown(key==id) end
    local width=math.max(230,f:GetWidth()-44); f.content:SetWidth(width); p:SetWidth(width)
    local title=id:sub(1,1):upper()..id:sub(2)
    for _,v in ipairs(PARTS) do if v[1]==id then title=v[2] end end
    f.title:SetText(f.compact and (title.." · "..((f.context=="position" or f.context=="auras") and "Global settings" or ScopeLabel())) or title)
    local visibility=({name=true,duration=true,stacks=true,icon=true,border=true})[id] and id or nil
    f.visibilityKey=visibility
    f.visibility:SetShown(f.compact and visibility~=nil)
    if visibility then f.visibility:SetChecked(C().Get(visibility,scope)); f.visibility:SetActive(C().CanEdit()) end
    f.title:SetWidth(math.max(80,f:GetWidth()-(f.compact and (visibility and 212 or 166) or 28))); f.title:SetHeight(24)
    f.scope:SetText((f.context=="position" or f.context=="auras") and "Global settings" or ScopeLabel()); f.scope:SetShown(not f.compact)
    f.title:ClearAllPoints(); f.title:SetPoint("TOPLEFT",14,f.compact and -2 or -12)
    f.scroll:ClearAllPoints(); f.scroll:SetPoint("TOPLEFT",14,f.compact and -28 or -64); f.scroll:SetPoint("BOTTOMRIGHT",-28,f.compact and 4 or 10)
    local y=0
    local function Place(row)
        row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-y); row:SetWidth(width); row:Refresh(); row:Show()
        y=y+row:GetHeight()+8
    end
    for _,row in ipairs(p.rows) do
        local d=row.definition
        if not d.advanced and not (f.compact and visibility==d.key) then Place(row) else row:Hide() end
    end
    if p.shared and id~="name" then p.shared:ClearAllPoints(); p.shared:SetPoint("TOPLEFT",0,-y); y=y+36 end
    if p.presets then p.presets:ClearAllPoints(); p.presets:SetPoint("TOPLEFT",0,-y); y=y+36 end
    if p.position then p.position:ClearAllPoints(); p.position:SetPoint("TOPLEFT",0,-y); y=y+36 end
    local hasAdvanced=false
    for _,row in ipairs(p.rows) do if row.definition.advanced then hasAdvanced=true; break end end
    p.more:SetShown(hasAdvanced)
    if hasAdvanced then
        p.more:ClearAllPoints(); p.more:SetPoint("TOPLEFT",0,-y); p.more:SetText(f.advanced[id] and "Advanced  ‹" or "Advanced  ›"); y=y+38
        if f.advanced[id] then for _,row in ipairs(p.rows) do if row.definition.advanced then Place(row) end end end
    end
    if p.capability then
        p.capability:ClearAllPoints(); p.capability:SetPoint("TOPLEFT",0,-y); p.capability:SetWidth(width)
        p.capability:SetText(MotionDetail()); y=y+math.max(80,p.capability:GetStringHeight())+14
    end
    p:SetHeight(math.max(1,y)); f.content:SetHeight(math.max(1,y))
    local maximum=math.max(0,y-f.scroll:GetHeight()); f.scroll:SetVerticalScroll(math.min(maximum,f.scroll:GetVerticalScroll()))
end

local function StatusLabel()
    if C().CanEdit and not C().CanEdit() then return "Read-only · protected or newer profile" end
    local status=R.AuraweaveNative and R.AuraweaveNative.Status and R.AuraweaveNative.Status() or {}
    if status.pending then return "Saved · applies after combat" end
    if status.reloadRequired then return "Saved · reload to apply live" end
    if not R:Enabled("auraweave") then return "Off · preview available" end
    return status.available and "Native display configured" or "Native display unavailable"
end
local function MasterStrip(host)
    local strip=CreateFrame("Frame",nil,host); strip:SetHeight(32)
    strip.enable=R.SettingsWidgets.Checkbox(strip,function(v) if not C().CanEdit() then return end; R:SetEnabled("auraweave",v); S.QueueRefresh() end)
    strip.enable:SetPoint("LEFT",4,0)
    strip.label=Label(strip,"small","Enable Auraweave"); strip.label:SetPoint("LEFT",strip.enable,"RIGHT",8,0); strip.label:SetSize(210,20)
    strip.status=Label(strip,"meta",""); strip.status:SetPoint("RIGHT",-4,0); strip.status:SetMaxLines(1)
    strip:EnableMouse(true)
    Tip(strip,"Live display","Read-only profiles preserve their saved data. Appearance changes are immediate in the simulated canvas. Deferred native changes are shown here; native-client qualification is still pending.")
    function strip:Refresh()
        local editable=C().CanEdit()
        self.enable:SetChecked(R:Enabled("auraweave")); self.enable:SetActive(editable); self.enable:SetEnabled(editable)
        self.status:SetJustifyH("RIGHT"); self.status:SetWidth(math.max(100,self:GetWidth()-260)); self.status:SetHeight(18); self.status:SetText(StatusLabel())
    end
    return strip
end
local function ScopeStrip(host)
    local strip=CreateFrame("Frame",nil,host); strip:SetHeight(30); strip.buttons={}
    for i,v in ipairs({{"all","All"},{"helpful","Helpful"},{"harmful","Harmful"}}) do
        local id=v[1]; local b=R.SettingsMaterial.Segment(strip,v[2],86,function() S.SetScope(id) end)
        b:SetPoint("TOPLEFT",(i-1)*92,0); strip.buttons[id]=b
        Tip(b,"Editing scope","All edits shared appearance. Group overrides remain until you restore that group's design. Selecting a sample never changes scope.")
    end
    function strip:Refresh() for id,b in pairs(self.buttons) do b:SetSelected(scope==id) end end
    return strip
end
local function LayoutHost(host,height)
    if host:GetHeight()~=height then host:SetHeight(height) end
end
function S.DesignHeight()
    local UI=R.SettingsUI
    local shell=UI and UI.Frame and UI.Frame()
    -- This is the Settings shell's public height, never native aura geometry.
    return shell and math.max(330,math.min(900,shell:GetHeight()-238)) or 666
end
local function RefreshLayout(host)
    local UI=R.SettingsUI
    local view=UI and UI.View and UI.View(host.pageKey)
    if UI and UI.Layout and view then UI.Layout(view) end
end
function S.RefreshFrame()
    if not frame then return end
    frame.master:Refresh(); frame.scopes:Refresh()
    frame.undo:SetEnabled(C().CanUndo() or edit==true); frame.redo:SetEnabled(C().CanRedo())
    for id,b in pairs(frame.parts) do b:SetSelected(id==part) end
    local partLabel=part
    for _,v in ipairs(PARTS) do if v[1]==part then partLabel=v[2]; break end end
    frame.selector:SetValue(part,partLabel)
    frame.context:SetText((part:sub(1,1):upper()..part:sub(2)).."  ·  "..ScopeLabel())
    if not frame.keyboard:HasFocus() then frame.keyboard:SetText(part) end
    RefreshPanel(inspector)
    frame.play:SetText(frame.preview.model.playing and "Pause" or "Play")
    frame.preview:Invalidate()
end
function S.Frame()
    if frame then return frame end
    local G,M=R.SettingsWidgets,R.SettingsMaterial
    frame=CreateFrame("Frame"); frame:SetSize(940,S.HEIGHT); frame:SetClipsChildren(true); frame:Hide(); frame.pageKey="auraweave"
    frame.master=MasterStrip(frame); frame.master:SetPoint("TOPLEFT",0,0); frame.master:SetPoint("TOPRIGHT",0,0)
    frame.scopes=ScopeStrip(frame); frame.scopes:SetPoint("TOPLEFT",0,-38)
    frame.undo=Button(frame,"Undo",66,nil,nil,S.Undo); frame.undo:SetPoint("TOPRIGHT",-76,-38)
    frame.redo=Button(frame,"Redo",66,nil,nil,S.Redo); frame.redo:SetPoint("TOPRIGHT",0,-38)
    frame.context=Label(frame,"meta",""); frame.context:SetPoint("TOPLEFT",0,-76); frame.context:SetPoint("TOPRIGHT",-142,-76)
    frame.workspace=CreateFrame("Frame",nil,frame); frame.workspace:SetClipsChildren(true); frame.workspace:SetPoint("TOPLEFT",0,-100); frame.workspace:SetPoint("TOPRIGHT",0,-100)
    local work=frame.workspace
    frame.preview=R.AuraweavePreview.Create(work,S.Select,{canvasOnly=true})
    frame.preview:SetPoint("TOPLEFT",0,-72)
    inspector=NewInspector(work); frame.inspector=inspector
    frame.scenario=G.Dropdown(work,126,function(v) frame.preview.model:Scenario(v); frame.scenario:SetValue(v,v=="enemy" and "Enemy" or (v=="friendly" and "Friendly" or "Mixed demo")); frame.preview:Invalidate() end)
    frame.scenario:SetChoices({{value="enemy",label="Enemy"},{value="friendly",label="Friendly"},{value="demo",label="Mixed demo"}})
    frame.scenario:SetValue("enemy","Enemy"); frame.scenario:SetPoint("TOPLEFT",0,0)
    frame.play=Button(work,"Play",62,132,0,function()
        local m=frame.preview.model; if m.elapsed>=R.AuraweavePreview.LENGTH then m:Replay(true) else m.playing=not m.playing end
        frame.preview:Invalidate()
    end)
    frame.replay=Button(work,"Replay",72,200,0,function() frame.preview.model:Replay(true); frame.preview:Invalidate() end)
    frame.zoom=G.Dropdown(work,144,function(v) frame.zoomChoice=v; if frame.preview.SetZoom then frame.preview:SetZoom(v) end; frame.zoom:SetValue(v,v=="fit" and "Fit" or ("Zoom · "..v.."×")) end)
    frame.zoom:SetChoices({{value="fit",label="Fit"},{value=1,label="Actual · 1×"},{value=1.5,label="Zoom · 1.5×"},{value=2,label="Zoom · 2×"}})
    frame.zoom:SetValue("fit","Fit"); frame.zoom:SetPoint("TOPLEFT",278,0)
    frame.scrub=G.Slider(work,204,function(v) frame.preview.model:Scrub(v); frame.preview:Invalidate() end,true)
    frame.scrub:SetRange(0,R.AuraweavePreview.LENGTH,1); frame.scrub:SetValue(0); frame.scrub:SetPoint("TOPLEFT",0,-37)
    Tip(frame.scrub,"Preview time","Scrub the simulated timeline. No live aura values are observed.")
    frame.count=G.Dropdown(work,92,function(v) frame.preview.model:Count(v); frame.count:SetValue(v,v.." bars"); frame.preview:Invalidate() end)
    local counts={}; for i=1,6 do counts[#counts+1]={value=i,label=i.." bars"} end
    frame.count:SetChoices(counts); frame.count:SetValue(3,"3 bars"); frame.count:SetPoint("TOPLEFT",216,-37)
    frame.event=G.Dropdown(work,114,function(v) frame.preview.model:Event(v); frame.count:SetValue(frame.preview.model.count,frame.preview.model.count.." bars"); frame.preview:Invalidate(); frame.event:SetValue("event","Sample event") end)
    frame.event:SetChoices({{value="apply",label="Application"},{value="refresh",label="Refresh"},{value="stacks",label="+ Stack"},{value="expire",label="Expiration"}})
    frame.event:SetValue("event","Sample event"); frame.event:SetPoint("TOPLEFT",314,-37)
    frame.transportMore=Button(work,"Timeline  ›",100,nil,nil,function()
        frame.transportOpen=not frame.transportOpen; LayoutDesign(); RefreshLayout(frame)
    end)
    frame.parts={}
    for _,v in ipairs(PARTS) do
        local id=v[1]; frame.parts[id]=M.Segment(work,v[2],90,function() S.Select(id) end)
    end
    frame.selector=G.Dropdown(frame,170,S.Select)
    local choices={}; for _,v in ipairs(PARTS) do choices[#choices+1]={value=v[1],label=v[2]} end
    frame.selector:SetChoices(choices)
    frame.keyboard=G.EditBox(frame,128,22); frame.keyboard:SetPoint("TOPRIGHT",0,-72); frame.keyboard:SetMaxLetters(20)
    frame.keyboard:SetAutoFocus(false); frame.keyboard:Hide()
    frame.keyboardAction=Button(frame,"Keys",58,nil,nil,function()
        frame.keyboardAction:Hide(); frame.selector:Hide(); frame.keyboard:Show(); frame.keyboard:SetFocus(); frame.keyboard:HighlightText()
    end)
    Tip(frame.keyboardAction,"Select with keys","Type an element name, or use Tab / Shift+Tab and arrow keys. Escape returns to the visual selector.")
    frame.keyboard:SetScript("OnEditFocusLost",function(self)
        self:Hide(); frame.keyboardAction:Show(); frame.selector:SetShown(frame.compactParts==true)
    end)
    Tip(frame.keyboard,"Select an element","Type Bars, Background, Fill, Icon, Name, Duration, Stacks, Border or Motion and press Enter. Tab cycles forward, Shift+Tab back. Arrow keys cycle while this field has focus.")
    local function Cycle(step)
        for i,v in ipairs(PARTS) do if v[1]==part then
            local id=PARTS[(i-1+step)%#PARTS+1][1]; S.Select(id); frame.keyboard:SetText(id); frame.keyboard:HighlightText(); return
        end end
    end
    frame.keyboard:SetScript("OnTabPressed",function() Cycle(IsShiftKeyDown and IsShiftKeyDown() and -1 or 1) end)
    frame.keyboard:SetScript("OnKeyDown",function(_,key) if key=="UP" then Cycle(-1) elseif key=="DOWN" then Cycle(1) end end)
    frame.keyboard:SetScript("OnEnterPressed",function(self)
        S.Select((self:GetText() or ""):lower():gsub("%s+", "")); self:ClearFocus(); self:SetText(part)
    end)
    frame.keyboard:SetScript("OnEscapePressed",function(self) self:ClearFocus(); self:SetText(part) end)
    frame.restore=Button(frame,"Restore style",126,nil,nil,function() S.Reset("design") end)
    frame.preview:SetTransportCallback(function(elapsed,playing)
        frame.scrub:SetValue(math.floor(elapsed))
        frame.play:SetText(playing and "Pause" or "Play")
    end)
    frame:SetScript("OnShow",function() LayoutDesign(); S.RefreshFrame() end)
    frame:SetScript("OnHide",S.Stop)
    frame:SetScript("OnSizeChanged",function() LayoutDesign() end)
    LayoutDesign(); return frame
end
LayoutDesign=function()
    if not frame or frame.layingOut then return end
    frame.layingOut=true
    local width=frame:GetWidth(); local wide=width>=850
    local height=S.DesignHeight(); local canvasW=wide and width-346 or width
    local compactParts=not wide or height<500; frame.compactParts=compactParts
    local function Point(control,parent,x,y,w)
        control:ClearAllPoints(); control:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
        if w then control:SetWidth(w) end
    end
    frame.master:SetHeight(26); frame.master.status:Hide()
    Point(frame.scopes,frame,0,wide and 30 or 26)
    Point(frame.undo,frame,width-142,0); Point(frame.redo,frame,width-66,0)
    frame.context:SetShown(wide)
    Point(frame.workspace,frame,0,wide and 96 or 54)
    frame.workspace:SetSize(width,height-(wide and 96 or 54))
    local toolbarH=(wide or frame.transportOpen) and 66 or 30
    Point(frame.scenario,frame.workspace,0,0,wide and 126 or 100)
    Point(frame.play,frame.workspace,wide and 132 or 106,0,58)
    Point(frame.replay,frame.workspace,wide and 200 or 170,0,66)
    Point(frame.zoom,frame.workspace,wide and 278 or 242,0,wide and 144 or 100)
    Point(frame.transportMore,frame.workspace,348,0,100)
    frame.transportMore:SetShown(not wide)
    frame.transportMore:SetText(frame.transportOpen and "Timeline  ‹" or "Timeline  ›")
    local details=wide or frame.transportOpen
    frame.scrub:SetShown(details); frame.count:SetShown(details); frame.event:SetShown(details)
    Point(frame.scrub,frame.workspace,0,34,204); Point(frame.count,frame.workspace,216,34,92); Point(frame.event,frame.workspace,314,34,114)
    local previewH
    if wide then
        previewH=math.max(160,math.min(460,height-(compactParts and 192 or 280)))
        for _,b in pairs(frame.parts) do b:SetShown(not compactParts) end
        frame.selector:SetShown(compactParts)
        if compactParts then Point(frame.selector,frame,286,30,math.max(116,width-428)) end
        Point(frame.keyboard,frame,compactParts and 286 or (width-210),compactParts and 32 or 70,compactParts and (width-286) or 210)
        Point(frame.keyboardAction,frame,width-58,compactParts and 30 or 70,58)
    else
        previewH=math.max(150,math.min(210,math.floor(height*.44)))
        if frame.transportOpen then previewH=math.max(150,previewH-30) end
        for _,b in pairs(frame.parts) do b:Hide() end
        frame.selector:Show(); Point(frame.selector,frame,286,26,math.max(116,width-360))
        Point(frame.keyboard,frame,286,28,width-286); Point(frame.keyboardAction,frame,width-58,26,58)
    end
    local typing=frame.keyboard:HasFocus()
    frame.keyboard:SetShown(typing); frame.keyboardAction:SetShown(not typing)
    if typing then frame.selector:Hide() end
    Point(frame.preview,frame.workspace,0,toolbarH); frame.preview:SetSize(canvasW,previewH)
    local zoom=frame.zoomChoice or (wide and "fit" or 1)
    frame.preview:SetZoom(zoom)
    frame.zoom:SetValue(zoom,zoom=="fit" and "Fit" or (zoom==1 and "Actual · 1×" or ("Zoom · "..zoom.."×")))
    inspector.compact=not wide
    inspector:ClearAllPoints(); inspector:SetWidth(wide and 330 or width)
    local inspectorY=wide and 0 or (toolbarH+previewH+6)
    inspector:SetPoint("TOPLEFT",frame.workspace,"TOPLEFT",wide and canvasW+16 or 0,-inspectorY)
    inspector:SetHeight(math.max(84,height-(wide and 96 or 54)-inspectorY))
    if wide and not compactParts then
        local columns=5; local bw=(canvasW-(columns-1)*5)/columns
        for i,v in ipairs(PARTS) do
            local b=frame.parts[v[1]]; b:ClearAllPoints(); b:SetSize(bw,26)
            Point(b,frame.workspace,((i-1)%columns)*(bw+5),toolbarH+previewH+8+math.floor((i-1)/columns)*32)
        end
        frame.restore:SetParent(frame.workspace); Point(frame.restore,frame.workspace,0,toolbarH+previewH+76)
    else
        frame.restore:SetParent(inspector); frame.restore:ClearAllPoints(); frame.restore:SetPoint("TOPRIGHT",-12,-2); frame.restore:SetSize(126,26)
    end
    S.HEIGHT=height; LayoutHost(frame,height)
    RefreshPanel(inspector); frame.layingOut=nil
end

-- Auras keeps native controls grouped by player intent. There is no simulated spell-rule table.
function S.RefreshAuras()
    if not auras then return end
    auras.master:Refresh()
    for _,row in ipairs(auras.controls) do row:Refresh() end
    auras.discovery:SetText("Automatic discovery · spell exclusions match only where native identity permits")
end
function S.AurasFrame()
    if auras then return auras end
    auras=CreateFrame("Frame"); auras:SetSize(940,S.AURAS_HEIGHT); auras:Hide(); auras.pageKey="auraweaveAuras"
    auras.master=MasterStrip(auras); auras.master:SetPoint("TOPLEFT"); auras.master:SetPoint("TOPRIGHT")
    auras.controls={}; auras.byKey={}; auras.groups={}
    local groups={{id="harmful",label="Harmful",icon="Spell_Shadow_ShadowWordPain",subtitle="Damage, curses & debuffs"},
        {id="helpful",label="Helpful",icon="Spell_Holy_Renew",subtitle="Healing, shields & buffs"}}
    for _,d in ipairs(groups) do
        local card=Panel(auras,"card"); card:SetHeight(188)
        local icon=card:CreateTexture(nil,"ARTWORK"); icon:SetPoint("TOPLEFT",16,-16); icon:SetSize(36,36)
        icon:SetTexture("Interface\\Icons\\"..d.icon); icon:SetTexCoord(.07,.93,.07,.93)
        local label=Label(card,"heading",d.label); label:SetPoint("TOPLEFT",62,-15); label:SetHeight(24); label:SetMaxLines(1); card.title=label
        local sub=Label(card,"meta",d.subtitle); sub:SetPoint("TOPLEFT",62,-39); sub:SetHeight(18); sub:SetMaxLines(1); card.subtitle=sub
        card.enabled=NewControl(card,byKey[d.id]); card.enabled:SetPoint("TOPLEFT",16,-72)
        card.limit=NewControl(card,byKey[d.id.."Limit"]); card.limit:SetPoint("TOPLEFT",16,-113)
        auras.controls[#auras.controls+1]=card.enabled; auras.controls[#auras.controls+1]=card.limit
        auras.byKey[d.id]=card.enabled; auras.byKey[d.id.."Limit"]=card.limit
        auras.groups[#auras.groups+1]=card
    end
    auras.filters=Panel(auras,"editor"); auras.filters.rows={}
    for _,key in ipairs({"onlyMine","timedOnly","maxDuration","sort","descending"}) do
        local row=NewControl(auras.filters,byKey[key]); auras.filters.rows[#auras.filters.rows+1]=row
        auras.controls[#auras.controls+1]=row; auras.byKey[key]=row
    end
    auras.hidden=Panel(auras,"editor"); auras.hidden.rows={}
    auras.hidden.toggle=Button(auras.hidden,"Hidden effects  ›",168,14,-10,function()
        auras.hidden.open=not auras.hidden.open; LayoutAuras(); RefreshLayout(auras)
    end)
    auras.hidden.note=Label(auras.hidden,"meta","Exact rank IDs where applicable. Matching is conditional; helpful effects on hostile targets and harmful effects on friendly targets may not match. No include-only or priority rules.")
    for _,key in ipairs({"helpfulHiddenSpells","harmfulHiddenSpells"}) do
        local row=NewControl(auras.hidden,byKey[key]); auras.hidden.rows[#auras.hidden.rows+1]=row
        auras.controls[#auras.controls+1]=row; auras.byKey[key]=row
    end
    auras.discovery=Label(auras,"meta",""); auras.discovery:SetMaxLines(2)
    auras.filters:EnableMouse(true)
    Tip(auras.filters,"Spell rules","The native engine discovers target effects automatically. Exact spell exclusions are conditional on native identity matching; include-only and priority rules are unavailable.")
    auras.restore=Button(auras,"Restore filters",138,nil,nil,function() S.Reset("auras") end)
    auras:SetScript("OnShow",function() LayoutAuras(); S.RefreshAuras() end)
    auras:SetScript("OnHide",S.Stop); auras:SetScript("OnSizeChanged",function() LayoutAuras() end)
    LayoutAuras(); return auras
end
LayoutAuras=function()
    if not auras or auras.layingOut then return end
    auras.layingOut=true
    local width=auras:GetWidth(); local two=width>=580; local cardW=two and (width-16)/2 or width
    for i,card in ipairs(auras.groups) do
        card:ClearAllPoints(); card:SetPoint("TOPLEFT",(two and i==2) and cardW+16 or 0,-46-((not two and i==2) and 202 or 0)); card:SetWidth(cardW)
        card.title:SetWidth(cardW-80); card.subtitle:SetWidth(cardW-80)
        card.enabled:SetWidth(cardW-32); card.limit:SetWidth(cardW-32)
    end
    local top=two and 250 or 452
    auras.filters:ClearAllPoints(); auras.filters:SetPoint("TOPLEFT",0,-top); auras.filters:SetWidth(width)
    local y=16
    for _,row in ipairs(auras.filters.rows) do
        row:ClearAllPoints(); row:SetPoint("TOPLEFT",16,-y); row:SetWidth(width-32); y=y+row:GetHeight()+10
    end
    auras.filters:SetHeight(y+4)
    local hiddenY=top+y+18
    auras.hidden:ClearAllPoints(); auras.hidden:SetPoint("TOPLEFT",0,-hiddenY); auras.hidden:SetWidth(width)
    auras.hidden.toggle:SetText(auras.hidden.open and "Hidden effects  ‹" or "Hidden effects  ›")
    auras.hidden.note:SetShown(auras.hidden.open==true)
    auras.hidden.note:ClearAllPoints(); auras.hidden.note:SetPoint("TOPLEFT",16,-48); auras.hidden.note:SetWidth(width-32)
    local hiddenHeight=44
    if auras.hidden.open then
        hiddenHeight=58+math.max(38,auras.hidden.note:GetStringHeight())
        for _,row in ipairs(auras.hidden.rows) do
            row:Show(); row:ClearAllPoints(); row:SetPoint("TOPLEFT",16,-hiddenHeight); row:SetWidth(width-32); hiddenHeight=hiddenHeight+row:GetHeight()+6
        end
    else for _,row in ipairs(auras.hidden.rows) do row:Hide() end end
    auras.hidden:SetHeight(hiddenHeight+8)
    auras.discovery:ClearAllPoints(); auras.discovery:SetPoint("TOPLEFT",4,-(hiddenY+hiddenHeight+26)); auras.discovery:SetWidth(width-180)
    auras.restore:ClearAllPoints(); auras.restore:SetPoint("TOPRIGHT",0,-(hiddenY+hiddenHeight+18))
    S.AURAS_HEIGHT=hiddenY+hiddenHeight+66; LayoutHost(auras,S.AURAS_HEIGHT); auras.layingOut=nil
end

local function Target(parent)
    local G=R.SettingsWidgets
    local target=Panel(parent,"espresso"); target:SetSize(260,64)
    target.portrait=target:CreateTexture(nil,"ARTWORK"); target.portrait:SetSize(46,46); target.portrait:SetPoint("LEFT",8,0)
    target.portrait:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01"); target.portrait:SetTexCoord(.08,.92,.08,.92)
    target.title=Label(target,"small","Ragefire Trogg"); target.title:SetPoint("TOPLEFT",62,-7); target.title:SetSize(160,20); target.title:SetMaxLines(1)
    target.level=Label(target,"meta","18"); target.level:SetPoint("TOPRIGHT",-9,-7); target.level:SetSize(22,16)
    target.health=G.Solid(target,"ARTWORK",{.56,.14,.10},1); target.health:SetPoint("TOPLEFT",62,-28); target.health:SetPoint("TOPRIGHT",-9,-28); target.health:SetHeight(12)
    target.mana=G.Solid(target,"ARTWORK",{.13,.28,.48},1); target.mana:SetPoint("TOPLEFT",62,-44); target.mana:SetPoint("TOPRIGHT",-9,-44); target.mana:SetHeight(6)
    target.percent=Label(target,"meta","73%"); target.percent:SetPoint("CENTER",target.health,"CENTER",0,0); target.percent:SetSize(70,16)
    return target
end
function S.EditPosition()
    S.FinishEdit()
    local p=R.AuraweavePosition
    if not p or not p.Edit then R.Print("Auraweave mover is unavailable this session."); return false end
    local ok,why=p.Edit(); if not ok and why then R.Print("Auraweave position: %s",why) end
    return ok,why
end
function S.RefreshPosition()
    if not position then return end
    position.master:Refresh(); RefreshPanel(position.inspector)
    local Cfg,A=C(),R.AuraweaveAppearance
    local w=Cfg.Get("matchWidth") and 260 or Cfg.Get("width")
    local scale=Cfg.Get("scale")/100
    local available=math.max(140,position.canvas:GetWidth()-64)
    local factor=math.min(1,available/math.max(w*scale,260))
    local pw=w*scale*factor
    local x=math.max(-available/4,math.min(available/4,Cfg.Get("x")*factor))
    local y=math.max(-54,math.min(54,Cfg.Get("y")*factor))
    local up=Cfg.Get("grow")=="up"
    position.target:SetScale(factor); position.target:ClearAllPoints(); position.target:SetPoint("CENTER",0,up and -45 or 64)
    local style=Cfg.Snapshot("harmful")
    local maxH=0
    for i,host in ipairs(position.rows) do
        host:ClearAllPoints()
        host:SetPoint(up and "BOTTOM" or "TOP",position.target,up and "TOP" or "BOTTOM",x,
            y+(up and 1 or -1)*(i-1)*(style.height+style.spacing)*scale)
        host:SetScale(scale*factor); host:SetSize(w,style.height)
        -- This is a known simulated schematic, not a native aura region.
        if A then
            if not host.regions then host.regions=A.Create(host,w,style,"harmful") end
            A.Apply(host.regions,w,style,"harmful")
            host.regions.bar:SetMinMaxValues(0,1); host.regions.bar:SetValue(i==1 and .68 or .43)
            host.regions.icon:SetTexture(i==1 and "Interface\\Icons\\Spell_Shadow_ShadowWordPain" or "Interface\\Icons\\Spell_Fire_Immolation")
            host.regions.name:SetText(i==1 and "Shadow Word: Pain" or "Immolate"); host.regions.time:SetText(i==1 and "12s" or "5s"); host.regions.stacks:SetText(i==1 and "2" or "")
        end
        maxH=maxH+style.height+style.spacing
    end
    position.width:SetWidth(pw); position.width:ClearAllPoints()
    position.width:SetPoint(up and "BOTTOM" or "TOP",position.target,up and "TOP" or "BOTTOM",x,
        y+(up and 1 or -1)*(maxH*scale+16))
    position.dimension:SetText(("%d px · %d%%"):format(w,Cfg.Get("scale"))); position.dimension:SetShown(position:GetWidth()>=850)
    local prefix=position:GetWidth()<850 and (("%d px · %d%% · "):format(w,Cfg.Get("scale"))) or ""
    position.caption:SetText(prefix..("X %d  /  Y %d  ·  grows %s  ·  fitted schematic"):format(Cfg.Get("x"),Cfg.Get("y"),up and "up" or "down"))
    local state=R.AuraweaveNative and R.AuraweaveNative.Status and R.AuraweaveNative.Status() or {}
    position.resolved:SetText("Resolved anchor · "..(state.anchor or "waiting for native display"))
end
function S.PositionFrame()
    if position then return position end
    local G=R.SettingsWidgets
    position=CreateFrame("Frame"); position:SetSize(940,S.POSITION_HEIGHT); position:Hide(); position.pageKey="auraweavePosition"
    position.master=MasterStrip(position); position.master:SetPoint("TOPLEFT"); position.master:SetPoint("TOPRIGHT")
    position.canvas=Panel(position,"canvas"); position.canvas:SetPoint("TOPLEFT",0,-46); position.canvas:SetClipsChildren(true)
    position.target=Target(position.canvas)
    position.rows={}
    for i=1,2 do position.rows[i]=CreateFrame("Frame",nil,position.canvas) end
    position.width=CreateFrame("Frame",nil,position.canvas); position.width:SetHeight(1)
    local line=G.Solid(position.width,"ARTWORK",G.pal.bronzeText,1); line:SetAllPoints()
    for _,side in ipairs({"LEFT","RIGHT"}) do
        local cap=G.Solid(position.width,"ARTWORK",G.pal.bronzeText,1); cap:SetSize(1,9); cap:SetPoint(side)
    end
    position.dimension=Label(position.width,"meta",""); position.dimension:SetPoint("BOTTOM",0,7); position.dimension:SetSize(220,18)
    local caption=Label(position.canvas,"meta","SIMULATED · target-relative placement"); caption:SetPoint("TOPLEFT",14,-14); caption:SetPoint("TOPRIGHT",-14,-14); caption:SetHeight(18)
    position.caption=Label(position.canvas,"meta",""); position.caption:SetPoint("BOTTOMLEFT",14,14); position.caption:SetPoint("BOTTOMRIGHT",-14,14)
    position.inspector=NewInspector(position,"position")
    position.edit=Button(position,"Edit in game",146,nil,nil,S.EditPosition)
    Tip(position.edit,"Edit in game","Uses TwichUI's established mover outside combat. Only Auraweave's independent holder moves.")
    position.restore=Button(position,"Restore position",150,nil,nil,function() S.Reset("position") end)
    position.resolved=Label(position,"meta","")
    position:SetScript("OnShow",function() LayoutPosition(); S.RefreshPosition() end)
    position:SetScript("OnHide",S.Stop); position:SetScript("OnSizeChanged",function() LayoutPosition() end)
    LayoutPosition(); return position
end
function S.PositionHeight()
    return position and position:GetWidth()<850 and S.DesignHeight() or S.POSITION_HEIGHT
end
LayoutPosition=function()
    if not position or position.layingOut then return end
    position.layingOut=true
    local w=position:GetWidth(); local wide=w>=850; local cw=wide and w-346 or w
    local available=S.DesignHeight()
    local canvasTop=wide and 46 or 78
    local canvasH=wide and 430 or math.max(150,math.min(230,math.floor(available*.43)))
    position.canvas:ClearAllPoints(); position.canvas:SetPoint("TOPLEFT",0,-canvasTop); position.canvas:SetSize(cw,canvasH)
    position.inspector.compact=not wide
    position.inspector:ClearAllPoints()
    local inspectorTop=wide and 46 or (canvasTop+canvasH+12)
    position.inspector:SetPoint("TOPLEFT",wide and cw+16 or 0,-inspectorTop)
    position.inspector:SetSize(wide and 330 or w,wide and 500 or math.max(84,available-inspectorTop))
    local bottom=wide and 494 or 38
    position.edit:ClearAllPoints(); position.edit:SetPoint("TOPLEFT",0,-bottom)
    position.restore:ClearAllPoints(); position.restore:SetPoint("TOPLEFT",156,-bottom)
    position.resolved:ClearAllPoints()
    if wide then position.resolved:SetPoint("TOPLEFT",4,-(bottom+40)); position.resolved:SetWidth(w-8)
    else position.resolved:SetPoint("TOPLEFT",position.canvas,"TOPLEFT",14,-34); position.resolved:SetWidth(cw-28) end
    position.resolved:SetHeight(18)
    S.POSITION_HEIGHT=wide and (bottom+76) or available
    LayoutHost(position,S.POSITION_HEIGHT); position.layingOut=nil
    S.RefreshPosition()
end

function S.ClearImport()
    prepared,importGeneration=nil,nil
    if profiles then
        if profiles.apply then profiles.apply:SetEnabled(false) end
        if profiles.importSample then profiles.importSample:Hide() end
        for _,row in ipairs(profiles.summaryRows or {}) do row:SetText("") end
        if profiles.summary then profiles.summary:SetText("Paste an export, then review the changes.") end
    end
end
local function Incoming(data,key,group)
    local value
    if group~="all" and data[group] then value=data[group][key] end
    if value==nil then value=data.all[key] end
    return value
end
function S.ReviewImport(text)
    S.FinishEdit(); S.ClearImport()
    local data,err=C().PreviewImport(text)
    if not data then
        if profiles then profiles.summary:SetText(err or "Invalid import.") end
        return nil,err
    end
    local changes={}; local design,auras,position=0,0,0
    for _,group in ipairs({"all","helpful","harmful"}) do
        for key in pairs(C().DEFAULTS) do
            if group=="all" or C().SCOPED[key] then
                local value=Incoming(data,key,group)
                if value~=C().Get(key,group) then
                    local section=C().SCOPED[key] and "Design" or ((key=="anchor" or key=="matchWidth" or key=="width" or key=="x" or key=="y" or key=="grow" or key=="scale") and "Position" or "Auras")
                    changes[#changes+1]={scope=group,key=key,value=value,section=section}
                    if section=="Design" then design=design+1 elseif section=="Position" then position=position+1 else auras=auras+1 end
                end
            end
        end
    end
    table.sort(changes,function(a,b) if a.scope==b.scope then return a.key<b.key end return a.scope<b.scope end)
    prepared,importGeneration=data,ProfileGeneration()
    if profiles then
        profiles.summary:SetText(("Validated · Design %d · Auras %d · Position %d changes. Enable switch excluded."):format(design,auras,position))
        for i,row in ipairs(profiles.summaryRows) do
            local change=changes[i]
            row:SetText(change and (change.scope .. " · " .. change.key .. " → " .. tostring(change.value)) or "")
        end
        if #changes>#profiles.summaryRows then profiles.summaryRows[#profiles.summaryRows]:SetText("+ " .. (#changes-#profiles.summaryRows+1) .. " more changes. This import replaces the module configuration.") end
        local A=R.AuraweaveAppearance
        if A then
            for i,group in ipairs({"harmful","helpful"}) do
                local style={}; for key in pairs(C().DEFAULTS) do style[key]=Incoming(data,key,group) end
                local sample=profiles.importBars[i]
                if not sample.regions then sample.regions=A.Create(sample,280,style,group) end
                A.Apply(sample.regions,280,style,group)
                sample.regions.bar:SetMinMaxValues(0,1); sample.regions.bar:SetValue(.64)
                sample.regions.name:SetText(group=="helpful" and "Renew · imported" or "Pain · imported")
                sample.regions.time:SetText("12s"); sample.regions.stacks:SetText("2")
                sample.regions.icon:SetTexture(group=="helpful" and "Interface\\Icons\\Spell_Holy_Renew" or "Interface\\Icons\\Spell_Shadow_ShadowWordPain")
            end
            profiles.importSample:Show()
        end
        profiles.apply:SetEnabled(true)
    end
    return data,changes
end
function S.ApplyImport()
    S.FinishEdit()
    if not prepared or importGeneration~=ProfileGeneration() then S.ClearImport(); return false,"Review the import again for this profile." end
    local ok,err=C().Import(prepared)
    S.ClearImport()
    if profiles then profiles.summary:SetText(ok and "Auraweave import applied. Undo is available on Design." or (err or "Import was not applied.")) end
    return ok,err
end

-- Preset cards render the same appearance regions as the canvas, without mutating configuration.
local PRESET_STYLE={
    living={preset="living",track="charcoal",fillTexture="auto",brightness=65,border=false,motion="subtle",edgeGlow=true,wisps=true,motes=false},
    static={preset="static",track="charcoal",fillTexture="auto",brightness=65,border=false,motion="static",edgeGlow=true,wisps=true,motes=false},
    minimal={preset="minimal",track="graphite",fillTexture="minimal",brightness=55,border=false,motion="static",edgeGlow=false,wisps=false,motes=false,iconBorder=false},
    bronze={preset="bronze",track="warm_leather",fillTexture="auto",brightness=65,border=true,borderMaterial="bronze",borderThickness=1,motion="subtle",edgeGlow=true,wisps=true,motes=false,iconBorder=true},
}
local PRESET_NOTE={living="Layered ink · Subtle",static="Rich material · still",minimal="Quiet, compact, frameless",bronze="Fine edge · framed icon"}
local function ApplyPresetCard(card,width)
    local A=R.AuraweaveAppearance
    if not A then return end
    for i,polarity in ipairs({"harmful","helpful"}) do
        local style=C().Snapshot(scope)
        for key,value in pairs(PRESET_STYLE[card.id]) do style[key]=value end
        -- A card shows a legible canonical scale while preserving this preset's materials and palette.
        style.height=18; style.fontSize=11; style.opacity=100
        local host=card.samples[i]; host:SetSize(width,18)
        if not host.regions then host.regions=A.Create(host,width,style,polarity) end
        A.Apply(host.regions,width,style,polarity)
        host.regions.bar:SetMinMaxValues(0,1); host.regions.bar:SetValue(i==1 and .71 or .54)
        host.regions.icon:SetTexture(i==1 and "Interface\\Icons\\Spell_Shadow_ShadowWordPain" or "Interface\\Icons\\Spell_Holy_Renew")
        host.regions.name:SetText(i==1 and "Shadow Word: Pain" or "Renew"); host.regions.time:SetText(i==1 and "12s" or "8s"); host.regions.stacks:SetText("")
    end
end
function S.RefreshProfiles()
    if not profiles then return end
    profiles.master:Refresh(); profiles.scopes:Refresh()
    profiles.export:SetEnabled(C().CanEdit())
    profiles.review:SetEnabled(C().CanEdit())
    profiles.restore:SetEnabled(C().CanEdit())
    if not C().CanEdit() then
        S.ClearImport(); profiles.summary:SetText("Read-only profile · import and export unavailable")
    end
    profiles.current:SetText((R.Profiles and R.Profiles.Current()) or "Default")
    profiles.presetLabel:SetText("Appearance presets  ·  "..ScopeLabel())
    for id,b in pairs(profiles.presets) do b:SetEnabled(C().CanEdit()); b:SetSelected(C().Get("preset",scope)==id); ApplyPresetCard(b,math.max(100,b:GetWidth()-32)) end
end
function S.ProfilesFrame()
    if profiles then return profiles end
    local G,M=R.SettingsWidgets,R.SettingsMaterial
    profiles=CreateFrame("Frame"); profiles:SetSize(940,S.PROFILES_HEIGHT); profiles:Hide(); profiles.pageKey="auraweaveProfiles"
    profiles.master=MasterStrip(profiles); profiles.master:SetPoint("TOPLEFT"); profiles.master:SetPoint("TOPRIGHT")
    local current=Label(profiles,"meta","TwichUI profile"); current:SetPoint("TOPLEFT",4,-46); current:SetSize(200,18)
    profiles.current=Label(profiles,"heading",""); profiles.current:SetPoint("TOPLEFT",4,-65); profiles.current:SetPoint("TOPRIGHT",-220,-65)
    profiles.manage=Button(profiles,"Manage profiles",166,nil,nil,function() R:OpenSettings("profiles") end); profiles.manage:SetPoint("TOPRIGHT",0,-54)
    profiles.scopes=ScopeStrip(profiles); profiles.scopes:SetPoint("TOPLEFT",0,-104)
    profiles.presetLabel=Label(profiles,"meta",""); profiles.presetLabel:SetPoint("TOPLEFT",4,-148)
    profiles.presets={}; profiles.presetOrder={}
    for _,choice in ipairs(C().CHOICES.preset) do
        local id=choice[1]
        local b=M.Segment(profiles,"",340,function() S.Preset(id); S.RefreshProfiles() end)
        if b.text then b.text:Hide() end
        b.id=id; b.title=Label(b,"small",choice[2]); b.title:SetPoint("TOPLEFT",16,-12); b.title:SetPoint("TOPRIGHT",-16,-12); b.title:SetHeight(20); b.title:SetMaxLines(1)
        b.note=Label(b,"meta",PRESET_NOTE[id]); b.note:SetPoint("TOPLEFT",16,-35); b.note:SetPoint("TOPRIGHT",-16,-35); b.note:SetMaxLines(1)
        b.samples={}
        for i=1,2 do
            local host=CreateFrame("Frame",nil,b); host:SetPoint("TOPLEFT",16,-58-(i-1)*22)
            b.samples[i]=host
        end
        Tip(b,choice[2],function() return "Apply this appearance to "..ScopeLabel()..". Aura filters and position stay as configured." end)
        profiles.presets[id]=b; profiles.presetOrder[#profiles.presetOrder+1]=b
    end
    profiles.transferToggle=Button(profiles,"Import / export  ›",170,nil,nil,function()
        CancelColor(); S.FinishEdit(); profiles.transferOpen=not profiles.transferOpen
        if not profiles.transferOpen then profiles.input:ClearFocus(); S.ClearImport() end
        LayoutProfiles(); RefreshLayout(profiles)
    end)
    profiles.restore=Button(profiles,"Restore all Auraweave settings",252,nil,nil,function() S.Reset("all") end)
    profiles.transfer=Panel(profiles,"editor"); profiles.transfer:SetHeight(442)
    local transfer=profiles.transfer
    local title=Label(transfer,"small","Module import / export"); title:SetPoint("TOPLEFT",14,-12); title:SetPoint("TOPRIGHT",-14,-12); title:SetHeight(20)
    local note=Label(transfer,"meta","Design, filters & position · enable switch excluded"); note:SetPoint("TOPLEFT",14,-34); note:SetPoint("TOPRIGHT",-14,-34); note:SetHeight(18)
    local well=CreateFrame("ScrollFrame",nil,transfer,"BackdropTemplate"); well:SetPoint("TOPLEFT",14,-62); well:SetPoint("TOPRIGHT",-14,-62); well:SetHeight(92)
    well:EnableMouseWheel(true); G.Well(well)
    local input=G.EditBox(well,600,92); input:SetMultiLine(true); input:SetMaxLetters(C().MAX_IMPORT); input:SetAutoFocus(false)
    input:SetPoint("TOPLEFT"); input:SetTextInsets(8,8,8,8); input:SetJustifyH("LEFT"); input:SetJustifyV("TOP"); input:SetFontObject("GameFontHighlightSmall"); well:SetScrollChild(input)
    local measure=profiles:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall"); measure:Hide()
    input:SetScript("OnTextChanged",function(self)
        measure:SetText(self:GetText()); self:SetHeight(math.max(92,measure:GetStringHeight()+20)); S.ClearImport()
    end)
    input:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    well:SetScript("OnMouseWheel",function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(math.max(0,input:GetHeight()-92),self:GetVerticalScroll()-delta*24)))
    end)
    input:SetScript("OnCursorChanged",function(_,_,y,_,height)
        local top=-y; local now=well:GetVerticalScroll()
        if top<now then well:SetVerticalScroll(top) elseif top+height>now+92 then well:SetVerticalScroll(top+height-92) end
    end)
    profiles.input=input; profiles.importWell=well; profiles.measure=measure
    profiles.export=Button(transfer,"Copy export",124,14,-168,function()
        S.ClearImport()
        local text,why=C().Export()
        if not text then profiles.summary:SetText(why or "Export unavailable for this protected profile."); return end
        input:SetText(text); input:SetFocus(); input:HighlightText(); profiles.summary:SetText("Export selected · Ctrl+C to copy")
    end)
    profiles.review=Button(transfer,"Review import",126,146,-168,function() S.ReviewImport(input:GetText()) end)
    profiles.apply=Button(transfer,"Apply import",124,280,-168,S.ApplyImport)
    profiles.clear=Button(transfer,"Clear",74,412,-168,function() input:SetText(""); S.ClearImport() end)
    profiles.summary=Label(transfer,"small",""); profiles.summary:SetPoint("TOPLEFT",14,-210); profiles.summary:SetPoint("TOPRIGHT",-14,-210)
    profiles.summaryRows={}
    for i=1,6 do
        local row=Label(transfer,"meta",""); row:SetPoint("TOPLEFT",18,-248-(i-1)*18); row:SetPoint("TOPRIGHT",-18,-248-(i-1)*18); row:SetMaxLines(1)
        profiles.summaryRows[i]=row
    end
    profiles.importSample=CreateFrame("Frame",nil,transfer); profiles.importSample:SetHeight(64); profiles.importSample:SetPoint("TOPLEFT",14,-366); profiles.importSample:SetPoint("TOPRIGHT",-14,-366)
    local sampleLabel=Label(profiles.importSample,"meta","Imported style · preview only"); sampleLabel:SetPoint("TOPLEFT"); sampleLabel:SetPoint("TOPRIGHT"); sampleLabel:SetHeight(18)
    profiles.importBars={}
    for i=1,2 do
        local bar=CreateFrame("Frame",nil,profiles.importSample); bar:SetPoint("TOPLEFT",0,-18-(i-1)*22); profiles.importBars[i]=bar
    end
    profiles:SetScript("OnShow",function() LayoutProfiles(); S.RefreshProfiles() end)
    profiles:SetScript("OnHide",function() input:ClearFocus(); S.ClearImport(); S.Stop() end)
    profiles:SetScript("OnSizeChanged",function() LayoutProfiles() end)
    S.ClearImport(); LayoutProfiles(); S.RefreshProfiles(); return profiles
end
LayoutProfiles=function()
    if not profiles or profiles.layingOut then return end
    profiles.layingOut=true
    local w=profiles:GetWidth()
    profiles.current:SetWidth(math.max(100,w-220)); profiles.current:SetHeight(26)
    profiles.presetLabel:SetWidth(w-8); profiles.presetLabel:SetHeight(18)
    local columns=w>=700 and 2 or 1; local cardW=(w-(columns-1)*12)/columns
    for i,b in ipairs(profiles.presetOrder) do
        b:ClearAllPoints(); b:SetPoint("TOPLEFT",((i-1)%columns)*(cardW+12),-174-math.floor((i-1)/columns)*124); b:SetSize(cardW,112); b.title:SetWidth(cardW-32); b.note:SetWidth(cardW-32)
        ApplyPresetCard(b,cardW-32)
    end
    local y=174+math.ceil(#profiles.presetOrder/columns)*124+2
    profiles.transferToggle:ClearAllPoints(); profiles.transferToggle:SetPoint("TOPLEFT",0,-y)
    profiles.transferToggle:SetText(profiles.transferOpen and "Import / export  ‹" or "Import / export  ›")
    profiles.restore:ClearAllPoints(); profiles.restore:SetPoint("TOPRIGHT",0,-y)
    if w<500 then profiles.restore:SetPoint("TOPRIGHT",0,-(y+36)); y=y+36 end
    profiles.transfer:SetShown(profiles.transferOpen==true)
    profiles.transfer:ClearAllPoints(); profiles.transfer:SetPoint("TOPLEFT",0,-(y+42)); profiles.transfer:SetWidth(w)
    profiles.input:SetWidth(w-28); profiles.measure:SetWidth(w-48)
    if w<540 then
        profiles.export:ClearAllPoints(); profiles.export:SetPoint("TOPLEFT",14,-168)
        profiles.review:ClearAllPoints(); profiles.review:SetPoint("TOPLEFT",146,-168)
        profiles.apply:ClearAllPoints(); profiles.apply:SetPoint("TOPLEFT",14,-202)
        profiles.clear:ClearAllPoints(); profiles.clear:SetPoint("TOPLEFT",146,-202)
        profiles.summary:ClearAllPoints(); profiles.summary:SetPoint("TOPLEFT",14,-242); profiles.summary:SetPoint("TOPRIGHT",-14,-242)
        for i,row in ipairs(profiles.summaryRows) do row:ClearAllPoints(); row:SetPoint("TOPLEFT",18,-280-(i-1)*18); row:SetWidth(w-36) end
        profiles.importSample:ClearAllPoints(); profiles.importSample:SetPoint("TOPLEFT",14,-398); profiles.importSample:SetPoint("TOPRIGHT",-14,-398)
        profiles.transfer:SetHeight(474)
    else
        profiles.export:ClearAllPoints(); profiles.export:SetPoint("TOPLEFT",14,-168)
        profiles.review:ClearAllPoints(); profiles.review:SetPoint("TOPLEFT",146,-168)
        profiles.apply:ClearAllPoints(); profiles.apply:SetPoint("TOPLEFT",280,-168)
        profiles.clear:ClearAllPoints(); profiles.clear:SetPoint("TOPLEFT",412,-168)
        profiles.summary:ClearAllPoints(); profiles.summary:SetPoint("TOPLEFT",14,-210); profiles.summary:SetPoint("TOPRIGHT",-14,-210)
        for i,row in ipairs(profiles.summaryRows) do row:ClearAllPoints(); row:SetPoint("TOPLEFT",18,-248-(i-1)*18); row:SetWidth(w-36) end
        profiles.importSample:ClearAllPoints(); profiles.importSample:SetPoint("TOPLEFT",14,-366); profiles.importSample:SetPoint("TOPRIGHT",-14,-366)
        profiles.transfer:SetHeight(442)
    end
    S.PROFILES_HEIGHT=y+52+(profiles.transferOpen and profiles.transfer:GetHeight() or 0)
    LayoutHost(profiles,S.PROFILES_HEIGHT); profiles.layingOut=nil
end

-- Used only by the shell's opt-in search hook. Normal component selection never scrolls the outer page.
function S.RevealSetting(id)
    if id=="auraweave" then return S.Frame().master.enable end
    local key=type(id)=="string" and id:gsub("^auraweave","") or ""
    key=key:sub(1,1):lower()..key:sub(2)
    if key=="enabled" or key=="auraweave" then return frame and frame.master.enable end
    local d=byKey[key]
    if not d then return nil end
    if d.context=="auras" then
        local host=S.AurasFrame()
        if d.kind=="spells" then host.hidden.open=true; LayoutAuras(); RefreshLayout(host) end
        return host.byKey[key]
    end
    local f
    if d.context=="position" then f=S.PositionFrame().inspector
    else S.Frame(); S.Select(d.context); S.RefreshFrame(); f=inspector end
    f.advanced[d.context]=d.advanced or f.advanced[d.context]
    RefreshPanel(f)
    local panel=f.panels[d.context]; local row=panel and (key=="preset" and panel.presets or panel.byKey[key])
    if row then
        local _,_,_,_,offset=row:GetPoint(1)
        f.scroll:SetVerticalScroll(math.max(0,math.min(math.max(0,f.content:GetHeight()-f.scroll:GetHeight()),-(offset or 0)-8)))
    end
    return row
end
if C() then C().Subscribe(function() S.QueueRefresh() end) end
if R.OnSettingsClosed then R.OnSettingsClosed(function() S.Stop(); S.ClearImport() end) end
local function ProfileChanged()
        S.Stop(); S.ClearImport(); scope,part,showAll="all","bars",true
        if frame then frame.preview.model:Replay(false) end
        S.QueueRefresh()
end
if R.Profiles and R.Profiles.OnApply then
    R.Profiles.OnApply("views","auraweaveStudio",ProfileChanged)
end
if R.Profiles and R.Profiles.OnChange then
    R.Profiles.OnChange(function(kind) if kind=="duplicate" then ProfileChanged() end end)
end
