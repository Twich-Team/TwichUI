-- Auraweave's default ignores: long, out-of-combat effects the bars leave out unless the player turns a group
-- back on. IDs and icons come from the WoW: Forever client data (build 1.60.1.71427): every rank and group
-- version of each named buff, consumables from their items, and every mount. Short tactical effects (shields,
-- heals over time, damage over time, cooldowns, control) are deliberately not listed.
local R = TwichUI
local C = R.AuraweaveConfig
local I = {}
R.AuraweaveIgnores = I

-- {key, class ("ALL" for everyone), label, icon file, spell IDs}
I.GROUPS = {
    { "priestFortitude", "PRIEST", "Power Word: Fortitude", 135941, {
        1243,1244,1245,2791,10937,10938,13864,21562,21564,23947,23948,450086 } },
    { "priestSpirit", "PRIEST", "Divine Spirit", 135898, {
        14752,14818,14819,16875,27681,27841 } },
    { "priestShadowProtection", "PRIEST", "Shadow Protection", 135945, {
        976,10957,10958,27683 } },
    { "priestInnerFire", "PRIEST", "Inner Fire", 135926, {
        588,602,1006,7128,10951,10952 } },
    { "priestShadowform", "PRIEST", "Shadowform", 136200, {
        15473 } },
    { "mageIntellect", "MAGE", "Arcane Intellect", 135932, {
        1459,1460,1461,10156,10157,13326,16876,23028,364161 } },
    { "mageArmor", "MAGE", "Frost, Ice and Mage Armor", 135991, {
        168,6117,7300,7301,7302,7320,10219,10220,22782,22783 } },
    { "mageMagic", "MAGE", "Amplify and Dampen Magic", 136006, {
        604,1008,8450,8451,8455,10169,10170,10173,10174 } },
    { "druidWild", "DRUID", "Mark of the Wild", 136078, {
        1126,5232,5234,6756,8907,9884,9885,16878,21849,21850,24752,364163,1291335,1310503 } },
    { "druidThorns", "DRUID", "Thorns", 136104, {
        467,782,1075,8914,9756,9910 } },
    { "paladinMight", "PALADIN", "Blessing of Might", 135908, {
        19740,19834,19835,19836,19837,19838,25291,25782,25916 } },
    { "paladinWisdom", "PALADIN", "Blessing of Wisdom", 135912, {
        19742,19850,19852,19853,19854,25290,25894,25918 } },
    { "paladinKings", "PALADIN", "Blessing of Kings", 135995, {
        20217,25898,1213408 } },
    { "paladinAuras", "PALADIN", "Paladin auras", 135893, {
        465,643,1032,7294,8990,10290,10291,10292,10293,10298,10299,10300,10301,13008,19746,19876,19888,19891,
        19895,19896,19897,19898,19899,19900,20218,420998,449669,1232703,1233344 } },
    { "paladinFury", "PALADIN", "Righteous Fury", 135962, {
        25780,407627 } },
    { "warlockArmor", "WARLOCK", "Demon and Fel Armor", 136156, {
        687,696,706,1086,11733,11734,11735,403619 } },
    { "warlockUtility", "WARLOCK", "Water Breathing and Detect Invisibility", 136152, {
        132,2970,5697,6512,11649,11743,16882,469668 } },
    { "warlockBloodPact", "WARLOCK", "Blood Pact", 136124, {
        6307,7804,7805,11766,11767 } },
    { "hunterAspects", "HUNTER", "Hunter aspects", 132252, {
        5118,13159,13161,13163,13165,14318,14319,14320,14321,14322,20043,20190,25296,415423,469145,1299445,
        1299446,1299447 } },
    { "hunterTrueshot", "HUNTER", "Trueshot Aura", 132329, {
        19506,20905,20906,1299346,1299348 } },
    { "shamanUtility", "SHAMAN", "Water Breathing and Water Walking", 135863, {
        131,546 } },
    { "shamanWolf", "SHAMAN", "Ghost Wolf", 136095, {
        2645 } },
    { "warriorStances", "WARRIOR", "Stances", 132275, {
        71,2457,2458 } },
    { "rogueStealth", "ROGUE", "Stealth", 132320, {
        1784,1785,1786,1787 } },
    { "food", "ALL", "Well Fed (food)", 136000, {
        19705,19706,19708,19709,19710,19711,24799,24870,25694,25941,1225778,1225779,1225780,1225782,1248406,
        1248420,1248421,1248422,1248688,1249519,1249520,1249521,1249523,1249907,1249926,1249927,1294007,1302064,
        1319310 } },
    { "elixirs", "ALL", "Flasks and elixirs", 134812, {
        673,2336,2367,2374,2378,3160,3164,3166,3219,3220,3222,3223,3593,6512,7178,7844,11319,11328,11334,11348,
        11349,11371,11389,11390,11396,11405,11406,11407,11474,12608,17038,17535,17537,17538,17539,17626,17627,
        17628,17629,21920,22807,24361,24363,439959,1245244,1245249,1250887,1250918,1250920,1250922,1250924,
        1250925,1250926,1250928,1250931,1250932,1250940,1250941,1250942,1250944,1250948,1250971,1250972,1250974,
        1250976,1250978,1250979,1250981,1250984,1250985,1250986,1250988,1250989,1293740,1293741,1293742,1293743,
        1310077,1327736,1327737,1327738,1327751,1327753,1328032,1328118,1328127 } },
    { "scrolls", "ALL", "Scrolls", 136126, {
        8091,8094,8095,8096,8097,8098,8099,8100,8101,8112,8113,8114,8115,8116,8117,8118,8119,8120,12174,12175,
        12176,12177,12178,12179,435563,1296202,1302285,1302303,1327754 } },
    { "worldBuffs", "ALL", "World buffs", 134153, {
        15366,16609,22817,22818,22820,22888,23735,23736,23737,23738,23766,23767,23768,23769,24425,355363,355365,
        355366,1304452,1304594,1304690,1304751,1304753,1304759,1304767,1304769,1304771,1304772,1304775,1304778,
        1304780,1304782 } },
    { "mounts", "ALL", "Mounts", 132261, {
        458,459,468,470,471,472,578,579,580,581,3363,5784,6648,6653,6654,6777,6896,6897,6898,6899,8394,8395,
        8396,8980,10787,10788,10789,10790,10792,10793,10795,10796,10798,10799,10800,10801,10802,10803,10804,
        10873,10969,13819,15779,15780,15781,16055,16056,16058,16059,16060,16080,16081,16082,16083,16084,17229,
        17450,17453,17454,17455,17456,17458,17459,17460,17461,17462,17463,17464,17465,17481,18363,18989,18990,
        18991,18992,22717,22718,22719,22720,22721,22722,22723,22724,23161,23214,23219,23220,23221,23222,23223,
        23225,23227,23228,23229,23238,23239,23240,23241,23242,23243,23246,23247,23248,23249,23250,23251,23252,
        23338,23509,23510,24242,24252,24576,25675,25858,25859,25863,25953,26054,26055,26056,26332,26655,29059,
        30174,31700,64659,370637,381598,406634,429856,429857,434508,436288,436289,436327,436329,446685,461607,
        463005,463006,463007,473848,473853,473855,473858,473859,473860,473869,473870,473871,473874,473875,
        473877,473882,473886,473887,473900,1214283,1215378,1215380,1216141,1217142,1217143,1217144,1217146,
        1217147,1217148,1217150,1217151,1217152,1217154,1217155,1217156,1220565,1220566,1220567,1220568,1229305,
        1229308,1237632,1277329,1277330,1277336,1279399,1281530,1286011,1286021,1286022,1286024,1286025,1286026,
        1294897,1295387,1295678,1295683,1296534,1298450,1298496,1301636,1302661,1303075,1303215,1309208,1309268,
        1309270,1309271,1309272,1309346,1309347,1309348,1309349,1309350,1309377,1309379,1309380,1309381,1309405,
        1321200,1321221,1321233 } },
}

local cached, value
-- The set of spell IDs left out of helpful bars. Harmful bars have no defaults.
function I.Hidden(scope)
    if scope ~= "helpful" then return nil end
    local saved = C.Get("defaultsShown")
    if cached and value == saved then return cached end
    value, cached = saved, {}
    for _, group in ipairs(I.GROUPS) do
        if not I.IsShown(group[1]) then
            for _, id in ipairs(group[5]) do cached[id] = true end
        end
    end
    return cached
end
function I.IsShown(key)
    return ("," .. C.Get("defaultsShown") .. ","):find("," .. key .. ",", 1, true) ~= nil
end
-- shown: true puts a group back on the bars, false returns it to the default.
function I.SetShown(key, shown)
    local list = {}
    for _, group in ipairs(I.GROUPS) do
        local on = group[1] == key and shown or group[1] ~= key and I.IsShown(group[1])
        if on then list[#list + 1] = group[1] end
    end
    return C.Set("defaultsShown", #list > 0 and table.concat(list, ",") or "none")
end
