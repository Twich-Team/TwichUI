-- Local Studio coordination: transient selection, bounded edits and explicit import review.
-- Feature configuration and history belong to AuraweaveConfig; the large Kit shell owns navigation.
local R = TwichUI
local S = { HEIGHT = 446, PROFILES_HEIGHT = 716 }
R.AuraweaveStudio = S
local scope, part, showAll = "all", "bars", true
local frame, profiles, position, edit, dragging, editTimer, refreshTimer, prepared, importGeneration
local generation, revealPart = 0, nil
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
            local UI=R.SettingsUI
            if revealPart and UI and UI.View and UI.RevealFrame then
                local view=UI.View("auraweave")
                local ids={bars="Height",icon="Icon",fill="Palette",text="Name",motion="Motion"}
                local row=view and view.rows and view.rows["auraweave"..ids[revealPart]]
                if row then UI.RevealFrame(row.frame) end
            end
            revealPart=nil
        end
        if profiles and profiles:IsVisible() then S.RefreshProfiles(); RefreshOwned() end
        if position and position:IsVisible() then S.RefreshPosition(); RefreshOwned() end
    end)
end
function S.Select(id)
    if not ({bars=true,icon=true,fill=true,text=true,motion=true})[id] then return false end
    S.EndDrag(); part,showAll,revealPart=id,false,id
    if frame then frame.preview:Select(id) end
    S.QueueRefresh(); return true
end
function S.SetScope(id)
    if id~="all" and id~="helpful" and id~="harmful" then return false end
    S.EndDrag(); scope=id; S.QueueRefresh(); return true
end
function S.SetShowAll(value) showAll=value==true; S.QueueRefresh() end
function S.OnShow()
    -- Search opens the requested real Kit row, even when another context was previously selected.
    showAll=true
end
function S.Stop()
    S.EndDrag(); generation=generation+1; revealPart=nil
    if refreshTimer then refreshTimer:Cancel(); refreshTimer=nil end
    if frame then frame.preview:Stop() end
end
function S.Preset(id) S.FinishEdit(); return C().ApplyPreset(id,scope) end
function S.Undo() S.FinishEdit(); return C().Undo() end
function S.Redo() S.FinishEdit(); return C().Redo() end
function S.Reset(section)
    S.FinishEdit()
    local target = section=="design" and scope or "all"
    local pg=ProfileGeneration()
    local what = section=="all" and "all Auraweave settings (design, filters and position)" or (section .. " settings for " .. target)
    R.Interact.Confirm("TWICHUI_AURAWEAVE_RESET","Restore " .. what .. "? The enable switch stays unchanged.",function()
        if pg~=ProfileGeneration() then return end
        C().Reset(section,target)
    end,{accept="Restore defaults"})
end

local function Button(parent,label,width,x,y,fn)
    local b=R.SettingsWidgets.Button(parent,label,width,"secondary",fn); b:SetPoint("TOPLEFT",x,y); return b
end
function S.RefreshFrame()
    if not frame then return end
    for id,b in pairs(frame.parts) do b:SetSelected(id==part) end
    frame.scope:SetValue(scope,scope=="all" and "All (shared style)" or (scope=="helpful" and "Helpful" or "Harmful"))
    frame.undo:SetEnabled(C().CanUndo() or edit==true); frame.redo:SetEnabled(C().CanRedo())
    frame.context:SetText((part:sub(1,1):upper() .. part:sub(2)) .. " inspector · " .. (scope=="all" and "shared style; group overrides remain" or scope .. " group"))
end
function S.Frame()
    if frame then return frame end
    local G,M=R.SettingsWidgets,R.SettingsMaterial
    frame=CreateFrame("Frame"); frame:SetSize(640,S.HEIGHT); frame:Hide()
    frame.preview=R.AuraweavePreview.Create(frame,S.Select); frame.preview:SetPoint("TOPLEFT")
    frame.parts={}
    for i,id in ipairs({"bars","icon","fill","text","motion"}) do
        local b=M.Segment(frame,id:sub(1,1):upper()..id:sub(2),76,function() S.Select(id) end)
        b:SetPoint("TOPLEFT",4+(i-1)*82,-354); frame.parts[id]=b
    end
    frame.undo=Button(frame,"Undo",72,422,-354,S.Undo)
    frame.redo=Button(frame,"Redo",72,502,-354,S.Redo)
    local label=G.Text(frame,"small"); label:SetPoint("TOPLEFT",4,-396); label:SetText("Editing scope")
    frame.scope=G.Dropdown(frame,180,S.SetScope); frame.scope:SetPoint("TOPLEFT",120,-390)
    frame.scope:SetChoices({{value="all",label="All (shared style)"},{value="helpful",label="Helpful"},{value="harmful",label="Harmful"}})
    M.ContextTip(frame.scope,"Editing scope","All changes the shared base. Existing Helpful/Harmful overrides remain. Restore a group's design to inherit the shared style. Selecting a sample never changes scope.")
    Button(frame,"Restore style",124,312,-390,function() S.Reset("design") end)
    Button(frame,"All controls",124,444,-390,function() S.SetShowAll(true) end)
    frame.context=G.Text(frame,"meta"); frame.context:SetPoint("TOPLEFT",4,-428); frame.context:SetWidth(620)
    frame:SetScript("OnShow",function() S.RefreshFrame(); frame.preview:Invalidate() end)
    frame:SetScript("OnHide",S.Stop)
    frame:SetScript("OnSizeChanged",function(_,w) frame.preview:SetWidth(w) end)
    return frame
