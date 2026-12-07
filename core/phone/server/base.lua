casino = casino or {}

local O = casino.originals

local P = {}
casino.phone = P

P.APP = "gg_casino"

P.MIN_BET = 10

P.TOP = 500

P.GAMES = {
    crash     = { id = "phone_crash",     top = P.TOP },
    mines     = { id = "phone_mines",     top = P.TOP },
    towers    = { id = "phone_towers",    top = P.TOP },
    crosswalk = { id = "phone_crosswalk", top = P.TOP },
    balloon   = { id = "phone_balloon",   top = P.TOP },
    hilo      = { id = "phone_hilo",      top = math.min(P.TOP, O.HILO_TOP) },
    dice      = { id = "phone_dice",      top = nil },
    limbo     = { id = "phone_limbo",     top = P.TOP },
    plinko    = { id = "phone_plinko",    top = P.TOP },
    keno      = { id = "phone_keno",      top = P.TOP },
    wheel     = { id = "phone_wheel",     top = P.TOP },
    flip      = { id = "phone_flip",      top = P.TOP },
    diamonds  = { id = "phone_diamonds",  top = P.TOP },
    blackjack = { id = "phone_blackjack", top = nil },
    roulette  = { id = "phone_roulette",  top = nil },
}

P.MINE_COUNTS = { 3, 5, 8, 12 }

P.ACT = {}
P.SHEETS = {}
P.VIEWS = {}

function P.on(action, group, run)
    P.ACT[action] = { group = group, run = run }
end

function P.push(source, action, data)
    TriggerClientEvent("gg_casino:phone:push", source, action, data)
end

local function phone()
    return cfg.settings.phone or {}
end

function P.enabled()
    return phone().enabled ~= false
end

function P.edge()
    local percent = tonumber(phone().house_edge)

    if not percent then return O.EDGE end

    return math.max(1, math.min(10, percent)) / 100
end

function P.maxBet()
    return math.max(P.MIN_BET, math.floor(tonumber(phone().max_bet) or 250))
end

function P.duelCut()
    local percent = math.floor(tonumber(phone().duel_cut) or 3)

    return math.max(0, math.min(10, percent))
end

function P.highRoller()
    return math.max(P.MIN_BET, math.floor(tonumber(phone().high_roller) or 100))
end

function P.whole(value, least, most)
    if type(value) ~= "number" or value ~= value or value % 1 ~= 0 then return nil end
    if value < least or value > most then return nil end

    return math.floor(value)
end

function P.hundredth(value, least, most)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then return nil end
    if value < least or value > most then return nil end

    local steps = value * 100

    if math.abs(steps - math.floor(steps + 0.5)) > 1e-6 then return nil end

    return math.floor(steps + 0.5) / 100
end

function P.stake(value)
    return P.whole(value, P.MIN_BET, P.maxBet())
end

function P.oneOf(value, list)
    for _, entry in ipairs(list) do
        if entry == value then return entry end
    end

    return nil
end

function P.no(why)
    return { ok = false, why = why, text = lang:get(why) }
end

local BURST, REFILL_MS = 12, 100

local buckets, gaps, busy = {}, {}, {}

function P.allow(source)
    local now = GetGameTimer()
    local bucket = buckets[source]

    if not bucket then
        bucket = { left = BURST, at = now }
        buckets[source] = bucket
    end

    bucket.left = math.min(BURST, bucket.left + (now - bucket.at) / REFILL_MS)
    bucket.at = now

    if bucket.left < 1 then return false end

    bucket.left = bucket.left - 1

    return true
end

function P.gap(source, kind, ms)
    local now = GetGameTimer()
    local mine = gaps[source]

    if not mine then
        mine = {}
        gaps[source] = mine
    end

    if mine[kind] and now - mine[kind] < ms then return false end

    mine[kind] = now

    return true
end

function P.hold(source, group)
    local mine = busy[source]

    if not mine then
        mine = {}
        busy[source] = mine
    end

    if mine[group] then return false end

    mine[group] = true

    return true
end

function P.release(source, group)
    local mine = busy[source]

    if not mine then return end

    mine[group] = nil

    if next(mine) == nil then busy[source] = nil end
end

function P.busy(source)
    return busy[source] ~= nil
end

function P.forget(source)
    buckets[source], gaps[source], busy[source] = nil, nil, nil
end
