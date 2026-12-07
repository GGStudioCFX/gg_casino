casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.blaine_legends = E.BETS.blaine_legends or { 50, 100, 250, 500, 1000 }

local G = { id = "blaine_legends", cabinet = "grand", bets = E.BETS.blaine_legends }

E.games.blaine_legends = G

G.REELS = 5
G.TRAIL_ROWS = 4
G.MAX_WIN = 5000
G.TRIGGER = 3
G.FREE = 8
G.RETRIGGER = 3
G.MORE = 3
G.FS_MAX = 50
G.UNIT = 50

G.PACE = {
    gap = 300,
    legend = { 900, 900, 1100, 1700 },
    fires = 1200,
    grow = 1400,
    maxwin = 1500,
    outro = 2800,
}

G.ORDER = { "GIANT", "THUNDERBIRD", "CHUPACABRA", "GHOST", "CAST", "CAMERA", "COMPASS", "AXE", "A", "K", "Q", "J", "TEN" }
G.LEGENDS = { GIANT = true, THUNDERBIRD = true, CHUPACABRA = true, GHOST = true }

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

G.TRAIL_PAYS = {
    GIANT       = { 0, 0, 150, 450, 1500 },
    THUNDERBIRD = { 0, 0, 120, 360, 1200 },
    CHUPACABRA  = { 0, 0, 100, 300, 900 },
    GHOST       = { 0, 0, 80, 240, 750 },
    CAST        = { 0, 0, 50, 125, 400 },
    CAMERA      = { 0, 0, 40, 100, 300 },
    COMPASS     = { 0, 0, 30, 90, 250 },
    AXE         = { 0, 0, 30, 75, 200 },
    A           = { 0, 0, 25, 60, 150 },
    K           = { 0, 0, 25, 60, 150 },
    Q           = { 0, 0, 20, 50, 125 },
    J           = { 0, 0, 20, 50, 125 },
    TEN         = { 0, 0, 15, 40, 100 },
}

G.RIDGE_PAYS = {
    GIANT       = { 0, 0, 2, 4, 10 },
    THUNDERBIRD = { 0, 0, 2, 3, 8 },
    CHUPACABRA  = { 0, 0, 1, 3, 6 },
    GHOST       = { 0, 0, 1, 2, 5 },
    CAST        = { 0, 0, 1, 2, 4 },
    CAMERA      = { 0, 0, 1, 2, 4 },
    COMPASS     = { 0, 0, 1, 1, 3 },
    AXE         = { 0, 0, 1, 1, 3 },
    A           = { 0, 0, 1, 1, 2 },
    K           = { 0, 0, 1, 1, 2 },
    Q           = { 0, 0, 1, 1, 2 },
    J           = { 0, 0, 1, 1, 2 },
    TEN         = { 0, 0, 1, 1, 2 },
}

local TRAIL = {
    { "GIANT", 40 }, { "THUNDERBIRD", 40 }, { "CHUPACABRA", 50 }, { "GHOST", 50 },
    { "CAST", 80 }, { "CAMERA", 80 }, { "COMPASS", 90 }, { "AXE", 90 },
    { "A", 200 }, { "K", 200 }, { "Q", 220 }, { "J", 220 }, { "TEN", 240 },
}

local RIDGE = {
    { "GIANT", 1 }, { "THUNDERBIRD", 1 }, { "CHUPACABRA", 1 }, { "GHOST", 1 },
    { "CAST", 8 }, { "CAMERA", 8 }, { "COMPASS", 9 }, { "AXE", 9 },
    { "A", 11 }, { "K", 11 }, { "Q", 12 }, { "J", 12 }, { "TEN", 12 }, { "PINE", 30 },
}

local LEGENDS = { { "GIANT", 20 }, { "THUNDERBIRD", 24 }, { "CHUPACABRA", 27 }, { "GHOST", 29 } }

