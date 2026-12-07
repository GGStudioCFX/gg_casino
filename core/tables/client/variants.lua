casino = casino or {}

casino.cardSpots = casino.cardSpots or {}

local Spots = casino.cardSpots
local V = casino.cards.variants
local kit = Spots.kit

Spots.VARIANTS = { "free_bet_blackjack", "blackjack_switch", "spanish_21", "ez_baccarat", "dragon_tiger", "casino_war" }

for _, kind in ipairs(Spots.VARIANTS) do Spots.GEOMETRY[kind] = "blackjack" end

local BLACKJACK = { "main", "double", "main2", "double2", "main3", "double3", "main4", "double4", "ember", "pairs", "plus3", "buster" }

for _, kind in ipairs({ "free_bet_blackjack", "blackjack_switch", "spanish_21" }) do Spots.KEYS[kind] = BLACKJACK end

Spots.KEYS.baccarat = { "player", "banker", "tie", "pairs", "banker_pair", "dragon_player", "dragon_banker" }
Spots.KEYS.ez_baccarat = { "player", "banker", "tie", "pairs", "banker_pair", "dragon7", "panda8", "dragon_player", "dragon_banker" }
Spots.KEYS.dragon_tiger = { "dragon", "tiger", "tie", "suited_tie" }
Spots.KEYS.casino_war = { "ante", "war", "tie" }

Spots.ON_SPOT.ez_baccarat = { player = 1, banker = 2, tie = 3, pairs = 4 }
Spots.ON_SPOT.dragon_tiger = { dragon = 1, tiger = 2, tie = 3, suited_tie = 4 }
Spots.ON_SPOT.casino_war = { ante = 1, war = 2, tie = 3 }

local AT = {
    blackjack = {
        [1] = { buster = { -0.5192, 0.3648 }, pairs = { -0.6404, 0.2948 }, plus3 = { -0.5798, 0.3298 } },
        [2] = { buster = { -0.3629, -0.0502 }, pairs = { -0.4329, -0.1714 }, plus3 = { -0.3979, -0.1108 } },
        [3] = { buster = { 0.1289, -0.1328 }, pairs = { 0.1289, -0.2728 }, plus3 = { 0.1289, -0.2028 } },
        [4] = { buster = { 0.5617, 0.0577 }, pairs = { 0.6969, 0.0214 }, plus3 = { 0.6293, 0.0395 } },
    },
    baccarat = {
        [1] = { banker_pair = { -0.6801, -0.0073 }, dragon_banker = { -0.5401, -0.0073 }, dragon_player = { -0.6101, -0.0073 } },
        [2] = { banker_pair = { -0.1773, -0.1639 }, dragon_banker = { -0.0373, -0.1639 }, dragon_player = { -0.1073, -0.1639 } },
        [3] = { banker_pair = { 0.3228, -0.1245 }, dragon_banker = { 0.3928, -0.0032 }, dragon_player = { 0.3578, -0.0639 } },
        [4] = { banker_pair = { 0.6443, 0.2939 }, dragon_banker = { 0.6081, 0.4292 }, dragon_player = { 0.6262, 0.3615 } },
    },
    ez_baccarat = {
        [1] = { banker_pair = { -0.6910, 0.2444 }, dragon7 = { -0.6304, 0.2794 }, dragon_banker = { -0.6304, 0.3494 }, dragon_player = { -0.6910, 0.3144 }, panda8 = { -0.5697, 0.3144 } },
        [2] = { banker_pair = { -0.1773, -0.1639 }, dragon7 = { -0.1073, -0.1639 }, dragon_banker = { -0.0723, -0.1033 }, dragon_player = { -0.1423, -0.1033 }, panda8 = { -0.0373, -0.1639 } },
        [3] = { banker_pair = { 0.3197, -0.1098 }, dragon7 = { 0.3692, -0.0603 }, dragon_banker = { 0.3510, 0.0073 }, dragon_player = { 0.3015, -0.0422 }, panda8 = { 0.4187, -0.0108 } },
        [4] = { banker_pair = { 0.6313, 0.3014 }, dragon7 = { 0.6313, 0.3714 }, dragon_banker = { 0.5707, 0.4064 }, dragon_player = { 0.5707, 0.3364 }, panda8 = { 0.6313, 0.4414 } },
    },
}

Spots.SIDE_AT = AT

local SIDE = {
    blackjack = "blackjack", free_bet_blackjack = "blackjack", blackjack_switch = "blackjack", spanish_21 = "blackjack",
    baccarat = "baccarat", ez_baccarat = "ez_baccarat",
}

Spots.SIDE_KEYS = {
    blackjack = { "pairs", "plus3", "buster" },
    baccarat = { "banker_pair", "dragon_player", "dragon_banker" },
    ez_baccarat = { "banker_pair", "dragon7", "panda8", "dragon_player", "dragon_banker" },
}

local function between(seat, a, b)
    local bets = Spots.layoutOf("blackjack").seats[seat].bets

    return { (bets[a][1] + bets[b][1]) / 2, (bets[a][2] + bets[b][2]) / 2 }
end

function Spots.extra(kind, seat, key)
    if key == "switch" and Spots.family(kind) == "blackjack" then return between(seat, 2, 4) end

    local set = AT[SIDE[kind] or kind]

    return set and set[seat] and set[seat][key] or nil
end

local APPLY = Spots.APPLY
local cardKey = Spots.cardKey

function APPLY.blackjack.switch(board, act)
    for hand = 1, 2 do
        local entry = board.cards[cardKey(act.seat, hand, 2)]

        if entry and type(act.cards) == "table" then entry.card, entry.up = act.cards[hand], true end
    end
end

function APPLY.blackjack.result(board, act)
    for h, hand in pairs(act.hands or {}) do
        h = tonumber(h)

        local main, double = Spots.handKey("main", h), Spots.handKey("double", h)
        local own = math.max(0, (tonumber(hand.stake) or 0) - (tonumber(hand.free) or 0))

        if (tonumber(hand.back) or 0) <= 0 then
            kit.settleChips(board, act.seat, main, 1, 0)
            kit.settleChips(board, act.seat, double, 1, 0)
            kit.waitForDealer(board, act.seat, main)
            kit.waitForDealer(board, act.seat, double)
        else
            kit.settleChips(board, act.seat, main, own, hand.back)
        end
    end
end

local function war(board, act)
    kit.addChips(board, act.seat, "war", act.amount)
end

local function spotsResult(board, act)
    for spot, bet in pairs(act.spots or {}) do kit.settleChips(board, act.seat, spot, bet.stake, bet.back) end
end

local function collect(board, act)
    for key, entry in pairs(board.cards) do
        if entry.seat == act.seat then board.cards[key] = nil end
    end
end

local function paid(board)
    board.paid = true
end

APPLY.casino_war = {
    card = APPLY.blackjack.card, side = APPLY.blackjack.side, war = war, result = spotsResult, collect = collect, paid = paid,
}

APPLY.dragon_tiger = APPLY.baccarat

for _, kind in ipairs({ "free_bet_blackjack", "blackjack_switch", "spanish_21" }) do APPLY[kind] = APPLY.blackjack end

APPLY.ez_baccarat = APPLY.baccarat
