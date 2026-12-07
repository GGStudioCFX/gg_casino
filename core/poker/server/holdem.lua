casino = casino or {}

local PK = casino.poker
local E = PK.engine
local CT = casino.cardTables
local P = casino.places
local S = casino.seats
local F = casino.fair
local Chips = casino.chips

local function cashAt(place) return casino.cashTables ~= nil and casino.cashTables.at(place) or false end
local function moneyOf(cash) return cash and casino.purse.cash or Chips end

local TICK = 100
local IDLE_MS = 1000
local NEAR = 90.0
local NEAR_MS = 1000
local BURST = 10

local GAMES = { holdem = E.HOLDEM }

PK.RINGS = {
    vw_prop_casino_3cardpoker_01 = { 4, 3, 2, 1 },
    vw_prop_casino_3cardpoker_01b = { 4, 3, 2, 1 },
    gg_cas_table_poker8 = { 8, 7, 6, 5, 4, 3, 2, 1 },
}

local DEFAULTS = {
    buyin_min = 20, buyin_max = 100, rake = 5, rake_cap = 60, straddle = "off", bomb_every = 0, run_twice = false,
    sng_players = 4, sng_buyin = 100, lottery_buyin = 50,
}

PK.HOUSE = {
    act_seconds = 20, bank_seconds = 30, sitout_hands = 10, bomb_ante = 2, bomb_double = false,
    sng_fee = 10, sng_stack = 1500, sng_blind = 20, sng_level_minutes = 5, sng_game = "holdem",
    sng_places = 2, sng_bounty = 0, sng_ante_level = 0,
    lottery_fee = 8, lottery_stack = 500, lottery_blind = 20, lottery_level_minutes = 3, lottery_game = "holdem",
}

local tables = {}
local sent = {}

PK.tables = tables
PK.stopping = false

local function tell(source, key, ...)
    if key then functions.Notify(source, key, "error", ...) end
end

PK.tell = tell

local function raw(key)
    local group = cfg.settings and cfg.settings.poker
    local value = group and group[key]

    if value == nil then return DEFAULTS[key] end

    return value
end

local function number(key, kind)
    local group = cfg.settings and cfg.settings.poker
    local value = group and tonumber(group[key])

    if value == nil and kind then
        local def = casino.games.get(kind)

        value = def and def.rules and tonumber(def.rules[key])
    end

    return value or tonumber(DEFAULTS[key]) or 0
end

local function flag(key)
    local value = raw(key)

    return value == true or value == 1 or value == "true"
end

local function option(key)
    return tostring(raw(key) or "")
end

PK.number, PK.flag, PK.option = number, flag, option

local function limits(kind)
    local def = casino.games.get(kind)
    local tuned = cfg.games and cfg.games[kind]
    local least = tuned and tonumber(tuned.minBet) or def and def.limits and def.limits.min or 2
    local most = tuned and tonumber(tuned.maxBet) or def and def.limits and def.limits.max or 200

    least = math.max(2, math.floor(least))

    return least, math.max(least, math.floor(most))
end

local function rakePercent(kind)
    local group = cfg.settings and cfg.settings.poker
    local value = group and tonumber(group.rake)

    if value then return value end

    local def = casino.games.get(kind)
    local share = def and def.rules and tonumber(def.rules.rake)

    return share and share * 100 or DEFAULTS.rake
end

local function dataOf(place)
    return place and type(place.data) == "table" and place.data or {}
end

