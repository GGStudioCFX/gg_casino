casino = casino or {}

local H = {}
casino.hands = H

local function v(x, y, z) return vector3(x, y, z) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function cross(a, b) return v(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end

local function norm(a)
    local l = #a

    return l > 1e-6 and a * (1.0 / l) or a
end

H.dot, H.cross, H.norm = dot, cross, norm

local STICK = 0.55
local SPRITES = { press = 5, grab = 3, hold = 4 }

local KEEP_MS = 250

local point = { x = 0.5, y = 0.5 }
local given = { x = 0.5, y = 0.5 }
local wasDown = false
local pressing = false
local sprite = 1
local kindNow = nil
local clicks = {}
local cancelled = false
local hiddenNow = false
local readFrame = nil
local askedAt = 0
local reading = false

local function clamp01(n) return math.max(0.0, math.min(1.0, n)) end

local function keep(kind)
    clicks[#clicks + 1] = { kind = kind, x = point.x, y = point.y }
end

local function read()
    local frame = GetFrameCount()

    if frame == readFrame then return end

    readFrame = frame

    DisableAllControlActions(0)
    DisableControlAction(0, 200, true)

    if IsDisabledControlJustPressed(0, 200) or (IsDisabledControlJustPressed(0, 177) and not IsDisabledControlJustPressed(0, 25)) then cancelled = true end

    local x, y, down
    local clicked = false

    if IsUsingKeyboard(0) then
        x, y = GetDisabledControlNormal(0, 239), GetDisabledControlNormal(0, 240)
        down = IsDisabledControlPressed(0, 24) or IsDisabledControlPressed(0, 237)
        clicked = IsDisabledControlJustPressed(0, 24) or IsDisabledControlJustPressed(0, 237)
    else
        local step = STICK * GetFrameTime()

        x = clamp01(point.x + GetDisabledControlNormal(0, 1) * step)
        y = clamp01(point.y + GetDisabledControlNormal(0, 2) * step * GetAspectRatio(false))
        down = IsDisabledControlPressed(0, 24) or IsDisabledControlPressed(0, 201)
        SetCursorLocation(x, y)
    end

    local lock = casino.seatLock
    local pointing = lock ~= nil and lock.pointing ~= nil and lock.pointing()

    if pointing then
        lock.cursor(hiddenNow and "none" or kindNow)
    elseif not hiddenNow then
        SetMouseCursorActiveThisFrame()
        SetMouseCursorSprite(sprite)
    end

    point.x, point.y = x, y

    if (clicked or down) and not pressing then
        pressing = true
        keep("press")
    elseif pressing and not clicked and not down then
        pressing = false
        keep("release")
    end
    if IsDisabledControlJustPressed(0, 25) then keep("drop") end

    wasDown = down
end

function H.input(hidden)
    hiddenNow, askedAt = hidden == true, GetGameTimer()
    read()

    if not reading then
        reading = true

        CreateThread(function()
            while GetGameTimer() - askedAt < KEEP_MS do
                read()
                Wait(0)
            end

            reading, clicks, cancelled = false, {}, false
        end)
    end

    local click = table.remove(clicks, 1)

    if click and click.kind ~= "release" and casino.escape and casino.escape.open() then click = nil end

    local kind = click and click.kind
    local x, y = click and click.x or point.x, click and click.y or point.y
    local dx, dy = x - given.x, y - given.y
    local cancel = cancelled

    given.x, given.y, cancelled = x, y, false

    return {
        x = x, y = y, dx = dx, dy = dy, down = wasDown, pressed = kind == "press", released = kind == "release", cancel = cancel,
        drop = kind == "drop",
    }
end

function H.cursor(kind)
    sprite, kindNow = SPRITES[kind] or 1, SPRITES[kind] and kind or nil

    local lock = casino.seatLock

    if lock and lock.pointing and lock.pointing() then
        lock.cursor(hiddenNow and "none" or kindNow)
    else
        SetMouseCursorSprite(sprite)
    end
end

function H.kind()
    return kindNow
end

function H.stay()
    if reading then askedAt = GetGameTimer() end
end

function H.reset(x, y)
    wasDown, pressing, sprite, kindNow, clicks = true, true, 1, nil, {}
    point.x, point.y = x or 0.5, y or 0.5
    given.x, given.y = point.x, point.y

    SetCursorLocation(point.x, point.y)
end

function H.hold(x, y)
    point.x, point.y = x, y
    given.x, given.y = x, y

    SetCursorLocation(x, y)
end

local outlined, outlinedAlpha = nil, nil

function H.outline(entity, alpha)
    if entity and GetEntityType(entity) == 1 then entity = nil end

    alpha = entity and (alpha or 140) or nil

    if entity == outlined and alpha == outlinedAlpha then
        if entity then
            SetEntityDrawOutlineShader(1)
            SetEntityDrawOutlineColor(255, 255, 255, alpha)
        end

        return
    end
    if outlined and outlined ~= entity and DoesEntityExist(outlined) then SetEntityDrawOutline(outlined, false) end

    outlined, outlinedAlpha = entity, alpha

    if entity and DoesEntityExist(entity) then
        SetEntityDrawOutlineShader(1)
        SetEntityDrawOutlineColor(255, 255, 255, alpha)
        SetEntityDrawOutline(entity, true)
    end
end

function H.outlined() return outlined, outlinedAlpha end

local seen = {}
local SEEN_MS = 250

function H.centre(entity)
    local low, high = GetModelDimensions(GetEntityModel(entity))

    return GetOffsetFromEntityInWorldCoords(entity, (low.x + high.x) * 0.5, (low.y + high.y) * 0.5, (low.z + high.z) * 0.5)
end

local SEEN_STILL_MS, SEEN_STILL_M = 1500, 0.05

function H.sees(point, key)
    local now = GetGameTimer()
    local kept = key and seen[key]

    if kept and now - kept.at < SEEN_MS then return kept.ok end

    local from = GetFinalRenderedCamCoord()

    if kept and now - kept.at < SEEN_STILL_MS and #(from - kept.from) < SEEN_STILL_M then return kept.ok end
    if type(point) == "function" then point = point() end

    local probe = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, point.x, point.y, point.z, 1, PlayerPedId(), 7)
    local _, hit = GetShapeTestResult(probe)
    local ok = not (hit == true or hit == 1)

    if key then seen[key] = { at = now, ok = ok, from = from } end

    return ok
end

function H.seesEntity(entity, key)
    if entity == nil or not DoesEntityExist(entity) then return false end
    if H.sees(function() return H.centre(entity) end, key) then return true end

    return H.sees(function()
        local low, high = GetModelDimensions(GetEntityModel(entity))

        return GetOffsetFromEntityInWorldCoords(entity, (low.x + high.x) * 0.5, (low.y + high.y) * 0.5, high.z - 0.05)
    end, key and (key .. ":top") or nil)
end

function H.aim(cam, eye, aim)
    local d = aim - eye
    local flat = math.sqrt(d.x * d.x + d.y * d.y)

    SetCamCoord(cam, eye.x, eye.y, eye.z)
    SetCamRot(cam, math.deg(math.atan(d.z, flat)), 0.0, math.deg(math.atan(-d.x, d.y)), 2)
end

local PAN_SPEED = 70.0
local PAN_LEFT, PAN_RIGHT = 34, 35

function H.pan(pan, eye, aim, limit)
    local yaw = pan.yaw or 0.0
    local cam = H.view.cam()

    if not cam or not limit or limit <= 0 then return yaw end

    local step = GetFrameTime() * PAN_SPEED

    if IsDisabledControlPressed(0, PAN_LEFT) then yaw = yaw + step end
    if IsDisabledControlPressed(0, PAN_RIGHT) then yaw = yaw - step end

    yaw = math.max(-limit, math.min(limit, yaw))

    if yaw == pan.yaw and pan.cam == cam then return yaw end

    pan.yaw, pan.cam = yaw, cam

    local r = math.rad(yaw)
    local c, sn = math.cos(r), math.sin(r)
    local d = aim - eye

    H.aim(cam, eye, eye + v(d.x * c - d.y * sn, d.x * sn + d.y * c, d.z))

    return yaw
end

function H.basis(cam)
    local rot = GetCamRot(cam, 2)
    local rx, rz = math.rad(rot.x), math.rad(rot.z)
    local forward = v(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
    local right = v(math.cos(rz), math.sin(rz), 0.0)

    return forward, right, cross(right, forward)
end

function H.screen(at)
    local on, x, y = GetScreenCoordFromWorldCoord(at.x, at.y, at.z)

    if on then return x, y end
end

local function through(origin, forward, right, up, fov, x, y, keep, frame)
    local tx, ty

    if keep and keep.fov == fov and frame and frame >= keep.frame and frame - keep.frame < 60 then
        return origin, norm(forward + right * ((x - 0.5) * 2.0 * keep.tx) + up * ((0.5 - y) * 2.0 * keep.ty))
    end

    local ax = H.screen(origin + forward + right * 0.2)
    local _, ay = H.screen(origin + forward + up * 0.2)

    if ax and ay and ax > 0.5 and ay < 0.5 then
        tx, ty = 0.1 / (ax - 0.5), 0.1 / (0.5 - ay)

        if keep then keep.fov, keep.frame, keep.tx, keep.ty = fov, frame, tx, ty end
    else
        ty = math.tan(math.rad(fov) / 2.0)
        tx = ty * GetAspectRatio(false)
    end

    return origin, norm(forward + right * ((x - 0.5) * 2.0 * tx) + up * ((0.5 - y) * 2.0 * ty))
end

function H.ray(cam, x, y)
    local forward, right, up = H.basis(cam)

    return through(GetCamCoord(cam), forward, right, up, GetCamFov(cam), x, y)
end

function H.gap(input, at)
    local x, y = H.screen(at)

    if not x then return math.huge end

    local aspect = GetAspectRatio(false)

    return math.sqrt(((x - input.x) * aspect) ^ 2 + (y - input.y) ^ 2)
end

function H.onPlane(origin, dir, at, normal)
    local d = dot(dir, normal)

    if math.abs(d) < 1e-5 then return nil end

    local t = dot(at - origin, normal) / d

    if t < 0 then return nil end

    return origin + dir * t
end

local rightSign = nil

function H.frame(entity)
    local forward, right, up, o = GetEntityMatrix(entity)

    if not (right and up) then
        o = GetEntityCoords(entity)

        return GetOffsetFromEntityInWorldCoords(entity, 1.0, 0.0, 0.0) - o, GetOffsetFromEntityInWorldCoords(entity, 0.0, 1.0, 0.0) - o,
            GetOffsetFromEntityInWorldCoords(entity, 0.0, 0.0, 1.0) - o, o
    end

    if rightSign == nil and #right > 1e-6 then rightSign = dot(right, cross(forward, up)) < 0.0 and -1.0 or 1.0 end
    if rightSign == -1.0 then right = right * -1.0 end

    return right, forward, up, o
end

local FACES = { xlow = "left", xhigh = "right", ylow = "front", yhigh = "back", zlow = "bottom", zhigh = "top" }

local function slab(lo, ld, low, high, tmin, tmax, face, nameLow, nameHigh)
    if math.abs(ld) < 1e-6 then
        if lo < low or lo > high then return nil end

        return tmin, tmax, face
    end

    local t1, t2, side = (low - lo) / ld, (high - lo) / ld, nameLow

    if t1 > t2 then t1, t2, side = t2, t1, nameHigh end
    if t1 > tmin then tmin, face = t1, side end
    if t2 < tmax then tmax = t2 end
    if tmin > tmax then return nil end

    return tmin, tmax, face
end

local function hitIn(ax, ay, az, o, origin, dir, low, high)
    local rel = origin - o
    local lx, ly, lz = dot(rel, ax), dot(rel, ay), dot(rel, az)
    local dx, dy, dz = dot(dir, ax), dot(dir, ay), dot(dir, az)
    local tmin, tmax, face = -math.huge, math.huge, nil

    tmin, tmax, face = slab(lx, dx, low.x, high.x, tmin, tmax, face, "xlow", "xhigh")
    if not tmin then return nil end
    tmin, tmax, face = slab(ly, dy, low.y, high.y, tmin, tmax, face, "ylow", "yhigh")
    if not tmin then return nil end
    tmin, tmax, face = slab(lz, dz, low.z, high.z, tmin, tmax, face, "zlow", "zhigh")
    if not tmin then return nil end

    if tmin < 0 or not face then return nil end

    return origin + dir * tmin, FACES[face], v(lx + dx * tmin, ly + dy * tmin, lz + dz * tmin)
end

function H.hitBox(entity, origin, dir, boxLow, boxHigh)
    local low, high = boxLow, boxHigh

    if not low then low, high = GetModelDimensions(GetEntityModel(entity)) end

    local ax, ay, az, o = H.frame(entity)

    return hitIn(ax, ay, az, o, origin, dir, low, high)
end

function H.pose(entity, at, y, z, scale)
    local x = cross(y, z)
    local s = scale or 1.0

    SetEntityMatrix(entity, y.x * s, y.y * s, y.z * s, x.x * s, x.y * s, x.z * s, z.x * s, z.y * s, z.z * s, at.x, at.y, at.z)
end

function H.stretch(entity, at, y, z, sy)
    local x = cross(y, z)

    SetEntityMatrix(entity, y.x * sy, y.y * sy, y.z * sy, x.x, x.y, x.z, z.x, z.y, z.z, at.x, at.y, at.z)
end

function H.glow(at, colour, range, intensity)
    DrawLightWithRange(at.x, at.y, at.z, colour[1], colour[2], colour[3], range or 0.3, intensity or 2.0)
end

local sizes = {}

local function sizeOf(entity)
    local model = GetEntityModel(entity)

    if not sizes[model] then
        local low, high = GetModelDimensions(model)

        sizes[model] = { low = low, high = high }
    end

    return sizes[model]
end

local NEAR_STALE_MS = 150

local nearDeg, nearFrame, nearAt = math.huge, -1, 0

local function frameNow()
    return GetFrameCount and GetFrameCount() or GetGameTimer()
end

local function noteNear(deg)
    local frame = frameNow()

    if frame ~= nearFrame then
        nearFrame, nearDeg = frame, deg
    elseif deg < nearDeg then
        nearDeg = deg
    end

    nearAt = GetGameTimer()
end

local function angle(a, b)
    local la, lb = #a, #b

    if la < 1e-6 or lb < 1e-6 then return 180.0 end

    return math.deg(math.acos(math.max(-1.0, math.min(1.0, dot(a, b) / (la * lb)))))
end

local function clampTo(value, low, high)
    return math.max(low, math.min(high, value))
end

local function boxDeg(f, origin, dir, low, high)
    local ax, ay, az, o = f[1], f[2], f[3], f[4]
    local rel = origin - o
    local lo = v(dot(rel, ax), dot(rel, ay), dot(rel, az))
    local ld = v(dot(dir, ax), dot(dir, ay), dot(dir, az))
    local mid = (low + high) * 0.5
    local t = math.max(0.0, dot(mid - lo, ld) / math.max(1e-6, dot(ld, ld)))
    local at = lo + ld * t
    local near = v(clampTo(at.x, low.x, high.x), clampTo(at.y, low.y, high.y), clampTo(at.z, low.z, high.z))

    return angle(ld, near - lo)
end

function H.near()
    if GetGameTimer() - nearAt > NEAR_STALE_MS then return nil end

    return nearDeg
end

local underFrame, underFrames, underAlive, underBoxes = -1, {}, {}, {}

function H.under(input, parts)
    local origin, dir = H.rayFrom(input)
    local best, bestScore, bestAt, bestExact = nil, math.huge, nil, false
    local frame = frameNow()

    if frame ~= underFrame then underFrame, underFrames, underAlive, underBoxes = frame, {}, {}, {} end

    local frames, alive, boxes = underFrames, underAlive, underBoxes

    local function exists(entity)
        local yes = alive[entity]

        if yes == nil then
            yes = DoesEntityExist(entity)
            alive[entity] = yes
        end

        return yes
    end

    local function frameOf(entity)
        local fr = frames[entity]

        if not fr then
            local ax, ay, az, o = H.frame(entity)

            fr = { ax, ay, az, o }
            frames[entity] = fr
        end

        return fr
    end

    local function boxOf(entity)
        local size = boxes[entity]

        if not size then
            size = sizeOf(entity)
            boxes[entity] = size
        end

        return size
    end

    for _, part in ipairs(parts) do
        local hit, exact, score

        if part.entity then
            if exists(part.entity) then
                local low, high = part.low, part.high

                if not low then
                    local size = boxOf(part.entity)

                    low, high = size.low, size.high
                end

                local pad = part.pad or 0.0
                local grow = type(pad) == "number" and vector3(pad, pad, pad) or pad
                local fr = frameOf(part.entity)

                hit = hitIn(fr[1], fr[2], fr[3], fr[4], origin, dir, low - grow, high + grow)

                if hit then
                    exact = #grow <= 0.0 or hitIn(fr[1], fr[2], fr[3], fr[4], origin, dir, low, high) ~= nil

                    if exact then
                        score = #(hit - origin)
                    else
                        local mid = fr[4] + fr[1] * ((low.x + high.x) * 0.5) + fr[2] * ((low.y + high.y) * 0.5) + fr[3] * ((low.z + high.z) * 0.5)
                        local t = dot(mid - origin, dir)

                        score = #(origin + dir * t - mid)
                    end
                end
            end
        elseif part.at then
            local t = dot(part.at - origin, dir)

            if t > 0 and #(origin + dir * t - part.at) <= (part.radius or 0.02) then
                hit, exact, score = origin + dir * t, true, t
            end
        end

        if hit and ((exact and not bestExact) or (exact == bestExact and score < bestScore)) then
            best, bestScore, bestAt, bestExact = part, score, hit, exact
        end
    end

    if best and best.lit ~= false then
        noteNear(0.0)
    else
        local least = math.huge

        for _, part in ipairs(parts) do
            if part.lit ~= false then
                local deg = nil

                if part.entity and exists(part.entity) then
                    local low, high = part.low, part.high

                    if not low then
                        local size = boxOf(part.entity)

                        low, high = size.low, size.high
                    end

                    local pad = part.pad or 0.0
                    local grow = type(pad) == "number" and vector3(pad, pad, pad) or pad

                    deg = boxDeg(frameOf(part.entity), origin, dir, low - grow, high + grow)
                elseif part.at then
                    local to = part.at - origin
                    local far = #to

                    if far > 1e-6 then deg = math.max(0.0, angle(dir, to) - math.deg(math.atan((part.radius or 0.02) / far))) end
                end

                if deg and deg < least then least = deg end
            end
        end

        noteNear(least)
    end

    return best, bestAt
end

local BONES = { 31086, 24818, 11816 }
local CLEAR = 0.75

local hidden = nil

local function nearPed(ped, at)
    for _, bone in ipairs(BONES) do
        if #(at - GetPedBoneCoords(ped, bone, 0.0, 0.0, 0.0)) < CLEAR then return true end
    end

    return false
end

local function heldBy(ped)
    local out = {}
    local weapon = GetCurrentPedWeaponEntityIndex(ped)

    if weapon and weapon ~= 0 then out[#out + 1] = weapon end

    for _, object in ipairs(GetGamePool("CObject")) do
        if IsEntityAttachedToEntity(object, ped) then out[#out + 1] = object end
    end

    return out
end

local function hide(from)
    if hidden then
        hidden.showFrom, hidden.till = nil, nil

        return
    end

    hidden = { from = from, held = {}, scannedAt = 0 }

    local mine = hidden

    CreateThread(function()
        while hidden == mine do
            local ped, now = PlayerPedId(), GetGameTimer()

            if now - mine.scannedAt > 500 then mine.held, mine.scannedAt = heldBy(ped), now end

            local on

            if mine.till then
                on = now < mine.till and (now < mine.showFrom or nearPed(ped, GetFinalRenderedCamCoord()))

                if now >= mine.till or not on then
                    hidden = nil

                    break
                end
            else
                on = now >= mine.from or nearPed(ped, GetFinalRenderedCamCoord())
            end

            if on then
                SetEntityLocallyInvisible(ped)

                for _, entity in ipairs(mine.held) do
                    if DoesEntityExist(entity) then SetEntityLocallyInvisible(entity) end
                end
            end

            Wait(0)
        end
    end)
end

local function show(ms)
    if not hidden then return end

    local now = GetGameTimer()

    hidden.showFrom, hidden.till = now + math.floor(ms * 0.5), now + ms + 300
end

H.hidden = function() return hidden ~= nil end

local view = nil

H.view = {}

local QUIET_MS = 400
local quiet = false

local function noPause()
    if quiet then return end

    quiet = true

    CreateThread(function()
        local clearAt = nil

        while true do
            DisableControlAction(0, 199, true)
            DisableControlAction(0, 200, true)
            SetPauseMenuActive(false)

            local now = GetGameTimer()

            if view or IsDisabledControlPressed(0, 199) or IsDisabledControlPressed(0, 200) then
                clearAt = nil
            elseif not clearAt then
                clearAt = now + QUIET_MS
            elseif now >= clearAt then
                break
            end

            Wait(0)
        end

        quiet = false
    end)
end

function H.view.open(eye, aim, fov, ms, keepPed, late)
    local cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", eye.x, eye.y, eye.z, 0.0, 0.0, 0.0, fov or 45.0, false, 0)

    SetCamNearClip(cam, 0.02)
    H.aim(cam, eye, aim)
    gg.cleanup.track(cam, "cam")

    if view then
        SetCamActiveWithInterp(cam, view, ms or 600, 1, 1)

        local old = view

        SetTimeout((ms or 600) + 100, function()
            gg.cleanup.forget(old, "cam")
            DestroyCam(old, false)
        end)

        if keepPed then
            show(ms or 600)
        else
            hide(late and GetGameTimer() + math.floor((ms or 600) * 0.45) or 0)
        end
    else
        SetCamActive(cam, true)
        RenderScriptCams(true, true, ms or 600, true, true)

        if not keepPed then hide(GetGameTimer() + math.floor((ms or 600) * 0.45)) end
    end

    view = cam
    noPause()

    return cam
end

function H.view.cam() return view end

function H.view.ped(on, ms)
    if on then show(ms or 0) else hide(0) end
end

function H.view.close(ms)
    if not view then return end

    local old = view

    view = nil
    RenderScriptCams(false, true, ms or 600, true, true)
    show(ms or 600)

    SetTimeout((ms or 600) + 100, function()
        gg.cleanup.forget(old, "cam")
        DestroyCam(old, false)
    end)
end

local rayFrame, rayX, rayY, rayOrigin, rayDir = -1

function H.rayFrom(input)
    local frame = GetFrameCount()

    if frame == rayFrame and input.x == rayX and input.y == rayY then return rayOrigin, rayDir end

    rayFrame, rayX, rayY = frame, input.x, input.y
    rayOrigin, rayDir = H.rayNow(input, frame)

    return rayOrigin, rayDir
end

local rayScale = { fov = nil, frame = 0 }

function H.rayNow(input, frame)
    local rot = GetFinalRenderedCamRot(2)
    local rx, rz = math.rad(rot.x), math.rad(rot.z)
    local forward = v(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
    local right = v(math.cos(rz), math.sin(rz), 0.0)

    return through(GetFinalRenderedCamCoord(), forward, right, cross(right, forward), GetFinalRenderedCamFov(), input.x, input.y,
        frame and rayScale or nil, frame)
end

local BUSY = {
    "seats", "machinePlay", "wheelSpin", "wheelEditor", "cageWindow", "slips", "placer",
}

function casino.engaged()
    for _, name in ipairs(BUSY) do
        local mod = casino[name]

        if mod and mod.busy and mod.busy() then return true end
    end

    if H.view.cam() then return true end

    local ped = PlayerPedId()

    if IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) or IsPauseMenuActive() or IsNuiFocused() then return true end

    return casino.down ~= nil and casino.down.now()
end
