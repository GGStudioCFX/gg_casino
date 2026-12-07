casino = casino or {}

local E = casino.slotEngine

local G = { id = "prism_falls", cabinet = "crest", bets = E.BETS.prism_falls }

E.games.prism_falls = G

G.SIZE = 7
G.LEAST = 5
G.MAX_WIN = 5000
G.MARK_TOP = 64
G.FREE = { 10, 12, 15 }
G.MORE = 5
G.POT = { seed = 100, cap = 250, rate = 0.0105 }

G.ORDER = { "RUBY", "SAPPHIRE", "EMERALD", "TOPAZ", "AMETHYST", "OPAL", "QUARTZ" }

G.PAYS = {
    RUBY     = { 40, 60, 80, 120, 160, 240, 300, 400, 600, 800, 1500 },
    SAPPHIRE = { 30, 45, 60, 90, 120, 180, 240, 300, 450, 600, 1100 },
    EMERALD  = { 24, 36, 50, 75, 100, 150, 200, 250, 380, 520, 900 },
    TOPAZ    = { 20, 30, 45, 60, 85, 120, 165, 210, 300, 420, 760 },
    AMETHYST = { 15, 24, 34, 45, 60, 90, 120, 150, 230, 340, 600 },
    OPAL     = { 12, 20, 26, 38, 52, 76, 100, 120, 190, 260, 460 },
    QUARTZ   = { 8, 15, 22, 30, 45, 60, 84, 105, 150, 230, 380 },
}

G.CELLS = E.weights({
    { "RUBY", 100 }, { "SAPPHIRE", 110 }, { "EMERALD", 120 }, { "TOPAZ", 130 }, { "AMETHYST", 140 },
    { "OPAL", 150 }, { "QUARTZ", 160 }, { "WILD", 10 }, { "SCATTER", 7 },
})

G.FREE_CELLS = E.weights({
    { "RUBY", 80 }, { "SAPPHIRE", 100 }, { "EMERALD", 120 }, { "TOPAZ", 140 }, { "AMETHYST", 170 },
    { "OPAL", 190 }, { "QUARTZ", 210 }, { "WILD", 33 }, { "SCATTER", 6 },
})

local function payOf(sym, size)
    return G.PAYS[sym][math.min(size, G.LEAST + #G.PAYS[sym] - 1) - G.LEAST + 1]
end

local function potKey(ctx)
    return E.key(G.id, ctx.machine, "pot", ctx.level)
end

function G.setup(ctx)
    for level, bet in ipairs(G.bets) do
        ctx.meters.define(E.key(G.id, ctx.machine, "pot", level), { seed = G.POT.seed * bet, cap = G.POT.cap * bet, rate = G.POT.rate })
    end
end

function G.state(ctx)
    return { pot = { value = ctx.meters.get(potKey(ctx)), cap = G.POT.cap * ctx.bet } }
end

local function cell(ctx, free)
    return (E.pick(ctx.next, free and G.FREE_CELLS or G.CELLS))
end

function G.grid(ctx, free)
    local grid = {}

    for c = 1, G.SIZE do
        grid[c] = {}

        for r = 1, G.SIZE do grid[c][r] = cell(ctx, free) end
    end

    return grid
end

local function copy(grid)
    local out = {}

    for c = 1, #grid do out[c] = table.move(grid[c], 1, #grid[c], 1, {}) end

    return out
end

function G.scatters(grid)
    local n = 0

    for c = 1, G.SIZE do
        for r = 1, G.SIZE do
            if grid[c][r] == "SCATTER" then n = n + 1 end
        end
    end

    return n
end

local function markList(marks)
    local list = {}

    for c = 1, G.SIZE do
        for r = 1, G.SIZE do
            local x = marks[c * 16 + r]

            if x then list[#list + 1] = { c, r, x } end
        end
    end

    return list
end

function G.tumble(ctx, grid, marks, free, room)
    local steps, total, unit = {}, 0, ctx.bet / 20

    while true do
        local clusters = E.clusters(grid, G.SIZE, G.SIZE, G.ORDER, G.LEAST, "WILD")

        if #clusters == 0 then break end

        local hits, win, gone, remove = {}, 0, {}, {}

        for _, cluster in ipairs(clusters) do
            local mult = 0

            for _, at in ipairs(cluster.cells) do
                local x = marks[at[1] * 16 + at[2]]

                if x and x >= 2 then mult = mult + x end
            end

            mult = math.max(mult, 1)

            local chips = E.chips(payOf(cluster.sym, #cluster.cells) * unit * mult)

            hits[#hits + 1] = { cells = cluster.cells, sym = cluster.sym, count = #cluster.cells, mult = mult, pay = chips }
            win = win + chips

            for _, at in ipairs(cluster.cells) do
                local key = at[1] * 16 + at[2]

                if not gone[key] then
                    gone[key] = true
                    remove[#remove + 1] = at
                end
            end
        end

        for _, at in ipairs(remove) do
            local key = at[1] * 16 + at[2]
            local x = marks[key]

            marks[key] = not x and 1 or math.min(x * 2, G.MARK_TOP)
        end

        win = math.min(win, room - total)
        total = total + win

        local fall = E.cascade(grid, G.SIZE, remove, function() return cell(ctx, free) end)
        steps[#steps + 1] = { hits = hits, remove = remove, fall = fall, marks = markList(marks), win = win }

        if total >= room then break end
    end

    return steps, total
end

local function playSteps(tl, round, steps)
    for _, step in ipairs(steps) do
        E.win(tl, round, step.win, round.free and "feature" or "base", step.hits, E.PACE.show)
        tl:add("cascade", { remove = step.remove, fall = step.fall, marks = step.marks, win = step.win })
        tl:wait(E.PACE.cascade)
    end
end

local function freeSpins(scatters)
    return G.FREE[math.min(scatters, 5) - 2]
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local _, potDue = ctx.meters.feed(potKey(ctx), ctx.bet)

    tl:add("spin")
    tl:wait(E.PACE.first)

    local grid = G.grid(ctx, false)

    tl:add("drop", { grid = copy(grid) })
    tl:wait(E.PACE.settle)

    local steps, paid = G.tumble(ctx, grid, {}, false, room)

    playSteps(tl, round, steps)

    local scatters = G.scatters(grid)

    if scatters >= 3 and paid < room then
        local left = freeSpins(scatters)
        local marks, n, won = {}, 0, 0

        round.feature, round.free = "free", true

        tl:add("fs_start", { spins = left })
        tl:wait(E.PACE.intro)

        while left > 0 and paid < room do
            n, left = n + 1, left - 1

            tl:add("fs_spin", { n = n, left = left })
            tl:wait(E.PACE.first)

            local screen = G.grid(ctx, true)

            tl:add("drop", { grid = copy(screen) })
            tl:wait(E.PACE.settle)

            local fsSteps, fsPaid = G.tumble(ctx, screen, marks, true, room - paid)

            playSteps(tl, round, fsSteps)
            paid, won = paid + fsPaid, won + fsPaid

            if G.scatters(screen) >= 3 and paid < room then
                left = left + G.MORE

                tl:add("fs_more", { spins = G.MORE })
                tl:wait(E.PACE.beat)
            end
        end

        round.free = nil

        tl:add("fs_end", { total = won })
        tl:wait(E.PACE.beat)
    end

    if potDue then
        local amount = ctx.meters.hit(potKey(ctx))

        E.jackpot(round, "POT")
        tl:add("pot", { amount = amount })
        tl:wait(E.PACE.beat)
        E.win(tl, round, amount, "jackpot")
    end

    return E.close(tl, round)
end
