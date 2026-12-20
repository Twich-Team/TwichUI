-- Actual shared submenu + existing list controller; synthetic client only.
AUCTION_MOCK_OPTIONS={quietForged=true}
local c,g,Press=dofile(TESTS..'auction_mock.lua')
local R=c.TwichUI;local W=R.Workshop;local A,L=W.AuctionUI,W.AuctionLists
assert(A.Show())
local one=L.Create('Supplies');local two=L.Create('Crafting')
local item,suffix=10,7
local changed=0
local function choices() return A.ListMenuEntries(A.Frame(),item,suffix,function() changed=changed+1 end) end
local menu=R.DesignComponents.ContextMenu(R.QuietForged.Context(A.Frame()),A.Frame(),240,{{label='Manage lists',maxEntries=L.MAX_LISTS+1,children=choices}})
local function open() menu:OpenMenu();menu:ReviewChoose(1) end
open();assert(menu:ReviewRow(1).entry.checked==false);menu:ReviewChoose(1)
assert(L.Has(one,'10:7') and not L.Has(one,'10:0'),'exact suffix retained')
open();assert(menu:ReviewRow(1).entry.checked and menu:ReviewRow(1).mark:IsShown(),"membership checkmark visible");menu:ReviewChoose(2)
assert(L.Has(one,'10:7') and L.Has(two,'10:7'),'multiple memberships supported')
open();assert(menu:ReviewRow(1).entry.checked and menu:ReviewRow(2).entry.checked)
menu:ReviewChoose(1);assert(not L.Has(one,'10:7') and L.Has(two,'10:7'))
open();menu:ReviewChoose(3)
local chooser=A.SaveMenu();assert(chooser.creating and chooser.name:HasFocus(),'create uses original bookmark chooser')
chooser.name:SetText('New supply list');chooser.name:GetScript('OnEnterPressed')(chooser.name)
assert(#L.Lists()==3 and L.Has(L.Lists()[3].id,'10:7'),'create adds selected exact item')
open();assert(menu:ReviewRow(3).entry.label=='New supply list' and menu:ReviewRow(3).entry.checked,'cached submenu refreshes new list')
menu:CloseMenu()
for i=1,8 do assert(L.Create('Extra '..i)) end
open();assert(menu:ReviewDetails().submenuDepth>=1,'provider submenu survives growing list catalog')
menu:CloseMenu()
item,suffix=11,0;open();assert(not menu:ReviewRow(2).entry.checked,'rebound item cannot inherit checkmarks')
menu:ReviewChoose(1);assert(L.Has(one,'11:0'),'grouped identity retains base semantics')
assert(changed>=5,'membership changes notify caller')
assert(not A.TrackButton and not A.Page('browse').detail.more,'tracking integration absent')
A.Go('shopping');assert(not A.Page('shopping').detail.track,'shopping tracking control removed')
A.Hide();assert(not menu:IsMenuOpen(),'window cleanup dismisses submenu')
print('PASSED: context submenu multiple memberships, creation, identity and refresh (synthetic)')
