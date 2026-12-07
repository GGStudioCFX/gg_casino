casino = casino or {}

local E = casino.slotEngine

E.BETS.dock_stack = E.BETS.dock_stack or { 50, 100, 250, 500, 1000 }

local G = { id = "dock_stack", cabinet = "grand", bets = E.BETS.dock_stack }

E.games.dock_stack = G

G.REELS, G.ROWS = 5, 3
G.LINE_BETS = 25
G.MAX_WIN = 2500
G.TRIGGER = 3
G.FREE = 10
G.MORE = 10
G.FS_MAX = 50
G.MULT_MAX = 5

G.RTP = { rtp = 94.4, hit = 27.1, free = 205 }

G.PACE = {
    lock = 900,
    more = 650,
    respin = 650,
    gap = 180,
    crane = 900,
    scatter = 1300,
    maxwin = 1500,
    outro = 2800,
}

G.ORDER = { "LAMP", "SHIP", "CARRIER", "HOOK", "RED", "BLUE", "GREEN", "MAGENTA", "YELLOW" }

G.PAYS = {
    LAMP    = { [3] = 10, [4] = 50, [5] = 500 },
    SHIP    = { [3] = 8, [4] = 30, [5] = 150 },
    CARRIER = { [3] = 6, [4] = 20, [5] = 100 },
    HOOK    = { [3] = 5, [4] = 15, [5] = 75 },
    RED     = { [3] = 3, [4] = 8, [5] = 25 },
    BLUE    = { [3] = 2, [4] = 7, [5] = 20 },
    GREEN   = { [3] = 2, [4] = 6, [5] = 20 },
    MAGENTA = { [3] = 2, [4] = 5, [5] = 15 },
    YELLOW  = { [3] = 1, [4] = 4, [5] = 10 },
}

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 3, 3 }, { 3, 3, 2, 1, 1 }, { 2, 1, 1, 1, 2 }, { 2, 3, 3, 3, 2 }, { 1, 2, 2, 2, 1 },
    { 3, 2, 2, 2, 3 }, { 2, 1, 2, 3, 2 }, { 2, 3, 2, 1, 2 }, { 1, 2, 1, 2, 1 }, { 3, 2, 3, 2, 3 },
    { 2, 2, 1, 2, 2 }, { 2, 2, 3, 2, 2 }, { 1, 1, 3, 1, 1 }, { 3, 3, 1, 3, 3 }, { 1, 3, 1, 3, 1 },
    { 3, 1, 3, 1, 3 }, { 1, 3, 3, 3, 1 }, { 3, 1, 1, 1, 3 }, { 2, 1, 3, 1, 2 }, { 2, 3, 1, 3, 2 },
}

G.SCATTER_REELS = { [1] = true, [3] = true, [5] = true }

G.SPEC = {
    base = {
        w = { LAMP = 25, SHIP = 32, CARRIER = 40, HOOK = 50, RED = 110, BLUE = 120, GREEN = 130, MAGENTA = 140, YELLOW = 150 },
        crane = 20, manifest = 38, stick = 0.2,
    },
    free = {
        w = { LAMP = 300, SHIP = 400, CARRIER = 500, HOOK = 600, RED = 1000, BLUE = 1100, GREEN = 1200 },
        crane = 97, manifest = 300, stick = 0.1,
    },
}

local STACK = {}

for _, sym in ipairs(G.ORDER) do STACK[sym] = true end

