casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.pier_pressure = E.BETS.pier_pressure or { 10, 20, 50, 100, 250, 500 }

local G = { id = "pier_pressure", cabinet = "twin", bets = E.BETS.pier_pressure }

E.games.pier_pressure = G

G.REELS, G.ROWS = 5, 3
G.LINE_BETS = 10
G.MAX_WIN = 2100
G.FREE = { 10, 15, 20 }
G.STEP = 4
G.MORE = 10
G.MULT = { 1, 2, 3, 10 }
G.HOOK = 1 / 6

G.PACE = { hook = 1600, fisher = 500, level = 1800 }

G.ORDER = { "BOAT", "LURE", "ROD", "BOX", "A", "K", "Q", "J", "T" }

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 3, 3 }, { 3, 3, 2, 1, 1 }, { 2, 1, 1, 1, 2 }, { 2, 3, 3, 3, 2 }, { 1, 2, 2, 2, 1 },
}

G.PAYS = {
    BOAT = { [3] = 40, [4] = 160, [5] = 700 },
    LURE = { [3] = 25, [4] = 80, [5] = 300 },
    ROD  = { [3] = 20, [4] = 50, [5] = 220 },
    BOX  = { [3] = 20, [4] = 40, [5] = 160 },
    A    = { [3] = 10, [4] = 25, [5] = 80 },
    K    = { [3] = 10, [4] = 25, [5] = 80 },
    Q    = { [3] = 8, [4] = 20, [5] = 70 },
    J    = { [3] = 8, [4] = 20, [5] = 70 },
    T    = { [3] = 8, [4] = 15, [5] = 50 },
}

local function spaced(strip)
    local n = #strip

    for _ = 1, n do
        local moved = false

        for i = 1, n do
            if strip[i] == "SCATTER" then
                for d = 1, G.ROWS - 1 do
                    local j = (i + d - 1) % n + 1

                    if strip[j] == "SCATTER" then
                        local k = (j + 1) % n + 1

                        strip[j], strip[k] = strip[k], strip[j]
                        moved = true
                    end
                end
            end
        end

        if not moved then break end
    end

    return strip
end

G.FREE_WILDS = { 0, 2, 2, 2, 1 }

