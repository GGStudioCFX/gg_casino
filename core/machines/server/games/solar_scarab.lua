casino = casino or {}

local E = casino.slotEngine

E.BETS.solar_scarab = E.BETS.solar_scarab or { 50, 100, 250, 500, 1000 }

local G = { id = "solar_scarab", cabinet = "hz", bets = E.BETS.solar_scarab }

E.games.solar_scarab = G

G.REELS, G.ROWS = 5, 3
G.CELLS = G.REELS * G.ROWS
G.WILD = "SCARAB"
G.SCATTERS = 3
G.FREE_GAMES = 10
G.MAX_GAMES = 100
G.TRIGGER = 6
G.RESPINS = 3
G.MINI, G.MINOR, G.MAJOR, G.GRAND = 20, 50, 200, 1000
G.GRAND_LEVEL = #G.bets

local function grandLevel(ctx)
    return math.min(G.GRAND_LEVEL, E.topOf(ctx, G))
end
G.CAP = 5000

G.PICK_MS = 2600
G.FS_SHOW = 1200
G.EXPAND_EACH = 260
G.EXPAND_SHOW = 1800
G.MORE_MS = 2200

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 3, 3 }, { 3, 3, 2, 1, 1 }, { 2, 1, 1, 1, 2 }, { 2, 3, 3, 3, 2 }, { 1, 2, 2, 2, 1 },
}

G.ORDER = { "PHARAOH", "JACKAL", "FALCON", "ANKH", "EYE", "LOTUS", "A", "K", "Q", "J" }

G.PAYS = {
    PHARAOH = { [2] = 10, [3] = 100, [4] = 400, [5] = 2000 },
    JACKAL  = { [2] = 5, [3] = 50, [4] = 250, [5] = 1000 },
    FALCON  = { [2] = 5, [3] = 40, [4] = 150, [5] = 600 },
    ANKH    = { [3] = 25, [4] = 100, [5] = 400 },
    EYE     = { [3] = 16, [4] = 80, [5] = 300 },
    LOTUS   = { [3] = 12, [4] = 60, [5] = 250 },
    A       = { [3] = 8, [4] = 30, [5] = 120 },
    K       = { [3] = 8, [4] = 30, [5] = 120 },
    Q       = { [3] = 5, [4] = 20, [5] = 80 },
    J       = { [3] = 5, [4] = 20, [5] = 80 },
}

G.SCATTER = { [3] = 2, [4] = 20, [5] = 100 }

G.LEAST = {}

for sym, row in pairs(G.PAYS) do G.LEAST[sym] = row[2] and 2 or 3 end

G.SPECIAL = E.weights({
    { "PHARAOH", 6 }, { "JACKAL", 8 }, { "FALCON", 9 }, { "ANKH", 10 }, { "EYE", 11 },
    { "LOTUS", 11 }, { "A", 11 }, { "K", 11 }, { "Q", 11 }, { "J", 12 },
})

G.COIN = E.weights({
    { 1, 260 }, { 2, 250 }, { 3, 170 }, { 5, 130 }, { 8, 75 }, { 10, 50 }, { 15, 25 }, { 25, 10 },
    { "MINI", 15 }, { "MINOR", 4 },
})

G.LAND = { [6] = 0.075, [7] = 0.07, [8] = 0.065, [9] = 0.06, [10] = 0.055, [11] = 0.05, [12] = 0.045, [13] = 0.04, [14] = 0.035 }

G.BASE_SCARABS = { 1, 2, 2, 2, 1 }

local function spaced(strip)
    local n = #strip

    local function at(i)
        return strip[(i - 1) % n + 1]
    end

    for i = 1, n do
        if strip[i] == "SCARAB" then
            for d = 1, 2 do
                if at(i + d) == "SCARAB" or at(i + d) == "SUN" or at(i - d) == "SUN" then return false end
            end
        elseif strip[i] == "SUN" and at(i + 1) ~= "SUN" and at(i + 2) == "SUN" then
            return false
        end
    end

    return true
end

local function reel(name, spec)
    for k = 0, 4999 do
        local strip = E.strip(k == 0 and name or name .. "#" .. k, spec)

        if spaced(strip) then return strip end
    end

    error("no spaced strip for " .. name)
end

G.STRIPS = {}

for i = 1, G.REELS do
    G.STRIPS[i] = reel("solar_scarab:" .. i, {
        { "PHARAOH", 2 }, { "JACKAL", 2 }, { "FALCON", 2 }, { "ANKH", 3 }, { "EYE", 3 }, { "LOTUS", 3 }, { "A", 7 }, { "K", 7 }, { "Q", 10 }, { "J", 10 },
        { "SCARAB", G.BASE_SCARABS[i] }, { "SUN", 2, 2 },
    })
end

G.FREE_STRIPS = {}

