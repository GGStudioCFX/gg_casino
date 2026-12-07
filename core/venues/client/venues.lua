casino = casino or {}

local P = casino.places

local V = {}

casino.venues = V

local KEY = "gg_casino_venue"
local PAD = 15.0
local STAND = { 32, 33, 34, 35, 22 }

local list = {}

function V.world(venue, u, v, z)
    local a = math.rad(venue.ang)

    return vector3(venue.p0[1] + u * math.cos(a) - v * math.sin(a), venue.p0[2] + u * math.sin(a) + v * math.cos(a), venue.ffl + (z or 0.0))
end

function V.heading(venue, h)
    return ((h or 0.0) + venue.ang) % 360.0
end

local function place(venue, spot)
    spot.at = V.world(venue, spot.u, spot.v, spot.z)
    spot.heading = V.heading(venue, spot.h or spot.heading)
end

local function read(resource)
    local path = GetResourceMetadata(resource, KEY, 0)

    if not path or path == "" then return nil end

    local ok, venue = pcall(json.decode, LoadResourceFile(resource, path) or "")

    if not ok or type(venue) ~= "table" or type(venue.p0) ~= "table" then
        gg.print.error(("Venue file %s of %s does not read"):format(path, resource))

        return nil
    end

    venue.resource = resource
    venue.centre = vector3(venue.centre[1], venue.centre[2], venue.centre[3])
    venue.near = venue.near or 45.0

    for _, seat in ipairs(venue.seats or {}) do
        place(venue, seat)

        if type(seat.computer) == "table" then
            local pc = seat.computer

            pc.id = casino.office.venueId(resource, seat.name)
            pc.at = V.world(venue, pc.u, pc.v, pc.z)
            pc.heading = V.heading(venue, pc.h)
            pc.venue = venue
        end
    end

    for _, station in ipairs(venue.stations or {}) do place(venue, station) end
    for _, prop in ipairs(venue.static and venue.static.props or {}) do place(venue, prop) end

    return venue
end

function V.all()
    local out = {}

    for res, venue in pairs(list) do
        if venue then out[res] = venue end
    end

    return out
end

local function interior(venue)
    local c = venue.centre
    local id = GetInteriorAtCoordsWithType(c.x, c.y, c.z, venue.mlo or "")

    if id == 0 then id = GetInteriorAtCoords(c.x, c.y, c.z) end

    return id
end

local function hand(venue, taken, keepOut, keepSets)
    local res = venue.resource

    if GetResourceState(res) ~= "started" then return end

    local over = venue.takeover or {}

    local function call(name, ...)
        local args = { ... }
        pcall(function() local e = exports[res]; return e[name](e, table.unpack(args)) end)
    end

    if not keepSets then
        for _, name in ipairs(over.sets_off or {}) do call("SetEntitySet", name, not taken) end

        venue.held = taken
    end

    for _, name in ipairs(over.exports or {}) do call(name, not (taken or keepOut)) end
end

local closed = GlobalState.gg_casino_closed or {}

function V.closed(venue)
    for _, c in ipairs(type(closed) == "table" and closed or {}) do
        local reach = (tonumber(c.reach) or 0.0) + 5.0
        local dx, dy = venue.centre.x - (tonumber(c.x) or 0.0), venue.centre.y - (tonumber(c.y) or 0.0)

        if (tonumber(c.bucket) or 0) == 0 and dx * dx + dy * dy <= reach * reach then return true end
    end

    return false
end

local function keepOff(venue)
    local id = interior(venue)

    if id == 0 or not IsInteriorReady(id) then return false end

    local again = false

    for _, name in ipairs(venue.takeover and venue.takeover.sets_off or {}) do
        if IsInteriorEntitySetActive(id, name) then again = true end
    end

    if again then hand(venue, true) end

    return true
end

