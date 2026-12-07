casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.penthouse_express = E.BETS.penthouse_express or { 50, 100, 250, 500, 1000 }

local G = { id = "penthouse_express", cabinet = "grand", bets = E.BETS.penthouse_express }

E.games.penthouse_express = G

G.REELS = 5
G.ROWS = 4
G.MAX_WIN = 5000
G.TRIGGER = 3
G.FREE = 10
G.RETRIGGER = 3
G.MORE = 5
G.FS_MAX = 50
G.MULT_MAX = 50
G.MAX_DROPS = 30
G.UNIT = 50

G.PACE = {
    drop = 640,
    mult = 360,
    keys = 1200,
    maxwin = 1500,
    outro = 2800,
}

G.ORDER = { "HEIRESS", "DOORMAN", "CROONER", "CART", "A", "K", "Q", "J", "TEN" }

G.PAYS = {
    HEIRESS = { 0, 0, 50, 210, 1000 },
    DOORMAN = { 0, 0, 40, 160, 650 },
    CROONER = { 0, 0, 30, 100, 400 },
    CART    = { 0, 0, 25, 80, 320 },
    A       = { 0, 0, 15, 40, 130 },
    K       = { 0, 0, 15, 40, 130 },
    Q       = { 0, 0, 13, 30, 100 },
    J       = { 0, 0, 10, 25, 80 },
    TEN     = { 0, 0, 10, 25, 80 },
}

G.LINES = {
    { 1, 1, 1, 1, 1 }, { 2, 2, 2, 2, 2 }, { 3, 3, 3, 3, 3 }, { 4, 4, 4, 4, 4 },
    { 1, 2, 3, 2, 1 }, { 2, 3, 4, 3, 2 }, { 3, 2, 1, 2, 3 }, { 4, 3, 2, 3, 4 },
    { 1, 2, 1, 2, 1 }, { 2, 1, 2, 1, 2 }, { 3, 4, 3, 4, 3 }, { 4, 3, 4, 3, 4 },
    { 2, 3, 2, 3, 2 }, { 3, 2, 3, 2, 3 }, { 1, 1, 2, 1, 1 }, { 2, 2, 1, 2, 2 },
    { 3, 3, 4, 3, 3 }, { 4, 4, 3, 4, 4 }, { 2, 2, 3, 2, 2 }, { 3, 3, 2, 3, 3 },
    { 1, 2, 2, 2, 1 }, { 2, 1, 1, 1, 2 }, { 3, 4, 4, 4, 3 }, { 4, 3, 3, 3, 4 },
    { 2, 3, 3, 3, 2 },
}

