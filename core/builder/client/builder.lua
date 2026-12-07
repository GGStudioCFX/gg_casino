casino = casino or {}

local P = casino.places
local MS = casino.machines
local B = casino.builder
local LK = casino.looks

local CONTROL = {
    forward = 32, back = 33, left = 34, right = 35, up = 22, upAlt = 38, down = 44, slow = 21, ctrl = 36, alt = 19,
    undo = 20, click = 24, clickCursor = 237, look = 25, lookCursor = 238, toolbox = 47, snap = 245,
    arrowUp = 172, arrowDown = 173, arrowLeft = 174, arrowRight = 175, leave = 200,
    delete = 178, tool1 = 157, tool2 = 158, tool3 = 160, tool4 = 164, enter = 191, wheelUp = 241, wheelDown = 242,
    lookX = 1, lookY = 2, cursorX = 239, cursorY = 240,
}

local BLOCK = {
    1, 2, 14, 15, 16, 17, 19, 20, 21, 22, 24, 25, 30, 31, 32, 33, 34, 35, 36, 37, 38,
    27, 44, 45, 47, 68, 69, 70, 91, 92, 106, 140, 141, 142, 143, 157, 158, 160, 164, 165, 172, 173, 174, 175, 177,
    178, 191, 199, 200, 245,
    237, 238, 241, 242, 257, 263, 264,
}

local SPEEDS = { 1.0, 2.0, 4.0, 8.0, 15.0, 28.0, 50.0 }
local SPEED = 3
local SLOW = 0.3
local LOOK = 12.0
local FOV = 60.0
local PITCH_LIMIT = 88.0
local RAY_LENGTH = 250.0
local RAY_FLAGS = 1 + 16
local FADE_MS = 350

local TURN = 5.0
local LIFT = 0.05
local NUDGE = 0.05
local SETTLE = 650
local DRAG_START = 0.12
local SNAP_REACH = 2.6
local SNAP_GAP = 0.02
local NEAR_LIST = 70.0

local KVP = "gg_casino:builder:"

local S = nil

local function now()
    return GetGameTimer()
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function sound(name, set)
    casino.tableSound.front(name, set or "HUD_FRONTEND_DEFAULT_SOUNDSET")
end

local function say(text, tone)
    SendNUIMessage({ action = "builder:say", data = { text = tostring(text or ""), tone = tone or "info" } })

    if tone == "error" then sound("ERROR") end
end

local function member(place)
    if not S or type(place) ~= "table" then return false end
    if place.house then return false end

    local tag = place.casino

    if tag and S.known[tag] then return tag == S.casino.id end

    local c = S.casino
    local dx, dy = place.x - c.x, place.y - c.y

    return dx * dx + dy * dy <= c.reach * c.reach and math.abs(place.z - c.z) <= 80.0
end

local function tileOf(place)
    return B.tileOf(place.kind, place.model, place)
end

local function labelOf(place)
    local tile = tileOf(place)

    return tile and tile.label or B.nameOf(place.kind)
end

local dims = {}

local function boxOfModel(model)
    local hash = type(model) == "number" and model or joaat(model)

    if dims[hash] then return dims[hash] end
    if not IsModelInCdimage(hash) then return nil end

    if not HasModelLoaded(hash) then
        RequestModel(hash)

        return nil
    end

    local low, high = GetModelDimensions(hash)

    dims[hash] = { l = low.x, r = high.x, back = high.y, front = -low.y, h = high.z - low.z }

    return dims[hash]
end

local function boxOf(kind, data, model)
    local foot = MS.footOf(kind, data, model)

    if foot then return foot end

    if kind == "prize_cash" and type(data) == "table" and casino.podium.displayParts then model = casino.podium.displayParts(data.size)[1] end

    return boxOfModel(model) or { l = -0.5, r = 0.5, back = 0.5, front = 0.5, h = 1.0 }
end

local function toWorld(at, x, y)
    local h = math.rad(at.heading or at.h or 0.0)
    local c, s = math.cos(h), math.sin(h)

    return at.x + x * c - y * s, at.y + x * s + y * c
end

local function toLocal(at, x, y)
    local h = math.rad(at.heading or at.h or 0.0)
    local c, s = math.cos(h), math.sin(h)
    local dx, dy = x - at.x, y - at.y

    return dx * c + dy * s, -dx * s + dy * c
end

local function placeAt(place)
    return { x = place.x, y = place.y, z = place.z, heading = place.h or 0.0 }
end

local function drawUseBox(at, kind, zone, own)
    local size = B.zoneOf(kind, zone)

    if not size then return end

    local mx, my, mz = B.zoneMiddle(kind, size, own)
    local hw, hd = size.w * 0.5, size.d * 0.5
    local low, high = at.z + mz - size.h * 0.5, at.z + mz + size.h * 0.5
    local corners = {}

    for i, c in ipairs({ { -hw, -hd }, { hw, -hd }, { hw, hd }, { -hw, hd } }) do
        local x, y = toWorld(at, mx + c[1], my + c[2])

        corners[i] = { x = x, y = y }
    end

    for i = 1, 4 do
        local a, b = corners[i], corners[i % 4 + 1]

        DrawLine(a.x, a.y, low, b.x, b.y, low, 232, 48, 58, 230)
        DrawLine(a.x, a.y, high, b.x, b.y, high, 232, 48, 58, 230)
        DrawLine(a.x, a.y, low, a.x, a.y, high, 232, 48, 58, 230)
    end
end

local function groupOf(place)
    local bank = tonumber(place.bank)

    if not bank or S.single then return { place } end

    local out = {}

    for _, other in pairs(P.each()) do
        if tonumber(other.bank) == bank and member(other) then out[#out + 1] = other end
    end

    if #out == 0 then out[1] = place end

    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

local function pivotOf(group, place)
    local x, y, z = 0.0, 0.0, 0.0

    for _, p in ipairs(group) do x, y, z = x + p.x, y + p.y, z + p.z end

    return { x = x / #group, y = y / #group, z = z / #group, heading = place.h or 0.0 }
end

local function carried(at, from, to)
    local lx, ly = toLocal(from, at.x, at.y)
    local x, y = toWorld(to, lx, ly)

    return { x = x, y = y, z = at.z + (to.z - from.z), heading = (at.heading + (to.heading - from.heading)) % 360.0 }
end

local function idsOf(group)
    local out = {}

    for _, p in ipairs(group) do out[p.id] = true end

    return out
end

local COLOURS = {
    hover  = { 255, 255, 255, 150 },
    picked = { 255, 255, 255, 255 },
    clear  = { 74, 222, 128, 255 },
    bad    = { 255, 123, 114, 255 },
    gone   = { 255, 123, 114, 220 },
    edge   = { 255, 255, 255, 70 },
}

local function line(ax, ay, az, bx, by, bz, colour)
    DrawLine(ax, ay, az, bx, by, bz, colour[1], colour[2], colour[3], colour[4])
end

local function drawBox(at, box, colour)
    local z = at.z + 0.03
    local corners = {
        { toWorld(at, box.l, -box.front) }, { toWorld(at, box.r, -box.front) },
        { toWorld(at, box.r, box.back) }, { toWorld(at, box.l, box.back) },
    }

    for i = 1, 4 do
        local a, b = corners[i], corners[i % 4 + 1]

        line(a[1], a[2], z, b[1], b[2], z, colour)
        line(a[1], a[2], z + 0.02, b[1], b[2], z + 0.02, colour)
    end

    local mid = (box.l + box.r) / 2
    local fx, fy = toWorld(at, mid, -box.front)
    local tx, ty = toWorld(at, mid, -box.front - 0.45)
    local lx, ly = toWorld(at, mid - 0.12, -box.front - 0.3)
    local rx, ry = toWorld(at, mid + 0.12, -box.front - 0.3)

    line(fx, fy, z, tx, ty, z, colour)
    line(tx, ty, z, lx, ly, z, colour)
    line(tx, ty, z, rx, ry, z, colour)
end

local ZONES = { bar = true, cage = true, counting = true }
local ZONE_PAD = { side = 0.35, front = 1.1, back = 1.1 }
local ZONE_FILL = { 200, 32, 46, 38 }
local ZONE_REACH = 60.0

local function quad(a, b, c, d, z, colour)
    local r, g, bl, al = colour[1], colour[2], colour[3], colour[4]

    DrawPoly(a[1], a[2], z, b[1], b[2], z, c[1], c[2], z, r, g, bl, al)
    DrawPoly(a[1], a[2], z, c[1], c[2], z, d[1], d[2], z, r, g, bl, al)
    DrawPoly(c[1], c[2], z, b[1], b[2], z, a[1], a[2], z, r, g, bl, al)
    DrawPoly(d[1], d[2], z, c[1], c[2], z, a[1], a[2], z, r, g, bl, al)
end

local function drawName(x, y, z, text)
    SetDrawOrigin(x, y, z, 0)
    SetTextFont(4)
    SetTextScale(0.0, 0.46)
    SetTextColour(255, 255, 255, 235)
    SetTextCentre(true)
    SetTextDropShadow()
    BeginTextCommandDisplayText("STRING")
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.0, 0.0)
    ClearDrawOrigin()
end

local function drawZone(at, box, name)
    local l, r = box.l - ZONE_PAD.side, box.r + ZONE_PAD.side
    local f, b = -(box.front + ZONE_PAD.front), box.back + ZONE_PAD.back

    quad({ toWorld(at, l, f) }, { toWorld(at, r, f) }, { toWorld(at, r, b) }, { toWorld(at, l, b) }, at.z + 0.025, ZONE_FILL)

    if name then drawName(at.x, at.y, at.z + 1.7, name) end
end

local function cameraBasis()
    local pitch, yaw = math.rad(S.pitch), math.rad(S.yaw)
    local cp, sp, cy, sy = math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw)

    return -sy * cp, cy * cp, sp, cy, sy, 0.0, sy * sp, -cy * sp, cp
end

local function setFocus(on)
    if S.focus == on then return end

    S.focus = on

    SetNuiFocus(on, on)
    SetNuiFocusKeepInput(on)

    if not on then S.over = false end
end

local function moveCamera(dx, dy, dz)
    S.camera = { x = S.camera.x + dx, y = S.camera.y + dy, z = clamp(S.camera.z + dz, -200.0, 2700.0) }
end

local function report() S.dirty = true end

local function setSpeed(level)
    level = clamp(math.floor(level + 0.5), 1, #SPEEDS)

    if level == S.speed then return end

    S.speed = level
    SetResourceKvpInt(KVP .. "speed", level)
    sound("NAV_UP_DOWN")
    report()
end

local function flyFrame(dt)
    local rightHeld = IsDisabledControlPressed(0, CONTROL.look) or IsDisabledControlPressed(0, CONTROL.lookCursor)

    S.looking = rightHeld and not S.drag

    setFocus(not S.looking)

    if S.looking then
        S.yaw = (S.yaw - GetDisabledControlNormal(0, CONTROL.lookX) * LOOK) % 360
        S.pitch = clamp(S.pitch - GetDisabledControlNormal(0, CONTROL.lookY) * LOOK, -PITCH_LIMIT, PITCH_LIMIT)
    end

    local fx, fy, fz, rx, ry = cameraBasis()
    local speed = SPEEDS[S.speed]

    if rightHeld then
        if IsDisabledControlJustPressed(0, CONTROL.wheelUp) then setSpeed(S.speed + 1) end
        if IsDisabledControlJustPressed(0, CONTROL.wheelDown) then setSpeed(S.speed - 1) end
    end

    if IsDisabledControlPressed(0, CONTROL.slow) then speed = speed * SLOW end

    if not S.typing then
        local dx, dy, dz = 0.0, 0.0, 0.0

        if IsDisabledControlPressed(0, CONTROL.forward) then dx, dy, dz = dx + fx, dy + fy, dz + fz end
        if IsDisabledControlPressed(0, CONTROL.back) then dx, dy, dz = dx - fx, dy - fy, dz - fz end
        if IsDisabledControlPressed(0, CONTROL.right) then dx, dy = dx + rx, dy + ry end
        if IsDisabledControlPressed(0, CONTROL.left) then dx, dy = dx - rx, dy - ry end
        if IsDisabledControlPressed(0, CONTROL.up) or IsDisabledControlPressed(0, CONTROL.upAlt) then dz = dz + 1.0 end
        if IsDisabledControlPressed(0, CONTROL.down) then dz = dz - 1.0 end

        if dx ~= 0.0 or dy ~= 0.0 or dz ~= 0.0 then
            local step = speed * dt

            moveCamera(dx * step, dy * step, dz * step)
        end
    end

    SetCamCoord(S.cam, S.camera.x, S.camera.y, S.camera.z)
    SetCamRot(S.cam, S.pitch, 0.0, S.yaw, 2)

    SetFocusPosAndVel(S.camera.x, S.camera.y, S.camera.z, 0.0, 0.0, 0.0)
    P.eye = vector3(S.camera.x, S.camera.y, S.camera.z)
end

local function lineHit(x1, y1, z1, x2, y2, z2)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x1, y1, z1, x2, y2, z2, 1, 0, 7)
    local _, hit, position = GetShapeTestResult(ray)

    return hit == 1 and position or nil
