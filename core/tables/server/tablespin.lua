casino = casino or {}

local TS = casino.tableSpin
local R = casino.roulette
local P = casino.places
local F = casino.fair
local M = casino.meters

local NEAR = 80.0
local GAP = 1500

local spins = {}
local unpaid = {}
local defined = false

local function meter()
    if defined then return end

    defined = true
    M.define(TS.METER, { seed = TS.SEED, rate = TS.RATE })
end

CreateThread(meter)

local function toNear(place, event, ...)
    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)

        if functions.Distance(functions.PedCoords(id), place) <= NEAR then TriggerClientEvent(event, id, ...) end
    end
end

function TS.linked(placeId)
    local place = P.get(placeId)

    if not place then return nil end
    if place.kind == "table_spin" then return place end

    local bucket = place.bucket or 0

    return (P.nearest(place, TS.REACH, function(other) return other.kind == "table_spin" and (other.bucket or 0) == bucket end))
end

function TS.feed(amount)
    meter()

    return M.feed(TS.METER, amount)
end

local function jackpot(bet)
    meter()

    local value = M.get(TS.METER)
    local won = math.floor(value * math.min(1, bet.amount / TS.FULL))

    if bet.amount >= TS.FULL then
        M.hit(TS.METER)
    else
        M.add(TS.METER, math.max(TS.SEED, value - won) - value)
    end

    return won
end

local function pay(show, give)
    if not unpaid[show] then return {} end

    unpaid[show] = nil
    give = give or R.give

    local inner = TS.RINGS.inner[show.inner]
    local outer = TS.RINGS.outer[show.outer]
    local amounts = {}

    for seat, bet in pairs(show.bets) do
        local win, top = inner.mult * bet.amount, nil

        if seat == show.seat then
            if outer.jackpot then
                top = jackpot(bet)
                win = win + top
            else
                win = win + outer.mult * bet.amount
            end
        end

        amounts[seat] = win

        local now, banked = win, false

        if bet.identifier then
            now, banked = casino.tableCover.settle(show.place or P.get(show.table), bet.identifier, bet.source, 0, win)
        end

        if not give(bet.source, bet.identifier, now) and functions.Online(bet.source) then
            functions.Notify(bet.source, "tablespin_pay_failed", "error")
        end

        R.settle(bet.source, bet.identifier, {
            round  = show.id,
            game   = "table_spin",
            place  = show.table,
            stake  = 0,
            payout = win,
            banked = banked or nil,
            detail = {
                seat = seat, side = bet.amount, reason = show.reason, hot = show.seat, inner = inner.label,
                outer = seat == show.seat and outer.label or nil, jackpot = top, commit = show.commit, seed = show.seed,
            },
        })
    end

    return amounts
end

local function publicOf(show, elapsed)
    local bets = {}

    for seat, bet in pairs(show.bets) do bets[seat] = bet.amount end

    return {
        round = show.id, table = show.table, inner = show.inner, middle = show.middle, outer = show.outer,
        seat = show.seat, bets = bets, commit = show.commit, elapsed = elapsed,
    }
end

local function play(place, s, show)
    while GetGameTimer() < show.startsAt do Wait(50) end

    s.show = show
    toNear(place, "gg_casino:tablespin:spin", place.id, publicOf(show, 0))

    while GetGameTimer() < show.startsAt + TS.SHOW.pay do Wait(50) end

    local ok, amounts = pcall(pay, show)

    if not ok then
        gg.print.error(("Table Spin %d show %s did not pay: %s"):format(place.id, show.id, tostring(amounts)))
        amounts = {}
    end

    s.last = { inner = show.inner, middle = show.middle, outer = show.outer, seat = show.seat, amounts = amounts }

    toNear(place, "gg_casino:tablespin:result", place.id, {
        round = show.id, amounts = amounts, seed = show.seed, progressive = M.get(TS.METER),
    })

    while GetGameTimer() < show.startsAt + TS.SHOW.ends do Wait(50) end

    if s.show == show then s.show = nil end
end

function TS.forfeit(placeId, source)
    placeId = tonumber(placeId)

    for show in pairs(unpaid) do
        if show.table == placeId then
            for seat, bet in pairs(show.bets) do
                if bet.source == source then show.bets[seat] = nil end
            end
        end
    end
end

function TS.trigger(placeId, sideBets, reason, proof)
    local spin = TS.linked(placeId)

    if not spin then return nil end

    proof = proof or {}

    local who = casino.seats.at(placeId)
    local bets = {}

    for seat, bet in pairs(sideBets or {}) do
        seat = math.floor(tonumber(seat) or 0)

        local entry = type(bet) == "table" and bet or { amount = bet }
        local amount = math.floor(tonumber(entry.amount) or 0)
        local source = tonumber(entry.source) or (who[seat] and who[seat].by)

        if amount > 0 and source then
            bets[seat] = { amount = amount, source = source, identifier = entry.identifier or functions.Identifier(source) }
        end
    end

    local id = (proof.round or casino.rng.roundId()) .. "-ts"
    local seed = proof.seed or F.seed()
    local inner, middle, outer = TS.draw(F.stream(seed, id, 1))
    local s = spins[spin.id] or { free = 0 }
    local now = GetGameTimer()
    local start = math.max(now, s.free)

    spins[spin.id] = s
    s.free = start + TS.SHOW.ends + GAP

    local show = {
        id = id, table = tonumber(placeId), place = P.get(placeId), reason = tostring(reason or ""), inner = inner,
        middle = middle, outer = outer, seat = TS.RINGS.middle[middle].seat, bets = bets, seed = seed,
        commit = F.commit(seed), startsAt = start,
    }

    unpaid[show] = true

    CreateThread(function() play(spin, s, show) end)
    return start - now + TS.SHOW.ends
end

RegisterNetEvent("gg_casino:tablespin:want", function(placeId)
    local source = source
    local place = P.get(placeId)

    if not place or place.kind ~= "table_spin" then return end

    meter()

    local s = spins[place.id] or {}

    TriggerClientEvent("gg_casino:tablespin:state", source, place.id, {
        last        = s.last or false,
        progressive = M.get(TS.METER),
        show        = s.show and publicOf(s.show, GetGameTimer() - s.show.startsAt) or false,
    })
end)

local function meterTo(value)
    local spinsAt = {}

    for _, place in pairs(P.all()) do
        if place.kind == "table_spin" then spinsAt[#spinsAt + 1] = place end
    end

    if not spinsAt[1] then return end

    local far = P.FAR or 75.0

    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)
        local at = id and functions.PedCoords(id)

        if at then
            local bucket = GetPlayerRoutingBucket(id) or 0

            for _, place in ipairs(spinsAt) do
                if (place.bucket or 0) == bucket and functions.Distance(at, place) <= far then
                    TriggerClientEvent("gg_casino:tablespin:meter", id, value)

                    break
                end
            end
        end
    end
end

CreateThread(function()
    local shown = nil

    while true do
        Wait(4000)

        if defined and P.ready() then
            local value = M.get(TS.METER)

            if value ~= shown then
                shown = value
                meterTo(value)
            end
        end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for show in pairs(unpaid) do
        local ok, err = pcall(pay, show, function(source, identifier, amount)
            casino.chips.addNow(source, identifier, amount)

            return true
        end)

        if not ok then gg.print.error(("Table Spin show %s did not pay on stop: %s"):format(show.id, tostring(err))) end
    end
end)

P.hooks.table_spin = P.hooks.table_spin or {}

local before = P.hooks.table_spin.removed

P.hooks.table_spin.removed = function(place)
    spins[place.id] = nil

    if before then before(place) end
end
