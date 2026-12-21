-- Actual production reader + existing Market page, with independent price/state expectations.
local c,g=dofile(TESTS..'auction_mock.lua')
local W,m=dofile(TESTS..'auction_market_fixture.lua')(c)
local B,J,A=W.Bridge,W.BridgeCodec,W.AuctionUI
local function fingerprint(v)
    if type(v)~='table' then return tostring(v) end
    local keys={};for k in pairs(v) do keys[#keys+1]=k end;table.sort(keys,function(a,b)return tostring(a)<tostring(b)end)
    local out={};for _,k in ipairs(keys) do out[#out+1]=tostring(k)..'='..fingerprint(v[k]) end;return '{'..table.concat(out,',')..'}'
end
local before=fingerprint(c.TwichUIWorkshopDB)..fingerprint(c.TwichUIDB)
local native,loads=0,0
c.C_AuctionHouse=setmetatable({},{__index=function(_,key)return function()native=native+1;error('forbidden AH '..key)end end})
c.ReloadUI=function()error('forbidden reload')end
c.C_AddOns={LoadAddOn=function()loads=loads+1;error('unexpected addon load')end}
local function packet(generation)
    local h=J.Copy(generation);h.records=nil
    local raw={transport_version=1,manifest=J.Encode(h),records={},receipt=J.Encode(setmetatable({schema_version=1,generation_id=h.generation_id,desktop_build='synthetic-ui',completed_at='2026-11-16T23:59:59Z'},J.OBJECT))}
    for i,r in ipairs(generation.records) do raw.records[i]=J.Encode(r) end
    return raw
end
local function file(name)
    local f=assert(io.open(TESTS..'fixtures/market_bridge_scoped_l1/fixtures/'..name));local value=J.Parse(f:read('*a'));f:close();return value
end
local function drain(raw,good)
    B.Begin(raw)
    for i=1,200000 do local ok,why=B.Step();if why~='loading' then assert(ok==good,why);return end end
    error('reader did not finish')
end
-- The retired destination cannot hide the scoped service's evidence or
-- reinterpret unknown/absent/excluded identities as a base-item reference.
assert(A.pages.market==nil)
local function open(item,key,metric,days)
 return W.ServerMarket.Project(item,key,metric or 'recent',days or 14)
end
local artifact=os.getenv('L3_MARKET_ARTIFACT')
if artifact then
 -- Existing trusted publisher acceptance artifact; never a runtime data import.
 assert(loadfile(artifact))();c.TwichUIMarketData=TwichUIMarketData
 drain(c.TwichUIMarketData,true)
 local variants=B.Variants(2589);assert(#variants==1)
 local x=open(2589,variants[1]);assert(x.record and #x.series.points==2)
 assert(x.series.points[1].price==100 and x.series.points[2].price==140)
 assert(x.facts.mval.value==100 and x.facts.hist==nil)
 local historical=B.Variants(2);assert(B.Availability(2,historical[1]).state=='observed_absent')
 x=open(2,historical[1]);assert(x.availability.state=='observed_absent'and x.facts.recent==nil)
 local bids=B.Variants(123);assert(B.Availability(123,bids[1]).state=='supply_only')
 x=open(123,bids[1]);assert(x.facts.recent==nil and x.facts.supply.items==2)
 assert(B.Availability(2589,J.SHA('{"bonus_lists":[9],"id":2589}')).state=='outside_scope')
else
 local generation=file('scoped.json');local raw=packet(generation);c.TwichUIMarketData=raw;drain(raw,true)
 local x=open(10001,generation.records[2].variant_key)
 assert(#x.series.points==2 and x.series.points[1].price==100)
 assert(x.scope.type=='explicit_variants'and #x.series.gaps==1 and x.history.scope.scope_complete,'scoped history completeness/gaps changed')
 x=open(10000,generation.records[1].variant_key)
 assert(x.availability.state=='observed_absent'and x.facts.recent==nil,'observed absence cannot become a zero or price')
 x=open(10003,generation.records[4].variant_key)
 assert(x.availability.state=='supply_only'and x.facts.supply.items==10 and x.facts.recent==nil)
 local source=file('source.json');local excluded=source.records[#source.records]
 x=open(excluded.item_id,excluded.variant_key)
 assert(x.why=='outside_scope'and x.record==nil and x.series==nil and x.variant==excluded.variant_key)
 assert(W.ServerMarket.AvailabilityText(x.why)=='Market history not included in this update.')
 assert(open(10001,string.rep('f',64)).why=='outside_scope')
 local unknown=file('unknown-scoped.json');raw=packet(unknown);c.TwichUIMarketData=raw;drain(raw,true)
 x=open(unknown.records[1].item_id,unknown.records[1].variant_key)
 assert(x.availability.state=='unknown_coverage'and x.facts.recent==nil,'unknown coverage must remain distinct from absence')
end
local evidence=W.ServerMarket.Evidence(2147483647,string.rep('f',64))
assert(evidence.state=='outside_scope'and evidence.recent==nil and evidence.market==nil and evidence.summary_coverage=='unavailable')
assert(not evidence.local_competition and evidence.role=='external_evidence')
local old=B.Status().generation
local broken={transport_version=1,manifest='{}',records={},receipt='{}'}
c.TwichUIMarketData=broken;drain(broken,false);assert(B.Status().generation==old,'replacement rejection lost validated history')
assert(B.Compatibility()and B.Compatibility().compatible and B.Status().compatibility_message,'inline consumers retain rejected-replacement guidance and the previous valid contract')
local raw=packet(file('unknown-scoped.json'))
local future={transport_version=1,records=raw.records,receipt=raw.receipt}
local header=J.Parse(raw.manifest);header.schema_version=4;future.manifest=J.Encode(header)
c.TwichUIMarketData=future;drain(future,false)
assert(B.Status().generation==old and B.Compatibility().compatible and B.Status().compatibility_message)
assert(B.Status().compatibility_message:find('Update TwichUI',1,true),'future schema retains actionable update guidance')
assert(B.CompatibilityText(true):find('reader contract',1,true),'diagnostic provenance remains available')
local slices=B.Status().slices
for i=1,10 do local x=open(2147483647,string.rep('f',64));assert(x.why=='outside_scope')end
assert(B.Status().slices==slices and not B.Status().loading,'completed retained generation revalidated on read')
assert(B.Status().cache_entries<=B.CACHE_MAX)
assert(before==fingerprint(c.TwichUIWorkshopDB)..fingerprint(c.TwichUIDB)and native==0 and loads==0,'history research changed data or native state')
assert(W.AuctionMarketData.Project(10,m,14).facts.min.value==20200,'local source survives server rejection')
-- Typed local daily history remains available independently of the removed UI.
local history=W.Market.History
W.Market.History=function()
 local h={points={},gaps={},basis='synthetic typed local daily history'}
 for day=19941,20000 do h.points[#h.points+1]={kind='day',from=day,to=day,v=100}end
 return h
end
W.AuctionMarketData.Clear()
local localProjection=W.AuctionMarketData.Project(10,m,60)
assert(#localProjection.series.points==60,'local history window was truncated by UI removal')
-- The inline Browse history consumes this retained local evidence even when
-- the external source has previously been selected or rejected.
local inline=A.Browse.HistoryFor(10,false,m,false,{market=m.key})
assert(inline.state=='chart' and inline.series and #inline.series.points==14 and inline.label:find('Your scans',1,true),
    'the replacement Browse chart lost local evidence')
W.Market.History=history
print('PASSED: retained scoped history, exact absence/unknown/exclusion, compatibility and local isolation')
