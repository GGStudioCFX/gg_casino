casino = casino or {}

local CT = casino.cardTables
local C = casino.cards
local BAC = C.baccarat

local G = {}

CT.games.baccarat = G

local SQUEEZE_MS = 12000
local FLIP_MS = 1500
local RESULT_MS = 1200
local PAID_MS = 1000

local CLIPS = { player = "deal_card_self", banker = "deal_card_self_second_card" }

function G.open(t)
    local rules = CT.rules(t.kind)

    if CT.cut(t) then CT.newShoe(t, rules.decks or 8, 0.8) end
end

function G.ready(_, b)
    return next(b.spots) ~= nil
end

function G.snap(t, source)
    local squeeze = t.squeeze

    if not squeeze or squeeze.source ~= source then return nil end

    return { mine = { side = squeeze.side, card = squeeze.card } }
end

local function onFelt(b)
    local pays = {}

    for spot, line in pairs(b.result or {}) do
        local stake, back = line.stake or 0, line.back or 0

        if back > 0 and back < stake then
            pays[#pays + 1] = { back }
        elseif back > 0 then
            local parts = (b.parts or {})[spot]
            local own = 0

            for units, count in pairs(parts or {}) do own = own + units * count end

            if own > 0 and own <= stake then pays[#pays + 1] = { own, parts } else own = 0 end

            pays[#pays + 1] = { stake - own }
            pays[#pays + 1] = { back - stake }
        end
    end

    return pays
end

local function card(t, side, slot, value)
    CT.act(t, { what = "card", side = side, slot = slot, card = value, clip = CLIPS[side] }, C.clipMs(CLIPS[side]))
end

local function biggest(t, side)
    local best, most = nil, 0

    for _, seat in ipairs(CT.ORDER) do
        local b = t.bets[seat]
        local stake = b and not b.gone and b.spots[side] or 0

        if stake > most then best, most = seat, stake end
    end

    return best, best and t.bets[best]
end

local function turn(t, side, value)
    local seat, b = biggest(t, side)

    if not seat then
        CT.act(t, { what = "flip", side = side, slot = 2, card = value, clip = "turn_card" }, C.clipMs("turn_card"))

        return
    end

    local squeeze = { side = side, seat = seat, source = b.source, card = value, done = false }

    t.squeeze = squeeze
    CT.mine(t, b, { side = side, card = value })
    CT.act(t, { what = "squeeze", side = side, seat = seat, ms = SQUEEZE_MS }, 0)

    local ends = GetGameTimer() + SQUEEZE_MS

    while not squeeze.done and not b.gone and GetGameTimer() < ends do CT.wait(t, 50) end

    t.squeeze = nil

    CT.act(t, { what = "flip", side = side, slot = 2, card = value, seat = seat }, FLIP_MS)
end

function G.play(t)
    local rules = CT.rules(t.kind)
    local order = {}

    for _, seat in ipairs(CT.ORDER) do
        local b = t.bets[seat]

        if b and next(b.spots) then order[#order + 1] = seat end
    end

    if #order == 0 then return end

    local player, banker = BAC.play(function() return CT.draw(t) end)
    card(t, "player", 1, player[1])
    card(t, "banker", 1, banker[1])
    card(t, "player", 2, "XX")
    card(t, "banker", 2, "XX")

    turn(t, "player", player[2])
    turn(t, "banker", banker[2])

    if player[3] then card(t, "player", 3, player[3]) end
    if banker[3] then card(t, "banker", 3, banker[3]) end

    for _, seat in ipairs(order) do
        local b = t.bets[seat]
        local spots = {}

        for spot, stake in pairs(b.spots) do
            local back, change = BAC.pays(spot, stake, player, banker, rules)

            if b.forfeit then back, change = 0, 0 end

            spots[spot] = { stake = stake, back = back }
            b.back = b.back + back
            b.change = (b.change or 0) + (change or 0)
        end

        b.result = spots

        local lost, pays = false, false

        for _, bet in pairs(spots) do
            if (tonumber(bet.back) or 0) <= 0 and (tonumber(bet.stake) or 0) > 0 then lost = true end
            if (tonumber(bet.back) or 0) > (tonumber(bet.stake) or 0) then pays = true end
        end

        local payMs = pays and C.clipMs("deal_card_player_" .. C.player(seat)) or 0
        local wait = lost and math.max(RESULT_MS, payMs + C.clipMs("retrieve_cards_player_" .. C.player(seat))) or RESULT_MS

        CT.pay(t, { what = "result", seat = seat, spots = spots }, wait, pays)
    end

    CT.act(t, { what = "collect", seat = 0, clip = "retrieve_own_cards_and_remove" }, C.clipMs("retrieve_own_cards_and_remove"))

    for _, seat in ipairs(order) do
        local b = t.bets[seat]

        b.pays = not b.forfeit and onFelt(b) or nil

        CT.settle(t, seat, b, { player = player, banker = banker, spots = b.result })
    end

    CT.act(t, { what = "paid" }, PAID_MS)

    if BAC.spins(player, banker) then
        local bets = {}

        for _, seat in ipairs(order) do
            local b = t.bets[seat]
            local spots = b.spots

            if not b.cash and not b.dummy then bets[seat] = (spots.tie or 0) + (spots.pairs or 0) end
        end

        CT.tableSpin(t, bets, "natural")
    end
end
