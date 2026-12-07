casino = casino or {}

casino.seats = casino.seats or {}

local S = casino.seats
local P = casino.places

local taken = {}
local sitting = {}

S.REACH = 6.0
S.NEAR = 80.0
S.FLUSH_MS = 150
S.LOOK_MS = 1000
S.KEEP_MS = 2000

local dirty = {}
local snap = {}
local told = {}
local entries = {}
local changes = {}
local mine = {}
local version = 0
local flushing = false

local function seatsOf(place)
    local def = place and P.KINDS[place.kind]

    if def and casino.poker and casino.poker.isPoker and casino.poker.isPoker(place.kind) then return casino.poker.seatsOf(place) end

    return def and def.seats or 0
end

function S.of(source)
    return sitting[source]
end

function S.at(placeId)
    local out = {}
    local seats = taken[placeId]

    if not seats then return out end

    local money = casino.purse and casino.purse.at(casino.places.get(placeId)) or casino.chips
    local free = money.free and money.free() or nil
    local now = GetGameTimer()

    for seat, source in pairs(seats) do
        local entry = entries[source]

        if not entry or entry.money ~= money or now - entry.at > S.KEEP_MS then
            local held = money.held and money.held(source) or nil
            local chips = 0

            if held then
                for _, kind in ipairs(held) do chips = chips + (tonumber(kind.units) or 0) * (tonumber(kind.count) or 0) end
            else
                chips = money.balance(source) or 0
            end

            entry = { money = money, at = now, chips = chips, held = held }
            entries[source] = entry
        end

        out[seat] = { by = source, chips = entry.chips, held = entry.held, free = free or nil }
    end

    return out
end

