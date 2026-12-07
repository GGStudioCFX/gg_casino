casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.titan_isle = E.BETS.titan_isle or { 50, 100, 250, 500, 1000 }

local G = { id = "titan_isle", cabinet = "hz", bets = E.BETS.titan_isle }

E.games.titan_isle = G

E.RANK.TITAN = 6
E.BANK.TITAN = true

G.REELS, G.ROWS, G.MAX_ROWS = 3, 3, 6
G.WILD_X = 5
G.MINI, G.MINOR = 10, 25
G.MAJOR = { seed = 100, rate = 0.004 }
G.GRAND = { seed = 1000, rate = 0.002 }
G.TITAN = { seed = 5000, rate = 0.005, level = #G.bets }

G.NUDGE = 0.35
G.ROAR = 0.04
G.FS_SPINS, G.FS_MAX = 8, 40
G.FS_GROW = 0.3

G.LIFT = { [1] = { [2] = 0.30, [3] = 0.05 }, [2] = { [3] = 0.30 } }

G.ORDER = { "TITAN", "MASK", "TOTEM", "DRUM", "A", "K", "Q", "J" }

G.PAYS = { TITAN = 150, MASK = 80, TOTEM = 60, DRUM = 50, A = 30, K = 25, Q = 20, J = 20 }

local function reel(n)
    local spec = {
        { "TITAN", 7, 3 }, { "TITAN", 3 },
        { "MASK", 24 }, { "TOTEM", 27 }, { "DRUM", 30 },
        { "A", 33 }, { "K", 36 }, { "Q", 39 }, { "J", 42 },
        { "COIN", 12 },
        { "WHEEL", 1 },
        { "BLANK", 32 },
    }

    if n == 2 then spec[#spec + 1] = { "WILD", 6 } end

    return E.strip("titan_isle:" .. n, spec)
end

G.STRIPS = { reel(1), reel(2), reel(3) }

local function freeReel(game, n)
    local coins = n == 2 and 14 or game == "ERUPTION" and 12 or 0
    local spec = {
        { "TITAN", 5, 3 }, { "TITAN", 3 },
        { "MASK", 8 }, { "TOTEM", 9 }, { "DRUM", 10 },
        { "A", 10 }, { "K", 10 }, { "Q", 10 }, { "J", 10 },
        { "COIN", coins },
        { "PLUS1", 1 },
        { "BLANK", (n == 2 and 20 or 14) - coins },
    }

    if n == 2 then spec[#spec + 1] = { "WILD", 5 } end

    return E.strip("titan_isle:" .. game .. ":" .. n, spec)
end

G.FREE = {}

for level, game in ipairs({ "STOMP", "RAMPAGE", "ERUPTION" }) do
    G.FREE[game] = {
        level = level, grow = level >= 2,
        strips = { freeReel(game, 1), freeReel(game, 2), freeReel(game, 3) },
    }
end

G.COIN = E.weights({ { 1, 300 }, { 2, 300 }, { 3, 150 }, { 4, 110 }, { 6, 70 }, { 10, 40 }, { 20, 18 }, { 50, 5 }, { 100, 1 } })
G.FS_COIN = E.weights({ { 2, 250 }, { 4, 250 }, { 6, 180 }, { 10, 140 }, { 20, 80 }, { 50, 25 }, { 100, 8 } })

local function coin(ctx, free)
    return { s = "COIN", v = E.pick(ctx.next, free and G.FS_COIN or G.COIN) * ctx.bet // 2 }
end

local nameOf = E.nameOf

function G.pays(cols, bet)
    local hits, total, unit = {}, 0, bet // 50

    for _, sym in ipairs(G.ORDER) do
        local ways, weighted, wilds, cells = 1, 1, 0, {}

        for reel = 1, #cols do
            local n, w = 0, 0

            for row, cell in ipairs(cols[reel]) do
                local name = nameOf(cell)

                if name == sym then
                    n, w = n + 1, w + 1
                    cells[#cells + 1] = { reel, row }
                elseif name == "WILD" and reel > 1 then
                    n, w, wilds = n + 1, w + G.WILD_X, wilds + 1
                    cells[#cells + 1] = { reel, row }
                end
            end

            if n == 0 then
                ways = 0
                break
            end

            ways, weighted = ways * n, weighted * w
        end

        if ways > 0 then
            local chips = G.PAYS[sym] * weighted * unit

            hits[#hits + 1] = { cells = cells, sym = sym, count = #cols, ways = ways, wilds = wilds, pay = chips }
            total = total + chips
        end
    end

    return hits, total
end

G.WHEEL = {
    { "TITAN", 1, 3, 10 },
    { "3X", 50, 1 },
    { "STOMP", 150, 2, 5 },
    { "10X", 18, 1 },
    { "MINI", 50, 2, 2 },
    { "2X", 60, 1 },
    { "RAMPAGE", 100, 2, 6 },
    { "15X", 8, 1 },
    { "MINOR", 30, 2, 3 },
    { "4X", 40, 1 },
    { "ERUPTION", 60, 3, 8 },
    { "25X", 4, 1 },
    { "MAJOR", 12, 2, 5 },
    { "5X", 30, 1 },
    { "GRAND", 4, 3, 8 },
    { "50X", 2, 1 },
}

do
    local list = {}

    for k, wedge in ipairs(G.WHEEL) do list[k] = { k, wedge[2] } end

    G.WHEEL_WEIGHTS = E.weights(list)
end

local function majorKey(ctx, level)
    return E.meterKey(ctx, "major", level)
end

local function grandKey(ctx, level)
    return E.meterKey(ctx, "grand", level)
end

local function titanLevel(ctx)
    return math.min(G.TITAN.level, E.topOf(ctx, G))
end

local function titanKey(ctx)
    local level = titanLevel(ctx)

    if level == #G.bets then return E.key(G.id, "titan") end

    return E.key(G.id, "titan", level)
end

function G.setup(ctx)
    for level, bet in ipairs(G.bets) do
        ctx.meters.define(majorKey(ctx, level), { seed = G.MAJOR.seed * bet, rate = G.MAJOR.rate })
        ctx.meters.define(grandKey(ctx, level), { seed = G.GRAND.seed * bet, rate = G.GRAND.rate })
    end

    ctx.meters.define(titanKey(ctx), { seed = G.TITAN.seed * G.bets[titanLevel(ctx)], rate = G.TITAN.rate })
end

function G.state(ctx)
    local bet, level = ctx.bet, ctx.level

    return {
        jackpots = {
            mini = G.MINI * bet,
            minor = G.MINOR * bet,
            major = ctx.meters.get(majorKey(ctx, level)),
            grand = ctx.meters.get(grandKey(ctx, level)),
            titan = ctx.meters.get(titanKey(ctx)),
        },
        locked = { titan = level < titanLevel(ctx) },
        ways = 27,
    }
end

function G.screen(ctx, strips, rows)
    local cols, stops = E.spin(ctx.next, strips or G.STRIPS, rows or G.ROWS)

    for _, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == "COIN" then col[r] = coin(ctx, strips ~= nil) end
        end
    end

    return cols, stops
end

local function count(col, name)
    local n = 0

    for _, cell in ipairs(col) do
        if nameOf(cell) == name then n = n + 1 end
    end

    return n
end

local function wheels(cols)
    local n = 0

    for _, col in ipairs(cols) do
        if count(col, "WHEEL") > 0 then n = n + 1 end
    end

    return n
end

local function full(col)
    return count(col, "TITAN") == #col
end

local function nudgeOf(strip, stop)
    local n = #strip

    for _, d in ipairs({ -1, 1, -2, 2 }) do
        local ok = true

        for row = 1, G.ROWS do
            if strip[(stop + d + row - 2) % n + 1] ~= "TITAN" then
                ok = false
                break
            end
        end

        if ok then return d end
    end
end

local function slowReels(cols)
    if count(cols[1], "WHEEL") > 0 and count(cols[2], "WHEEL") > 0 then return { [3] = true } end
end

local function coinsOf(cols, reels)
    local cells, amount = {}, 0

    for c, col in ipairs(cols) do
        if not reels or reels[c] then
            for r, cell in ipairs(col) do
                if nameOf(cell) == "COIN" then
                    cells[#cells + 1] = { c, r }
                    amount = amount + cell.v
                end
            end
        end
    end

    return cells, amount
end

local function roarMult(ctx)
    local roll = ctx.next()

    return roll < 0.6 and 2 or roll < 0.9 and 3 or 5
end

function G.wheel(ctx, tl, round, n)
    local level = n

    for to = 3, level + 1, -1 do
        local lift = (G.LIFT[level] or {})[to]

        if lift and E.chance(ctx.next, lift) then
            tl:add("roar", { level = to, from = level })
            tl:wait(E.PACE.intro)
            level = to
            break
        end
    end

    local wedge = select(2, E.pick(ctx.next, G.WHEEL_WEIGHTS))

    local locked = {}

    for k, def in ipairs(G.WHEEL) do
        if def[3] > level then locked[#locked + 1] = k end
    end

    round.feature = round.feature or "wheel"

    tl:add("wheel_start", { level = level, locked = locked })
    tl:wait(F.int(ctx.next, E.PACE.wheelMin, E.PACE.wheelMax))

    local def = G.WHEEL[wedge]
    local label, bet = def[1], ctx.bet
    local paid, free, amount = { feature = 0, jackpot = 0 }, nil, 0
    local shut = def[3] > level

    if shut then
        amount = def[4] * bet
        paid.feature = amount
    elseif label:match("^%d+X$") then
        amount = tonumber(label:match("^(%d+)X$")) * bet
        paid.feature = amount
    elseif G.FREE[label] then
        free = label
    else
        local name = label

        if label == "MINI" then
            amount = G.MINI * bet
        elseif label == "MINOR" then
            amount = G.MINOR * bet
        elseif label == "MAJOR" then
            amount = ctx.meters.hit(majorKey(ctx, ctx.level))
        elseif label == "TITAN" and ctx.level >= titanLevel(ctx) then
            amount = ctx.meters.hit(titanKey(ctx))
        else
            name = "GRAND"
            amount = ctx.meters.hit(grandKey(ctx, ctx.level))
        end

        paid.jackpot = amount
        E.jackpot(round, name)
    end

    tl:add("wheel_stop", { wedge = wedge, label = label, amount = amount, locked = shut, free = free })
    tl:wait(E.PACE.wheelRest)

    return paid, free
end

function G.free(ctx, tl, round, game)
    local def = G.FREE[game]
    local left, n, rows, won = G.FS_SPINS, 0, G.ROWS, 0
    local paying = def.level < 3 and { [2] = true } or nil

    round.feature = "free"

    tl:add("fs_start", { spins = left, game = game })
    tl:wait(E.PACE.intro)

    while left > 0 do
        n, left = n + 1, left - 1

        if def.grow and rows < G.MAX_ROWS and E.chance(ctx.next, G.FS_GROW) then
            rows = rows + 1
            tl:add("fs_grow", { rows = rows })
            tl:wait(E.PACE.grow)
        end

        tl:add("fs_spin", { n = n, left = left, rows = rows })

        local cols = G.screen(ctx, def.strips, rows)

        E.stops(tl, cols)
        tl:wait(E.PACE.settle)

        local cells, amount = coinsOf(cols, paying)

        if amount > 0 then
            tl:add("coins", { cells = cells, amount = amount })
            tl:wait(E.PACE.collect + E.PACE.collectEach * #cells)
            E.win(tl, round, amount, "feature", { { cells = cells, sym = "COIN", count = #cells, pay = amount } }, E.PACE.show)
            won = won + amount
        end

        local hits, total = G.pays(cols, ctx.bet)

        if total > 0 then
            E.win(tl, round, total, "feature", hits, E.PACE.show)
            won = won + total
        end

        local plus = E.find(cols, { PLUS1 = true })

        if #plus > 0 and n + left < G.FS_MAX then
            local more = math.min(#plus, G.FS_MAX - n - left)

            left = left + more
            tl:add("fs_more", { spins = more, left = left, cells = plus })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = won, game = game })
    tl:wait(E.PACE.beat)
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local level, bet = ctx.level, ctx.bet

    ctx.meters.feed(majorKey(ctx, level), bet)
    ctx.meters.feed(grandKey(ctx, level), bet)

    if level >= titanLevel(ctx) then ctx.meters.feed(titanKey(ctx), bet) end

    local cols, stops = G.screen(ctx)

    tl:add("spin", { ways = 27 })
    E.stops(tl, cols, slowReels(cols))
    tl:wait(E.PACE.settle)

    if stops then
        for reel = 1, G.REELS do
            local col = cols[reel]

            if count(col, "TITAN") > 0 and not full(col) and count(col, "WHEEL") == 0 then
                local d = nudgeOf(G.STRIPS[reel], stops[reel])

                if d and E.chance(ctx.next, G.NUDGE) then
                    cols[reel] = { "TITAN", "TITAN", "TITAN" }
                    tl:add("nudge", { reel = reel, by = d, col = { "TITAN", "TITAN", "TITAN" } })
                    tl:wait(E.PACE.beat)
                end
            end
        end
    end

    local n = wheels(cols)
    local hits, total = G.pays(cols, bet)

    if total > 0 and E.chance(ctx.next, G.ROAR) then
        local mult = roarMult(ctx)

        tl:add("titan", { mult = mult })
        tl:wait(E.PACE.beat)

        for _, hit in ipairs(hits) do
            hit.pay, hit.mult = hit.pay * mult, mult
        end

        total = total * mult
    end

    if total > 0 then E.win(tl, round, total, "base", hits, n > 0 and E.PACE.show or nil) end

    for reel = 1, G.REELS do
        if full(cols[reel]) then
            local cells, amount = coinsOf(cols)

            if amount > 0 then
                tl:add("grab", { reel = reel, cells = cells, amount = amount })
                tl:wait(E.PACE.collect + E.PACE.collectEach * #cells)
                E.win(tl, round, amount, "base", { { cells = cells, sym = "COIN", count = #cells, pay = amount } }, n > 0 and E.PACE.show or nil)
            end

            break
        end
    end

    if n > 0 then
        local paid, free = G.wheel(ctx, tl, round, n)

        if paid.feature + paid.jackpot > 0 then E.win(tl, round, paid.feature + paid.jackpot, paid) end
        if free then G.free(ctx, tl, round, free) end
    end

    return E.close(tl, round)
end
