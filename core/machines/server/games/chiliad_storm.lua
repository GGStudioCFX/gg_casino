casino = casino or {}

local E = casino.slotEngine

E.BETS.chiliad_storm = E.BETS.chiliad_storm or { 20, 50, 100, 250, 500, 1000 }

local G = { id = "chiliad_storm", cabinet = "grand", bets = E.BETS.chiliad_storm }

E.games.chiliad_storm = G

G.COLS, G.ROWS = 6, 5
G.LEAST = 8
G.MAX_WIN = 5000
G.TRIGGER = 4
G.FREE = 15
G.RETRIGGER = 3
G.MORE = 5

G.PACE = {
    burst = 380,
    tumble = 620,
    orb = 420,
    multiply = 900,
    peaks = 900,
    outro = 2400,
}

G.ORDER = { "CROWN", "EAGLE", "HOURGLASS", "RING", "GARNET", "AQUA", "CITRINE", "PERIDOT" }

G.PAYS = {
    CROWN     = { 120, 300, 600, 1600 },
    EAGLE     = { 50, 120, 300, 800 },
    HOURGLASS = { 30, 80, 200, 500 },
    RING      = { 25, 50, 160, 300 },
    GARNET    = { 16, 30, 120, 240 },
    AQUA      = { 12, 25, 100, 200 },
    CITRINE   = { 8, 16, 80, 160 },
    PERIDOT   = { 5, 12, 60, 120 },
}

G.BANDS = { 8, 10, 12, 15 }

G.CELLS = E.weights({
    { "CROWN", 140 }, { "EAGLE", 164 }, { "HOURGLASS", 190 }, { "RING", 212 },
    { "GARNET", 240 }, { "AQUA", 260 }, { "CITRINE", 280 }, { "PERIDOT", 300 },
    { "PEAK", 31 }, { "ORB", 7 },
})

G.FREE_CELLS = E.weights({
    { "CROWN", 70 }, { "EAGLE", 82 }, { "HOURGLASS", 95 }, { "RING", 106 },
    { "GARNET", 120 }, { "AQUA", 130 }, { "CITRINE", 140 }, { "PERIDOT", 150 },
    { "PEAK", 13 }, { "ORB", 19 },
})

G.ORBS = E.weights({
    { 2, 3003 }, { 3, 2200 }, { 4, 1500 }, { 5, 1100 }, { 6, 700 }, { 8, 500 }, { 10, 380 }, { 12, 220 },
    { 15, 150 }, { 20, 100 }, { 25, 70 }, { 50, 45 }, { 100, 20 }, { 250, 8 }, { 500, 4 },
})

G.FREE_ORBS = E.weights({
    { 2, 3200 }, { 3, 2000 }, { 4, 1400 }, { 5, 1100 }, { 6, 700 }, { 8, 550 }, { 10, 450 }, { 12, 250 },
    { 15, 160 }, { 20, 100 }, { 25, 60 }, { 50, 20 }, { 100, 7 }, { 250, 2 }, { 500, 1 },
})

G.MODES = {
    base = { cells = G.CELLS, orbs = G.ORBS },
    free = { cells = G.FREE_CELLS, orbs = G.FREE_ORBS },
}

G.ORB_X = {}

for _, x in ipairs(G.ORBS.values) do G.ORB_X["ORB" .. x] = x end

function G.payOf(sym, count)
    local pays, band = G.PAYS[sym], 0

    for i, least in ipairs(G.BANDS) do
        if count >= least then band = i end
    end

    return band > 0 and pays[band] or 0
end

function G.setup(ctx)
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet }
end

local function cell(ctx, mode)
    local sym = E.pick(ctx.next, mode.cells)

    if sym == "ORB" then return "ORB" .. E.pick(ctx.next, mode.orbs) end

    return sym
end

function G.grid(ctx, mode)
    local grid = {}

    for c = 1, G.COLS do
        grid[c] = {}

        for r = 1, G.ROWS do grid[c][r] = cell(ctx, mode) end
    end

    return grid
end

local function copy(grid)
    local out = {}

    for c = 1, #grid do out[c] = table.move(grid[c], 1, #grid[c], 1, {}) end

    return out
end