local function spawnProps(venue)
    venue.objects = {}

    local seats = {}

    for _, seat in ipairs(venue.seats or {}) do seats[seat.name] = seat end

    venue.hidden = {}

    for i, prop in ipairs(venue.static and venue.static.props or {}) do
        if prop.hide then
            local hash = joaat(prop.model)

            CreateModelHide(prop.at.x, prop.at.y, prop.at.z, 0.4, hash, true)
            venue.hidden[#venue.hidden + 1] = { at = prop.at, hash = hash }
        end

        local object = P.object(prop.model, prop.at, prop.heading)

        if object then
            venue.objects[i] = object

            if prop.seat and seats[prop.seat] then
                local seat = seats[prop.seat]

                seat.stool, seat.rest, seat.restAt = object, prop.heading, prop.at
            end
        end
    end
end

local function clearProps(venue)
    for _, object in pairs(venue.objects or {}) do P.delete(object) end

    for _, seat in ipairs(venue.seats or {}) do seat.stool, seat.rest, seat.restAt = nil, nil, nil end

    for _, hid in ipairs(venue.hidden or {}) do RemoveModelHide(hid.at.x, hid.at.y, hid.at.z, 0.4, hid.hash, false) end

    venue.objects, venue.hidden = nil, nil
end

local SLOTS = { male = "anim_casino_a@amb@casino@games@slots@male", female = "anim_casino_a@amb@casino@games@slots@female" }
local CARDS = "anim_casino_b@amb@casino@games@shared@player@"
local CHAIR = { male = "amb@prop_human_seat_chair@male@generic@", female = "amb@prop_human_seat_chair@female@legs_crossed@" }

local function sides(dict, down, up)
    return {
        down = { left = { dict, down .. "left" }, right = { dict, down .. "right" } },
        up   = { left = { dict, up .. "left" }, right = { dict, up .. "right" } },
    }
end

local function front(dict, down, up)
    return { down = { front = { dict .. "enter", down } }, up = { front = { dict .. "exit", up } } }
end

V.SIT = {
    stool = {
        male   = { base = { "amb@prop_human_seat_bar@male@elbows_on_bar@base", "base" }, drop = 0.03, way = sides(SLOTS.male, "enter_", "exit_"), floor = true, rate = 1.4 },
        female = { base = { "amb@prop_human_seat_bar@female@elbows_on_bar@base", "base" }, drop = 0.04, way = sides(SLOTS.female, "enter_", "exit_"), floor = true, rate = 1.4 },
    },
    chair = {
        male   = { base = { CHAIR.male .. "base", "base" }, drop = 0.02, way = front(CHAIR.male, "enter_forward", "exit_forward") },
        female = { base = { CHAIR.female .. "base", "base" }, drop = 0.07, way = front(CHAIR.female, "enter_fwd", "exit_fwd") },
    },
    piano = {
        male   = { base = { "amb@prop_human_seat_computer@male@base", "base" }, drop = 0.07, way = sides(CARDS, "sit_enter_", "sit_exit_"), floor = true, rate = 1.5, settle = 0.8 },
        female = { base = { "amb@prop_human_seat_computer@female@base", "base" }, drop = 0.08, way = sides(CARDS, "sit_enter_", "sit_exit_"), floor = true, rate = 1.5, settle = 0.8 },
    },
}

V.SIT.rocker, V.SIT.bench = V.SIT.chair, V.SIT.chair

V.SIT.desk = V.SIT.piano

V.ROCK = { deg = 3.0, period = 3.2, ease = 1.6 }

V.FIT = {}

V.LEAN = {
    male   = { "anim@amb@yacht@rail@standing@male@variant_01@", "base" },
    female = { "anim@amb@yacht@rail@standing@female@variant_01@", "base" },
}

local SWIVEL = 35.0

local mine = nil

local PEDS_MS = 500
local pedIds, pedX, pedY, pedZ, pedN, pedsAt = {}, {}, {}, {}, 0, nil

local function readPeds(fresh)
    local now = GetGameTimer()

    if not fresh and pedsAt and now - pedsAt < PEDS_MS and now >= pedsAt then return end

    local n = 0

    for _, ped in ipairs(GetGamePool("CPed")) do
        local p = GetEntityCoords(ped)

        n = n + 1
        pedIds[n], pedX[n], pedY[n], pedZ[n] = ped, p.x, p.y, p.z
    end

    for i = n + 1, pedN do pedIds[i], pedX[i], pedY[i], pedZ[i] = nil, nil, nil, nil end

    pedN, pedsAt = n, now
end

function V.taken(spot, except, fresh)
    local at = spot.at
    local ax, ay, az = at.x, at.y, at.z

    readPeds(fresh)

    for i = 1, pedN do
        if pedIds[i] ~= except then
            local dx, dy = pedX[i] - ax, pedY[i] - ay

            if dx * dx + dy * dy < 0.36 and math.abs(pedZ[i] - az - 1.0) < 1.2 then return true end
        end
    end

    return false
end

function V.loadDict(dict)
    if HasAnimDictLoaded(dict) then return true end

    RequestAnimDict(dict)

    local stop = GetGameTimer() + 3000

    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > stop then return false end

        Wait(0)
    end

    return true
end

local function turn(x, y, h)
    local r = math.rad(h)

    return x * math.cos(r) - y * math.sin(r), x * math.sin(r) + y * math.cos(r)
end

local function setOf(ped, seat)
    local kind = V.SIT[seat.kind] or V.SIT.chair
    local set = IsPedMale(ped) and kind.male or kind.female

    if type(seat.base) == "table" and seat.base[1] and seat.base[2] then
        local own = {}

        for k, v in pairs(set) do own[k] = v end

        own.base = seat.base
        set = own

        if not V.loadDict(set.base[1]) or GetAnimDuration(set.base[1], set.base[2]) <= 0.0 then set = IsPedMale(ped) and kind.male or kind.female end
    end

    if not V.loadDict(set.base[1]) then return nil end

    for _, list in pairs(set.way) do
        for _, clip in pairs(list) do
            if not V.loadDict(clip[1]) or GetAnimDuration(clip[1], clip[2]) <= 0.0 then return set, false end
        end
    end

    return set, true
end

local function seated(seat, set)
    local fit = V.FIT[seat.prop or ""] or {}
    local bx, by = turn(0.0, -(fit.back or 0.0), seat.heading)
    local top = seat.at.z + (seat.seat or 0.0) + (fit.up or 0.0)

    return vector3(seat.at.x + bx, seat.at.y + by, top + set.drop)
end

local function anchor(clip, phase, at, h)
    local off = GetAnimInitialOffsetPosition(clip[1], clip[2], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, phase, 2)
    local rot = GetAnimInitialOffsetRotation(clip[1], clip[2], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, phase, 2)
    local ah = h - rot.z
    local x, y = turn(off.x, off.y, ah)

    return vector3(at.x - x, at.y - y, at.z - off.z), ah
end

local function wayAt(s, clip, phase)
    local at, h = anchor(clip, phase, seated(s.seat, s.set), s.seat.heading)

    if s.set.floor then at = vector3(at.x, at.y, s.seat.at.z) end

    return at, h
end

local function play(ped, at, h, clip, opts)
    if ped == PlayerPedId() then return { net = casino.scene.play(at, vector3(0.0, 0.0, h), clip[1], clip[2], opts) } end

    local id = CreateSynchronizedScene(at.x, at.y, at.z, 0.0, 0.0, h, 2)

    SetSynchronizedSceneLooped(id, opts.loop == true)
    SetSynchronizedSceneHoldLastFrame(id, opts.hold == true)
    TaskSynchronizedScene(ped, id, clip[1], clip[2], opts.blendIn or 2.0, opts.blendOut or -1.5, 13, 16, opts.mover or 1000.0, 0)
    SetSynchronizedSceneRate(id, opts.rate or 1.0)

    return { id = id }
end

local function phaseOf(scene)
    local id = scene and (scene.id or NetworkGetLocalSceneFromNetworkId(scene.net)) or -1

    if id == -1 or not IsSynchronizedSceneRunning(id) then return nil end

    return GetSynchronizedScenePhase(id)
end

local function waitFor(scene, upto, keep)
    local stop = GetGameTimer() + 9000

    while scene.net and not phaseOf(scene) and GetGameTimer() < stop - 8500 do Wait(0) end

    while GetGameTimer() < stop and (not keep or keep()) do
        local phase = phaseOf(scene)

        if not phase or phase >= upto then return end

        Wait(0)
    end
end

local function stopScene(scene)
    if not scene then return end
    if scene.net then NetworkStopSynchronisedScene(scene.net) end
    if scene.id then DisposeSynchronizedScene(scene.id) end
end

local function dropScene(scene)
    if scene and scene.id then DisposeSynchronizedScene(scene.id) end
end

local function ease(t)
    t = math.max(0.0, math.min(1.0, t))

    return t * t * (3.0 - 2.0 * t)
end

local function towards(a, b)
    return (b - a + 540.0) % 360.0 - 180.0
end

local function swivel(s, scene, down)
    local stool = s.seat.stool

    if not stool or not DoesEntityExist(stool) or s.side == "front" then return end

    local rest = s.seat.rest or GetEntityHeading(stool)
    local out = rest + (s.side == "left" and SWIVEL or -SWIVEL)
    local from = GetEntityHeading(stool)

    CreateThread(function()
        while DoesEntityExist(stool) do
            local phase = phaseOf(scene)

            if not phase then return end

            local h

            if down and phase < 0.25 then
                h = from + towards(from, out) * ease(phase / 0.25)
            elseif down then
                h = out + towards(out, rest) * ease((phase - 0.25) / 0.4)
            else
                h = from + towards(from, out) * ease(phase / 0.5)
            end

            SetEntityHeading(stool, h % 360.0)

            if phase >= (down and 0.65 or 0.5) then return end

            Wait(0)
        end
    end)
end

local function rock(s)
    local chair, cfg = s.seat.stool, V.ROCK

    if s.seat.kind ~= "rocker" or not cfg or not chair or not DoesEntityExist(chair) then return end

    local scene, pivot, base = s.scene, s.seat.at, seated(s.seat, s.set)
    local h, ch = s.seat.heading, s.seat.rest or GetEntityHeading(chair)
    local rest = s.seat.restAt or GetEntityCoords(chair)
    local r = math.rad(h)
    local fx, fy, rx, ry = -math.sin(r), math.cos(r), math.cos(r), math.sin(r)
    local d = math.rad(ch - h)
    local cosD, sinD = math.cos(d), math.sin(d)

    local function tip(p, a)
        local ox, oy, oz = p.x - pivot.x, p.y - pivot.y, p.z - pivot.z
        local x, y = ox * rx + oy * ry, ox * fx + oy * fy
        local y2, z2 = y * math.cos(a) - oz * math.sin(a), y * math.sin(a) + oz * math.cos(a)

        return vector3(pivot.x + rx * x + fx * y2, pivot.y + ry * x + fy * y2, pivot.z + z2)
    end

    local function put(a)
        local deg = math.deg(a)
        local c = tip(rest, a)

        SetEntityCoordsNoOffset(chair, c.x, c.y, c.z, false, false, false)
        SetEntityRotation(chair, deg * cosD, -deg * sinD, ch, 2, false)

        if s.scene == scene then
            local id = scene and (scene.id or NetworkGetLocalSceneFromNetworkId(scene.net)) or -1

            if id ~= -1 and IsSynchronizedSceneRunning(id) then
                local o = tip(base, a)

                SetSynchronizedSceneOrigin(id, o.x, o.y, o.z, deg, 0.0, h, false)
            end
        end
    end

    s.rocking = true

    CreateThread(function()
        local start, stop = GetGameTimer(), nil

        while DoesEntityExist(chair) do
            local now = GetGameTimer()

            if not stop and (s.gone or s.scene ~= scene) then stop = now end

            local amp = ease((now - start) / (cfg.ease * 1000.0))

            if stop then amp = amp * (1.0 - ease((now - stop) / 400.0)) end

            put(math.rad(cfg.deg) * amp * math.sin(2.0 * math.pi * (now - start) / (cfg.period * 1000.0)))

            if stop and now - stop >= 400 then break end

            Wait(0)
        end

        if DoesEntityExist(chair) then
            SetEntityCoordsNoOffset(chair, rest.x, rest.y, rest.z, false, false, false)
            SetEntityRotation(chair, 0.0, 0.0, ch, 2, false)
        end

        s.rocking = nil
    end)
end

local CAM_NEAR = 2.5
local camIgnore = DisableCamCollisionForObject or SetGameplayCamIgnoreEntityCollisionThisUpdate

local function clearView(s)
    local now = GetGameTimer()

    if not s.near or now > s.nearAt then
        s.near, s.nearAt = {}, now + 500

        for _, object in ipairs(GetGamePool("CObject")) do
            if #(GetEntityCoords(object) - s.seat.at) < CAM_NEAR then s.near[#s.near + 1] = object end
        end
    end

    for _, object in ipairs(s.near) do
        if camIgnore and DoesEntityExist(object) then camIgnore(object) end
    end
end

local function wayDown(s, from)
    local best = nil

    for side, clip in pairs(s.set.way.down) do
        local at, h = wayAt(s, clip, 1.0)
        local start = GetAnimInitialOffsetPosition(clip[1], clip[2], at.x, at.y, at.z, 0.0, 0.0, h, 0.0, 2)
        local d = from and #(start.xy - from.xy) or math.random()

        if not best or d < best.d then best = { side = side, clip = clip, at = at, h = h, start = start, d = d } end
    end

    return best
end

local function still(s)
    local ped, at = s.ped, seated(s.seat, s.set)

    FreezeEntityPosition(ped, true)
    SetEntityCollision(ped, false, false)
    SetEntityCoordsNoOffset(ped, at.x, at.y, at.z, false, false, false)
    SetEntityHeading(ped, s.seat.heading)
    TaskPlayAnim(ped, s.set.base[1], s.set.base[2], 8.0, 8.0, -1, 1, 0.0, false, false, false)
    s.still, s.sat = true, true
end

local function sitDown(s, walk)
    local ped, way = s.ped, s.way
    local function alive() return DoesEntityExist(ped) and not s.gone and (not s.keep or s.keep()) end
    local face = GetAnimInitialOffsetRotation(way.clip[1], way.clip[2], way.at.x, way.at.y, way.at.z, 0.0, 0.0, way.h, 0.0, 2).z

    if walk then
        s.walking = true
        casino.scene.walkTo(way.clip[1], way.clip[2], way.at, vector3(0.0, 0.0, way.h), alive, 1.4)
        s.walking = nil
    else
        SetEntityCoordsNoOffset(ped, way.start.x, way.start.y, way.start.z, false, false, false)
        SetEntityHeading(ped, face)
    end

    if not alive() then return end

    s.scene = play(ped, way.at, way.h, way.clip, { hold = true, rate = s.set.rate, mover = 2.0 })
    swivel(s, s.scene, true)
    waitFor(s.scene, 0.97, alive)

    if not alive() then return end

    local base, enter = seated(s.seat, s.set), s.scene

    s.scene = play(ped, base, s.seat.heading, s.set.base, { loop = true, blendIn = s.set.settle or 1.5 })
    s.sat = true
    dropScene(enter)
    rock(s)
end

function V.sitPed(ped, seat, walk, keep)
    local set, ways = setOf(ped, seat)

    if not set then return nil end

    local s = { ped = ped, seat = seat, set = set, keep = keep }

    if not ways then
        still(s)

        return s
    end

    s.way = wayDown(s, walk and GetEntityCoords(ped) or nil)
    s.side = s.way.side

    CreateThread(function() sitDown(s, walk) end)
    return s
end

V.STAND = { stool = -0.7, piano = -0.7, desk = -0.7 }

function V.standPed(s, now)
    local ped = s.ped

    s.gone = true

    if not DoesEntityExist(ped) then return end

    local clip = s.set.way.up[s.side]

    if now or not s.sat or not clip or s.still then
        stopScene(s.scene)
        ClearPedTasks(ped)

        if s.still then
            FreezeEntityPosition(ped, false)
            SetEntityCollision(ped, true, true)
        end

        if s.scene or s.still then
            local h, step = math.rad(s.seat.heading), V.STAND[s.seat.kind] or 0.7

            SetEntityCoordsNoOffset(ped, s.seat.at.x - math.sin(h) * step, s.seat.at.y + math.cos(h) * step, s.seat.at.z + 1.0, false, false, false)
        end

        return
    end

    local settle = GetGameTimer() + 800

    while s.rocking and GetGameTimer() < settle do Wait(0) end

    local at, h = wayAt(s, clip, 0.0)
    local scene = play(ped, at, h, clip, { hold = true, rate = s.set.rate, blendIn = 2.0, blendOut = -1.5 })

    dropScene(s.scene)
    s.scene = scene
    swivel(s, scene, false)
    waitFor(scene, 0.92)
    stopScene(scene)
    ClearPedTasks(ped)
end

function V.leanPed(ped, station)
    local clip = IsPedMale(ped) and V.LEAN.male or V.LEAN.female
    if type(station.base) == "table" and V.loadDict(station.base[1]) and GetAnimDuration(station.base[1], station.base[2]) > 0 then clip = station.base end

    if not V.loadDict(clip[1]) then return false end

    SetEntityCoordsNoOffset(ped, station.at.x, station.at.y, station.at.z + 1.0, false, false, false)
    SetEntityHeading(ped, station.heading)
    TaskPlayAnim(ped, clip[1], clip[2], 4.0, 4.0, -1, 1, 0.0, false, false, false)

    return true
end

local function getUp(now)
    if not mine then return end

    local m = mine

    mine = nil

    if m.sit then V.standPed(m.sit, now) else ClearPedTasks(PlayerPedId()) end
end

local function watch(m)
    CreateThread(function()
        while mine == m do
            local ped = PlayerPedId()

            if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) or #(GetEntityCoords(ped) - m.spot.at) > 4.0 then
                mine = nil

                if m.sit then
                    m.sit.gone = true
                    stopScene(m.sit.scene)

                    if m.sit.still and DoesEntityExist(m.sit.ped) then
                        FreezeEntityPosition(m.sit.ped, false)
                        SetEntityCollision(m.sit.ped, true, true)
                    end
                end

                if not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) then ClearPedTasks(ped) end

                break
            end

            if m.sit then clearView(m.sit) end

            for _, control in ipairs(m.hold and {} or STAND) do
                if IsControlJustPressed(0, control) or IsDisabledControlJustPressed(0, control) then
                    getUp(m.sit ~= nil and not m.sit.sat)

                    break
                end
            end

            Wait(0)
        end
    end)
