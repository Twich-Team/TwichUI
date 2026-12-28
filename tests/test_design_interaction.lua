-- Synthetic scratch transactions; rendering and physical input await native review.
dofile(TESTS .. "mi_mock.lua")
local c = MIClient("Interaction", {files={},db={modules={},ui={sentinel="preserve"}}})
local function Load(path) local chunk=assert(loadfile(ROOT..path)); setfenv(chunk,c); chunk("!!!TwichUI",{}) end
local function Frame(kind, name, parent)
    local f=MIFake(kind,parent)
    f.SetMinMaxValues=function(self,lo,hi) self.minimum,self.maximum=lo,hi end
    f.SetValue=function(self,value)
        if self.minimum then value=math.max(self.minimum,math.min(self.maximum,value)) end
        if value~=self.value then self.value=value; self:Fire("OnValueChanged",value) end
    end
    f.GetValue=function(self) return self.value end
    f.SetThumbTexture=function(self,texture) self.thumb=texture end
    f.GetThumbTexture=function(self) return self.thumb end
    f.GetTexture=function(self) return self.texture end
    f.SetFrameStrata=function(self,value) self.strata=value end
    f.CreateTexture=function(self) return Frame("Texture",nil,self) end
    f.CreateFontString=function(self) return Frame("FontString",nil,self) end
    f.SetFont=function(self,path,size) self.fontPath,self.fontSize=path,size end
    f.GetFont=function(self) return self.fontPath or "Fonts\\FRIZQT__.TTF",self.fontSize or 12,"" end
    f.SetText=function(self,value) self.text=tostring(value or ""); self:Fire("OnTextChanged",false) end
    if kind == "FontString" then
        f.SetWordWrap = function(self, wrap) self.wordWrap = wrap end
        f.GetStringHeight = function(self)
            return self.wordWrap and self.w > 0 and math.max(12, math.ceil(self:GetStringWidth() / self.w) * 12) or 12
        end
    end
    if name then c[name]=f end
    return f
end
c.CreateFrame=Frame; c.UIParent=Frame("Frame"); c.UIParent:SetSize(1280,720)
c.STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF"; c.TwichUI.MenuStyle={Fonts={Usable=function() return true end}}
Load("chronicle/Style.lua"); Load("Look.lua"); Load("design/Tokens.lua"); Load("design/Theme.lua"); Load("design/Components.lua")
local count=MI_MADE; Load("design/Interaction.lua"); assert(MI_MADE==count,"factory registration is lazy")
local D,C=c.TwichUI.DesignTheme,c.TwichUI.DesignComponents; local ctx=D.New()
local p=Frame("Frame",nil,c.UIParent); p:SetSize(900,600)
do
    local anchor = Frame("Button", nil, p)
    anchor:SetSize(80, 24)
    anchor.GetTop = function() return 52 end
    anchor.GetBottom = function() return 28 end
    local config = { width = 300, paintIcon = function(texture, key)
        texture:SetShown(key ~= nil)
        return key ~= nil
    end }
    local called = false
    local model = { title = "Balance", icon = "coins", primary = "24g", sections = {
        { { label = "Income", value = "14g", tone = "success" } },
        { { label = "Open ledger", run = function() called = true end } },
    } }
    local passive = C.ReadoutPanel(ctx, anchor, config)
    assert(passive:Open(model) and passive:GetFrameStrata() == "TOOLTIP")
    assert(passive:ReviewDetails().actions == 0 and passive:ReviewDetails().readouts == 2)
    assert(passive:ReviewDetails().shell == "Frames/corner_ul" and passive:ReviewDetails().material == "Materials/charcoal_panel")
    local shortHeight = passive:GetHeight()
    model.title = "A reputation faction with a long display name"
    assert(passive:Open(model) and passive:GetHeight() > shortHeight, "the header reserves enough height for a long name")
    local title
    for _, child in ipairs(passive.children) do
        if child:GetText() == model.title then title = child; break end
    end
    assert(title and title.wordWrap)
    local nativeHeight = title:GetHeight()
    title:SetHeight(nativeHeight - .0001)
    assert(passive:ReviewDetails().truncatedRows == 0, "subpixel height readback preserves a fully visible title")
    title:SetHeight(nativeHeight - 2)
    local clipped = passive:ReviewDetails()
    assert(clipped.truncatedRows == 1 and clipped.clipDetails:match("^title height"), "real clipping identifies the title")
    model.title = "Balance"
    assert(passive:Open(model) and passive:GetHeight() == shortHeight, "a reused panel restores its compact header")
    config.interactive = true
    local interactive = C.ReadoutPanel(ctx, anchor, config)
    assert(interactive:Open(model) and not passive:IsShown() and interactive:GetFrameStrata() == "FULLSCREEN_DIALOG")
    assert(interactive:ReviewDetails().actions == 1 and interactive:ReviewDetails().readouts == 2)
    assert(interactive.points[1][1] == "BOTTOMLEFT", "bottom-docked anchor opens upward")
    anchor:Fire("OnLeave")
    assert(interactive:IsShown() and interactive.events.GLOBAL_MOUSE_DOWN)
    interactive:Fire("OnKeyDown", "ESCAPE")
    assert(not interactive:IsShown() and not interactive.events.GLOBAL_MOUSE_DOWN and not called)
    assert(interactive:Open({ title = "Equipment unavailable" }) and interactive:ReviewDetails().actions == 0)
    anchor:Hide()
    assert(not interactive:IsShown() and not interactive.events.GLOBAL_MOUSE_DOWN)
