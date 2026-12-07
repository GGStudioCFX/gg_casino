casino = casino or {}

local E = casino.slotEngine

E.BETS.fuego7s = E.BETS.fuego7s or { 50, 100, 125, 150, 200, 250, 300, 375, 450, 500, 600 }

local G = { id = "fuego7s", cabinet = "s3k", bets = E.BETS.fuego7s }

E.games.fuego7s = G

E.RANK.FUEGO_GREEN, E.RANK.FUEGO_WHITE, E.RANK.FUEGO_RED, E.RANK.FUEGO_MANIA = 2, 3, 4, 5
E.BANK.FUEGO_RED, E.BANK.FUEGO_MANIA = true, true

G.REELS = 3
G.MAX = 600

G.LADDER = {
    [50] = { "A", 1 }, [100] = { "A", 2 }, [200] = { "A", 4 },
    [125] = { "B", 1 }, [250] = { "B", 2 }, [375] = { "B", 3 }, [500] = { "B", 4 },
    [150] = { "C", 1 }, [300] = { "C", 2 }, [450] = { "C", 3 }, [600] = { "C", 4 },
}

function G.tierOf(bet)
    local entry = G.LADDER[bet] or G.LADDER[50]

    return entry[1], entry[2]
end

G.STOPS = {
    "RED7", "RED7", "RED7", "BLANK", "BAR1", "BLANK", "WHITE7", "WHITE7", "WHITE7", "BLANK", "WILD", "BLANK",
    "BAR2", "BLANK", "WILD", "WILD", "WILD", "BLANK", "BAR3", "BLANK", "GREEN7", "GREEN7", "GREEN7", "BLANK",
}

G.STACK = { [2] = "RED7", [8] = "WHITE7", [16] = "WILD", [22] = "GREEN7" }

G.WEIGHTS = {
    { 8, 8, 8, 16, 31, 28, 26, 26, 26, 7, 2, 3, 5, 4, 3, 3, 3, 4, 5, 18, 62, 62, 62, 22 },
    { 22, 22, 22, 30, 42, 39, 37, 37, 37, 20, 11, 11, 12, 6, 3, 3, 3, 4, 5, 18, 64, 64, 64, 38 },
    { 40, 40, 40, 33, 28, 31, 34, 34, 34, 16, 8, 21, 57, 21, 8, 8, 8, 6, 5, 7, 11, 11, 11, 21 },
}

G.VIRTUAL = {}

for reel, weights in ipairs(G.WEIGHTS) do
    local list = {}

    for stop, weight in ipairs(weights) do list[stop] = { stop, weight } end

    G.VIRTUAL[reel] = E.weights(list)
end

G.LINES = {}

