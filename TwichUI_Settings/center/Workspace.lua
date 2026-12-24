-- Reusable, task-oriented workspaces. Each feature supplies its own composition
-- and choice of controls; SettingsKit remains the authority for individual values.
local R=TwichUI
local S,K,C=R.SettingsCenter,R.SettingsKit,R.DesignComponents
local U=S.Components
local kinds={checkbox=true,dropdown=true,slider=true,swatch=true,button=true,status=true,link=true}

local function Resolve(page,selectors,used)
    local out={}
    local function Add(row,config)
        if row and row.page==page.key and kinds[row.kind] and not used[row.id] then
            used[row.id]=true; out[#out+1]={row=row,options=config}
        end
    end
    if type(selectors)=="function" then selectors={selectors} end
    for _,selector in ipairs(selectors or {}) do
        if type(selector)=="function" then
            for _,row in ipairs(page.rows) do if selector(row) then Add(row) end end
        elseif type(selector)=="string" and selector:sub(1,1)=="~" then
            local query=selector:sub(2):lower()
            local prefix=query:sub(1,1)=="^" and query:sub(2) or nil
            for _,row in ipairs(page.rows) do
                local text=(row.id.." "..(row.section and row.section:GetName() or "").." "..(row:GetName() or "")):lower()
                if (prefix and row.id:lower():sub(1,#prefix)==prefix) or (not prefix and text:find(query,1,true)) then Add(row) end
            end
        elseif type(selector)=="table" then Add(K.rowsById[selector.id or selector[1]],selector)
        else Add(K.rowsById[selector]) end
    end
    return out
end

local function Group(w,title,description,entries,width)
    local panel=U.Panel(w,0,0,width,1)
    local heading=U.Section(panel,title,15,10,width-30)
    U.Place(C.Divider(w.ctx,panel),panel,15,36,width-30,1)
    local intro=description and U.Text(panel,description,"supporting",15,43,width-30)
    local cells={}
    local columns=width>=800 and 2 or 1
    local fieldWidth=math.floor((width-30-(columns-1)*18)/columns)
    for _,entry in ipairs(entries) do
        local row=entry.row; local options={}
        for k,v in pairs(entry.options or {}) do options[k]=v end
        local field,height=U.Field(panel,row.id,15,0,fieldWidth,options)
        if field then
            cells[#cells+1]={field=field,height=height,row=row}
            if row.section and not w.focus[row.section.id] then w.focus[row.section.id]=panel end
        end
    end
    local function Layout()
        local y=intro and (43+math.max(18,intro:GetStringHeight() or 18)+10) or 47
        local column, height=0,0
        for _,cell in ipairs(cells) do
            local visible=cell.row:Shown()
            cell.field:SetShown(visible)
            if visible then
                U.Place(cell.field,panel,15+column*(fieldWidth+18),y,fieldWidth)
                column=column+1; height=math.max(height,cell.height)
                if column==columns then y=y+height+6; column,height=0,0 end
            end
        end
        if column>0 then y=y+height+6 end
        panel:SetHeight(y+9)
        return y+9
    end
    return {frame=panel,layout=Layout,heading=heading,cells=cells}
end

-- A collection is built independently by a feature, with its real controller.
-- A preview is a private sample adapter, never a live/protected frame.
function U.Workspace(w,spec)
    spec=spec or {}; local page=assert(K.pages[w.page]); local width=w.width
    if not spec.append then w.hasWorkspace=true else w.appendedDetails=true end
    local used,groups={},{}
    if spec.append then
        for id in pairs(w.focus) do used[id]=true end
        for _,id in ipairs(spec.exclude or {}) do used[id]=true end
    end
    -- rows a custom collection draws itself
    for _,id in ipairs(spec.claimed and spec.claimed() or {}) do used[id]=true end
    local quick=Resolve(page,spec.quick,used)
    for _,group in ipairs(spec.groups or {}) do
        local rows=Resolve(page,group.rows,used)
        if #rows>0 then groups[#groups+1]={title=group.title or "Configuration",description=group.description,entries=rows} end
    end
    local remainder=Resolve(page,{function() return true end},used)
    if spec.append and #remainder==0 and not spec.fallback then return end
    local yTop=spec.append and w:GetHeight()+12 or 0
    if spec.intro and spec.intro~="" then
        U.Text(w,spec.intro,"body",0,0,width-20); yTop=42
    end
    local children=page.children or {}
    -- a feature with workspaces already shows its pages in the selector above
    if #children>0 and not spec.append and not S.WorkspaceOf(page.key) then
        local x,y=0,yTop
        for _,child in ipairs(children) do
            local route=child.key; local button=U.Button(w,child.nav or child.name,x,y,180,function() U.Go(route) end,"secondary",34)
            local bw=math.min(width,math.max(145,button:PreferredWidth(145)))
            if x+bw>width then x=0; y=y+40 end
            U.Place(button,w,x,y,bw,34); x=x+bw+8
        end
        yTop=y+46
    end
    local quickGroup,previewPanel,collection
    local gap=14; local half=math.floor((width-gap)/2)
    local previewHeight=spec.previewHeight or 220
    if #quick>0 then quickGroup=Group(w,spec.quickTitle or "Settings",nil,quick,spec.preview and half or width) end
    if spec.preview then
        local pw=quickGroup and width-half-gap or width
        previewPanel=U.Panel(w,0,0,pw,previewHeight)
        U.Section(previewPanel,spec.previewTitle or "Preview",15,13,pw-30)
        local sample=U.Panel(previewPanel,14,47,pw-28,previewHeight-60,"worked_iron")
        spec.preview(sample,pw-28,previewHeight-60,w)
    end
    if spec.collection then
        collection=C.Frame(w.ctx,"Frame",w); collection:SetWidth(width); collection:SetHeight(1)
        local height=spec.collection(collection,width,w)
        if type(height)=="number" then collection:SetHeight(height) end
    end
    for _,group in ipairs(groups) do
        group.view=Group(w,group.title,group.description,group.entries,half)
    end
    local detailButton,detailGroups,detailOpen=nil,{},false
    local function BuildDetail()
        if #detailGroups>0 or #remainder==0 then return end
        -- A single responsive detailed area, with task headings and bounded
        -- columns. This is derived from the remaining independent row metadata.
        local buckets,order={},{}
        for _,entry in ipairs(remainder) do
            local name=entry.row.section and entry.row.section:GetName() or "Additional controls"
            name=tostring(name or "Additional controls"):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            if not buckets[name] then buckets[name]={}; order[#order+1]=name end
            buckets[name][#buckets[name]+1]=entry
        end
        for _,name in ipairs(order) do detailGroups[#detailGroups+1]={view=Group(w,name,nil,buckets[name],half)} end
    end
    local legacyButton
    local function Layout()
        local y=yTop
        if quickGroup or previewPanel then
            local qh=quickGroup and quickGroup.layout() or 0
            if quickGroup then U.Place(quickGroup.frame,w,0,y) end
            if previewPanel then U.Place(previewPanel,w,quickGroup and half+gap or 0,y) end
            y=y+math.max(qh,previewPanel and previewHeight or 0)+gap
        end
        if collection then U.Place(collection,w,0,y); y=y+collection:GetHeight()+gap end
        local function LayPairs(list)
            local left,right=y,y
            for _,group in ipairs(list) do
                local panel=group.view; local h=panel.layout()
                if left<=right then U.Place(panel.frame,w,0,left); left=left+h+gap
                else U.Place(panel.frame,w,half+gap,right); right=right+h+gap end
            end
            y=math.max(left,right)
        end
        LayPairs(groups)
        if detailButton then
            local label=spec.detailLabel or "Detailed settings"
            U.Place(detailButton,w,0,y,spec.detailWidth or width,35); detailButton:SetLabel(detailOpen and "‹ "..label or label.." ›")
            y=y+47
            for _,group in ipairs(detailGroups) do group.view.frame:SetShown(detailOpen) end
            if detailOpen then LayPairs(detailGroups) end
        elseif detailOpen then LayPairs(detailGroups) end
        if legacyButton then
            local visible=not spec.fallbackInDetails or detailOpen
            legacyButton:SetShown(visible)
            if visible then U.Place(legacyButton,w,0,y,width,34); y=y+46 end
        end
        w:SetHeight(math.max(80,y+6))
    end
    if #remainder>0 and (#remainder<=6 or spec.detailsInline) then
        detailOpen=true; BuildDetail()
    elseif #remainder>0 then
        detailButton=U.Button(w,"Detailed settings ›",0,0,width,function()
            detailOpen=not detailOpen
            if detailOpen then BuildDetail() end
            Layout()
        end,"secondary",35)
    end
    if spec.fallback or (page.def.host and spec.fallback~=false and not spec.append) then
        local label=spec.fallback or "Additional editor in previous settings"
        if not spec.fallbackInDetails and not label:lower():find("previous settings",1,true) then label=label.." · Previous settings" end
        legacyButton=U.Button(w,label.." ›",0,0,width,function() U.Legacy(page.key) end,"secondary",34)
    end
    local oldSelect=w.selectRow
    w.selectRow=function(id)
        if oldSelect then oldSelect(id) end
        if not detailOpen or not w.focus[id] then
            for _,entry in ipairs(remainder) do if entry.row.id==id or (entry.row.section and entry.row.section.id==id) then detailOpen=true; BuildDetail(); Layout(); break end end
        end
    end
    w.review=w.review or {}
    if #remainder>0 then w.review.details=function() detailOpen=true; BuildDetail(); Layout(); return true end end
    U.OnRefresh(w,Layout); Layout()
end

function U.AppendDetails(w,spec)
    spec=spec or {}; spec.append=true; U.Workspace(w,spec)
end
