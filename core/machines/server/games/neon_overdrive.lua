casino = casino or {}

local E = casino.slotEngine

E.BETS.neon_overdrive = E.BETS.neon_overdrive or { 50, 100, 250, 500, 1000 }

local G = { id = "neon_overdrive", cabinet = "hz", bets = E.BETS.neon_overdrive }

E.games.neon_overdrive = G

G.REELS, G.ROWS = 5, 3
G.CELLS = G.REELS * G.ROWS
G.TRIGGER = 6
G.RESPINS = 3
G.MAX_WIN = 5000
G.MINI, G.MINOR, G.MAJOR, G.GRAND = 20, 50, 200, 1000
G.GRAND_LEVEL = #G.bets

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 3, 3 }, { 3, 3, 2, 1, 1 }, { 2, 1, 1, 1, 2 }, { 2, 3, 3, 3, 2 }, { 1, 2, 2, 2, 1 },
    { 3, 2, 2, 2, 3 }, { 2, 1, 2, 3, 2 }, { 2, 3, 2, 1, 2 }, { 1, 2, 1, 2, 1 }, { 3, 2, 3, 2, 3 },
    { 2, 2, 1, 2, 2 }, { 2, 2, 3, 2, 2 }, { 1, 1, 3, 1, 1 }, { 3, 3, 1, 3, 3 }, { 1, 3, 1, 3, 1 },
}

G.ORDER = { "CAR", "SEVEN", "SHADES", "BOOMBOX", "CASSETTE", "PALM", "BAR" }

G.PAYS = {
    CAR      = { 0, 90, 360, 1800 },
    SEVEN    = { 0, 70, 225, 900 },
    SHADES   = { 0, 55, 145, 540 },
    BOOMBOX  = { 0, 50, 110, 360 },
    CASSETTE = { 0, 40, 90, 270 },
    PALM     = { 0, 20, 55, 180 },
    BAR      = { 0, 20, 35, 145 },
}

G.SPEC = {
    syms = {
        CAR = { 2, 3 }, SEVEN = { 3, 3 }, SHADES = { 4, 3 }, BOOMBOX = { 5, 3 },
        CASSETTE = { 6, 3 }, PALM = { 8, 3 }, BAR = { 10, 3 },
    },
    wild = 4, coins = 3, coinRuns = 4, driver = 1,
}

local LINE_PAYS = {}

