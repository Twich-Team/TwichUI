-- Personal Vitals on the shared canvas. The sample is the real renderer with made-up values: nothing here reads the
-- player, writes a sample anywhere, or needs the Test Lab.
local R = TwichUI
local S = R.SettingsCenter

local CLASS_NAMES = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
    SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
local HEALTH, MANA, ABSORB = 5000, 3500, 6500
local SCENES = { { "idle", "Idle" }, { "partial", "Partial health" }, { "critical", "Critical health" },
    { "incoming", "Incoming healing" }, { "shield", "Shield overflow" }, { "casting", "Casting" },
    { "channel", "Channeling" }, { "interrupted", "Interrupted" } }
local HEAL, DRAIN = [[Interface\Icons\Spell_Holy_GreaterHeal]], [[Interface\Icons\Spell_Shadow_SiphonMana]]
local VALUES = {
    idle = { health = 3400, power = .75 }, partial = { health = 2500, power = .65 },
    critical = { health = 850, power = .35, rim = true }, incoming = { health = 3500, power = .65, incoming = 750 },
    shield = { health = 3500, power = .65, incoming = 750, absorb = ABSORB },
    casting = { health = 3400, power = .75, cast = { progress = 54, name = "Greater Heal", seconds = "1.1 s", icon = HEAL } },
    channel = { health = 3400, power = .6, cast = { progress = 38, name = "Mind Flay", seconds = "1.1 s", icon = DRAIN } },
    interrupted = { health = 3400, power = .6, cast = { progress = 46, name = "Interrupted", interrupted = true, icon = HEAL } },
}

local TOP = 16   -- room for the shield total above the instrument

