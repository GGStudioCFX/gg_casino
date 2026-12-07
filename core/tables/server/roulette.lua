casino = casino or {}

local R = casino.roulette
local TS = casino.tableSpin
local P = casino.places
local F = casino.fair
local C = casino.chips
local S = casino.seats
local BP = casino.betParts
local TC = casino.tableCover

local function cashAt(place)
    return casino.cashTables ~= nil and casino.cashTables.at(place) or false
end

local function moneyOf(cash)
    return cash and casino.purse.cash or C
end

casino.tables = casino.tables or {}

local NEAR = 80.0
local HISTORY = 12
local BURST = 20
local READY_MS = 6000
local SOLO_READY_MS = 12000

local games = {}
local sent = {}

local function tell(source, key, ...)
    functions.Notify(source, key, "error", ...)
end

local function toNear(place, event, ...)
    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)

        if functions.Distance(functions.PedCoords(id), place) <= NEAR then TriggerClientEvent(event, id, ...) end
    end
end

function R.give(source, identifier, amount, prefer, cash)
    return BP.give(source, identifier, amount, prefer, cash and casino.purse.cash or nil)
end

local function payOwed(source, identifier)
    local amount = math.floor(tonumber(casino.saves.get(identifier, "owed").chips) or 0)

    if amount < 1 or not casino.saves.clear(identifier, "owed") then return end

    if not C.add(source, amount) then casino.saves.add(identifier, "owed", "chips", amount) end
end

function R.bigWin(source, identifier, game, round, stake, payout)
    local cage = cfg.settings.cage or {}
    local worth = payout * math.max(1, tonumber(cage.chip_value) or 1)

    if payout > 0 and (tonumber(cage.big_win) or 0) > 0 and worth >= tonumber(cage.big_win) and not casino.chips.free() then
        pcall(function() exports.gg_lib:ggAction("casino.bigwin", {
            source = source, name = functions.PlayerName(source), identifier = identifier,
            game = game, stake = stake, payout = payout, round = round,
            casino = casino.log and casino.log.casinoAt(source) or nil,
        }) end)
    end
end

function R.settle(source, identifier, entry)
    if not identifier or not functions.Settle(identifier, entry) then return end

    R.bigWin(source, identifier, entry.game, entry.round, entry.stake, entry.win or entry.payout)

    if open and open.onSettle then
        pcall(open.onSettle, source, { game = entry.game, place = entry.place, round = entry.round, stake = entry.stake, payout = entry.payout })
    end
end

local function gameOf(placeId)
    local place = P.get(placeId)

    if not place or place.kind ~= "roulette" then return nil end

    local g = games[place.id]

    if not g then
        g = { id = place.id, place = place, phase = "idle", bets = {}, history = {}, seated = {}, running = false }
        games[place.id] = g
    end

    g.place = place

    return g
end

local function limits(g)
    local tuned = cfg.games and cfg.games.roulette
    local def = casino.games.get("roulette")
    local least = tuned and tuned.minBet or def.limits.min
    local most = tuned and tuned.maxBet or def.limits.max
    local place = g and g.place

    if place and casino.owners and casino.owners.mostAt then most = casino.owners.mostAt(place, least, most, true) end

    return least, most, math.max(least, TS.FULL)
end

local function isOpen()
    local tuned = cfg.games and cfg.games.roulette

    if tuned and tuned.enabled then return true end

    return false
end

local function seatOf(source, g)
    local where = S.of(source)

    return where and where.id == g.id and where.seat or nil
end

local function betsOf(g)
    local out = {}

    for seat, b in pairs(g.bets) do
        if next(b.spots) then out[seat] = b.spots end
    end

    return out
end

local function hasBets(g)
    for _, b in pairs(g.bets) do
        if next(b.spots) then return true end
    end

    return false
end

local function snapOf(g)
    local round = g.round
    local least, most, sideMost = limits(g)
    local plain = R.plainAt(g.place)
    local spin = not plain and not cashAt(g.place) and TS.linked and TS.linked(g.id)
    local now = GetGameTimer()

    local snap = {
        phase    = g.phase,
        round    = round and round.id or false,
        commit   = round and round.commit or false,
        closesIn = g.closesAt and math.max(0, g.closesAt - now) or false,
        bets     = betsOf(g),
        history  = g.history,
        linked   = spin and spin.id or false,
        plain    = plain,
        min      = least,
        max      = most,
        sideMax  = sideMost,
        play     = false,
        pause    = g.phase == "paused" and math.max(0, (g.resumeAt or now) - now) or false,
    }

    if round and round.startedAt then
        snap.play = {
            strikes = round.strikes, result = round.result, times = round.times, wins = round.wins,
            halves = round.halves, half = round.half == true,
            elapsed = now - round.startedAt,
        }
    end

    return snap
