casino = casino or {}

local E = casino.slotEngine
local F = casino.fair
local nameOf = E.nameOf

E.BETS.aurora_howl = E.BETS.aurora_howl or { 50, 100, 250, 500, 1000 }

local G = { id = "aurora_howl", cabinet = "hz", bets = E.BETS.aurora_howl }

E.games.aurora_howl = G

G.REELS, G.ROWS, G.WAYS = 5, 4, 1024
G.CREDITS = 50
G.MAX_WIN = 5000
G.FS_SPINS, G.FS_MORE, G.FS_MAX = 8, 5, 48
G.HOWL = 1 / 80
G.HOWL_REELS = E.weights({ { 1, 62 }, { 2, 32 }, { 3, 6 } })
G.WILD_X = E.weights({ { 2, 75 }, { 3, 25 } })

G.PACE = { howlAt = 260, howl = 1900 }

G.ORDER = { "WOLF", "GREY", "OWL", "ELK", "BEAR", "CRYSTAL", "A", "K", "Q", "J", "T" }

G.PAYS = {
    WOLF    = { [3] = 30, [4] = 90, [5] = 300 },
    GREY    = { [3] = 25, [4] = 75, [5] = 240 },
    OWL     = { [3] = 22, [4] = 60, [5] = 200 },
    ELK     = { [3] = 20, [4] = 50, [5] = 160 },
    BEAR    = { [3] = 16, [4] = 45, [5] = 130 },
    CRYSTAL = { [3] = 15, [4] = 40, [5] = 110 },
    A       = { [3] = 10, [4] = 24, [5] = 70 },
    K       = { [3] = 10, [4] = 24, [5] = 70 },
    Q       = { [3] = 7, [4] = 18, [5] = 60 },
    J       = { [3] = 7, [4] = 18, [5] = 60 },
    T       = { [3] = 5, [4] = 15, [5] = 50 },
}

G.SCATTER = { [3] = 2, [4] = 10, [5] = 50 }

local MOON = { MOON = true }

