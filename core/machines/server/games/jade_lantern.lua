casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.jade_lantern = E.BETS.jade_lantern or { 50, 100, 250, 500, 1000 }

local G = { id = "jade_lantern", cabinet = "pillar", bets = E.BETS.jade_lantern }

E.games.jade_lantern = G

G.REELS, G.ROWS = 5, 3
G.CELLS = G.REELS * G.ROWS
G.TRIGGER = 6
G.WHEEL_LANTERNS = 3
G.RESPINS = 3
G.FREE_GAMES = 8

G.MINI, G.MINOR = 10, 50
G.MAJOR = { seed = 500, rate = 0.002 }
G.GRAND = { seed = 10000, cap = 25000, rate = 0.003 }

G.WHEEL_MS = { 7000, 9000 }
G.TURNS = { 3, 4 }

G.ORDER = { "KOI", "CRANE", "PEONY", "FAN", "A", "K", "Q", "J", "T" }

G.PAYS = {
    KOI   = { [3] = 75, [4] = 220, [5] = 750 },
    CRANE = { [3] = 60, [4] = 180, [5] = 600 },
    PEONY = { [3] = 45, [4] = 130, [5] = 450 },
    FAN   = { [3] = 35, [4] = 110, [5] = 375 },
    A     = { [3] = 20, [4] = 60, [5] = 180 },
    K     = { [3] = 20, [4] = 60, [5] = 180 },
    Q     = { [3] = 15, [4] = 45, [5] = 150 },
    J     = { [3] = 15, [4] = 45, [5] = 150 },
    T     = { [3] = 15, [4] = 35, [5] = 150 },
}

