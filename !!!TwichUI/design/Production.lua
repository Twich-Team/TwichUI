-- Scoped compatibility skins for the approved first production consumers.
-- Existing frames retain their input handlers, ownership, pools and data bindings.
local R = TwichUI
local D, C = R.DesignTheme, R.DesignComponents
local Q = {}
R.QuietForged = Q
local contexts = setmetatable({}, { __mode = "k" })
local function RefreshAdapterFonts(ctx)
    if not ctx.adapterFontsDirty then return end
    ctx.adapterFontsDirty = nil
    for text, spec in pairs(ctx.adapterFonts or {}) do
        local r,g,b,a = text:GetTextColor()
        ctx:Font(text, spec.role, nil, spec.size)
        text:SetTextColor(r,g,b,a)
    end
end

local function Owner(frame)
    local owner = frame
    while owner:GetParent() and owner:GetParent() ~= UIParent do owner = owner:GetParent() end
    return owner
end
function Q.Context(frame)
    local owner = Owner(frame)
    if not owner.quietForgedContext then
        D.RegisterFonts()
        local ctx = D.New(R.DesignAppearance and R.DesignAppearance.Overrides())
        local get=ctx.Get
        function ctx:Get(path)
            if path=="motion.reduced" and R.Look.Motion.Enabled and not R.Look.Motion.Enabled() then return true end
            return get(self,path)
        end
        owner.quietForgedContext = ctx
        contexts[owner] = ctx
        owner:HookScript("OnShow",function() ctx:Refresh(owner); RefreshAdapterFonts(ctx) end)
        owner:HookScript("OnHide", function() ctx:ClosePopovers(); ctx:Stop() end)
    end
    return owner.quietForgedContext
end
-- Re-resolve on explicit theme changes and profile application; hidden
-- frames paint the new profile when their existing OnShow runs.
function Q.RefreshTheme()
    local values = R.DesignAppearance and R.DesignAppearance.Overrides() or {}
    for owner, ctx in pairs(contexts) do
        local prior = ctx.global
        ctx.global = values
        if prior["font.heading"] ~= values["font.heading"] or prior["font.body"] ~= values["font.body"] then ctx.adapterFontsDirty = true end
        if owner:IsVisible() then
            local ok, err = pcall(function()
                ctx:Refresh(owner)
                RefreshAdapterFonts(ctx)
            end)
            if not ok then R.Fault("shared appearance", err) end
        end
    end
end
if R.Profiles and R.Profiles.OnApply then R.Profiles.OnApply("look", "quiet-forged-appearance", Q.RefreshTheme) end
function Q.Color(role) return {Q.Context(UIParent):Color(role)} end
function Q.Font(text, role, size)
    local parent = text:GetParent() or UIParent
    local ctx = Q.Context(parent)
    ctx:Font(text, role or "body", nil, size)
    ctx.adapterFonts = ctx.adapterFonts or setmetatable({}, {__mode="k"})
    local spec = ctx.adapterFonts[text]
    if not spec then spec = {}; ctx.adapterFonts[text] = spec end
    spec.role, spec.size = role or "body", size
    return text
end
function Q.Panel(frame, kind)
    if frame.quietForgedSurface then return frame.quietForgedSurface end
    local ctx = Q.Context(frame)
    local material = C.Material(ctx, frame, kind == "well" and "worked_iron" or "charcoal_panel", "panel")
    frame.quietForgedSurface = material
    return material
end
function Q.Window(frame, options)
    if frame.quietForgedWindow then return frame.quietForgedWindow end
    local ctx = Q.Context(frame)
    if not (options and options.bare) then C.Material(ctx, frame, nil, "window") end
    local corners, rails = C.Border(ctx, frame)
    local skin = {corners=corners, rails=rails}
    function skin:Restyle() ctx:Refresh(frame) end
    frame.quietForgedWindow = skin
    return skin
end
local function Label(button)
    for _,key in ipairs({"text","label","Text"}) do
        local value=button[key]
        if (type(value)=="table" or type(value)=="userdata") and type(value.GetParent)=="function" then return value end
    end
    if button.GetFontString then return button:GetFontString() end
