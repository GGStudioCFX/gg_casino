casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.four_corners = E.BETS.four_corners or { 50, 100, 250, 500, 1000 }

local G = { id = "four_corners", cabinet = "grand", bets = E.BETS.four_corners }

E.games.four_corners = G

G.BOARDS = 4
G.REELS = 5
G.ROWS = 3
G.MAX_WIN = 5000
G.TRIGGER = 3
G.UNIT = 50

G.PACE = {
    first = 900, gap = 230,
    fsFirst = 700, fsGap = 170,
    scatter = 1300,
    statewide = 2600,
    night = 3600,
    fsWin = 900,
    fsRest = 250,
    maxwin = 1500,
    outro = 2800,
}

G.ORDER = { "H1", "H2", "H3", "H4", "A", "K", "Q", "J", "TEN", "NINE" }

G.PAYS = {
    H1   = { 0, 0, 25, 75, 250 },
    H2   = { 0, 0, 20, 60, 200 },
    H3   = { 0, 0, 15, 40, 125 },
    H4   = { 0, 0, 12, 30, 100 },
    A    = { 0, 0, 4, 12, 50 },
    K    = { 0, 0, 4, 12, 50 },
    Q    = { 0, 0, 3, 10, 40 },
    J    = { 0, 0, 3, 10, 40 },
    TEN  = { 0, 0, 3, 8, 30 },
    NINE = { 0, 0, 3, 8, 30 },
}

G.SCATTER_PAYS = { [3] = 25, [4] = 100, [5] = 500 }

G.NIGHTS = {
    { games = 15, mults = { 2, 3, 5 }, weights = { 41, 37, 22 }, wild = { 6, 7, 6 } },
    { games = 10, mults = { 5, 8, 10 }, weights = { 54, 31, 15 }, wild = { 5, 5, 5 } },
    { games = 5, mults = { 10, 15, 30 }, weights = { 40, 35, 25 }, wild = { 4, 5, 4 } },
}

G.SPEC = {
    base = {
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 11 }, { "J", 12 }, { "TEN", 11 }, { "NINE", 11 } }, scatter = 3 },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 11 }, { "J", 12 }, { "TEN", 11 }, { "NINE", 11 } }, scatter = 3, wild = 4 },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 11 }, { "J", 12 }, { "TEN", 11 }, { "NINE", 11 } }, scatter = 3, wild = 4 },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 11 }, { "J", 12 }, { "TEN", 11 }, { "NINE", 11 } }, scatter = 3, wild = 4 },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 11 }, { "J", 12 }, { "TEN", 11 }, { "NINE", 11 } }, scatter = 3 },
    },
    free = {
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 12 }, { "J", 12 }, { "TEN", 13 }, { "NINE", 13 } } },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 12 }, { "J", 12 }, { "TEN", 13 }, { "NINE", 13 } } },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 12 }, { "J", 12 }, { "TEN", 13 }, { "NINE", 13 } } },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 12 }, { "J", 12 }, { "TEN", 13 }, { "NINE", 13 } } },
        { runs = { { "H1", 3, 2 }, { "H2", 7 }, { "H3", 8 }, { "H4", 9 }, { "A", 11 }, { "K", 11 }, { "Q", 12 }, { "J", 12 }, { "TEN", 13 }, { "NINE", 13 } } },
    },
}

