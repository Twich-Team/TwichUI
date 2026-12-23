-- Fault injection against the real shell: the left navigation is checked,
-- captured before repair, repaired once, and otherwise reported unusable so
-- AuctionHost restores Blizzard. No client rendering is proven here.
local c=dofile(TESTS.."auction_mock.lua")
local R,W=c.TwichUI,c.TwichUI.Workshop
local A=W.AuctionUI
local chunk=assert(loadfile(ROOT.."auction/Diagnose.lua"));setfenv(chunk,c);chunk("!!!TwichUI",{})
c.GameFontNormal={}
local presentation=R.AuctionHost.Presentation
local restored=0
R.AuctionHost={Presentation=presentation,
 ReplacementFailed=function() restored=restored+1;A.Hide() end,
 IsCurrent=function() return true end,
 Snapshot=function() return {state="preparing",leased=false,opening={}} end,
 InterfaceHidden=function() end,ToBlizzard=function() A.Hide() end}
assert(A.Prepare());local root=A.Frame()
local function Open() A.Hide();return A.ShowIntegrated(7) end
assert(Open(),"healthy window is usable")
assert(A.NavHealth(),"healthy navigation")
assert(not R.AHDiagnose.Captured(),"a healthy window captures nothing; an unselected button is not a fault")

local nav=root.nav
local faults={
 {"hidden container",function() nav:Hide() end,"navigation: hidden"},
 {"transparent container",function() nav:SetAlpha(0) end,"navigation: transparent"},
 {"wrong parent",function() A.nav.sell:SetParent(c.UIParent) end,"sell: wrong-parent"},
 {"invalid geometry",function() A.nav.lists:SetHeight(0) end,"lists: too-short"},
 {"unresolved geometry",function() local b=A.nav.owned;local old=b.GetLeft;local point=b.SetPoint
    b.GetLeft=function() return nil end;b.SetPoint=function(s,...) s.GetLeft=old;s.SetPoint=point;return point(s,...) end end,"owned: unresolved-geometry"},
 {"layering",function() A.nav.browse:SetFrameLevel(1) end,"browse: bad-frame-level"},
 {"saturated levels",function() root:SetFrameLevel(10000);for _,d in ipairs(A.NAV) do A.nav[d[1]]:SetFrameLevel(10000) end end,"bad-frame-level"},
 {"font not drawing",function() local t=A.nav.shopping.text;t.GetStringWidth=function() return 0 end
    t.SetFontObject=function(s) s.GetStringWidth=nil end end,"shopping: font-not-drawing"},
}
for _,f in ipairs(faults) do
 local name,inject,expect=f[1],f[2],f[3]
 assert(Open(),name..": clean before");root:SetFrameLevel(5)
 for _,d in ipairs(A.NAV) do A.nav[d[1]]:SetFrameLevel(6) end
 assert(Open(),name..": open");inject()
 local ok,problems=A.NavHealth()
 assert(not ok and table.concat(problems,";"):find(expect,1,true),name..": detected "..table.concat(problems or {},";"))
 assert(A.Presentation().usable,name..": repaired")
 assert(A.NavHealth(),name..": healthy after repair")
 assert(R.AHDiagnose.Captured():find(expect,1,true),name..": captured the state before repair")
end

-- Unrepairable: a missing button, and a font that never draws. Both report unusable.
for _,f in ipairs({
 {"missing button",function() local b=A.nav.owned;A.nav.owned=nil;return function() A.nav.owned=b end end,"owned: missing"},
 {"no font at all",function() local t=A.nav.browse.text;t.GetStringWidth=function() return 0 end;return function() t.GetStringWidth=nil end end,"browse: font-not-drawing"},
}) do
 local name,inject,expect=f[1],f[2],f[3]
 assert(Open());local undo=inject()
 local s=A.Presentation()
 assert(not s.usable and s.why=="navigation-unusable" and s.navigation:find(expect,1,true),name)
 assert(not A.Presentation().usable,name..": stays unusable without another repair")
 assert(not Open(),name..": the Host is told not to use it")
 undo()
end

-- Incomplete construction never reaches the Host as usable.
A.Hide();A.ready=false;assert(not A.ShowIntegrated(7),"incomplete initialization is refused");A.ready=true

assert(Open())
local report=R.AHDiagnose.Report()
for _,want in ipairs({"[client]","[auction host]","buttons expected=5 actual=5","button owned","navigation check: passed","[errors TwichUI caught this session]"}) do
 assert(report:find(want,1,true),"report has "..want.."\n"..report)
end
assert(not report:find("section failed",1,true),report)
assert(not report:find("Rich",1,true),"no character name")
print("PASSED: navigation fault injection, repair, fallback and report (offline)")
