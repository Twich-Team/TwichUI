local R = TwichUI
local K, D = R.SettingsKit, R.Databars

local selected
local orientations = { { "automatic", "Automatic" }, { "upward", "Upward" },
    { "downward", "Downward" }, { "flush", "Flush" } }
local terminals = { { "automatic", "Automatic" }, { "decorative", "Decorative" },
    { "flush", "Flush" }, { "borderless", "Borderless" } }

local function EligibleBars()
    local layout, bars = D.GetLayout(), {}
    for _, bar in ipairs(layout and layout.bars or {}) do
        if D.Layout.HasHorizontalCenterpiece(bar) then bars[#bars + 1] = bar end
    end
    return bars
end

local function SelectedBar()
    local bars = EligibleBars()
    for _, bar in ipairs(bars) do if bar.id == selected then return bar end end
    return bars[1]
end

K.Page({
    key = "databars", name = "Data Bars", icon = "diagOperations", group = "interface", order = 10,
    tab = "Behavior",
    description = "Choose when Data Bars appear and how their instruments respond.",
    keywords = "databars forged instruments combat lens rail centerpiece dock floating orientation terminal caps",
    build = function()
        K.Header("Display")
        K.Toggle("databars", "Show Data Bars", "Show your information bars on the screen.")
        local barRow = K.Choice("databarOrientationBar", "Instrument bar", "Choose a bar with a centerpiece.", K.STRING, nil,
            function()
                local bar = SelectedBar()
                return bar and bar.id or ""
            end,
            function(value) selected = value; K.RefreshValues() end,
            function()
                local choices = {}
                for _, bar in ipairs(EligibleBars()) do choices[#choices + 1] = { bar.id, bar.name } end
                return choices
            end)
        barRow:AddShownPredicate(function() return #EligibleBars() > 1 end)
        local orientation = K.Choice("databarCenterpieceOrientation", "Centerpiece orientation",
            "Automatic points inward at a screen edge and up when floating. Flush sets the centerpiece level with the rail.",
            K.STRING, "automatic",
            function()
                local bar = SelectedBar()
                return bar and bar.centerpieceOrientation or "automatic"
            end,
            function(value)
                local bar = SelectedBar()
                if bar then D.SetCenterpieceOrientation(bar.id, value) end
            end, orientations)
        orientation:AddShownPredicate(function() return SelectedBar() ~= nil end)
        local terminalStyle = K.Choice("databarTerminalStyle", "Terminal style",
            "Automatic uses straight ends for full-width docked rails and decorative caps for floating rails. Borderless uses straight ends with the rail trim hidden.",
            K.STRING, "automatic",
            function()
                local bar = SelectedBar()
                return bar and bar.terminalStyle or "automatic"
            end,
            function(value)
                local bar = SelectedBar()
                if bar then D.SetTerminalStyle(bar.id, value) end
            end, terminals)
        terminalStyle:AddShownPredicate(function()
            local bar = SelectedBar()
            return bar ~= nil and D.Layout.HasRailTerminals(bar)
        end)
        K.Button("Position", "Open Unlock Mode", function() R.Unlock.Open() end,
            "Drag a bar to the top or bottom edge to dock it, or leave it floating.")
    end,
})

K.Page({
    key = "databarDesigner", name = "Databar Designer", tab = "Design", parent = "databars", order = 10,
    description = "Compose bars and arrange their instruments.", keywords = "databar instrument designer layout canvas drag and drop",
    build = function() end,
})

K.Page({
    key = "databarPresets", name = "Databar Presets", tab = "Presets", parent = "databars", order = 20,
    description = "Preview, apply and share Databar arrangements.", keywords = "databar presets saved arrangements layout studio import export share",
    build = function() end,
})
