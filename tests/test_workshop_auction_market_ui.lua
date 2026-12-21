-- Legacy research links reach inline Browse history without losing context or
-- invoking a live auction request. The Market service/data contracts remain.
local c,g=dofile(TESTS.."auction_mock.lua")
local W,m,now=dofile(TESTS.."auction_market_fixture.lua")(c)
local A,D=W.AuctionUI,W.AuctionMarketData
local n=0
local function same(a,b,why) n=n+1;assert(a==b,(why or "").." expected "..tostring(b)..", got "..tostring(a)) end
local native=0
c.C_AuctionHouse=setmetatable({GetItemKeyInfo=function() return nil end},{__index=function(_,key)return function()native=native+1;error("native "..key)end end})
assert(A.Show());same(A.pages.market,nil,"retired page is not registered");same(A.nav.market,nil,"no Market navigation destination")
local original,seen=A.OpenBrowse
A.OpenBrowse=function(item,quantity,opt) seen={item=item,quantity=quantity,opt=opt};return true end
local key={itemID=10,itemLevel=0,itemSuffix=4,battlePetSpeciesID=0}
assert(A.OpenMarket(10,{market=m.key,itemKey=key,live=true,named=true}))
same(seen.item,10);same(seen.quantity,nil);same(seen.opt.market,m.key)
same(seen.opt.itemKey.itemSuffix,4,"native variant identity retained");same(seen.opt.variant,true)
same(seen.opt.live,nil,"history route cannot opt into live search");same(seen.opt.named,nil)
same(seen.opt.historyOnly,true)
local serverVariant=string.rep("a",64)
assert(A.OpenMarket(10,{market="server",serverVariant=serverVariant}))
same(seen.opt.market,"server");same(seen.opt.serverVariant,serverVariant)
same(A.OpenMarket(10,{itemKey={itemID=11}}),false,"cross-item native identity rejected")
same(A.OpenMarket(0),false);same(A.OpenMarket(10,"invalid-options"),false)
assert(W.ServerMarket.Open(10,serverVariant));same(seen.opt.market,"server");same(seen.opt.serverVariant,serverVariant,"Opportunities/ServerMarket deep link preserves exact source")
A.OpenBrowse=original
assert(A.Go("market"));same(A.Mode(),"browse");same(A.Page("market"),nil,"old active-page route constructs no Market frame")
local function Settle()
 for i=1,1500 do FlushTimers();local p=A.Page("browse");if p and not p.job then return p end end
 error("historical Browse route did not settle")
end
assert(A.OpenMarket(10,{market="Realm|Horde",live=true}));local browse=Settle()
same(browse.researchMarketKey,"Realm|Horde");same(browse.market.key,"Realm|Horde","explicit saved house retained")
same(browse.rows[1].unit,900,"historical source never falls back to automatic prices")
-- The inline detail replaced the variant Advisor action. Selecting an exact
-- native variant must still avoid the base-item advice service.
local row=browse.rows[1]
local oldKey=row.itemKey
row.itemKey=key
local decide=W.AdvisorData.Decide
W.AdvisorData.Decide=function()error("exact variant requested base-item advice")end
A.Browse.Select(10,"10:0:4:0")
same(browse.detail.recommendation.text,"Variant-specific advice unavailable","inline variant excludes base-item advice")
W.AdvisorData.Decide=decide
row.itemKey=oldKey
local frames=#c.testFrames
for i=1,5 do assert(A.Go("market"));Settle();assert(A.Go("browse"));Settle() end
same(#c.testFrames,frames,"legacy route reuses the Browse window")
-- Underlying long-window, exact-variant and explicit-unavailable services survive
-- removal of their former full-page presentation.
local localHistory=D.Project(10,m,120,{now=now})
same(#localHistory.series.groups>0,true,"retained aggregate ranges")
local variant=D.Project(10,m,14,{now=now,variant=true})
same(variant.history,nil);same(variant.facts.min,nil,"suffix variant cannot borrow a base price")
same(D.Project(10,D.Resolve("absent"),14,{now=now}).facts.nomarket,true)
A.Hide();same(A.Snapshot().events,0);same(native,0,"history links never send native operations")
print("PASSED: retired Market route and inline history context "..n.." checks")
