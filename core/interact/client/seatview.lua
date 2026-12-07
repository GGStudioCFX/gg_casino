casino = casino or {}

local H = casino.hands

local V = {}

casino.seatView = V

local FOV = 62.0
local SHOW_FOV = 70.0
local ZOOM = { 0.60, 1.20 }
local ZOOM_STEP = 0.08
local YAW = 70.0
local PITCH = { -86.0, 62.0 }
local SHOW_MOST = 72.0
local MOUSE = 4.5
local HELD_TURN = 100.0
local OPEN_ZOOM = 1.2
local PAD = 110.0
local KEY_RATE = 70.0
local EASE = 7.0
local SHOW_PITCH = 48.0
local LEAN = 0.45
local GLIDE_MS = 1100
local LEAN_PART = 0.625
local DRAG = 1.0 / 90.0

local HEAD = 31086
local EYE_UP = vector3(0.0, 0.0, 0.06)
local EYE_LOW, EYE_HIGH = vector3(-0.18, -1.05, 1.05), vector3(0.18, -0.40, 1.60)
local EYE_DEFAULT = vector3(0.0, -0.70, 1.30)
local BACK, RISE = 0.16, 0.05
local REACH, DROP = 0.28, 0.06
local NEAR = { 0.34, 0.20 }
local FACE, NEAR_MOST = 0.17, 0.60
local OPEN_MS = 900
local NEAR_BACK = 8.0
local RAMP, DECK_CLEAR = 0.02, 0.15

local NECK = 39317
local SKULL_UP, SKULL = 0.06, 0.22

local TORSO = {
    { bone = 39317, front = 0.08 },
    { bone = 64729, front = 0.07 },
    { bone = 24818, front = 0.16, female = 0.22 },
    { bone = 24817, front = 0.16, female = 0.20 },
    { bone = 45509, front = 0.07 },
    { bone = 40269, front = 0.07 },
}
local CLEAR, PUSH_MOST = 0.04, 0.25

local DOWN_LEAST = -45.0
local FIXED_NEAR = 0.05

local SCREEN = vector3(0.0, 0.05, 1.40)
local DECK = vector3(0.0, -0.27, 0.95)

local KEYS = {
    up    = { 32 },
    down  = { 33 },
    left  = { 34, 174 },
    right = { 35, 175 },
    swap  = 0,
    zoomIn = 241, zoomOut = 242,
}

V.KEYS = KEYS

local LETTERS = { left = { 34 }, right = { 35 } }

local RING_GONE_MS = 150
local NEAR_DEG = 9.0
local CLOSE_DEG = 2.5
V.RING_ALWAYS = false
local RING_FAINT = 0.5

local function clamp(n, low, high)
    return math.max(low, math.min(high, n))
end

local function lerp(a, b, k)
    return a + (b - a) * k
end

local function wrap(a)
    return (a + 180.0) % 360.0 - 180.0
end

local function eased(t)
    t = clamp(t, 0.0, 1.0)

    return t * t * (3.0 - 2.0 * t)
end

local function held(controls)
    for _, control in ipairs(controls) do
        if IsDisabledControlPressed(0, control) then return true end
    end

    return false
end

local function axis(controls)
    return held(controls) and 1 or 0
end

local function anglesOf(d)
    return math.deg(math.atan(d.z, math.sqrt(d.x * d.x + d.y * d.y))), math.deg(math.atan(-d.x, d.y))
end

local function frameOf(rig)
    local o = rig.point(vector3(0.0, 0.0, 0.0))

    if not o then return nil end

    return { o = o, x = rig.point(vector3(1.0, 0.0, 0.0)) - o, y = rig.point(vector3(0.0, 1.0, 0.0)) - o, z = rig.point(vector3(0.0, 0.0, 1.0)) - o }
end

local function toSeat(f, at)
    local d = at - f.o

    return vector3(H.dot(d, f.x), H.dot(d, f.y), H.dot(d, f.z))
end

local function toWorld(f, v)
    return f.o + f.x * v.x + f.y * v.y + f.z * v.z
end

