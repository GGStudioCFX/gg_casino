casino = casino or {}

local Ac = {}

casino.machineAcoustics = Ac

local SIDES = { 0.0, 0.6, -0.6 }
local LIFT = 0.35
local LOS_FLAGS = 17
local LOS_OPTIONS = 6
local LOS_EVERY = 250
local CEILING_EVERY = 2000
local CEILING_MAX = 25.0
local FORGET = 5000

local DETOURS = {
    { 0.5, 0.0, 2.5 }, { 0.3, 3.0, 0.0 }, { 0.3, -3.0, 0.0 }, { 0.7, 3.0, 0.0 }, { 0.7, -3.0, 0.0 },
    { 0.5, 6.0, 0.0 }, { 0.5, -6.0, 0.0 }, { 0.5, 0.0, 4.5 },
}
local DETOUR_TURN, DETOUR_METRES = 0.2, 14.0

local samples = {}
local cached, cachedAt = nil, -1

local function hit(value) return value == true or value == 1 end
local function round(value) return math.floor(value * 100 + 0.5) / 100 end

local function length(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z

    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local OPEN_CLASSES = { [8] = true, [13] = true, [14] = true }

local function seal(vehicle)
    if vehicle == 0 or OPEN_CLASSES[GetVehicleClass(vehicle)] then return 0.0 end
    if IsVehicleAConvertible(vehicle, false) and GetConvertibleRoofState(vehicle) ~= 0 then return 0.1 end

    local value = 1.0

    for door = 0, 3 do
        if GetVehicleDoorAngleRatio(vehicle, door) > 0.1 then return 0.25 end
    end

    for window = 0, 3 do
        if not IsVehicleWindowIntact(vehicle, window) then value = value * 0.55 end
    end

    return value
end

function Ac.frame()
    local now = GetGameTimer()

    if cached and cachedAt == now then return cached end

    local ped = PlayerPedId()
    local origin, rotation = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local cp, sp, cy, sy = math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw)
    local vehicle = GetVehiclePedIsIn(ped, false)

    cached, cachedAt = {
        origin = { x = origin.x, y = origin.y, z = origin.z },
        right = { x = cy, y = sy, z = 0.0 },
        forward = { x = -sy * cp, y = cy * cp, z = sp },
        up = { x = sy * sp, y = -cy * sp, z = cp },
        ped = ped, vehicle = vehicle, seal = seal(vehicle),
        interior = GetInteriorFromEntity(ped),
    }, now

    for key, sample in pairs(samples) do
        if now - sample.seenAt > FORGET then samples[key] = nil end
    end

    return cached
end

function Ac.relative(frame, point)
    local dx, dy, dz = point.x - frame.origin.x, point.y - frame.origin.y, point.z - frame.origin.z
    local r, f, u = frame.right, frame.forward, frame.up

    return { x = dx * r.x + dy * r.y + dz * r.z, y = dx * f.x + dy * f.y + dz * f.z, z = dx * u.x + dy * u.y + dz * u.z }
end

local function sampleOf(key, now)
    local sample = samples[key]

    if not sample then
        sample = { blocked = { 0, 0, 0 }, side = 0, room = 0.0, size = 0.0, losAt = 0, ceilingAt = 0, interiorAt = 0, interior = 0 }
        samples[key] = sample
    end

    sample.seenAt = now

    return sample
end

local function lineOfSight(sample, frame, source, now)
    if sample.los then
        local status, blocked = GetShapeTestResult(sample.los)

        if status == 1 and now - sample.losStarted <= 1000 then return end

        sample.blocked[sample.side] = status == 2 and hit(blocked) and 1 or 0
        sample.los = nil
    end

    if now < sample.losAt then return end

    sample.side = sample.side % #SIDES + 1

    local offset = SIDES[sample.side]
    local dx, dy = source.x - frame.origin.x, source.y - frame.origin.y
    local flat = math.sqrt(dx * dx + dy * dy)
    local ox, oy = 0.0, 0.0

    if flat > 0.01 then ox, oy = -dy / flat * offset, dx / flat * offset end

    local o = frame.origin

    sample.los = StartShapeTestLosProbe(o.x, o.y, o.z, source.x + ox, source.y + oy, source.z + LIFT, LOS_FLAGS, frame.ped, LOS_OPTIONS)
    sample.losStarted, sample.losAt = now, now + LOS_EVERY