G.STRIPS = {
    base = {
        {
            "A", "Q", "Q", "TEN", "K", "J", "CART", "J", "Q", "CART",
            "K", "A", "TEN", "TEN", "CROONER", "A", "CART", "DOORMAN", "CROONER", "Q",
            "CART", "Q", "Q", "TEN", "A", "TEN", "HEIRESS", "A", "DOORMAN", "Q",
            "K", "A", "HEIRESS", "J", "Q", "TEN", "DOORMAN", "J", "A", "HEIRESS",
            "Q", "CART", "CROONER", "DOORMAN", "CROONER", "K", "A", "KEY", "A", "HEIRESS",
            "Q", "TEN", "TEN", "A", "CART", "CROONER",
        },
        {
            "J", "J", "K", "Q", "CART", "K", "TEN", "J", "DOORMAN", "A",
            "CROONER", "A", "DOORMAN", "CROONER", "K", "J", "J", "K", "HEIRESS", "TEN",
            "K", "J", "TEN", "CART", "K", "J", "CROONER", "K", "CROONER", "K",
            "CART", "Q", "A", "WILD", "CROONER", "K", "KEY", "HEIRESS", "CART", "HEIRESS",
            "DOORMAN", "TEN", "J", "J", "TEN", "CART", "HEIRESS", "CROONER", "TEN", "TEN",
            "Q", "A", "Q", "K", "J", "DOORMAN",
        },
        {
            "J", "K", "CART", "A", "K", "J", "TEN", "A", "DOORMAN", "HEIRESS",
            "CROONER", "Q", "TEN", "CART", "Q", "HEIRESS", "Q", "A", "A", "J",
            "DOORMAN", "CROONER", "TEN", "DOORMAN", "CART", "DOORMAN", "J", "HEIRESS", "K", "Q",
            "CROONER", "Q", "Q", "KEY", "K", "J", "K", "CART", "A", "J",
            "CROONER", "A", "K", "J", "A", "TEN", "A", "Q", "CROONER", "Q",
            "TEN", "CART", "TEN", "WILD", "K", "HEIRESS",
        },
        {
            "Q", "TEN", "A", "Q", "Q", "DOORMAN", "TEN", "K", "DOORMAN", "DOORMAN",
            "CART", "A", "A", "K", "Q", "KEY", "WILD", "CART", "K", "J",
            "TEN", "J", "A", "J", "DOORMAN", "K", "J", "Q", "WILD", "A",
            "K", "CROONER", "K", "K", "HEIRESS", "J", "HEIRESS", "A", "CART", "CROONER",
            "CART", "CROONER", "J", "HEIRESS", "Q", "CART", "Q", "TEN", "A", "CROONER",
            "Q", "J", "A", "TEN", "HEIRESS", "CROONER",
        },
        {
            "WILD", "J", "J", "Q", "J", "WILD", "K", "DOORMAN", "K", "Q",
            "Q", "K", "CROONER", "CROONER", "A", "HEIRESS", "DOORMAN", "HEIRESS", "J", "CART",
            "A", "K", "CART", "K", "J", "CROONER", "TEN", "CART", "DOORMAN", "K",
            "Q", "A", "DOORMAN", "TEN", "HEIRESS", "A", "A", "CART", "Q", "CART",
            "Q", "A", "TEN", "Q", "K", "J", "TEN", "CROONER", "A", "J",
            "HEIRESS", "A", "CROONER", "Q", "TEN", "KEY",
        },
    },
    free = {
        {
            "CROONER", "A", "CROONER", "A", "CART", "A", "KEY", "A", "HEIRESS", "DOORMAN",
            "TEN", "J", "K", "CART", "Q", "Q", "TEN", "TEN", "Q", "A",
            "Q", "CROONER", "A", "TEN", "DOORMAN", "K", "TEN", "Q", "DOORMAN", "CART",
            "A", "TEN", "Q", "Q", "HEIRESS", "A", "K", "A", "J", "CROONER",
            "J", "K", "CART", "DOORMAN", "HEIRESS", "Q", "CROONER", "A", "J", "HEIRESS",
            "TEN", "CART", "Q", "TEN", "CART", "Q",
        },
        {
            "CART", "A", "K", "J", "K", "HEIRESS", "CROONER", "Q", "WILD", "J",
            "J", "K", "DOORMAN", "Q", "J", "TEN", "CART", "WILD", "CART", "J",
            "DOORMAN", "K", "HEIRESS", "K", "K", "HEIRESS", "A", "HEIRESS", "TEN", "K",
            "CROONER", "KEY", "J", "TEN", "Q", "TEN", "K", "TEN", "J", "Q",
            "TEN", "DOORMAN", "TEN", "CROONER", "CROONER", "A", "J", "DOORMAN", "CART", "K",
            "K", "J", "A", "CROONER", "CROONER", "CART",
        },
        {
            "DOORMAN", "A", "K", "A", "Q", "TEN", "Q", "HEIRESS", "Q", "DOORMAN",
            "Q", "J", "CART", "Q", "CART", "J", "A", "Q", "CROONER", "HEIRESS",
            "A", "K", "J", "TEN", "DOORMAN", "CROONER", "CART", "CROONER", "HEIRESS", "J",
            "J", "A", "TEN", "K", "KEY", "HEIRESS", "K", "J", "CROONER", "Q",
            "WILD", "K", "A", "CART", "WILD", "TEN", "CART", "TEN", "J", "A",
            "Q", "K", "CROONER", "A", "DOORMAN", "K",
        },
        {
            "A", "DOORMAN", "K", "CART", "WILD", "Q", "K", "CROONER", "A", "TEN",
            "WILD", "TEN", "Q", "HEIRESS", "TEN", "CART", "CROONER", "K", "TEN", "J",
            "K", "A", "HEIRESS", "HEIRESS", "CART", "Q", "A", "CROONER", "J", "KEY",
            "Q", "J", "Q", "A", "A", "DOORMAN", "K", "HEIRESS", "J", "A",
            "CROONER", "TEN", "WILD", "J", "CART", "CROONER", "A", "Q", "Q", "J",
            "K", "K", "DOORMAN", "CART", "TEN", "DOORMAN",
        },
        {
            "CART", "TEN", "Q", "A", "DOORMAN", "HEIRESS", "Q", "WILD", "J", "TEN",
            "A", "Q", "WILD", "K", "CART", "TEN", "K", "CART", "TEN", "DOORMAN",
            "CROONER", "CART", "J", "Q", "A", "J", "J", "K", "K", "WILD",
            "CROONER", "CROONER", "HEIRESS", "DOORMAN", "CART", "HEIRESS", "J", "A", "HEIRESS", "CROONER",
            "Q", "A", "K", "K", "Q", "A", "TEN", "Q", "A", "KEY",
            "J", "K", "A", "DOORMAN", "TEN", "CROONER",
        },
    },
}