for _, a in ipairs({ 2, 1, 3 }) do
    for _, b in ipairs({ 2, 1, 3 }) do
        for _, c in ipairs({ 2, 1, 3 }) do G.LINES[#G.LINES + 1] = { a, b, c } end
    end
end

G.THREE = { RED7 = 100, WHITE7 = 50, GREEN7 = 25, BAR3 = 20, BAR2 = 12, BAR1 = 5 }
G.ANY7, G.ANYBAR, G.WILDS = 8, 3, 500
G.FULL7, G.TWO7WILD = 10, 20
G.MANIA = 300000

G.JACKPOT = {
    red = { sym = "RED7", seed = 15000, rate = 0.0095, label = "FUEGO_RED" },
    white = { sym = "WHITE7", seed = 5000, rate = 0.012, label = "FUEGO_WHITE" },
    green = { sym = "GREEN7", seed = 1500, rate = 0.012, label = "FUEGO_GREEN" },
}
G.COLOURS = { "red", "white", "green" }
G.TIMES = { [0] = 1, [1] = 2, [2] = 4 }

local SEVENS = { RED7 = "red", WHITE7 = "white", GREEN7 = "green" }
local BARS = { BAR1 = true, BAR2 = true, BAR3 = true }

function G.linePay(line, tier)
    local wilds, rest = 0, {}

    for reel = 1, G.REELS do
        local sym = line[reel]

        if sym == "WILD" and tier ~= "A" then
            wilds = wilds + 1
        else
            rest[#rest + 1] = sym
        end
    end

    if wilds == G.REELS then return G.WILDS, "WILDS", 1 end

    for _, sym in ipairs(rest) do
        if sym == "BLANK" or sym == "WILD" then return 0 end
    end

    local mult = wilds == 2 and 4 or wilds == 1 and 2 or 1
    local first, same, sevens, bars = rest[1], true, true, true

    for _, sym in ipairs(rest) do
        if sym ~= first then same = false end
        if not SEVENS[sym] then sevens = false end
        if not BARS[sym] then bars = false end
    end

    if same and G.THREE[first] then return G.THREE[first] * mult, first, mult end
    if sevens then return G.ANY7 * mult, "ANY7", mult end
    if bars then return G.ANYBAR * mult, "ANYBAR", mult end

    return 0
end

function G.stacksOf(stops)
    local wilds, colours = 0, {}

    for reel = 1, G.REELS do
        local sym = G.STACK[stops[reel]]

        if not sym then return nil end

        if sym == "WILD" then wilds = wilds + 1 else colours[#colours + 1] = SEVENS[sym] end
    end

    if wilds == G.REELS then return { kind = "MANIA" } end

    local same = true

    for _, colour in ipairs(colours) do
        if colour ~= colours[1] then same = false end
    end

    if same then return { kind = "JACKPOT", colour = colours[1], times = G.TIMES[wilds] } end
    if wilds == 0 then return { kind = "FULL7" } end

    return { kind = "TWO7WILD" }
end

local function jackpotKey(ctx, colour, mult)
    return E.meterKey(ctx, colour, mult)
end

function G.setup(ctx)
    for mult = 1, 4 do
        for _, colour in ipairs(G.COLOURS) do
            local jp = G.JACKPOT[colour]

            ctx.meters.define(jackpotKey(ctx, colour, mult), { seed = jp.seed * mult, rate = jp.rate })
        end
    end
end

function G.state(ctx)
    local tier, mult = G.tierOf(ctx.bet)
    local jackpots = {}

    for _, colour in ipairs(G.COLOURS) do jackpots[colour] = ctx.meters.get(jackpotKey(ctx, colour, mult)) end

    return {
        tier = tier, mult = mult, lines = #G.LINES, jackpots = jackpots, mania = G.MANIA,
        locked = tier ~= "C", maniaLocked = ctx.bet ~= G.MAX,
    }
end

local function window(i)
    local n = #G.STOPS

    return { G.STOPS[i % n + 1], G.STOPS[i], G.STOPS[(i - 2) % n + 1] }
end

local function draw(ctx)
    local stops = {}

    for reel = 1, G.REELS do stops[reel] = select(2, E.pick(ctx.next, G.VIRTUAL[reel])) end

    return stops
end

local function linesOf(stops, tier)
    local cols = { window(stops[1]), window(stops[2]), window(stops[3]) }
    local out, total = {}, 0

    for n, rows in ipairs(G.LINES) do
        local pay, name, mult = G.linePay({ cols[1][rows[1]], cols[2][rows[2]], cols[3][rows[3]] }, tier)

        if pay > 0 then
            out[#out + 1] = { line = n, pay = pay, sym = name, mult = mult }
            total = total + pay
        end
    end

    return out, total, cols
end

local ALL = {}

for reel = 1, G.REELS do
    for row = 1, 3 do ALL[#ALL + 1] = { reel, row } end
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local tier, mult = G.tierOf(ctx.bet)

    local stops = draw(ctx)

    if tier == "C" then
        for _, colour in ipairs(G.COLOURS) do ctx.meters.feed(jackpotKey(ctx, colour, mult), ctx.bet) end
    end

    local paid, total, cols = linesOf(stops, tier)
    local stacks = G.stacksOf(stops)

    local slow
    local first, second = G.STACK[stops[1]], G.STACK[stops[2]]

    if first and second and (tier == "C" or (tier == "B" and first == "WILD" and second == "WILD")) then slow = { [3] = true } end

    tl:add("spin", { lines = #G.LINES, tier = tier, mult = mult })
    E.stops(tl, cols, slow, E.PACE.f7First, E.PACE.f7Gap, function(reel, event) event.stopIndex = stops[reel] end)
    tl:wait(E.PACE.settle)

    if stacks and stacks.kind == "MANIA" and ctx.bet == G.MAX then
        E.jackpot(round, "FUEGO_MANIA")
        tl:add("stacks", { kind = "MANIA", amount = G.MANIA })
        E.win(tl, round, G.MANIA, "jackpot", { { cells = ALL, sym = "MANIA", count = #ALL, line = 0, mult = 1, pay = G.MANIA } })

        return E.close(tl, round)
    end

    local hits = {}

    for i, hit in ipairs(paid) do
        local rows, cells = G.LINES[hit.line], {}

        for reel = 1, G.REELS do cells[reel] = { reel, rows[reel] } end

        hits[i] = { cells = cells, sym = hit.sym, count = G.REELS, line = hit.line, mult = hit.mult, pay = hit.pay * mult }
    end

    local base, jackpot = total * mult, 0

    if tier == "C" and stacks and stacks.kind then
        local kind, amount = stacks.kind, 0

        if kind == "JACKPOT" then
            amount = stacks.times * ctx.meters.hit(jackpotKey(ctx, stacks.colour, mult))
            E.jackpot(round, G.JACKPOT[stacks.colour].label)
            jackpot = amount
        elseif kind == "FULL7" then
            amount = G.FULL7 * ctx.bet
        elseif kind == "TWO7WILD" then
            amount = G.TWO7WILD * ctx.bet
        end

        if amount > 0 then
            if kind ~= "JACKPOT" then base = base + amount end
            tl:add("stacks", { kind = kind, colour = stacks.colour, times = stacks.times, amount = amount })
            table.insert(hits, 1, { cells = ALL, sym = kind == "JACKPOT" and ("JP_" .. stacks.colour:upper()) or kind, count = #ALL, line = 0, mult = stacks.times or 1, pay = amount })
        end
    end

    if base + jackpot > 0 then E.win(tl, round, base + jackpot, { base = base, jackpot = jackpot }, hits) end

    return E.close(tl, round)
end
