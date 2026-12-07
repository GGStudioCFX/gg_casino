casino = casino or {}

casino.cashTables = casino.cashTables or {}

local CASH = casino.cashTables

CASH.KINDS = {}

for _, kind in ipairs({
    "blackjack",
    "roulette",
    "holdem",
    "baccarat",
}) do
    CASH.KINDS[kind] = true
end

function CASH.default()
    local tables = cfg and cfg.settings and cfg.settings.tables

    return tables ~= nil and tables.money == "cash"
end

function CASH.playerPlaced(place)
    if type(place) ~= "table" then return false end
    if type(place.data) == "table" and tonumber(place.data.house) then return true end

    return tonumber(place.house) ~= nil or (type(place.owner) == "string" and place.owner ~= "")
end

function CASH.own(place)
    if type(place) ~= "table" then return nil end

    if CASH.playerPlaced(place) then return true end

    local own = nil

    if type(place.data) == "table" then own = place.data.cash end
    if own == nil then own = place.cash end
    if own == nil then return nil end

    return own == true
end

function CASH.at(place)
    if type(place) ~= "table" or not CASH.KINDS[place.kind] then return false end

    local own = CASH.own(place)

    if own ~= nil then return own end

    return CASH.default()
end

local ROUND = { 1, 5, 10, 25, 50, 100, 250, 500 }
local SHARES = { 0.01, 0.02, 0.1, 0.2 }
local FEWEST, MOST = 5, 6

local function roundNumbers(upTo)
    local out, scale = {}, 1

    while true do
        for _, n in ipairs(ROUND) do
            local value = n * scale

            if value > upTo then return out end

            out[#out + 1] = value
        end

        scale = scale * 1000
    end
end

local function nearest(list, n)
    local best, gap = nil, nil

    for _, value in ipairs(list) do
        local d = math.abs(math.log(value) - math.log(n))

        if not gap or d < gap then best, gap = value, d end
    end

    return best
end

function CASH.amounts(least, most)
    least = math.max(1, math.floor(tonumber(least) or 1))
    most = math.max(least, math.floor(tonumber(most) or least))

    local list = roundNumbers(most)
    local have, out = {}, {}

    local function add(value)
        if value and value >= least and value <= most and not have[value] then have[value], out[#out + 1] = true, value end
    end

    add(least)

    for _, share in ipairs(SHARES) do add(nearest(list, most * share)) end

    add(most)
    table.sort(out)

    while #out < MOST do
        local pick, wide = nil, #out < FEWEST and 1.0 or 3.0

        for index = 1, #out - 1 do
            local low, high = out[index], out[index + 1]

            for _, value in ipairs(list) do
                if value > low and value < high and not have[value] then
                    local split = math.min(value / low, high / value)

                    if split > wide then pick, wide = value, split end
                end
            end
        end

        if not pick then break end

        add(pick)
        table.sort(out)
    end

    while #out > MOST do table.remove(out, #out - 1) end

    return out
end

local STEPS = { 1, 2, 2.5, 5 }

function CASH.steps(least, most)
    least = math.max(1, math.floor(tonumber(least) or 1))
    most = math.max(least, math.floor(tonumber(most) or least))

    local out, have = { least }, { [least] = true }
    local scale = 1

    while scale <= most do
        for _, n in ipairs(STEPS) do
            local value = n * scale

            if value > least and value < most and value == math.floor(value) and not have[value] then
                have[value], out[#out + 1] = true, math.floor(value)
            end
        end

        scale = scale * 10
    end

    if not have[most] then out[#out + 1] = most end

    table.sort(out)

    return out
end

local NUDGE = { 1, 2, 5 }

local function nudgeSeries(upTo)
    local out, scale = {}, 1

    while scale <= math.max(1, upTo) * 10 do
        for _, n in ipairs(NUDGE) do out[#out + 1] = n * scale end

        scale = scale * 10
    end

    return out
end

function CASH.nudges(least, most)
    least = math.max(1, math.floor(tonumber(least) or 1))
    most = math.max(least, math.floor(tonumber(most) or least))

    local list = nudgeSeries(most)

    local function after(value)
        for _, n in ipairs(list) do
            if n > value then return n end
        end

        return value * 10
    end

    local small = 1

    for _, n in ipairs(list) do
        if n <= least / 10 then small = n end
    end

    local mid = nearest(list, math.max(1, most / 50))

    if mid <= small then mid = after(small) end

    local big = nearest(list, math.max(1, most / 10))

    if big <= mid then big = after(mid) end

    local span, out = most - least, { small }

    if mid <= span then out[#out + 1] = mid end
    if big <= span then out[#out + 1] = big end

    return out
end
