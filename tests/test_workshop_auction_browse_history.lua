-- Source-specific UI uses the real reader/adapter; local pricing calls are sentinels.
local c,g,Press=dofile(TESTS.."auction_mock.lua")
local W,m,now=dofile(TESTS.."auction_market_fixture.lua")(c)
local B,J,A=W.Bridge,W.BridgeCodec,W.AuctionUI
local function fingerprint(v)
    if type(v)~='table' then return tostring(v) end
    local keys={};for k in pairs(v) do keys[#keys+1]=k end;table.sort(keys,function(a,b)return tostring(a)<tostring(b)end)
    local out={};for _,k in ipairs(keys) do out[#out+1]=tostring(k)..'='..fingerprint(v[k]) end;return '{'..table.concat(out,',')..'}'
end
local db=c.TwichUIWorkshopDB;local before=fingerprint(db)
local f=assert(io.open(TESTS..'fixtures/market_bridge_v1/source-canonical-generation.json'));local generation=J.Parse(f:read('*a'));f:close()
local h=J.Copy(generation);h.records=nil
local raw={transport_version=1,manifest=J.Encode(h),records={},receipt=J.Encode(setmetatable({schema_version=1,generation_id=generation.generation_id,desktop_build='synthetic-ui-test',completed_at='2026-11-15T13:00:00Z'},J.OBJECT))}
for i,r in ipairs(generation.records) do raw.records[i]=J.Encode(r) end
local loads,native=0,0
c.C_AddOns={LoadAddOn=function(name)loads=loads+1;assert(name=='TwichUI_MarketData');c.TwichUIMarketData=raw;return true end}
c.C_AuctionHouse=setmetatable({},{__index=function(_,k)return function()native=native+1;error('forbidden AH '..k)end end})
assert(not B.Status().ready and loads==0)
A.Show('market')
local function settle()
    for i=1,3000 do FlushTimers();local p=A.Page('market');if p and not p.job and not B.Status().loading then return p end end
    error('external Market UI did not settle')
end
settle();assert(loads==0,'ordinary Workshop/Market navigation loads bridge')
local early=A.Browse.HistoryFor(2589,false,nil)
assert(early.state=='loading' and early.text:find('Loading',1,true) and not early.series,'selecting an item starts the Market load and reports loading, not an empty history')
assert(A.Browse.HistoryFor(2589,false,nil,true).state=='unavailable','a load that never finishes ends as unavailable, not loading forever')
local oldPrice,oldValue,oldHistory=W.Market.Price,W.Market.Value,W.Market.History
W.Market.Price=function()error('external catalog read local price')end
W.Market.Value=function()error('external detail read local valuation')end
W.Market.History=function()error('external chart read local history')end
A.Market.Filter('marketKey','server');local p=settle()
assert(p.failed==nil and loads==1 and #p.rows==2)
-- Combined AH catalogs must refilter the retained external identities, rather
-- than rediscover them or call local prices when metadata arrives later.
local catalog=p.catalog;local enumerate=B.EachItem;local enumerations=0
B.EachItem=function(...) enumerations=enumerations+1;return enumerate(...) end

-- Browse's history lookup: honest states, never a guessed variant.
local HF=A.Browse.HistoryFor
assert(HF,"Browse exposes its history lookup")
local single
B.EachItem(function(item) local v=B.Variants(item,100);if #v==1 then single=single or item end end)
assert(single,"fixture has an item with exactly one variant")
local y=HF(single,false,nil)
assert(y.state=="chart" and y.label:find("only variant",1,true) and #y.series.points>0,"one server variant: charted and labelled as the only variant")
local none=HF(999999,false,nil)
assert(none.state=="none" and not none.series,"unknown item: genuinely no history")
local realVariants=B.Variants
B.Variants=function(item,limit) return {"a","b"},false end
local m=HF(single,false,nil)
B.Variants=realVariants
assert(m.state=="unavailable" and m.text:find("2 variants",1,true) and not m.series,"several server variants: never picks one for the player")
B.Variants=function() return nil,"loading" end
local ld=HF(single,false,nil);local to=HF(single,false,nil,true)
B.Variants=realVariants
assert(ld.state=="loading" and not ld.series,"a partition still validating reads as loading, never as 'no history'")
assert(to.state=="unavailable","and a partition that never finishes ends as unavailable")
print("PASSED: Browse history lookup states (fixture)")