G.SPEC = {
    base = {
        wild = 6, camp = 0.0843, rows = 8, stick = 0.7,
        blocks = { 0.10, 0.03 }, sizes = { { 2, 64 }, { 3, 30 }, { 4, 6 } },
    },
    free = {
        wild = 6, camp = 0.084, rows = 12, stick = 0.7,
        blocks = { 1, 0.344 }, sizes = { { 2, 55 }, { 3, 30 }, { 4, 15 } },
    },
}

G.MODES = {}

local function mode(spec)
    local rest = {}

    for i, entry in ipairs(TRAIL) do rest[i] = entry end

    rest[#rest + 1] = { "WILD", spec.wild }

    return {
        first = E.weights(TRAIL), rest = E.weights(rest), ridge = E.weights(RIDGE), legends = E.weights(LEGENDS),
        sizes = E.weights(spec.sizes), wild = spec.wild, camp = spec.camp, rows = spec.rows, stick = spec.stick,
        blocks = spec.blocks,
    }
end

function G.build()
    for name, spec in pairs(G.SPEC) do G.MODES[name] = mode(spec) end
end

G.build()

G.TABLES = { trail = TRAIL, ridge = RIDGE, legends = LEGENDS }

local function has(col, sym)
    for _, cell in ipairs(col) do
        if cell == sym then return true end
    end

    return false
end

local function copyCol(col)
    return table.move(col, 1, #col, 1, {})
end

function G.trail(ctx, m)
    local cols = {}

    for c = 1, G.REELS do
        local fire

        if E.chance(ctx.next, m.camp) then
            fire = F.int(ctx.next, 1, G.TRAIL_ROWS)
        end

        local col = {}

        for r = 1, G.TRAIL_ROWS do
            col[r] = r == fire and "CAMPFIRE" or E.pick(ctx.next, c == 1 and m.first or m.rest)
        end

        cols[c] = col
    end

    return cols
end

function G.ridge(ctx, m)
    local cols = {}

    for c = 1, G.REELS do
        local col = {}

        for r = 1, m.rows do
            if r > 1 and E.chance(ctx.next, m.stick) then
                col[r] = col[r - 1]
            else
                col[r] = E.pick(ctx.next, m.ridge)
            end
        end

        cols[c] = col
    end

    return cols
end

function G.blocks(ctx, m, lit)
    local list, taken = {}, {}

    for _, odds in ipairs(m.blocks) do
        if not E.chance(ctx.next, odds) then break end

        local size = E.pick(ctx.next, m.sizes)
        local sym = E.pick(ctx.next, m.legends)
        local spots = G.spots(m, lit, taken, size)

        while #spots == 0 and size > 2 do
            size = size - 1
            spots = G.spots(m, lit, taken, size)
        end

        if #spots > 0 then
            local spot = spots[F.int(ctx.next, 1, #spots)]
            local c, r = spot[1], spot[2]

            for x = c, c + size - 1 do
                for y = r, r + size - 1 do taken[x * 16 + y] = true end
            end

            list[#list + 1] = { c = c, r = r, size = size, sym = sym }
        end
    end

    return list
end

function G.spots(m, lit, taken, size)
    local spots = {}

    for c = 1, G.REELS - size + 1 do
        local open = true

        for x = c, c + size - 1 do
            if lit[x] then open = false end
        end

        if open then
            for r = 1, m.rows - size + 1 do
                local free = true

                for x = c, c + size - 1 do
                    for y = r, r + size - 1 do
                        if taken[x * 16 + y] then free = false end
                    end
                end

                if free then spots[#spots + 1] = { c, r } end
            end
        end
    end

    return spots
end

function G.fires(trail)
    local cells = {}

    for c = 1, G.REELS do
        for r = 1, G.TRAIL_ROWS do
            if trail[c][r] == "CAMPFIRE" then cells[#cells + 1] = { c, r } end
        end
    end

    return cells
end

local function slowReels(trail, need)
    local slow, seen = {}, 0

    for c = 1, G.REELS do
        if seen >= need - 1 then slow[c] = true end
        if has(trail[c], "CAMPFIRE") then seen = seen + 1 end
    end

    return next(slow) and slow or nil
end

local function spin(ctx, tl, round, m, room, fs)
    local trail = G.trail(ctx, m)

    local lit = {}

    for c = 2, G.REELS do lit[c] = has(trail[c], "WILD") or nil end

    local landed = G.ridge(ctx, m)
    local ridge = {}

    for c = 1, G.REELS do ridge[c] = copyCol(landed[c]) end

    local blocks = G.blocks(ctx, m, lit)

    for _, b in ipairs(blocks) do
        for x = b.c, b.c + b.size - 1 do
            for y = b.r, b.r + b.size - 1 do ridge[x][y] = b.sym end
        end
    end

    for c = 2, G.REELS do
        if lit[c] then
            for r = 1, m.rows do ridge[c][r] = "WILD" end
        end
    end

    local ways = math.floor(m.rows ^ G.REELS + 0.5)

    if fs then
        tl:add("fs_spin", { n = fs.n, left = fs.left, rows = m.rows, ways = ways })
    else
        tl:add("spin", { rows = m.rows, ways = ways })
    end

    local need = fs and G.RETRIGGER or G.TRIGGER

    E.stops(tl, trail, slowReels(trail, need), nil, G.PACE.gap, function(reel, event)
        event.ridge = landed[reel]

        if lit[reel] then
            local rows = {}

            for r = 1, G.TRAIL_ROWS do
                if trail[reel][r] == "WILD" then rows[#rows + 1] = r end
            end

            tl:add("lantern", { reel = reel, rows = rows })
        end
    end)
    tl:wait(E.PACE.settle)

    for _, b in ipairs(blocks) do
        tl:add("legend", { c = b.c, r = b.r, size = b.size, sym = b.sym })
        tl:wait(G.PACE.legend[b.size])
    end

    local unit = ctx.bet // G.UNIT
    local lineHits, lineWin = E.lines(trail, G.LINES, G.TRAIL_PAYS, unit, "WILD")
    local wayHits, wayWin = E.ways(ridge, G.ORDER, G.RIDGE_PAYS, unit, "WILD")
    local hits = {}

    for _, hit in ipairs(lineHits) do
        hit.set = "trail"
        hits[#hits + 1] = hit
    end

    for _, hit in ipairs(wayHits) do
        hit.set = "ridge"
        hits[#hits + 1] = hit
    end

    local win = lineWin + wayWin

    if win == 0 then return 0, false, trail end

    local full = win >= room

    win = math.min(win, room)
    E.win(tl, round, win, fs and "feature" or "base", hits)

    if full then
        tl:add("maxwin", { amount = round.win })
        tl:wait(G.PACE.maxwin)
    end

    return win, full, trail
end

local function freeGames(ctx, tl, round, m, room)
    local fs = { n = 0, left = G.FREE }
    local won, full = 0, false

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE, rows = m.rows })
    tl:wait(G.PACE.grow)

    while fs.left > 0 and not full do
        fs.n, fs.left = fs.n + 1, fs.left - 1

        local got, trail

        got, full, trail = spin(ctx, tl, round, m, room - won, fs)
        won = won + got

        local fires = G.fires(trail)

        if not full and #fires >= G.RETRIGGER and fs.n + fs.left < G.FS_MAX then
            local add = math.min(G.MORE, G.FS_MAX - fs.n - fs.left)

            fs.left = fs.left + add

            tl:add("scatter", { cells = fires, count = #fires })
            tl:wait(G.PACE.fires)
            tl:add("fs_more", { spins = add, left = fs.left, cells = fires })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = won, spins = fs.n, max = full or nil })
    tl:wait(G.PACE.outro)

    return won
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, ways = 32768 }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet

    local paid, full, trail = spin(ctx, tl, round, G.MODES.base, room)
    local fires = G.fires(trail)

    if not full and #fires >= G.TRIGGER then
        tl:add("scatter", { cells = fires, count = #fires })
        tl:wait(G.PACE.fires)

        freeGames(ctx, tl, round, G.MODES.free, room - paid)
    end

    return E.close(tl, round)
end
