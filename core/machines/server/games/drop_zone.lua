casino = casino or {}

local E = casino.slotEngine
local F = casino.fair

local G = { id = "drop_zone", cabinet = "drop", bets = E.BETS.drop_zone }

E.games.drop_zone = G

G.REELS, G.ROWS = 5, 3
G.TRIGGER = 3
G.HOPPER = 10
G.HOPPER_MAX = 10
G.DOUBLE_TOP = 8
G.MINI, G.MINOR = 20, 75
G.MAJOR = { seed = 400, rate = 0.004 }
G.GRAND = { seed = 1500, rate = 0.001 }
G.PATHS = 6

G.ORDER = { "ROCKET", "SPEAKER", "CROWN", "DICE", "A", "K", "Q", "J" }

G.LINES = {
    { 2, 2, 2, 2, 2 }, { 1, 1, 1, 1, 1 }, { 3, 3, 3, 3, 3 }, { 1, 2, 3, 2, 1 }, { 3, 2, 1, 2, 3 },
    { 1, 1, 2, 1, 1 }, { 3, 3, 2, 3, 3 }, { 2, 3, 3, 3, 2 }, { 2, 1, 1, 1, 2 }, { 2, 1, 2, 1, 2 },
    { 2, 3, 2, 3, 2 }, { 1, 2, 1, 2, 1 }, { 3, 2, 3, 2, 3 }, { 2, 2, 1, 2, 2 }, { 2, 2, 3, 2, 2 },
    { 1, 2, 2, 2, 1 }, { 3, 2, 2, 2, 3 }, { 1, 3, 1, 3, 1 }, { 3, 1, 3, 1, 3 }, { 1, 3, 3, 3, 1 },
}

G.PAYS = {
    ROCKET  = { [3] = 40, [4] = 160, [5] = 800 },
    SPEAKER = { [3] = 30, [4] = 100, [5] = 400 },
    CROWN   = { [3] = 20, [4] = 70, [5] = 250 },
    DICE    = { [3] = 20, [4] = 60, [5] = 200 },
    A       = { [3] = 10, [4] = 30, [5] = 100 },
    K       = { [3] = 10, [4] = 30, [5] = 100 },
    Q       = { [3] = 6, [4] = 20, [5] = 80 },
    J       = { [3] = 6, [4] = 20, [5] = 80 },
}

local function spaced(strip)
    local n = #strip

    for i = 1, n do
        if strip[i] == "BALL" and (strip[i % n + 1] == "BALL" or strip[(i + 1) % n + 1] == "BALL") then return false end
    end

    return true
end

