casino = casino or {}

casino.cards = casino.cards or {}

local C = casino.cards

local RANKS = "23456789TJQKA"
local SUITS = "CDHS"

function C.rank(card)
    local at = type(card) == "string" and #card == 2 and RANKS:find(card:sub(1, 1), 1, true)

    return at and at + 1 or nil
end

function C.suit(card)
    return card:sub(2, 2)
end

function C.isCard(card)
    return C.rank(card) ~= nil and SUITS:find(card:sub(2, 2), 1, true) ~= nil
end

function C.red(card)
    local suit = card:sub(2, 2)

    return suit == "D" or suit == "H"
end

function C.deck(decks, skip)
    local cards = {}

    for _ = 1, math.max(1, math.floor(tonumber(decks) or 1)) do
        for s = 1, 4 do
            for r = 1, 13 do
                if not (skip and skip:find(RANKS:sub(r, r), 1, true)) then cards[#cards + 1] = RANKS:sub(r, r) .. SUITS:sub(s, s) end
            end
        end
    end

    return cards
end

local MODEL_SUITS = { C = "club", D = "dia", H = "hrt", S = "spd" }
local MODEL_RANKS = {
    ["2"] = "02", ["3"] = "03", ["4"] = "04", ["5"] = "05", ["6"] = "06", ["7"] = "07", ["8"] = "08", ["9"] = "09",
    T = "10", J = "jack", Q = "queen", K = "king", A = "ace",
}

function C.model(card)
    if not C.isCard(card) then return C.BACK end

    return ("vw_prop_cas_card_%s_%s"):format(MODEL_SUITS[card:sub(2, 2)], MODEL_RANKS[card:sub(1, 1)])
end

C.BACK = "vw_prop_cas_card_spd_ace"

C.CLIPS = {
    deal_card_player_01           = { 4.00, 0.083, 0.325, 0.333, 0.475, 0.625 },
    deal_card_player_02           = { 3.67, 0.091, 0.355, 0.364, 0.500, 0.636 },
    deal_card_player_03           = { 3.50, 0.095, 0.371, 0.381, 0.524, 0.648 },
    deal_card_player_04           = { 3.17, 0.105, 0.400, 0.411, 0.589, 0.737 },
    deal_card_self                = { 3.67, 0.091, 0.345, 0.355, 0.455, 0.591 },
    deal_card_self_second_card    = { 3.67, 0.091, 0.336, 0.345, 0.455, 0.591 },
    hit_card_player_01            = { 3.33, 0.100, 0.350, 0.360, 0.470, 0.650 },
    hit_card_player_02            = { 3.33, 0.100, 0.360, 0.370, 0.470, 0.650 },
    hit_card_player_03            = { 3.33, 0.100, 0.380, 0.390, 0.520, 0.660 },
    hit_card_player_04            = { 3.33, 0.100, 0.380, 0.390, 0.520, 0.660 },
    hit_second_card_player_01     = { 3.67, 0.091, 0.336, 0.345, 0.464, 0.600 },
    hit_second_card_player_02     = { 3.33, 0.100, 0.370, 0.380, 0.490, 0.600 },
    hit_second_card_player_03     = { 3.33, 0.100, 0.390, 0.400, 0.510, 0.660 },
    hit_second_card_player_04     = { 3.33, 0.100, 0.350, 0.360, 0.490, 0.620 },
    split_card_player_01          = { 2.70, 0.198, 0.284, 0.296, 0.457, 0.679 },
    split_card_player_02          = { 3.33, 0.190, 0.260, 0.270, 0.410, 0.550 },
    split_card_player_03          = { 3.33, 0.190, 0.250, 0.260, 0.370, 0.550 },
    split_card_player_04          = { 3.33, 0.210, 0.260, 0.270, 0.390, 0.550 },
    check_card                    = { 3.67, 0.200, 0.373, 0.382, 0.527, 0.636 },
    check_and_turn_card           = { 4.00, 0.142, 0.417, 0.425, 0.567, 0.708 },
    turn_card                     = { 3.67, 0.200, 0.318, 0.327, 0.500, 0.655 },
    retrieve_cards_player_01      = { 3.33, 0.140, 0.470, 0.480, 0.540, 0.650 },
    retrieve_cards_player_02      = { 3.33, 0.160, 0.430, 0.440, 0.550, 0.660 },
    retrieve_cards_player_03      = { 3.33, 0.200, 0.450, 0.460, 0.570, 0.670 },
    retrieve_cards_player_04      = { 3.67, 0.209, 0.364, 0.373, 0.527, 0.636 },
    retrieve_own_cards_and_remove = { 3.33, 0.150, 0.390, 0.400, 0.510, 0.650 },
}

C.FEMALE_CLIPS = {
    deal_card_player_01           = { 4.00, 0.083, 0.325, 0.333, 0.467, 0.625 },
    deal_card_player_02           = { 3.67, 0.091, 0.355, 0.364, 0.491, 0.682 },
    deal_card_player_03           = { 3.50, 0.095, 0.371, 0.381, 0.514, 0.667 },
    deal_card_player_04           = { 3.17, 0.105, 0.400, 0.411, 0.589, 0.758 },
    deal_card_self                = { 3.67, 0.091, 0.345, 0.355, 0.445, 0.636 },
    deal_card_self_second_card    = { 3.67, 0.091, 0.345, 0.355, 0.455, 0.636 },
    hit_card_player_01            = { 3.33, 0.100, 0.350, 0.360, 0.510, 0.700 },
    hit_card_player_02            = { 3.33, 0.100, 0.350, 0.360, 0.500, 0.700 },
    hit_card_player_03            = { 3.33, 0.100, 0.380, 0.390, 0.530, 0.650 },
    hit_card_player_04            = { 3.33, 0.100, 0.380, 0.390, 0.530, 0.700 },
    hit_second_card_player_01     = { 3.67, 0.091, 0.345, 0.355, 0.482, 0.636 },
    hit_second_card_player_02     = { 3.33, 0.100, 0.380, 0.390, 0.530, 0.700 },
    hit_second_card_player_03     = { 3.33, 0.100, 0.400, 0.410, 0.540, 0.700 },
    hit_second_card_player_04     = { 3.33, 0.100, 0.360, 0.370, 0.520, 0.650 },
    split_card_player_01          = { 2.70, 0.198, 0.296, 0.309, 0.457, 0.591 },
    split_card_player_02          = { 3.33, 0.190, 0.270, 0.280, 0.370, 0.490 },
    split_card_player_03          = { 3.33, 0.190, 0.260, 0.270, 0.350, 0.520 },
    split_card_player_04          = { 3.33, 0.210, 0.270, 0.280, 0.370, 0.520 },
    check_card                    = { 3.67, 0.200, 0.382, 0.391, 0.527, 0.655 },
    check_and_turn_card           = { 4.00, 0.142, 0.417, 0.425, 0.567, 0.750 },
    turn_card                     = { 3.67, 0.200, 0.318, 0.327, 0.500, 0.591 },
    retrieve_cards_player_01      = { 3.33, 0.170, 0.470, 0.480, 0.530, 0.604 },
    retrieve_cards_player_02      = { 3.33, 0.190, 0.430, 0.440, 0.510, 0.620 },
    retrieve_cards_player_03      = { 3.33, 0.220, 0.450, 0.460, 0.530, 0.650 },
    retrieve_cards_player_04      = { 3.67, 0.245, 0.364, 0.373, 0.500, 0.617 },
    retrieve_own_cards_and_remove = { 3.33, 0.170, 0.390, 0.400, 0.510, 0.600 },
}

C.POKER_CLIPS = {
    deck_shuffle = 4.17,
    deck_deal_p01 = 3.33, deck_deal_p02 = 3.33, deck_deal_p03 = 3.33, deck_deal_p04 = 3.33, deck_deal_self = 3.33,
    reveal_blind_p01 = 3.67, reveal_blind_p02 = 3.67, reveal_blind_p03 = 4.00, reveal_blind_p04 = 2.83, reveal_self = 4.17,
    cards_collect_p01 = 3.33, cards_collect_p02 = 3.67, cards_collect_p03 = 3.67, cards_collect_p04 = 2.67, cards_collect_self = 3.17,
}

C.RATE = 1.35

C.LAYS_DOWN = { deal_card_self = true }

function C.clip(name, female)
    local row = (female and C.FEMALE_CLIPS[name]) or C.CLIPS[name]

    if not row then return nil end

    return { len = row[1] / C.RATE, grab = { row[2], row[3] }, place = { row[4], row[5] }, out = row[6] }
end

function C.pokerLen(clip, kind)
    local len = C.POKER_CLIPS[clip]

    return len and len / C.pokerRate(kind) or nil
end

function C.pokerRate(kind)
    return kind == "holdem" and 1.0 or C.RATE
end

function C.clipMs(name)
    local male, female = C.CLIPS[name], C.FEMALE_CLIPS[name]

    if C.POKER_CLIPS[name] then return math.ceil(C.pokerLen(name) * 1000) end
    if not male then return 1000 end

    return math.ceil(math.max(male[1] * male[6], female and female[1] * female[6] or 0) / C.RATE * 1000)
end

function C.landMs(name)
    local male, female = C.CLIPS[name], C.FEMALE_CLIPS[name]

    if not male then return C.clipMs(name) end

    return math.ceil(math.max(male[1] * male[5], female and female[1] * female[5] or 0) / C.RATE * 1000)
end

function C.player(seat)
    return ("%02d"):format(5 - seat)
end

C.blackjack = {}

local BJ = C.blackjack

function BJ.value(card)
    local rank = C.rank(card)

    if rank == 14 then return 1 end

    return math.min(10, rank)
end

function BJ.total(cards)
    local total, aces = 0, 0

    for _, card in ipairs(cards) do
        local value = BJ.value(card)

        total = total + value

        if value == 1 then aces = aces + 1 end
    end

    if aces > 0 and total + 10 <= 21 then return total + 10, true end

    return total, false
end

function BJ.natural(cards, split)
    return not split and #cards == 2 and (BJ.total(cards)) == 21
end

function BJ.bust(cards)
    return (BJ.total(cards)) > 21
end

function BJ.canSplit(hand, hands, rules)
    if #hand.cards ~= 2 or hand.aces or hand.doubled then return false end

    return BJ.value(hand.cards[1]) == BJ.value(hand.cards[2]) and hands < (rules.split or 3)
end

function BJ.canDouble(hand, rules)
    if #hand.cards ~= 2 or hand.aces or hand.doubled then return false end
    if rules.double == "any" then return true end

    local total = BJ.total(hand.cards)

    return total >= 9 and total <= 11
end

function BJ.dealerDraws(cards, soft17)
    local total, soft = BJ.total(cards)

    return total < 17 or (total == 17 and soft and soft17 == "hit")
end

function BJ.peeks(up)
    local value = BJ.value(up)

    return value == 1 or value == 10
end

function BJ.pays(hand, dealer, rules)
    local mine = BJ.total(hand.cards)

    if mine > 21 then return 0 end

    local natural = BJ.natural(hand.cards, hand.split)
    local theirs = BJ.natural(dealer, false)

    if natural and theirs then return 1 end
    if natural then return 1 + (rules.blackjack or 1.5) end
    if theirs then return 0 end

    local total = BJ.total(dealer)

    if total > 21 or mine > total then return 2 end
    if mine == total then return 1 end

    return 0
end

BJ.EMBER = {
    { id = "suited",      sevens = 3, pays = "meter" },
    { id = "colour",      sevens = 3, pays = 750 },
    { id = "three",       sevens = 3, pays = 300 },
    { id = "pair_suited", sevens = 2, pays = 30 },
    { id = "pair",        sevens = 2, pays = 12 },
    { id = "one",         sevens = 1, pays = 1 },
}

BJ.EMBER_METER = { seed = 2500, rate = 0.08, envy = 50 }

local EMBER_BY_ID = {}

for _, line in ipairs(BJ.EMBER) do EMBER_BY_ID[line.id] = line end

function BJ.spins(line)
    return line ~= nil and line.sevens == 3
end

function BJ.ember(three)
    local sevens = {}

    for _, card in ipairs(three) do
        if card:sub(1, 1) == "7" then sevens[#sevens + 1] = card end
    end

    if #sevens == 3 then
        local a, b, c = sevens[1], sevens[2], sevens[3]

        if C.suit(a) == C.suit(b) and C.suit(b) == C.suit(c) then return EMBER_BY_ID.suited end
        if C.red(a) == C.red(b) and C.red(b) == C.red(c) then return EMBER_BY_ID.colour end

        return EMBER_BY_ID.three
    end

    if #sevens == 2 then return C.suit(sevens[1]) == C.suit(sevens[2]) and EMBER_BY_ID.pair_suited or EMBER_BY_ID.pair end
    if #sevens == 1 then return EMBER_BY_ID.one end

    return nil
end

C.poker = {}

local TCP = C.poker

TCP.HIGH, TCP.PAIR, TCP.FLUSH, TCP.STRAIGHT, TCP.TRIPS, TCP.STRAIGHT_FLUSH = 1, 2, 3, 4, 5, 6

local function ranksDown(cards)
    local ranks = {}

    for index, card in ipairs(cards) do ranks[index] = C.rank(card) end

    table.sort(ranks, function(a, b) return a > b end)
    return ranks
end

function TCP.rank(cards)
    local r = ranksDown(cards)
    local flush = C.suit(cards[1]) == C.suit(cards[2]) and C.suit(cards[2]) == C.suit(cards[3])
    local straight, top = false, r[1]

    if r[1] - r[2] == 1 and r[2] - r[3] == 1 then
        straight = true
    elseif r[1] == 14 and r[2] == 3 and r[3] == 2 then
        straight, top = true, 3
    end

    if straight and flush then return { class = TCP.STRAIGHT_FLUSH, key = { top }, royal = top == 14 } end
    if r[1] == r[3] then return { class = TCP.TRIPS, key = { r[1] } } end
    if straight then return { class = TCP.STRAIGHT, key = { top } } end
    if flush then return { class = TCP.FLUSH, key = r } end
    if r[1] == r[2] then return { class = TCP.PAIR, key = { r[1], r[3] } } end
    if r[2] == r[3] then return { class = TCP.PAIR, key = { r[2], r[1] } } end

    return { class = TCP.HIGH, key = r }
end

function TCP.compare(a, b)
    if a.class ~= b.class then return a.class > b.class and 1 or -1 end

    for index = 1, math.max(#a.key, #b.key) do
        local x, y = a.key[index] or 0, b.key[index] or 0

        if x ~= y then return x > y and 1 or -1 end
    end

    return 0
end

TCP.PAIR_PLUS = { [6] = 40, [5] = 30, [4] = 6, [3] = 4, [2] = 1 }
TCP.ANTE_BONUS = { [6] = 5, [5] = 4, [4] = 1 }

TCP.SIX = { royal = 600, straight_flush = 250, quads = 80, full_house = 24, flush = 15, straight = 10, trips = 7 }

TCP.TOP = { straight_flush = true, royal = true }

TCP.ENVY = 25

local FIVE = { "high", "pair", "two_pair", "trips", "straight", "flush", "full_house", "quads", "straight_flush", "royal" }

local function fiveOf(cards)
    local r = ranksDown(cards)
    local counts = {}
    local flush = true

    for _, card in ipairs(cards) do
        counts[C.rank(card)] = (counts[C.rank(card)] or 0) + 1

        if C.suit(card) ~= C.suit(cards[1]) then flush = false end
    end

    local groups = {}

    for _, n in pairs(counts) do groups[#groups + 1] = n end

    table.sort(groups, function(a, b) return a > b end)
    local straight, top = false, r[1]

    if #groups == 5 then
        if r[1] - r[5] == 4 then
            straight = true
        elseif r[1] == 14 and r[2] == 5 then
            straight, top = true, 5
        end
    end

    if straight and flush then return top == 14 and 10 or 9 end
    if groups[1] == 4 then return 8 end
    if groups[1] == 3 and groups[2] == 2 then return 7 end
    if flush then return 6 end
    if straight then return 5 end
    if groups[1] == 3 then return 4 end
    if groups[1] == 2 and groups[2] == 2 then return 3 end
    if groups[1] == 2 then return 2 end

    return 1
end

function TCP.six(cards)
    local best = 0

    for skip = 1, #cards do
        local five = {}

        for index, card in ipairs(cards) do
            if index ~= skip then five[#five + 1] = card end
        end

        best = math.max(best, fiveOf(five))
    end

    return FIVE[best]
end

C.baccarat = {}

local BAC = C.baccarat

function BAC.value(card)
    local rank = C.rank(card)

    if rank == 14 then return 1 end
    if rank >= 10 then return 0 end

    return rank
end

function BAC.total(cards)
    local total = 0

    for _, card in ipairs(cards) do total = total + BAC.value(card) end

    return total % 10
end

function BAC.natural(cards)
    return #cards == 2 and BAC.total(cards) >= 8
end

function BAC.bankerDraws(total, third)
    if not third then return total <= 5 end

    local value = BAC.value(third)

    if total <= 2 then return true end
    if total == 3 then return value ~= 8 end
    if total == 4 then return value >= 2 and value <= 7 end
    if total == 5 then return value >= 4 and value <= 7 end
    if total == 6 then return value == 6 or value == 7 end

    return false
end

function BAC.play(draw)
    local player, banker = {}, {}

    player[1], banker[1], player[2], banker[2] = draw(), draw(), draw(), draw()

    if BAC.natural(player) or BAC.natural(banker) then return player, banker end

    local third = nil

    if BAC.total(player) <= 5 then
        third = draw()
        player[3] = third
    end

    if BAC.bankerDraws(BAC.total(banker), third) then banker[3] = draw() end

    return player, banker
end

local function suited(cards)
    return C.suit(cards[1]) == C.suit(cards[2])
end

function BAC.spins(player, banker)
    if #player ~= 2 or #banker ~= 2 or not suited(player) or not suited(banker) then return false end

    local p, b = BAC.total(player), BAC.total(banker)

    return (p == 9 and b == 8) or (p == 8 and b == 9)
end

BAC.PAIRS = 11

function BAC.pays(spot, stake, player, banker, rules)
    local p, b = BAC.total(player), BAC.total(banker)

    if spot == "tie" then return p == b and stake * ((rules and rules.tie or 8) + 1) or 0 end
    if spot == "pairs" then return C.rank(player[1]) == C.rank(player[2]) and stake * (BAC.PAIRS + 1) or 0 end
    if p == b then return stake end
    if spot == "player" then return p > b and stake * 2 or 0 end
    if spot == "banker" then
        if b <= p then return 0 end

        local keep = stake * (10000 - math.floor((rules and rules.banker_commission or 0.05) * 10000 + 0.5))

        local whole = math.floor(keep / 10000)

        return stake + whole, (keep - whole * 10000) / 10000
    end

    return 0
end

C.BETS = {
    blackjack = { "main", "ember" },
}

function C.betOf(kind, spot)
    for _, name in ipairs(C.BETS[kind] or {}) do
        if name == spot then return true end
    end

    return false
end