end

function S.RefreshPosition()
    if not position then return end
    local w=C().Get("matchWidth") and 240 or C().Get("width")
    local scale=C().Get("scale")/100
    local x,y=C().Get("x"),C().Get("y")
    local up=C().Get("grow")=="up"
    local sampleScale=math.min(1,360/math.max(100,w*scale))
    local sampleWidth=w*scale*sampleScale
    -- Geometry is illustrative and clipped, with precise saved values spelled out below it.
    -- Offsets never query a native holder or a third-party frame.
    position.target:SetWidth(240*sampleScale)
    position.bars:ClearAllPoints()
    position.bars:SetPoint(up and "BOTTOM" or "TOP",position.target,up and "TOP" or "BOTTOM",
        math.max(-100,math.min(100,x*sampleScale)),math.max(-40,math.min(40,y*sampleScale)))
    position.bars:SetSize(sampleWidth,38); position.bars:SetScale(1)
    for i,bar in ipairs(position.rows) do
        bar:SetWidth(sampleWidth); bar:ClearAllPoints()
        bar:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT",position.bars,up and "BOTTOMLEFT" or "TOPLEFT",0,(up and 1 or -1)*(i-1)*20)
    end
    position.caption:SetText(("Schematic · %d px %s width · scale %d%% · X %d / Y %d · grows %s"):format(w,
        C().Get("matchWidth") and "sample target" or "fallback",C().Get("scale"),x,y,up and "up" or "down"))
    position.note:SetText("This sample illustrates placement; offsets are fitted to this canvas. Use numeric controls or Edit in game for exact placement.")
end
function S.PositionFrame()
    if position then return position end
    local G=R.SettingsWidgets
    position=CreateFrame("Frame",nil,nil,"BackdropTemplate"); position:SetSize(640,210); position:Hide()
    G.Well(position); position:SetClipsChildren(true)
    position.target=CreateFrame("Frame",nil,position,"BackdropTemplate")
    position.target:SetSize(240,28); position.target:SetPoint("CENTER",0,-4)
    G.Surface(position.target,G.pal.surface,1,G.pal.control,1)
    local label=G.Text(position.target,"meta"); label:SetPoint("CENTER"); label:SetText("Sample target · not your live frame")
    position.bars=CreateFrame("Frame",nil,position)
    position.rows={}
    for i=1,2 do
        local bar=CreateFrame("Frame",nil,position.bars)
        bar:SetSize(240,18)
        local fill=bar:CreateTexture(nil,"BACKGROUND"); fill:SetAllPoints()
        local A=R.AuraweaveAppearance
        fill:SetTexture(A and (A.MEDIA.."fill\\living_ink.tga") or "Interface\\Buttons\\WHITE8x8"); fill:SetVertexColor(.60,.40,.82,1)
        local name=G.Text(bar,"meta"); name:SetPoint("LEFT",6,0); name:SetText(i==1 and "Shadow Word: Pain · sample" or "Immolate · sample")
        position.rows[i]=bar
    end
    position.caption=G.Text(position,"meta"); position.caption:SetPoint("TOPLEFT",12,-12); position.caption:SetWidth(612)
    position.note=G.Text(position,"meta"); position.note:SetPoint("BOTTOMLEFT",12,10); position.note:SetWidth(612)
    position:SetScript("OnShow",S.RefreshPosition)
    position:SetScript("OnHide",S.Stop)
    return position
end

function S.ClearImport()
    prepared,importGeneration=nil,nil
    if profiles then
        if profiles.apply then profiles.apply:SetEnabled(false) end
        if profiles.importSample then profiles.importSample:Hide() end
        for _,row in ipairs(profiles.summaryRows or {}) do row:SetText("") end
        if profiles.summary then profiles.summary:SetText("Paste a module export, then review it. Nothing applies until you choose Apply import.") end
    end
end
local function Incoming(data,key,group)
    local value
    if group~="all" then value=data[group][key] end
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
function S.RefreshProfiles()
    if not profiles then return end
    profiles.current:SetText("Current TwichUI profile: " .. ((R.Profiles and R.Profiles.Current()) or "Default"))
    profiles.presetLabel:SetText("Appearance presets · " .. (scope=="all" and "shared style; group overrides remain" or scope))
    for id,b in pairs(profiles.presets) do b:SetSelected(C().Get("preset",scope)==id) end
