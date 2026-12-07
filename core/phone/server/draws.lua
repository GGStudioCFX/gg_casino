casino = casino or {}

local P = casino.phone
local O = casino.originals
local R = P.rounds
local S = P.seeds
local Q = P.maths

local function hundredths(list)
    local out = {}

    for index, x in ipairs(list) do out[index] = O.hundredths(x) end

    return out
end

P.SHEETS.keno = function(edge)
    local pays, odds = {}, {}

    for _, risk in ipairs(Q.KENO_RISKS) do
        local rows = {}

        for picks = 1, Q.KENO_MOST do rows[picks] = hundredths(Q.kenoPays(risk, picks, edge)) end

        pays[risk] = rows
    end

    for picks = 1, Q.KENO_MOST do odds[picks] = Q.kenoOdds(picks) end

    return { numbers = Q.KENO_NUMBERS, drawn = Q.KENO_DRAWN, most = Q.KENO_MOST, risks = Q.KENO_RISKS, pays = pays, odds = odds }
end

P.on("keno_play", "keno", function(source, args)
    local risk = P.oneOf(args.risk, Q.KENO_RISKS)
    local picks = Q.kenoPicks(args.picks)

    if not risk or not picks then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "keno", args.stake, { risk = risk, picks = picks })

    if not round then return refused end

    local drawn = Q.kenoDraw(round.draw)
    local hits, count = Q.kenoHits(picks, drawn)
    local worth = Q.kenoPays(risk, #picks, round.edge)[count + 1]

    round.steps = 1

    return R.finish(round, R.pay(round, worth), { drawn = drawn, hits = hits, count = count, picks = picks, risk = risk })
        or P.no("phone_err_no_round")
end)

S.REPLAY.keno = function(next)
    return { drawn = Q.kenoDraw(next) }
end

P.SHEETS.wheel = function(edge)
    local layouts = {}

    for _, risk in ipairs(Q.WHEEL_RISKS) do
        local sizes = {}

        for _, count in ipairs(Q.WHEEL_COUNTS) do sizes["s" .. count] = hundredths(Q.wheelLayout(risk, count, edge)) end

        layouts[risk] = sizes
    end

    return { risks = Q.WHEEL_RISKS, counts = Q.WHEEL_COUNTS, layouts = layouts }
end

P.on("wheel_spin", "wheel", function(source, args)
    local risk = P.oneOf(args.risk, Q.WHEEL_RISKS)
    local count = P.oneOf(args.segments, Q.WHEEL_COUNTS)

    if not risk or not count then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "wheel", args.stake, { risk = risk, segments = count })

    if not round then return refused end

    local segment = Q.wheelSpin(round.draw, count)
    local worth = Q.wheelLayout(risk, count, round.edge)[segment]

    round.steps = 1

    return R.finish(round, R.pay(round, worth), { segment = segment, risk = risk, segments = count })
        or P.no("phone_err_no_round")
end)

S.REPLAY.wheel = function(next, args)
    local risk = P.oneOf(args.risk, Q.WHEEL_RISKS)
    local count = P.oneOf(args.segments, Q.WHEEL_COUNTS)

    if not risk or not count then return nil end

    local segment = Q.wheelSpin(next, count)

    return { segment = segment, x = O.hundredths(Q.wheelLayout(risk, count, args.edge)[segment]) }
end

P.SHEETS.diamonds = function(edge)
    local pays, chances = {}, {}
    local all = Q.GEM_COLOURS ^ Q.GEMS

    for pattern, x in pairs(Q.gemPays(edge)) do pays[pattern] = O.hundredths(x) end
    for pattern, ways in pairs(Q.GEM_WAYS) do chances[pattern] = ways / all end

    return { colours = Q.GEM_COLOURS, gems = Q.GEMS, patterns = Q.GEM_PATTERNS, pays = pays, chances = chances }
end

P.on("diamonds_play", "diamonds", function(source, args)
    local round, refused = R.begin(source, "diamonds", args.stake)

    if not round then return refused end

    local gems = Q.gemDraw(round.draw)
    local pattern = Q.gemPattern(gems)

    round.steps = 1

    return R.finish(round, R.pay(round, Q.gemPays(round.edge)[pattern]), { gems = gems, pattern = pattern })
        or P.no("phone_err_no_round")
end)

S.REPLAY.diamonds = function(next)
    local gems = Q.gemDraw(next)

    return { gems = gems, pattern = Q.gemPattern(gems) }
end

local MOST_CHIPS = 1000000000

P.SHEETS.roulette = function()
    local backs = {}

    for kind, rule in pairs(Q.ROULETTE_BETS) do backs[kind] = rule.back end

    return { edge = Q.ROULETTE_EDGE, wheel = Q.ROULETTE_WHEEL, reds = Q.ROULETTE_REDS, backs = backs, spots = Q.ROULETTE_SPOTS }
end

P.on("roulette_spin", "roulette", function(source, args)
    local bets, total = Q.rouletteBets(args.bets, MOST_CHIPS)

    if not bets then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "roulette", total, { bets = bets })

    if not round then return refused end

    round.edge = Q.ROULETTE_EDGE

    local pocket = Q.rouletteSpin(round.draw)
    local paid, won = Q.roulettePay(bets, pocket)

    round.steps = 1

    return R.finish(round, paid, { pocket = pocket, bets = bets, winners = won }) or P.no("phone_err_no_round")
end)

S.REPLAY.roulette = function(next)
    return { pocket = Q.rouletteSpin(next) }
end
