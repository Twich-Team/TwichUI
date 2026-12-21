-- Actual source -> Session -> Window -> pooled rows/details, synthetic data only.
local c=dofile(TESTS..'auction_mock.lua');local W=c.TwichUI.Workshop
local events={};c.GetTimePreciseSec=os.clock
c.C_Timer.After=function(_,fn)events[#events+1]=fn end
c.C_Item.GetItemInfo=function(id)return 'Synthetic '..id,'item:'..id,1,1,1,'Trade Goods','',1,'',1,0 end
local counts={};for b=0,63 do counts[b]=4 end
local f=dofile(TESTS..'market_cold_fixture.lua')(c,2,counts);f.Split()
c.TwichUIMarketParts={};c.TwichUIMarketHistoryParts={}
for b,raw in pairs(f.parts)do c.TwichUIMarketParts['A'..('%02d'):format(b)]=raw end
for b,raw in pairs(f.history_parts)do c.TwichUIMarketHistoryParts['A'..('%02d'):format(b)]=raw end
local function tick()local batch=events;events={};for _,fn in ipairs(batch)do fn()end end
local function drain()
    for _=1,5000 do if #events==0 then assert(not W.Session.OpportunityStatus().running);return end;tick()end
    error('runaway UI refresh')
end
W.Bridge.Begin(f.root);drain()
local recipes={};for i=1,128 do recipes[i]={id=i,name=('Craft %03d'):format(i),prof=171,profName='Alchemy',filled=true,
    outItem=128+i,outMin=1,outMax=1,mats={{item=64+i%64,qty=1+i%2}}}end
W.Session.AllRecipes=function()return recipes end
W.Window.SetMode('opps');W.Window.Show();drain()
local S=W.Session;local list=W.Window.Lists().opps;local detail=W.Window.Opps().detail
assert(#list.data==128 and S.OpportunityStatus().crafts==128 and not S.Opportunities().calculating)
local expected=W.Opps.Select(S.Opportunities().all,S.opp)
for i,row in ipairs(expected)do assert(list.data[i].rec.id==row.rec.id)end
local frames=#list.rows;local calls=S.OpportunityStatus().crafts;local sorted=S.OpportunityStatus().sorts
W.Window.Render();drain()
assert(S.OpportunityStatus().crafts==calls and S.OpportunityStatus().sorts==sorted and #list.rows==frames,'warm UI rebuilt work/frames')
-- The production cells retain every denomination with realistic intrinsic
-- text measurements, including a signed amount and range endpoint.
do
    local r=list.rows[1]
    local function Intrinsic(fs)
        local _,size=fs:GetFont()
        local icons=0
        local plain=fs:GetText():gsub("|T[^|]+:(%d+):(%d+):2:0|t",function(_,w) icons=icons+tonumber(w)+2;return "" end)
        return #plain*size*.56+icons
    end
    local function Copper(fs)
        local text=fs:GetText():gsub("|T[^|]-GoldIcon:[^|]+|t","g"):gsub("|T[^|]-SilverIcon:[^|]+|t","s"):gsub("|T[^|]-CopperIcon:[^|]+|t","c")
        local n=0
        for value,unit in text:gmatch("([%d,]+)([gsc])") do
            n=n+tonumber((value:gsub(",","")))*(unit=="g" and 10000 or unit=="s" and 100 or 1)
        end
        return text:find("-",1,true) and -n or n
    end
    for _,cell in ipairs({r.cost,r.sell,r.profit})do
        cell.a.GetUnboundedStringWidth=Intrinsic;cell.b.GetUnboundedStringWidth=Intrinsic
    end
    r.cost.Set(19656)
    r.sell.Set(458582,9876543210)
    r.profit.Set(-415997,-45982)
    for _,expected in ipairs({{r.cost.a,19656},{r.sell.a,458582},{r.sell.b,9876543210},{r.profit.a,-415997},{r.profit.b,-45982}})do
        local fs,amount=expected[1],expected[2]
        assert(fs.exact==amount and not fs.compact and Copper(fs)==amount and Intrinsic(fs)<=fs:GetWidth(),("money cell mismatch %s / exact=%s copper=%s width=%.1f/%s"):format(fs:GetText(),tostring(fs.exact),tostring(Copper(fs)),Intrinsic(fs),fs:GetWidth()))
    end
    r.fill(r,r.data)
end
local row=list.rows[2];row:GetScript('OnClick')(row);local selected=detail.rec.id
-- An unrelated price event does not replace selected details or selection.
local item=recipes[selected].outItem
local other=selected==1 and 128 or 1
S.ItemsChanged({[recipes[other].outItem]=true});drain()
assert(detail.rec.id==selected and S.OpportunityStatus().crafts==calls+1,'unrelated completion replaced selection or recalculated all')
calls=S.OpportunityStatus().crafts
for _,key in ipairs({'cost','sell','margin','profit'})do S.SortBy(key);W.Window.Render();drain()end
assert(S.OpportunityStatus().crafts==calls and detail.rec.id==selected,'sort recalculated prices or lost selection')
S.ToggleProfitOnly();W.Window.Render();drain()
for _,r in ipairs(list.data)do assert(r.est.state=='ok'and r.est.profitLow>0)end
S.ToggleProfitOnly();W.Window.Render();drain();assert(#list.data==128 and detail.rec)
-- Scroll/resize retains the pool, promotes viewport work and never starts a permanent worker.
list.scroll:SetVerticalScroll(52*30)
local oldTop=list.rows[1].name:GetText()
local scroll=list.scroll:GetScript('OnVerticalScroll');if scroll then scroll(list.scroll)end
local hooks=list.scroll.hooks.OnVerticalScroll;assert(hooks and #hooks>0,'scroll did not dispatch its production hooks')
for _,fn in ipairs(hooks)do fn(list.scroll,52*30)end
assert(list.rows[1].name:GetText()~=oldTop,'viewport did not actually move')
W.Window.Render();drain();assert(#list.rows==frames and not S.OpportunityStatus().running)
-- Cancel an actual bucket reservation lease: no shared pending identities remain stuck.
local owner={};local co=coroutine.create(function()W.Pricing.PrepareBucket({320,384,448},coroutine.yield,owner)end)
W.Pricing.CancelPending();assert(coroutine.resume(co));assert(W.Pricing.PendingCount()>0)
W.Pricing.Price(384);W.Pricing.ReleasePreparation(owner);drain()
assert(W.Pricing.PendingCount()==0,'cancelled preparation stranded shared pricing')
local _,missing=W.Pricing.Price(384);drain();assert(missing=='not_observed','another consumer could not retry a released reservation')
-- New generation while work is queued cannot publish older profits.
S.ItemsChanged({[item]=true});tick()
f.header.source_watermark='903';f.Seal();W.Bridge.Begin(f.root)
W.Window.SetMode('shop');assert(W.Window.Mode()=='shop');drain();assert(not S.OpportunityStatus().running,'page switch retained a calculation worker')
W.Window.SetMode('opps');drain();assert(not S.Opportunities().calculating and W.Pricing.PendingCount()==0)
W.Window.Hide();drain();local before=S.OpportunityStatus().crafts
W.Window.Show();drain();assert(S.OpportunityStatus().crafts==before,'reopen recalculated compatible completed rows')
-- Vendor changes keep their exact dependency boundary, including a new record.
before=S.OpportunityStatus().crafts
W.Vendor.Observe({{id=65,price=5,stack=1,avail=-1}},{[65]=true},nil,c.time());drain()
assert(S.OpportunityStatus().crafts==before+2,'vendor update discarded unrelated recipes')
local rev=W.Vendor.Revision();before=S.OpportunityStatus().crafts
W.Vendor.Observe({{id=65,price=7,stack=1,avail=-1}},{[65]=true},nil,c.time());drain()
assert(W.Vendor.Revision()==rev+1 and S.OpportunityStatus().crafts==before+2,'same-count vendor replacement retained old prices')
-- Equal record counts do not imply equal deposit evidence; unrelated Ledger
-- changes that reproduce the same economic evidence preserve the context.
local originalEvidence=W.Fees.Evidence
local function evidence(per)return {invoices=0,depositCount=1,match={faction=0,neutral=0},deposits={[129]={{per=per,r=1}}}}end
local ev=evidence(5);W.Fees.Evidence=function()return ev end
W.Window.Render();drain();local est=S.Opportunities().estimator
assert(S.Opportunities().all[1].est.depositTotal==5)
before=S.OpportunityStatus().crafts;ev=evidence(5);W.Window.Render();drain()
assert(S.Opportunities().estimator==est and S.OpportunityStatus().crafts==before,'unrelated Ledger revision discarded estimates')
ev=evidence(9);W.Window.Render();drain()
assert(S.Opportunities().estimator~=est and S.Opportunities().all[1].est.depositTotal==9,'replacement fee evidence retained old deposit')
W.Fees.SetMode('off');W.Window.Render();drain();assert(S.Opportunities().all[1].est.cutWhy=='off')
W.Fees.SetMode('assumed');W.Fees.Evidence=originalEvidence;W.Window.Render();drain()
-- Admission/freshness and faction switches cannot keep old reference profits.
local now=c.time();c.time=function()return now+W.Pricing.MAX_AGE+1 end
W.Window.Render();drain();assert(S.Opportunities().summary.priced==0,'expired source retained profits')
assert(W.Window.Opps().status:GetText():find('expired',1,true),'expired references were presented as unexplained missing prices')
c.time=function()return now end;W.Window.Render();drain();assert(S.Opportunities().summary.priced==128)
c.UnitFactionGroup=function()return 'Alliance'end;W.Window.Render();drain()
assert(S.Opportunities().summary.priced==0,'wrong faction retained old prices')
assert(W.Window.Opps().status:GetText():find("don't match",1,true),'wrong-faction references did not disclose the source issue')
c.UnitFactionGroup=function()return 'Horde'end;W.Window.Render();drain()
-- Combat postpones cold data without a polling loop; regen retries the demand.
c.InCombatLockdown=function()return c.COMBAT end;c.COMBAT=true
f.header.source_watermark='905';f.Seal();W.Bridge.Begin(f.root);drain()
assert(S.OpportunityStatus().waiting==128 and W.Pricing.PendingCount()==0)
c.COMBAT=false;local frame=W.Window.Frame();frame:GetScript('OnEvent')(frame,'PLAYER_REGEN_ENABLED');drain()
assert(S.Opportunities().summary.priced==128 and S.OpportunityStatus().waiting==0)
-- Crafting estimates a populated queue without launching the hidden
-- Opportunities worker. Cancelling already-issued catalog work stays bounded.
assert(W.Queue.Add(recipes[1],1))
S.ItemsChanged({[recipes[1].outItem]=true})
W.Window.SetMode('craft')
local paused=S.OpportunityStatus()
assert(not paused.running,'Crafting left a hidden catalog worker running')
drain()
local afterCraft=S.OpportunityStatus()
assert(not afterCraft.running and afterCraft.crafts==paused.crafts and afterCraft.batches==paused.batches,
    'queued craft estimates restarted the full Opportunities catalog')
assert(W.Window.ReviewState().ready,'crafting should settle independently of the paused catalog')
do
    local actual=S.Professions
    S.Professions=function()
        local out={}
        for i,name in ipairs({"Blacksmithing","Leatherworking","Enchanting","Cooking","Tailoring"})do out[i]={id=i,name=name,selected=i==3} end
        return out
    end
    local p=W.Window.Craft()
    p.segRecipes:GetScript("OnClick")(p.segRecipes)
    local area=p.left:GetWidth()-24
    for _,b in ipairs(p.professionChips)do
        assert(b:GetWidth()>=c.TwichUI.DesignComponents.TextWidth(b.text)+12 and b:GetWidth()<=area,"profession label clipped in its tab")
    end
    assert(p.recipeHeaderOffset>0 and p.professionChips[3].on,"wrapped profession tabs preserve the selected Enchanting state")
    assert(p.professionChips[1].points[1][5]>p.professionChips[5].points[1][5],"profession tab rows did not wrap")
    S.Professions=actual
    W.Window.Render()
end
W.Queue.Remove(recipes[1].id)
W.Window.SetMode('opps');drain()
assert(W.Window.ReviewState().ready,'resumed Opportunities should finish its actual ranking')
-- A corrupt new bank restores last-good data, never its partial estimates.
local good=W.Bridge.Status().generation
for b,raw in pairs(f.parts)do c.TwichUIMarketParts['B'..('%02d'):format(b)]=raw end
c.TwichUIMarketParts.B01=c.TwichUIMarketParts.B01..' '
f.header.source_watermark='906';f.root.bank='B';f.Seal();W.Bridge.Begin(f.root);drain()
assert(W.Bridge.Status().generation==good and S.Opportunities().summary.priced==128 and W.Pricing.PendingCount()==0,'corrupt context escaped last-good rollback')
-- A server generation may be ready even when this player has no local scan.
W.Window.SetMode('overview');drain()
local overview=W.Window.Overview();local footer=W.Window.Frame()
assert(footer.chip.text:GetText()=='No local scan yet','local and server source statuses are independent')
assert(footer.externalChip.text:GetText():find('Server',1,true),'server readiness is explicitly labelled')
assert(overview.cards.market.statLabel:GetText()=='server variant references')
assert(overview.cards.market.facts[1].text:GetText():find('Server observation',1,true),'server record must not be described as a partial scan')
assert(overview.activity[1].text:GetText():find('Server market observation',1,true),'reference activity is attributed to the server')
local words=W.Opps.ScanWords({at=c.time(),complete=false,reference=true})
assert(words:find('Server reference',1,true) and not words:find('Partial scan',1,true),'detail status uses the correct source')
W.Suspend();drain();assert(S.OpportunityStatus().retained==0 and W.Pricing.PendingCount()==0)
-- A complete bucket demand is registered before its handoff can advance to an
-- unrelated consumer. This deliberately pauses preparation across many frames.
do
    local cc=dofile(TESTS..'auction_mock.lua');local ww=cc.TwichUI.Workshop
    local ff=dofile(TESTS..'market_cold_fixture.lua')(cc,2,{[0]=1,[1]=1});ff.Split()
    cc.GetTimePreciseSec=os.clock;local timers={}
    cc.C_Timer.After=function(_,fn)timers[#timers+1]=fn end;ww.UI.Redraw=function()end
    cc.TwichUIMarketParts={A00=ff.parts[0],A01=ff.parts[1]};cc.TwichUIMarketHistoryParts={}
    local function frame()local batch=timers;timers={};for _,fn in ipairs(batch)do fn()end end
    local function finish()for _=1,1000 do if #timers==0 then return end;frame()end;error('lease loop')end
    ww.Bridge.Begin(ff.root);finish()
    local demand={};for i=1,64 do demand[i]=i*64 end
    local lease={};local prep=coroutine.create(function()ww.Pricing.PrepareBucket(demand,coroutine.yield,lease)end)
    assert(coroutine.resume(prep));ww.Pricing.Price(65)
    for _=1,20 do frame()end
    assert(ww.Summary.Status().checked_parts==1 and ww.Pricing.PendingCount()==2,'handoff escaped an unfinished demand batch')
    for _=1,100 do if coroutine.status(prep)=='dead'then break end;assert(coroutine.resume(prep));frame()end
    finish();assert(ww.Pricing.PendingCount()==0 and ww.Summary.Status().checked_parts==2)
    assert(ww.Pricing.Price(64).price==121 and ww.Pricing.Price(65).price==121,'shared consumer lost its completion')
end

-- A temporary empty realm response must not discard a local price source
-- already observed for this authenticated player, or mix auction house sides.
do
    local cc=dofile(TESTS..'auction_mock.lua');local ww=cc.TwichUI.Workshop
    local realm,guid,side='', 'Player-1-ABCD', 'Horde'
    cc.GetRealmName=function()return realm end
    cc.UnitGUID=function()return guid end
    cc.UnitFactionGroup=function()return side end
    cc.GetTimePreciseSec=os.clock
    local timers={}
    cc.C_Timer.After=function(_,fn)timers[#timers+1]=fn end
    ww.UI.Redraw=function()end
    local function finish()
        for _=1,1000 do
            if #timers==0 then return end
            local batch=timers;timers={}
            for _,fn in ipairs(batch)do fn()end
        end
        error('realm recovery left an opportunity worker running')
    end
    local recs={
        {id=1,name='First craft',outItem=20,outMin=1,outMax=1,mats={{item=10,qty=2}}},
        {id=2,name='Second craft',outItem=21,outMin=1,outMax=1,mats={{item=10,qty=3}}},
    }
    ww.Session.AllRecipes=function()return recs end
    local function commit(faction,material)
        local batch=ww.Prices.NewBatch()
        batch:Add(10,10,material*10,true)
        batch:Add(20,10,1000,true)
        batch:Add(21,10,1200,true)
        local items,n,_,_,dist=batch:Items()
        assert(ww.Prices.Commit('Fixture Realm|'..faction,{realm='Fixture Realm',side=faction,at=cc.time(),
            complete=true,read=3,used=3,n=n,items=items,alg=ww.Dist.ALG,dist=dist}))
    end
    local function view()
        ww.Session.Opportunities();finish()
        local v=ww.Session.Opportunities()
        assert(not v.calculating and v.progress.settled==#recs)
        return v
    end
    commit('Horde',5);commit('Alliance',9)
    local db=cc.TwichUIWorkshopDB
    local horde,alliance=db.markets['Fixture Realm|Horde'],db.markets['Fixture Realm|Alliance']
    local unknown=view()
    assert(unknown.summary.priced==0 and ww.Scan.Realm()==nil,'a realm was guessed before this character observed one')
    assert(unknown.source.localWhy=='realm_unavailable' and unknown.sourceNotice:find('Realm unavailable',1,true)
        and ww.Market.Status().text=='Realm unavailable','missing realm was presented as missing saved prices')
    realm='Fixture Realm'
    cc.AuctionHouseFrame={IsShown=function()return true end}
    local original=view()
    assert(original.summary.priced==2 and original.all[1].est.cost==10,'the synthetic local market must price both recipes')
    realm=''
    local missing=view()
    assert(missing.summary.priced==2 and missing.source.market.side=='Horde' and missing.all[1].est.cost==10,
        ('same-GUID realm disappearance discarded a known market: %d/%d priced'):format(missing.summary.priced,#recs))
    cc.AuctionHouseFrame=nil
    assert(view().summary.priced==2,'closing the auction house lost the retained local realm')
    cc.AuctionHouseFrame={IsShown=function()return true end}
    side='Alliance'
    local other=view()
    assert(other.summary.priced==2 and other.source.market.side=='Alliance' and other.all[1].est.cost==18,
        'a retained realm must not bypass auction house faction selection')
    guid=nil
    assert(view().summary.priced==0,'an unavailable GUID must not reuse a retained realm')
    guid='Player-1-ABCD'
    assert(view().summary.priced==2,'the original GUID should regain its observed market')
    guid='Player-1-DCBA'
    assert(view().summary.priced==0 and ww.Scan.Realm()==nil,'a different character inherited the previous realm')
    guid='Player-1-ABCD'
    assert(view().summary.priced==0,'a character change did not retire the previous realm observation')
    guid='Player-1-DCBA'
    realm='Fixture Realm'
    assert(view().summary.priced==2,'a newly observed realm did not restore the source')
    realm=''
    assert(view().summary.priced==2,'the new character did not retain its own observed realm')
    assert(cc.TwichUIWorkshopDB==db and db.markets['Fixture Realm|Horde']==horde and db.markets['Fixture Realm|Alliance']==alliance
        and #ww.Prices.Keys()==2,'resolving the realm must not create, replace, or merge saved markets')
end
print('PASSED actual Opportunities ranking, filters, selected details, pooled scrolling, lease cancellation, page/generation switching and warm reopen')