local function reel(n)
    local spec = {
        { "KOI", 1, 2 }, { "KOI", 2 }, { "CRANE", 5 }, { "PEONY", 5 }, { "FAN", 6 },
        { "A", 7 }, { "K", 7 }, { "Q", 8 }, { "J", 8 }, { "T", 8 },
        { "LANTERN", 2 }, { "LANTERN", 1, 3 },
    }

    if n >= 2 and n <= 4 then spec[#spec + 1] = { "WILD", 2 } end
    if n == G.REELS then spec[#spec + 1] = { "WHEEL", 1 } end

    return E.strip("jade_lantern:" .. n, spec)
end

local function freeReel(n)
    local spec = {
        { "KOI", 1, 2 }, { "KOI", 2 }, { "CRANE", 5 }, { "PEONY", 5 }, { "FAN", 6 },
        { "A", 6 }, { "K", 6 }, { "Q", 7 }, { "J", 7 }, { "T", 7 },
        { "LANTERN", 4 }, { "LANTERN", 2, 2 }, { "LANTERN", 1, 3 },
    }

    if n >= 2 and n <= 4 then spec[#spec + 1] = { "WILD", 3 } end

    return E.strip("jade_lantern:free:" .. n, spec)
end

G.STRIPS = { reel(1), reel(2), reel(3), reel(4), reel(5) }
G.FREE = { freeReel(1), freeReel(2), freeReel(3), freeReel(4), freeReel(5) }

G.VALUES = E.weights({
    { 1, 460 }, { 2, 260 }, { 3, 120 }, { 5, 75 }, { 8, 35 }, { 10, 25 }, { 15, 10 }, { "MINI", 22 }, { "MINOR", 4 },
})

G.HOLD_VALUES = E.weights({
    { 1, 460 }, { 2, 260 }, { 3, 120 }, { 5, 75 }, { 8, 35 }, { 10, 25 }, { 15, 10 }, { "MINI", 22 }, { "MINOR", 4 },
})

G.LAND = { 0.08, 0.08, 0.08, 0.08, 0.08, 0.075, 0.07, 0.06, 0.05, 0.04, 0.028, 0.018, 0.01, 0.005 }

function G.coin(ctx, values)
    local value = E.pick(ctx.next, values or G.VALUES)

    if value == "MINI" then return { s = "LANTERN", jp = "MINI", v = G.MINI * ctx.bet } end
    if value == "MINOR" then return { s = "LANTERN", jp = "MINOR", v = G.MINOR * ctx.bet } end

    return { s = "LANTERN", v = value * ctx.bet }
end

local function isLantern(cell)
    return type(cell) == "table" and cell.s == "LANTERN"
end

G.isLantern = isLantern

local function lanternsOf(cols)
    local list = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if isLantern(cell) then list[#list + 1] = { c = c, r = r, sym = cell } end
        end
    end

    return list
end

G.lanternsOf = lanternsOf

G.WEDGES = {
    "GRAND", "20X", "FREE GAMES", "50X", "HOLD & SPIN", "15X", "MINOR", "30X",
    "MAJOR", "25X", "FREE GAMES", "100X", "HOLD & SPIN", "10X", "40X", "15X",
}

G.SIZES = { 8, 24, 24, 24, 24, 24, 24, 24, 16, 24, 24, 24, 24, 24, 24, 24 }

G.WEIGHTS = {
    2, 12000, 3500, 6000, 3500, 12500, 2500, 8000,
    300, 10000, 3500, 1200, 3500, 11500, 9000, 12500,
}

G.SPAN = {}

do
    local at = -G.SIZES[1] / 2

    for k, size in ipairs(G.SIZES) do
        G.SPAN[k] = { math.floor(at), math.floor(at + size) }
        at = at + size
    end
end

do
    local list = {}

    for k, weight in ipairs(G.WEIGHTS) do list[k] = { k, weight } end

    G.WHEEL = E.weights(list)
end

function G.credits(label)
    return tonumber(label:match("^(%d+)X$"))
end

local function meterKey(ctx, name, level)
    level = level or ctx.level

    if E.meterKey then
        local named = ctx.game == G.id and ctx or { game = G.id, bank = ctx.bank, machine = ctx.machine }
        local key = E.meterKey(named, name, level)

        return key
    end

    if ctx.bank ~= nil then return E.key(G.id, "bank", ctx.bank, name, level) end

    return E.key(G.id, "solo", ctx.machine, name, level)
end

G.meterKey = meterKey

function G.setup(ctx)
    for level, bet in ipairs(G.bets) do
        ctx.meters.define(meterKey(ctx, "major", level), { seed = G.MAJOR.seed * bet, rate = G.MAJOR.rate })
        ctx.meters.define(meterKey(ctx, "grand", level), { seed = G.GRAND.seed * bet, cap = G.GRAND.cap * bet, rate = G.GRAND.rate })
    end
end

function G.state(ctx)
    local bet = ctx.bet

    return {
        jackpots = {
            mini = G.MINI * bet,
            minor = G.MINOR * bet,
            major = ctx.meters.get(meterKey(ctx, "major")),
            grand = ctx.meters.get(meterKey(ctx, "grand")),
        },
        must = { grand = G.GRAND.cap * bet },
        wheel = ctx.session.wheel or 0,
    }
end

function G.screen(ctx, free)
    local cols = E.spin(ctx.next, free and G.FREE or G.STRIPS, G.ROWS)

    for _, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == "LANTERN" then col[r] = G.coin(ctx) end
        end
    end

    return cols
end

function G.pays(cols, bet)
    return E.ways(cols, G.ORDER, G.PAYS, bet / 50, "WILD")
end

local function hasWheel(cols)
    for _, cell in ipairs(cols[G.REELS]) do
        if cell == "WHEEL" then return true end
    end

    return false
end

local function topUp(ctx, cols, want)
    while #lanternsOf(cols) < want do
        local free = {}

        for c, col in ipairs(cols) do
            for r, cell in ipairs(col) do
                if not isLantern(cell) and cell ~= "WHEEL" then free[#free + 1] = { c, r } end
            end
        end

        local cell = free[F.int(ctx.next, 1, #free)]

        cols[cell[1]][cell[2]] = G.coin(ctx)
    end
end

local function placeWheel(ctx, cols)
    if hasWheel(cols) then return end

    local rows = {}

    for r, cell in ipairs(cols[G.REELS]) do
        if not isLantern(cell) then rows[#rows + 1] = r end
    end

    if #rows == 0 then rows = { 1, 2, 3 } end

    cols[G.REELS][rows[F.int(ctx.next, 1, #rows)]] = "WHEEL"
end

local function slowReels(cols, free)
    local slow, seen = {}, 0

    for c, col in ipairs(cols) do
        if c >= 4 and seen >= G.WHEEL_LANTERNS and (seen < G.TRIGGER or (c == G.REELS and not free)) then slow[c] = true end

        for _, cell in ipairs(col) do
            if isLantern(cell) then seen = seen + 1 end
        end
    end

    return slow
end

local function stops(tl, cols, slow)
    local list = tl.list
    local from = #list

    E.stops(tl, cols, slow)

    local out, seen = {}, 0

    for i = from + 1, #list do
        local event = list[i]

        out[#out + 1] = event

        if event.t == "stop" then
            local rows = {}

            for r, cell in ipairs(cols[event.reel]) do
                if isLantern(cell) then rows[#rows + 1] = r end
            end

            if #rows > 0 then
                seen = seen + #rows
                out[#out + 1] = { t = "lantern", at = event.at, reel = event.reel, rows = rows, count = seen }
            end
        end
    end

    for i = #list, from + 1, -1 do list[i] = nil end
    for _, event in ipairs(out) do list[#list + 1] = event end
end

local function better(a, b)
    if not a then return b end
    if not b then return a end

    return E.RANK[b] > E.RANK[a] and b or a
end

function G.hold(ctx, tl, round, start, opts)
    opts = opts or {}

    local board = E.board(G.REELS, G.ROWS)

    for _, item in ipairs(start) do E.hold(board, item.c, item.r, item.sym) end

    tl:add("hs_start", { coins = E.held(board), rows = G.ROWS, respins = G.RESPINS, from = opts.from or "lanterns" })
    tl:wait(E.PACE.intro)

    E.holdSpin(tl, board, {
        field = "coins",
        respins = G.RESPINS,
        land = function()
            return E.chance(ctx.next, G.LAND[board.count]) and G.coin(ctx, G.HOLD_VALUES) or nil
        end,
    })

    local cash, jackpots, label = 0, 0, nil

    for _, item in ipairs(E.held(board)) do
        local coin = item.sym

        if coin.jp then
            jackpots = jackpots + coin.v
            label = better(label, coin.jp)
        else
            cash = cash + coin.v
        end
    end

    if board.count == G.CELLS then
        local amount = ctx.meters.hit(meterKey(ctx, "grand"))

        jackpots = jackpots + amount
        label = "GRAND"

        tl:add("hs_full", { amount = amount })
        tl:add("jackpot", { label = "GRAND", amount = amount })
        tl:wait(E.PACE.beat)
    end

    if label then E.jackpot(round, label) end

    round.feature = round.feature or "hold"

    tl:add("hs_end", { total = cash + jackpots, jackpot = label })
    tl:wait(E.PACE.beat)

    return cash, jackpots
end

local function turn(ctx, tl, want)
    local wedge = want or select(2, E.pick(ctx.next, G.WHEEL))
    local span = G.SPAN[wedge]
    local size = span[2] - span[1]
    local margin = math.max(1, size // 6)
    local at = (span[1] + F.int(ctx.next, margin, size - margin)) % 360
    local from = (ctx.session.wheel or 0) % 360
    local to = from + 360 * F.int(ctx.next, G.TURNS[1], G.TURNS[2]) + (at - from) % 360
    local ms = F.int(ctx.next, G.WHEEL_MS[1], G.WHEEL_MS[2])

    ctx.session.wheel = at

    tl:add("wheel_spin", { from = from, to = to, ms = ms, wedge = wedge, label = G.WEDGES[wedge] })
    tl:wait(ms)

    return wedge, G.WEDGES[wedge]
end

function G.wheel(ctx, tl, round, cols, want)
    local cell, lit = nil, {}

    for r, sym in ipairs(cols[G.REELS]) do
        if sym == "WHEEL" and not cell then cell = { G.REELS, r } end
    end

    for _, item in ipairs(lanternsOf(cols)) do lit[#lit + 1] = { item.c, item.r } end

    round.feature = round.feature or "wheel"

    tl:add("wheel_trigger", { wheel = cell, lanterns = lit })
    tl:wait(E.PACE.intro)

    local wedge, label = turn(ctx, tl, want)
    local credits = G.credits(label)
    local amount = 0

    if credits then
        amount = credits * ctx.bet
    elseif label == "MINOR" then
        amount = G.MINOR * ctx.bet
    elseif label == "MAJOR" or label == "GRAND" then
        amount = ctx.meters.hit(meterKey(ctx, label:lower()))
    end

    tl:add("wheel_stop", { wedge = wedge, label = label, amount = amount })
    tl:wait(E.PACE.wheelRest)

    if credits then
        E.win(tl, round, amount, "feature", {})
    elseif amount > 0 then
        E.jackpot(round, label)
        tl:add("jackpot", { label = label, amount = amount })
        tl:wait(E.PACE.beat)
        E.win(tl, round, amount, "jackpot", {})
    end

    return label
end

function G.free(ctx, tl, round, games)
    round.feature = round.feature or "free"

    tl:add("fs_start", { games = games })
    tl:wait(E.PACE.intro)

    local won = 0

    for n = 1, games do
        tl:add("fs_spin", { n = n, left = games - n })

        local cols = G.screen(ctx, true)

        stops(tl, cols, slowReels(cols, true))
        tl:wait(E.PACE.settle)

        local hits, total = G.pays(cols, ctx.bet)
        local lit = lanternsOf(cols)
        local start = #lit >= G.TRIGGER

        if total > 0 then
            E.win(tl, round, total, "feature", hits, start and E.PACE.highlight or E.PACE.show)
            won = won + total
        end

        if start then
            local cash, jackpots = G.hold(ctx, tl, round, lit, { from = "free" })

            E.win(tl, round, cash + jackpots, { feature = cash, jackpot = jackpots })
            won = won + cash + jackpots
        end
    end

    tl:add("fs_end", { total = won })
    tl:wait(E.PACE.beat)

    return won
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local meters = ctx.meters

    meters.feed(meterKey(ctx, "major"), ctx.bet)

    local _, grandDue = meters.feed(meterKey(ctx, "grand"), ctx.bet)
    local cols = G.screen(ctx, false)
    local want = grandDue and 1 or nil

    if want then
        placeWheel(ctx, cols)
        topUp(ctx, cols, G.WHEEL_LANTERNS)
    end

    local lit = lanternsOf(cols)
    local spinsWheel = hasWheel(cols) and #lit >= G.WHEEL_LANTERNS
    local held = #lit >= G.TRIGGER

    tl:add("spin")
    stops(tl, cols, slowReels(cols, false))
    tl:wait(E.PACE.settle)

    local hits, total = G.pays(cols, ctx.bet)

    if total > 0 then E.win(tl, round, total, "base", hits, (spinsWheel or held) and E.PACE.highlight or nil) end

    local holds, games = {}, 0

    if held then holds[#holds + 1] = "lanterns" end

    if spinsWheel then
        local label = G.wheel(ctx, tl, round, cols, want)

        if label == "FREE GAMES" then games = G.FREE_GAMES end
        if label == "HOLD & SPIN" then holds[#holds + 1] = "wheel" end
    end

    for _, from in ipairs(holds) do
        local cash, jackpots = G.hold(ctx, tl, round, lit, { from = from })

        E.win(tl, round, cash + jackpots, { feature = cash, jackpot = jackpots })
    end

    if games > 0 then G.free(ctx, tl, round, games) end

    return E.close(tl, round)
end
