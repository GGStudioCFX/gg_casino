casino = casino or {}

local P = casino.places
local H = casino.hands
local MS = casino.machines

local Parts = {}

casino.machineParts = Parts

local function rotate(v, axis, deg)
    local a = math.rad(deg)
    local c, s = math.cos(a), math.sin(a)

    return v * c + H.cross(axis, v) * s + axis * (H.dot(axis, v) * (1.0 - c))
end

local function frameOf(place, offsetX)
    local right, forward = P.frame(place)

    return { o = P.toWorld(place, offsetX or 0.0, 0.0, 0.0), x = right, y = forward, z = vector3(0.0, 0.0, 1.0) }
end

local function at(frame, local_)
    return frame.o + frame.x * local_.x + frame.y * local_.y + frame.z * local_.z
end

local function child(frame, pos, axis, deg)
    local x, y, z = frame.x, frame.y, frame.z

    if axis and deg and deg ~= 0.0 then
        local about = axis == "x" and x or axis == "y" and y or z

        x, y, z = rotate(x, about, deg), rotate(y, about, deg), rotate(z, about, deg)
    end

    return { o = at(frame, pos), x = x, y = y, z = z }
end

local function pose(entity, frame)
    if entity and DoesEntityExist(entity) then H.pose(entity, frame.o, frame.y, frame.z) end
end

local function prop(model, frame)
    local entity = P.object(model, frame.o, 0.0)

    if entity then
        SetEntityCollision(entity, false, false)
        pose(entity, frame)
    end

    return entity
end

Parts.frameOf, Parts.child, Parts.at = frameOf, child, at

local function ease(u, power)
    u = math.max(0.0, math.min(1.0, u))

    return 1.0 - (1.0 - u) ^ (power or 2.6)
end

local LEVER_DOWN, LEVER_BACK = 500, 500

local function leverPull(holder, at, down)
    holder.pulledAt, holder.pullDown = at or GetGameTimer(), math.max(60, down or LEVER_DOWN)
end

local function leverAngle(holder, pulled, now)
    local t, down = now - holder.pulledAt, holder.pullDown or LEVER_DOWN

    if t < 0 then return 0.0 end
    if t < down then
        local u = t / down

        return pulled * u * u * (3.0 - 2.0 * u)
    end

    local u = (t - down) / LEVER_BACK

    if u >= 1.0 then
        holder.pulledAt = nil

        return 0.0
    end

    return pulled * (1.0 - ease(u, 3.0)) + math.sin(u * math.pi * 2.0) * 3.0 * (1.0 - u)
end

local function stockSounds()
    local A = casino.machineAudio

    if not A then return true end

    return not A.on() and not A.muted()
end

local function sound(frame, name, set, range)
    if not stockSounds() then return end

    PlaySoundFromCoord(-1, name, frame.o.x, frame.o.y, frame.o.z + 1.2, set, false, range or 20, false)
end

local function pegTick(s, here, lv)
    local A = casino.machineAudio

    if A and A.ui and A.ui("tick", s, 1, { lv = lv, page = true }) then return end
    if stockSounds() then PlaySoundFromCoord(-1, "NAV_UP_DOWN", here.x, here.y, here.z, "HUD_FRONTEND_DEFAULT_SOUNDSET", false, 10, false) end
end

local function ptfx(dict, name, where, scale)
    RequestNamedPtfxAsset(dict)

    local waited = 0

    while not HasNamedPtfxAssetLoaded(dict) and waited < 2000 do
        Wait(20)
        waited = waited + 20
    end

    UseParticleFxAssetNextCall(dict)
    StartParticleFxNonLoopedAtCoord(name, where.x, where.y, where.z, 0.0, 0.0, 0.0, scale or 1.0, false, false, false)
end

Parts.ptfx = ptfx

local F7 = {}

local STOP_DEG = 360.0 / 16.0
local FURNACE_DEG = 360.0 / 6.0
local REEL_SPEED = 900.0
local BOUNCE_MS = 140

