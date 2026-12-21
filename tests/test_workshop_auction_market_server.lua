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
-- The retired page is absent; explicit reader use remains display-only.
assert(A.pages.market==nil)
local function settle()
 for i=1,3000 do FlushTimers();if not B.Status().loading then return end end
 error('external history service did not settle')
end
local oldPrice,oldValue,oldHistory=W.Market.Price,W.Market.Value,W.Market.History
W.Market.Price=function()error('external catalog read local price')end
W.Market.Value=function()error('external detail read local valuation')end
W.Market.History=function()error('external chart read local history')end
B.Load();settle();assert(B.Status().ready and loads==1)
local function finish(job)
 for i=1,3000 do local done,why=job:Step();assert(not why,why);FlushTimers();if done then return job end end
 error('external catalog did not finish')
end
local catalog=finish(W.ServerMarket.Catalog({}))
assert(#catalog.rows==2)
local enumerate=B.EachItem;local enumerations=0
B.EachItem=function(...)enumerations=enumerations+1;return enumerate(...)end
local filtered=finish(W.ServerMarket.Catalog({catalog=catalog.catalog,query='2589'}))
assert(#filtered.rows==1 and filtered.catalog[2589]==catalog.catalog[2589] and enumerations==0,'completed external identities must be reused')
for _,row in ipairs(catalog.rows)do assert(row.unit==nil and row.actionable==false,'external research cannot acquire a local actionable price')end
B.EachItem=enumerate
local M=W.ServerMarket
local aggregate=M.Project(2589,'','recent',14)
assert(aggregate.record==nil,'item aggregate silently picked a server variant')
local key=generation.records[2].variant_key
local x=M.Project(2589,key,'recent',14)
assert(x.record.variant_key==key and #x.series.points==2)
assert(x.series.points[1].price==100 and x.series.points[2].price==120)
assert(x.history.points[1].at=='2026-11-14T12:00:00.123456Z')
assert(M.Project(2589,key,'supply',14).series.points[1].price==10)
assert(M.Project(2589,string.rep('f',64),'recent',14).record==nil)
local file=assert(io.open(TESTS..'fixtures/market_bridge_v1/partial-unknown-generation.json'));local partial=J.Parse(file:read('*a'));file:close()
local header=J.Copy(partial);header.records=nil
local packet={transport_version=1,manifest=J.Encode(header),records={},receipt=J.Encode(setmetatable({schema_version=1,generation_id=partial.generation_id,desktop_build='synthetic-history-test',completed_at='2026-11-15T13:00:00Z'},J.OBJECT))}
for i,r in ipairs(partial.records)do packet.records[i]=J.Encode(r)end
c.TwichUIMarketData=packet;B.Begin(packet)
for i=1,3000 do local ok,why=B.Step(3);if why~='loading'then assert(ok);break end end
x=M.Project(2589,key,'recent',14);assert(#x.series.points==1 and x.series.metric=='recent')
local supply=M.Project(2589,key,'supply',14);assert(supply.series.metric=='supply' and #supply.series.points==1)
-- The retired Market page used this same chart renderer. A resize still
-- must preserve the caller's metric-specific formatter and observation basis.
W.UI.Init()
local chart=W.UI.AdvancedMarketChart(c.UIParent,260,160)
local function SupplyText(value)return tostring(value)..' items' end
chart:Set(supply.series,SupplyText,'server-supply')
chart:SetWidth(320)
chart:GetScript('OnSizeChanged')(chart)
assert(chart.format==SupplyText and chart.data.metric=='supply' and chart.series.basis==supply.series.basis,
    'resizing external supply replaced its formatter or evidence')
chart:Hide()
local minimum=M.Project(2589,key,'minimum',14);assert(minimum.series.metric=='minimum')
assert(x.series.points[1].provenance and x.source=='market_server','external provenance remains distinct from local minima')
assert(c.TwichUIWorkshopDB==db and fingerprint(db)==before and native==0 and loads==1,'research altered local data or native AH')
W.Market.Price,W.Market.Value,W.Market.History=oldPrice,oldValue,oldHistory
assert(W.AuctionMarketData.Project(10,m,14,{now=now}).facts.min.value==20200,'local history remains intact')
assert(B.Status().cache_entries<=B.CACHE_MAX)
print('PASSED: retained server history service, exact variants/metrics and local isolation after Market UI removal')
