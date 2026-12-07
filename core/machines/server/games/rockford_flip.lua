casino = casino or {}

local E = casino.slotEngine

E.BETS.rockford_flip = E.BETS.rockford_flip or { 50, 100, 250, 500, 1000 }

local G = { id = "rockford_flip", cabinet = "grand", bets = E.BETS.rockford_flip }

E.games.rockford_flip = G

G.REELS, G.ROWS = 5, 4
G.UNIT = 50
G.HALF = 2
G.MAX_WIN = 5000
G.FREE = 8
G.SCATTER_REELS = { 2, 3, 4 }

G.PACE = {
    hammer = 1100,
    hammerEach = 80,
    hold = 650,
    scatter = 1300,
    maxwin = 1500,
    outro = 2600,
}

G.ORDER = { "KEYS", "TOOLBOX", "PAINT", "BARROW", "A", "K", "Q", "J", "TEN" }

G.PAYS = {
    KEYS    = { [3] = 60, [4] = 250, [5] = 1000 },
    TOOLBOX = { [3] = 50, [4] = 175, [5] = 600 },
    PAINT   = { [3] = 35, [4] = 120, [5] = 400 },
    BARROW  = { [3] = 30, [4] = 100, [5] = 300 },
    A       = { [3] = 16, [4] = 50, [5] = 150 },
    K       = { [3] = 16, [4] = 50, [5] = 150 },
    Q       = { [3] = 12, [4] = 35, [5] = 120 },
    J       = { [3] = 10, [4] = 35, [5] = 100 },
    TEN     = { [3] = 10, [4] = 30, [5] = 100 },
}

G.LINES = {
    { 1, 1, 1, 1, 1 }, { 2, 2, 2, 2, 2 }, { 3, 3, 3, 3, 3 }, { 4, 4, 4, 4, 4 },
    { 1, 2, 3, 2, 1 }, { 2, 3, 4, 3, 2 }, { 3, 2, 1, 2, 3 }, { 4, 3, 2, 3, 4 },
    { 1, 2, 1, 2, 1 }, { 2, 1, 2, 1, 2 }, { 3, 4, 3, 4, 3 }, { 4, 3, 4, 3, 4 },
    { 2, 3, 2, 3, 2 }, { 3, 2, 3, 2, 3 }, { 1, 1, 2, 1, 1 }, { 2, 2, 1, 2, 2 },
    { 3, 3, 4, 3, 3 }, { 4, 4, 3, 4, 4 }, { 2, 2, 3, 2, 2 }, { 3, 3, 2, 3, 3 },
    { 1, 2, 2, 2, 1 }, { 2, 1, 1, 1, 2 }, { 3, 4, 4, 4, 3 }, { 4, 3, 3, 3, 4 },
    { 2, 3, 3, 3, 2 }, { 3, 2, 2, 2, 3 }, { 1, 1, 1, 2, 3 }, { 4, 4, 4, 3, 2 },
    { 3, 2, 1, 1, 1 }, { 2, 3, 4, 4, 4 }, { 1, 2, 3, 4, 4 }, { 4, 3, 2, 1, 1 },
    { 1, 1, 2, 3, 4 }, { 4, 4, 3, 2, 1 }, { 2, 1, 2, 3, 2 }, { 3, 4, 3, 2, 3 },
    { 1, 3, 1, 3, 1 }, { 4, 2, 4, 2, 4 }, { 2, 4, 2, 4, 2 }, { 3, 1, 3, 1, 3 },
}

G.TIER_NAMES = { "SHACK", "BUNGALOW", "VILLA", "MANSION" }
G.TOP = 4

G.VALUE_SPEC = {
    { { 1, 40 }, { 2, 35 }, { 3, 15 }, { 4, 10 } },
    { { 4, 40 }, { 6, 30 }, { 8, 20 }, { 10, 10 } },
    { { 10, 35 }, { 16, 30 }, { 20, 20 }, { 30, 10 }, { 40, 5 } },
    { { 50, 62 }, { 100, 28 }, { 200, 8 }, { 500, 2 } },
}

