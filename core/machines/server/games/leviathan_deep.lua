casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.leviathan_deep = E.BETS.leviathan_deep or { 50, 100, 250, 500, 1000 }

local G = { id = "leviathan_deep", cabinet = "hz", bets = E.BETS.leviathan_deep }

E.games.leviathan_deep = G

G.REELS = 6
G.MAX_WIN = 10000
G.TRIGGER = 4
G.FREE = 12
G.RETRIGGER = 3
G.MORE = 5
G.FS_MAX = 60
G.UNIT = 50

G.PACE = {
    coil = 1700,
    burst = 420,
    rise = 650,
    mult = 380,
    pearls = 1200,
    maxwin = 1500,
    outro = 2800,
}

G.ORDER = { "SERPENT", "TRIDENT", "ANGLER", "CLAM", "NAUTILUS", "JELLY", "A", "K", "Q", "J", "TEN", "NINE" }

G.PAYS = {
    SERPENT  = { 0, 0, 10, 25, 60, 150 },
    TRIDENT  = { 0, 0, 8, 20, 40, 100 },
    ANGLER   = { 0, 0, 6, 15, 30, 75 },
    CLAM     = { 0, 0, 5, 12, 25, 60 },
    NAUTILUS = { 0, 0, 4, 10, 20, 50 },
    JELLY    = { 0, 0, 4, 8, 15, 40 },
    A        = { 0, 0, 2, 5, 10, 25 },
    K        = { 0, 0, 2, 5, 10, 25 },
    Q        = { 0, 0, 2, 4, 8, 20 },
    J        = { 0, 0, 1, 4, 8, 20 },
    TEN      = { 0, 0, 1, 3, 6, 15 },
    NINE     = { 0, 0, 1, 3, 6, 15 },
}