end

local function walkUp(ped, at, heading)
    TaskGoStraightToCoord(ped, at.x, at.y, at.z, 1.0, 2500, heading, 0.15)

    local stop = GetGameTimer() + 2600

    while GetGameTimer() < stop and #(GetEntityCoords(ped).xy - at.xy) > 0.35 do Wait(50) end
end

local function sit(venue, seat)
    if mine or V.taken(seat, PlayerPedId(), true) then return end

    local m = { venue = venue, spot = seat, kind = "sit" }

    mine = m
    m.sit = V.sitPed(PlayerPedId(), seat, true, function() return mine == m end)
    if not m.sit then
        mine = nil

        return
    end

    watch(m)

    if seat.onSat then
        seat.onSat(m.sit, function() return mine == m end)
    elseif seat.computer and casino.office.sat then
        casino.office.sat(seat, m.sit, function() return mine == m end)
    end
end

function V.sitOn(seat)
    sit(nil, seat)
end

function V.standUp(now)
    getUp(now)
end

function V.hold(on)
    if mine then mine.hold = on == true end
end

local function lean(venue, station)
    if mine or V.taken(station, PlayerPedId(), true) then return end

    local ped = PlayerPedId()
    local m = { venue = venue, spot = station, kind = "lean" }

    mine = m

    CreateThread(function()
        walkUp(ped, station.at, station.heading)

        if mine == m then
            V.leanPed(ped, station)
            watch(m)
        end
    end)
