local c,g,Press=dofile(TESTS.."auction_mock.lua")
local W,m=dofile(TESTS.."auction_market_fixture.lua")(c)
local A,D,Q=W.AuctionUI,W.AuctionBrowseData,W.AuctionReads
local n=0
local function same(a,b,why) n=n+1;assert(a==b,(why or "")..": "..tostring(a).." ~= "..tostring(b)) end
local function Settle() for i=1,3000 do FlushTimers();local p=A.Page("browse");if not p or not p.job then return end end;error("catalog timeout") end
c.AuctionCategories={{name="Weapons and exceptionally long native category labels",filters={{classID=2}},
 subCategories={{name="One-handed weapons",filters={{classID=2,subClassID=0}},subCategories={{name="Swords",filters={{classID=2,subClassID=7}}}}}}}}
local calls=0
c.C_AuctionHouse=setmetatable({GetItemKeyInfo=function() return nil end,GetItemKeySampleLink=function() return nil end,GetItemKeyRequiredLevel=function() return nil end},{__index=function() return function() calls=calls+1;error("unexpected native request") end end})
A.Show();Settle();local p=A.Page("browse")
same(p.submit.text:GetText(),"Search Saved Data","saved search has an honest action label")
same(p.filters:GetWidth(),222);same(p.categoryList.rowH,42)
same(p.categoryList.rows[2].arrow.expanded,false,"collapsed category chevron")
A.Browse.Filter("category","native:1.1.1");Settle()
same(p.expanded["native:1"],true);same(p.expanded["native:1.1"],true)
same(p.categoryList.rows[2].arrow.expanded,true,"expanded category chevron")
same(p.categoryList.data[#p.categoryList.data].name,"Swords","dropdown selection reveals the side-tree path")
same(p.categoryDrop.text:GetText():find("Swords",1,true)~=nil,true)
same(p.category,"native:1.1.1")
same(p.categoryTree[1].name,c.AuctionCategories[1].name,"native names retained intact")
same(p.categoryList.rows[#p.categoryList.data].data.name,"Swords","subcategory row is populated")
local texture={SetTexture=function(self,file) self.file=file end,SetTexCoord=function(self,...) self.coords={...} end}
W.UI.Art(texture,"auction:weapon-one-hand-sword",28)
same(texture.file,c.TwichUI.PATH..[[media\auction\categories\weapon-one-hand-sword]],"28px Browse row uses full subcategory art")
same(table.concat(texture.coords,","),"0,1,0,1","subcategory artwork is not cropped")
W.UI.Art(texture,"auction:cloth-head",22)
same(texture.file,c.TwichUI.PATH..[[media\auction\categories\cloth-head-small]],"small consumers use the 32px artwork")
local rows={
 [10]={item=10,info={name="Cedar"},unit=100},
 [11]={item=11,info={name="Birch"},unit=200},
 [12]={item=12,info={name="Aspen"}},
}
for _,case in ipairs({{{reverse=true},{11,10,12}},{{sort="Name"},{12,11,10}},{{sort="Name",reverse=true},{10,11,12}},{{},{10,11,12}}}) do
    local opt=case[1];opt.catalog=rows
    local job=D.Job(opt);while not job:Step() do end
    for i,id in ipairs(case[2]) do same(job.rows[i].item,id,"sort and unknown-price placement") end
end
local levels={
 [10]={item=10,info={name="Low",requiredLevel=20,itemLevel=100}},
 [11]={item=11,info={name="High",requiredLevel=40,itemLevel=200}},
 [12]={item=12,info={name="Unknown"}},
}
for _,field in ipairs({"requiredLevel","itemLevel"}) do
    for _,reverse in ipairs({false,true}) do
        local job=D.Job({catalog=levels,sort=field,reverse=reverse});while not job:Step() do end
        same(job.rows[1].item,reverse and 11 or 10,"level sort direction")
        same(job.rows[3].item,12,"unknown levels sort last")
    end
    local value=levels[10].info[field]
    local opt={["min"..field]=value,["max"..field]=value}
    same(D.LevelMatches(levels[10],opt),true,"inclusive bounds")
    same(D.LevelMatches(levels[11],opt),false,"out of range")
    same(D.LevelMatches(levels[12],opt),false,"unknown levels excluded")
end
p.levelInputs.minrequiredLevel:SetText("20");p.levelInputs.minrequiredLevel:GetScript("OnTextChanged")(p.levelInputs.minrequiredLevel)
same(p.minrequiredLevel,20,"numeric input updates filter")
p.levelInputs.maxitemLevel:SetText("200");p.levelInputs.maxitemLevel:GetScript("OnTextChanged")(p.levelInputs.maxitemLevel)
same(p.maxitemLevel,200)
p.levelInputs.minrequiredLevel:SetText("");p.levelInputs.minrequiredLevel:GetScript("OnTextChanged")(p.levelInputs.minrequiredLevel)
p.levelInputs.maxitemLevel:SetText("");p.levelInputs.maxitemLevel:GetScript("OnTextChanged")(p.levelInputs.maxitemLevel);Settle()
A.Browse.Filter("minrequiredLevel",5);A.Browse.Filter("maxitemLevel",200)
Press.Must(p.reset);Settle()
same(p.minrequiredLevel,nil,"reset clears required level")
same(p.maxitemLevel,nil,"reset clears item level")
same(p.levelInputs.minrequiredLevel:GetText(),"","reset clears visible bound")
local query=Q.BrowseQuery({minLevel=20,maxLevel=40})
same(query.minLevel,20);same(query.maxLevel,40)
same(Q.BrowseQuery({text=string.rep("a",201)}),nil)
same(Q.BrowseQuery({minLevel=20,maxLevel=10}),nil)
same(Q.BrowseQuery({minLevel="bad"}),nil)
local secret={};c.issecretvalue=function(v) return v==secret end
same(Q.Key({itemID=10,itemSuffix=secret}),nil,"secret suffix is not collapsed to zero")
same(Q.Key({itemID=secret}),nil)
same(Q.Listing({auctionID=1,itemKey={itemID=10},quantity=1,buyoutAmount=10,containsOwnerItem=secret,containsAccountItem=false}).ownershipKnown,false)
c.issecretvalue=nil
p.live:GetScript("OnClick")(p.live);same(calls,0,"preparing a gated query never sends an automatic request")
local available=Q.Available;Q.Available=function() return true end
local begin=Q.Begin;Q.Begin=function() return true end
A.Browse.Search("");local abandoned=p.job
assert(abandoned,"local projection is still pending")
p.live:GetScript("OnClick")(p.live)
same(abandoned.done,true,"switching to explicit live mode cancels the pending saved job")
same(p.job,nil);same(D.Stats().active,0,"abandoned live-switch discovery is accounted for")
A.Browse.Filter("quality",2);Settle()
same(p.liveMode,false,"local filters return to explicitly labeled saved research")
Q.Begin=begin
A.Browse.Filter("quality",-1);A.Browse.Filter("category","all");Settle()
Q.snapshot={kind="item",epoch=Q.epoch,at=c.GetTime(),complete=true,rows={{auctionID=71,item=10,
 itemKey={itemID=10,itemLevel=0,itemSuffix=4,battlePetSpeciesID=0},qty=3,total=299,unit=100}}}
Q.state="results";p.liveMode=true;A.Render()
same(p.list.rows[1].total:GetText(),W.UI.Money(299),"exact totals survive normalized unit rounding")
same(Q.snapshot.rows[1].info,nil,"view metadata never mutates the broker snapshot")
same(p.detail.recommendation.text,"Variant-specific advice unavailable")
same(p.detail.buy:IsEnabled(),false)
local selected=p.selected
local info=c.C_Item.GetItemInfo
c.C_Item.GetItemInfo=function() return "Late live name",nil,1,145,37,"Trade Goods","Herb",nil,nil,134572,40,7,nil,0 end
same(W.AdvisorData.Info(10).requiredLevel,37,"required level uses the fifth item-info return")
p:GetScript("OnEvent")(p,"ITEM_KEY_ITEM_INFO_RECEIVED",10)
A.Render();same(p.rows[1].info.name,"Late live name");same(p.rows[1].info.itemLevel,145);same(p.selected,selected)
c.C_Item.GetItemInfo=info
p.minitemLevel=100;p.liveSnapshot=nil
Q.snapshot={kind="browse",epoch=Q.epoch,at=c.GetTime(),complete=false,rows={
 {item=10,itemKey={itemID=10,itemLevel=90}},
 {item=11,itemKey={itemID=11,itemLevel=200}},
 {item=12,itemKey={itemID=12,itemLevel=150}}}}
p.sort="itemLevelDesc";A.Render()
same(#p.rows,2,"live item-level projection excludes low variants")
same(p.rows[1].item,11,"live level sorting")
same(#Q.snapshot.rows,3,"projection leaves broker snapshot intact")
same(p.status:GetText():find("loaded results",1,true)~=nil,true,"partial search scope is visible")
p.minitemLevel=nil;p.sort="Price"
Q.epoch=Q.epoch+1;A.Render();same(#p.rows,0,"previous-session snapshots cannot reappear")
same(p.detail.buy:IsEnabled(),false);same(calls,0)
Q.Available=available;A.Hide()
print("PASSED: Browse controls "..n.." checks")
