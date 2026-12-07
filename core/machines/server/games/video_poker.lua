casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.video_poker = E.BETS.video_poker or { 5, 10, 25, 50, 100, 250, 500 }

E.low(E.BETS.video_poker, { 1, 2 })

local G = { id = "video_poker", cabinet = "twin", bets = E.BETS.video_poker, noAuto = true }

E.games.video_poker = G

G.RANKS = "23456789TJQKA"
G.SUITS = "SHDC"

G.PAYS = {
    { id = "royal",          pay = 800 },
    { id = "straight_flush", pay = 50 },
    { id = "four",           pay = 25 },
    { id = "full_house",     pay = 9 },
    { id = "flush",          pay = 6 },
    { id = "straight",       pay = 4 },
    { id = "three",          pay = 3 },
    { id = "two_pair",       pay = 2 },
    { id = "jacks",          pay = 1 },
}

G.PAY = {}

for _, row in ipairs(G.PAYS) do G.PAY[row.id] = row.pay end

G.PACE = { first = 260, gap = 130, clear = 240, settle = 300 }

G.CELEBRATE = { mega = 6000, epic = 16000 }

function G.rankOf(card)
    return (G.RANKS:find(card:sub(1, 1), 1, true) or 0) + 1
end

function G.newDeck()
    local deck = {}

    for s = 1, #G.SUITS do
        for r = 1, #G.RANKS do deck[#deck + 1] = G.RANKS:sub(r, r) .. G.SUITS:sub(s, s) end
    end

    return deck
end

local ALL = { 1, 2, 3, 4, 5 }

function G.evaluate(cards)
    local counts, ranks, suit, flush = {}, {}, nil, true

    for i = 1, 5 do
        local card = cards[i]
        local r = G.rankOf(card)

        ranks[i] = r
        counts[r] = (counts[r] or 0) + 1

        if suit and card:sub(2, 2) ~= suit then flush = false end

        suit = suit or card:sub(2, 2)
    end

    local distinct = {}

    for r in pairs(counts) do distinct[#distinct + 1] = r end

    table.sort(distinct)

    local straight, high = false, 0

    if #distinct == 5 then
        if distinct[5] - distinct[1] == 4 then
            straight, high = true, distinct[5]
        elseif distinct[5] == 14 and distinct[4] == 5 then
            straight, high = true, 5
        end
    end

    if straight and flush then return high == 14 and "royal" or "straight_flush", ALL end

    local four, three, twos = nil, nil, {}

    for r, n in pairs(counts) do
        if n == 4 then four = r elseif n == 3 then three = r elseif n == 2 then twos[#twos + 1] = r end
    end

    local function at(a, b)
        local out = {}

        for i = 1, 5 do
            if ranks[i] == a or ranks[i] == b then out[#out + 1] = i end
        end

        return out
    end

    if four then return "four", at(four) end
    if three and #twos == 1 then return "full_house", ALL end
    if flush then return "flush", ALL end
    if straight then return "straight", ALL end
    if three then return "three", at(three) end
    if #twos == 2 then return "two_pair", at(twos[1], twos[2]) end
    if #twos == 1 and twos[1] >= 11 then return "jacks", at(twos[1]) end

    return nil, {}
end

local function copy(list)
    return table.move(list, 1, #list, 1, {})
end

function G.setup()
end

function G.open(session)
    local hand = type(session) == "table" and session.vp or nil

    return hand and hand.dealt and hand or nil
end

function G.state(ctx)
    local hand = ctx.session and ctx.session.vp

    if not hand then return { dealt = false, cards = false, held = false, name = false, pay = 0 } end

    return {
        dealt = hand.dealt == true, cards = copy(hand.cards), held = copy(hand.held),
        name = hand.name or false, pay = hand.pay or 0,
    }
end

function G.hold(session, n)
    local hand = G.open(session)

    n = math.floor(tonumber(n) or 0)

    if not hand or n < 1 or n > 5 then return false end

    hand.held[n] = not hand.held[n]

    return true
end

local function drawn(hand)
    local cards, k = {}, 0

    for i = 1, 5 do
        if hand.held[i] then
            cards[i] = hand.cards[i]
        else
            k = k + 1
            cards[i] = hand.deck[k]
        end
    end

    return cards
end

function G.finish(session)
    local hand = G.open(session)

    if not hand then return 0 end

    local cards = drawn(hand)
    local name = G.evaluate(cards)
    local pay = name and G.PAY[name] * hand.bet or 0

    session.vp = { dealt = false, cards = cards, held = { false, false, false, false, false }, name = name, pay = pay }

    return pay, name, cards, hand
end

local ROLLUP = { win = true, big = true, ["end"] = true }

local function close(tl, round)
    local tier = E.tierOf(round.win, round.bet)
    local ms = G.CELEBRATE[tier]

    round.tier = tier

    if ms then
        tl:add("big", { tier = tier, amount = round.win, dur = ms })
        tl:wait(ms)
    end

    tl:add("end")

    local list = tl.list
    local first = #list

    while first > 1 and ROLLUP[list[first - 1].t] do first = first - 1 end

    round.timeline, round.dur, round.skipFrom = list, tl.now, list[first].at

    return round
end

local function turn(tl, list, cards, start)
    for i, k in ipairs(list) do
        tl.now = start + G.PACE.first + (i - 1) * G.PACE.gap
        tl:add("stop", { reel = k, card = cards[k] })
    end
end

local function deal(ctx)
    local round, tl = E.round(ctx)
    local deck = F.shuffle(ctx.next, G.newDeck())

    local cards = { deck[1], deck[2], deck[3], deck[4], deck[5] }
    local name, at = G.evaluate(cards)
    local held = { false, false, false, false, false }

    for _, k in ipairs(at) do held[k] = true end

    ctx.session.vp = {
        dealt = true, cards = cards, held = held, deck = { deck[6], deck[7], deck[8], deck[9], deck[10] },
        level = ctx.level, bet = ctx.bet, name = name, pay = nil,
    }

    round.deal = true

    tl:add("deal")
    turn(tl, ALL, cards, 0)
    tl:wait(G.PACE.settle)
    tl:add("hold", { held = copy(held) })
    tl:add("hand", { name = name, cards = at, pay = 0, dealt = true })

    return close(tl, round)
end

local function draw(ctx, hand)
    local round, tl = E.round(ctx)
    local cards = drawn(hand)
    local swap = {}

    for i = 1, 5 do
        if not hand.held[i] then swap[#swap + 1] = i end
    end

    round.draw = true

    tl:add("draw", { held = copy(hand.held) })

    if #swap > 0 then
        tl:wait(G.PACE.clear)
        turn(tl, swap, cards, tl.now)
    end

    tl:wait(G.PACE.settle)

    local name, at = G.evaluate(cards)
    local pay = name and G.PAY[name] * ctx.bet or 0

    tl:add("hand", { name = name, cards = at, pay = pay })

    if pay > 0 then
        local cells = {}

        for i, k in ipairs(at) do cells[i] = { k, 1 } end

        E.win(tl, round, pay, "base", { { cells = cells, sym = name, count = #at, pay = pay } })
    end

    round.hand = name
    ctx.session.vp = { dealt = false, cards = cards, held = copy(hand.held), name = name, pay = pay }

    return close(tl, round)
end

function G.play(ctx)
    local hand = G.open(ctx.session)

    if hand then return draw(ctx, hand) end

    return deal(ctx)
end
