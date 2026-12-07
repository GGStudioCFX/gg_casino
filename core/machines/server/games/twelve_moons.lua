casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

E.BETS.twelve_moons = E.BETS.twelve_moons or { 50, 100, 250, 500, 1000 }

local G = { id = "twelve_moons", cabinet = "grand", bets = E.BETS.twelve_moons }

E.games.twelve_moons = G

G.REELS, G.ROWS = 5, 3
G.MAX_WIN = 5000
G.TRIGGER = 3
G.FREE = 8
G.MORE = 8
G.FS_MAX = 40
G.UNIT = 50

G.JACKPOTS = { MINI = 10, MINOR = 30, MAJOR = 200, GRAND = 2000 }

local function grandAt(ctx)
    return ctx.level >= E.topOf(ctx, G)
end

G.PACE = {
    mystery = 1100,
    scatter = 1200,
    pickIntro = 2400,
    turn = 850,
    match = 1500,
    rest = 1500,
    maxwin = 1500,
    outro = 2600,
}

G.ORDER = { "CRANE", "PLUM", "CHERRY", "MAPLE", "WISTERIA", "IRIS", "CLOVER", "MUM" }

G.PAYS = {
    CRANE    = { 0, 0, 30, 100, 300 },
    PLUM     = { 0, 0, 25, 75, 200 },
    CHERRY   = { 0, 0, 20, 50, 125 },
    MAPLE    = { 0, 0, 15, 45, 100 },
    WISTERIA = { 0, 0, 6, 15, 40 },
    IRIS     = { 0, 0, 6, 12, 30 },
    CLOVER   = { 0, 0, 5, 10, 25 },
    MUM      = { 0, 0, 5, 10, 25 },
}

G.SEASON = { "MAJOR", "MAJOR", "MAJOR", "MINOR", "MINOR", "MINOR", "GRAND", "GRAND", "GRAND", "MINI", "MINI", "MINI" }

G.PICK = E.weights({ { "MINI", 63000 }, { "MINOR", 29000 }, { "MAJOR", 7950 }, { "GRAND", 50 } })

G.SPEC = {
    base = {
        reels = {
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 5, 2 }, { "IRIS", 5, 2 }, { "CLOVER", 6, 2 }, { "MUM", 5, 2 }, { "BACK", 3, 3 } },
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 5 }, { "MAPLE", 5 }, { "WISTERIA", 5, 2 }, { "IRIS", 5, 2 }, { "CLOVER", 6, 2 }, { "MUM", 6, 2 }, { "BACK", 3, 3 }, { "WILD", 4 } },
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 5, 2 }, { "IRIS", 5, 2 }, { "CLOVER", 5, 2 }, { "MUM", 6, 2 }, { "BACK", 3, 3 }, { "WILD", 5 } },
            { { "CRANE", 4 }, { "PLUM", 3 }, { "CHERRY", 6 }, { "MAPLE", 6 }, { "WISTERIA", 5, 2 }, { "IRIS", 5, 2 }, { "CLOVER", 6, 2 }, { "MUM", 6, 2 }, { "BACK", 3, 3 }, { "WILD", 3 } },
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 5, 2 }, { "IRIS", 5, 2 }, { "CLOVER", 6, 2 }, { "MUM", 6, 2 }, { "BACK", 3, 3 } },
        },
        scatters = { { MOON = 4 }, { PEONY = 5 }, { MOON = 4, PEONY = 4 }, { PEONY = 5 }, { MOON = 4 } },
        reveal = { { "CRANE", 4 }, { "PLUM", 6 }, { "CHERRY", 8 }, { "MAPLE", 10 }, { "WISTERIA", 16 }, { "IRIS", 18 }, { "CLOVER", 19 }, { "MUM", 19 } },
    },
    free = {
        reels = {
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 6 }, { "IRIS", 6 }, { "CLOVER", 6 }, { "MUM", 6 }, { "BACK", 3, 5 } },
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 6 }, { "IRIS", 6 }, { "CLOVER", 6 }, { "MUM", 6 }, { "BACK", 3, 5 }, { "WILD", 4 } },
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 6 }, { "IRIS", 6 }, { "CLOVER", 6 }, { "MUM", 6 }, { "BACK", 3, 5 }, { "WILD", 4 } },
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 6 }, { "IRIS", 6 }, { "CLOVER", 6 }, { "MUM", 6 }, { "BACK", 3, 5 }, { "WILD", 4 } },
            { { "CRANE", 3 }, { "PLUM", 3 }, { "CHERRY", 4 }, { "MAPLE", 4 }, { "WISTERIA", 6 }, { "IRIS", 6 }, { "CLOVER", 6 }, { "MUM", 6 }, { "BACK", 3, 5 } },
        },
        scatters = { {}, { PEONY = 5 }, { PEONY = 5 }, { PEONY = 5 }, {} },
        reveal = { { "CRANE", 4 }, { "PLUM", 8 }, { "CHERRY", 12 }, { "MAPLE", 14 }, { "WISTERIA", 14 }, { "IRIS", 14 }, { "CLOVER", 14 }, { "MUM", 14 } },
    },
}

