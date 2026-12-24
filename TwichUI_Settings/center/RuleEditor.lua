-- The one rule editor interface, promoted from the owner-approved Foresight workspace.
-- Foresight, Junk marking, Loot roll rules, Magic Inventory and Hazard alerts all draw with these parts and
-- supply an adapter (condition types, actions, validation, storage, simulation). Chat filters use the shelf and
-- header alone. The condition tree is RuleConditions.lua. Nothing here reads or writes a feature's saved data.
-- The contract is docs/design-system/shared-api.md, "Shared rule editor".
local R=TwichUI
local S,C=R.SettingsCenter,R.DesignComponents
local U=S.Components
local E={}
U.RuleEditor=E

E.SWITCH_W,E.SWITCH_H=48,24
local QUESTION=134400

---------------------------------------------------------------------------
-- Small shared parts
---------------------------------------------------------------------------
function E.Owner(frame)
    while frame and not frame.centerWorkspace do frame=frame:GetParent() end
    return frame
end
function E.Context(parent)
    local w=E.Owner(parent)
    return w and w.ctx or R.QuietForged.Context(parent)
end
function E.Safe(value) return (tostring(value or ""):gsub("[%c]"," "):gsub("|","||")) end
function E.Say(ok,why)
    if ok then return ok end
    R.Print("%s",tostring(why or "This change was refused by the rule."))
    return ok
end
-- Buttons size to their label so no action is ever clipped.
function E.Fit(button,minimum)
    local width=math.max(minimum or 0,button.PreferredWidth and button:PreferredWidth() or 0)
    button:SetWidth(width)
    return width
end
-- The canonical enabled switch: one size everywhere, no On/Off words, state explained by its tooltip.
function E.Switch(parent,ctx,changed,tip)
    local switch=C.Check(ctx,parent,"",false,changed,true,{compact=true,externalState=true,width=E.SWITCH_W,height=E.SWITCH_H})
    if tip then
        C.Tooltip(ctx,switch,{title=function() return switch:GetValue() and tip.on or tip.off end,text=tip.text,
            secondary=tip.secondary})
    end
    return switch
end
local VERDICT={success="Example meets this",failure="Example does not meet this",unknown="Cannot be decided for the example"}
-- Check, cross or unknown for a sample evaluation. It never says whether a rule is enabled.
function E.Verdict(parent,ctx,size)
    local f=C.Frame(ctx,"Frame",parent);f:SetSize(size or 18,size or 18);f:EnableMouse(true)
    local icon=C.StatusIcon(ctx,f,"unknown",size or 18);icon:SetPoint("CENTER")
    local state,detail="unknown",nil
    C.Tooltip(ctx,f,{title=function() return VERDICT[state] or VERDICT.unknown end,text=function() return detail end,
        secondary="An evaluation of example data, separate from whether the rule is enabled."})
    function f:SetVerdict(nextState,text)
        state=VERDICT[nextState] and nextState or "unknown";detail=text
        icon:SetStatus(state)
    end
    function f:GetVerdict() return state end
    return f
end
-- A picture addressed by path or file id, reset from any earlier atlas coordinates or tint.
function E.Texture(texture,path,size)
    texture:SetTexture(path or QUESTION);texture:SetTexCoord(0,1,0,1);texture:SetVertexColor(1,1,1,1);texture:SetSize(size,size)
end
-- A rule's picture: its chosen artwork, else the automatic icon.
function E.Artwork(texture,ref,size,automatic)
    if ref and R.Artwork and R.Artwork.Draw(texture,ref,size) then return end
    if type(automatic)=="function" then automatic(texture,size) else E.Texture(texture,automatic,size) end
end
-- Opens the existing artwork selector for a rule. spec: key(), selection(), current(), apply(ref), automatic, name.
function E.OpenArtwork(w,spec)
    if S.reviewPrivacy or not R.SettingsArtworkPicker then return false end
    local key,generation=spec.key(),R.Profiles.Generation()
    local function Current() return generation==R.Profiles.Generation() and w:IsVisible() and spec.key()==key and spec.current()==true end
    if key==nil or not Current() then return false end
    return R.SettingsArtworkPicker.Open(w,{key=key,selection=spec.selection(),subtitle="Choose an icon for this rule.",
        automatic={label="Use automatic icon",name="Automatic rule icon",Draw=function(texture,size) E.Artwork(texture,nil,size,spec.automatic()) end},
        IsCurrent=Current,
        OnApply=function(ref)
            if not Current() then return false,"The rule has changed." end
            return spec.apply(ref)
        end})
end
function E.Entity(id)
    if not id then return nil end
    local facts=R.MagicInventory and R.MagicInventory.ItemFacts and R.MagicInventory.ItemFacts(id)
    return {kind="item",id=id,name=facts and facts.name,link=facts and facts.link,
        icon=facts and facts.icon,quality=facts and facts.quality}
end
-- The shared item selector. spec: prompt, onSelect, onClear, validate.
function E.ItemPicker(parent,w,x,y,width,spec)
    local picker=C.EntitySelector(parent,{ctx=w.ctx,kinds={"item"},width=width,prompt=spec.prompt,
        validate=spec.validate,onSelect=spec.onSelect,onClear=spec.onClear})
    U.Place(picker,parent,x,y,width)
    return picker,math.max(30,picker:GetHeight() or 30)
end
-- Item and spell names arrive from the server after they are first asked for. An open editor is drawn again when
-- they do, once per frame, so a summary or a row never stays on a bare number.
function E.WatchData(frame,refresh)
    local pending=false
    for _,event in ipairs({"ITEM_DATA_LOAD_RESULT","SPELL_DATA_LOAD_RESULT"}) do pcall(frame.RegisterEvent,frame,event) end
    frame:HookScript("OnEvent",function()
        if pending or not frame:IsVisible() or not (C_Timer and C_Timer.After) then return end
        pending=true
        C_Timer.After(.2,function() pending=false;if frame:IsVisible() then refresh() end end)
    end)
