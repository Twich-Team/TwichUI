-- Settings Center presentation primitives. SettingsKit remains the data authority.
local R = TwichUI
local K, C, Q = R.SettingsKit, R.DesignComponents, R.QuietForged
local S = { pages = {}, categories = K.GROUPS, ReviewProtocol = 8 }
R.SettingsCenter = S
local U = {}
S.Components = U

function S.Register(key, build)
    assert(not S.pages[key], key)
    S.pages[key] = build
end

local function Owner(parent)
    while parent and not parent.centerWorkspace do parent = parent:GetParent() end
    return parent
end
local function Context(parent)
    local w = Owner(parent)
    return w and w.ctx or Q.Context(parent)
end
U.Context = Context
function U.Place(frame, parent, x, y, width, height)
    frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if width then frame:SetWidth(width) end
    if height then frame:SetHeight(height) end
    return frame
end
-- The client can leave frames built or shown under a hidden page without a screen position although their
-- anchors are sound, so they draw nothing. Setting the same anchors again asks it to lay them out.
local function Reanchor(node)
    -- a Line has start and end points, not anchors: the client refuses the anchor calls on it
    if node:IsObjectType("Line") then return end
    local count = node:GetNumPoints()
    if count == 0 or node:GetRect() then return end
    local points = {}
    for i = 1, count do
        local point, to, relative, x, y = node:GetPoint(i)
        points[i] = { point, to or node:GetParent(), relative, x, y }
    end
    node:ClearAllPoints()
    for _, p in ipairs(points) do node:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
end
local function Walk(node)
    Reanchor(node)
    for _, region in ipairs({ node:GetRegions() }) do
        if region:IsShown() then Reanchor(region) end
    end
    for _, child in ipairs({ node:GetChildren() }) do
        if child:IsShown() then Walk(child) end
    end
end
-- Run on the next frame, once the client has placed everything it is going to.
function U.Settle(root)
    C_Timer.After(0, function()
        if root:IsVisible() and root:GetRect() then Walk(root) end
    end)
end
local roles = { title = "windowTitle", heading = "sectionTitle", muted = "supporting", caption = "supporting", bodySmall = "supporting" }
function U.Text(parent, text, role, x, y, width)
    -- "note" reads at body size in the supporting color
    local quiet = role == "note"
    role = quiet and "body" or roles[role] or role or "body"
    local fs = C.Text(Context(parent), parent, role, text, (quiet or role == "supporting") and "supportText" or nil)
    U.Place(fs, parent, x, y, width); fs:SetWordWrap(true); fs:SetJustifyV("TOP")
    return fs
end
function U.Panel(parent, x, y, width, height, material)
    local p = C.Panel(Context(parent), parent, false, material or "charcoal_panel", "panel")
    -- a thin, soft, rounded edge so each area reads as its own surface
    p.rim = S.Surface(p, "rim", "BORDER", 0); p.rim:SetAlpha(.55)
    return U.Place(p, parent, x, y, width, height)
end
-- A single native gradient over an illustration; retain the art and let the
-- theme supply the dark tone behind text. Reuse for cards and preview banners.
function U.IllustratedShade(parent,x,y,width,height,direction,alpha,reverse)
    local shade=parent:CreateTexture(nil,"ARTWORK",nil,1)
    U.Place(shade,parent,x,y,width,height)
    -- the dark edge is the left one, or for a vertical fall the bottom ("reverse": the top)
    S.Shade(shade,direction=="VERTICAL" and (reverse and "top" or "bottom") or "left",alpha or .88)
    return shade
end
function U.Button(parent, text, x, y, width, callback, variant, height)
    local b = C.Button(Context(parent), parent, text, width, variant or "secondary", callback, height or 32)
    return U.Place(b, parent, x, y)
end
function U.Icon(parent, key, x, y, size)
    local art = parent:CreateTexture(nil, "ARTWORK")
    R.Icons.Apply(art, key, size); U.Place(art, parent, x, y, size, size)
    return art