end
do
    local row = C.Button(ctx, p, "Gold Ledger", 210, "instrumentMenu", function() end, 28)
    assert(not row:ReviewDetails().illuminated)
    row:Fire("OnEnter")
    assert(row:ReviewDetails().hover)
    row:Fire("OnMouseDown")
    assert(row:ReviewDetails().pressed and row:ReviewDetails().illuminated)
    row:Fire("OnMouseUp")
    row:SetSelected(true)
    row:Fire("OnLeave")
    assert(row:ReviewDetails().selected and row:ReviewDetails().illuminated)
    row:SetEnabled(false)
    assert(not row:ReviewDetails().illuminated)
end
do
    local took, cancelled
    local capture = C.KeyCapture(ctx, p, 220, {
        read = function(key) return key end,
        set = function(key) took = key end,
        done = function() cancelled = true end,
    })
    capture.SetPropagateKeyboardInput = function(self,on) self.propagate=on end
    capture.IsMouseOver = function() return true end
    capture:Fire("OnClick", "LeftButton")
    capture:Fire("OnEvent", "GLOBAL_MOUSE_DOWN")
    capture:Fire("OnKeyDown", "F")
    assert(took == "F" and not cancelled and not next(capture.events), "inside click preserves capture and selection releases listeners")
    capture:Fire("OnClick", "LeftButton")
    capture.IsMouseOver = function() return false end
    capture:Fire("OnEvent", "GLOBAL_MOUSE_DOWN")
    capture:Fire("OnKeyDown", "G")
    assert(took == "F" and cancelled and not next(capture.events), "outside click cancels without taking the next key")
    cancelled = false
    capture:Fire("OnClick", "LeftButton")
    c.GetCurrentKeyBoardFocus = function() return p end
    capture:Fire("OnKeyDown", "H")
    c.GetCurrentKeyBoardFocus = nil
    assert(took == "F" and cancelled and capture.propagate, "a focused text field retains input")