local function rules(kind, place)
    local bb, most = limits(kind)

    if place and casino.owners and casino.owners.mostAt then most = casino.owners.mostAt(place, bb, most, true) end
    local buyMax = math.min(most, bb * math.max(1, math.floor(number("buyin_max", kind))))
    local buyMin = math.min(buyMax, bb * math.max(1, math.floor(number("buyin_min", kind))))
    local data = dataOf(place)

    local r = {
        sb = math.max(1, bb // 2), bb = bb, buyMin = buyMin, buyMax = buyMax,
        rakeBp = math.max(0, math.floor(rakePercent(kind) * 100 + 0.5)), rakeCap = math.max(0, math.floor(number("rake_cap", kind))),
        actMs = math.max(5, PK.HOUSE.act_seconds) * 1000, bankMs = math.max(0, PK.HOUSE.bank_seconds) * 1000,
        sitOut = math.max(0, math.floor(PK.HOUSE.sitout_hands)),
    }

    if kind == "holdem" then r.short = data.short == true end

    local straddle = option("straddle")

    if straddle == "utg" or straddle == "restraddle" or straddle == "button" then
        r.straddle = straddle == "button" and "button" or "utg"
        r.restraddle = straddle == "restraddle"
    end

    local every = math.floor(number("bomb_every"))

    if every > 0 then
        r.bombEvery = every
        r.bombAnte = bb * math.max(1, math.floor(PK.HOUSE.bomb_ante))
        r.bombDouble = PK.HOUSE.bomb_double == true
    end

    r.runTwice = flag("run_twice")

    return r
end

PK.rules = rules

local function isOpen(place)
    local tuned = cfg.games and cfg.games[place.kind]

    if tuned and tuned.enabled then return true end

    return false
end

local function ringOf(place)
    local count = PK.seatsOf(place)
    local ring = {}

    for _, seat in ipairs(PK.RINGS[place.model] or {}) do
        if seat <= count then ring[#ring + 1] = seat end
    end

    if #ring > 0 then return ring end

    for seat = 1, count do ring[seat] = seat end

    return ring
end

PK.ringOf = ringOf

function PK.paceOf(place)
    local P8 = PK.POKER8

    if P8 and place and place.model == P8.model then return { deal = P8.pitch_ms or E.PACE.pitch } end

    return nil
end

local OWE_NOW = [[
    INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, 'owed', ?, ?)
    ON DUPLICATE KEY UPDATE data = JSON_OBJECT('chips', CAST(COALESCE(JSON_EXTRACT(data, '$.chips'), 0) AS UNSIGNED) + ?), updated_at = VALUES(updated_at)
]]

function PK.payNow(source, identifier, amount, cash)
    amount = math.floor(tonumber(amount) or 0)

    if amount < 1 or not identifier then return end
    if cash then return casino.purse.cash.addNow(source, identifier, amount) end

    if source and functions.Online(source) and functions.Identifier(source) == identifier then
        Chips.addNow(source, identifier, amount)

        return
    end

    MySQL.update(OWE_NOW, { identifier, json.encode({ chips = amount }), os.time(), amount })
end

function PK.pay(source, identifier, amount, cash)
    if PK.stopping then return PK.payNow(source, identifier, amount, cash) end

    CreateThread(function()
        if not CT.give(source, identifier, amount, nil, cash) and functions.Online(source) then tell(source, "cards_pay_failed") end
    end)
end

local function near(g)
    local now = GetGameTimer()

    if g.near and now - g.nearAt < NEAR_MS then return g.near end

    local out = {}

    for _, player in ipairs(GetPlayers()) do
        local id = tonumber(player)

        if functions.Distance(functions.PedCoords(id), g.place) <= NEAR then out[#out + 1] = id end
    end

    g.near, g.nearAt = out, now

    return out
end

local function seatOf(source, g)
    local where = S.of(source)

    return where and where.id == g.id and where.seat or nil
end

local function sendState(g, target)
    local list = target and { target } or near(g)
    local sng = g.sng and PK.tourney.snap(g.sng) or nil

    for _, id in ipairs(list) do
        local snap = E.snap(g, seatOf(id, g))

        snap.sng = sng or false
        TriggerClientEvent("gg_casino:poker:state", id, g.id, snap)
    end
end

function PK.broadcast(g, act)
    if not g.place then return end

    for _, id in ipairs(near(g)) do TriggerClientEvent("gg_casino:poker:act", id, g.id, act) end
end

local hooks = {}

function hooks.act(g, act)
    if not act.dealt then return PK.broadcast(g, act) end

    local h = g.hand
    local who = h and h.no == act.no and h.who or {}
    local to = {}

    for _, p in pairs(who) do
        if p.id then to[p.id] = true end
    end

    act.dealt = nil

    for _, id in ipairs(g.place and near(g) or {}) do
        if to[id] then TriggerClientEvent("gg_casino:poker:act", id, g.id, act) end
    end
end

function hooks.mine(g, seat, cards)
    local p = g.seats[seat]

    if p and p.id and not p.gone then TriggerClientEvent("gg_casino:poker:mine", p.id, g.id, { seat = seat, cards = cards, no = g.no }) end
end

function hooks.deck(g, no, order, r)
    local seed = g.nextSeed

    if not seed then return nil end

    g.nextSeed = nil

    return { cards = E.deck(seed, g.kind .. ":" .. g.id, no, r and r.short), seed = seed, commit = F.commit(seed) }
end

function hooks.id()
    return casino.rng.roundId()
end

function hooks.cashout(g, p, amount)
    if not p.id then return end

    PK.pay(p.id, p.identifier, amount, p.cash)
end

function hooks.settle(g, seat, p, entry)
    if not p.identifier then return end

    local kind = g.kind

    entry.game, entry.place, entry.banked = kind, g.id, true

    CreateThread(function()
        if not functions.Settle(p.identifier, entry) then return end

        CT.bigWin(p.id, p.identifier, kind, entry.round, entry.stake, entry.payout)

        if open and open.onSettle then
            pcall(open.onSettle, p.id, { game = kind, place = g.id, round = entry.round, stake = entry.stake, payout = entry.payout })
        end
    end)
end

function hooks.raked(g, h, rake)
    if not (casino.business and casino.business.rake) then return end

    casino.business.rake(g.place, rake)
end

function hooks.stand(g, p)
    if not p.id then return end

    tell(p.id, "poker_stood_up")
    CreateThread(function() S.leave(p.id) end)
end

local nudged = false

function hooks.changed(g)
    g.dirty = true
    nudged = true
end

function hooks.error(g, err)
    gg.print.error(("Poker table %s: %s"):format(tostring(g.id), tostring(err)))
end

PK.hooks = hooks

local function tableOf(placeId)
    local place = P.get(tonumber(placeId))
    local kind = place and PK.KINDS[place.kind]

    if not kind then return nil end

    local g = tables[place.id]

    if not g then
        if kind.sng then
            g = PK.sng.make(place)
        else
            local id = place.id

            g = E.new({ id = id, ring = ringOf(place), on = hooks, game = GAMES[place.kind], pace = PK.paceOf(place), rules = function() return rules(place.kind, tables[id] and tables[id].place or place) end })
        end

        g.kind = place.kind
        tables[place.id] = g
        nudged = true
    end

    g.place = place

    return g
end

PK.tableOf = tableOf

local function quiet(g)
    if g.closed then return true end

    return not g.sng and not g.dirty and g.co ~= nil and g.phase == "idle" and g.waiting == "sleep" and g.nextSeed ~= nil
end

CreateThread(function()
    while true do
        local now = GetGameTimer()
        local busy = false

        nudged = false

        for _, g in pairs(tables) do
            if not g.nextSeed then g.nextSeed = F.seed() end
            if g.sng and not g.sng.nextSeed then g.sng.nextSeed = F.seed() end

            if tables[g.id] == g then
                if g.sng then PK.tourney.tick(g.sng, GetGameTimer()) else E.tick(g, GetGameTimer()) end

                if g.dirty then
                    g.dirty = false
                    sendState(g)
                end

                if not quiet(g) then busy = true end
            end
        end

        if busy or nudged then
            Wait(math.max(0, TICK - (GetGameTimer() - now)))
        else
            local ends = GetGameTimer() + IDLE_MS

            repeat Wait(TICK) until nudged or GetGameTimer() >= ends
        end
    end
end)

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

local function mine(source, placeId)
    if tooFast(source) then return nil end

    local g = tableOf(placeId)

    if not g then return tell(source, "place_gone") end

    local seat = seatOf(source, g)
    local p = seat and g.seats[seat]

    if not p or p.id ~= source or p.gone then return tell(source, "poker_not_seated") end

    return g, seat, p
end

local function refused(source, g)
    TriggerClientEvent("gg_casino:poker:refused", source, g.id)
end

local canPlayErrors = {}

local function canPlayRefuses(source, kind)
    if not functions.CanPlay then return nil end

    local ok, allowed, why = pcall(functions.CanPlay, source, kind)

    if not ok then
        local text = tostring(allowed)

        if not canPlayErrors[text] then
            canPlayErrors[text] = true
            gg.print.error(("Hold'em buy-in refused: the play check failed for %s: %s"):format(tostring(kind), text))
        end

        return "cards_closed"
    end

    if allowed == false then return why or "cards_closed" end

    return nil
end

RegisterNetEvent("gg_casino:poker:buyin", function(placeId, amount)
    local source = source
    local g, seat, p = mine(source, placeId)

    if not g then return end
    if not isOpen(g.place) then return tell(source, "cards_closed") end

    local shut = canPlayRefuses(source, g.kind)

    if shut then
        refused(source, g)

        return tell(source, shut)
    end

    if g.sng then
        local done, key, number = PK.sng.register(source, g, seat, p)

        if not done then
            refused(source, g)
            tell(source, key, number)

            return
        end

        S.touched(source)

        return
    end

    amount = math.floor(tonumber(amount) or 0)

    local can, key, number = E.canBuy(g, seat, amount)

    if p.cash == nil then p.cash = cashAt(g.place) end

    if not can then
        refused(source, g)

        local buyKey = p.cash and type(key) == "string" and key:find("^poker_buyin_") ~= nil

        if buyKey and number then return tell(source, key .. "_cash", casino.chipKinds.dollars(number)) end
        if buyKey then return tell(source, key .. "_cash") end

        return tell(source, key, number)
    end

    if not moneyOf(p.cash).take(source, amount) then
        refused(source, g)

        if p.cash then return tell(source, "cards_no_cash", casino.chipKinds.dollars(amount)) end

        return tell(source, "poker_buyin_chips")
    end

    if tables[g.id] ~= g or g.seats[seat] ~= p or not E.buyin(g, seat, amount) then
        CT.give(source, p.identifier, amount, nil, p.cash)
        refused(source, g)

        return
    end

    S.touched(source)
end)

RegisterNetEvent("gg_casino:poker:act", function(placeId, what, to)
    local source = source
    local g, seat = mine(source, placeId)

    if not g then return end

    local ok, key, number = E.action(g, seat, what, to)

    if not ok then
        refused(source, g)
        tell(source, key, number)
    end
end)

RegisterNetEvent("gg_casino:poker:sitout", function(placeId, on)
    local source = source
    local g, seat = mine(source, placeId)

    if g and not E.sitOut(g, seat, on == true) then refused(source, g) end
end)

RegisterNetEvent("gg_casino:poker:post", function(placeId)
    local source = source
    local g, seat = mine(source, placeId)

    if g and not E.post(g, seat) then refused(source, g) end
end)

RegisterNetEvent("gg_casino:poker:show", function(placeId, show)
    local source = source
    local g, seat = mine(source, placeId)

    if g and not E.show(g, seat, show ~= false) then refused(source, g) end
end)

RegisterNetEvent("gg_casino:poker:straddle", function(placeId, on)
    local source = source
    local g, seat = mine(source, placeId)

    if g and not E.straddle(g, seat, on == true) then refused(source, g) end
end)

RegisterNetEvent("gg_casino:poker:twice", function(placeId, yes)
    local source = source
    local g, seat = mine(source, placeId)

    if g and not E.twice(g, seat, yes == true) then refused(source, g) end
end)

RegisterNetEvent("gg_casino:poker:want", function(placeId)
    local source = source

    if tooFast(source) then return end

    local g = tableOf(placeId)

    if g then sendState(g, source) end
end)

AddEventHandler("playerDropped", function()
    sent[source] = nil
end)

local function sat(source, where)
    local g = tableOf(where.id)

    if not g then return end

    local player = { id = source, identifier = functions.Identifier(source), name = functions.PlayerName(source) }
    local p, key

    local playing = false

    for _, seat in ipairs(g.ring) do playing = playing or seat == where.seat end

    if not playing then
        tell(source, "seat_full")
        CreateThread(function() S.leave(source) end)
        return
    end

    if g.sng then
        p, key = PK.sng.sat(g, where.seat, player)
    else
        p = E.seat(g, where.seat, player)
        key = "poker_seat_busy"
    end

    if not p then
        tell(source, key)
        CreateThread(function() S.leave(source) end)
        return
    end

    if p.identifier then
        local amount = math.floor(tonumber(casino.saves.get(p.identifier, "owed").chips) or 0)

        if amount > 0 and casino.saves.clear(p.identifier, "owed") and not Chips.add(source, amount) then
            casino.saves.add(p.identifier, "owed", "chips", amount)
        end
    end

    if p.cash == nil then p.cash = not g.sng and cashAt(g.place) or false end
    if p.cash and p.identifier then casino.purse.payOwed(source, p.identifier) end

    if not g.sng and moneyOf(p.cash).balance(source) < 1 then tell(source, p.cash and "table_no_cash" or "table_no_chips") end

    sendState(g, source)
end

local function left(source, where)
    local g = tables[where.id]
    local p = g and g.seats[where.seat]

    if not p or p.id ~= source or p.gone then return end

    if g.sng then return PK.sng.left(g, where.seat, p) end

    E.leave(g, where.seat)
end

local function forfeit(source, where)
    local g = tables[where.id]
    local p = g and g.seats[where.seat]

    if not p or p.id ~= source or p.gone or g.sng then return false end

    return E.forfeit(g, where.seat)
end

local function held(place, seat)
    local g = tables[place.id]
    local p = g and not g.sng and g.seats[seat]

    return p ~= nil and p ~= false and p.gone == true
end

for kind in pairs(PK.KINDS) do S.hooks[kind] = { sat = sat, left = left, forfeit = forfeit, held = held } end

local function close(g)
    if g.sng then return PK.tourney.stop(g.sng) end

    for _, back in ipairs(E.close(g)) do
        if back.p.id then PK.pay(back.p.id, back.p.identifier, back.amount, back.p.cash) end
    end
end

for kind in pairs(PK.KINDS) do
    P.hooks[kind] = P.hooks[kind] or {}

    local before = P.hooks[kind].removed

    P.hooks[kind].removed = function(place)
        local g = tables[place.id]

        tables[place.id] = nil

        if g then close(g) end
        if before then before(place) end
    end

    P.hooks[kind].live = function(place)
        local g = tables[place.id]

        return g ~= nil and (g.sng ~= nil or (g.hand ~= nil and not g.hand.over))
    end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    PK.stopping = true

    for _, g in pairs(tables) do
        local ok, err = pcall(close, g)

        if not ok then gg.print.error(("Poker table %s stopping: %s"):format(tostring(g.id), tostring(err))) end
    end
end)
