-- Run with DEVLAB_EXTRA=TwichUI_TestLab and the file in DEVLAB_RUN.
-- The workload measures the production preview's Lua and widget API calls.
-- It does not measure WoW's native animation, GPU time or protected layouts.
local R=TwichUI
R.DevLab.Window.Toggle()
R.RunCommand("dev design")
local studio=R.TestLab.DesignStudio
assert(studio.Page("Living Interface"))
local gallery=R.TestLab.LivingInterface
local demo=gallery.Simulation
local motion=R.Experience.Motion
local rail=demo.rails[1].view
local clock=debugprofilestop or function() return os.clock()*1000 end

gallery.Density(true)
assert(#demo.auraIDs==16 and #demo.entries==24)
assert(demo.rows[18].regions.usesPainted and rail.slots[demo.entries[24].key])
assert(studio.Page("Foundations"))
assert(not motion.Running(demo.page) and not motion.Running(rail.frame)
    and not motion.Running(R.AuraweavePainted,"painted-preview"))

local function Measure(name)
    collectgarbage("collect")
    local before=collectgarbage("count")
    local start=clock()
    for _=1,120 do motion.Advance(1/60) end
    local elapsed=clock()-start
    collectgarbage("collect")
    A_Print(("DEVLAB qualification %s %.4f ms/step %+0.2f KB retained over 120 steps")
        :format(name,elapsed/120,collectgarbage("count")-before))
end

Measure("disabled")
assert(studio.Page("Living Interface"))
for _,preset in ipairs({"restrained","living","ascendant"}) do
    gallery.Presentation(preset)
    demo.live=true
    demo:Action("reset")
    local halo=rail.chronomancy.lanes[1].well
    assert(halo.active)
    local expected=preset=="restrained" and 0 or preset=="living" and 3 or 5
    assert(halo.count==expected and rail.chronomancy.flowing==(preset~="restrained"))
    local a,e=demo.auras[4],demo.entries[4]
    local auraLeft,spellLeft=a.left,e.preview
    local body=demo.rows[4].regions.painted
    local anchor=select(2,body.rim:GetPoint())
    local width=body.clip:GetWidth()
    local now=rail:X(0)
    Measure(preset)
    assert(math.abs(auraLeft-a.left-2)<.001 and math.abs(spellLeft-e.preview-2)<.001)
    assert(width>body.clip:GetWidth() and anchor==select(2,body.rim:GetPoint()))
    assert(rail:X(0)==now)
    demo:Action("play")
    local left=a.left
    motion.Advance(.25)
    assert(a.left==left)
end

gallery.Presentation("living")
gallery.Density(false)
assert(not demo.rows[18].host:IsShown() and #demo.entries==3)
demo.live=false
demo:Action("reset")
gallery.StaticPose({scene="bright"})
A_Print("DEVLAB Living Interface production workload passed")
