casino = casino or {}

casino.machines = casino.machines or {}

local MS = casino.machines

MS.FOOT = {
    crest  = { l = -0.347, r = 0.347, back = 0.327, front = 0.995, h = 2.455 },
    vault  = { l = -0.350, r = 0.350, back = 0.315, front = 0.995, h = 2.555 },
    drop   = { l = -0.348, r = 0.348, back = 0.325, front = 0.995, h = 3.245 },
    f7     = { l = -0.308, r = 0.311, back = 0.311, front = 0.995, h = 2.405 },
    s3k    = { l = -0.302, r = 0.336, back = 0.500, front = 0.990, h = 2.222 },
    fall   = { l = -0.425, r = 0.425, back = 0.305, front = 0.995, h = 2.397 },
    halo   = { l = -0.350, r = 0.432, back = 0.325, front = 0.995, h = 2.509 },
    twin   = { l = -0.350, r = 0.432, back = 0.240, front = 0.995, h = 2.315 },
    pillar = { l = -0.472, r = 0.472, back = 0.215, front = 0.995, h = 2.745 },
    grand  = { l = -0.578, r = 0.578, back = 0.310, front = 0.995, h = 2.985 },
    gta    = { l = -0.330, r = 0.381, back = 0.259, front = 1.122, h = 2.492 },
}

MS.FOOT_TOUCH = 0.01

MS.POD_TOUCH = 0.012

function MS.touchOf(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return MS.FOOT_TOUCH end

    local bank = tonumber(a.bank)

    if bank and a.pod == true and b.pod == true and tonumber(b.bank) == bank then return MS.POD_TOUCH end

    return MS.FOOT_TOUCH
end

function MS.footKey(kind, data, model)
    if not (MS.GAMES and MS.GAMES[kind]) then return nil end

    local look = MS.lookOf(kind, data, model)

    return MS.FOOT[look.family] and look.family or nil
end

function MS.footOf(kind, data, model)
    local key = MS.footKey(kind, data, model)

    return key and MS.FOOT[key] or nil, key
end

local function axes(heading)
    local h = math.rad(tonumber(heading) or 0.0)
    local c, s = math.cos(h), math.sin(h)

    return c, s, -s, c
end

function MS.backPoint(at, foot)
    local _, _, bx, by = axes(at.heading or at.h)

    return { x = at.x + bx * foot.back, y = at.y + by * foot.back }
end

function MS.originFrom(spot, heading, foot)
    local _, _, bx, by = axes(heading)

    return { x = spot.x - bx * foot.back, y = spot.y - by * foot.back }
end

function MS.footCorners(at, foot)
    local rx, ry, bx, by = axes(at.heading or at.h)
    local out = {}

    for _, c in ipairs({ { foot.l, -foot.front }, { foot.r, -foot.front }, { foot.r, foot.back }, { foot.l, foot.back } }) do
        out[#out + 1] = { x = at.x + rx * c[1] + bx * c[2], y = at.y + ry * c[1] + by * c[2] }
    end

    return out
end

local function project(corners, ax, ay)
    local lo, hi = math.huge, -math.huge

    for _, c in ipairs(corners) do
        local d = c.x * ax + c.y * ay

        if d < lo then lo = d end
        if d > hi then hi = d end
    end

    return lo, hi
end

function MS.footOverlap(a, b)
    local least = math.huge

    for _, box in ipairs({ a, b }) do
        for i = 1, 2 do
            local p, q = box[i], box[i + 1]
            local ax, ay = q.x - p.x, q.y - p.y
            local len = math.sqrt(ax * ax + ay * ay)

            if len > 1e-6 then
                ax, ay = ax / len, ay / len

                local alo, ahi = project(a, ax, ay)
                local blo, bhi = project(b, ax, ay)
                local depth = math.min(ahi, bhi) - math.max(alo, blo)

                if depth <= 0 then return 0.0 end
                if depth < least then least = depth end
            end
        end
    end

    return least
end

function MS.swapAt(place, from, to)
    local heading = place.heading or place.h or 0.0
    local spot = MS.backPoint(place, from)
    local kept = type(place.data) == "table" and type(place.data.spot) == "table" and place.data.spot or nil

    if kept and tonumber(kept.x) and tonumber(kept.y) then
        local dx, dy = kept.x - spot.x, kept.y - spot.y

        if dx * dx + dy * dy <= 0.003 * 0.003 then spot = { x = kept.x, y = kept.y } end
    end

    local origin = MS.originFrom(spot, heading, to)
    local m = 10 ^ 4

    return {
        x = origin.x, y = origin.y, z = place.z, heading = heading,
        spot = { x = math.floor(spot.x * m + 0.5) / m, y = math.floor(spot.y * m + 0.5) / m },
    }
end