end
-- Grey words inside an empty field saying what goes there; they step aside while typing.
function U.Hint(input, text)
    local hint = C.Text(Context(input), input, "body", text, "supportText")
    hint:SetPoint("LEFT", 10, 0); hint:SetPoint("RIGHT", -10, 0); hint:SetWordWrap(false)
    local function Paint() hint:SetShown(input:GetText() == "" and not input:HasFocus()) end
    for _, event in ipairs({ "OnTextChanged", "OnEditFocusGained", "OnEditFocusLost", "OnShow" }) do input:HookScript(event, Paint) end
    Paint()
    return hint
end
function U.Section(parent, label, x, y, width)
    local fs = C.Text(Context(parent), parent, "sectionTitle", label, "accentText")
    U.Place(fs, parent, x, y, width)
    return fs
end
function U.OnRefresh(parent, fn)
    local w = assert(Owner(parent), "Settings Center workspace required")
    w.refreshers[#w.refreshers+1] = fn
end
-- One reusable styled confirmation per Settings window. The caller still owns
-- the feature-specific validation and transaction, including alternate actions.
local confirmation
function U.Confirm(workspace, text, action, options)
    if S.reviewPrivacy or not workspace:IsVisible() then return end
    options=options or {}
    local owner=S.Frame()
    if not confirmation then
        local request
        local modal=C.Modal(workspace.ctx,owner,490,186,{})
        local title=U.Text(modal,"Confirm change","heading",18,16,454)
        local body=U.Text(modal,"","body",18,49,454)
        local function Finish(kind,dismissed)
            local pending=request;request=nil
            if not dismissed then modal:Close() end
            if not pending or not pending.workspace:IsVisible() or S.reviewPrivacy or pending.generation~=R.Profiles.Generation() then return end
            if kind=="accept" then pending.action()
            elseif kind=="alt" and pending.options.onAlt then pending.options.onAlt()
            elseif kind=="cancel" and pending.options.onCancel then pending.options.onCancel() end
        end
        local cancel=U.Button(modal,"Cancel",18,132,138,function() Finish("cancel") end)
        local alt=U.Button(modal,"Save and leave",176,132,138,function() Finish("alt") end)
        local accept=U.Button(modal,"Confirm",334,132,138,function() Finish("accept") end,"destructive")
        modal:HookScript("OnHide",function()
            if request and request.options.cancelOnDismiss then Finish("cancel",true) else request=nil end
        end)
        confirmation=function(w,message,callback,opts)
            request={workspace=w,action=callback,options=opts,generation=R.Profiles.Generation()}
            title:SetText(opts.title or "Confirm change")
            body:SetText(message)
            cancel:SetLabel(opts.cancel or "Cancel");accept:SetLabel(opts.accept or "Confirm")
            alt:SetShown(opts.alt~=nil);alt:SetLabel(opts.alt or "")
            modal:Open()
        end
    end
    confirmation(workspace,text,action,options)
end
-- Anything that reloads the interface must run from a click on the page itself: the client refused ReloadUI after
-- the confirmation dialog. So the first click arms the button and the second one acts. `key` says what is armed, so a
-- reused row button can't carry one item's confirmation to another. `explain` shows what the second click does.
function U.Arm(button, key, rest, armed, explain, run)
    if button.armedKey == key then
        button.armedKey = nil; button:SetLabel(rest)
        run()
        return
    end
    button.armedKey = key; button:SetLabel(armed)
    if not button.armHooked then
        button.armHooked = true
        button:HookScript("OnHide", function(self) if self.armedKey then self.armedKey = nil; self:SetLabel(self.armRest) end end)
    end
    button.armRest = rest
    if explain then explain() end
    C_Timer.After(8, function()
        if button.armedKey == key then button.armedKey = nil; button:SetLabel(rest) end
    end)
end
function U.Go(page, row) return S.Open(page, row) end
function U.Legacy(page, row) return R:OpenLegacySettings(page, row) end

-- Flat, illustrated collection choices use row interaction state. Unlike a
-- floating menu they need only a restrained one-pixel material edge.
function U.QuietCard(parent,x,y,width,height,click)
    local ctx=Context(parent)
    local card=C.Frame(ctx,"Button",parent)
    U.Place(card,parent,x or 0,y or 0,width,height)
    card.skin=S.Surface(card,"raised","BACKGROUND",-4)
    card.visualState=C.RowState(ctx,card,{})
    local chosen=false
    function card:SetSelected(on)
        chosen=on==true;self.visualState:SetSelected(chosen)
    end
    function card:SetFocused(on) self.visualState:SetFocused(on) end
    if click then card:SetScript("OnClick",function(self) if self:IsEnabled() then if R.UIFeedback then R.UIFeedback.Play("select") end;click(self) end end) end
    return card
end

-- A card uses the canonical contained floating rim and material. Artwork is
-- placed inside its silhouette and selection uses the authored focus slices.
function U.Card(parent,x,y,width,height,click,selectedFn)
    local ctx=Context(parent)
    local card=C.Frame(ctx,"Button",parent)
    U.Place(card,parent,x,y,width,height)
    C.Floating(ctx,parent,card)
    local selection=C.Art(ctx,card,"Controls/nav_selected_center","BACKGROUND",2)
    selection:SetPoint("TOPLEFT",4,-4); selection:SetPoint("BOTTOMRIGHT",-4,4); selection:SetTexCoord(0,1,.15,.85); selection:SetAlpha(.75); selection:Hide()
    local mark=C.Art(ctx,card,"Controls/checkmark","OVERLAY",2)
    mark:SetPoint("TOPRIGHT",-9,-9); mark:SetSize(20,20); mark:Hide()
    card.mark=mark   -- so a card with a mark of its own can drop this one
    local wash=C.Art(ctx,card,"Gameplay/highlight_mask","OVERLAY",1)
    wash:SetPoint("TOPLEFT",4,-4); wash:SetPoint("BOTTOMRIGHT",-4,4); wash:SetAlpha(0)
    local fade=ctx:Fader(card,function(value) wash:SetAlpha(value*.15) end,0)
    local chosen,focused=false,false
    local function Paint()
        local r,g,b=.94,.89,.80
        if chosen or focused then r,g,b=ctx:Color("focus"); r,g,b=.45+.55*r,.45+.55*g,.45+.55*b end
        for _,piece in ipairs(card.surfaceBorder) do piece.art:SetVertexColor(r,g,b) end
        selection:SetShown(chosen); mark:SetVertexColor(ctx:Color("accentText")); mark:SetShown(chosen)
    end
    function card:SetSelected(on) chosen=on==true; Paint() end
    function card:SetFocused(on) focused=on==true; Paint() end
    ctx:Bind(card,Paint)
    card:SetScript("OnEnter",function() if card:IsEnabled() then ctx:Motion(fade,1,"hover") end end)
    card:SetScript("OnLeave",function() ctx:Motion(fade,0,"hover") end)
    card:SetScript("OnMouseDown",function() if card:IsEnabled() then fade:Set(.45) end end)
    card:SetScript("OnMouseUp",function() if card:IsEnabled() then fade:Set(card:IsMouseOver() and 1 or 0) end end)
    card:SetScript("OnClick",function(self)
        if self:IsEnabled() and click then if R.UIFeedback then R.UIFeedback.Play("select") end; click(self) end
    end)
    card:HookScript("OnHide",function() fade:Set(0) end)
    if selectedFn then
        U.OnRefresh(parent,function() card:SetSelected(selectedFn()) end)
        card:SetSelected(selectedFn())
    end
    return card
end

function U.Tile(parent, x, y, width, height, title, description, icon, callback, selectedFn)
    local b=U.Card(parent,x,y,width,height,callback,selectedFn)
    if icon then U.Icon(b,icon,14,math.max(8,(height-48)/2),48) end
    local left=icon and 76 or 14
    U.Text(b,title,height>=100 and "sectionTitle" or "controlLabel",left,12,width-left-(selectedFn and 34 or 14))
    if description and description~="" then U.Text(b,description,"supporting",left,height>=100 and 43 or 34,width-left-14) end
    return b
end

-- Selected gameplay samples use the same authored focus art as shared
-- controls, with a small semantic check so the selected part reads at scale.
function U.PreviewCue(frame,ctx)
    local focus=C.FocusOutline(ctx,frame,"Controls/button_neutral")
    local mark=C.Art(ctx,frame,"Controls/checkmark","OVERLAY",3)
    mark:SetPoint("TOPRIGHT",4,4); mark:SetSize(16,16); mark:SetVertexColor(ctx:Color("accentText")); mark:Hide()
    return function(selected)
        focus(selected==true); mark:SetShown(selected==true)
    end
end

-- Compact preview controls share the approved playback glyphs and overflow
-- menu. Feature samples own their state and callbacks, including placement.
function U.PreviewToolbar(parent,x,y,width,spec)
    local ctx=Context(parent)
    local bar=C.Frame(ctx,"Frame",parent);U.Place(bar,parent,x,y,width,32)
    local at,refresh=0,{}
    local function Add(control,span)
        U.Place(control,bar,at,0,span,30);at=at+span+5
        return control
    end
    local function Playback(glyph,tip,click,active)
        local button=Add(C.Button(ctx,bar,"",30,"secondary",click,30),30)
        local art,setGlyph=C.EditorGlyph(ctx,button,glyph,16,"accentText");art:SetPoint("CENTER")
        C.Tooltip(ctx,button,{title=tip})
        if active then
            local previous
            refresh[#refresh+1]=function()
                local nextGlyph=active() and "pause" or "play"
                if nextGlyph~=previous then previous=nextGlyph;setGlyph(nextGlyph,"accentText") end
            end
        end
    end
    if spec.play then Playback("play","Play or pause sample",spec.play,spec.playing) end
    if spec.replay then Playback("replay","Restart sample",spec.replay) end
    for _,entry in ipairs(spec.controls or {}) do
        local button=Add(C.Button(ctx,bar,entry.label(),entry.width or 74,"secondary",entry.click,30),entry.width or 74)
        C.Tooltip(ctx,button,{title=entry.title or entry.label(),text=entry.tip})
        refresh[#refresh+1]=function()
            button:SetLabel(entry.label())
            if entry.enabled then button:SetEnabled(entry.enabled()) end
        end
        if entry.key then bar[entry.key]=button end
    end
    if spec.menu then
        bar.menu=Add(C.Dropdown(ctx,bar,30,spec.menu,nil,nil,{context=true,overflow=true,height=30,alignRight=true,label="Preview actions"}),30)
    end
    function bar:Refresh() for _,paint in ipairs(refresh) do paint() end end
    U.OnRefresh(parent,function() bar:Refresh() end);bar:Refresh()
    return bar
end

-- Small isolated render surfaces reused by discovery cards and contextual search.
-- Their samples never read or update gameplay counters, secure buttons or profiles.
function U.FeaturePreview(parent,pageKey,width,height)
    local old=parent.centerPreview
    if old then old:Hide() end
    parent.centerPreviews=parent.centerPreviews or {}
    if not pageKey then return false end
    local box=parent.centerPreviews[pageKey]
    if box==false then return false end
    if not box then
        box=CreateFrame("Frame",nil,parent); box:SetAllPoints(parent); box:EnableMouse(false)
        if pageKey=="healerWatch" and R.HealerDisplay and R.HealerWatcher then
            local preview=R.HealerDisplay.NewSurface(box); preview:SetPoint("CENTER")
            function box:Paint(w,h)
                local cfg={}; for key,value in pairs(R.HealerWatcher.Config()) do cfg[key]=value end
                R.HealerDisplay.DrawSurface(preview,R.HealerWatcher.ScenarioView("normal"),cfg,w-16,h-12)
            end
        elseif pageKey=="food" and R.FoodDrink then
            local F=R.FoodDrink
            local group=CreateFrame("Frame",nil,box); group:SetPoint("CENTER")
            local food=F.DrawSample(group,nil,[[Interface\Icons\INV_Misc_Food_11]],12)
            local drink=F.DrawSample(group,nil,[[Interface\Icons\INV_Drink_18]],8)
            function box:Paint(w,h)
                F.DrawSample(group,food,[[Interface\Icons\INV_Misc_Food_11]],12)
                F.DrawSample(group,drink,[[Interface\Icons\INV_Drink_18]],8)
                local gap=F.Get("spacing"); local vertical=F.Get("layout")=="vertical"
                local fw,fh=F.FootprintFor(2,F.Get("size"),gap,vertical)
                group:SetSize(fw,fh); group:SetScale(math.min(1.6,(w-16)/fw,(h-12)/fh))
                food:ClearAllPoints(); food:SetPoint("TOPLEFT",group,"TOPLEFT")
                drink:ClearAllPoints()
                if vertical then drink:SetPoint("TOPLEFT",food,"BOTTOMLEFT",0,-gap) else drink:SetPoint("TOPLEFT",food,"TOPRIGHT",gap,0) end
            end
        elseif (pageKey=="adventure" or pageKey=="adventureTracker" or pageKey=="adventureTrackerLook") and R.Adventure and R.Adventure.TrackerLayout then
            local L=R.Adventure.TrackerLayout
            local view=L.View(box,nil); view:SetPoint("CENTER")
            function box:Paint(w,h)
                local fw,fh=view:Paint(L.Get("floating"),L.Preview("During run"),w-24)
                view:SetScale(math.min(1,(w-16)/math.max(1,fw),(h-12)/math.max(1,fh)))
            end
        elseif pageKey=="globalAppearance" then
            local ctx=Context(parent)
            local sample=C.Panel(ctx,box,true); U.Place(sample,box,12,10,width-24,height-20)
            U.Text(sample,"Interface sample","sectionTitle",13,9,width-50)
            local button=C.Button(ctx,sample,"Selected option",width-50,"nav",nil,32); U.Place(button,sample,13,41); button:SetSelected(true); button:EnableMouse(false)
            function box:Paint() ctx:Refresh(sample) end
        else
            box:Hide(); parent.centerPreviews[pageKey]=false; return false
        end
        parent.centerPreviews[pageKey]=box
    end
    parent.centerPreview=box; box:Show(); box:Paint(width,height)
    return true
end

local function RGBA(hex)
    hex = tostring(hex or "FFFFFFFF"):gsub("^#", "")
    if #hex == 6 then hex = "FF" .. hex end
    if #hex ~= 8 or not hex:match("^%x+$") then hex = "FFFFFFFF" end
    return tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255, tonumber(hex:sub(7,8),16)/255, tonumber(hex:sub(1,2),16)/255
end
local function Hex(r,g,b,a)
    return ("%02x%02x%02x%02x"):format(math.floor((a or 1)*255+.5),math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5))
end
local function ButtonLabel(row)
    local text = row.data.buttonText
    return type(text) == "function" and text() or text or row:GetName()
end

-- Convert real registry choices into the canonical visual browser while
-- keeping serialized values and feature-specific providers authoritative.
function U.MediaForRow(row)
    if row.kind~="dropdown" or not row.choices then return end
    local id=row.id:lower(); local mediaKind,role
    if id:find("bordertexture",1,true) or id:match("bordertype$") then mediaKind,role="texture","border"
    elseif id:find("bgtexture",1,true) or id:find("backgroundtexture",1,true) then mediaKind,role="texture","background"
    elseif id:find("texture",1,true) then mediaKind,role="texture","fill"
    elseif id:match("font$") or id:match("fontname$") then mediaKind="font"
    elseif id:find("sound",1,true) or id:find("chime",1,true)
        or id:find("uifeedback",1,true) and not id:find("volume",1,true) then mediaKind="sound" end
    if not mediaKind then return end
    local function Entries()
        local out,valid={},0
        for _,choice in ipairs(row.choices()) do
            local value=choice.value
            if type(value)~="string" then return {},0 end
            local path,status,category,previewBorder
            if mediaKind=="font" then path,status=R.MenuStyle.Fonts.Resolve(value,STANDARD_TEXT_FONT); category="Available"
            elseif mediaKind=="sound" then path=R:ResolveSound(value); category="Sounds"; status=(path or value=="None") and "ok" or "missing"
            elseif role=="border" then
                path,status=R.MenuStyle.Resolve("border",value); category="Borders"; previewBorder=true
                local F=R.FrameLook
                if F and (value==F.BORDER or value==F.CRAFTED_BORDER or value==F.QUIET_BORDER) then status="ok";path=nil end
            elseif role=="background" then
                path,status=R.MenuStyle.Resolve("background",value); category="Materials"
            else
                path,status=R.MenuStyle.StatusBars.Resolve(value); category="Status fills"
                if status=="missing" then path,status=R.MenuStyle.Resolve("background",value); category="Materials" end
            end
            if status~="missing" then valid=valid+1 else path=nil end
            out[#out+1]={id=value,name=choice.label,path=path,category=category,previewBorder=previewBorder,missing=status=="missing"}
        end
        return out,valid
    end
    local entries,valid=Entries()
    if #entries==0 or (valid==0 and role~="border") then return end
    return {kind=mediaKind,options={onlyEntries=true,entries=Entries,default=row:GetSetting():GetDefaultValue()}}
end

-- An amount of money typed in place: gold, silver and copper boxes. spec.get() is the amount in copper;
-- spec.set(copper) is called when a box is left with a different amount.
local function MoneyInput(ctx, parent, spec, width, allowed)
    local holder = C.Frame(ctx, "Frame", parent)
    holder:SetSize(width, 32)
    local boxes = {}
    local function Fill()
        for _, box in ipairs(boxes) do if box:HasFocus() then return end end
        local total = tonumber(spec.get()) or 0
        boxes[1]:SetText(tostring(math.floor(total / 10000)))
        boxes[2]:SetText(tostring(math.floor(total / 100) % 100))
        boxes[3]:SetText(tostring(total % 100))
    end
    local function Commit()
        local g, s, c = tonumber(boxes[1]:GetText()), tonumber(boxes[2]:GetText()), tonumber(boxes[3]:GetText())
        local total = (g or 0) * 10000 + (s or 0) * 100 + (c or 0)
        if allowed() and total ~= spec.get() then spec.set(total) end
        Fill()
    end
    local small = 40
    local gold = math.min(84, math.max(48, width - 2 * small - 3 * 14 - 8))
    local x = math.max(0, width - gold - 2 * small - 3 * 14 - 8) -- against the right edge, like other controls
    for i, unit in ipairs({ "g", "s", "c" }) do
        local w = i == 1 and gold or small
        local box = C.Input(ctx, holder, w, "")
        box:SetPoint("LEFT", x, 0); box:SetNumeric(true); box:SetMaxLetters(i == 1 and 6 or 2)
        box:HookScript("OnEditFocusLost", Commit)
        local mark = C.Text(ctx, holder, "supporting", unit, "supportText")
        mark:SetPoint("LEFT", box, "RIGHT", 3, 0)
        boxes[i] = box
        x = x + w + 14 + 4
    end
    function holder:SetLabel() Fill() end
    function holder:SetEnabled(on)
        for _, box in ipairs(boxes) do box:SetEnabled(on); box:SetAlpha(on and 1 or .55) end
    end
    Fill()
    return holder
end

-- A field binds an explicitly chosen setting/action, independent of legacy page layout.
function U.Field(parent, rowId, x, y, width, options)
    options = options or {}
    local row = K.rowsById[rowId]
    if not row then return nil, 0 end
    local w, ctx = Owner(parent), Context(parent)
    local f = C.Frame(ctx, "Frame", parent)
    local height = options.height or (options.stacked and 64 or 36)
    U.Place(f, parent, x, y, width, height)
    local setting, kind = row:GetSetting(), row.kind
    -- a setting may show something else than it stores (an inherited color shows the color it inherits)
    local function Current() if setting.display then return setting.display() end return setting:GetValue() end
    local value = setting and Current()
    local wideControl=kind=="dropdown" or kind=="swatch" or kind=="button" or kind=="link" or kind=="slider"
    local cw=options.controlWidth or (options.stacked and width or math.floor(width*(wideControl and .56 or .43)))
    if w and w.contextualSettings and row.reset and not options.stacked then cw=math.min(cw,148) end
    if kind=="swatch" and not options.stacked then cw=options.controlWidth or math.min(width*.66,math.max(cw,180)) end
    local labelWidth=options.labelWidth or (options.stacked and width or (kind=="checkbox" and width-56 or width-cw-12))
    local label = U.Text(f, options.label or row:GetName(), "body", 0, options.stacked and 0 or 5, labelWidth)
    label:SetMaxLines(options.stacked and 1 or 2)
    local cx = options.stacked and 0 or width-cw
    local cy = options.stacked and 24 or 2
    local painting, control
    local function Enabled()
        return row:Shown() and (row:Enabled() or w and w.allowInactiveConfig and w.allowInactiveConfig(row)==true or false)
    end
    local function Change(nextValue)
        if painting or S.reviewPrivacy or not Enabled() then return end
        if options.write then options.write(nextValue) else setting:SetValue(nextValue) end
        if options.onChange then options.onChange(nextValue) end
    end
    if kind == "checkbox" then
        cw = 48; cx = width-cw
        control = C.Check(ctx, f, "", value, Change, true, {compact=true, externalState=true}); control:SetSize(42,24)
        cy = 6
    elseif kind == "dropdown" then
        local media=row.media
        if not media then media=U.MediaForRow(row) end
        if media and C.MediaSelector then
            local config = {}; for k,v in pairs(media.options or {}) do config[k]=v end
            control = C.MediaSelector(ctx, f, cw, media.kind, value, Change, config)
        else
            control = C.Dropdown(ctx, f, cw, row.choices, value, Change, {maxRows=7, searchable=true})
        end
    elseif kind == "slider" then
        local spec = row.options
        if cw>=214 then control=C.NumericSlider(ctx,f,cw,spec.min,spec.max,spec.step,value or spec.min,Change)
        else control=C.Stepper(ctx,f,cw,spec.min,spec.max,spec.step,value or spec.min,Change) end
    elseif kind == "swatch" then
        local alpha = options.alpha
        if alpha == nil and setting.noAlpha then alpha = false end
        control = C.ColorPicker(ctx, f, cw, {value={RGBA(value)}, alpha=alpha, preview=options.previewColor, commit=function(r,g,b,a) Change(Hex(r,g,b,a)) end})
    elseif kind == "button" and row.money and cw >= 180 then
        control = MoneyInput(ctx, f, row.money, cw, function() return not S.reviewPrivacy and Enabled() end)
    elseif kind == "button" or kind == "link" then
        control = C.Button(ctx, f, ButtonLabel(row), cw, row.reset and not (w and w.contextualSettings) and "destructive" or "secondary", function()
            if not S.reviewPrivacy and row:Enabled() and row:Shown() and row.click then row.click() end
        end)
    elseif kind == "status" then
        control = U.Text(f, "", "body", cx, 8, cw); control:SetJustifyH("RIGHT")
    else
        f:Hide(); return nil, 0
    end
    -- an action in a form is as wide as its words, against the right edge, not a bar across the page
    if (kind == "button" or kind == "link") and control.PreferredWidth and not options.stacked and not options.controlWidth then
        local want = math.min(cw, control:PreferredWidth(148))
        control:SetWidth(want); cx = width - want
    end
    if kind ~= "status" then U.Place(control, f, cx, cy) end
    f.control = control; w.focus[rowId] = f; w.focus[row.id]=f
    w.focusCandidates=w.focusCandidates or {}
    w.focusCandidates[rowId]=w.focusCandidates[rowId] or {}
    table.insert(w.focusCandidates[rowId],f)
    if row.id~=rowId then w.focusCandidates[row.id]=w.focusCandidates[row.id] or {}; table.insert(w.focusCandidates[row.id],f) end
    local function Paint()
        painting = true
        local enabled = Enabled()
        if setting then
            local v = Current()
            if kind == "swatch" then
                if f.lastColor ~= v then f.lastColor = v; control:SetValue(RGBA(v)) end
            elseif kind == "dropdown" then
                if f.lastValue ~= v or setting.live then f.lastValue=v; control:SetValue(v) end
            elseif kind == "slider" then control:SetValue(v or row.options.min)
            else control:SetValue(v) end
        elseif kind == "status" then control:SetText(row.value and tostring(row.value() or "") or "")
        elseif kind == "button" or kind == "link" then control:SetLabel(ButtonLabel(row)) end
        if control.SetEnabled then control:SetEnabled(enabled) end
        label:SetAlpha(enabled and 1 or .55)
        painting = false
    end
    if kind ~= "status" and C.Tooltip then
        C.Tooltip(ctx, control, {title=options.label or row:GetName(), text=function()
            if not row:Enabled() and Enabled() then return "Configure this preference while the feature is off. Your live feature stays disabled." end
            local text = row:DisabledReason() or row:GetTooltip()
            local origin = options.origin and options.origin()
            if origin then return origin .. (text and text ~= "" and ("\n" .. text) or "") end
            return text
        end})
    end
    U.OnRefresh(parent, Paint); Paint()
    -- a label that runs to two lines gets the room for both, so the next control isn't under it
    if not options.stacked and not options.height then
        local text = label:GetStringHeight() or 0
        if text + 12 > height then height = math.ceil(text) + 12; f:SetHeight(height) end
    end
    return f,height
end
