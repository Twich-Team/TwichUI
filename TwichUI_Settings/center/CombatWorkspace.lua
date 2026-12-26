-- Persistent gameplay preview and task-specific configuration sections. Each
-- feature supplies its actual controller-backed fields and private sample.
local R = TwichUI
local S,K,C = R.SettingsCenter,R.SettingsKit,R.DesignComponents
local U = S.Components
local kinds={checkbox=true,dropdown=true,slider=true,swatch=true,button=true,status=true,link=true}

function U.CombatWorkspace(w,spec)
    w.hasWorkspace=true
    w.contextualSettings=true
    local master=({healerWatch="healerWatch",buffBack="buffBack",classBars="classBars",barGlows="barGlows",executeRange="executeRange",echoesOfFaith="echoesOfFaith",auraweave="auraweave",timeflow="timeflow"})[w.page]
    -- Only saved configuration proxies may be edited while their feature is
    -- off. Preserve special gating, active group selection, placement and
    -- all button/secure actions. No switch is changed by this allowance.
    w.allowInactiveConfig=function(row)
        local setting=row:GetSetting()
        if not master or R:Enabled(master) or not setting or setting.kind~="proxy" or row.why or InCombatLockdown() or not R.Profiles.Available() then return false end
        local id=row.id
        return id~="healerWatchHealer" and id~="buffBackUnlockMode"
            and id~="echoesSlotDisplay" and id~="echoesNativeDisplay"
    end
    local ctx,width=w.ctx,w.width
    local height=spec.height or 654
    local previewWidth=spec.preview and math.min(width-430,spec.previewWidth or 402) or 0
    local left=width-(previewWidth>0 and previewWidth+18 or 0)
    -- section.full: that tab takes the whole page, and the sample beside the other tabs steps aside for it
    local hasFull=false
    for _,section in ipairs(spec.tabs) do hasFull=hasFull or section.full==true end
    local function Width(tab) return tab.full and width or left end
    local fieldWidth=left-24
    local groupWidth=math.min(fieldWidth,spec.maxFieldWidth or (previewWidth>0 and fieldWidth or 840))
    local tabs,byRow,assigned,choices={},{},{},{}
    local groupByRow={}
    local side -- the sample beside the tabs; a design canvas takes its room
    local active,strip,focused,focusClear
    local scroll,content=C.Scroll(ctx,w)
    local function ScrollField(frame)
        if not frame or not frame:IsVisible() then return end
        local owner=frame
        while owner and owner~=content and owner~=w do owner=owner:GetParent() end
        if owner~=content then return end
        scroll:RefreshLayout()
        local top,target=content:GetTop(),frame:GetTop()
        if top and target then
            local y=top-target
            local pos=scroll:GetVerticalScroll()
            if y<pos or y+frame:GetHeight()>pos+scroll:GetHeight() then
                scroll:SetVerticalScroll(math.max(0,math.min(content:GetHeight()-scroll:GetHeight(),y-12)))
            end
        end
    end
    w.RevealSetting=function(_,frame) ScrollField(frame) end
    local pages=spec.pages or {w.page}
    local function Resolve(selectors)
        local out={}
        local function Add(row,options)
            if not row or not kinds[row.kind] or assigned[row.id] then return end
            assigned[row.id]=true
            out[#out+1]={row=row,options=options}
        end
        for _,selector in ipairs(selectors or {}) do
            if type(selector)=="function" or type(selector)=="string" and selector:sub(1,1)=="~" then
                local query=type(selector)=="string" and selector:sub(2):lower()
                for _,key in ipairs(pages) do
                    for _,row in ipairs(K.pages[key] and K.pages[key].rows or {}) do
                        local match=type(selector)=="function" and selector(row) or query and (query:sub(1,1)=="^" and row.id:lower():sub(1,#query-1)==query:sub(2) or query:sub(1,1)~="^" and (row.id.." "..row:GetName()):lower():find(query,1,true))
                        if match then Add(row) end
                    end
                end
            elseif type(selector)=="table" then Add(K.rowsById[selector.id or selector[1]],selector)
            else Add(K.rowsById[selector]) end
        end
        return out
    end
    local function Layout()
        if not active then return end
        local tab=tabs[active]
        local y=0
        if tab.custom and tab.buildFirst then U.Place(tab.custom,tab.body,0,y,fieldWidth);y=y+tab.custom:GetHeight()+12 end
        for _,group in ipairs(tab.groups) do
            local start=y
            group.title:SetShown(true); U.Place(group.title,tab.body,0,y,groupWidth)
            y=y+30
            if group.description then group.description:SetShown(not group.closed) end
            if group.description and not group.closed then
                U.Place(group.description,tab.body,0,y,groupWidth)
                y=y+math.max(18,group.description:GetStringHeight())+6
            end
            group.rule:SetShown(not group.closed)
            if not group.closed then U.Place(group.rule,tab.body,0,y,groupWidth,1);y=y+10 end
            local show=false
            for _,cell in ipairs(group.fields) do
                local visible=cell.row:Shown()
                cell.frame:SetShown(visible and not group.closed)
                if visible then
                    show=true
                    if not group.closed then U.Place(cell.frame,tab.body,0,y,groupWidth);y=y+cell.height+7 end
                end
            end
            if show then
                if group.after then
                    group.after:SetShown(not group.closed)
                    if not group.closed then U.Place(group.after,tab.body,0,y,groupWidth);y=y+group.after:GetHeight() end
                end
                y=y+14
            else group.title:Hide();group.rule:Hide();if group.description then group.description:Hide() end;if group.after then group.after:Hide() end;y=start end
        end
        if tab.custom and not tab.buildFirst then U.Place(tab.custom,tab.body,0,y,tab.full and width-24 or fieldWidth); y=y+tab.custom:GetHeight()+12 end
        tab.body:SetHeight(math.max(1,y))
        content:SetHeight(math.max(1,y));scroll:RequestLayout()
    end
    local function Select(key)
        local tab=tabs[key]
        if not tab then return false end
        if side then
            local shown=not tab.canvas and not tab.full
            side.pane:SetShown(shown);side.rule:SetShown(shown)
        end
        scroll:SetShown(not tab.canvas)
        for _,other in pairs(tabs) do if other.canvas then other.canvas:SetShown(other==tab) end end
        local changed=active~=key
        if hasFull then
            U.Place(scroll,w,0,strip:GetHeight()+12,Width(tab)-20,height-strip:GetHeight()-12)
            content:SetWidth(Width(tab)-20)
        end
        if active~=key then
            if focusClear then focusClear();focusClear=nil end
            if active then tabs[active].body:Hide() end
            active=key;w.currentCombatTab=key;w.combatActiveTab=key
            tab.body:Show();scroll:SetVerticalScroll(0)
        end
        if strip then strip:SetValue(key) end
        Layout()
        if changed and w.OnPreviewTabChanged then w:OnPreviewTabChanged(key) end
        if changed and w:IsVisible() and S.ReflowText then S.ReflowText() end
        return true
    end
    -- Rows drawn as buttons under the sample instead of in a tab.
    for _,action in ipairs(spec.actions or {}) do assigned[action.id]=true end
    local sections={unpack(spec.tabs)}
    if master then
        local order={overview=1,general=1,abilities=1.5,display=1,range=1,appearance=2,messenger=2.05,border=2.1,overrides=2.2,behavior=3,replies=3,conditions=3,effects=3,player=3.2,spells=3.5,visibility=4,layout=5,tracker=5,bars=5}
        local original={};for i,section in ipairs(sections) do original[section]=i end
        table.sort(sections,function(a,b)
            local left,right=order[a.key] or 10,order[b.key] or 10
            if left==right then return original[a]<original[b] end
            return left<right
        end)
    end
    for _,section in ipairs(sections) do
        local tab={groups={},body=C.Frame(ctx,"Frame",content),buildFirst=section.buildFirst,full=section.full}
        local tabWidth=section.full and width-24 or fieldWidth
        U.Place(tab.body,content,0,0,tabWidth,1);tab.body:Hide()
        local label=(section.key=="general" or section.key=="display") and master and "Overview" or section.label
        tabs[section.key]=tab;choices[#choices+1]={value=section.key,label=label}
        for _,group in ipairs(section.groups or {}) do
            local view={fields={},closed=group.collapsed,rule=C.Divider(ctx,tab.body)}
            if group.collapsed then
                view.title=C.Disclosure(ctx,tab.body,groupWidth,group.title,false,function(open)
                    view.closed=not open
                    Layout()
                end)
            else
                view.title=U.Section(tab.body,group.title,0,0,groupWidth)
            end
            if group.description then view.description=U.Text(tab.body,group.description,"caption",0,0,groupWidth) end
            for _,entry in ipairs(Resolve(group.rows)) do
                local field,h=U.Field(tab.body,entry.row.id,0,0,groupWidth,entry.options)
                if field then
                    view.fields[#view.fields+1]={frame=field,height=h,row=entry.row}
                    byRow[entry.row.id]=section.key
                    groupByRow[entry.row.id]=view
                    if entry.row.section and not byRow[entry.row.section.id] then
                        byRow[entry.row.section.id]=section.key;w.focus[entry.row.section.id]=field
                    end
                end
            end
            if group.after then
                view.after=C.Frame(ctx,"Frame",tab.body);view.after:SetSize(groupWidth,1)
                view.after:SetHeight(group.after(view.after,groupWidth,w))
            end
            tab.groups[#tab.groups+1]=view
        end
        if section.build then
            tab.custom=C.Frame(ctx,"Frame",tab.body);tab.custom:SetSize(tabWidth,1)
            local h=section.build(tab.custom,tabWidth,w)
            if type(h)=="number" then tab.custom:SetHeight(h) end
            tab.custom:HookScript("OnSizeChanged",function() if active==section.key then Layout() end end)
        end
        for _,id in ipairs(section.ids or {}) do byRow[id]=section.key;assigned[id]=true end
        -- section.canvas(pane, height) builds a full-width design canvas (S.VisualEditor) on its own pane
        if section.canvas then tab.design=section.canvas end
    end
    -- Settings chosen outside the tabs: a row that only opens another of the feature's workspaces is the selector
    -- above, and a page's preview may offer a choice itself (w.reached). Both can still be found by search.
    if spec.selector then
        w.reached=w.reached or {}
        for _,id in ipairs(spec.selector) do w.reached[id]=true end
    end
    function w:SelectCombatTab(key) return Select(key) end
    w.selectRow=function(id)
        local key=byRow[id]
        if key and tabs[key].canvas then
            Select(key)
            return tabs[key].canvas.selectRow(id) and true or false
        end
        if not key and w.focus[id] then
            local frame=w.focus[id]
            while frame and frame~=w do
                for name,tab in pairs(tabs) do if frame==tab.body then key=name;break end end
                if key then break end
                frame=frame:GetParent()
            end
        end
        if key then
            local group=groupByRow[id]
            if group and group.closed then
                group.closed=false
                group.title:SetExpanded(true)
            end
            Select(key)
            if w.OnPreviewSettingFocus then w:OnPreviewSettingFocus(id) end
        end
        return key~=nil or (w.reached~=nil and w.reached[id]~=nil)
    end
    function w:FocusSetting(id)
        if not self.selectRow(id) then return false end
        -- on a design canvas the selection is the highlight; an outline would be drawn across the canvas
        if active and tabs[active].canvas then return true end
        local frame=self.focus[id]
        if not frame or not frame:IsVisible() then return false end
        ScrollField(frame)
        if focusClear then focusClear() end
        local control=frame.control or frame
        if control.SetFocused then control:SetFocused(true);focusClear=function() control:SetFocused(false) end
        else
            local paint=frame.combatFocus or C.FocusOutline(ctx,frame,"Controls/button_neutral")
            frame.combatFocus=paint;paint(true);focusClear=function() paint(false) end
        end
        focused=id;return true
    end
    local default=spec.defaultTab or choices[1].value
    strip=C.Tabs(ctx,w,(hasFull and width or left)-(spec.tabInset or 0),choices,default,Select)
    U.Place(strip,w,0,0)
    local top=strip:GetHeight()+12
    for key,tab in pairs(tabs) do
        if tab.design then
            local pane=C.Frame(ctx,"Frame",w)
            pane.ctx,pane.width,pane.page,pane.focus,pane.review=ctx,width,w.page,{},{}
            pane.refreshers=w.refreshers
            U.Place(pane,w,0,top,width,height-top)
            tab.design(pane,height-top)
            tab.canvas=pane
            pane:Hide()
            for id in pairs(pane.canvasRows or {}) do byRow[id]=key;assigned[id]=true;w.focus[id]=pane.focus[id] or pane end
        end
    end
    U.Place(scroll,w,0,top,left-20,height-top)
    content:SetWidth(left-20)
    -- In the client a page opened straight from a capture has had its scroll area, and everything in it, left
    -- without a screen position although the page had one: it drew as an empty panel. Anchoring it again on the
    -- next frame asks the client to lay it out; what was found is kept for the review report.
    local function Unplaced() return w:IsVisible() and w:GetRect() and not scroll:GetRect() end
    local function Repair(attempt)
        if not Unplaced() then return end
        local points=scroll:GetNumPoints()
        U.Place(scroll,w,0,top,left-20,height-top)
        scroll:SetScrollChild(content)
        scroll:RequestLayout()
        w.layoutRepair=("try %d, %d points, now %s"):format(attempt,points,scroll:GetRect() and "placed" or "none")
        if attempt<3 and Unplaced() then C_Timer.After(0.1,function() Repair(attempt+1) end) end
    end
    w:HookScript("OnShow",function() C_Timer.After(0,function() Repair(1) end) end)
    if spec.preview then
        local rule=C.Divider(ctx,w);U.Place(rule,w,left+1,0,1,height)
        -- beside a full-width tab the tabs run across the page, so the sample starts under them
        local paneTop=hasFull and top or 0
        if hasFull then U.Place(rule,w,left+1,paneTop,1,height-paneTop) end
        local pane=C.Frame(ctx,"Frame",w);U.Place(pane,w,left+18,paneTop,previewWidth,height-paneTop)
        side={pane=pane,rule=rule}
        U.Section(pane,spec.previewTitle or "Gameplay preview",0,6,previewWidth)
        local sample=C.Frame(ctx,"Frame",pane)
        U.Place(sample,pane,0,40,previewWidth,math.min(height-paneTop-40,spec.previewHeight or height-40))
        spec.preview(sample,previewWidth,sample:GetHeight(),w)
        local shown={}
        for _,action in ipairs(spec.actions or {}) do
            local row=K.rowsById[action.id]
            if row and row.kind=="button" then shown[#shown+1]={row=row,label=action.label,id=action.id} end
        end
        local each=#shown>0 and math.floor((previewWidth-8*(#shown-1))/#shown)
        for i,entry in ipairs(shown) do
            local function Label() return type(entry.label)=="function" and entry.label() or entry.label end
            local b=U.Button(pane,Label(),(i-1)*(each+8),sample:GetHeight()+50,each,function()
                if entry.row:Enabled() then entry.row.click();w:Refresh() end
            end,"secondary",30)
            C.Tooltip(ctx,b,{title=entry.row:GetName(),text=entry.row:GetTooltip()})
            w.focus[entry.id]=b
            U.OnRefresh(pane,function() b:SetLabel(Label());b:SetEnabled(entry.row:Enabled()) end)
        end
    end
    -- the selector is built after the page, so the rows find their frame when the page refreshes
    U.OnRefresh(w,function()
        for id,frame in pairs(w.reached or {}) do w.focus[id]=type(frame)=="table" and frame or S.workspaceBar end
    end)
    w.review.combatTab=function(key) return Select(key) end
    w.review.compact=function() return S.ReviewForesight1080() end
    w.review.selectInspector=function(key) return Select(type(key)=="number" and choices[key] and choices[key].value or key) end
    function w:CombatReviewDetails()
        local missing={}
        for _,pageKey in ipairs(pages) do
            for _,row in ipairs(K.pages[pageKey] and K.pages[pageKey].rows or {}) do
                local elsewhere=S.movedSettings and S.movedSettings[row.id] and S.movedSettings[row.id]~=w.page
                if kinds[row.kind] and not assigned[row.id] and not self.focus[row.id] and not (self.reached and self.reached[row.id]) and not elsewhere then missing[#missing+1]=row.id end
            end
        end
        local count=0;for _ in pairs(assigned) do count=count+1 end
        return {tab=active,focused=focused,focusedVisible=focused and self.focus[focused] and C.InScrollViewport(self.focus[focused],true),unmapped=table.concat(missing,";"),mapped=count,tabs=#choices}
    end
    w:HookScript("OnHide",function() if focusClear then focusClear();focusClear=nil end end)
    U.OnRefresh(w,Layout);Select(default);w:SetHeight(height)
    return w
end

U.ConfigurationWorkspace=U.CombatWorkspace