end

local function inRoom(from, to)
    local hit = lineHit(from.x, from.y, from.z, to.x, to.y, to.z)

    if not hit then return to end

    local dx, dy, dz = to.x - from.x, to.y - from.y, to.z - from.z
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    local reach = math.max(0.0, #(hit - vector3(from.x, from.y, from.z)) - 0.45)
    local t = length > 0.01 and reach / length or 0.0

    return { x = from.x + dx * t, y = from.y + dy * t, z = from.z + dz * t }
end

local function flyTo(at)
    local h = math.rad(at.heading or at.h or 0.0)
    local bx, by = math.sin(h), -math.cos(h)
    local eye = { x = at.x, y = at.y, z = at.z + 1.4 }

    S.camera = inRoom(eye, { x = at.x + bx * 4.5, y = at.y + by * 4.5, z = at.z + 3.2 })
    S.yaw = (at.heading or at.h or 0.0) % 360
    S.pitch = -32.0
end

local function startOver(c)
    local roof = lineHit(c.x, c.y, c.z + 1.0, c.x, c.y, c.z + 16.0)

    if not roof and GetInteriorAtCoords(c.x, c.y, c.z + 1.0) == 0 then
        flyTo({ x = c.x, y = c.y, z = c.z + 6.0, heading = c.heading })
        S.camera.z = c.z + 14.0
        S.pitch = -40.0

        return
    end

    local top = roof and math.min(c.z + 4.2, roof.z - 0.5) or c.z + 3.0

    flyTo({ x = c.x, y = c.y, z = c.z, heading = c.heading })
    S.camera = inRoom({ x = c.x, y = c.y, z = top }, { x = S.camera.x, y = S.camera.y, z = top })
    S.pitch = -24.0
end

local function cursorRay()
    local fx, fy, fz, rx, ry, rz, ux, uy, uz = cameraBasis()
    local half = math.tan(math.rad(FOV / 2))
    local nx = (S.cursor.x * 2.0 - 1.0) * half * GetAspectRatio(false)
    local ny = (1.0 - S.cursor.y * 2.0) * half
    local dx, dy, dz = fx + rx * nx + ux * ny, fy + ry * nx + uy * ny, fz + rz * nx + uz * ny
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)

    return dx / length, dy / length, dz / length
end

local function planeHit(z)
    local dx, dy, dz = cursorRay()

    if dz > -0.01 then return nil end

    local t = (z - S.camera.z) / dz

    if t <= 0.0 or t > RAY_LENGTH then return nil end

    return { x = S.camera.x + dx * t, y = S.camera.y + dy * t, z = z }
end

local function aimFrame()
    if not S.looking then
        S.cursor = { x = GetDisabledControlNormal(0, CONTROL.cursorX), y = GetDisabledControlNormal(0, CONTROL.cursorY) }
    end

    if S.ray then
        local status, hit, position, _, entity = GetShapeTestResult(S.ray)

        if status ~= 1 then
            S.ray = nil
            S.aim = (hit == 1 and position) and { x = position.x, y = position.y, z = position.z, entity = entity } or nil
        end
    end

    if not S.ray then
        local dx, dy, dz = cursorRay()
        local ignore = S.ghosts[1] or PlayerPedId()

        S.ray = StartShapeTestRay(
            S.camera.x, S.camera.y, S.camera.z,
            S.camera.x + dx * RAY_LENGTH, S.camera.y + dy * RAY_LENGTH, S.camera.z + dz * RAY_LENGTH,
            RAY_FLAGS, ignore, 4
        )
    end
end

local function rebuildOwners()
    if S.ownersAt and now() - S.ownersAt < 500 then return end

    S.ownersAt = now()
    S.owners = {}

    local near2 = NEAR_LIST * NEAR_LIST

    for id, place in pairs(P.each()) do
        local dx, dy, dz = place.x - S.camera.x, place.y - S.camera.y, place.z - S.camera.z

        if dx * dx + dy * dy + dz * dz < near2 then
            for _, entity in ipairs(P.roots(id)) do S.owners[entity] = id end
        end
    end
end

local function hovered()
    if not S.aim then return nil end

    rebuildOwners()

    local id = S.aim.entity and S.owners[S.aim.entity]
    local place = id and P.get(id)

    if place and member(place) then return place end

    local best, area = nil, math.huge

    for _, other in pairs(P.each()) do
        if member(other) and math.abs(other.z - S.aim.z) < 2.5 then
            local dx, dy = other.x - S.aim.x, other.y - S.aim.y

            if dx * dx + dy * dy < 9.0 then
                local box = boxOf(other.kind, other, other.model)
                local lx, ly = toLocal(placeAt(other), S.aim.x, S.aim.y)

                if lx >= box.l - 0.05 and lx <= box.r + 0.05 and ly >= -box.front - 0.05 and ly <= box.back + 0.05 then
                    local size = (box.r - box.l) * (box.back + box.front)

                    if size < area then best, area = other, size end
                end
            end
        end
    end

    return best
end

local ghostLift = {}

local function isWheelStand(model)
    return type(model) == "string" and model:match("^gg_lw_stand_%d+$") ~= nil
end

local GHOST_FACE = "builder:wheel:"
local ghostFaces = 0
local GHOST_FACE_RATE = 20
local GHOST_FACE_RETRY_MS = 3000

local function templateWheel(id, starter, over)
    local LUCKY = casino.lucky
    local template = LUCKY.templateFor(id, true)

    if not template then return nil end

    local LW = casino.luckyWheel
    local name = LW and LW.face and LW.face.vehicleName or nil
    local whole = LUCKY.applyTemplate(schema.copy(LUCKY.NEW_WHEEL), template, "all")

    if whole then return LUCKY.defOf(LUCKY.overRow(whole, over), nil, name) end

    local look = LUCKY.applyTemplate(LUCKY.rowOf(starter), template, "look")

    return look and LUCKY.defOf(LUCKY.overRow(look, over), starter, name) or nil
end

local function ghostWheel(id)
    local W, PD = casino.wheel, casino.podium
    local template, over = B.wheelFor(id)
    local car = PD and PD.cleanCar and (PD.cleanCar(S.casino and S.casino.car) or PD.CAR) or nil
    local starter = W.starter(nil, car)
    local first = starter.segments and starter.segments[1]
    local LW = casino.luckyWheel
    local def = nil

    if first and first.prize and first.prize.kind == "vehicle" and LW and LW.face and LW.face.vehicleName then
        local label = LW.face.vehicleName(first.prize.model)

        if type(label) == "string" and label ~= "" then first.label = label end
    end

    if type(template) == "string" then
        local ok, made = pcall(W.fromTemplate or templateWheel, template, starter, over)

        if ok then def = made end
    end

    def = def or starter

    if W.clean then
        local ok, kept = pcall(W.clean, schema.copy(def), true)

        if ok and kept then def = kept end
    end

    return def
end

local function handWheel(hand)
    if not hand.wheel and not hand.wheelBase and S.casino then hand.wheelBase = ghostWheel(tostring(S.casino.id)) end

    return { mode = "hand", draft = hand.wheel or hand.wheelBase }
end

local function ghostFace()
    if not S.ghostFace then
        ghostFaces = ghostFaces + 1
        S.ghostFace = { owner = GHOST_FACE .. ghostFaces, pair = 0 }
    end

    return S.ghostFace
end

local function releaseFace()
    local face, LW = S.ghostFace, casino.luckyWheel

    if not face then return end

    face.want = false

    if face.pair > 0 and LW and LW.face then LW.face.release(face.owner) end

    face.pair, face.sent, face.retry = 0, nil, nil
end