local function spread(strip, sym, n)
    if not n or n <= 0 then return strip end

    local len = #strip + n
    local out, at, from = {}, {}, 1

    for i = 1, n do at[(i - 1) * len // n + 1] = true end

    for i = 1, len do
        if at[i] then
            out[i] = sym
        else
            out[i] = strip[from]
            from = from + 1
        end
    end

    return out
end

G.STRIPS = {}

function G.build()
    for name, reels in pairs(G.SPEC) do
        local set = {}

        for reel, spec in ipairs(reels) do
            local strip = E.strip(("four_corners:%s:%d"):format(name, reel), spec.runs)

            strip = spread(strip, "SCATTER", spec.scatter)
            set[reel] = spread(strip, "WILD", spec.wild)
        end

        G.STRIPS[name] = set
    end

    for i, night in ipairs(G.NIGHTS) do
        local set = {}

        for reel, strip in ipairs(G.STRIPS.free) do
            set[reel] = (reel >= 2 and reel <= 4) and spread(strip, "WILD", night.wild[reel - 1]) or strip
        end

        G.STRIPS["night" .. i] = set
    end
end

G.build()

local nameOf = E.nameOf

local function copyCol(col)
    local out = {}

    for i, cell in ipairs(col) do
        out[i] = type(cell) == "table" and { s = cell.s, v = cell.v } or cell
    end

    return out
end

function G.ways(cols, unit, board)
    local hits, total = {}, 0

    for _, sym in ipairs(G.ORDER) do
        local count = 0

        for reel = 1, G.REELS do
            local found = false

            for _, cell in ipairs(cols[reel]) do
                local name = nameOf(cell)

                if name == sym or (reel > 1 and name == "WILD") then
                    found = true
                    break
                end
            end

            if not found then break end

            count = reel
        end

        local pay = G.PAYS[sym][count]

        if pay and pay > 0 then
            local plain, wild, sum, top, cells = 1, 0, 0, 0, {}

            for reel = 1, count do
                local n, w, m, best = 0, 0, 0, 0

                for row, cell in ipairs(cols[reel]) do
                    local name = nameOf(cell)

                    if name == sym or (reel > 1 and name == "WILD") then
                        cells[#cells + 1] = { reel, row }

                        local v = type(cell) == "table" and cell.v

                        if v then
                            w, m = w + 1, m + v

                            if v > best then best = v end
                        else
                            n = n + 1
                        end
                    end
                end

                sum = sum * (n + w) + (wild + plain) * m
                wild = wild * (n + w) + plain * w
                plain = plain * n
                top = top + best
            end

            local chips = pay * unit * (plain + sum)
            local hit = { board = board, cells = cells, sym = sym, count = count, ways = plain + wild, pay = chips }

            if wild > 0 then hit.x = top end

            hits[#hits + 1] = hit
            total = total + chips
        end
    end

    return hits, total
end

function G.scatters(cols)
    local cells = {}

    for reel = 1, G.REELS do
        for row, cell in ipairs(cols[reel]) do
            if cell == "SCATTER" then cells[#cells + 1] = { reel, row } end
        end
    end

    return cells
end

local function screen(ctx, strips, night)
    local cols = E.spin(ctx.next, strips, G.ROWS)

    if night then
        for reel = 1, G.REELS do
            for row, cell in ipairs(cols[reel]) do
                if cell == "WILD" then cols[reel][row] = { s = "WILD", v = E.pick(ctx.next, night.w) } end
            end
        end
    end

    return cols
end

local function stops(tl, boards, screens, first, gap, scatters)
    local last = tl.now + first - gap
    local seen = {}

    for reel = 1, G.REELS do
        local at = last + gap

        if scatters and reel >= 3 then
            local slow = {}

            for i, b in ipairs(boards) do
                if (seen[i] or 0) >= 2 then slow[#slow + 1] = b end
            end

            if #slow > 0 then
                tl.now = last
                tl:add("anticip", { reel = reel, boards = slow })
                at = at + E.PACE.anticip
            end
        end

        tl.now = at

        local cols = {}

        for i = 1, #boards do
            cols[i] = copyCol(screens[i][reel])

            for _, cell in ipairs(screens[i][reel]) do
                if cell == "SCATTER" then seen[i] = (seen[i] or 0) + 1 end
            end
        end

        tl:add("stop", { reel = reel, boards = table.move(boards, 1, #boards, 1, {}), cols = cols })
        last = at
    end
end

local function payBoards(tl, round, boards, screens, unit, room, part, dur, scatters)
    local hits, amounts, total = {}, {}, 0

    for b = 1, G.BOARDS do amounts[b] = 0 end

    for i, b in ipairs(boards) do
        local list, chips = G.ways(screens[i], unit, b)

        if scatters then
            local cells = G.scatters(screens[i])
            local pay = G.SCATTER_PAYS[math.min(#cells, 5)]

            if pay then
                list[#list + 1] = { board = b, cells = cells, sym = "SCATTER", count = #cells, ways = 1, pay = pay * unit }
                chips = chips + pay * unit
            end
        end

        for _, hit in ipairs(list) do hits[#hits + 1] = hit end

        amounts[b] = chips
        total = total + chips
    end

    if total == 0 then return 0, false end

    local full = total >= room

    if full then
        local over = total - room

        for b = G.BOARDS, 1, -1 do
            local cut = math.min(over, amounts[b])

            amounts[b], over = amounts[b] - cut, over - cut
        end

        total = room
    end

    E.win(tl, round, total, part, hits, dur)
    tl.list[#tl.list].boards = amounts

    return total, full
end

local function nightOf(spec)
    local list = {}

    for i, m in ipairs(spec.mults) do list[i] = { m, spec.weights[i] } end

    return { games = spec.games, mults = spec.mults, w = E.weights(list) }
end

G.NIGHT_W = {}

for i, spec in ipairs(G.NIGHTS) do G.NIGHT_W[i] = nightOf(spec) end

local function freeGames(ctx, tl, round, boards, pick, statewide, room)
    local night = G.NIGHT_W[pick]
    local strips = G.STRIPS["night" .. pick]
    local unit = ctx.bet // G.UNIT
    local spec = G.NIGHTS[pick]
    local won, full, n = 0, false, 0

    round.feature = statewide and "statewide" or "free"

    tl:add("night", { pick = pick, games = spec.games, mults = table.move(spec.mults, 1, 3, 1, {}), boards = table.move(boards, 1, #boards, 1, {}), statewide = statewide or nil })
    tl:wait(G.PACE.night)
    tl:add("fs_start", { games = spec.games, mults = table.move(spec.mults, 1, 3, 1, {}), boards = table.move(boards, 1, #boards, 1, {}), statewide = statewide or nil })
    tl:wait(E.PACE.intro)

    while n < spec.games and not full do
        n = n + 1

        tl:add("fs_spin", { n = n, left = spec.games - n })

        local screens = {}

        for i = 1, #boards do screens[i] = screen(ctx, strips, night) end

        stops(tl, boards, screens, G.PACE.fsFirst, G.PACE.fsGap)
        tl:wait(E.PACE.settle)

        local got

        got, full = payBoards(tl, round, boards, screens, unit, room - won, "feature", G.PACE.fsWin)
        won = won + got

        if full then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)
        else
            tl:wait(G.PACE.fsRest)
        end
    end

    tl:add("fs_end", { total = won, games = n, boards = table.move(boards, 1, #boards, 1, {}), max = full or nil })
    tl:wait(G.PACE.outro)

    return won
end

local ALL = { 1, 2, 3, 4 }

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, ways = 243, boards = G.BOARDS }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local unit = ctx.bet // G.UNIT
    local screens = {}

    tl:add("spin")

    for b = 1, G.BOARDS do screens[b] = screen(ctx, G.STRIPS.base) end

    stops(tl, ALL, screens, G.PACE.first, G.PACE.gap, true)
    tl:wait(E.PACE.settle)

    local paid, full = payBoards(tl, round, ALL, screens, unit, room, "base", nil, true)
    local hot = {}

    for b = 1, G.BOARDS do
        local cells = G.scatters(screens[b])

        if #cells >= G.TRIGGER then
            hot[#hot + 1] = b
            tl:add("scatter", { board = b, cells = cells, count = #cells })
        end
    end

    if #hot > 0 and not full then
        tl:wait(G.PACE.scatter)

        local statewide = #hot >= 2

        if statewide then
            tl:add("statewide", { boards = table.move(hot, 1, #hot, 1, {}) })
            tl:wait(G.PACE.statewide)
        end

        local pick = F.int(ctx.next, 1, #G.NIGHTS)

        freeGames(ctx, tl, round, statewide and ALL or hot, pick, statewide, room - paid)
    end

    return E.close(tl, round)
end
