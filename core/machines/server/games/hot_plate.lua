casino = casino or {}

local E = casino.slotEngine

E.BETS.hot_plate = E.BETS.hot_plate or { 50, 100, 250, 500, 1000 }

local G = { id = "hot_plate", cabinet = "grand", bets = E.BETS.hot_plate }

E.games.hot_plate = G

G.REELS, G.ROWS = 5, 3
G.UNIT = 50
G.MAX_WIN = 2000
G.FREE = 8
G.TRIGGER = 3
G.TOP = 9
G.TEASE = 5

G.LADDER = { [3] = 1, [4] = 3, [5] = 10, [6] = 50, [7] = 200, [8] = 1000, [9] = 2000 }

G.WORTH = { PLATE = 1, GOLD = 2 }

G.PACE = { plates = 1100, pies = 1300, intro = 2400, maxwin = 1500, outro = 2800, slow = 1000 }

G.ORDER = { "SEVEN", "JUKEBOX", "CUP", "BAR3", "BAR", "CHERRY", "SHAKE", "BURGER", "DONUT", "FRIES" }

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 3, 3 }, { 3, 3, 2, 1, 1 }, { 2, 1, 1, 1, 2 }, { 2, 3, 3, 3, 2 }, { 1, 2, 2, 2, 1 },
    { 3, 2, 2, 2, 3 }, { 2, 1, 2, 3, 2 }, { 2, 3, 2, 1, 2 }, { 1, 2, 1, 2, 1 }, { 3, 2, 3, 2, 3 },
    { 2, 2, 1, 2, 2 }, { 2, 2, 3, 2, 2 }, { 1, 1, 3, 1, 1 }, { 3, 3, 1, 3, 3 }, { 1, 3, 1, 3, 1 },
    { 3, 1, 3, 1, 3 }, { 1, 3, 3, 3, 1 }, { 3, 1, 1, 1, 3 }, { 2, 1, 3, 1, 2 }, { 2, 3, 1, 3, 2 },
    { 1, 1, 2, 1, 1 }, { 3, 3, 2, 3, 3 }, { 1, 2, 3, 3, 3 }, { 3, 2, 1, 1, 1 }, { 2, 1, 2, 1, 2 },
}

G.PAYS = {
    SEVEN   = { [3] = 150, [4] = 500, [5] = 2500 },
    JUKEBOX = { [3] = 100, [4] = 250, [5] = 1000 },
    CUP     = { [3] = 50, [4] = 150, [5] = 600 },
    BAR3    = { [3] = 40, [4] = 100, [5] = 400 },
    BAR     = { [3] = 40, [4] = 80, [5] = 250 },
    CHERRY  = { [3] = 22, [4] = 60, [5] = 200 },
    SHAKE   = { [3] = 15, [4] = 40, [5] = 120 },
    BURGER  = { [3] = 15, [4] = 40, [5] = 120 },
    DONUT   = { [3] = 15, [4] = 30, [5] = 80 },
    FRIES   = { [3] = 15, [4] = 30, [5] = 80 },
}

local function reel(cells, marks)
    return { cells = cells, marks = marks or {} }
end

local function lines(s, j, c, b3, b, ch, sh, bu, d, f, wild)
    return { { "SEVEN", s }, { "JUKEBOX", j }, { "CUP", c }, { "BAR3", b3 }, { "BAR", b }, { "CHERRY", ch },
        { "SHAKE", sh }, { "BURGER", bu }, { "DONUT", d }, { "FRIES", f }, { "WILD", wild or 0 } }
end

local PIE, PLATE, GOLD, PAIR, TRIO = { "PIE" }, { "PLATE" }, { "GOLD" }, { "PLATE", 2 }, { "PLATE", 3 }

G.SPEC = {
    base = {
        reel(lines(2, 3, 3, 4, 4, 5, 6, 6, 6, 6), { PLATE, PAIR }),
        reel(lines(2, 3, 3, 4, 4, 5, 5, 5, 4, 4, 3), { PIE, PLATE, PIE, PAIR, PIE }),
        reel(lines(2, 3, 3, 4, 4, 5, 5, 5, 5, 5, 3), { PIE, PLATE, PIE, PIE }),
        reel(lines(2, 3, 3, 4, 4, 5, 5, 5, 4, 4, 3), { PIE, PLATE, PIE, PAIR, PIE }),
        reel(lines(2, 3, 3, 4, 4, 5, 6, 6, 6, 6), { PLATE, PAIR }),
    },
    free = {
        reel(lines(2, 3, 3, 4, 4, 5, 5, 5, 5, 5), { PLATE, PAIR, GOLD }),
        reel(lines(2, 3, 3, 4, 4, 4, 4, 4, 4, 4, 3), { PLATE, PAIR, PLATE, GOLD, PLATE }),
        reel(lines(2, 3, 3, 4, 4, 4, 4, 4, 4, 4, 3), { PLATE, TRIO, PLATE, GOLD, PLATE }),
        reel(lines(2, 3, 3, 4, 4, 4, 4, 4, 4, 4, 3), { PLATE, PAIR, PLATE, GOLD, PLATE }),
        reel(lines(2, 3, 3, 4, 4, 5, 5, 5, 5, 5), { PLATE, PAIR, GOLD }),
    },
}

