-- Real production Bridge/ServerMarket/Market presentation; synthetic source only.
local c=dofile(TESTS..'auction_mock.lua')
local W=dofile(TESTS..'auction_market_fixture.lua')(c)
local B,Q,J,A=W.Bridge,W.Summary,W.BridgeCodec,W.AuctionUI
local f=assert(io.open(TESTS..(WORKSHOP_SUMMARY_HISTORY and 'fixtures/workshop_summary_v2/synthetic.json' or 'fixtures/workshop_summary_v1/synthetic.json')));local fixture=J.Parse(f:read('*a'));f:close()
local profile=c.TwichUIDB;local db=c.TwichUIWorkshopDB
local function fingerprint(t)
 if type(t)~='table' then return tostring(t) end
 local keys={};for k in pairs(t)do keys[#keys+1]=k end;table.sort(keys,function(a,b)return tostring(a)<tostring(b)end)
 local o={};for _,k in ipairs(keys)do o[#o+1]=tostring(k)..'='..fingerprint(t[k])end;return table.concat(o,'|')
end
local before=fingerprint(profile)..fingerprint(db)
-- A second real contract partition detects accidental whole-catalog work on focus.
local manifest=fixture.manifest;local extra=J.Parse(fixture.parts['29'])[1]
extra[1]=2590;extra[2]=J.SHA('{"id":2590}')
fixture.parts['30']=J.Encode(setmetatable({extra},J.ARRAY))
manifest.partitions[2]=setmetatable({bucket=30,bytes=#fixture.parts['30'],record_count=1,sha256=J.SHA(fixture.parts['30'])},J.OBJECT)
manifest.record_count=2;manifest.coverage.source_records=2;manifest.coverage.delivered_records=2
local body=J.Copy(manifest);body.generation_id=nil;manifest.generation_id=J.SHA(J.Encode(body))
local loads={}
c.C_AddOns={GetAddOnMetadata=function(_,field) return field=='X-TwichUI-Summary' and '1' end,LoadAddOn=function(name)
 loads[name]=(loads[name] or 0)+1
 if name=='TwichUI_MarketData' then
  c.TwichUIMarketData={summary_version=1,bank='A',manifest=J.Encode(manifest),receipt=J.Encode(setmetatable({schema_version=1,generation_id=manifest.generation_id,desktop_build='synthetic-presentation',completed_at='2026-11-18T00:00:00Z'},J.OBJECT))}
 elseif name=='TwichUI_MarketPartA29' or name=='TwichUI_MarketPartA30' then c.TwichUIMarketParts=c.TwichUIMarketParts or {};local bucket=name:sub(-2);c.TwichUIMarketParts['A'..bucket]=fixture.parts[bucket]
 else error('unexpected partition '..name)end
 return true
end}
c.C_AuctionHouse=setmetatable({},{__index=function()return function()error('native AH interaction forbidden')end end})
c.ReloadUI=function()error('automatic reload forbidden')end
assert(not B.RecognizeSummary());for i=1,1000 do FlushTimers();if not B.Status().loading then break end end
assert(B.Status().ready and B.Status().loaded_parts==0 and loads.TwichUI_MarketData==1,'recognition must load only small header')
local artifact=os.getenv('WORKSHOP_SUMMARY_ARTIFACT')
if artifact then
 -- Only the Windows-generated acceptance artifact is executed, never provider input.
 local install=assert(loadfile(artifact));install();c.TwichUIMarketData=TwichUIMarketData
 B.Begin(c.TwichUIMarketData)
 for i=1,10000 do FlushTimers();if not B.Status().loading then break end end
 local addons=assert(os.getenv('WORKSHOP_SUMMARY_PARTS'))
 c.C_AddOns.LoadAddOn=function(name)
  assert(name:match('^TwichUI_MarketPart[AB]%d%d$'),'unexpected addon')
  assert(loadfile(addons..'/'..name..'/Data.lua'))();c.TwichUIMarketParts=TwichUIMarketParts;return true
 end
end
local item=tonumber(os.getenv('WORKSHOP_SUMMARY_EXPECTED_ITEM')) or 2589
local recent=tonumber(os.getenv('WORKSHOP_SUMMARY_EXPECTED_RECENT')) or 120
local market=os.getenv('WORKSHOP_SUMMARY_EXPECTED_MARKET')
local function settle()
 for i=1,5000 do FlushTimers();if not B.Status().loading then return end end
 error('summary history service did not settle')
end
assert(A.pages.market==nil,'retired page must not be registered')
local initiallyLoaded=B.Status().loaded_parts
local variants
for i=1,5000 do variants=B.Variants(item,2);FlushTimers();if variants and #variants>0 and not B.Status().loading then break end end
assert(variants and #variants==1,'exact variant remains discoverable for inline selector')
local key=variants[1]
local x=W.ServerMarket.Project(item,key,'recent',14);settle()
assert(B.Status().loaded_parts<=math.max(1,initiallyLoaded),'focused history walked unrelated partitions')
assert(x.record and x.facts.recent.value==recent and (market=='unavailable'and x.facts.mval==nil or market~='unavailable'and x.facts.mval and x.facts.mval.value==100),'summary reference values changed')
assert(x.facts.supply.items==10 and x.facts.comp==nil,'external summary cannot authorize competition')
if B.Manifest().contract_version==2 then
 assert(x.series and #x.series.points>=1 and x.series.points[#x.series.points].price==recent,'actual daily history must remain available inline')
else
 assert(x.series==nil,'price-only compact summary must not become invented daily history')
end
assert(x.header.market.faction=='Horde'and x.source=='market_server')
assert(x.header.generation_id==B.Status().generation,'exact generation provenance retained')
local evidence=W.ServerMarket.Evidence(item,key)
assert(evidence.tier=='broad_summary'and not evidence.local_competition)
-- Check the legacy Opportunities/ServerMarket link keeps the exact upstream
-- selection without asking its caller to know the new Browse presentation.
local shown,open=A.IsShown,A.OpenBrowse
local routed
A.IsShown=function()return true end
A.OpenBrowse=function(id,quantity,opt)routed={item=id,quantity=quantity,options=opt};return true end
assert(A.OpenMarket(item,{market='server',serverVariant=key}))
assert(routed.item==item and routed.options.serverVariant==key and routed.options.market=='server'and not routed.options.live)
A.IsShown,A.OpenBrowse=shown,open
assert(fingerprint(profile)..fingerprint(db)==before,'inline research changed saved scans/history/preferences')
assert(B.Status().decoded_parts<=1 and W.Market.Source().market.key~='server','external history changed pricing defaults')
print('PASSED: retained compact-summary history, exact deep-link context and bounded partition reads')