end

local function send(g, target)
    if target then return TriggerClientEvent("gg_casino:roulette:state", target, g.id, snapOf(g)) end

    toNear(g.place, "gg_casino:roulette:state", g.id, snapOf(g))
end

local function sendBets(g, seat)
    local b = g.bets[seat]

    toNear(g.place, "gg_casino:roulette:bets", g.id, seat, b and b.spots or {})
end

local function openRound(g)
    local seed = F.seed()

    g.round = { id = casino.rng.roundId(), seed = seed, commit = F.commit(seed) }
    g.bets = {}
    TC.release(g.id)
    g.closesAt, g.betEnds = nil, nil
    g.phase = "betting"
end

local function everyoneIn(g)
    for source in pairs(g.seated) do
        local seat = seatOf(source, g)
        local b = seat and g.bets[seat]

        if seat and (not b or b.source ~= source or not next(b.spots)) then return false end
    end

    return true
end

local function seatedCount(g)
    local n = 0

    for _ in pairs(g.seated) do n = n + 1 end

    return n
end

local function clock(g)
    if g.phase ~= "betting" or not g.betEnds then return end

    local ready = seatedCount(g) == 1 and SOLO_READY_MS or READY_MS
    local closes = everyoneIn(g) and math.min(g.betEnds, GetGameTimer() + ready) or g.betEnds

    if closes ~= g.closesAt then
        g.closesAt = closes
        send(g)
    end
end

