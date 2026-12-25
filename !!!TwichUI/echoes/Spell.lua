-- TwichUI: Echoes of Faith, which spell
-- The spell IDs below are NOT confirmed against WoW: Forever. They come from two addons made for Forever: GlowingBars
-- names the Priest spell 401859 "Prayer of Mending", and EllesmereUI's raid frames track the buff as 41635. Until
-- `/tui eof probe` has been run in the game on a Priest, both are candidates. The name is checked too (the name of
-- spell 401859 as the game spells it), so a wrong ID cannot match a different spell by accident, and a right name
-- with a new ID is reported by the probe rather than silently accepted.

local R = TwichUI
local S = {}
R.EchoesSpell = S

S.CAST_ID = 401859                          -- candidate: the spell the player casts (and what is checked for the cooldown)
-- 1240826 was reported by the owner in the game as the ID of the spell (2026-12-17: casting it was not counted until
-- it was added); 1240827 is the next trainer rank of the same talent (modules/TrainingData.lua), not yet seen.
-- 1240848 is the BUFF on the target, confirmed in the game 2026-12-19 (/tui eof probe: 'YOUR prayer [spell 1240848]', 5
-- charges, 30 s). 1240826 is the cast. The native slots filter on the buff ID alone (S.AURA_ID).
S.AURA_ID = 1240848
-- Rank-specific BUFF IDs for the party frame sprite (EllesmereUI_BuffPresets.lua, YourPrayerOfMending 1.0.0). Only
-- 1240848 is confirmed in game. Cast IDs are deliberately absent.
S.AURA_IDS = { [401877] = true, [1240848] = true, [1240849] = true }
S.IDS = { [401859] = true, [41635] = true, [1240826] = true, [1240827] = true, [1240848] = true }
S.FALLBACK_NAME = "Prayer of Mending"
S.FALLBACK_ICON = [[Interface\Icons\Spell_Holy_PrayerOfMending]]

local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
S.Plain = Plain

local function Info(id)
    if not (C_Spell and C_Spell.GetSpellInfo) then return nil end
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    if ok and type(info) == "table" then return info end
end

function S.Name()
    local info = Info(S.CAST_ID)
    return info and Plain(info.name) and type(info.name) == "string" and info.name or S.FALLBACK_NAME
end

function S.Icon()
    local info = Info(S.CAST_ID)
    local icon = info and (info.iconID or info.originalIconID)
    return icon and Plain(icon) and icon or S.FALLBACK_ICON
end

-- Is this spell ID (from an event or an aura) the prayer? A hidden ID is never a match.
function S.Matches(id, name)
    if id ~= nil then
        if not Plain(id) then return false end
        if S.IDS[id] then return true end
    end
    if name ~= nil and Plain(name) and type(name) == "string" and name == S.Name() then return true end
    return false
end
