casino = casino or {}

local R = casino.roulette or {}

casino.roulette = R

R.DOUBLE_ZERO = 37
R.SIDE = 0
R.FELT = 0.944

local Z = R.DOUBLE_ZERO

local RED = {
    [1] = true, [3] = true, [5] = true, [7] = true, [9] = true, [12] = true, [14] = true, [16] = true, [18] = true,
    [19] = true, [21] = true, [23] = true, [25] = true, [27] = true, [30] = true, [32] = true, [34] = true, [36] = true,
}

function R.label(n)
    return n == Z and "00" or tostring(n)
end

function R.colour(n)
    if n == 0 or n == Z then return "green" end

    return RED[n] and "red" or "black"
end

R.EXITS = {
    37, 27, 10, 25, 29, 12, 8, 19, 31, 18, 6, 21, 33, 16, 4, 23, 35, 14, 2,
    0, 28, 9, 26, 30, 11, 7, 20, 32, 17, 5, 22, 34, 15, 3, 24, 36, 13, 1,
}

R.EXIT_MS = {
    8667, 11167, 8667, 9333, 10333, 8500, 10833, 11333, 10833, 8333, 9167, 10833, 9333, 8500, 10500, 9167, 11333, 11000, 10833,
    9333, 10833, 10000, 8500, 10667, 9167, 10000, 9000, 8833, 9500, 10833, 12000, 8333, 10667, 9167, 11667, 11000, 10833, 9667,
}

local exitOf = {}

for index, n in ipairs(R.EXITS) do exitOf[n] = index end

function R.exitOf(n)
    return exitOf[n]
end

R.TIME = {
    bet       = 20000,
    strike    = 1200,
    strikeGap = 900,
    spinLeast = 5000,
    intro     = 8700,
    loop      = 2000,
    loops     = 2,
    collect   = 1500,
    pay       = 6000,
    settle    = 2500,
    next      = 1500,
}

function R.strikeAt(k)
    return R.TIME.strike + (k - 1) * R.TIME.strikeGap
end

function R.times(count, result)
    local t = R.TIME
    local spin = math.max(t.spinLeast, t.strike + count * t.strikeGap + 800)
    local exit = spin + t.intro + t.loop * t.loops
    local rest = exit + R.EXIT_MS[R.exitOf(result)]
    local pay = rest + t.pay

    return { spin = spin, exit = exit, rest = rest, collect = rest + t.collect, pay = pay, settle = pay + t.settle }
end

local LINES_X = { 111, 179, 248, 316.5, 386, 455.5, 525, 593.5, 663, 732, 800, 868, 938 }
local RIGHT_X, ZERO_X = 1010, 15
local LINES_Y = { 13.5, 140, 265, 390.5 }
local ZERO_SPLIT_Y = 200.5
local DOZEN_Y, OUTSIDE_Y = 435, 503
local OUTSIDE_X = { 111, 248, 386, 525, 663, 800, 938 }

local SNAP = 13

local function tx(u) return -0.2284 + ((u + 0.5) / 1024 - 0.0005) / 0.9919 * 1.1974 end
local function ty(v) return 0.234 - ((v + 0.5) / 512 - 0.0171) / 0.978 * 0.665 end
local function ux(x) return ((x + 0.2284) / 1.1974 * 0.9919 + 0.0005) * 1024 - 0.5 end
local function vy(y) return ((0.234 - y) / 0.665 * 0.978 + 0.0171) * 512 - 0.5 end

local function mid(a, b) return (a + b) * 0.5 end
local function colX(c) return mid(LINES_X[c], LINES_X[c + 1]) end
local function rowY(r) return mid(LINES_Y[r], LINES_Y[r + 1]) end

local function numberAt(c, r) return 3 * (c - 1) + (4 - r) end

R.PAYS = {
    straight = 29, split = 17, street = 11, trio = 11, corner = 8, basket = 6, line = 5,
    dozen = 2, column = 2, red = 1, black = 1, odd = 1, even = 1, low = 1, high = 1,
}

R.PLAIN_STRAIGHT = 35

R.EVEN_MONEY = { red = true, black = true, odd = true, even = true, low = true, high = true }

R.OFF = {}

function R.surrender()
    local tables = type(cfg) == "table" and type(cfg.settings) == "table" and cfg.settings.tables or nil

    return not (type(tables) == "table" and tables.roulette_surrender == false)
