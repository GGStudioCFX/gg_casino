casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.sandy_saucers = E.BETS.sandy_saucers or { 50, 100, 250, 500, 1000 }

local G = { id = "sandy_saucers", cabinet = "grand", bets = E.BETS.sandy_saucers }

E.games.sandy_saucers = G

G.REELS = 6
G.ROWS = 5
G.WAYS = 15625
G.MAX_WIN = 7500
G.LEVELS = { 3, 6, 9, 12 }
G.FREE = 8
G.MORE = 4
G.FS_MAX = 40
G.UNIT = 50

G.PACE = {
    burst = 450,
    fall = 560,
    abduct = 1700,
    drop = 1500,
    mothership = 2400,
    more = 1800,
    maxwin = 1500,
    outro = 3000,
}

G.ORDER = { "ZIB", "KRIX", "PIP", "GLOOB", "COW", "SCOPE", "A", "K", "Q", "J", "TEN", "NINE" }
G.LOW = { "A", "K", "Q", "J", "TEN", "NINE" }
G.GIANT = { "ZIB", "KRIX", "PIP", "GLOOB", "COW", "SCOPE" }

G.PAYS = {
    ZIB   = { 0, 0, 8, 20, 50, 110 },
    KRIX  = { 0, 0, 7, 17, 35, 75 },
    PIP   = { 0, 0, 5, 12, 25, 50 },
    GLOOB = { 0, 0, 4, 10, 20, 45 },
    COW   = { 0, 0, 3, 8, 16, 35 },
    SCOPE = { 0, 0, 3, 7, 14, 30 },
    A     = { 0, 0, 2, 4, 8, 18 },
    K     = { 0, 0, 2, 4, 7, 17 },
    Q     = { 0, 0, 1, 4, 7, 16 },
    J     = { 0, 0, 1, 3, 6, 15 },
    TEN   = { 0, 0, 1, 3, 6, 14 },
    NINE  = { 0, 0, 1, 2, 5, 12 },
}