local function reel(n, free)
    local spec = {
        { "BOAT", 1, 3 }, { "BOAT", 1 }, { "LURE", 1, 2 }, { "LURE", 2 }, { "ROD", 1, 3 }, { "ROD", 2 },
        { "BOX", 1, 3 }, { "BOX", 2 }, { "A", 2, 3 }, { "A", 2 }, { "K", 2, 3 }, { "K", 2 },
        { "Q", 2, 3 }, { "Q", 3 }, { "J", 2, 3 }, { "J", 3 }, { "T", 2, 3 }, { "T", 2 },
    }

    if free then
        spec[#spec + 1] = { "FISH", 26 }
        spec[#spec + 1] = { "WILD", G.FREE_WILDS[n] }
    else
        spec[#spec + 1] = { "FISH", 4 }
        spec[#spec + 1] = { "SCATTER", 2 }
        spec[#spec + 1] = { "WILD", n >= 2 and 5 or 0 }
    end

    return spaced(E.strip((free and "pier_pressure:free:" or "pier_pressure:") .. n, spec))
end

G.STRIPS = { reel(1), reel(2), reel(3), reel(4), reel(5) }
G.FREE_STRIPS = { reel(1, true), reel(2, true), reel(3, true), reel(4, true), reel(5, true) }

G.VALUES = { 2, 5, 10, 15, 20, 25, 50, 100, 250, 500, 1000, 2000, 5000 }

G.FISH = E.weights({
    { 2, 8000 }, { 5, 5000 }, { 10, 3000 }, { 15, 1600 }, { 20, 1000 }, { 25, 600 }, { 50, 400 },
    { 100, 160 }, { 250, 60 }, { 500, 24 }, { 1000, 8 }, { 2000, 3 }, { 5000, 1 },
})

G.FREE_FISH = E.weights({
    { 2, 2200 }, { 5, 1900 }, { 10, 1500 }, { 15, 1100 }, { 20, 900 }, { 25, 700 }, { 50, 550 },
    { 100, 350 }, { 250, 170 }, { 500, 80 }, { 1000, 29 }, { 2000, 8 }, { 5000, 2 },
})

local WILD = { WILD = true }
local SCATTER = { SCATTER = true }

function G.setup()
end

function G.state(ctx)
    return { lineBet = ctx.bet // G.LINE_BETS, maxWin = G.MAX_WIN * ctx.bet, mults = G.MULT }
end

function G.fish(value, bet)
    return { s = "FISH", v = value * (bet // G.LINE_BETS) }
end

function G.screen(ctx, free)
    local cols = E.spin(ctx.next, free and G.FREE_STRIPS or G.STRIPS, G.ROWS)

    for _, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == "FISH" then col[r] = G.fish((E.pick(ctx.next, free and G.FREE_FISH or G.FISH)), ctx.bet) end
        end
    end

    return cols
end

function G.fishOf(cols)
    local list = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if E.nameOf(cell) == "FISH" then list[#list + 1] = { c = c, r = r, sym = cell } end
        end
    end

    return list
end

local function cellsOf(list)
    local cells = {}

    for i, item in ipairs(list) do cells[i] = { item.c, item.r } end

    return cells
end

function G.pays(cols, bet)
    return E.lines(cols, G.LINES, G.PAYS, bet / G.LINE_BETS, "WILD")
end

local function freeCell(ctx, cols)
    local open = {}

    for c = 2, G.REELS do
        for r = 1, G.ROWS do
            local name = E.nameOf(cols[c][r])

            if name ~= "FISH" and name ~= "WILD" and name ~= "SCATTER" then open[#open + 1] = { c, r } end
        end
    end

    return open[F.int(ctx.next, 1, #open)]
end

local function slowReels(cols)
    local slow, seen = {}, 0

    for c, col in ipairs(cols) do
        if seen >= 2 then slow[c] = true end

        for _, cell in ipairs(col) do
            if cell == "SCATTER" then seen = seen + 1 end
        end
    end

    return slow
end

local function collect(tl, round, by, fish, mult, room, part, dur)
    local cells, amount = cellsOf(fish), 0

    for _, item in ipairs(fish) do amount = amount + item.sym.v end

    amount = math.min(amount * mult, room - round.win)

    if amount <= 0 then return end

    tl:add("collect", { by = { by[1], by[2] }, cells = cells, amount = amount, mult = mult })
    tl:wait(E.PACE.collect + E.PACE.collectEach * #cells)
    E.win(tl, round, amount, part, { { cells = cells, sym = "FISH", count = #cells, pay = amount } }, dur)
end

function G.free(ctx, tl, round, spins, room)
    local left, n, fishers, level, won = spins, 0, 0, 1, 0

    round.feature = "free"

    tl:add("fs_start", { spins = spins })
    tl:wait(E.PACE.intro)

    while left > 0 and round.win < room do
        n, left = n + 1, left - 1

        tl:add("fs_spin", { n = n, left = left, level = level, mult = G.MULT[level], fishers = fishers })

        local cols = G.screen(ctx, true)

        E.stops(tl, cols)
        tl:wait(E.PACE.settle)

        local before = round.win
        local wilds = E.find(cols, WILD)
        local fish = G.fishOf(cols)

        if #wilds > 0 then
            tl:add("fisher", { cells = wilds, fishers = fishers + #wilds })
            tl:wait(G.PACE.fisher)
        end

        local hits, total = G.pays(cols, ctx.bet)

        total = math.min(total, room - round.win)

        if total > 0 then E.win(tl, round, total, "feature", hits, E.PACE.show) end

        if #fish > 0 then
            for _, at in ipairs(wilds) do
                if round.win >= room then break end

                collect(tl, round, at, fish, G.MULT[level], room, "feature", E.PACE.show)
            end
        end

        won = won + round.win - before

        for _ = 1, #wilds do
            fishers = fishers + 1

            if fishers % G.STEP == 0 and level < #G.MULT and round.win < room then
                level, left = level + 1, left + G.MORE

                tl:add("level", { level = level, mult = G.MULT[level], fishers = fishers })
                tl:wait(G.PACE.level)
                tl:add("fs_more", { spins = G.MORE, left = left })
                tl:wait(E.PACE.beat)
            end
        end
    end

    tl:add("fs_end", { total = won, fishers = fishers, level = level, mult = G.MULT[level], max = round.win >= room })
    tl:wait(E.PACE.beat)
end

local function freeSpins(scatters)
    return G.FREE[math.min(scatters, 5) - 2]
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local bet = ctx.bet
    local room = G.MAX_WIN * bet
    local cols = G.screen(ctx, false)

    tl:add("spin")
    E.stops(tl, cols, slowReels(cols))
    tl:wait(E.PACE.settle)

    local scatters = E.find(cols, SCATTER)
    local trigger = #scatters >= 3
    local fish = G.fishOf(cols)
    local hook

    if not trigger and #fish > 0 and #E.find(cols, WILD) == 0 and E.chance(ctx.next, G.HOOK) then
        hook = freeCell(ctx, cols)
        cols[hook[1]][hook[2]] = "WILD"

        tl:add("hook", { cell = { hook[1], hook[2] }, fish = cellsOf(fish) })
        tl:wait(G.PACE.hook)
    end

    local hits, total = G.pays(cols, bet)

    total = math.min(total, room)

    if total > 0 then E.win(tl, round, total, "base", hits, (trigger or hook) and E.PACE.show or nil) end
    if hook then collect(tl, round, hook, fish, 1, room, "base") end

    if trigger and round.win < room then
        tl:add("scatter", { cells = scatters, count = #scatters })
        tl:wait(E.PACE.beat)

        G.free(ctx, tl, round, freeSpins(#scatters), room)
    end

    return E.close(tl, round)
end
