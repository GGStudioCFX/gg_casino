casino = casino or {}

casino.tableCover = casino.tableCover or {}

local TC = casino.tableCover

local holds = {}
local banks = {}

local function whole(value)
    local n = math.floor(tonumber(value) or 0)

    return n == n and math.max(0, n) or 0
end

local function free()
    return casino.chips ~= nil and casino.chips.free ~= nil and casino.chips.free() == true
end

local function unit()
    return math.max(1, math.floor(tonumber(casino.slips.chipValue()) or 1))
end

local function bankOf(place)
    if type(place) ~= "table" or free() then return nil end

    local O, BZ = casino.owners, casino.business
    local id = O and O.houseOf and O.houseOf(place)

    if id then
        local house = O.get and O.get(id)

        if not house then return nil end

        return "p" .. tostring(house.id), math.floor(tonumber(house.money) or 0), house, nil
    end

    local c = BZ and BZ.of and BZ.of(place)

    if not c or not c.work then return nil end

    local account = BZ.accountOf and BZ.accountOf(c)

    return "w" .. tostring(c.id), account and math.floor(tonumber(account.money) or 0) or 0, nil, c
end

local function heldBut(bank, placeId, seat)
    local sum = 0

    for id, seats in pairs(holds[bank] or {}) do
        for each, dollars in pairs(seats) do
            if id ~= placeId or each ~= seat then sum = sum + dollars end
        end
    end

    return sum
end

local function set(bank, placeId, seat, dollars)
    if banks[placeId] and banks[placeId] ~= bank then TC.release(placeId) end

    local tables = holds[bank] or {}
    local seats = tables[placeId] or {}

    holds[bank], tables[placeId] = tables, seats
    seats[seat] = dollars > 0 and dollars or nil
    banks[placeId] = bank

    if not next(seats) then
        tables[placeId], banks[placeId] = nil, nil

        if not next(tables) then holds[bank] = nil end
    end
end

function TC.covers(place)
    return bankOf(place) ~= nil
end

function TC.hold(place, seat, units, b)
    local bank, money, house, c = bankOf(place)

    if not bank then return nil end

    local source = type(b) == "table" and b.source or nil
    local identifier = source and functions.Identifier(source)

    local block = casino.owners.blockOwnPlay and casino.owners.blockOwnPlay()

    if block and identifier and house and casino.owners.roleOf(house.id, identifier) then return "owners_own_floor" end
    if block and source and c and casino.business.roleIn and casino.business.roleIn(source, c) then return "owners_own_floor" end

    local need = whole(units) * unit()
    local seats = holds[bank] and holds[bank][place.id]
    local had = seats and seats[seat] or 0

    local O = casino.owners
    local room = math.max(money, O and O.betBuffer and O.betBuffer() or 0)

    if need > had and room - heldBut(bank, place.id, seat) < need then return "business_short" end

    set(bank, place.id, seat, need)

    return nil
end

function TC.release(placeId, seat)
    local bank = banks[placeId]
    local seats = bank and holds[bank] and holds[bank][placeId]

    if not seats then return end

    if seat == nil then
        for each in pairs(seats) do seats[each] = nil end
    else
        seats[seat] = nil
    end

    if not next(seats) then
        holds[bank][placeId], banks[placeId] = nil, nil

        if not next(holds[bank]) then holds[bank] = nil end
    end
end

function TC.held(bank)
    if type(bank) == "number" then bank = "p" .. tostring(bank) end

    return heldBut(tostring(bank), nil, nil)
end

function TC.settle(place, identifier, source, stake, payout, change)
    stake, payout, change = whole(stake), whole(payout), whole(change)

    local _, money, house = bankOf(place)

    if not house or type(identifier) ~= "string" or (stake == 0 and payout == 0 and change == 0) then return payout, false, change end

    local O = casino.owners
    local value = unit()
    local can = stake * value + math.max(0, math.floor(money))
    local now = math.min(payout, math.floor(can / value))
    local changeNow = now == payout and math.min(change, can - now * value) or 0
    local owed = (payout - now) * value + change - changeNow

    O.settleTable(house.id, place, source, stake * value, payout * value + change, owed)

    if owed > 0 then O.owe(house, identifier, owed) end

    return now, true, changeNow
end

local function top(list, field)
    local most = 0

    for _, each in pairs(list or {}) do
        local value = field and type(each) == "table" and each[field] or each

        if type(value) == "number" and value > most then most = value end
    end

    return most
end

