casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.chumash_swell = E.BETS.chumash_swell or { 50, 100, 250, 500, 1000 }

local G = { id = "chumash_swell", cabinet = "grand", bets = E.BETS.chumash_swell }

E.games.chumash_swell = G

G.REELS, G.ROWS = 5, 4
G.MAX_WIN = 10000
G.TRIGGER = 3
G.FREE = 10
G.MULT_MAX = 10
G.UNIT = 50

G.ODDS = { base = 42, free = 940 }

G.SHOWN = E.weights({ { 4, 1 }, { 3, 2 }, { 2, 2 }, { 1, 2 } })

G.SURE_GAME = E.weights({ { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 }, { 5, 1 } })
G.SURE_REEL = E.weights({ { 2, 1 }, { 3, 1 }, { 4, 1 }, { 5, 1 } })

G.PACE = {
    wave = 520,
    row = 300,
    boards = 1300,
    grow = 800,
    outro = 1800,
    maxwin = 2600,
}

G.ORDER = { "WAGON", "TOWER", "PELICAN", "TURTLE", "CONCH", "A", "K", "Q", "J", "TEN", "NINE" }

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 3, 3, 3, 3, 3 }, { 1, 1, 1, 1, 1 }, { 4, 4, 4, 4, 4 },
    { 1, 2, 3, 2, 1 }, { 4, 3, 2, 3, 4 }, { 2, 3, 4, 3, 2 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 1, 1 }, { 4, 4, 3, 4, 4 }, { 2, 2, 1, 2, 2 }, { 3, 3, 4, 3, 3 },
    { 2, 2, 3, 2, 2 }, { 3, 3, 2, 3, 3 }, { 1, 2, 2, 2, 1 }, { 4, 3, 3, 3, 4 },
    { 2, 1, 1, 1, 2 }, { 3, 4, 4, 4, 3 }, { 2, 3, 3, 3, 2 }, { 3, 2, 2, 2, 3 },
    { 1, 2, 1, 2, 1 }, { 4, 3, 4, 3, 4 }, { 2, 1, 2, 1, 2 }, { 3, 4, 3, 4, 3 },
    { 2, 3, 2, 3, 2 }, { 3, 2, 3, 2, 3 }, { 1, 1, 2, 3, 4 }, { 4, 4, 3, 2, 1 },
    { 4, 3, 2, 1, 1 }, { 1, 2, 3, 4, 4 }, { 1, 1, 1, 2, 3 }, { 4, 4, 4, 3, 2 },
    { 3, 3, 3, 2, 1 }, { 2, 2, 2, 3, 4 }, { 1, 3, 1, 3, 1 }, { 4, 2, 4, 2, 4 },
    { 2, 4, 2, 4, 2 }, { 3, 1, 3, 1, 3 }, { 2, 3, 4, 4, 4 }, { 3, 2, 1, 1, 1 },
}

G.PAYS = {
    WAGON   = { [3] = 80, [4] = 300, [5] = 1200 },
    TOWER   = { [3] = 60, [4] = 200, [5] = 800 },
    PELICAN = { [3] = 50, [4] = 150, [5] = 600 },
    TURTLE  = { [3] = 40, [4] = 120, [5] = 400 },
    CONCH   = { [3] = 30, [4] = 100, [5] = 300 },
    A       = { [3] = 16, [4] = 50, [5] = 200 },
    K       = { [3] = 16, [4] = 50, [5] = 200 },
    Q       = { [3] = 12, [4] = 40, [5] = 150 },
    J       = { [3] = 12, [4] = 40, [5] = 150 },
    TEN     = { [3] = 10, [4] = 30, [5] = 100 },
    NINE    = { [3] = 10, [4] = 30, [5] = 100 },
}

G.BOARD_PAYS = { [3] = 100, [4] = 500, [5] = 2500 }

local function fnv(text)
    local h = 2166136261

    for i = 1, #text do h = ((h ~ text:byte(i)) * 16777619) & 0xffffffff end

    return h
end

