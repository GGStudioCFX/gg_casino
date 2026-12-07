casino = casino or {}

casino.podium = casino.podium or {}

local PD = casino.podium
local P = casino.places

PD.CAR_STAND = "vw_prop_vw_casino_podium_01a"
PD.CASH_STAND = "ch_prop_podium_casino_01a"

PD.CAR = "zentorno"
PD.PAINTS = {
    { id = "white",  label = "White",  paint = 111 },
    { id = "black",  label = "Black",  paint = 0 },
    { id = "silver", label = "Silver", paint = 4 },
    { id = "red",    label = "Red",    paint = 27 },
    { id = "gold",   label = "Gold",   paint = 37 },
    { id = "blue",   label = "Blue",   paint = 64 },
    { id = "purple", label = "Purple", paint = 145 },
    { id = "orange", label = "Orange", paint = 38 },
}
PD.PAINT = "white"

PD.PAINT_OF = {}

for _, paint in ipairs(PD.PAINTS) do PD.PAINT_OF[paint.id] = paint.paint end

PD.PLINTH = "gg_cas_prize_plinth_%02d"
PD.HEAP = "gg_cas_prize_heap"
PD.TXD = "gg_cas_prize"
PD.SIGN = "gg_cas_prize_sign_%02d"
PD.SLOTS = 4
PD.SIGN_PAGE = { 1024, 512 }
PD.SIDE = 1.50
PD.HIGH = 1.68

PD.SIZES = {
    { id = "small",  k = 1.00, plinth = "gg_cas_prize_plinth_%02d",    heap = "gg_cas_prize_heap" },
    { id = "medium", k = 1.20, plinth = "gg_cas_prize_m_plinth_%02d",  heap = "gg_cas_prize_m_heap" },
    { id = "large",  k = 1.44, plinth = "gg_cas_prize_l_plinth_%02d",  heap = "gg_cas_prize_l_heap" },
    { id = "huge",   k = 1.70, plinth = "gg_cas_prize_xl_plinth_%02d", heap = "gg_cas_prize_xl_heap" },
}
PD.SIZE = "small"
PD.SIZE_NEW = "large"
PD.SIZE_CAROUSEL = "large"

PD.SIZE_OF = {}

for _, size in ipairs(PD.SIZES) do PD.SIZE_OF[size.id] = size end

function PD.sizeOf(kind, size)
    if PD.SIZE_OF[size] then return size end

    return kind == "prize_podium" and PD.SIZE_CAROUSEL or PD.SIZE
end

P.KINDS.prize_podium = {
    model  = PD.CAR_STAND,
    models = { PD.CAR_STAND, PD.CASH_STAND },
    front  = 6.0,
}
P.KINDS.prize_cash = { model = PD.PLINTH:format(0), front = 2.0 }
P.KINDS.prize_car = { model = PD.CAR, front = 4.0 }

PD.KINDS = { prize_podium = true, prize_cash = true, prize_car = true }

PD.PRIZES = {
    { id = "cash",    label = "Cash",    stand = PD.CASH_STAND },
    { id = "vehicle", label = "Vehicle", stand = PD.CAR_STAND },
}
PD.PRIZE = "cash"

PD.STAND_OF = {}

for _, prize in ipairs(PD.PRIZES) do PD.STAND_OF[prize.id] = prize.stand end

PD.TOP = 0.252
PD.TURN = 6.0
PD.SPINS = { prize_podium = true, prize_cash = false, prize_car = false }

PD.SOURCES = { "wheel", "fixed" }
PD.SOURCE = "wheel"
PD.MOST = 999999999999
PD.REACH = 30.0

PD.LEDS = {
    { id = "purple", rgb = { 150, 60, 255 } },
    { id = "gold",   rgb = { 255, 176, 46 } },
    { id = "white",  rgb = { 255, 244, 228 } },
    { id = "red",    rgb = { 255, 40, 60 } },
    { id = "pink",   rgb = { 255, 70, 190 } },
    { id = "blue",   rgb = { 50, 110, 255 } },
    { id = "cyan",   rgb = { 40, 220, 255 } },
    { id = "green",  rgb = { 40, 230, 110 } },
}
PD.LED = "purple"

PD.LED_OF = {}

for _, led in ipairs(PD.LEDS) do PD.LED_OF[led.id] = led.rgb end

function PD.cleanCar(value)
    local car = type(value) == "string" and value:match("^%s*([%w_]+)%s*$") or nil

    return car and car:sub(1, 32):lower() or nil
end

