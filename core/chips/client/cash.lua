casino = casino or {}

casino.cashTables = casino.cashTables or {}

local CASH = casino.cashTables

CASH.TICKET = "gg_cas_cash_ticket"

CASH.TICKET_REACH = 0.06

CASH.BANDS = {
    { parts = { { model = "xs_prop_arena_cash_pile_s", turn = 0.0 } } },
    { parts = { { model = "prop_anim_cash_pile_01", turn = 90.0 } } },
    { parts = { { model = "prop_anim_cash_pile_02", turn = 92.0 } } },
    { parts = { { model = "prop_anim_cash_pile_02", turn = 90.0 }, { model = "prop_anim_cash_pile_01", turn = 94.0 } } },
    { parts = { { model = "prop_anim_cash_pile_02", turn = 90.0 }, { model = "prop_anim_cash_pile_02", turn = 87.0 } } },
}

local REACH = 2.5

function CASH.lookAt(point)
    if not point or not casino.places then return nil end

    local best, near = nil, REACH

    for _, place in pairs(casino.places.each()) do
        if CASH.KINDS[place.kind] and place.x then
            local far = #(vector2(point.x, point.y) - vector2(place.x, place.y))

            if far < near then best, near = place, far end
        end
    end

    return best and CASH.at(best) and best or nil
end

function CASH.band(worth, most)
    local n = #CASH.BANDS

    worth, most = math.max(0, tonumber(worth) or 0), tonumber(most)

    if not most or most <= 0 then return 1 end

    for k = 1, n - 1 do
        if worth * n < most * k then return k end
    end

    return n
end

local function inGame(model)
    return IsModelInCdimage(joaat(model))
end

local reaches = {}

local function reachOf(parts)
    local most = 0.0

    for _, part in ipairs(parts) do
        if not reaches[part.model] then
            local low, high = GetModelDimensions(joaat(part.model))

            reaches[part.model] = math.sqrt(math.abs((high.x - low.x) * (high.y - low.y)) / math.pi)
        end

        most = math.max(most, reaches[part.model])
    end

    return most > 0.0 and most or CASH.TICKET_REACH
end

function CASH.shape(worth, most)
    for band = CASH.band(worth, most), 1, -1 do
        local parts, whole = CASH.BANDS[band].parts, true

        for _, part in ipairs(parts) do
            if not inGame(part.model) then whole = false break end
        end

        if whole then return { band = band, parts = parts, reach = reachOf(parts) } end
    end

    return { band = 0, parts = { { model = CASH.TICKET, turn = 0.0 } }, reach = CASH.TICKET_REACH }
end

function CASH.warm()
    if not CASH.lookAt(GetEntityCoords(PlayerPedId())) then return end

    RequestModel(joaat(CASH.TICKET))

    for _, band in ipairs(CASH.BANDS) do
        for _, part in ipairs(band.parts) do
            if inGame(part.model) then RequestModel(joaat(part.model)) end
        end
    end
end
