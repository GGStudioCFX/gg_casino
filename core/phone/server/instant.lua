casino = casino or {}

local P = casino.phone
local O = casino.originals
local R = P.rounds

local SIDES = { "over", "under" }
local PLINKO_ROWS = { 8, 12, 16 }
local PLINKO_RISKS = { "low", "medium", "high" }

local LIMBO_LOW = 1.01

P.SHEETS.dice = function(edge)
    local rows = {}

    for target = O.DICE_LOW, O.DICE_HIGH do
        rows[#rows + 1] = {
            over = { chance = O.diceChance(target, "over"), x = O.hundredths(O.dicePay(target, "over", edge)) },
            under = { chance = O.diceChance(target, "under"), x = O.hundredths(O.dicePay(target, "under", edge)) },
        }
    end

    return { low = O.DICE_LOW, high = O.DICE_HIGH, rows = rows }
end

P.on("dice_roll", "dice", function(source, args)
    local target = P.whole(args.target, O.DICE_LOW, O.DICE_HIGH)
    local side = P.oneOf(args.side, SIDES)

    if not target or not side then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "dice", args.stake, { target = target, side = side })

    if not round then return refused end

    local roll = O.diceRoll(round.draw)
    local won = O.diceWins(roll, target, side)

    round.steps = 1

    return R.finish(round, won and R.pay(round, O.dicePay(target, side, round.edge)) or 0, { roll = roll, target = target, side = side })
        or P.no("phone_err_no_round")
end)

P.SHEETS.limbo = function(edge)
    return { least = LIMBO_LOW, most = P.GAMES.limbo.top, back = 1 - edge }
end

P.on("limbo_roll", "limbo", function(source, args)
    local target = P.hundredth(args.target, LIMBO_LOW, P.GAMES.limbo.top)

    if not target then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "limbo", args.stake, { target = target })

    if not round then return refused end

    local point, won = O.limbo(round.draw, target, round.edge)

    round.steps = 1

    return R.finish(round, won and R.pay(round, target) or 0, { point = point, target = target }) or P.no("phone_err_no_round")
end)

P.SHEETS.plinko = function(edge)
    local sheet = { rows = PLINKO_ROWS, risks = PLINKO_RISKS, pays = {} }

    for _, rows in ipairs(PLINKO_ROWS) do
        local tables = {}

        for _, risk in ipairs(PLINKO_RISKS) do
            local pays, list = O.plinkoPays(rows, risk, edge), {}

            for slot = 0, rows do list[slot + 1] = O.hundredths(pays[slot]) end

            tables[risk] = list
        end

        sheet.pays["r" .. rows] = tables
    end

    return sheet
end

P.on("plinko_drop", "plinko", function(source, args)
    local rows = P.oneOf(args.rows, PLINKO_ROWS)
    local risk = P.oneOf(args.risk, PLINKO_RISKS)

    if not rows or not risk then return P.no("phone_err_choice") end

    local round, refused = R.begin(source, "plinko", args.stake, { rows = rows, risk = risk })

    if not round then return refused end

    local path, slot = O.plinkoDrop(round.draw, rows)
    local worth = O.plinkoPays(rows, risk, round.edge)[slot]

    round.steps = 1

    return R.finish(round, R.pay(round, worth), { path = path, slot = slot, rows = rows, risk = risk }) or P.no("phone_err_no_round")
end)