local function reel(n)
    local spec = {
        { "ROCKET", 1, 2 }, { "ROCKET", 2 }, { "SPEAKER", 7 }, { "CROWN", 9 }, { "DICE", 9 },
        { "A", 13 }, { "K", 13 }, { "Q", 14 }, { "J", 14 }, { "BALL", 3 },
    }

    if n >= 2 and n <= 4 then spec[#spec + 1] = { "WILD", 4 } end

    for salt = 0, 99 do
        local strip = E.strip("drop_zone:" .. n .. ":" .. salt, spec)

        if spaced(strip) then return strip end
    end

    error("drop_zone: no spaced strip for reel " .. n)
end

G.STRIPS = { reel(1), reel(2), reel(3), reel(4), reel(5) }

G.POCKETS = { 2, 5, 10, 25, "JACKPOT", 25, 10, 5, 2 }
G.POCKET_WEIGHTS = E.weights({ { 1, 329 }, { 2, 126 }, { 3, 36 }, { 4, 10 }, { 5, 16 }, { 6, 10 }, { 7, 36 }, { 8, 126 }, { 9, 329 } })

G.JACKPOTS = { 2, "MINI", "MINOR", "MAJOR", "GRAND", "MAJOR", "MINOR", "MINI", 2 }
G.JACKPOT_WEIGHTS = E.weights({ { 1, 250 }, { 2, 170 }, { 3, 65 }, { 4, 12 }, { 5, 6 }, { 6, 12 }, { 7, 65 }, { 8, 170 }, { 9, 250 } })

G.OUTER = { 1, 2, 3, 4, 6, 7, 8, 9 }
G.SPECIAL = E.weights({ { "DOUBLE", 60 }, { "+BALL", 40 } })

local paths

function G.paths()
    if paths then return paths end

    local text = LoadResourceFile and LoadResourceFile(GetCurrentResourceName(), "data/drop_paths.json")
    local ok, data = pcall(function() return json.decode(text) end)
    local pockets = ok and type(data) == "table" and type(data.pockets) == "table" and data.pockets or {}
    local hz = ok and type(data) == "table" and tonumber(data.hz) or 30

    paths = { count = {}, ms = {} }

    for pocket = 1, #G.POCKETS do
        local list, ms = pockets[pocket], {}

        if type(list) == "table" and #list > 0 then
            for i, points in ipairs(list) do ms[i] = math.floor(#points / 3 / hz * 1000 + 0.5) end
        else
            for i = 1, G.PATHS do ms[i] = E.PACE.dropMin + (i - 1) * (E.PACE.dropMax - E.PACE.dropMin) // (G.PATHS - 1) end
        end

        paths.count[pocket], paths.ms[pocket] = #ms, ms
    end

    return paths
end

local function labelsOf(pockets, mult)
    local labels = {}

    for i, pocket in ipairs(pockets) do
        labels[i] = type(pocket) == "number" and (pocket * mult .. "x") or pocket
    end

    return labels
end

local function majorKey(ctx)
    return E.key(G.id, ctx.machine, "major", ctx.level)
end

local function grandKey(ctx)
    return E.key(G.id, "grand", ctx.level)
end

function G.setup(ctx)
    for level, bet in ipairs(G.bets) do
        ctx.meters.define(E.key(G.id, ctx.machine, "major", level), { seed = G.MAJOR.seed * bet, rate = G.MAJOR.rate })
        ctx.meters.define(E.key(G.id, "grand", level), { seed = G.GRAND.seed * bet, rate = G.GRAND.rate })
    end
end

local function hopper(save)
    save.balls, save.bonus = save.balls or 0, save.bonus or 0

    return save
end

function G.state(ctx)
    local save = hopper(ctx.save)

    return {
        jackpots = {
            mini = G.MINI * ctx.bet,
            minor = G.MINOR * ctx.bet,
            major = ctx.meters.get(majorKey(ctx)),
            grand = ctx.meters.get(grandKey(ctx)),
        },
        hopper = { balls = save.balls, bonus = save.bonus },
    }
end

function G.pays(cols, bet)
    return E.lines(cols, G.LINES, G.PAYS, bet / 20, "WILD")
end

function G.balls(cols)
    return #E.find(cols, { BALL = true })
end

local function slowReels(cols)
    local slow, seen = nil, 0

    for reel = 1, G.REELS do
        if seen >= G.TRIGGER - 1 then
            slow = slow or {}
            slow[reel] = true
        end

        seen = seen + #E.find({ cols[reel] }, { BALL = true })
    end

    return slow
end

function G.drops(ctx, tl, round, count)
    local mult, left, n = 1, count, 0

    round.feature = "drops"

    tl:add("drops", { count = count })
    tl:wait(E.PACE.intro)

    local function drop(weights)
        local list = G.paths()

        n = n + 1

        local pocket = select(2, E.pick(ctx.next, weights))
        local path = F.int(ctx.next, 1, list.count[pocket])

        tl:add("await", { id = "drop", n = n })

        local event = tl:add("drop", { n = n, pocket = pocket, path = path, amount = 0 })

        tl:wait(list.ms[pocket][path])

        return pocket, event
    end

    local function pay(event, amount, part)
        event.amount = amount
        E.win(tl, round, amount, part, {}, E.PACE.show)
    end

    while left > 0 do
        left = left - 1

        local labels = labelsOf(G.POCKETS, mult)
        local special = G.OUTER[F.int(ctx.next, 1, #G.OUTER)]

        labels[special] = mult >= G.DOUBLE_TOP and "+BALL" or E.pick(ctx.next, G.SPECIAL)

        tl:add("relabel", { labels = labels })
        tl:wait(E.PACE.beat)

        local pocket, event = drop(G.POCKET_WEIGHTS)
        local label = labels[pocket]

        if label == "DOUBLE" then
            mult, left = mult * 2, left + 1

            tl:add("double", { labels = labelsOf(G.POCKETS, mult) })
            tl:wait(E.PACE.beat)
        elseif label == "+BALL" then
            left = left + 1

            tl:add("plusball", { count = left })
            tl:wait(E.PACE.beat)
        elseif label == "JACKPOT" then
            tl:add("relabel", { labels = labelsOf(G.JACKPOTS, mult) })
            tl:wait(E.PACE.beat)

            local slot, second = drop(G.JACKPOT_WEIGHTS)
            local prize = G.JACKPOTS[slot]

            if type(prize) == "number" then
                pay(second, prize * mult * ctx.bet, "feature")
            else
                local amount

                if prize == "MINI" or prize == "MINOR" then
                    amount = (prize == "MINI" and G.MINI or G.MINOR) * ctx.bet
                else
                    amount = ctx.meters.hit(prize == "MAJOR" and majorKey(ctx) or grandKey(ctx))
                end

                E.jackpot(round, prize)
                pay(second, amount, "jackpot")
            end
        else
            pay(event, G.POCKETS[pocket] * mult * ctx.bet, "feature")
        end
    end
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local save = hopper(ctx.save)

    ctx.meters.feed(majorKey(ctx), ctx.bet)
    ctx.meters.feed(grandKey(ctx), ctx.bet)

    local cols = E.spin(ctx.next, G.STRIPS, G.ROWS)
    local balls = G.balls(cols)

    tl:add("spin")
    E.stops(tl, cols, slowReels(cols))
    tl:wait(E.PACE.settle)

    if balls > 0 and balls < G.TRIGGER and save.bonus < G.HOPPER_MAX then
        save.balls = save.balls + balls

        while save.balls >= G.HOPPER and save.bonus < G.HOPPER_MAX do
            save.balls, save.bonus = save.balls - G.HOPPER, save.bonus + 1
        end

        if save.bonus >= G.HOPPER_MAX then save.balls = 0 end

        tl:add("hopper", { balls = save.balls, bonus = save.bonus })
        tl:wait(E.PACE.beat)
    end

    local hits, total = G.pays(cols, ctx.bet)

    if total > 0 then E.win(tl, round, total, "base", hits) end

    if balls >= G.TRIGGER then
        local bonus = save.bonus

        if bonus > 0 then
            save.bonus = 0

            tl:add("hopper", { balls = save.balls, bonus = 0 })
            tl:wait(E.PACE.beat)
        end

        G.drops(ctx, tl, round, balls + bonus)
    end

    return E.close(tl, round)
end
