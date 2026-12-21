AUCTION_MOCK_OPTIONS={quietForged=true}
local c,g=dofile(TESTS..'auction_mock.lua')
local R=c.TwichUI;local A=R.Workshop.AuctionUI
assert(A.Show())
-- This lightweight client model does not dispatch EditBox text events itself.
local create=c.CreateFrame
c.CreateFrame=function(kind,...)
 local f=create(kind,...)
 if kind=="EditBox" then
  local set=f.SetText
  f.SetText=function(self,value) set(self,value);local changed=self:GetScript("OnTextChanged");if changed then changed(self,false) end end
 end
 return f
end
local value='sword';local choices={{'all','All','npc:balance-scales',0},{'weapons','Weapons','auction:weapon-two-hand-sword',0},{'sword','Swords','auction:weapon-two-hand-sword',1},{'disabled','Unavailable',nil,1,disabled=true}}
local b=A.Dropdown(A.Frame(),240,function()return choices end,function()return value end,function(v)value=v end,{search=true,art=true,width=300})
assert(b.PopupFrame and b.ReviewDetails,'actual gallery dropdown API')
b:OpenMenu();assert(b:ReviewDetails().selectedRows==1)
assert(b:ReviewDetails().selectedIcon:find('weapon%-two%-hand%-sword'),'selected illustrated icon retained')
b:ReviewSearch('sword');assert(b:ReviewDetails().visibleRows==1 and b:ReviewRow(1).entry.depth==1,'hierarchical search retains identity/depth')
b:ReviewChoose(1);assert(value=='sword' and not b:IsMenuOpen())
b:OpenMenu();b:ReviewChoose(4);assert(value=='sword' and b:IsMenuOpen(),'disabled option cannot change value')
b:CloseMenu();choices[#choices+1]={'new','New category'};b:Refresh();b:OpenMenu();assert(b:ReviewDetails().visibleRows==5,'dynamic domain options refresh')
b:ReviewChoose(5);assert(value=='new')
local chosen={A=true}
local multi=R.DesignComponents.Dropdown(R.QuietForged.Context(A.Frame()),A.Frame(),200,{'A','B','C'},chosen,function(v)chosen=v end,{multiple=true})
multi:OpenMenu();multi:ReviewChoose(2);assert(chosen.A and chosen.B and multi:IsMenuOpen(),'multiple choices independent and remain open')
multi:ReviewChoose(1);assert(not chosen.A and chosen.B);assert(multi:ReviewDetails().selectedRows==1)
local bool=false
local boolean=R.QuietForged.Dropdown(A.Frame(),150,function()return {{false,"Off"},{true,"On"}}end,function()return bool end,function(v)bool=v end)
boolean:OpenMenu();assert(boolean:ReviewDetails().selection=="false");boolean:ReviewChoose(2);assert(bool==true)
bool=false;boolean:Refresh();assert(boolean:ReviewDetails().selection=="false")
A.CloseDropdown();assert(not b:IsMenuOpen());A.Hide();assert(not multi:IsMenuOpen())
A.Show()
R.Adventure={}
local load=assert(loadfile(ROOT.."adventure/UI.lua"));setfenv(load,c);load()
local adventure=R.Adventure.UI
local calls=0
local popup=adventure.Menu(A.Frame(),"Choices",{{text="Keep open",checked=false,keep=true,action=function() calls=calls+1 end},{text="Disabled",disabled=true,action=function() error("disabled") end}},240)
assert(popup.menuController,"Adventure uses canonical menu renderer")
popup.menuController:ReviewChoose(1);assert(calls==1 and popup:IsShown(),"keep-open context action preserved")
popup.menuController:ReviewChoose(2);assert(calls==1)
adventure.CloseMenu();assert(not adventure.MenuShown())
local options={};for i=1,1000 do options[i]={value=i,label="Option "..i} end
local large=R.DesignComponents.Dropdown(R.QuietForged.Context(A.Frame()),A.Frame(),200,options,1,nil,{maxRows=6})
large:OpenMenu();local popup=large:PopupFrame()
assert(#popup.rows<=7 and large:ReviewDetails().visibleRows==1000,"large option sets retain all values with bounded row pool")
local sf=popup.rows[1]:GetParent():GetParent()
sf.GetVerticalScrollRange=function() return 32000 end
large:ReviewScroll(640)
local scrolled=sf:GetScript("OnVerticalScroll");if scrolled then scrolled(sf,640) end
assert(popup.rows[1].entry.value==21,"scrolled pool rebinds to absolute option identity")
large:CloseMenu();A.Hide()
print('PASSED: canonical production dropdown identities, icons, hierarchy/search, disabled, dynamic and multiple selection')