local function faceGhosts(list)
    local LUCKY, LW = casino.lucky, casino.luckyWheel
    local stands = {}

    for _, g in ipairs(list) do
        if isWheelStand(P.real(g.model)) then stands[#stands + 1] = g end
    end

    if #stands == 0 or not (LUCKY and LW and LW.face and LW.frame and S.casino) then
        releaseFace()

        return
    end

    local face = ghostFace()
    local id = tostring(S.casino.id)
    local draft = S.hand and S.hand.tile and S.hand.tile.kind == "prize_wheel" and S.hand.wheel or nil
    local key = draft and ("%s#%d"):format(id, S.hand.wheelRev or 0) or id

    face.want = true

    if face.casino ~= key then
        local def = draft or ghostWheel(id)
        local slots, _, look = LUCKY.faceOf(def)

        face.casino, face.def, face.look, face.page = key, def, look, LW.face.build(slots, look)
    end

    if face.pair > 0 then
        if face.sent ~= face.page then
            LW.face.paint(face.owner, face.page)
            face.sent = face.page
        end

        LW.frame.paint(face.pair, face.look)

        for _, g in ipairs(stands) do g.model = LUCKY.STAND:format(face.pair) end
    elseif not face.claiming and now() >= (face.retry or 0) then
        local page = face.page

        face.claiming = true

        CreateThread(function()
            local pair = LW.face.claim(face.owner, page)

            face.claiming = false

            if not face.want then
                if pair > 0 then LW.face.release(face.owner) end

                return
            end

            face.pair, face.sent = pair, page

            if pair > 0 then
                LW.face.rate(face.owner, GHOST_FACE_RATE)
            else
                face.retry = now() + GHOST_FACE_RETRY_MS
            end
        end)
    end
end

local function ringOf(def)
    local LUCKY = casino.lucky

    if type(def) ~= "table" then return 20 end
    if type(def.lucky) == "table" and def.lucky.slot_width == "chance" then return nil end

    local count = type(def.segments) == "table" and #def.segments or 0

    return math.max(LUCKY.MIN_SLOTS, math.min(LUCKY.MAX_SLOTS, count))
end

local function wheelParts(stand, alpha, model)
    local LUCKY = casino.lucky

    S.ghostParts = S.ghostParts or {}

    if not LUCKY then return end

    local face = S.ghostFace
    local pair = tonumber(tostring(model):match("(%d+)$")) or 0
    local ring = ringOf(face and face.want and face.def or nil)
    local hub = { LUCKY.HUB.x, LUCKY.HUB.y, LUCKY.HUB.z }
    local parts = { { model = LUCKY.WHEEL:format(pair), offset = hub } }

    if ring then parts[#parts + 1] = { model = LUCKY.RING:format(ring), offset = hub } end

    parts[#parts + 1] = { model = LUCKY.POINTER:format(pair), offset = { LUCKY.PIVOT.x, LUCKY.PIVOT.y, LUCKY.PIVOT.z } }

    for _, part in ipairs(parts) do
        local hash = joaat(part.model)
        local offset = part.offset or {}

        if IsModelInCdimage(hash) then
            RequestModel(hash)

            local stop = now() + 2000

            while not HasModelLoaded(hash) and now() < stop do Wait(0) end
        end

        if HasModelLoaded(hash) and DoesEntityExist(stand) then
            local at = GetEntityCoords(stand)
            local entity = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)

            SetEntityCollision(entity, false, false)
            AttachEntityToEntity(entity, stand, 0, offset[1] or 0.0, offset[2] or 0.0, offset[3] or 0.0, 0.0, 0.0, 0.0,
                false, false, false, false, 2, true)
            SetEntityAlpha(entity, alpha, false)
            SetModelAsNoLongerNeeded(hash)

            S.ghostParts[#S.ghostParts + 1] = entity
        end
    end
end

local function releasePaints()
    local MC = casino.machineColour

    for owner in pairs(S.ghostPaints or {}) do
        if MC then MC.release(owner) end
    end

    S.ghostPaints = {}

    releaseFace()
end

local function clearGhosts(keepPaints)
    if not keepPaints then releasePaints() end

    for _, look in ipairs(S.ghostLooks or {}) do LK.strip(look) end

    for _, entity in ipairs(S.ghostParts or {}) do
        if DoesEntityExist(entity) then DeleteObject(entity) end
    end

    S.ghostParts = {}

    for _, entity in ipairs(S.ghosts) do
        if DoesEntityExist(entity) then
            if IsEntityAVehicle(entity) then
                SetEntityAsMissionEntity(entity, true, true)
                DeleteVehicle(entity)
            elseif IsEntityAPed(entity) then
                SetEntityAsMissionEntity(entity, true, true)
                DeletePed(entity)
            else
                DeleteObject(entity)
            end
        end
    end

    ghostLift = {}
    S.ghosts = {}
    S.ghostLooks = {}
    S.ghostLooksAt = {}
    S.ghostKey, S.ghostModels = nil, nil
end

local function paintGhosts(list)
    local MC = casino.machineColour
    local used, byColour, count = {}, {}, 0

    S.ghostPaints = S.ghostPaints or {}

    if not MC then return end

    for _, g in ipairs(list) do
        if g.paint then
            local hex = MS.trimHex(g.paint.colour) or ""
            local owner = byColour[hex]

            if not owner then
                count = count + 1
                owner = "builder:" .. count
                byColour[hex] = owner
            end

            local model = MC.ghostModel(g.paint.family, g.paint.colour, owner)

            if model then g.model = model end

            used[owner], S.ghostPaints[owner] = true, true
        end
    end

    for owner in pairs(S.ghostPaints) do
        if not used[owner] then
            MC.release(owner)
            S.ghostPaints[owner] = nil
        end
    end
end

local PED_LIFT = 1.0

local function showGhosts(list)
    paintGhosts(list)
    faceGhosts(list)

    local key = {}

    for i, g in ipairs(list) do key[i] = tostring(g.model) .. (LK.of(g.model) and LK.key(LK.colours(g.model, g.colors)) or "") end

    key = table.concat(key, "|")

    local models = {}

    for i, g in ipairs(list) do models[i] = tostring(g.model) end

    models = table.concat(models, "|")

    if key ~= S.ghostKey and models == S.ghostModels and S.ghostLooksAt then
        for i, g in ipairs(list) do
            local look = S.ghostLooksAt[i]

            if look then LK.paint(look, LK.colours(g.model, g.colors)) end
        end

        S.ghostKey = key
    end

    if key ~= S.ghostKey then
        clearGhosts(true)

        for i, g in ipairs(list) do
            local hash = joaat(P.real(g.model))

            if IsModelInCdimage(hash) then
                RequestModel(hash)

                local stop = now() + 2000

                while not HasModelLoaded(hash) and now() < stop do Wait(0) end
            end

            if HasModelLoaded(hash) then
                local entity

                if IsModelAPed(hash) then
                    entity = CreatePed(4, hash, g.x, g.y, g.z + PED_LIFT, g.heading or 0.0, false, false)
                    ghostLift[entity] = PED_LIFT
                    SetBlockingOfNonTemporaryEvents(entity, true)
                    SetEntityInvincible(entity, true)
                    SetPedCanRagdoll(entity, false)
                elseif IsModelAVehicle(hash) then
                    local low = GetModelDimensions(hash)

                    entity = CreateVehicle(hash, g.x, g.y, g.z - low.z, g.heading or 0.0, false, false)
                    ghostLift[entity] = -low.z
                else
                    entity = CreateObjectNoOffset(hash, g.x, g.y, g.z, false, false, false)
                end

                SetEntityAlpha(entity, g.hidden and 0 or 165, false)
                SetEntityCollision(entity, false, false)
                FreezeEntityPosition(entity, true)
                SetModelAsNoLongerNeeded(hash)
                S.ghosts[#S.ghosts + 1] = entity

                if isWheelStand(P.real(g.model)) then wheelParts(entity, 165, P.real(g.model)) end

                if LK.of(g.model) then
                    local look = P.dressGhost(entity, g.model, g.colors, 165)

                    S.ghostLooks[#S.ghostLooks + 1] = look
                    S.ghostLooksAt[i] = look
                end
            end
        end

        S.ghostKey, S.ghostModels = key, models
    end

    for i, g in ipairs(list) do
        local entity = S.ghosts[i]

        if entity and DoesEntityExist(entity) then
            SetEntityCoordsNoOffset(entity, g.x, g.y, g.z + (ghostLift[entity] or 0.0), false, false, false)
            SetEntityHeading(entity, g.heading)
        end
    end
end

local function handCabinet(hand)
    local tile = hand.tile

    if tile.swap ~= "machine" or not MS.isMachine(tile.kind) then return nil end

    if tile.vegas then
        local look, model, crest = B.lookFor(tile.kind, hand.look)

        return crest and "crest" or look.family, model
    end

    return MS.lookOf(tile.kind).family, P.modelOf(tile.kind, 1)
end

local function paintOf(look)
    if look and look.vegas and look.custom then return { family = look.family, colour = look.trim } end

    return nil
end

local function placePaint(place)
    if not (place and MS.LOOKS[place.kind]) then return nil end

    return paintOf(MS.lookOf(place.kind, place, place.model))
end

local GUARD_BOX = { l = -0.3, r = 0.3, front = 0.3, back = 0.3 }

local function doorman()
    local BN = casino.bouncer
    local id = S and S.casino and tostring(S.casino.id)
    local shipped = id and B.SHIPPED_BY_ID and B.SHIPPED_BY_ID[id]
    local pick = shipped and BN.PRESET[id] and BN.PRESET[id][1]

    if type(pick) == "table" then pick = pick.model end

    return type(pick) == "string" and pick or BN.STOCK
end

local function staffParts(tile, at, model)
    local kind = tile.kind
    local facing = (at.heading + 180.0) % 360.0

    local function ped(name, x, y, z)
        local wx, wy = toWorld(at, x, y)

        return { model = name, x = wx, y = wy, z = z or at.z, heading = facing, ghost = true, ped = true }
    end

    if kind == "bouncer" then
        if B.isGuard(kind, tile) then return { ped(doorman(), 0.0, 0.0) } end

        local L = casino.bouncer.layoutOf(model)

        return { ped(doorman(), L.guard.x, L.guard.y) }
    end

    if kind == "bar" then
        local BR = casino.bar
        local back = BR.BEHIND[model] or BR.BEHIND[BR.TROLLEY]

        if model ~= BR.TILL then return { ped("s_m_y_barman_01", 0.0, back) } end

        for _, extra in ipairs({ 0.0, 0.35 }) do
            local wx, wy = toWorld(at, 0.0, back + extra)
            local found, ground = GetGroundZFor_3dCoord(wx, wy, at.z + 0.3, false)

            if found and ground < at.z - 0.4 then return { ped("s_m_y_barman_01", 0.0, back + extra, ground) } end
        end

        return { ped("s_m_y_barman_01", 0.0, back, at.z - 1.0) }
    end

    if kind == "cage" then
        local who = casino.cage.CASHIER

        return { ped(who and who.model or "u_f_m_casinocash_01", 0.0, 0.0) }
    end

    return {}
end

local function handParts(hand, at)
    local tile = hand.tile
    local parts = {}
    local key, model = handCabinet(hand)

    if key then
        local paint = tile.vegas and key ~= "crest" and paintOf((B.lookFor(tile.kind, hand.look))) or nil

        local count = hand.bank.arrange == "pod" and 4 or hand.bank.count

        if count >= 2 and MS.FOOT[key] then
            local spots, sign = MS.bankLayout(count, hand.bank.arrange, key)
            local foot = MS.FOOT[key]

            for _, spot in ipairs(spots) do
                local x, y = toWorld(at, spot.x, spot.y)

                parts[#parts + 1] = { model = model, x = x, y = y, z = at.z, heading = (at.heading + spot.h) % 360.0, box = foot, paint = paint }
            end

            local extra = sign and sign.pod and MS.podModel(key) or nil

            if extra then
                local x, y = toWorld(at, sign.x, sign.y)

                parts[#parts + 1] = { model = extra, x = x, y = y, z = at.z, heading = (at.heading + sign.h) % 360.0, ghost = true }
            end

            return parts
        end

        local crest = key == "crest"
        local look = tile.vegas and not crest and B.lookFor(tile.kind, hand.look) or nil

        parts[1] = { model = model, x = at.x, y = at.y, z = at.z, heading = at.heading, box = MS.footOf(tile.kind, look, model) or MS.FOOT[key], paint = paint }

        return parts
    end

    local prize = casino.podium

    if tile.kind == "prize_cash" and prize.displayParts then
        for i, name in ipairs(prize.displayParts(hand.grand and hand.grand.size)) do
            parts[i] = { model = name, x = at.x, y = at.y, z = at.z, heading = at.heading, box = i == 1 and boxOf(tile.kind, nil, name) or nil, ghost = i > 1 or nil }
        end

        return parts
    end

    if tile.kind == "prize_car" then
        local car = prize.cleanCar(hand.grand and hand.grand.car)

        if not (car and IsModelInCdimage(joaat(car)) and IsModelAVehicle(joaat(car))) then car = prize.CAR end

        parts[1] = { model = car, x = at.x, y = at.y, z = at.z, heading = at.heading, box = boxOf(tile.kind, nil, car) }

        return parts
    end

    if B.isGuard(tile.kind, tile) then
        local ped = staffParts(tile, at, nil)[1]

        ped.ghost, ped.box = nil, GUARD_BOX
        parts[1] = ped

        return parts
    end

    local styles = B.stylesOf(tile.kind, tile)

    model = tile.model or styles[hand.style] or P.modelOf(tile.kind, 1)
    parts[1] = { model = model, x = at.x, y = at.y, z = at.z + (tile.rise or 0.0), heading = at.heading, box = boxOf(tile.kind, nil, model), colors = hand.colors }

    for _, ped in ipairs(staffParts(tile, at, model)) do parts[#parts + 1] = ped end

    return parts
end

local function snapBeside(box, aim, except)
    if not S.snap or not box then return nil end

    local best, gap = nil, SNAP_REACH

    for id, place in pairs(P.each()) do
        if id ~= except and member(place) and math.abs(place.z - aim.z) < 1.0 then
            local foot = MS.footOf(place.kind, place, place.model)

            if foot then
                local dx, dy = place.x - aim.x, place.y - aim.y
                local d = math.sqrt(dx * dx + dy * dy)

                if d < gap then best, gap = { place = place, foot = foot }, d end
            end
        end
    end

    if not best then return nil end

    local at = placeAt(best.place)
    local lx, ly = toLocal(at, aim.x, aim.y)
    local foot = best.foot

    if math.abs(ly) > 1.4 then return nil end

    local x

    if lx >= 0 then
        if lx < foot.r * 0.5 then return nil end

        x = foot.r - box.l + SNAP_GAP
    else
        if lx > foot.l * 0.5 then return nil end

        x = foot.l - box.r - SNAP_GAP
    end

    local wx, wy = toWorld(at, x, foot.back - box.back)

    return { x = wx, y = wy, z = at.z, heading = at.heading }
end

local function partsClear(parts, except)
    for _, part in ipairs(parts) do
        local mine = part.machine and part.box and MS.footCorners(part, part.box) or nil

        for id, place in pairs(not part.ghost and P.each() or {}) do
            if not (except and except[id]) and math.abs(place.z - part.z) < 2.0 then
                local dx, dy = place.x - part.x, place.y - part.y
                local d2 = dx * dx + dy * dy

                if d2 < 0.09 then return false, lang:get("builder_hit_on", labelOf(place)) end

                if mine and d2 < 16.0 then
                    local other = MS.footOf(place.kind, place, place.model)

                    if other and MS.footOverlap(mine, MS.footCorners(placeAt(place), other)) > MS.touchOf(part.place, place) then
                        return false, lang:get("builder_hit_into_near", labelOf(place))
                    end
                end
            end
        end
    end

    return true
end

local function insideFloor(at)
    local c = S.casino
    local dx, dy = at.x - c.x, at.y - c.y

    return dx * dx + dy * dy <= (c.reach + 1.0) ^ 2
end

local function ask(name, args)
    S.busy = true
    report()

    local ok, answer = pcall(gg.rpc.call, "builder:" .. name, args)

    if S then
        S.busy = false
        report()
    end

    if not ok or type(answer) ~= "table" then return { ok = false, why = lang:get("builder_no_answer") } end

    return answer
end

local function remember(entry)
    S.undo[#S.undo + 1] = entry

    while #S.undo > 60 do table.remove(S.undo, 1) end

    report()
end

local function lookNow(place)
    local look = MS.LOOKS[place.kind] and MS.lookOf(place.kind, place, place.model) or nil

    if not look then return nil end

    return { family = look.family, trim = look.trim, stool = look.stool, topper = look.topper }
end

local function styleNow(place)
    for index, model in ipairs(B.stylesOf(place.kind, place)) do
        if model == place.model then return index end
    end

    return nil
end

local PD = casino.podium
local WHEEL, PODIUM, CASH, CAR = "prize_wheel", "prize_podium", "prize_cash", "prize_car"

local function grandFresh(kind)
    if kind == WHEEL then return { prize = PD.PRIZE, stand = "alone" } end
    if not PD.KINDS[kind] then return nil end

    return { prize = PD.PRIZE, car = "", paint = PD.PAINT, source = PD.SOURCE, amount = 0, led = PD.LED, spin = PD.SPINS[kind] == true,
        size = kind == PODIUM and PD.SIZE_CAROUSEL or PD.SIZE_NEW }
end

local function choices(list, key)
    local out = {}

    for _, item in ipairs(list) do
        local value = type(item) == "table" and item.id or item

        out[#out + 1] = { value = value, label = lang:get(key:format(value)) }
    end

    return out
end

local function grandView(grand, kind)
    if not grand then return nil end

    local view = { kind = kind }
    local carousel = kind == PODIUM

    if kind == WHEEL or carousel then
        view.prize, view.prizes = grand.prize, {}

        if kind == WHEEL then view.prizes[1] = { value = "none", label = lang:get("builder_ui_grand_none") } end

        view.prizes[#view.prizes + 1] = { value = "cash", label = lang:get("builder_ui_grand_cash") }
        view.prizes[#view.prizes + 1] = { value = "vehicle", label = lang:get("builder_ui_grand_car") }
    end

    if kind == WHEEL then
        if grand.prize ~= "none" then
            view.stand = grand.stand == "carousel" and "carousel" or "alone"
            view.stands = choices({ "alone", "carousel" }, "builder_ui_grand_%s")
        end

        view.note = lang:get(grand.prize == "none" and "builder_ui_grand_hint_none" or "builder_ui_grand_hint_wheel")

        return view
    end

    if kind == CAR or (carousel and grand.prize == "vehicle") then
        view.car, view.carDefault, view.paint = grand.car or "", PD.CAR, grand.paint
        view.paints = choices(PD.PAINTS, "builder_ui_paint_%s")
        view.note = lang:get("builder_ui_grand_hint_car")
    else
        view.source = grand.source == "fixed" and "fixed" or "wheel"
        view.sources = choices(PD.SOURCES, "builder_ui_grand_source_%s")
        view.amount = (tonumber(grand.amount) or 0) > 0 and tostring(math.floor(grand.amount)) or ""
        view.led, view.leds = grand.led or PD.LED, choices(PD.LEDS, "builder_ui_led_%s")
        view.size, view.sizes = PD.sizeOf(kind, grand.size), choices(PD.SIZES, "builder_ui_grand_size_%s")
        view.note = lang:get(view.source == "fixed" and "builder_ui_grand_hint_fixed" or "builder_ui_grand_hint_follow")
    end

    view.spin = grand.spin == true
    view.spins = { { value = true, label = lang:get("builder_ui_grand_spin_on") }, { value = false, label = lang:get("builder_ui_grand_spin_off") } }

    return view
end

local function grandOf(place)
    if not PD.KINDS[place.kind] then return nil end

    local car = PD.cleanCar(place.car)

    return {
        prize = place.prize == "vehicle" and "vehicle" or "cash",
        car = car and car ~= PD.CAR and car or "",
        paint = PD.PAINT_OF[place.paintId] and place.paintId or PD.PAINT,
        source = place.source == "fixed" and "fixed" or PD.SOURCE,
        amount = PD.cleanAmount(place.amount) or 0,
        led = PD.LED_OF[place.ledId] and place.ledId or PD.LED,
        size = PD.sizeOf(place.kind, place.size),
        spin = place.spin == true,
    }
end

local function grandFrom(data, kind)
    if type(data) ~= "table" then return nil end

    if kind == WHEEL then
        local out = {}

        if data.prize == "cash" or data.prize == "vehicle" or data.prize == "none" then out.prize = data.prize end
        if data.stand == "alone" or data.stand == "carousel" then out.stand = data.stand end

        return out
    end

    return PD.clean(kind, data)
end

local BN = casino.bouncer

local function doorView(kind, least, place)
    local mode = B.doorOf(kind, place)

    if not mode then return nil end

    local tiers = { { value = "", label = lang:get("builder_ui_door_everyone") } }

    for _, tier in ipairs(cfg.tiers or {}) do
        if tier.points > 0 then tiers[#tiers + 1] = { value = tier.id, label = lang:get("builder_ui_door_tier", tier.label) } end
    end

    return { mode = mode, least = BN.cleanLeast(least), tiers = tiers }
end

local function placeHand(at)
    local hand = S.hand

    if not hand or S.busy then return end

    local args = {
        tile = hand.tile.id, at = at, look = hand.look, style = hand.style,
        bank = hand.tile.swap == "machine" and { count = hand.bank.count, arrange = hand.bank.arrange } or nil,
        grand = PD.KINDS[hand.tile.kind] and hand.grand or nil,
        door = hand.door,
        zone = B.ZONE[hand.tile.kind] and B.zoneOf(hand.tile.kind, hand.zone) or nil,
        wheel = hand.tile.kind == "prize_wheel" and hand.wheel or nil,
        colors = hand.colors,
    }

    CreateThread(function()
        local answer = ask("add", args)

        if not S then return end

        if not answer.ok then return say(answer.why, "error") end

        local ids = {}

        for _, placed in ipairs(answer.placed or {}) do ids[#ids + 1] = placed.id end

        remember({ op = "add", ids = ids, label = hand.tile.label })
        sound("SELECT")

        local grand = hand.tile.kind == WHEEL and hand.grand
        local kind = grand and grand.prize ~= "none" and (grand.stand == "carousel" and PODIUM or (grand.prize == "vehicle" and CAR or CASH))
        local piece = kind and B.tile(kind)

        if piece and S.hand == hand then
            local fresh = grandFresh(kind)

            fresh.prize = grand.prize
            S.hand = { tile = piece, look = {}, style = 1, bank = hand.bank, grand = fresh }
            say(lang:get("builder_grand_next", piece.label or B.nameOf(kind)), "info")
            report()
        end
    end)
end

local function sendMove(id, at, from)
    CreateThread(function()
        local answer = ask("move", { id = id, at = at })

        if not S then return end

        if not answer.ok then return say(answer.why, "error") end

        if from then remember({ op = "move", id = id, from = from }) end

        sound("NAV_UP_DOWN")
    end)
end

local function sendMoves(moves, back)
    CreateThread(function()
        local answer = ask("moves", { moves = moves })

        if not S then return end

        if not answer.ok then return say(answer.why, "error") end

        if back then remember({ op = "moves", back = back }) end

        sound("NAV_UP_DOWN")
    end)
end

local function movesOf(pending, to)
    local moves, back = {}, {}

    for _, m in ipairs(pending.members) do
        moves[#moves + 1] = { id = m.id, at = carried(m.at, pending.from, to) }
        back[#back + 1] = { id = m.id, at = m.at }
    end

    return moves, back
end

local function sendPending(pending, to)
    if #pending.members <= 1 then return sendMove(pending.id, to, pending.from) end

    sendMoves(movesOf(pending, to))
end

local function sendRemove(place)
    if S.busy then return end

    local ids, set = {}, {}

    for _, p in ipairs(groupOf(place)) do
        ids[#ids + 1] = p.id
        set[p.id] = true
    end

    CreateThread(function()
        local answer = ask("remove", { ids = ids })

        if not S then return end

        if not answer.ok then return say(answer.why, "error") end

        if S.selected and set[S.selected] then S.selected = nil end

        remember({ op = "remove", ids = ids })
        sound("BACK")
    end)
end

local function sendChange(place, args)
    if S.busy then return end

    local back = { id = place.id, tile = tileOf(place) and tileOf(place).id, look = lookNow(place), style = styleNow(place), grand = grandOf(place) }

    if args.door then back = { door = { least = place.least or "" } } end
    if args.zone then back = { zone = B.zoneOf(place.kind, place.zone) } end
    if args.colors then back = { colors = LK.colours(place.model, place.colors) } end
    if args.off ~= nil then back = { off = args.off ~= true } end

    args.id = place.id

    CreateThread(function()
        local answer = ask("change", args)

        if not S then return end

        if not answer.ok then
            local cab = casino.machineCabinet

            if args.look and cab and cab.previewColour then pcall(cab.previewColour, place.id, nil) end

            SendNUIMessage({ action = "builder:refused", data = { id = place.id, why = answer.why, overlap = answer.overlap == true, args = args } })

            return say(answer.why, "error")
        end

        remember({ op = "change", id = place.id, back = back })
        sound("SELECT")
    end)
end

local function undo()
    local entry = table.remove(S.undo)

    if not entry then return say(lang:get("builder_nothing_to_undo"), "info") end

    CreateThread(function()
        local answer

        if entry.op == "add" then
            local ids = {}

            for _, id in ipairs(entry.ids) do
                if P.get(id) then ids[#ids + 1] = id end
            end

            answer = #ids > 0 and ask("remove", { ids = ids }) or nil
        elseif entry.op == "remove" then
            answer = ask("restore", { ids = entry.ids or { entry.id } })
        elseif entry.op == "move" then
            answer = ask("move", { id = entry.id, at = entry.from })
        elseif entry.op == "moves" then
            answer = ask("moves", { moves = entry.back })
        elseif entry.op == "change" and entry.back.door then
            answer = ask("change", { id = entry.id, door = entry.back.door })
        elseif entry.op == "change" and entry.back.zone then
            answer = ask("change", { id = entry.id, zone = entry.back.zone })
        elseif entry.op == "change" and entry.back.colors then
            answer = ask("change", { id = entry.id, colors = entry.back.colors })
        elseif entry.op == "change" and entry.back.off ~= nil then
            answer = ask("change", { id = entry.id, off = entry.back.off })
        elseif entry.op == "offs" then
            for _, id in ipairs(entry.ids) do
                if P.get(id) then
                    answer = ask("change", { id = id, off = entry.back })

                    if not S then return end
                    if not answer.ok then break end
                end
            end
        elseif entry.op == "change" then
            answer = ask("change", { id = entry.id, tile = entry.back.tile, look = entry.back.look, style = entry.back.style, grand = entry.back.grand, force = true })
        end

        if not S then return end

        if answer and not answer.ok then return say(answer.why, "error") end

        sound("BACK")
        report()
    end)
end

local function choicesOf(kind, place)
    local cabinets, trims, styles, stools, toppers = {}, {}, {}, {}, {}

    for _, value in ipairs(B.cabinetsOf(kind)) do cabinets[#cabinets + 1] = { value = value, label = B.CABINET_NAMES[value] or value } end

    if MS.LOOKS[kind] then
        for _, value in ipairs(MS.TRIMS) do
            trims[#trims + 1] = { value = MS.TRIM_HEX[value], hex = MS.TRIM_HEX[value], label = B.TRIM_NAMES[value] or value }
        end
        for _, value in ipairs(MS.STOOLS) do stools[#stools + 1] = { value = value, label = B.stoolName(value) } end
        for _, value in ipairs(MS.TOPPERS) do toppers[#toppers + 1] = { value = value, label = B.topperName(value) } end
    end

    for index in ipairs(B.stylesOf(kind, place)) do styles[#styles + 1] = { value = index, label = B.styleName(kind, index) } end

    return cabinets, trims, styles, stools, toppers
end

local function colourView(model, colors)
    if not LK.of(model) then return nil end

    local now, out = LK.colours(model, colors), {}

    for _, part in ipairs(LK.partsOf(model)) do
        local list = {}

        for _, colour in ipairs(LK.COLOURS[part]) do
            list[#list + 1] = { value = colour.hex, hex = colour.hex, base = colour.base, label = lang:get(("builder_ui_colour_%s"):format(colour.id)) }
        end

        out[#out + 1] = { part = part, label = lang:get(("builder_ui_look_%s"):format(part)), list = list, current = now[part] }
    end

    return out
end

local function handView()
    local hand = S.hand

    if not hand then return nil end

    local cabinets, trims, styles, stools, toppers = choicesOf(hand.tile.kind, hand.tile)
    local look = hand.tile.vegas and B.lookFor(hand.tile.kind, hand.look) or nil
    local family = hand.look.family or (look and look.family)
    local arrangements = {}

    for _, value in ipairs(MS.BANK.arrangements) do arrangements[#arrangements + 1] = { value = value, label = B.arrangeName(value) } end

    return {
        tile = hand.tile.id, label = hand.tile.label, image = hand.tile.image, cat = hand.tile.cat, vegas = hand.tile.vegas == true,
        desc = hand.tile.desc, role = hand.tile.role,
        cabinets = cabinets, trims = trims, stools = stools, styles = styles, style = hand.style,
        family = hand.look.family or (look and look.family), trim = look and look.color,
        stool = hand.look.stool or (look and look.stool),
        toppers = B.topperChoice(family) and toppers or {}, topper = hand.look.topper or (look and look.topper),
        bank = handCabinet(hand) and { count = hand.bank.count, arrange = hand.bank.arrange, most = MS.BANK.most, arrangements = arrangements } or nil,
        heading = math.floor(S.heading + 0.5) % 360,
        why = S.why,
        grand = grandView(hand.grand, hand.tile.kind),
        door = hand.door and doorView(hand.tile.kind, hand.door.least, hand.tile) or nil,
        zone = B.ZONE[hand.tile.kind] and B.zoneOf(hand.tile.kind, hand.zone) or nil,
        wheel = hand.tile.kind == "prize_wheel" and handWheel(hand) or nil,
        colors = colourView(B.stylesOf(hand.tile.kind, hand.tile)[hand.style] or P.modelOf(hand.tile.kind, 1), hand.colors),
    }
end

local function isOff(place)
    local list = GlobalState.gg_casino_off

    if type(list) == "table" then return list[tostring(place.id)] == true end

    return place.off == true
end

local function sendPower(place, off)
    if S.busy then return end

    local ids = {}

    for _, p in ipairs(groupOf(place)) do
        if B.doorOf(p.kind) == "play" and isOff(p) ~= off then ids[#ids + 1] = p.id end
    end

    if #ids == 0 then return end
    if #ids == 1 and ids[1] == place.id then return sendChange(place, { off = off }) end

    CreateThread(function()
        local done, why = {}, nil

        for _, id in ipairs(ids) do
            local answer = ask("change", { id = id, off = off })

            if not S then return end

            if answer.ok then done[#done + 1] = id else why = why or answer.why end
        end

        if #done > 0 then
            remember({ op = "offs", ids = done, back = not off })
            sound("SELECT")
        end

        if why then say(why, "error") end
    end)
end

AddStateBagChangeHandler("gg_casino_off", "global", function()
    if S then S.dirty = true end
end)

local function selView()
    local place = S.selected and P.get(S.selected)

    if not place or not member(place) then return nil end

    local tile = tileOf(place)
    local cabinets, trims, styles, stools, toppers = choicesOf(place.kind, place)
    local look = lookNow(place)

    local bank = nil

    if tonumber(place.bank) then
        local single = S.single

        S.single = false

        local size = #groupOf(place)

        S.single = single

        if size > 1 then bank = { size = size, single = single == true, pod = place.pod == true } end
    end

    return {
        id = place.id, tile = tile and tile.id, label = labelOf(place), image = tile and tile.image, cat = tile and tile.cat,
        desc = tile and tile.desc, role = tile and tile.role,
        swap = tile and tile.swap, cabinets = cabinets, trims = trims, stools = stools, styles = styles, style = styleNow(place),
        family = look and look.family, trim = look and MS.trimHex(look.trim), stool = look and look.stool, heading = math.floor((place.h or 0.0) + 0.5) % 360,
        toppers = look and B.topperChoice(look.family) and toppers or {}, topper = look and look.topper,
        busy = S.busy, grand = grandView(grandOf(place), place.kind), bank = bank, door = doorView(place.kind, place.least, place), zone = B.ZONE[place.kind] and B.zoneOf(place.kind, place.zone) or nil,
        wheel = place.kind == "prize_wheel" and { mode = "placed", place = place.id } or nil,
        colors = colourView(place.model, place.colors),
        power = B.doorOf(place.kind) == "play" and { on = not isOff(place) } or nil,
    }
end

local function sendState()
    S.dirty = false

    SendNUIMessage({ action = "builder:state", data = {
        tool = S.tool, toolbox = S.toolbox, snap = S.snap, speed = S.speed, speeds = #SPEEDS, busy = S.busy,
        hand = handView(), sel = selView(), hover = S.hoverLabel, undo = #S.undo,
        suites = { list = S.suites or {}, suite = S.suite, step = S.suiteStep },
    } })
end

local function sendPlaced()
    S.placedDirty = false

    local list = {}

    for id, place in pairs(P.each()) do
        if member(place) then
            local tile = tileOf(place)

            list[#list + 1] = { id = id, tile = tile and tile.id, label = labelOf(place), cat = tile and tile.cat or "more", image = tile and tile.image, swap = tile and tile.swap }
        end
    end

    table.sort(list, function(a, b)
        if a.label ~= b.label then return a.label < b.label end

        return a.id < b.id
    end)

    SendNUIMessage({ action = "builder:placed", data = { list = list } })
end

P.listen(function()
    if S then S.placedDirty = true end
end)

local function blockControls()
    for _, control in ipairs(BLOCK) do DisableControlAction(0, control, true) end

    DisablePlayerFiring(PlayerId(), true)
end

local function pressed(control)
    return IsDisabledControlJustPressed(0, control)
end

local function held(control)
    return IsDisabledControlPressed(0, control)
end

local function clicked()
    return pressed(CONTROL.click) or pressed(CONTROL.clickCursor)
end

local function clickHeld()
    return held(CONTROL.click) or held(CONTROL.clickCursor)
end

local function setTool(tool)
    if S.tool == tool then return end

    S.tool = tool
    S.drag, S.pending = nil, nil
    S.suiteStep = nil

    if tool ~= "place" then clearGhosts() end

    sound("NAV_UP_DOWN")
    report()
end

local function wheelStep()
    local wheel = 0

    if pressed(CONTROL.wheelUp) then wheel = 1 end
    if pressed(CONTROL.wheelDown) then wheel = -1 end

    return wheel
end

local function membersOf(place)
    local group = groupOf(place)
    local members = {}

    for _, p in ipairs(group) do members[#members + 1] = { id = p.id, model = p.model, at = placeAt(p) } end

    return members, (#group > 1 and pivotOf(group, place) or placeAt(place))
end

local function pendingOf(place)
    if S.pending and S.pending.id == place.id then return S.pending end

    local members, pivot = membersOf(place)

    S.pending = { id = place.id, model = place.model, members = members, from = pivot, at = { x = pivot.x, y = pivot.y, z = pivot.z, heading = pivot.heading } }

    return S.pending
end

local function showPending(pending, colour)
    local list = {}

    for _, m in ipairs(pending.members) do
        local at = carried(m.at, pending.from, pending.at)
        local place = P.get(m.id)

        list[#list + 1] = { model = m.model, x = at.x, y = at.y, z = at.z, heading = at.heading, colors = place and place.colors, paint = placePaint(place) }

        if place and colour then drawBox(at, boxOf(place.kind, place, place.model), colour) end
    end

    showGhosts(list)
end

local function settlePending()
    local pending = S.pending

    if not pending or now() < pending.until_ then return end

    S.pending = nil

    local from, at = pending.from, pending.at

    if math.abs(from.x - at.x) < 0.001 and math.abs(from.y - at.y) < 0.001 and math.abs(from.z - at.z) < 0.001 and math.abs(((from.heading - at.heading + 540) % 360) - 180) < 0.01 then
        clearGhosts()

        return
    end

    sendPending(pending, at)
end

local function turnBy(wheel)
    local step = held(CONTROL.ctrl) and 45.0 or held(CONTROL.slow) and 1.0 or TURN

    return wheel * step
end

local function placeFrame()
    if not S.hand then
        clearGhosts()

        return
    end

    local wheel = (not S.looking and not S.over) and wheelStep() or 0

    if wheel ~= 0 then
        if held(CONTROL.alt) then
            S.lift = clamp(S.lift + wheel * (held(CONTROL.slow) and 0.01 or LIFT), -2.0, 4.0)
        else
            S.heading = (S.heading + turnBy(wheel)) % 360
        end

        report()
    end

    if handCabinet(S.hand) and not S.typing then
        local bank = S.hand.bank
        local changedBank = false

        if pressed(CONTROL.arrowUp) then bank.count, changedBank = math.min(MS.BANK.most, bank.count + 1), true end
        if pressed(CONTROL.arrowDown) then bank.count, changedBank = math.max(1, bank.count - 1), true end

        if pressed(CONTROL.arrowRight) or pressed(CONTROL.arrowLeft) then
            local list, at = MS.BANK.arrangements, 1

            for i, value in ipairs(list) do if value == bank.arrange then at = i end end

            at = (at + (pressed(CONTROL.arrowRight) and 1 or -1) - 1) % #list + 1
            bank.arrange, changedBank = list[at], true

            if bank.arrange == "pod" then bank.count = 4 elseif bank.count < 2 then bank.count = 2 end
        end

        if changedBank then sound("NAV_UP_DOWN") report() end
    end

    if not S.aim or S.over or S.looking then
        clearGhosts()

        return
    end

    local at = { x = S.aim.x, y = S.aim.y, z = S.aim.z + S.lift, heading = S.heading }
    local parts = handParts(S.hand, at)
    local machine = handCabinet(S.hand) ~= nil

    if machine and #parts == 1 then
        local snapped = snapBeside(parts[1].box, S.aim)

        if snapped then
            at = { x = snapped.x, y = snapped.y, z = snapped.z + S.lift, heading = snapped.heading }
            parts = handParts(S.hand, at)
        end
    end

    for _, part in ipairs(parts) do part.machine = machine and not part.ghost end

    local clear, why = partsClear(parts)
    local inside = insideFloor(at)

    if not inside then clear, why = false, lang:get("builder_hit_outside") end

    if S.hand.tile.kind == "cage" and parts[1] then parts[1].hidden = true end

    showGhosts(parts)

    if B.ZONE[S.hand.tile.kind] then
        drawUseBox({ x = at.x, y = at.y, z = at.z, heading = at.heading or S.heading }, S.hand.tile.kind, S.hand.zone, S.hand.tile.own)
    end

    if ZONES[S.hand.tile.kind] and not B.ZONE[S.hand.tile.kind] and parts[1] and parts[1].box then drawZone(at, parts[1].box, S.hand.tile.label) end

    for _, part in ipairs(parts) do
        if part.box and not part.hidden then drawBox(part, part.box, clear and COLOURS.clear or COLOURS.bad) end
    end

    local hint = not clear and why or nil

    if hint ~= S.why then S.why = hint report() end

    if clicked() then
        if not clear then
            say(lang:get("builder_no_fit_there", why), "error")
        else
            placeHand(at)
        end
    end
end

local function editFrame()
    local place = S.selected and P.get(S.selected)

    if S.selected and (not place or not member(place)) then
        S.selected, S.pending, S.drag = nil, nil, nil
        clearGhosts()
        report()
    end

    local hover = (not S.over and not S.looking) and hovered() or nil
    local label = hover and labelOf(hover) or nil

    if label ~= S.hoverLabel then S.hoverLabel = label report() end

    if hover and hover.id ~= S.selected then
        for _, p in ipairs(groupOf(hover)) do
            if p.id ~= S.selected then drawBox(placeAt(p), boxOf(p.kind, p, p.model), COLOURS.hover) end
        end
    end

    if S.drag then
        local drag = S.drag
        local target = P.get(drag.id)

        if not target then
            S.drag = nil
            clearGhosts()

            return
        end

        local onFloor = drag.grab and planeHit(drag.plane)

        if onFloor then
            local ax, ay = onFloor.x - drag.grab.x, onFloor.y - drag.grab.y

            if not drag.moving and ax * ax + ay * ay > DRAG_START * DRAG_START then drag.moving = true end

            if drag.moving then
                local at = { x = drag.from.x + ax, y = drag.from.y + ay, z = drag.from.z, heading = drag.from.heading }
                local alone = #drag.members == 1

                local box = boxOf(target.kind, target, target.model)
                local snapped = alone and MS.footOf(target.kind, target, target.model) and snapBeside(box, { x = at.x, y = at.y, z = at.z }, target.id) or nil

                if snapped then at = snapped end

                drag.at = at

                local ghosts, parts = {}, {}

                for _, m in ipairs(drag.members) do
                    local p = P.get(m.id)
                    local to = carried(m.at, drag.from, at)

                    ghosts[#ghosts + 1] = { model = m.model, x = to.x, y = to.y, z = to.z, heading = to.heading, colors = p and p.colors, paint = placePaint(p) }

                    if p then
                        local foot = MS.footOf(p.kind, p, p.model)

                        parts[#parts + 1] = { x = to.x, y = to.y, z = to.z, heading = to.heading, box = boxOf(p.kind, p, p.model), machine = foot ~= nil, place = p }
                    end
                end

                showGhosts(ghosts)

                local clear = partsClear(parts, drag.except) and insideFloor(at)

                for _, part in ipairs(parts) do drawBox(part, part.box, clear and COLOURS.clear or COLOURS.bad) end

                drag.clear = clear
            end
        end

        if not clickHeld() then
            S.drag = nil
            clearGhosts()

            if drag.moving and drag.at then
                if drag.clear then
                    sendPending(drag, drag.at)
                else
                    say(lang:get("builder_no_fit"), "error")
                end
            end
        end

        return
    end

    if place then
        local pending = S.pending and S.pending.id == place.id and S.pending or nil

        if pending then
            showPending(pending, COLOURS.picked)
        else
            for _, p in ipairs(groupOf(place)) do drawBox(placeAt(p), boxOf(p.kind, p, p.model), COLOURS.picked) end
        end

        if B.ZONE[place.kind] then drawUseBox(placeAt(place), place.kind, place.zone, place.own) end

        local wheel = (not S.looking and not S.over) and wheelStep() or 0
        local nudged = false

        if wheel ~= 0 then
            pending = pendingOf(place)

            if held(CONTROL.alt) then
                pending.at.z = pending.at.z + wheel * (held(CONTROL.slow) and 0.01 or LIFT)
            else
                pending.at.heading = (pending.at.heading + turnBy(wheel)) % 360
            end

            nudged = true
        end

        if not S.typing then
            local fx, fy, _, rx, ry = cameraBasis()
            local flat = math.sqrt(fx * fx + fy * fy)

            if flat > 0.01 then fx, fy = fx / flat, fy / flat end

            local step = held(CONTROL.slow) and 0.01 or NUDGE
            local mx, my = 0.0, 0.0

            if pressed(CONTROL.arrowUp) then mx, my = mx + fx * step, my + fy * step end
            if pressed(CONTROL.arrowDown) then mx, my = mx - fx * step, my - fy * step end
            if pressed(CONTROL.arrowRight) then mx, my = mx + rx * step, my + ry * step end
            if pressed(CONTROL.arrowLeft) then mx, my = mx - rx * step, my - ry * step end

            if mx ~= 0.0 or my ~= 0.0 then
                pending = pendingOf(place)
                pending.at.x, pending.at.y = pending.at.x + mx, pending.at.y + my
                nudged = true
            end
        end

        if nudged then
            pending.until_ = now() + SETTLE
            report()
        end

        if pressed(CONTROL.delete) and not S.typing then sendRemove(place) end
    end

    if S.pending then settlePending() end

    if clicked() and not S.over and not S.looking then
        if hover then
            if S.pending and S.pending.id ~= hover.id then S.pending.until_ = 0 settlePending() end

            local was = S.selected and P.get(S.selected)

            if not (was and was.bank ~= nil and tonumber(was.bank) == tonumber(hover.bank)) then S.single = false end

            S.selected = hover.id
            local from = placeAt(hover)
            local plane = math.max(from.z, math.min(S.aim.z, S.camera.z - 0.5))
            local members, pivot = membersOf(hover)

            S.drag = { id = hover.id, from = pivot, members = members, except = idsOf(members), plane = plane, grab = planeHit(plane) }

            sound("NAV_UP_DOWN")
            report()
        elseif S.selected then
            if S.pending then S.pending.until_ = 0 settlePending() end

            S.selected = nil
            clearGhosts()
            report()
        end
    end
end

local function deleteFrame()
    local hover = (not S.over and not S.looking) and hovered() or nil
    local label = hover and labelOf(hover) or nil

    if label ~= S.hoverLabel then S.hoverLabel = label report() end

    if hover then
        for _, p in ipairs(groupOf(hover)) do drawBox(placeAt(p), boxOf(p.kind, p, p.model), COLOURS.gone) end
    end

    if hover and clicked() then sendRemove(hover) end
end

local SUITE_SPOT = { l = -0.3, r = 0.3, front = 0.3, back = 0.3 }
local SUITE_CLOSE = 0.5

local function suiteOf(id)
    for _, suite in ipairs(S.suites or {}) do
        if suite.id == id then return suite end
    end

    return nil
end

local function suiteMiddle(suite)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge

    for _, q in ipairs(suite.bounds) do
        x0, y0, x1, y1 = math.min(x0, q.x), math.min(y0, q.y), math.max(x1, q.x), math.max(y1, q.y)
    end

    if x0 > x1 then return nil end

    return (x0 + x1) * 0.5, (y0 + y1) * 0.5
end

local function spotHeading(suite, field, at)
    if field == "door" then
        local mx, my = suiteMiddle(suite)

        if mx then return casino.bounds.headingOf(at.x - mx, at.y - my) end
    end

    return at.heading or 0.0
end

local function drawSpot(at, heading, colour)
    drawBox({ x = at.x, y = at.y, z = at.z, heading = (heading + 180.0) % 360.0 }, SUITE_SPOT, colour)
end

local function drawSuite(suite, colour, tall)
    local pts = suite.bounds
    local n = #pts

    if n == 0 then return end

    local high = -math.huge

    for _, q in ipairs(pts) do high = math.max(high, q.z) end

    local top = high + (suite.height or 4)

    for i = 1, n do
        local a, b = pts[i], pts[i % n + 1]

        if n >= 3 or i < n then
            line(a.x, a.y, a.z + 0.05, b.x, b.y, b.z + 0.05, colour)

            if tall and n >= 3 then line(a.x, a.y, top, b.x, b.y, top, colour) end
        end

        if tall then line(a.x, a.y, a.z + 0.05, a.x, a.y, n >= 3 and top or a.z + 0.6, colour) end
    end
end

local function suiteUnder()
    if not S.aim then return nil end

    for _, suite in ipairs(S.suites or {}) do
        local pts = suite.bounds

        if #pts >= 3 then
            local low, high = math.huge, -math.huge

            for _, q in ipairs(pts) do low, high = math.min(low, q.z), math.max(high, q.z) end

            if S.aim.z >= low - 2.0 and S.aim.z <= high + (suite.height or 4) and casino.bounds.inPoly(pts, S.aim.x, S.aim.y) then
                return suite
            end
        end
    end

    return nil
end

local function suiteAsk(args, after)
    if S.busy then return end

    CreateThread(function()
        local answer = ask("suite", args)

        if not S then return end

        if not answer.ok then
            say(answer.why, "error")
            report()

            return
        end

        if type(answer.suites) == "table" then S.suites = answer.suites end
        if after then after(answer) end

        report()
    end)
end

local function suiteStep(step)
    S.suiteStep = step

    if step == "guard" or step == "desk" or step == "reception" then
        local suite = suiteOf(S.suite)
        local was = suite and suite[step]

        S.spotTurn = was and was.heading or (S.yaw + 180.0) % 360.0
    end

    sound("NAV_UP_DOWN")
    report()
end

local function cornerBack()
    local suite = suiteOf(S.suite)

    if suite and #suite.bounds > 0 then suiteAsk({ op = "corner", id = suite.id, at = false }) end
end

local function boundsDone(suite)
    if #suite.bounds < 3 then return say(lang:get("builder_suite_need_corners"), "error") end

    sound("SELECT")
    suiteStep(not suite.door and "door" or nil)
end

local function suitesFrame()
    local suite = S.suite and suiteOf(S.suite)

    if S.suite and not suite then S.suite, S.suiteStep = nil, nil report() end

    local free = not S.over and not S.looking and not S.busy
    local aim = (not S.over and not S.looking) and S.aim or nil
    local under = (not S.suiteStep) and aim and suiteUnder() or nil
    local label = under and under.name or nil

    if label ~= S.hoverLabel then S.hoverLabel = label report() end

    for _, other in ipairs(S.suites or {}) do
        local mine = suite and other.id == suite.id

        drawSuite(other, mine and COLOURS.picked or (under and other.id == under.id) and COLOURS.hover or COLOURS.edge, mine)

        if mine then
            if other.door then drawSpot(other.door, spotHeading(other, "door", other.door), other.warn and COLOURS.bad or COLOURS.clear) end
            if other.guard then drawSpot(other.guard, other.guard.heading or 0.0, COLOURS.picked) end
            if other.desk then drawSpot(other.desk, other.desk.heading or 0.0, COLOURS.picked) end
            if other.reception then drawSpot(other.reception, other.reception.heading or 0.0, COLOURS.picked) end
        end
    end

    local step = suite and S.suiteStep or nil

    if step == "bounds" then
        local pts = suite.bounds
        local last = pts[#pts]
        local inside = aim and insideFloor(aim)
        local colour = inside and COLOURS.clear or COLOURS.bad

        if aim then
            if last then line(last.x, last.y, last.z + 0.05, aim.x, aim.y, aim.z + 0.05, colour) end

            line(aim.x, aim.y, aim.z, aim.x, aim.y, aim.z + 0.8, colour)
        end

        if not S.typing and pressed(CONTROL.delete) then cornerBack() end
        if not S.typing and pressed(CONTROL.enter) then boundsDone(suite) end

        if free and aim and clicked() then
            local first = pts[1]

            if #pts >= 3 and (aim.x - first.x) ^ 2 + (aim.y - first.y) ^ 2 <= SUITE_CLOSE * SUITE_CLOSE then
                boundsDone(suite)
            elseif not inside then
                say(lang:get("builder_outside", S.casino.name), "error")
            else
                sound("SELECT")
                suiteAsk({ op = "corner", id = suite.id, at = { x = aim.x, y = aim.y, z = aim.z } })
            end
        end
    elseif step == "door" or step == "guard" or step == "desk" or step == "reception" then
        local wheel = (step ~= "door" and free) and wheelStep() or 0

        if wheel ~= 0 then S.spotTurn = (S.spotTurn + turnBy(wheel)) % 360.0 end

        if aim then
            local heading = step == "door" and spotHeading(suite, "door", aim) or S.spotTurn
            local ok = insideFloor(aim)

            drawSpot(aim, heading, ok and COLOURS.clear or COLOURS.bad)

            if free and clicked() then
                if not ok then
                    say(lang:get("builder_outside", S.casino.name), "error")
                else
                    sound("SELECT")
                    suiteAsk({ op = "spot", id = suite.id, field = step, at = { x = aim.x, y = aim.y, z = aim.z, heading = heading } }, function()
                        if S.suiteStep == step then S.suiteStep = nil end
                    end)
                end
            end
        end
    elseif free and under and clicked() then
        S.suite = under.id
        sound("NAV_UP_DOWN")
        report()
    end
end

local function drawFloorEdge()
    local c = S.casino
    local dx, dy = S.camera.x - c.x, S.camera.y - c.y
    local d = math.sqrt(dx * dx + dy * dy)

    if math.abs(d - c.reach) > 40.0 then return end

    local steps = math.max(32, math.floor(c.reach / 2))
    local z = (S.aim and S.aim.z or c.z) + 0.05

    for i = 0, steps - 1 do
        local a, b = i / steps * math.pi * 2, (i + 1) / steps * math.pi * 2
        local ax, ay = c.x + math.cos(a) * c.reach, c.y + math.sin(a) * c.reach

        if (ax - S.camera.x) ^ 2 + (ay - S.camera.y) ^ 2 < 1600 then
            line(ax, ay, z, c.x + math.cos(b) * c.reach, c.y + math.sin(b) * c.reach, z, COLOURS.edge)
        end
    end
end

local function zonesFrame()
    local cam = S.camera
    local reach = ZONE_REACH * ZONE_REACH

    for _, place in pairs(P.each()) do
        if ZONES[place.kind] and (place.x - cam.x) ^ 2 + (place.y - cam.y) ^ 2 < reach and member(place) then
            drawZone(placeAt(place), boxOf(place.kind, place, place.model), labelOf(place))
        end
    end
end

local function keysFrame()
    if S.typing then return end

    if pressed(CONTROL.toolbox) then
        S.toolbox = not S.toolbox
        sound("NAV_UP_DOWN")
        report()
    end

    if pressed(CONTROL.tool1) then setTool("place") end
    if pressed(CONTROL.tool2) then setTool("edit") end
    if pressed(CONTROL.tool3) then setTool("delete") end
    if pressed(CONTROL.tool4) then setTool("suites") end

    if pressed(CONTROL.snap) then
        S.snap = not S.snap
        SetResourceKvpInt(KVP .. "snap", S.snap and 1 or 2)
        sound("NAV_UP_DOWN")
        report()
    end

    if held(CONTROL.ctrl) and pressed(CONTROL.undo) and not S.busy then
        if S.tool == "suites" then
            if S.suiteStep == "bounds" then cornerBack() end
        else
            undo()
        end
    end
end

local leave

local function backFrame()
    if not pressed(CONTROL.leave) then return end
    if S.typing then return end

    if S.drag then
        S.drag = nil
        clearGhosts()
    elseif S.tool == "suites" and S.suiteStep then
        S.suiteStep = nil
    elseif S.tool == "suites" and S.suite then
        S.suite = nil
    elseif S.tool == "place" and S.hand then
        S.hand = nil
        clearGhosts()
    elseif S.selected then
        if S.pending then S.pending.until_ = 0 settlePending() end

        S.selected = nil
        clearGhosts()
    else
        return leave()
    end

    sound("BACK")
    report()
end

local function frame(dt)
    blockControls()
    HideHudAndRadarThisFrame()

    flyFrame(dt)
    aimFrame()
    keysFrame()

    if S.tool == "place" then
        placeFrame()
    elseif S.tool == "edit" then
        editFrame()
    elseif S.tool == "suites" then
        suitesFrame()
    else
        deleteFrame()
    end

    drawFloorEdge()
    zonesFrame()
    backFrame()

    if not S then return end

    if S.dirty then sendState() end
    if S.placedDirty and (not S.placedAt or now() - S.placedAt > 300) then
        S.placedAt = now()
        sendPlaced()
    end
end

local function fadeOut()
    if IsScreenFadedOut() then return end

    DoScreenFadeOut(FADE_MS)

    local limit = now() + FADE_MS + 600

    while not IsScreenFadedOut() and now() < limit do Wait(0) end
end

local function catalogView()
    local tiles = {}

    for _, tile in ipairs(B.tiles()) do
        tiles[#tiles + 1] = {
            id = tile.id, kind = tile.kind, cat = tile.cat, label = tile.label, image = tile.image, swap = tile.swap, vegas = tile.vegas == true,
            desc = tile.desc, role = tile.role,
        }
    end

    return { cats = B.cats(), tiles = tiles }
end

local function wordsView()
    local words = {}

    for key, text in pairs(lang.strings) do
        if key:sub(1, 11) == "builder_ui_" or key:sub(1, 12) == "builder_key_" then words[key] = text end
    end

    return words
end

local function open(answer, done)
    local c = answer.casino
    local known = {}

    for _, id in ipairs(answer.known or {}) do known[tostring(id)] = true end

    fadeOut()

    local ped = PlayerPedId()
    local me = GetEntityCoords(ped)
    local speed = GetResourceKvpInt(KVP .. "speed")
    local snap = GetResourceKvpInt(KVP .. "snap")

    S = {
        casino = c, known = known, done = done,
        tool = "place", toolbox = true, snap = snap ~= 2, speed = (speed >= 1 and speed <= #SPEEDS) and speed or SPEED,
        cursor = { x = 0.5, y = 0.5 }, ghosts = {}, undo = {}, owners = {},
        suites = type(answer.suites) == "table" and answer.suites or {},
        heading = 0.0, lift = 0.0, focus = nil, dirty = true, placedDirty = true,
        ped = { entity = ped, frozen = IsEntityPositionFrozen(ped) },
    }

    local dx, dy = me.x - c.x, me.y - c.y
    local onFloor = dx * dx + dy * dy <= c.reach * c.reach and math.abs(me.z - c.z) < 6.0

    if onFloor then
        local cam = GetGameplayCamCoord()
        local rot = GetGameplayCamRot(2)

        S.camera = { x = cam.x, y = cam.y, z = cam.z }
        S.yaw, S.pitch = rot.z % 360, clamp(rot.x, -PITCH_LIMIT, PITCH_LIMIT)
    else
        flyTo({ x = c.x, y = c.y, z = c.z + 6.0, heading = c.heading })
        S.camera.z = c.z + 14.0
        S.pitch = -40.0
    end

    S.heading = S.yaw

    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)

    S.cam = CreateCam("DEFAULT_SCRIPTED_CAMERA", true)

    SetCamCoord(S.cam, S.camera.x, S.camera.y, S.camera.z)
    SetCamRot(S.cam, S.pitch, 0.0, S.yaw, 2)
    SetCamFov(S.cam, FOV)
    SetCamActive(S.cam, true)
    RenderScriptCams(true, false, 0, true, true)
    SetFocusPosAndVel(S.camera.x, S.camera.y, S.camera.z, 0.0, 0.0, 0.0)
    P.eye = vector3(S.camera.x, S.camera.y, S.camera.z)

    setFocus(true)

    SendNUIMessage({ action = "builder:open", data = { casino = { id = c.id, name = c.name, reach = c.reach }, catalog = catalogView(), words = wordsView() } })
    sendState()
    sendPlaced()

    local stop = now() + 1200

    while now() < stop do
        SetFocusPosAndVel(S.camera.x, S.camera.y, S.camera.z, 0.0, 0.0, 0.0)
        RequestCollisionAtCoord(c.x, c.y, c.z)
        Wait(0)
    end

    if not onFloor then
        startOver(c)
        SetCamCoord(S.cam, S.camera.x, S.camera.y, S.camera.z)
        SetCamRot(S.cam, S.pitch, 0.0, S.yaw, 2)
        SetFocusPosAndVel(S.camera.x, S.camera.y, S.camera.z, 0.0, 0.0, 0.0)
        P.eye = vector3(S.camera.x, S.camera.y, S.camera.z)
        S.heading = S.yaw
    end

    DoScreenFadeIn(FADE_MS)

    CreateThread(function()
        local last = now()

        while S do
            local t = now()
            local ok, err = pcall(frame, math.min((t - last) / 1000.0, 0.1))

            last = t

            if not ok then
                gg.print.error(("Builder: %s"):format(tostring(err)))

                if S then leave() end
            end

            Wait(0)
        end
    end)
end

leave = function()
    local session = S

    if not session or session.leaving then return end

    session.leaving = true

    if session.pending then
        local pending = session.pending

        session.pending = nil

        if #pending.members > 1 then
            pcall(gg.rpc.call, "builder:moves", { moves = (movesOf(pending, pending.at)) })
        else
            pcall(gg.rpc.call, "builder:move", { id = pending.id, at = pending.at })
        end
    end

    fadeOut()

    S = session
    clearGhosts()
    S = nil

    P.eye = nil

    SendNUIMessage({ action = "builder:close" })
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)

    RenderScriptCams(false, false, 0, true, true)

    if session.cam then DestroyCam(session.cam, false) end

    ClearFocus()

    local ped = session.ped.entity

    if DoesEntityExist(ped) then
        if not session.ped.frozen then FreezeEntityPosition(ped, false) end

        SetEntityInvincible(ped, false)
    end

    pcall(gg.rpc.call, "builder:close")

    TriggerEvent("gg_lib:settings:away", false)
    DoScreenFadeIn(FADE_MS)

    if session.done then session.done(true) end
end

local function build(row, done)
    if S then return done(false, lang:get("builder_already_open")) end
    if IsPedInAnyVehicle(PlayerPedId(), false) then return done(false, lang:get("builder_leave_vehicle")) end

    local ok, answer = pcall(gg.rpc.call, "builder:open", row)

    if not ok or type(answer) ~= "table" then return done(false, lang:get("builder_no_answer")) end
    if not answer.ok then return done(false, answer.why) end

    TriggerEvent("gg_lib:settings:away", true)

    local opened, err = pcall(open, answer, done)

    if not opened then
        gg.print.error(("Builder: %s"):format(tostring(err)))

        if S then
            leave()
        else
            DoScreenFadeIn(FADE_MS)
            TriggerEvent("gg_lib:settings:away", false)
            done(false, tostring(err))
        end
    end
end

settings.rowAction("casino_build", function(row, done)
    CreateThread(function() build(row, done) end)
end)

function B.openNearest(done)
    local rows = cfg.settings and cfg.settings.casinos and cfg.settings.casinos.list
    local me = GetEntityCoords(PlayerPedId())
    local best, bestScore = nil, math.huge

    for _, row in ipairs(type(rows) == "table" and rows or {}) do
        local centre = type(row) == "table" and type(row.centre) == "table" and row.centre or nil
        local x, y, z = centre and tonumber(centre.x), centre and tonumber(centre.y), centre and tonumber(centre.z)

        if x and y and z then
            local dx, dy = me.x - x, me.y - y
            local away = math.sqrt(dx * dx + dy * dy)
            local reach = tonumber(row.reach) or B.REACH.default
            local score = (away <= reach and math.abs(me.z - z) < 80.0) and away - 100000.0 or away

            if score < bestScore then best, bestScore = row, score end
        end
    end

    if not best then return done(false, lang:get("builder_none_yet")) end

    CreateThread(function() build(best, done) end)
end

settings.rowAction("casino_goto", function(row, done)
    local centre = type(row) == "table" and type(row.centre) == "table" and row.centre or nil

    if not centre or not tonumber(centre.x) then return done(false, lang:get("builder_need_where")) end
    if (tonumber(row.bucket) or 0) ~= 0 then return done(false, lang:get("builder_goto_instance")) end

    local ped = PlayerPedId()

    if IsPedInAnyVehicle(ped, false) then return done(false, lang:get("builder_leave_vehicle")) end

    local x, y, z = tonumber(centre.x), tonumber(centre.y), tonumber(centre.z) or 0.0

    RequestCollisionAtCoord(x, y, z)
    SetEntityCoords(ped, x, y, z + 0.5, false, false, false, false)
    SetEntityHeading(ped, tonumber(centre.heading) or 0.0)

    done(true)
end)

local function nui(name, fn)
    RegisterNUICallback(("builder_%s"):format(name), function(data, cb)
        if S and not S.leaving then
            local ok, err = pcall(fn, type(data) == "table" and data or {})

            if not ok then gg.print.error(("Builder %s: %s"):format(name, tostring(err))) end
        end

        cb({ ok = true })
    end)
end

nui("over", function(data) S.over = data.over == true end)
nui("typing", function(data) S.typing = data.on == true end)
nui("leave", function() CreateThread(leave) end)
nui("undo", function() if not S.busy then undo() end end)
nui("tool", function(data)
    if data.tool == "place" or data.tool == "edit" or data.tool == "delete" or data.tool == "suites" then setTool(data.tool) end
end)

nui("suite_new", function()
    suiteAsk({ op = "new" }, function(answer)
        setTool("suites")
        S.suite = answer.id
        suiteStep("bounds")
    end)
end)

nui("suite_pick", function(data)
    local suite = suiteOf(tostring(data.id or ""))

    setTool("suites")
    S.suite = suite and suite.id or nil
    S.suiteStep = nil

    if suite and data.fly then
        local mx, my = suiteMiddle(suite)
        local at = suite.door or suite.bounds[1]

        if mx and at then flyTo({ x = mx, y = my, z = at.z, heading = S.yaw }) elseif at then flyTo({ x = at.x, y = at.y, z = at.z, heading = S.yaw }) end
    end

    sound("NAV_UP_DOWN")
    report()
end)

nui("suite_step", function(data)
    local step = data.step

    if not suiteOf(S.suite) then return end
    if step ~= "bounds" and step ~= "door" and step ~= "guard" and step ~= "desk" and step ~= "reception" then step = nil end

    suiteStep(step)
end)

nui("suite_set", function(data)
    local suite = suiteOf(S.suite)

    if not suite then return end

    if data.name ~= nil then
        suiteAsk({ op = "name", id = suite.id, name = tostring(data.name) })
    elseif data.private ~= nil then
        suiteAsk({ op = "private", id = suite.id, on = data.private == true })
    elseif tonumber(data.height) then
        suiteAsk({ op = "height", id = suite.id, height = math.floor(tonumber(data.height)) })
    elseif data.clear == "bounds" then
        if S.suiteStep == "bounds" then S.suiteStep = nil end

        suiteAsk({ op = "clear", id = suite.id })
    elseif data.clear == "guard" or data.clear == "desk" or data.clear == "reception" then
        suiteAsk({ op = "spot", id = suite.id, field = data.clear, at = false })
    elseif data.redraw == true then
        suiteAsk({ op = "clear", id = suite.id }, function() suiteStep("bounds") end)
    elseif data.back == true then
        cornerBack()
    elseif data.done == true then
        boundsDone(suite)
    end
end)

nui("suite_remove", function(data)
    local suite = suiteOf(tostring(data.id or ""))

    if not suite then return end

    suiteAsk({ op = "remove", id = suite.id }, function()
        if S.suite == suite.id then S.suite, S.suiteStep = nil, nil end
    end)
end)

nui("toolbox", function(data)
    S.toolbox = data.open == true
    report()
end)

nui("snap", function(data)
    S.snap = data.on == true
    SetResourceKvpInt(KVP .. "snap", S.snap and 1 or 2)
    report()
end)

nui("pick", function(data)
    local tile = B.tile(data.tile)

    if not tile then return end

    local keep = S.hand and S.hand.tile.vegas and tile.vegas and S.hand.look or {}

    S.hand = {
        tile = tile, look = { family = keep.family, trim = keep.trim, stool = keep.stool, topper = keep.topper }, style = 1, bank = S.hand and S.hand.bank or { count = 1, arrange = "row" },
        grand = grandFresh(tile.kind),
        door = B.doorOf(tile.kind, tile) and { least = "" } or nil,
        colors = S.hand and S.hand.colors or nil,
    }

    if S.hand.look.family then
        local fits = false

        for _, cab in ipairs(B.cabinetsOf(tile.kind)) do if cab == S.hand.look.family then fits = true end end

        if not fits then S.hand.look.family = nil end
    end

    S.selected, S.pending = nil, nil
    S.lift = 0.0
    S.tool = "place"
    sound("SELECT")
    report()
end)

nui("hand", function(data)
    local hand = S.hand

    if not hand then return end

    if data.family ~= nil then hand.look.family = data.family ~= "" and tostring(data.family) or nil end
    if data.trim ~= nil then hand.look.trim = MS.trimOf(data.trim) end
    if data.stool ~= nil then hand.look.stool = data.stool ~= "" and tostring(data.stool) or nil end
    if data.topper ~= nil then hand.look.topper = data.topper ~= "" and tostring(data.topper) or nil end
    if tonumber(data.style) then hand.style = math.floor(tonumber(data.style)) end

    if type(data.bank) == "table" then
        local count = math.floor(tonumber(data.bank.count) or hand.bank.count)

        hand.bank.count = clamp(count, 1, MS.BANK.most)

        if data.bank.arrange then hand.bank.arrange = tostring(data.bank.arrange) end
        if hand.bank.arrange == "pod" then hand.bank.count = 4 elseif hand.bank.count < 2 and data.bank.arrange then hand.bank.count = 2 end
    end

    if tonumber(data.turn) then S.heading = (S.heading + tonumber(data.turn)) % 360 end

    local grand = hand.grand and grandFrom(data.grand, hand.tile.kind)

    if grand then
        for key, value in pairs(grand) do hand.grand[key] = value end
    end

    if hand.door and type(data.door) == "table" then hand.door.least = BN.cleanLeast(data.door.least) end
    if B.ZONE[hand.tile.kind] and type(data.zone) == "table" then hand.zone = B.zoneOf(hand.tile.kind, data.zone) end

    if hand.tile.kind == "prize_wheel" and type(data.wheel) == "table" then
        hand.wheel = data.wheel
        hand.wheelRev = (hand.wheelRev or 0) + 1
    end

    if type(data.colors) == "table" then hand.colors = LK.merge(hand.colors, data.colors) end

    report()
end)

nui("select", function(data)
    local place = (tonumber(data.id) or 0) > 0 and P.get(tonumber(data.id)) or nil

    if S.pending then S.pending.until_ = 0 settlePending() end

    if not place or not member(place) then
        S.selected, S.drag = nil, nil
        clearGhosts()
        report()

        return
    end

    local was = S.selected and P.get(S.selected)

    if not (was and was.bank ~= nil and tonumber(was.bank) == tonumber(place.bank)) then S.single = false end

    S.selected = place.id
    S.tool = "edit"
    S.hand = nil
    clearGhosts()

    if data.fly then flyTo(placeAt(place)) end

    sound("NAV_UP_DOWN")
    report()
end)

nui("change", function(data)
    local place = P.get(tonumber(data.id))

    if not place or not member(place) then return end

    local args = {}

    if data.tile then args.tile = tostring(data.tile) end
    if type(data.look) == "table" then args.look = { family = data.look.family, trim = data.look.trim, stool = data.look.stool, topper = data.look.topper } end
    if tonumber(data.style) then args.style = math.floor(tonumber(data.style)) end
    if data.force == true then args.force = true end
    if PD.KINDS[place.kind] then args.grand = grandFrom(data.grand, place.kind) end
    if type(data.door) == "table" and B.doorOf(place.kind, place) then args = { door = { least = BN.cleanLeast(data.door.least) } } end
    if type(data.zone) == "table" and B.ZONE[place.kind] then args = { zone = B.zoneOf(place.kind, data.zone) } end

    if type(data.colors) == "table" and LK.of(place.model) then
        local colors = LK.clean(data.colors)

        if not colors then return end

        args = { colors = colors }
    end

    if type(data.off) == "boolean" and B.doorOf(place.kind) == "play" then return sendPower(place, data.off) end

    sendChange(place, args)
end)

nui("colourPreview", function(data)
    local place = P.get(tonumber(data.id))
    local state = place and P.drawn(place.id)

    if place and member(place) and data.trim ~= nil and MS.LOOKS[place.kind] then
        local cab = casino.machineCabinet

        if cab and cab.previewColour then CreateThread(function() pcall(cab.previewColour, place.id, data.trim) end) end

        return
    end

    if not place or not member(place) or not LK.of(place.model) or type(data.colors) ~= "table" or type(state) ~= "table" then return end

    local shown = setmetatable({ colors = LK.merge(place.colors, data.colors) }, { __index = place })

    CreateThread(function() pcall(P.dress, shown, state) end)
end)

nui("turn", function(data)
    local place = P.get(tonumber(data.id))

    if not place or not member(place) or not tonumber(data.by) then return end

    local pending = pendingOf(place)

    pending.at.heading = (pending.at.heading + tonumber(data.by)) % 360
    pending.until_ = now() + SETTLE
    report()
end)

nui("remove", function(data)
    local place = P.get(tonumber(data.id))

    if place and member(place) then sendRemove(place) end
end)

nui("single", function(data)
    if S.pending then S.pending.until_ = 0 settlePending() end

    S.single = data.on == true
    clearGhosts()
    report()
end)

RegisterNetEvent("gg_casino:builder:zones", function(spots)
    local names = {}

    for _, spot in ipairs(type(spots) == "table" and spots or {}) do
        local x, y, z = tonumber(spot.x), tonumber(spot.y), tonumber(spot.z)

        if x and y and z then
            local label = GetLabelText(GetNameOfZone(x + 0.0, y + 0.0, z + 0.0))

            if label and label ~= "" and label ~= "NULL" then names[tostring(spot.id)] = label end
        end
    end

    TriggerServerEvent("gg_casino:builder:zones", names)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not S then return end

    local session = S

    S = nil
    P.eye = nil

    for _, entity in ipairs(session.ghosts or {}) do
        if DoesEntityExist(entity) then DeleteObject(entity) end
    end

    RenderScriptCams(false, false, 0, true, true)

    if session.cam then DestroyCam(session.cam, false) end

    ClearFocus()
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)

    local ped = session.ped and session.ped.entity

    if ped and DoesEntityExist(ped) then
        if not session.ped.frozen then FreezeEntityPosition(ped, false) end

        SetEntityInvincible(ped, false)
    end

    if IsScreenFadedOut() then DoScreenFadeIn(0) end

    TriggerEvent("gg_lib:settings:away", false)
end)
