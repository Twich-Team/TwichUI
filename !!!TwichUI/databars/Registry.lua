-- Declarations are internal. A source reads game data, and one or more providers present that data.
-- The selector argument is the only setting that participates in the snapshot key.
local R = TwichUI
local D = { providers = {}, sources = {}, catalog = {} }
R.Databars = D
D.statusLabels = {
    empty = "None", loading = "Loading", stale = "Out of date",
    unavailable = "Unavailable", restricted = "Restricted",
}

function D.Readable(value)
    return not ((issecretvalue and issecretvalue(value)) or (canaccessvalue and not canaccessvalue(value)))
end

function D.PlainTable(value)
    return D.Readable(value) and type(value) == "table" and not (issecrettable and issecrettable(value))
        and not (canaccesstable and not canaccesstable(value))
end

function D.Number(value)
    if D.Readable(value) and type(value) == "number" and value == value
        and value > -math.huge and value < math.huge then return value end
end

function D.Whole(value, minimum, maximum)
    local n = D.Number(value)
    if n and n >= minimum and n <= maximum and n % 1 == 0 then return n end
end

function D.RegisterSource(id, spec)
    assert(not D.sources[id], "Duplicate databar source " .. id)
    spec.id = id
    D.sources[id] = spec
end

function D.RegisterProvider(id, spec)
    assert(not D.providers[id], "Duplicate databar provider " .. id)
    assert(not spec.source or D.sources[spec.source], "Unknown databar source")
    spec.id = id
    D.providers[id] = spec
    D.catalog[#D.catalog + 1] = spec
end

function D.Selection(provider, settings)
    if provider.selector == "brokerName" then return D.BrokerName(settings.brokerName) end
    if provider.selector then return D.Whole(settings[provider.selector], 1, 2147483647) end
end

function D.BrokerName(value)
    if D.Readable(value) and type(value) == "string" and value ~= "" and #value <= 128 and not value:find("[%c|]") then
        return value
    end
end

function D.SourceKey(provider, instance)
    local selection = D.Selection(provider, instance) or provider.defaultSelection
    if not provider.source or (provider.selector and not provider.optionalSelection and not selection) then return end
    if selection then return provider.source .. ":" .. selection, selection end
    return provider.source
end

-- A formatter receives a read-only snapshot and returns plain text. The renderer owns escaping and icon layout.
function D.Present(instance, snapshot)
    local provider = D.providers[instance.provider]
    if not provider then return "Unavailable", "unavailable" end
    if not (provider.source or provider.observe) then
        local value, status
        if provider.format then value, status = provider.format(instance) end
        return value, status or "ready"
    end
    if not snapshot then
        if provider.selector and not provider.optionalSelection and not D.Selection(provider, instance) then
            return "Choose " .. provider.label, "empty"
        end
        return "Loading", "loading"
    end
    if snapshot.status == "ready" then
        local text, status = provider.format(instance, snapshot.data)
        return text, status or "ready", provider.icon and provider.icon(instance, snapshot.data) or snapshot.data.icon
    end
    return D.statusLabels[snapshot.status] or D.statusLabels.unavailable, snapshot.status
end

-- Compact elapsed and remaining time for Data Bars readings.
function D.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds))
    local hours, minutes = math.floor(seconds / 3600), math.floor(seconds / 60)
    if hours >= 24 then return ("%dd %dh"):format(math.floor(hours / 24), hours % 24) end
    if hours > 0 then return ("%dh %02dm"):format(hours, minutes % 60) end
    return ("%d:%02d"):format(minutes, seconds % 60)
end