local SCATTERS = { "MOON", "PEONY" }

local function build(name, reel, spec, scat)
    local strip = E.strip(("twelve_moons:%s:%d"):format(name, reel), spec)
    local kinds, total = {}, 0

    for _, sym in ipairs(SCATTERS) do total = total + (scat[sym] or 0) end

    if total == 0 then return strip end

    local left = {}

    for _, sym in ipairs(SCATTERS) do left[sym] = scat[sym] or 0 end

    for _ = 1, total do
        local best

        for _, sym in ipairs(SCATTERS) do
            if left[sym] > 0 and (not best or left[sym] > left[best]) then best = sym end
        end

        kinds[#kinds + 1] = best
        left[best] = left[best] - 1
    end

    local n, out, k = #strip, {}, 1

    for i = 1, n do
        out[#out + 1] = strip[i]

        local want = k <= total and math.floor(k * n / total) or nil

        if want and i >= want and not (strip[i] == "BACK" and strip[i % n + 1] == "BACK") then
            out[#out + 1] = kinds[k]
            k = k + 1
        end
    end

    for i = k, total do out[#out + 1] = kinds[i] end

    return out
end

G.MODES = {}

function G.build()
    for name, spec in pairs(G.SPEC) do
        local strips = {}

        for reel = 1, G.REELS do strips[reel] = build(name, reel, spec.reels[reel], spec.scatters[reel]) end

        G.MODES[name] = { name = name, strips = strips, reveal = E.weights(spec.reveal) }
    end
end

G.build()

local function has(col, sym)
    for _, cell in ipairs(col) do
        if cell == sym then return true end
    end

    return false
end

function G.cells(cols, sym)
    local out = {}

    for c, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == sym then out[#out + 1] = { c, r } end
        end
    end

    return out
end

function G.labelOf(month, grand)
    local label = G.SEASON[month]

    if label == "GRAND" and not grand then return "MAJOR" end

    return label
end

local function slowReels(cols, fs)
    local slow

    if not fs and has(cols[1], "MOON") and has(cols[3], "MOON") then slow = { [5] = true } end

    if has(cols[2], "PEONY") and has(cols[3], "PEONY") then
        slow = slow or {}
        slow[4] = true
    end

    return slow
end

local function spin(ctx, tl, round, m, room, fs)
    local cols = E.spin(ctx.next, m.strips, G.ROWS)

    if fs then
        tl:add("fs_spin", { n = fs.n, left = fs.left })
    else
        tl:add("spin")
    end

    E.stops(tl, cols, slowReels(cols, fs))
    tl:wait(E.PACE.settle)

    local backs = G.cells(cols, "BACK")

    if #backs > 0 then
        local sym = E.pick(ctx.next, m.reveal)

        for _, at in ipairs(backs) do cols[at[1]][at[2]] = sym end

        tl:add("mystery", { sym = sym, cells = backs })
        tl:wait(G.PACE.mystery)
    end

    local hits, win = E.ways(cols, G.ORDER, G.PAYS, ctx.bet // G.UNIT, "WILD")

    if win == 0 then return 0, false, cols end

    local full = win >= room

    win = math.min(win, room)

    local follows = not fs and (#G.cells(cols, "MOON") >= G.TRIGGER or #G.cells(cols, "PEONY") >= G.TRIGGER)
    local dur

    if fs or follows or full then dur = win >= ctx.bet and E.PACE.highlight or E.PACE.show end

    E.win(tl, round, win, fs and "feature" or "base", hits, dur)

    if full then
        tl:add("maxwin", { amount = round.win })
        tl:wait(G.PACE.maxwin)
    end

    return win, full, cols
end

function G.pickOrder(ctx, label, grand)
    local order

    for _ = 1, 400 do
        order = F.shuffle(ctx.next, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 })

        local counts = {}

        for i, month in ipairs(order) do
            local l = G.labelOf(month, grand)

            counts[l] = (counts[l] or 0) + 1

            if counts[l] == G.TRIGGER then
                if l == label then return order, i end

                break
            end
        end
    end

    local mine, others, counts = {}, {}, {}

    for _, month in ipairs(order) do
        local l = G.labelOf(month, grand)

        if l == label then
            mine[#mine + 1] = month
        else
            others[#others + 1] = month
        end
    end

    local out, rest = {}, {}

    for _, month in ipairs(others) do
        local l = G.labelOf(month, grand)

        counts[l] = (counts[l] or 0) + 1

        if counts[l] < G.TRIGGER then out[#out + 1] = month else rest[#rest + 1] = month end
    end

    for i = 1, #mine do
        if i <= G.TRIGGER then out[#out + 1] = mine[i] else rest[#rest + 1] = mine[i] end
    end

    local n = #out

    for _, month in ipairs(rest) do out[#out + 1] = month end

    return out, n
end

function G.pick(ctx, tl, round)
    local grand = grandAt(ctx)
    local label = E.pick(ctx.next, G.PICK)

    if label == "GRAND" and not grand then label = "MAJOR" end

    local order, n = G.pickOrder(ctx, label, grand)
    local slots = F.shuffle(ctx.next, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 })
    local amount = G.JACKPOTS[label] * ctx.bet

    round.feature = round.feature or "pick"

    tl:add("pick_start", { cards = 12, grand = grand })
    tl:wait(G.PACE.pickIntro)

    local counts, matched = {}, {}

    for i = 1, n do
        local month = order[i]
        local l = G.labelOf(month, grand)

        counts[l] = (counts[l] or 0) + 1

        if l == label then matched[#matched + 1] = slots[i] end

        tl:add("pick_turn", { n = i, slot = slots[i], month = month, label = l, count = counts[l] })
        tl:wait(G.PACE.turn)
    end

    tl:add("pick_match", { label = label, slots = matched, amount = amount })
    tl:wait(G.PACE.match)

    local rest = {}

    for i = n + 1, 12 do rest[#rest + 1] = { slot = slots[i], month = order[i], label = G.labelOf(order[i], grand) } end

    tl:add("pick_rest", { cards = rest })
    tl:wait(G.PACE.rest)

    E.jackpot(round, label)
    tl:add("jackpot", { label = label, amount = amount })
    E.win(tl, round, amount, "jackpot", {})

    return amount
end

local function freeGames(ctx, tl, round, m, room)
    local fs = { n = 0, left = G.FREE }
    local won, full = 0, false

    round.feature = round.feature or "free"

    tl:add("fs_start", { spins = G.FREE })
    tl:wait(E.PACE.intro)

    while fs.left > 0 and not full do
        fs.n, fs.left = fs.n + 1, fs.left - 1

        local got, cols

        got, full, cols = spin(ctx, tl, round, m, room - won, fs)
        won = won + got

        local peonies = G.cells(cols, "PEONY")

        if not full and #peonies >= G.TRIGGER and fs.n + fs.left < G.FS_MAX then
            local add = math.min(G.MORE, G.FS_MAX - fs.n - fs.left)

            fs.left = fs.left + add

            tl:add("scatter", { cells = peonies, count = #peonies, kind = "PEONY" })
            tl:wait(G.PACE.scatter)
            tl:add("fs_more", { spins = add, left = fs.left, cells = peonies })
            tl:wait(E.PACE.beat)
        end
    end

    tl:add("fs_end", { total = won, spins = fs.n, max = full or nil })
    tl:wait(G.PACE.outro)

    return won, full
end

function G.setup()
end

function G.state(ctx)
    local grand = grandAt(ctx)
    local jackpots = {}

    for label, times in pairs(G.JACKPOTS) do
        if label ~= "GRAND" or grand then jackpots[label] = times * ctx.bet end
    end

    return { max = G.MAX_WIN * ctx.bet, grand = grand, jackpots = jackpots }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local room = G.MAX_WIN * ctx.bet
    local paid, full, cols = spin(ctx, tl, round, G.MODES.base, room)
    local moons, peonies = G.cells(cols, "MOON"), G.cells(cols, "PEONY")

    if #moons >= G.TRIGGER then
        tl:add("scatter", { cells = moons, count = #moons, kind = "MOON" })
        tl:wait(G.PACE.scatter)
        G.pick(ctx, tl, round)
    end

    if #peonies >= G.TRIGGER and not full then
        tl:add("scatter", { cells = peonies, count = #peonies, kind = "PEONY" })
        tl:wait(G.PACE.scatter)

        freeGames(ctx, tl, round, G.MODES.free, room - paid)
    end

    return E.close(tl, round)
end
