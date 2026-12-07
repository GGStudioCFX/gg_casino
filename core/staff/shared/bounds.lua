casino = casino or {}

casino.bounds = casino.bounds or {}

local BD = casino.bounds

BD.MOVED = 10.0
BD.MARGIN = 2.0
BD.BELOW = 2.0
BD.ABOVE = 6.0
BD.HEIGHT = 6
BD.FEWEST = 3
BD.NEAR = 0.6

BD.SHIPPED = {
    belladonna = {
        centre = { x = -1253.1, y = 352.25 },
        porch = { x = -1275.4, y = 313.38, z = 64.51, h = 150.15 },
        parts = {
            { z0 = 63.51, z1 = 70.11, { -1267.56, 313.02 }, { -1266.32, 315.34 }, { -1278.81, 322.5 }, { -1280.19, 320.26 } },
            { z0 = 61.99, z1 = 84.03, { -1258.59, 380.87 }, { -1279.26, 364.74 }, { -1282.98, 324.68 }, { -1281.96, 321.28 }, { -1265.14, 311.63 }, { -1261.1, 312.76 }, { -1228.89, 336.18 }, { -1226.6, 341.29 }, { -1225.63, 361.97 }, { -1227.28, 365.7 }, { -1238.73, 378.17 }, { -1257.47, 381.21 } },
            { z0 = 62.31, z1 = 69.01, { -1286.6, 336.07 }, { -1284.95, 330.61 }, { -1274.6, 333.47 }, { -1270.96, 338.56 }, { -1275.42, 341.94 } },
            { z0 = 62.31, z1 = 67.76, { -1292.7, 337.83 }, { -1289.96, 329.22 }, { -1285.85, 330.46 }, { -1279.5, 338.67 }, { -1280.54, 341.64 } },
            { z0 = 62.3, z1 = 67.77, { -1301.4, 333.87 }, { -1298.31, 323.61 }, { -1289.29, 326.32 }, { -1292.38, 336.58 } },
            { z0 = 63.51, z1 = 69.36, { -1260.98, 302.84 }, { -1253.59, 305.17 }, { -1256.22, 313.88 }, { -1263.6, 311.88 } },
            { z0 = 66.51, z1 = 76.41, { -1306.89, 332.21 }, { -1302.06, 316.16 }, { -1287.59, 320.63 }, { -1282.85, 331.25 }, { -1284.49, 336.7 }, { -1287.27, 338.11 } },
            { z0 = 54.91, z1 = 74.86, { -1289.95, 329.16 }, { -1287.67, 321.6 }, { -1283.55, 322.83 }, { -1285.83, 330.4 } },
            { z0 = 54.81, z1 = 61.81, { -1286.6, 336.07 }, { -1283.67, 323.43 }, { -1278.45, 319.42 }, { -1269.67, 315.93 }, { -1258.18, 319.4 }, { -1263.38, 336.65 }, { -1277.34, 339.12 } },
        },
    },
    baylight = {
        centre = { x = -76.65, y = 6512.17 },
        porch = { x = -62.07, y = 6497.59, z = 30.56, h = 225.0 },
        parts = {
            { z0 = 29.56, z1 = 35.04, { -62.85, 6501.64 }, { -64.38, 6503.08 }, { -67.51, 6499.74 }, { -66.07, 6498.43 } },
            { z0 = 29.56, z1 = 41.56, { -69.51, 6498.18 }, { -62.09, 6505.95 }, { -70.43, 6513.02 }, { -77.19, 6505.85 } },
            { z0 = 29.56, z1 = 37.76, { -83.86, 6499.37 }, { -63.78, 6519.67 }, { -74.6, 6530.48 }, { -94.96, 6510.12 }, { -90.23, 6505.1 } },
            { z0 = 29.55, z1 = 38.38, { -91.46, 6513.83 }, { -78.31, 6526.98 }, { -80.96, 6529.64 }, { -94.12, 6516.48 } },
            { z0 = 29.56, z1 = 36.86, { -89.41, 6493.82 }, { -84.29, 6499.16 }, { -97.86, 6512.74 }, { -103.17, 6507.43 } },
            { z0 = 29.56, z1 = 36.61, { -56.71, 6500.79 }, { -45.5, 6512.49 }, { -52.57, 6519.35 }, { -64.24, 6507.68 } },
            { z0 = 29.56, z1 = 35.06, { -64.17, 6508.03 }, { -53.03, 6519.17 }, { -58.44, 6524.58 }, { -69.58, 6513.44 }, { -69.23, 6512.67 } },
            { z0 = 29.56, z1 = 34.96, { -63.64, 6519.81 }, { -60.03, 6523.41 }, { -70.85, 6534.23 }, { -74.46, 6530.63 } },
        },
    },
    pricklypair = {
        centre = { x = 909.26, y = 2666.1 },
        porch = { x = 911.05, y = 2677.9, z = 40.2, h = 358.1 },
        parts = {
            { z0 = 39.17, z1 = 47.2, { 899.15, 2656.93 }, { 900.85, 2656.28 }, { 918.74, 2656.28 }, { 919.36, 2674.82 }, { 899.77, 2675.47 } },
            { z0 = 39.2, z1 = 44.2, { 918.51, 2649.34 }, { 918.73, 2656.08 }, { 899.14, 2656.73 }, { 898.92, 2649.99 } },
        },
    },
    gabzdiamond = {
        centre = { x = 992.0, y = 40.5 },
        porch = { x = 957.36, y = 30.34, z = 70.9, h = 148.2 },
        parts = {
            { z0 = 67.0, z1 = 76.5, { 955.29, 36.46 }, { 970.09, 27.27 }, { 981.98, 23.27 }, { 1019.07, 33.2 }, { 1034.27, 39.57 }, { 1046.09, 51.61 }, { 1046.34, 53.12 }, { 1045.37, 57.26 }, { 1044.48, 58.5 }, { 1028.53, 64.12 }, { 1012.09, 63.1 }, { 1007.42, 61.98 }, { 983.13, 52.59 } },
        },
    },
    fourdragons = {
        centre = { x = 321.5, y = 262.0 },
        porch = { x = 300.8, y = 201.12, z = 103.37, h = 160.0 },
        parts = {
            { z0 = 88.7, z1 = 95.8, { 319.77, 224.31 }, { 321.3, 224.36 }, { 348.17, 246.22 }, { 355.0, 255.24 }, { 358.64, 264.93 }, { 358.59, 266.46 }, { 345.52, 276.62 }, { 316.52, 287.75 }, { 301.0, 290.96 }, { 299.47, 290.91 }, { 298.43, 289.79 }, { 294.97, 265.31 }, { 300.83, 232.66 }, { 301.95, 231.61 } },
            { z0 = 102.37, z1 = 106.74, { 298.32, 205.31 }, { 305.46, 202.71 }, { 311.06, 218.11 }, { 303.92, 220.71 } },
        },
    },
    molocasino = {
        centre = { x = 957.1, y = 33.1 },
        porch = { x = 923.39, y = 47.33, z = 80.11, h = 58.0 },
        parts = {
            { z0 = 72.63, z1 = 85.99, { 913.99, 20.3 }, { 916.61, 13.93 }, { 917.19, 12.52 }, { 921.4, 3.04 }, { 930.45, -3.1 },
                { 931.86, -3.68 }, { 933.28, -3.1 }, { 973.18, 16.85 }, { 1000.33, 51.12 }, { 1000.92, 52.54 }, { 1001.57, 56.97 },
                { 1000.98, 58.38 }, { 998.78, 61.02 }, { 977.68, 80.33 }, { 976.27, 80.92 }, { 972.25, 79.84 }, { 970.84, 79.26 },
                { 950.7, 61.77 }, { 914.58, 21.71 } },
        },
    },
    jurassicjackpot = {
        centre = { x = -255.01, y = -912.9 },
        porch = { x = -262.43, y = -901.73, z = 31.32, h = 340.0 },
        parts = {
            { z0 = 30.32, z1 = 45.37, { -272.33, -919.02 }, { -234.97, -932.61 }, { -227.0, -910.71 }, { -258.2, -899.36 }, { -260.69, -906.19 }, { -266.85, -903.95 } },
            { z0 = 30.32, z1 = 36.03, { -240.34, -932.38 }, { -233.46, -934.88 }, { -230.8, -927.56 }, { -237.68, -925.06 } },
            { z0 = 44.77, z1 = 50.75, { -272.34, -919.02 }, { -265.87, -921.37 }, { -260.19, -905.76 }, { -266.67, -903.41 } },
        },
    },
    patoche = {
        centre = { x = 1092.0, y = -2322.25 },
        porch = { x = 1073.14, y = -2311.58, z = 23.45, h = 85.5 },
        parts = {
            { z0 = 22.94, z1 = 28.15, { 1076.88, -2334.7 }, { 1123.12, -2334.7 }, { 1123.12, -2289.21 }, { 1076.88, -2289.21 } },
            { z0 = 22.94, z1 = 28.15, { 1067.39, -2330.8 }, { 1115.65, -2330.8 }, { 1115.65, -2303.12 }, { 1067.39, -2303.12 }, { 1067.39, -2309.4 }, { 1076.73, -2309.4 }, { 1076.73, -2313.6 }, { 1067.39, -2313.6 } },
        },
    },
    pearls = {
        centre = { x = -1930.32, y = -1341.27 },
        porch = { x = -1943.33, y = -1344.7, z = -1.23, h = 140.0 },
        parts = {
            { z0 = -4.66, z1 = 1.0, { -1923.3, -1356.95 }, { -1903.38, -1333.21 }, { -1927.5, -1312.98 }, { -1947.42, -1336.72 } },
            { z0 = -4.66, z1 = 1.0, { -1904.71, -1337.45 }, { -1899.33, -1331.03 }, { -1906.57, -1324.96 }, { -1911.95, -1331.37 } },
        },
    },
}