end

local function candidate(frame, target, index)
    local o, spec = frame.origin, DETOURS[index]
    local dx, dy = target.x - o.x, target.y - o.y
    local flat = math.max(0.01, math.sqrt(dx * dx + dy * dy))
    local along, side, up = spec[1], spec[2], spec[3]
    local point = {
        x = o.x + dx * along - dy / flat * side,
        y = o.y + dy * along + dx / flat * side,
        z = o.z + (target.z - o.z) * along + up,
    }

    point.muffle = math.min(1.0, DETOUR_TURN + (length(o, point) + length(point, target) - length(o, target)) / DETOUR_METRES)

    return point
end

local function detour(sample, frame, source, now, blocked)
    if not blocked then
        sample.path = nil

        return nil
    end

    local path = sample.path

    if not path then
        path = { index = 0 }
        sample.path = path
    end

    local target = { x = source.x, y = source.y, z = source.z + LIFT }

    if path.ray then
        local status, struck = GetShapeTestResult(path.ray)

        if status == 1 and now - path.started <= 1000 then return path.found or path.best end

        local clear = status == 2 and not hit(struck)

        path.ray = nil

        if clear and path.leg == 1 then
            path.leg = 2
        else
            if clear and (not path.found or path.point.muffle < path.found.muffle) then path.found = path.point end

            path.leg = nil
        end
    end

    if not path.leg then
        path.index = path.index + 1

        if path.index > #DETOURS then
            path.best, path.found, path.index = path.found, nil, 1
        end

        path.point, path.leg = candidate(frame, target, path.index), 1
    end

    local from, to = frame.origin, path.point

    if path.leg == 2 then from, to = path.point, target end

    path.ray = StartShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, LOS_FLAGS, frame.ped, LOS_OPTIONS)
    path.started = now

    return path.found or path.best
end

local function ceiling(sample, source, now)
    if sample.ceiling then
        local status, found, point = GetShapeTestResult(sample.ceiling)

        if status == 1 and now - sample.ceilingStarted <= 1000 then return end

        local height = status == 2 and hit(found) and point and point.z - source.z or nil

        sample.room = height and math.max(0.0, math.min(1.0, (CEILING_MAX - height) / (CEILING_MAX - 3.0))) or 0.0
        sample.size = height and math.max(0.0, math.min(1.0, (height - 3.0) / 12.0)) or 0.0
        sample.ceiling = nil
    end

    if now < sample.ceilingAt then return end

    sample.ceiling = StartShapeTestLosProbe(source.x, source.y, source.z + LIFT, source.x, source.y, source.z + CEILING_MAX, 1, 0, LOS_OPTIONS)
    sample.ceilingStarted, sample.ceilingAt = now, now + CEILING_EVERY
end

function Ac.heard(key, frame, source)
    local now = GetGameTimer()
    local sample = sampleOf(key, now)

    if now >= sample.interiorAt then
        sample.interior, sample.interiorAt = GetInteriorAtCoords(source.x, source.y, source.z), now + 1000
    end

    lineOfSight(sample, frame, source, now)

    local walls = (sample.blocked[1] + sample.blocked[2] + sample.blocked[3]) / 3
    local route = detour(sample, frame, source, now, sample.blocked[1] == 1)

    if route and route.muffle < walls then walls = route.muffle else route = nil end

    if sample.interior ~= frame.interior then walls = 0.5 + 0.5 * walls end

    ceiling(sample, source, now)

    local room, size = sample.room, sample.size

    if sample.interior ~= 0 then room = math.max(room, 0.6) end

    local distance = length(frame.origin, source)
    local from = source

    if route then
        local via = length(frame.origin, route)
        local o = frame.origin

        if via > 0.01 then
            from = { x = o.x + (route.x - o.x) / via * distance, y = o.y + (route.y - o.y) / via * distance, z = o.z + (route.z - o.z) / via * distance }
        end
    end

    local at = Ac.relative(frame, from)

    return {
        d = round(distance), x = round(at.x), y = round(at.y), z = round(at.z),
        occ = round(walls), room = round(room), size = round(size),
        shell = frame.vehicle ~= 0 and round(frame.seal) or nil,
    }
end