local function f7Reel(s, index, model)
    local part = MS.PARTS.f7
    local reel = s.f7.reels[index]
    local base = index == 4 and part.furnace.at or part.reels[index]
    local frame = child(s.frame, base, "x", reel.angle)

    if reel.model ~= model then
        P.delete(reel.entity)
        reel.entity = prop(model, frame)
        reel.model = model
    else
        pose(reel.entity, frame)
    end
end

local function f7Models(s, index)
    local part = MS.PARTS.f7

    if index == 4 then return part.furnace.model, part.furnace.blur end

    return part.reel.model, part.reel.blur, part.reel.hot
end

function F7.spawn(s)
    local part = MS.PARTS.f7

    s.f7 = { reels = {}, needle = 0.0, needleTo = 0.0, lever = 0.0 }

    for index = 1, 4 do
        local stops = index == 4 and part.furnace.stops or part.reel.stops

        s.f7.reels[index] = { angle = ((s.place.id * 5 + index * 3) % stops) * (index == 4 and FURNACE_DEG or STOP_DEG), spinning = false, locked = 0 }
        f7Reel(s, index, (f7Models(s, index)))
    end

    s.f7.needleEntity = prop(part.needle.model, child(s.frame, part.needle.at, part.needle.axis, part.needle.from))
    s.f7.leverEntity = part.lever and prop(part.lever.model, child(s.frame, part.lever.at, "x", part.lever.rest or 0.0)) or nil

    for _, model in ipairs({ part.reel.blur, part.reel.hot, part.furnace.blur }) do RequestModel(joaat(model)) end
end

function F7.despawn(s)
    for _, reel in ipairs(s.f7 and s.f7.reels or {}) do P.delete(reel.entity) end

    if s.f7 then
        P.delete(s.f7.needleEntity)
        P.delete(s.f7.leverEntity)
    end
end

local function f7Rest(s, index)
    local reel = s.f7.reels[index]
    local base, blur, hot = f7Models(s, index)

    return (reel.locked > 0 and hot) or base, blur
end

function F7.spin(s, held)
    local keep = {}

    for _, index in ipairs(type(held) == "table" and held or {}) do keep[tonumber(index) or 0] = true end

    for index, reel in ipairs(s.f7.reels) do
        if type(held) == "table" and index <= 3 then
            if keep[index] and reel.locked <= 0 then reel.locked = 1 end
            if not keep[index] then reel.locked = 0 end
        end

        if reel.locked <= 0 then
            reel.spinning = true
            reel.stopAt = nil

            local _, blur = f7Rest(s, index)

            f7Reel(s, index, blur)
        end
    end
end

function F7.stop(s, index, stopIndex, fast)
    local reel = s.f7.reels[index]

    if not reel then return end

    local deg = index == 4 and FURNACE_DEG or STOP_DEG

    reel.spinning = false
    reel.angle = ((tonumber(stopIndex) or 1) - 1) * deg
    reel.bounceAt = not fast and GetGameTimer() or nil

    f7Reel(s, index, (f7Rest(s, index)))
end

function F7.lock(s, index, left)
    local reel = s.f7.reels[index]

    if not reel then return end

    reel.locked = tonumber(left) or 0

    if not reel.spinning then f7Reel(s, index, (f7Rest(s, index))) end
end

function F7.heat(s, level)
    local part = MS.PARTS.f7.needle

    s.f7.needleTo = part.from + (part.to - part.from) * math.max(0, math.min(3, tonumber(level) or 0)) / 3.0
end

function F7.pull(s, at, down)
    leverPull(s.f7, at, down)
end

function F7.state(s, state)
    if type(state) ~= "table" then return end

    for index, left in ipairs(type(state.locks) == "table" and state.locks or {}) do F7.lock(s, index, left) end

    if state.heat then F7.heat(s, state.heat) end
end