end
-- Undo and redo sit in one place in every rule editor: at the right of the tab row, on every tab.
E.HISTORY_WIDTH=134
function E.HistoryButtons(parent,width,step,before)
    local function Go(redo) if before then before() end;step(redo) end
    local undo=U.Button(parent,"Undo",width-E.HISTORY_WIDTH,E.HEADER_HEIGHT+2,64,function() Go(false) end,"secondary",30)
    local redo=U.Button(parent,"Redo",width-64,E.HEADER_HEIGHT+2,64,function() Go(true) end,"secondary",30)
    return function(history,shown)
        undo:SetShown(shown~=false);redo:SetShown(shown~=false)
        local _,canUndo,canRedo=history()
        undo:SetEnabled(not S.reviewPrivacy and canUndo==true);redo:SetEnabled(not S.reviewPrivacy and canRedo==true)
    end
end
-- Leaving, or choosing another rule, with an unsaved draft: save, discard or stay.
function E.ConfirmLeave(w,noun,save,discard,action)
    U.Confirm(w,"Save or discard your changes to this "..noun.."?",function() discard();action() end,
        {title="Unsaved changes",accept="Discard",cancel="Keep editing",alt="Save & continue",onAlt=function()
            if save() then action() end
        end})
end

---------------------------------------------------------------------------
-- Models: a draft with history, and a normalized view of any all/any tree
---------------------------------------------------------------------------
local function Copy(value)
    if type(value)~="table" then return value end
    local out={}
    for k,v in pairs(value) do out[k]=Copy(v) end
    return out
end
local function Same(a,b)
    if type(a)~="table" or type(b)~="table" then return a==b end
    for k,v in pairs(a) do if not Same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
