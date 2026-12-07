casino = casino or {}

local TS = casino.tableSpin or {}

casino.tableSpin = TS

TS.REACH = 12.0
TS.METER = "tablespin:progressive"
TS.SEED = 25000
TS.RATE = 0.02
TS.FULL = 100

TS.HUB = { 0.0, 0.0, 2.2 }

TS.RINGS = {
    inner = {
        { label = "2X",  mult = 2,  weight = 26 },
        { label = "5X",  mult = 5,  weight = 14 },
        { label = "3X",  mult = 3,  weight = 18 },
        { label = "10X", mult = 10, weight = 11 },
        { label = "2X",  mult = 2,  weight = 26 },
        { label = "5X",  mult = 5,  weight = 14 },
        { label = "3X",  mult = 3,  weight = 18 },
        { label = "25X", mult = 25, weight = 6 },
    },
    middle = {
        { label = "SEAT 1", seat = 1, weight = 1 },
        { label = "SEAT 2", seat = 2, weight = 1 },
        { label = "SEAT 3", seat = 3, weight = 1 },
        { label = "SEAT 4", seat = 4, weight = 1 },
        { label = "SEAT 1", seat = 1, weight = 1 },
        { label = "SEAT 2", seat = 2, weight = 1 },
        { label = "SEAT 3", seat = 3, weight = 1 },
        { label = "SEAT 4", seat = 4, weight = 1 },
    },
    outer = {
        { label = "25X",     mult = 25,  weight = 38 },
        { label = "50X",     mult = 50,  weight = 16 },
        { label = "30X",     mult = 30,  weight = 30 },
        { label = "100X",    mult = 100, weight = 7 },
        { label = "25X",     mult = 25,  weight = 38 },
        { label = "75X",     mult = 75,  weight = 9 },
        { label = "40X",     mult = 40,  weight = 20 },
        { label = "250X",    mult = 250, weight = 2 },
        { label = "25X",     mult = 25,  weight = 38 },
        { label = "50X",     mult = 50,  weight = 16 },
        { label = "30X",     mult = 30,  weight = 30 },
        { label = "150X",    mult = 150, weight = 4 },
        { label = "25X",     mult = 25,  weight = 38 },
        { label = "75X",     mult = 75,  weight = 9 },
        { label = "40X",     mult = 40,  weight = 20 },
        { label = "JACKPOT", jackpot = true, weight = 1 },
    },
}

TS.ORDER = { "inner", "middle", "outer" }

TS.SHOW = {
    inner  = { from = 1500,  to = 7500 },
    middle = { from = 9000,  to = 14000 },
    outer  = { from = 15500, to = 23500 },
    pay    = 24000,
    ends   = 27500,
}

TS.TURNS = { inner = 3, middle = 3, outer = 4 }

function TS.angleOf(ring, k)
    return ((k or 1) - 1) * 360.0 / #TS.RINGS[ring]
end

local function int(next, lo, hi)
    return lo + math.floor(next() * (hi - lo + 1))
end

local function weighted(next, list)
    local total = 0

    for _, entry in ipairs(list) do total = total + entry.weight end

    local roll = int(next, 1, total)

    for index, entry in ipairs(list) do
        roll = roll - entry.weight

        if roll <= 0 then return index end
    end
end

function TS.draw(next)
    return weighted(next, TS.RINGS.inner), weighted(next, TS.RINGS.middle), weighted(next, TS.RINGS.outer)
end