local function close(g)
    local round = g.round

    round.plain = R.plainAt(g.place) or nil
    round.strikes, round.result = R.draw(F.stream(round.seed, round.id, 1), round.plain)

    round.struck = R.struckOf(round.strikes)
    round.times = R.times(#round.strikes, round.result)
    round.wins = {}

    round.half = R.surrender() or nil
    round.halves = {}

    for seat, b in pairs(g.bets) do
        local wins, halves, staked, paid, side, half = {}, {}, 0, 0, 0, 0

        for spot, amount in pairs(b.spots) do
            staked = staked + amount

            if spot == R.SIDE then
                side = side + amount
            else
                local back, halfBack = R.payout(spot, amount, round.result, round.struck, round.plain, round.half)

                if halfBack then
                    if back > 0 then
                        halves[spot] = back
                        half = half + back
                        paid = paid + back
                    end
                elseif back > 0 then
                    wins[spot] = back
                    paid = paid + back
                end
            end
        end

        b.staked, b.paid, b.side, b.half = staked, paid, side, half

        local won = {}

        for spot in pairs(wins) do won[#won + 1] = spot end

        b.back = BP.of(b, won)

        if next(wins) then round.wins[seat] = wins end
        if next(halves) then round.halves[seat] = halves end
        if side > 0 then TS.feed(side) end
    end

    round.startedAt = GetGameTimer()
    g.phase = "spinning"
    g.closesAt, g.betEnds = nil, nil

    send(g)
end

local function strikeSpin(g, round)
    if not round.struck[round.result] then return 0, false end

    local sideBets = {}

    for seat, b in pairs(g.bets) do
        if (b.side or 0) > 0 then
            sideBets[seat] = { amount = b.side, source = b.source, identifier = b.identifier }
        end
    end

    if not next(sideBets) then return 0, false end

    local ms = TS.trigger and TS.trigger(g.id, sideBets, "strike", { seed = round.seed, round = round.id })

    if not ms then return 0, true end

    return ms, false
end

local function settle(g, round)
    if round.settled then return end

    round.settled = true

    for seat, b in pairs(g.bets) do
        if (b.staked or 0) > 0 then
            if b.cash then casino.payouts.stake(b.source, b.staked * casino.chipKinds.unit()) end

            local paid, banked = b.paid, false

            if b.identifier then paid, banked = TC.settle(g.place, b.identifier, b.source, b.staked, b.paid) end

            if paid > 0 and not R.give(b.source, b.identifier, paid, b.back, b.cash) and functions.Online(b.source) then
                tell(b.source, "roulette_pay_failed")
            end

            if b.cash then casino.payouts.stake(b.source) end

            local half = (b.half or 0) > 0 and b.half or nil

            R.settle(b.source, b.identifier, {
                round  = round.id,
                game   = "roulette",
                place  = g.id,
                stake  = b.staked,
                payout = b.paid,
                win    = half and (b.paid - half) or nil,
                net    = casino.hedge and casino.hedge.roulette(b.spots, b.staked) or nil,
                banked = banked or nil,
                detail = {
                    seat = seat, number = R.label(round.result), strikes = round.strikes, plain = round.plain, spots = b.spots, commit = round.commit, seed = round.seed,
                    forfeit = b.forfeit, surrender = round.half, half = half,
                },
            })
        end
    end

    table.insert(g.history, 1, { round = round.id, n = round.result, strikes = round.strikes, plain = round.plain, commit = round.commit, seed = round.seed })

    while #g.history > HISTORY do table.remove(g.history) end
end

local function alive(g)
    return games[g.id] == g
end

local function playRound(g)
    local round = g.round

    close(g)

    while alive(g) and GetGameTimer() < round.startedAt + round.times.settle do Wait(100) end

    if not alive(g) then
        settle(g, round)

        return 0
    end

    local pause, refund = strikeSpin(g, round)

    if refund then
        for _, b in pairs(g.bets) do
            if (b.side or 0) > 0 then
                b.paid = b.paid + b.side
                b.back = BP.merge(b.back, b.parts and b.parts[R.SIDE])
            end
        end
    end

    settle(g, round)

    if pause > 0 then
        g.phase = "paused"
        g.resumeAt = GetGameTimer() + pause
    end

    send(g)

    return pause
end

local function run(g)
    while alive(g) and next(g.seated) do
        openRound(g)
        send(g)

        while alive(g) and next(g.seated) and not (g.closesAt and GetGameTimer() >= g.closesAt) do Wait(100) end

        if not alive(g) then break end

        if hasBets(g) then Wait(R.TIME.next + playRound(g)) end
    end

    if alive(g) then
        g.phase, g.round, g.closesAt, g.betEnds, g.bets = "idle", nil, nil, nil, {}
        send(g)
    end

    TC.release(g.id)

    g.running = false
end

local function wake(g)
    if g.running then return end

    g.running = true

    CreateThread(function() run(g) end)
end

local function refuse(source, placeId, key, ...)
    if key then tell(source, key, ...) end

    TriggerClientEvent("gg_casino:roulette:refused", source, placeId)
end

local function spotOk(g, spot)
    if spot == R.SIDE then return not R.plainAt(g.place) and not cashAt(g.place) and TS.linked(g.id) ~= nil, "roulette_no_tablespin" end

    return R.takes(spot), nil
end

local canPlayErrors = {}

local function mayPlay(source)
    if not functions.CanPlay then return true end

    local ok, allowed, why = pcall(functions.CanPlay, source, "roulette")

    if not ok then
        local text = tostring(allowed)

        if not canPlayErrors[text] then
            canPlayErrors[text] = true

            gg.print.warn(("Roulette: the play check failed, so the bet was refused: %s"):format(text))
        end

        return false, "roulette_closed"
    end

    if allowed == false then return false, why end

    return true
end

local function overLimit(g, spot, total)
    local least, most, sideMost = limits(g)

    if total < least then return "roulette_min", least end
    if spot == R.SIDE and total > sideMost then return "roulette_side_max", sideMost end
    if spot ~= R.SIDE and total > most then return "roulette_max", most end

    return nil
end

local function holdSeat(g, seat, b, spot, amount, from)
    if not TC.covers(g.place) then return nil end

    local spots, down = {}, 0

    for each, chips in pairs(b.spots) do spots[each] = chips end
    for each, chips in pairs(b.pending) do spots[each] = (spots[each] or 0) + chips end

    if from then spots[from] = nil end
    if spot then spots[spot] = (spots[spot] or 0) + amount end

    for _, chips in pairs(spots) do down = down + chips end

    return TC.hold(g.place, seat, TC.rouletteMost(g.place, spots) - down, b)
end

local function bet(source, placeId, spot, amount, list)
    local g = gameOf(placeId)

    if not g then return refuse(source, placeId, "place_gone") end

    local seat = seatOf(source, g)

    if not seat then return refuse(source, placeId, "roulette_not_seated") end
    if not isOpen() then return refuse(source, placeId, "roulette_closed") end

    local allowed, why = mayPlay(source)

    if not allowed then return refuse(source, placeId, why) end
    if g.phase ~= "betting" then return refuse(source, placeId, "roulette_bets_closed") end

    spot, amount = math.floor(tonumber(spot) or -1), math.floor(tonumber(amount) or 0)

    local parts

    parts, amount = BP.read(list, amount)

    local fits, missing = spotOk(g, spot)

    if parts == false or amount ~= amount or amount < 1 or not fits then return refuse(source, placeId, missing) end

    local b = g.bets[seat]

    if not b or b.source ~= source then
        b = { source = source, identifier = functions.Identifier(source), spots = {}, pending = {}, cash = cashAt(g.place) or nil }
        g.bets[seat] = b
    end

    local key, number = overLimit(g, spot, (b.spots[spot] or 0) + (b.pending[spot] or 0) + amount)

    if key then return refuse(source, placeId, key, number) end

    local short = BP.short(g.place, BP.down(b, amount))

    if short then return refuse(source, placeId, short) end

    short = holdSeat(g, seat, b, spot, amount)

    if short then return refuse(source, placeId, short) end

    local round = g.round

    b.pending[spot] = (b.pending[spot] or 0) + amount

    local taken = BP.take(source, parts, amount, moneyOf(b.cash))

    b.pending[spot] = b.pending[spot] - amount

    if not taken and g.bets[seat] == b and g.round == round then holdSeat(g, seat, b) end
    if not taken and b.cash then return refuse(source, placeId, "cards_no_cash", casino.chipKinds.dollars(amount)) end
    if not taken then return refuse(source, placeId, "roulette_no_chips", amount) end

    if g.round ~= round or g.phase ~= "betting" or seatOf(source, g) ~= seat or g.bets[seat] ~= b then
        R.give(source, b.identifier, amount, parts, b.cash)

        return refuse(source, placeId, "roulette_bets_closed")
    end

    key, number = overLimit(g, spot, (b.spots[spot] or 0) + (b.pending[spot] or 0) + amount)

    if key == "roulette_max" or key == "roulette_side_max" then
        R.give(source, b.identifier, amount, parts, b.cash)
        holdSeat(g, seat, b)

        return refuse(source, placeId, key, number)
    end

    BP.add(b, spot, parts)
    b.spots[spot] = (b.spots[spot] or 0) + amount
    holdSeat(g, seat, b)

    sendBets(g, seat)

    if not g.betEnds then g.betEnds = GetGameTimer() + R.TIME.bet end

    clock(g)
end

local function take(source, placeId, spot, to)
    local g = gameOf(placeId)
    local seat = g and seatOf(source, g)
    local b = seat and g.bets[seat]

    spot = math.floor(tonumber(spot) or -1)

    local amount = b and b.source == source and b.spots[spot]

    if not amount then return refuse(source, placeId) end
    if g.phase ~= "betting" then return refuse(source, placeId, "roulette_bets_closed") end

    to = tonumber(to) and math.floor(tonumber(to)) or nil

    if to then
        local fits, missing = spotOk(g, to)

        if not fits or to == spot then return refuse(source, placeId, missing) end

        local key, number = overLimit(g, to, (b.spots[to] or 0) + (b.pending[to] or 0) + amount)

        if key then return refuse(source, placeId, key, number) end

        local short = holdSeat(g, seat, b, to, amount, spot)

        if short then return refuse(source, placeId, short) end

        BP.move(b, spot, to)
        b.spots[spot] = nil
        b.spots[to] = (b.spots[to] or 0) + amount
    else
        b.spots[spot] = nil
        holdSeat(g, seat, b)
        R.give(source, b.identifier, amount, BP.off(b, spot), b.cash)
    end

    sendBets(g, seat)
    clock(g)
end

local function tooFast(source)
    local now = GetGameTimer()
    local count = sent[source]

    if not count or now - count.at >= 1000 then
        sent[source] = { at = now, count = 1 }

        return false
    end

    count.count = count.count + 1

    return count.count > BURST
end

RegisterNetEvent("gg_casino:roulette:bet", function(placeId, spot, amount, chips)
    local source = source

    placeId = tonumber(placeId)

    if tooFast(source) then return refuse(source, placeId) end

    bet(source, placeId, spot, amount, chips)
end)

RegisterNetEvent("gg_casino:roulette:take", function(placeId, spot, to)
    local source = source

    placeId = tonumber(placeId)

    if tooFast(source) then return refuse(source, placeId) end

    take(source, placeId, spot, to)
end)

RegisterNetEvent("gg_casino:roulette:spin", function(placeId)
    local source = source
    local g = gameOf(tonumber(placeId))
    local seat = g and seatOf(source, g)
    local b = seat and g.bets[seat]

    if tooFast(source) or not b or b.source ~= source or g.phase ~= "betting" or not g.betEnds then return end
    if not next(b.spots) or seatedCount(g) ~= 1 or g.seated[source] == nil then return end

    local now = GetGameTimer()

    g.betEnds, g.closesAt = now, now
    send(g)
end)

RegisterNetEvent("gg_casino:roulette:want", function(placeId)
    local source = source
    local g = gameOf(tonumber(placeId))

    if g then send(g, source) end
end)

AddEventHandler("playerDropped", function()
    sent[source] = nil
end)

S.hooks.roulette = {
    sat = function(source, where)
        local g = gameOf(where.id)

        if not g then return end

        g.seated[source] = where.seat

        local identifier = functions.Identifier(source)

        if identifier then payOwed(source, identifier) end

        local cash = cashAt(g.place)

        if cash and identifier then casino.purse.payOwed(source, identifier) end

        if moneyOf(cash).balance(source) < 1 then tell(source, cash and "table_no_cash" or "table_no_chips") end

        send(g, source)
        clock(g)
        wake(g)
    end,

    left = function(source, where)
        local g = games[where.id]

        if not g then return end

        g.seated[source] = nil

        local b = g.bets[where.seat]

        if not b or b.source ~= source or g.phase ~= "betting" then return clock(g) end

        local total, spots = 0, {}

        for spot, amount in pairs(b.spots) do total, spots[#spots + 1] = total + amount, spot end

        g.bets[where.seat] = nil
        TC.release(g.id, where.seat)
        sendBets(g, where.seat)

        if total > 0 and not R.give(source, b.identifier, total, BP.of(b, spots), b.cash) and functions.Online(source) then
            if b.cash then
                functions.Notify(source, "table_back_kept_cash", "info", casino.chipKinds.dollars(total))
            else
                functions.Notify(source, "table_back_kept_chips", "info", total)
            end
        end

        clock(g)
    end,

    forfeit = function(source, where, why)
        local g = games[where.id]
        local round = g and g.round
        local b = g and g.bets[where.seat]

        if not round or not b or b.source ~= source or b.forfeit then return false end
        if g.phase ~= "spinning" or not round.startedAt or round.settled or (b.staked or 0) <= 0 then return false end
        if not round.times or GetGameTimer() >= round.startedAt + round.times.rest then return false end

        b.paid, b.back, b.side, b.half, b.forfeit = 0, nil, 0, 0, why or true
        round.wins[where.seat] = nil

        if round.halves then round.halves[where.seat] = nil end

        send(g)

        return true
    end,
}

P.hooks.roulette = P.hooks.roulette or {}

local publicBefore = P.hooks.roulette.public

P.hooks.roulette.public = function(place)
    local out = publicBefore and publicBefore(place) or nil

    if R.plainAt(place) then
        out = type(out) == "table" and out or {}
        out.strike = false
    end

    return out
end

local before = P.hooks.roulette.removed

P.hooks.roulette.removed = function(place)
    local g = games[place.id]

    games[place.id] = nil

    if g then
        CreateThread(function()
            if g.phase == "betting" then
                for _, b in pairs(g.bets) do
                    local total, spots = 0, {}

                    for spot, amount in pairs(b.spots) do total, spots[#spots + 1] = total + amount, spot end

                    if total > 0 then R.give(b.source, b.identifier, total, BP.of(b, spots), b.cash) end
                end
            elseif g.round and g.round.startedAt then
                settle(g, g.round)
            end

            TC.release(place.id)
        end)
    end

    if before then before(place) end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for _, g in pairs(games) do
        local round = g.round
        local decided = round and round.startedAt and not round.settled

        if not (round and round.settled) then
            for _, b in pairs(g.bets) do
                local amount = 0

                if decided and b.paid then
                    amount = b.paid

                    if b.identifier then amount = (TC.settle(g.place, b.identifier, b.source, b.staked, b.paid)) end
                else
                    for _, chips in pairs(b.spots or {}) do amount = amount + chips end
                end

                if amount > 0 then
                    if decided and b.cash then casino.payouts.stake(b.source, (b.staked or 0) * casino.chipKinds.unit()) end

                    moneyOf(b.cash).addNow(b.source, b.identifier, amount)
                    casino.payouts.stake(b.source)
                end
            end
        end
    end
end)

function R.tableOf(placeId) return games[placeId] end

function R.limitsOf(g) return limits(g) end
