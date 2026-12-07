casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.multi_poker = E.BETS.multi_poker or { 5, 10, 25, 50, 100, 250 }

E.low(E.BETS.multi_poker, { 1, 2 })

local G = { id = "multi_poker", cabinet = "halo", bets = E.BETS.multi_poker, noAuto = true }

G.UNITS = 3

E.games.multi_poker = G

G.RANKS = "23456789TJQKA"
G.SUITS = "SHDC"
G.HANDS = { 3, 5, 10 }
G.DEFAULT = "jacks_or_better"

G.TABLES = {
    jacks_or_better = {
        { id = "royal",            pay = 800, stack = 4 },
        { id = "straight_flush",   pay = 50,  stack = 4 },
        { id = "four",             pay = 25,  stack = 3 },
        { id = "full_house",       pay = 9,   stack = 12 },
        { id = "flush",            pay = 6,   stack = 10 },
        { id = "straight",         pay = 4,   stack = 6 },
        { id = "three",            pay = 3,   stack = 4 },
        { id = "two_pair",         pay = 2,   stack = 3 },
        { id = "jacks",            pay = 1,   stack = 2 },
    },
    double_double_bonus = {
        { id = "royal",            pay = 800, stack = 4 },
        { id = "straight_flush",   pay = 50,  stack = 4 },
        { id = "four_aces_kicker", pay = 400, stack = 3 },
        { id = "four_low_kicker",  pay = 160, stack = 3 },
        { id = "four_aces",        pay = 160, stack = 3 },
        { id = "four_low",         pay = 80,  stack = 3 },
        { id = "four",             pay = 50,  stack = 3 },
        { id = "full_house",       pay = 9,   stack = 12 },
        { id = "flush",            pay = 6,   stack = 10 },
        { id = "straight",         pay = 4,   stack = 7 },
        { id = "three",            pay = 3,   stack = 4 },
        { id = "two_pair",         pay = 1,   stack = 3 },
        { id = "jacks",            pay = 1,   stack = 2 },
    },
    deuces_wild = {
        { id = "natural_royal",    pay = 800, stack = 5 },
        { id = "four_deuces",      pay = 200, stack = 5 },
        { id = "wild_royal",       pay = 25,  stack = 5 },
        { id = "five",             pay = 15,  stack = 5 },
        { id = "straight_flush",   pay = 9,   stack = 5 },
        { id = "four",             pay = 4,   stack = 4 },
        { id = "full_house",       pay = 4,   stack = 7 },
        { id = "flush",            pay = 3,   stack = 6 },
        { id = "straight",         pay = 2,   stack = 5 },
        { id = "three",            pay = 1,   stack = 2 },
    },
}

G.ORDER = { "jacks_or_better", "double_double_bonus", "deuces_wild" }

G.PAY, G.STACK = {}, {}

for id, rows in pairs(G.TABLES) do
    G.PAY[id], G.STACK[id] = {}, {}

    for _, row in ipairs(rows) do
        G.PAY[id][row.id], G.STACK[id][row.id] = row.pay, row.stack
    end
end

G.PACE = { first = 260, gap = 130, clear = 240, settle = 300, fill = 320, fillGap = { [3] = 300, [5] = 220, [10] = 130 } }

G.CELEBRATE = { big = 4000, mega = 6000, epic = 12000 }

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

