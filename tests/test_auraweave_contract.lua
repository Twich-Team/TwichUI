-- Cross-workstream load/packaging wiring. Catalog behavior moved to
-- test_auraweave_testlab.lua: that actual Runner/Live flow preserves the old
-- start/combat/unavailable/cleanup negatives and adds all thirteen captures,
-- profile/scope interruption, held schemas, screenshot failures and timeouts.
-- Avoid a second mock runner with obsolete four-capture expectations.
local checks=0
local function Check(ok,message) checks=checks+1;assert(ok,message) end
local repo=REPO or '../'
local function Read(path)
    local f=assert(io.open(repo..path,'rb'),path)
    local value=f:read('*a');f:close();return value
end
Check(Read('tools/test_runner.py'):find("'auraweave':",1,true)~=nil,'runner classifies Auraweave selection')
Check(Read('tools/simlab/run.sh'):find('|auraweave)',1,true)~=nil,'read-only runner accepts Auraweave')
Check(Read('.pkgmeta'):find('- TwichUI_TestLab',1,true)~=nil,'native review excluded from production')
local toc=Read('!!!TwichUI/!!!TwichUI.toc')
local previous=0
for _,name in ipairs({'Config','Media','Appearance','Effects','Motion','Position','Native'}) do
    local at=toc:find('auraweave\\'..name..'.lua',1,true)
    Check(at and at>previous,'core integration load order: '..name)
    previous=at
end
Check(Read('TwichUI_TestLab/TwichUI_TestLab.toc'):find('Catalog.lua',1,true)~=nil,'development addon loads acceptance catalog')
Check(Read('tests/test_auraweave_testlab.lua'):find('#s.captures==13',1,true)~=nil,'dedicated actual-runner regression retains full thirteen-capture contract')
print('PASSED Auraweave acceptance wiring: '..checks..' checks; catalog behavioral coverage in test_auraweave_testlab.lua')
