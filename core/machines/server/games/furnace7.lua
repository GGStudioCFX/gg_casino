casino = casino or {}

local E = casino.slotEngine

local G = { id = "furnace7", cabinet = "f7", bets = E.BETS.furnace7 }

E.low(G.bets, { 1, 2, 5 })

E.games.furnace7 = G

G.REELS = 3
G.LOCK = 3
G.MELTDOWN = 5
G.POT = { seed = 2500, rate = 0.0025 }

G.STOPS = {
    "RED7", "BLANK", "BAR1", "BLANK", "CHERRY", "BLANK", "BAR2", "BLANK",
    "BLUE7", "BLANK", "BAR3", "BLANK", "WHITE7", "BLANK", "BAR1", "BLANK",
}

G.FURNACE = { "X2", "X3", "X5", "X10", "HEAT", "BLANK" }
G.MULT = { X2 = 2, X3 = 3, X5 = 5, X10 = 10 }

local function virtual(list)
    local out = {}

    for stop, weight in ipairs(list) do out[stop] = { stop, weight } end

    return E.weights(out)
end

G.VIRTUAL = virtual({ 4, 4, 4, 4, 4, 4, 5, 4, 3, 4, 4, 4, 4, 4, 4, 4 })
G.HOT = virtual({ 7, 0, 7, 0, 10, 0, 8, 0, 9, 0, 7, 0, 9, 0, 7, 0 })

G.FURNACE_BASE = virtual({ 10, 4, 2, 1, 16, 95 })
G.FURNACE_HOT = virtual({ 0, 84, 11, 5, 0, 0 })

G.THREE = { RED7 = 250, BLUE7 = 100, WHITE7 = 60, BAR3 = 40, BAR2 = 20, BAR1 = 10 }
G.ANY7, G.ANYBAR = 6, 5
G.CHERRIES = { 2, 4, 20 }

local SEVENS = { RED7 = true, BLUE7 = true, WHITE7 = true }
local BARS = { BAR1 = true, BAR2 = true, BAR3 = true }