S.Register("personalVitals", function(w)
    local V, Page = R.PersonalVitals, R.PersonalVitalsSettings
    local C, D = V.Config, V.Renderer
    Page.theme = w.ctx
    local scene, class = "idle", nil
    local function Class()
        if class then return class end
        local token = UnitClass and select(2, UnitClass("player"))
        return CLASS_NAMES[token] and token or "PRIEST"
    end
    local classes = {}
    for i, token in ipairs(D.CLASSES) do classes[i] = { token, CLASS_NAMES[token] } end

    local vitals, cast
    local function Draw()
        local style, values = V.Style(w.ctx), VALUES[scene]
        style.class = Class()
        vitals:Apply(style)
        local role = D.PowerRole(style.class)
        local powerMax = role == "mana" and MANA or 100
        local power = math.floor(values.power * powerMax + .5)
        local absorb = values.absorb or 0
        vitals:Update({ health = values.health, healthMax = HEALTH, power = power, powerMax = powerMax,
            incoming = values.incoming, absorb = absorb, rim = values.rim,
            healthText = V.Format(values.health, HEALTH, style.healthText, style.abbreviate),
            powerText = V.Format(power, powerMax, style.powerText, style.abbreviate),
            absorbText = absorb > 0 and style.showWard and style.showAbsorbTotal
                and (V.Format(absorb, HEALTH, "current", style.abbreviate) .. " absorb") or "" })
        cast:Apply(style)
        if values.cast then cast:Update(values.cast) end
        cast:SetShown(values.cast ~= nil and style.showCast)
        return style, values
    end

    local quick = { whole = { { Page.Id("width"), "Width" } }, cast = { { Page.Id("castWidth"), "Width" } } }
    S.VisualEditor(w, {
        page = "personalVitals", name = "Personal Vitals", whole = "Whole design", maxFit = 2.4, margins = { 60, 60 },
        include = function(row) return Page.objects[row.id] ~= nil end,
        classify = function(row) return Page.objects[row.id] end,
        tool = function() return false end,
        quick = quick,
        objectName = function(key)
            return ({ health = "Health", power = "Power", values = "Values", class = "Class emblem", ward = "Wardglass",
                cast = "Cast bar" })[key]
        end,
        parts = { { "health", "Health" }, { "power", "Power" }, { "values", "Values" }, { "class", "Class emblem" },
            { "ward", "Wardglass" }, { "cast", "Cast bar" } },
        partRows = 8, stableParts = true, actualSize = true, previewOnly = true,
        -- a part the sample doesn't show offers the sample that does; nothing saved changes
        offer = function(object)
            local values = VALUES[scene]
            if object == "cast" then
                if not C.Get("showCast") then return nil, nil, "The cast bar is turned off." end
                if not values.cast then return "Show the casting example", function() scene = "casting" end end
            elseif object == "ward" then
                if not C.Get("showWard") then return nil, nil, "Shields are turned off." end
                if not values.absorb then return "Show the shield example", function() scene = "shield" end end
            elseif object == "class" and not C.Get("showEmblem") then return nil, nil, "The class emblem is turned off."
            end
        end,
        scenarios = { noPlay = true, list = SCENES, get = function() return scene end, set = function(key) scene = key end },
        samples = { { key = "class", list = classes, get = Class, set = function(value) class = value end, width = 140 } },
        onHide = function() scene, class = "idle", nil end,
        render = function(box)
            vitals, cast = D.Vitals(box, w.ctx), D.Cast(box, w.ctx)
            w.vitalsSample = { vitals = vitals, cast = cast }
            return {
                update = function()
                    local style, values = Draw()
                    local spec, castSpec = D.geometry.vitals, D.geometry.cast
                    -- the canvas shows the instrument at its own scale; the cast bar's is relative to it
                    local ratio = style.castScale / style.scale
                    local width, castWidth = style.width, style.castWidth
                    local icon = style.showCastIcon and castSpec.icon + 2 or 0
                    local wide = math.max(width, (castWidth + icon * 2) * ratio)
                    local left, castLeft = (wide - width) / 2, (wide - castWidth * ratio) / 2
                    local castTop = TOP + spec.height + castSpec.gap
                    vitals:ClearAllPoints()
                    vitals:SetPoint("TOPLEFT", box, "TOPLEFT", left, -TOP)
                    cast:SetScale(ratio)
                    cast:ClearAllPoints()
                    cast:SetPoint("TOPLEFT", box, "TOPLEFT", castLeft / ratio, -castTop / ratio)
                    -- the cast bar's room is kept whether or not one shows, so the instrument never moves
                    local tall = castTop + castSpec.height * ratio

                    local parts = {}
                    local function Add(key, object, title, x, y, pw, ph, level)
                        parts[#parts + 1] = { key = key, object = object, title = title, x = x, y = y, w = pw, h = ph, level = level }
                    end
                    local delta = width - spec.width
                    for _, key in ipairs({ "health", "power" }) do
                        local rail = spec[key]
                        Add(key, key, key == "health" and "Health" or "Power", left + rail[1], TOP + rail[2], rail[3] + delta, rail[4])
                    end
                    local s = spec.socket
                    Add("class", "class", "Class emblem", left + s[1], TOP + s[2], s[3], s[4], 14)
                    for _, key in ipairs({ "health", "power" }) do
                        local text = key == "health" and vitals.healthText or vitals.powerText
                        if (text:GetText() or "") ~= "" then
                            local rail = spec[key]
                            local tw = math.max(30, math.min(160, text:GetStringWidth() or 60))
                            local x = style.textAlign == "LEFT" and spec.textLeft or style.textAlign == "RIGHT"
                                and width - spec.textRight - tw or spec.label + delta / 2 - tw / 2
                            Add("values:" .. key, "values", "Values", left + x, TOP + rail[2] + 1, tw, rail[4] - 2, 16)
                        end
                    end
                    if (values.absorb or 0) > 0 and style.showWard then
                        local g = spec.gem
                        Add("ward", "ward", "Wardglass", left + g[1] + delta - 2, TOP + g[2] - 2, g[3] + 4, g[4] + 4, 18)
                        if style.showAbsorbTotal then
                            Add("ward:total", "ward", "Wardglass", left + width - 92, 0, 90, TOP - 1, 16)
                        end
                    end
                    if cast:IsShown() then
                        Add("cast", "cast", "Cast bar", castLeft, castTop, castWidth * ratio, castSpec.height * ratio)
                    end
                    return wide, tall, parts
                end,
                scale = function() return C.Get("scale") / 100 end,
            }
        end,
    })
    -- review fixtures: other amounts on the sample, until the next scenario
    w.review.vitalsIs = function(key) return scene == key end
    w.review.vitalsScene = function(key) if VALUES[key] then scene = key; S.Refresh(); return true end return false end
    w.review.vitalsClass = function(token) if CLASS_NAMES[token] then class = token; S.Refresh(); return true end return false end
end)