function TC.spinMost(placeId, amount)
    local TS = casino.tableSpin

    amount = whole(amount)

    if amount < 1 or not (TS and TS.RINGS and TS.linked and TS.linked(placeId)) then return 0 end

    local outer, jackpot = 0, 0

    for _, slot in ipairs(TS.RINGS.outer or {}) do
        if slot.jackpot then
            jackpot = math.floor((casino.meters.get(TS.METER) or 0) * math.min(1, amount / math.max(1, TS.FULL or 1)))
        else
            outer = math.max(outer, tonumber(slot.mult) or 0)
        end
    end

    return top(TS.RINGS.inner, "mult") * amount + math.max(outer * amount, jackpot)
end

local function handMost(rules)
    local V = casino.cards.variants
    local most = math.max(2, 1 + (tonumber(rules.blackjack) or 1.5))

    if rules.bonuses then most = math.max(most, 1 + top(V.SPANISH)) end
    if rules.free_double or rules.free_split then most = math.max(most, 2 * (tonumber(rules.split) or 3) + 1) end

    return most
end

local function spotMost(kind, spot, rules)
    local C = casino.cards
    local V = C.variants
    local BAC = C.baccarat or {}

    if V.family(kind) == "blackjack" then
        if spot == "main" or spot == "main2" then return handMost(rules) end
        if spot == "pairs" then return top(V.PAIRS) + 1 end
        if spot == "plus3" then return top(V.PLUS3) + 1 end
        if spot == "buster" then return top(V.BUSTER) + 1 end
    elseif V.family(kind) == "baccarat" then
        if spot == "player" or spot == "banker" then return 2 end
        if spot == "tie" then return (tonumber(rules.tie) or 8) + 1 end
        if spot == "pairs" then return (BAC.PAIRS or 11) + 1 end
        if spot == "dragon7" then return (V.DRAGON7 or 40) + 1 end
        if spot == "panda8" then return (V.PANDA8 or 25) + 1 end
        if spot == "banker_pair" then return (V.BANKER_PAIR or 11) + 1 end
        if spot == "dragon_player" or spot == "dragon_banker" then return top(V.DRAGON) + 1 end
    end

    return (casino.business and casino.business.TABLE_COVER or 100) + 1
end

local function emberMost(t, stake)
    local C = casino.cards
    local BJ = C.blackjack
    local fixed = 0

    for _, line in ipairs(BJ.EMBER or {}) do
        if type(line.pays) == "number" then fixed = math.max(fixed, line.pays) end
    end

    local meter = t.meter and casino.meters.get(t.meter) or 0
    local kind = casino.places.KINDS and casino.places.KINDS[t.kind]
    local others = math.max(0, ((kind and kind.seats) or 4) - 1)
    local envy = (BJ.EMBER_METER and BJ.EMBER_METER.envy or 50) * others

    return math.max(stake * (fixed + 1), stake + meter) + stake * envy + TC.spinMost(t.id, stake)
end

local function ridesSpin(t, spot)
    if spot ~= "tie" and spot ~= "pairs" then return false end
    if casino.cards.variants.family(t.kind) ~= "baccarat" then return false end

    return not (casino.cashTables and casino.cashTables.at(t.place))
end

function TC.cardsMost(t, spots, rules)
    local most = 0

    for spot, chips in pairs(spots) do
        chips = whole(chips)

        if chips > 0 then
            if spot == "ember" then
                most = most + emberMost(t, chips)
            else
                most = most + chips * spotMost(t.kind, spot, rules)

                if ridesSpin(t, spot) then most = most + TC.spinMost(t.id, chips) end
            end
        end
    end

    return math.ceil(most), math.max(handMost(rules), 3)
end

function TC.rouletteMost(place, spots)
    local R = casino.roulette
    local plain = R.plainAt(place)
    local strike = plain and 0 or top(R.STRIKE_MULT, "m")
    local onNumber, side = {}, 0

    for spot, chips in pairs(spots) do
        chips = whole(chips)

        if spot == R.SIDE then
            side = side + chips
        elseif chips > 0 then
            local def = R.SPOTS[spot]

            if def then
                local pays = R.paysOf(def.kind, plain) or def.pays

                if def.kind == "straight" and not plain then pays = math.max(pays, strike) end

                for n in pairs(def.has) do onNumber[n] = (onNumber[n] or 0) + chips * (pays + 1) end

                if def.even and R.surrender() then
                    local half = R.halfOf(chips)

                    onNumber[0] = (onNumber[0] or 0) + half
                    onNumber[R.DOUBLE_ZERO] = (onNumber[R.DOUBLE_ZERO] or 0) + half
                end
            end
        end
    end

    return top(onNumber) + (side > 0 and (side + TC.spinMost(place.id, side)) or 0)
end