local function crowdNow()
    local out = {}

    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)

        if id then out[#out + 1] = { id = id, at = functions.PedCoords(id), bucket = GetPlayerRoutingBucket(id) or 0 } end
    end

    return out
end

local function nearIn(crowd, place)
    local out = {}
    local bucket = place.bucket or 0

    for _, player in ipairs(crowd) do
        if player.bucket == bucket and player.at and functions.Distance(player.at, place) <= S.NEAR then out[#out + 1] = player.id end
    end

    return out
end

local function flush()
    flushing = false

    if not next(dirty) then return end

    local crowd = crowdNow()
    local list = dirty

    dirty = {}

    for placeId in pairs(list) do
        local place = P.get(placeId)
        local holders = told[placeId] or {}
        local fresh = mine[placeId] or {}

        mine[placeId] = nil

        if not place then
            told[placeId], snap[placeId], changes[placeId] = nil, nil, nil
        else
            local seats = S.at(placeId)

            version = version + 1

            for _, id in ipairs(nearIn(crowd, place)) do
                if fresh[id] ~= changes[placeId] then TriggerClientEvent("gg_casino:seats:set", id, placeId, seats) end

                holders[id] = version
            end

            if next(seats) == nil then
                for id, v in pairs(holders) do
                    if v ~= version then TriggerClientEvent("gg_casino:seats:set", id, placeId, seats) end
                end

                told[placeId], snap[placeId], changes[placeId] = nil, nil, nil
            else
                told[placeId] = holders
                snap[placeId] = { v = version, seats = seats }
            end
        end
    end
end

local function send(placeId, source)
    if not placeId then return end

    changes[placeId] = (changes[placeId] or 0) + 1
    dirty[placeId] = true

    if source and sitting[source] and sitting[source].id == placeId then
        TriggerClientEvent("gg_casino:seats:set", source, placeId, S.at(placeId))

        mine[placeId] = mine[placeId] or {}
        mine[placeId][source] = changes[placeId]

        if snap[placeId] then
            told[placeId] = told[placeId] or {}
            told[placeId][source] = snap[placeId].v
        end
    end

    if flushing then return end

    flushing = true
    SetTimeout(S.FLUSH_MS, flush)
end

CreateThread(function()
    while true do
        Wait(S.LOOK_MS)

        if next(snap) then
            local crowd = crowdNow()

            for placeId, last in pairs(snap) do
                local place = P.get(placeId)

                if place then
                    local holders = told[placeId] or {}

                    for _, id in ipairs(nearIn(crowd, place)) do
                        if holders[id] ~= last.v then
                            TriggerClientEvent("gg_casino:seats:set", id, placeId, last.seats)
                            holders[id] = last.v
                        end
                    end

                    told[placeId] = holders
                else
                    snap[placeId], told[placeId] = nil, nil
                end
            end
        end
    end
end)

local function free(source)
    local where = sitting[source]

    if not where then return nil end

    sitting[source] = nil
    entries[source] = nil

    local seats = taken[where.id]

    if seats and seats[where.seat] == source then seats[where.seat] = nil end
    if seats and next(seats) == nil then taken[where.id] = nil end

    local hook = S.hooks[P.get(where.id) and P.get(where.id).kind or ""]

    if hook and hook.left then
        local ok, err = pcall(hook.left, source, where)

        if not ok then gg.print.error(("Getting up from place %s: %s"):format(tostring(where.id), tostring(err))) end
    end

    send(where.id)

    return where
end

S.hooks = S.hooks or {}

S.guards = S.guards or {}

function S.take(source, placeId, wanted)
    local place = P.get(placeId)

    if not place then return nil, "place_gone" end

    local count = seatsOf(place)

    if count < 1 then return nil, "seat_none" end
    if not functions.Near(source, place, S.REACH) then return nil, "seat_too_far" end

    if (place.bucket or 0) ~= (GetPlayerRoutingBucket(source) or 0) then return nil, "seat_too_far" end

    local where = sitting[source]

    if where and where.id == place.id then return where.seat end

    for _, guard in ipairs(S.guards) do
        local ok, why, arg = pcall(guard, source, place)

        if ok and type(why) == "string" then return nil, why, arg end
    end

    free(source)

    local seats = taken[place.id] or {}
    local pick = nil

    local kindHook = S.hooks[place.kind]
    local held = kindHook and kindHook.held

    local function isFree(seat)
        if seats[seat] then return false end
        if not held then return true end

        local ok, busy = pcall(held, place, seat)

        return not (ok and busy == true)
    end

    for _, seat in ipairs(type(wanted) == "table" and wanted or {}) do
        seat = math.floor(tonumber(seat) or 0)

        if seat >= 1 and seat <= count and isFree(seat) then
            pick = seat

            break
        end
    end

    if not pick then
        for seat = 1, count do
            if isFree(seat) then
                pick = seat

                break
            end
        end
    end

    if not pick then return nil, "seat_full" end

    seats[pick] = source
    taken[place.id] = seats
    sitting[source] = { id = place.id, seat = pick }
    entries[source] = nil

    local hook = S.hooks[place.kind]

    if hook and hook.sat then
        local ok, err = pcall(hook.sat, source, sitting[source])

        if not ok then gg.print.error(("Sitting down at %s %s: %s"):format(tostring(place.kind), tostring(place.id), tostring(err))) end
    end

    send(place.id, source)

    return pick
end

function S.leave(source)
    return free(source)
end

function S.resetAll()
    for source in pairs(sitting) do free(source) end

    taken, sitting = {}, {}
end

function S.touched(source)
    local where = sitting[source]

    entries[source] = nil

    if where then send(where.id, source) end
end

RegisterNetEvent("gg_casino:seats:take", function(placeId, wanted)
    local source = source
    local seat, why, arg = S.take(source, tonumber(placeId), wanted)

    if not seat and why then functions.Notify(source, why, "error", arg) end

    TriggerClientEvent("gg_casino:seats:taken", source, tonumber(placeId), seat or false)
end)

RegisterNetEvent("gg_casino:seats:leave", function()
    free(source)
end)

local WANT_GAP = 2000
local wantedAt = {}

RegisterNetEvent("gg_casino:seats:want", function()
    local source = source
    local now = GetGameTimer()

    if wantedAt[source] and now - wantedAt[source] < WANT_GAP then return end

    wantedAt[source] = now

    local at = functions.PedCoords(source)
    local bucket = GetPlayerRoutingBucket(source) or 0

    for placeId, last in pairs(snap) do
        local place = P.get(placeId)

        if place and at and (place.bucket or 0) == bucket and functions.Distance(at, place) <= S.NEAR then
            TriggerClientEvent("gg_casino:seats:set", source, placeId, last.seats)
            told[placeId] = told[placeId] or {}
            told[placeId][source] = last.v
        end
    end
end)

AddEventHandler("playerDropped", function()
    local source = source

    wantedAt[source] = nil
    free(source)
    entries[source] = nil

    for _, holders in pairs(told) do holders[source] = nil end
end)

for kind, def in pairs(P.KINDS) do
    if (def.seats or 0) > 0 then
        P.hooks[kind] = P.hooks[kind] or {}

        local before = P.hooks[kind].removed

        P.hooks[kind].removed = function(place)
            local sitters = taken[place.id] or {}

            for _, source in pairs(sitters) do
                sitting[source] = nil
                TriggerClientEvent("gg_casino:seats:taken", source, place.id, false)
            end

            taken[place.id] = nil
            dirty[place.id], snap[place.id], told[place.id] = nil, nil, nil
            mine[place.id], changes[place.id] = nil, nil

            for _, source in pairs(sitters) do entries[source] = nil end

            if before then before(place) end

            local hook = S.hooks[place.kind]

            if hook and hook.left then
                for seat, source in pairs(sitters) do
                    local ok, err = pcall(hook.left, source, { id = place.id, seat = seat })

                    if not ok then gg.print.error(("Getting up from place %s as it went: %s"):format(tostring(place.id), tostring(err))) end
                end
            end
        end
    end
end