end

function V.mine()
    return mine and mine.spot or nil
end

local function targets(venue)
    venue.zones = {}

    local function add(spot, label, icon, fn)
        local id = gg.target.addSphereZone({
            name    = ("gg_casino_venue_%s_%s"):format(venue.resource, spot.name),
            coords  = spot.at + vector3(0.0, 0.0, (spot.seat or 0.9)),
            radius  = 0.45,
            options = {
                {
                    name        = "gg_casino_venue_" .. spot.name,
                    label       = label,
                    icon        = icon,
                    distance    = 2.0,
                    canInteract = function() return mine == nil and not V.taken(spot, PlayerPedId()) end,
                    onSelect    = function() fn(venue, spot) end,
                },
            },
        })

        venue.zones[#venue.zones + 1] = id
    end

    for _, seat in ipairs(venue.seats or {}) do
        if seat.players ~= false and seat.computer then
            add(seat, lang:get("office_target"), "fa-solid fa-desktop", sit)
        elseif seat.players ~= false then
            add(seat, lang:get(seat.kind == "piano" and "venue_piano" or "venue_sit"), seat.kind == "piano" and "fa-solid fa-music" or "fa-solid fa-chair", sit)
        end
    end

    for _, station in ipairs(venue.stations or {}) do
        if station.kind == "lean" or station.kind == "pool" then add(station, lang:get("venue_lean"), "fa-solid fa-person", lean) end
        if station.kind == "urinal" then add(station, lang:get("bizwheel_ui_use"), "fa-solid fa-restroom", lean) end
    end
end

local function untarget(venue)
    for _, id in ipairs(venue.zones or {}) do gg.target.removeZone(id) end

    venue.zones = nil
end

local function take(venue)
    venue.taken = true
    hand(venue, true)
    spawnProps(venue)
    targets(venue)

    if casino.patrons then casino.patrons.start(venue) end
end

function V.release(venue, gone)
    if not venue.taken then return end

    venue.taken = false

    if mine and mine.venue == venue then getUp(true) end
    if casino.patrons then casino.patrons.stop(venue) end

    untarget(venue)
    clearProps(venue)

    if not gone then hand(venue, false) end
end

local function scan()
    for i = 0, GetNumResources() - 1 do
        local res = GetResourceByFindIndex(i)

        if res and list[res] == nil and GetResourceState(res) == "started" then list[res] = read(res) or false end
    end
end

local away = GlobalState.gg_casino_away or {}

local function pass()
    local me = casino.here()

    for _, venue in pairs(list) do
        if venue then
            local d = #(me - venue.centre)

            venue.closed = V.closed(venue)

            if type(away) == "table" and away[venue.resource] then
                if venue.taken then V.release(venue) elseif venue.held then hand(venue, false) end
            elseif not venue.taken and d < venue.near then
                if interior(venue) ~= 0 then take(venue) end
            elseif venue.taken and d > venue.near + PAD then
                V.release(venue)
            elseif venue.taken then
                keepOff(venue)
            elseif venue.held and d > venue.near + PAD then
                hand(venue, false)
            end
        end
    end
end

CreateThread(function()
    scan()

    while true do
        pass()

        Wait(1500)
    end
end)

AddStateBagChangeHandler("gg_casino_closed", "global", function(_, _, value)
    closed = type(value) == "table" and value or {}

    CreateThread(pass)
end)

AddStateBagChangeHandler("gg_casino_away", "global", function(_, _, value)
    away = type(value) == "table" and value or {}

    CreateThread(pass)
end)

AddEventHandler("onClientResourceStart", function(res)
    if res ~= GetCurrentResourceName() and not list[res] then list[res] = read(res) or false end
end)

AddEventHandler("onClientResourceStop", function(res)
    if res == GetCurrentResourceName() then
        for _, venue in pairs(list) do
            if venue then
                V.release(venue)

                if venue.held then hand(venue, false) end
            end
        end

        return
    end

    local venue = list[res]

    if venue then V.release(venue, true) end

    list[res] = nil
end)
