casino = casino or {}

local P = casino.phone

local Q = {}
P.maths = Q

local function int(next, lo, hi)
    return lo + math.floor(next() * (hi - lo + 1))
end

Q.KENO_NUMBERS = 40
Q.KENO_DRAWN = 10
Q.KENO_MOST = 10
Q.KENO_RISKS = { "classic", "low", "medium", "high" }

Q.KENO = {
    classic = { { 1 }, { 1, 8 }, { 2, 40 }, { 2, 80 }, { 2, 150 }, { 3, 350 }, { 3, 450 }, { 3, 500 }, { 4, 500 }, { 4, 500 } },
    low     = { { 0, 1.85 }, { 1, 4.5 }, { 1, 14 }, { 1, 30 }, { 1, 50 }, { 2, 100 }, { 2, 200 }, { 2, 300 }, { 2, 400 }, { 3, 500 } },
    medium  = { { 0, 2.75 }, { 1, 11 }, { 2, 60 }, { 3, 150 }, { 3, 350 }, { 3, 500, 1.5 }, { 4, 500 }, { 4, 500, 1.3 }, { 4, 500, 1.3 }, { 5, 500 } },
    high    = { { 1 }, { 2 }, { 3 }, { 4 }, { 4, 500 }, { 4, 500, 1.5 }, { 5, 500 }, { 5, 500 }, { 5, 500, 1.6 }, { 6, 500 } },
}

local function choose(n, r)
    if r < 0 or r > n then return 0 end

    local value = 1

    for i = 0, r - 1 do value = value * (n - i) / (i + 1) end

    return value
end

function Q.kenoOdds(picks)
    local odds = {}
    local all = choose(Q.KENO_NUMBERS, Q.KENO_DRAWN)

    for hits = 0, picks do
        odds[hits + 1] = choose(picks, hits) * choose(Q.KENO_NUMBERS - picks, Q.KENO_DRAWN - hits) / all
    end

    return odds
end

local kenoMade = {}

function Q.kenoPays(risk, picks, edge)
    local key = ("%s:%d:%.6f"):format(risk, picks, edge)

    if kenoMade[key] then return kenoMade[key] end

    local plan = Q.KENO[risk][picks]
    local from, top, curve = plan[1], plan[2], plan[3] or 1
    local odds = Q.kenoOdds(picks)
    local want = 1 - edge

    local function shape(base)
        local pays = {}

        for hits = 0, picks do
            if hits < from then
                pays[hits + 1] = 0
            elseif from == picks then
                pays[hits + 1] = base
            elseif hits == picks then
                pays[hits + 1] = top
            else
                pays[hits + 1] = base * (top / base) ^ (((hits - from) / (picks - from)) ^ curve)
            end
        end

        return pays
    end

    local function back(base)
        local sum = 0

        for index, x in ipairs(shape(base)) do sum = sum + x * odds[index] end

        return sum
    end

    local pays

    if from == picks then
        pays = shape(want / odds[picks + 1])
    else
        local lo, hi = 0, top

        for _ = 1, 100 do
            local mid = (lo + hi) / 2

            if back(mid) < want then lo = mid else hi = mid end
        end

        pays = shape(hi)
    end

    kenoMade[key] = pays

    return pays
end

function Q.kenoDraw(next)
    local pool = {}

    for n = 1, Q.KENO_NUMBERS do pool[n] = n end

    for i = 1, Q.KENO_DRAWN do
        local j = int(next, i, Q.KENO_NUMBERS)

        pool[i], pool[j] = pool[j], pool[i]
    end

    return table.move(pool, 1, Q.KENO_DRAWN, 1, {})
end

function Q.kenoPicks(list)
    if type(list) ~= "table" then return nil end

    local count = #list

    if count < 1 or count > Q.KENO_MOST then return nil end

    local seen, picks = {}, {}

    for i = 1, count do
        local n = P.whole(list[i], 1, Q.KENO_NUMBERS)

        if not n or seen[n] then return nil end

        seen[n] = true
        picks[i] = n
    end

    for key in pairs(list) do
        if type(key) ~= "number" or key < 1 or key > count or key % 1 ~= 0 then return nil end
    end

    table.sort(picks)

    return picks
end

