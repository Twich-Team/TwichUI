-- Pure copper arithmetic and explicitly mocked read-only client identity.
dofile(TESTS.."mi_mock.lua")
local c=MIClient("Economics",{db={modules={}},files={}})
for _,file in ipairs({"Data.lua","Materials.lua","Queue.lua","Prices.lua","Fees.lua","Sell.lua"}) do
    local chunk=assert(loadfile(REPO.."TwichUI_Workshop/"..file));setfenv(chunk,c);chunk()
end
local W=c.TwichUI.Workshop
local F=W.Fees
local checks=0
local function same(a,b,why) checks=checks+1;assert(a==b,(why or "")..": expected "..tostring(b)..", got "..tostring(a)) end
same(c.TwichUI.AuctionEconomics,F,"shared service alias")
local q=F.Quote({house="Horde",gross=1375,quantity=5,nativeDeposit=1})
same(q.commission,68);same(q.netIfSold,1307);same(q.depositDue,1);same(q.depositReturn,1);same(q.depositLoss,1)
same(q.commissionSource,"measured-policy");same(q.depositSource,"native-quote");same(q.confidence,"measured-estimate")
same(q.actualRecordedProceeds,nil,"estimates are never recorded proceeds")
q=F.Quote({house="Alliance",gross=1375,listingCount=5,listingGross=275,quantity=5,nativeDeposit=5})
same(q.commission,65,"cut rounds per separate listing before aggregate");same(q.netIfSold,1310)
q=F.Quote({house="Blackwater",gross=1375});same(q.commission,206);same(q.netIfSold,1169);same(q.rate,.15)
q=F.Quote({house="Neutral",gross=19});same(q.commission,2)
q=F.Quote({house="Horde",gross=19});same(q.commission,0,"known zero cut is distinct from unknown")
same(F.Quote({house="unknown",gross=1375}).commission,nil)
same(F.Quote({house="unknown",gross=1375,nativeDeposit=1}).depositDue,1,"native deposit need not prove house identity")
same(F.Quote({house="Horde",gross=1375,policy="future-policy"}).commission,nil)
same(F.Quote({house="Horde",gross=1375,listingCount=5}).commission,nil,"cannot assume equal sale groupings")
same(F.Quote({house="Horde",gross=1375,listingCount=5,listingGross=274}).commission,nil,"mismatched grouping rejected")
for _,invalid in ipairs({-1,0,.5,math.huge,"1375"}) do
    same(F.Quote({house="Horde",gross=invalid}).commission,nil,"invalid gross")
end
same(F.Quote({house="Horde",listingGross=W.Prices.MAX_COPPER,listingCount=2}).gross,nil,"overflow before multiplication")
-- Independent small integer reference: sum each actual listing's integer cut.
for i=1,120 do
    local per,count=i*7919%40001+1,i%7+1
    for _,house in ipairs({"Horde","Blackwater"}) do
        local numerator=house=="Horde" and 5 or 15
        local fee=0
        for listing=1,count do fee=fee+math.floor(per*numerator/100) end
        local got=F.Quote({house=house,gross=per*count,listingGross=per,listingCount=count})
        same(got.commission,fee,"independent per-listing floor reference")
        same(got.netIfSold,per*count-fee)
    end
end
for _,case in ipairs({{2,5},{8,20},{24,60}}) do
    q=F.Quote({house="Horde",gross=1375,vendorEach=100,itemsPerListing=5,durationHours=case[1]})
    same(q.depositDue,case[2]*5);same(q.depositSource,"reported-duration-policy")
end
q=F.Quote({house="Horde",gross=100,vendorEach=1,itemsPerListing=1,listingCount=5,listingGross=20,durationHours=2})
same(q.depositDue,5,"one-copper minimum applies per listing")
same(F.Quote({house="Blackwater",gross=100,vendorEach=100,durationHours=2}).depositDue,nil,"study did not record Blackwater duration mapping")
same(F.Quote({house="Horde",gross=100,vendorEach=0,durationHours=2}).depositDue,nil,"zero vendor value requires native evidence")
same(F.Quote({house="Horde",gross=100,nativeDeposit=0}).depositDue,0,"native zero deposit accepted")
same(F.Quote({house="Horde",gross=100,nativeDeposit=-1}).depositDue,nil,"bad quote not disguised as policy estimate")
q=F.Quote({house="Horde",gross=100,vendorEach=100,durationHours=2,nativeDeposit=1,nativeCommission=7})
same(q.depositDue,1);same(q.depositMismatch,true);same(q.commission,7);same(q.commissionMismatch,true);same(q.rate,nil)
same(q.confidence,"native-quote","native evidence wins; disagreement remains explicit")
q=F.Quote({house="Horde",gross=1375,nativeDeposit=1,settlement={gross=1375,commission=68,depositReturn=1,collected=1308}})
same(q.actualRecordedProceeds,1307);same(q.actualCollected,1308);same(q.actualDepositReturn,1)
same(F.Quote({house="Horde",gross=1375,settlement={gross=1375,commission=68,depositReturn=1,collected=1307}}).actualRecordedProceeds,nil,"settlement must reconcile refund separately")
same(F.CutOf(333,{rate=.05}),16,"shared profitability consumer uses floor")
same(F.CutOf(90,{rate=.35}),31,"integer fraction rounding")
same(F.CutOf(W.Prices.MAX_COPPER,{rate=.15}),14999999999,"large copper remains exact")
-- Runtime identity is the active NPC, never a player or an external cache.
local open,side=false,"Horde"
W.Scan={AuctionOpen=function() return open end}
W.AuctionReads={Available=function() return false end}
c.UnitFactionGroup=function(unit) assert(unit=="npc","must never substitute player faction");return side end
same(F.CurrentHouse().kind,nil);open=true;same(F.CurrentHouse().kind,"faction")
side="Neutral";same(F.CurrentHouse().kind,"neutral");side=nil;same(F.CurrentHouse().kind,nil)
side="";same(F.CurrentHouse().kind,nil)
c.UnitFactionGroup=function() error("restricted identity") end;same(F.CurrentHouse().kind,nil)
c.AUCTION_DURATION_ONE,c.AUCTION_DURATION_TWO,c.AUCTION_DURATION_THREE="2 Hours","8 Hours","24 Hours"
same(F.NativeDurationHours(1),2);same(F.NativeDurationHours(2),8);same(F.NativeDurationHours(3),24)
c.AUCTION_DURATION_ONE="12 Hours";same(F.NativeDurationHours(1),nil,"do not assume another patch duration mapping")
-- Draft adapts actual native posting structure; no deposit estimate qualifies
-- as a posting quote or bypasses native restrictions.
c.UnitFactionGroup=function() return "Horde" end
c.Enum.ItemCommodityStatus={Item=1,Commodity=2}
local chunk=assert(loadfile(REPO.."TwichUI_Workshop/auction/SellData.lua"));setfenv(chunk,c);chunk()
local D=W.AuctionSellData
local row={qty=5,available=5,mode=1,copper=true,eligible=true,bound=false,info={sell=100}}
q=D.Draft(row,5,275,1);same(q.fees,65);same(q.net,1310);same(q.deposit,nil)
row.mode=2;q=D.Draft(row,5,275,1);same(q.fees,68);same(q.net,1307)
row.mode=9;q=D.Draft(row,5,275,1);same(q.fees,nil,"unknown posting mode cannot infer sale grouping")
row.mode=2;open=false;q=D.Draft(row,5,275,1);same(q.fees,nil);same(q.net,nil,"unknown house is not zero commission")
print("PASSED: Auction Economics "..checks.." focused integer/reference checks (synthetic)")