end

function R.halfOf(amount)
    return math.floor((tonumber(amount) or 0) / 2)
end

function R.plainAt(place)
    if type(place) ~= "table" then return false end

    local own = nil

    if type(place.data) == "table" then own = place.data.strike end
    if own == nil then own = place.strike end

    return own == false
end

function R.paysOf(kind, plain)
    if kind == "straight" and plain then return R.PLAIN_STRAIGHT end

    return R.PAYS[kind]
end

R.SPOTS = {}

local byKey = {}
local STREET, LINE, DOZEN, COLUMN, OUTSIDE_IDS = {}, {}, {}, {}, {}

local function keyOf(kind, numbers)
    local sorted = {}

    for index, n in ipairs(numbers) do sorted[index] = n end

    table.sort(sorted)

    return kind .. ":" .. table.concat(sorted, ",")
end

local function add(kind, numbers, u, v, spread)
    local spot = {
        id = #R.SPOTS + 1, kind = kind, numbers = numbers, has = {}, pays = R.PAYS[kind],
        x = tx(u), y = ty(v), u = u, v = v, spread = spread, even = R.EVEN_MONEY[kind] or nil,
    }

    for _, n in ipairs(numbers) do spot.has[n] = true end

    R.SPOTS[spot.id] = spot
    byKey[keyOf(kind, numbers)] = spot.id

    return spot.id
end

local ZERO_MID = mid(ZERO_X, LINES_X[1])

add("straight", { 0 }, ZERO_MID, mid(ZERO_SPLIT_Y, LINES_Y[4]), "y")

for n = 1, 36 do
    local c, r = (n - 1) // 3 + 1, 3 - (n - 1) % 3

    add("straight", { n }, colX(c), rowY(r), "y")
end

add("straight", { Z }, ZERO_MID, mid(LINES_Y[1], ZERO_SPLIT_Y), "y")

for r = 1, 3 do
    for c = 1, 11 do add("split", { numberAt(c, r), numberAt(c + 1, r) }, LINES_X[c + 1], rowY(r), "y") end
end

for c = 1, 12 do
    for r = 1, 2 do add("split", { numberAt(c, r), numberAt(c, r + 1) }, colX(c), LINES_Y[r + 1], "x") end
end

add("split", { 0, 1 }, LINES_X[1], rowY(3), "y")
add("split", { 0, 2 }, LINES_X[1], mid(ZERO_SPLIT_Y, LINES_Y[3]), "y")
add("split", { Z, 2 }, LINES_X[1], mid(LINES_Y[2], ZERO_SPLIT_Y), "y")
add("split", { Z, 3 }, LINES_X[1], rowY(1), "y")
add("split", { 0, Z }, ZERO_MID, ZERO_SPLIT_Y, "x")

for c = 1, 12 do STREET[c] = add("street", { numberAt(c, 3), numberAt(c, 2), numberAt(c, 1) }, colX(c), LINES_Y[4], "x") end

add("trio", { 0, 1, 2 }, LINES_X[1], LINES_Y[3], "x")
add("trio", { Z, 2, 3 }, LINES_X[1], LINES_Y[2], "x")
add("trio", { 0, Z, 2 }, LINES_X[1], ZERO_SPLIT_Y, "x")

for c = 1, 11 do
    for r = 1, 2 do
        add("corner", { numberAt(c, r), numberAt(c + 1, r), numberAt(c, r + 1), numberAt(c + 1, r + 1) }, LINES_X[c + 1], LINES_Y[r + 1], "x")
    end
end

local BASKET = add("basket", { 0, Z, 1, 2, 3 }, LINES_X[1], LINES_Y[4], "x")

R.SPOTS[BASKET].off = true
R.OFF[BASKET] = true