for i = 1, G.REELS do
    G.FREE_STRIPS[i] = reel("solar_scarab:f" .. i, {
        { "PHARAOH", 2, 1 }, { "JACKAL", 2, 1 }, { "FALCON", 2, 1 }, { "ANKH", 3, 1 }, { "EYE", 3, 1 }, { "LOTUS", 3, 1 }, { "A", 3, 1 }, { "K", 3, 1 }, { "Q", 3, 1 }, { "J", 3, 1 },
        { "SCARAB", 1 },
    })
end

local nameOf = E.nameOf

function G.isCoin(cell)
    return type(cell) == "table" and cell.s == "SUN"
end

function G.coin(ctx)
    local value = E.pick(ctx.next, G.COIN)

    if value == "MINI" or value == "MINOR" then return { s = "SUN", jp = value, v = G[value] * ctx.bet } end

    return { s = "SUN", v = value * ctx.bet }
end

function G.screen(ctx, free)
    local cols = E.spin(ctx.next, free and G.FREE_STRIPS or G.STRIPS, G.ROWS)

    if not free then
        for c = 1, G.REELS do
            local col = cols[c]

            for r = 1, G.ROWS do
                if col[r] == "SUN" then col[r] = G.coin(ctx) end
            end
        end
    end

    return cols
end