local function build(name, spec)
    local tokens = E.strip(name, spec)
    local n = #tokens

    for _ = 1, n do
        local moved = false

        for i = 1, n do
            local t = tokens[i]

            if t == "W4" or t == "MOON" then
                for d = 1, (t == "MOON" and G.ROWS - 1 or 1) do
                    local j = (i + d - 1) % n + 1

                    if tokens[j] == t then
                        local k = (j + 1) % n + 1

                        tokens[j], tokens[k] = tokens[k], tokens[j]
                        moved = true
                    end
                end
            end
        end

        if not moved then break end
    end

    local strip = {}

    for _, t in ipairs(tokens) do
        if t == "W4" then
            for _ = 1, 4 do strip[#strip + 1] = "WOLF" end
        else
            strip[#strip + 1] = t
        end
    end

    return strip
end

local function reel(n)
    local wild = (n >= 2 and n <= 4) and 2 or 0

    return build("aurora_howl:" .. n, {
        { "W4", 2 },
        { "GREY", 2, 2 }, { "GREY", 2 }, { "OWL", 2, 2 }, { "OWL", 3 }, { "ELK", 2, 2 }, { "ELK", 3 },
        { "BEAR", 2, 2 }, { "BEAR", 4 }, { "CRYSTAL", 2, 2 }, { "CRYSTAL", 4 },
        { "A", 2, 2 }, { "A", 5 }, { "K", 2, 2 }, { "K", 5 }, { "Q", 2, 2 }, { "Q", 6 },
        { "J", 2, 2 }, { "J", 6 }, { "T", 2, 2 }, { "T", 7 },
        { "WILD", wild }, { "MOON", n == 3 and 3 or 2 },
    })
end

local function freeReel(n)
    local wild = (n >= 2 and n <= 4) and 5 or 0

    return build("aurora_howl:free:" .. n, {
        { "W4", 2 },
        { "GREY", 2, 2 }, { "GREY", 2 }, { "OWL", 2, 2 }, { "OWL", 2 }, { "ELK", 2, 2 }, { "ELK", 2 },
        { "BEAR", 2, 2 }, { "BEAR", 2 }, { "CRYSTAL", 2, 2 }, { "CRYSTAL", 2 },
        { "A", 2, 2 }, { "A", 2 }, { "K", 2, 2 }, { "K", 2 }, { "Q", 2, 2 }, { "Q", 3 },
        { "J", 2, 2 }, { "J", 3 }, { "T", 2, 2 }, { "T", 3 },
        { "WILD", wild }, { "MOON", 2 },
    })
end

G.STRIPS = { reel(1), reel(2), reel(3), reel(4), reel(5) }
G.FREE_STRIPS = { freeReel(1), freeReel(2), freeReel(3), freeReel(4), freeReel(5) }

function G.setup()
end

function G.state(ctx)
    local mults = {}

    for i, x in ipairs(G.WILD_X.values) do mults[i] = x end

    return { ways = G.WAYS, credit = ctx.bet // G.CREDITS, maxWin = G.MAX_WIN * ctx.bet, mults = mults }
end

function G.screen(ctx, free)
    local cols, stops = E.spin(ctx.next, free and G.FREE_STRIPS or G.STRIPS, G.ROWS)

    if free then
        for _, col in ipairs(cols) do
            for r, cell in ipairs(col) do
                if cell == "WILD" then col[r] = { s = "WILD", x = (E.pick(ctx.next, G.WILD_X)) } end
            end
        end
    end

    return cols, stops
end

local function mult(cell)
    return type(cell) == "table" and cell.x or 1
end

function G.pays(cols, bet)
    local unit = bet // G.CREDITS
    local hits, total = {}, 0

    for _, sym in ipairs(G.ORDER) do
        local ways, xways, top, count = 1, 1, 1, 0

        for reel = 1, #cols do
            local n, m, best = 0, 0, 0

            for _, cell in ipairs(cols[reel]) do
                local name = nameOf(cell)

                if name == sym or (reel > 1 and name == "WILD") then
                    local x = mult(cell)

                    n, m = n + 1, m + x

                    if x > best then best = x end
                end
            end

            if n == 0 then break end

            ways, xways, top, count = ways * n, xways * m, top * best, count + 1
        end

        local pay = G.PAYS[sym][count]

        if pay then
            local cells = {}

            for reel = 1, count do
                for row, cell in ipairs(cols[reel]) do
                    local name = nameOf(cell)

                    if name == sym or (reel > 1 and name == "WILD") then cells[#cells + 1] = { reel, row } end
                end
            end

            local chips = pay * xways * unit

            hits[#hits + 1] = { cells = cells, sym = sym, count = count, ways = ways, xways = xways, top = top, pay = chips }
            total = total + chips
        end
    end

    local moons = E.find(cols, MOON)
    local times = G.SCATTER[math.min(#moons, G.REELS)]

    if times then
        local chips = times * bet

        hits[#hits + 1] = { cells = moons, sym = "MOON", count = #moons, ways = 1, xways = 1, top = 1, pay = chips }
        total = total + chips
    end

    return hits, total, #moons
end

local function wolves()
    local col = {}

    for r = 1, G.ROWS do col[r] = "WOLF" end

    return col
end

local function slowReels(cols, howled)
    local slow, seen = {}, 0

    for c, col in ipairs(cols) do
        if seen >= 2 and not howled[c] then slow[c] = true end

        for _, cell in ipairs(col) do
            if cell == "MOON" then seen = seen + 1 end
        end
    end

    return slow
end

function G.free(ctx, tl, round, room)
    local left, n, won = G.FS_SPINS, 0, 0

    round.feature = "free"

    tl:add("fs_start", { spins = left })
    tl:wait(E.PACE.intro)

    while left > 0 and round.win < room do
        n, left = n + 1, left - 1

        tl:add("fs_spin", { n = n, left = left })

        local cols = G.screen(ctx, true)

        E.stops(tl, cols, slowReels(cols, {}))
        tl:wait(E.PACE.settle)

        local hits, total, moons = G.pays(cols, ctx.bet)

        total = math.min(total, room - round.win)

        if total > 0 then
            E.win(tl, round, total, "feature", hits, E.PACE.show)
            won = won + total
        end

        if moons >= 3 and round.win < room and n + left < G.FS_MAX then
            local more = math.min(G.FS_MORE, G.FS_MAX - n - left)

            left = left + more
            tl:add("fs_more", { spins = more, left = left, cells = E.find(cols, MOON) })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = won, spins = n, max = round.win >= room })
    tl:wait(E.PACE.beat)
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local bet = ctx.bet
    local room = G.MAX_WIN * bet
    local cols = G.screen(ctx, false)
    local howled, reels = {}, nil

    if E.chance(ctx.next, G.HOWL) then
        local count = E.pick(ctx.next, G.HOWL_REELS)
        local pool = { 1, 2, 3, 4, 5 }

        reels = {}

        for i = 1, count do
            local k = F.int(ctx.next, i, #pool)

            pool[i], pool[k] = pool[k], pool[i]
        end

        for i = 1, count do reels[i] = pool[i] end

        table.sort(reels)

        for _, c in ipairs(reels) do
            cols[c], howled[c] = wolves(), true
        end
    end

    tl:add("spin", { ways = G.WAYS })

    if reels then
        tl:wait(G.PACE.howlAt)
        tl:add("howl", { reels = reels })
        E.stops(tl, cols, slowReels(cols, howled), G.PACE.howl)
    else
        E.stops(tl, cols, slowReels(cols, howled))
    end

    tl:wait(E.PACE.settle)

    local hits, total, moons = G.pays(cols, bet)
    local trigger = moons >= 3

    total = math.min(total, room)

    if total > 0 then E.win(tl, round, total, "base", hits, trigger and E.PACE.show or nil) end

    if trigger and round.win < room then
        tl:add("scatter", { cells = E.find(cols, MOON), count = moons })
        tl:wait(E.PACE.beat)

        G.free(ctx, tl, round, room)
    end

    return E.close(tl, round)
end