local function copy(list)
    return table.move(list, 1, #list, 1, {})
end

local function positions(ranks, a, b, extra)
    local out = {}

    for i = 1, 5 do
        if ranks[i] == a or ranks[i] == b or (extra and extra[i]) then out[#out + 1] = i end
    end

    return out
end

local function natural(id, cards)
    local counts, ranks, suit, flush = {}, {}, nil, true

    for i = 1, 5 do
        local r = G.rankOf(cards[i])

        ranks[i] = r
        counts[r] = (counts[r] or 0) + 1

        if suit and cards[i]:sub(2, 2) ~= suit then flush = false end

        suit = suit or cards[i]:sub(2, 2)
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

    local four, three, twos, kicker = nil, nil, {}, nil

    for r, n in pairs(counts) do
        if n == 4 then four = r elseif n == 3 then three = r elseif n == 2 then twos[#twos + 1] = r else kicker = r end
    end

    if four then
        if id == "jacks_or_better" then return "four", positions(ranks, four) end

        if four == 14 then
            if kicker <= 4 then return "four_aces_kicker", ALL end

            return "four_aces", positions(ranks, four)
        end

        if four <= 4 then
            if kicker == 14 or kicker <= 4 then return "four_low_kicker", ALL end

            return "four_low", positions(ranks, four)
        end

        return "four", positions(ranks, four)
    end

    if three and #twos == 1 then return "full_house", ALL end
    if flush then return "flush", ALL end
    if straight then return "straight", ALL end
    if three then return "three", positions(ranks, three) end
    if #twos == 2 then return "two_pair", positions(ranks, twos[1], twos[2]) end
    if #twos == 1 and twos[1] >= 11 then return "jacks", positions(ranks, twos[1]) end

    return nil, {}
end

local function deuces(cards)
    local wild, counts, ranks, isWild = 0, {}, {}, {}
    local suit, flush = nil, true

    for i = 1, 5 do
        local r = G.rankOf(cards[i])

        ranks[i] = r

        if r == 2 then
            wild = wild + 1
            isWild[i] = true
        else
            counts[r] = (counts[r] or 0) + 1

            if suit and cards[i]:sub(2, 2) ~= suit then flush = false end

            suit = suit or cards[i]:sub(2, 2)
        end
    end

    if wild == 4 then return "four_deuces", positions(ranks, 2) end

    local most, at, kinds, lo, hi = 0, nil, 0, 15, 0
    local lowAce = true

    for r = 14, 3, -1 do
        local n = counts[r] or 0

        if n > 0 then
            kinds = kinds + 1
            lo, hi = math.min(lo, r), math.max(hi, r)

            if r ~= 14 and r ~= 3 and r ~= 4 and r ~= 5 then lowAce = false end
        end

        if n > most then most, at = n, r end
    end

    local distinct = kinds == 5 - wild
    local straight = distinct and (hi - lo <= 4 or lowAce)
    local royal = lo >= 10

    if wild == 0 and flush and distinct and royal then return "natural_royal", ALL end
    if wild > 0 and flush and distinct and royal then return "wild_royal", ALL end
    if most + wild >= 5 then return "five", ALL end
    if flush and straight then return "straight_flush", ALL end
    if most + wild >= 4 then return "four", positions(ranks, at, nil, isWild) end

    local pairs2, three = 0, false

    for _, n in pairs(counts) do
        if n == 2 then pairs2 = pairs2 + 1 elseif n == 3 then three = true end
    end

    if (wild == 0 and three and pairs2 == 1) or (wild == 1 and pairs2 == 2) then return "full_house", ALL end
    if flush then return "flush", ALL end
    if straight then return "straight", ALL end
    if most + wild >= 3 then return "three", positions(ranks, at, nil, isWild) end

    return nil, {}
end

function G.evaluate(id, cards)
    if id == "deuces_wild" then return deuces(cards) end

    return natural(id, cards)
end

function G.setup()
end

local function sittingOf(session)
    session = type(session) == "table" and session or {}
    session.mp = session.mp or { hands = 3, stack = false, mults = {} }
    session.mp.mults = session.mp.mults or {}

    return session.mp
end

function G.tableOf(ctx)
    local want = type(ctx.data) == "table" and ctx.data.paytable or nil

    if not G.TABLES[want] then
        local def = casino.games and casino.games.get and casino.games.get(G.id)

        want = def and def.rules and def.rules.paytable
    end

    return G.TABLES[want] and want or G.DEFAULT
end

local function multKey(id, level, hands)
    return ("%s:%d:%d"):format(id, level, hands)
end

local function multsOf(mp, id, level, hands)
    local list = mp.mults[multKey(id, level, hands)] or {}
    local out = {}

    for line = 1, hands do out[line] = list[line] or 1 end

    return out
end

function G.open(session)
    local mp = type(session) == "table" and session.mp or nil
    local hand = mp and mp.hand

    return hand and hand.dealt and hand or nil
end

function G.costOf(session, bet)
    local mp = sittingOf(session)

    return bet * mp.hands * (mp.stack and 2 or 1)
end

function G.touch(session, target)
    local mp = sittingOf(session)

    if G.open(session) then return false end

    if target == "stack" then
        mp.stack = not mp.stack

        if not mp.stack then mp.mults = {} end

        return true
    end

    local n = tonumber(tostring(target):match("^hands(%d+)$"))

    for _, hands in ipairs(G.HANDS) do
        if n == hands and mp.hands ~= hands then
            mp.hands = hands

            return true
        end
    end

    return false
end

function G.hold(session, n)
    local hand = G.open(session)

    n = math.floor(tonumber(n) or 0)

    if not hand or n < 1 or n > 5 then return false end

    hand.held[n] = not hand.held[n]

    return true
end

function G.state(ctx)
    local mp = sittingOf(ctx.session)
    local hand = mp.hand
    local open = hand and hand.dealt
    local id = open and hand.table or G.tableOf(ctx)
    local hands = open and hand.hands or mp.hands
    local stack = (open and hand.stack) or (not open and mp.stack) or false
    local mults = stack and (open and copy(hand.mults) or multsOf(mp, id, ctx.level, hands)) or false
    local finals, names, pays = false, false, false

    if hand and hand.finals then
        finals, names, pays = {}, {}, {}

        for i, cards in ipairs(hand.finals) do
            finals[i] = copy(cards)
            names[i] = hand.names[i] or false
            pays[i] = hand.pays[i] or 0
        end
    end

    return {
        dealt = open == true, hands = hands, stack = stack, paytable = id,
        cards = hand and copy(hand.cards) or false, held = hand and copy(hand.held) or false,
        finals = finals, names = names, pays = pays, mults = mults,
        name = hand and hand.name or false, pay = hand and hand.pay or 0,
    }
end

local function drawn(cards, held, draws)
    local out, k = {}, 0

    for i = 1, 5 do
        if held[i] then
            out[i] = cards[i]
        else
            k = k + 1
            out[i] = draws[k]
        end
    end

    return out
end

local function settle(mp, hand)
    local finals, names, cells, pays, nexts, total = {}, {}, {}, {}, {}, 0

    for line = 1, hand.hands do
        local cards = drawn(hand.cards, hand.held, hand.draws[line])
        local name, at = G.evaluate(hand.table, cards)
        local mult = hand.stack and hand.mults[line] or 1
        local pay = name and G.PAY[hand.table][name] * hand.bet * mult or 0

        finals[line], names[line], cells[line], pays[line] = cards, name, at, pay
        nexts[line] = (hand.stack and name) and G.STACK[hand.table][name] or 1
        total = total + pay
    end

    if hand.stack then mp.mults[multKey(hand.table, hand.level, hand.hands)] = copy(nexts) end

    mp.hand = {
        dealt = false, cards = finals[1], held = copy(hand.held), hands = hand.hands, stack = hand.stack, table = hand.table,
        mults = copy(hand.mults), finals = finals, names = names, pays = pays, name = names[1], pay = total,
    }

    return finals, names, cells, pays, nexts, total
end

function G.finish(session)
    local hand = G.open(session)

    if not hand then return 0 end

    local finals, names, _, _, _, total = settle(session.mp, hand)

    return total, names[1], finals[1], hand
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
    local mp = sittingOf(ctx.session)
    local id = G.tableOf(ctx)
    local hands, stack = mp.hands, mp.stack == true

    round.bet = ctx.bet * hands * (stack and 2 or 1)

    local deck = F.shuffle(ctx.next, G.newDeck())

    local cards = { deck[1], deck[2], deck[3], deck[4], deck[5] }
    local rest = table.move(deck, 6, 52, 1, {})
    local draws = { { rest[1], rest[2], rest[3], rest[4], rest[5] } }

    for line = 2, hands do
        local own = copy(rest)

        for j = 1, 5 do
            local k = F.int(ctx.next, j, #own)

            own[j], own[k] = own[k], own[j]
        end

        draws[line] = { own[1], own[2], own[3], own[4], own[5] }
    end

    local name, at = G.evaluate(id, cards)
    local held = { false, false, false, false, false }

    for _, k in ipairs(at) do held[k] = true end

    local mults = stack and multsOf(mp, id, ctx.level, hands) or false

    mp.hand = {
        dealt = true, cards = cards, held = held, draws = draws, level = ctx.level, bet = ctx.bet,
        hands = hands, stack = stack, table = id, mults = mults or {}, name = name, pay = 0,
    }

    round.deal = true

    tl:add("deal", { hands = hands, stack = stack, mults = mults and copy(mults) or false, paytable = id })
    turn(tl, ALL, cards, 0)
    tl:wait(G.PACE.settle)
    tl:add("hold", { held = copy(held) })
    tl:add("hand", { hand = 1, name = name, cards = at, pay = 0, mult = 1, next = 1, dealt = true })

    return close(tl, round)
end

local function draw(ctx, hand)
    local round, tl = E.round(ctx)
    local mp = sittingOf(ctx.session)

    round.bet = hand.bet * hand.hands * (hand.stack and 2 or 1)
    round.draw = true

    local held = copy(hand.held)
    local mults = hand.stack and copy(hand.mults) or nil
    local finals, names, cells, pays, nexts, total = settle(mp, hand)
    local swap = {}

    for i = 1, 5 do
        if not held[i] then swap[#swap + 1] = i end
    end

    tl:add("draw", { held = held })

    if #swap > 0 then
        tl:wait(G.PACE.clear)
        turn(tl, swap, finals[1], tl.now)
    end

    tl:wait(G.PACE.settle)

    local function result(line)
        tl:add("hand", {
            hand = line, name = names[line], cards = cells[line], pay = pays[line],
            mult = mults and mults[line] or 1, next = nexts[line],
        })
    end

    result(1)

    local gap = G.PACE.fillGap[hand.hands] or 200

    tl:wait(G.PACE.fill - gap)

    for line = 2, hand.hands do
        tl:wait(gap)
        tl:add("stop", { hand = line, cards = copy(finals[line]) })
        result(line)
    end

    tl:wait(G.PACE.settle)

    if total > 0 then
        local hits = {}

        for line = 1, hand.hands do
            if pays[line] > 0 then
                local list = {}

                for i, k in ipairs(cells[line]) do list[i] = { k, line } end

                hits[#hits + 1] = { cells = list, sym = names[line], count = #list, line = line, mult = mults and mults[line] or 1, pay = pays[line] }
            end
        end

        E.win(tl, round, total, "base", hits)
    end

    round.hand = names[1]

    return close(tl, round)
end

function G.play(ctx)
    local hand = G.open(ctx.session)

    if hand then return draw(ctx, hand) end

    return deal(ctx)
end