function F7.tick(s, dt, now)
    local part = MS.PARTS.f7
    local moving = false

    for index, reel in ipairs(s.f7.reels) do
        if reel.spinning then
            moving = true
            reel.angle = (reel.angle + REEL_SPEED * dt) % 360.0
            f7Reel(s, index, reel.model)
        elseif reel.bounceAt then
            local t = (now - reel.bounceAt) / BOUNCE_MS

            moving = true

            if t >= 1.0 then
                reel.bounceAt = nil
                pose(reel.entity, child(s.frame, index == 4 and part.furnace.at or part.reels[index], "x", reel.angle))
            else
                pose(reel.entity, child(s.frame, index == 4 and part.furnace.at or part.reels[index], "x", reel.angle + 5.0 * math.sin(t * math.pi)))
            end
        end
    end

    if math.abs(s.f7.needle - s.f7.needleTo) > 0.05 then
        moving = true
        s.f7.needle = s.f7.needle + (s.f7.needleTo - s.f7.needle) * math.min(1.0, dt * 3.0)
        pose(s.f7.needleEntity, child(s.frame, part.needle.at, part.needle.axis, s.f7.needle))
    end

    if s.f7.pulledAt and s.f7.leverEntity then
        local angle = leverAngle(s.f7, part.lever.pulled, now)

        moving = true
        pose(s.f7.leverEntity, child(s.frame, part.lever.at, "x", (part.lever.rest or 0.0) + angle))
    end

    return moving
end

local S3K = {}

local function s3kDrum(s)
    local part = MS.PARTS.s3k
    local own = part.games and part.games[s.game]

    return own or part.reel
end

local function s3kReel(s, index, model)
    local reel = s.s3k.reels[index]
    local frame = child(s.frame, MS.PARTS.s3k.reels[index], "x", reel.angle)

    if reel.model ~= model then
        P.delete(reel.entity)
        reel.entity = prop(model, frame)
        reel.model = model
    else
        pose(reel.entity, frame)
    end
end

function S3K.spawn(s)
    local part = MS.PARTS.s3k
    local drum = s3kDrum(s)

    s.s3k = { reels = {}, drum = drum, deg = 360.0 / (drum.stops or 24) }

    for index = 1, #part.reels do
        s.s3k.reels[index] = { angle = ((s.place.id * 7 + index * 5) % (drum.stops or 24)) * s.s3k.deg, spinning = false }
        s3kReel(s, index, drum.model)
    end

    s.s3k.leverEntity = part.lever and prop(drum.lever or part.lever.model, child(s.frame, part.lever.at, "x", part.lever.rest or 0.0)) or nil

    RequestModel(joaat(drum.blur))
end

function S3K.despawn(s)
    if not s.s3k then return end

    for _, reel in ipairs(s.s3k.reels) do P.delete(reel.entity) end

    P.delete(s.s3k.leverEntity)
end

function S3K.spin(s)
    for index, reel in ipairs(s.s3k.reels) do
        reel.spinning = true
        reel.bounceAt = nil
        s3kReel(s, index, s.s3k.drum.blur)
    end
end

function S3K.stop(s, index, stopIndex, fast)
    local reel = s.s3k.reels[index]

    if not reel then return end

    reel.spinning = false
    reel.angle = ((tonumber(stopIndex) or 1) - 1) * s.s3k.deg
    reel.bounceAt = not fast and GetGameTimer() or nil

    s3kReel(s, index, s.s3k.drum.model)
end

function S3K.lock() end
function S3K.heat() end
function S3K.state() end

function S3K.pull(s, at, down)
    leverPull(s.s3k, at, down)
end

function S3K.tick(s, dt, now)
    local part = MS.PARTS.s3k
    local moving = false

    for index, reel in ipairs(s.s3k.reels) do
        if reel.spinning then
            moving = true
            reel.angle = (reel.angle + REEL_SPEED * dt) % 360.0
            s3kReel(s, index, reel.model)
        elseif reel.bounceAt then
            local t = (now - reel.bounceAt) / BOUNCE_MS

            moving = true

            if t >= 1.0 then
                reel.bounceAt = nil
                pose(reel.entity, child(s.frame, part.reels[index], "x", reel.angle))
            else
                pose(reel.entity, child(s.frame, part.reels[index], "x", reel.angle + 4.0 * math.sin(t * math.pi)))
            end
        end
    end

    if s.s3k.pulledAt and s.s3k.leverEntity then
        local angle = leverAngle(s.s3k, part.lever.pulled, now)

        moving = true
        pose(s.s3k.leverEntity, child(s.frame, part.lever.at, "x", (part.lever.rest or 0.0) + angle))
    end

    return moving