local function cellWeights(list)
    local first, rest = {}, {}

    for _, entry in ipairs(list) do
        local sym, w, wr = entry[1], entry[2], entry[3] or entry[2]

        if sym ~= "WILD" and w > 0 then first[#first + 1] = { sym, w } end
        if wr > 0 then rest[#rest + 1] = { sym, wr } end
    end

    return { first = E.weights(first), rest = E.weights(rest) }
end

local function mode(spec)
    return {
        cells = cellWeights(spec.cells), fill = cellWeights(spec.fill or spec.cells),
        stick = spec.stick or 0, fillStick = spec.fillStick or spec.stick or 0,
        wilds = E.weights(spec.wilds), shipReel = E.weights(spec.shipReel), ship = E.weights(spec.ship),
    }
end

local function cells(wild, hi, mid, low)
    return {
        { "ZIB", hi[1] }, { "KRIX", hi[2] }, { "PIP", hi[3] }, { "GLOOB", hi[4] }, { "COW", mid[1] }, { "SCOPE", mid[2] },
        { "A", low[1] }, { "K", low[2] }, { "Q", low[3] }, { "J", low[4] }, { "TEN", low[5] }, { "NINE", low[6] },
        { "WILD", 0, wild },
    }
end

G.SPEC = {
    base = {
        cells = cells(8, { 30, 36, 44, 50 }, { 56, 60 }, { 80, 84, 90, 94, 100, 104 }),
        fill = cells(117, { 30, 36, 44, 50 }, { 56, 60 }, { 80, 84, 90, 94, 100, 104 }),
        stick = 0.35, fillStick = 0,
        wilds = { { 3, 50 }, { 4, 35 }, { 5, 15 } },
        shipReel = { { 1, 40 }, { 2, 30 }, { 3, 20 }, { 4, 10 } },
        ship = { { "ZIB", 10 }, { "KRIX", 14 }, { "PIP", 18 }, { "GLOOB", 22 }, { "COW", 28 }, { "SCOPE", 32 } },
    },
    free = {
        cells = cells(20, { 30, 36, 44, 50 }, { 56, 60 }, { 80, 84, 90, 94, 100, 104 }),
        fill = cells(192, { 30, 36, 44, 50 }, { 56, 60 }, { 80, 84, 90, 94, 100, 104 }),
        stick = 0.3, fillStick = 0,
        wilds = { { 3, 40 }, { 4, 40 }, { 5, 20 } },
        shipReel = { { 1, 50 }, { 2, 30 }, { 3, 15 }, { 4, 5 } },
        ship = { { "ZIB", 14 }, { "KRIX", 16 }, { "PIP", 18 }, { "GLOOB", 20 }, { "COW", 24 }, { "SCOPE", 28 } },
    },
}

G.MODES = {}

function G.build()
    for name, spec in pairs(G.SPEC) do G.MODES[name] = mode(spec) end
end

G.build()

local LOW = {}

for _, sym in ipairs(G.LOW) do LOW[sym] = true end

local function draw(ctx, m, reel, above, fill)
    if above and above ~= "WILD" and E.chance(ctx.next, fill and m.fillStick or m.stick) then return above end

    local w = fill and m.fill or m.cells

    return (E.pick(ctx.next, reel == 1 and w.first or w.rest))
end

local function copy(grid)
    local out = {}

    for c, col in ipairs(grid) do out[c] = table.move(col, 1, #col, 1, {}) end

    return out
end

function G.screen(ctx, m)
    local grid = {}

    for c = 1, G.REELS do
        local col = {}

        for r = 1, G.ROWS do col[r] = draw(ctx, m, c, col[r - 1]) end

        grid[c] = col
    end

    return grid
end

function G.fall(ctx, grid, remove, m)
    local gone = {}

    for _, cell in ipairs(remove) do gone[cell[1] * 16 + cell[2]] = true end

    local fall = {}

    for c = 1, #grid do
        local col, keep, new = grid[c], {}, {}

        for r = 1, #col do
            if not gone[c * 16 + r] then keep[#keep + 1] = col[r] end
        end

        for i = 1, #col - #keep do new[i] = draw(ctx, m, c, new[i - 1], true) end

        grid[c] = table.move(keep, 1, #keep, #new + 1, table.move(new, 1, #new, 1, {}))
        fall[c] = new
    end

    return fall
end

function G.abductOf(grid)
    local count = {}

    for _, col in ipairs(grid) do
        for _, sym in ipairs(col) do count[sym] = (count[sym] or 0) + 1 end
    end

    local best, most = nil, 0

    for i = #G.LOW, 1, -1 do
        local n = count[G.LOW[i]] or 0

        if n > most then best, most = G.LOW[i], n end
    end

    if not best then
        for i = #G.ORDER, 1, -1 do
            local n = count[G.ORDER[i]] or 0

            if n > most then best, most = G.ORDER[i], n end
        end
    end

    local at = {}

    for c, col in ipairs(grid) do
        for r, sym in ipairs(col) do
            if sym == best then at[#at + 1] = { c, r } end
        end
    end

    return best, at
end

local function reached(beam)
    for _, level in ipairs(G.LEVELS) do
        if beam.meter == level and not beam.fired[level] then return level end
    end
end

local function pending(beam)
    for _, level in ipairs(G.LEVELS) do
        if beam.meter >= level and not beam.fired[level] then return level end
    end
end

local function abduct(ctx, tl, grid, m)
    local sym, at = G.abductOf(grid)

    tl:add("abduct", { sym = sym, cells = at })
    tl:wait(G.PACE.abduct)

    local fall = G.fall(ctx, grid, at, m)

    tl:add("fall", { fall = fall, cols = copy(grid) })
    tl:wait(G.PACE.fall)
end

function G.dropOn(ctx, grid, m)
    local n = E.pick(ctx.next, m.wilds)
    local reels = { 2, 3, 4, 5, 6 }

    for i = 1, #reels - 1 do
        local j = F.int(ctx.next, i, #reels)

        reels[i], reels[j] = reels[j], reels[i]
    end

    local at = {}

    for _, c in ipairs(reels) do
        if #at == n then break end

        local free = {}

        for r, sym in ipairs(grid[c]) do
            if sym ~= "WILD" then free[#free + 1] = r end
        end

        if #free > 0 then
            local r = free[F.int(ctx.next, 1, #free)]

            grid[c][r] = "WILD"
            at[#at + 1] = { c, r }
        end
    end

    table.sort(at, function(a, b) return a[1] < b[1] end)
    return at
end

local function drop(ctx, tl, grid, m)
    local at = G.dropOn(ctx, grid, m)

    tl:add("drop", { cells = at, cols = copy(grid) })
    tl:wait(G.PACE.drop)
end

local function mothership(ctx, tl, grid, m)
    local reel = E.pick(ctx.next, m.shipReel)
    local row = F.int(ctx.next, 1, G.ROWS - 2)
    local sym = E.pick(ctx.next, m.ship)

    for c = reel, reel + 2 do
        for r = row, row + 2 do grid[c][r] = sym end
    end

    tl:add("mothership", { sym = sym, reel = reel, row = row, cols = copy(grid) })
    tl:wait(G.PACE.mothership)
end

local function chain(ctx, tl, round, grid, m, room, beam, fs)
    local part = fs and "feature" or "base"
    local unit = ctx.bet // G.UNIT
    local paid = 0

    while true do
        local hits, win = E.ways(grid, G.ORDER, G.PAYS, unit, "WILD")

        if #hits > 0 then
            local mult = fs and fs.mult or 1

            if mult > 1 then
                for _, hit in ipairs(hits) do hit.pay, hit.mult = hit.pay * mult, mult end

                win = win * mult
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

            local remove, seen = {}, {}

            for _, hit in ipairs(hits) do
                for _, at in ipairs(hit.cells) do
                    local key = at[1] * 16 + at[2]

                    if not seen[key] then
                        seen[key] = true
                        remove[#remove + 1] = at
                    end
                end
            end

            beam.meter = beam.meter + 1

            tl:add("burst", { cells = remove })
            tl:add("charge", { meter = beam.meter, level = reached(beam) })
            tl:wait(G.PACE.burst)

            local fall = G.fall(ctx, grid, remove, m)

            tl:add("fall", { fall = fall, cols = copy(grid) })
            tl:wait(G.PACE.fall)
        else
            local level = pending(beam)

            if not level then break end

            beam.fired[level] = true

            if level == 3 then
                abduct(ctx, tl, grid, m)
            elseif level == 6 then
                drop(ctx, tl, grid, m)
            elseif level == 9 then
                mothership(ctx, tl, grid, m)
            elseif fs then
                local more = math.max(0, math.min(G.MORE, G.FS_MAX - fs.n - fs.left))

                fs.left, fs.mult, fs.more = fs.left + more, fs.mult + 1, fs.more + 1
                beam.meter, beam.fired = beam.meter - 12, {}

                tl:add("fs_more", { spins = more, left = fs.left, mult = fs.mult, meter = beam.meter })
                tl:wait(G.PACE.more)
            else
                beam.encounter = true
            end
        end
    end

    return paid, false
end

local function newBeam()
    return { meter = 0, fired = {}, encounter = false }
end

local function spin(ctx, tl, round, m, room, beam, fs)
    local grid = G.screen(ctx, m)

    if fs then
        tl:add("fs_spin", { n = fs.n, left = fs.left, mult = fs.mult, meter = beam.meter })
    else
        tl:add("spin", { ways = G.WAYS })
    end

    E.stops(tl, grid)
    tl:wait(E.PACE.settle)

    return chain(ctx, tl, round, grid, m, room, beam, fs)
end

local function freeGames(ctx, tl, round, m, room)
    local fs = { n = 0, left = G.FREE, mult = 1, more = 0 }
    local beam = newBeam()
    local won, full = 0, false

    round.feature = "encounter"

    tl:add("fs_start", { spins = G.FREE, mult = fs.mult })
    tl:wait(E.PACE.intro)

    while fs.left > 0 and not full do
        fs.n, fs.left = fs.n + 1, fs.left - 1

        local got

        got, full = spin(ctx, tl, round, m, room - won, beam, fs)
        won = won + got
    end

    tl:add("fs_end", { total = won, spins = fs.n, mult = fs.mult, max = full or nil })
    tl:wait(G.PACE.outro)

    return won, full, fs
end

function G.setup()
end

function G.state(ctx)
    return { max = G.MAX_WIN * ctx.bet, ways = G.WAYS }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local beam = newBeam()
    local paid, full = spin(ctx, tl, round, G.MODES.base, room, beam)

    if not full and beam.encounter then freeGames(ctx, tl, round, G.MODES.free, room - paid) end

    return E.close(tl, round)
end
