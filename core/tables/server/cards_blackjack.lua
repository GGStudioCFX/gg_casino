casino = casino or {}

local CT = casino.cardTables
local C = casino.cards
local BJ = C.blackjack
local V = C.variants
local M = casino.meters

local G = {}

CT.games.blackjack = G

local TURN_MS = 15000
local GESTURE_MS = 350
local HIT_MS = 200
local SIDE_MS = 1500
local RESULT_MS = 1200
local PAID_MS = 1000
local SWITCH_MS = 900

local function meterOf(t)
    local data = type(t.place.data) == "table" and t.place.data or {}
    local key = "ember7s:" .. (data.ember == "floor" and "floor" or tostring(t.id))
    local least = CT.limits(t.kind)

    M.define(key, { seed = BJ.EMBER_METER.seed * least, rate = BJ.EMBER_METER.rate })

    return key
end

function G.open(t)
    local rules = V.rules(CT.rules(t.kind))

    if CT.cut(t) then CT.newShoe(t, rules.decks or 6, rules.penetration or 0.75, rules.skip) end

    t.meter = meterOf(t)
end

function G.ready(_, b)
    return (b.spots.main or 0) > 0
end

function G.snap(t)
    return { ember = t.meter and M.get(t.meter) or 0 }
end

local function card(t, seat, h, slot, value, clip)
    CT.act(t, { what = "card", seat = seat, hand = h, slot = slot, card = value, clip = clip }, C.landMs(clip), C.clipMs(clip))
end

local function hitClip(seat, slot)
    return (slot <= 3 and "hit_card_player_%s" or "hit_second_card_player_%s"):format(C.player(seat))
end