end

local Vault = {}

local DOOR_OPEN_MS = 1400

local function doorFrame(s, name, angle)
    local door = MS.PARTS.vault.doors[name]

    return child(s.frame, door.at, "z", angle)
end

local function poseDoor(s, name)
    local v = s.vault.doors[name]
    local frame = doorFrame(s, name, v.angle)

    pose(v.entity, frame)
    pose(v.dial, child(frame, MS.PARTS.vault.dial.offset, "y", -v.dialAngle))
end

function Vault.spawn(s)
    local part = MS.PARTS.vault

    s.vault = { doors = {}, beaconAngle = 0.0 }

    for _, name in ipairs(part.order) do
        local frame = doorFrame(s, name, 0.0)
        local v = { angle = 0.0, to = 0.0, dialAngle = 0.0, dialTo = 0.0 }

        v.entity = prop(part.doors[name].model, frame)
        v.dial = prop(part.dial.model, child(frame, part.dial.offset, "y", 0.0))
        s.vault.doors[name] = v
    end

    s.vault.beacon = prop(part.beacon.model, child(s.frame, part.beacon.at, "z", 0.0))
end

function Vault.despawn(s)
    for _, v in pairs(s.vault and s.vault.doors or {}) do
        P.delete(v.entity)
        P.delete(v.dial)
    end

    if s.vault then P.delete(s.vault.beacon) end
end

function Vault.deposit(s, name, clicks)
    local v = s.vault.doors[name]

    if v then v.dialTo = v.dialTo + MS.PARTS.vault.dial.click * math.max(1, clicks or 3) end
end

function Vault.rattle(s, name)
    local v = s.vault.doors[name]

    if v then v.rattleAt = GetGameTimer() end

    s.vault.alarmTill = GetGameTimer() + 1500
end

function Vault.open(s, name, hold, fast)
    local v = s.vault.doors[name]

    if not v then return end

    v.to = MS.PARTS.vault.open
    v.closeAt = hold and GetGameTimer() + DOOR_OPEN_MS + hold or nil

    if fast then
        v.angle = v.to
        poseDoor(s, name)

        return
    end

    s.vault.alarmTill = GetGameTimer() + DOOR_OPEN_MS + (hold or 2600)
    ptfx("core", "ent_ray_finale_vault_sparks", at(s.frame, MS.PARTS.vault.doors[name].at + vector3(0.09, -0.05, 0.0)), 0.6)
end

function Vault.closeAll(s)
    for _, v in pairs(s.vault.doors) do
        v.to = 0.0
        v.closeAt = nil
    end
end

function Vault.tick(s, dt, now)
    local moving = false

    for name, v in pairs(s.vault.doors) do
        if v.closeAt and now >= v.closeAt then
            v.to = 0.0
            v.closeAt = nil
        end

        local before = v.angle

        if math.abs(v.angle - v.to) > 0.05 then
            local speed = (v.to < v.angle and 95.0 or 120.0) * dt

            v.angle = v.angle + math.max(-speed, math.min(speed, v.to - v.angle))
        end

        if math.abs(v.dialAngle - v.dialTo) > 0.05 then
            v.dialAngle = math.min(v.dialTo, v.dialAngle + MS.PARTS.vault.dial.click * dt * 6.0)
        end

        local shake = 0.0

        if v.rattleAt then
            local t = (now - v.rattleAt) / 1200.0

            if t >= 1.0 then v.rattleAt = nil else shake = math.sin(t * 60.0) * 2.5 * (1.0 - t) end
        end

        if before ~= v.angle or v.rattleAt or math.abs(v.dialAngle - v.dialTo) > 0.0 or shake ~= 0.0 then
            moving = true

            local frame = doorFrame(s, name, v.angle + shake)

            pose(v.entity, frame)
            pose(v.dial, child(frame, MS.PARTS.vault.dial.offset, "y", -v.dialAngle))
        end
    end

    if s.vault.alarmTill and now < s.vault.alarmTill then
        moving = true
        s.vault.beaconAngle = (s.vault.beaconAngle + 540.0 * dt) % 360.0
        pose(s.vault.beacon, child(s.frame, MS.PARTS.vault.beacon.at, "z", s.vault.beaconAngle))

        local beam = rotate(s.frame.y, s.frame.z, s.vault.beaconAngle)
        local from = at(s.frame, MS.PARTS.vault.beacon.at) + vector3(0.0, 0.0, 0.08)

        DrawSpotLight(from.x, from.y, from.z, beam.x, beam.y, -0.25, 255, 20, 20, 9.0, 6.0, 0.0, 22.0, 1.0)
        H.glow(from, { 255, 30, 30 }, 1.2, 3.0)
    end

    return moving