for c = 1, 11 do
    local numbers = {}

    for r = 1, 3 do
        numbers[#numbers + 1] = numberAt(c, r)
        numbers[#numbers + 1] = numberAt(c + 1, r)
    end

    LINE[c] = add("line", numbers, LINES_X[c + 1], LINES_Y[4], "x")
end

for k = 1, 3 do
    local numbers = {}

    for n = 12 * (k - 1) + 1, 12 * k do numbers[#numbers + 1] = n end

    DOZEN[k] = add("dozen", numbers, mid(LINES_X[4 * k - 3], LINES_X[4 * k + 1]), mid(LINES_Y[4], DOZEN_Y), "x")
end

for k = 1, 3 do
    local numbers = {}

    for c = 1, 12 do numbers[#numbers + 1] = numberAt(c, 4 - k) end

    COLUMN[k] = add("column", numbers, mid(LINES_X[13], RIGHT_X), rowY(4 - k), "y")
end

local OUTSIDE = {
    { kind = "low",   test = function(n) return n <= 18 end },
    { kind = "even",  test = function(n) return n % 2 == 0 end },
    { kind = "red",   test = function(n) return RED[n] == true end },
    { kind = "black", test = function(n) return not RED[n] end },
    { kind = "odd",   test = function(n) return n % 2 == 1 end },
    { kind = "high",  test = function(n) return n >= 19 end },
}

for index, box in ipairs(OUTSIDE) do
    local numbers = {}

    for n = 1, 36 do
        if box.test(n) then numbers[#numbers + 1] = n end
    end

    OUTSIDE_IDS[index] = add(box.kind, numbers, mid(OUTSIDE_X[index], OUTSIDE_X[index + 1]), mid(DOZEN_Y, OUTSIDE_Y), "x")
end

function R.find(kind, numbers)
    return byKey[keyOf(kind, numbers)]
end

function R.takes(spotId)
    local spot = R.SPOTS[spotId]

    return spot ~= nil and not spot.off
end

function R.cell(n)
    if n == 0 or n == Z then
        local top, bottom = n == Z and LINES_Y[1] or ZERO_SPLIT_Y, n == Z and ZERO_SPLIT_Y or LINES_Y[4]

        return tx(ZERO_MID), ty(mid(top, bottom)), tx(LINES_X[1]) - tx(ZERO_X), ty(top) - ty(bottom)
    end

    local c, r = (n - 1) // 3 + 1, 3 - (n - 1) % 3

    return tx(colX(c)), ty(rowY(r)), tx(LINES_X[c + 1]) - tx(LINES_X[c]), ty(LINES_Y[r]) - ty(LINES_Y[r + 1])
end

R.SIDE_SPOTS = { { 0.200, -0.490 }, { 0.460, -0.490 }, { 1.008, 0.115 }, { 0.520, 0.270 } }
R.SIDE_REACH = 0.045

R.LAYOUT_MID = { 0.37, -0.10 }
R.VIEWS = {
    { back = 0.85, up = 0.85, aim = 0.22, lean = 0.0, fov = 55.0, rack = "right", ring = { aim = 0.22, lean = -0.15 } },
    { back = 0.85, up = 0.85, aim = 0.22, lean = 0.0, fov = 55.0, rack = "left", ring = { aim = 0.22, lean = 0.17 } },
    { back = 0.85, up = 1.15, aim = 0.22, lean = -0.08, fov = 55.0, rack = "left", ring = { aim = 0.22, lean = -0.13 } },
    { back = 0.85, up = 0.85, aim = 0.22, lean = 0.0, fov = 55.0, rack = "right", ring = { aim = 0.22, lean = -0.12 } },
}

R.TOP = { aim = { 0.40, -0.20 }, back = 0.35, up = 1.09, fov = 45.0 }

R.SCREENS = {
    { -0.190, -0.415, h = 0.0, s = 0.80 },
    { 0.965, -0.400, h = 0.0, s = 0.80 },
    { 0.980, -0.410, h = 90.0, s = 0.76 },
}

local function nearest(lines, at)
    local best, gap = 1, math.huge

    for index, line in ipairs(lines) do
        if math.abs(at - line) < gap then best, gap = index, math.abs(at - line) end
    end

    return best, gap
end

local function within(lo, hi, at) return at >= lo and at <= hi end

local function zeros(v)
    if math.abs(v - ZERO_SPLIT_Y) <= SNAP then return R.find("split", { 0, Z }) end

    return v < ZERO_SPLIT_Y and Z + 1 or 1
end

local function zeroLine(v)
    if math.abs(v - LINES_Y[2]) <= SNAP then return R.find("trio", { Z, 2, 3 }) end
    if math.abs(v - LINES_Y[3]) <= SNAP then return R.find("trio", { 0, 1, 2 }) end
    if math.abs(v - ZERO_SPLIT_Y) <= SNAP then return R.find("trio", { 0, Z, 2 }) end
    if v < LINES_Y[2] then return R.find("split", { Z, 3 }) end
    if v < ZERO_SPLIT_Y then return R.find("split", { Z, 2 }) end
    if v < LINES_Y[3] then return R.find("split", { 0, 2 }) end

    return R.find("split", { 0, 1 })
end

local function numbers(u, v)
    local line, gapU = nearest(LINES_X, u)
    local onLine = gapU <= SNAP and line > 1 and line < #LINES_X
    local c = math.min(12, math.max(1, math.floor(nearest({ colX(1), colX(2), colX(3), colX(4), colX(5), colX(6),
        colX(7), colX(8), colX(9), colX(10), colX(11), colX(12) }, u))))

    if math.abs(v - LINES_Y[4]) <= SNAP then return onLine and LINE[line - 1] or STREET[c] end

    local r = nearest({ rowY(1), rowY(2), rowY(3) }, v)
    local row, gapV = nearest(LINES_Y, v)
    local onRow = gapV <= SNAP and row > 1 and row < #LINES_Y

    if onLine and onRow then
        return R.find("corner", { numberAt(line - 1, row - 1), numberAt(line, row - 1), numberAt(line - 1, row), numberAt(line, row) })
    end

    if onLine then return R.find("split", { numberAt(line - 1, r), numberAt(line, r) }) end
    if onRow then return R.find("split", { numberAt(c, row - 1), numberAt(c, row) }) end

    return numberAt(c, r) + 1
end

local function atLayout(u, v)
    if not within(ZERO_X, RIGHT_X, u) or not within(LINES_Y[1], OUTSIDE_Y, v) then return nil end

    if v > LINES_Y[4] + SNAP then
        if not within(LINES_X[1], LINES_X[13], u) then return nil end

        if v <= DOZEN_Y then return DOZEN[math.min(3, math.floor((u - LINES_X[1]) / ((LINES_X[13] - LINES_X[1]) / 3)) + 1)] end

        for index = 1, #OUTSIDE do
            if u <= OUTSIDE_X[index + 1] then return OUTSIDE_IDS[index] end
        end

        return nil
    end

    if u > LINES_X[13] + SNAP then
        if v > LINES_Y[4] then return nil end

        return COLUMN[4 - nearest({ rowY(1), rowY(2), rowY(3) }, v)]
    end

    if u < LINES_X[1] - SNAP then return v <= LINES_Y[4] and zeros(v) or nil end
    if math.abs(u - LINES_X[1]) <= SNAP then return zeroLine(v) end

    return numbers(u, v)
end

function R.classify(x, y, seat)
    local side = seat and R.SIDE_SPOTS[seat]

    if side and math.sqrt((x - side[1]) ^ 2 + (y - side[2]) ^ 2) <= R.SIDE_REACH then return R.SIDE end

    return atLayout(ux(x), vy(y))
end

R.GRID = {
    x = LINES_X, y = LINES_Y, right = RIGHT_X, zero = ZERO_X, split = ZERO_SPLIT_Y, dozen = DOZEN_Y, bottom = OUTSIDE_Y,
    outside = OUTSIDE_X, snap = SNAP,
}

local zoneList = nil

function R.zones()
    if zoneList then return zoneList end

    local us, vs = { ZERO_X, RIGHT_X }, { LINES_Y[1], OUTSIDE_Y }

    for _, x in ipairs(LINES_X) do us[#us + 1], us[#us + 2], us[#us + 3] = x - SNAP, x, x + SNAP end
    for c = 1, #LINES_X - 2 do us[#us + 1] = mid(colX(c), colX(c + 1)) end
    for k = 1, 2 do us[#us + 1] = LINES_X[1] + k * (LINES_X[13] - LINES_X[1]) / 3 end
    for _, x in ipairs(OUTSIDE_X) do us[#us + 1] = x end
    for _, y in ipairs(LINES_Y) do vs[#vs + 1], vs[#vs + 2], vs[#vs + 3] = y - SNAP, y, y + SNAP end
    for _, y in ipairs({ ZERO_SPLIT_Y - SNAP, ZERO_SPLIT_Y, ZERO_SPLIT_Y + SNAP, DOZEN_Y }) do vs[#vs + 1] = y end
    for r = 1, 2 do vs[#vs + 1] = mid(rowY(r), rowY(r + 1)) end

    local function sorted(list, lo, hi)
        local out, seen = {}, {}

        for _, a in ipairs(list) do
            a = math.max(lo, math.min(hi, a))

            if not seen[a] then seen[a], out[#out + 1] = true, a end
        end

        table.sort(out)

        return out
    end

    us, vs = sorted(us, ZERO_X, RIGHT_X), sorted(vs, LINES_Y[1], OUTSIDE_Y)

    local rows = {}

    for j = 1, #vs - 1 do
        local runs = {}

        for i = 1, #us - 1 do
            local spot = atLayout(mid(us[i], us[i + 1]), mid(vs[j], vs[j + 1]))
            local run = runs[#runs]

            if spot and run and run.spot == spot and run.u1 == us[i] then
                run.u1 = us[i + 1]
            elseif spot then
                runs[#runs + 1] = { u0 = us[i], u1 = us[i + 1], v0 = vs[j], v1 = vs[j + 1], spot = spot }
            end
        end

        rows[j] = runs
    end

    local out, open = {}, {}

    for j = 1, #rows do
        local still = {}

        for _, run in ipairs(rows[j]) do
            local key = ("%d|%s|%s"):format(run.spot, run.u0, run.u1)
            local above = open[key]

            if above and above.v1 == run.v0 then
                above.v1 = run.v1
                still[key] = above
            else
                out[#out + 1] = run
                still[key] = run
            end
        end

        open = still
    end

    zoneList = out

    return out
end

R.BOARD_FOCUS = { -0.10, 0.12 }
R.BOARD_VIEWS = {
    { ahead = 0.22, up = 0.82, lift = 9.5, fov = 61.5, turn = -13.0 },
    { ahead = 0.24, up = 0.58, lift = 16.5, fov = 60.5, turn = -17.0 },
    { ahead = 0.26, up = 0.56, lift = 21.0, fov = 64.0, turn = 22.0 },
    { ahead = 0.16, up = 0.72, lift = 13.5, fov = 63.0, turn = 12.0 },
}

R.STRIKE_COUNT = {
    { k = 1, weight = 25 },
    { k = 2, weight = 30 },
    { k = 3, weight = 25 },
    { k = 4, weight = 13 },
    { k = 5, weight = 7 },
}

R.STRIKE_MULT = {
    { m = 50,  weight = 380 },
    { m = 100, weight = 297 },
    { m = 200, weight = 193 },
    { m = 300, weight = 80 },
    { m = 500, weight = 50 },
}

local function int(next, lo, hi)
    return lo + math.floor(next() * (hi - lo + 1))
end

local function weighted(next, list)
    local total = 0

    for _, entry in ipairs(list) do total = total + entry.weight end

    local roll = int(next, 1, total)

    for _, entry in ipairs(list) do
        roll = roll - entry.weight

        if roll <= 0 then return entry end
    end
end

function R.draw(next, plain)
    if plain then return {}, int(next, 0, Z) end

    local count = weighted(next, R.STRIKE_COUNT).k
    local pool = {}

    for n = 0, Z do pool[#pool + 1] = n end

    local strikes = {}

    for i = 1, count do
        local j = int(next, i, #pool)

        pool[i], pool[j] = pool[j], pool[i]
        strikes[i] = { n = pool[i] }
    end

    for _, strike in ipairs(strikes) do strike.m = weighted(next, R.STRIKE_MULT).m end

    return strikes, int(next, 0, Z)
end

function R.struckOf(strikes)
    local out = {}

    for _, strike in ipairs(strikes or {}) do out[strike.n] = strike.m end

    return out
end

function R.payout(spotId, amount, result, struck, plain, half)
    local spot = R.SPOTS[spotId]

    if not spot then return 0 end

    if not spot.has[result] then
        if half and spot.even and (result == 0 or result == Z) then return R.halfOf(amount), true end

        return 0
    end

    local pays = R.paysOf(spot.kind, plain) or spot.pays

    if not plain and spot.kind == "straight" and struck and struck[result] then pays = struck[result] end

    return amount * (pays + 1)
end