local function hit(t, seat, h, hand)
    local value = CT.draw(t)

    hand.cards[#hand.cards + 1] = value
    card(t, seat, h, #hand.cards, value, hitClip(seat, #hand.cards))
end

local function broke(b, amount, why)
    if functions.Online(b.source) then functions.Notify(b.source, why or "cards_no_chips", "error", amount) end
end

local function split(t, rules, seat, b, h, free)
    local hand = b.hands[h]
    local aces = C.rank(hand.cards[1]) == 14 and not rules.split_aces_draw
    local into = #b.hands + 1
    local clip = "split_card_player_" .. C.player(seat)

    b.hands[into] = { cards = { hand.cards[2] }, stake = hand.stake, free = free and hand.stake or 0, split = true, aces = aces }
    hand.cards[2] = nil
    hand.split, hand.aces = true, aces

    CT.act(t, { what = "split", seat = seat, hand = h, into = into, amount = hand.stake, clip = clip, free = free or nil }, C.clipMs(clip))
    hit(t, seat, h, hand)
end

local function playHand(t, rules, seat, b, h)
    local hand = b.hands[h]

    if #hand.cards == 1 then hit(t, seat, h, hand) end

    while (BJ.total(hand.cards)) < 21 and not hand.doubled and not hand.surrendered do
        local can = V.options(hand, #b.hands, rules)

        if hand.aces and not can.split then return end

        if hand.broke then can.double, can.split = nil, nil end

        local choice = not b.gone and CT.ask(t, { [seat] = true }, can, TURN_MS, { seat = seat, hand = h })[seat] or "stand"

        if not can[choice] then choice = "stand" end

        if choice == "stand" then
            CT.act(t, { what = "stand", seat = seat, hand = h }, GESTURE_MS)

            return
        end

        if choice == "surrender" then
            hand.surrendered = true
            CT.act(t, { what = "surrender", seat = seat, hand = h }, GESTURE_MS)

            return
        end

        if choice == "hit" then
            CT.wait(t, HIT_MS)
            hit(t, seat, h, hand)
        elseif choice == "double" then
            local free = V.freeDouble(hand, rules)
            local took, why = free ~= nil and free ~= false, nil

            if not took then took, why = CT.take(t, b, hand.stake) end

            if not took then
                hand.broke = true
                broke(b, hand.stake, why)
            else
                CT.act(t, { what = "double", seat = seat, hand = h, amount = hand.stake, free = free or nil }, GESTURE_MS)

                if free then hand.free = (hand.free or 0) + hand.stake end

                hand.stake, hand.doubled = hand.stake * 2, true
                hit(t, seat, h, hand)

                if rules.rescue and not BJ.bust(hand.cards) then
                    local answer = not b.gone and CT.ask(t, { [seat] = true }, { stand = true, rescue = true }, TURN_MS, { seat = seat, hand = h, wave = "stand" })[seat]

                    if answer == "rescue" then
                        hand.rescued = true
                        CT.act(t, { what = "rescue", seat = seat, hand = h }, GESTURE_MS)
                    end
                end
            end
        else
            local free = V.freeSplit(hand, rules)
            local took, why = free ~= nil and free ~= false, nil

            if not took then took, why = CT.take(t, b, hand.stake) end

            if not took then
                hand.broke = true
                broke(b, hand.stake, why)
            else
                split(t, rules, seat, b, h, free)
            end
        end
    end
end

local function insuranceOf(b)
    local stake = 0

    for _, hand in ipairs(b.hands) do stake = stake + hand.stake end

    return math.floor(stake / 2)
end

local function insurance(t, rules, order, up)
    if rules.insurance ~= true or C.rank(up) ~= 14 then return end

    local who = {}

    for _, seat in ipairs(order) do
        local b = t.bets[seat]

        if not b.gone and insuranceOf(b) >= 1 then who[seat] = true end
    end

    if not next(who) then return end

    local answers = CT.ask(t, who, { insure = true, stand = true }, TURN_MS, { insurance = true, wave = "stand" })

    for _, seat in ipairs(order) do
        local b = t.bets[seat]

        if who[seat] and answers[seat] == "insure" then
            local amount = insuranceOf(b)

            local took, why = CT.take(t, b, amount)

            if took then
                b.insurance = amount
                CT.act(t, { what = "insurance", seat = seat, amount = amount }, GESTURE_MS)
            else
                broke(b, amount, why)
            end
        end
    end
end

local function settleInsurance(t, order, natural)
    for _, seat in ipairs(order) do
        local b = t.bets[seat]
        local stake = b.insurance

        if stake then
            local back = natural and stake * 3 or 0

            b.back = b.back + back
            b.sides = b.sides or {}
            b.sides.insurance = { stake = stake, back = back, line = false }
            CT.pay(t, { what = "side", seat = seat, spot = "insurance", stake = stake, back = back, line = false }, SIDE_MS, back > stake)
        end
    end
end

local function ember(t, order, up)
    local winners, spins = {}, false

    for _, seat in ipairs(order) do
        local b = t.bets[seat]
        local stake = b.spots.ember or 0

        if stake > 0 then
            local cards = b.hands[1].cards
            local line = BJ.ember({ cards[1], cards[2], up })
            local back = 0

            if line and line.pays == "meter" then
                back = stake + (b.forfeit and M.get(t.meter) or M.hit(t.meter))
                winners[#winners + 1] = seat
            elseif line then
                back = stake * (line.pays + 1)
            end

            spins = spins or BJ.spins(line)
            b.ember = { stake = stake, line = line and line.id or false, back = back }
            b.back = b.back + back

            CT.pay(t, { what = "side", seat = seat, spot = "ember", stake = stake, back = back, line = b.ember.line }, SIDE_MS, back > stake)
        end
    end

    for _, from in ipairs(winners) do
        for _, seat in ipairs(order) do
            local b = t.bets[seat]

            if seat ~= from and b.ember then
                local back = b.ember.stake * BJ.EMBER_METER.envy

                b.ember.envy = (b.ember.envy or 0) + back
                b.back = b.back + back

                CT.pay(t, { what = "envy", seat = seat, from = from, back = back }, SIDE_MS, back > 0)
            end
        end
    end

    if not spins then return nil end

    local bets = {}

    for _, seat in ipairs(order) do bets[seat] = t.bets[seat].ember and t.bets[seat].ember.stake or 0 end

    return bets
end

local function dealerPlays(t, rules, dealer, revealed, live)
    if not revealed then
        CT.act(t, { what = "reveal", seat = 0, slot = 2, card = dealer[2], clip = "turn_card" }, C.clipMs("turn_card"))
    end

    if not live then return end

    while BJ.dealerDraws(dealer, rules.soft17) do
        local value = CT.draw(t)

        dealer[#dealer + 1] = value
        card(t, 0, 1, #dealer, value, "deal_card_self_second_card")
    end
end

local function paySide(t, seat, b, spot, cards)
    local stake = b.spots[spot] or 0

    if stake < 1 then return end

    local back, line = V.sideBack(spot, stake, cards)

    b.sides = b.sides or {}
    b.sides[spot] = { stake = stake, back = back, line = line }
    b.back = b.back + back

    CT.pay(t, { what = "side", seat = seat, spot = spot, stake = stake, back = back, line = line }, SIDE_MS, back > stake)
end

local function onFelt(b)
    local pays = {}

    local function add(spot, stake, back)
        if back < stake then
            pays[#pays + 1] = { back }

            return
        end

        local parts = (b.parts or {})[spot]
        local own = 0

        for units, count in pairs(parts or {}) do own = own + units * count end

        if own > 0 and own <= stake then pays[#pays + 1] = { own, parts } else own = 0 end

        pays[#pays + 1] = { stake - own }
        pays[#pays + 1] = { back - stake }
    end

    for h, hand in ipairs(b.hands) do
        if (hand.back or 0) > 0 then add(h > 1 and "main" .. h or "main", hand.stake, hand.back) end
    end

    if b.ember and (b.ember.back or 0) > 0 then
        add("ember", b.ember.stake, b.ember.back + (b.ember.envy or 0))
    elseif b.ember and (b.ember.envy or 0) > 0 then
        pays[#pays + 1] = { b.ember.envy }
    end

    for spot, side in pairs(b.sides or {}) do
        if (side.back or 0) > 0 then add(spot, side.stake, side.back) end
    end

    return pays
end

local function switches(t, order)
    local who = {}

    for _, seat in ipairs(order) do
        if not t.bets[seat].gone then who[seat] = true end
    end

    if not next(who) then return end

    local answers = CT.ask(t, who, { stand = true, switch = true }, TURN_MS, { hand = 1, switch = true, wave = "stand" })

    for _, seat in ipairs(order) do
        local b = t.bets[seat]

        if who[seat] and answers[seat] == "switch" then
            local a, c = b.hands[1], b.hands[2]

            a.cards[2], c.cards[2] = c.cards[2], a.cards[2]
            a.switched, c.switched = true, true

            CT.act(t, { what = "switch", seat = seat, cards = { a.cards[2], c.cards[2] } }, SWITCH_MS)
        end
    end
end

function G.play(t)
    local rules = V.rules(CT.rules(t.kind))
    local count = rules.switch and 2 or 1
    local order = {}

    for _, seat in ipairs(CT.ORDER) do
        local b = t.bets[seat]

        if b and (b.spots.main or 0) > 0 then
            b.hands = { { cards = {}, stake = b.spots.main, free = 0 } }

            if count == 2 then b.hands[2] = { cards = {}, stake = b.spots.main2 or b.spots.main, free = 0 } end

            order[#order + 1] = seat
        end
    end

    if #order == 0 then return end

    for _, seat in ipairs(order) do
        local b = t.bets[seat]

        if (b.spots.ember or 0) > 0 then M.feed(t.meter, b.spots.ember) end
    end

    local dealer = {}

    for pass = 1, 2 do
        for _, seat in ipairs(order) do
            for h = 1, count do
                local value = CT.draw(t)

                t.bets[seat].hands[h].cards[pass] = value
                card(t, seat, h, pass, value, "deal_card_player_" .. C.player(seat))
            end
        end

        dealer[pass] = CT.draw(t)
        card(t, 0, 1, pass, pass == 1 and dealer[1] or "XX", pass == 1 and "deal_card_self_second_card" or "deal_card_self")
    end

    local spinBets = ember(t, order, dealer[1])

    for _, seat in ipairs(order) do
        local b = t.bets[seat]
        local cards = b.hands[1].cards

        paySide(t, seat, b, "pairs", { cards[1], cards[2] })
        paySide(t, seat, b, "plus3", { cards[1], cards[2], dealer[1] })
    end

    local natural = BJ.natural(dealer, false)
    local revealed = false

    insurance(t, rules, order, dealer[1])

    if BJ.peeks(dealer[1]) then
        if natural then
            CT.act(t, { what = "reveal", seat = 0, slot = 2, card = dealer[2], clip = "check_and_turn_card" }, C.clipMs("check_and_turn_card"))
            revealed = true
        else
            CT.act(t, { what = "peek", seat = 0, clip = "check_card" }, C.landMs("check_card"), C.clipMs("check_card"))
        end
    end

    settleInsurance(t, order, natural)

    local live = false

    if not natural then
        if count == 2 then switches(t, order) end

        for _, seat in ipairs(order) do
            local b = t.bets[seat]
            local h = 1

            while h <= #b.hands do
                playHand(t, rules, seat, b, h)
                h = h + 1
            end

            for _, hand in ipairs(b.hands) do
                if not hand.surrendered and not hand.rescued and not BJ.bust(hand.cards) and not BJ.natural(hand.cards, hand.split or hand.switched) then live = true end
            end

            if (b.spots.buster or 0) > 0 then live = true end
        end
    end

    dealerPlays(t, rules, dealer, revealed, live)

    for _, seat in ipairs(order) do paySide(t, seat, t.bets[seat], "buster", dealer) end

    for _, seat in ipairs(order) do
        local b = t.bets[seat]
        local hands = {}
        local pays = false

        for h, hand in ipairs(b.hands) do
            hand.back, hand.change = V.back(hand, dealer, rules)
            hands[h] = { stake = hand.stake, free = hand.free, back = hand.back }
            b.back = b.back + hand.back
            b.change = (b.change or 0) + hand.change

            if hand.back > math.max(0, hand.stake - (hand.free or 0)) then pays = true end
        end

        local clip = "retrieve_cards_player_" .. C.player(seat)

        CT.pay(t, { what = "result", seat = seat, hands = hands }, RESULT_MS, pays)
        CT.act(t, { what = "collect", seat = seat, clip = clip }, C.clipMs(clip))
    end

    CT.act(t, { what = "collect", seat = 0, clip = "retrieve_own_cards_and_remove" }, C.clipMs("retrieve_own_cards_and_remove"))

    for _, seat in ipairs(order) do
        local b = t.bets[seat]
        local hands = {}

        for h, hand in ipairs(b.hands) do hands[h] = { cards = hand.cards, stake = hand.stake, free = hand.free, back = hand.back } end

        b.pays = onFelt(b)

        CT.settle(t, seat, b, { hands = hands, dealer = dealer, ember = b.ember or false, sides = b.sides or false })
    end

    CT.act(t, { what = "paid" }, PAID_MS)

    if spinBets then CT.tableSpin(t, spinBets, "ember7s") end
end
