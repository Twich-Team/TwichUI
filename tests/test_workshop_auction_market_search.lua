-- Real reader + Market handlers: name search must coexist with one decoded partition.
local c,g=dofile(TESTS..'auction_mock.lua')
local W=c.TwichUI.Workshop
local B,J,P,A=W.Bridge,W.BridgeCodec,W.Pricing,W.AuctionUI
local f=assert(io.open(TESTS..'fixtures/workshop_summary_v2/synthetic.json'))
local fixture=J.Parse(f:read('*a'));f:close()
local h=fixture.manifest;h.synthetic=false
for _,o in ipairs(h.observations) do o.synthetic=false end
local template=J.Parse(fixture.parts['29'])[1]
h.partitions=J.Array();c.TwichUIMarketParts={}
for bucket=29,31 do
 local rows=J.Array()
 for n=0,7 do
  local id=2560+bucket+n*64
  local row=J.Copy(template);row[1]=id;row[2]=P.BaseKey(id);rows[#rows+1]=row
  g.names[id]='Cloth '..id
 end
 local raw=J.Encode(rows);c.TwichUIMarketParts['A'..bucket]=raw
 h.partitions[#h.partitions+1]=setmetatable({bucket=bucket,bytes=#raw,record_count=#rows,sha256=J.SHA(raw)},J.OBJECT)
end
h.record_count=24;h.coverage.source_records=24;h.coverage.delivered_records=24
local body=J.Copy(h);body.generation_id=nil;h.generation_id=J.SHA(J.Encode(body))
local _,now=W.BridgeValidate.Time(h.generated_at)
c.time=function()return now+60 end;c.UnitFactionGroup=function()return 'Horde' end
B.Begin({summary_version=1,bank='A',manifest=J.Encode(h),receipt=J.Encode(setmetatable({schema_version=1,generation_id=h.generation_id,desktop_build='search-fixture',completed_at=h.generated_at},J.OBJECT))})
local function settle()
 for i=1,2000 do FlushTimers();if not B.Status().loading then return end end
 error('retained server reader did not settle')
end
local function finish(job)
 for i=1,5000 do local done,why=job:Step();assert(not why,why);FlushTimers();if done then return job end end
 error('server catalog search never settled')
end
settle();assert(A.pages.market==nil,'Market destination is retired')
local M=W.ServerMarket
local focus=finish(M.Catalog({item=2589}))
assert(#focus.rows==1,'focused lookup must remain narrow')
local selected=M.Project(2589,P.BaseKey(2589),'recent',14)
if not selected.record then settle();selected=M.Project(2589,P.BaseKey(2589),'recent',14)end
assert(selected.record and selected.series and #selected.series.points>0)
local history=selected.series
-- A broad query needs a fresh complete catalog, not the focused subset. Reader
-- work yields to normal test frames while keeping the selected projection intact.
W.Summary.RESUMES=8
local contextKey=M.Context().key
assert(not B.Record(2591,P.BaseKey(2591))and B.Status().loading)
assert(M.Context().key==contextKey,'transient partition loading changed the external market identity')
local broad=finish(M.Catalog({query='Cloth'}))
assert(#broad.rows==24,'server name search lost unrequested partitions: '..#broad.rows)
assert(selected.series==history and #history.points>0,'other partition validation mutated selected historical evidence')
local enumerate=B.EachItem
B.EachItem=function()error('completed search catalog was rediscovered')end
local narrow=finish(M.Catalog({query='Cloth 2590',catalog=broad.catalog}))
assert(#narrow.rows==1 and narrow.rows[1].item==2590)
local empty=finish(M.Catalog({query='nothing matches',catalog=broad.catalog}))
assert(#empty.rows==0,'empty search retained another selected item')
B.EachItem=enumerate
local current=M.Project(2590,P.BaseKey(2590),'recent',14)
if not current.record then settle();current=M.Project(2590,P.BaseKey(2590),'recent',14)end
assert(current.record.item_id==2590 and #current.series.points>0,'changing item kept the previous exact variant')
local supply=M.Project(2590,P.BaseKey(2590),'supply',7)
assert(supply.metric=='supply'and supply.series.metric=='supply'and supply.series.to-supply.series.from==6)
-- A replaced immutable generation must be reflected in a new explicit read.
h.issuer_id='00000000-0000-4000-8000-000000000002'
local nextBody=J.Copy(h);nextBody.generation_id=nil;h.generation_id=J.SHA(J.Encode(nextBody))
B.Begin({summary_version=1,bank='A',manifest=J.Encode(h),receipt=J.Encode(setmetatable({schema_version=1,generation_id=h.generation_id,desktop_build='search-replacement',completed_at=h.generated_at},J.OBJECT))})
settle()
local nextProjection=M.Project(2589,P.BaseKey(2589),'recent',14)
if not nextProjection.record then settle();nextProjection=M.Project(2589,P.BaseKey(2589),'recent',14)end
assert(nextProjection.record and nextProjection.header.generation_id==h.generation_id,'read retained an old generation')
assert(M.Project(2589,string.rep('f',64),'recent',14).record==nil,'unknown exact variant cannot become the base item')
local slices=B.Status().slices
for i=1,10 do FlushTimers()end
assert(B.Status().slices==slices and not B.Status().loading,'idle reader kept validating completed work')
assert(B.Status().decoded_parts<=1,'history research exceeded bounded partition cache')
-- The inline Browse detail is the surviving history consumer. Its selected
-- projection must remain cached across redraws, and a new item without an
-- explicit variant must never inherit the previous history link's variant.
assert(A.Show())
local exact=P.BaseKey(2589)
assert(A.OpenMarket(2589,{market='server',serverVariant=exact}))
local function FinishBrowse()
 for i=1,3000 do
  FlushTimers()
  local p=A.Page('browse')
  if p and not p.job and not B.Status().loading and p.detail.chartKind=='chart' then return p end
 end
 error('inline history did not settle')
end
local p=FinishBrowse()
assert(p.historyVariant==exact and p.detail.chart.series and #p.detail.chart.series.points>0)
for i=1,5 do FlushTimers()end
local project,projections=M.Project,0
M.Project=function(...)projections=projections+1;return project(...)end
for i=1,5 do A.Render()end
assert(projections==0,'unchanged selected history was re-read on redraw')
M.Project=project
assert(A.OpenMarket(2590,{market='server'}))
assert(p.historyVariant==nil,'new inline history selection inherited an exact variant')
A.Hide()
print('PASSED: retained server name search, complete/focused catalog isolation, exact history and generation updates')
