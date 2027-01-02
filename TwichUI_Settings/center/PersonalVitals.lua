-- Personal Vitals on the shared canvas. The sample is the real renderer with made-up values: nothing here reads the
-- player, writes a sample anywhere, or needs the Test Lab.
local R = TwichUI
local S = R.SettingsCenter

local CLASS_NAMES = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
    SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
local HEALTH, MANA, ABSORB = 5000, 3500, 6500
local SCENES = { { "idle", "Idle" }, { "partial", "Partial health" }, { "critical", "Critical health" },
    { "damage", "Damage taken" }, { "recovering", "Critical with a heal" },
    { "incoming", "Incoming healing" }, { "smallheal", "Small heal" }, { "overheal", "Overhealing" },
    { "smallshield", "Small shield" }, { "fullshield", "Shield at full health" }, { "shield", "Shield overflow" },
    { "combined", "Heal and shield" }, { "casting", "Casting" },
    { "channel", "Channeling" }, { "interrupted", "Interrupted" } }
local HEAL, DRAIN = [[Interface\Icons\Spell_Holy_GreaterHeal]], [[Interface\Icons\Spell_Shadow_SiphonMana]]
local VALUES = {
    idle = { health = 3400, power = .75 }, partial = { health = 2500, power = .65 },
    critical = { health = 850, power = .35, rim = true }, incoming = { health = 3500, power = .65, incoming = 750 },
    shield = { health = 3500, power = .65, incoming = 750, absorb = ABSORB },
    damage = { health = 1000, power = .75, echo = 2500, absorb = 1000, rim = true },
    recovering = { health = 1000, power = .75, echo = 2500, incoming = 1000, absorb = 1000, rim = true },
    smallheal = { health = 2500, power = .65, incoming = 400 },
    overheal = { health = 4200, power = .65, incoming = 2400 },
    smallshield = { health = 3000, power = .65, absorb = 600 },
    fullshield = { health = 5000, power = .75, absorb = 2450 },
    combined = { health = 2500, power = .65, incoming = 1100, absorb = 1400 },
    casting = { health = 3400, power = .75, cast = { progress = 54, name = "Greater Heal", seconds = "1.1", icon = HEAL } },
    channel = { health = 3400, power = .6, cast = { channel = true, progress = 38, name = "Mind Flay", seconds = "1.1", icon = DRAIN } },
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
        vitals:SetStyle(style)
        local role = D.PowerRole(style.class)
        local powerMax = role == "mana" and MANA or 100
        local power = math.floor(values.power * powerMax + .5)
        local absorb = values.absorb or 0
        vitals:Update({ health = values.health, healthMax = HEALTH, power = power, powerMax = powerMax,
            incoming = values.incoming, absorb = absorb, rim = values.rim,
            -- Reduce motion takes the trail away on screen, so the sample has none either
            echo = not (R.Experience and R.Experience.Get("reducedMotion")) and values.echo or nil,
            healthText = V.Format(values.health, HEALTH, style.healthText, style.text.health.abbreviate),
            powerText = V.Format(power, powerMax, style.powerText, style.text.power.abbreviate),
            absorbText = absorb > 0 and style.showWard and style.showAbsorbTotal
                and tostring(absorb) or "" })
        cast:SetStyle(style)
        if values.cast then cast:Update(values.cast) end
        cast:SetShown(values.cast ~= nil and style.showCast)
        return style, values
    end

    local SUBJECTS = { { "values", "All text" } }
    for _, text in ipairs(C.TEXTS) do SUBJECTS[#SUBJECTS + 1] = { "text:" .. text, C.TEXT_NAMES[text] } end

    local quick = { whole = { { Page.Id("width"), "Width" } }, cast = { { Page.Id("castWidth"), "Width" } } }
    S.VisualEditor(w, {
        page = "personalVitals", name = "Personal Vitals", whole = "Whole design", maxFit = 2.4, margins = { 60, 60 },
        include = function(row) return Page.objects[row.id] ~= nil end,
        classify = function(row) return Page.objects[row.id] end,
        tool = function() return false end,
        quick = quick,
        choose = { label = "Edit text", list = SUBJECTS },
        links = { health = { { "text:health", "Edit health numbers" } }, power = { { "text:power", "Edit power numbers" } },
            ward = { { "text:absorb", "Edit the shield total" } },
            cast = { { "text:spell", "Edit the spell name" }, { "text:timer", "Edit the cast timer" } } },
        objectName = function(key)
            local text = key:match("^text:(%a+)$")
            if text then return C.TEXT_NAMES[text] end
            return ({ health = "Health", power = "Power", values = "Values", class = "Class emblem", ward = "Wardglass",
                cast = "Cast bar" })[key]
        end,
        parts = { { "health", "Health" }, { "power", "Power" }, { "values", "Values" }, { "class", "Class emblem" },
            { "ward", "Wardglass" }, { "cast", "Cast bar" } },
        partRows = 8, align = { ["text:spell"] = Page.Id("spellAlign") }, alignSnaps = { ["text:spell"] = Page.Id("spellX") }, standalone = function(row) return row.switch ~= nil end, tabbed = true, stableParts = true, lazyFields = true, actualSize = true, previewOnly = true,
        -- a part the sample doesn't show offers the sample that does; nothing saved changes
        offer = function(object)
            local values = VALUES[scene]
            local text = object and object:match("^text:(%a+)$")
            if text then
                if text == "health" or text == "power" then
                    if C.Get(text .. "Text") == "none" then return nil, nil, "Hidden: its number format is set to Hidden." end
                elseif text == "absorb" then
                    if not (C.Get("showWard") and C.Get("showAbsorbTotal")) then return nil, nil, "The shield total is turned off." end
                    if not values.absorb then return "Show the shield example", function() scene = "shield" end end
                else
                    local on = C.Get("showCast") and C.Get(text == "spell" and "showCastName" or "showCastTime")
                    if not on then return nil, nil, "This text is turned off." end
                    if not values.cast or (text == "timer" and values.cast.interrupted) then
                        return "Show the casting example", function() scene = "casting" end
                    end
                end
                return
            end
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
        onHide = function() scene, class = "idle", nil; VALUES.casting.cast.name = "Greater Heal" end,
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
                    local wide = math.max(width, castWidth * ratio)
                    local left, castLeft = (wide - width) / 2, (wide - castWidth * ratio) / 2
                    -- a name placed off the bar gets its own room, above or below
                    local off = style.showCast and style.showCastName and style.spellPlace or "inside"
                    local castTop = TOP + spec.height + castSpec.gap + (off == "above" and 16 * ratio or 0)
                    vitals:ClearAllPoints()
                    vitals:SetPoint("TOPLEFT", box, "TOPLEFT", left, -TOP)
                    cast:SetScale(ratio)
                    cast:ClearAllPoints()
                    cast:SetPoint("TOPLEFT", box, "TOPLEFT", castLeft / ratio, -castTop / ratio)
                    -- the cast bar's room is kept whether or not one shows, so the instrument never moves
                    local tall = castTop + (castSpec.height + (off == "below" and 16 or 0)) * ratio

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
                    -- each readout is its own target, where it is drawn; the bar around it stays the bar's
                    local function Words(region) return (region:GetText() or "") ~= "" end
                    local function Size(region)
                        return math.max(1, region:GetStringWidth() or 60),
                            math.max(10, math.min(20, region:GetStringHeight() or 14))
                    end
                    for _, key in ipairs({ "health", "power" }) do
                        local text = key == "health" and vitals.healthText or vitals.powerText
                        if Words(text) then
                            local rail, own = spec[key], style.text[key]
                            local tw, th = Size(text)
                            local x = own.align == "LEFT" and spec.textLeft or own.align == "RIGHT"
                                and width - spec.textRight - tw or spec.label + delta / 2 - tw / 2
                            Add("text:" .. key, "text:" .. key, C.TEXT_NAMES[key], left + x + own.x,
                                TOP + rail[2] + rail[4] / 2 - th / 2 - own.y, tw, th, 16)
                            parts[#parts].group = "values"
                        end
                    end
                    if (values.absorb or 0) > 0 and style.showWard then
                        local g = spec.gem
                        Add("ward", "ward", "Wardglass", left + g[1] + delta - 2, TOP + g[2] - 2, g[3] + 4, g[4] + 4, 18)
                        if style.showAbsorbTotal and Words(vitals.absorb) then
                            local own = style.text.absorb
                            local tw, th = Size(vitals.absorb)
                            Add("text:absorb", "text:absorb", C.TEXT_NAMES.absorb, left + width - 2 - tw + own.x,
                                TOP + 3 - th - own.y, tw, th, 19)   -- its foot is 3 below the frame's top
                            parts[#parts].group = "values"
                        end
                    end
                    if cast:IsShown() then
                        Add("cast", "cast", "Cast bar", castLeft, castTop, castWidth * ratio, castSpec.height * ratio)
                        -- The words are measured where the renderer puts them: the name sits at the left of its own
                        -- box (the box is centred), the timer is as wide as it reads.
                        local middle = castSpec.height / 2
                        local function Readout(key, region, boxLeft, boxWidth, centre)
                            if not (region:IsShown() and Words(region)) then return end
                            local own = style.text[key]
                            local from, tw = D.TextSpan(boxWidth or region:GetStringWidth(), region:GetStringWidth(),
                                region:GetJustifyH())
                            local _, th = Size(region)
                            Add("text:" .. key, "text:" .. key, C.TEXT_NAMES[key], castLeft + (boxLeft + from) * ratio,
                                castTop + ((centre and centre(th) or middle) - own.y - th / 2) * ratio, tw * ratio, th * ratio, 16)
                            parts[#parts].group = "values"
                        end
                        local box = cast.nameBox
                        local before = #parts
                        Readout("spell", cast.caption, box.x, box.w, box.place ~= "inside" and function(th)
                            return box.place == "above" and -1 - th / 2 or castSpec.height + 1 + th / 2
                        end or nil)
                        if #parts > before then
                            -- dragged sideways on the canvas, within what the bar allows
                            local low, high = cast.nameRange[1], cast.nameRange[2]
                            parts[#parts].slide = { row = Page.Id("spellX"), min = low, max = high, unit = ratio,
                                value = math.floor(math.max(low, math.min(high, style.text.spell.x)) + .5) }
                        end
                        local time = cast.seconds:GetStringWidth()
                        Readout("timer", cast.seconds, castSpec.seconds + castWidth - castSpec.width + style.text.timer.x - time / 2)
                    end
                    return wide, tall, parts
                end,
                scale = function() return C.Get("scale") / 100 end,
            }
        end,
    })
    -- review fixtures: another spell on the casting sample, until the next scenario
    w.review.vitalsCast = function(name)
        VALUES.casting.cast.name = name or "Greater Heal"; S.Refresh(); return true
    end
    w.review.vitalsSample = function() return vitals, cast end
    w.review.vitalsState = function() return scene, Class() end
    -- review fixtures: other amounts on the sample, until the next scenario
    w.review.vitalsIs = function(key) return scene == key end
    w.review.vitalsScene = function(key) if VALUES[key] then scene = key; S.Refresh(); return true end return false end
    w.review.vitalsClass = function(token) if CLASS_NAMES[token] then class = token; S.Refresh(); return true end return false end
end)
