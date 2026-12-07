casino = casino or {}

local P = casino.phone
local O = casino.originals
local R = P.rounds
local W = P.wallet
local S = P.seeds
local Q = P.maths
local T = P.steps

local REPLAY_CARDS = 20

local function cardsOf(list)
    local out = {}

    for index, card in ipairs(list) do out[index] = Q.cardOf(card) end

    return out
end

local function handOf(hand, settled)
    local total, soft = Q.bjTotal(hand.cards)
    local shown = {
        cards = cardsOf(hand.cards), bet = hand.bet, total = total, soft = soft, done = hand.done == true,
        bust = hand.bust == true, doubled = hand.doubled == true, split = hand.split == true,
    }

    if settled then shown.result, shown.paid = hand.result, hand.paid end

    return shown
end

local function view(round)
    local state = round.state
    local hands = {}

    for index, hand in ipairs(state.hands) do hands[index] = handOf(hand) end

    local up = { state.dealer[1] }

    return { hands = hands, active = state.active, dealer = cardsOf(up), dealerTotal = (Q.bjTotal(up)), can = Q.bjCan(state) }
end

P.VIEWS.blackjack = view

P.SHEETS.blackjack = function()
    return { decks = Q.BJ_DECKS, edge = Q.BJ_EDGE }
end

local function live(round)
    local reply = view(round)

    reply.ok, reply.live, reply.game, reply.id = true, true, round.game, round.id
    reply.stake, reply.steps = round.stake, round.steps
    reply.commit, reply.client, reply.nonce = round.commit, round.client, round.nonce

    return reply
end

local function reveal(round)
    local state = round.state
    local hands = {}

    for index, hand in ipairs(state.hands) do hands[index] = handOf(hand, true) end

    return { hands = hands, dealer = cardsOf(state.dealer), dealerTotal = (Q.bjTotal(state.dealer)) }
end

local function settle(round)
    local paid = Q.bjSettle(round.state)

    for _, hand in ipairs(round.state.hands) do
        if hand.result == "blackjack" then
            local whole = R.whole(round, hand.bet * 2.5)

            paid, hand.paid = paid - hand.paid + whole, whole
        end
    end

    return paid
end

local function finish(round)
    Q.bjDealerPlays(round.state)

    local paid = settle(round)

    return R.finish(round, paid, reveal(round)) or P.no("phone_err_no_round")
end

local function close(round)
    local state = round.state

    Q.bjStandAll(state)
    Q.bjDealerPlays(state)

    local paid = settle(round)

    round.worth = paid / round.stake

    return paid
end

P.on("bj_deal", "blackjack", function(source, args)
    local round, refused = R.begin(source, "blackjack", args.stake)

    if not round then return refused end

    round.edge = Q.BJ_EDGE
    round.state = Q.bjNew(round.draw)
    round.close = close
    round.steps = 1

    if Q.bjDeal(round.state, round.stake) then return finish(round) end

    R.keep(round)

    local reply = live(round)

    reply.balance = W.read(round.identifier)

    return reply
end)

local function raise(round, extra, move)
    if not W.take(round.identifier, extra) then return P.no("phone_err_funds") end

    if round.done then
        W.give(round.identifier, extra)

        return P.no("phone_err_no_round")
    end

    round.stake = round.stake + extra

    move(round.state)

    W.restake(round.id, round.stake)

    return nil
end

local MOVES = {
    hit = function(_, state) Q.bjHit(state) end,
    stand = function(_, state) Q.bjStand(state) end,
    double = function(round, state) return raise(round, Q.bjHand(state).bet, Q.bjDouble) end,
    split = function(round, state) return raise(round, Q.bjHand(state).bet, Q.bjSplit) end,
}

for name, run in pairs(MOVES) do
    P.on("bj_" .. name, "blackjack", function(source, args)
        local round = T.current(source, "blackjack", args)

        if not round or not Q.bjHand(round.state) then return P.no("phone_err_no_round") end
        if not Q.bjCan(round.state)[name] then return P.no("phone_err_choice") end

        local refused = run(round, round.state)

        if refused then return refused end
        if round.done then return P.no("phone_err_no_round") end

        local raised = name == "double" or name == "split"

        if not Q.bjHand(round.state) then
            local reply = finish(round)

            if raised and reply.ok and reply.balance == nil and not reply.left then reply.balance = W.read(round.identifier) end

            return reply
        end

        local reply = live(round)

        if raised then reply.balance = W.read(round.identifier) end

        return reply
    end)
end

S.REPLAY.blackjack = function(next)
    local state = Q.bjNew(next)
    local cards = {}

    for i = 1, REPLAY_CARDS do cards[i] = Q.bjCard(state) end

    return { cards = cards }
end
