-- Actual transaction review renderer, using a readonly native-like specimen.
-- No prepared ticket, quote, confirmation or game auction transaction can occur.
local c,g,Press=dofile(TESTS.."auction_mock.lua")
local R,W=c.TwichUI,c.TwichUI.Workshop
local A,T=W.AuctionUI,W.AuctionActions
R.TestLab={}
assert(A.Show() and A.Go("sell"))
assert(not T.Review())
T.Confirm=function() error("read-only review attempted confirmation") end
T.PreparePost=function() error("read-only review attempted preparation") end
local spec={kind="postCommodity",item=10,itemKey={itemID=10},quantity=2,total=25000,duration=2,deposit=1500,message="Sample exact quantities and prices."}
assert(A.ReviewPreview(spec))
local modal=A.ReviewFrame()
assert(modal:IsShown() and modal.blocker:IsShown(),"parent scrim visible with review")
assert(modal.blocker:GetParent()==A.Frame(),"scrim confined to owner")
assert(modal:GetFrameLevel()>modal.blocker:GetFrameLevel(),"dialog is above input blocker")
assert(modal:GetFrameStrata()=="DIALOG" and modal.blocker:GetFrameStrata()=="DIALOG","ordinary Auction House modal elevates over HIGH owner")
modal:SetExternalModal(true)
assert(modal:GetFrameStrata()==A.Frame():GetFrameStrata() and modal.blocker:GetFrameStrata()==A.Frame():GetFrameStrata(),"native warning can own higher strata")
modal:SetExternalModal(false)
assert(modal:GetFrameStrata()=="DIALOG","closing native warning restores normal elevation")
local originalStrata=A.Frame():GetFrameStrata()
A.Frame():SetFrameStrata("FULLSCREEN_DIALOG")
modal:SetExternalModal(false)
assert(modal:GetFrameStrata()=="FULLSCREEN_DIALOG" and modal.blocker:GetFrameStrata()=="FULLSCREEN_DIALOG","Studio-like high owner cannot render over modal")
assert(modal.blocker:GetFrameLevel()>A.Frame():GetFrameLevel() and modal:GetFrameLevel()>modal.blocker:GetFrameLevel(),"shared stratum keeps modal and blocker above owner")
A.Frame():SetFrameStrata(originalStrata);modal:SetExternalModal(false)
assert(modal.confirm:IsEnabled()==false,"fixture never confirms")
assert(modal.quantities:GetText():find("2",1,true),"quantity displayed")
assert(modal.note:GetText():find("transactions unavailable",1,true),"fixture labelled")
modal.confirm:GetScript("OnClick")(modal.confirm)
modal:GetScript("OnKeyDown")(modal,"ENTER")
assert(modal:IsShown(),"Enter does not confirm or dismiss")
modal:GetScript("OnKeyDown")(modal,"ESCAPE")
assert(not modal:IsShown() and not modal.blocker:IsShown(),"Escape closes and removes blocker")
local frames=#c.testFrames
assert(A.ReviewPreview(spec));A.ClosePreviewReview()
assert(not modal:IsShown() and not modal.blocker:IsShown(),"explicit close cleans up")
assert(A.ReviewPreview(spec));assert(A.Go("browse"))
assert(not modal:IsShown() and not modal.blocker:IsShown(),"page switch cleans up")
assert(A.Go("sell"));assert(A.ReviewPreview(spec));A.Frame():Hide()
assert(not modal:IsShown() and not modal.blocker:IsShown(),"window close cleans up")
assert(#c.testFrames==frames,"modal reused across repeated opens")
assert(not T.Review(),"no action controller ticket created")
print("PASSED: Auction review modal overlay and readonly transaction lifecycle")
-- The same integer-copper breakdown used by the form reaches the actual shell.
assert(A.Show());assert(A.Go("sell"))
local economy=c.TwichUI.Workshop.Fees.Quote({house="faction",gross=1375,listingCount=1,nativeDeposit=1})
assert(economy.commission==68 and economy.netIfSold==1307)
assert(A.ReviewPreview({kind="postCommodity",item=10,quantity=5,unit=275,total=1375,deposit=1,duration=1,economics=economy}))
local lines=A.ReviewFrame().postLines
local expected={275,68,1,1307}
for i,line in ipairs(lines) do
    assert(line:IsShown() and line.value:IsShown() and line.value:GetText()==A.Style.Money(expected[i]),"each financial value has its own visible row")
    local y=line.points[1][5]
    assert(y==-199-(i-1)*23,"financial rows use distinct vertical anchors")
end
assert(lines[2].label:GetText():find("estimate",1,true) and lines[3].label:GetText():find("Refundable deposit",1,true),"estimates and refundable upfront cash stay distinct")
A.ClosePreviewReview();assert(not T.Review(),"financial specimen creates no posting ticket")