end
local calls=0
local chip=C.Chip(ctx,p,112,"Test",{kind="removable",onRemove=function() calls=calls+1 end})
chip:ReviewSelect(); assert(calls==0,"remove is an independent action"); chip:ReviewRemove(); assert(calls==1)
local pick=C.Chip(ctx,p,100,"Strength",{kind="selectable"})
assert(pick:GetHeight()==24 and pick.text:GetFont(),"compact shared selectable chip")
pick:SetLabel("Agility");local toggled=false;pick:SetAction(function() toggled=true end);pick:ReviewSelect()
assert(toggled and pick:GetSelected() and pick.text:GetText()=="Agility","pooled chip preserves current action and label")
local multi=C.ChipStrip(ctx,p,250,{"A","B"},{multi=true,kind="selectable"})
multi.chips[1]:ReviewSelect(); multi.chips[2]:ReviewSelect(); assert(multi:ReviewDetails().selected==2); multi:Clear(); assert(multi:ReviewDetails().selected==0)
local tabs=C.Tabs(ctx,p,380,{"General","Appearance",{label="Disabled",disabled=true}},"General",function() calls=calls+1 end)
tabs:ReviewChoose(2); assert(tabs:GetValue()=="Appearance" and calls==2)
tabs:ReviewChoose(3); assert(tabs:GetValue()=="Appearance" and calls==2); tabs:SetValue("General"); assert(calls==2)
local visited=false
local check={label="Check",checked=false,action=function(value) visited=value end}
local menu=C.ContextMenu(ctx,p,230,{{label="Open",children={{label="First",action=function() calls=calls+1 end}}},{separator=true},check,{label="Disabled",disabled=true,action=function() error("disabled dispatch") end}})
menu:OpenMenu(); assert(menu:ReviewDetails().popupShown); menu:ReviewChoose(2); assert(menu:ReviewDetails().popupShown)
menu:ReviewChoose(1); assert(menu:ReviewDetails().submenuDepth==1 and menu:ReviewDetails().submenuPlacement=="right")
local tip=C.Tooltip(ctx,menu:ReviewRow(1),{title="Nested menu details"}); tip:Open()
assert(tip:ReviewDetails().strata=="TOOLTIP" and tip:ReviewDetails().level>tip:ReviewDetails().ownerLevel and menu:ReviewDetails().submenuDepth==1)
tip:Close(); menu:ReviewBack(); assert(menu:ReviewDetails().submenuDepth==0)
menu:ReviewChoose(4); assert(menu:ReviewDetails().popupShown); menu:ReviewChoose(3); assert(visited and not menu:ReviewDetails().popupShown)
local applied,previewed,commits=32,32,0
local n=C.NumericSlider(ctx,p,360,16,64,2,32,function(value) applied=value; commits=commits+1 end,function(value) previewed=value end,"px")
n:ReviewPreview(47); assert(n:GetValue()==48 and previewed==48 and commits==0); n:ReviewCancel(); assert(n:GetValue()==32 and previewed==32 and commits==0)
n:ReviewAccept(47); n:ReviewAccept(48); assert(applied==48 and commits==1)
assert(n:ReviewDetails().fieldText=="48 px" and n:ReviewDetails().fieldWidth>=96)
local range=C.RangeSlider(ctx,p,380,1,60,1,30,50,function() commits=commits+1 end)
range:ReviewPreview(53,40); local a,b=range:GetValues(); assert(a==40 and b==40,"handles cannot cross")
range:ReviewCancel(); a,b=range:GetValues(); assert(a==30 and b==50); range:ReviewPreview(50,59); range:ReviewAccept(); assert(commits==2)
n.slider:ReviewThumbState("hover"); assert(n:ReviewDetails().thumbState=="hover")
n.slider:ReviewThumbState("pressed"); assert(n:ReviewDetails().thumbState=="pressed")
n:ResetThumbFeedback(); assert(n:ReviewDetails().thumbState=="normal" and n:GetValue()==48)
range:SetValues(40,40)
range:ReviewThumbState(1,"hover"); assert(range:ReviewDetails().lowerState=="hover" and range:ReviewDetails().upperState=="normal")
range:ReviewThumbState(2,"pressed"); assert(range:ReviewDetails().upperState=="pressed" and range:ReviewDetails().lowerState=="normal")
range:ReviewThumbState(1,"focused"); assert(range:ReviewDetails().focusedHandle==1 and range:ReviewDetails().lowerState=="focused")
range:ResetThumbFeedback(); a,b=range:GetValues(); assert(a==40 and b==40 and range:ReviewDetails().focusedHandle==0)
local step=C.Stepper(ctx,p,160,1,10,1,2,function() commits=commits+1 end)
step:SetValue(100,true); assert(step:GetValue()==10 and not step:ReviewDetails().canIncrease and commits==3)
local reorder=C.ReorderList(ctx,p,360,{{id="a",label="A"},{id="b",label="B"},{id="c",label="C",disabled=true}},function(order) commits=commits+1; assert(order[1].id=="b") end)
assert(reorder:BeginDrag(2)); assert(not reorder:MoveDrag(3,true)); assert(not reorder:EndDrag(true)); assert(reorder:ReviewDetails().order=="a,b,c" and commits==3)
reorder:BeginDrag(2); assert(reorder:MoveDrag(1,true)); assert(reorder:EndDrag(true)); assert(reorder:ReviewDetails().order=="b,a,c" and commits==4)
reorder:SetEntries({{id="d",label="D"},{id="e",label="E"}}); assert(reorder:ReviewDetails().order=="d,e" and commits==4)
local editorList=C.ReorderList(ctx,p,460,{{id="one",label="One"},{id="two",label="Two"}},nil,{editorWidth=112,
    createEditor=function(host) host.input=C.Input(ctx,host,112,"") end,
    bindEditor=function(host,item) host.input:SetText(item.id) end})
