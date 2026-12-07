casino = casino or {}

local P = casino.places
local B = casino.builder

local SCAN_MS = 2000

local function isOff(place)
    return type(place) == "table" and type(place.data) == "table" and type(place.data.off) == "table"
end

casino.seats.guards = casino.seats.guards or {}

table.insert(casino.seats.guards, function(_, place)
    if isOff(place) then return "business_place_off" end

    return nil
end)

local sent = nil

local function publish()
    local ids = {}

    for _, place in pairs(P.all()) do
        if isOff(place) then ids[#ids + 1] = place.id end
    end

    table.sort(ids)

    local key = table.concat(ids, ",")

    if key == sent then return end

    sent = key

    local out = {}

    for _, id in ipairs(ids) do out[tostring(id)] = true end

    GlobalState.gg_casino_off = out
end

function B.offChanged(place)
    publish()

    local BZ = casino.business

    if BZ and BZ.rowOf and BZ.check then
        local row = BZ.rowOf(place)

        if row then pcall(BZ.check, row) end
    end
end

CreateThread(function()
    while not P.ready() do Wait(500) end

    while true do
        pcall(publish)
        Wait(SCAN_MS)
    end
end)
