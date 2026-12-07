casino = casino or {}

casino.poker = casino.poker or {}

local PK = casino.poker
local Hand = PK.hand
local Pots = PK.pots

local E = {}

PK.engine = E

E.PACE = {
    post    = 500,
    shuffle = 4170,
    deal    = 3330,
    pitch   = 900,
    action  = 600,
    collect = 1200,
    street  = 1600,
    show    = 1500,
    muck    = 4000,
    twice   = 8000,
    win     = 2000,
    next    = 3500,
    idle    = 500,
}

E.BANK_ADD = 2000

local STREETS = { { "flop", 3 }, { "turn", 1 }, { "river", 1 } }

E.HOLDEM = { holes = 2 }
E.OMAHA = { holes = 4, omaha = true, pot = true }

function E.deck(seed, label, no, short)
    local F, C = casino.fair, casino.cards

    return F.shuffle(F.stream(seed, label, no), C.deck(1, short and "2345" or nil))
end

function E.new(opts)
    return {
        id = opts.id, ring = opts.ring, on = opts.on or {}, rules = opts.rules, game = opts.game or E.HOLDEM, pace = opts.pace,
        seats = {}, no = 0, now = 0, phase = "idle", button = nil, hand = nil, last = nil, hold = false,
    }
end

local function call(g, name, ...)
    local fn = g.on[name]

    if fn then return fn(g, ...) end
end