G.SPEC = {
    base = {
        syms = {
            { "KEYS", 2 }, { "KEYS", 1, 3 }, { "TOOLBOX", 2 }, { "TOOLBOX", 1, 3 }, { "PAINT", 3 }, { "PAINT", 1, 3 },
            { "BARROW", 3 }, { "BARROW", 1, 3 }, { "A", 5 }, { "A", 1, 4 }, { "K", 5 }, { "K", 1, 4 },
            { "Q", 6 }, { "Q", 1, 4 }, { "J", 6 }, { "J", 1, 4 }, { "TEN", 6 }, { "TEN", 1, 4 },
        },
        specials = {
            { "WILD", { 0, 1, 1, 1, 0 } },
            { "WILD", { 0, 1, 1, 1, 0 }, 4 },
            { "A", { 1, 0, 0, 0, 0 } },
            { "J", { 0, 1, 1, 1, 0 } },
            { "HOUSE", { 3, 3, 3, 3, 0 } },
            { "HAMMER", { 2, 2, 2, 2, 0 } },
            { "SOLD", { 0, 0, 0, 0, 2 } },
            { "BLUEPRINT", { 0, 4, 3, 4, 0 } },
        },
        tiers = { { 1, 855 }, { 2, 108 }, { 3, 31 }, { 4, 6 } },
    },
    free = {
        syms = {
            { "KEYS", 2 }, { "TOOLBOX", 2 }, { "PAINT", 3 }, { "BARROW", 3 }, { "A", 5 }, { "K", 5 },
            { "Q", 6 }, { "J", 7 }, { "TEN", 6 },
        },
        specials = {
            { "WILD", { 0, 2, 2, 2, 0 } },
            { "HOUSE", { 2, 2, 2, 2, 0 } },
            { "HAMMER", { 1, 1, 1, 1, 0 } },
            { "SOLD", { 0, 0, 0, 0, 2 } },
        },
        tiers = { { 1, 780 }, { 2, 170 }, { 3, 40 }, { 4, 10 } },
    },
}

local SPACED = { HAMMER = true, SOLD = true, BLUEPRINT = true }

local function spaced(strip, name)
    local n = #strip

    for _ = 1, 4 * n do
        local moved = false

        for i = 1, n do
            if SPACED[strip[i]] then
                for d = 1, G.ROWS - 1 do
                    local j = (i + d - 1) % n + 1

                    if strip[j] == strip[i] then
                        local k = (j + 1) % n + 1

                        strip[j], strip[k] = strip[k], strip[j]
                        moved = true
                    end
                end
            end
        end

        if not moved then return strip end
    end

    error(("rockford_flip strip %s: specials not spaced"):format(name))
end

