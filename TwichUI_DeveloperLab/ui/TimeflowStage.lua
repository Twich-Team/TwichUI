-- TwichUI Developer Lab: Timeflow on its production renderer (timeflow/View.lua), following the Lab's clock.
local R = TwichUI
local DL = R.DevLab
local UI = DL.UI

UI.Stage("timeflow", {
    build = function(parent)
        local stage = UI.Frame(parent)
        stage:SetAllPoints()
        stage.view = R.TimeflowView.New(stage)
        stage.view:SetStyle(R.Timeflow.Style({ width = parent:GetWidth() - 60 }))
        stage.view.frame:SetPoint("CENTER", stage, "CENTER")
        stage.sample = R.TimeflowSample.New(stage.view)
        return stage
    end,
    render = function(stage, run)
        local sample = stage.sample
        if stage.key ~= run.scenario.set or run.time < sample.time - 0.001 or not stage.run or stage.run ~= run then
            stage.key, stage.run = run.scenario.set, run
            sample:Load(run.scenario.set)
        end
        -- the same clock, in steps small enough for the effects to play
        while sample.time < run.time - 0.001 do sample:Advance(math.min(0.1, run.time - sample.time)) end
        sample:Advance(0)
    end,
})