function G.strip(name, runs, boards)
    local list = {}

    for _, entry in ipairs(runs) do
        for _ = 1, entry[2] do list[#list + 1] = { entry[1], entry[3] or 1 } end
    end

    local state = fnv(name) & 0x7fffffff

    for i = #list, 2, -1 do
        state = (state * 1103515245 + 12345) & 0x7fffffff

        local j = state % i + 1

        list[i], list[j] = list[j], list[i]
    end

    local before = {}

    for b = 1, boards do before[(b - 1) * #list // boards + 1] = true end

    local strip = {}

    for i, run in ipairs(list) do
        if before[i] then strip[#strip + 1] = "BOARD" end

        for _ = 1, run[2] do strip[#strip + 1] = run[1] end
    end

    return strip
end

G.SPEC = {
    base = {
        runs = {
            { "WAGON", 1, 2 }, { "TOWER", 3 }, { "PELICAN", 3 }, { "TURTLE", 4 }, { "CONCH", 4 },
            { "A", 7 }, { "K", 7 }, { "Q", 7 }, { "J", 7 }, { "TEN", 7 }, { "NINE", 8 },
        },
        boards = { 1, 1, 2, 1, 1 },
    },
    free = {
        runs = {
            { "WAGON", 1, 2 }, { "TOWER", 3 }, { "PELICAN", 3 }, { "TURTLE", 4 }, { "CONCH", 4 },
            { "A", 7 }, { "K", 7 }, { "Q", 7 }, { "J", 7 }, { "TEN", 7 }, { "NINE", 8 },
        },
        reelRuns = {
            {
                { "WAGON", 1 }, { "TOWER", 1 }, { "PELICAN", 2 }, { "TURTLE", 2 }, { "CONCH", 3 },
                { "A", 8 }, { "K", 8 }, { "Q", 9 }, { "J", 9 }, { "TEN", 10 }, { "NINE", 10 },
            },
        },
    },
}

function G.build(spec)
    G.STRIPS, G.FREE_STRIPS = {}, {}

    for reel = 1, G.REELS do
        local base, free = spec.base, spec.free

        G.STRIPS[reel] = G.strip("chumash_swell:" .. reel, base.reelRuns and base.reelRuns[reel] or base.runs, base.boards[reel])
        G.FREE_STRIPS[reel] = G.strip("chumash_swell:free:" .. reel, free.reelRuns and free.reelRuns[reel] or free.runs, 0)
    end
end

G.build(G.SPEC)

local function wall()
    local col = {}

    for r = 1, G.ROWS do col[r] = "WAVE" end

    return col
end

local function has(col, sym)
    for _, cell in ipairs(col) do
        if cell == sym then return true end
    end

    return false
end

function G.waveOf(col)
    local first, last

    for r = 1, G.ROWS do
        if col[r] == "WAVE" then
            first = first or r
            last = r
        end
    end

    if not first then return nil end

    return { shown = last - first + 1, from = first == 1 and "top" or "bottom" }
end

function G.boards(cols)
    return E.find(cols, { BOARD = true })
end

function G.lines(cols, mults, unit)
    local hits, total = {}, 0

    for index, line in ipairs(G.LINES) do
        local sym = cols[1][line[1]]
        local row = G.PAYS[sym]

        if row then
            local count, mult = 1, 1

            for reel = 2, G.REELS do
                local name = cols[reel][line[reel]]

                if name == "WAVE" then
                    mult = mult * (mults[reel] or 1)
                elseif name ~= sym then
                    break
                end

                count = count + 1
            end

            local pay = row[count]

            if pay then
                local cells = {}

                for reel = 1, count do cells[reel] = { reel, line[reel] } end

                local chips = pay * unit * mult

                hits[#hits + 1] = { cells = cells, sym = sym, count = count, line = index, pay = chips, mult = mult > 1 and mult or nil }
                total = total + chips
            end
        end
    end

    return hits, total
end

local function slowReels(cols, need)
    local slow, seen = {}, 0

    for c = 1, G.REELS do
        if seen >= need - 1 then slow[c] = true end
        if has(cols[c], "BOARD") then seen = seen + 1 end
    end

    return next(slow) and slow or nil
end

local function putWave(ctx, col, shown)
    local top = F.int(ctx.next, 1, 2) == 1

    for r = 1, shown do col[top and r or G.ROWS + 1 - r] = "WAVE" end
end

local function landWaves(ctx, cols, held, odds)
    for reel = 2, G.REELS do
        local u = ctx.next()

        if not held[reel] and u < 1 / odds and not has(cols[reel], "BOARD") then
            putWave(ctx, cols[reel], E.pick(ctx.next, G.SHOWN))
        end
    end
end

local function roll(tl, cols, held)
    local new = {}

    for reel = 2, G.REELS do
        if not held[reel] then
            local wave = G.waveOf(cols[reel])

            if wave then
                local rows = G.ROWS - wave.shown
                local mult = 1 + rows

                tl:add("wave", { reel = reel, shown = wave.shown, from = wave.from, rows = rows, mult = mult })
                tl:wait(G.PACE.wave + rows * G.PACE.row)

                cols[reel] = wall()
                new[reel] = mult
            end
        end
    end

    return new
end

local function payLines(ctx, tl, round, cols, mults, part, room)
    local hits, win = G.lines(cols, mults, ctx.bet // G.UNIT)

    if win == 0 then return 0, false end

    local full = win >= room

    win = math.min(win, room)
    E.win(tl, round, win, part, hits)

    if full then
        tl:add("maxwin", { amount = round.win })
        tl:wait(G.PACE.maxwin)
    end

    return win, full
end

local function baseSpin(ctx, tl, round, room)
    local cols = E.spin(ctx.next, G.STRIPS, G.ROWS)

    landWaves(ctx, cols, {}, G.ODDS.base)

    tl:add("spin", {})
    E.stops(tl, cols, slowReels(cols, G.TRIGGER))
    tl:wait(E.PACE.settle)

    local mults = roll(tl, cols, {})
    local paid, full = payLines(ctx, tl, round, cols, mults, "base", room)

    return paid, full, cols
end

local function heldList(held)
    local list = {}

    for reel = 2, G.REELS do
        if held[reel] then list[#list + 1] = { reel = reel, mult = held[reel] } end
    end

    return list
end

local function freeGames(ctx, tl, round, room)
    local held, won, full, n = {}, 0, false, 0
    local sure = { game = E.pick(ctx.next, G.SURE_GAME), reel = E.pick(ctx.next, G.SURE_REEL) }

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE })
    tl:wait(E.PACE.intro)

    while n < G.FREE and not full do
        n = n + 1

        if next(held) then
            for reel, mult in pairs(held) do held[reel] = math.min(mult + 1, G.MULT_MAX) end

            tl:add("fs_grow", { waves = heldList(held) })
            tl:wait(G.PACE.grow)
        end

        local cols = {}

        for reel = 1, G.REELS do
            if held[reel] then
                cols[reel] = wall()
            else
                local strip = G.FREE_STRIPS[reel]

                cols[reel] = E.window(strip, F.int(ctx.next, 1, #strip), G.ROWS)
            end
        end

        landWaves(ctx, cols, held, G.ODDS.free)

        if n == sure.game and not held[sure.reel] and not G.waveOf(cols[sure.reel]) then
            putWave(ctx, cols[sure.reel], E.pick(ctx.next, G.SHOWN))
        end

        tl:add("fs_spin", { n = n, left = G.FREE - n, held = heldList(held) })
        E.stops(tl, cols, nil, nil, nil, function(reel, event)
            if held[reel] then event.held = true end
        end)
        tl:wait(E.PACE.settle)

        for reel, mult in pairs(roll(tl, cols, held)) do held[reel] = mult end

        local got

        got, full = payLines(ctx, tl, round, cols, held, "feature", room - won)
        won = won + got
    end

    tl:add("fs_end", { total = won, spins = n, waves = heldList(held), max = full or nil })
    tl:wait(G.PACE.outro)

    return won
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, lines = #G.LINES }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet

    local paid, full, cols = baseSpin(ctx, tl, round, room)
    local boards = G.boards(cols)

    if not full and #boards >= G.TRIGGER then
        tl:add("scatter", { cells = boards, count = #boards })
        tl:wait(G.PACE.boards)

        local pay = math.min(G.BOARD_PAYS[#boards] * (ctx.bet // G.UNIT), room - paid)

        E.win(tl, round, pay, "base", { { cells = boards, sym = "BOARD", count = #boards, pay = pay } })

        if pay >= room - paid then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)
        else
            freeGames(ctx, tl, round, room - paid - pay)
        end
    end

    return E.close(tl, round)
end
