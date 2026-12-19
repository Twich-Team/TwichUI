-- TwichUI settings: how the in-game Dungeon Tracker looks (adventure/Tracker.lua): frame, text and strata. Nothing here
-- changes what the tracker shows or where it sits; the layout designer on the Tracker page stays where it was.

local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "adventureTrackerLook", name = "Dungeon Tracker appearance", nav = "Tracker appearance", parent = "adventure", order = 64,
    description = "The in-game Dungeon Tracker's background, border, text and layer. Nothing here changes what it shows.",
    keywords = "dungeon tracker appearance look background color opacity texture border font size color strata layer frame",
    build = function()
        local Header, Proxy, Under = K.Header, K.Proxy, K.Under
        local BOOL, STRING, NUMBER = K.BOOL, K.STRING, K.NUMBER
        local A = R.Adventure
        local S, T = A.Store, A.Tracker
        local Look = T and T.Look
        if not Look then
            K.Header("Dungeon Tracker", "The Dungeon Tracker is not available this session.")
            return
        end
        local Fonts = R.MenuStyle and R.MenuStyle.Fonts
        local resettable = {}
        local function Setting(variable, varType, label, key)
            local setting = Proxy("adventureTracker" .. variable, varType, label, S.DEFAULTS[key],
                function() return S.Get(key) end, function(v) S.Set(key, v) end)
            if setting then resettable[#resettable + 1] = { setting = setting, default = S.DEFAULTS[key] } end
            return setting
        end

        local intro = Header("Frame", "Draws the tracker's frame with a background and border you choose. Off: the tracker keeps its own walnut frame and the opacity set on the Tracker page. The tracker only appears in a party dungeon or raid, so changes show there.")
        local custom = K.Checkbox(Setting("CustomLook", BOOL, "Use a custom frame", "trackerCustomLook"),
            "Replaces the walnut frame with the background and border below. Text and layout are not affected.")
        local function CustomOn() return S.Get("trackerCustomLook") end
        local function CustomWhy() return "Greyed out: needs \"Use a custom frame\" turned on." end
        local rows = K.Appearance(Look, "adventureTrackerLook", "tracker", nil, nil, nil, nil, custom, CustomOn, {
            labels = { BgTexture = "Background texture", BgColor = "Background color", BgOpacity = "Background opacity",
                BorderTexture = "Border texture", BorderSize = "Border thickness", BorderColor = "Border color",
                BorderOpacity = "Border opacity" },
        })
        for _, entry in ipairs(rows or {}) do resettable[#resettable + 1] = entry end

        K.Slider(Setting("Padding", NUMBER, "Padding", "trackerPadding"), 0, 32,
            "Space between the tracker's contents and the edge of its frame, in pixels. 0 puts the frame right against the contents. Applies to the layout-designed tracker.")

        Header("Text", "The font, size and color of the tracker's text. Fonts come from LibSharedMedia, so TwichUI's, EllesmereUI's and any other addon's fonts are listed. The game's frame keeps its own look until you change something.")
        K.Dropdown(Setting("Font", STRING, "Font", "trackerFont"), function()
            return Fonts and Fonts.Choices(S.Get("trackerFont"), { { "default", "TwichUI font (default)" } }) or { { "default", "TwichUI font (default)" } }
        end, "The font for everything the tracker writes. A font that has gone is drawn as the default and stays chosen.")
        K.Slider(Setting("TextScale", NUMBER, "Text size (%)", "trackerTextScale"), 60, 160,
            "Scales the tracker's text, in percent of its normal size. The tracker grows to fit its layout; the default frame's fixed boxes may clip a very large size.")
        local color = K.Checkbox(Setting("TextColorOn", BOOL, "Use one text color", "trackerTextColorOn"),
            "Off: each line keeps its own color (gold, ivory, muted). On: all the tracker's text uses the color below.")
        local swatch = K.Swatch(Setting("TextColor", STRING, "Text color", "trackerTextColor"), "The color of all the tracker's text.")
        if swatch and color then Under(swatch, color, function() return S.Get("trackerTextColorOn") end, function() return "Greyed out: needs \"Use one text color\" turned on." end) end

        Header("Position", "Exact placement of the tracker's center, in pixels from the center of the screen. Positive X is right, positive Y is up. Dragging the tracker (unlock it on the Tracker page) sets these too.")
        local function Axis(variable, label, index, tip)
            local setting = Proxy("adventureTracker" .. variable, NUMBER, label, 0,
                function() return (select(index, T.Position())) end,
                function(v) if index == 1 then T.SetPosition(v, nil) else T.SetPosition(nil, v) end end)
            K.Slider(setting, -1500, 1500, tip)
        end
        Axis("PositionX", "Horizontal offset", 1, "How far the tracker's center is right (+) or left (-) of the screen's center. 0 centers it horizontally.")
        Axis("PositionY", "Vertical offset", 2, "How far the tracker's center is above (+) or below (-) the screen's center. 0 centers it vertically.")
        K.Button("Center horizontally", "Center", function() T.SetPosition(0, nil); K.RefreshValues() end,
            "Moves the tracker to the middle of the screen from left to right, keeping its height.")
        K.Button("Default position", "Reset", function() T.ResetPosition(); K.RefreshValues() end,
            "Puts the tracker back at the top center of the screen.")

        Header("Layer", "Which layer the tracker is drawn on, from furthest back to nearest the front. Higher layers sit above other windows; the default is Medium.")
        local choices = {}
        for _, name in ipairs(S.STRATA) do
            local label = name:sub(1, 1) .. name:sub(2):lower():gsub("_", " ")
            if name == "FULLSCREEN_DIALOG" then label = "Fullscreen dialog" end
            choices[#choices + 1] = { name, label }
        end
        K.Dropdown(Setting("Strata", STRING, "Frame strata", "trackerStrata"), function() return choices end,
            "Background and Low sit behind most interface windows; Dialog, Fullscreen and Tooltip sit above them.")

        K.InSection(K.ResetButton("Reset tracker appearance", resettable, Look.Reset,
            "Puts the tracker's frame, text and layer back to the defaults. Its layout, size, place and shown metrics are left as they are."), intro)
    end,
})
