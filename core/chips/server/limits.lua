casino = casino or {}

casino.limits = casino.limits or {}

local L = casino.limits

local COUNT = {
    bought = [[
        UPDATE gg_studio_casino
        SET bought = IF(bought_day = ?, bought, 0) + ?, bought_day = ?
        WHERE identifier = ? AND (? = 0 OR IF(bought_day = ?, bought, 0) + ? <= ?)
    ]],
    cashed = [[
        UPDATE gg_studio_casino
        SET cashed = IF(cashed_day = ?, cashed, 0) + ?, cashed_day = ?
        WHERE identifier = ? AND (? = 0 OR IF(cashed_day = ?, cashed, 0) + ? <= ?)
    ]],
}

local UNDO = {
    bought = "UPDATE gg_studio_casino SET bought = GREATEST(0, bought - ?) WHERE identifier = ? AND bought_day = ?",
    cashed = "UPDATE gg_studio_casino SET cashed = GREATEST(0, cashed - ?) WHERE identifier = ? AND cashed_day = ?",
}

local LIMIT = { bought = "daily_buyin", cashed = "daily_cashout" }

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

local function civil(y, m, d)
    if m <= 2 then y = y - 1 end

    local era = y // 400
    local yoe = y - era * 400
    local doy = (153 * (m > 2 and m - 3 or m + 9) + 2) // 5 + d - 1
    local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy

    return era * 146097 + doe - 719468
end

function L.today(now)
    now = now or os.time()

    local H = casino.hours
    local zone = cfg.settings and cfg.settings.casino and cfg.settings.casino.time_zone
    local off = H and H.offsetOf(zone)

    if off then return (now + off * 60) // 86400 end

    local t = os.date("*t", now)

    return civil(t.year, t.month, t.day)
end

function L.limit(kind)
    return whole((cfg.settings.cage or {})[LIMIT[kind]])
end

function L.count(kind, identifier, dollars)
    local limit, day = L.limit(kind), L.today()
    local changed = MySQL.update.await(COUNT[kind], { day, dollars, day, identifier, limit, day, dollars, limit })

    return (tonumber(changed) or 0) > 0, day
end

function L.undo(kind, identifier, dollars, day)
    if not day then return end

    MySQL.update.await(UNDO[kind], { dollars, identifier, day })
end

function L.left(kind, row)
    local limit = L.limit(kind)

    if limit == 0 then return nil end

    local done = row and whole(row[kind .. "_day"]) == L.today() and whole(row[kind]) or 0

    return math.max(0, limit - done)
end