function G.build(name, spec)
    local cells = {}

    for _, entry in ipairs(spec.cells) do
        if entry[2] > 0 then cells[#cells + 1] = entry end
    end

    local strip = E.strip(name, cells)
    local marks = spec.marks

    if #marks == 0 then return strip end

    local out, every, k = {}, #strip // #marks, 0

    for i, sym in ipairs(strip) do
        if (i - 1) % every == 0 and k < #marks then
            k = k + 1

            for _ = 1, marks[k][2] or 1 do out[#out + 1] = marks[k][1] end
        end

        out[#out + 1] = sym
    end

    return out
end

function G.rebuild()
    G.STRIPS = {}

    for set, reels in pairs(G.SPEC) do
        G.STRIPS[set] = {}

        for k, spec in ipairs(reels) do G.STRIPS[set][k] = G.build(("hot_plate:%s:%d"):format(set, k), spec) end
    end
end

G.rebuild()

function G.count(cols)
    local count, cells = 0, {}

    for c, col in ipairs(cols) do
        for r, sym in ipairs(col) do
            local worth = G.WORTH[sym]

            if worth then
                count = count + worth
                cells[#cells + 1] = { c, r }
            end
        end
    end

    return count, cells
end

function G.rungOf(count, bet)
    local rung = math.min(count, G.TOP)

    if rung < 3 then return 0, 0 end

    return rung, G.LADDER[rung] * bet
end

function G.state(ctx)
    local ladder = {}

    for n = 3, G.TOP do ladder[#ladder + 1] = { n = n, pay = G.LADDER[n] * ctx.bet } end

    return { max = G.MAX_WIN * ctx.bet, ladder = ladder }
end

function G.setup()
end

local function slowOf(cols, fs)
    local slow, plates, pies = {}, 0, 0

    for c = 1, G.REELS do
        if c >= 4 and plates >= G.TEASE then slow[c] = true end
        if c == 4 and not fs and pies == 2 then slow[c] = true end

        for _, sym in ipairs(cols[c]) do
            plates = plates + (G.WORTH[sym] or 0)
            if sym == "PIE" then pies = pies + 1 end
        end
    end

    return slow
end

local function spin(ctx, tl, round, strips, room, part, fs)
    local cols = E.spin(ctx.next, strips, G.ROWS)

    local running = 0
    local slow = slowOf(cols, fs)
    local rest = 0

    E.stops(tl, cols, slow, nil, nil, function(c, event)
        for _, sym in ipairs(cols[c]) do running = running + (G.WORTH[sym] or 0) end

        event.plates = running

        if slow[c] then rest = tl.now + G.PACE.slow end
    end)
    tl:wait(math.max(E.PACE.settle, rest - tl.now))

    local hits, total = E.lines(cols, G.LINES, G.PAYS, ctx.bet // G.UNIT, "WILD")
    local count, cells = G.count(cols)
    local rung, pay = G.rungOf(count, ctx.bet)

    if pay > 0 then
        tl:add("plates", { cells = cells, count = count, rung = rung, pay = pay })
        tl:wait(G.PACE.plates)

        hits[#hits + 1] = { sym = "PLATE", cells = cells, count = count, pay = pay }
        total = total + pay
    end

    local full = total >= room

    if full then total = room end

    if total > 0 then E.win(tl, round, total, part, hits) end

    if full then
        tl:add("maxwin", { amount = round.win })
        tl:wait(G.PACE.maxwin)
    end

    return total, full, cols
end

local function freeGames(ctx, tl, round, room)
    local won, full, n = 0, false, 0

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE })
    tl:wait(G.PACE.intro)

    while n < G.FREE and not full do
        n = n + 1

        tl:add("fs_spin", { n = n, left = G.FREE - n })

        local got

        got, full = spin(ctx, tl, round, G.STRIPS.free, room - won, "feature", true)
        won = won + got
    end

    tl:add("fs_end", { total = won, spins = n, max = full or nil })
    tl:wait(G.PACE.outro)

    return won
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet

    tl:add("spin")

    local paid, full, cols = spin(ctx, tl, round, G.STRIPS.base, room, "base")
    local pies = E.find(cols, { PIE = true })

    if not full and #pies >= G.TRIGGER then
        tl:add("scatter", { cells = pies, count = #pies })
        tl:wait(G.PACE.pies)

        freeGames(ctx, tl, round, room - paid)
    end

    return E.close(tl, round)
end
