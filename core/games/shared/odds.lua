casino = casino or {}

casino.odds = casino.odds or {}

local function chipValue()
    local s = cfg and cfg.settings and cfg.settings.cage

    return math.max(1, tonumber(s and s.chip_value) or 1)
end

local worth

local function boxWorth(box)
    local total, sum = 0, 0

    for _, entry in ipairs(box or {}) do
        local weight = math.max(0, math.floor(tonumber(entry.weight) or 0))

        total = total + weight
        sum = sum + weight * worth(entry.prize)
    end

    return total > 0 and sum / total or 0
end

worth = function(prize)
    if type(prize) ~= "table" then return 0 end

    if prize.worth ~= nil then return math.max(0, tonumber(prize.worth) or 0) end
    if prize.kind == "chips" or prize.kind == nil then return math.max(0, tonumber(prize.amount) or 0) end
    if prize.kind == "money" then return math.max(0, tonumber(prize.amount) or 0) / chipValue() end
    if prize.kind == "mystery" then return boxWorth(prize.box) end

    return 0
end

casino.odds.worth = worth

casino.odds.BOOST = {
    { mult = 2,  weight = 60 },
    { mult = 3,  weight = 25 },
    { mult = 5,  weight = 12 },
    { mult = 10, weight = 3 },
}

local function boostMean()
    local total, sum = 0, 0

    for _, row in ipairs(casino.odds.BOOST) do
        total = total + row.weight
        sum = sum + row.weight * row.mult
    end

    return sum / total
end

function casino.odds.boostable(segment)
    local prize = type(segment) == "table" and segment.prize or nil

    return type(prize) == "table" and (prize.kind == "chips" or prize.kind == "money") and (tonumber(prize.amount) or 0) > 0
end

function casino.odds.wheel(segments, price, boost)
    local total = 0

    for _, segment in ipairs(segments or {}) do
        total = total + math.max(0, math.floor(tonumber(segment.weight) or 0))
    end

    local rows = {}
    local expected = 0
    local again = 0

    for index, segment in ipairs(segments or {}) do
        local weight = math.max(0, math.floor(tonumber(segment.weight) or 0))
        local chance = total > 0 and weight / total or 0
        local respin = type(segment.prize) == "table" and segment.prize.kind == "respin"
        local value = respin and 0 or worth(segment.prize)

        rows[index] = { index = index, label = segment.label, chance = chance, worth = value, respin = respin or nil }
        expected = expected + chance * value

        if respin then again = again + chance end
    end

    local boosted = nil

    if boost then
        local count, base = 0, 0

        for index, segment in ipairs(segments or {}) do
            if casino.odds.boostable(segment) and rows[index].chance > 0 then
                count = count + 1
                base = base + rows[index].chance * rows[index].worth
                rows[index].boost = true
            end
        end

        if count > 0 then
            local extra = base * (boostMean() - 1) / count

            expected = expected + extra
            boosted = { count = count, mean = boostMean(), extra = extra }
        end
    end

    if again > 0 and again < 1 then expected = expected / (1 - again) end

    price = math.max(0, tonumber(price) or 0)

    return {
        total    = total,
        rows     = rows,
        expected = expected,
        ret      = price > 0 and expected / price or 0,
        boost    = boosted,
    }
end

function casino.odds.check(segments, price, rules, boost)
    rules = rules or {}

    if type(segments) ~= "table" or #segments == 0 then return false, "wheel_no_segments" end

    if rules.least and #segments < rules.least then return false, "wheel_too_few" end
    if rules.most and #segments > rules.most then return false, "wheel_too_many" end

    for _, segment in ipairs(segments) do
        local weight = tonumber(segment.weight)

        if not weight or weight < 1 or weight ~= math.floor(weight) then return false, "wheel_bad_weight" end
    end

    if not tonumber(price) or tonumber(price) < (rules.leastPrice or 1) then return false, "wheel_bad_price" end

    local odds = casino.odds.wheel(segments, price, boost)

    if rules.minReturn and odds.ret < rules.minReturn then return false, "wheel_return_low" end
    if rules.maxReturn and odds.ret > rules.maxReturn then return false, "wheel_return_high" end

    return true
end

function casino.odds.oneIn(chance)
    if not chance or chance <= 0 then return nil end

    return math.max(1, math.floor(1 / chance + 0.5))
end
