casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.la_mesa_murals = E.BETS.la_mesa_murals or { 50, 100, 250, 500, 1000 }

local G = { id = "la_mesa_murals", cabinet = "grand", bets = E.BETS.la_mesa_murals }

E.games.la_mesa_murals = G

G.COLS = 6
G.ROWS = 5
G.LEAST = 5
G.MAX_WIN = 10000
G.UNIT = 50
G.TRIGGER = 3
G.ALL_NIGHT = 4
G.FREE = 10
G.RETRIGGER = 3
G.MORE = 5
G.FS_MAX = 50
G.FLOOD_MIN = 4
G.FLOOD = 0.022
G.NIGHT_LIGHT = 1 / 6
G.CRESTS = { MINI = 10, MINOR = 25, MAJOR = 100 }

G.PACE = {
    flood = 1400,
    reveal = 55,
    shown = 700,
    double = 900,
    crest = 1000,
    wash = 1000,
    scatter = 1300,
    maxwin = 1500,
}

G.ORDER = { "HALO", "JAGUAR", "ROSE", "CROW", "PINK", "YELLOW", "VIOLET", "BLUE", "LIME" }

G.PAYING = {}

for _, sym in ipairs(G.ORDER) do G.PAYING[sym] = true end

G.PAYS = {
    HALO   = { 150, 225, 300, 450, 600, 900, 1400, 2000, 3000, 4500, 7500 },
    JAGUAR = { 120, 170, 230, 350, 450, 700, 1000, 1400, 2200, 3400, 5800 },
    ROSE   = { 90, 140, 190, 280, 390, 580, 780, 1150, 1700, 2700, 4600 },
    CROW   = { 75, 115, 155, 230, 310, 460, 620, 930, 1400, 2200, 3900 },
    PINK   = { 45, 60, 95, 140, 195, 280, 390, 580, 850, 1400, 2300 },
    YELLOW = { 40, 55, 75, 115, 155, 230, 310, 460, 700, 1100, 1900 },
    VIOLET = { 30, 45, 60, 95, 125, 185, 270, 390, 580, 930, 1550 },
    BLUE   = { 25, 40, 55, 75, 110, 155, 230, 310, 460, 775, 1300 },
    LIME   = { 20, 30, 45, 60, 95, 125, 185, 270, 390, 620, 1150 },
}

G.SPEC = {
    base = {
        cells = {
            { "HALO", 40 }, { "JAGUAR", 50 }, { "ROSE", 60 }, { "CROW", 70 }, { "PINK", 100 }, { "YELLOW", 110 },
            { "VIOLET", 120 }, { "BLUE", 130 }, { "LIME", 140 }, { "WILD", 8 },
        },
        clump = 0.095,
        tags = { { 0, 77000 }, { 1, 19000 }, { 2, 3500 }, { 3, 433 }, { 4, 60 }, { 5, 7 } },
    },
    free = {
        cells = {
            { "HALO", 40 }, { "JAGUAR", 50 }, { "ROSE", 60 }, { "CROW", 70 }, { "PINK", 100 }, { "YELLOW", 110 },
            { "VIOLET", 120 }, { "BLUE", 130 }, { "LIME", 140 }, { "WILD", 10 },
        },
        clump = 0.125,
        tags = { { 0, 80000 }, { 1, 16800 }, { 2, 1530 }, { 3, 1500 }, { 4, 150 }, { 5, 20 } },
    },
}

G.VALUE_SPEC = {
    { 2, 63758 }, { 4, 19000 }, { 6, 8000 }, { 10, 3750 }, { 20, 2000 }, { 30, 800 }, { 50, 400 },
    { 100, 130 }, { 200, 40 }, { "x2", 900 }, { "MINI", 160 }, { "MINOR", 50 }, { "MAJOR", 12 },
}

function G.build()
    G.MODES = {}

    for name, spec in pairs(G.SPEC) do
        G.MODES[name] = { name = name, cells = E.weights(spec.cells), clump = spec.clump, tags = E.weights(spec.tags) }
    end

    G.VALUES = E.weights(G.VALUE_SPEC)
end

G.build()