function G.linePay(line)
    local a, b, c = line[1], line[2], line[3]

    if a == b and b == c and G.THREE[a] then return G.THREE[a], a, { 1, 2, 3 } end
    if SEVENS[a] and SEVENS[b] and SEVENS[c] then return G.ANY7, "ANY7", { 1, 2, 3 } end
    if BARS[a] and BARS[b] and BARS[c] then return G.ANYBAR, "ANYBAR", { 1, 2, 3 } end

    local cherries = {}

    for reel = 1, G.REELS do
        if line[reel] == "CHERRY" then cherries[#cherries + 1] = reel end
    end

    if #cherries > 0 then return G.CHERRIES[#cherries], "CHERRY", cherries end

    return 0
end

local function isMeltdown(line)
    return line[1] == "RED7" and line[2] == "RED7" and line[3] == "RED7"
end

local function potKey(ctx)
    local top = E.topOf(ctx, G)

    if top == #G.bets then return E.key(G.id, ctx.machine, "pot") end

    return E.key(G.id, ctx.machine, "pot", top)
end

local function topBet(ctx)
    return G.bets[E.topOf(ctx, G)]
end

function G.setup(ctx)
    ctx.meters.define(potKey(ctx), { seed = G.POT.seed * topBet(ctx), rate = G.POT.rate })
end

local function locksOf(ctx)
    ctx.session.locks = ctx.session.locks or {}
    ctx.session.locks[ctx.level] = ctx.session.locks[ctx.level] or { 0, 0, 0 }

    return ctx.session.locks[ctx.level]
end

local function heatOf(locks)
    local heat = 0

    for reel = 1, G.REELS do
        if locks[reel] > 0 then heat = heat + 1 end
    end

    return heat
end

function G.state(ctx)
    local locks = locksOf(ctx)

    return { locks = { locks[1], locks[2], locks[3] }, heat = heatOf(locks), pot = ctx.meters.get(potKey(ctx)) }
end

local function window(list, i)
    local n = #list

    return { list[i % n + 1], list[i], list[(i - 2) % n + 1] }
end

local function draw(ctx, strip, furnace, locks)
    local stops = {}

    for reel = 1, G.REELS do
        stops[reel] = locks and locks[reel] > 0 and 1 or select(2, E.pick(ctx.next, strip))
    end

    return stops, select(2, E.pick(ctx.next, furnace))
end

local function lineOf(stops)
    return { G.STOPS[stops[1]], G.STOPS[stops[2]], G.STOPS[stops[3]] }
end

local function showStops(tl, stops, furnace, locks)
    local cols = {}

    for reel = 1, G.REELS do cols[reel] = window(G.STOPS, stops[reel]) end

    local slow = G.STOPS[stops[1]] == "RED7" and G.STOPS[stops[2]] == "RED7" and not (locks and locks[3] > 0) and { [3] = true } or nil

    E.stops(tl, cols, slow, E.PACE.f7First, E.PACE.f7Gap, function(reel, event)
        event.stopIndex = stops[reel]

        if locks and locks[reel] > 0 then event.held = true end
    end)

    tl:wait(E.PACE.furnace)
    tl:add("stop", { reel = G.REELS + 1, col = window(G.FURNACE, furnace), stopIndex = furnace })
end

local function payLine(ctx, tl, round, stops, furnace, part)
    local times, name, reels = G.linePay(lineOf(stops))

    if times == 0 then return 0 end

    local mult = G.MULT[G.FURNACE[furnace]] or 1
    local cells = {}

    for i, reel in ipairs(reels) do cells[i] = { reel, 2 } end

    local amount = times * mult * ctx.bet

    E.win(tl, round, amount, part, { { cells = cells, sym = name, count = #cells, line = 1, mult = mult, pay = amount } })

    return amount
end

local function meltdown(ctx, tl, round)
    round.feature = "meltdown"

    tl:add("meltdown", { spins = G.MELTDOWN })
    tl:wait(E.PACE.intro)

    for n = 1, G.MELTDOWN do
        tl:add("fs_spin", { n = n, left = G.MELTDOWN - n })

        local stops, furnace = draw(ctx, G.HOT, G.FURNACE_HOT)

        showStops(tl, stops, furnace)
        tl:wait(E.PACE.settle)

        if isMeltdown(lineOf(stops)) and G.FURNACE[furnace] == "X10" and ctx.bet == topBet(ctx) then
            local amount = ctx.meters.hit(potKey(ctx))

            E.jackpot(round, "POT")
            tl:add("pot", { amount = amount })
            tl:wait(E.PACE.beat)
            E.win(tl, round, amount, "jackpot", { { cells = { { 1, 2 }, { 2, 2 }, { 3, 2 } }, sym = "RED7", count = 3, line = 1, mult = 10, pay = amount } })
        else
            payLine(ctx, tl, round, stops, furnace, "feature")
        end
    end
end

local function relock(tl, locks, stops, furnace)
    local before = heatOf(locks)
    local changed = false

    for reel = 1, G.REELS do
        local left = locks[reel]

        if left > 0 then
            left = left - 1
        elseif G.STOPS[stops[reel]] == "RED7" then
            left = G.LOCK
        end

        if left > 0 and G.FURNACE[furnace] == "HEAT" then left = G.LOCK end

        if left ~= locks[reel] then
            locks[reel] = left
            changed = true
            tl:add("lock", { reel = reel, left = left })
        end
    end

    if changed then
        tl:wait(E.PACE.beat)

        if heatOf(locks) ~= before then tl:add("heat", { level = heatOf(locks) }) end
    end
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local locks = locksOf(ctx)

    if ctx.bet == topBet(ctx) then ctx.meters.feed(potKey(ctx), ctx.bet) end

    local held = {}

    for reel = 1, G.REELS do
        if locks[reel] > 0 then held[#held + 1] = reel end
    end

    local stops, furnace = draw(ctx, G.VIRTUAL, G.FURNACE_BASE, locks)

    tl:add("spin", { held = held })
    showStops(tl, stops, furnace, locks)
    tl:wait(E.PACE.settle)

    if isMeltdown(lineOf(stops)) then
        for reel = 1, G.REELS do
            if locks[reel] == 0 then tl:add("lock", { reel = reel, left = G.LOCK }) end
        end

        tl:add("heat", { level = G.REELS })
        tl:wait(E.PACE.beat)

        for reel = 1, G.REELS do
            locks[reel] = 0
            tl:add("lock", { reel = reel, left = 0 })
        end

        tl:add("heat", { level = 0 })
        meltdown(ctx, tl, round)
    else
        relock(tl, locks, stops, furnace)
        payLine(ctx, tl, round, stops, furnace, "base")
    end

    return E.close(tl, round)
end