BD.DOORMEN = {
    belladonna = {
        { from = { x = -1274.15, y = 321.08 }, to = { x = -1276.55, y = 316.0, z = 64.51, h = 150.15 } },
        { from = { x = -1269.38, y = 318.34 }, to = { x = -1272.56, y = 313.71, z = 64.51, h = 150.15 } },
    },
}

local function num(value)
    value = tonumber(value)

    if value == nil or value ~= value or value == math.huge or value == -math.huge then return nil end

    return value
end

function BD.doorman(id, at)
    local list = id and BD.DOORMEN[tostring(id)]

    if not list or not at then return nil end

    for _, man in ipairs(list) do
        local dx, dy = at.x - man.from.x, at.y - man.from.y

        if dx * dx + dy * dy <= BD.NEAR * BD.NEAR then return man.to end
    end

    return nil
end

function BD.inPoly(pts, x, y)
    local inside = false
    local n = #pts
    local j = n

    for i = 1, n do
        local a, b = pts[i], pts[j]

        if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then inside = not inside end

        j = i
    end

    return inside
end

function BD.contains(zone, p)
    if type(zone) ~= "table" or not p then return false end

    local box = zone.box

    if box and (p.x < box[1] or p.x > box[3] or p.y < box[2] or p.y > box[4]) then return false end

    for _, part in ipairs(zone.parts or {}) do
        if p.z >= part.z0 and p.z <= part.z1 and BD.inPoly(part.pts, p.x, p.y) then return true end
    end

    return false
