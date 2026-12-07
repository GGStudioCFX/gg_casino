casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

local G = { id = "vault_row", cabinet = "vault", bets = E.BETS.vault_row }

E.games.vault_row = G

G.REELS, G.ROWS = 5, 4
G.TRIGGER = 6
G.RESPINS = 3
G.COLOURS = { "bronze", "silver", "gold" }
G.LABEL = { bronze = "VAULT_BRONZE", silver = "VAULT_SILVER", gold = "VAULT_GOLD" }

G.SEED = { bronze = 5, silver = 20, gold = 100 }
G.CAP = { bronze = 50, silver = 200, gold = 1000 }
G.RATTLE = 0.25
G.GRAND = { seed = 500, rate = 0.001 }

G.ORDER = { "ROBBER", "GOLDBAR", "JEWELS", "DRILL", "A", "K", "Q", "J" }

G.LINES = {
    { 1, 1, 1, 1, 1 }, { 2, 2, 2, 2, 2 }, { 3, 3, 3, 3, 3 }, { 4, 4, 4, 4, 4 },
    { 1, 2, 3, 2, 1 }, { 2, 3, 4, 3, 2 }, { 3, 2, 1, 2, 3 }, { 4, 3, 2, 3, 4 },
    { 1, 2, 1, 2, 1 }, { 2, 1, 2, 1, 2 }, { 3, 4, 3, 4, 3 }, { 4, 3, 4, 3, 4 },
    { 2, 3, 2, 3, 2 }, { 3, 2, 3, 2, 3 }, { 1, 1, 2, 1, 1 }, { 2, 2, 1, 2, 2 },
    { 3, 3, 4, 3, 3 }, { 4, 4, 3, 4, 4 }, { 2, 2, 3, 2, 2 }, { 3, 3, 2, 3, 3 },
    { 1, 2, 2, 2, 1 }, { 2, 1, 1, 1, 2 }, { 3, 4, 4, 4, 3 }, { 4, 3, 3, 3, 4 },
    { 2, 3, 3, 3, 2 }, { 3, 2, 2, 2, 3 }, { 1, 1, 1, 2, 3 }, { 4, 4, 4, 3, 2 },
    { 3, 2, 1, 1, 1 }, { 2, 3, 4, 4, 4 }, { 1, 2, 3, 4, 4 }, { 4, 3, 2, 1, 1 },
    { 1, 1, 2, 3, 4 }, { 4, 4, 3, 2, 1 }, { 2, 1, 2, 3, 2 }, { 3, 4, 3, 2, 3 },
    { 1, 3, 1, 3, 1 }, { 4, 2, 4, 2, 4 }, { 2, 4, 2, 4, 2 }, { 3, 1, 3, 1, 3 },
}

G.PAYS = {
    ROBBER  = { [3] = 60, [4] = 200, [5] = 1000 },
    GOLDBAR = { [3] = 36, [4] = 100, [5] = 400 },
    JEWELS  = { [3] = 32, [4] = 80, [5] = 300 },
    DRILL   = { [3] = 24, [4] = 60, [5] = 200 },
    A       = { [3] = 12, [4] = 36, [5] = 100 },
    K       = { [3] = 12, [4] = 36, [5] = 100 },
    Q       = { [3] = 8, [4] = 28, [5] = 80 },
    J       = { [3] = 8, [4] = 28, [5] = 80 },
}

local COIN_RUN = { 3, 3, 2, 3, 3 }

local function reel(n, wild)
    return E.strip("vault_row:" .. n, {
        { "ROBBER", 1, 2 }, { "ROBBER", 2 }, { "GOLDBAR", 5 }, { "JEWELS", 6 }, { "DRILL", 6 },
        { "A", 8 }, { "K", 8 }, { "Q", 9 }, { "J", 9 },
        { "WILD", wild and 2 or 0 },
        { "COIN", 1, COIN_RUN[n] },
    })
end

G.STRIPS = { reel(1), reel(2, true), reel(3, true), reel(4, true), reel(5, true) }

G.COLOUR = E.weights({ { "bronze", 72 }, { "silver", 22 }, { "gold", 6 } })

G.BASE_VALUES = {
    bronze = E.weights({ { 2, 50 }, { 3, 35 }, { 5, 15 } }),
    silver = E.weights({ { 5, 50 }, { 10, 35 }, { 15, 15 } }),
    gold   = E.weights({ { 10, 50 }, { 25, 35 }, { 50, 15 } }),
}

