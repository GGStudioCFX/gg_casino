casino = casino or {}

casino.starfall = casino.starfall or {}

local SF = casino.starfall

SF.ROWS = 16
SF.POCKETS = 17
SF.PITCH = 0.040
SF.TOP = 1.780
SF.PIN_R = 0.003
SF.BALL_R = 0.012
SF.PLANE = 0.020
SF.GATE = { x = 0.0, z = 1.845 }
SF.DIVIDER_TOP = 1.135
SF.DIVIDER_T = 0.003
SF.FLOOR = 1.075
SF.REST = 1.087
SF.WALL = 0.380

local CONTACT = SF.PIN_R + SF.BALL_R

SF.GRAVITY = 7.0
SF.TURBO_GRAVITY = 11.0
SF.HOLD = 0.050

SF.KEEP = { h = { 0.007, 0.012 }, d = { 0.003, 0.008 } }
SF.TURN = { h = { 0.010, 0.012 }, d = { 0.0003, 0.00075 }, grow = 0.25 }
SF.DROP = { h = { 0.007, 0.012 }, knock = { 1.115, 1.130 }, keep = { 0.25, 0.45 } }
SF.SETTLE = { h = { 0.004, 0.007 }, second = { 0.30, 0.40 }, rest = 0.001 }

SF.TAIL = 700
SF.CELEBRATE = { mega = 6000, epic = 10000 }

SF.BALL_GAP = 150
SF.BALL_MOST = 100
SF.DROP_EVERY = 250

SF.GOLD = 1 / 50

SF.RISKS = {
    LOW    = { 12, 6, 3, 1.6, 1.4, 1.2, 1, 0.8, 0.7 },
    MEDIUM = { 110, 33, 11, 5.5, 2.5, 1.2, 0.9, 0.6, 0.3 },
    HIGH   = { 1000, 120, 26, 9, 4, 1.3, 0.4, 0.2, 0.2 },
}

SF.ORDER = { "LOW", "MEDIUM", "HIGH" }
SF.DEFAULT = "MEDIUM"

function SF.riskOf(risk)
    risk = type(risk) == "string" and risk:upper() or nil

    return SF.RISKS[risk] and risk or SF.DEFAULT
end

function SF.multOf(risk, k)
    local pays = SF.RISKS[SF.riskOf(risk)]

    k = math.max(1, math.min(SF.POCKETS, math.floor(tonumber(k) or 9)))

    return pays[math.min(k, SF.POCKETS + 1 - k)]
end

function SF.mults(risk)
    local out = {}

    for k = 1, SF.POCKETS do out[k] = SF.multOf(risk, k) end

    return out
end

function SF.top(risk)
    return SF.RISKS[SF.riskOf(risk)][1]
end

function SF.rights(bits)
    bits = math.floor(tonumber(bits) or 0) & 0xFFFF

    local count = 0

    while bits ~= 0 do
        count = count + (bits & 1)
        bits = bits >> 1
    end

    return count
end

function SF.pocketOf(bits)
    return 1 + SF.rights(bits)
end

function SF.pocketX(k)
    return (k - 9) * SF.PITCH
end

function SF.pin(r, j)
    return (j - (r + 2) / 2) * SF.PITCH, SF.TOP - r * SF.PITCH
end

local function lcg(seed)
    seed = tonumber(seed) or 0

    if seed ~= seed or seed == math.huge or seed == -math.huge then seed = 0 end

    local state = math.floor(seed) % 2147483648

    return function(lo, hi)
        state = (state * 1103515245 + 12345) & 0x7fffffff

        return lo + (hi - lo) * (state / 2147483648)
    end
end

local function contact(px, pz, s, d)
    return px + s * d, pz + math.sqrt(CONTACT * CONTACT - d * d)
end

local function hop(x0, z0, x1, z1, h, g)
    local vz = math.sqrt(2 * g * h)
    local T = vz / g + math.sqrt(2 * (z0 + h - z1) / g)

    return T, (x1 - x0) / T, vz
end

