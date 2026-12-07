casino = casino or {}

local O = {}

casino.originals = O

local function hundredths(x)
    return math.floor(x * 100 + 1e-9) / 100
end

O.hundredths = hundredths

function O.payOf(stake, multiplier)
    return math.floor(stake * multiplier + 1e-9)
end

function O.wholeOf(value, u)
    local whole = math.floor(value + 1e-9)
    local cents = value - whole

    if cents <= 1e-9 then return whole end

    return whole + ((u or 1) < cents and 1 or 0)
end

function O.payRound(stake, multiplier, u)
    return O.wholeOf(stake * multiplier, u)
end

O.EDGE = 0.03

function O.stepPay(p, steps, edge)
    if steps <= 0 then return 1.0 end

    return (1 - edge) / p ^ steps
end

O.CRASH_TOP = 10000
O.CRASH_RATE = 0.00006

function O.crashPoint(u, edge)
    local point = (1 - edge) / (1 - u)

    if point < 1 then return 1.00 end

    return math.min(O.CRASH_TOP, hundredths(point))
end

function O.crashAt(ms)
    return math.exp(O.CRASH_RATE * math.max(0, ms))
end

function O.crashMs(x)
    return math.log(math.max(1, x)) / O.CRASH_RATE
end

function O.limbo(next, target, edge)
    local point = O.crashPoint(next(), edge)

    return point, point >= target
end

O.MINES_CELLS = 25

function O.minesLayout(next, mines)
    local cells = {}

    for i = 1, O.MINES_CELLS do cells[i] = i end

    casino.fair.shuffle(next, cells)

    local set = {}

    for i = 1, mines do set[cells[i]] = true end

    return set
end

local function clearChance(mines, picks)
    local chance = 1.0

    for i = 0, picks - 1 do
        chance = chance * (O.MINES_CELLS - mines - i) / (O.MINES_CELLS - i)
    end

    return chance
end

function O.minesPay(mines, picks, edge)
    if picks <= 0 then return 1.0 end

    return (1 - edge) / clearChance(mines, picks)
end

O.TOWER_ROWS = 9

O.TOWERS = {
    easy   = { tiles = 4, traps = 1 },
    medium = { tiles = 3, traps = 1 },
    hard   = { tiles = 2, traps = 1 },
    expert = { tiles = 3, traps = 2 },
    master = { tiles = 4, traps = 3 },
}

function O.towerLayout(next, level)
    local def = O.TOWERS[level]
    local rows = {}

    for row = 1, O.TOWER_ROWS do
        local doors = {}

        for i = 1, def.tiles do doors[i] = i end

        casino.fair.shuffle(next, doors)

        local set = {}

        for i = 1, def.traps do set[doors[i]] = true end

        rows[row] = set
    end

    return rows
end

function O.towerPay(level, rows, edge)
    if rows <= 0 then return 1.0 end

    local def = O.TOWERS[level]

    return (1 - edge) * (def.tiles / (def.tiles - def.traps)) ^ rows
end

O.CROSSWALK_LANES = 15
O.CROSSWALK = {
    calm    = { p = 0.90 },
    busy    = { p = 0.80 },
    rush    = { p = 0.65 },
    madness = { p = 0.50 },
}
O.CROSSWALK_CAP = 2500

O.BALLOON = {
    gentle = { p = 0.94, top = 80 },
    steady = { p = 0.90, top = 60 },
    wild   = { p = 0.80, top = 40 },
}
O.BALLOON_CAP = 5000

function O.stepSafe(next, p)
    return next() < p
end

O.HILO_RANKS = 13
O.HILO_TOP = 1000

function O.hiloCard(next)
    return casino.fair.int(next, 1, 52)
end

function O.hiloRank(card)
    return (card - 1) % O.HILO_RANKS + 1
end

function O.hiloSuit(card)
    return math.floor((card - 1) / O.HILO_RANKS) + 1
end

function O.hiloChance(rank, call)
    if call == "high" then return (O.HILO_RANKS - rank + 1) / O.HILO_RANKS end

    return rank / O.HILO_RANKS
end

function O.hiloWins(rank, nextRank, call)
    if call == "high" then return nextRank >= rank end

    return nextRank <= rank
end

function O.hiloStep(rank, call)
    return 1 / O.hiloChance(rank, call)
end

O.DICE_LOW, O.DICE_HIGH = 2, 98

function O.diceRoll(next)
    return casino.fair.int(next, 0, 9999) / 100
end

function O.diceChance(target, side)
    local steps = math.floor(target * 100 + 0.5)
    local hits = side == "under" and steps or 9999 - steps

    return hits / 10000
end

function O.diceWins(roll, target, side)
    if side == "under" then return roll < target end

    return roll > target
end

function O.dicePay(target, side, edge)
    return (1 - edge) / O.diceChance(target, side)
end

O.PLINKO = {
    [8]  = { low = { top = 6,  curve = 2.7 }, medium = { top = 13,  curve = 3.7 }, high = { top = 30,  curve = 5.6 } },
    [12] = { low = { top = 10, curve = 2.7 }, medium = { top = 33,  curve = 4.0 }, high = { top = 150, curve = 7.0 } },
    [16] = { low = { top = 16, curve = 2.8 }, medium = { top = 100, curve = 4.9 }, high = { top = 500, curve = 7.6 } },
}

function O.plinkoOdds(rows)
    local odds, ways = {}, 1.0

    for slot = 0, rows do
        odds[slot] = ways / 2 ^ rows
        ways = ways * (rows - slot) / (slot + 1)
    end

    return odds
end

function O.plinkoPays(rows, risk, edge)
    local def = O.PLINKO[rows][risk]
    local odds = O.plinkoOdds(rows)
    local bent, reach = 0.0, {}

    for slot = 0, rows do
        reach[slot] = (math.abs(2 * slot - rows) / rows) ^ def.curve
        bent = bent + odds[slot] * reach[slot]
    end

    local low = ((1 - edge) - def.top * bent) / (1 - bent)
    local pays = {}

    for slot = 0, rows do
        pays[slot] = low + (def.top - low) * reach[slot]
    end

    return pays
end

function O.plinkoDrop(next, rows)
    local path, slot = {}, 0

    for row = 1, rows do
        local right = next() < 0.5

        path[row] = right and 1 or 0

        if right then slot = slot + 1 end
    end

    return path, slot
end