function Q.kenoHits(picks, drawn)
    local mine, hits = {}, {}

    for _, n in ipairs(picks) do mine[n] = true end

    for index, n in ipairs(drawn) do
        if mine[n] then hits[#hits + 1] = index end
    end

    return hits, #hits
end

Q.WHEEL_COUNTS = { 10, 20, 30, 40, 50 }
Q.WHEEL_RISKS = { "low", "medium", "high" }

Q.WHEEL = {
    low = {
        [10] = { { 0, 2 }, { true, 7 }, { 1.5, 1 } },
        [20] = { { 0, 4 }, { true, 14 }, { 1.5, 2 } },
        [30] = { { 0, 6 }, { true, 21 }, { 1.5, 3 } },
        [40] = { { 0, 8 }, { true, 28 }, { 1.5, 4 } },
        [50] = { { 0, 10 }, { true, 35 }, { 1.5, 5 } },
    },
    medium = {
        [10] = { { 0, 5 }, { true, 3 }, { 2, 1 }, { 3, 1 } },
        [20] = { { 0, 10 }, { true, 6 }, { 2, 3 }, { 4, 1 } },
        [30] = { { 0, 15 }, { true, 9 }, { 2, 4 }, { 3, 1 }, { 4, 1 } },
        [40] = { { 0, 20 }, { true, 12 }, { 2, 5 }, { 3, 2 }, { 4, 1 } },
        [50] = { { 0, 25 }, { true, 15 }, { 2, 7 }, { 3, 2 }, { 5, 1 } },
    },
    high = {
        [10] = { { 0, 9 }, { true, 1 } },
        [20] = { { 0, 19 }, { true, 1 } },
        [30] = { { 0, 29 }, { true, 1 } },
        [40] = { { 0, 39 }, { true, 1 } },
        [50] = { { 0, 49 }, { true, 1 } },
    },
}

local wheelMade = {}

function Q.wheelLayout(risk, count, edge)
    local key = ("%s:%d:%.6f"):format(risk, count, edge)

    if wheelMade[key] then return wheelMade[key] end

    local classes = Q.WHEEL[risk][count]
    local fixed, solved = 0, 0

    for _, class in ipairs(classes) do
        if class[1] == true then solved = class[2] else fixed = fixed + class[1] * class[2] end
    end

    local values = {}

    for index, class in ipairs(classes) do
        values[index] = class[1] == true and (count * (1 - edge) - fixed) / solved or class[1]
    end

    local function spread(counts, places, prefer)
        local placed, order = {}, {}

        for index = 1, #counts do placed[index] = 0 end

        for at = 1, places do
            local best, behind

            for index, wanted in ipairs(counts) do
                local short = wanted * at / places - placed[index]

                if placed[index] < wanted and (not best or short > behind + 1e-9 or (math.abs(short - behind) <= 1e-9 and prefer(index, best))) then
                    best, behind = index, short
                end
            end

            placed[best] = placed[best] + 1
            order[at] = best
        end

        return order
    end

    local blanks, paying, payCounts = 0, {}, {}

    for index, class in ipairs(classes) do
        if values[index] == 0 then
            blanks = blanks + class[2]
        else
            paying[#paying + 1] = index
            payCounts[#payCounts + 1] = class[2]
        end
    end

    local sides = spread({ count - blanks, blanks }, count, function(index) return index == 1 end)
    local pays = spread(payCounts, count - blanks, function(index, best) return values[paying[index]] > values[paying[best]] end)
    local layout, taken = {}, 0

    for at, side in ipairs(sides) do
        if side == 1 then
            taken = taken + 1
            layout[at] = values[paying[pays[taken]]]
        else
            layout[at] = 0
        end
    end

    wheelMade[key] = layout

    return layout
end

function Q.wheelSpin(next, count)
    return int(next, 1, count)
end

Q.FLIP_SIDES = { "heads", "tails" }

function Q.flipCoin(next)
    return next() < 0.5 and "heads" or "tails"
end

function Q.flipPay(steps, edge)
    if steps <= 0 then return 1.0 end

    return (1 - edge) * 2 ^ steps
end

Q.GEM_COLOURS = 7
Q.GEMS = 5
Q.GEM_PATTERNS = { "none", "pair", "two", "three", "full", "four", "five" }

Q.GEM_WAYS = { none = 2520, pair = 8400, two = 3150, three = 2100, full = 420, four = 210, five = 7 }
Q.GEM_PAYS = { none = 0, pair = 0.1, two = true, three = 3, full = 4, four = 6, five = 50 }

function Q.gemPays(edge)
    local all = Q.GEM_COLOURS ^ Q.GEMS
    local fixed = 0

    for pattern, x in pairs(Q.GEM_PAYS) do
        if x ~= true then fixed = fixed + x * Q.GEM_WAYS[pattern] / all end
    end

    local pays = {}

    for pattern, x in pairs(Q.GEM_PAYS) do pays[pattern] = x end

    pays.two = ((1 - edge) - fixed) / (Q.GEM_WAYS.two / all)

    return pays
end

function Q.gemDraw(next)
    local gems = {}

    for i = 1, Q.GEMS do gems[i] = int(next, 1, Q.GEM_COLOURS) end

    return gems
end

function Q.gemPattern(gems)
    local counts = {}

    for _, gem in ipairs(gems) do counts[gem] = (counts[gem] or 0) + 1 end

    local sizes = {}

    for _, count in pairs(counts) do sizes[#sizes + 1] = count end

    table.sort(sizes, function(a, b) return a > b end)
    if sizes[1] == 5 then return "five" end
    if sizes[1] == 4 then return "four" end
    if sizes[1] == 3 then return sizes[2] == 2 and "full" or "three" end
    if sizes[1] == 2 then return sizes[2] == 2 and "two" or "pair" end

    return "none"
end

Q.ROULETTE_EDGE = 1 / 37
Q.ROULETTE_WHEEL = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }
Q.ROULETTE_REDS = { 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }

local red = {}

for _, n in ipairs(Q.ROULETTE_REDS) do red[n] = true end

Q.ROULETTE_BETS = {
    n = { back = 36, least = 0, most = 36 },
    dozen = { back = 3, least = 1, most = 3 },
    column = { back = 3, least = 1, most = 3 },
    red = { back = 2 }, black = { back = 2 }, odd = { back = 2 }, even = { back = 2 }, low = { back = 2 }, high = { back = 2 },
}

Q.ROULETTE_SPOTS = 49

function Q.rouletteSpin(next)
    return int(next, 0, 36)
end

function Q.rouletteWins(kind, v, pocket)
    if kind == "n" then return pocket == v end
    if pocket == 0 then return false end
    if kind == "red" then return red[pocket] == true end
    if kind == "black" then return red[pocket] ~= true end
    if kind == "odd" then return pocket % 2 == 1 end
    if kind == "even" then return pocket % 2 == 0 end
    if kind == "low" then return pocket <= 18 end
    if kind == "high" then return pocket >= 19 end
    if kind == "dozen" then return math.ceil(pocket / 12) == v end
    if kind == "column" then return (pocket - 1) % 3 + 1 == v end

    return false
end

function Q.rouletteBets(list, most)
    if type(list) ~= "table" then return nil end

    local count = #list

    if count < 1 or count > Q.ROULETTE_SPOTS then return nil end

    for key in pairs(list) do
        if type(key) ~= "number" or key < 1 or key > count or key % 1 ~= 0 then return nil end
    end

    local spots, order, total = {}, {}, 0

    for i = 1, count do
        local bet = list[i]

        if type(bet) ~= "table" then return nil end

        local rule = type(bet.k) == "string" and Q.ROULETTE_BETS[bet.k]

        if not rule then return nil end

        local v = 0

        if rule.least then
            v = P.whole(bet.v, rule.least, rule.most)

            if not v then return nil end
        elseif bet.v ~= nil then
            return nil
        end

        local amount = P.whole(bet.a, 1, most)

        if not amount then return nil end

        local key = bet.k .. ":" .. v

        if spots[key] then
            spots[key].a = spots[key].a + amount
        else
            spots[key] = { k = bet.k, v = rule.least and v or nil, a = amount }
            order[#order + 1] = spots[key]
        end

        total = total + amount

        if total > most then return nil end
    end

    return order, total
end

function Q.roulettePay(bets, pocket)
    local paid, won = 0, {}

    for index, bet in ipairs(bets) do
        if Q.rouletteWins(bet.k, bet.v or 0, pocket) then
            paid = paid + bet.a * Q.ROULETTE_BETS[bet.k].back
            won[#won + 1] = index
        end
    end

    return paid, won
end

Q.BJ_DECKS = 6
Q.BJ_CARDS = 52 * Q.BJ_DECKS

Q.BJ_EDGE = 0.0043

function Q.cardOf(card)
    return { rank = (card - 1) % 13 + 1, suit = math.floor((card - 1) / 13) + 1 }
end

local function value(card)
    local rank = (card - 1) % 13 + 1

    return rank == 1 and 11 or math.min(10, rank)
end

function Q.bjTotal(cards)
    local total, soft = 0, 0

    for _, card in ipairs(cards) do
        local v = value(card)

        total = total + v

        if v == 11 then soft = soft + 1 end
    end

    while total > 21 and soft > 0 do
        total = total - 10
        soft = soft - 1
    end

    return total, soft > 0
end

function Q.bjNew(next)
    return { next = next, shoe = {}, at = 0, hands = {}, dealer = {}, active = 1 }
end

function Q.bjCard(state)
    local shoe = state.shoe

    state.at = state.at + 1

    local i = state.at
    local j = int(state.next, i, Q.BJ_CARDS)

    shoe[i], shoe[j] = shoe[j] or j, shoe[i] or i

    return (shoe[i] - 1) % 52 + 1
end

local function natural(cards)
    return #cards == 2 and Q.bjTotal(cards) == 21
end

function Q.bjDeal(state, bet)
    local hand = { cards = {}, bet = bet }

    state.hands = { hand }
    state.active = 1
    state.dealer = {}

    hand.cards[1] = Q.bjCard(state)
    state.dealer[1] = Q.bjCard(state)
    hand.cards[2] = Q.bjCard(state)
    state.dealer[2] = Q.bjCard(state)

    if natural(hand.cards) or natural(state.dealer) then
        hand.done = true
        state.over = true

        return true
    end

    return false
end

function Q.bjHand(state)
    return not state.over and state.hands[state.active] or nil
end

function Q.bjCan(state)
    local hand = Q.bjHand(state)

    if not hand then return {} end

    local two = #hand.cards == 2

    return {
        hit = true,
        stand = true,
        double = two and not hand.aces,
        split = two and #state.hands == 1 and value(hand.cards[1]) == value(hand.cards[2]),
    }
end

local function nextHand(state)
    while true do
        local hand = state.hands[state.active]

        if hand and not hand.done then
            if #hand.cards == 1 then hand.cards[2] = Q.bjCard(state) end

            if Q.bjTotal(hand.cards) >= 21 or hand.aces then
                hand.done = true
            else
                return
            end
        end

        if state.active >= #state.hands then
            state.over = true

            return
        end

        state.active = state.active + 1
    end
end

function Q.bjHit(state)
    local hand = Q.bjHand(state)

    hand.cards[#hand.cards + 1] = Q.bjCard(state)

    local total = Q.bjTotal(hand.cards)

    if total >= 21 then
        hand.done = true
        hand.bust = total > 21

        nextHand(state)
    end
end

function Q.bjStand(state)
    Q.bjHand(state).done = true

    nextHand(state)
end

function Q.bjDouble(state)
    local hand = Q.bjHand(state)

    hand.bet = hand.bet * 2
    hand.doubled = true
    hand.cards[#hand.cards + 1] = Q.bjCard(state)
    hand.done = true
    hand.bust = Q.bjTotal(hand.cards) > 21

    nextHand(state)
end

function Q.bjSplit(state)
    local hand = Q.bjHand(state)
    local aces = (hand.cards[1] - 1) % 13 == 0
    local second = { cards = { hand.cards[2] }, bet = hand.bet, split = true, aces = aces }

    hand.cards = { hand.cards[1] }
    hand.split, hand.aces = true, aces

    state.hands[2] = second

    hand.cards[2] = Q.bjCard(state)

    if aces then
        second.cards[2] = Q.bjCard(state)
        hand.done, second.done = true, true
    elseif Q.bjTotal(hand.cards) >= 21 then
        hand.done = true
    end

    nextHand(state)
end

function Q.bjStandAll(state)
    while not state.over do
        local hand = Q.bjHand(state)

        if #hand.cards < 2 then hand.cards[2] = Q.bjCard(state) end

        hand.done = true

        nextHand(state)
    end
end

function Q.bjDealerPlays(state)
    local live = false

    for _, hand in ipairs(state.hands) do
        if not hand.bust then live = true end
    end

    if not live or natural(state.dealer) or natural(state.hands[1].cards) and #state.hands == 1 then return end

    while Q.bjTotal(state.dealer) < 17 do
        state.dealer[#state.dealer + 1] = Q.bjCard(state)
    end
end

function Q.bjSettle(state)
    local dealer = Q.bjTotal(state.dealer)
    local dealerNatural = natural(state.dealer)
    local paid = 0

    for _, hand in ipairs(state.hands) do
        local total = Q.bjTotal(hand.cards)
        local mine = #state.hands == 1 and natural(hand.cards)

        if mine and dealerNatural then
            hand.result, hand.paid = "push", hand.bet
        elseif mine then
            hand.result, hand.paid = "blackjack", math.floor(hand.bet * 2.5)
        elseif dealerNatural then
            hand.result, hand.paid = "lose", 0
        elseif total > 21 then
            hand.result, hand.paid = "bust", 0
        elseif dealer > 21 or total > dealer then
            hand.result, hand.paid = "win", hand.bet * 2
        elseif total == dealer then
            hand.result, hand.paid = "push", hand.bet
        else
            hand.result, hand.paid = "lose", 0
        end

        paid = paid + hand.paid
    end

    return paid
end