local function mode(spec)
    local first, rest, firstNP, restNP = {}, {}, {}, {}

    for _, entry in ipairs(spec.cells) do
        local sym, w, wr = entry[1], entry[2], entry[3] or entry[2]

        if sym ~= "WILD" then first[#first + 1] = { sym, w } end

        rest[#rest + 1] = { sym, wr }

        if sym ~= "PEARL" then
            if sym ~= "WILD" then firstNP[#firstNP + 1] = { sym, w } end

            restNP[#restNP + 1] = { sym, wr }
        end
    end

    return {
        first = E.weights(first), rest = E.weights(rest),
        firstNP = E.weights(firstNP), restNP = E.weights(restNP),
        rows = E.weights(spec.rows),
        coil = spec.coil, width = E.weights(spec.width),
        start = spec.start or 2, stick = spec.stick or 0, mult = spec.mult or 1,
    }
end

local function cells(pearl)
    return {
        { "SERPENT", 30 }, { "TRIDENT", 36 }, { "ANGLER", 44 }, { "CLAM", 50 }, { "NAUTILUS", 56 }, { "JELLY", 60 },
        { "A", 80 }, { "K", 84 }, { "Q", 90 }, { "J", 94 }, { "TEN", 100 }, { "NINE", 104 },
        { "WILD", 0, 22 }, { "PEARL", pearl },
    }
end

local ROWS = { { 2, 10 }, { 3, 20 }, { 4, 26 }, { 5, 22 }, { 6, 14 }, { 7, 8 } }

G.SPEC = {
    base = {
        cells = cells(36), rows = ROWS, stick = 0.3,
        coil = 1 / 60, start = 2, width = { { 2, 70 }, { 3, 30 } },
    },
    free = {
        cells = cells(30), rows = ROWS, stick = 0.3,
        coil = 0.003, start = 3, width = { { 2, 70 }, { 3, 30 } },
    },
}

G.MODES = {}

function G.build()
    for name, spec in pairs(G.SPEC) do G.MODES[name] = mode(spec) end
end

G.build()

local function has(col, sym)
    for _, cell in ipairs(col) do
        if cell == sym then return true end
    end

    return false
end

local function draw(ctx, m, reel, col)
    local above = col[#col]

    if above and G.PAYS[above] and E.chance(ctx.next, m.stick) then return above end

    local sym = E.pick(ctx.next, reel == 1 and m.first or m.rest)

    if sym == "PEARL" and has(col, "PEARL") then sym = E.pick(ctx.next, reel == 1 and m.firstNP or m.restNP) end

    return sym
end

local function copy(grid)
    local out = {}

    for c, col in ipairs(grid) do out[c] = table.move(col, 1, #col, 1, {}) end

    return out
end

local function waysOf(rows)
    local n = 1

    for _, r in ipairs(rows) do n = n * r end

    return n
end

function G.screen(ctx, m)
    local grid, rows = {}, {}

    for c = 1, G.REELS do
        rows[c] = E.pick(ctx.next, m.rows)

        local col = {}

        for r = 1, rows[c] do col[r] = draw(ctx, m, c, col) end

        grid[c] = col
    end

    return grid, rows
end

function G.pearls(grid)
    local cells = {}

    for c, col in ipairs(grid) do
        for r, cell in ipairs(col) do
            if cell == "PEARL" then cells[#cells + 1] = { c, r } end
        end
    end

    return cells
end

function G.rise(ctx, grid, remove, m)
    local gone = {}

    for _, cell in ipairs(remove) do gone[cell[1] * 16 + cell[2]] = true end

    local rise = {}

    for c = 1, #grid do
        local col, keep, new = grid[c], {}, {}

        for r = 1, #col do
            if not gone[c * 16 + r] then keep[#keep + 1] = col[r] end
        end

        for i = 1, #col - #keep do
            local sym = draw(ctx, m, c, keep)

            keep[#keep + 1], new[i] = sym, sym
        end

        grid[c], rise[c] = keep, new
    end

    return rise
end

local function slowReels(grid, need, from)
    local slow, seen = {}, 0

    for c = 1, G.REELS do
        if seen >= need - 1 and c >= from then slow[c] = true end
        if has(grid[c], "PEARL") then seen = seen + 1 end
    end

    return next(slow) and slow or nil
end

local function cascades(ctx, tl, round, grid, m, room, coil, fs)
    local part = fs and "feature" or "base"
    local unit = ctx.bet // G.UNIT
    local paid = 0

    while true do
        local hits, win = E.ways(grid, G.ORDER, G.PAYS, unit, "WILD")

        if #hits == 0 then break end

        if fs then
            for _, hit in ipairs(hits) do
                hit.pay, hit.mult = hit.pay * fs.mult, fs.mult
            end

            win = win * fs.mult
        end

        local full = win >= room - paid

        win = math.min(win, room - paid)
        paid = paid + win

        E.win(tl, round, win, part, hits, E.PACE.show)

        if full then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)

            return paid, true
        end

        local remove, seen, dive = {}, {}, nil

        for _, hit in ipairs(hits) do
            for _, at in ipairs(hit.cells) do
                local key = at[1] * 16 + at[2]

                if not seen[key] then
                    seen[key] = true
                    remove[#remove + 1] = at

                    if coil and at[1] >= coil.from and at[1] <= coil.to then dive = true end
                end
            end
        end

        if dive then
            for c = coil.from, coil.to do
                for r = 1, #grid[c] do
                    local key = c * 16 + r

                    if not seen[key] then
                        seen[key] = true
                        remove[#remove + 1] = { c, r }
                    end
                end
            end

            coil = nil
        end

        tl:add("burst", { cells = remove, dive = dive })
        tl:wait(G.PACE.burst)

        local rise = G.rise(ctx, grid, remove, m)

        tl:add("rise", { rise = rise, cols = copy(grid) })
        tl:wait(G.PACE.rise)

        if fs then
            fs.mult = fs.mult + 1
            tl:add("mult", { x = fs.mult })
            tl:wait(G.PACE.mult)
        end
    end

    return paid, false
end

local function spin(ctx, tl, round, m, room, fs)
    local grid, rows = G.screen(ctx, m)
    local coil

    if (fs and fs.n == fs.coilAt) or E.chance(ctx.next, m.coil) then
        local width = E.pick(ctx.next, m.width)
        local from = F.int(ctx.next, m.start, G.REELS - width + 1)

        coil = { from = from, to = from + width - 1 }
    end

    local ways = waysOf(rows)

    if fs then
        tl:add("fs_spin", { n = fs.n, left = fs.left, mult = fs.mult, rows = table.move(rows, 1, #rows, 1, {}), ways = ways })
    else
        tl:add("spin", { rows = table.move(rows, 1, #rows, 1, {}), ways = ways })
    end

    E.stops(tl, grid, fs and slowReels(grid, G.RETRIGGER, 6) or slowReels(grid, G.TRIGGER, 1))
    tl:wait(E.PACE.settle)

    if coil then
        for c = coil.from, coil.to do
            for r = 1, #grid[c] do grid[c][r] = "WILD" end
        end

        tl:add("coil", { from = coil.from, to = coil.to, wake = not fs or nil })
        tl:wait(G.PACE.coil)
    end

    local paid, full = cascades(ctx, tl, round, grid, m, room, coil, fs)

    return paid, full, grid
end

local function freeGames(ctx, tl, round, m, room)
    local fs = { mult = m.mult, n = 0, left = G.FREE, coilAt = F.int(ctx.next, 1, G.FREE) }
    local won, full = 0, false

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE, mult = fs.mult })
    tl:wait(E.PACE.intro)

    while fs.left > 0 and not full do
        fs.n, fs.left = fs.n + 1, fs.left - 1

        local got, grid

        got, full, grid = spin(ctx, tl, round, m, room - won, fs)
        won = won + got

        local pearls = G.pearls(grid)

        if not full and #pearls >= G.RETRIGGER and fs.n + fs.left < G.FS_MAX then
            local more = math.min(G.MORE, G.FS_MAX - fs.n - fs.left)

            fs.left = fs.left + more

            tl:add("scatter", { cells = pearls, count = #pearls })
            tl:wait(G.PACE.pearls)
            tl:add("fs_more", { spins = more, left = fs.left, cells = pearls })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = won, spins = fs.n, mult = fs.mult, max = full or nil })
    tl:wait(G.PACE.outro)

    return won
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, ways = 117649 }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local paid, full, grid = spin(ctx, tl, round, G.MODES.base, room)

    local pearls = G.pearls(grid)

    if not full and #pearls >= G.TRIGGER then
        tl:add("scatter", { cells = pearls, count = #pearls })
        tl:wait(G.PACE.pearls)

        freeGames(ctx, tl, round, G.MODES.free, room - paid)
    end

    return E.close(tl, round)
end