function SF.path(bits, seed, turbo)
    bits = math.floor(tonumber(bits) or 0) & 0xFFFF

    local g = turbo and SF.TURBO_GRAVITY or SF.GRAVITY
    local rand = lcg(seed)
    local segs = {}
    local t = 0.0

    local function add(dur, x0, z0, vx, vz, kind, pin)
        segs[#segs + 1] = { t0 = t, t1 = t + dur, x0 = x0, z0 = z0, vx = vx, vz = vz, g = kind == "gate" and 0.0 or g, kind = kind, pin = pin }
        t = t + dur
    end

    local function side(r)
        return ((bits >> r) & 1) == 1 and 1 or -1
    end

    add(SF.HOLD, SF.GATE.x, SF.GATE.z, 0.0, 0.0, "gate", nil)

    local px, pz = SF.pin(0, 1)
    local s = side(0)
    local d = rand(SF.KEEP.d[1], SF.KEEP.d[2])
    local x, z = contact(px, pz, s, d)
    local T = math.sqrt(2 * (SF.GATE.z - z) / g)

    add(T, SF.GATE.x, SF.GATE.z, (x - SF.GATE.x) / T, 0.0, "fall", nil)

    local rights = 0

    for r = 0, SF.ROWS - 2 do
        local pin = { row = r, j = rights + 1, x = px, z = pz }
        local to = side(r + 1)
        local h, d1

        if to == s then
            h = rand(SF.KEEP.h[1], SF.KEEP.h[2])
            d1 = rand(SF.KEEP.d[1], SF.KEEP.d[2])
        else
            h = rand(SF.TURN.h[1], SF.TURN.h[2])
            d1 = rand(SF.TURN.d[1], SF.TURN.d[2] + SF.TURN.grow * d)
        end

        if s > 0 then rights = rights + 1 end

        local nx, nz = SF.pin(r + 1, rights + 1)
        local x1, z1 = contact(nx, nz, to, d1)
        local dur, vx, vz = hop(x, z, x1, z1, h, g)

        add(dur, x, z, vx, vz, "hop", pin)

        px, pz, s, d, x, z = nx, nz, to, d1, x1, z1
    end

    local last = { row = SF.ROWS - 1, j = rights + 1, x = px, z = pz }

    if s > 0 then rights = rights + 1 end

    local k = rights + 1
    local centre = SF.pocketX(k)
    local h = rand(SF.DROP.h[1], SF.DROP.h[2])
    local wallX = centre + s * (SF.PITCH / 2 - SF.DIVIDER_T / 2 - SF.BALL_R)
    local wallZ = rand(SF.DROP.knock[1], SF.DROP.knock[2])
    local dur, vx, vz = hop(x, z, wallX, wallZ, h, g)

    add(dur, x, z, vx, vz, "drop", last)

    local down = vz - g * dur
    local fall = (down + math.sqrt(down * down + 2 * g * (wallZ - SF.REST))) / g
    local back = -vx * rand(SF.DROP.keep[1], SF.DROP.keep[2])

    add(fall, wallX, wallZ, back, down, "knock", nil)

    local landX = wallX + back * fall
    local land = t

    local restX = centre + rand(-SF.SETTLE.rest, SF.SETTLE.rest)
    local h1 = rand(SF.SETTLE.h[1], SF.SETTLE.h[2])
    local h2 = h1 * rand(SF.SETTLE.second[1], SF.SETTLE.second[2])
    local midX = landX + (restX - landX) * 0.7

    for _, step in ipairs({ { h1, landX, midX }, { h2, midX, restX } }) do
        local up = math.sqrt(2 * g * step[1])
        local span = 2 * up / g

        add(span, step[2], SF.REST, (step[3] - step[2]) / span, up, "bounce", nil)
    end

    return { bits = bits, seed = seed, turbo = turbo == true, k = k, segs = segs, land = land, rest = t, x = restX }
end

function SF.at(path, ms, from)
    local t = (tonumber(ms) or 0) / 1000
    local segs = path.segs

    if t >= path.rest then
        return path.x, SF.PLANE, SF.REST, (path.x - SF.GATE.x) / SF.BALL_R, nil, #segs + 1
    end

    if t < 0 then t = 0 end

    local i = math.max(1, math.min(#segs, tonumber(from) or 1))

    if segs[i].t0 > t then i = 1 end

    while i < #segs and t >= segs[i].t1 do i = i + 1 end

    local seg = segs[i]
    local dt = t - seg.t0
    local x = seg.x0 + seg.vx * dt
    local z = seg.z0 + seg.vz * dt - 0.5 * seg.g * dt * dt

    return x, SF.PLANE, z, (x - SF.GATE.x) / SF.BALL_R, seg.pin, i
end

function SF.landMs(path)
    return math.floor(path.land * 1000 + 0.5)
end

function SF.restMs(path)
    return math.floor(path.rest * 1000 + 0.5)
end

function SF.tailOf(tier)
    return math.max(SF.TAIL, SF.CELEBRATE[tier] or 0)
end