local function payOf(sym, size)
    local pays = G.PAYS[sym]

    return pays[math.min(size - G.LEAST + 1, #pays)]
end

local function loadWall(save)
    local wall, text = { n = 0 }, save.paint

    if type(text) == "string" and #text == G.COLS * G.ROWS then
        for c = 1, G.COLS do
            for r = 1, G.ROWS do
                if text:byte((c - 1) * G.ROWS + r) == 49 then
                    wall[c * 16 + r] = true
                    wall.n = wall.n + 1
                end
            end
        end
    end

    return wall
end

local function saveWall(save, wall)
    local out = {}

    for c = 1, G.COLS do
        for r = 1, G.ROWS do out[#out + 1] = wall[c * 16 + r] and "1" or "0" end
    end

    save.paint = table.concat(out)
end

local function wallCells(wall)
    local list = {}

    for c = 1, G.COLS do
        for r = 1, G.ROWS do
            if wall[c * 16 + r] then list[#list + 1] = { c, r } end
        end
    end

    return list
end

local function wash(wall)
    for key in pairs(wall) do wall[key] = nil end

    wall.n = 0
end

local function cellOf(ctx, m, left, below)
    if ctx.next() < m.clump then
        local a, b = G.PAYING[left] and left, G.PAYING[below] and below

        if a and b then return ctx.next() < 0.5 and a or b end
        if a or b then return a or b end
    end

    return (E.pick(ctx.next, m.cells))
end

local function count(grid, sym)
    local list = {}

    for c = 1, G.COLS do
        for r = 1, G.ROWS do
            if grid[c][r] == sym then list[#list + 1] = { c, r } end
        end
    end

    return list
end

function G.grid(ctx, m, tags, light)
    local grid = {}

    for c = 1, G.COLS do
        local col = {}

        grid[c] = col

        for r = G.ROWS, 1, -1 do col[r] = cellOf(ctx, m, c > 1 and grid[c - 1][r] or nil, col[r + 1]) end
    end

    local cols = {}

    for c = 1, G.COLS do cols[c] = c end

    F.shuffle(ctx.next, cols)

    for i = 1, math.min(tags, G.COLS) do grid[cols[i]][F.int(ctx.next, 1, G.ROWS)] = "TAG" end

    if light then
        while true do
            local c, r = F.int(ctx.next, 1, G.COLS), F.int(ctx.next, 1, G.ROWS)

            if grid[c][r] ~= "TAG" then
                grid[c][r] = "FLOOD"

                break
            end
        end
    end

    return grid
end

local function refill(ctx, grid, remove, m)
    local gone, fall = {}, {}

    for _, at in ipairs(remove) do gone[at[1] * 16 + at[2]] = true end

    for c = 1, G.COLS do
        local keep, col = {}, {}

        for r = 1, G.ROWS do
            if not gone[c * 16 + r] then keep[#keep + 1] = grid[c][r] end
        end

        local new = G.ROWS - #keep

        for i = 1, #keep do col[new + i] = keep[i] end

        for r = new, 1, -1 do col[r] = cellOf(ctx, m, c > 1 and grid[c - 1][r] or nil, col[r + 1]) end

        grid[c], fall[c] = col, table.move(col, 1, new, 1, {})
    end

    return fall
end

function G.tumble(ctx, grid, wall, m, room)
    local steps, total, unit = {}, 0, ctx.bet // G.UNIT

    while true do
        local clusters = E.clusters(grid, G.COLS, G.ROWS, G.ORDER, G.LEAST, "WILD")

        if #clusters == 0 then break end

        local hits, win, gone, remove, won = {}, 0, {}, {}, {}

        local function take(c, r)
            local key = c * 16 + r

            if not gone[key] then
                gone[key] = true
                remove[#remove + 1] = { c, r }
            end
        end

        for _, cluster in ipairs(clusters) do
            local pay = payOf(cluster.sym, #cluster.cells) * unit

            hits[#hits + 1] = { cells = cluster.cells, sym = cluster.sym, count = #cluster.cells, pay = pay }
            win = win + pay
            won[cluster.sym] = true

            for _, at in ipairs(cluster.cells) do take(at[1], at[2]) end
        end

        for c = 1, G.COLS do
            for r = 1, G.ROWS do
                if won[grid[c][r]] then take(c, r) end
            end
        end

        local paint = {}

        for _, at in ipairs(remove) do
            local key = at[1] * 16 + at[2]

            if not wall[key] then
                wall[key] = true
                wall.n = wall.n + 1
                paint[#paint + 1] = at
            end
        end

        local full = win >= room - total

        win = math.min(win, room - total)
        total = total + win

        local fall = refill(ctx, grid, remove, m)

        steps[#steps + 1] = { hits = hits, remove = remove, fall = fall, paint = paint, win = win, full = full }

        if full then break end
    end

    return steps, total
end

local function playSteps(tl, round, steps, part)
    for _, step in ipairs(steps) do
        E.win(tl, round, step.win, part, step.hits, E.PACE.show)

        if step.full then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)

            return true
        end

        tl:add("cascade", { remove = step.remove, fall = step.fall, paint = step.paint, win = step.win })
        tl:wait(E.PACE.cascade)
    end

    return false
end

local function slowCols(grid)
    local slow, seen = {}, 0

    for c = 1, G.COLS do
        if seen >= G.TRIGGER - 1 and c > G.COLS - 3 then slow[c] = true end

        for r = 1, G.ROWS do
            if grid[c][r] == "TAG" then seen = seen + 1 end
        end
    end

    return slow
end

local function values(ctx, wall)
    local cells, cash, cans, crests = {}, 0, 0, {}

    for _, at in ipairs(wallCells(wall)) do
        local k = E.pick(ctx.next, G.VALUES)

        cells[#cells + 1] = { c = at[1], r = at[2], k = k }
    end

    for _, cell in ipairs(cells) do
        local k = cell.k

        if k == "x2" then
            cans = cans + 1
        elseif G.CRESTS[k] then
            cell.v = G.CRESTS[k] * ctx.bet
            crests[#crests + 1] = cell
        else
            cell.k, cell.v = "cash", ctx.bet * k // 10
            cash = cash + cell.v
        end
    end

    return cells, cash, cans, crests
end

local function lightUp(ctx, tl, round, wall, at, part, room, opts)
    local cells, cash, cans, crests = values(ctx, wall)
    local mult = 1 << math.min(cans, 20)

    tl:add("flood", { c = at[1], r = at[2], cells = cells, cans = cans, mult = mult, cash = cash })
    tl:wait(G.PACE.flood + G.PACE.reveal * #cells + G.PACE.shown)

    if cash > 0 then
        local amount = cash * mult

        if cans > 0 then
            tl:add("double", { cans = cans, mult = mult, from = cash, to = amount })
            tl:wait(G.PACE.double)
        end

        local full = amount >= room - round.win

        amount = math.min(amount, room - round.win)

        E.win(tl, round, amount, part, { { cells = wallCells(wall), sym = "FLOOD", count = wall.n, pay = amount } })

        if full then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)

            return true
        end
    end

    for _, crest in ipairs(crests) do
        local full = crest.v >= room - round.win
        local amount = math.min(crest.v, room - round.win)

        E.jackpot(round, crest.k)
        tl:add("jackpot", { label = crest.k, amount = amount, c = crest.c, r = crest.r })
        tl:wait(G.PACE.crest)
        E.win(tl, round, amount, "jackpot", { { cells = { { crest.c, crest.r } }, sym = crest.k, count = 1, pay = amount } })

        if full then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)

            return true
        end
    end

    return false
end

local function washUp(tl, wall)
    if wall.n == 0 then return end

    tl:add("wash", { cells = wall.n })
    tl:wait(G.PACE.wash)
    wash(wall)
end

local function spin(ctx, tl, round, wall, m, room, part, opts)
    local tags = E.pick(ctx.next, m.tags)
    local grid = G.grid(ctx, m, tags, opts.light)

    E.stops(tl, grid, slowCols(grid))
    tl:wait(E.PACE.settle)

    local steps = G.tumble(ctx, grid, wall, m, room - round.win)

    if playSteps(tl, round, steps, part) then return true, grid end

    local light = count(grid, "FLOOD")[1]

    if light then
        if lightUp(ctx, tl, round, wall, light, part, room, opts) then return true, grid end
        if opts.wash then washUp(tl, wall) end
    end

    return false, grid
end

local function freeGames(ctx, tl, round, wall, mode, room)
    local m = G.MODES.free
    local left, n, won, lights, full = G.FREE, 0, round.win, 0, false

    round.feature = "free"

    tl:add("fs_start", { spins = left, mode = mode })
    tl:wait(E.PACE.intro)

    while left > 0 do
        n, left = n + 1, left - 1

        local light = mode == "allnight" or ctx.next() < G.NIGHT_LIGHT or (left == 0 and lights == 0)

        if light then lights = lights + 1 end

        tl:add("fs_spin", { n = n, left = left, mode = mode, light = light })

        local grid

        full, grid = spin(ctx, tl, round, wall, m, room, "feature", { light = light })

        if full then break end

        local tags = count(grid, "TAG")

        if #tags >= G.RETRIGGER and n + left < G.FS_MAX then
            local more = math.min(G.MORE, G.FS_MAX - n - left)

            left = left + more

            tl:add("scatter", { cells = tags, count = #tags })
            tl:wait(G.PACE.scatter)
            tl:add("fs_more", { spins = more, left = left, cells = tags })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = round.win - won, spins = n, lights = lights, max = full or nil })
    tl:wait(E.PACE.beat)

    if not full then washUp(tl, wall) end

    return full
end

function G.setup()
end

function G.state(ctx)
    local wall = loadWall(ctx.save)

    return { paint = { cells = wallCells(wall), count = wall.n, size = G.COLS * G.ROWS }, max = G.MAX_WIN * ctx.bet }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local wall = loadWall(ctx.save)

    tl:add("spin")

    local m = G.MODES.base
    local light = wall.n >= G.FLOOD_MIN and E.chance(ctx.next, G.FLOOD)
    local full, grid = spin(ctx, tl, round, wall, m, room, "base", { light = light or nil, wash = true })

    local tags = count(grid, "TAG")

    if not full and #tags >= G.TRIGGER then
        local mode = #tags >= G.ALL_NIGHT and "allnight" or "night"

        tl:add("scatter", { cells = tags, count = #tags })
        tl:wait(G.PACE.scatter)

        freeGames(ctx, tl, round, wall, mode, room)
    end

    if full or round.win >= room then wash(wall) end

    saveWall(ctx.save, wall)

    return E.close(tl, round)
end
