-- Foresight appearance and inspector share the reminder model and its isolated drawing surface.
local R = TwichUI
local S, C = R.SettingsCenter, R.DesignComponents
local U, RM, D, E = S.Components, R.Reminders, R.ReminderDisplay, R.ReminderEval
local A = {}
U.ForesightAppearance = A

local function Context(parent)
    local p = parent
    while p and not p.centerWorkspace do p = p:GetParent() end
    return p and p.ctx or R.QuietForged.Context(parent)
end

local function Choices(list)
    local out = {}
    for _, entry in ipairs(list) do out[#out+1] = { value = entry[1], label = entry[2] } end
    return out
end

local function TemplatePreview(env)
    return env.templatePreview and env.templatePreview()
end

local function PreviewView(env)
    if env.previewView then return env.previewView() end
    return env.view()
end

local function Editable(env)
    if TemplatePreview(env) then return false end
    local v=env.view()
    if not v or S.reviewPrivacy and v.id~=nil then return false end
    return not env.canEdit or env.canEdit()
end

local function Identity(env, owner)
    local v=env.view()
    return v and ((env.identity and env.identity()) or v.id or owner)
end

local function Sound(env)
    if S.reviewPrivacy or TemplatePreview(env) then return end
    local v = env.view()
    if not v then return end
    local ok, why = R.ReminderController.PlaySound(v.sound)
    env.status(ok and "Playing reminder sound." or ({none="Choose a sound first.",missing="That sound is unavailable.",refused="The game refused to play the sound."})[why] or "Could not play sound.")
end

local function RGBA(v)
    return tonumber(v:sub(3,4),16)/255, tonumber(v:sub(5,6),16)/255, tonumber(v:sub(7,8),16)/255, tonumber(v:sub(1,2),16)/255
end
local function Hex(r,g,b,a)
    return ("%02x%02x%02x%02x"):format(math.floor(a*255+.5),math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5))
end

-- A world preview owns no entry in ReminderDisplay's live frame table. The
-- same renderer draws it at actual size, and Finish only updates the draft.
local function ScreenPreview(owner, env)
    local ctx = Context(owner)
    local sample, toolbar, finish, cancel, title
    local active, moving, identity
    local function Stop()
        active, moving, identity = nil, nil, nil
        if sample then sample:StopMovingOrSizing(); sample:Hide() end
        if toolbar then toolbar:Hide() end
    end
    local function Current()
        local v = env.view()
        return active and v and not TemplatePreview(env) and Identity(env,owner) == identity and owner:IsVisible() and not InCombatLockdown()
    end
    local function Build()
        sample = D.NewSurface(UIParent)
        sample:SetFrameStrata("FULLSCREEN_DIALOG"); sample:SetClampedToScreen(true)
        if sample.SetDontSavePosition then sample:SetDontSavePosition(true) end
        sample:SetMovable(true); sample:RegisterForDrag("LeftButton")
        local label = sample:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("BOTTOM", sample, "TOP", 0, 6)
        label:SetText("Foresight sample")
        sample:SetScript("OnDragStart", function(self)
            if Current() and moving then self:StartMoving() end
        end)
        sample:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        toolbar = C.Panel(ctx, UIParent, false, "charcoal_panel", "panel")
        toolbar:SetSize(400,78)
        toolbar:ClearAllPoints(); toolbar:SetPoint("TOP", UIParent, "TOP", 0, -36)
        toolbar:SetFrameStrata("FULLSCREEN_DIALOG"); toolbar:SetFrameLevel(sample:GetFrameLevel()+5); toolbar:EnableMouse(true)
        title = U.Place(C.Text(ctx,toolbar,"sectionTitle",""),toolbar,12,8,376)
        cancel = U.Place(C.Button(ctx,toolbar,"Close preview",130,"secondary",Stop),toolbar,12,40)
        finish = C.Button(ctx,toolbar,"Use position",136,"primary",function()
            if Current() and Editable(env) then
                local v = env.view()
                local x,y = D.OffsetFor(sample, v.place.point)
                if x and y and env.change(RM.SetPosition, v.place.point, x, y) then Stop() end
            else Stop() end
        end)
        U.Place(finish,toolbar,252,40)
        toolbar:SetScript("OnHide", function() if active then Stop() end end)
        toolbar:RegisterEvent("PLAYER_REGEN_DISABLED")
        toolbar:SetScript("OnEvent", Stop)
        owner:HookScript("OnHide", Stop)
    end
    local api = {}
    function api:Open(place)
        if TemplatePreview(env) then return false end
        if S.reviewPrivacy or InCombatLockdown() then env.status("Try the on-screen preview outside combat."); return false end
        local v = env.view()
        if not v or place and not Editable(env) then return false end
        if active and moving == place then Stop(); return true end
        if not sample then Build() end
        Stop()
        active, moving, identity = true, place, Identity(env,owner)
        D.DrawSurface(sample, v, math.huge, math.huge, 1)
        sample:ClearAllPoints(); sample:SetPoint(v.place.point, UIParent, v.place.point, v.place.x, v.place.y)
        sample:EnableMouse(place == true)
        title:SetText(place and "Drag the reminder to its new position" or "On-screen sample · " .. v.name)
        cancel:SetLabel(place and "Cancel" or "Close preview")
        finish:SetShown(place == true)
        sample:Show(); toolbar:Show()
        return true
    end
    function api:Refresh()
        if active and not Current() then Stop() end
    end
    return api
end

