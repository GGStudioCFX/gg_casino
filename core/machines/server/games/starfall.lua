casino = casino or {}

local E = casino.slotEngine
local SF = casino.starfall

E.BETS.starfall = E.BETS.starfall or { 10, 20, 50, 100, 200, 500, 1000 }

local G = {
    id = "starfall", cabinet = "fall", bets = E.BETS.starfall,
    add = { gap = SF.BALL_GAP, most = SF.BALL_MOST, every = SF.DROP_EVERY, stop = 25 },
}

E.games.starfall = G

G.HISTORY = 12
G.TOUCH = { low = "LOW", medium = "MEDIUM", high = "HIGH" }

G.tailOf = SF.tailOf

function G.setup()
end

local function sittingOf(session, keep)
    session = type(session) == "table" and session or {}

    local sf = session.sf

    if type(sf) ~= "table" then
        sf = { risk = SF.riskOf(type(keep) == "table" and keep.risk or nil), history = {} }
        session.sf = sf
    end

    sf.risk = SF.riskOf(sf.risk)
    sf.history = type(sf.history) == "table" and sf.history or {}

    return sf
end

local function tenths(x)
    return math.floor(x * 10 + 0.5)
end

function G.keep(session)
    return { risk = sittingOf(session).risk }
end

function G.touch(session, target)
    local risk = G.TOUCH[target]
    local sf = sittingOf(session)

    if not risk or sf.risk == risk then return false end

    sf.risk = risk

    return true
end

function G.landed(session, ball)
    local sf = sittingOf(session)

    table.insert(sf.history, 1, (tonumber(ball.mult) or 0) * (ball.gold == true and 2 or 1))

    for i = #sf.history, G.HISTORY + 1, -1 do sf.history[i] = nil end
end

function G.state(ctx)
    local sf = sittingOf(ctx.session, ctx.keep)
    local mults = {}

    for k, x in ipairs(SF.mults(sf.risk)) do mults[k] = tenths(x) end

    return { risk = sf.risk, mults = mults, top = SF.top(sf.risk), history = table.move(sf.history, 1, #sf.history, 1, {}) }
end

function G.ball(ctx, n)
    local sf = sittingOf(ctx.session, ctx.keep)
    local gold = ctx.next() < SF.GOLD
    local bits = 0

    for r = 0, SF.ROWS - 1 do
        if ctx.next() < 0.5 then bits = bits | (1 << r) end
    end

    local seed = math.floor(ctx.next() * 2147483648)

    local k = SF.pocketOf(bits)
    local x = SF.multOf(sf.risk, k)
    local amount = E.chips(ctx.bet * x * (gold and 2 or 1))
    local turbo = ctx.turbo == true

    return {
        n = n, k = k, bits = bits, seed = seed, gold = gold, mult = tenths(x), amount = amount,
        land = SF.landMs(SF.path(bits, seed, turbo)), turbo = turbo, tier = (E.tierOf(amount, ctx.bet)), risk = sf.risk,
    }
end

function G.play(ctx)
    local round, tl = E.round(ctx)
    local ball = G.ball(ctx, 1)

    tl:add("spin", { risk = ball.risk })
    tl:add("ball", {
        n = 1, k = ball.k, bits = ball.bits, seed = ball.seed, gold = ball.gold, mult = ball.mult,
        amount = ball.amount, land = ball.land, turbo = ball.turbo, tier = ball.tier,
    })
    tl:wait(ball.land)
    tl:add("land", { n = 1, k = ball.k, amount = ball.amount, mult = ball.mult, gold = ball.gold, tier = ball.tier })

    E.pay(round, ball.amount, "base")

    tl:wait(SF.tailOf(ball.tier))
    tl:add("end")

    round.tier = ball.tier
    round.balls = 1
    round.timeline, round.dur, round.skipFrom = tl.list, tl.now, tl.now

    return round
end
