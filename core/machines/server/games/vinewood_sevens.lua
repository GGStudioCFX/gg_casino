casino = casino or {}

local E = casino.slotEngine

E.BETS.vinewood_sevens = E.BETS.vinewood_sevens or { 5, 10, 25, 50, 100, 250, 500 }

E.low(E.BETS.vinewood_sevens, { 1, 2 })

local G = { id = "vinewood_sevens", cabinet = "twin", bets = E.BETS.vinewood_sevens }

E.games.vinewood_sevens = G

G.REELS = 3
G.MODES = { 1, 5 }

G.STOPS = {
    "STAR3", "BLANK", "STAR2", "BLANK", "CHERRY", "BLANK", "RUBY7", "BLANK", "GOLD7", "BLANK", "CHROME7", "BLANK",
    "BAR3", "BLANK", "BAR1", "BLANK", "BAR2", "BLANK", "BAR1", "BLANK", "CHERRY", "BLANK",
}

G.WEIGHTS = { 10, 10, 10, 10, 11, 17, 25, 37, 56, 69, 84, 82, 80, 89, 99, 98, 97, 98, 99, 33, 11, 10 }

do
    local list = {}

    for stop, weight in ipairs(G.WEIGHTS) do list[stop] = { stop, weight } end

    G.VIRTUAL = E.weights(list)
end

G.LINES = { { 2, 2, 2 }, { 1, 1, 1 }, { 3, 3, 3 }, { 1, 2, 3 }, { 3, 2, 1 } }

G.WILD = { STAR2 = 2, STAR3 = 3 }

G.THREE = { RUBY7 = 100, GOLD7 = 60, CHROME7 = 40, BAR3 = 30, BAR2 = 20, BAR1 = 10 }
G.ANY7, G.ANYBAR = 15, 5
G.CHERRIES = { 2, 5, 10 }
G.STARS = { [27] = 2500, [18] = 1000, [12] = 600, [8] = 400 }
G.TOP = 2500

local SEVENS = { RUBY7 = true, GOLD7 = true, CHROME7 = true }
local BARS = { BAR1 = true, BAR2 = true, BAR3 = true }

function G.linePay(line)
    local mult, wild, rest = 1, {}, {}

    for reel = 1, G.REELS do
        local sym = line[reel]

        if G.WILD[sym] then
            mult = mult * G.WILD[sym]
            wild[#wild + 1] = reel
        else
            rest[#rest + 1] = reel
        end
    end

    if #wild == G.REELS then return G.STARS[mult], mult == 27 and "TOP" or "STARS", { 1, 2, 3 }, 1 end

    local best, name, reels = 0, nil, nil

    local function all(test)
        for _, reel in ipairs(rest) do
            if not test(line[reel]) then return false end
        end

        return true
    end

    local first = line[rest[1]]

    if G.THREE[first] and all(function(sym) return sym == first end) then best, name, reels = G.THREE[first], first, { 1, 2, 3 } end
    if G.ANY7 > best and all(function(sym) return SEVENS[sym] end) then best, name, reels = G.ANY7, "ANY7", { 1, 2, 3 } end
    if G.ANYBAR > best and all(function(sym) return BARS[sym] end) then best, name, reels = G.ANYBAR, "ANYBAR", { 1, 2, 3 } end

    local cherries = {}

    for reel = 1, G.REELS do
        if line[reel] == "CHERRY" or G.WILD[line[reel]] then cherries[#cherries + 1] = reel end
    end

    if #cherries > 0 and G.CHERRIES[#cherries] > best then best, name, reels = G.CHERRIES[#cherries], "CHERRY", cherries end

    if best == 0 then return 0 end

    return best * mult, name, reels, mult
end

function G.setup()
end

local function sittingOf(session)
    session = type(session) == "table" and session or {}
    session.vs = session.vs or { lines = 1 }

    return session.vs
end

function G.linesOf(session)
    local lines = sittingOf(session).lines

    return (lines == 5) and 5 or 1
end

function G.costOf(session, bet)
    return bet * G.linesOf(session)
end

function G.touch(session, target)
    local vs = sittingOf(session)
    local want = target == "lines1" and 1 or target == "lines5" and 5 or target == "lines" and (vs.lines == 5 and 1 or 5) or nil

    if not want or want == vs.lines then return false end

    vs.lines = want

    return true
end

function G.state(ctx)
    return { lines = G.linesOf(ctx.session) }
end

local function window(i)
    local n = #G.STOPS

    return { G.STOPS[i % n + 1], G.STOPS[i], G.STOPS[(i - 2) % n + 1] }
end

local function draw(ctx)
    local stops = {}

    for reel = 1, G.REELS do stops[reel] = select(2, E.pick(ctx.next, G.VIRTUAL)) end

    return stops
end

local function linesOf(stops, lines)
    local cols = { window(stops[1]), window(stops[2]), window(stops[3]) }
    local out, total = {}, 0

    for n = 1, lines do
        local rows = G.LINES[n]
        local times, name, reels, mult = G.linePay({ cols[1][rows[1]], cols[2][rows[2]], cols[3][rows[3]] })

        if times > 0 then
            out[#out + 1] = { line = n, pay = times, sym = name, reels = reels, mult = mult }
            total = total + times
        end
    end

    return out, total, cols
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local lines = G.linesOf(ctx.session)

    round.bet = ctx.bet * lines

    local stops = draw(ctx)
    local paid, total, cols = linesOf(stops, lines)

    local slow

    for n = 1, lines do
        local rows = G.LINES[n]

        if G.WILD[cols[1][rows[1]]] and G.WILD[cols[2][rows[2]]] then slow = { [3] = true } end
    end

    tl:add("spin", { lines = lines })
    E.stops(tl, cols, slow, E.PACE.f7First, E.PACE.f7Gap, function(reel, event) event.stopIndex = stops[reel] end)
    tl:wait(E.PACE.settle)

    if total > 0 then
        local hits = {}

        for i, hit in ipairs(paid) do
            local rows, cells = G.LINES[hit.line], {}

            for k, reel in ipairs(hit.reels) do cells[k] = { reel, rows[reel] } end

            hits[i] = { cells = cells, sym = hit.sym, count = #cells, line = hit.line, mult = hit.mult, pay = hit.pay * ctx.bet }
        end

        E.win(tl, round, total * ctx.bet, "base", hits)
    end

    return E.close(tl, round)
end