function G.build()
    local spec = G.SPEC
    local strips = {}

    for n = 1, G.REELS do
        local list = {}

        for _, sym in ipairs(G.ORDER) do
            list[#list + 1] = { sym, spec.syms[sym][1] }
            list[#list + 1] = { sym, spec.syms[sym][2], 2 }
        end

        if n >= 2 and n <= 4 then list[#list + 1] = { "WILD", spec.wild } end
        if n == G.REELS then list[#list + 1] = { "DRIVER", spec.driver } end

        local base = E.strip("neon_overdrive:" .. n, list)
        local units, total = {}, spec.coins + spec.coinRuns

        for k = 1, total do units[k] = 1 end
        for k = 1, spec.coinRuns do units[math.floor(k * (total + 1) / (spec.coinRuns + 1))] = 2 end

        local strip, step, u = {}, #base / total, 1

        for i, sym in ipairs(base) do
            strip[#strip + 1] = sym

            while u <= total and i >= math.floor(u * step + 0.5) do
                for _ = 1, units[u] do strip[#strip + 1] = "COIN" end

                u = u + 1
            end
        end

        strips[n] = strip
    end

    G.STRIPS = strips

    for sym, row in pairs(G.PAYS) do LINE_PAYS[sym] = { 0, row[1], row[2], row[3], row[4] } end
end

G.build()

G.COIN = E.weights({
    { 1, 600 }, { 2, 250 }, { 3, 100 }, { 5, 45 }, { 10, 20 }, { 15, 7 }, { 25, 3 },
    { "MINI", 2 }, { "MINOR", 1 },
})
G.HOLD_COIN = E.weights({
    { 1, 300 }, { 2, 260 }, { 3, 160 }, { 5, 110 }, { 10, 55 }, { 15, 22 }, { 25, 10 },
    { "MINI", 12 }, { "MINOR", 3 }, { "MAJOR", 1 },
})

G.LAND = { 0.094, 0.094, 0.094, 0.094, 0.094, 0.085, 0.081, 0.072, 0.064, 0.051, 0.038, 0.026, 0.015, 0.0085 }
G.TURBO = 0.09
G.TURBO_X3 = 0.3
G.DRIVER = 0.10

local function isCoin(sym)
    return type(sym) == "table" and sym.s == "COIN"
end

function G.coin(ctx, values)
    local value = E.pick(ctx.next, values or G.COIN)

    if type(value) == "string" then return { s = "COIN", jp = value, v = G[value] * ctx.bet } end

    return { s = "COIN", v = value * ctx.bet }
end

function G.pays(cols, bet)
    return E.lines(cols, G.LINES, LINE_PAYS, bet // 50, "WILD")
end

function G.setup() end

local function grandAt(ctx)
    return ctx.level >= math.min(G.GRAND_LEVEL, E.topOf(ctx, G))
end

function G.state(ctx)
    local bet = ctx.bet

    return {
        jackpots = { mini = G.MINI * bet, minor = G.MINOR * bet, major = G.MAJOR * bet, grand = G.GRAND * bet },
        locked = { grand = not grandAt(ctx) },
        lines = #G.LINES,
        maxWin = G.MAX_WIN * bet,
    }
end

function G.screen(ctx)
    local cols = E.spin(ctx.next, G.STRIPS, G.ROWS)

    for _, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == "COIN" then col[r] = G.coin(ctx) end
        end
    end

    return cols
end

local function coinsOf(cols)
    local list = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if isCoin(cell) then list[#list + 1] = { c = c, r = r, sym = cell } end
        end
    end

    return list
end

local function slowReels(cols)
    local slow, seen = nil, 0

    for c = 1, G.REELS do
        if c >= 4 and seen >= 3 and seen < G.TRIGGER then
            slow = slow or {}
            slow[c] = true
        end

        for _, cell in ipairs(cols[c]) do
            if isCoin(cell) then seen = seen + 1 end
        end
    end

    return slow
end

local function worth(list)
    local cash, jackpots, label = 0, 0, nil

    for _, item in ipairs(list) do
        local sym = item.sym

        if sym.jp then
            jackpots = jackpots + sym.v

            if not label or E.RANK[sym.jp] > E.RANK[label] then label = sym.jp end
        else
            cash = cash + sym.v
        end
    end

    return cash, jackpots, label
end

local function capped(round, room, cash, jackpots)
    local left = math.max(0, room - round.win)
    local j = math.min(jackpots, left)
    local c = math.min(cash, left - j)

    return c, j
end

local function collect(tl, round, room, by, list, part, dur)
    local cash, jackpots, label = worth(list)
    local c, j = capped(round, room, cash, jackpots)

    if c + j <= 0 then return end

    local cells = {}

    for k, item in ipairs(list) do cells[k] = { item.c, item.r } end

    if j > 0 and label then E.jackpot(round, label) end

    tl:add("collect", { by = { by[1], by[2] }, cells = cells, amount = c + j })
    tl:wait(E.PACE.collect + E.PACE.collectEach * #cells)
    E.win(tl, round, c + j, { [part] = c, jackpot = j }, { { cells = cells, sym = "COIN", count = #cells, pay = c + j } }, dur)
end

local SIDES = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }

function G.hold(ctx, tl, round, room, start)
    local board = E.board(G.REELS, G.ROWS)
    local boosted = {}

    for _, item in ipairs(start) do E.hold(board, item.c, item.r, { s = "COIN", jp = item.sym.jp, v = item.sym.v }) end

    round.feature = "hold"

    tl:add("hs_start", { coins = E.held(board), rows = G.ROWS, respins = G.RESPINS })
    tl:wait(E.PACE.intro)

    local function at(c, r)
        if c < 1 or c > G.REELS or r < 1 or r > G.ROWS then return nil end

        return board.held[c * 16 + r]
    end

    local function turbos()
        for _, item in ipairs(E.held(board)) do
            if item.sym.s == "TURBO" then
                local list = {}

                for _, d in ipairs(SIDES) do
                    local c, r = item.c + d[1], item.r + d[2]
                    local sym = at(c, r)
                    local key = (item.c * 16 + item.r) .. ":" .. (c * 16 + r)

                    if isCoin(sym) and not sym.jp and not boosted[key] then
                        local coin = { s = "COIN", v = sym.v * item.sym.m }

                        boosted[key] = true
                        board.held[c * 16 + r] = coin
                        list[#list + 1] = { c = c, r = r, sym = coin }
                    end
                end

                if #list > 0 then
                    tl:add("turbo", { cell = { item.c, item.r }, mult = item.sym.m, coins = list })
                    tl:wait(E.PACE.beat)
                end
            end
        end
    end

    local function land(c, r)
        if not E.chance(ctx.next, G.LAND[board.count] or 0) then return nil end

        local roll = ctx.next()

        if c == G.REELS and roll < G.DRIVER then return { s = "DRIVER" } end
        if roll > 1 - G.TURBO then return { s = "TURBO", m = E.chance(ctx.next, G.TURBO_X3) and 3 or 2 } end

        return G.coin(ctx, G.HOLD_COIN)
    end

    E.holdSpin(tl, board, {
        field = "coins",
        respins = G.RESPINS,
        land = land,
        after = function(landed, respins)
            turbos()

            for _, item in ipairs(landed) do
                if item.sym.s == "DRIVER" and round.win < room then
                    local list = {}

                    for _, held in ipairs(E.held(board)) do
                        if isCoin(held.sym) then list[#list + 1] = held end
                    end

                    collect(tl, round, room, { item.c, item.r }, list, "feature", E.PACE.show)
                end
            end

            if round.win >= room then return 0 end

            return respins
        end,
    })

    local coins = {}

    for _, item in ipairs(E.held(board)) do
        if isCoin(item.sym) then coins[#coins + 1] = item end
    end

    local cash, jackpots, label = worth(coins)

    if board.count == G.CELLS then
        local grand = grandAt(ctx)
        local name = grand and "GRAND" or "MAJOR"
        local amount = (grand and G.GRAND or G.MAJOR) * ctx.bet

        jackpots = jackpots + amount

        if not label or E.RANK[name] > E.RANK[label] then label = name end

        tl:add("hs_full", { amount = amount, label = name })
        tl:wait(E.PACE.beat)
    end

    local c, j = capped(round, room, cash, jackpots)

    if j > 0 and label then E.jackpot(round, label) end

    tl:add("hs_end", { total = c + j, jackpot = j > 0 and label or nil, max = round.win + c + j >= room })
    tl:wait(E.PACE.beat)

    if c + j > 0 then
        local cells = {}

        for k, item in ipairs(coins) do cells[k] = { item.c, item.r } end

        E.win(tl, round, c + j, { feature = c, jackpot = j }, { { cells = cells, sym = "COIN", count = #cells, pay = c + j } })
    end
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local bet = ctx.bet
    local room = G.MAX_WIN * bet
    local cols = G.screen(ctx)

    local coins = coinsOf(cols)
    local overdrive = #coins >= G.TRIGGER

    tl:add("spin", { lines = #G.LINES })
    E.stops(tl, cols, slowReels(cols))
    tl:wait(E.PACE.settle)

    local hits, total = G.pays(cols, bet)

    total = math.min(total, room)

    if total > 0 then E.win(tl, round, total, "base", hits, overdrive and E.PACE.show or nil) end

    for r = 1, G.ROWS do
        if cols[G.REELS][r] == "DRIVER" and #coins > 0 and round.win < room then
            collect(tl, round, room, { G.REELS, r }, coins, "base", overdrive and E.PACE.show or nil)
        end
    end

    if overdrive and round.win < room then G.hold(ctx, tl, round, room, coins) end

    return E.close(tl, round)
end