local function mode(spec)
    local m = { all = {}, np = {}, stick = spec.stick }

    for c = 1, G.REELS do
        local all, np = {}, {}

        for _, sym in ipairs(G.ORDER) do
            local w = spec.w[sym] or 0

            if w > 0 then
                all[#all + 1] = { sym, w }
                np[#np + 1] = { sym, w }
            end
        end

        if c > 1 then
            all[#all + 1] = { "CRANE", spec.crane }
            np[#np + 1] = { "CRANE", spec.crane }
        end

        if G.SCATTER_REELS[c] then all[#all + 1] = { "MANIFEST", spec.manifest } end

        m.all[c], m.np[c] = E.weights(all), E.weights(np)
    end

    return m
end

G.MODES = { base = mode(G.SPEC.base), free = mode(G.SPEC.free) }

function G.drawReel(next, m, grid, c, free)
    local col, hasM, prev = grid[c], false, nil

    for r = 1, G.ROWS do
        if not free[r] and col[r] == "MANIFEST" then hasM = true end
    end

    for r = 1, G.ROWS do
        if free[r] then
            local sym

            if prev and STACK[prev] and E.chance(next, m.stick) then
                sym = prev
            else
                sym = E.pick(next, hasM and m.np[c] or m.all[c])
            end

            if sym == "MANIFEST" then hasM = true end

            col[r], prev = sym, sym
        else
            prev = nil
        end
    end
end

local ALL = { true, true, true }

function G.land(next, m)
    local grid = {}

    for c = 1, G.REELS do
        grid[c] = {}

        G.drawReel(next, m, grid, c, ALL)
    end

    return grid
end

function G.manifests(grid)
    return E.find(grid, { MANIFEST = true })
end

local function copyCol(col)
    return { col[1], col[2], col[3] }
end

local function lift(tl, fs, cells)
    local before = fs.mult

    fs.mult = math.min(G.MULT_MAX, fs.mult + #cells)

    if fs.mult > before then
        tl:add("crane", { cells = cells, lift = fs.mult - before, mult = fs.mult })
        tl:wait(G.PACE.crane)
    end
end

local function spinOnce(ctx, tl, m, fs)
    local next = ctx.next
    local grid = G.land(next, m)

    local slow

    if grid[1][1] == "MANIFEST" or grid[1][2] == "MANIFEST" or grid[1][3] == "MANIFEST" then
        for r = 1, G.ROWS do
            if grid[3][r] == "MANIFEST" then slow = { [5] = true } end
        end
    end

    E.stops(tl, grid, slow)
    tl:wait(E.PACE.settle)

    if fs then
        local cranes = E.find(grid, { CRANE = true })

        if #cranes > 0 then lift(tl, fs, cranes) end
    end

    local hits, pay = E.lines(grid, G.LINES, G.PAYS, 1, "CRANE")
    local respins = 0

    if pay == 0 then return 0, grid, hits, 0 end

    local locked, syms = {}, {}

    for _, hit in ipairs(hits) do
        if not locked[hit.sym] then
            locked[hit.sym] = true
        end
    end

    for _, sym in ipairs(G.ORDER) do
        if locked[sym] then syms[#syms + 1] = sym end
    end

    local held, cells, count = {}, {}, 0

    for c = 1, G.REELS do
        for r = 1, G.ROWS do
            local sym = grid[c][r]

            if locked[sym] or sym == "CRANE" or sym == "MANIFEST" then
                held[c * 16 + r] = true
                cells[#cells + 1] = { c, r }
                count = count + 1
            end
        end
    end

    tl:add("lock", { cells = cells, syms = syms, held = count })
    tl:wait(G.PACE.lock)

    while count < G.REELS * G.ROWS do
        respins = respins + 1

        local reels, frees = {}, {}

        for c = 1, G.REELS do
            local free, any = {}, false

            for r = 1, G.ROWS do
                free[r] = not held[c * 16 + r]
                any = any or free[r]
            end

            if any then
                reels[#reels + 1] = c
                frees[c] = free
            end
        end

        for _, c in ipairs(reels) do G.drawReel(next, m, grid, c, frees[c]) end

        tl:add("respin", { n = respins, reels = reels })

        local at = tl.now + G.PACE.respin - G.PACE.gap

        for _, c in ipairs(reels) do
            at = at + G.PACE.gap
            tl.now = at
            tl:add("stop", { reel = c, col = copyCol(grid[c]) })
        end

        tl:wait(E.PACE.settle)

        local added, new, cranes = 0, {}, {}

        for _, c in ipairs(reels) do
            for r = 1, G.ROWS do
                if frees[c][r] then
                    local sym = grid[c][r]

                    if sym == "CRANE" or locked[sym] then
                        added = added + 1
                        if sym == "CRANE" then cranes[#cranes + 1] = { c, r } end
                    end

                    if sym == "CRANE" or locked[sym] or sym == "MANIFEST" then
                        held[c * 16 + r] = true
                        new[#new + 1] = { c, r }
                        count = count + 1
                    end
                end
            end
        end

        if added == 0 then break end

        tl:add("lock", { cells = new, syms = syms, held = count })
        tl:wait(G.PACE.more)

        if fs and #cranes > 0 then lift(tl, fs, cranes) end
    end

    hits, pay = E.lines(grid, G.LINES, G.PAYS, 1, "CRANE")

    return pay, grid, hits, respins
end

G.spinOnce = spinOnce

local function payOut(tl, round, amount, part, hits, scale, room, mult)
    for _, hit in ipairs(hits) do hit.pay = hit.pay * scale end

    amount = math.min(amount, room - round.win)

    E.win(tl, round, amount, part, hits)

    if mult then tl.list[#tl.list].mult = mult end

    if round.win >= room then
        tl:add("maxwin", { amount = round.win })
        tl:wait(G.PACE.maxwin)

        return true
    end

    return false
end

local function freeGames(ctx, tl, round, room, lineBet)
    local fs = { mult = 1 }
    local n, left, won, full = 0, G.FREE, 0, false

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE, mult = fs.mult })
    tl:wait(E.PACE.intro)

    while left > 0 and not full do
        n, left = n + 1, left - 1

        tl:add("fs_spin", { n = n, left = left, mult = fs.mult })

        local pay, grid, hits = spinOnce(ctx, tl, G.MODES.free, fs)

        if pay > 0 then
            local before = round.win

            full = payOut(tl, round, pay * lineBet * fs.mult, "feature", hits, lineBet * fs.mult, room, fs.mult)
            won = won + round.win - before
        end

        local manifests = G.manifests(grid)

        if not full and #manifests >= G.TRIGGER and n + left < G.FS_MAX then
            local more = math.min(G.MORE, G.FS_MAX - n - left)

            left = left + more

            tl:add("scatter", { cells = manifests, count = #manifests })
            tl:wait(G.PACE.scatter)
            tl:add("fs_more", { spins = more, left = left, cells = manifests })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = won, spins = n, mult = fs.mult, max = full or nil })
    tl:wait(G.PACE.outro)
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, lines = #G.LINES }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local bet = ctx.bet
    local room = G.MAX_WIN * bet
    local lineBet = bet // G.LINE_BETS

    tl:add("spin")

    local pay, grid, hits = spinOnce(ctx, tl, G.MODES.base)
    local full = false

    if pay > 0 then full = payOut(tl, round, pay * lineBet, "base", hits, lineBet, room) end

    local manifests = G.manifests(grid)

    if not full and #manifests >= G.TRIGGER then
        tl:add("scatter", { cells = manifests, count = #manifests })
        tl:wait(G.PACE.scatter)

        freeGames(ctx, tl, round, room, lineBet)
    end

    return E.close(tl, round)
end