assert(editorList.rows[1].editor.input:GetText()=="one"); editorList:Move(1,1); assert(editorList.rows[1].editor.input:GetText()=="two")
local cancelled,accepted=0,0
local pop=C.Popover(ctx,p,{title="Confirm",onCancel=function() cancelled=cancelled+1 end,onAction=function() accepted=accepted+1 end})
pop:Open(); pop:ReviewAction(false); pop:Open(); pop:ReviewAction(true); assert(cancelled==1 and accepted==1)
local destroy=C.Button(ctx,p,"Remove",120,"destructive",nil)
local info=destroy:ReviewDetails(); assert(info.variant=="destructive" and info.enabled and not info.hover and not info.pressed and not info.focused)
local danger={ctx:Color("error")}; assert(destroy.text.color[1]==danger[1] and destroy.text.color[2]==danger[2] and destroy.text.color[3]==danger[3])
assert(destroy.children[1]:GetTexture()==D.Asset("Controls/button_primary_left"),"destructive uses the authored primary slices")
destroy:Fire("OnEnter"); assert(destroy:ReviewDetails().hover)
destroy:Fire("OnMouseDown"); assert(destroy:ReviewDetails().pressed)
destroy:Fire("OnMouseUp"); assert(not destroy:ReviewDetails().pressed)
destroy:SetFocused(true); assert(destroy:ReviewDetails().focused)
destroy:SetEnabled(false); info=destroy:ReviewDetails(); assert(not info.enabled and not info.focused and not info.hover and not info.pressed)
c.GetPhysicalScreenSize=function() return 1920,1080 end
local floating=C.Floating(ctx,p); floating:SetSize(230,120)
assert(#floating.surfaceBorder==8 and floating.surfaceAsset=="Controls/button_neutral","floating surface uses approved authored rim slices")
local physicalCorner=floating.surfaceCorner*D.PixelsPerUnit(floating)
assert(math.abs(physicalCorner-math.floor(physicalCorner+.5))<.01,"floating corners use integral physical pixels")
local corner=floating.surfaceCorner
local function CheckFloating(width,height)
    floating:SetSize(width,height);floating:Fire("OnSizeChanged")
    assert(floating.surfaceCorner==corner,"resizing stretches rails while preserving corner size")
    local inset=corner/2
    -- Both interior rectangles must leave the four chamfers to the authored rim.
    -- Inspect their actual two anchors so a full-size backing cannot regress unnoticed.
    for i=1,2 do
        local points=floating.children[i].points
        local tl,br=points[1],points[2]
        assert(#points==2 and tl[1]=="TOPLEFT" and tl[2]==floating and tl[3]=="TOPLEFT"
            and tl[4]==inset and tl[5]==-inset,"floating interior stays within top and left rim")
        assert(br[1]=="BOTTOMRIGHT" and br[2]==floating and br[3]=="BOTTOMRIGHT"
            and br[4]==-inset and br[5]==inset,"floating interior stays within bottom and right rim")
    end
    assert(#floating.children==10,"floating surface has only its contained interior and eight rim slices")
end
CheckFloating(142,42)
CheckFloating(460,300)
floating.GetEffectiveScale=function() return .8 end
corner=D.SnapLength(6,D.PixelsPerUnit(floating))
CheckFloating(142,42)
CheckFloating(460,300)
local status=C.Status(ctx,p,"pending","Waiting"); status:SetStatus("error","Not met"); assert(status:ReviewDetails().state=="error")
local drop=C.DropSlot(ctx,p,160,100); drop:SetState("valid"); assert(drop:ReviewDetails().state=="valid")
c.TwichUI.Artwork={Check=function(ref) return {kind=ref.kind,id=ref.id} end, Draw=function(texture,ref,size) texture:SetTexture(ref.id); texture:SetSize(size/2,size); return true end}
assert(drop:SetArtwork({kind="art",id="shield"}) and drop:ReviewDetails().artwork=="art:shield" and drop:ReviewDetails().artworkVisible)
drop:SetState("invalid"); assert(not drop:ReviewDetails().artworkVisible and drop:ReviewDetails().artwork=="")
ctx:ClosePopovers(); assert(c.TwichUIDB.ui.sentinel=="preserve")
Load("design/Production.lua")
local Q=c.TwichUI.QuietForged
local originalClick=0
local existing=Frame("Button",nil,p); existing:SetSize(120,32); existing.text=C.Text(ctx,existing,"body","Save")
existing:SetScript("OnClick",function() originalClick=originalClick+1 end)
local skin=Q.Button(existing,"primary"); assert(Q.Button(existing,"primary")==skin,"skin reused")
existing:Fire("OnClick"); assert(originalClick==1,"existing input callback preserved")
Q.Font(existing.text,"sectionTitle",17)
assert(Q.Context(existing):FontStatus(existing.text)=="assigned","explicit font size audited")
local row=Frame("Button",nil,p); row:SetSize(300,40)
local rowSkin=Q.Row(row,{managed=true}); rowSkin:SetSelected(true); assert(rowSkin.sel:IsShown())
local scroll=Frame("Slider",nil,p); scroll:SetSize(14,150)
scroll:SetThumbTexture(scroll:CreateTexture()); scroll:GetThumbTexture():SetSize(14,24)
assert(Q.ScrollRail(scroll)==Q.ScrollRail(scroll),"native scrollbar skin reused")
local navigation=Frame("Button",nil,p); navigation:SetSize(180,38)
local navSkin=Q.Row(navigation,{variant="navigation",managed=true})
navSkin:SetSelected(true); assert(navSkin.sel[1]:IsShown(),"navigation selection artwork visible")
navigation:Fire("OnMouseDown"); navigation:Fire("OnMouseUp")
assert(navSkin.sel[1]:IsShown(),"press release retains navigation selection")
local viewport=Frame("ScrollFrame",nil,p); viewport:SetSize(300,200)
local oldRail=Frame("Slider",nil,viewport); oldRail:SetSize(14,200)
oldRail.ScrollUpButton=Frame("Button",nil,oldRail); oldRail.ScrollDownButton=Frame("Button",nil,oldRail)
viewport.ScrollBar=oldRail
Q.Scroll(viewport,{shared=true})
assert(viewport.ScrollBar~=oldRail and not oldRail:IsShown(),"shared rail replaces complete template decoration")
oldRail:Show(); assert(not oldRail:IsShown(),"native template cannot reveal retired rail")
viewport.ScrollBar:SetMetrics(1000,200,0); viewport.ScrollBar:MoveBy(84)
assert(viewport:GetVerticalScroll()==84,"shared rail drives original viewport scroll")
local sameRail=viewport.ScrollBar; Q.Scroll(viewport,{shared=true}); assert(viewport.ScrollBar==sameRail,"shared rail reused")
for key in pairs(Q.Context(existing).assets) do assert(c.TwichUI.DesignTheme.Asset(key),key) end
assert(c.TwichUIDB.ui.sentinel=="preserve")
print("PASSED: shared interaction factories and scratch transactions")

local revealHost=c.CreateFrame("Frame",nil,p)
local reveal=C.BindReveal(ctx,revealHost)
ctx:Set("motion.reduced",true);reveal();assert(revealHost:GetAlpha()==1,"reduced reveal is immediate")
ctx:Set("motion.reduced",false);reveal();assert(revealHost:GetAlpha()>=.9,"reveal never hides the interactive content")
revealHost:Hide();assert(revealHost:GetAlpha()==1,"hidden reveal settles without a persistent driver")
ctx:Stop();assert(ctx:Active()==0)