end

function BD.near(zone, p, m)
    local box = type(zone) == "table" and zone.box

    if not box or not p then return false end

    return p.x >= box[1] - m and p.x <= box[3] + m and p.y >= box[2] - m and p.y <= box[4] + m
        and p.z >= box[5] - m and p.z <= box[6] + m
end

function BD.headingOf(dx, dy)
    return math.deg(math.atan(-dx, dy)) % 360.0
end

function BD.edgeOut(zone, p, by)
    local found = {}

    for _, part in ipairs(type(zone) == "table" and zone.parts or {}) do
        local pts = part.pts
        local n = #pts

        for i = 1, n do
            local a, b = pts[i], pts[i % n + 1]
            local ex, ey = b.x - a.x, b.y - a.y
            local len2 = ex * ex + ey * ey

            if len2 > 0.0001 then
                local t = math.max(0.0, math.min(1.0, ((p.x - a.x) * ex + (p.y - a.y) * ey) / len2))
                local qx, qy = a.x + ex * t, a.y + ey * t
                local len = math.sqrt(len2)
                local nx, ny = ey / len, -ex / len

                if BD.inPoly(pts, qx + nx * 0.05, qy + ny * 0.05) then nx, ny = -nx, -ny end

                found[#found + 1] = { d = (p.x - qx) ^ 2 + (p.y - qy) ^ 2, x = qx + nx * by, y = qy + ny * by, nx = nx, ny = ny }
            end
        end
    end

    table.sort(found, function(a, b) return a.d < b.d end)
    local floor = p.z - 1.0

    for _, f in ipairs(found) do
        if not BD.contains(zone, { x = f.x, y = f.y, z = p.z }) then
            return { x = f.x, y = f.y, z = floor, h = BD.headingOf(f.nx, f.ny) }
        end
    end

    return nil
end

function BD.hull(points)
    local pts = {}

    for _, p in ipairs(points) do pts[#pts + 1] = { x = p.x, y = p.y } end

    table.sort(pts, function(a, b)
        if a.x ~= b.x then return a.x < b.x end

        return a.y < b.y
    end)

    if #pts < 3 then return pts end

    local function cross(o, a, b) return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x) end

    local lower, upper = {}, {}

    for _, p in ipairs(pts) do
        while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 0 do lower[#lower] = nil end

        lower[#lower + 1] = p
    end

    for i = #pts, 1, -1 do
        local p = pts[i]

        while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p) <= 0 do upper[#upper] = nil end

        upper[#upper + 1] = p
    end

    lower[#lower] = nil
    upper[#upper] = nil

    for _, p in ipairs(upper) do lower[#lower + 1] = p end

    return lower
end

function BD.finish(zone)
    if type(zone) ~= "table" then return nil end

    local parts = {}
    local box = { math.huge, math.huge, -math.huge, -math.huge, math.huge, -math.huge }

    for _, part in ipairs(type(zone.parts) == "table" and zone.parts or {}) do
        local z0, z1 = num(part.z0), num(part.z1)
        local pts = {}

        for _, q in ipairs(type(part.pts) == "table" and part.pts or {}) do
            local x, y = num(type(q) == "table" and q.x), num(type(q) == "table" and q.y)

            if x and y then pts[#pts + 1] = { x = x, y = y } end
        end

        if z0 and z1 and z1 > z0 and #pts >= 3 then
            parts[#parts + 1] = { z0 = z0, z1 = z1, pts = pts }

            for _, q in ipairs(pts) do
                box[1], box[2] = math.min(box[1], q.x), math.min(box[2], q.y)
                box[3], box[4] = math.max(box[3], q.x), math.max(box[4], q.y)
            end

            box[5], box[6] = math.min(box[5], z0), math.max(box[6], z1)
        end
    end

    if #parts == 0 then return nil end

    local porch = type(zone.porch) == "table" and zone.porch or nil
    local px, py, pz = porch and num(porch.x), porch and num(porch.y), porch and num(porch.z)

    zone.parts, zone.box = parts, box
    zone.porch = (px and py and pz) and { x = px, y = py, z = pz, h = (num(porch.h) or 0.0) % 360.0 } or nil

    return zone
end

function BD.shipped(c)
    local s = c and BD.SHIPPED[tostring(c.id)]

    if not s then return nil end

    local dx, dy = (c.x or 0.0) - s.centre.x, (c.y or 0.0) - s.centre.y

    if dx * dx + dy * dy > BD.MOVED * BD.MOVED then return nil end

    local parts = {}

    for _, part in ipairs(s.parts or {}) do
        local pts = {}

        for _, q in ipairs(part) do pts[#pts + 1] = { x = q[1], y = q[2] } end

        parts[#parts + 1] = { z0 = part.z0, z1 = part.z1, pts = pts }
    end

    return #parts > 0 and parts or nil, s.porch and { x = s.porch.x, y = s.porch.y, z = s.porch.z, h = s.porch.h } or nil
end

function BD.drawn(corners, height)
    local pts, low, high = {}, math.huge, -math.huge

    for _, q in ipairs(type(corners) == "table" and corners or {}) do
        local x, y, z = num(type(q) == "table" and q.x), num(type(q) == "table" and q.y), num(type(q) == "table" and q.z)

        if x and y and z then
            pts[#pts + 1] = { x = x, y = y }
            low, high = math.min(low, z), math.max(high, z)
        end
    end

    if #pts < 3 then return nil end

    height = math.max(2.0, math.min(60.0, num(height) or BD.HEIGHT))

    return { z0 = low - BD.BELOW, z1 = high + height, pts = pts }
end

function BD.around(spots)
    if type(spots) ~= "table" or #spots < BD.FEWEST then return nil end

    local ring, low, high = {}, math.huge, -math.huge

    for _, s in ipairs(spots) do
        for k = 0, 7 do
            local a = k * math.pi / 4.0

            ring[#ring + 1] = { x = s.x + BD.MARGIN * math.cos(a), y = s.y + BD.MARGIN * math.sin(a) }
        end

        low, high = math.min(low, s.z), math.max(high, s.z)
    end

    return { z0 = low - BD.BELOW, z1 = high + BD.ABOVE, pts = BD.hull(ring) }
end