function PD.cleanAmount(value)
    if type(value) == "string" then value = value:gsub("[^%d]", "") end

    local amount = tonumber(value)

    if not amount or amount ~= amount then return nil end

    return math.floor(math.max(0, math.min(PD.MOST, amount)))
end

function PD.clean(kind, grand)
    local out = {}

    if type(grand) ~= "table" or not PD.KINDS[kind] then return out end

    local carousel = kind == "prize_podium"

    if carousel and PD.STAND_OF[grand.prize] then out.prize = grand.prize end

    if carousel or kind == "prize_car" then
        if grand.car ~= nil then out.car = PD.cleanCar(tostring(grand.car)) or "" end
        if PD.PAINT_OF[grand.paint] then out.paint = grand.paint end
    end

    if carousel or kind == "prize_cash" then
        if grand.source == "wheel" or grand.source == "fixed" then out.source = grand.source end
        if grand.amount ~= nil then out.amount = PD.cleanAmount(grand.amount) or 0 end
        if PD.LED_OF[grand.led] then out.led = grand.led end
        if PD.SIZE_OF[grand.size] then out.size = grand.size end
    end

    if type(grand.spin) == "boolean" then out.spin = grand.spin end

    return out
end

function PD.topOf(wheel)
    local best, worth = nil, 0

    for _, segment in ipairs(type(wheel) == "table" and wheel.segments or {}) do
        local value = segment.kind ~= "respin" and tonumber(segment.worth) or 0

        if value > worth then best, worth = segment, value end
    end

    return best
end

function PD.wheelFor(place, list)
    local mine, mineD = nil, math.huge
    local near, nearD = nil, PD.REACH * PD.REACH

    for _, other in pairs(list or {}) do
        local biz = other.biz or (type(other.wheel) == "table" and other.wheel.biz)

        if other.kind == "prize_wheel" and type(other.wheel) == "table" and not biz then
            local dx, dy = (other.x or 0) - (place.x or 0), (other.y or 0) - (place.y or 0)
            local d = dx * dx + dy * dy

            if place.casino ~= nil and other.casino == place.casino and d < mineD then mine, mineD = other, d end
            if d < nearD and math.abs((other.z or 0) - (place.z or 0)) < 6.0 then near, nearD = other, d end
        end
    end

    return mine or near
end

function PD.textOf(place, list, how)
    if place.source == "fixed" then
        local amount = PD.cleanAmount(place.amount)

        return amount and amount > 0 and how.money(amount) or nil
    end

    local wheel = PD.wheelFor(place, list)
    local top = wheel and PD.topOf(wheel.wheel)

    if not top then return nil end

    local amount = tonumber(top.amount)

    if top.kind == "money" and amount then return how.money(amount) end
    if top.kind == "chips" and amount then return how.money(amount * (tonumber(how.unit) or 1)) end
    if top.kind == "vehicle" and top.model and how.carName then return how.carName(top.model) end

    local label = type(top.label) == "string" and top.label:match("^%s*(.-)%s*$") or ""

    return label ~= "" and label or nil
end

PD.LIGHT = { r = 3.2, z = 4.6, aim = 0.9, colour = { 255, 238, 205 }, reach = 9.0, power = 4.0, cone = 32.0, falloff = 6.0 }

PD.GLOW = {
    spot = { z = 2.0, colour = { 255, 236, 205 }, reach = 4.0, power = 2.5, cone = 30.0, falloff = 4.0 },
    floor = { z = 0.12, range = 2.0, power = 2.2 },
}

PD.CHEER = { sound = "Win_Car", delay = 900, range = 45, ms = 9000, near = 45.0, flare = 2.4, rate = 9.0, bursts = 3 }

PD.WALL_PAGE = { 2048, 1024 }

PD.WASH = {
    r = 4.3, z = 0.9,
    arc = { -60.0, -30.0, 0.0, 30.0, 60.0 },
    colour = { 255, 186, 84 }, range = 3.6, power = 14.0, pulse = 6.0, rate = 1.6, lag = 0.9,
    glow = { back = 4.2, high = 2.6, range = 4.5, power = 1.2 },
}

PD.STAND_IN = {
    case = "h4_prop_h4_glass_disp_01b", side = 0.688, plinth = 0.944,
    money = { "h4_prop_h4_cash_stack_02a", "ex_cash_pile_07", "bkr_prop_bkr_cashpile_04", "ex_cash_pile_004" },
    sign = { z = 0.50, w = 0.64, h = 0.20, out = 0.012 },
}
