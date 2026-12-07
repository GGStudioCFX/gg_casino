casino = casino or {}

casino.tables = casino.tables or {}
casino.cardTables = casino.cardTables or {}

local CT = casino.cardTables
local C = casino.cards
local V = C.variants
local P = casino.places
local S = casino.seats
local F = casino.fair
local Chips = casino.chips
local Kinds = casino.chipKinds

casino.tableCover = casino.tableCover or {}

local TC = casino.tableCover

local function cashAt(place)
    return casino.cashTables ~= nil and casino.cashTables.at(place) or false
end

local function moneyOf(cash)
    return cash and casino.purse.cash or Chips
end

CT.games = CT.games or {}

CT.KINDS = { "blackjack", "baccarat" }

local NEAR = 90.0
local BET_MS = 15000
local READY_MS = 1500
local NEXT_MS = 1500
local NEWCOMER_MS = 8000
local IDLE_ROUNDS = 2
local BURST = 20
local PEELS = 12
local ASK_MS = 100

local tables = {}
local sent = {}

local function isCards(kind)
    return CT.games[kind] ~= nil
end

local function tell(source, key, ...)
    functions.Notify(source, key, "error", ...)
end

function CT.tableOf(placeId)
    local place = P.get(placeId)

    if not place or not isCards(place.kind) then return nil end

    local t = tables[place.id]

    if not t then
        t = { id = place.id, kind = place.kind, phase = "idle", seated = {}, bets = {}, running = false }
        tables[place.id] = t
    end

    t.place = place

    return t
end

function CT.alive(t)
    return tables[t.id] == t
end

function CT.rules(kind)
    local def = casino.games.get(kind)

    return def and def.rules or {}
end

function CT.limits(kind, place, source)
    local def = casino.games.get(kind)
    local tuned = cfg.games and cfg.games[kind]
    local least = tuned and tonumber(tuned.minBet) or def.limits.min
    local most = tuned and tonumber(tuned.maxBet) or def.limits.max

    least, most = math.floor(least), math.floor(math.max(least, most))

    local EJ = casino.eject

    if source and place and EJ and EJ.vipTimes then most = most * EJ.vipTimes(source, place) end

    if place and casino.owners and casino.owners.mostAt then most = casino.owners.mostAt(place, least, most, true) end

    return least, most
end

local function isOpen(place)
    local tuned = cfg.games and cfg.games[place.kind]

    if tuned and tuned.enabled then return true end

    return false
end

local function seatOf(source, t)
    local where = S.of(source)

    return where and where.id == t.id and where.seat or nil
end

