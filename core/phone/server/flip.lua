casino = casino or {}

local P = casino.phone
local O = casino.originals
local R = P.rounds
local W = P.wallet
local S = P.seeds
local Q = P.maths
local T = P.steps

local LADDER = 20

local function flipNext(round)
    return O.hundredths(T.capped(round, Q.flipPay(round.steps + 1, round.edge)))
end

local function flipView(round)
    return { coins = round.coins, next = flipNext(round) }
end

P.VIEWS.flip = flipView

P.SHEETS.flip = function(edge)
    return { pays = T.ladder(P.TOP, LADDER, function(step) return Q.flipPay(step, edge) end) }
end

local function flip(round, call)
    local coin = Q.flipCoin(round.draw)

    round.coins[#round.coins + 1] = { side = coin, call = call }

    local function reveal() return { coin = coin, call = call, coins = round.coins } end

    if coin ~= call then
        local reply = T.lost(round, reveal)

        reply.hit = true

        return reply
    end

    return T.moved(round, Q.flipPay(round.steps + 1, round.edge), false, reveal, function()
        local view = flipView(round)

        view.coin, view.call = coin, call

        return view
    end)
end

P.on("flip_start", "flip", function(source, args)
    local call = P.oneOf(args.call, Q.FLIP_SIDES)

    if not call then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "flip", args.stake)

    if not round then return refused end

    round.coins = {}

    local reply = flip(round, call)

    if reply.live then
        R.keep(round)

        reply.balance = W.read(round.identifier)
    end

    return reply
end)

P.on("flip_call", "flip", function(source, args)
    local round = T.current(source, "flip", args)

    if not round then return P.no("phone_err_no_round") end

    local call = P.oneOf(args.call, Q.FLIP_SIDES)

    if not call then return P.no("phone_err_choice") end

    return flip(round, call)
end)

P.on("flip_cash", "flip", function(source, args)
    local round = T.current(source, "flip", args)

    if not round then return P.no("phone_err_no_round") end

    return T.cash(round, function() return { coins = round.coins } end)
end)

S.REPLAY.flip = function(next)
    local coins = {}

    for i = 1, LADDER do coins[i] = Q.flipCoin(next) end

    return { coins = coins }
end
