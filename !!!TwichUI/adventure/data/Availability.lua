-- Content availability is a release decision independent of installed map, encounter and item records.
-- Sources, build and update procedure: docs/adventure-center-reference.md.
local A = TwichUI.Adventure
A.Reference.availability = {
    -- Classic-era dungeons retained in the Forever dungeon catalog and the nine Forever launches.
    available = { 33, 34, 36, 43, 47, 48, 70, 90, 109, 129, 189, 209, 229, 230, 289, 329, 349, 389, 429, 1229,
        2959, 2970, 2974, 2994, 2998, 2999, 3001, 3039, 3065,
        -- Blizzard's December 9 raid release
        249, 2981, 3052 },
    announced = {},
    unconfirmed = { 409, 469, 509, 531, 533 },
    -- Legacy client entry. No supported dungeon route of this name.
    unsupported = { 309 },
}