end
function Q.Button(button, variant)
    if button.quietForgedButton then return button.quietForgedButton end
    local ctx = Q.Context(button)
    button:HookScript("OnClick",function(self)
        if not self.designOwnedClickSound and self:IsEnabled() and R.UIFeedback then R.UIFeedback.Play(self.designSoundEvent or "select") end
    end)
    local height = math.max(20, button:GetHeight())
    local key = (variant == "primary" or variant == "destructive") and "button_primary" or variant == "dropdown" and "text_field" or "button_neutral"
    local skin = C.Slice(ctx, button, "Controls/" .. key, height)
    local text = Label(button)
    if text then Q.Font(text, variant == "nav" and "navigation" or "controlLabel") end
    if not text then text = C.Text(ctx, button, "controlLabel", ""); text:SetPoint("CENTER") end
    if variant=="tab" or variant=="segment" then
        C.BindChoiceButton(ctx,button,text,{surface=skin,tabs=variant=="tab"})
        button.quietForgedButton=skin
        return skin
    end
    C.ButtonFeedback(ctx, button, skin, text, variant)
    local focus = C.FocusOutline(ctx, button,"Controls/"..key)
    local marker = C.Fill(ctx, button, "frameAccent", .9, "OVERLAY")
    marker:ClearAllPoints(); marker:SetPoint("LEFT", 4, 0); marker:SetSize(2, math.max(8,height-12)); marker:Hide()
    skin.legacyMarker=marker
    function skin:SetSelected(on) marker:SetShown(on == true) end
    function skin:SetFocused(on) focus(on == true) end
    button:HookScript("OnHide", function() focus(false) end)
    button.quietForgedButton = skin
    if variant=="nav" then marker:Hide();C.BindNavigation(ctx,button,skin,text) end
    return skin
end
function Q.Navigation(button,options)
    options=options or {}
    local skin=Q.Button(button,"nav")
    if skin.legacyMarker then skin.legacyMarker:Hide() end
    C.BindNavigation(Q.Context(button),button,skin,options.text or Label(button))
    function button:SetSelected(on) skin:SetSelected(on) end
    return skin
end
Q.Nav=Q.Navigation
function Q.Tab(button)
    local skin=button.quietForgedButton or Q.Button(button,"tab")
    if skin.legacyMarker then skin.legacyMarker:Hide() end
    C.BindChoiceButton(Q.Context(button),button,Label(button),{surface=skin,tabs=true})
    skin:SetArt("Controls/button_neutral")
    function button:SetSelected(on) skin:SetSelected(on) end
    function button:SetOn(on) self:SetSelected(on) end
    return skin
end
function Q.Input(field)
    if field.quietForgedField then return field.quietForgedField end
    local ctx = Q.Context(field)
    local skin = C.Slice(ctx, field, "Controls/text_field", math.max(20,field:GetHeight()))
    Q.Font(field,"body")
    C.BindInputFocus(ctx,field,skin)
    function field:ReviewDetails() return C.InputDetails(self) end
    field.quietForgedField = skin
    return skin
end
Q.Field = Q.Input
function Q.Row(row, options) return C.RowState(Q.Context(row),row,options) end

function Q.ScrollRail(slider)
    if not slider or slider.quietForgedRail then return slider and slider.quietForgedRail end
    local ctx=Q.Context(slider)
    local track=C.VerticalSlices(ctx,slider,slider,"scrollbar_track",math.max(8,slider:GetWidth()),"BACKGROUND")
    local thumb=slider.GetThumbTexture and slider:GetThumbTexture()
    if thumb then
        thumb:SetColorTexture(0,0,0,0)
        thumb:SetSize(math.max(8,slider:GetWidth()),math.max(28,thumb:GetHeight()))
        local top,middle,bottom=C.VerticalSlices(ctx,slider,thumb,"scrollbar_thumb",math.max(8,slider:GetWidth()),"OVERLAY")
        local function Tint(n) for _,part in ipairs({top,middle,bottom}) do part:SetVertexColor(n,n,n) end end
        Tint(.9)
        slider:HookScript("OnEnter",function() Tint(1) end)
        slider:HookScript("OnLeave",function() Tint(.9) end)
        slider:HookScript("OnMouseDown",function() Tint(.82) end)
        slider:HookScript("OnMouseUp",function() Tint(.9) end)
    end
    slider.quietForgedRail=track
    return track
