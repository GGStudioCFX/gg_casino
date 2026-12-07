casino = casino or {}

casino.cards = casino.cards or {}

local C = casino.cards

C.variants = C.variants or {}

local V = C.variants
local BJ = C.blackjack
local BAC = C.baccarat

V.MODES = {
    standard  = {},
    free_bet  = { soft17 = "hit", blackjack = 1.5, double = "any", split = 4, resplit_aces = true, dealer22 = "push", free_double = true, free_split = true },
    switch    = { soft17 = "hit", blackjack = 1.0, double = "any", split = 4, dealer22 = "push", switch = true },
    spanish21 = {
        soft17 = "stand", blackjack = 1.5, double = "any", double_cards = "any", split = 4, resplit_aces = true,
        split_aces_draw = true, surrender = "late", rescue = true, bonuses = true, player21 = true, natural_wins = true, skip = "T",
    },
}

function V.rules(rules)
    rules = rules or {}

    local out = {}

    for key, value in pairs(V.MODES[rules.mode or "standard"] or {}) do out[key] = value end
    for key, value in pairs(rules) do out[key] = value end

    return out
end

function V.canDouble(hand, rules)
    if hand.doubled or hand.rescued or hand.surrendered then return false end
    if hand.aces and not rules.split_aces_draw then return false end
    if #hand.cards < 2 or (#hand.cards > 2 and rules.double_cards ~= "any") then return false end
    if rules.double == "any" then return true end

    local total = BJ.total(hand.cards)

    return total >= 9 and total <= 11
end

function V.canSplit(hand, hands, rules)
    if #hand.cards ~= 2 or hand.doubled then return false end
    if hand.aces and not rules.resplit_aces then return false end

    return BJ.value(hand.cards[1]) == BJ.value(hand.cards[2]) and hands < (rules.split or 3)
end

function V.canSurrender(hand, hands, rules)
    return rules.surrender == "late" and hands == 1 and #hand.cards == 2 and not hand.split and not hand.doubled
end

function V.freeDouble(hand, rules)
    if not rules.free_double or #hand.cards ~= 2 then return false end

    local total, soft = BJ.total(hand.cards)

    return not soft and total >= 9 and total <= 11
end

function V.freeSplit(hand, rules)
    return rules.free_split == true and BJ.value(hand.cards[1]) ~= 10
end

function V.options(hand, hands, rules)
    local can = { hit = true, stand = true }

    if V.canDouble(hand, rules) then can.double = true end
    if V.canSplit(hand, hands, rules) then can.split = true end
    if V.canSurrender(hand, hands, rules) then can.surrender = true end

    if hand.aces and not rules.split_aces_draw then
        can = { stand = true, split = can.split }
    end

    return can
end

V.SPANISH = { five = 1.5, six = 2, seven = 3, mixed = 1.5, suited = 2, spades = 3 }