E.Copy,E.Same=Copy,Same
function E.Key(path) return table.concat(path or {},".") end
function E.At(path,index) local out={unpack(path)};out[#out+1]=index;return out end
function E.Parent(path) return {unpack(path,1,#path-1)} end

-- One rule being edited. Edit(fn,tag) applies fn to the draft; returning false refuses the change and restores the
-- draft. Consecutive edits with the same tag (typing in one field) are one undo step. Saving is the adapter's job.
function E.Draft()
    local d={}
    local value,base,id,new,tag,generation
    local undo,redo,revision={},{},0
    function d:Open(ruleId,source,isNew)
        id,value,base,new=ruleId,Copy(source),Copy(source),isNew==true
        undo,redo,tag,generation={},{},nil,R.Profiles.Generation();revision=revision+1
    end
    function d:Close() id,value,base,new,tag,undo,redo=nil,nil,nil,nil,nil,{},{};revision=revision+1 end
    function d:Active() return value~=nil end
    function d:Current() return value~=nil and generation==R.Profiles.Generation() end
    function d:Get() return value end
    function d:Baseline() return base end
    function d:Id() return id end
    function d:IsNew() return new==true end
    function d:Revision() return revision end
    function d:History() return value~=nil and (new or not Same(value,base)),#undo>0,#redo>0 end
    function d:Edit(fn,nextTag)
        if not self:Current() then return false,"This rule is no longer open." end
        local before=Copy(value)
        local ok,extra=fn(value)
        if ok==false then value=before;return false,extra end
        if Same(before,value) then return true,extra end
        if not (nextTag and nextTag==tag) then
            undo[#undo+1]=before
            if #undo>50 then table.remove(undo,1) end
        end
        redo,tag,revision={},nextTag,revision+1
        return true,extra
    end
    function d:Step(forward)
        local from,to=undo,redo
        if forward then from,to=redo,undo end
        if not self:Current() or #from==0 then return false end
        to[#to+1]=value;value=table.remove(from);tag=nil;revision=revision+1
        return true
    end
    return d
end

-- view: {id,match,conditions,groups,leaves,counts,raw}; entries: {path,raw,cond|group,children,match,why}.
-- spec: children(node) (nil for a condition), match(node), why(node).
function E.View(root,id,spec)
    local view={id=id,raw=root,match=spec.match(root)=="any" and "any" or "all",groups={},leaves={},counts={conditions=0,groups=0}}
    local function Walk(list,path)
        local out={}
        for i,node in ipairs(list) do
            local entry={path=E.At(path,i),raw=node,why=spec.why and spec.why(node) or nil}
            local children=spec.children(node)
            if children then
                entry.group,entry.match=true,spec.match(node)=="any" and "any" or "all"
                view.groups[#view.groups+1]=entry;view.counts.groups=view.counts.groups+1
                entry.children=Walk(children,entry.path)
            else
                entry.cond=node
                view.leaves[#view.leaves+1]=entry;view.counts.conditions=view.counts.conditions+1
            end
            out[i]=entry
        end
        return out
    end
    view.conditions=Walk(spec.children(root) or {},{})
    return view
end
function E.Node(view,path)
    local list,entry=view and view.conditions,nil
    for _,i in ipairs(path or {}) do
        entry=list and list[i]
        if not entry then return nil end
        list=entry.children
    end
    return entry
end

-- Where a node of a plain tree is now, by identity.
function E.PathOf(root,node,children)
    local function Walk(list,path)
        for i,child in ipairs(list or {}) do
            local at=E.At(path,i)
            if child==node then return at end
            local found=Walk(children(child),at)
            if found then return found end
        end
    end
    return Walk(children(root),{})
end
-- The condition operations for a feature that stores a plain nested tree and edits it in an E.Draft. spec: root(),
-- key (the child list's field), edit(fn) -> ok, extra; limits = {conditions,groups,depth} (the top level is depth 1).
-- Groups are {type="group",match,[key]={...}}. Each operation is refused whole when it would pass a limit.
function E.TreeOps(spec)
    local key,limits=spec.key,spec.limits
    local ops={}
    local function Children(node) return node[key] end
    local function ListAt(root,path)
        local node=root
        for _,i in ipairs(path) do
            node=type(node)=="table" and type(node[key])=="table" and node[key][i]
            if type(node)~="table" or node.type~="group" then return nil end
        end
        return type(node[key])=="table" and node[key] or nil,node
    end
    local function Fits(root)
        local conditions,groups,depth=0,0,1
        local function Walk(list,level)
            depth=math.max(depth,level)
            for _,node in ipairs(list) do
                if node.type=="group" then groups=groups+1;Walk(node[key] or {},level+1) else conditions=conditions+1 end
            end
        end
        Walk(root[key] or {},1)
        if conditions>limits.conditions then return false,("A rule can have up to %d conditions."):format(limits.conditions) end
        if groups>limits.groups then return false,("A rule can have up to %d groups."):format(limits.groups) end
        if depth>limits.depth then return false,("Groups can go %d levels deep."):format(limits.depth) end
        return true
    end
    local GONE="That condition or group is gone."
    -- Changes root in place; the caller restores it when this returns false.
    local function MoveIn(root,path,group,index)
        local source,target=ListAt(root,E.Parent(path)),ListAt(root,group)
        local from=path[#path]
        if not source or not source[from] or not target then return false,GONE end
        if #group>=#path then
            local inside=true
            for i,step in ipairs(path) do if group[i]~=step then inside=false;break end end
            if inside then return false,"A group cannot contain itself." end
        end
        index=index or #target+(source==target and 0 or 1)
        if index<1 or index>#target+(source==target and 0 or 1) then return false,"Invalid destination" end
        local node=table.remove(source,from)
        table.insert(target,index,node)
        local ok,why=Fits(root)
        if not ok then return false,why end
        return true,E.PathOf(root,node,Children)
    end
    local function Insert(path,node,index)
        return spec.edit(function(root)
            local list=ListAt(root,path)
            if not list then return false,GONE end
            index=math.max(1,math.min(#list+1,index or #list+1))
            table.insert(list,index,node)
            local ok,why=Fits(root)
            if not ok then return false,why end
            return true,index
        end)
    end
    function ops.add(path,node,index) return Insert(path,node,index) end
    function ops.addGroup(path)
        local _,parent=ListAt(spec.root(),path)
        if not parent then return false end
        local ok,index=Insert(path,{type="group",match=parent.match=="any" and "all" or "any",[key]={}})
        if ok then return true,E.At(path,index) end
        return false
    end
    function ops.setMatch(path,value)
        return spec.edit(function(root)
            local list,node=ListAt(root,path)
            if not list then return false,GONE end
            node.match=value
            return true
        end)
    end
    function ops.move(path,group,index) return spec.edit(function(root) return MoveIn(root,path,group,index) end) end
    function ops.canMove(path,group,index) return MoveIn(Copy(spec.root()),path,group,index) end
    function ops.canAdd(path)
        local root=Copy(spec.root())
        local list=ListAt(root,path)
        if not list then return false,GONE end
        list[#list+1]={type="condition"}
        return Fits(root)
    end
    function ops.duplicate(path)
        local list=ListAt(spec.root(),E.Parent(path))
        local node=list and list[path[#path]]
        if not node then return false end
        return Insert(E.Parent(path),Copy(node),path[#path]+1)
    end
    function ops.remove(path)
        return spec.edit(function(root)
            local list=ListAt(root,E.Parent(path))
            if not list or not list[path[#path]] then return false,GONE end
            table.remove(list,path[#path])
            return true
        end)
    end
    -- change(node) edits one condition in place; false refuses.
    function ops.set(path,change)
        return spec.edit(function(root)
            local list=ListAt(root,E.Parent(path))
            local node=list and list[path[#path]]
            if not node or node.type=="group" then return false,GONE end
            return change(node)
        end)
    end
    return ops
end

-- The open rule of a workspace: which rule is being edited, its draft, and what happens on choosing another, saving,
-- discarding or leaving. a.noun; a.first() -> id; a.load(id) -> value or nil (a review sample under review privacy);
-- a.store(id,value,baseline,isNew) -> ok, id or why; a.writable(); a.changed().
function E.Session(w,a)
    local s={draft=E.Draft()}
    local d=s.draft
    local notice,last,review
    local function Paint() if a.changed then a.changed() end;w:Refresh() end
    function s:Value() if d:Active() then return d:Get() end end
    function s:Id() return d:Id() end
    function s:Editable() return not S.reviewPrivacy and d:Current() and (not a.writable or a.writable()==true) end
    function s:Dirty() return d:History()==true end
    -- The result of a change made outside the draft (priority, duplicate, delete), or a refusal.
    function s:Say(ok,why)
        notice=not ok and (why or "This change was refused.") or nil
        Paint()
        return ok
    end
    function s:Note(words) notice=words;Paint() end
    function s:Edit(fn,tag)
        if not self:Editable() then return false,"This "..a.noun.." cannot be edited now." end
        local ok,extra=d:Edit(fn,tag)
        notice=not ok and (type(extra)=="string" and extra or "This change was refused.") or nil
        Paint()
        return ok,extra
    end
    function s:Step(redo)
        local ok=self:Editable() and d:Step(redo) or false
        if ok then notice=nil;Paint() end
        return ok
    end
    function s:Open(id)
        local value=id~=nil and a.load(id)
        if value then d:Open(id,value);last=id else d:Close() end
        notice=nil
        return value~=nil
    end
    function s:OpenNew(value) d:Open(nil,value,true);notice=nil;Paint() end
    function s:Close() d:Close() end
    function s:Save()
        if not self:Editable() then return false end
        if not self:Dirty() then return true end
        local ok,id=a.store(d:Id(),Copy(d:Get()),d:Baseline(),d:IsNew())
        if not ok then notice=id or "This "..a.noun.." could not be saved.";Paint();return false end
        self:Open(id or d:Id());notice=nil;Paint()
        return true
    end
    function s:Discard()
        local id=d:Id() or last
        d:Close();self:Open(id);Paint()
    end
    function s:Request(action)
        if self.commit then self.commit() end
        if S.reviewPrivacy or not d:Current() or not self:Dirty() then return true end
        E.ConfirmLeave(w,a.noun,function() return s:Save() end,function() s:Discard() end,action)
        return false
    end
    function s:Navigate(action) if self:Request(action) then action() end end
    function s:Choose(id)
        if d:Active() and not d:IsNew() and id==d:Id() then return end
        self:Navigate(function() s:Open(id);Paint() end)
    end
    -- Called first in every refresh: follow a profile or review change, and an outside change to a rule with no edits.
    function s:Sync()
        if review~=S.reviewPrivacy or d:Active() and not d:Current() then review=S.reviewPrivacy;d:Close();last=nil end
        if d:Active() and not d:IsNew() and not self:Dirty() then
            local value=a.load(d:Id())
            if not value then d:Close() elseif not Same(value,d:Baseline()) then d:Open(d:Id(),value) end
        end
        if not d:Active() then
            if last==nil or not self:Open(last) then self:Open(a.first()) end
        end
        if a.changed then a.changed() end
    end
    function s:Status(problem)
        if S.reviewPrivacy then return "Sample data" end
        if notice then return notice,"warning" end
        if problem then return problem,"warning" end
        if d:IsNew() and d:Active() then return "New "..a.noun.." · not saved","accentText" end
    end
    function w:RequestLeave(action) return s:Request(action) end
    w:HookScript("OnHide",function() d:Close();last=nil;notice=nil end)
    return s
end

---------------------------------------------------------------------------
-- Dragging: one ghost, one insertion line, one set of rules for where a drop lands
---------------------------------------------------------------------------
-- spec: targets() -> {{x,y,...}} in content coordinates; resolve(payload,target) -> result or nil, words;
-- drop(payload,result). payload.label names the ghost.
function E.Drag(ctx,frame,scroll,content,width,height,spec)
    local d={}
    local active
    local ghost=C.Floating(ctx,frame)
    ghost:SetSize(math.min(width-12,232),46);ghost:EnableMouse(false)
    local rail=C.Fill(ctx,ghost,"frameAccent",.9,"OVERLAY")
    rail:ClearAllPoints();rail:SetPoint("TOPLEFT",4,-5);rail:SetPoint("BOTTOMLEFT",4,5);rail:SetWidth(2)
    local label=U.Text(ghost,"","controlLabel",13,6,ghost:GetWidth()-24)
    local words=U.Text(ghost,"","caption",13,25,ghost:GetWidth()-24)
    for _,text in ipairs({label,words}) do text:SetWordWrap(false);text:SetMaxLines(1) end
    ghost:Hide()
    local marker=C.Frame(ctx,"Frame",content)
    marker:SetFrameLevel(content:GetFrameLevel()+12);marker:EnableMouse(false);marker:SetHeight(3)
    local line=C.Fill(ctx,marker,"accentText")
    local tip=C.Art(ctx,marker,"Controls/dropdown_chevron","OVERLAY")
    tip:SetSize(11,8);tip:SetPoint("BOTTOMLEFT",marker,"TOPLEFT",0,-1)
    marker:Hide()
    local function Say(message,role)
        label:SetText(active.label or "");words:SetText(message or "Choose an insertion point")
        words:SetTextColor(ctx:Color(role or "supportText"))
    end
    local function Pointer(f)
        local x,y=GetCursorPosition()
        return x/f:GetEffectiveScale(),y/f:GetEffectiveScale()
    end
    local function Update(review)
        if not active then return end
        local x,y
        if review then x,y=(scroll:GetLeft() or 0)+24,(content:GetTop() or 0)-review.y
        else x,y=Pointer(content) end
        active.result=nil;marker:Hide()
        if not scroll:GetLeft() or not content:GetTop() then ghost:Hide();return end
        if not review and (x<scroll:GetLeft() or x>scroll:GetRight() or y<scroll:GetBottom() or y>scroll:GetTop()) then
            ghost:Hide();return
        end
        local fx,fy=Pointer(frame)
        if review then fx,fy=(frame:GetLeft() or 0)+width*.55,(frame:GetTop() or 0)-80 end
        local px,py=fx-(frame:GetLeft() or fx),(frame:GetTop() or fy)-fy
        local gx=px+14
        if gx+ghost:GetWidth()>width then gx=px-ghost:GetWidth()-14 end
        local gy=py-ghost:GetHeight()-12
        if gy<0 then gy=py+12 end
        U.Place(ghost,frame,math.max(0,math.min(width-ghost:GetWidth(),gx)),math.max(0,math.min(height-ghost:GetHeight(),gy)))
        if not ghost:IsShown() then C.OpenFloating(ctx,ghost,frame,"drag") end
        Say()
        local localY=content:GetTop()-y
        local best,distance
        for _,target in ipairs(spec.targets()) do
            local away=math.abs(target.y-localY)
            if not distance or away<distance then best,distance=target,away end
        end
        if not best or distance>34 then return end
        local result,message=spec.resolve(active,best)
        active.result=result
        U.Place(marker,content,best.x,best.y,width-best.x,3)
        local role=result and "success" or "error"
        line:SetColorTexture(ctx:Color(role));tip:SetVertexColor(ctx:Color(role))
        marker:Show();Say(message or (not result and "Invalid destination" or nil),role)
    end
    function d:Start(payload,untilRelease)
        active=payload;Update()
        frame:SetScript("OnUpdate",function()
            Update()
            if untilRelease and not IsMouseButtonDown("LeftButton") then d:Stop() end
        end)
    end
    function d:Cancel()
        active=nil;marker:Hide();ghost:Hide();frame:SetScript("OnUpdate",nil)
    end
    function d:Stop()
        if not active then return end
        local payload=active
        self:Cancel()
        if payload.result and not payload.review then spec.drop(payload,payload.result) end
    end
    -- A still pose of a drag over one target; it can never drop.
    function d:Review(payload,target)
        self:Cancel()
        if not target then return false end
        payload.review=true;active=payload;Update(target)
        return true
    end
    function d:Active() return active~=nil end
    function d:Details()
        return {dragging=active~=nil,valid=active~=nil and active.result~=nil,insertionVisible=marker:IsShown()==true,
            source=active and active.source or 0}
    end
    frame:HookScript("OnHide",function() d:Cancel() end)
    return d
end

---------------------------------------------------------------------------
-- The rule library (shelf)
---------------------------------------------------------------------------
-- a.title, a.noun, a.items() -> {{id,name,enabled,detail,tone,paint(texture,size),selected,locked,fixed}}, a.select(id,item),
-- a.toggle(id,on), a.menu(id) (choices), a.prepareMenu(id,open), a.move(id,position), a.canMove(),
-- a.create = {label,click} or {label,choices} (choices: {label,action}), a.empty (words), a.filter=false,
-- a.icons=false (rules without a picture), a.footer = {label,click}.
function E.Shelf(parent,width,height,a)
    local w=E.Owner(parent)
    local ctx=E.Context(parent)
    local f=C.Frame(ctx,"Frame",parent);f:SetSize(width,height)
    local noun=a.noun or "rule"
    U.Text(f,a.title,"heading",4,7,width-44)
    local count=U.Text(f,"","supporting",width-40,13,32);count:SetJustifyH("RIGHT")
    local y=42
    if a.create then
        if a.create.choices then
            local menu
            f.create=U.Button(f,a.create.label,4,y,width-12,function() menu:OpenMenu() end,"primary",34)
            menu=C.ContextMenu(ctx,f.create,width-12,a.create.choices,{maxRows=8})
        else f.create=U.Button(f,a.create.label,4,y,width-12,a.create.click,"primary",34) end
        y=y+39
    end
    local query,filter="","all"
    local search=U.Place(C.Input(ctx,f,width-12,"",function(text,_,user)
        if user then query=text:lower();f:Refresh() end
    end),f,4,y)
    local placeholder=C.Text(ctx,search,"supporting","Search "..noun.."s","supportText");placeholder:SetPoint("LEFT",12,0)
    search:HookScript("OnTextChanged",function(self) placeholder:SetShown(self:GetText()=="") end)
    y=y+39
    if a.filter~=false then
        U.Place(C.Dropdown(ctx,f,width-12,{{value="all",label="All "..noun.."s"},{value="on",label="Enabled"},{value="off",label="Disabled"}},filter,function(value)
            filter=value;f:Refresh()
        end),f,4,y)
        y=y+45
    end
    local bottom=a.footer and 76 or 34
    local scroll,content=C.Scroll(ctx,f)
    local listW=width-20
    U.Place(scroll,f,0,y,listW,height-y-bottom-3);content:SetWidth(listW)
    local empty=U.Text(content,"","body",9,15,width-38)
    U.Place(C.Divider(ctx,f),f,2,height-bottom,width-14,1)
    local totals=U.Text(f,"","supporting",4,height-bottom+13,width-12)
    if a.footer then f.footerButton=U.Button(f,a.footer.label,4,height-40,width-12,a.footer.click,"secondary",34) end
    local STEP,ROW=62,58
    local ordered=a.move~=nil
    local rows,shown,all={},{},{}
    local tops={}   -- where each row starts: a name that needs two lines makes its row taller
    local function Top(i) return tops[i] or (i-1)*STEP end
    local function Movable()
        return ordered and query=="" and filter=="all" and #all>1 and not S.reviewPrivacy and (not a.canMove or a.canMove()==true)
    end
    local drag=E.Drag(ctx,f,scroll,content,listW,height,{
        targets=function()
            local out={}
            for i=1,#shown+1 do out[i]={index=i,x=2,y=math.max(0,Top(i)-3)} end
            return out
        end,
        resolve=function(payload,target)
            local index=target.index>payload.source and target.index-1 or target.index
            return index,("Priority %d of %d"):format(index,#shown)
        end,
        drop=function(payload,index)
            if index==payload.source or not Movable() then return end
            local item=shown[payload.source]
            if item and item.id==payload.id then a.move(payload.id,index) end
            f:Refresh()
        end,
    })
    local left=ordered and 20 or 0
    local textX=left+(a.icons==false and 9 or 47)
    local textW=listW-textX-E.SWITCH_W-16
    local function Row(index)
        local row=C.Navigation(ctx,content,"",listW,nil,{height=ROW})
        row.text:Hide()
        if ordered then
            row.grip=C.DragHandle(ctx,row,22);row.grip:SetPoint("LEFT",3,0);row.grip:RegisterForDrag("LeftButton")
            row.grip:SetScript("OnDragStart",function()
                if row.item and Movable() then drag:Start({id=row.item.id,source=index,label=row.item.name}) end
            end)
            row.grip:SetScript("OnDragStop",function() drag:Stop() end)
            C.Tooltip(ctx,row.grip,{title="Change priority",text=function()
                return Movable() and "Drag to a new place. Rules are checked from the top." or "Clear the search and filter to change priority."
            end})
        end
        row.art=row:CreateTexture(nil,"ARTWORK");row.art:SetPoint("CENTER",row,"LEFT",left+23,0)
        -- the name has the row's width to itself; the switch sits beside the status line
        row.title=U.Text(row,"","body",textX,8,listW-textX-8);row.title:SetMaxLines(2)
        row.state=U.Text(row,"","supporting",textX,33,textW);row.state:SetMaxLines(1);row.state:SetWordWrap(false)
        row.toggle=U.Place(E.Switch(row,ctx,function(value)
            if row.item and not row.item.locked then a.toggle(row.item.id,value) end
        end,{on="Enabled",off="Disabled",text="Switches this "..noun.." on or off."}),row,listW-E.SWITCH_W-8,30,E.SWITCH_W,E.SWITCH_H)
        C.Tooltip(ctx,row,{title=function() return row.item and row.item.name end,text=function() return row.item and row.item.detail end})
        if a.menu then row.menu=C.ContextMenu(ctx,row,228,function() return row.item and a.menu(row.item.id) or {} end) end
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(_,button)
            local item=row.item
            if not item or item.fixed then return end
            if R.UIFeedback then R.UIFeedback.Play("select") end
            if button=="RightButton" and row.menu and a.prepareMenu then a.prepareMenu(item.id,function() row.menu:OpenMenu() end)
            else a.select(item.id,item) end
        end)
        rows[index]=row
        return row
    end
    function f:Refresh()
        all=a.items();shown={}
        for _,item in ipairs(all) do
            if (query=="" or tostring(item.name):lower():find(query,1,true)) and (filter=="all" or item.fixed or (filter=="on")==(item.enabled==true)) then
                shown[#shown+1]=item
            end
        end
        local movable=Movable()
        local y=0
        for i,item in ipairs(shown) do
            local row=rows[i] or Row(i)
            row.item=item;row.title:SetText(E.Safe(item.name))
            row.art:SetShown(item.paint~=nil)
            if item.paint then item.paint(row.art,32);row.art:SetAlpha(item.enabled and 1 or .7) end
            row.state:SetText(E.Safe(item.detail));row.state:SetTextColor(ctx:Color(item.tone or "supportText"))
            row.toggle:SetValue(item.enabled==true);row.toggle:SetEnabled(not item.locked)
            if row.grip then row.grip:SetEnabled(movable);row.grip:SetAlpha(movable and 1 or .35) end
            local extra=math.max(0,math.min(20,(row.title:GetStringHeight() or 0)-22))
            U.Place(row.state,row,textX,33+extra,textW);U.Place(row.toggle,row,listW-E.SWITCH_W-8,30+extra,E.SWITCH_W,E.SWITCH_H)
            row:SetSelected(item.selected==true);U.Place(row,content,0,y,listW,ROW+extra);row:Show()
            tops[i]=y;y=y+STEP+extra
            tops[i+1]=y
        end
        for i=#shown+1,#rows do rows[i].item=nil;rows[i]:Hide() end
        local enabled,saved=0,0
        for _,item in ipairs(all) do if not item.fixed then saved=saved+1;if item.enabled then enabled=enabled+1 end end end
        empty:SetText(saved==0 and (a.empty or ("No %ss yet."):format(noun)) or ("No %ss match your search."):format(noun))
        empty:SetShown(#shown==0);content:SetHeight(math.max(60,y));scroll:RequestLayout()
        count:SetText(tostring(saved));totals:SetText(("%d enabled · %d disabled"):format(enabled,saved-enabled))
        return saved,enabled
    end
    function f:ReviewDrag()
        if not ordered or #shown<2 then return false end
        local ok=drag:Review({id=shown[1].id,source=1,label=shown[1].name},{index=3,x=2,y=Top(3)-3})
        return ok and drag:Details().dragging
    end
    function f:ClearDrag() drag:Cancel();return true end
    function f:ReviewDetails()
        local d,ids=drag:Details(),{}
        for i,item in ipairs(shown) do ids[i]=tostring(item.id) end
        d.order,d.dragSource,d.dragTarget=table.concat(ids,","),d.source,d.valid and 2 or 0
        return d
    end
    return f
end

---------------------------------------------------------------------------
-- The selected rule's header
---------------------------------------------------------------------------
-- a.name(), a.detail(), a.paint(texture,size), a.openArtwork() (nil: the feature has no icon of its own to change),
-- a.rename(text) -> ok, why; a.maxLetters; a.enabled(), a.toggle(on), a.canEdit(), a.menu() (choices), a.noun.
-- a.large: a framed picture, the name larger, the switch labelled "Enabled"; give no a.menu with it.
E.HEADER_HEIGHT=59
local function RS_Frame(ctx,f) if U.RuleStudio then U.RuleStudio.Brass(ctx,f) end end
function E.Header(parent,width,a)
    local ctx=E.Context(parent)
    local large=a.large==true
    local f=C.Frame(ctx,"Frame",parent);f:SetSize(width,large and 62 or 54)
    local noun=a.noun or "rule"
    local pic=large and 56 or 44
    local left=0
    local art
    if a.paint then
        left=pic+(large and 16 or 10)
        if a.openArtwork then
            f.icon=U.QuietCard(f,0,2,pic,pic,function() a.openArtwork() end)
            C.Tooltip(ctx,f.icon,{title="Change icon",text="Choose the artwork shown for this "..noun.."."})
            art=f.icon:CreateTexture(nil,"ARTWORK");art:SetPoint("CENTER")
            -- a small mark in the corner says the icon can be changed
            local mark=C.Art(ctx,f.icon,"Controls/dropdown_chevron","OVERLAY");mark:SetSize(11,8);mark:SetPoint("BOTTOMRIGHT",-3,3)
        else art=f:CreateTexture(nil,"ARTWORK");art:SetPoint("CENTER",f,"TOPLEFT",22,-24) end
    end
    local menuW=a.menu and 36 or 0
    local right=menuW+(a.menu and 10 or 0)+E.SWITCH_W+14+(large and 70 or 0)
    local textW=width-left-right
    local title=U.Text(f,"",large and "title" or "heading",left,large and 8 or 1,textW);title:SetMaxLines(1);title:SetWordWrap(false)
    local detail=U.Text(f,"","supporting",left,large and 40 or 29,textW);detail:SetMaxLines(1);detail:SetWordWrap(false)
    if large then
        local label=U.Text(f,"Enabled","body",width-E.SWITCH_W-72,20,64);label:SetJustifyH("RIGHT")
    end
    if f.icon and large then RS_Frame(ctx,f.icon) end
    local hit,box
    local cancelled
    if a.rename then
        hit=C.Frame(ctx,"Button",f);U.Place(hit,f,left-4,0,textW+4,26)
        local wash=C.Fill(ctx,hit,"hoverBackground",.45);wash:Hide()
        hit:SetScript("OnEnter",function() if hit:IsEnabled() then wash:Show() end end)
        hit:SetScript("OnLeave",function() wash:Hide() end)
        C.Tooltip(ctx,hit,{title=function() return a.name() end,text="Click to rename."})
        box=U.Place(C.Input(ctx,f,textW,""),f,left,0,textW,30);box:Hide()
        box:SetMaxLetters(a.maxLetters or 60)
        hit:SetScript("OnClick",function()
            cancelled=false;box:SetText(a.rawName and a.rawName() or a.name() or "");box:Show();title:Hide();hit:Hide()
            box:SetFocus();box:HighlightText()
        end)
        box:SetScript("OnEscapePressed",function(self) cancelled=true;self:ClearFocus() end)
        box:HookScript("OnEditFocusLost",function(self)
            if not self:IsShown() then return end
            local text=self:GetText()
            self:Hide();title:Show();hit:Show()
            if not cancelled and f:IsVisible() and text~=(a.rawName and a.rawName() or a.name()) then a.rename(text) end
        end)
        f:HookScript("OnHide",function() cancelled=true;box:Hide();title:Show();hit:Show() end)
    end
    f.switch=U.Place(E.Switch(f,ctx,function(value) a.toggle(value) end,
        {on="Enabled",off="Disabled",text="Switches this "..noun.." on or off."}),f,width-menuW-(a.menu and 10 or 0)-E.SWITCH_W,large and 17 or 8,E.SWITCH_W,E.SWITCH_H)
    if a.menu then
        local menu
        f.actions=U.Button(f,"…",width-36,4,36,function() menu:OpenMenu() end,"secondary",32)
        C.Tooltip(ctx,f.actions,{title="More actions"})
        menu=C.ContextMenu(ctx,f.actions,228,a.menu)
    end
    -- A name still being typed is accepted before saving or leaving.
    function f:Commit() if box and box:HasFocus() then box:ClearFocus() end end
    function f:Cancel() if box and box:HasFocus() then cancelled=true;box:ClearFocus() end end
    -- a word after the name says it can be changed there (there is no shared pencil art)
    local cue
    if a.rename and large then
        title:SetWidth(textW-64)
        cue=U.Text(f,"Rename","supporting",left,0,60)
        cue:SetTextColor(ctx:Color("supportText"))
    end
    function f:Refresh()
        local name=a.name()
        local present=name~=nil
        local editable=present and (not a.canEdit or a.canEdit()==true)
        title:SetText(present and E.Safe(name) or "Choose a "..noun)
        detail:SetText(present and E.Safe(a.detail and a.detail() or "") or "")
        if cue then
            cue:SetShown(editable and title:IsShown())
            cue:ClearAllPoints();cue:SetPoint("LEFT",title,"LEFT",math.min(textW-60,title:GetStringWidth()+10),0)
        end
        if art then art:SetShown(present);if present then a.paint(art,large and 46 or 38) end end
        if f.icon then f.icon:SetShown(present);f.icon:SetEnabled(editable) end
        if hit then hit:SetEnabled(editable) end
        f.switch:SetShown(present);f.switch:SetValue(present and a.enabled()==true)
        -- canToggle: a rule whose content is edited elsewhere can still be switched here.
        if a.canToggle then f.switch:SetEnabled(present and a.canToggle()==true) else f.switch:SetEnabled(editable) end
        if f.actions then f.actions:SetEnabled(present) end
    end
    return f
end

---------------------------------------------------------------------------
-- A form for what a rule does (its actions), in the same column as its conditions
---------------------------------------------------------------------------
-- Rows: {label, height, control or frame, update(), shown()}. Controls are real shared components.
function E.Form(parent,width,height)
    local ctx=E.Context(parent)
    local f=C.Frame(ctx,"Frame",parent);f:SetSize(width,height)
    local scroll,content=C.Scroll(ctx,f)
    U.Place(scroll,f,0,0,width-14,height);content:SetWidth(width-14)
    local body=width-14
    local labelW=math.floor(body*.38)
    f.body,f.content,f.controlWidth=body,content,body-labelW
    local rows={}
    local painting=false
    local function Put(row) rows[#rows+1]=row;return row end
    local function Field(label,control,h,update,options)
        options=options or {}
        local text=U.Text(content,label,"body",0,0,labelW-10)
        if options.tip then
            local help=C.Frame(ctx,"Frame",content);help:EnableMouse(true);help:SetAllPoints(text)
            C.Tooltip(ctx,help,{title=label,text=options.tip})
        end
        Put({label=text,control=control,height=h,update=update,shown=options.shown,enabled=options.enabled})
        return control
    end
    local function Guard(fn) return function(...) if not painting then fn(...) end end end
    function f:Heading(text,options)
        Put({frame=U.Section(content,text,0,0,body),height=22,gap=8,heading=true,shown=options and options.shown})
    end
    function f:Note(text,options)
        local note=U.Text(content,"","supporting",0,0,body)
        Put({frame=note,note=true,shown=options and options.shown,update=function() note:SetText(type(text)=="function" and text() or text or "") end})
    end
    function f:Choice(label,choices,get,set,options)
        local control=C.Dropdown(ctx,content,self.controlWidth,choices,nil,Guard(set),{searchable=true,emptyLabel="Choose…"})
        return Field(label,control,34,function() control:Refresh();control:SetValue(get()) end,options)
    end
    function f:Switch(label,get,set,options)
        local control=E.Switch(content,ctx,Guard(set),{on=label,off=label,text=options and options.tip})
        control:SetSize(E.SWITCH_W,E.SWITCH_H)
        return Field(label,control,30,function() control:SetValue(get()==true) end,options)
    end
    function f:Stepper(label,lo,hi,step,get,set,options)
        local control=C.Stepper(ctx,content,math.min(180,self.controlWidth),lo,hi,step,lo,Guard(set))
        return Field(label,control,34,function() control:SetValue(get(),false) end,options)
    end
    function f:Input(label,get,set,options)
        local control=C.Input(ctx,content,self.controlWidth,"",function(text,_,user) if user then set(text) end end)
        return Field(label,control,34,function()
            local value=tostring(get() or "")
            if not control:HasFocus() and control:GetText()~=value then control:SetText(value) end
        end,options)
    end
    function f:Block(frame,h,options)
        Put({frame=frame,height=h,shown=options and options.shown,update=options and options.update,enabled=options and options.enabled})
        return frame
    end
    function f:Refresh()
        painting=true
        local y=0
        for _,row in ipairs(rows) do
            local visible=not row.shown or row.shown()==true
            for _,part in ipairs({row.label or row.frame,row.control}) do part:SetShown(visible) end
            if visible then
                if row.update then row.update() end
                local h=type(row.height)=="function" and row.height() or row.height or 0
                if row.control then
                    U.Place(row.label,content,0,y+7,labelW-10);U.Place(row.control,content,labelW,y)
                    h=math.max(h,row.label:GetStringHeight()+12)
                    if row.enabled and row.control.SetEnabled then row.control:SetEnabled(row.enabled()==true) end
                    y=y+h+6
                else
                    if row.heading and y>0 then y=y+8 end
                    U.Place(row.frame,content,0,y,body)
                    if row.note then h=row.frame:GetStringHeight()+4 end
                    if row.enabled and row.frame.SetEnabled then row.frame:SetEnabled(row.enabled()==true) end
                    y=y+h+(row.gap or 8)
                end
            end
        end
        content:SetHeight(math.max(1,y+4));scroll:RequestLayout()
        painting=false
    end
    return f
end

---------------------------------------------------------------------------
-- The composed workspace: library, header, tabs, conditions, actions, draft footer
---------------------------------------------------------------------------
-- a.noun, a.shelfWidth, a.shelf (E.Shelf adapter), a.header (E.Header adapter), a.present() (a rule is open),
-- a.conditions (E.Conditions adapter, or nil when the feature has no conditions), a.panels = {{key,label,build(parent,width,height) -> frame with Refresh}},
-- a.example = {label, tip, verdict() -> state, words}, a.history() -> dirty, undo, redo; a.save(), a.discard(),
-- a.canSave(), a.status() -> words, role; a.empty.
function E.Workspace(parent,width,height,w,a)
    local ctx=w.ctx
    local f=C.Frame(ctx,"Frame",parent);f:SetSize(width,height)
    local shelfW=a.shelfWidth or 290
    local x=shelfW+15
    local edW=width-x
    f.shelf=U.Place(E.Shelf(f,shelfW,height,a.shelf),f,0,0)
    U.Place(C.Divider(ctx,f),f,shelfW+5,0,1,height)
    local editor=U.Place(C.Frame(ctx,"Frame",f),f,x,0,edW,height)
    local empty=U.Text(f,a.empty or "Choose a rule, or create one to begin.","body",x+4,12,edW-8)
    f.header=U.Place(E.Header(editor,edW,a.header),editor,0,0)
    local tabs,order,panels={},{},{}
    -- One page needs no tabs. A feature without conditions brings only its own panel.
    local paged=(a.conditions and 1 or 0)+#(a.panels or {})>1
    local mode=a.conditions and "conditions" or a.panels[1].key
    local bodyTop=paged and 103 or E.HEADER_HEIGHT+8
    local bodyH=height-bodyTop-44
    local function Tab(key) f.header:Commit();mode=key;f:Refresh();if S.ReflowText then S.ReflowText() end end
    local at=0
    local function AddTab(key,label)
        local button=U.Button(editor,label,at,E.HEADER_HEIGHT,116,function() Tab(key) end,"nav",35)
        at=at+E.Fit(button,104)+6
        tabs[key]=button;order[#order+1]=key
    end
    if a.conditions then AddTab("conditions","Conditions") end
    for _,panel in ipairs(a.panels or {}) do AddTab(panel.key,panel.label) end
    U.Place(C.Divider(ctx,editor),editor,0,paged and 98 or E.HEADER_HEIGHT,edW,1)
    local host=U.Place(C.Frame(ctx,"Frame",editor),editor,0,bodyTop,edW,bodyH)
    local example=a.example and U.Place(C.Frame(ctx,"Frame",host),host,0,0,edW,30)
    local offset=example and 38 or 0
    if example then
        C.Fill(ctx,example,"selectionBackground",.3)
        example.verdict=E.Verdict(example,ctx,18);example.verdict:SetPoint("LEFT",8,0)
        example.words=U.Text(example,"","body",34,6,edW-42);example.words:SetMaxLines(1);example.words:SetWordWrap(false)
        example:EnableMouse(true)
        C.Tooltip(ctx,example,{title=a.example.label,text=a.example.tip,
            secondary="An example evaluation. It ignores whether the rule is enabled."})
    end
    local step=a.step or a.conditions and a.conditions.step
    local paintHistory
    if paged and step then
        if a.conditions then a.conditions.hostHistory=true end
        paintHistory=E.HistoryButtons(editor,edW,step,function() f.header:Commit() end)
    end
    if a.conditions then f.conditions=U.Place(E.Conditions(host,edW,bodyH-offset,a.conditions),host,0,offset) end
    for _,panel in ipairs(a.panels or {}) do
        panels[panel.key]=U.Place(panel.build(host,edW,bodyH),host,0,0,edW,bodyH)
    end
    local footer=U.Place(C.Frame(ctx,"Frame",editor),editor,0,height-38,edW,38)
    U.Place(C.Divider(ctx,footer),footer,0,0,edW,1)
    local save=U.Button(footer,"Save "..(a.noun or "rule"),0,5,110,function() f.header:Commit();a.save() end,"primary",32)
    local saveW=E.Fit(save,104);U.Place(save,footer,edW-saveW,5)
    local discard=U.Button(footer,"Discard",0,5,84,function() f.header:Cancel();a.discard() end,"secondary",32)
    local discardW=E.Fit(discard,84);U.Place(discard,footer,edW-saveW-discardW-8,5)
    local status=U.Text(footer,"","supporting",0,13,edW-saveW-discardW-20);status:SetMaxLines(1);status:SetWordWrap(false)
    local statusHit=C.Frame(ctx,"Frame",footer);U.Place(statusHit,footer,0,6,edW-saveW-discardW-20,28);statusHit:EnableMouse(true)
    C.Tooltip(ctx,statusHit,{title=function() return status:GetText() end})
    function f:SelectTab(key) if tabs[key] then mode=key end end
    function f:Tab() return mode end
    function f:Refresh()
        self.shelf:Refresh()
        local present=a.present()==true
        editor:SetShown(present);empty:SetShown(not present)
        if not present then return end
        self.header:Refresh()
        if a.tabShown and not a.tabShown(mode) then
            for _,key in ipairs(order) do if a.tabShown(key) then mode=key;break end end
        end
        local at=0
        for _,key in ipairs(order) do
            tabs[key]:SetSelected(mode==key)
            local shown=paged and (not a.tabShown or a.tabShown(key)==true)
            tabs[key]:SetShown(shown)
            if shown then U.Place(tabs[key],editor,at,E.HEADER_HEIGHT);at=at+tabs[key]:GetWidth()+6 end
        end
        if self.conditions then self.conditions:SetShown(mode=="conditions") end
        if example then
            example:SetShown(mode=="conditions")
            local state,words=a.example.verdict()
            example.verdict:SetVerdict(state,words)
            example.words:SetText(a.example.label.." · "..(words or ({success="Conditions match",failure="Conditions do not match"})[state] or "Cannot be decided"))
        end
        if mode=="conditions" then self.conditions:Refresh() end
        for key,panel in pairs(panels) do
            panel:SetShown(mode==key)
            if mode==key then panel:Refresh() end
        end
        if paintHistory then paintHistory(a.history) end
        local dirty=a.history()
        save:SetEnabled(dirty and (not a.canSave or a.canSave()==true) or false);discard:SetEnabled(dirty and not S.reviewPrivacy or false)
        local words,role=a.status()
        status:SetText(E.Safe(words or (dirty and "Unsaved changes" or "No unsaved changes")))
        status:SetTextColor(ctx:Color(role or (dirty and "accentText" or "supportText")))
    end
    function f:Commit() self.header:Commit() end
    function f:ReviewTab(key) Tab(key);return true end
    E.WatchData(f,function() w:Refresh() end)
    return f
end
