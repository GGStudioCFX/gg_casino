casino = casino or {}
casino.owners = casino.owners or {}

local O = casino.owners
local MS = casino.machines

O.warnings = O.warnings or {}

local W = O.warnings

W.LOOP_MS = 5000
W.AGAIN_S = 1800

local MONEY = { owner = true, manager = true }

local dirty = {}
local told = {}

O.alerts = O.alerts or {}

local A = O.alerts
local ALERT_KVP = "gg_casino:owner_alerts:%s"
local alertsOf = {}

function A.on(who)
    local identifier = type(who) == "number" and functions.Identifier(who) or who

    if type(identifier) ~= "string" or identifier == "" then return false end

    local on = alertsOf[identifier]

    if on == nil then
        on = GetResourceKvpInt(ALERT_KVP:format(identifier)) == 1
        alertsOf[identifier] = on
    end

    return on
end

function A.set(identifier, on)
    if type(identifier) ~= "string" or identifier == "" then return false end

    on = on == true
    alertsOf[identifier] = on

    if on then SetResourceKvpInt(ALERT_KVP:format(identifier), 1) else DeleteResourceKvp(ALERT_KVP:format(identifier)) end

    return on
end

function W.checked(id)
    id = tonumber(id)

    if id then dirty[id] = true end
end

local function free()
    return casino.chips ~= nil and casino.chips.free ~= nil and casino.chips.free() == true
end

function W.mostBetOf(place)
    local steps = O.capSteps(place)

    if not steps then return 0 end

    local most, cap = steps.most, (O.betCapOf or O.capOf)(place)

    if cap then most = math.max(steps.least, math.min(most, cap)) end

    return math.max(0, math.floor(most))
end

function W.timesOf(place)
    if MS.isMachine(place.kind) then
        local E = casino.slotEngine
        local G = E and E.games and E.games[place.kind]

        return tonumber(G and G.MAX_WIN) or O.COVER
    end

    if place.kind == "holdem" then return 0 end

    local BZ = casino.business

    if BZ and BZ.coverOf then return BZ.coverOf(place) end

    return O.tableCover()
end

function W.biggestOf(id)
    local best, at = 0, nil

    for _, place in ipairs(O.placesOf(id)) do
        if O.typeOf(place.kind) and not O.closed(place) then
            local win = W.mostBetOf(place) * W.timesOf(place)

            if win > best then best, at = win, place end
        end
    end

    return best, at
end

function W.of(id)
    local house = O.get(id)

    if not house or free() then return nil end

    local out = nil
    local float = math.floor(tonumber(house.money) or 0)
    local big, place = W.biggestOf(house.id)

    if place and big > 0 and float < big then
        out = out or {}
        out.low = { float = float, need = big, place = place.id, game = place.kind, bet = W.mostBetOf(place) }
    end

    local day = O.upkeep and O.upkeep.dayOf and O.upkeep.dayOf(house.id) or 0

    if day > 0 and float < day then
        out = out or {}
        out.upkeep = { float = float, day = day }
    end

    local owed = O.owes and O.owes(house.id) or 0

    if owed > 0 then
        out = out or {}
        out.owed = { dollars = owed }
    end

    return out
end

local function tell(house, key, ...)
    return W.tellRoles(house, MONEY, key, ...)
end

function W.tellRoles(house, roles, key, ...)
    for _, player in ipairs(GetPlayers()) do
        local source = tonumber(player)
        local identifier = source and functions.Identifier(source)

        if identifier and roles[O.roleOf(house.id, identifier)] and A.on(identifier) then functions.Notify(source, key, "error", ...) end
    end
end

local function look(id, now)
    local house = O.get(id)

    if not house then
        told[id] = nil

        return
    end

    local found = W.of(id) or {}
    local was = told[id] or {}

    if found.low and (not was.low or now - was.low >= W.AGAIN_S) then
        was.low = now
        tell(house, "owners_warn_low", house.name, O.money(found.low.need), O.money(math.max(0, found.low.float)))
    end

    if found.upkeep and (not was.upkeep or now - was.upkeep >= W.AGAIN_S) then
        was.upkeep = now
        tell(house, "owners_warn_upkeep", house.name, O.money(found.upkeep.day), O.money(math.max(0, found.upkeep.float)))
    end

    if found.owed and (not was.owed or now - was.owed >= W.AGAIN_S) then
        W.tellRoles(house, was.owed and MONEY or { manager = true }, "owners_warn_owed", house.name, O.money(found.owed.dollars))
        was.owed = now
    end

    if not found.low then was.low = nil end
    if not found.upkeep then was.upkeep = nil end
    if not found.owed then was.owed = nil end

    told[id] = (was.low or was.upkeep or was.owed) and was or nil
end

W.look = look

CreateThread(function()
    local turns = 0

    while true do
        Wait(W.LOOP_MS)

        turns = turns + 1

        local ids, seen = {}, {}

        for id in pairs(dirty) do
            ids[#ids + 1] = id
            seen[id] = true
        end

        if turns % 12 == 0 then
            for id in pairs(told) do
                if not seen[id] then ids[#ids + 1] = id end
            end
        end

        dirty = {}

        local now = os.time()

        for _, id in ipairs(ids) do
            local ok, err = pcall(look, id, now)

            if not ok then gg.print.error(("Player casinos: warnings for casino %s: %s"):format(tostring(id), tostring(err))) end
        end
    end
end)