local function reel(mode, spec, n)
    local list = {}

    for i, entry in ipairs(spec.syms) do list[i] = entry end

    for _, entry in ipairs(spec.specials) do
        if entry[2][n] > 0 then list[#list + 1] = { entry[1], entry[2][n], entry[3] } end
    end

    local name = "rockford_flip:" .. mode .. ":" .. n

    return spaced(E.strip(name, list), name)
end

G.MODES = {}

function G.build()
    G.VALUES = {}

    for t, spec in ipairs(G.VALUE_SPEC) do G.VALUES[t] = E.weights(spec) end

    for mode, spec in pairs(G.SPEC) do
        local strips = {}

        for n = 1, G.REELS do strips[n] = reel(mode, spec, n) end

        G.MODES[mode] = { name = mode, strips = strips, tiers = E.weights(spec.tiers) }
    end
end

G.build()

local HAMMER = { HAMMER = true }
local SOLD = { SOLD = true }
local BLUEPRINT = { BLUEPRINT = true }

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, lines = #G.LINES }
end

function G.house(next, t, bet)
    local values = G.VALUES[t]
    local halves = E.pick(next, values)

    return { s = "HOUSE", t = t, v = halves * (bet // G.HALF) }
end

function G.housesOf(cols)
    local list = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if E.nameOf(cell) == "HOUSE" then list[#list + 1] = { c, r } end
        end
    end

    return list
end

local function snapshot(cols, list)
    local out = {}

    for i, at in ipairs(list) do
        local cell = cols[at[1]][at[2]]

        out[i] = { c = at[1], r = at[2], t = cell.t, v = cell.v }
    end

    return out
end

local function sumOf(cols, list)
    local sum = 0

    for _, at in ipairs(list) do sum = sum + cols[at[1]][at[2]].v end

    return sum
end

local function lift(ctx, cols, list)
    for _, at in ipairs(list) do
        local cell = cols[at[1]][at[2]]

        if cell.t < G.TOP then cols[at[1]][at[2]] = G.house(ctx.next, cell.t + 1, ctx.bet) end
    end
end

function G.screen(ctx, m, held)
    local cols = E.spin(ctx.next, m.strips, G.ROWS)

    for c, col in ipairs(cols) do
        for r = 1, G.ROWS do
            local keep = held and held[c * 16 + r]

            if keep then
                col[r] = keep
            elseif col[r] == "HOUSE" then
                col[r] = G.house(ctx.next, E.pick(ctx.next, m.tiers), ctx.bet)
            end
        end
    end

    return cols
end

function G.pays(cols, bet)
    return E.lines(cols, G.LINES, G.PAYS, bet // G.UNIT, "WILD")
end

local function slowReels(cols, worth, bet, rich)
    local slow = {}

    if #E.find({ cols[2] }, BLUEPRINT) > 0 and #E.find({ cols[3] }, BLUEPRINT) > 0 then slow[4] = true end
    if worth >= rich * bet then slow[5] = true end

    return slow
end

local function hammers(ctx, tl, cols, list)
    for _, at in ipairs(E.find(cols, HAMMER)) do
        if #list == 0 then return end

        lift(ctx, cols, list)

        tl:add("hammer", { cell = { at[1], at[2] }, houses = snapshot(cols, list) })
        tl:wait(G.PACE.hammer + G.PACE.hammerEach * #list)
    end
end

local function sold(tl, round, cols, list, room, part, dur)
    local signs = E.find(cols, SOLD)

    if #signs == 0 or #list == 0 or round.win >= room then return round.win >= room end

    local cells = {}

    for i, at in ipairs(list) do cells[i] = { at[1], at[2] } end

    local amount = math.min(sumOf(cols, list), room - round.win)

    tl:add("sold", { cell = { signs[1][1], signs[1][2] }, cells = cells, amount = amount })
    tl:wait(E.PACE.collect + E.PACE.collectEach * #cells)
    E.win(tl, round, amount, part, { { cells = cells, sym = "HOUSE", count = #cells, pay = amount } }, dur)

    return round.win >= room
end

local function maxed(tl, round)
    tl:add("maxwin", { amount = round.win })
    tl:wait(G.PACE.maxwin)
end

local function baseGame(ctx, tl, round, room)
    local m = G.MODES.base
    local cols = G.screen(ctx, m)

    local list = G.housesOf(cols)

    local work = E.timeline()
    local shown = {}

    for c, col in ipairs(cols) do shown[c] = table.move(col, 1, #col, 1, {}) end

    hammers(ctx, work, cols, list)

    E.stops(tl, shown, slowReels(shown, sumOf(cols, list), ctx.bet, 10))
    tl:wait(E.PACE.settle)

    for _, event in ipairs(work.list) do
        tl:add(event.t, { cell = event.cell, houses = event.houses })
        tl:wait(G.PACE.hammer + G.PACE.hammerEach * #event.houses)
    end

    local blueprints = E.find(cols, BLUEPRINT)
    local trigger = #blueprints >= #G.SCATTER_REELS
    local hasSold = #E.find(cols, SOLD) > 0 and #list > 0

    local hits, total = G.pays(cols, ctx.bet)

    total = math.min(total, room)

    if total > 0 then E.win(tl, round, total, "base", hits, (hasSold or trigger) and E.PACE.show or nil) end

    local full = round.win >= room

    if not full then full = sold(tl, round, cols, list, room, "base", trigger and E.PACE.show or nil) end
    if full then maxed(tl, round) end

    return trigger and not full and blueprints or nil, full
end

local function freeGames(ctx, tl, round, room)
    local m = G.MODES.free
    local held, list = {}, {}
    local left, n, won, full = G.FREE, 0, 0, false

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE })
    tl:wait(E.PACE.intro)

    while left > 0 and not full do
        n, left = n + 1, left - 1

        tl:add("fs_spin", { n = n, left = left, held = #list })

        local cols = G.screen(ctx, m, held)

        local new = {}

        for _, at in ipairs(G.housesOf(cols)) do
            local key = at[1] * 16 + at[2]

            if not held[key] then new[#new + 1] = at end

            held[key] = true
        end

        list = G.housesOf(cols)

        local shown = {}

        for c, col in ipairs(cols) do shown[c] = table.move(col, 1, #col, 1, {}) end

        local work = E.timeline()

        hammers(ctx, work, cols, list)

        E.stops(tl, shown, slowReels(shown, sumOf(cols, list), ctx.bet, 50))
        tl:wait(E.PACE.settle)

        if #new > 0 then
            tl:add("hold", { houses = snapshot(shown, new), held = #list })
            tl:wait(G.PACE.hold)
        end

        for _, event in ipairs(work.list) do
            tl:add(event.t, { cell = event.cell, houses = event.houses })
            tl:wait(G.PACE.hammer + G.PACE.hammerEach * #event.houses)
        end

        for _, at in ipairs(list) do held[at[1] * 16 + at[2]] = cols[at[1]][at[2]] end

        local before = round.win
        local hits, total = G.pays(cols, ctx.bet)

        total = math.min(total, room - round.win)

        if total > 0 then E.win(tl, round, total, "feature", hits, E.PACE.show) end

        full = round.win >= room

        if not full then full = sold(tl, round, cols, list, room, "feature", E.PACE.show) end

        won = won + round.win - before

        if full then maxed(tl, round) end
    end

    tl:add("fs_end", { total = won, held = #list, max = full or nil })
    tl:wait(G.PACE.outro)
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet

    tl:add("spin")

    local blueprints = baseGame(ctx, tl, round, room)

    if blueprints then
        tl:add("scatter", { cells = blueprints, count = #blueprints })
        tl:wait(G.PACE.scatter)

        freeGames(ctx, tl, round, room)
    end

    return E.close(tl, round)
end
