casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.event_horizon = E.BETS.event_horizon or { 50, 100, 250, 500, 1000 }

local G = { id = "event_horizon", cabinet = "hz", bets = E.BETS.event_horizon }

E.games.event_horizon = G

G.ROWS, G.START, G.MAX_REELS = 4, 3, 9
G.MULT_FROM = 6
G.MAX_X = 10000
G.FS_SPINS, G.FS_MORE, G.FS_MAX = 8, 4, 30
G.FS_START = 3
G.MULT_MAX = 10
G.SWALLOW = 0.295
G.RANKS = { "10", "J", "Q", "K", "A" }

G.INTO = E.weights({ { "COMET", 30 }, { "ICE", 26 }, { "OCEAN", 20 }, { "LAVA", 14 }, { "GAS", 10 } })

G.ORDER = { "HELMET", "GAS", "LAVA", "OCEAN", "ICE", "COMET", "A", "K", "Q", "J", "10" }

G.PAYS = {
    HELMET = { [3] = 80, [4] = 120, [5] = 160, [6] = 200, [7] = 240, [8] = 320, [9] = 400 },
    GAS    = { [3] = 60, [4] = 90,  [5] = 120, [6] = 150, [7] = 180, [8] = 240, [9] = 300 },
    LAVA   = { [3] = 50, [4] = 70,  [5] = 95,  [6] = 120, [7] = 145, [8] = 190, [9] = 240 },
    OCEAN  = { [3] = 40, [4] = 60,  [5] = 80,  [6] = 100, [7] = 120, [8] = 160, [9] = 200 },
    ICE    = { [3] = 32, [4] = 48,  [5] = 64,  [6] = 80,  [7] = 96,  [8] = 128, [9] = 160 },
    COMET  = { [3] = 24, [4] = 36,  [5] = 48,  [6] = 60,  [7] = 72,  [8] = 96,  [9] = 120 },
    A      = { [3] = 20, [4] = 28,  [5] = 40,  [6] = 48,  [7] = 60,  [8] = 80,  [9] = 100 },
    K      = { [3] = 20, [4] = 28,  [5] = 40,  [6] = 48,  [7] = 60,  [8] = 80,  [9] = 100 },
    Q      = { [3] = 16, [4] = 24,  [5] = 32,  [6] = 40,  [7] = 48,  [8] = 64,  [9] = 80 },
    J      = { [3] = 12, [4] = 18,  [5] = 24,  [6] = 30,  [7] = 36,  [8] = 48,  [9] = 60 },
    ["10"] = { [3] = 12, [4] = 18,  [5] = 24,  [6] = 30,  [7] = 36,  [8] = 48,  [9] = 60 },
}

G.SPEC = {
    { "HELMET", 9 }, { "GAS", 10 }, { "LAVA", 11 }, { "OCEAN", 12 }, { "ICE", 13 }, { "COMET", 14 },
    { "A", 7, 2 }, { "K", 8, 2 }, { "Q", 8, 2 }, { "J", 9, 2 }, { "10", 9, 2 },
}
G.WILDS, G.SINGS = { base = 4, free = 5 }, { base = 4, free = 4 }