A.ScreenPreview=ScreenPreview
-- skip: settings the canvas toolbar holds, so the column beside it shows only the rest
function A.Build(parent, width, height, env, skip)
    local ctx, fields, rows, y, painting = Context(parent), {}, {}, 0, false
    local focusedRow
    local wrapper = C.Frame(ctx,"Frame",parent)
    wrapper:SetSize(width,height)
    local scroll,frame = C.Scroll(ctx,wrapper)
    width=width-18
    U.Place(scroll,wrapper,0,0,width,height)
    frame:SetWidth(width)
    local controlW = math.max(120, math.floor(width*.53))
    local labelW = width-controlW-12
    local function Change(method, ...)
        if painting or not Editable(env) then return false end
        return env.change(method, ...)
    end
    local function Heading(label)
        U.Section(frame, label, 4, y, width-8)
        y = y+29
    end
    local function Row(key, label, getter, control, paint)
        if skip and skip[key] then control:Hide(); return { control = control } end
        local row = CreateFrame("Frame", nil, frame)
        U.Place(row,frame,0,y,width,32)
        row.label=U.Text(row,label,"body",8,0,labelW-12)
        row.label:SetHeight(32);row.label:SetJustifyV("MIDDLE")
        U.Place(control,row,width-controlW,0)
        local edge=C.Fill(ctx,row,"focus",1,"ARTWORK")
        edge:ClearAllPoints();edge:SetPoint("LEFT",1,0);edge:SetSize(2,18);edge:Hide()
        function row:SetFocused(on)
            edge:SetShown(on==true)
            row.label:SetTextColor(ctx:Color(on and "accentText" or "bodyText"))
        end
        fields[key] = row
        row.control = control
        row.update = function(v)
            local value = getter(v)
            if not row.initialized or row.value ~= value then
                row.initialized = true;row.value = value
                if paint then paint(control,value) else control:SetValue(value) end
            end
            if control.SetEnabled then control:SetEnabled(Editable(env) and true or false) end
        end
        rows[#rows+1] = row
        y = y+36
        return row
    end
    local function Display(key) return function(v) return v.display[key] end end
    local function Set(key) return function(value) return Change(RM.SetDisplay,key,value) end end
    local function Drop(key,label,list,getter,change)
        local control = C.Dropdown(ctx,frame,controlW,list,nil,change,{searchable=true})
        return Row(key,label,getter,control)
    end
    local function Check(key,label,getter,change)
        local control = U.RuleEditor.Switch(frame,ctx,change)
        local row = Row(key,label,getter,control)
        control:ClearAllPoints();control:SetPoint("RIGHT",row,"RIGHT",0,0)
        return row
    end
    local function Input(key,label,getter,change)
        local control = C.Input(ctx,frame,controlW,"")
        local function Commit(self)
            if not painting and self:GetText() ~= tostring(getter(env.view()) or "") then
                if not change(self:GetText()) then self:SetText(tostring(getter(env.view()) or ""));frame:Refresh() end
            end
        end
        control:SetScript("OnEditFocusLost",function(self) if self:IsVisible() and Editable(env) then Commit(self) end end)
        control:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        control:SetScript("OnEscapePressed",function(self)
            local v=env.view()
            if v then self:SetText(tostring(getter(v) or "")) end
            self:ClearFocus()
        end)
        if key=="text" then
            control:HookScript("OnTextChanged",function(self,user)
                if user and not painting and Editable(env) then change(self:GetText()) end
            end)
        end
        return Row(key,label,getter,control,function(c,v)
            local value=tostring(v or "")
            if c:GetText()~=value then c:SetText(value) end
        end)
    end
    local function Number(key,label)
        local lim=RM.LIMITS[key]
        local control=C.NumericSlider(ctx,frame,controlW,lim[1],lim[2],1,lim[1],Set(key))
        return Row(key,label,Display(key),control)
    end
    local function Color(key,label,getter,change)
        local control=C.ColorPicker(ctx,frame,controlW,{value={1,1,1,1},alpha=true,commit=function(r,g,b,a) change(Hex(r,g,b,a)) end})
        return Row(key,label,getter,control,function(c,v) c:SetValue(RGBA(v)) end)
    end
    local function ArtworkRef(v)
        local source=RM.Gallery.Source(v.display)
        return R.Artwork.Check({kind=source,id=source=="item" and v.display.item or source=="icon" and v.display.icon or v.display.art})
    end
    local function OpenArtwork(review,owner)
        owner=owner or frame
        local v=env.view()
        if not v or not Editable(env) and not review then return false end
        local id=Identity(env,frame)
        return R.SettingsArtworkPicker.Open(owner, {
            key=id, selection=ArtworkRef(v), subtitle="Choose the reminder artwork.",
            IsCurrent=function() local now=env.view(); return now and owner:IsVisible() and Identity(env,frame)==id and (review or Editable(env)) end,
            fallback={name="Default artwork",Draw=function(tex,size) R.Artwork.Draw(tex,{kind="art",id=RM.DISPLAY_DEFAULTS.art},size) end},
            OnApply=function(ref)
                local now=env.view()
                if not now or Identity(env,frame)~=id then return false end
                local mode=RM.Gallery.UIMode(now.display.mode)
                if mode=="text" then mode=now.display.text~="" and "imageText" or "image" end
                local values={}
                if ref.kind=="art" then values.art=ref.id;values.mode=mode=="imageText" and "artworkText" or "artwork"
                elseif ref.kind=="icon" then values.iconSource="bundled";values.icon=ref.id;values.mode=mode=="imageText" and "iconText" or "icon"
                elseif ref.kind=="item" then values.iconSource="item";values.item=ref.id;values.mode=mode=="imageText" and "iconText" or "icon"
                else return false end
                return Change(RM.SetDisplayMany,values)
            end,
        })
    end

    Heading("Display")
    local modes={}
    local cardW=(width-16)/3
    for i,mode in ipairs(RM.Gallery.UI_MODES) do
        local button=C.ChoiceTile(ctx,frame,cardW,70,{
            label=mode[2],icon=R.PATH..[[media\reminders\mode-]]..mode[1]..".tga",illustrated=true,aspect=2,
        },function()
            local v=env.view()
            if v then Change(RM.SetDisplay,"mode",RM.Gallery.StoredMode(v.display,mode[1])) end
        end)
        U.Place(button,frame,(i-1)*(cardW+8),y)
        C.Tooltip(ctx,button,{title=mode[2],text=mode[3]})
        modes[i]=button
    end
    fields.mode=modes[1]
    y=y+82

    Heading("Text & artwork")
    Input("text","Reminder text",Display("text"),Set("text")).control:SetMaxLetters(RM.TEXT_MAX)
    local artwork=C.Button(ctx,frame,"Choose artwork",controlW,"dropdown",function() OpenArtwork(false)end)
    artwork.text:SetJustifyH("LEFT");artwork.text:ClearAllPoints()
    artwork.text:SetPoint("LEFT",10,0);artwork.text:SetPoint("RIGHT",-28,0)
    local artworkChevron=C.Art(ctx,artwork,"Controls/dropdown_chevron","OVERLAY")
    artworkChevron:SetSize(16,12);artworkChevron:SetPoint("RIGHT",-8,0)
    local imageRow=Row("artwork","Artwork / icon",function(v) local _,_,name=RM.Gallery.Current(v.display);return name end,artwork,function(c,v)c:SetLabel(v)end)
    fields.visual=imageRow;fields.icon=imageRow;fields.art=imageRow
    local function Fonts()
        local entries={}
        local v=env.view()
        for _,choice in ipairs(R.MenuStyle.Fonts.Choices(v and v.display.font or "default",{{"default","Game font (default)"}})) do
            local path,status=R.MenuStyle.Fonts.Resolve(choice[1],STANDARD_TEXT_FONT or [[Fonts\FRIZQT__.TTF]])
            entries[#entries+1]={id=choice[1],name=choice[2],path=path,category="Available",missing=status=="missing"}
        end
        return entries
    end
    local font=C.MediaSelector(ctx,frame,controlW,"font","default",Set("font"),{onlyEntries=true,entries=Fonts,default="default"})
    Row("font","Font",Display("font"),font)
    Color("textColor","Text color",Display("textColor"),Set("textColor"))
    Number("textSize","Text size")
    Number("size","Artwork size")

    Heading("Feedback")
    local function Sounds()
        local v=env.view()
        local entries={{id="None",name="None",category="Silent"}}
        for _,choice in ipairs(R:SoundChoices(v and v.sound)) do
            local path=R:ResolveSound(choice[1])
            entries[#entries+1]={id=choice[1],name=choice[2],path=path,category="Available",missing=not path}
        end
        return entries
    end
    local playW=58
    local sound=C.MediaSelector(ctx,frame,controlW-playW-5,"sound","None",function(v)Change(RM.SetSound,v~="None" and v or nil)end,{onlyEntries=true,entries=Sounds,default="None"})
    local soundRow=Row("sound","Sound",function(v)return v.sound or "None" end,sound)
    local playSample=U.Button(soundRow,"Play",width-playW,0,playW,function()Sound(env)end)
    C.Tooltip(ctx,playSample,{title="Play reminder sound",text="Hear the selected sound independently of the reminder conditions."})
    y=y+5

    Heading("Display details")
    Check("keepAspect","Keep artwork proportions",Display("keepAspect"),Set("keepAspect"))
    Number("width","Artwork width"); Number("height","Artwork height")
    Drop("textPlace","Text position",Choices(RM.CHOICES.textPlace),Display("textPlace"),Set("textPlace"))
    Drop("outline","Text outline",Choices(RM.CHOICES.outline),Display("outline"),Set("outline"))
    Drop("panel","Display background",Choices(RM.CHOICES.panel),Display("panel"),Set("panel"))
    Number("opacity","Opacity")

    Heading("Motion & timing")
    Check("fade","Fade in and out",Display("fade"),Set("fade"))
    Check("pulse","Pulse on appearance",Display("pulse"),Set("pulse"))
    Number("delay","Delay before showing (s)")
    Number("minShow","Minimum visible time (s)")

    Heading("Action button glow")
    local function Glow(key) return function(v)return v.glow[key] end end
    local function SetGlow(key) return function(v)return Change(RM.SetGlow,key,v)end end
    Check("glowEnabled","Glow matching spell buttons",Glow("enabled"),SetGlow("enabled"))
    -- the shared item and spell selector; an item stands for the spell it casts, which is what a button glows for
    local function UseSpell(id)
        if not (C_Item and C_Item.GetItemSpell) then return nil end
        local _,spellID=C_Item.GetItemSpell(id)
        if issecretvalue and issecretvalue(spellID) then return nil end
        return spellID
    end
    do
        local row=CreateFrame("Frame",nil,frame)
        U.Place(row,frame,0,y,width,54)
        local selector=C.EntitySelector(row,{kinds={"spell","item"},width=width,prompt="Spell or item to glow",
            validate=function(entity)
                if entity.kind=="item" and not UseSpell(entity.id) then return false,"That item casts nothing, so no button would glow." end
                return true
            end,
            onSelect=function(entity)
                local id=entity.id
                if entity.kind=="item" then id=UseSpell(id) end
                if id and RM.ValidSpell(id) then Change(RM.SetGlow,"spell",id) end
            end,
            onClear=function() Change(RM.SetGlow,"spell",nil) end})
        U.Place(selector,row,0,0,width,54)
        row.control=selector
        row.update=function(v)
            local id=v.glow.spell
            if not row.initialized or row.value~=id then
                row.initialized,row.value=true,id
                selector:SetValue(id and {kind="spell",id=id} or nil)
            end
            selector:SetEnabled(Editable(env) and true or false)
        end
        rows[#rows+1]=row;fields.spell=row
        y=y+62
    end
    Drop("glowLook","Glow look",Choices(RM.GLOW_CHOICES.look),Glow("look"),SetGlow("look"))
    Drop("glowMotion","Glow motion",Choices(RM.GLOW_CHOICES.motion),Glow("motion"),SetGlow("motion"))
    Color("glowColor","Custom glow color",Glow("color"),SetGlow("color"))
    for _, field in ipairs({ {"opacity","Glow strength (%)"}, {"halo","Halo strength (%)"},
        {"speed","Animation speed (%)"}, {"trail","Trail intensity (%)"} }) do
        local key, label = field[1], field[2]
        local range = RM.GLOW_LIMITS[key]
        local control = C.NumericSlider(ctx,frame,controlW,range[1],range[2],1,RM.GLOW_DEFAULTS[key],SetGlow(key))
        Row("glow_"..key,label,Glow(key),control)
    end
    -- an action button of its own, in the shared brass socket, playing the chosen glow
    local glowSample=U.RuleStudio.FramedIcon(ctx,frame,48)
    U.Place(glowSample,frame,width-56,y+6,48,48)
    local glowNote=U.Text(frame,"Action button sample","muted",0,y+22,width-70)
    y=y+66
    local test
    if C.HighlightTestButton and R.ReminderGlow then
        test=C.HighlightTestButton(ctx,frame,154,function()
            local v=env.view()
            return v and R.ReminderGlow.Style(v.glow), {spell=v and v.glow.spell}
        end)
        U.Place(test,frame,0,y)
        y=y+40
    end
    local function ShowGlow()
        local v=env.view()
        if R.ReminderGlow then R.ReminderGlow.Sample(glowSample,v and glowSample:IsVisible() and v.glow or nil) end
    end
    glowSample:HookScript("OnShow",ShowGlow)
    frame:HookScript("OnHide",function()if R.ReminderGlow then R.ReminderGlow.Sample(glowSample,nil)end end)

    Heading("Placement")
    Drop("placement","Screen position",Choices(RM.PRESETS),function(v)return v.place.preset end,function(v)Change(RM.SetPreset,v)end)
    Drop("point","Anchor",Choices(RM.POINTS),function(v)return v.place.point end,function(value)local v=env.view();if v then Change(RM.SetPosition,value,v.place.x,v.place.y)end end)
    for _,axis in ipairs({"x","y"}) do
        Input(axis,axis:upper().." offset",function(v)return v.place[axis]end,function(text)
            local n=tonumber(text);local v=env.view()
            if not n or not v then env.status("Enter a numeric offset.");return false end
            return Change(RM.SetPosition,v.place.point,axis=="x" and n or v.place.x,axis=="y" and n or v.place.y)
        end)
    end
    Drop("strata","Frame layer",Choices(RM.CHOICES.strata),Display("strata"),Set("strata"))

    Heading("Character scope")
    U.Text(frame,"Choose which characters using this profile can see this reminder.","muted",8,y,width-16)
    y=y+26
    local who=Drop("scope","Show for",Choices({{"all","Every character"},{"characters","Chosen characters"}}),function(v)return v.scope.who end,function(value)
        return Change(function(handle)
            if value=="characters" and #env.view().scope.characters==0 then
                local me=RM.CharacterKey()
                if not me then return false,"Current character is unavailable." end
                local ok,why=RM.AddCharacter(handle,me)
                if not ok then return false,why end
            end
            return RM.SetScope(handle,"who",value)
        end)
    end)
    local classes={{"","Any class"}}
    for _,class in ipairs(RM.CLASSES) do classes[#classes+1]={class,RM.ClassName(class)} end
    Drop("class","Only for class",Choices(classes),function(v)return v.scope.class or "" end,function(v)Change(RM.SetScope,"class",v~="" and v or nil)end)
    local add=U.Button(frame,"Add this character",0,y,width,function()local me=RM.CharacterKey();if me then Change(RM.AddCharacter,me)end end)
    y=y+40
    local characters={}
    for i=1,RM.MAX_CHARACTERS do
        local row=CreateFrame("Frame",nil,frame);row:SetSize(width,34)
        row.label=U.Text(row,"","body",0,7,width-96)
        row.remove=U.Button(row,"Remove",width-84,0,84,function()if row.character then Change(RM.RemoveCharacter,row.character)end end)
        characters[i]=row
    end
    local endY=y

    function frame:Refresh()
        local v=env.view()
        if not v then return end
        painting=true
        for _,row in ipairs(rows) do row.update(v) end
        local ui=RM.Gallery.UIMode(v.display.mode)
        for i,b in ipairs(modes) do b:SetSelected(ui==RM.Gallery.UI_MODES[i][1]);b:SetEnabled(Editable(env) and true or false)end
        local pos=endY
        playSample:SetEnabled(v.sound~=nil and not S.reviewPrivacy)
        add:SetEnabled(Editable(env) and RM.CharacterKey()~=nil and v.scope.who=="characters")
        for i,row in ipairs(characters) do
            local name=v.scope.who=="characters" and v.scope.characters[i]
            row.character=name
            row:SetShown(name~=nil and v.scope.who=="characters")
            if name then
                local displayName=R.Profiles and R.Profiles.CharacterDisplayName
                row.label:SetText(S.reviewPrivacy and "Character "..i or displayName and displayName(name) or name)
                U.Place(row,self,0,pos,width,34);pos=pos+36
                row.remove:SetEnabled(Editable(env) and true or false)
            end
        end
        local icon=v.glow.spell and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(v.glow.spell)
        if issecretvalue and issecretvalue(icon) then icon=nil end
        if not (icon and glowSample:Game(icon)) then
            glowSample:Paint(function(texture,size) R.Icons.Apply(texture,"reminders",size);texture:SetSize(size,size) end)
        end
        glowNote:SetText(v.glow.enabled and "Action button sample" or "Action button sample (glow is off)")
        if test then test:SetEnabled(v.glow.spell~=nil and not S.reviewPrivacy and not InCombatLockdown()) end
        ShowGlow()
        self:SetHeight(pos+20)
        scroll:RefreshLayout()
        painting=false
    end
    function frame:Focus(key)
        local row=fields[key] or fields[({display="mode",scale="size",position="placement",color="textColor",glow="glowEnabled"})[key]]
        if row then
            scroll:RefreshLayout()
            local top,target=frame:GetTop(),row:GetTop()
            if top and target then
                local offset=top-target
                local current=scroll:GetVerticalScroll()
                if offset<current or offset+row:GetHeight()>current+height then
                    scroll:SetVerticalScroll(math.max(0,math.min(offset-12,frame:GetHeight()-height)))
                end
            end
            if focusedRow and focusedRow.SetFocused then focusedRow:SetFocused(false) end
            focusedRow=row
            if row.SetFocused then row:SetFocused(true) end
            if env.setPreviewFocus then env.setPreviewFocus(key) end
            return row
        end
    end
    function frame:Review(state,arg)
        if state=="artwork" then self:Focus("artwork");return OpenArtwork(true)
        elseif state=="place" then return env.openScreenPreview(true)
        elseif state=="onscreen" then return env.openScreenPreview(false)
        end
        local row=fields[({color="textColor"})[state] or state]
        local control=row and row.control
        if control then
            self:Focus(({color="textColor"})[state] or state)
            if S.reviewPrivacy and control.SetEnabled then control:SetEnabled(true) end
            if control.OpenMenu then control:OpenMenu();return true
            elseif control.Open then control:Open();return true end
        end
    end
    wrapper:HookScript("OnHide",function()
        if focusedRow and focusedRow.SetFocused then focusedRow:SetFocused(false) end
        focusedRow=nil
        if env.setPreviewFocus then env.setPreviewFocus(nil) end
    end)
    wrapper.fields=fields
    wrapper.content=frame
    function wrapper:Refresh() frame:Refresh() end
    function wrapper:CommitFocused()
        for _,row in ipairs(rows) do
            local control=row.control
            if control.HasFocus and control:HasFocus() then control:ClearFocus() end
        end
    end
    -- From the rule header, whichever tab is open.
    function wrapper:OpenArtwork(owner) return OpenArtwork(false,owner) end
    function wrapper:Focus(key) return frame:Focus(key) end
    function wrapper:Review(state,arg) return frame:Review(state,arg) end
    return wrapper
end

-- What the canvas toolbar changes: the tools every TwichUI canvas has. The rest belongs to Foresight.
A.TOOLBAR = { font = true, textColor = true, textSize = true, textPlace = true, outline = true, size = true }

-- The reminder on the shared Canvas: the game's own renderer on the stage, the common tools above it.
-- picked(key) says which part was clicked ("text" or "artwork"), so the settings column can show it.
function A.Canvas(parent, width, height, env, picked)
    local V = S.Canvas
    local ctx = Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    f:SetSize(width, height)
    local screen = ScreenPreview(f, env)
    local stage, surface, selected, bar
    local function CanEdit() return Editable(env) and true or false end
    local function Change(method, ...)
        if not CanEdit() then return false end
        local ok = env.change(method, ...)
        f:Refresh()
        return ok
    end
    local function Set(key) return function(value) return Change(RM.SetDisplay, key, value) end end
    local function Select(node)
        selected = node and node.key
        stage:Select(selected); stage:Refresh()
        if selected and picked then picked(selected == "artwork" and "artwork" or "text") end
    end
    local function Part(key, title, part, sx, sy, level)
        if not (part and part:IsShown()) then return end
        local l, t, pl, pt = surface:GetLeft(), surface:GetTop(), part:GetLeft(), part:GetTop()
        if not (l and t and pl and pt) then return end
        -- the surface is centred in the stage's box, which is exactly its size
        return { key = key, title = title, object = key, x = pl - l, y = t - pt, w = part:GetWidth(), h = part:GetHeight(), level = level }
    end
    stage = V.Stage({ ctx = ctx, width = width }, f, 0, 0, width, height, {
        measure = function()
            local v = env.view()
            local actual = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
            if not v then surface:Hide(); return 200, 60, actual end
            local w, h = D.Layout(surface, v)
            surface:SetScale(1); surface:SetAlpha(v.display.opacity / 100); surface:Show()
            return w, h, actual
        end,
        nodes = function()
            local out = {}
            if not env.view() then return out end
            out[#out + 1] = Part("artwork", "Artwork", surface.art, nil, nil, 6)
            out[#out + 1] = Part("text", "Text", surface.text, nil, nil, 7)
            return out
        end,
        select = Select,
        menu = function(node)
            if not node or not CanEdit() then return {} end
            if node.key == "artwork" then
                return { { label = "Choose artwork", value = 1, action = function() if env.openArtwork then env.openArtwork() end end } }
            end
            return { { label = "Edit the text", value = 1, action = function() if picked then picked("text") end end } }
        end,
        margins = { 80, 90 },
        idle = function() return "This is the reminder as the game draws it. Click its artwork or text to edit it." end,
    })
    surface = D.NewSurface(stage.box); surface:SetPoint("CENTER", stage.box, "CENTER")

    local cx, cy, cw = stage:Chrome(1)
    local preview = U.Button(f, "Preview on screen", cx, cy, 150, function() screen:Open(false) end, "secondary", 32)
    local place = U.Button(f, "Place on screen", cx + 156, cy, 130, function() screen:Open(true) end, "secondary", 32)
    C.Tooltip(ctx, place, { title = "Place reminder", text = "Drag the sample on the game screen and apply the position." })
    local fit, actual
    local function Zoomed(isFit)
        fit:SetSelected(isFit); actual:SetSelected(not isFit)
        if isFit then stage:Fit() else stage:SetZoom(1) end
    end
    actual = V.ToolButton(ctx, f, "actual", function() Zoomed(false) end, { text = "Actual size", label = "Actual size" })
    fit = V.ToolButton(ctx, f, "fit", function() Zoomed(true) end, { text = "Fit", label = "Fit to the canvas" })
    U.Place(actual, f, cx + cw - actual:GetWidth(), cy, actual:GetWidth(), 32)
    U.Place(fit, f, cx + cw - actual:GetWidth() - fit:GetWidth() - 6, cy, fit:GetWidth(), 32)
    fit:SetSelected(true)
    for _, control in ipairs({ preview, place, fit, actual }) do control:SetFrameLevel(f:GetFrameLevel() + 90) end

    cx, cy, cw = stage:Chrome(2)
    bar = V.ContextBar({ ctx = ctx, width = width }, f, cx, cy, cw, 0)
    local function Add(control, group, wide, paint)
        bar:Add(control, { group = group, width = wide, enabled = CanEdit, paint = paint })
    end
    local function Fonts()
        local entries, v = {}, env.view()
        for _, choice in ipairs(R.MenuStyle.Fonts.Choices(v and v.display.font or "default", { { "default", "Game font (default)" } })) do
            local path, status = R.MenuStyle.Fonts.Resolve(choice[1], STANDARD_TEXT_FONT or [[Fonts\FRIZQT__.TTF]])
            entries[#entries + 1] = { id = choice[1], name = choice[2], path = path, category = "Available", missing = status == "missing" }
        end
        return entries
    end
    -- Everything about the text behind one button: the canvas editors' text art and their popup.
    local host = { ctx = ctx, refreshers = {}, focus = {} }
    local popover
    local PaintText
    local textTool = V.ToolButton(ctx, f, "text", function() popover:Toggle(); if popover:IsShown() then PaintText() end end, { art = "text", chevron = true, label = "Text" })
    popover = V.Popover(host, textTool, 284, 338)
    local panel = V.Stack(host, popover, 16, 14, 250, 310)
    local paints = {}
    local function Field(caption, key, build)
        local control
        panel:Field(caption, nil, function(holder) control = build(holder); return control end)
        paints[#paints + 1] = function(d)
            if key == "textColor" then control:SetValue(RGBA(d[key])) else control:SetValue(d[key]) end
        end
    end
    local function Drop(key)
        return function(holder) return C.Dropdown(ctx, holder, 250, Choices(RM.CHOICES[key]), nil, Set(key), {}) end
    end
    Field("Font", "font", function(holder)
        return C.MediaSelector(ctx, holder, 250, "font", "default", Set("font"), { onlyEntries = true, entries = Fonts, default = "default" })
    end)
    Field("Size", "textSize", function(holder)
        local lim = RM.LIMITS.textSize
        local box = CreateFrame("Frame", nil, holder); box:SetHeight(32)
        local step = C.Stepper(ctx, box, 120, lim[1], lim[2], 1, lim[1], Set("textSize")); step:SetPoint("LEFT")
        function box:SetValue(v) step:SetValue(v) end
        return box
    end)
    Field("Color", "textColor", function(holder)
        return C.ColorPicker(ctx, holder, 250, { value = { 1, 1, 1, 1 }, alpha = true,
            commit = function(r, g, b, a) Change(RM.SetDisplay, "textColor", Hex(r, g, b, a)) end })
    end)
    Field("Outline or shadow", "outline", Drop("outline"))
    Field("Position", "textPlace", Drop("textPlace"))
    panel:Layout()
    function PaintText()
        local v = env.view()
        if not v then popover:Hide(); return end
        for _, paint in ipairs(paints) do paint(v.display) end
    end
    Add(textTool, "font", textTool:GetWidth())
    do
        local lim = RM.LIMITS.size
        local holder = CreateFrame("Frame", nil, f); holder:SetSize(142, 30)
        local caption = C.Text(ctx, holder, "supporting", "Art size", "supportText"); caption:SetPoint("LEFT")
        local step = C.Stepper(ctx, holder, 90, lim[1], lim[2], 1, lim[1], Set("size"))
        step:SetPoint("RIGHT")
        Add(holder, "art", 142, function() step:SetValue(env.view().display.size) end)
    end

    function f:Refresh()
        local v = env.view()
        screen:Refresh()
        stage:Select(selected)
        stage:Refresh()
        if v then bar:Paint() end
        if popover:IsShown() then PaintText() end
        preview:SetEnabled(v ~= nil and not S.reviewPrivacy)
        place:SetEnabled(v ~= nil and CanEdit())
    end
    function f:Screen(place_) return screen:Open(place_) end
    function f:OpenText() popover:Open(); PaintText() end
    return f
end

local BACKGROUNDS={{"landscape","Scene"},{"dark","Dark"},{"transparent","Transparent"},{"parchment","Parchment"}}
local RESULT={match="Met",nomatch="Not met",unknown="Unknown",invalid="Invalid"}
local VERDICT={match="success",nomatch="failure",unknown="unknown"}
local RESULT_ICON={match="success",nomatch="failure",unknown="unknown",invalid="warning"}
local STATUS_ICON={showing="success",holding="success",hidden="failure",waiting="unknown",
    invalid="warning",pending="pending",world="unknown",disabled="unknown",off="unknown",notApplicable="unknown"}

function A.Inspector(parent,width,height,env)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(width,height)
    local ctx=Context(parent)
    local screen=ScreenPreview(f,env)
    env.openScreenPreview=function(place) return screen:Open(place) end
    local fit,background="fit","landscape"
    local y=0
    U.Section(f,"Appearance sample",0,y,width-76)
    local replay=U.Button(f,"Replay",width-70,y,70,function()f:Replay()end,"secondary",26)
    C.Tooltip(ctx,replay,{title="Replay animation",text="Preview the reminder’s fade or pulse independently of its conditions."})
    y=y+34
    local well=CreateFrame("Frame",nil,f)
    U.Place(well,f,0,y,width,math.min(158,math.floor(height*.27)))
    well:SetClipsChildren(true)
    local face=well:CreateTexture(nil,"BACKGROUND")
    face:SetAllPoints();face:SetColorTexture(.055,.06,.065,1)
    local scene=well:CreateTexture(nil,"BACKGROUND",nil,1)
    scene:SetAllPoints();scene:SetAlpha(.56)
    local surface=D.NewSurface(well);surface:SetPoint("CENTER")
    f.surface=surface
    local cue=U.Text(f,"Click image or text to edit","bodySmall",4,y+well:GetHeight()+4,width-8)
    cue:SetJustifyH("CENTER")
    local selectedPart
    local function CanEditPreview() return not TemplatePreview(env) and Editable(env) end
    local function UpdateFocus()
        for _,key in ipairs({"artwork","text"}) do
            local hit=f[key.."Hit"]
            if hit then hit.paintFocus(CanEditPreview() and hit:IsShown() and (selectedPart==key or hit:IsMouseOver())) end
        end
        cue:SetText(TemplatePreview(env) and "Choose the template to customize" or
            not CanEditPreview() and "Illustrative display" or selectedPart=="artwork" and "Editing artwork" or
            selectedPart=="text" and "Editing reminder text" or "Click image or text to edit")
    end
    function f:SetAppearanceFocus(key)
        selectedPart=key=="text" and "text" or (key=="artwork" or key=="icon" or key=="art" or key=="visual") and "artwork" or nil
        UpdateFocus()
    end
    env.setPreviewFocus=function(key) f:SetAppearanceFocus(key) end
    for _,key in ipairs({"artwork","text"}) do
        local hit=CreateFrame("Button",nil,surface)
        hit:SetAllPoints(key=="artwork" and surface.art or surface.text)
        hit.paintFocus=C.FocusOutline(ctx,hit,"Controls/button_neutral")
        hit:SetScript("OnEnter",UpdateFocus)
        hit:SetScript("OnLeave",UpdateFocus)
        hit:SetScript("OnClick",function()
            if CanEditPreview() then env.showAppearance(key);f:SetAppearanceFocus(key) end
        end)
        f[key.."Hit"]=hit
    end
    local fade=surface.body:CreateAnimationGroup()
    local a=fade:CreateAnimation("Alpha");a:SetFromAlpha(0);a:SetToAlpha(1);a:SetDuration(.25)
    fade:SetToFinalAlpha(true)
    local pulse=surface.body:CreateAnimationGroup()
    a=pulse:CreateAnimation("Alpha");a:SetFromAlpha(1);a:SetToAlpha(.6);a:SetDuration(.7)
    pulse:SetLooping("BOUNCE")
    pulse:SetScript("OnLoop",function(self)self.breaths=(self.breaths or 0)+1;if self.breaths>=6 then self:Stop();surface.body:SetAlpha(1)end end)
    local function StartPulse()
        local v=PreviewView(env)
        if v and v.display.pulse then pulse.breaths=0;pulse:Play()end
    end
    fade:SetScript("OnFinished",StartPulse)
    function f:Replay()
        fade:Stop();pulse:Stop();surface.body:SetAlpha(1)
        local v=PreviewView(env)
        if v and not R:Enabled("arrivalReducedMotion") then
            if v.display.fade then fade:Play() else StartPulse()end
        end
    end
    f:HookScript("OnHide",function()fade:Stop();pulse:Stop();surface.body:SetAlpha(1)end)
    y=y+well:GetHeight()+27
    local fitControl=C.Segmented(ctx,f,width,Choices({{"fit","Fit"},{"actual","Actual size"}}),fit,
        function(value) fit=value;f:Refresh() end)
    U.Place(fitControl,f,0,y)
    y=y+fitControl:GetHeight()+7
    U.Text(f,"Background","body",0,y+7,width*.43)
    local backgroundPick=C.Dropdown(ctx,f,width*.56,Choices(BACKGROUNDS),background,function(value)background=value;f:Refresh()end)
    U.Place(backgroundPick,f,width*.44,y)
    y=y+43
    U.Place(C.Divider(ctx,f),f,0,y-7,width,1)
    local evaluationTitle=U.Section(f,"Scenario evaluation",0,y,width)
    local templateTop=y
    y=y+28
    local simMode=C.Dropdown(ctx,f,width,Choices({{"sample","Sample situations (draft)"},{"live","Current player (saved rule)"}}),"sample",function(value)f.testMode=value;f:Refresh()end)
    U.Place(simMode,f,0,y)
    C.Tooltip(ctx,simMode,{title="Evaluation source",text="Sample situations evaluate the draft without character scope or master switches. Current player uses the saved reminder and its actual settings."})
    y=y+40
    local resultTitle=U.Section(f,"",26,y,width-26)
    resultTitle:SetHeight(25);resultTitle:SetJustifyV("MIDDLE")
    local resultIcon=C.StatusIcon(ctx,f,"unknown",20)
    resultIcon:SetPoint("RIGHT",resultTitle,"LEFT",-6,0)
    local evaluationScope=U.Text(f,"","note",0,y+25,width)
    y=y+47
    local bottom=height-42
    local scroll,content=C.Scroll(ctx,f)
    U.Place(scroll,f,0,y,width-18,math.max(64,bottom-y))
    local body=width-18
    content:SetWidth(body)
    local picks, inputs, identity={}, {}, nil
    f.testMode="sample"
    local controls={}
    local function ScenarioLabel(input,scenario)
        if input.entry.cond.type=="weaponEnchant" then
            if scenario.key=="bare" then return "No temporary enchant" end
            if scenario.key=="enchanted" then return "Has a temporary enchant" end
        end
        return scenario.label
    end
    local function ChoiceFor(index)
        local result={}
        for _,scenario in ipairs(inputs[index] and inputs[index].scenarios or {}) do
            result[#result+1]={value=scenario.key,label=ScenarioLabel(inputs[index],scenario)}
        end
        return result
    end
    for i=1,RM.MAX_CONDITIONS do
        local row=CreateFrame("Frame",nil,content)
        row:SetSize(body,50)
        row.name=U.Text(row,"","note",0,0,body)
        row.name:SetMaxLines(1)
        row.pick=C.Dropdown(ctx,row,body,function() return ChoiceFor(i)end,nil,function(value)
            picks[i]=value;f:Refresh()
        end,{searchable=true,current=function()return picks[i] end})
        U.Place(row.pick,row,0,20)
        controls[i]=row
    end
    local results=U.Panel(content,0,0,body,100)
    local explanation=U.Text(results,"","note",8,8,body-16)
    local resultRows={}
    for i=1,RM.MAX_CONDITIONS+RM.MAX_GROUPS do
        local row=CreateFrame("Frame",nil,results)
        row.icon=C.StatusIcon(ctx,row,"unknown",15)
        row.icon:SetPoint("LEFT",0,0)
        row.summary=U.Text(row,"","body",21,0,body-37)
        row.summary:SetJustifyV("MIDDLE")
        row:EnableMouse(true)
        row:SetScript("OnEnter",function(self)
            if self.designTooltip then return end
            local tip=C.Tooltip(ctx,self,{title=function() return self.summary:GetText() end,
                text=function() return self.resultDetail end})
            tip:Open()
        end)
        row.guide=C.Fill(ctx,row,"separator",.65,"BACKGROUND")
        row.guide:ClearAllPoints();row.guide:SetPoint("TOPLEFT",-7,3);row.guide:SetPoint("BOTTOMLEFT",-7,-3);row.guide:SetWidth(1)
        resultRows[i]=row
    end
    local worldW=math.floor((width-5)*.57)
    local onScreen=U.Button(f,"Preview on screen",0,height-34,worldW,function()screen:Open(false)end,"secondary",29)
    local place=U.Button(f,"Place",worldW+5,height-34,width-worldW-5,function()screen:Open(true)end,"secondary",29)
    C.Tooltip(ctx,onScreen,{title="Preview on screen",text="Display the sample at its configured gameplay position and scale."})
    C.Tooltip(ctx,place,{title="Place reminder",text="Drag the sample on the game screen and apply the position to the draft."})
    local function ClipHit(hit,shown)
        hit:SetShown(shown)
        if not shown then return end
        local l,r,t,b=hit:GetLeft(),hit:GetRight(),hit:GetTop(),hit:GetBottom()
        local wl,wr,wt,wb=well:GetLeft(),well:GetRight(),well:GetTop(),well:GetBottom()
        if not(l and r and t and b and wl and wr and wt and wb)then return end
        local ratio=well:GetEffectiveScale()/hit:GetEffectiveScale()
        local x1,x2,y1,y2=math.max(l,wl*ratio),math.min(r,wr*ratio),math.max(b,wb*ratio),math.min(t,wt*ratio)
        if x1>=x2 or y1>=y2 then hit:Hide();return end
        hit:SetHitRectInsets(x1-l,r-x2,t-y2,y1-b)
    end
    -- Choosing a template needs what it is, not a test bench.
    local about=U.Text(f,"","body",0,templateTop,width)
    function f:Refresh()
        local v=PreviewView(env)
        if not v then surface:Hide();screen:Refresh();return end
        local template=TemplatePreview(env)
        local current=template and ("template:"..v.name) or Identity(env,self)
        if identity~=current then
            identity=current;picks={};inputs={};selectedPart=nil;scroll:SetVerticalScroll(0)
        end
        if template then self.testMode="sample" end
        evaluationTitle:SetShown(not template);simMode:SetShown(not template);resultTitle:SetShown(not template)
        resultIcon:SetShown(not template);evaluationScope:SetShown(not template);scroll:SetShown(not template)
        onScreen:SetShown(not template);place:SetShown(not template)
        about:SetShown(template~=nil and template~=false)
        if template then about:SetText(R.RemindersPlain.RuleSummary(v) or "") end
        simMode:SetEnabled(not template)
        if self.modeValue~=self.testMode then self.modeValue=self.testMode;simMode:SetValue(self.testMode) end
        local worldScale=UIParent:GetEffectiveScale()/well:GetEffectiveScale()
        local maxW,maxH=width-22,well:GetHeight()-16
        if fit=="actual" then maxW,maxH=math.huge,math.huge end
        D.DrawSurface(surface,v,maxW,maxH,worldScale)
        surface:Show()
        ClipHit(self.artworkHit,surface.art:IsShown());ClipHit(self.textHit,surface.text:IsShown())
        self.artworkHit:EnableMouse(CanEditPreview());self.textHit:EnableMouse(CanEditPreview())
        UpdateFocus()
        face:SetShown(background~="transparent")
        scene:SetShown(background=="landscape" or background=="parchment")
        if scene:IsShown()then scene:SetTexture(R.PATH..[[media\reminders\preview-]]..background)end
        fitControl:SetValue(fit)
        if self.backgroundValue~=background then self.backgroundValue=background;backgroundPick:SetValue(background)end
        local live=self.testMode=="live"
        local nextInputs=E.SimInputs(v)
        local previousInputs=inputs
        inputs=nextInputs
        local pos=0
        for i,row in ipairs(controls) do
            local input=not live and nextInputs[i]
            row:SetShown(input~=nil and input~=false)
            if input then
                local prev=previousInputs[i]
                local key=input.subject or E.Summary(input.entry)
                local prevKey=prev and (prev.subject or E.Summary(prev.entry))
                if key~=prevKey then picks[i]=nil end
                local chosen=input.scenarios[1]
                for _,scenario in ipairs(input.scenarios)do if scenario.key==picks[i]then chosen=scenario;break end end
                local label=input.label or E.Summary(input.entry)
                if input.entry.cond.type=="weaponEnchant" then
                    label=(input.entry.cond.hand=="offHand" and "Off hand" or "Main hand").." enchant"
                end
                row.name:SetText(label)
                if chosen then
                    picks[i]=chosen.key
                    local words=ScenarioLabel(input,chosen)
                    if row.last~=chosen.key or key~=prevKey or row.lastLabel~=words then
                        row.last=chosen.key;row.lastLabel=words
                        row.pick:SetValue(chosen.key)
                        row.pick:Refresh()
                    end
                end
                row.pick:SetShown(chosen~=nil)
                U.Place(row,content,0,pos,body,47)
                pos=pos+49
            end
        end
        local out,status
        if live and v.id then out,status=R.ReminderController.Inspect(v.id)
        elseif live then out,status=nil,nil
        else out=E.Simulate(v,picks);status=out.status end
        self.reviewStatus=status
        -- The condition rows show the same example results. Saved-rule observations and templates have none.
        local marks
        if out and out.nodes and not live and not template then
            marks={}
            for _,node in ipairs(out.nodes) do
                local state=VERDICT[node.result]
                if state and node.entry and node.entry.path then
                    marks[table.concat(node.entry.path,".")]={state=state,words=node.observed~="" and node.observed or node.reason}
                end
            end
        end
        env.verdicts=marks
        if env.paintVerdicts then env.paintVerdicts() end
        local words=E.STATUS_WORDS[status] or "Unavailable"
        if not live then
            words=status=="invalid" and "Invalid configuration" or
                ({match="Conditions match",nomatch="Conditions do not match",unknown="Evaluation unavailable"})[out and out.result] or "Evaluation unavailable"
        end
        local neutral=template and status=="invalid"
        resultTitle:SetText(neutral and "Ready to configure" or words)
        evaluationScope:SetText(live and "Saved rule · current character" or "Simulation · ignores scope and switches")
        resultIcon:SetStatus(neutral and "pending" or STATUS_ICON[status] or "unknown")
        resultTitle:SetTextColor(ctx:Color((status=="showing" or status=="holding") and "success" or
            not neutral and status=="invalid" and "warning" or "bodyText"))
        local evaluated=live and v.id and RM.Get(v.id) or v
        local logic=out and (evaluated.match=="any" and "Any condition can match" or "All conditions must match")
        explanation:SetText(neutral and "Choose this template to configure its conditions." or
            logic and (logic .. (out.reason and " · "..out.reason or "")) or "No saved reminder observation.")
        local h=17+math.max(14,explanation:GetStringHeight())
        for i,line in ipairs(resultRows)do
            local node=not neutral and out and out.nodes and out.nodes[i]
            line:SetShown(node~=nil)
            if node then
                local depth=math.min(node.depth or 0,3)
                local indent=depth*11
                local rowW=body-16-indent
                line.summary:SetWidth(rowW-21)
                line.guide:SetShown(depth>0)
                local summary=node.group and U.ForesightConditions.GroupTitle(node.entry,node.match) or node.summary or "Condition"
                local cond=node.entry and node.entry.cond
                if cond and cond.type=="weaponEnchant" then
                    local hand=cond.hand=="offHand" and "Off hand" or "Main hand"
                    if cond.what=="missing" then summary=hand.." enchant missing"
                    elseif cond.what=="applied" then summary=hand.." enchant applied" end
                end
                line.icon:SetStatus(RESULT_ICON[node.result] or "unknown")
                line.summary:SetText(summary)
                line.summary:SetTextColor(ctx:Color(node.group and "accentText" or "bodyText"))
                local detail=RESULT[node.result] or "Unknown"
                if node.observed and node.observed~="" then detail=detail..". "..node.observed end
                if node.reason and node.reason~="" then detail=detail..". "..node.reason end
                line.resultDetail=detail
                line.summary:SetHeight(0)
                local lineH=math.max(19,line.summary:GetStringHeight()+4)
                U.Place(line,results,8+indent,h,rowW,lineH)
                line.summary:SetHeight(lineH)
                h=h+lineH+(node.group and 4 or 2)
            end
        end
        U.Place(results,content,0,pos,body,h+8)
        content:SetHeight(pos+h+14)
        place:SetEnabled(Editable(env) and true or false)
        onScreen:SetEnabled(not S.reviewPrivacy and not template)
        scroll:RefreshLayout()
        screen:Refresh()
    end
    function f:Review(state,arg)
        if state=="scenario" then
            if type(arg)=="table" then picks[arg.index or 1]=arg.key;self.testMode="sample";self:Refresh();return true end
        elseif state=="sample" then
            if type(arg)=="table" then for i,v in pairs(arg)do picks[i]=v end end
            self.testMode="sample";self:Refresh();return true
        elseif state=="live" then self.testMode="live";self:Refresh();return true
        elseif state=="background" then
            if arg=="landscape"or arg=="dark"or arg=="transparent"or arg=="parchment"then background=arg;self:Refresh();return true end
        elseif state=="fit" then fit=arg=="actual"and"actual"or"fit";self:Refresh();return true
        elseif state=="replay" then self:Replay();return true
        elseif state=="place" then return screen:Open(true)
        elseif state=="onscreen"then return screen:Open(false)
        end
        return false
    end
    return f
end
