-- Run via devlab.sh with TwichUI_TestLab. These stand-ins are never adopted
-- by an aura container. Only sample rows receive synthetic status values.
local R=TwichUI
local A,M,E=R.AuraweaveAppearance,R.AuraweaveMedia,R.AuraweaveEffects
local function Near(a,b) assert(math.abs(a-b)<.01,("%g vs %g"):format(a,b)) end
local function Host()
    local frame=CreateFrame("Frame",nil,UIParent)
    frame:SetPoint("CENTER")
    return frame
end
local sample
local materials={"holy","fire","nature","frost","arcane","poison","shadow","blood","shadow"}
local function Native(style)
    local button=Host()
    local shown={}
    function button:AddAuraShownAnimation(group)
        assert(group and not shown[group])
        shown[group]=true
    end
    function button:AddAuraAssignedAnimation(group) self.assigned=group end
    function button:AddPandemicRegion() end
    function button:AddPandemicActiveAnimation(group) self.active=group end
    function button:AddPandemicLeaveAnimation(group) self.leave=group end
    local q=A.Create(button,240,style,"helpful","native",1)
    local fx=q.painted
    assert(q.usesPainted and not q.paintFailed and fx.boundary==q.bar:GetStatusBarTexture())
    assert(not fx.style.previewSheet and not fx.style.comparison and not fx.crest)
    local result=R.AuraweaveMotion.BindNative(button,q,style,"helpful")
    if style.reducedMotion then
        assert(result.groups==0 and not next(shown) and fx.still:IsShown())
        Near(fx.still:GetWidth(),q.geometry.barWidth)
    else
        assert(result.shownGroups>0 and shown[fx.style.loop] and button.assigned and button.active and button.leave)
        assert(fx.style.count==1 and fx.living.art[fx.style.a]:IsShown())
        assert(fx.loop:GetWidth()>q.geometry.barWidth)
    end
    assert(fx.maskedBody and not fx.maskedTrack)
    button:Hide()
end
for _,direction in ipairs({"normal","reverse"}) do
    for _,id in ipairs(materials) do
        local style=M.CustomStyle(R.AuraweaveConfig.Snapshot("helpful"),
            {theme="painted"..id,tinted=id=="poison",color="FF71B9FF"})
        style.fillDirection=direction
        style.border=true
        for _,edge in ipairs({"living","ethereal","contained"}) do
            style.boundaryStyle=edge
            Native(style)
            if sample then A.Apply(sample,240,style,"helpful")
            else sample=A.Create(Host(),240,style,"helpful","preview") end
            local fx=sample.painted
            E.Play(sample)
            assert(not sample.paintFailed and fx.style.treatment==edge and fx.style.previewSheet)
            assert(fx.reserve:IsShown()==(edge=="living") and fx.bloom:IsShown()==(edge=="living"))
            assert(fx.rim:IsShown()==(edge~="ethereal"))
            assert(sample.paint.border==(edge~="ethereal"))
            Near(sample.paint.backgroundOpacity,edge=="ethereal" and 0 or style.backgroundOpacity/100)
            if id=="poison" then assert(fx.loop:GetTexture():find("body_loop_tint")) end
            for _,fraction in ipairs({1,.4,.07,.006,0,.95}) do
                A.SetPreviewValue(sample,fraction)
                Near(fx.loop:GetWidth(),sample.geometry.barWidth)
                Near(sample.track:GetWidth(),sample.geometry.barWidth)
                local width=sample.geometry.barWidth*fraction
                if edge=="living" and width>0 and width<6 then width=3+width*width/12 end
                Near(fx.clip:GetWidth(),math.max(.01,width))
                assert(fx.clip:IsShown()==(fraction>0) and fx.living.frame:IsShown()==(fraction>0))
            end
        end
        style.reducedMotion,style.boundaryStyle=true,"living"
        Native(style)
        A.Apply(sample,240,style,"helpful")
        E.Play(sample)
        assert(sample.painted.still:IsShown() and not sample.painted.loop:IsShown())
    end
end
local plain=R.AuraweaveConfig.Snapshot("helpful")
plain.fillTexture="minimal"
A.Apply(sample,240,plain,"helpful")
assert(not sample.usesPainted and not sample.painted.maskedBody and not sample.painted.clip:IsShown())
sample.parent:Hide()
assert(not R.Experience.Motion.Running(R.AuraweavePainted,"painted-preview"))
A_Print("DEVLAB Auraweave native binding and boundary checks passed")
