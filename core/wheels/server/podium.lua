casino = casino or {}

local PD = casino.podium
local P = casino.places
local B = casino.builder

local function casinoOf(data)
    local _, byId = B.casinos()
    local c = data.casino ~= nil and byId[tostring(data.casino)] or nil

    return c, c and B.SHIPPED_BY_ID[c.id] or nil
end

local function common(kind, data, c, shipped)
    local out = {
        spin    = PD.SPINS[kind] == true,
        screens = shipped and shipped.screens or nil,
        wall    = shipped and shipped.screens and shipped.wall == "name" and c.name or nil,
    }

    if type(data.spin) == "boolean" then out.spin = data.spin end

    if data.lights == false then out.lights = false end

    return out
end

local function wheelOf(place)
    local list = {}

    for _, other in pairs(P.all()) do
        if other.kind == "prize_wheel" and type(other.data) == "table" and other.data.wheel ~= nil and (other.bucket or 0) == (place.bucket or 0) then
            local id = other.data.casino
            list[#list + 1] = { kind = "prize_wheel", x = other.x, y = other.y, z = other.z, casino = id ~= nil and tostring(id) or nil, wheel = other.data }
        end
    end

    local data = type(place.data) == "table" and place.data or {}
    local found = PD.wheelFor({ x = place.x, y = place.y, z = place.z, casino = data.casino ~= nil and tostring(data.casino) or nil }, list)

    return found and casino.wheels.get(found.wheel.wheel) or nil
end

local function carsOf(wheel)
    local cars = {}

    for index, segment in ipairs(type(wheel.segments) == "table" and wheel.segments or {}) do
        local prize = segment.prize

        if type(prize) == "table" and prize.kind == "vehicle" and (tonumber(segment.weight) or 0) > 0
            and not (casino.wheels.outOf and casino.wheels.outOf(wheel, index)) then
            cars[#cars + 1] = { model = PD.cleanCar(prize.model), worth = casino.odds.worth(prize) }
        end
    end

    table.sort(cars, function(a, b) return a.worth > b.worth end)
    return cars
end

local function carOf(out, data, c, place)
    local paint = PD.PAINT_OF[data.paint] and data.paint or (c and PD.PAINT_OF[c.paint] and c.paint) or PD.PAINT
    local wanted = PD.cleanCar(data.car) or (c and PD.cleanCar(c.car)) or PD.CAR
    local wheel = place and wheelOf(place)

    out.car = wanted

    if wheel then
        local cars = carsOf(wheel)
        local pick = cars[1] and cars[1].model or nil

        for _, car in ipairs(cars) do
            if car.model == wanted then pick = wanted break end
        end

        out.car = pick
    end

    out.paint = PD.PAINT_OF[paint]
    out.paintId = paint
end

local function moneyOf(out, data, kind)
    local led = PD.LED_OF[data.led] and data.led or PD.LED

    out.source = data.source == "fixed" and "fixed" or PD.SOURCE
    out.amount = PD.cleanAmount(data.amount)
    out.led = PD.LED_OF[led]
    out.ledId = led
    out.size = PD.sizeOf(kind, data.size)
end

local function dataOf(place)
    return type(place.data) == "table" and place.data or {}
end

P.hooks.prize_podium = P.hooks.prize_podium or {}
P.hooks.prize_cash = P.hooks.prize_cash or {}
P.hooks.prize_car = P.hooks.prize_car or {}

P.hooks.prize_podium.public = function(place)
    local data = dataOf(place)
    local c, shipped = casinoOf(data)
    local prize = PD.STAND_OF[data.prize] and data.prize or (c and PD.STAND_OF[c.prize] and c.prize) or nil
    local out = common("prize_podium", data, c, shipped)

    out.model = prize and PD.STAND_OF[prize] or nil
    out.prize = prize or (place.model == PD.CASH_STAND and "cash" or "vehicle")

    carOf(out, data, c, place)
    moneyOf(out, data, "prize_podium")

    if out.prize == "vehicle" and not out.car then
        out.prize, out.model = "cash", PD.STAND_OF.cash
        out.car = PD.CAR
    end

    return out
end

P.hooks.prize_cash.public = function(place)
    local data = dataOf(place)
    local c, shipped = casinoOf(data)
    local out = common("prize_cash", data, c, shipped)

    moneyOf(out, data, "prize_cash")

    return out
end

P.hooks.prize_car.public = function(place)
    local data = dataOf(place)
    local c, shipped = casinoOf(data)
    local out = common("prize_car", data, c, shipped)

    carOf(out, data, c, place)

    out.car = out.car or PD.cleanCar(data.car) or (c and PD.cleanCar(c.car)) or PD.CAR
    out.model = out.car

    return out
end

function PD.resend(wheel)
    local id = type(wheel) == "table" and wheel.id ~= nil and tostring(wheel.id) or nil

    for _, place in pairs(P.all()) do
        if PD.KINDS[place.kind] then
            local follows = id == nil

            if not follows then
                local own = wheelOf(place)

                follows = own ~= nil and tostring(own.id) == id
            end

            if follows then P.send(place) end
        end
    end
end

P.watch(function(place)
    if type(place) == "table" and place.kind == "prize_wheel" then PD.resend() end
end)

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == B.PATH then
            for _, place in pairs(P.all()) do
                if PD.KINDS[place.kind] then P.send(place) end
            end

            return
        end
    end
end)
