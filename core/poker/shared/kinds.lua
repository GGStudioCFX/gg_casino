casino = casino or {}

casino.poker = casino.poker or {}

local PK = casino.poker

PK.KINDS = {
    holdem = { game = "holdem" },
}

function PK.isPoker(kind)
    return PK.KINDS[kind] ~= nil
end

PK.CHAIRS = {
    vw_prop_casino_3cardpoker_01 = 4,
    vw_prop_casino_3cardpoker_01b = 4,
    gg_cas_table_poker8 = 8,
}

function PK.seatsOf(place)
    local kinds = casino.places and casino.places.KINDS
    local def = place and kinds and kinds[place.kind]
    local seats, chairs = def and def.seats, place and PK.CHAIRS[place.model]

    if seats and chairs then return math.min(seats, chairs) end

    return seats or chairs or 4
end
