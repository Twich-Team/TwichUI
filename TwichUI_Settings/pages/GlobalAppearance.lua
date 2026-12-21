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
    local shell = C.Panel(ctx, host, true)
    shell:SetAllPoints(host)
    local function Focus(id)
        return function()
            local ui = R.SettingsUI
            if not ui or not ui.IsShown() then return end
            ui.Navigate("globalAppearance", id)
            local view = ui.View("globalAppearance")
            local target = view and view.rows[id]
            -- Open the real registered editor from the sample, never a second
            -- picker or a second source of appearance values.
            if not (target and target.row:Enabled() and target.control:IsVisible()) then return end
            if target.media and target.control.OpenMenu then target.control:OpenMenu()
            elseif target.row.kind == "swatch" and target.control.Click then target.control:Click() end
        end
    end
    local sample = CreateFrame("Frame", nil, shell)
    sample:SetPoint("TOPLEFT", shell, "TOPLEFT", 14, -12)
    sample:SetPoint("BOTTOMRIGHT", shell, "BOTTOM", -12, 12)
    local palette = CreateFrame("Frame", nil, shell)
    palette:SetPoint("TOPLEFT", shell, "TOP", 12, -12)
    palette:SetPoint("BOTTOMRIGHT", shell, "BOTTOMRIGHT", -14, 12)

    local function SampleText(parent, role, text, id, x, y, color)
        local target = CreateFrame("Button", nil, parent)
        target:SetPoint("TOPLEFT", x, y)
        target:SetPoint("TOPRIGHT", -12, y)
        target:SetHeight(26)
        local fs = C.Text(ctx, target, role, text, color)
        fs:SetPoint("LEFT")
        fs:SetPoint("RIGHT")
        fs:SetWordWrap(false)
        target:SetScript("OnClick", Focus(id))
        R.Interact.Tip(target, text, "Click to edit the appearance setting represented here.")
        return target
    end
    SampleText(sample, "windowTitle", "Interface preview", "themeHeadingFont", 8, -3)
    SampleText(sample, "body", "Select text to change its font", "themeBodyFont", 8, -33)

    local selected = CreateFrame("Button", nil, sample)
    selected:SetPoint("TOPLEFT", 8, -63)
    selected:SetPoint("TOPRIGHT", -8, -63)
    selected:SetHeight(34)
    C.Fill(ctx, selected, "selectionBackground", 1)
    local glyph = selected:CreateTexture(nil, "ARTWORK")
    glyph:SetPoint("LEFT", 10, 0)
    R.Icons.Apply(glyph, "appearance", 24)
    local selectedText = C.Text(ctx, selected, "controlLabel", "Selected feature", "bodyText")
    selectedText:SetPoint("LEFT", 42, 0)
    selectedText:SetPoint("RIGHT", -8, 0)
    selectedText:SetWordWrap(false)
    selected:SetScript("OnClick", Focus("themeSelection"))
    R.Interact.Tip(selected, "Selected feature", "Click to adjust the shared selection color.")
    SampleText(sample, "body", "Ready", "themeSuccess", 8, -104, "success")
    SampleText(sample, "body", "Review required", "themeWarning", 8, -126, "warning")
    local action = C.Button(ctx, sample, "Choose window material", 160, "secondary", Focus("themeWindowMaterial"), 28)
    action:ClearAllPoints()
    action:SetPoint("BOTTOMLEFT", 12, 8)
    action:SetPoint("BOTTOMRIGHT", -12, 8)

    local paletteTitle = C.Text(ctx, palette, "sectionTitle", "Theme colors")
    paletteTitle:SetPoint("TOPLEFT", 4, -3)
    local chips = {}
    local colors = {
        {"panelBackground", "Surface", "themeSurface"}, {"accentText", "Accent", "themeAccent"},
        {"selectionBackground", "Selection", "themeSelection"}, {"bodyText", "Text", "themeText"},
        {"success", "Ready", "themeSuccess"}, {"warning", "Warning", "themeWarning"},
    }
    for i, entry in ipairs(colors) do
        local chip = CreateFrame("Button", nil, palette)
        chip:SetHeight(68)
        local fieldPath
        for _, field in ipairs(A.Fields) do if field.id == entry[3] then fieldPath = field.path; break end end
        C.RowState(ctx, chip)
        local color = C.Fill(ctx, chip, entry[1], 1, "ARTWORK")
        color:ClearAllPoints()
        color:SetPoint("TOPLEFT", 4, -4); color:SetPoint("BOTTOMRIGHT", -4, 31)
        local line = C.Fill(ctx, chip, "separator", 1, "BACKGROUND")
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", 3, -3); line:SetPoint("BOTTOMRIGHT", -3, 30)
        local name = C.Text(ctx, chip, "controlLabel", entry[2])
        name:SetPoint("BOTTOM", 0, 16)
        local state = C.Text(ctx, chip, "supporting", "")
        state:SetPoint("BOTTOM", 0, 1)
        ctx:Bind(chip, function()
            local overridden = fieldPath and A.Override(fieldPath) ~= nil
            state:SetText(overridden and "Custom" or "Inherited")
        end)
        chip:SetScript("OnClick", Focus(entry[3]))
        R.Interact.Tip(chip, entry[2], "Click to edit this profile's shared theme color.")
        chips[i] = chip
    end
    local function FitPalette()
        local width = math.max(40, math.floor((palette:GetWidth() - 8) / 3))
        for i, chip in ipairs(chips) do
            chip:ClearAllPoints()
            chip:SetSize(width, 68)
            chip:SetPoint("TOPLEFT", palette, "TOPLEFT", 4 + ((i - 1) % 3) * width,
                -27 - math.floor((i - 1) / 3) * 74)
        end
    end
    palette:SetScript("OnSizeChanged", FitPalette)
    FitPalette()
    host.previewShell = shell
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
    when=function() return A~=nil end, host=Preview, hostHeight=218, experienceHost={"Theme"}, experiencePinnedHost=true,
    build=function()
        local entries={}
        K.Header("Palette","Click a color above or below to customize it for this profile.").experienceSpan = true
        for _, field in ipairs(A.Fields) do
            if field.kind=="color" then
                local path=field.path
                local setting=K.Proxy(field.id,K.STRING,field.label,"FF"..field.default:sub(2),function() return Color(path) end,function(value) SetColor(path,value) end)
                local row=K.Swatch(setting,"Choose a shared theme color. The preview and themed components follow the saved value.")
                row.largeSwatch = true
                row.previewColor=function(r,g,b) PreviewColor(path,r,g,b) end
                State(row,path);entries[#entries+1]={setting=setting,default=setting.default}
            end
        end
        K.Header("Typography","Preview a font in the selector or choose it to apply to shared headings and body text.")
        for _,field in ipairs(A.Fields) do
            if field.kind=="font" then
                local path=field.path
                local row=K.Choice(field.id,field.label,"Choose a registered font. Individual feature typography preferences retain their values.",K.STRING,field.default,function() return A.Get(path) end,function(value) A.Set(path,value) end,A.FontChoices)
                row.media={kind="font",options={default=field.default,sample="TwichUI · Quiet Forged"}}
                State(row,path);entries[#entries+1]={setting=row:GetSetting(),default=field.default}
            end
        end
        K.Header("Materials", "Choose a texture for framed TwichUI windows. See its effect on the preview above.")
        local field=A.Fields[#A.Fields]
        local row=K.Choice(field.id,field.label,"Shared framed-window material. Explicitly chosen gameplay textures retain their own settings.",K.STRING,field.default,function() return A.Get(field.path) end,function(value) A.Set(field.path,value) end,MaterialChoices)
        row.media={kind="texture",options={default=field.default}}
        State(row,field.path);entries[#entries+1]={setting=row:GetSetting(),default=field.default}
        K.Header("Effects", "Account-wide motion preferences for TwichUI windows.")
        local motionSetting = K.TableSetting("reduceSettingsMotion", "reduceSettingsMotion", function() return TwichUIDB.ui end,
            "Reduce window motion", false, "switch:ui.reduceSettingsMotion")
        motionSetting:SetValueChangedCallback(function()
            local Wg = R.SettingsWidgets
            if Wg and Wg.Motion then Wg.Motion.Settle() end
        end)
        local motion = K.Checkbox(motionSetting,
            "Turns off the fades in TwichUI's own windows, settings and sharing window. Applies account-wide. Notifications have a separate motion preference.")
        K.rowsById["globalAppearance:reduce-window-motion"] = motion
        K.ResetButton("Window motion", { { setting = motionSetting, default = motionSetting.default } }, function()
            motionSetting:SetValueToDefault()
        end, "Restore the account-wide window motion preference.")

        K.Header("Interface sounds and accessibility", "Choose the account-wide sounds for TwichUI interface actions and hear them here.")
        local feedback = R.UIFeedback
        if feedback then
            local sounds = {}
            local function Remember(row)
                local setting = row:GetSetting()
                sounds[#sounds + 1] = { setting = setting, default = setting.default }
                return row
            end
            local enabled = K.ProxyToggle(feedback.ENABLED_KEY, "Interface sounds", "Turns automatic TwichUI interaction feedback on or off, across all profiles. Quiet Screen also silences this feedback.", true,
                feedback.GetEnabled, feedback.SetEnabled)
            Remember(enabled)
            K.rowsById["globalAppearance:interface-sounds"] = enabled
            Remember(K.Dropdown(K.Proxy(feedback.VOLUME_KEY,K.STRING,"Interface sound level",feedback.DEFAULT_VOLUME,feedback.GetVolume,feedback.SetVolume),
                function() return feedback.VOLUME_CHOICES end,
                "Standard is the gently mastered sound; Extra quiet is six decibels softer. Both follow the game's current Sound Effects volume. The game's Audio settings are left alone."))
            for _, spec in ipairs(feedback.GROUPS) do
                local event=spec.event
                Remember(K.Dropdown(K.Proxy(spec.key,K.STRING,spec.label,spec.default,
                    function() return feedback.GetSound(event) end,function(value) feedback.SetSound(event,value) end),
                    feedback.Choices,"Choose a supplied Quiet Forged sound, or None to silence this kind of interface feedback."))
            end
            K.Header("Sound preview", "Hear a supplied sound without changing any interaction setting.")
            local audition=feedback.GetSound("select")
            K.Dropdown(K.Proxy("uiFeedbackAudition",K.STRING,"Sound preview",audition,
                function() return audition end,function(value) audition=value end),feedback.Choices,
                "Select a supplied sound to hear without changing any interaction setting.")
            local hear = K.Button("Hear preview","Play",function() feedback.Preview("select",audition) end,
                "Plays this preview at your chosen interface level, even with automatic interface sounds off. Quiet Screen and the game's sound options still apply.")
            K.rowsById["overview:hear-preview"] = hear
            K.ResetButton("Interface sounds", sounds, function()
                for _, item in ipairs(sounds) do item.setting:SetValueToDefault() end
            end, "Restore your account-wide interface feedback presets. Gameplay sounds and profile appearance stay separate.")
        end
        K.Header("Restore defaults", "Restore the inherited Quiet Forged appearance for this profile. Motion and sound preferences are account-wide.")
        K.Status("Appearance overrides", function()
            local count = 0
            for _, item in ipairs(A.Fields) do
                if A.Stored(item.path) ~= nil then count = count + 1 end
            end
            return count == 0 and "All inherited" or (count .. " customized")
        end, function() return "Shared colors, fonts and window material." end)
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
