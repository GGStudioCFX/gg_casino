casino = casino or {}

local H = casino.hedge or {}

casino.hedge = H

H.PAIRS = { { "red", "black" }, { "odd", "even" }, { "low", "high" } }
H.TRIOS = { "dozen", "column" }
H.CARD_PAIRS = { { "player", "banker" } }

local function whole(n)
    return math.max(0, math.floor(tonumber(n) or 0))
end

local function sum(spots)
    local total = 0

    for _, amount in pairs(spots or {}) do total = total + whole(amount) end

    return total
end

function H.rouletteCancel(spots)
    local R = casino.roulette
    local byKind, trio = {}, {}

    for id, amount in pairs(spots or {}) do
        local spot = R and R.SPOTS and R.SPOTS[tonumber(id)]

        if spot then
            amount = whole(amount)
            byKind[spot.kind] = (byKind[spot.kind] or 0) + amount

            if spot.kind == "dozen" or spot.kind == "column" then
                trio[spot.kind] = trio[spot.kind] or {}
                trio[spot.kind][spot.id] = (trio[spot.kind][spot.id] or 0) + amount
            end
        end
    end

    local cancel = 0

    for _, pair in ipairs(H.PAIRS) do
        cancel = cancel + 2 * math.min(byKind[pair[1]] or 0, byKind[pair[2]] or 0)
    end

    for _, kind in ipairs(H.TRIOS) do
        local count, least = 0, math.huge

        for _, amount in pairs(trio[kind] or {}) do
            if amount > 0 then count, least = count + 1, math.min(least, amount) end
        end

        if count >= 3 then cancel = cancel + 3 * least end
    end

    return cancel
end

function H.cardsCancel(spots)
    local cancel = 0

    for _, pair in ipairs(H.CARD_PAIRS) do
        cancel = cancel + 2 * math.min(whole(spots and spots[pair[1]]), whole(spots and spots[pair[2]]))
    end

    return cancel
end

function H.roulette(spots, staked)
    staked = staked and whole(staked) or sum(spots)

    return math.max(0, staked - H.rouletteCancel(spots))
end

function H.cards(spots, staked)
    staked = staked and whole(staked) or sum(spots)

    return math.max(0, staked - H.cardsCancel(spots))
end