local function cycle(list, seat, test)
    local at = 0

    for i, s in ipairs(list) do
        if s == seat then at = i end
    end

    for k = 1, #list do
        local s = list[(at + k - 1) % #list + 1]

        if test(s) then return s end
    end

    return nil
end

local function after(g, seat, test)
    return cycle(g.ring, seat, test)
end

local function any() return true end

local function fromButton(g, button, set)
    local out, ring, at = {}, g.ring, 0

    for i, s in ipairs(ring) do
        if s == button then at = i end
    end

    for k = 1, #ring do
        local s = ring[(at + k - 1) % #ring + 1]

        if not set or set[s] then out[#out + 1] = s end
    end

    return out
end

local function emit(g, act)
    local h = g.hand

    if h and not h.over then
        act.n = #h.acts + 1
        h.acts[act.n] = act
    end

    call(g, "act", act)
end

local function changed(g)
    call(g, "changed")
end

local function absent(p)
    return p.gone == true or p.away == true
end

local function resume(g)
    local co = g.co

    if not co or coroutine.status(co) ~= "suspended" then return end

    local ok, err = coroutine.resume(co)

    if not ok then
        g.co, g.waiting, g.failedAt = nil, nil, g.now
        E.voidHand(g)
        call(g, "error", err)
    end
end

local function sleep(g, ms)
    g.wake = g.now + math.max(0, ms or 0)
    g.waiting = "sleep"
    coroutine.yield()
    g.waiting = nil
end

local loop

function E.tick(g, now)
    g.now = now

    if g.closed then return end

    if not g.co then
        if g.failedAt and now - g.failedAt < E.PACE.next then return end

        g.co = coroutine.create(function() loop(g) end)
        resume(g)

        return
    end

    if g.waiting == "sleep" and now >= g.wake then
        resume(g)
    elseif g.waiting == "turn" then
        local turn = g.hand and g.hand.turn
        local p = turn and g.seats[turn.seat]

        if not turn or turn.answer or turn.moot or now >= turn.endsAt or not p or absent(p) then resume(g) end
    elseif g.waiting == "ask" then
        local ask = g.hand and g.hand.ask

        if not ask or ask.done or now >= ask.endsAt then resume(g) end
    end
end

function E.seat(g, seat, player)
    if g.seats[seat] then return nil end

    local p = {
        seat = seat, id = player.id, identifier = player.identifier, name = player.name,
        stack = 0, out = false, wait = true, post = false, missed = {}, bank = g.rules().bankMs, outHands = 0,
    }

    g.seats[seat] = p
    changed(g)

    return p
end

local function inHand(g, seat)
    local h = g.hand

    return h ~= nil and not h.over and h.dealt[seat] == true
end

function E.canBuy(g, seat, amount)
    local p = g.seats[seat]

    if not p or p.gone then return false, "poker_not_seated" end

    amount = math.floor(tonumber(amount) or 0)

    if amount ~= amount or amount < 1 then return false, "poker_buyin_min", g.rules().buyMin end
    if inHand(g, seat) then return false, "poker_buyin_in_hand" end

    local r = g.rules()

    if p.stack + amount > r.buyMax then
        if p.stack >= r.buyMax then return false, "poker_buyin_full", r.buyMax end

        return false, "poker_buyin_max", r.buyMax - p.stack
    end

    if p.stack == 0 and amount < r.buyMin then return false, "poker_buyin_min", r.buyMin end

    return true
end

function E.buyin(g, seat, amount)
    local ok, key, number = E.canBuy(g, seat, amount)

    if not ok then return false, key, number end

    local p = g.seats[seat]

    p.stack = p.stack + math.floor(amount)

    if p.broke then
        p.broke, p.out = nil, false
        p.wait = p.missed.bb == true
    end

    changed(g)

    return true
end

function E.give(g, seat, amount)
    local p = g.seats[seat]

    amount = math.floor(tonumber(amount) or 0)

    if not p or p.gone or amount ~= amount or amount < 1 or inHand(g, seat) then return false end

    p.stack = p.stack + amount
    p.broke, p.out = nil, false
    changed(g)

    return true
end

function E.sitOut(g, seat, on)
    local p = g.seats[seat]

    if not p or p.gone or p.broke then return false end

    on = on == true

    if g.rules().tourney then
        if not on then p.timedOut = nil end
        if (p.away == true) == on then return true end

        p.away = on
        changed(g)

        return true
    end

    if p.out == on then return true end

    p.out = on

    if not on then
        p.timedOut = nil
        p.wait = p.wait or p.missed.bb == true
    end

    changed(g)

    return true
end

function E.post(g, seat)
    local p = g.seats[seat]

    if not p or p.gone or not p.wait or p.out then return false end

    p.post = true
    changed(g)

    return true
end

function E.straddle(g, seat, on)
    local p = g.seats[seat]
    local r = g.rules()

    if not p or p.gone then return false end
    if on and (r.straddle ~= "utg" and r.straddle ~= "button" or r.tourney) then return false end

    p.straddle = on == true or nil
    changed(g)

    return true
end

local foldNow, liveCount, decided

function E.leave(g, seat)
    local p = g.seats[seat]

    if not p or p.gone then return 0 end

    local cash = p.stack

    p.stack = 0

    if inHand(g, seat) then
        local h = g.hand

        p.gone = true

        if h.live[seat] and not h.allin[seat] and not decided(h) then foldNow(g, h, seat) end

        if h.ask and h.ask.seats[seat] and h.ask.yes[seat] == nil then E.twice(g, seat, false) end
    else
        g.seats[seat] = nil
    end

    if cash > 0 then call(g, "cashout", p, cash) end

    changed(g)

    if g.waiting == "turn" then resume(g) end

    return cash
end

function E.forfeit(g, seat)
    local h = g.hand

    if not inHand(g, seat) or not h.live[seat] then return false end
    if h.allin[seat] or decided(h) then return false end

    foldNow(g, h, seat)

    if h.turn and h.turn.seat == seat then h.turn.moot = true end
    if h.ask and h.ask.seats[seat] and h.ask.yes[seat] == nil then E.twice(g, seat, false) end

    changed(g)

    if g.waiting == "turn" then resume(g) end

    return true
end

local function isCand(p, tourney)
    return p ~= nil and not p.gone and p.stack > 0 and (tourney or not p.out)
end

local function seatsFor(g, r, bomb)
    local cand, active = {}, {}

    for _, seat in ipairs(g.ring) do
        local p = g.seats[seat]

        if isCand(p, r.tourney) then
            cand[seat] = true

            if not p.wait or p.post then active[seat] = true end
        end
    end

    local nCand, nActive = 0, 0

    for _ in pairs(cand) do nCand = nCand + 1 end
    for _ in pairs(active) do nActive = nActive + 1 end

    if nCand < 2 then return nil end

    if nActive == 0 then
        for seat in pairs(cand) do
            g.seats[seat].wait = false
            active[seat] = true
        end

        nActive = nCand
    end

    local isA = function(s) return active[s] == true end
    local isC = function(s) return cand[s] == true end

    if bomb then
        if nActive < 2 then return nil end

        local button = g.button and active[g.button] and g.button or after(g, g.button or g.ring[#g.ring], isA)
        local dealt = {}

        for seat in pairs(active) do dealt[seat] = true end

        return { button = button, dealt = dealt, heads = nActive == 2, bomb = true }
    end

    local button = after(g, g.button or g.ring[#g.ring], isA)
    local sb, bb

    if nActive == 1 then
        sb, bb = button, after(g, button, isC)
    else
        sb = after(g, button, isA)
        bb = after(g, sb, isC)

        if bb == button then sb, bb = button, sb end
    end

    local dealt, count = {}, 0

    for seat in pairs(active) do dealt[seat] = true end

    dealt[bb] = true

    for _ in pairs(dealt) do count = count + 1 end

    if count < 2 then return nil end

    return { button = button, sb = sb, bb = bb, dealt = dealt, heads = count == 2 }
end

local function markMissed(g, spots)
    local function between(from, to, set)
        local seat = from

        for _ = 1, #g.ring do
            seat = after(g, seat, any)

            if seat == to then return end

            local p = g.seats[seat]

            if p and not p.gone and not spots.dealt[seat] and not p.wait then set(p) end
        end
    end

    between(spots.sb, spots.bb, function(p) p.missed.bb = true end)
    if spots.sb ~= spots.button then between(spots.button, spots.sb, function(p) p.missed.sb = true end) end
end

local function move(h, p, amount)
    amount = math.max(0, math.min(amount, p.stack))

    p.stack = p.stack - amount
    h.bet[p.seat] = (h.bet[p.seat] or 0) + amount
    h.put[p.seat] = (h.put[p.seat] or 0) + amount

    if p.stack == 0 then h.allin[p.seat] = true end

    return amount
end

local function post(g, h, seat, amount, blind, dead)
    local p = g.seats[seat]
    local paid = math.max(0, math.min(amount, p.stack))

    if dead then
        p.stack = p.stack - paid
        h.put[seat] = (h.put[seat] or 0) + paid

        if p.stack == 0 then h.allin[seat] = true end
    else
        move(h, p, paid)
    end

    emit(g, { what = "post", seat = seat, amount = paid, blind = blind, dead = dead == true, stack = p.stack, bet = h.bet[seat] or 0, allin = h.allin[seat] == true })
    sleep(g, E.PACE.post)
end

function liveCount(h)
    local n = 0

    for _ in pairs(h.live) do n = n + 1 end

    return n
end

local function actors(h)
    local out = {}

    for seat in pairs(h.live) do
        if not h.allin[seat] then out[#out + 1] = seat end
    end

    return out
end

local function canAct(h, seat)
    return h.live[seat] == true and not h.allin[seat]
end

local function roundOver(h)
    if liveCount(h) < 2 then return true end

    local can = actors(h)

    if #can == 0 then return true end
    if #can == 1 then return (h.bet[can[1]] or 0) >= h.cb end

    for _, seat in ipairs(can) do
        if not h.acted[seat] or (h.bet[seat] or 0) < h.cb then return false end
    end

    return true
end

function decided(h)
    if h.paying or h.runout or h.atShowdown then return true end

    return #actors(h) < 2 and roundOver(h)
end

local function potNow(h)
    local sum = 0

    for _, amount in pairs(h.put) do sum = sum + amount end

    return sum
end

local function choices(g, h, seat)
    local p = g.seats[seat]
    local bet, stack, cb = h.bet[seat] or 0, p.stack, h.cb
    local owe = math.max(0, cb - bet)
    local toCall = math.min(owe, stack)
    local can = {}

    can.fold = true

    if owe > 0 then
        can.call = true
    else
        can.check = true
    end

    local others = 0

    for _, s in ipairs(actors(h)) do
        if s ~= seat then others = others + 1 end
    end

    local open = not h.moved[seat] or (cb - (h.level[seat] or 0)) >= h.minRaise
    local least, most = nil, bet + stack

    if stack > toCall and open and others > 0 then
        local nominal = cb == 0 and h.rules.bb or cb + h.minRaise

        if h.game.pot then most = math.min(most, math.max(nominal, cb + potNow(h) + owe)) end

        least = math.min(nominal, most)

        if cb == 0 then can.bet = true else can.raise = true end
    end

    if stack > 0 and (stack <= owe or (least and most == bet + stack)) then can.allin = true end

    return { can = can, call = toCall, min = least or false, max = least and most or false }
end

local function apply(g, h, seat, what, to, auto)
    local p = g.seats[seat]
    local act = { what = "action", seat = seat, does = what, auto = auto or nil }

    if what == "fold" then
        h.live[seat] = nil
        h.folded[seat] = true
    elseif what == "call" then
        act.amount = move(h, p, h.cb - (h.bet[seat] or 0))
    elseif what == "bet" or what == "raise" then
        local raise = to - h.cb

        act.amount = move(h, p, to - (h.bet[seat] or 0))

        if raise >= h.minRaise then
            h.minRaise = raise
            act.full = true
        end

        h.cb = to
        h.aggr = seat

        for _, s in ipairs(actors(h)) do
            if s ~= seat then h.acted[s] = false end
        end
    end

    h.acted[seat] = true
    h.moved[seat] = true
    h.level[seat] = h.cb

    act.bet = h.bet[seat] or 0
    act.stack = p.stack
    act.allin = h.allin[seat] == true
    act.cb = h.cb
    emit(g, act)
end

function foldNow(g, h, seat)
    h.live[seat] = nil
    h.folded[seat] = true

    emit(g, { what = "action", seat = seat, does = "fold", gone = true, bet = h.bet[seat] or 0, stack = 0, cb = h.cb })

    if h.turn and h.turn.seat ~= seat and liveCount(h) < 2 then h.turn.moot = true end
end

local function ask(g, h, seat)
    local p = g.seats[seat]
    local r = h.rules
    local opts = choices(g, h, seat)
    local ms = (absent(p) or p.timedOut) and 0 or r.actMs
    local turn = { seat = seat, can = opts.can, call = opts.call, min = opts.min, max = opts.max, endsAt = g.now + ms, banked = false }

    h.turn = turn
    emit(g, { what = "turn", seat = seat, ms = ms, bank = p.bank, can = opts.can, call = opts.call, min = opts.min, max = opts.max })

    while true do
        if turn.answer or turn.moot then break end
        if absent(p) then break end

        if g.now >= turn.endsAt then
            if turn.banked or p.bank <= 0 or p.timedOut then break end

            turn.banked = true
            turn.bankFrom = g.now
            turn.endsAt = g.now + p.bank
            emit(g, { what = "bank", seat = seat, ms = p.bank })
        end

        g.waiting = "turn"
        coroutine.yield()
        g.waiting = nil
    end

    if turn.banked then p.bank = math.max(0, p.bank - (g.now - turn.bankFrom)) end

    h.turn = nil

    if turn.moot then return nil end
    if turn.answer then return turn.answer.what, turn.answer.to, false end

    if not p.gone then
        p.timedOut = true

        if r.tourney then p.away = true else p.out = true end
    end

    return opts.can.check and "check" or "fold", nil, true
end

local function betting(g, h, first, order)
    h.acted, h.moved, h.level, h.aggr = {}, {}, {}, nil

    local test = function(s) return canAct(h, s) end
    local nextOf = function(seat)
        if order then return cycle(order, seat, test) end

        return after(g, seat, test)
    end

    local seat = canAct(h, first) and first or nextOf(first)

    while seat and not roundOver(h) do
        local what, to, auto = ask(g, h, seat)

        if what then
            if h.live[seat] then apply(g, h, seat, what, to, auto) end

            sleep(g, E.PACE.action)
        end

        seat = nextOf(seat)
    end

    h.lastAggr = h.aggr
end

function E.action(g, seat, what, to)
    local h = g.hand
    local turn = h and not h.over and h.turn

    if not turn or turn.seat ~= seat or turn.answer or turn.can.show then return false, "poker_not_turn" end
    if type(what) ~= "string" then return false end

    local can = turn.can
    local p = g.seats[seat]

    if what == "allin" then
        if not can.allin then return false, "poker_cannot" end

        local most = (h.bet[seat] or 0) + p.stack

        if most <= h.cb then
            what = "call"
        else
            what, to = can.bet and "bet" or "raise", most
        end
    end

    if what == "bet" or what == "raise" then
        to = math.floor(tonumber(to) or 0)

        if to ~= to then return false, "poker_cannot" end
        if not can[what] then return false, "poker_cannot" end
        if to > turn.max then return false, "poker_raise_max", turn.max end
        if to < turn.min then return false, what == "bet" and "poker_bet_min" or "poker_raise_min", turn.min end
    elseif not can[what] then
        return false, "poker_cannot"
    end

    turn.answer = { what = what, to = to }

    if g.waiting == "turn" then resume(g) end

    return true
end

local function straddles(g, h)
    local r = h.rules

    if (r.straddle ~= "utg" and r.straddle ~= "button") or r.tourney or h.heads or #h.order < 3 then return nil end

    local amount, last = r.bb * 2, nil

    local function can(seat)
        local p = g.seats[seat]

        return p.straddle == true and not absent(p) and (h.bet[seat] or 0) == 0 and p.stack > amount
    end

    if r.straddle == "button" then
        if h.button == h.sb or h.button == h.bb or not can(h.button) then return nil end

        post(g, h, h.button, amount, "straddle")
        last = h.button
    else
        local seat = after(g, h.bb, function(s) return h.dealt[s] end)
        while seat and seat ~= h.sb and seat ~= h.bb and can(seat) do
            post(g, h, seat, amount, "straddle")
            last = seat

            if not r.restraddle or seat == h.button then break end

            amount = amount * 2
            seat = after(g, seat, function(s) return h.dealt[s] end)
        end
    end

    if not last then return nil end

    h.straddle = { seat = last, amount = h.bet[last] }
    h.cb, h.minRaise = h.bet[last], h.bet[last]

    if r.straddle ~= "button" then return nil end

    local list, order = h.order, {}

    for i = 3, #list - 1 do order[#order + 1] = list[i] end

    order[#order + 1] = h.sb
    order[#order + 1] = h.bb
    order[#order + 1] = h.button

    return order
end

local function draw(h)
    local card = h.deck[h.at]

    h.at = h.at + 1

    return card
end

local function sweep(g, h)
    local back = false
    local top, amount = Pots.uncalled(h.bet)

    if top and amount > 0 then
        local p = g.seats[top]

        h.bet[top] = h.bet[top] - amount
        h.put[top] = h.put[top] - amount

        if p.gone then
            call(g, "cashout", p, amount)
        else
            p.stack = p.stack + amount
            h.allin[top] = nil
        end

        back = { seat = top, amount = amount, stack = p.stack }
    end

    local any = back ~= false

    for _, amount in pairs(h.bet) do
        if amount > 0 then any = true end
    end

    h.bet, h.cb, h.minRaise = {}, 0, h.rules.bb
    h.pots = Pots.build(h.put, h.live)

    if any then
        emit(g, { what = "collect", pots = h.pots, total = Pots.total(h.pots), back = back })
        sleep(g, E.PACE.collect)
    end
end

local function bestOf(h, seat, row)
    return Hand.play(h.game, h.cards[seat], h.boards[row or 1])
end

local function show(g, h, seat)
    local best = bestOf(h, seat, 1)
    local act = { what = "show", seat = seat, cards = h.cards[seat], hand = Hand.words(best), score = best.score }

    if #h.boards > 1 and #h.boards[2] > 0 then
        local second = bestOf(h, seat, 2)

        act.hand2, act.score2 = Hand.words(second), second.score
    end

    h.shown[seat] = true
    emit(g, act)
    sleep(g, E.PACE.show)
end

local function inPot(pot, seat)
    for _, s in ipairs(pot.seats) do
        if s == seat then return true end
    end

    return false
end

local function showdown(g, h)
    h.atShowdown = true

    local order = fromButton(g, h.button, h.live)
    local first = h.lastAggr and h.live[h.lastAggr] and h.lastAggr or order[1]
    local pots = Pots.build(h.put, h.live)
    local rows = #h.boards
    local top = {}

    for row = 1, rows do
        for _, seat in ipairs(order) do h.scores[row][seat] = bestOf(h, seat, row).score end
    end

    local start = 1

    for i, seat in ipairs(order) do
        if seat == first then start = i end
    end

    for k = 0, #order - 1 do
        local seat = order[(start + k - 1) % #order + 1]
        local must = k == 0 or h.runout

        for i, pot in ipairs(pots) do
            if inPot(pot, seat) then
                for row = 1, rows do
                    local best = top[i] and top[i][row]

                    if not best or h.scores[row][seat] >= best then must = true end
                end
            end
        end

        local shows = must

        if not must and not h.shown[seat] then
            local p = g.seats[seat]
            local ms = absent(p) and 0 or E.PACE.muck

            h.turn = { seat = seat, can = { show = true, muck = true }, endsAt = g.now + ms }
            emit(g, { what = "turn", seat = seat, ms = ms, can = { show = true, muck = true } })

            while not h.turn.answer and g.now < h.turn.endsAt and not absent(p) do
                g.waiting = "turn"
                coroutine.yield()
                g.waiting = nil
            end

            shows = h.turn.answer ~= nil and h.turn.answer.what == "show"
            h.turn = nil
        end

        if shows then
            if not h.shown[seat] then show(g, h, seat) end

            for i, pot in ipairs(pots) do
                if inPot(pot, seat) then
                    top[i] = top[i] or {}

                    for row = 1, rows do
                        if not top[i][row] or h.scores[row][seat] > top[i][row] then top[i][row] = h.scores[row][seat] end
                    end
                end
            end
        else
            h.mucked[seat] = true
            emit(g, { what = "muck", seat = seat })
            sleep(g, E.PACE.action)
        end
    end
end

function E.show(g, seat, show)
    local h = g.hand
    local turn = h and not h.over and h.turn

    if not turn or turn.seat ~= seat or not turn.can.show or turn.answer then return false end

    turn.answer = { what = show == false and "muck" or "show" }

    if g.waiting == "turn" then resume(g) end

    return true
end

local function winnersOf(g, h, pot, row, alone, order)
    local best, winners = nil, {}
    local scores = h.scores[row]

    for _, seat in ipairs(pot.seats) do
        if h.live[seat] and not h.mucked[seat] then
            local value = alone and 0 or scores[seat]

            if not best or value > best then
                best, winners = value, { seat }
            elseif value == best then
                winners[#winners + 1] = seat
            end
        end
    end

    if #winners == 0 then
        for _, seat in ipairs(pot.seats) do
            local value = scores[seat] or 0

            if not best or value > best then best, winners = value, { seat } end
        end
    end

    if #winners == 0 then
        local most = -1

        for _, seat in ipairs(order) do
            if (h.put[seat] or 0) > most then most, winners = h.put[seat] or 0, { seat } end
        end
    end

    return winners
end

local function award(g, h)
    local r = h.rules
    local pots = Pots.build(h.put, h.live)
    local rake = Pots.rake(pots, r.rakeBp, r.rakeCap, h.sawFlop)
    local order = fromButton(g, h.button)
    local alone = liveCount(h) == 1
    local rows = alone and 1 or #h.boards

    h.paying = true
    h.rake = rake
    h.potWins = {}

    local wins = {}

    for i, pot in ipairs(pots) do
        local parts = Pots.runs(pot.amount, rows)

        h.potWins[i] = { seats = pot.seats, shares = {} }

        for row = 1, rows do
            local winners = winnersOf(g, h, pot, row, alone, order)
            local shares = Pots.split(parts[row], winners, order)
            local list = {}

            for _, seat in ipairs(order) do
                local share = shares[seat]

                if share and share > 0 then
                    local p = g.seats[seat]

                    h.won[seat] = (h.won[seat] or 0) + share
                    h.potWins[i].shares[seat] = (h.potWins[i].shares[seat] or 0) + share

                    if p.gone then call(g, "cashout", p, share) else p.stack = p.stack + share end

                    list[#list + 1] = { seat = seat, amount = share, stack = p.stack }
                end
            end

            local words = nil

            if not alone and winners[1] then words = Hand.words(bestOf(h, winners[1], row)) end

            wins[#wins + 1] = {
                what = "win", pot = i, row = rows > 1 and row or nil, amount = parts[row], rake = row == 1 and (pot.rake or 0) or 0,
                seats = list, hand = words,
            }
        end
    end

    h.awarded = true

    for _, act in ipairs(wins) do
        emit(g, act)
        sleep(g, E.PACE.win)
    end

    for _, seat in ipairs(h.order) do
        if not h.settled[seat] then
            h.settled[seat] = true

            local p = g.seats[seat]
            local entry = {
                round = h.id .. "-" .. seat, stake = h.put[seat] or 0, payout = h.won[seat] or 0,
                detail = {
                    hand = h.no, cards = h.cards[seat], board = h.boards[1], boards = #h.boards > 1 and h.boards or nil,
                    shown = h.shown[seat] == true, folded = h.folded[seat] == true, pots = pots, rake = rake,
                    seed = h.seed, commit = h.commit, bomb = h.bomb or nil, twice = h.twice or nil,
                },
            }

            call(g, "settle", seat, p, entry)
        end
    end

    if rake > 0 and not h.raked then
        h.raked = true

        call(g, "raked", h, rake)
    end
end

local function start(g)
    if g.hold then return nil end

    local r = g.rules()
    local bomb = (r.bombEvery or 0) > 0 and not r.tourney and (g.no + 1) % r.bombEvery == 0
    local spots = bomb and seatsFor(g, r, true) or nil

    if not spots then
        bomb = false
        spots = seatsFor(g, r, false)
    end

    if not spots then return nil end

    local order = fromButton(g, spots.button, spots.dealt)
    local deck = call(g, "deck", g.no + 1, order, r)

    if not deck then return nil end

    local holes = g.game.holes or 2

    local double = bomb and r.bombDouble == true and #order * holes + 2 * 5 + 3 <= #deck.cards

    g.no = g.no + 1
    g.button = spots.button

    if not bomb then markMissed(g, spots) end

    local h = {
        no = g.no, id = call(g, "id") or tostring(g.no), rules = r, button = spots.button, sb = spots.sb, bb = spots.bb,
        heads = spots.heads, dealt = spots.dealt, live = {}, folded = {}, allin = {}, mucked = {}, shown = {},
        bet = {}, put = {}, won = {}, acted = {}, moved = {}, level = {}, cards = {}, acts = {}, settled = {}, who = {},
        cb = bomb and 0 or r.bb, minRaise = r.bb, deck = deck.cards, at = 1, seed = deck.seed, commit = deck.commit, pots = {},
        game = { omaha = g.game.omaha, pot = g.game.pot, short = r.short == true }, holes = holes, bomb = bomb or nil,
        boards = double and { {}, {} } or { {} }, scores = double and { {}, {} } or { {} },
    }

    h.board, h.score = h.boards[1], h.scores[1]
    h.order = order

    for _, seat in ipairs(h.order) do
        local p = g.seats[seat]

        h.live[seat] = true
        h.who[seat] = p
        p.bank = math.min(r.bankMs, p.bank + E.BANK_ADD)
        p.outHands = 0
    end

    g.hand = h
    g.phase = "hand"

    local stacks = {}

    for _, seat in ipairs(h.order) do stacks[#stacks + 1] = { seat = seat, stack = g.seats[seat].stack } end

    emit(g, {
        what = "hand", no = h.no, id = h.id, button = h.button, sb = h.sb or false, bb = h.bb or false, blinds = { r.sb, r.bb },
        seats = stacks, commit = h.commit, holes = holes, omaha = h.game.omaha or nil, pot = h.game.pot or nil,
        short = h.game.short or nil, bomb = bomb or nil, double = double or nil, ante = bomb and r.bombAnte or (r.ante or 0) > 0 and r.ante or nil,
    })

    return h
end

local function lay(g, h, street, row)
    local cards = {}
    local board = h.boards[row]

    for i = 1, street[2] do
        cards[i] = draw(h)
        board[#board + 1] = cards[i]
    end

    emit(g, { what = "board", street = street[1], row = row, cards = cards, board = { table.unpack(board) }, from = row > 1 and h.shared or nil })
    sleep(g, E.PACE.street)
end

local function canTwice(h, from)
    local r = h.rules

    if not r.runTwice or r.tourney or #h.boards > 1 then return false end

    local need = 0

    for k = from, #STREETS do need = need + 1 + STREETS[k][2] end

    return need > 0 and h.at + need * 2 - 1 <= #h.deck
end

local function askTwice(g, h)
    local seats, set = fromButton(g, h.button, h.live), {}

    for _, seat in ipairs(seats) do set[seat] = true end

    h.ask = { seats = set, yes = {}, endsAt = g.now + E.PACE.twice, done = false }
    emit(g, { what = "twice", ask = true, seats = seats, ms = E.PACE.twice })

    for _, seat in ipairs(seats) do
        if absent(g.seats[seat]) then E.twice(g, seat, false) end
    end

    while not h.ask.done and g.now < h.ask.endsAt do
        g.waiting = "ask"
        coroutine.yield()
        g.waiting = nil
    end

    local all = true

    for _, seat in ipairs(seats) do
        if h.ask.yes[seat] ~= true then all = false end
    end

    h.ask = nil
    h.twice = all or nil

    emit(g, { what = "twice", runs = all and 2 or 1 })
    sleep(g, E.PACE.action)
end

function E.twice(g, seat, yes)
    local h = g.hand
    local q = h and not h.over and h.ask

    if not q or q.done or not q.seats[seat] or q.yes[seat] ~= nil then return false end

    q.yes[seat] = yes == true
    emit(g, { what = "twice", seat = seat, yes = yes == true })

    local all = true

    for s in pairs(q.seats) do
        if q.yes[s] == false then q.done = true end
        if q.yes[s] == nil then all = false end
    end

    if all then q.done = true end

    if q.done and g.waiting == "ask" then resume(g) end

    return true
end

local function runTwice(g, h, from)
    h.shared = #h.boards[1]
    h.boards[2] = { table.unpack(h.boards[1]) }
    h.scores[2] = {}

    for row = 1, 2 do
        for k = from, #STREETS do
            draw(h)
            lay(g, h, STREETS[k], row)
        end
    end

    h.sawFlop = true
end

local function play(g, h)
    local r = h.rules
    local order = nil

    if h.bomb then
        for _, seat in ipairs(h.order) do post(g, h, seat, r.bombAnte or r.bb, "ante", true) end
    else
        if (r.ante or 0) > 0 then
            for _, seat in ipairs(h.order) do post(g, h, seat, r.ante, "ante", true) end
        end

        post(g, h, h.sb, r.sb, "sb")
        post(g, h, h.bb, r.bb, "bb")

        for _, seat in ipairs(h.order) do
            local p = g.seats[seat]

            if seat ~= h.sb and seat ~= h.bb and p.post then
                post(g, h, seat, r.bb, "post")

                if p.missed.sb then post(g, h, seat, r.sb, "dead", true) end
            end
        end

        h.cb = r.bb
        order = straddles(g, h)
    end

    for _, seat in ipairs(h.order) do
        local p = g.seats[seat]

        if h.bomb then
            p.wait = false
        else
            p.wait, p.post, p.missed = false, false, {}
        end
    end

    emit(g, { what = "shuffle" })
    sleep(g, E.PACE.shuffle)

    for _, seat in ipairs(h.order) do h.cards[seat] = {} end

    for round = 1, h.holes do
        for _, seat in ipairs(h.order) do h.cards[seat][round] = draw(h) end
    end

    for _, seat in ipairs(h.order) do
        call(g, "mine", seat, h.cards[seat])
        emit(g, { what = "deal", seat = seat })
        sleep(g, g.pace and g.pace.deal or E.PACE.deal)
    end

    if not h.bomb then
        if order then
            betting(g, h, order[1], order)
        elseif h.straddle then
            betting(g, h, after(g, h.straddle.seat, any))
        else
            betting(g, h, h.heads and h.button or after(g, h.bb, any))
        end
    end

    for k, street in ipairs(STREETS) do
        sweep(g, h)

        if liveCount(h) < 2 then break end

        if not h.runout and #actors(h) < 2 then
            h.runout = true

            for _, seat in ipairs(fromButton(g, h.button, h.live)) do
                if not h.shown[seat] then show(g, h, seat) end
            end

            if canTwice(h, k) then askTwice(g, h) end
        end

        if h.twice then
            runTwice(g, h, k)

            break
        end

        draw(h)

        for row = 1, #h.boards do lay(g, h, street, row) end

        if street[1] == "flop" then h.sawFlop = true end

        if not h.runout then betting(g, h, after(g, h.button, any)) end
    end

    sweep(g, h)

    if liveCount(h) > 1 then showdown(g, h) end

    award(g, h)
end

local function after_(g)
    local r = g.rules()
    local stand = {}

    for seat, p in pairs(g.seats) do
        if p.gone then
            g.seats[seat] = nil
        else
            if p.stack == 0 then p.out, p.broke = true, true end

            if not r.tourney and (p.out or (p.wait and (p.outHands or 0) > 0)) then
                p.outHands = (p.outHands or 0) + 1

                if (r.sitOut or 0) > 0 and p.outHands > r.sitOut then stand[#stand + 1] = p end
            end
        end
    end

    for _, p in ipairs(stand) do call(g, "stand", p) end

    changed(g)
end

function loop(g)
    while true do
        local h = start(g)

        if h then
            play(g, h)

            h.over = true
            g.last = { no = h.no, seed = h.seed, commit = h.commit, who = h.who }

            call(g, "act", { what = "seed", no = h.no, seed = h.seed, commit = h.commit, dealt = true })
            call(g, "act", { what = "done", no = h.no })
            call(g, "over", h)

            sleep(g, E.PACE.next)
            after_(g)
            g.phase = "idle"
        else
            g.phase = "idle"
            sleep(g, E.PACE.idle)
        end
    end
end

function E.voidHand(g)
    local h = g.hand

    if not h or h.over then return end

    h.over = true
    h.turn = nil
    h.ask = nil

    if h.awarded then return changed(g) end

    for seat, amount in pairs(h.put) do
        local p = g.seats[seat]

        if p and amount > 0 then
            if p.gone then call(g, "cashout", p, amount) else p.stack = p.stack + amount end
        end

        h.settled[seat] = true
    end

    h.put = {}

    call(g, "act", { what = "void", no = h.no })
    changed(g)
end

function E.close(g)
    E.voidHand(g)

    local out = {}

    for seat, p in pairs(g.seats) do
        if not p.gone and p.stack > 0 then out[#out + 1] = { p = p, amount = p.stack } end

        p.stack = 0
        g.seats[seat] = nil
    end

    g.co, g.waiting, g.closed = nil, nil, true

    return out
end

function E.snap(g, seat)
    local r = g.rules()
    local h = g.hand
    local seats = {}

    for _, s in ipairs(g.ring) do
        local p = g.seats[s]

        if p and not p.gone then
            seats[#seats + 1] = {
                seat = s, stack = p.stack, out = p.out, wait = p.wait, post = p.post, broke = p.broke == true,
                owes = p.missed.bb == true, bank = p.bank, name = p.name, straddle = p.straddle == true, away = p.away == true,
            }
        end
    end

    local turn = false

    if h and h.turn and not h.over then
        turn = {
            seat = h.turn.seat, can = h.turn.can, call = h.turn.call, min = h.turn.min, max = h.turn.max,
            endsIn = math.max(0, h.turn.endsAt - g.now), banked = h.turn.banked,
        }
    end

    local ask = false

    if h and h.ask and not h.over then
        local list = {}

        for s in pairs(h.ask.seats) do list[#list + 1] = s end

        table.sort(list)
        ask = { seats = list, yes = h.ask.yes, endsIn = math.max(0, h.ask.endsAt - g.now) }
    end

    local viewer = seat and g.seats[seat]

    if viewer and viewer.gone then viewer = nil end

    local mine = viewer and h and h.cards[seat] and h.who and h.who[seat] == viewer

    local last = false

    if g.last then
        local dealt = viewer and g.last.who and g.last.who[seat] == viewer

        last = { no = g.last.no, commit = g.last.commit, seed = dealt and g.last.seed or nil }
    end

    return {
        no = h and h.no or false, phase = g.phase, over = h and h.over or false, button = g.button or false,
        blinds = { r.sb, r.bb }, buyin = { r.buyMin, r.buyMax }, seats = seats, acts = h and h.acts or {},
        turn = turn, ask = ask, commit = h and h.commit or false, last = last,
        game = { holes = g.game.holes or 2, omaha = g.game.omaha or false, pot = g.game.pot or false, short = r.short == true },
        rules = {
            straddle = (not r.tourney and r.straddle) or false, bombEvery = (not r.tourney and r.bombEvery) or 0,
            runTwice = (not r.tourney and r.runTwice) or false, ante = r.ante or 0,
        },
        mine = mine and { seat = seat, cards = h.cards[seat] } or false,
    }
end