local function cellsOf(cols, test)
    local cells = {}

    for c = 1, G.REELS do
        for r = 1, G.ROWS do
            if test(cols[c][r]) then cells[#cells + 1] = { c, r } end
        end
    end

    return cells
end

local function isScarab(cell)
    return cell == "SCARAB"
end

function G.scarabs(cols)
    return cellsOf(cols, isScarab)
end

function G.coins(cols)
    return cellsOf(cols, G.isCoin)
end

function G.pays(cols, bet)
    local unit = bet // 10
    local hits, total = {}, 0
    local wild = G.WILD

    for index, line in ipairs(G.LINES) do
        local sym

        for reel = 1, G.REELS do
            local name = nameOf(cols[reel][line[reel]])

            if name ~= wild then
                sym = name

                break
            end
        end

        local row = sym and G.PAYS[sym]

        if row then
            local count = 0

            for reel = 1, G.REELS do
                local name = nameOf(cols[reel][line[reel]])

                if name ~= sym and name ~= wild then break end

                count = count + 1
            end

            local pay = row[count]

            if pay then
                local cells = {}

                for reel = 1, count do cells[reel] = { reel, line[reel] } end

                local chips = pay * unit

                hits[#hits + 1] = { cells = cells, sym = sym, count = count, line = index, pay = chips }
                total = total + chips
            end
        end
    end

    return hits, total
end

function G.scatterHit(cells, bet)
    local mult = G.SCATTER[math.min(#cells, 5)]

    if #cells < G.SCATTERS or not mult then return nil end

    return { cells = cells, sym = "SCARAB", count = #cells, pay = mult * bet }
end

function G.reelsWith(cols, sym)
    local reels = {}

    for c = 1, G.REELS do
        for r = 1, G.ROWS do
            if cols[c][r] == sym then
                reels[#reels + 1] = c

                break
            end
        end
    end

    return reels
end

function G.expanded(reels, sym, bet)
    local pay = G.PAYS[sym][#reels]

    if not pay then return {}, 0 end

    local chips = pay * (bet // 10)
    local hits = {}

    for index, line in ipairs(G.LINES) do
        local cells = {}

        for i, c in ipairs(reels) do cells[i] = { c, line[c] } end

        hits[#hits + 1] = { cells = cells, sym = sym, count = #reels, line = index, pay = chips, expand = true }
    end

    return hits, chips * #G.LINES
end

local function win(tl, round, amount, part, hits, dur)
    local room = G.CAP * round.bet - round.win

    if amount <= 0 or room <= 0 then return 0 end

    if amount >= room then
        if type(part) == "table" then
            local feature = math.min(part.feature or 0, room)

            part = { feature = feature, jackpot = room - feature }
        end

        E.win(tl, round, room, part, hits, dur)
        round.capped = true
        tl:add("maxwin", { amount = round.win })
        tl:wait(E.PACE.beat)

        return room
    end

    E.win(tl, round, amount, part, hits, dur)

    return amount
end

local function slowReels(cols, free)
    local slow, scarabs, coins = {}, 0, 0

    for reel = 1, G.REELS do
        if reel >= 3 and (scarabs >= 2 or (not free and reel >= 4 and coins >= 4)) then slow[reel] = true end

        for r = 1, G.ROWS do
            local cell = cols[reel][r]

            if cell == "SCARAB" then
                scarabs = scarabs + 1
            elseif G.isCoin(cell) then
                coins = coins + 1
            end
        end
    end

    return slow
end

function G.hold(ctx, tl, round, cols)
    local board = E.board(G.REELS, G.ROWS)

    for c = 1, G.REELS do
        for r = 1, G.ROWS do
            if G.isCoin(cols[c][r]) then E.hold(board, c, r, cols[c][r]) end
        end
    end

    round.feature = round.feature or "hold"

    tl:add("hs_start", { coins = E.held(board), respins = G.RESPINS, rows = G.ROWS })
    tl:wait(E.PACE.intro)

    local start = board.count

    E.holdSpin(tl, board, {
        field = "coins", respins = G.RESPINS,
        land = function(c, r)
            if E.chance(ctx.next, G.LAND[start] or 0.035) then return G.coin(ctx) end
        end,
        after = function()
            start = board.count
        end,
    })

    local cash, jackpots, label = 0, 0, nil

    for _, item in ipairs(E.held(board)) do
        local coin = item.sym

        if coin.jp then
            jackpots = jackpots + coin.v

            if not label or E.RANK[coin.jp] > E.RANK[label] then label = coin.jp end
        else
            cash = cash + coin.v
        end
    end

    if board.count == G.CELLS then
        local top = ctx.level >= grandLevel(ctx) and "GRAND" or "MAJOR"
        local amount = G[top] * ctx.bet

        jackpots = jackpots + amount
        label = top

        tl:add("hs_full", { label = top, amount = amount })
        tl:add("jackpot", { label = top, amount = amount })
        tl:wait(E.PACE.beat)
    end

    if label then E.jackpot(round, label) end

    tl:add("hs_end", { total = cash + jackpots, jackpot = label })
    tl:wait(E.PACE.collect + E.PACE.collectEach * board.count)

    return cash, jackpots
end

function G.free(ctx, tl, round)
    local bet = ctx.bet
    local special = E.pick(ctx.next, G.SPECIAL)
    local games, n, won = G.FREE_GAMES, 0, 0

    round.feature = round.feature or "free"
    round.special = special

    tl:add("fs_start", { games = games, special = special })
    tl:wait(E.PACE.intro + G.PICK_MS)

    while n < games and not round.capped do
        n = n + 1

        tl:add("fs_spin", { n = n, left = games - n })

        local cols = G.screen(ctx, true)

        E.stops(tl, cols, slowReels(cols, true))
        tl:wait(E.PACE.settle)

        local hits, total = G.pays(cols, bet)
        local scarabs = G.scarabs(cols)
        local scatter = G.scatterHit(scarabs, bet)

        if scatter then
            hits[#hits + 1] = scatter
            total = total + scatter.pay
        end

        if total > 0 then won = won + win(tl, round, total, "feature", hits, G.FS_SHOW) end

        local reels = G.reelsWith(cols, special)

        if not round.capped and #reels >= G.LEAST[special] then
            tl:add("fs_expand", { sym = special, reels = reels, count = #reels })
            tl:wait(E.PACE.grow + G.EXPAND_EACH * #reels)

            local xhits, xtotal = G.expanded(reels, special, bet)

            won = won + win(tl, round, xtotal, "feature", xhits, G.EXPAND_SHOW)
        end

        if scatter and not round.capped and games < G.MAX_GAMES then
            local more = math.min(G.FREE_GAMES, G.MAX_GAMES - games)

            games = games + more

            tl:add("fs_more", { games = more, left = games - n, cells = scarabs })
            tl:wait(G.MORE_MS)
        end
    end

    tl:add("fs_end", { total = won, special = special })
    tl:wait(E.PACE.beat)

    return won
end

function G.setup()
end

function G.state(ctx)
    local bet = ctx.bet

    return {
        jackpots = {
            mini = G.MINI * bet,
            minor = G.MINOR * bet,
            major = G.MAJOR * bet,
            grand = G.GRAND * G.bets[grandLevel(ctx)],
        },
        locked = { grand = ctx.level < grandLevel(ctx) },
        lines = #G.LINES,
    }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local bet = ctx.bet
    local cols = G.screen(ctx, false)

    tl:add("spin", { lines = #G.LINES })
    E.stops(tl, cols, slowReels(cols, false))
    tl:wait(E.PACE.settle)

    local scarabs = G.scarabs(cols)
    local coins = G.coins(cols)
    local free = #scarabs >= G.SCATTERS
    local hold = #coins >= G.TRIGGER
    local hits, total = G.pays(cols, bet)
    local scatter = G.scatterHit(scarabs, bet)

    if scatter then
        hits[#hits + 1] = scatter
        total = total + scatter.pay
    end

    if total > 0 then win(tl, round, total, "base", hits, (free or hold) and E.PACE.highlight or nil) end

    if hold and not round.capped then
        local cash, jackpots = G.hold(ctx, tl, round, cols)

        win(tl, round, cash + jackpots, { feature = cash, jackpot = jackpots })
    end

    if free and not round.capped then
        tl:add("scatter", { cells = scarabs, count = #scarabs })
        tl:wait(E.PACE.beat)
        G.free(ctx, tl, round)
    end

    return E.close(tl, round)
end
