-- Complete upstream identity only; selected scopes do not prove uniqueness.
local keys,records,loading={}, {},false
local W={Bridge={Variants=function() if loading then return nil,'loading' end;return keys end,Record=function(_,key)return records[key]end},BridgeCodec={Parse=function(s) if s=='base' then return {id=10} elseif s=='bonus' then return {id=10,bonus_lists={9}} end end}}
local env=setmetatable({TwichUI={Workshop=W}},{__index=_G})
local f=assert(loadfile(REPO..'TwichUI_Workshop/ServerMarket.lua'));setfenv(f,env);f()
local function record(key,json) keys[#keys+1]=key;records[key]={identity_basis='exact_upstream',variant_json=json}end
record('a','bonus');assert(not W.ServerMarket.ResolveVariant(10,{itemKey={itemID=10}}),'single variant must not imply match')
record('b','base');assert(W.ServerMarket.ResolveVariant(10,{itemKey={itemID=10}})=='b')
assert(not W.ServerMarket.ResolveVariant(10,{itemKey={itemID=10,itemSuffix=7}}))
assert(not W.ServerMarket.ResolveVariant(10,{itemKey={itemID=10,itemLevel=20}}))
assert(W.ServerMarket.ResolveVariant(10,{serverVariant='a'})=='a')
assert(not W.ServerMarket.ResolveVariant(10,{serverVariant='missing'}))
record('c','base');assert(not W.ServerMarket.ResolveVariant(10,{}),'ambiguous identity rejected')
loading=true;local k,why=W.ServerMarket.ResolveVariant(10,{});assert(not k and why=='loading')
print('PASSED: conservative automatic server identity resolution')
