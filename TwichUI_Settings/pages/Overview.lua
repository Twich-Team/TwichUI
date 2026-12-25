-- TwichUI settings: Home. Three ways in at the top (Home.lua: explore the features, adjust their appearance,
-- review what differs from the defaults), where to find help, and the few settings that belong to TwichUI as a
-- whole. Described last, once every page exists (Kit.lua).

local R = TwichUI
local K = R.SettingsKit

K.Page({
    key = "overview", icon = "workspaceHome", name = "TwichUI", nav = "Home", order = 0, group = "home",
    description = "A quiet interface companion for WoW: Forever. Every feature has its own page, and every one can be turned off.",
    keywords = "home start overview help general explore features appearance changed modified defaults",
    hero = true,
    build = function()
        local Header, Toggle, Button = K.Header, K.Toggle, K.Button

        Header("Help", "Neither action changes a setting.")
        Button("Welcome", "Show welcome", function()
            K.CloseOptions()
            if R.Welcome then R.Welcome.Show() end
        end, "Shows a short introduction to TwichUI and what can act for you (same as typing /tui about). It changes nothing. Setting up your interface is Guided setup, below.")
        Button("Chat commands", "View commands", function() R.RunCommand("help") end,
            "Prints the /tui commands in your chat window: this window, the Chronicle, the sharing window, the troubleshooting report and card previews.")

        -----------------------------------------------------------------------
        -- Guided setup is a tab of Layout Studio; this only opens it.
        K.RegisterCapability("overview", "layout", "setup", {
            available = function() return R.LayoutStudio ~= nil end,
            open = function() return K.OpenLayoutSetup() end,
        })
        Header("Interface layout", "Choose features, a layout and a window finish for your screen. Nothing changes until you apply, and you can undo it.")
        Button("Guided setup", "Open Guided setup", K.OpenLayoutSetup, "Opens Layout Studio on Guided setup.")

        -----------------------------------------------------------------------
        Header("General", "Settings for TwichUI as a whole.")
        Button("Reduce window motion", "Open control", function()
            R:OpenSettings("globalAppearance","reduceSettingsMotion")
        end, "Edit the account-wide motion preference in Global appearance.")
        Toggle("media", "Custom fonts and sounds",
            "Adds Alegreya, Alegreya Sans, Barlow, Cinzel and Spectral fonts, plus the bell alert sounds, to the font and sound lists of EllesmereUI and other addons. Nothing changes until you pick them there.")
        Toggle("quietLogin", "Hide addon welcome messages",
            "Hides the \"loaded\" and \"type /command for options\" lines addons print when you log in or reload. Errors and warnings still show. Type /twichui hidden to see what was hidden this session.")

        local feedback = R.UIFeedback
        if feedback then
            Header("Interface sounds", "Gentle sounds for explicit TwichUI interface actions. Your gameplay alerts keep their own sound settings.")
            Button("Interface sounds", "Open controls", function()
                R:OpenSettings("globalAppearance", feedback.ENABLED_KEY)
            end, "Choose and preview interface sounds in Global appearance.")
        end
    end,
})


-- Distinct read-only destinations in the same route registry as every feature.
K.Page({
    key = "explore", icon = "settingsDiscover", name = "Explore TwichUI", nav = "Explore", order = 1, group = "home",
    description = "Discover available features, browse by workspace and open their settings.",
    keywords = "discover features directory browse catalog",
    hero = "explore", build = function() end,
})
K.Page({
    key = "whatsNew", icon = "settingsRelease", name = "What's New", nav = "What's New", order = 2, group = "home",
    description = "See new and improved settings in TwichUI.",
    keywords = "release notes news changes updates discovery",
    hero = "whatsNew", build = function() end,
})