local function cellsOf(grid, test)
    local list = {}

    for c = 1, G.COLS do
        for r = 1, G.ROWS do
            if test(grid[c][r]) then list[#list + 1] = { c, r } end
        end
    end

    return list
end

function G.peaks(grid)
    return cellsOf(grid, function(sym) return sym == "PEAK" end)
end

function G.orbs(grid)
    local list, sum = {}, 0

    for _, at in ipairs(cellsOf(grid, function(sym) return G.ORB_X[sym] ~= nil end)) do
        local x = G.ORB_X[grid[at[1]][at[2]]]

        list[#list + 1] = { c = at[1], r = at[2], x = x }
        sum = sum + x
    end

    return list, sum
end

function G.hits(grid, bet)
    local at = {}

    for c = 1, G.COLS do
        for r = 1, G.ROWS do
            local sym = grid[c][r]

            if G.PAYS[sym] then
                at[sym] = at[sym] or {}
                at[sym][#at[sym] + 1] = { c, r }
            end
        end
    end

    local hits = {}

    for _, sym in ipairs(G.ORDER) do
        local cells = at[sym]

        if cells and #cells >= G.LEAST then
            hits[#hits + 1] = { cells = cells, sym = sym, count = #cells, pay = E.chips(G.payOf(sym, #cells) * bet / 20) }
        end
    end

    return hits
end

function G.tumble(ctx, grid, mode, room)
    local steps, total = {}, 0

    while total < room do
        local hits = G.hits(grid, ctx.bet)

        if #hits == 0 then break end

        local win, remove = 0, {}

        for _, hit in ipairs(hits) do
            win = win + hit.pay

            for _, at in ipairs(hit.cells) do remove[#remove + 1] = at end
        end

        win = math.min(win, room - total)
        total = total + win

        local fall = E.cascade(grid, G.ROWS, remove, function() return cell(ctx, mode) end)
        steps[#steps + 1] = { hits = hits, remove = remove, fall = fall, win = win }
    end

    return steps, total
end

local function orbPace(n)
    return n > 4 and math.floor(4 * G.PACE.orb / n) or G.PACE.orb
end

local function playSpin(ctx, tl, round, grid, mode, room, storm)
    local part = storm and "feature" or "base"
    local steps, base = G.tumble(ctx, grid, mode, room)

    for _, step in ipairs(steps) do
        E.win(tl, round, step.win, part, step.hits, E.PACE.show)
        tl:add("burst", { cells = step.remove })
        tl:wait(G.PACE.burst)
        tl:add("tumble", { fall = step.fall })
        tl:wait(G.PACE.tumble)
    end

    local orbs, sum = G.orbs(grid)
    local mult = sum

    if storm or base > 0 then
        local run, each = 0, orbPace(#orbs)

        for _, orb in ipairs(orbs) do
            run = run + orb.x

            local event = { c = orb.c, r = orb.r, x = orb.x, sum = run }

            if storm then
                storm.x = storm.x + orb.x
                event.storm = storm.x
            end

            tl:add("orb", event)
            tl:wait(each)
        end
    end

    if storm then mult = storm.x end

    if base == 0 or mult < 2 or base >= room then return base end

    local amount = math.min(base * mult, room)
    local cells = {}

    for _, orb in ipairs(orbs) do cells[#cells + 1] = { orb.c, orb.r } end

    tl:add("multiply", { base = base, mult = mult, amount = amount, max = amount >= room or nil })
    tl:wait(G.PACE.multiply)
    E.win(tl, round, amount - base, part, { { cells = cells, sym = "ORB", count = #cells, mult = mult, pay = amount - base } })

    return amount
end

local function showPeaks(tl, peaks)
    tl:add("scatter", { cells = peaks, count = #peaks })
    tl:wait(G.PACE.peaks)
end

local function freeSpins(ctx, tl, round, mode, room, paid)
    local storm = { x = 0 }
    local left, n, won = G.FREE, 0, 0

    round.feature = "free"

    tl:add("fs_start", { spins = left })
    tl:wait(E.PACE.intro)

    while left > 0 and paid < room do
        n, left = n + 1, left - 1

        tl:add("fs_spin", { n = n, left = left, storm = storm.x })
        tl:wait(E.PACE.first)

        local grid = G.grid(ctx, mode)

        tl:add("land", { grid = copy(grid) })
        tl:wait(E.PACE.settle)

        local got = playSpin(ctx, tl, round, grid, mode, room - paid, storm)

        paid, won = paid + got, won + got

        local peaks = G.peaks(grid)

        if #peaks >= G.RETRIGGER and paid < room then
            left = left + G.MORE

            showPeaks(tl, peaks)
            tl:add("fs_more", { spins = G.MORE, left = left })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = won, storm = storm.x, spins = n, max = paid >= room or nil })
    tl:wait(G.PACE.outro)

    return paid
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local base = G.MODES.base

    tl:add("spin")
    tl:wait(E.PACE.first)

    local grid = G.grid(ctx, base)

    tl:add("land", { grid = copy(grid) })
    tl:wait(E.PACE.settle)

    local paid = playSpin(ctx, tl, round, grid, base, room)

    local peaks = G.peaks(grid)

    if #peaks >= G.TRIGGER and paid < room then
        showPeaks(tl, peaks)
        freeSpins(ctx, tl, round, G.MODES.free, room, paid)
    end

    return E.close(tl, round)
end
