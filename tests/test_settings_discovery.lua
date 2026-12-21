-- Account-wide release discovery uses real registry entries, with bounded persistence.
TwichUI = {SettingsKit={pages={overview={group="home"},explore={group="home"},whatsNew={group="home"},healerWatch={group="combat"}}}}
local held=false
TwichUI.Persist={IsHeld=function() return held end}
dofile((REPO or "") .. "TwichUI_Settings/Discovery.lua")
local D=TwichUI.SettingsDiscovery
assert(D.UnreadCount()==4 and D.GroupBadge("home")=="New" and D.GroupBadge("combat")=="Updated")
assert(TwichUISettingsDiscoveryDB==nil, "reads do not initialize account data")
assert(D.Badge("overview")=="Updated" and D.Badge("explore")=="New")
assert(D.Visit("explore") and D.Badge("explore")==nil and D.UnreadCount()==3)
assert(not D.Visit("explore"))
TwichUISettingsDiscoveryDB.seen.obsolete=true
assert(D.Visit("overview") and not TwichUISettingsDiscoveryDB.seen.obsolete, "writes retain only current manifest IDs")
assert(D.MarkAll() and D.UnreadCount()==0 and not D.GroupBadge("home"))
TwichUISettingsDiscoveryDB={v=D.VERSION+1,seen={unknown=true}}
local newer=TwichUISettingsDiscoveryDB
assert(not D.MarkAll() and TwichUISettingsDiscoveryDB==newer, "a newer store survives")
TwichUISettingsDiscoveryDB=nil
held=true
assert(not D.Visit("overview") and not TwichUISettingsDiscoveryDB, "held account data prevents writes")
held=false
TwichUI.SettingsKit.pages.explore=nil
assert(D.UnreadCount()==3 and D.Badge("explore")==nil, "unavailable destinations are omitted")
print("settings discovery OK")
