dofile(TESTS .. "harness.lua")
local c = MakeClient("Rich", { "!!!TwichUI" })
c.LOADED["!!!TwichUI"] = true; c.FireEvent("ADDON_LOADED", "!!!TwichUI")
local f = assert(loadfile(ROOT .. "groupfinder/Model.lua")); setfenv(f, c); f("!!!TwichUI", {})
local M = c.TwichUI.GroupFinder.Model
local a = { id=1, leader="Stoneward", solo=false, activities={10,11}, activityName="Blackrock Depths", activityNames={"Blackrock Depths","Scholomance"}, openings={TANK=0,HEALER=1,DAMAGER=0}, age=20 }
local b = { id=2, leader="Dawnmend", solo=true, activities={10,11}, activityName="Blackrock Depths", activityNames={"Blackrock Depths","Scholomance"}, roles={HEALER=true,DAMAGER=true}, class="PRIEST", level=60, style="UNKNOWN",age=12,friendCount=1 }
local filters = M.Defaults("groups")
assert(M.Matches(a, filters, "groups") and not M.Matches(b,filters,"groups"))
filters.activitiesNone=true
assert(not M.Matches(a,filters,"groups") and not M.Matches(b,filters,"players"), "explicit no dungeons never means all")
filters.activitiesNone=false
filters.activities = { [11]=true }
assert(M.Matches(a,filters,"groups"), "multi-activity OR matching")
filters.activities = { [12]=true }
assert(not M.Matches(a,filters,"groups"))
filters.activities, filters.roles = {}, {TANK=true}
assert(not M.Matches(a,filters,"groups"), "group filter uses remaining role, not tank already present")
filters.roles = { HEALER=true }
assert(M.Matches(a,filters,"groups"))
filters.needsRole = true
assert(not M.Matches(a,filters,"groups"), "missing advertised roles cannot match")
assert(M.Matches(a,filters,"groups",{advertised={HEALER=true}}))
assert(not M.Matches(a,filters,"groups",{advertised={TANK=true}}))
assert(M.Matches(a,filters,"groups",{advertised={TANK=true}}, "HEALER"), "local role preference overrides the advertised selection for matching")
assert(not M.Matches(a,filters,"groups",{advertised={HEALER=true}}, "TANK"), "the advertised role does not leak into an explicit preference")
assert(M.Matches(a,filters,"groups",{advertised={}, assigned="HEALER"}, "auto"), "a public assigned role can back up an empty native selection")
assert(not M.Matches(a,filters,"groups",{advertised={TANK=true}, assigned="HEALER"}, "auto"), "the native selected roles take precedence over an assigned role")
assert(not M.Matches(b,filters,"players",{known=true,openings={DAMAGER=1}}), "same role must match both constraints")
assert(M.Matches(b,filters,"players",{known=true,openings={HEALER=1,DAMAGER=0}}))
assert(not M.Matches(b,filters,"players",{known=true,openings={HEALER=0,DAMAGER=0,TANK=1}}))
assert(M.Matches(b,filters,"players",{known=false,reason="Unknown"}), "manual roles remain usable without party composition")
assert(not M.Matches(b,filters,"players",{solo=true}, "HEALER"), "explicit solo plan already has its chosen healer")
assert(M.Matches(b,filters,"players",{solo=true}, "TANK"), "an explicit solo plan can fill other roles")
assert(not M.Matches(b,filters,"players",{solo=true,known=true,openings={HEALER=1}}, "HEALER"), "a solo plan uses the deliberately chosen role")
assert(M.Matches(b,filters,"players",{known=true,openings={HEALER=1}}, "HEALER"), "known party openings remain authoritative")
assert(M.RecruitOpenings({solo=false}, "TANK") == nil, "manual role cannot invent a group composition")
filters = M.Defaults("players")
filters.minLevel, filters.maxLevel = 60,60
assert(M.Matches(b,filters,"players"),"inclusive level bounds")
filters.maxLevel = 59
assert(not M.Matches(b,filters,"players"))
filters.maxLevel,filters.minLevel,filters.classes = nil,nil,{DRUID=true}
assert(not M.Matches(b,filters,"players"))
filters.classes, filters.search = {},"SCHolo"
assert(M.Matches(b,filters,"players"),"immediate case-insensitive search over every listed dungeon")
filters.search = "dawn"
assert(M.Matches(b,filters,"players"))
filters.search = "%"
assert(not M.Matches(b,filters,"players"),"search is plain text")
b.listingTitle, b.listingNote = "First clear", "Quest stops before the final boss"
filters.search = "quest stops"
assert(M.Matches(b, filters, "players"), "search includes the public listing note")
filters.search = "first clear"
assert(M.Matches(b, filters, "players"), "search includes the public listing title")
filters.search,filters.friendsOnly = "",true
assert(M.Matches(b,filters,"players") and not M.Matches(a,filters,"groups"))
filters.guildOnly = true
assert(not M.Matches(b,filters,"players"))
filters.guildOnly,filters.friendsOnly,filters.maxAge = false,false,11
assert(not M.Matches(b,filters,"players"))
assert(M.Sort({a,b},"newest")[1] == b)
local filled, openings = { TANK = 1, DAMAGER = 2 }, { TANK = 0, HEALER = 1, DAMAGER = 1 }
local mixedSlots, complete = M.RoleSlots({ capacity = 5, numMembers = 3, filled = filled, openings = openings })
assert(complete, "known five-player compositions communicate the total through their roles")
assert(#mixedSlots == 5 and mixedSlots[1].role == "TANK" and not mixedSlots[1].open and mixedSlots[2].role == "HEALER" and mixedSlots[2].open)
assert(mixedSlots[5].role == "DAMAGER" and mixedSlots[5].open, "an open damage slot is distinct from the two filled slots")
local _, missing = M.RoleSlots({ capacity = 5, numMembers = 3, filled = filled, openings = { HEALER = 1, DAMAGER = 1 } })
local _, inconsistent = M.RoleSlots({ capacity = 5, numMembers = 4, filled = filled, openings = openings })
local larger, truncated = M.RoleSlots({ capacity = 10, numMembers = 6, filled = { DAMAGER = 6 }, openings = { TANK = 2, HEALER = 2, DAMAGER = 0 } })
assert(not missing and not inconsistent and #larger == 5 and not truncated, "unknown, inconsistent, and larger compositions retain their useful count")
local soloRoles = M.RoleSlots({ roles = { HEALER = true, DAMAGER = true }, openings = { TANK = 1 } }, true)
assert(#soloRoles == 2 and soloRoles[1].role == "HEALER" and not soloRoles[1].open, "solo displays advertised roles only")
local recruit = { solo = true, actionable = true, identity = "party:member", roles = { HEALER = true, DAMAGER = true } }
assert(M.RecruitMatch(recruit, { HEALER = true }, M.OPTION_DEFAULTS) == "Matches Healer")
assert(not M.RecruitMatch(recruit, { TANK = true }, M.OPTION_DEFAULTS), "a role must match the current recruit criteria")
local elapsed = 10
c.GetTime = function() return elapsed end
b.readAt, b.age = 10, 299
local aging = M.Defaults(); aging.maxAge = 300
assert(M.Matches(b,aging,"players"))
elapsed = 12
assert(not M.Matches(b,aging,"players"), "listing age advances locally without a server search")
b.readAt, b.age = nil, 12
assert(#M.Filter({a,b},M.Defaults(),"players") == 1)

local db = c.TwichUIDB
db.groupFinder = {mode="players",players={roles={HEALER=true},needsRole=false,search="restored"}}
assert(M.Get("players").search == "restored" and M.Get("players").needsRole == false)
M.Set("players","minLevel",58)
assert(M.Get("players").minLevel == 58 and M.Get("players").roles.HEALER)
assert(M.SavePreset("players","  Healers  ",M.Get("players")))
M.Set("players","search","")
assert(M.LoadPreset("players","Healers").search == "restored")
local p = M.Get("players");p.activities={[10]=true,[999]=true}
assert(M.SavePreset("players","Dungeons",p))
assert(M.LoadPreset("players","Dungeons",{{id=10}}).activities[10])
assert(not M.Get("players").activities[999],"unavailable IDs do not hide all loaded listings")
assert(M.GetPresets("players").Dungeons.activities[999],"saved preset retains temporarily unavailable ID")
M.Set("players","activitiesNone",true)
assert(M.SavePreset("players","None",M.Get("players")))
M.Set("players","activitiesNone",false)
assert(M.LoadPreset("players","None",{{id=10}}).activitiesNone, "preset preserves explicit empty selection")
M.DeletePreset("players","Healers")
assert(not M.GetPresets("players").Healers)
assert(not M.SavePreset("players","|Tbad",{}))
local saved = db.groupFinder
assert(M.SetOption("liveUpdates", false) and M.GetOption("liveUpdates") == false)
assert(M.SetOption("liveInterval", 6) and not M.SetOption("liveInterval", 500))
assert(M.SetOption("myRole", "HEALER") and not M.SetOption("myRole", "NONE"))
f = assert(loadfile(ROOT .. "groupfinder/Model.lua"));setfenv(f,c);f("!!!TwichUI",{})
assert(c.TwichUI.GroupFinder.Model.Get("players").minLevel == 58 and db.groupFinder == saved,"restores settings without reset")
assert(c.TwichUI.GroupFinder.Model.GetOption("liveInterval") == 6 and c.TwichUI.GroupFinder.Model.GetOption("liveUpdates") == false)
assert(c.TwichUI.GroupFinder.Model.GetOption("myRole") == "HEALER", "an explicit role selection survives reload")
print("test_group_finder_model: OK")

do -- readable party summary comes from real listing data only
    local healerOpen = { numMembers=2, capacity=5, openings={TANK=1,HEALER=1,DAMAGER=1} }
    local mine = M.Summary(healerOpen, { HEALER=true })
    assert(mine.short == "2/5 · Needs healer" and mine.long == "2/5 · Healer spot open" and mine.mine == "HEALER")
    assert(M.Summary(healerOpen, { DAMAGER=true }).short == "2/5 · Needs dps" or M.Summary(healerOpen, { DAMAGER=true }).short == "2/5 · Needs DPS")
    local other = M.Summary({ numMembers=3, capacity=5, openings={TANK=1,HEALER=0,DAMAGER=1} }, { HEALER=true })
    assert(not other.mine and other.long == "3/5 · Open: Tank, DPS" and other.openText == "Open: Tank, DPS")
    local ubrs = M.Summary({ numMembers=7, capacity=10 }, { HEALER=true })
    assert(ubrs.short == "7/10" and ubrs.long == "7/10 players" and not ubrs.openText, "no invented roles for a ten-player listing")
    assert(M.Summary({ numMembers=5, capacity=5, openings={TANK=0,HEALER=0,DAMAGER=0} }, {}).short == "5/5 · Full")
    assert(M.Summary({ capacity=5 }, {}) == nil)
end