function V.bonus21(cards)
    local pays = 1
    local n = #cards

    if n == 5 then pays = math.max(pays, V.SPANISH.five) end
    if n == 6 then pays = math.max(pays, V.SPANISH.six) end
    if n >= 7 then pays = math.max(pays, V.SPANISH.seven) end

    if n == 3 then
        local ranks = {}

        for _, card in ipairs(cards) do ranks[#ranks + 1] = C.rank(card) end

        table.sort(ranks)

        local kind = (ranks[1] == 6 and ranks[2] == 7 and ranks[3] == 8) or (ranks[1] == 7 and ranks[2] == 7 and ranks[3] == 7)

        if kind then
            local suit = C.suit(cards[1])
            local one = C.suit(cards[2]) == suit and C.suit(cards[3]) == suit

            pays = math.max(pays, one and (suit == "S" and V.SPANISH.spades or V.SPANISH.suited) or V.SPANISH.mixed)
        end
    end

    return pays
end

function V.factor(hand, dealer, rules)
    if hand.surrendered or hand.rescued then return 0.5 end

    local mine = BJ.total(hand.cards)

    if mine > 21 then return 0 end

    local natural = BJ.natural(hand.cards, hand.split or hand.switched)
    local theirs = BJ.natural(dealer, false)
    local rate = rules.blackjack or 1.5

    if natural then
        if theirs and not rules.natural_wins then return 1 end

        return 1 + rate
    end

    if theirs then return 0 end

    local total = BJ.total(dealer)

    local function won()
        if rules.bonuses and mine == 21 and not hand.doubled then return 1 + V.bonus21(hand.cards) end

        return 2
    end

    if total > 21 then
        if total == 22 and rules.dealer22 == "push" then return 1 end

        return won()
    end

    if mine > total or (rules.player21 and mine == 21) then return won() end

    return mine == total and 1 or 0
end

function V.back(hand, dealer, rules)
    local exact = hand.stake * V.factor(hand, dealer, rules) - (hand.free or 0)

    if exact <= 0 then return 0, 0 end

    local whole = math.floor(exact + 1e-7)

    return whole, math.max(0, exact - whole)
end

V.PAIRS = { perfect = 25, colour = 12, mixed = 6 }

function V.pairLine(a, b)
    if C.rank(a) ~= C.rank(b) then return nil end
    if C.suit(a) == C.suit(b) then return "perfect" end
    if C.red(a) == C.red(b) then return "colour" end

    return "mixed"
end

V.PLUS3 = { suited_trips = 9, straight_flush = 9, trips = 9, straight = 9, flush = 9 }

function V.plus3Line(a, b, c)
    local ranks = { C.rank(a), C.rank(b), C.rank(c) }
    local flush = C.suit(a) == C.suit(b) and C.suit(b) == C.suit(c)

    if ranks[1] == ranks[2] and ranks[2] == ranks[3] then return flush and "suited_trips" or "trips" end

    table.sort(ranks)

    local straight = (ranks[3] - ranks[1] == 2 and ranks[1] ~= ranks[2] and ranks[2] ~= ranks[3])
        or (ranks[1] == 2 and ranks[2] == 3 and ranks[3] == 14)

    if straight and flush then return "straight_flush" end
    if straight then return "straight" end
    if flush then return "flush" end

    return nil
end

V.BUSTER = { [3] = 2, [4] = 2, [5] = 4, [6] = 12, [7] = 50, [8] = 250 }

function V.busterPays(dealer)
    if (BJ.total(dealer)) <= 21 then return nil end

    return V.BUSTER[math.min(#dealer, 8)]
end

function V.sideBack(spot, stake, cards)
    local pays, line = nil, nil

    if spot == "pairs" then
        line = V.pairLine(cards[1], cards[2])
        pays = line and V.PAIRS[line]
    elseif spot == "plus3" then
        line = V.plus3Line(cards[1], cards[2], cards[3])
        pays = line and V.PLUS3[line]
    elseif spot == "buster" then
        pays = V.busterPays(cards)
        line = pays and tostring(math.min(#cards, 8)) or nil
    end

    return pays and stake * (pays + 1) or 0, line or false
end

function V.round(draw, rules, decide, opt)
    rules = V.rules(rules)
    opt = opt or {}

    local stake = opt.stake or 100
    local count = rules.switch and 2 or 1
    local hands, dealer = {}, {}
    local staked = stake * count

    for h = 1, count do hands[h] = { cards = {}, stake = stake, free = 0 } end

    for pass = 1, 2 do
        for h = 1, count do hands[h].cards[pass] = draw() end

        dealer[pass] = draw()
    end

    local sideBack, sideLine = {}, {}

    for spot, amount in pairs(opt.sides or {}) do
        staked = staked + amount

        if spot ~= "buster" then
            local cards = spot == "pairs" and { hands[1].cards[1], hands[1].cards[2] } or { hands[1].cards[1], hands[1].cards[2], dealer[1] }

            sideBack[spot], sideLine[spot] = V.sideBack(spot, amount, cards)
        end
    end

    local natural = BJ.peeks(dealer[1]) and BJ.natural(dealer, false)

    if not natural then
        if rules.switch and decide({ what = "switch", hands = hands, up = dealer[1] }) == "switch" then
            hands[1].cards[2], hands[2].cards[2] = hands[2].cards[2], hands[1].cards[2]
            hands[1].switched, hands[2].switched = true, true
        end

        local h = 1

        while h <= #hands do
            local hand = hands[h]

            while true do
                if (BJ.total(hand.cards)) >= 21 or hand.doubled then break end

                local can = V.options(hand, #hands, rules)

                if hand.aces and not can.split then break end

                local choice = decide({ what = "play", hand = hand, hands = hands, up = dealer[1], can = can, h = h })

                if not can[choice] then choice = "stand" end

                if choice == "stand" then break end

                if choice == "surrender" then
                    hand.surrendered = true

                    break
                end

                if choice == "hit" then
                    hand.cards[#hand.cards + 1] = draw()
                elseif choice == "double" then
                    if V.freeDouble(hand, rules) then
                        hand.free = hand.free + hand.stake
                    else
                        staked = staked + hand.stake
                    end

                    hand.stake, hand.doubled = hand.stake * 2, true
                    hand.cards[#hand.cards + 1] = draw()

                    if rules.rescue and (BJ.total(hand.cards)) <= 21 and decide({ what = "rescue", hand = hand, up = dealer[1] }) == "rescue" then hand.rescued = true end
                else
                    local aces = BJ.value(hand.cards[1]) == 1 and not rules.split_aces_draw
                    local into = { cards = { hand.cards[2] }, stake = hand.stake, free = 0, split = true, aces = aces }

                    if V.freeSplit(hand, rules) then
                        into.free = into.stake
                    else
                        staked = staked + into.stake
                    end

                    hand.cards[2] = nil
                    hand.split, hand.aces = true, aces
                    hands[#hands + 1] = into
                    hand.cards[#hand.cards + 1] = draw()
                end
            end

            h = h + 1

            if hands[h] and #hands[h].cards == 1 then hands[h].cards[2] = draw() end
        end
    end

    local live = false

    for _, hand in ipairs(hands) do
        if not natural and not hand.surrendered and not hand.rescued and (BJ.total(hand.cards)) <= 21 and not BJ.natural(hand.cards, hand.split or hand.switched) then live = true end
    end

    if (opt.sides or {}).buster then live = true end
    if not natural and live then
        while BJ.dealerDraws(dealer, rules.soft17) do dealer[#dealer + 1] = draw() end
    end

    local back = 0

    for _, hand in ipairs(hands) do
        hand.back = V.back(hand, dealer, rules)
        back = back + hand.back
    end

    for spot, amount in pairs(opt.sides or {}) do
        if spot == "buster" then sideBack[spot], sideLine[spot] = V.sideBack("buster", amount, dealer) end

        back = back + (sideBack[spot] or 0)
    end

    return { staked = staked, back = back, hands = hands, dealer = dealer, sides = sideBack, lines = sideLine }
end

V.DRAGON7, V.PANDA8 = 40, 25

V.BANKER_PAIR = 11

V.DRAGON = { [9] = 30, [8] = 10, [7] = 6, [6] = 4, [5] = 2, [4] = 1 }

local function dragon(stake, mine, theirs)
    local m, t = BAC.total(mine), BAC.total(theirs)

    if m == t then return (BAC.natural(mine) or BAC.natural(theirs)) and stake or 0 end
    if m < t then return 0 end
    if BAC.natural(mine) then return stake * 2 end

    local pays = V.DRAGON[m - t]

    return pays and stake * (pays + 1) or 0
end

local classic = BAC.pays

function BAC.pays(spot, stake, player, banker, rules)
    local p, b = BAC.total(player), BAC.total(banker)
    local ez = rules and rules.mode == "ez"

    if spot == "banker" and ez then
        if b < p then return 0 end
        if b == p then return stake end
        if #banker == 3 and b == 7 then return stake end

        return stake * 2
    end

    if spot == "dragon7" then return (#banker == 3 and b == 7 and b > p) and stake * (V.DRAGON7 + 1) or 0 end
    if spot == "panda8" then return (#player == 3 and p == 8 and p > b) and stake * (V.PANDA8 + 1) or 0 end
    if spot == "banker_pair" then return C.rank(banker[1]) == C.rank(banker[2]) and stake * (V.BANKER_PAIR + 1) or 0 end

    if spot == "dragon_player" then return dragon(stake, player, banker) end
    if spot == "dragon_banker" then return dragon(stake, banker, player) end

    return classic(spot, stake, player, banker, rules)
end

V.DT = { tie = 8, suited_tie = 50 }

function V.dtRank(card)
    local rank = C.rank(card)

    return rank == 14 and 1 or rank
end

V.WAR = { tie = 10, burn = 3 }

function V.warTie(mine, theirs)
    return C.rank(mine) == C.rank(theirs)
end

function V.warFirst(stake, mine, theirs)
    local a, b = C.rank(mine), C.rank(theirs)

    if a == b then return nil end

    return a > b and stake * 2 or 0
end

function V.warSecond(stake, mine, theirs)
    return C.rank(mine) >= C.rank(theirs) and stake * 3 or 0
end

function V.warSurrender(stake)
    return math.floor(stake / 2)
end

function V.warTieBack(stake, mine, theirs)
    return V.warTie(mine, theirs) and stake * (V.WAR.tie + 1) or 0
end

local SIDES_BJ = { "ember", "pairs", "plus3", "buster" }

for _, kind in ipairs({ "blackjack" }) do
    C.BETS[kind] = { "main" }

    for _, spot in ipairs(SIDES_BJ) do C.BETS[kind][#C.BETS[kind] + 1] = spot end
end

C.BETS.baccarat = { "player", "banker", "tie", "pairs" }

V.FAMILY = {
    blackjack = "blackjack",
    baccarat = "baccarat",
}

V.SIDE_ROW = {
    blackjack = "felt_side_blackjack",
}

function V.family(kind)
    return V.FAMILY[kind] or kind
end

V.BJ_SIDES = { pairs = true, plus3 = true, buster = true }

V.SWITCH = { pairs = true, plus3 = true, buster = true, banker_pair = true, dragon_player = true, dragon_banker = true }

V.SIDE_FELTS = { gg_cas_table_blackjack_plus = true }

local PLAIN_OFF = { ember = true, pairs = true, plus3 = true, buster = true }

V.PAIRS_SWITCHED = { blackjack = true, baccarat = true }

function V.sideOn(spot, kind, model)
    if kind == "blackjack" and model and PLAIN_OFF[spot] and not V.SIDE_FELTS[model] then return false end
    if not V.SWITCH[spot] then return true end
    if V.BJ_SIDES[spot] and kind and not (spot == "pairs" and V.PAIRS_SWITCHED[V.family(kind)]) and V.family(kind) ~= "blackjack" then return true end

    return casino.games.sideBets()
end
