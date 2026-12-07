casino = casino or {}

local E = casino.slotEngine

E.BETS.hop_city = E.BETS.hop_city or { 50, 100, 250, 500, 1000 }

local G = { id = "hop_city", cabinet = "grand", bets = E.BETS.hop_city }

E.games.hop_city = G

G.REELS = 5
G.ROWS = 4
G.MAX_WIN = 5000
G.UNIT = 50
G.TRIGGER = 3
G.FREE = 8
G.FS_MAX = 30
G.MAX_X = 3
G.STICK = 6
G.WILD = "HOPPER"
G.SCATTER = "TROPHY"
G.TOP = "PUMP"

G.SYMBOLS = { "PUMP", "WHEEL", "RIM", "ORNAMENT", "A", "K", "Q", "J", "TEN" }

G.PAYS = {
    PUMP     = { 0, 0, 75, 240, 950 },
    WHEEL    = { 0, 0, 50, 140, 560 },
    RIM      = { 0, 0, 40, 95, 380 },
    ORNAMENT = { 0, 0, 30, 75, 280 },
    A        = { 0, 0, 20, 45, 180 },
    K        = { 0, 0, 18, 45, 140 },
    Q        = { 0, 0, 10, 35, 110 },
    J        = { 0, 0, 10, 30, 95 },
    TEN      = { 0, 0, 10, 30, 90 },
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

local REG = { 8, 9, 10, 10, 11, 11, 11, 12, 12 }
local DEEP = { 30, 18, 12, 10, 4, 4, 3, 3, 3 }

G.REEL = {
    base   = { REG, REG, REG, REG, REG },
    respin = { REG, REG, REG, REG, REG },
    free   = { REG, REG, REG, REG, REG },
    deep   = { DEEP, DEEP, DEEP, DEEP, DEEP },
}

G.SPECIAL = {
    base   = { { 8160, 0, 1840 }, { 9710, 290, 0 }, { 7870, 290, 1840 }, { 9710, 290, 0 }, { 7870, 290, 1840 } },
    respin = { { 10000, 0, 0 }, { 9778, 222, 0 }, { 9778, 222, 0 }, { 9778, 222, 0 }, { 9778, 222, 0 } },
    free   = { { 10000, 0, 0 }, { 9513, 487, 0 }, { 9513, 487, 0 }, { 9513, 487, 0 }, { 9513, 487, 0 } },
    deep   = { { 10000, 0, 0 }, { 6000, 4000, 0 }, { 6000, 4000, 0 }, { 6000, 4000, 0 }, { 6000, 4000, 0 } },
}

local KINDS = { "none", "HOPPER", "TROPHY" }

G.PACE = {
    hop = 750,
    respinFirst = 700,
    respinGap = 170,
    double = 900,
    chainWin = 1000,
    scatter = 1400,
    fsFirst = 800,
    fsGap = 200,
    more = 800,
    fsEnd = 1200,
    maxwin = 1500,
}

function G.build()
    G.W, G.SP = {}, {}

    for mode, reels in pairs(G.REEL) do
        G.W[mode] = {}

        for c, weights in ipairs(reels) do
            local list = {}

            for i, sym in ipairs(G.SYMBOLS) do list[i] = { sym, weights[i] } end

            G.W[mode][c] = E.weights(list)
        end
    end

    for mode, reels in pairs(G.SPECIAL) do
        G.SP[mode] = {}

        for c, weights in ipairs(reels) do
            local list = {}

            for i, kind in ipairs(KINDS) do
                if (weights[i] or 0) > 0 then list[#list + 1] = { kind, weights[i] } end
            end

            G.SP[mode][c] = E.weights(list)
        end
    end

    G.ROWW = {}

    for mask = 0, 15 do
        local list = {}

        for r = 1, G.ROWS do list[r] = { r, (mask >> (r - 1)) & 1 == 1 and G.STICK or 1 } end

        G.ROWW[mask] = E.weights(list)
    end
end

G.build()

local function hopper(v)
    return { s = G.WILD, v = v }
end

local function isHopper(cell)
    return type(cell) == "table" and cell.s == G.WILD
end

G.isHopper = isHopper

local function screen(ctx, mode, held)
    local cols, landed, trophies = {}, {}, {}

    for c = 1, G.REELS do
        local mask = 0

        for r = 1, G.ROWS do
            if held and held[c * 8 + r] then mask = mask | (1 << (r - 1)) end
        end

        local kind = E.pick(ctx.next, G.SP[mode][c])
        local row

        if kind == "HOPPER" then
            row = E.pick(ctx.next, G.ROWW[mask])
        elseif kind == "TROPHY" then
            row = math.floor(ctx.next() * G.ROWS) + 1
        end

        local col = {}

        for r = 1, G.ROWS do
            local v = held and held[c * 8 + r]

            if v then
                if kind == "HOPPER" and row == r then
                    v = math.min(G.MAX_X, v + 1)
                    landed[#landed + 1] = { c, r, v, on = true }
                end

                col[r] = hopper(v)
            elseif row == r and kind == "HOPPER" then
                col[r] = hopper(1)
                landed[#landed + 1] = { c, r, 1 }
            elseif row == r and kind == "TROPHY" then
                col[r] = G.SCATTER
                trophies[#trophies + 1] = { c, r }
            else
                col[r] = E.pick(ctx.next, G.W[mode][c])
            end
        end

        cols[c] = col
    end

    return cols, landed, trophies
end

G.screen = screen

local function freeScreen(ctx, mode, held)
    local cols, wild, landed = {}, {}, {}

    for c = 1, G.REELS do
        local v = held[c]
        local kind

        if c >= 2 then kind = E.pick(ctx.next, G.SP[mode][c]) end

        if kind == "HOPPER" then
            v = math.min(G.MAX_X, (v or 0) + 1)
            landed[#landed + 1] = { c, v }
        end

        local col = {}

        if v then
            for r = 1, G.ROWS do col[r] = hopper(v) end

            wild[c] = v
        else
            for r = 1, G.ROWS do col[r] = E.pick(ctx.next, G.W[mode][c]) end
        end

        cols[c] = col
    end

    return cols, wild, landed
end

G.freeScreen = freeScreen

function G.linePays(cols, unit)
    local hits, total = {}, 0

    for index, line in ipairs(G.LINES) do
        local sym, count, mult = nil, 0, 1

        for c = 1, G.REELS do
            local cell = cols[c][line[c]]

            if isHopper(cell) then
                count, mult = count + 1, mult * cell.v
            elseif sym == nil and G.PAYS[cell] then
                sym, count = cell, count + 1
            elseif sym ~= nil and cell == sym then
                count = count + 1
            else
                break
            end
        end

        if sym == nil and count == G.REELS then sym = G.TOP end

        local pay = sym and G.PAYS[sym][count] or 0

        if pay > 0 then
            local cells = {}

            for c = 1, count do cells[c] = { c, line[c] } end

            local chips = pay * mult * unit

            hits[#hits + 1] = { cells = cells, sym = sym, count = count, line = index, pay = chips, mult = mult }
            total = total + chips
        end
    end

    return hits, total
end

local function payScreen(tl, round, cols, unit, room, part, dur)
    local hits, total = G.linePays(cols, unit)

    if total <= 0 then return 0, false end

    local full = round.win + total >= room

    if full then total = room - round.win end

    E.win(tl, round, total, part, hits, dur)

    if full then
        tl:add("maxwin", { amount = round.win })
        tl:wait(G.PACE.maxwin)
    end

    return total, full
end

local function hasTrophy(col)
    for _, cell in ipairs(col) do
        if cell == G.SCATTER then return true end
    end

    return false
end

local function rolling(cols)
    for c = 2, G.REELS do
        for _, cell in ipairs(cols[c]) do
            if isHopper(cell) then return true end
        end
    end

    return false
end

local function chain(ctx, tl, round, unit, room)
    tl:add("spin")

    local cols, _, trophies = screen(ctx, "base")

    local slow = (hasTrophy(cols[1]) and hasTrophy(cols[3])) and { [5] = true } or nil

    E.stops(tl, cols, slow)
    tl:wait(E.PACE.settle)

    local _, full = payScreen(tl, round, cols, unit, room, "base")
    local n = 0

    while not full and rolling(cols) do
        n = n + 1

        local held, cells, off = {}, {}, {}

        for c = 1, G.REELS do
            for r = 1, G.ROWS do
                local cell = cols[c][r]

                if isHopper(cell) then
                    if c == 1 then
                        off[#off + 1] = { 1, r, cell.v }
                    else
                        held[(c - 1) * 8 + r] = cell.v
                        cells[#cells + 1] = { c - 1, r, cell.v }
                    end
                end
            end
        end

        tl:add("hop", { n = n, cells = cells, off = off })
        tl:wait(G.PACE.hop)
        tl:add("respin", { n = n, held = cells })

        local landed

        cols, landed = screen(ctx, "respin", held)
        E.stops(tl, cols, nil, G.PACE.respinFirst, G.PACE.respinGap)

        local doubles = {}

        for _, l in ipairs(landed) do
            if l.on then doubles[#doubles + 1] = { l[1], l[2], l[3] } end
        end

        if #doubles > 0 then
            tl:add("double", { cells = doubles })
            tl:wait(G.PACE.double)
        end

        tl:wait(E.PACE.settle)
        _, full = payScreen(tl, round, cols, unit, room, "base", G.PACE.chainWin)
    end

    return full, trophies
end

local function cruise(ctx, tl, round, unit, room, mode, trophies)
    round.feature = "cruise"

    tl:add("scatter", { cells = trophies, count = #trophies })
    tl:wait(G.PACE.scatter)
    tl:add("fs_start", { spins = G.FREE })
    tl:wait(E.PACE.intro)

    local spins, n, start, held, full = G.FREE, 0, round.win, {}, false

    while n < spins and not full do
        n = n + 1

        if next(held) then
            local walked, reels, off = {}, {}, {}

            for c = 1, G.REELS do
                local v = held[c]

                if v and c == 1 then
                    off[#off + 1] = { 1, v }
                elseif v then
                    walked[c - 1] = v
                    reels[#reels + 1] = { c - 1, v }
                end
            end

            tl:add("fs_hop", { reels = reels, off = off })
            tl:wait(G.PACE.hop)
            held = walked
        end

        local list = {}

        for c = 1, G.REELS do
            if held[c] then list[#list + 1] = { c, held[c] } end
        end

        tl:add("fs_spin", { n = n, left = spins - n, spins = spins, held = list })

        local cols, wild, landed = freeScreen(ctx, mode, held)

        E.stops(tl, cols, nil, G.PACE.fsFirst, G.PACE.fsGap)

        if #landed > 0 then
            local added = math.min(#landed, G.FS_MAX - spins)

            spins = spins + added
            tl:add("fs_more", { reels = landed, added = added, spins = spins })
            tl:wait(G.PACE.more)
        end

        tl:wait(E.PACE.settle)
        _, full = payScreen(tl, round, cols, unit, room, "feature", G.PACE.chainWin)
        held = wild
    end

    tl:add("fs_end", { total = round.win - start, spins = n, max = full or nil })
    tl:wait(G.PACE.fsEnd)
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, lines = #G.LINES }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local unit = ctx.bet // G.UNIT
    local room = G.MAX_WIN * ctx.bet

    local full, trophies = chain(ctx, tl, round, unit, room)

    if not full and #trophies >= G.TRIGGER then
        cruise(ctx, tl, round, unit, room, "free", trophies)
    end

    return E.close(tl, round)
end
