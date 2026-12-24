-- Canonical renderers and retained native scroll callbacks; synthetic only.
AUCTION_MOCK_OPTIONS={quietForged=true}
local c,g=dofile(TESTS..'auction_mock.lua')
local R=c.TwichUI;local C,Q=R.DesignComponents,R.QuietForged
local f=c.CreateFrame('Frame',nil,c.UIParent);f:SetSize(500,400);f:Show()
local ctx=Q.Context(f)
local nav=C.Navigation(ctx,f,'Dungeons',210,nil,{height=36,icon=133784,count=4})
assert(nav.quietForgedNavigation and nav.badge)
assert(not nav.quietForgedNavigation[1]:IsShown(),'unselected navigation has no ordinary button face')
nav:SetSelected(true);assert(nav.quietForgedNavigation[1]:IsShown())
local existing=c.CreateFrame('Button',nil,f);existing:SetSize(210,36);existing.text=existing:CreateFontString()
local native=Q.Navigation(existing);native:SetSelected(true);assert(existing.navigationSelected and native[1]:IsShown())
existing:SetHeight(48)
existing:Fire('OnSizeChanged',210,48)
assert(native[1]:GetHeight()==48 and native[3]:GetHeight()==48,'navigation selection artwork follows wrapped label row height')
native:SetSelected(false);assert(not native[1]:IsShown())
local late=c.CreateFrame('Button',nil,f);late:SetSize(200,32);late.GetFontString=function() return nil end
local deferred=Q.Navigation(late)
late.text=late:CreateFontString();late.text:SetText('Late label');late:SetSelected(true)
assert(deferred.labelRegion==late.text,'late-built navigation label binds to actual renderer')
local tab=C.Tab(ctx,f,'History',100,nil,26);tab:SetSelected(true)
assert(tab.designChoice and tab.marker:GetHeight()==2,'tabs have canonical bottom marker')
assert(tab.quietForgedNavigation==nil,'tabs are not navigation')
tab:SetText('History (4)');assert(tab:GetText()=='History (4)')
local strip=C.Tabs(ctx,f,240,{'One','Two'},'One')
assert(strip.buttons[1].designChoice and strip.buttons[1].marker:GetHeight()==tab.marker:GetHeight(),'same choice renderer')
local scroll=c.CreateFrame('ScrollFrame',nil,f);scroll:SetSize(240,100)
scroll.GetVerticalScrollRange=function() return 300 end
local old=c.CreateFrame('Slider',nil,scroll);old.scrollStep=24
old.ScrollUpButton=c.CreateFrame('Button',nil,old);old.ScrollDownButton=c.CreateFrame('Button',nil,old)
scroll.ScrollBar=old
local callbacks=0
scroll:SetScript('OnVerticalScroll',function(self,value)
 callbacks=callbacks+1;self.ScrollBar.ScrollUpButton:SetEnabled(value~=0);self.ScrollBar.ScrollDownButton:SetEnabled(value<300)
end)
local wheel=function(self,delta) self.ScrollBar:SetValue(self.ScrollBar:GetValue()-delta*self.ScrollBar.scrollStep) end
scroll:SetScript('OnMouseWheel',wheel)
Q.Scroll(scroll,{shared=true})
assert(scroll.ScrollBar~=old and not old:IsShown(),'native ornamental rail retired')
assert(scroll.ScrollBar.ScrollUpButton==old.ScrollUpButton and not old.ScrollUpButton:IsShown(),'hidden native compatibility child')
scroll:GetScript('OnVerticalScroll')(scroll,24);assert(callbacks==1,'existing native/feature callback preserved')
assert(scroll:GetScript('OnMouseWheel')==wheel and scroll.ScrollBar.scrollStep==24)
scroll.ScrollBar:SetColors({.2,.3,.4},{.5,.6,.7});scroll.ScrollBar:SetColors(nil,nil)
print('PASSED: canonical navigation, tabs and native scrollbar compatibility')

for _,size in ipairs({20,28,38}) do
 local close=C.CloseButton(ctx,f,nil,size)
 assert(close.text:GetWidth()==size and close.text:GetHeight()==size)
 assert(close.text:GetWidth()>=C.TextWidth(close.text),'close glyph must not ellipsize')
 close:SetSize(size+4,size+4)
 for _,hook in ipairs(close.hooks.OnSizeChanged or {}) do hook(close,size+4,size+4) end
 assert(close.text:GetWidth()==size+4 and close:PreferredWidth()==size+4)
end
local changes=0
local check=C.Check(ctx,f,'Dungeon',false,function() changes=changes+1 end)
check:SetMixed(true);assert(check:GetMixed() and not check:GetValue())
check:GetScript('OnClick')(check)
assert(check:GetValue() and not check:GetMixed() and changes==1)
check:SetMixed(true);check:Disable();check:GetScript('OnClick')(check)
assert(check:GetMixed() and changes==1,'disabled mixed checkbox cannot commit')
check:Enable();check:SetValue(false);assert(not check:GetMixed())
local option=c.CreateFrame('Button',nil,f);option:SetSize(240,30)
local state=C.RowState(ctx,option,{variant='dropdown'})
assert(not state.marker,'dropdown choices do not inherit navigation markers')
state:SetSelected(true);option:SetHeight(38)

-- Model native wrapping, including its retained explicit-height constraint.
local body='Short explanation'
local anchor=c.CreateFrame('Button',nil,f);anchor:SetSize(100,28)
local tip=C.Tooltip(ctx,anchor,{title='Specialization',text=function() return body end,width=248})
for _,line in ipairs(tip.textLines) do
 line.text.GetStringHeight=function(self)
  assert(self:GetHeight()==0,'clear prior explicit height before intrinsic measurement')
  return math.ceil(#self:GetText()*7/self:GetWidth())*16
 end
end
tip:Open();local short=tip:GetHeight();tip:Close()
body=string.rep('A specialization explanation with readable details. ',8)
tip:Open();assert(tip:GetHeight()>short,'tooltip grows for wrapped content');tip:Close()
body='Short explanation';tip:Open();assert(tip:GetHeight()==short,'reused tooltip shrinks');tip:Close()
local oldWidth=c.UIParent:GetWidth();c.UIParent:SetWidth(150)
tip:Open();assert(tip:GetWidth()<=134,'tooltip width respects viewport');tip:Close();c.UIParent:SetWidth(oldWidth)

local events={}
R.UIFeedback={Play=function(event) events[#events+1]=event end}
check:SetValue(true);check:SetMixed(false)
assert(#events==0,'programmatic state synchronization stays silent')
check:GetScript('OnClick')(check);assert(#events==1 and events[1]=='select')
local close=C.CloseButton(ctx,f,function() end,28);close:GetScript('OnClick')(close)
assert(#events==2 and events[2]=='close')
local button=C.Button(ctx,f,'Apply',100,'secondary',function() end)
Q.Button(button);button:GetScript('OnClick')(button)
for _,hook in ipairs(button.hooks.OnClick or {}) do hook(button) end
assert(#events==3,'shared button and production adapter must not duplicate feedback')
print('PASSED: compact close geometry, mixed choices, intrinsic tooltip wrapping and interaction audio')