local function reel(set, n)
    local spec = table.move(G.SPEC, 1, #G.SPEC, 1, {})

    spec[#spec + 1] = { "SING", G.SINGS[set] }

    if n > 1 then spec[#spec + 1] = { "WILD", G.WILDS[set] } end

    return E.strip("event_horizon:" .. set .. ":" .. n, spec)
end

function G.build()
    G.STRIPS, G.FS_STRIPS = {}, {}

    for n = 1, G.MAX_REELS do
        G.STRIPS[n] = reel("base", n)
        G.FS_STRIPS[n] = reel("free", n)
    end
end

G.build()

local nameOf = E.nameOf

local function waysOf(n)
    local w = 1

    for _ = 1, n do w = w * G.ROWS end

    return w
end

G.ways = waysOf

function G.pays(cols, bet, mult)
    local hits, total = E.ways(cols, G.ORDER, G.PAYS, bet // 50, "WILD")

    if mult > 1 then
        for _, hit in ipairs(hits) do hit.pay = hit.pay * mult end

        total = total * mult
    end

    for _, hit in ipairs(hits) do hit.mult = mult end

    return hits, total
end

function G.grow(n, mult)
    if n >= G.MAX_REELS then return n, math.min(mult + 1, G.MULT_MAX) end

    n = n + 1

    return n, n > G.MULT_FROM and mult + 1 or mult
end

function G.setup()
end

function G.state(ctx)
    return { reels = G.START, rows = G.ROWS, ways = waysOf(G.START), mult = 1, max = G.MAX_X, cap = G.MAX_X * ctx.bet }
end

function G.screen(ctx, strips, n)
    local cols = {}

    for reel = 1, n do
        local strip = strips[reel]

        cols[reel] = E.window(strip, F.int(ctx.next, 1, #strip), G.ROWS)
    end

    return cols
end

function G.swallow(ctx, cols)
    local best, most = nil, 0

    for _, sym in ipairs(G.RANKS) do
        local n = 0

        for _, col in ipairs(cols) do
            for _, cell in ipairs(col) do
                if cell == sym then n = n + 1 end
            end
        end

        if n > most then best, most = sym, n end
    end

    if not best then return nil end

    local into, cells = E.pick(ctx.next, G.INTO), {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == best then
                col[r] = into
                cells[#cells + 1] = { c, r }
            end
        end
    end

    return { sym = best, into = into, cells = cells }
end

local function sings(cols)
    local cells = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if nameOf(cell) == "SING" then cells[#cells + 1] = { c, r } end
        end
    end

    return cells
end

local function slowReels(cols)
    local seen, slow, left = 0, nil, 2

    for c, col in ipairs(cols) do
        if seen >= 2 then
            slow = slow or {}
            slow[c] = true
            left = left - 1

            if left == 0 then break end
        end

        for _, cell in ipairs(col) do
            if nameOf(cell) == "SING" then seen = seen + 1 end
        end

        if seen >= 3 then break end
    end

    return slow
end

local function chain(ctx, tl, round, b, first)
    local step, scatter = 0, nil

    while true do
        step = step + 1

        if step == 1 then
            first()
        else
            tl:add("respin", { reels = b.n, ways = waysOf(b.n), mult = b.mult })
        end

        local cols = G.screen(ctx, b.strips, b.n)

        E.stops(tl, cols, slowReels(cols), step == 1 and E.PACE.first or 650, b.n > 5 and 170 or E.PACE.gap)
        tl:wait(E.PACE.settle)

        local cells = sings(cols)

        if #cells >= 3 and not scatter then
            scatter = cells

            if not b.free then
                tl:add("trigger", { cells = cells, spins = G.FS_SPINS })
                tl:wait(E.PACE.beat + 300)
            end
        end

        if b.free and #cells >= 3 and b.total + b.left < G.FS_MAX then
            local more = math.min(G.FS_MORE, G.FS_MAX - b.total - b.left)

            b.left = b.left + more
            tl:add("fs_more", { spins = more, left = b.left, cells = cells })
            tl:wait(E.PACE.beat + 300)
        end

        if b.free and E.chance(ctx.next, G.SWALLOW) then
            local gulp = G.swallow(ctx, cols)

            if gulp then
                tl:add("swallow", gulp)
                tl:wait(E.PACE.highlight + 300)
            end
        end

        local hits, total = G.pays(cols, ctx.bet, b.mult)

        if total == 0 then return scatter, false end

        local room = b.cap - round.win
        local capped = total >= room

        if capped then total = room end

        E.win(tl, round, total, b.part, hits, math.min(1700, 1000 + 120 * #hits))

        if capped then
            tl:add("cap", { amount = round.win })
            tl:wait(E.PACE.intro)

            return scatter, true
        end

        local n, mult = G.grow(b.n, b.mult)

        if n > b.n then
            tl:add("open", { reel = n, reels = n, ways = waysOf(n), mult = mult })
            tl:wait(E.PACE.grow + 400)
        else
            tl:add("charge", { mult = mult })
            tl:wait(E.PACE.grow)
        end

        b.n, b.mult = n, mult
    end
end

function G.free(ctx, tl, round, b)
    b.free, b.part, b.strips = true, "feature", G.FS_STRIPS
    b.n, b.mult, b.left, b.total = G.FS_START, 1, G.FS_SPINS, 0

    round.feature = "free"

    tl:add("fs_start", { spins = b.left, reels = b.n, ways = waysOf(b.n), mult = b.mult })
    tl:wait(E.PACE.intro + 600)

    local won = round.win

    while b.left > 0 do
        b.total, b.left = b.total + 1, b.left - 1

        local _, capped = chain(ctx, tl, round, b, function()
            tl:add("fs_spin", { n = b.total, left = b.left, reels = b.n, ways = waysOf(b.n), mult = b.mult })
        end)

        if capped then break end

        tl:wait(E.PACE.beat)
    end

    tl:add("fs_end", { total = round.win - won, reels = b.n, mult = b.mult })
    tl:wait(E.PACE.beat + 400)
end

local function board(ctx)
    return { n = G.START, mult = 1, strips = G.STRIPS, part = "base", free = false, cap = G.MAX_X * ctx.bet }
end

local function playRound(ctx, tl, round)
    local b = board(ctx)
    local scatter, capped = chain(ctx, tl, round, b, function()
        tl:add("spin", { reels = b.n, ways = waysOf(b.n), mult = b.mult })
    end)

    if scatter and not capped then G.free(ctx, tl, round, b) end
end

function G.play(ctx)
    local round, tl = E.round(ctx)

    playRound(ctx, tl, round)

    return E.close(tl, round)
end