end
function Q.Scroll(scroll, options)
    if options and options.shared then
        if scroll.quietForgedSharedScroll then return scroll end
        local legacy=scroll.ScrollBar or scroll.scrollBar or scroll.bar
        if legacy then
            legacy:Hide(); legacy:EnableMouse(false)
            for _,key in ipairs({"ScrollUpButton","ScrollDownButton","UpButton","DownButton"}) do
                local button=legacy[key]
                if type(button)=="table" or type(button)=="userdata" then button:Hide(); button:EnableMouse(false) end
            end
            -- Some native templates try to show their named rail on range changes.
            -- Keep the retained native object inert while the shared rail owns input.
            legacy:HookScript("OnShow",function(self) self:Hide() end)
        end
        local geometry=D.Tokens.geometry
        local bar=C.Scrollbar(Q.Context(scroll),scroll,function(value) scroll:SetVerticalScroll(value) end,1,geometry.tableRowHeight)
        bar.quietForgedRail=true
        bar:SetPoint("TOPLEFT",scroll,"TOPRIGHT",1,0)
        bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",1,0)
        -- Native vertical-scroll callbacks update arrow enabled state. Keep
        -- references to the already hidden, mouse-disabled native children.
        if legacy then
            bar.scrollStep=legacy.scrollStep
            local name=legacy.GetName and legacy:GetName()
            bar.ScrollUpButton=legacy.ScrollUpButton or legacy.UpButton or (type(name)=="string" and _G[name.."ScrollUpButton"])
            bar.ScrollDownButton=legacy.ScrollDownButton or legacy.DownButton or (type(name)=="string" and _G[name.."ScrollDownButton"])
        end
        scroll.ScrollBar=bar
        local function Range()
            local height=math.max(0,scroll:GetHeight())
            bar:SetMetrics(height+math.max(0,scroll:GetVerticalScrollRange()),height,scroll:GetVerticalScroll())
        end
        scroll:SetScript("OnScrollRangeChanged",Range)
        scroll:HookScript("OnVerticalScroll",function(_,value) bar:SetPosition(value) end)
        scroll:HookScript("OnSizeChanged",Range)
        scroll:HookScript("OnShow",Range)
        scroll:EnableMouseWheel(true)
        if not scroll:GetScript("OnMouseWheel") then scroll:SetScript("OnMouseWheel",function(_,delta) bar:MoveBy(-delta*geometry.tableRowHeight) end) end
        scroll.quietForgedSharedScroll=true
        scroll.quietForgedLegacyRail=legacy
        Range()
        return scroll
    end
    Q.ScrollRail(scroll.ScrollBar or scroll.scrollBar or scroll.bar)
    return scroll
end

-- Domain adapters supply values and hierarchy; gallery renderer owns presentation.
function Q.Dropdown(parent,width,choices,current,choose,options)
    options=options or {}
    local function Entries()
        local out={}
        local function Add(source,depth)
            for _,entry in ipairs(source or {}) do
                if type(entry)~="table" then entry={entry,entry} end
                local icon=options.art and (entry.icon or entry[3]) or entry.icon
                if type(icon)=="string" then
                    local kind,name=icon:match("^(%a+):(.+)$")
                    if kind=="npc" then icon=R.PATH..[[media\npcs\]]..name.."-small"
                    elseif kind=="auction" then icon=R.PATH..[[media\auction\categories\]]..name.."-small"
                    elseif R.Icons and R.Icons.Get(icon) then icon=R.Icons.Path(icon,24) end
                end
                local color=entry.color
                if options.color then local r,g,b=options.color(entry);if r then color={r,g,b} end end
                local value=entry.value;if value==nil then value=entry[1];if value==nil then value=entry.label end end
                out[#out+1]={value=value,label=entry.label or entry[2] or tostring(entry[1]),
                    icon=icon,illustrated=icon~=nil,color=color,disabled=entry.disabled,depth=entry.depth or entry[4] or depth or 0}
                if entry.children then Add(entry.children,(depth or 0)+1) end
            end
        end
        Add(type(choices)=="function" and choices() or choices,0)
        return out
    end
    local config={searchable=options.search or options.searchable,maxRows=options.maxRows or 8,maxEntries=options.maxEntries or 256,
        menuWidth=options.width,showIcon=options.art==true,multiple=options.multiple,placeholder=options.placeholder,current=current}
    local b=C.Dropdown(options.context or Q.Context(parent),parent,width,Entries,current and current() or nil,choose,config)
    b.opts,b.current,b.choose=options,current,choose
    b:Refresh()
    return b
end