local function eyeOf(f)
    local head = toSeat(f, GetPedBoneCoords(PlayerPedId(), HEAD, 0.0, 0.0, 0.0)) + EYE_UP
    local out = math.max(EYE_LOW.x - head.x, head.x - EYE_HIGH.x, EYE_LOW.y - head.y, head.y - EYE_HIGH.y, EYE_LOW.z - head.z, head.z - EYE_HIGH.z)

    if out > 0.3 then return EYE_DEFAULT, false end

    return vector3(0.0, clamp(head.y, EYE_LOW.y, EYE_HIGH.y), clamp(head.z, EYE_LOW.z, EYE_HIGH.z)), true
end

local function torsoOf(f, near)
    if not near then return nil end

    local ped = PlayerPedId()
    local head = GetPedBoneCoords(ped, HEAD, 0.0, 0.0, 0.0)
    local female = not IsPedMale(ped)
    local out = {}

    for _, t in ipairs(TORSO) do
        local at = GetPedBoneCoords(ped, t.bone, 0.0, 0.0, 0.0)
        local off = at - head

        if H.dot(off, off) < 0.64 then out[#out + 1] = toSeat(f, at) + vector3(0.0, female and t.female or t.front, 0.0) end
    end

    return #out > 0 and out or nil
end

local function flatOf(heading)
    local h = math.rad(heading)

    return vector3(-math.sin(h), math.cos(h), 0.0)
end

local function bendOf(pitch)
    return math.max(0.0, -pitch) / 90.0
end

local function eyeAt(st, pitch)
    local bend = bendOf(pitch)

    return toWorld(st.f, st.head) - st.f.y * BACK + st.f.z * (RISE - DROP * bend) + flatOf(st.heading) * (REACH * bend)
        - st.f.y * st.lean + st.f.z * (st.lean * 0.15)
end

local function pushOf(st, eye, pitch, torso)
    torso = torso or st.torso

    if not torso then return 0.0 end

    local p, half = math.rad(pitch), math.rad(clamp(st.fov, 20.0, 90.0) * 0.5)
    local s = math.sin(half - p)

    if s < 0.2 then return 0.0 end

    local ahead = flatOf(st.heading)
    local inward = ahead * s + vector3(0.0, 0.0, math.cos(half - p))
    local most = 0.0

    for _, at in ipairs(torso) do
        most = math.max(most, H.dot(toWorld(st.f, at) - eye, inward) + CLEAR)
    end

    return most / s
end

local function eyeNow(st)
    if st.fixed then return st.fixed end

    local pitch = st.pitch or 0.0
    local eye = eyeAt(st, pitch)

    return eye + flatOf(st.heading) * math.min(PUSH_MOST, pushOf(st, eye, pitch))
end

local function headOf()
    local ped = PlayerPedId()
    local head = GetPedBoneCoords(ped, HEAD, 0.0, 0.0, 0.0)
    local up = head - GetPedBoneCoords(ped, NECK, 0.0, 0.0, 0.0)
    local long = math.sqrt(H.dot(up, up))

    return head, (long > 0.03 and long < 0.4) and up * (1.0 / long) or vector3(0.0, 0.0, 1.0)
end

local function depthOf(head, up, eye, ahead)
    return math.max(H.dot(head - eye, ahead) + FACE, H.dot(head + up * SKULL_UP - eye, ahead) + SKULL)
end

local function headDepth(eye, ahead)
    local head, up = headOf()

    return depthOf(head, up, eye, ahead)
end

local function nearFrom(st, depth)
    return clamp(math.max(lerp(NEAR[1], NEAR[2], bendOf(st.pitch)), depth), NEAR[2], NEAR_MOST)
end

local function pressNear(st, eye, ahead, near)
    local torso = st.torso and torsoOf(st.f, true)
    local p, half = math.rad(st.pitch), math.rad(clamp(st.fov, 20.0, 90.0) * 0.5)
    local s = math.sin(half - p)

    if not torso or s < 0.2 then return near end

    local inward = flatOf(st.heading) * s + vector3(0.0, 0.0, math.cos(half - p))
    local most = near

    for _, at in ipairs(torso) do
        local d = toWorld(st.f, at) - eye
        local k = clamp((H.dot(d, inward) + RAMP) / RAMP, 0.0, 1.0)

        if k > 0.0 then most = math.max(most, lerp(near, H.dot(d, ahead) + CLEAR, k)) end
    end

    return math.min(most, math.max(near, math.min(NEAR_MOST, H.dot(st.aim.deck - eye, ahead) - DECK_CLEAR)))
end

local function nearOf(st, eye)
    if st.fixed and not st.rig.head then return FIXED_NEAR end
    if st.lean > 0.04 and not st.fixed then return lerp(NEAR[1], NEAR[2], bendOf(st.pitch)) end

    local p = math.rad(st.pitch)
    local ahead = flatOf(st.heading) * math.cos(p) + vector3(0.0, 0.0, math.sin(p))

    if st.fixed then return clamp(headDepth(eye, ahead), FIXED_NEAR, math.max(FIXED_NEAR, st.rig.head)) end

    local near = nearFrom(st, headDepth(eye, ahead))

    if st.rig.still and st.rig.still() == true then near = pressNear(st, eye, ahead, near) end

    return near
end

function V.open(s, rig)
    local f = frameOf(rig)

    if not f then
        s.cam = nil

        return
    end

    local head, near = eyeOf(f)
    local range = rig.zoom or ZOOM
    local zoom = clamp(s.seatZoom or OPEN_ZOOM, range[1], range[2])
    local st = {
        rig = rig, f = f, head = head, torso = not rig.eye and torsoOf(f, near) or nil, mode = "screen", lean = 0.0, leanGoal = 0.0, zoom = zoom, wantZoom = zoom, fov = (rig.fov or FOV) * zoom,
        aim = { screen = rig.point(rig.look or SCREEN), deck = rig.point(rig.deck or DECK) }, drag = 0.0, wasDown = true,
        openAt = GetGameTimer(), fixed = rig.eye,
    }

    st.heading = select(2, anglesOf(st.aim.screen - toWorld(f, head)))

    local eye = eyeNow(st)

    st.pitch, st.heading = anglesOf(st.aim.screen - eye)
    st.ahead = select(2, anglesOf(f.y))

    if rig.pitch then st.bound = { st.pitch - rig.pitch[1], st.pitch + rig.pitch[2] } end

    s.cam = st

    H.view.open(eye, st.aim.screen, st.fov, OPEN_MS, false, true)
    SetCamNearClip(H.view.cam(), NEAR[1])
end

function V.input(s)
    local st = s.cam

    if not st then return H.input() end

    DisableAllControlActions(0)
    DisableControlAction(0, 200, true)

    local pad = not IsUsingKeyboard(0)
    local down = IsDisabledControlPressed(0, 24) or (pad and IsDisabledControlPressed(0, 201))
    local pressed, released = down and not st.wasDown, st.wasDown and not down

    if pressed and casino.escape and casino.escape.open() then pressed = false end
    if pressed and casino.machinePay and casino.machinePay.open and casino.machinePay.open() then pressed = false end
    local cancel = IsDisabledControlJustPressed(0, 200) or (IsDisabledControlJustPressed(0, 177) and not IsDisabledControlJustPressed(0, 25))
    local dt = math.min(0.1, GetFrameTime())
    local lx, ly = GetDisabledControlNormal(0, 1), GetDisabledControlNormal(0, 2)
    local turn, tilt = lx * (pad and PAD * dt or MOUSE), ly * (pad and PAD * dt or MOUSE)

    if st.fixed and GetGameTimer() - st.openAt < OPEN_MS then turn, tilt = 0.0, 0.0 end
    local dy = 0.0

    st.wasDown = down

    if down then
        if not pressed then
            dy = math.max(0.0, tilt) * DRAG
            st.drag = st.drag + dy
        end
    else
        st.drag = 0.0

        local keys = st.rig.keys ~= false
        local up = keys and (axis(KEYS.up) - axis(KEYS.down)) * KEY_RATE * dt or 0.0
        local side = (st.arrowsTaken and LETTERS) or KEYS
        local left = keys and (axis(side.left) - axis(side.right)) * KEY_RATE * dt or 0.0

        if math.abs(up - tilt) + math.abs(left - turn) > 0.02 then st.goal = nil end

        st.pitch = st.pitch + up - tilt
        st.heading = st.heading + left - turn
    end

    if st.rig.swap ~= false and IsDisabledControlJustPressed(0, KEYS.swap) and not st.show then
        st.mode = st.mode == "screen" and "deck" or "screen"
        st.goal = { at = st.aim[st.mode] }
    end

    local wheel = (IsDisabledControlJustPressed(0, KEYS.zoomIn) and 1 or 0) - (IsDisabledControlJustPressed(0, KEYS.zoomOut) and 1 or 0)
    local zoom = st.rig.zoom or ZOOM

    if wheel ~= 0 and not st.wheelTaken then
        st.wantZoom = clamp(st.wantZoom - wheel * ZOOM_STEP, zoom[1], zoom[2])
        s.seatZoom = st.wantZoom
    end

    return { x = 0.5, y = 0.5 + st.drag, dx = 0.0, dy = dy, down = down, pressed = pressed, released = released, cancel = cancel, drop = false, wheel = wheel }
end

function V.takeWheel(s, on)
    if s.cam then s.cam.wheelTaken = on == true end
end

function V.takeArrows(s, on)
    if s.cam then s.cam.arrowsTaken = on == true end
end

local function glideFrom(st, back)
    return { at = GetGameTimer(), ms = GLIDE_MS, back = back, pitch = st.pitch, heading = st.heading, lean = st.lean, fov = st.fov }
end

function V.show(s, on, at)
    local st = s.cam

    if not st then return end

    on = on == true

    if on then
        if st.show and (not at or #(at - st.show) < 0.01) then return end

        local look = at

        if not look and st.rig.top then look = select(2, st.rig.top()) end
        if not look then return end

        if not st.show then st.saved = { pitch = st.pitch, heading = st.heading } end

        st.show, st.wide = look, at == nil
        st.goal = { at = look, glide = glideFrom(st) }

        local d = look - toWorld(st.f, st.head)
        local up, flat = H.dot(d, st.f.z), math.sqrt(H.dot(d, st.f.x) ^ 2 + H.dot(d, st.f.y) ^ 2)

        st.leanGoal = clamp(up / math.tan(math.rad(SHOW_PITCH)) - flat, 0.0, LEAN)
    elseif st.show then
        st.show, st.wide, st.leanGoal = nil, nil, 0.0
        st.goal = st.saved and { pitch = st.saved.pitch, heading = st.saved.heading } or { at = st.aim[st.mode] }
        st.goal.glide = glideFrom(st, true)
        st.saved = nil
    end
end

function V.mode(s)
    return s.cam and s.cam.mode or "screen"
end

local ringSent, ringAt, ringWatched = nil, 0, false

function V.nearness()
    local deg = H.near and H.near() or nil

    if not deg then return 0.0 end

    return math.max(0.0, math.min(1.0, (NEAR_DEG - deg) / (NEAR_DEG - CLOSE_DEG)))
end

function V.ring(hot, down, y, near)
    hot, down = hot == true, down == true
    y = math.floor(math.min(0.12, y or 0.0) * 1000 + 0.5) / 1000

    if hot or V.RING_ALWAYS then
        near = 1.0
    else
        if near == nil then near = V.nearness() end

        local deck = casino.seatDeck

        if deck and deck.live and deck.live() then near = math.max(RING_FAINT, tonumber(near) or 0.0) end

        near = math.floor(math.max(0.0, math.min(1.0, tonumber(near) or 0.0)) * 4 + 0.5) / 4
    end

    ringAt = GetGameTimer()

    local was = ringSent

    if not was or was.hot ~= hot or was.down ~= down or was.y ~= y or was.near ~= near then
        ringSent = { hot = hot, down = down, y = y, near = near }
        SendNUIMessage({ action = "ring", data = { on = true, hot = hot, down = down, y = y, near = near } })
    end

    if ringWatched then return end

    ringWatched = true

    CreateThread(function()
        while GetGameTimer() - ringAt < RING_GONE_MS do Wait(50) end

        ringWatched, ringSent = false, nil
        SendNUIMessage({ action = "ring", data = { on = false } })
    end)
end

local function drawRing(st)
    V.ring(H.kind() ~= nil, st.wasDown == true, st.drag)
end

function V.frame(s)
    local cam, st = H.view.cam(), s.cam

    if not cam or not st then return end

    local lock = casino.seatLock

    if st.rig.lock and lock then lock.hold(HELD_TURN / MOUSE) end

    local dt = math.min(0.1, GetFrameTime())
    local k = 1.0 - math.exp(-EASE * dt)

    local glide = st.goal and st.goal.glide
    local t = glide and (GetGameTimer() - glide.at) / glide.ms or 1.0
    local e = eased(t)
    local el = glide and eased(glide.back and t / LEAN_PART or (t - 1.0 + LEAN_PART) / LEAN_PART) or 1.0

    st.lean = glide and lerp(glide.lean, st.leanGoal, el) or lerp(st.lean, st.leanGoal, k)

    local settling = st.rig.settling and st.rig.settling()

    if not st.held then
        local near

        if settling then
            st.f = frameOf(st.rig) or st.f
            st.downAt = GetGameTimer()
        end

        local still = not settling and st.rig.still ~= nil and st.rig.still() == true

        if not still then
            st.head, near = eyeOf(st.f)
            st.torso = not st.fixed and torsoOf(st.f, near) or nil
        end

        st.held = still or (not settling and GetGameTimer() - (st.downAt or st.openAt) >= OPEN_MS)
    end

    if not st.shown and GetGameTimer() - st.openAt >= OPEN_MS then
        st.shown = true

        if st.rig.body ~= false then H.view.ped(true, 0) end
    end

    if st.lean > 0.04 and not st.fixed then SetEntityLocallyInvisible(PlayerPedId()) end

    local eye = eyeNow(st)
    local goal = st.goal

    if goal then
        local pitch, heading = goal.pitch, goal.heading

        if goal.at then pitch, heading = anglesOf(goal.at - eye) end

        if glide then
            st.pitch = lerp(glide.pitch, pitch, e)
            st.heading = glide.heading + wrap(heading - glide.heading) * e

            if e >= 1.0 then
                goal.glide = nil

                if not st.show then st.goal = nil end
            end
        else
            local dp, dh = pitch - st.pitch, wrap(heading - st.heading)

            st.pitch, st.heading = st.pitch + dp * k, st.heading + dh * k

            if not st.show and math.abs(dp) + math.abs(dh) < 0.1 then st.goal = nil end
        end
    end

    st.pitch = clamp(st.pitch, PITCH[1], (st.show or glide) and SHOW_MOST or PITCH[2])

    if st.bound and not st.show and not glide then st.pitch = clamp(st.pitch, st.bound[1], st.bound[2]) end

    st.heading = st.ahead + clamp(wrap(st.heading - st.ahead), -(st.rig.yaw or YAW), st.rig.yaw or YAW)
    st.zoom = lerp(st.zoom, st.wantZoom, k)
    local fov = st.show and st.wide and SHOW_FOV * math.min(st.zoom, 1.0) or (st.rig.fov or FOV) * st.zoom

    st.fov = glide and lerp(glide.fov, fov, e) or lerp(st.fov, fov, k)

    if st.pitch < DOWN_LEAST and pushOf(st, eyeAt(st, st.pitch), st.pitch) > PUSH_MOST then
        local low, high = st.pitch, DOWN_LEAST

        for _ = 1, 12 do
            local mid = (low + high) * 0.5

            if pushOf(st, eyeAt(st, mid), mid) > PUSH_MOST then low = mid else high = mid end
        end

        st.pitch = high
    end

    eye = eyeNow(st)

    local sent = st.sent

    if not sent or sent.cam ~= cam then
        sent = { cam = cam }
        st.sent = sent
    end

    local fov = clamp(st.fov, 20.0, 90.0)

    if sent.x ~= eye.x or sent.y ~= eye.y or sent.z ~= eye.z then
        SetCamCoord(cam, eye.x, eye.y, eye.z)
        sent.x, sent.y, sent.z = eye.x, eye.y, eye.z
    end

    if sent.pitch ~= st.pitch or sent.heading ~= st.heading then
        SetCamRot(cam, st.pitch, 0.0, st.heading, 2)
        sent.pitch, sent.heading = st.pitch, st.heading
    end

    if sent.fov ~= fov then
        SetCamFov(cam, fov)
        sent.fov = fov
    end

    local near = nearOf(st, eye)

    if st.near and near < st.near then near = lerp(st.near, near, 1.0 - math.exp(-NEAR_BACK * dt)) end

    st.near = near

    if sent.near ~= near then
        SetCamNearClip(cam, near)
        sent.near = near
    end

    local dot = st.rig.dot

    if dot == nil or dot == true or (type(dot) == "function" and dot()) then drawRing(st) end
end

local LEVEL = -6.0
local FOLLOW = 12.0
local TURN = 3.5
local OUT_PHASE = 0.5
local OUT_MOST = 4000
local BACK_MS = 800
local OWN_YAW, OWN_PITCH = 80.0, 35.0

local function stepOut(s, st, cam, before, started)
    local ped = PlayerPedId()
    local eye = GetCamCoord(cam)
    local pitch, heading, fov = st.pitch, st.heading, st.fov
    local yaw, tilt = 0.0, 0.0
    local id = nil

    while H.view.cam() == cam do
        local now = GetGameTimer()

        if not id and s.scene and s.scene ~= before then
            id = NetworkGetLocalSceneFromNetworkId(s.scene)

            if id == -1 then id = nil end
        end

        local waited = now - started

        if waited > OUT_MOST or (not id and (s.scene == before or waited > 600)) then break end
        if id and (not IsSynchronizedSceneRunning(id) or GetSynchronizedScenePhase(id) >= (st.rig.out or OUT_PHASE)) then break end

        local dt = math.min(0.1, GetFrameTime())
        local k, turn = 1.0 - math.exp(-FOLLOW * dt), 1.0 - math.exp(-TURN * dt)
        local rate = IsUsingKeyboard(0) and MOUSE or PAD * dt

        yaw = clamp(yaw - GetDisabledControlNormal(0, 1) * rate, -OWN_YAW, OWN_YAW)
        tilt = clamp(tilt - GetDisabledControlNormal(0, 2) * rate, -OWN_PITCH, OWN_PITCH)
        heading = heading + wrap(GetEntityHeading(ped) - heading) * turn
        pitch = lerp(pitch, LEVEL, turn)
        fov = lerp(fov, FOV, turn)

        local aimPitch, aimHeading = clamp(pitch + tilt, PITCH[1], PITCH[2]), heading + yaw
        local bend = bendOf(aimPitch)
        local bone = GetPedBoneCoords(ped, HEAD, 0.0, 0.0, 0.0)
        local flat = flatOf(aimHeading)

        eye = lerp(eye, bone + EYE_UP - flat * BACK + vector3(0.0, 0.0, RISE - DROP * bend) + flat * (REACH * bend), k)

        local p = math.rad(aimPitch)
        local depth = headDepth(eye, flat * math.cos(p) + vector3(0.0, 0.0, math.sin(p)))

        SetCamCoord(cam, eye.x, eye.y, eye.z)
        SetCamRot(cam, aimPitch, 0.0, aimHeading, 2)
        SetCamFov(cam, fov)
        SetCamNearClip(cam, clamp(math.max(lerp(NEAR[1], NEAR[2], bend), depth), NEAR[2], NEAR_MOST))

        Wait(0)
    end

    if H.view.cam() ~= cam then return end

    SetGameplayCamRelativeHeading(clamp(wrap(heading + yaw - GetEntityHeading(ped)), -90.0, 90.0))
    SetGameplayCamRelativePitch(clamp(pitch + tilt, -30.0, 20.0), 1.0)

    H.view.ped(false)
    H.view.close(BACK_MS)
end

function V.close(s, ms)
    local st = s and s.cam
    local cam = H.view.cam()

    if s then s.cam = nil end

    if casino.seatLock then casino.seatLock.off() end

    if st and cam and st.shown and not s.abort then
        local before, started = s.scene, GetGameTimer()

        CreateThread(function() stepOut(s, st, cam, before, started) end)
        return
    end

    if cam then H.view.ped(false) end

    H.view.close(ms)
end