end

local Drop = {}

local paths = nil

local function loadPaths()
    if paths ~= nil then return paths end

    local text = LoadResourceFile(GetCurrentResourceName(), "data/drop_paths.json")
    local ok, data = pcall(json.decode, text or "")

    paths = ok and type(data) == "table" and type(data.pockets) == "table" and data or false

    if not paths then gg.print.warn("data/drop_paths.json is missing, so the Drop Zone ball cannot drop") end

    return paths
end

local PIN_MS = 160
local DROP_TICK_MS = 45
local DROP_TICK_LV = 0.5

local function posePin(s, open)
    local pin = MS.PARTS.drop.pin

    pose(s.drop.pin, child(s.frame, pin.at + vector3(0.0, pin.open * open, 0.0)))
end

function Drop.spawn(s)
    s.drop = {}
    s.drop.ball = prop(MS.PARTS.drop.ball.model, child(s.frame, MS.PARTS.drop.ball.gate))
    s.drop.pin = prop(MS.PARTS.drop.pin.model, child(s.frame, MS.PARTS.drop.pin.at))
end

function Drop.despawn(s)
    if not s.drop then return end

    P.delete(s.drop.ball)
    P.delete(s.drop.pin)
end

function Drop.drop(s, pocket, path, fast)
    local data = loadPaths()
    local list = data and data.pockets[tonumber(pocket) or 0]
    local points = list and list[math.max(1, math.min(#list, tonumber(path) or 1))]

    if not points or #points < 3 then return end

    if fast then
        local n = #points

        posePin(s, 1.0)
        pose(s.drop.ball, child(s.frame, vector3(points[n - 2] / 1000.0, points[n - 1] / 1000.0, points[n] / 1000.0)))

        return
    end

    s.drop.points, s.drop.hz, s.drop.startAt, s.drop.lastX = points, data.hz or 30, GetGameTimer(), nil
    s.drop.pinAt = GetGameTimer()
    sound(s.frame, "start_spin", MS.soundsOf(s.place.kind), 20)
end

function Drop.reset(s)
    s.drop.points, s.drop.pinAt = nil, nil
    posePin(s, 0.0)
    pose(s.drop.ball, child(s.frame, MS.PARTS.drop.ball.gate))
end

function Drop.tick(s, dt, now)
    local d = s.drop

    if d.pinAt then
        local u = (now - d.pinAt) / PIN_MS

        posePin(s, ease(u, 2.0))

        if u >= 1.0 then d.pinAt = nil end
    end

    if not d.points then return d.pinAt ~= nil end

    local count = #d.points // 3
    local f = (now - d.startAt) / 1000.0 * d.hz
    local i = math.floor(f)

    if i >= count - 1 then
        local n = count - 1

        pose(d.ball, child(s.frame, vector3(d.points[n * 3 + 1] / 1000.0, d.points[n * 3 + 2] / 1000.0, d.points[n * 3 + 3] / 1000.0)))
        d.points = nil
        sound(s.frame, "wheel_stop_on_prize", MS.soundsOf(s.place.kind), 20)

        return true
    end

    local t = f - i
    local a, b = i * 3, (i + 1) * 3
    local x = d.points[a + 1] + (d.points[b + 1] - d.points[a + 1]) * t
    local y = d.points[a + 2] + (d.points[b + 2] - d.points[a + 2]) * t
    local z = d.points[a + 3] + (d.points[b + 3] - d.points[a + 3]) * t

    pose(d.ball, child(s.frame, vector3(x / 1000.0, y / 1000.0, z / 1000.0)))

    local dx = x - (d.lastX or x)

    if d.lastDx and dx * d.lastDx < 0.0 and math.abs(dx) > 0.5 then
        if now - (d.tickAt or 0) >= DROP_TICK_MS then
            d.tickAt = now
            pegTick(s, at(s.frame, vector3(x / 1000.0, y / 1000.0, z / 1000.0)), DROP_TICK_LV)
        end
    end

    d.lastDx, d.lastX = dx ~= 0.0 and dx or d.lastDx, x

    return true
end

local Fall = {}

local SF = casino.starfall

local FALL_MOST = 20
local FALL_GOLD = 3
local GATE_OPEN_MS = 50
local GATE_HELD_MS = 120
local GATE_SHUT_MS = 120
local REFILL_MS = 140
local REFILL_FROM = 0.055
local SINK_AFTER = 600
local SINK_MS = 400
local SINK_DEPTH = 0.030
local GLINT_MS = 120
local GLINTS = 8
local TICK_MS = 70
local TICK_LV = 0.35
local LAMP_MS = 400
local LAMPS = 6
local LIGHTS_NEAR = 25.0

local LAMP = { range = 0.06, power = 0.9, z = 0.030 }

local GLINT = { 200, 220, 255 }
local WARM = { 255, 190, 90 }

local POCKET_COLOURS = { { 110, 140, 190 }, { 150, 90, 255 }, { 255, 60, 200 }, { 255, 190, 70 } }

function Fall.colourOf(k)
    local d = math.min(1.0, math.abs((tonumber(k) or 9) - 9) / 8) * (#POCKET_COLOURS - 1)
    local i = math.min(#POCKET_COLOURS - 2, math.floor(d))
    local a, b, f = POCKET_COLOURS[i + 1], POCKET_COLOURS[i + 2], d - i

    return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
end

local function chimeOf(mult)
    mult = tonumber(mult) or 0

    if mult < 10 then return "wheel_stop_clunk" end
    if mult < 50 then return "wheel_stop_on_prize" end
    if mult < 250 then return "small_win" end

    return "spin_wheel_win"
end

local function poseGate(s, open)
    local gate = MS.PARTS.fall.gate

    s.fall.open = open
    pose(s.fall.gate, child(s.frame, gate.at + vector3(0.0, gate.open * open, 0.0)))
end

local function park(s, ball)
    ball.path = nil

    if ball.entity and DoesEntityExist(ball.entity) then
        SetEntityVisible(ball.entity, false, false)
        pose(ball.entity, child(s.frame, MS.PARTS.fall.ball.gate))
    end
end

local function takeBall(s, gold)
    local f = s.fall
    local part = MS.PARTS.fall.ball
    local model = gold and part.gold or part.model
    local count, oldest = 0, nil

    for _, ball in ipairs(f.balls) do
        if ball.gold == gold then
            count = count + 1

            if not ball.path then return ball end
            if not oldest or ball.startAt < oldest.startAt then oldest = ball end
        end
    end

    local hash = joaat(model)

    if count < (gold and FALL_GOLD or FALL_MOST) and IsModelInCdimage(hash) then
        if HasModelLoaded(hash) then
            local entity = prop(model, child(s.frame, part.gate))

            if entity then
                local ball = { entity = entity, gold = gold }

                f.balls[#f.balls + 1] = ball

                return ball
            end
        else
            RequestModel(hash)
        end
    end

    return oldest
end

local function firstBounce(path)
    for i, seg in ipairs(path.segs) do
        if seg.kind == "bounce" then return i end
    end

    return #path.segs
end

local function poseBall(s, ball, ms)
    local x, y, z, roll, _, index = SF.at(ball.path, ms, ball.seg)
    local sinking = ms - ball.restMs - SINK_AFTER

    if sinking > 0 then z = z - SINK_DEPTH * ease(sinking / SINK_MS, 2.0) end

    pose(ball.entity, child(s.frame, vector3(x, y, z), "y", math.deg(roll)))

    return x, y, z, index
end

function Fall.spawn(s)
    local part = MS.PARTS.fall

    s.fall = { balls = {}, glints = {}, lamps = {}, open = 0.0, tickAt = 0 }
    s.fall.gate = prop(part.gate.model, child(s.frame, part.gate.at))
    s.fall.waiting = prop(part.ball.model, child(s.frame, part.ball.gate))

    local gold = prop(part.ball.gold, child(s.frame, part.ball.gate))

    if gold then
        SetEntityVisible(gold, false, false)
        s.fall.balls[1] = { entity = gold, gold = true }
    end
end

function Fall.despawn(s)
    if not s.fall then return end

    for _, ball in ipairs(s.fall.balls) do P.delete(ball.entity) end

    P.delete(s.fall.gate)
    P.delete(s.fall.waiting)
end

function Fall.drop(s, ev, elapsed, toRest)
    local f = s.fall

    if not f then return end

    local path = SF.path(ev.bits, ev.seed, ev.turbo == true)
    local restMs = SF.restMs(path)

    elapsed = math.max(0, math.floor(tonumber(elapsed) or 0))

    if toRest then elapsed = math.max(elapsed, restMs) end
    if elapsed >= restMs + SINK_AFTER + SINK_MS then return end

    local ball = takeBall(s, ev.gold == true)

    if not ball then return end

    local now = GetGameTimer()
    local _, _, _, _, _, index = SF.at(path, elapsed)

    ball.path, ball.restMs, ball.startAt, ball.seg = path, restMs, now - elapsed, index
    ball.landIndex, ball.mult = firstBounce(path), tonumber(ev.mult) or 0

    SetEntityVisible(ball.entity, true, false)
    poseBall(s, ball, elapsed)

    if elapsed < GATE_OPEN_MS + GATE_HELD_MS then
        f.gateAt, f.openFrom = now - elapsed, f.open
        f.refillAt = f.gateAt + GATE_OPEN_MS + GATE_HELD_MS + GATE_SHUT_MS

        if f.waiting then SetEntityVisible(f.waiting, false, false) end
    end
end

function Fall.skip(s)
    local f = s.fall

    if not f then return end

    local now = GetGameTimer()

    for _, ball in ipairs(f.balls) do
        if ball.path and now - ball.startAt < ball.restMs then
            ball.startAt = now - ball.restMs
            ball.seg = #ball.path.segs + 1
            poseBall(s, ball, ball.restMs)
        end
    end
end

local function glint(s, pin, now)
    local list = s.fall.glints

    list[#list + 1] = { at = at(s.frame, vector3(pin.x, 0.010, pin.z)), from = now }

    if #list > GLINTS then table.remove(list, 1) end
end

local function landed(s, ball, now, near)
    local f = s.fall
    local spot = at(s.frame, vector3(SF.pocketX(ball.path.k), SF.PLANE, SF.REST + LAMP.z))

    if stockSounds() then PlaySoundFromCoord(-1, chimeOf(ball.mult), spot.x, spot.y, spot.z, MS.soundsOf(s.place.kind), false, 20, false) end

    if near then
        f.lamps[#f.lamps + 1] = { at = spot, colour = Fall.colourOf(ball.path.k), from = now }

        if #f.lamps > LAMPS then table.remove(f.lamps, 1) end
    end
end

function Fall.tick(s, dt, now)
    local f = s.fall

    if not f then return false end

    local moving = false
    local near = #(casino.here() - s.frame.o) < LIGHTS_NEAR

    if f.gateAt then
        local t = now - f.gateAt
        local shut = t - GATE_OPEN_MS - GATE_HELD_MS

        if t < GATE_OPEN_MS then
            poseGate(s, f.openFrom + (1.0 - f.openFrom) * ease(t / GATE_OPEN_MS, 2.0))
        elseif shut < 0 then
            poseGate(s, 1.0)
        else
            poseGate(s, 1.0 - ease(shut / GATE_SHUT_MS, 2.0))
        end

        if shut >= GATE_SHUT_MS then
            f.gateAt = nil
            poseGate(s, 0.0)
        end

        moving = true
    end

    if f.refillAt then
        moving = true

        if now >= f.refillAt and not f.gateAt then
            local u = (now - f.refillAt) / REFILL_MS

            if f.waiting then
                SetEntityVisible(f.waiting, true, false)
                pose(f.waiting, child(s.frame, MS.PARTS.fall.ball.gate + vector3(0.0, 0.0, REFILL_FROM * (1.0 - ease(u, 2.0)))))
            end

            if u >= 1.0 then f.refillAt = nil end
        end
    end

    for _, ball in ipairs(f.balls) do
        if ball.path then
            local ms = now - ball.startAt

            if ms >= ball.restMs + SINK_AFTER + SINK_MS then
                park(s, ball)
            else
                moving = true

                local x, y, z, index = poseBall(s, ball, ms)
                local segs = ball.path.segs

                for i = ball.seg + 1, math.min(index, #segs) do
                    local pin = segs[i].pin

                    if pin then
                        if near then glint(s, pin, now) end

                        if now - f.tickAt >= TICK_MS then
                            f.tickAt = now
                            pegTick(s, at(s.frame, vector3(pin.x, SF.PLANE, pin.z)), TICK_LV)
                        end
                    end

                    if i == ball.landIndex then landed(s, ball, now, near) end
                end

                ball.seg = math.max(ball.seg, index)

                if ball.gold and near then
                    local here = at(s.frame, vector3(x, y - 0.03, z))

                    DrawLightWithRange(here.x, here.y, here.z, WARM[1], WARM[2], WARM[3], 0.25, 1.6)
                end
            end
        end
    end

    for i = #f.glints, 1, -1 do
        local g = f.glints[i]
        local u = (now - g.from) / GLINT_MS

        if u >= 1.0 or not near then
            table.remove(f.glints, i)
        else
            moving = true
            DrawLightWithRange(g.at.x, g.at.y, g.at.z, GLINT[1], GLINT[2], GLINT[3], 0.10, 3.0 * (1.0 - u))
        end
    end

    for i = #f.lamps, 1, -1 do
        local l = f.lamps[i]
        local u = (now - l.from) / LAMP_MS

        if u >= 1.0 or not near then
            table.remove(f.lamps, i)
        else
            moving = true
            DrawLightWithRange(l.at.x, l.at.y, l.at.z, l.colour[1], l.colour[2], l.colour[3], LAMP.range, LAMP.power * (1.0 - u) * (1.0 - u))
        end
    end

    return moving
end

Parts.f7, Parts.s3k, Parts.vault, Parts.drop, Parts.fall = F7, S3K, Vault, Drop, Fall

local BY_CABINET = { f7 = F7, s3k = S3K, vault = Vault, drop = Drop, fall = Fall }

function Parts.spawn(s, cabinet)
    s.frame = frameOf(s.place)
    s.partsOf = BY_CABINET[cabinet]

    if s.partsOf then s.partsOf.spawn(s) end
end

function Parts.despawn(s)
    if s.partsOf then s.partsOf.despawn(s) end
end

local moving = {}
local last = nil

-- Runs only while a machine's moving parts are moving (or settling, every 33 ms); parked (no thread) otherwise.
local loop = casino.places.loop("Machine parts", function()
    if not next(moving) then
        last = nil

        return nil
    end

    local now = GetGameTimer()
    local dt = math.min(0.1, (now - (last or now)) / 1000.0)

    last = now

    local frames = false

    for s in pairs(moving) do
        local ok, still = true, false

        if not s.gone and s.partsOf then ok, still = pcall(s.partsOf.tick, s, dt, now) end

        if not ok then casino.machines.fail("Machine parts", still) still = false end

        if not still then moving[s] = nil elseif still ~= "idle" then frames = true end
    end

    return frames and 0 or next(moving) and 33 or nil
end)

function Parts.wake(s)
    if s.partsOf then
        moving[s] = true
        loop.wake()
    end
end

function Parts.pull(s, at, down)
    if not (s.partsOf and s.partsOf.pull) then return end

    s.partsOf.pull(s, at, down)
    moving[s] = true
    loop.wake()
end
