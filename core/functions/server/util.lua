functions = functions or {}

local function plainName(name)
    if type(name) ~= "string" then return nil end

    name = name:gsub("[%c<>]", ""):match("^%s*(.-)%s*$")

    return name ~= "" and name or nil
end

functions.PlayerName = function(source, fallback)
    local ok, name = pcall(gg.framework.GetName, source)

    name = ok and plainName(name) or nil

    if name then return name end

    return plainName(fallback) or plainName(GetPlayerName(source)) or lang:get("player_fallback_name")
end

functions.Identifier = function(source)
    if type(source) ~= "number" or source <= 0 then return nil end

    local ok, identifier = pcall(gg.framework.GetIdentifier, source)

    if ok and type(identifier) == "string" and identifier ~= "" then return identifier end

    return nil
end

functions.Online = function(source)
    return type(source) == "number" and GetPlayerName(source) ~= nil
end

functions.PedCoords = function(source)
    local ped = GetPlayerPed(source)

    if not ped or ped == 0 then return nil end

    return GetEntityCoords(ped)
end

functions.Distance = function(a, b)
    if not a or not b then return math.huge end

    local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0.0) - (b.z or 0.0)

    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

functions.Near = function(source, coords, distance)
    return functions.Distance(functions.PedCoords(source), coords) <= (distance or 3.0)
end

functions.Notify = function(source, key, status, ...)
    if not source then return end

    TriggerClientEvent("gg_casino:client:notice", source, { text = lang:get(key, ...), status = status or "info" })
end

functions.MatchMeta = function(metadata)
    if type(metadata) ~= "table" then return nil end

    local out, any = {}, false

    for key, value in pairs(metadata) do
        local kind = type(value)

        if kind == "string" or kind == "number" or kind == "boolean" then
            out[key] = value
            any = true
        end
    end

    return any and out or nil
end