local function near(t)
    local out = {}

    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)

        if functions.Distance(functions.PedCoords(id), t.place) <= NEAR then out[#out + 1] = id end
    end

    return out
end

function CT.toNear(t, event, ...)
    for _, id in ipairs(near(t)) do TriggerClientEvent(event, id, ...) end
end

function CT.give(source, identifier, amount, prefer, cash)
    amount = math.floor(amount or 0)

    if amount < 1 then return true end

    local money = moneyOf(cash)

    if functions.Online(source) and functions.Identifier(source) == identifier then
        if type(prefer) == "table" and money.addParts(source, prefer) then return true end
        if type(prefer) ~= "table" and money.add(source, amount, prefer) then return true end
    end

    if not identifier then return false end

    if cash then
        casino.purse.owe(identifier, amount)

        return false
    end

    local owed = casino.saves.get(identifier, "owed")

    casino.saves.set(identifier, "owed", { chips = math.floor(tonumber(owed.chips) or 0) + amount })

    return false
end

local function payOwed(source, identifier)
    local amount = math.floor(tonumber(casino.saves.get(identifier, "owed").chips) or 0)

    if amount < 1 or not casino.saves.clear(identifier, "owed") then return end

    if not Chips.add(source, amount) then casino.saves.add(identifier, "owed", "chips", amount) end
end

function CT.take(t, b, amount)
    local seat = not b.gone and functions.Online(b.source) and seatOf(b.source, t) or nil

    if seat == nil then return false end

    local short = casino.business and casino.business.refuse(t.place, (b.staked or 0) + amount)

    if short then return false, short end

    local had, more = CT.mostOf(t, b)
    local most = had + amount * more

    short = TC.hold(t.place, seat, most - ((b.staked or 0) + amount), b)

    if short then return false, short end

    if not moneyOf(b.cash).take(b.source, amount) then
        TC.hold(t.place, seat, had - (b.staked or 0), b)

        return false
    end

    local round = t.round

    if not CT.alive(t) or not round or round.settled[seat] then
        CT.give(b.source, b.identifier, amount, nil, b.cash)
        TC.release(t.id, seat)

        return false, CT.alive(t) and "cards_bets_closed" or "place_gone"
    end

    b.staked, b.most = b.staked + amount, most

    return true
end

local function bigWin(source, identifier, game, round, stake, payout)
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

CT.bigWin = bigWin

local SPIN_SPOTS = {
    blackjack = { "ember" },
}

local function feedSpin(t, b)
    local TS = casino.tableSpin

    if not (TS and TS.feed) then return end

    local side = 0

    for _, spot in ipairs(SPIN_SPOTS[t.kind] or {}) do
        local stake = spot == "ember" and b.ember and b.ember.stake or (b.spots and b.spots[spot]) or 0

        side = side + (tonumber(stake) or 0)
    end

    if side > 0 then TS.feed(side) end
end

local function changeOf(b)
    local units = math.max(0, tonumber(b.change) or 0)
    local whole = math.floor(units + 1e-7)
    local part = units - whole

    if part <= 1e-7 then return whole, 0 end

    return whole, math.max(0, math.floor(part * Kinds.unit() + 1e-7))
end

local function payChange(b, dollars)
    local money = moneyOf(b.cash)

    if dollars < 1 or not money.change then return true end

    return money.change(b.source, b.identifier, dollars)
end

function CT.settle(t, seat, b, detail)
    local round = t.round

    if not round or round.settled[seat] then return end

    round.settled[seat] = true

    local extra, change = changeOf(b)
    local won = math.floor(b.back or 0) + extra
    local payout, banked, changeNow = won, false, change

    if b.identifier then payout, banked, changeNow = TC.settle(t.place, b.identifier, b.source, b.staked, won, change) end

    local paid = true
    local rest = payout

    if b.cash then casino.payouts.stake(b.source, (b.staked or 0) * Kinds.unit()) end

    for _, pay in ipairs(b.pays or {}) do
        local amount = math.min(math.floor(pay[1] or 0), rest)

        if amount > 0 then
            local whole = amount == math.floor(pay[1])

            rest = rest - amount

            if not CT.give(b.source, b.identifier, amount, whole and pay[2] or nil, b.cash) then paid = false end
        end
    end

    if rest > 0 and not CT.give(b.source, b.identifier, rest, nil, b.cash) then paid = false end
    if changeNow > 0 and not payChange(b, changeNow) then paid = false end
    if b.cash then casino.payouts.stake(b.source) end

    if not paid and functions.Online(b.source) then tell(b.source, "cards_pay_failed") end

    if not b.identifier then return end

    feedSpin(t, b)

    if change > 0 and type(detail) == "table" then detail.change = change end

    local source, identifier, staked = b.source, b.identifier, b.staked
    local entry = {
        round = round.id .. "-" .. seat, game = t.kind, place = t.id, stake = staked, payout = won,
        detail = detail, banked = banked or nil,
        net = casino.hedge and casino.hedge.cards(b.spots, staked) or nil,
    }

    local function log()
        if not functions.Settle(identifier, entry) then return end

        bigWin(source, identifier, t.kind, entry.round, staked, won)

        if open and open.onSettle then
            pcall(open.onSettle, source, { game = t.kind, place = t.id, round = entry.round, stake = staked, payout = won })
        end
    end

    if CT.stopping then return log() end

    round.logging = (round.logging or 0) + 1

    CreateThread(function()
        local ok, err = pcall(log)

        round.logging = round.logging - 1

        if not ok then gg.print.error(("Card table %s seat %s not logged: %s"):format(tostring(t.id), tostring(seat), tostring(err))) end
    end)
end

function CT.refund(t, seat, b)
    local round = t.round

    if round then
        if round.settled[seat] then return end

        round.settled[seat] = true
    end

    if (b.staked or 0) > 0 then CT.give(b.source, b.identifier, b.staked, nil, b.cash) end

    b.staked = 0
    TC.release(t.id, seat)
end

function CT.mostOf(t, b, spots)
    if not TC.covers(t.place) then return 0, 0 end

    local most, more = TC.cardsMost(t, spots or b.spots or {}, V.rules(CT.rules(t.kind)))

    if spots == nil and b.most then most = b.most end

    return most, more
end

function CT.addNow(b, amount)
    moneyOf(b.cash).addNow(b.source, b.identifier, amount)
end

function CT.newShoe(t, decks, penetration, skip)
    if t.shoe then t.last = { seed = t.shoe.seed, commit = t.shoe.commit, no = t.shoe.no } end

    local no = (t.shoe and t.shoe.no or 0) + 1
    local seed = F.seed()
    local cards = F.shuffle(F.stream(seed, "table:" .. t.id, no), C.deck(decks, skip))

    t.shoe = {
        cards = cards, at = 1, no = no, seed = seed, commit = F.commit(seed), decks = decks, skip = skip,
        cut = math.floor(#cards * (penetration or 0.75)),
    }

    return t.shoe
end

function CT.cut(t)
    return not t.shoe or t.shoe.at > t.shoe.cut
end

function CT.draw(t)
    local shoe = t.shoe

    if shoe.at > #shoe.cards then shoe = CT.newShoe(t, shoe.decks, shoe.cut / #shoe.cards, shoe.skip) end

    local card = shoe.cards[shoe.at]

    shoe.at = shoe.at + 1

    return card
end

CT.GONE = setmetatable({}, { __tostring = function() return "the table was taken away" end })
local function rest(t, ms)
    local ends = GetGameTimer() + ms

    while CT.alive(t) and GetGameTimer() < ends do Wait(50) end

    return CT.alive(t)
end

function CT.wait(t, ms)
    if not rest(t, ms) then error(CT.GONE, 0) end
end

function CT.act(t, act, ms, freeIn)
    local busy = (t.freeAt or 0) - GetGameTimer()

    if act.what ~= "turn" and busy > 0 then CT.wait(t, busy) end

    local round = t.round

    act.n = #round.acts + 1
    round.acts[act.n] = act

    if act.what == "result" and act.seat then
        local b = t.bets[act.seat]

        round.decided = round.decided or {}
        round.decided[act.seat] = true

        if b then
            local extra, change = changeOf(b)

            b.owes = { round = round.id, amount = math.floor(b.back or 0) + extra }

            if extra > 0 or change > 0 then act.change = extra * Kinds.unit() + change end
        end
    end

    CT.toNear(t, "gg_casino:cards:act", t.id, act)

    if freeIn then t.freeAt = GetGameTimer() + freeIn end

    CT.wait(t, ms or 0)
end

function CT.pay(t, act, ms, pays)
    if not pays or not act.seat or act.seat == 0 then return CT.act(t, act, ms) end

    local clip = "deal_card_player_" .. C.player(act.seat)

    act.pay = clip
    CT.act(t, act, math.max(ms or 0, C.landMs(clip)), C.clipMs(clip))
end

CT.ORDER = { 4, 3, 2, 1 }

function CT.mine(t, b, mine)
    if functions.Online(b.source) then TriggerClientEvent("gg_casino:cards:mine", b.source, t.id, mine) end
end

function CT.ask(t, who, can, ms, extra)
    local asking = { seats = who, can = can, answers = {}, ends = GetGameTimer() + ms }

    t.asking = asking

    local act = { what = "turn", seats = who, can = can, ms = ms }

    for key, value in pairs(extra or {}) do act[key] = value end

    CT.act(t, act, 0)

    while GetGameTimer() < asking.ends do
        local waiting = false

        for seat in pairs(who) do
            local b = t.bets[seat]

            if not asking.answers[seat] and b and not b.gone then waiting = true end
        end

        if not waiting then break end

        Wait(math.max(0, math.min(ASK_MS, asking.ends - GetGameTimer())))

        if not CT.alive(t) then error(CT.GONE, 0) end
    end

    t.asking = nil

    return asking.answers
end

local function betsOf(t)
    local out = {}

    for seat, b in pairs(t.bets) do
        if next(b.spots) then out[seat] = b.spots end
    end

    return out
end

local function partsOf(b)
    local out = {}

    for spot, parts in pairs(b.parts or {}) do
        if b.spots[spot] then out[spot] = Kinds.partsList(parts) end
    end

    return out
end

local function madeOf(t)
    local out = {}

    for seat, b in pairs(t.bets) do
        if next(b.parts or {}) then out[seat] = partsOf(b) end
    end

    return out
end

function CT.snap(t, source)
    local least, most = CT.limits(t.kind, t.place, source)
    local now = GetGameTimer()
    local round = t.round
    local game = CT.games[t.kind]

    local snap = {
        kind     = t.kind,
        phase    = t.phase,
        round    = round and round.id or false,
        closesIn = t.closesAt and math.max(0, t.closesAt - now) or false,
        bets     = betsOf(t),
        made     = madeOf(t),
        acts     = round and round.acts or {},
        commit   = t.shoe and t.shoe.commit or false,
        last     = t.last or false,
        min      = least,
        max      = most,
        turn     = false,
        pause    = t.phase == "paused" and math.max(0, (t.resumeAt or now) - now) or false,
        mine     = false,
    }

    if t.asking then
        snap.turn = { seats = t.asking.seats, can = t.asking.can, endsIn = math.max(0, t.asking.ends - now), answered = t.asking.answers }
    end

    if game.snap then
        local ok, extra = pcall(game.snap, t, source)

        if ok and type(extra) == "table" then
            for key, value in pairs(extra) do snap[key] = value end
        end
    end

    return snap
end

function CT.send(t, target)
    if target then return TriggerClientEvent("gg_casino:cards:state", target, t.id, CT.snap(t, target)) end

    for _, id in ipairs(near(t)) do TriggerClientEvent("gg_casino:cards:state", id, t.id, CT.snap(t, id)) end
end

local function sendBets(t, seat)
    local b = t.bets[seat]
    local closesIn = t.closesAt and math.max(0, t.closesAt - GetGameTimer()) or false

    CT.toNear(t, "gg_casino:cards:bets", t.id, seat, b and b.spots or {}, closesIn, b and partsOf(b) or {})
end

local function openRound(t)
    t.round = { id = casino.rng.roundId(), acts = {}, settled = {} }
    t.bets = {}
    TC.release(t.id)
    t.closesAt, t.betEnds = nil, nil
    t.asking = nil
    t.phase = "betting"

    CT.games[t.kind].open(t)
end

local function hasBets(t)
    for _, b in pairs(t.bets) do
        if next(b.spots) then return true end
    end

    return false
end

local function everyoneIn(t)
    local game = CT.games[t.kind]
    local missed = t.missed or {}

    for source, seat in pairs(t.seated) do
        local b = t.bets[seat]

        if (missed[source] or 0) < IDLE_ROUNDS and (not b or b.source ~= source or not game.ready(t, b)) then return false end
    end

    return true
end

local function countMissed(t)
    local game = CT.games[t.kind]

    t.missed = t.missed or {}

    for source, seat in pairs(t.seated) do
        local b = t.bets[seat]

        if b and b.source == source and next(b.spots) and game.ready(t, b) then
            t.missed[source] = nil
        else
            t.missed[source] = (t.missed[source] or 0) + 1
        end
    end
end

local function clock(t)
    if not t.betEnds then return end

    t.closesAt = everyoneIn(t) and math.min(t.betEnds, GetGameTimer() + READY_MS) or t.betEnds
end

local function playRound(t)
    local round = t.round

    countMissed(t)

    t.phase = "playing"
    t.closesAt, t.betEnds = nil, nil

    CT.toNear(t, "gg_casino:cards:closed", t.id)

    local ok, err = pcall(CT.games[t.kind].play, t)

    t.asking, t.squeeze = nil, nil

    if not ok and err ~= CT.GONE then gg.print.error(("Card table %d (%s): %s"):format(t.id, t.kind, tostring(err))) end

    while (round.logging or 0) > 0 do Wait(50) end

    if CT.alive(t) then
        for seat, b in pairs(t.bets) do CT.refund(t, seat, b) end
    end

    TC.release(t.id)
end

local function run(t)
    while CT.alive(t) and next(t.seated) do
        openRound(t)
        CT.send(t)

        while CT.alive(t) and next(t.seated) and not (t.closesAt and GetGameTimer() >= t.closesAt) do Wait(100) end

        if not CT.alive(t) then break end

        if hasBets(t) then
            playRound(t)
            rest(t, NEXT_MS)
        else
            for seat, b in pairs(t.bets) do CT.refund(t, seat, b) end
        end
    end

    if CT.alive(t) then
        t.phase, t.round, t.closesAt, t.betEnds, t.bets, t.asking = "idle", nil, nil, nil, {}, nil
        CT.send(t)
    end

    TC.release(t.id)

    t.running = false
end

local function wake(t)
    if t.running then return end

    t.running = true

    CreateThread(function() run(t) end)
end

function CT.pause(t, ms)
    t.phase = "paused"
    t.resumeAt = GetGameTimer() + ms

    CT.act(t, { what = "pause", ms = ms }, ms)

    t.phase = "playing"
end

function CT.tableSpin(t, sideBets, reason)
    local TS = casino.tableSpin

    if not TS or not TS.trigger then return end

    local bets = {}

    for seat, amount in pairs(sideBets) do
        local b = t.bets[seat]

        if b and amount > 0 and not b.forfeit then bets[seat] = { amount = amount, source = b.source, identifier = b.identifier } end
    end

    if not next(bets) then return end

    local ms = TS.trigger(t.id, bets, reason, { round = t.round.id })

    if ms and ms > 0 then CT.pause(t, ms) end
end

local function refuse(source, placeId, spot, key, ...)
    if key then tell(source, key, ...) end

    TriggerClientEvent("gg_casino:cards:refused", source, placeId, spot)
end

local function tooFast(source, limit)
    local now = GetGameTimer()
    local count = sent[source]

    if not count or now - count.at >= 1000 then
        sent[source] = { at = now, count = 1 }

        return false
    end

    count.count = count.count + 1

    return count.count > limit
end

function CT.sideLimits(kind, place, source)
    local least, most = CT.limits(kind, place, source)
    local hi = math.max(least, math.floor(most / 10))
    local lo = math.max(1, math.floor(least / 2))
    local K = casino.chipKinds

    if K and K.up then lo = math.min(hi, K.up(lo)) end

    return lo, hi
end

local SIDE = {
    blackjack    = { pairs = true, plus3 = true, buster = true },
    baccarat     = { pairs = true, tie = true },
}

local function overLimit(t, b, spot, total)
    local least, most = CT.limits(t.kind, t.place, b.source)
    local family = V.family(t.kind)

    local carnival = CT.games[t.kind]

    if carnival and carnival.limit then return carnival.limit(t, b, spot, total, least, most) end

    if family == "blackjack" and spot == "ember" then
        if (b.spots.main or 0) < 1 then return "cards_ember_main" end
        if total ~= least then return "cards_ember_stake", least end

        return nil
    end

    if SIDE[family] and SIDE[family][spot] then
        if family == "blackjack" and (b.spots.main or 0) < 1 then return "cards_side_main" end

        local lo, hi = CT.sideLimits(t.kind, t.place, b.source)

        if total < lo then return "cards_min", lo end
        if total > hi then return "cards_max", hi end

        return nil
    end

    if total < least then return "cards_min", least end
    if total > most then return "cards_max", most end

    return nil
end

local function holdSeat(t, seat, b, spot, amount)
    if not TC.covers(t.place) then return nil end

    local switch = V.family(t.kind) == "blackjack" and V.rules(CT.rules(t.kind)).switch == true
    local spots, down = {}, 0

    local function put(each, chips)
        spots[each] = (spots[each] or 0) + chips

        if switch and each == "main" then spots.main2 = (spots.main2 or 0) + chips end
    end

    for each, chips in pairs(b.spots) do spots[each] = chips end
    for each, chips in pairs(b.pending) do put(each, chips) end

    if spot then put(spot, amount) end

    for _, chips in pairs(spots) do down = down + chips end

    return TC.hold(t.place, seat, CT.mostOf(t, b, spots) - down, b)
end

local canPlayErrors = {}

local function canPlayFailed(kind, err)
    local text = tostring(err)

    if canPlayErrors[text] then return end

    canPlayErrors[text] = true
    gg.print.error(("Card table bet refused: the play check failed for %s: %s"):format(tostring(kind), text))
end

local function bet(source, placeId, spot, amount, chip)
    local t = CT.tableOf(placeId)

    if not t then return refuse(source, placeId, spot, "place_gone") end

    local seat = seatOf(source, t)

    if not seat then return refuse(source, placeId, spot, "cards_not_seated") end
    if not isOpen(t.place) then return refuse(source, placeId, spot, "cards_closed") end

    if functions.CanPlay then
        local ok, allowed, why = pcall(functions.CanPlay, source, t.kind)

        if not ok then
            canPlayFailed(t.kind, allowed)

            return refuse(source, placeId, spot, "cards_closed")
        end

        if allowed == false then return refuse(source, placeId, spot, why or "cards_closed") end
    end

    if t.phase ~= "betting" then return refuse(source, placeId, spot, "cards_bets_closed") end

    amount = math.floor(tonumber(amount) or 0)

    if amount ~= amount or amount < 1 or type(spot) ~= "string" or not C.betOf(t.kind, spot) then return refuse(source, placeId, spot) end
    if not V.sideOn(spot, t.kind, t.place.model) then return refuse(source, placeId, spot, "cards_side_off") end

    local b = t.bets[seat]

    if spot == "ember" and (cashAt(t.place) or (b and b.source == source and b.cash)) then return refuse(source, placeId, spot, "cards_side_off") end

    if not b or b.source ~= source then
        b = {
            source = source, identifier = functions.Identifier(source), spots = {}, pending = {}, staked = 0, back = 0, chip = {}, parts = {},
            cash = cashAt(t.place) or nil,
        }
        t.bets[seat] = b
    end

    local parts = type(chip) == "table" and chip or nil

    if parts then chip = nil end

    if V.family(t.kind) == "blackjack" and spot == "ember" and (b.spots.ember or 0) + (b.pending.ember or 0) == 0 then
        amount = math.min(amount, (CT.limits(t.kind)))
    end

    local carnival = CT.games[t.kind]

    if carnival and carnival.clamp then amount = carnival.clamp(t, b, spot, amount) end

    local key, number = overLimit(t, b, spot, (b.spots[spot] or 0) + (b.pending[spot] or 0) + amount)

    if key then return refuse(source, placeId, spot, key, number) end

    local round = t.round

    local mirror = spot == "main" and V.family(t.kind) == "blackjack" and V.rules(CT.rules(t.kind)).switch == true
    local cost = mirror and amount * 2 or amount

    local pend = 0

    for _, chips in pairs(b.pending) do pend = pend + chips end

    local short = casino.business and casino.business.refuse(t.place, (b.staked or 0) + pend + cost)

    if short then return refuse(source, placeId, spot, short) end

    short = holdSeat(t, seat, b, spot, amount)

    if short then return refuse(source, placeId, spot, short) end

    if parts then
        local worth = 0

        for units, count in pairs(parts) do worth = worth + units * count end

        if worth ~= cost then parts = nil end
    end

    b.pending[spot] = (b.pending[spot] or 0) + amount

    local money = moneyOf(b.cash)
    local taken = parts and money.takeParts(source, parts) or (not parts and money.take(source, cost, chip))

    b.pending[spot] = b.pending[spot] - amount

    if not taken and t.bets[seat] == b and t.round == round then holdSeat(t, seat, b) end
    if not taken and b.cash then return refuse(source, placeId, spot, "cards_no_cash", Kinds.dollars(cost)) end
    if not taken then return refuse(source, placeId, spot, "cards_no_chips", cost) end

    if t.round ~= round or t.phase ~= "betting" or seatOf(source, t) ~= seat or t.bets[seat] ~= b then
        CT.give(source, b.identifier, cost, parts or chip, b.cash)

        return refuse(source, placeId, spot, "cards_bets_closed")
    end

    if parts and (not b.spots[spot] or b.parts[spot]) then
        local made = b.parts[spot] or {}

        for units, count in pairs(parts) do made[units] = (made[units] or 0) + count end

        b.parts[spot] = made
    else
        b.parts[spot] = nil
    end

    b.chip = b.chip or {}

    if b.chip[spot] == nil and not b.spots[spot] then b.chip[spot] = chip or false end
    if b.chip[spot] ~= (chip or false) then b.chip[spot] = false end
    if mirror then b.chip.main2 = b.chip[spot] end

    b.spots[spot] = (b.spots[spot] or 0) + amount

    if mirror then b.spots.main2 = (b.spots.main2 or 0) + amount end

    b.staked = b.staked + cost
    b.most = CT.mostOf(t, b, b.spots)
    holdSeat(t, seat, b)

    if not t.betEnds then t.betEnds = GetGameTimer() + BET_MS end

    if t.missed then t.missed[source] = nil end

    clock(t)
    sendBets(t, seat)
end

local function unbet(source, placeId, spot)
    local t = CT.tableOf(placeId)
    local seat = t and seatOf(source, t)
    local b = seat and t.bets[seat]
    local amount = b and type(spot) == "string" and spot ~= "main2" and b.spots[spot]

    if not amount then return refuse(source, placeId, spot) end
    if t.phase ~= "betting" then return refuse(source, placeId, spot, "cards_bets_closed") end

    local chips = b.chip or {}
    local made = b.parts or {}
    local back = { { amount, made[spot] or chips[spot] or nil } }

    b.spots[spot] = nil
    chips[spot] = nil
    made[spot] = nil

    local riders = spot == "main" and { "main2", "ember", "pairs", "plus3", "buster" } or (spot == "ante" and { "tie" }) or {}

    for _, rider in ipairs(riders) do
        if b.spots[rider] then
            back[#back + 1] = { b.spots[rider], made[rider] or chips[rider] or nil }
            amount = amount + b.spots[rider]
            b.spots[rider] = nil
            chips[rider] = nil
            made[rider] = nil
        end
    end

    b.staked = b.staked - amount
    b.most = CT.mostOf(t, b, b.spots)
    holdSeat(t, seat, b)

    for _, part in ipairs(back) do CT.give(source, b.identifier, part[1], part[2], b.cash) end

    clock(t)
    sendBets(t, seat)
end

RegisterNetEvent("gg_casino:cards:bet", function(placeId, spot, amount, chip)
    local source = source

    placeId = tonumber(placeId)

    if type(chip) == "table" then
        chip, amount = Kinds.parts(chip)

        if not chip then return refuse(source, placeId, spot) end
    else
        chip = tonumber(chip)
        chip = chip and chip >= 1 and math.floor(chip) or nil
    end

    if tooFast(source, BURST) then return refuse(source, placeId, spot) end

    bet(source, placeId, spot, amount, chip)
end)

RegisterNetEvent("gg_casino:cards:unbet", function(placeId, spot)
    local source = source

    placeId = tonumber(placeId)

    if tooFast(source, BURST) then return refuse(source, placeId, spot) end

    unbet(source, placeId, spot)
end)

RegisterNetEvent("gg_casino:cards:decide", function(placeId, choice)
    local source = source
    local t = CT.tableOf(tonumber(placeId))
    local seat = t and seatOf(source, t)
    local asking = t and t.asking

    if not seat or not asking or not asking.seats[seat] or asking.answers[seat] then return end
    if type(choice) ~= "string" or not asking.can[choice] then return end

    local b = t.bets[seat]

    if not b or b.source ~= source then return end

    asking.answers[seat] = choice
end)

RegisterNetEvent("gg_casino:cards:peel", function(placeId, corner, lift)
    local source = source
    local t = CT.tableOf(tonumber(placeId))
    local squeeze = t and t.squeeze

    if not squeeze or squeeze.source ~= source or tooFast(source, PEELS) then return end

    corner, lift = math.floor(tonumber(corner) or 0), math.max(0.0, math.min(1.0, tonumber(lift) or 0.0))

    if corner < 1 or corner > 4 then return end

    for _, id in ipairs(near(t)) do
        if id ~= source then TriggerClientEvent("gg_casino:cards:peel", id, t.id, squeeze.side, corner, lift) end
    end
end)

RegisterNetEvent("gg_casino:cards:flip", function(placeId)
    local source = source
    local t = CT.tableOf(tonumber(placeId))
    local squeeze = t and t.squeeze

    if squeeze and squeeze.source == source then squeeze.done = true end
end)

local WANT_MS = 250
local wants = {}

RegisterNetEvent("gg_casino:cards:want", function(placeId)
    local source = source

    placeId = tonumber(placeId)

    local t = placeId and CT.tableOf(placeId)

    if not t then return end

    local mine = wants[source] or {}
    local was = mine[placeId]
    local now = GetGameTimer()

    wants[source] = mine

    if was and now - was.at < WANT_MS then
        if was.later then return end

        was.later = true

        CreateThread(function()
            Wait(WANT_MS - (now - was.at))

            was.later, was.at = false, GetGameTimer()

            local still = CT.tableOf(placeId)

            if still and wants[source] == mine then CT.send(still, source) end
        end)

        return
    end

    mine[placeId] = { at = now, later = false }
    CT.send(t, source)
end)

AddEventHandler("playerDropped", function()
    sent[source] = nil
    wants[source] = nil
end)

local function sat(source, where)
    local t = CT.tableOf(where.id)

    if not t then return end

    t.seated[source] = where.seat

    local identifier = functions.Identifier(source)

    if identifier then payOwed(source, identifier) end

    local cash = cashAt(t.place)

    if cash and identifier then casino.purse.payOwed(source, identifier) end

    if moneyOf(cash).balance(source) < 1 then tell(source, cash and "table_no_cash" or "table_no_chips") end

    local was = t.closesAt

    if t.missed then t.missed[source] = nil end

    if t.phase == "betting" then
        local round = t.round

        if t.betEnds and round then
            round.joined = round.joined or {}

            if not round.joined[source] then
                round.joined[source] = true
                t.betEnds = math.max(t.betEnds, GetGameTimer() + NEWCOMER_MS)
            end
        end

        clock(t)
    end

    if t.closesAt ~= was then CT.send(t) else CT.send(t, source) end

    wake(t)
end

local function left(source, where)
    local t = tables[where.id]

    if not t then return end

    t.seated[source] = nil

    if t.missed then t.missed[source] = nil end

    local b = t.bets[where.seat]

    if not b or b.source ~= source then return end

    if t.phase == "betting" then
        t.bets[where.seat] = nil
        b.staked = 0
        TC.release(t.id, where.seat)

        for spot, amount in pairs(b.spots) do CT.give(source, b.identifier, amount, (b.parts or {})[spot], b.cash) end

        clock(t)

        sendBets(t, where.seat)
    else
        b.gone = true
    end
end

local function forfeit(source, where, why)
    local t = tables[where.id]
    local round = t and t.round
    local b = t and t.bets[where.seat]

    if not round or not b or b.source ~= source or b.forfeit then return false end
    if t.phase ~= "playing" and t.phase ~= "paused" then return false end
    if round.settled[where.seat] or round.banker == where.seat then return false end
    if round.decided and round.decided[where.seat] then return false end
    if b.owes and b.owes.round == round.id then return false end

    local game = CT.games[t.kind]

    if game and game.ready and not game.ready(t, b) then return false end

    b.gone, b.forfeit = true, true
    b.back, b.pays = 0, nil

    CT.settle(t, where.seat, b, { forfeit = why or true })

    if casino.tableSpin and casino.tableSpin.forfeit then casino.tableSpin.forfeit(t.id, source) end

    return true
end

for _, kind in ipairs(CT.KINDS) do
    S.hooks[kind] = { sat = sat, left = left, forfeit = forfeit }
end

for _, kind in ipairs(CT.KINDS) do
    P.hooks[kind] = P.hooks[kind] or {}

    local before = P.hooks[kind].removed

    P.hooks[kind].removed = function(place)
        local t = tables[place.id]

        tables[place.id] = nil

        if t then
            CreateThread(function()
                for seat, b in pairs(t.bets) do
                    if b.owes and t.round and b.owes.round == t.round.id and not t.round.settled[seat] then
                        CT.settle(t, seat, b, { removed = true })
                    else
                        if b.stakedAll then b.staked = b.stakedAll end
                        CT.refund(t, seat, b)
                    end
                end

                TC.release(place.id)
            end)
        end

        if before then before(place) end
    end

    P.hooks[kind].live = function(place)
        local t = tables[place.id]

        return t ~= nil and (t.phase == "playing" or t.phase == "paused")
    end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    CT.stopping = true

    for _, t in pairs(tables) do
        local round = t.round

        for seat, b in pairs(t.bets) do
            if not (round and round.settled[seat]) then
                if round then round.settled[seat] = true end

                if b.owes and round and b.owes.round == round.id then
                    local extra, change = changeOf(b)
                    local won = math.floor(b.back or 0) + extra
                    local payout, changeNow = won, change

                    if b.identifier then
                        local ok, now, _, rest = pcall(TC.settle, t.place, b.identifier, b.source, b.staked, won, change)

                        if ok then payout, changeNow = now, rest end
                    end

                    if b.cash then casino.payouts.stake(b.source, (b.staked or 0) * Kinds.unit()) end
                    if payout > 0 then CT.addNow(b, payout) end
                    if changeNow > 0 then pcall(payChange, b, changeNow) end
                    if b.cash then casino.payouts.stake(b.source) end
                else
                    local staked = b.stakedAll or b.staked or 0

                    if staked > 0 then CT.addNow(b, staked) end
                end
            end
        end
    end
end)