end
function S.ProfilesFrame()
    if profiles then return profiles end
    local G,M=R.SettingsWidgets,R.SettingsMaterial
    profiles=CreateFrame("Frame"); profiles:SetSize(640,S.PROFILES_HEIGHT); profiles:Hide()
    profiles.current=G.Text(profiles,"heading"); profiles.current:SetPoint("TOPLEFT",4,-4)
    local note=G.Text(profiles,"small"); note:SetPoint("TOPLEFT",4,-32); note:SetWidth(620)
    note:SetText("Named profiles, copies, renames and deletion use TwichUI's existing Profiles page.")
    Button(profiles,"Manage TwichUI profiles",224,4,-60,function() R:OpenSettings("profiles") end)
    profiles.presetLabel=G.Text(profiles,"small"); profiles.presetLabel:SetPoint("TOPLEFT",4,-102)
    profiles.presets={}
    for i,choice in ipairs(C().CHOICES.preset) do
        local id=choice[1]
        local b=M.Segment(profiles,choice[2],148,function() S.Preset(id); S.RefreshProfiles() end)
        b:SetPoint("TOPLEFT",4+(i-1)*156,-130); b:SetHeight(62)
        local swatch=b:CreateTexture(nil,"OVERLAY"); swatch:SetPoint("BOTTOMLEFT",12,10); swatch:SetPoint("BOTTOMRIGHT",-12,10); swatch:SetHeight(8)
        local A=R.AuraweaveAppearance
        swatch:SetTexture(A and A.MEDIA and (A.MEDIA .. (id=="minimal" and "fill\\minimal.tga" or "fill\\living_ink.tga")) or "Interface\\Buttons\\WHITE8x8")
        swatch:SetVertexColor(.66,.48,.86,1)
        profiles.presets[id]=b
    end
    local transfer=G.Text(profiles,"heading"); transfer:SetPoint("TOPLEFT",4,-212); transfer:SetText("Module import / export")
    local well=CreateFrame("ScrollFrame",nil,profiles,"BackdropTemplate")
    well:SetPoint("TOPLEFT",4,-244); well:SetSize(620,112); well:EnableMouseWheel(true); G.Well(well)
    local input=G.EditBox(well,596,112); input:SetMultiLine(true); input:SetMaxLetters(C().MAX_IMPORT); input:SetAutoFocus(false)
    input:SetPoint("TOPLEFT",0,0); input:SetJustifyH("LEFT"); input:SetJustifyV("TOP")
    input:SetTextInsets(8,8,8,8); input:SetFontObject("GameFontHighlightSmall"); well:SetScrollChild(input)
    local measure=profiles:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
    measure:SetWidth(580); measure:Hide()
    input:SetScript("OnTextChanged",function(self)
        measure:SetText(self:GetText()); self:SetHeight(math.max(112,measure:GetStringHeight()+20)); S.ClearImport()
    end)
    well:SetScript("OnMouseWheel",function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(math.max(0,input:GetHeight()-112),self:GetVerticalScroll()-delta*24)))
    end)
    input:SetScript("OnCursorChanged",function(_,_,y,_,height)
        local top=-y; local current=well:GetVerticalScroll()
        if top<current then well:SetVerticalScroll(top) elseif top+height>current+112 then well:SetVerticalScroll(top+height-112) end
    end)
    profiles.input=input
    Button(profiles,"Copy export",132,4,-368,function()
        S.ClearImport(); input:SetText(C().Export()); input:SetFocus(); input:HighlightText()
        profiles.summary:SetText("Module export selected. Press Ctrl+C to copy. The enable switch is excluded.")
    end)
    Button(profiles,"Review import",132,144,-368,function() S.ReviewImport(input:GetText()) end)
    profiles.apply=Button(profiles,"Apply import",132,284,-368,S.ApplyImport)
    Button(profiles,"Clear",84,424,-368,function() input:SetText(""); S.ClearImport() end)
    profiles.summary=G.Text(profiles,"small"); profiles.summary:SetPoint("TOPLEFT",4,-412); profiles.summary:SetWidth(620)
    profiles.summaryRows={}
    for i=1,6 do
        local row=G.Text(profiles,"meta"); row:SetPoint("TOPLEFT",8,-450-(i-1)*22); row:SetWidth(612)
        profiles.summaryRows[i]=row
    end
    profiles.importSample=CreateFrame("Frame",nil,profiles)
    profiles.importSample:SetSize(620,78); profiles.importSample:SetPoint("TOPLEFT",4,-582)
    local sampleLabel=G.Text(profiles.importSample,"meta"); sampleLabel:SetPoint("TOPLEFT",0,0)
    sampleLabel:SetText("Imported design · simulated fixed samples · no changes applied yet")
    profiles.importBars={}
    for i=1,2 do
        local bar=CreateFrame("Frame",nil,profiles.importSample); bar:SetPoint("TOPLEFT",(i-1)*310,-24)
        profiles.importBars[i]=bar
    end
    Button(profiles,"Restore all Auraweave settings",270,4,-674,function() S.Reset("all") end)
    profiles:SetScript("OnShow",function() S.RefreshProfiles() end)
    profiles:SetScript("OnHide",function() input:ClearFocus(); S.ClearImport(); S.Stop() end)
    S.ClearImport(); S.RefreshProfiles(); return profiles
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
