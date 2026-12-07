casino = casino or {}

local E = casino.slotEngine

E.BETS.ice_carat = E.BETS.ice_carat or { 25, 50, 75 }

local G = { id = "ice_carat", cabinet = "s3k", bets = E.BETS.ice_carat }

E.low(G.bets, { 1, 2, 3, 5, 10, 15 })

E.games.ice_carat = G

E.RANK.ICE_CARAT = 5
E.BANK.ICE_CARAT = true

G.REELS = 3
G.COIN = 25
G.MAX_COINS = 3

function G.coinOf(bet)
    bet = tonumber(bet) or G.COIN

    if bet >= G.COIN then return G.COIN end

    return (bet % 5 == 0) and 5 or 1
end

function G.coinsOf(bet)
    bet = tonumber(bet) or G.COIN

    return math.max(1, math.min(G.MAX_COINS, math.floor(bet / G.coinOf(bet) + 0.5)))
end

G.STOPS = {
    "GEM", "BLANK", "BAR2", "BLANK", "SEVEN", "BLANK", "BAR1", "BLANK", "BAR3", "BLANK", "SEVEN", "BLANK",
    "BAR2", "BLANK", "BAR1", "BLANK", "BAR3", "BLANK", "CHERRY", "BLANK", "BAR1", "BLANK",
}

G.WEIGHTS = {
    { 1, 2, 3, 5, 7, 4, 2, 2, 2, 4, 7, 5, 3, 2, 2, 2, 2, 2, 2, 2, 2, 1 },
    { 1, 2, 3, 2, 1, 2, 5, 4, 3, 2, 1, 2, 3, 4, 5, 4, 3, 3, 3, 4, 5, 2 },
    { 1, 2, 6, 3, 2, 2, 3, 3, 4, 3, 2, 3, 6, 4, 3, 3, 4, 2, 1, 2, 3, 2 },
}

G.VIRTUAL = {}

for reel, weights in ipairs(G.WEIGHTS) do
    local list = {}

    for stop, weight in ipairs(weights) do list[stop] = { stop, weight } end

    G.VIRTUAL[reel] = E.weights(list)
end

G.THREE = { SEVEN = 80, BAR3 = 40, BAR2 = 25, BAR1 = 10, CHERRY = 10 }
G.ANYBAR = 5
G.CHERRIES = { 2, 5, 10 }
G.TOP = { 800, 1600, 2500 }
G.WILD = { GEM = true }

local BARS = { BAR1 = true, BAR2 = true, BAR3 = true }
local MULT = { [0] = 1, [1] = 2, [2] = 4 }

function G.linePay(line)
    local gems, rest = 0, {}

    for reel = 1, G.REELS do
        if G.WILD[line[reel]] then gems = gems + 1 else rest[#rest + 1] = line[reel] end
    end

    if gems == G.REELS then return 0, "TOP", 1, { true, true, true } end

    local best, name, all = 0, nil, { true, true, true }
    local first, same, bars = rest[1], true, true

    for _, sym in ipairs(rest) do
        if sym ~= first then same = false end
        if not BARS[sym] then bars = false end
    end

    if same and G.THREE[first] then best, name = G.THREE[first], first end

    if bars and G.ANYBAR > best then best, name = G.ANYBAR, "ANYBAR" end

    local cherries, cells = 0, {}

    for reel = 1, G.REELS do
        if line[reel] == "CHERRY" or G.WILD[line[reel]] then
            cherries = cherries + 1
            cells[reel] = true
        end
    end

    if cherries > 0 and G.CHERRIES[cherries] > best then
        best, name, all = G.CHERRIES[cherries], "CHERRY", cells
    end

    if best == 0 then return 0 end

    return best * MULT[gems], name, MULT[gems], all
end

function G.setup() end

function G.state(ctx)
    local coins = G.coinsOf(ctx.bet)

    local coin = G.coinOf(ctx.bet)

    return { coins = coins, coin = coin, top = G.TOP[coins] * coin }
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

local function lineOf(stops)
    return { G.STOPS[stops[1]], G.STOPS[stops[2]], G.STOPS[stops[3]] }
end

function G.chipsOf(stops, coins, coin)
    local pay, name, mult, reels = G.linePay(lineOf(stops))

    coin = coin or G.COIN

    if name == "TOP" then return G.TOP[coins] * coin, name, 1, reels end

    return pay * coins * coin, name, mult, reels
end

local TEASE = { GEM = true, SEVEN = true }

function G.play(ctx)
    local round, tl = E.round(ctx)
    local coins = G.coinsOf(ctx.bet)

    local stops = draw(ctx)
    local cols = { window(stops[1]), window(stops[2]), window(stops[3]) }
    local slow

    if TEASE[G.STOPS[stops[1]]] and TEASE[G.STOPS[stops[2]]] then slow = { [3] = true } end

    tl:add("spin", { lines = 1, coins = coins })
    E.stops(tl, cols, slow, E.PACE.f7First, E.PACE.f7Gap, function(reel, event) event.stopIndex = stops[reel] end)
    tl:wait(E.PACE.settle)

    local chips, name, mult, reels = G.chipsOf(stops, coins, G.coinOf(ctx.bet))

    if chips > 0 then
        local cells = {}

        for reel = 1, G.REELS do
            if reels[reel] then cells[#cells + 1] = { reel, 2 } end
        end

        local hits = { { cells = cells, sym = name, count = #cells, line = 1, mult = mult, pay = chips } }

        if name == "TOP" then
            E.jackpot(round, "ICE_CARAT")
            E.win(tl, round, chips, "jackpot", hits)
        else
            E.win(tl, round, chips, "base", hits)
        end
    end

    return E.close(tl, round)
end
