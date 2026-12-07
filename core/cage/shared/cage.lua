casino = casino or {}

casino.cage = casino.cage or {}

local CG = casino.cage
local P = casino.places

P.KINDS.cage = {
    model  = "h4_prop_office_desk_01",
    models = { "h4_prop_office_desk_01" },
    front  = 1.6,
}

CG.RETIRED = { ch_chint01_reception_desk = true, vw_vwint01_reception_desk = true }

P.KINDS.kiosk = {
    model  = "prop_atm_01",
    models = { "prop_atm_01" },
    front  = 1.4,
}

P.KINDS.counting = {
    model  = "bkr_prop_fakeid_table",
    models = { "bkr_prop_fakeid_table" },
    front  = 1.4,
}

CG.REACH = 3.5

CG.NOTES = { 100, 50, 20, 10, 5, 1 }

CG.STEPS = { 100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000 }

CG.LAYOUT = {
    cage = {
        lift    = 0.0,
        top     = 0.80,
        stand   = { x = 0.0, y = -1.05 },
        cashier = { x = 0.0, y = 0.85, heading = 180.0 },
        mine    = -0.30,
        theirs  = 0.10,
        cash    = { x = -0.30 },
        card    = { x = -0.08 },
        chips   = { x = 0.16 },
        slips   = { x = 0.40, step = 0.035 },
        till    = { x = 0.70, y = 0.12 },
        tray    = { x = -0.62, y = 0.10 },
        display = { x = 0.0, y = -0.08, z = 0.10, w = 0.32, h = 0.18, tilt = 15.0 },
        buttons = { { u = 0.2, v = 0.88 }, { u = 0.8, v = 0.88 } },
        eye     = { x = 0.0, y = -0.98, z = 1.62 },
        aim     = { x = 0.0, y = -0.12, z = 0.80 },
        fov     = 50.0,
    },
    kiosk = {
        stand     = { x = 0.0, y = -0.70 },
        screen    = { x = 0.0, y = -0.21, z = 1.30, w = 0.30, h = 0.169, tilt = 20.0 },
        slot      = { x = 0.13, y = -0.27, z = 1.06 },
        dispenser = { x = 0.0, y = -0.28, z = 0.96 },
        buttons   = { { u = 0.27, v = 0.86 }, { u = 0.73, v = 0.86 } },
        eye       = { x = 0.0, y = -0.92, z = 1.62 },
        aim       = { x = 0.0, y = -0.22, z = 1.16 },
        fov       = 50.0,
    },
    counting = {
        top     = 0.80,
        stand   = { x = 0.0, y = -0.80 },
        mine    = -0.20,
        machine = { x = 0.08, y = 0.12, heading = 0.0 },
        bills   = {
            { model = "bkr_prop_money_unsorted_01", x = -0.32, y = -0.10, heading = 12.0 },
            { model = "bkr_prop_money_unsorted_01", x = -0.30, y = 0.12, heading = -20.0 },
            { model = "bkr_prop_money_wrapped_01",  x = 0.40, y = -0.18, heading = 90.0 },
            { model = "bkr_prop_money_wrapped_01",  x = 0.40, y = -0.18, heading = 90.0, z = 0.038 },
        },
    },
}

function CG.isWindow(kind)
    return CG.LAYOUT[kind] ~= nil
end

CG.TOP_RANGE = { 0.5, 2.0 }
CG.SEAT_RANGE = { 0.4, 1.0 }

function CG.layoutOf(place)
    local base = CG.LAYOUT[place.kind]
    local top = base and place.kind == "cage" and place.counter == true and tonumber(place.top) or nil

    if not top or top < CG.TOP_RANGE[1] or top > CG.TOP_RANGE[2] or top == base.top then return base end

    local d, out = top - base.top, {}

    for key, value in pairs(base) do out[key] = value end

    out.top = top
    out.eye = { x = base.eye.x, y = base.eye.y, z = base.eye.z + d }
    out.aim = { x = base.aim.x, y = base.aim.y, z = base.aim.z + d }

    return out
end

function CG.spot(place, x, y, z)
    local h = math.rad(place.h or place.heading or 0.0)

    return {
        x = place.x + math.cos(h) * x - math.sin(h) * y,
        y = place.y + math.sin(h) * x + math.cos(h) * y,
        z = (place.z or 0.0) + (z or 0.0),
    }
end

function CG.standOf(place)
    local stand = CG.LAYOUT[place.kind].stand

    return CG.spot(place, stand.x, stand.y, 1.0)
end

function CG.commas(value)
    local whole = math.max(0, math.floor(tonumber(value) or 0))

    return gg.util.formatNumber(whole, 0)
end

function CG.breakOf(bill)
    local out, left = {}, math.floor(tonumber(bill) or 0)

    for _, note in ipairs(CG.NOTES) do
        if note < bill then
            while left >= note do
                out[#out + 1] = note
                left = left - note
            end
        end
    end

    return left == 0 and out or {}
end

function CG.step(amount, dir, most)
    local steps, at = CG.STEPS, 1

    for i, value in ipairs(steps) do
        if value <= (amount or 0) then at = i end
    end

    local value = steps[math.max(1, math.min(#steps, at + (dir or 0)))]

    if most and most > 0 then value = math.min(value, most) end

    return math.max(1, value)
end