G.FEATURE_VALUES = {
    bronze = E.weights({ { 25, 22 }, { 50, 35 }, { 100, 27 }, { 250, 11 }, { 500, 5 } }),
    silver = E.weights({ { 50, 22 }, { 100, 35 }, { 250, 27 }, { 500, 11 }, { 1000, 5 } }),
    gold   = E.weights({ { 100, 22 }, { 250, 35 }, { 500, 27 }, { 1250, 11 }, { 2500, 5 } }),
}

G.LAND = { { 10, 0.12 }, { 13, 0.08 }, { 15, 0.05 }, { 17, 0.025 }, { 19, 0.008 } }
G.KEY = 0.0015
G.KEY_COLOUR = E.weights({ { "bronze", 60 }, { "silver", 30 }, { "gold", 10 } })
G.RATTLE_ODDS = 0.06
G.CRACK_ODDS = 0.01
G.EVENT_VAULT = E.weights({ { "bronze", 65 }, { "silver", 28 }, { "gold", 7 } })

function G.coin(ctx, feature)
    local colour = E.pick(ctx.next, G.COLOUR)
    local fiftieths = E.pick(ctx.next, (feature and G.FEATURE_VALUES or G.BASE_VALUES)[colour])

    return { s = "COIN", k = colour, v = fiftieths * ctx.bet // 50 }
end

local function isCoin(cell)
    return type(cell) == "table" and cell.s == "COIN"
end

local function grandKey(ctx)
    return E.key(G.id, "grand", ctx.level)
end

function G.setup(ctx)
    for level, bet in ipairs(G.bets) do
        ctx.meters.define(E.key(G.id, "grand", level), { seed = G.GRAND.seed * bet, rate = G.GRAND.rate })
    end
end

local POINT_V = 2

local function pointOf(colour, low, cap)
    if low >= cap then return cap end

    local ok, serverSeed = pcall(F.seed)
    local share = ok and F.stream(serverSeed, "vault:" .. colour, 0)() or math.random()

    return math.min(cap, low + math.floor(share * (cap - low + 1)))
end

local function fresh(ctx, colour)
    local seed, cap = G.SEED[colour] * ctx.bet, G.CAP[colour] * ctx.bet

    return { balance = seed, point = pointOf(colour, seed + 1, cap), v = POINT_V }
end

local function vaults(ctx)
    local save = ctx.save

    if not save.vaults then
        save.vaults = {}

        for _, colour in ipairs(G.COLOURS) do save.vaults[colour] = fresh(ctx, colour) end
    end

    for _, colour in ipairs(G.COLOURS) do
        local vault = save.vaults[colour]

        if not vault then
            save.vaults[colour] = fresh(ctx, colour)
        elseif vault.v ~= POINT_V then
            local seed, cap = G.SEED[colour] * ctx.bet, G.CAP[colour] * ctx.bet

            vault.point = pointOf(colour, math.max(seed, tonumber(vault.balance) or seed) + 1, cap)
            vault.v = POINT_V
        end
    end

    return save.vaults
end

function G.state(ctx)
    local bet, saved = ctx.bet, ctx.save.vaults or {}
    local shown, caps = {}, {}

    for _, colour in ipairs(G.COLOURS) do
        shown[colour] = saved[colour] and saved[colour].balance or G.SEED[colour] * bet
        caps[colour] = G.CAP[colour] * bet
    end

    return { vaults = shown, caps = caps, grand = ctx.meters.get(grandKey(ctx)) }
end

local function payOut(ctx, colour, times)
    local vault = ctx.save.vaults[colour]
    local amount = vault.balance * times

    ctx.save.vaults[colour] = fresh(ctx, colour)

    return amount
end

function G.screen(ctx)
    local cols = E.spin(ctx.next, G.STRIPS, G.ROWS)

    for _, col in ipairs(cols) do
        for r, cell in ipairs(col) do
            if cell == "COIN" then col[r] = G.coin(ctx, false) end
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

function G.pays(cols, bet)
    return E.lines(cols, G.LINES, G.PAYS, bet / 40, "WILD")
end

local function slowReels(cols)
    local slow, seen = {}, 0

    for c, col in ipairs(cols) do
        if c >= 4 and seen >= 3 and seen < G.TRIGGER then slow[c] = true end

        for _, cell in ipairs(col) do
            if isCoin(cell) then seen = seen + 1 end
        end
    end

    return slow
end

local function deposit(ctx, tl, round, coins)
    local store = vaults(ctx)

    for _, item in ipairs(coins) do
        local colour = item.sym.k
        local vault = store[colour]

        vault.balance = vault.balance + item.sym.v

        tl:add("deposit", { vault = colour, amount = item.sym.v, balance = vault.balance })
        tl:wait(E.PACE.beat)

        if vault.balance >= vault.point then
            local amount = payOut(ctx, colour, 1)

            E.jackpot(round, G.LABEL[colour])
            tl:add("crack", { vault = colour, amount = amount })
            tl:wait(E.PACE.door)
            E.win(tl, round, amount, "jackpot")
        end
    end
end

local function landChance(held)
    for _, band in ipairs(G.LAND) do
        if held <= band[1] then return band[2] end
    end

    return 0
end

function G.hold(ctx, tl, round, start)
    local store = vaults(ctx)
    local board = E.board(G.REELS, G.ROWS)
    local keys = {}
    local paid = { feature = 0, jackpot = 0 }

    for _, item in ipairs(start) do E.hold(board, item.c, item.r, item.sym) end

    tl:add("hs_start", { coins = E.held(board) })
    tl:wait(E.PACE.intro)

    E.holdSpin(tl, board, {
        field = "coins",
        respins = G.RESPINS,
        land = function()
            local land = landChance(board.count)
            local roll = ctx.next()

            if roll < G.KEY then return { s = "KEY", k = E.pick(ctx.next, G.KEY_COLOUR) } end
            if roll < G.KEY + land then return G.coin(ctx, true) end
        end,
        after = function(landed)
            for _, item in ipairs(landed) do
                if item.sym.s == "KEY" then
                    keys[item.sym.k] = true
                    tl:add("key", { c = item.c, r = item.r, k = item.sym.k })
                    tl:wait(E.PACE.beat)
                end
            end

            local roll = ctx.next()

            if roll < G.CRACK_ODDS then
                local colour = E.pick(ctx.next, G.EVENT_VAULT)
                local amount = payOut(ctx, colour, 1)

                E.jackpot(round, G.LABEL[colour])
                paid.jackpot = paid.jackpot + amount
                tl:add("crack", { vault = colour, amount = amount })
                tl:wait(E.PACE.door)
            elseif roll < G.CRACK_ODDS + G.RATTLE_ODDS then
                local colour = E.pick(ctx.next, G.EVENT_VAULT)
                local vault = store[colour]
                local amount = math.floor(vault.balance * G.RATTLE)

                vault.balance = vault.balance - amount
                paid.feature = paid.feature + amount
                tl:add("rattle", { vault = colour, amount = amount })
                tl:wait(E.PACE.beat)
            end
        end,
    })

    for _, item in ipairs(E.held(board)) do
        if isCoin(item.sym) then paid.feature = paid.feature + item.sym.v end
    end

    local label

    if board.count == G.REELS * G.ROWS then
        paid.jackpot = paid.jackpot + ctx.meters.hit(grandKey(ctx))
        label = "GRAND"
    end

    for _, colour in ipairs(G.COLOURS) do
        if keys[colour] then
            local amount = payOut(ctx, colour, 2)

            E.jackpot(round, G.LABEL[colour])
            paid.jackpot = paid.jackpot + amount
            tl:add("vault_run", { vault = colour, amount = amount })
            tl:wait(E.PACE.door)
        end
    end

    if label then E.jackpot(round, label) end

    round.feature = "hold"

    tl:add("hs_end", { total = paid.feature + paid.jackpot, jackpot = label })
    tl:wait(E.PACE.beat)

    return paid
end

function G.play(ctx)
    local round, tl = E.round(ctx)

    vaults(ctx)
    ctx.meters.feed(grandKey(ctx), ctx.bet)

    local cols = G.screen(ctx)

    local coins = coinsOf(cols)

    tl:add("spin")
    E.stops(tl, cols, slowReels(cols))
    tl:wait(E.PACE.settle)

    local hits, total = G.pays(cols, ctx.bet)
    local start = #coins >= G.TRIGGER

    if not start and #coins > 0 then deposit(ctx, tl, round, coins) end

    if total > 0 then E.win(tl, round, total, "base", hits, start and E.PACE.highlight or nil) end

    if start then
        local paid = G.hold(ctx, tl, round, coins)

        E.win(tl, round, paid.feature + paid.jackpot, paid)
    end

    return E.close(tl, round)
end