local function copyCols(cols)
    local out = {}

    for c, col in ipairs(cols) do out[c] = table.move(col, 1, #col, 1, {}) end

    return out
end

local function hasKey(col)
    for _, sym in ipairs(col) do
        if sym == "KEY" then return true end
    end

    return false
end

local function reelsOf(seen)
    local out = {}

    for c = 1, G.REELS do
        if seen[c] then out[#out + 1] = c end
    end

    return out
end

local function slowReels(cols)
    local slow, seen = {}, 0

    for c = 1, G.REELS do
        if seen >= G.TRIGGER - 1 then slow[c] = true end
        if hasKey(cols[c]) then seen = seen + 1 end
    end

    return next(slow) and slow or nil
end

local function spin(ctx, tl, round, strips, room, fs)
    local stops, cols = {}, {}

    for c = 1, G.REELS do stops[c] = F.int(ctx.next, 1, #strips[c]) end

    for c = 1, G.REELS do cols[c] = E.window(strips[c], stops[c], G.ROWS) end

    if fs then
        tl:add("fs_spin", { n = fs.n, left = fs.left, mult = fs.mult })
    else
        tl:add("spin", { lines = #G.LINES })
    end

    E.stops(tl, cols, slowReels(cols))
    tl:wait(E.PACE.settle)

    local seen, floors = {}, {}

    for c = 1, G.REELS do
        floors[c] = 0

        if hasKey(cols[c]) then seen[c] = true end
    end

    local part = fs and "feature" or "base"
    local unit = ctx.bet // G.UNIT
    local paid, drops = 0, 0

    while true do
        local hits, win = E.lines(cols, G.LINES, G.PAYS, unit, "WILD")

        if #hits == 0 then break end

        local mult = fs and fs.mult or 1

        if mult > 1 then
            for _, hit in ipairs(hits) do
                hit.pay, hit.mult = hit.pay * mult, mult
            end

            win = win * mult
        end

        local full = win >= room - paid

        win = math.min(win, room - paid)
        paid = paid + win

        E.win(tl, round, win, part, hits, E.PACE.show)

        if full then
            tl:add("maxwin", { amount = round.win })
            tl:wait(G.PACE.maxwin)

            return paid, true, seen, drops
        end

        if drops >= G.MAX_DROPS then break end

        local reels = 0

        for _, hit in ipairs(hits) do
            if hit.count > reels then reels = hit.count end
        end

        local top = {}

        for c = 1, reels do
            local strip = strips[c]

            stops[c] = (stops[c] - 2) % #strip + 1
            cols[c] = E.window(strip, stops[c], G.ROWS)
            top[c] = cols[c][1]
            floors[c] = floors[c] + 1

            if top[c] == "KEY" then seen[c] = true end
        end

        drops = drops + 1

        tl:add("drop", {
            reels = reels, top = top, floors = table.move(floors, 1, G.REELS, 1, {}), cols = copyCols(cols),
            keys = reelsOf(seen),
        })
        tl:wait(G.PACE.drop)

        if fs and fs.mult < G.MULT_MAX then
            fs.mult = fs.mult + 1
            tl:add("mult", { x = fs.mult })
            tl:wait(G.PACE.mult)
        end
    end

    return paid, false, seen, drops
end

local function freeGames(ctx, tl, round, strips, room)
    local fs = { mult = 1, n = 0, left = G.FREE }
    local won, full = 0, false

    round.feature = "free"

    tl:add("fs_start", { spins = G.FREE, mult = fs.mult })
    tl:wait(E.PACE.intro)

    while fs.left > 0 and not full do
        fs.n, fs.left = fs.n + 1, fs.left - 1

        local got, seen

        got, full, seen = spin(ctx, tl, round, strips, room - won, fs)
        won = won + got

        local reels = reelsOf(seen)

        if not full and #reels >= G.RETRIGGER and fs.n + fs.left < G.FS_MAX then
            local add = math.min(G.MORE, G.FS_MAX - fs.n - fs.left)

            fs.left = fs.left + add

            tl:add("scatter", { reels = reels, count = #reels })
            tl:wait(G.PACE.keys)
            tl:add("fs_more", { spins = add, left = fs.left, reels = reels })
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
    return { max = G.MAX_WIN * ctx.bet, lines = #G.LINES, multMax = G.MULT_MAX }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local paid, full, seen = spin(ctx, tl, round, G.STRIPS.base, room)
    local reels = reelsOf(seen)

    if not full and #reels >= G.TRIGGER then
        tl:add("scatter", { reels = reels, count = #reels })
        tl:wait(G.PACE.keys)

        freeGames(ctx, tl, round, G.STRIPS.free, room - paid)
    end

    return E.close(tl, round)
end
