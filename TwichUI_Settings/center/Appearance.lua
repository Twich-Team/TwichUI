-- A profile theme studio using the shared window, typography and color controls.
local R = TwichUI
local S = R.SettingsCenter
local U, C = S.Components, R.DesignComponents
local A = R.DesignAppearance

S.Register("globalAppearance", function(w)
    local width, left = w.width, math.floor(w.width*.57)
    local right = width-left-12
    local fields = {}
    for _, field in ipairs(A.Fields) do fields[field.id] = field end
    local function Open(id)
        local field = w.focus[id]
        local control = field and field.control
        if not (control and A.CanEdit() and control:IsVisible()) then return false end
        if control.OpenMenu then control:OpenMenu()
        elseif control.Open then control:Open()
        else return false end
        return true
    end
    local canvas = U.Panel(w,0,0,left,354,"worked_iron")
    U.Section(canvas,"Live interface preview",12,12,left-24)
    U.Text(canvas,"Select a sample to edit its theme setting.","supporting",left-320,16,308)
    local ctx = R.DesignTheme.New(A.Overrides())
    local ww = left-40
    local sample = C.Panel(ctx,canvas,true)
    U.Place(sample,canvas,20,47,ww,294)
    local function Text(parent,role,text,color,x,y,available)
        local fs = C.Text(ctx,parent,role,text,color)
        U.Place(fs,parent,x,y,available)
        return fs
    end
    local function Hit(parent,x,y,available,height,id)
        local button = CreateFrame("Button",nil,parent)
        U.Place(button,parent,x,y,available,height)
        C.RowState(ctx,button)
        button:SetScript("OnClick",function() Open(id) end)
        R.Interact.Tip(button,fields[id].label,"Click to open the theme editor.")
    end
    U.Icon(sample,"appearance",17,14,29)
    Text(sample,"windowTitle","Interface",nil,54,13,ww-157)
    Hit(sample,45,7,ww-158,39,"themeHeadingFont")
    U.Place(C.Button(ctx,sample,"Material",87,"secondary",function() Open("themeWindowMaterial") end,28),sample,ww-103,12)
    local divider = C.Divider(ctx,sample)
    U.Place(divider,sample,12,50,ww-24,1)
    local navW = math.max(130,math.floor(ww*.32))
    local nav = C.Panel(ctx,sample,false,"charcoal_panel","panel")
    U.Place(nav,sample,14,64,navW,228)
    for i,item in ipairs({{"Overview","themeText"},{"Appearance","themeSelection"},{"Accessibility","themeBodyFont"}}) do
        local id = item[2]
        local row = C.Button(ctx,nav,item[1],navW-10,"nav",function() Open(id) end,32)
        U.Place(row,nav,5,7+(i-1)*34)
        row:SetSelected(i==2)
        if i==2 then
            local selection = C.Fill(ctx,row,"selectionBackground",.83,"BACKGROUND")
            selection:ClearAllPoints(); selection:SetPoint("TOPLEFT",4,-3); selection:SetPoint("BOTTOMRIGHT",-4,3)
        end
    end
    local cx, cw = navW+26,ww-navW-41
    local panel = C.Panel(ctx,sample,false,"charcoal_panel","panel")
    U.Place(panel,sample,cx,64,cw,228)
    Text(panel,"sectionTitle","Appearance","accentText",12,12,cw-24)
    Hit(panel,4,5,cw-8,35,"themeAccent")
    Text(panel,"body","Interface and window style",nil,12,45,cw-24)
    Hit(panel,4,41,cw-8,26,"themeBodyFont")
    Text(panel,"controlLabel","Ready","success",14,76,cw*.45)
    Text(panel,"controlLabel","Review required","warning",cw*.45+4,76,cw*.55-16)
    Hit(panel,5,70,cw*.44-3,29,"themeSuccess")
    Hit(panel,cw*.44+3,70,cw*.55-8,29,"themeWarning")
    local progress, progressBar = C.Progress(ctx,panel,cw-24,15,{ctx:Color("success")},72,false)
    U.Place(progress,panel,12,102)
    ctx:Bind(progress,function() progressBar:SetStatusBarColor(ctx:Color("success")) end)
    local controlW = (cw-28)/2
    local check
    check = C.Check(ctx,panel,"Enabled",true,function() check:SetValue(true); Open("themeText") end)
    U.Place(check,panel,12,126,controlW,25)
    local dropdown = C.Button(ctx,panel,"Edit font",controlW,"secondary",function() Open("themeHeadingFont") end,28)
    U.Place(dropdown,panel,16+controlW,125)
    local primary = C.Button(ctx,panel,"Apply",controlW,"primary",function() Open("themeAccent") end,32)
    U.Place(primary,panel,12,172)
    local surface = C.Button(ctx,panel,"Material",controlW,"secondary",function() Open("themeWindowMaterial") end,32)
    U.Place(surface,panel,16+controlW,172)
    local panelHit = CreateFrame("Button",nil,nav)
    U.Place(panelHit,nav,7,124,navW-14,92)
    C.RowState(ctx,panelHit)
    Text(panelHit,"controlLabel","Panel surface",nil,5,9,navW-24)
    local chip = C.Fill(ctx,panelHit,"panelBackground",1,"ARTWORK")
    chip:ClearAllPoints(); chip:SetPoint("TOPLEFT",6,-34); chip:SetPoint("BOTTOMRIGHT",-6,6)
    panelHit:SetScript("OnClick",function() Open("themeSurface") end)

    local palette = U.Panel(w,left+12,0,right,354)
    U.Section(palette,"Theme palette",12,12,right-24)
    local status = U.Text(palette,"","supporting",12,39,right-24)
    local labels = {}
    local chips = {{"themeSurface","panelBackground"},{"themeAccent","accentText"},{"themeSelection","selectionBackground"},
        {"themeText","bodyText"},{"themeSuccess","success"},{"themeWarning","warning"}}
    for i,entry in ipairs(chips) do
        local id, role = entry[1], entry[2]
        local y = 58+(i-1)*47
        local chip = CreateFrame("Button",nil,palette)
        U.Place(chip,palette,12,y+2,42,40)
        C.RowState(w.ctx,chip)
        C.Fill(w.ctx,chip,"separator",1,"BACKGROUND")
        local fill = C.Fill(ctx,chip,role,1,"ARTWORK")
        fill:ClearAllPoints(); fill:SetPoint("TOPLEFT",2,-2); fill:SetPoint("BOTTOMRIGHT",-2,2)
        chip:SetScript("OnClick",function() Open(id) end)
        local path = fields[id].path
        U.Field(palette,id,66,y,right-78,{
            alpha=false,
            previewColor=function(r,g,b)
                local hex = ("#%02X%02X%02X"):format(math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5))
                ctx:Set(path,hex~=A.Get(path) and hex or nil)
            end,
        })
        labels[id] = U.Text(palette,"","supporting",66,y+28,right-206)
    end

    local fonts = U.Panel(w,0,366,left,190)
    U.Section(fonts,"Typography",12,12,left-24)
    local fontStates = {}
    for i, id in ipairs({"themeHeadingFont", "themeBodyFont"}) do
        local y = 40 + (i-1)*73
        local fieldWidth = math.floor((left-40)*.48)
        U.Field(fonts,id,12,y,fieldWidth,{stacked=true})
        fontStates[id] = U.Text(fonts,"","supporting",12,y+55,fieldWidth)
        Text(fonts,i==1 and "sectionTitle" or "body",i==1 and "The journey ahead" or "The party is ready to enter.",nil,fieldWidth+32,y+8,left-fieldWidth-44)
        Hit(fonts,fieldWidth+25,y,left-fieldWidth-36,49,id)
    end
    local material = U.Panel(w,left+12,366,right,190)
    U.Section(material,"Window material",12,12,right-24)
    local swatch = C.Panel(ctx,material,true)
    U.Place(swatch,material,12,42,right-24,65)
    U.Field(material,"themeWindowMaterial",12,114,right-24,{stacked=true})
    local materialState = U.Text(material,"","supporting",12,170,right-24)
    local effects = U.Panel(w,0,568,width,98)
    U.Section(effects,"Interface preferences",12,12,260)
    local fxWidth = math.floor((width-42)/2)
    U.Field(effects,"globalAppearance:reduce-window-motion",12,52,fxWidth)
    U.Field(effects,"globalAppearance:interface-sounds",fxWidth+24,9,fxWidth)
    local feedback = R.UIFeedback
    local audition = feedback and feedback.GetSound("select")
    if feedback then
        local selectorWidth = fxWidth-105
        local allowed={}
        for _,choice in ipairs(feedback.Choices()) do allowed[choice[1]]=true end
        local sounds=C.MediaSelector(w.ctx,effects,selectorWidth,"sound",audition,function(value) audition=value end,{allowed=allowed})
        U.Text(effects,"Sound audition","supporting",fxWidth+24,39,selectorWidth)
        U.Place(sounds,effects,fxWidth+24,58)
        U.Button(effects,"Play",width-96,58,84,function() feedback.Preview("select",audition) end,"secondary",33)
        w.review.openSound = function() S.Reveal(sounds); sounds:OpenMenu(); return true end
    end
    local restoreRow = R.SettingsKit.rowsById["globalAppearance:restore-quiet-forged"]
    local restore = U.Button(w,"Restore Quiet Forged",0,678,left,function()
        if restoreRow and restoreRow:Enabled() then restoreRow.click() end
    end)
    w.focus["globalAppearance:restore-quiet-forged"] = restore
    local function State(id)
        local path = fields[id].path
        return A.Override(path) and "Profile override" or (A.Stored(path)~=nil and "Unavailable" or "Inherited")
    end
    local function Paint()
        local values = A.Overrides()
        local changed = false
        for _, field in ipairs(A.Fields) do
            if ctx.global[field.path] ~= values[field.path] then changed = true; break end
        end
        ctx.global = values
        if changed then ctx:Reset() else ctx:Refresh() end
        local count = 0
        for _,f in ipairs(A.Fields) do if A.Stored(f.path)~=nil then count=count+1 end end
        status:SetText(count==0 and "All shared theme values inherited" or count.." shared values customized for this profile")
        for id,label in pairs(labels) do
            label:SetText(State(id))
        end
        for id,label in pairs(fontStates) do label:SetText(State(id)) end
        materialState:SetText(State("themeWindowMaterial"))

        restore:SetEnabled(restoreRow and restoreRow:Enabled())
    end
    U.OnRefresh(w,Paint)
    Paint()
    sample:HookScript("OnHide",function() ctx:ClosePopovers(); ctx:Reset() end)
    w.review.openColor = function() return Open("themeAccent") end
    w.review.openFont = function() return Open("themeHeadingFont") end
    w.review.openMaterial = function() return Open("themeWindowMaterial") end
    w.review.openSurface = function() return Open("themeSurface") end
    w:SetHeight(714)
    U.AppendDetails(w,{detailsInline=true,exclude={"globalAppearance:restore-quiet-forged"}})
end)
