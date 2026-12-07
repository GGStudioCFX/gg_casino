casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

local G = { id = "ember_crown", cabinet = "crest", bets = E.BETS.ember_crown }

E.games.ember_crown = G

G.REELS, G.ROWS, G.MAX_ROWS = 5, 3, 6
G.TRIGGER = 6
G.RESPINS = 3
G.GAUGE = 40
G.GAUGE_ODDS = 1 / 3

G.GROW = { 10, 15, 20 }

G.FULL = { "MINOR", "MINOR", "MAJOR", "MAJOR", "GRAND" }

G.MINI, G.MINOR = 10, 30
G.MAJOR = { from = 3, seed = 300, cap = 600, rate = 0.006 }
G.GRAND = { level = 5, seed = 1000, rate = 0.005 }

G.ORDER = { "LION", "PHOENIX", "INGOT", "LANTERN", "A", "K", "Q", "J", "T" }

G.PAYS = {
    LION    = { [3] = 60, [4] = 200, [5] = 750 },
    PHOENIX = { [3] = 45, [4] = 125, [5] = 400 },
    INGOT   = { [3] = 40, [4] = 100, [5] = 300 },
    LANTERN = { [3] = 35, [4] = 90, [5] = 250 },
    A       = { [3] = 20, [4] = 50, [5] = 150 },
    K       = { [3] = 20, [4] = 50, [5] = 150 },
    Q       = { [3] = 15, [4] = 40, [5] = 125 },
    J       = { [3] = 15, [4] = 40, [5] = 125 },
    T       = { [3] = 15, [4] = 40, [5] = 100 },
}

local function reel(n, wild)
    return E.strip("ember_crown:" .. n, {
        { "LION", 1, 2 }, { "LION", 2 }, { "PHOENIX", 5 }, { "INGOT", 5 }, { "LANTERN", 6 },
        { "A", 7 }, { "K", 7 }, { "Q", 8 }, { "J", 8 }, { "T", 8 },
        { "WILD", wild and 2 or 0 },
        { "ORB", 1, 3 },
    })
end

G.STRIPS = { reel(1), reel(2, true), reel(3, true), reel(4, true), reel(5) }

local function values(list)
    local out = {}

    for i, entry in ipairs(list) do out[i] = { entry[1], entry[2] } end

    return E.weights(out)
end

G.VALUES = {
    values({ { 1, 392 }, { 2, 260 }, { 3, 130 }, { 5, 93 }, { 8, 45 }, { 10, 35 }, { 15, 15 }, { "MINI", 22 }, { "MINOR", 8 } }),
    values({ { 1, 424 }, { 2, 255 }, { 3, 125 }, { 5, 76 }, { 8, 42 }, { 10, 32 }, { 15, 14 }, { "MINI", 22 }, { "MINOR", 8 } }),
    values({ { 1, 440 }, { 2, 250 }, { 3, 120 }, { 5, 78 }, { 8, 40 }, { 10, 30 }, { 15, 12 }, { "MINI", 22 }, { "MINOR", 8 } }),
}

local function band(level)
    return level >= 5 and 3 or level >= 3 and 2 or 1
end

