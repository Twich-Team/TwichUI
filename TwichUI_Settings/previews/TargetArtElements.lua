-- Target Portrait Decorations' semantic preview parts: which settings each part of the sample target frame configures.
local R = TwichUI
local E = R.SettingsElements

local function Part(id, label, order, settings)
    E.Register("targetArt." .. id, { label = label, page = "targetArt", group = "Sample", order = order, settings = settings })
end
Part("frame", "Target frame", 1, { "targetArt", "targetArtStyle", "targetArtHideEllesmere" })
Part("portrait", "Portrait", 2, { "targetArtStyle" })
Part("artwork", "Artwork", 3, { "targetArtOpacity", "targetArtScale", "targetArtFramePoint", "targetArtArtPoint",
    "targetArtX", "targetArtY", "targetArtMirror", "targetArtLayer", "targetArtTuneX", "targetArtTuneY", "targetArtTuneScale" })
