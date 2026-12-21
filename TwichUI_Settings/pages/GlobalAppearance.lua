-- The shared Quiet Forged theme, with a real preview and profile-scoped edits.
local R = TwichUI
local K, A = R.SettingsKit, R.DesignAppearance
local C, Q = R.DesignComponents, R.QuietForged
local host

local function Preview()
    if host then return host end
    host = CreateFrame("Frame", nil, UIParent)
    if not (C and Q) then return host end
    local ctx = Q.Context(host)
    host.previewContext=ctx
    host:HookScript("OnHide",function() ctx:Reset() end)
    R.Profiles.OnChange(function() ctx:Reset() end)
    local bg = host:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.09,.10,.11,1)
    local shell = C.Panel(ctx, host, true)
    shell:SetPoint("TOPLEFT", 22, -14); shell:SetPoint("BOTTOMRIGHT", -22, 48)
    local title = C.Text(ctx,shell,"windowTitle","Interface preview")
    title:SetPoint("TOPLEFT",16,-12)
    local body = C.Text(ctx,shell,"body","A sample of the shared theme")
    body:SetPoint("TOPLEFT", title,"BOTTOMLEFT",0,-6)
    local palette = {"selectionBackground","accentText","success","warning","bodyText"}
    for i,role in ipairs(palette) do
        local chip = C.Frame(ctx,"Frame",shell);chip:SetSize(42,28)
        chip:SetPoint("TOPLEFT",16+(i-1)*50,-83)
        C.Fill(ctx,chip,role,1)
    end
    local action = C.Button(ctx,shell,"Sample action",140,"primary",function() body:SetText("Sample action selected") end)
    action:SetPoint("TOPLEFT",16,-124)
    local input = C.Input(ctx,shell,180,"",function() end)
    input:SetPoint("LEFT",action,"RIGHT",12,0)
    local label = C.Text(ctx,host,"supporting","Preview background")
    label:SetPoint("BOTTOMLEFT",14,16);label:SetWidth(136)
    local strip = C.Segmented(ctx,host,330,{{value="dark",label="Dark"},{value="bright",label="Bright"},{value="game",label="Landscape"}},"dark",function(value)
        if value=="game" then bg:SetTexture(R.PATH..[[media\reminders\preview-landscape.tga]])
        elseif value=="bright" then bg:SetColorTexture(.80,.79,.75,1)
        else bg:SetColorTexture(.09,.10,.11,1) end
    end)
    strip:SetPoint("LEFT",label,"RIGHT",12,0)
    host.previewShell, host.backgroundChoice = shell, strip
    return host
end

local function MaterialChoices()
    local out={}
    for name in pairs(R.DesignTheme.Materials) do
        out[#out+1]={"Materials/"..name, name:gsub("_"," "):gsub("^%l",string.upper)}
    end
    table.sort(out,function(a,b) return a[2]<b[2] end)
    return out
end
local function Color(path)
    return "FF" .. A.Get(path):sub(2)
end
local function SetColor(path,value)
    if type(value)=="string" and value:match("^%x%x%x%x%x%x%x%x$") then A.Set(path,"#"..value:sub(3):upper()) end
end
local function PreviewColor(path,r,g,b)
    local ctx=host and host.previewContext
    if not ctx or not host:IsVisible() then return end
    local hex=("#%02X%02X%02X"):format(math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5))
    local candidate=hex~=A.Get(path) and hex or nil
    if ctx.scratch[path]~=candidate then ctx:Set(path,candidate) end
end
local function State(row,path)
    row:AddModifyPredicate(A.CanEdit)
    row.why="Shared appearance is available when the profile is ready and combat has ended."
    K.Note(row,function()
        if A.Override(path) then return "Custom · this profile" end
        if A.Stored(path) ~= nil then return "Unavailable · Quiet Forged fallback", "warn" end
        return "Inherited · Quiet Forged"
    end)
    if C and C.EditorGlyph and Q then
        row.extra=function(parent,control)
            local glyph,setGlyph=C.EditorGlyph(Q.Context(parent),parent,"inherited",12,"supportText")
            glyph:SetPoint("RIGHT",control,"LEFT",-3,0)
            return {glyph=glyph,setGlyph=setGlyph}
        end
        row.refreshExtra=function(extra)
            local custom=A.Override(path)~=nil
            extra.setGlyph(custom and "override" or "inherited",custom and "accentText" or "supportText")
        end
    end
end

K.Page({key="globalAppearance",name="Global appearance",nav="Global appearance",icon="appearance",group="appearance",order=89,
    description="Make the shared theme your own. Individual feature appearance choices remain in their own editors.",
    keywords="global theme palette typography media inherited overrides color font texture material",designReference=false, hidePageReset=true,
    when=function() return A~=nil end, host=Preview, hostHeight=230,
    build=function()
        local entries={}
        K.Header("Palette","The canonical Quiet Forged colors are inherited until you customize them for this profile.")
        for _, field in ipairs(A.Fields) do
            if field.kind=="color" then
                local path=field.path
                local setting=K.Proxy(field.id,K.STRING,field.label,"FF"..field.default:sub(2),function() return Color(path) end,function(value) SetColor(path,value) end)
                local row=K.Swatch(setting,"Choose a shared theme color. The preview and themed components follow the saved value.")
                row.previewColor=function(r,g,b) PreviewColor(path,r,g,b) end
                State(row,path);entries[#entries+1]={setting=setting,default=setting.default}
            end
        end
        K.Header("Typography","The original Quiet Forged fonts remain the default. Supported bundled alternatives are available for shared heading and body roles.")
        for _,field in ipairs(A.Fields) do
            if field.kind=="font" then
                local path=field.path
                local row=K.Choice(field.id,field.label,"Choose a registered font. Individual feature typography preferences retain their values.",K.STRING,field.default,function() return A.Get(path) end,function(value) A.Set(path,value) end,A.FontChoices)
                row.media={kind="font",options={default=field.default,sample="TwichUI · Quiet Forged"}}
                State(row,path);entries[#entries+1]={setting=row:GetSetting(),default=field.default}
            end
        end
        K.Header("Materials")
        local field=A.Fields[#A.Fields]
        local row=K.Choice(field.id,field.label,"Shared framed-window material. Explicitly chosen gameplay textures retain their own settings.",K.STRING,field.default,function() return A.Get(field.path) end,function(value) A.Set(field.path,value) end,MaterialChoices)
        row.media={kind="texture",options={default=field.default}}
        State(row,field.path);entries[#entries+1]={setting=row:GetSetting(),default=field.default}
        K.Header("Interface sounds and accessibility")
        K.Button("Interface sounds","Open controls",function() R:OpenSettings("overview","uiFeedbackEnabled") end,"Edit the account-wide interaction feedback and preview its sounds.")
        K.Button("Reduce window motion","Open control",function() R:OpenSettings("overview","reduceSettingsMotion") end,"Edit the account-wide motion preference.")
        local restore=K.ResetButton("Restore Quiet Forged",entries,A.Reset,"Resets only the shared appearance palette, fonts and material for the current profile.")
        if restore then
            restore:AddModifyPredicate(A.CanEdit)
            if C and C.EditorGlyph and Q then
                restore.extra=function(parent,control)
                    local glyph=C.EditorGlyph(Q.Context(parent),parent,"restore",12,"accentText")
                    glyph:SetPoint("RIGHT",control,"LEFT",-3,0);return glyph
                end
            end
        end
    end,
})