local function rank(ctx)
    return math.max(1, math.min(#G.bets, ctx.level + #G.bets - E.topOf(ctx, G)))
end

local function majorFrom(ctx)
    return math.max(1, G.MAJOR.from - (#G.bets - E.topOf(ctx, G)))
end

G.TWIN = 0.05
G.KING = 0.012

G.LAND = { [3] = 0.072, [4] = 0.067, [5] = 0.062, [6] = 0.057 }

function G.orb(ctx, feature)
    local next, bet = ctx.next, ctx.bet

    if feature and E.chance(next, G.KING) then return { s = "ORB", king = true, v = 0 } end

    local value = E.pick(next, G.VALUES[band(rank(ctx))])

    if value == "MINI" then return { s = "ORB", jp = "MINI", v = G.MINI * bet } end
    if value == "MINOR" then return { s = "ORB", jp = "MINOR", v = G.MINOR * bet } end

    local orb = { s = "ORB", v = value * bet }

    if E.chance(next, G.TWIN) then
        local twin = E.pick(next, G.VALUES[band(rank(ctx))])

        while type(twin) ~= "number" do twin = E.pick(next, G.VALUES[band(rank(ctx))]) end

        orb.twin = twin * bet
    end

    return orb
end

local function isOrb(cell)
    return type(cell) == "table" and cell.s == "ORB"
end

local function worth(orb)
    return orb.v + (orb.twin or 0)
end

local function majorKey(ctx, level)
    return E.meterKey(ctx, "major", level)
end

local function grandKey(ctx)
    return E.meterKey(ctx, "grand", E.topOf(ctx, G))
end

function G.setup(ctx)
    for level = majorFrom(ctx), E.topOf(ctx, G) do
        local bet = G.bets[level]

        ctx.meters.define(majorKey(ctx, level), { seed = G.MAJOR.seed * bet, cap = G.MAJOR.cap * bet, rate = G.MAJOR.rate })
    end

    ctx.meters.define(grandKey(ctx), { seed = G.GRAND.seed * G.bets[E.topOf(ctx, G)], rate = G.GRAND.rate })
end

function G.state(ctx)
    local bet, level, at = ctx.bet, ctx.level, rank(ctx)

    return {
        jackpots = {
            mini = G.MINI * bet,
            minor = G.MINOR * bet,
            major = ctx.meters.get(majorKey(ctx, math.max(level, majorFrom(ctx)))),
            grand = ctx.meters.get(grandKey(ctx)),
        },
        locked = { major = at < G.MAJOR.from, grand = at < G.GRAND.level },
        gauge = { value = ctx.save.gauge or 0, max = G.GAUGE },
    }
end

function G.screen(ctx)
    local cols = E.spin(ctx.next, G.STRIPS, G.ROWS)

    for _, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == "ORB" then col[r] = G.orb(ctx, false) end
        end
    end

    return cols
end

local function orbsOf(cols)
    local list = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if isOrb(cell) then list[#list + 1] = { c = c, r = r, sym = cell } end
        end
    end

    return list
end

function G.pays(cols, bet)
    return E.ways(cols, G.ORDER, G.PAYS, bet / 50, "WILD")
end

local function topUp(ctx, cols, want)
    local added = {}

    while #orbsOf(cols) < want do
        local free = {}

        for c, col in ipairs(cols) do
            for r, cell in ipairs(col) do
                if not isOrb(cell) then free[#free + 1] = { c, r } end
            end
        end

        local cell = free[F.int(ctx.next, 1, #free)]
        local orb = G.orb(ctx, false)

        cols[cell[1]][cell[2]] = orb
        added[#added + 1] = { c = cell[1], r = cell[2], sym = orb }
    end

    return added
end

local function slowReels(cols)
    local slow, seen = {}, 0

    for c, col in ipairs(cols) do
        if c >= 4 and seen >= 3 and seen < G.TRIGGER then slow[c] = true end

        for _, cell in ipairs(col) do
            if isOrb(cell) then seen = seen + 1 end
        end
    end

    return slow
end

local function better(a, b)
    if not a then return b end
    if not b then return a end

    return E.RANK[b] > E.RANK[a] and b or a
end

function G.hold(ctx, tl, round, start)
    local board = E.board(G.REELS, G.ROWS)

    for _, item in ipairs(start) do E.hold(board, item.c, item.r, item.sym) end

    tl:add("hs_start", { orbs = E.held(board), rows = board.rows, respins = G.RESPINS })
    tl:wait(E.PACE.intro)

    local function grow()
        while board.rows < G.MAX_ROWS and board.count >= G.GROW[board.rows - G.ROWS + 1] do
            E.grow(board, 1)
            tl:add("hs_grow", { rows = board.rows })
            tl:wait(E.PACE.grow)
        end
    end

    grow()

    E.holdSpin(tl, board, {
        field = "orbs",
        respins = G.RESPINS,
        land = function()
            return E.chance(ctx.next, G.LAND[board.rows]) and G.orb(ctx, true) or nil
        end,
        after = function(landed)
            for _, item in ipairs(landed) do
                if item.sym.king then
                    local taken = 0

                    for _, other in ipairs(E.held(board)) do
                        if other.sym ~= item.sym and not other.sym.jp then taken = taken + worth(other.sym) end
                    end

                    board.held[item.c * 16 + item.r] = { s = "ORB", king = true, v = taken }
                    tl:add("hs_king", { cell = { item.c, item.r }, value = taken })
                    tl:wait(E.PACE.king)
                end
            end

            grow()
        end,
    })

    local cash, jackpots, label = 0, 0, nil

    for _, item in ipairs(E.held(board)) do
        local orb = item.sym

        if orb.jp then
            jackpots = jackpots + orb.v
            label = better(label, orb.jp)
        else
            cash = cash + worth(orb)
        end
    end

    if board.count == G.REELS * G.MAX_ROWS then
        local top = G.FULL[rank(ctx)]

        if top == "GRAND" then
            jackpots = jackpots + ctx.meters.hit(grandKey(ctx))
        elseif top == "MAJOR" then
            jackpots = jackpots + ctx.meters.hit(majorKey(ctx, ctx.level))
        else
            jackpots = jackpots + G.MINOR * ctx.bet
        end

        label = better(label, top)
    end

    if label then E.jackpot(round, label) end

    round.feature = "hold"

    tl:add("hs_end", { total = cash + jackpots, jackpot = label })
    tl:wait(E.PACE.beat)

    return cash, jackpots
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local meters, level = ctx.meters, ctx.level
    local majorDue = false

    if rank(ctx) >= G.MAJOR.from then
        local _, due = meters.feed(majorKey(ctx, level), ctx.bet)

        majorDue = due
    end

    if rank(ctx) >= G.GRAND.level then meters.feed(grandKey(ctx), ctx.bet) end

    local cols = G.screen(ctx)

    if majorDue then topUp(ctx, cols, G.TRIGGER) end

    local orbs = orbsOf(cols)

    if majorDue then
        local pick = orbs[F.int(ctx.next, 1, #orbs)]

        pick.sym = { s = "ORB", jp = "MAJOR", v = meters.hit(majorKey(ctx, level)) }
        cols[pick.c][pick.r] = pick.sym
    end

    tl:add("spin")
    E.stops(tl, cols, slowReels(cols))
    tl:wait(E.PACE.settle)

    local hits, total = G.pays(cols, ctx.bet)
    local start = #orbs >= G.TRIGGER and orbs or nil

    if not start and #orbs > 0 then
        local gauge = (ctx.save.gauge or 0) + #orbs

        if gauge >= G.GAUGE then
            ctx.save.gauge = 0

            if E.chance(ctx.next, G.GAUGE_ODDS) then
                local added = topUp(ctx, cols, G.TRIGGER)

                start = orbsOf(cols)
                tl:add("gauge", { value = G.GAUGE, max = G.GAUGE, burst = "award", orbs = added })
            else
                tl:add("gauge", { value = G.GAUGE, max = G.GAUGE, burst = "puff" })
            end
        else
            ctx.save.gauge = gauge
            tl:add("gauge", { value = gauge, max = G.GAUGE })
        end

        tl:wait(E.PACE.beat)
    end

    if total > 0 then E.win(tl, round, total, "base", hits, start and E.PACE.highlight or nil) end

    if start then
        local cash, jackpots = G.hold(ctx, tl, round, start)

        E.win(tl, round, cash + jackpots, { feature = cash, jackpot = jackpots })
    end

    return E.close(tl, round)
end
