casino = casino or {}

casino.placer = casino.placer or {}

local PL = casino.placer

local REACH = 4.0
local RAY_FLAGS = 1 + 16
local LIFT = 0.012
local TURN, TURN_FINE = 5.0, 1.0
local SPIN, SPIN_FINE = 90.0, 22.0
local RAISE, RAISE_FINE = 0.3, 0.06
local LIFT_LOW, LIFT_HIGH = -0.25, 0.6
local STEEP = 0.82
local FOLLOW = 18.0
local TURN_FOLLOW = 22.0
local JUMP = 6.0
local SNAP_REACH = 2.6
local SNAP_GAP = 0.02
local SQUARE = 4.0
local SQUARE_NEAR = 5.0
local NEAR = 9.0
local ALPHA, ALPHA_BAD = 205, 125
local SEND_MS = 60
local LINGER_MS = 1600

local KEY = {
    place = { 38, 191, 201 },
    cancel = { 194, 200, 202 },
    wheelUp = 15, wheelDown = 14,
    left = 174, right = 175, up = 172, down = 173,
    fine = 21,
    free = 19,
    gizmo = 47,
    click = { 24, 237 },
}

local BLOCK = {
    12, 13, 14, 15, 16, 17, 24, 25, 27, 37, 38, 45, 47, 51, 52, 58, 68, 69, 70, 91, 92, 140, 141, 142, 143, 172, 173,
    174, 175, 177, 191, 194, 199, 200, 201, 202, 257, 261, 262, 263, 264,
}

local LOOK = { 1, 2, 3, 4, 5, 6, 106 }

local OPENING = { 24, 38, 51, 176, 191, 201 }

local S = nil
local linger = nil

local function now()
    return GetGameTimer()
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function finite(value, fallback)
    value = tonumber(value)

    if not value or value ~= value or value == math.huge or value == -math.huge then return fallback end

    return value
end

local function sound(name, set)
    local TS = casino.tableSound

    if TS and TS.front then pcall(TS.front, name, set or "HUD_FRONTEND_DEFAULT_SOUNDSET") end
end

local function turnTo(a, b)
    return ((b - a + 540.0) % 360.0) - 180.0
end

local function anyPressed(list)
    for _, control in ipairs(list) do
        if IsDisabledControlJustPressed(0, control) or IsControlJustPressed(0, control) then return true end
    end

    return false
end

local function held(control)
    return IsDisabledControlPressed(0, control) or IsControlPressed(0, control)
end

local function openingKeyDown()
    for _, control in ipairs(OPENING) do
        if IsControlPressed(0, control) or IsDisabledControlPressed(0, control) then return true end
    end

    return false
end

local function blockControls()
    for _, control in ipairs(BLOCK) do DisableControlAction(0, control, true) end

    DisablePlayerFiring(PlayerId(), true)
end

function PL.busy()
    return S ~= nil
end

local function familyOfModel(model)
    return type(model) == "string" and model:match("^gg_cas_v(%a+)_") or nil
end

local function nameOf(kind, place)
    local R = casino.roulette
    local plain = kind == "roulette" and place ~= nil and R and R.plainAt and R.plainAt(place)
    local key = plain and "game_roulette_plain" or type(kind) == "string" and ("game_" .. kind) or nil

    if key and lang.strings[key] then return lang.strings[key] end

    return lang:get("place_ui_something")
end

local function footOfPlace(place)
    local O = casino.owners

    if not (O and O.footOf) then return nil end

    local ok, foot = pcall(O.footOf, place.kind, { family = familyOfModel(place.model) }, place.model)

    return ok and foot or nil
end

local function typeOf(opts)
    if opts.type == "machine" or opts.type == "table" then return opts.type end

    local O = casino.owners

    return opts.kind and O and O.typeOf and O.typeOf(opts.kind) or nil
end

local function footOfOpts(opts, bounds)
    local O, MS = casino.owners, casino.machines
    local family = opts.family or familyOfModel(opts.model)

    if opts.kind and O and O.footOf then
        local model = typeOf(opts) == "table" and (type(opts.look) == "table" and opts.look.model or nil) or opts.model
        local ok, foot = pcall(O.footOf, opts.kind, { family = family }, model)

        if ok and foot then
            local machine = MS and MS.footKey and MS.footKey(opts.kind, { family = family }, model) ~= nil

            return foot, true, machine == true
        end
    end

    if typeOf(opts) == "machine" and family and MS and MS.FOOT and MS.FOOT[family] then return MS.FOOT[family], true, true end

    return bounds, false, false
end

local function inside(corners, x, y)
    local sign = nil

    for i = 1, 4 do
        local a, b = corners[i], corners[i % 4 + 1]
        local cross = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)
        local side = cross >= 0

        if sign == nil then sign = side elseif sign ~= side then return false end
    end

    return true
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

local function loadModel(model, ms)
    local hash = type(model) == "number" and model or joaat(tostring(model))

    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return nil end

    RequestModel(hash)

    local stop = now() + (ms or 5000)

    while not HasModelLoaded(hash) and now() < stop do Wait(0) end

    return HasModelLoaded(hash) and hash or nil
end

local function spawn(model, at, heading)
    local hash = loadModel(model)

    if not hash then return nil end

    local entity = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)

    SetModelAsNoLongerNeeded(hash)

    if not entity or entity == 0 then return nil end

    SetEntityCollision(entity, false, false)
    FreezeEntityPosition(entity, true)
    SetEntityHeading(entity, heading)
    SetEntityAlpha(entity, 0, false)

    return entity, hash
end

local function remove(entity)
    if entity and DoesEntityExist(entity) then
        SetEntityAsMissionEntity(entity, false, true)
        DeleteObject(entity)
    end
end

local function partOffset(offset)
    if type(offset) ~= "table" and type(offset) ~= "vector3" then return nil end

    return vector3(finite(offset.x or offset[1], 0.0), finite(offset.y or offset[2], 0.0), finite(offset.z or offset[3], 0.0))
end

local function entitiesOf(ghost)
    local out = {}

    for _, part in ipairs(ghost.parts) do out[#out + 1] = part.entity end

    local look = ghost.look

    if look then
        for _, field in ipairs({ "felt", "chairs", "tray", "overlay" }) do
            if look[field] then out[#out + 1] = look[field] end
        end

        for _, held in ipairs(look.props or {}) do
            if held.entity then out[#out + 1] = held.entity end
        end
    end

    return out
end

local function setAlpha(ghost, alpha)
    alpha = math.floor(clamp(alpha, 0, 255))

    if ghost.look then ghost.look.alpha = alpha end

    for _, entity in ipairs(entitiesOf(ghost)) do
        if DoesEntityExist(entity) then
            if alpha >= 255 then ResetEntityAlpha(entity) else SetEntityAlpha(entity, alpha, false) end
        end
    end

    ghost.alpha = alpha
end

local function moveGhost(ghost, at, heading)
    local h = math.rad(heading)
    local c, s = math.cos(h), math.sin(h)

    for _, part in ipairs(ghost.parts) do
        local entity = part.entity

        if DoesEntityExist(entity) then
            local o = part.offset

            if o then
                SetEntityCoordsNoOffset(entity, at.x + o.x * c - o.y * s, at.y + o.x * s + o.y * c, at.z + o.z, false, false, false)
            else
                SetEntityCoordsNoOffset(entity, at.x, at.y, at.z, false, false, false)
            end

            SetEntityHeading(entity, heading)
        end
    end
end

local function clearGhost(ghost)
    if not ghost then return end

    if ghost.look then
        local LK = casino.looks

        if LK and LK.strip then pcall(LK.strip, ghost.look) end

        ghost.look = nil
    end

    for _, part in ipairs(ghost.parts) do remove(part.entity) end

    ghost.parts = {}

    if ghost.colourOwner then
        local MC = casino.machineColour

        if MC and MC.release then pcall(MC.release, ghost.colourOwner) end

        ghost.colourOwner = nil
    end
end

local COLOUR_OWNER = "placer:ghost"

local function colourModel(opts, ghost)
    local MC = casino.machineColour

    if not (type(opts.color) == "string" and opts.family and MC and MC.ghostModel) then return nil end

    local ok, model, shows = pcall(MC.ghostModel, opts.family, opts.color, COLOUR_OWNER)

    if not ok or type(model) ~= "string" then return nil end

    ghost.colourOwner = COLOUR_OWNER

    return model, shows ~= false
end

local function repaint(opts, ghost)
    if not ghost.painting or now() - (ghost.askedAt or 0) < 200 then return end

    ghost.askedAt = now()

    local model, shows = colourModel(opts, ghost)

    if not model then
        ghost.painting = false

        return
    end

    ghost.painting = not shows

    if model == ghost.model then return end

    local old = ghost.parts[1].entity
    local at = GetEntityCoords(old)
    local body = spawn(model, at, GetEntityHeading(old))

    if not body then return end

    SetEntityCoordsNoOffset(body, at.x, at.y, at.z, false, false, false)
    SetEntityAlpha(body, math.floor(ghost.alpha), false)
    ghost.parts[1].entity, ghost.model = body, model
    remove(old)
end

local function makeGhost(opts, at, heading)
    local ghost = { parts = {}, alpha = 0 }
    local model, shows = colourModel(opts, ghost)
    local body, hash = nil, nil

    if model then
        body, hash = spawn(model, at, heading)

        if body then ghost.model, ghost.painting = model, not shows end
    end

    if not body then body, hash = spawn(opts.model, at, heading) end

    if not body then
        clearGhost(ghost)

        return nil
    end

    ghost.parts[1] = { entity = body }

    local low, high = GetModelDimensions(hash)

    ghost.low = finite(low and low.z, 0.0)
    ghost.bounds = { l = finite(low.x, -0.5), r = finite(high.x, 0.5), back = finite(high.y, 0.5), front = finite(-low.y, 0.5) }

    local LK, P = casino.looks, casino.places
    local look = type(opts.look) == "table" and opts.look or nil

    if look and LK and LK.of and LK.of(look.model) and P and P.dressGhost then
        local ok, dressed = pcall(P.dressGhost, body, look.model, look.colors, 0)

        if ok and dressed then
            ghost.look = dressed

            for _, entity in ipairs(entitiesOf(ghost)) do SetEntityCollision(entity, false, false) end
        end
    end

    if not ghost.look then
        local tint = finite(opts.tint, nil)

        if tint then SetObjectTextureVariation(body, math.floor(tint)) end

        for _, item in ipairs(type(opts.with) == "table" and opts.with or {}) do
            local model = type(item) == "table" and item.model or item
            local entity, partHash = nil, nil

            if model then entity, partHash = spawn(model, at, heading) end

            if entity then
                local row = type(opts.paint) == "table" and finite(opts.paint[partHash], nil) or nil

                if row then SetObjectTextureVariation(entity, math.floor(row)) end

                local offset = type(item) == "table" and partOffset(item.offset) or nil

                ghost.parts[#ghost.parts + 1] = { entity = entity, offset = offset }

                if not offset then
                    local plow, phigh = GetModelDimensions(partHash)
                    local b = ghost.bounds

                    b.l, b.r = math.min(b.l, plow.x), math.max(b.r, phigh.x)
                    b.back, b.front = math.max(b.back, phigh.y), math.max(b.front, -plow.y)
                end
            end
        end
    end

    return ghost
end

local function camera()
    local from = GetFinalRenderedCamCoord()
    local rot = GetFinalRenderedCamRot(2)
    local pitch, yaw = math.rad(finite(rot.x, 0.0)), math.rad(finite(rot.z, 0.0))
    local cos = math.abs(math.cos(pitch))

    return from, vector3(-math.sin(yaw) * cos, math.cos(yaw) * cos, math.sin(pitch)), finite(rot.z, 0.0)
end

local function result(handle)
    local status, hit, position, normal, entity = GetShapeTestResult(handle)

    return status, (hit == true or hit == 1) and position or nil, normal, entity
end

local function floorUnder(x, y, top, bottom, ignore)
    local handle = StartExpensiveSynchronousShapeTestLosProbe(x, y, top, x, y, bottom, RAY_FLAGS, ignore, 7)
    local _, position, normal, entity = result(handle)

    if not position then return nil end

    return { x = position.x, y = position.y, z = position.z, normal = normal, entity = entity }
end

local function aimHit(ignore)
    local ped = PlayerPedId()

    if S.ray then
        local status, position, normal, entity = result(S.ray)

        if status ~= 1 then
            S.ray = nil
            S.hit = position and { x = position.x, y = position.y, z = position.z, normal = normal, entity = entity } or false
        end
    end

    if not S.ray then
        local from, dir = camera()
        local me = GetEntityCoords(ped)
        local length = math.min(30.0, #(from - me) + S.reach + 3.0)
        local to = from + dir * length

        S.rayTo, S.rayDir = to, dir
        S.ray = StartShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, RAY_FLAGS, ignore or ped, 7)
    end

    return S.hit, S.rayTo
end

local function withinReach(point, reach, ignore)
    local me = GetEntityCoords(PlayerPedId())
    local dz = point.z - me.z

    if math.abs(dz) >= reach then dz = (dz > 0 and 1 or -1) * (reach - 0.05) end

    local dx, dy = point.x - me.x, point.y - me.y
    local flat, allowed = math.sqrt(dx * dx + dy * dy), math.sqrt(reach * reach - dz * dz)

    if flat <= allowed and math.abs(point.z - me.z) < reach then return point, false end

    local scale = flat > 1e-3 and math.min(1.0, allowed / flat) or 0.0
    local x, y = me.x + dx * scale, me.y + dy * scale
    local floor = floorUnder(x, y, math.min(point.z, me.z) + 1.2, me.z - reach, ignore)

    if floor and math.abs(floor.z - me.z) < reach then return floor, true end

    return { x = x, y = y, z = me.z - 1.0, normal = vector3(0.0, 0.0, 1.0) }, true
end

local function neighbours()
    if S.nearAt and now() - S.nearAt < 300 then return S.near end

    S.nearAt = now()
    S.near = {}

    local P = casino.places
    local me = GetEntityCoords(PlayerPedId())

    for _, place in pairs(P and P.each and P.each() or {}) do
        if type(place) == "table" and place.x and place.y and place.z then
            local dx, dy, dz = place.x - me.x, place.y - me.y, place.z - me.z

            if dx * dx + dy * dy <= NEAR * NEAR and math.abs(dz) < 6.0 then
                local foot = footOfPlace(place)
                local at = { x = place.x, y = place.y, z = place.z, heading = place.h or place.heading or 0.0 }
                local MS = casino.machines

                S.near[#S.near + 1] = {
                    place = place, at = at, foot = foot, name = nameOf(place.kind, place),
                    corners = foot and MS and MS.footCorners and MS.footCorners(at, foot) or nil,
                    machine = foot ~= nil and MS ~= nil and MS.footKey ~= nil and MS.footKey(place.kind, { family = familyOfModel(place.model) }, place.model) ~= nil,
                }
            end
        end
    end

    return S.near
end

local function snapBeside(box, aim)
    local best, gap = nil, SNAP_REACH

    for _, n in ipairs(neighbours()) do
        if n.machine and math.abs(n.at.z - aim.z) < 1.0 then
            local dx, dy = n.at.x - aim.x, n.at.y - aim.y
            local d = math.sqrt(dx * dx + dy * dy)

            if d < gap then best, gap = n, d end
        end
    end

    if not best then return nil end

    local at, foot = best.at, best.foot
    local lx, ly = toLocal(at, aim.x, aim.y)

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

    return { x = wx, y = wy, z = at.z, heading = at.heading }, best
end

local function squareWith(heading, at)
    local best, bestTurn = nil, SQUARE + 0.001

    for _, n in ipairs(neighbours()) do
        local dx, dy = n.at.x - at.x, n.at.y - at.y

        if dx * dx + dy * dy <= SQUARE_NEAR * SQUARE_NEAR and math.abs(n.at.z - at.z) < 1.5 then
            for k = 0, 3 do
                local want = (n.at.heading + k * 90.0) % 360.0
                local turn = math.abs(turnTo(heading, want))

                if turn < bestTurn then best, bestTurn = { heading = want, n = n }, turn end
            end
        end
    end

    if not best then return nil end

    return best.heading, best.n
end

local function blocked(at, floor)
    if not floor then return "place_why_aim" end
    if floor.normal and finite(floor.normal.z, 1.0) < STEEP then return "place_why_steep" end

    local O = casino.owners
    local MS = casino.machines
    local apart = O and O.APART or 0.7
    local overlap = (O and O.OVERLAP or 0.15)
    local mine = S.typed and S.foot and MS and MS.footCorners and MS.footCorners(at, S.foot) or nil

    for _, n in ipairs(neighbours()) do
        local p = n.place
        local dx, dy, dz = p.x - at.x, p.y - at.y, p.z - at.z
        local top = (n.foot and n.foot.h or 2.2) + 0.4

        if -dz > 0.3 and -dz < top and dx * dx + dy * dy < 9.0 then
            local over = n.corners and inside(n.corners, at.x, at.y) or (not n.corners and dx * dx + dy * dy < 0.36)

            if over then return "place_why_on", n end
        end

        if dx * dx + dy * dy + dz * dz < apart * apart then return "place_why_close", n end

        if mine and n.corners and math.abs(dz) < 2.0 and dx * dx + dy * dy <= 36.0 then
            local depth = MS.footOverlap(mine, n.corners)

            if depth > overlap and depth > MS.FOOT_TOUCH then return "place_why_close", n end
        end
    end

    local found, water = GetWaterHeight(at.x, at.y, at.z + 0.5)

    if found and water and water > at.z + 0.15 then return "place_why_water" end

    if S.check then
        local moved = not S.checkedAt or math.abs(S.checkedAt.x - at.x) + math.abs(S.checkedAt.y - at.y) > 0.08
            or now() - (S.checkedTime or 0) > 250

        if moved then
            local ok, why = pcall(S.check, at)

            S.checkedAt, S.checkedTime, S.checkWhy = { x = at.x, y = at.y }, now(), ok and why or nil
        end

        if S.checkWhy then return S.checkWhy end
    end

    return nil
end

local function send(action, data)
    SendNUIMessage({ action = action, data = data })
end

local function words()
    local keys = { "place_ui_ready", "place_ui_placed", "place_ui_beside", "place_ui_square", "place_ui_free" }
    local out = {}

    for _, key in ipairs(keys) do out[key:sub(10)] = lang:get(key) end

    return out
end

local function cardOf(opts)
    local O = casino.owners
    local typed = typeOf(opts)
    local card = {
        title = tostring(opts.label or ""),
        kicker = opts.kicker or (typed == "machine" and lang:get("place_ui_machine")) or (typed == "table" and lang:get("place_ui_table")) or lang:get("place_ui_setting"),
        icon = typed == "machine" and "slot" or typed == "table" and "cards" or "box",
    }

    if type(opts.model) == "string" and opts.model:match("^gg_lw_stand_") then card.icon = "wheel" end

    if typed == "machine" and type(opts.kind) == "string" and opts.kind:match("^[%w_]+$") then
        card.image = ("slots/cards/%s.webp"):format(opts.kind)
    end

    if typed == "machine" and type(opts.color) == "string" and opts.color:match("^#%x%x%x%x%x%x$") then card.color = opts.color end

    local LK = casino.looks
    local look = type(opts.look) == "table" and opts.look or nil

    if look and LK and LK.hex and type(look.colors) == "table" then
        local swatches = {}

        for _, part in ipairs({ "felt", "body", "chairs" }) do
            local ok, hex = pcall(LK.hex, part, look.colors[part])

            if ok and type(hex) == "string" then swatches[part] = hex end
        end

        card.swatches = swatches
    end

    if O and O.isTable and opts.kind and O.isTable(opts.kind) then
        local cat

        for _, each in ipairs(O.TABLE_CATS or {}) do
            for _, kind in ipairs(each.kinds) do
                if kind == opts.kind then cat = each end
            end
        end

        if cat then card.icon = cat.icon end
    end

    return card
end

local function keysOf(opts)
    local function k(key) return lang:get(key) end

    return {
        { id = "place", caps = { "E", k("builder_key_enter") }, label = tostring(opts.placeLabel or k("owners_place_label")) },
        { id = "gizmo", caps = { "G" }, label = k("place_ui_gizmo"), mode = "aim" },
        { id = "turn", caps = { k("builder_key_wheel"), "\u{2190}\u{2192}" }, label = k("place_ui_rotate"), mode = "aim" },
        { id = "drag", caps = { k("builder_key_drag") }, label = k("place_ui_move_turn"), mode = "gizmo" },
        { id = "height", caps = { "\u{2191}\u{2193}" }, label = k("place_ui_height") },
        { id = "fine", caps = { k("place_key_shift") }, label = k("place_ui_fine"), hold = true, mode = "aim" },
        { id = "free", caps = { k("builder_key_alt") }, label = k("place_ui_nosnap"), hold = true, mode = "aim" },
        { id = "aim", caps = { "G" }, label = k("place_ui_aim"), mode = "gizmo" },
        { id = "cancel", caps = { k("place_key_backspace"), k("builder_key_esc") }, label = k("place_ui_cancel") },
    }
end

local function sendState(state, force)
    local sig = json.encode(state)

    if not force and (sig == S.sentSig or now() - (S.sentAt or 0) < SEND_MS) then return end

    S.sentSig, S.sentAt = sig, now()
    send("placer:state", state)
end

local GRAB_PX = 14
local RING_POINTS = 40
local ARROW = 0.35
local UP_ARROW = 0.6

local showCursor = SetMouseCursorThisFrame or SetMouseCursorActiveThisFrame
local cursorStyle = SetMouseCursorStyle or SetMouseCursorSprite

local function resolution()
    local w, h = GetActiveScreenResolution()

    return math.max(1.0, finite(w, 1920.0)), math.max(1.0, finite(h, 1080.0))
end

local function toScreen(p)
    local on, sx, sy = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)

    if not on then return nil end

    local w, h = resolution()

    return { x = sx * w, y = sy * h }
end

local function cursorAt()
    local w, h = resolution()

    return { x = finite(GetDisabledControlNormal(0, 239), 0.5) * w, y = finite(GetDisabledControlNormal(0, 240), 0.5) * h }
end

local function cameraBasis()
    local from = GetFinalRenderedCamCoord()
    local rot = GetFinalRenderedCamRot(2)
    local p, y = math.rad(finite(rot.x, 0.0)), math.rad(finite(rot.z, 0.0))
    local f = vector3(-math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p))
    local r = vector3(math.cos(y), math.sin(y), 0.0)
    local u = vector3(r.y * f.z - r.z * f.y, r.z * f.x - r.x * f.z, r.x * f.y - r.y * f.x)

    return from, f, r, u
end

local function cursorOnLevel(c, z)
    local from, f, r, u = cameraBasis()
    local w, h = resolution()
    local ahead = from + f * 10.0
    local side, up = toScreen(ahead + r), toScreen(ahead + u)
    local kx = side and math.abs(side.x / w - 0.5) > 1e-4 and 0.1 / ((side.x / w - 0.5) * 2.0) or nil
    local ky = up and math.abs(0.5 - up.y / h) > 1e-4 and 0.1 / ((0.5 - up.y / h) * 2.0) or nil

    if not (kx and ky) then
        local t = math.tan(math.rad(finite(GetFinalRenderedCamFov(), 50.0)) / 2.0)

        kx, ky = t * finite(GetAspectRatio(false), 16.0 / 9.0), t
    end

    local d = f + r * ((c.x / w - 0.5) * 2.0 * kx) + u * ((0.5 - c.y / h) * 2.0 * ky)

    if math.abs(d.z) < 1e-3 then return nil end

    local t = (z - from.z) / d.z

    if t <= 0.0 or t > 80.0 then return nil end

    return { x = from.x + d.x * t, y = from.y + d.y * t }
end

local function gizmoShape(at, heading, box, floorZ)
    local h = math.rad(heading)
    local right = vector3(math.cos(h), math.sin(h), 0.0)
    local front = vector3(math.sin(h), -math.cos(h), 0.0)
    local half = math.sqrt(math.max(-box.l, box.r) ^ 2 + math.max(box.back, box.front) ^ 2)
    local radius = half + 0.15
    local len = radius + ARROW
    local z = floorZ + 0.03
    local o = vector3(at.x, at.y, z)
    local ring = {}

    for i = 0, RING_POINTS - 1 do
        local a = (i / RING_POINTS) * math.pi * 2.0

        ring[#ring + 1] = vector3(at.x + math.cos(a) * radius, at.y + math.sin(a) * radius, z)
    end

    return {
        centre = o,
        x = { o, o + right * len, axis = right },
        y = { o, o + front * len, axis = front },
        z = { o, o + vector3(0.0, 0.0, UP_ARROW), axis = vector3(0.0, 0.0, 1.0) },
        ring = ring,
        ringZ = z,
    }
end

local function projectShape(shape)
    local px = { centre = toScreen(shape.centre), ring = {} }

    for _, k in ipairs({ "x", "y", "z" }) do
        local a, b = toScreen(shape[k][1]), toScreen(shape[k][2])

        if a and b then px[k] = { a, b } end
    end

    for i, p in ipairs(shape.ring) do px.ring[i] = toScreen(p) or false end

    return px
end

local function toSegment(p, a, b)
    local dx, dy = b.x - a.x, b.y - a.y
    local len2 = dx * dx + dy * dy
    local t = len2 > 1e-6 and clamp(((p.x - a.x) * dx + (p.y - a.y) * dy) / len2, 0.0, 1.0) or 0.0
    local ex, ey = a.x + dx * t - p.x, a.y + dy * t - p.y

    return math.sqrt(ex * ex + ey * ey)
end

local function handleAt(px, c)
    if not px then return nil end

    local mid = px.centre

    if mid and math.abs(c.x - mid.x) <= GRAB_PX and math.abs(c.y - mid.y) <= GRAB_PX then return "centre" end

    local best, near = nil, GRAB_PX

    for _, k in ipairs({ "z", "x", "y" }) do
        local seg = px[k]

        if seg then
            local d = toSegment(c, seg[1], seg[2])

            if d < near then best, near = k, d end
        end
    end

    if best then return best end

    local ring = px.ring

    for i = 1, #ring do
        local a, b = ring[i], ring[i % #ring + 1]

        if a and b and toSegment(c, a, b) < GRAB_PX then return "ring" end
    end

    return nil
end

local function screenAngle(c, centre)
    return math.deg(math.atan(centre.y - c.y, c.x - centre.x))
end

local function sendGizmo(px, hot, drag)
    local w, h = resolution()
    local function pt(p)
        return p and { math.floor(p.x / w * 10000 + 0.5) / 10000, math.floor(p.y / h * 10000 + 0.5) / 10000 } or false
    end
    local out = { on = true, hot = hot or false, drag = drag or false, centre = pt(px.centre), ring = {} }

    for _, k in ipairs({ "x", "y", "z" }) do out[k] = px[k] and { pt(px[k][1]), pt(px[k][2]) } or false end
    for i, p in ipairs(px.ring) do out.ring[i] = pt(p) end

    local sig = json.encode(out)

    if sig == S.gizmoSig then return end

    S.gizmoSig = sig
    send("placer:gizmo", out)
end

local function gizmoOn(target, ghost, lift)
    S.mode, S.drag, S.px = "gizmo", nil, nil
    S.giz = { x = target.x, y = target.y, z = target.z + ghost.low - LIFT - lift }
end

local function gizmoOff()
    S.mode, S.drag, S.px, S.gizmoSig = "aim", nil, nil, nil
    send("placer:gizmo", { on = false })
end

local function gizmoStep(ghost, heading, lift)
    local G = S.giz
    local ped = PlayerPedId()

    if showCursor then showCursor() end

    for _, control in ipairs(LOOK) do DisableControlAction(0, control, true) end

    local c = cursorAt()
    local down = held(KEY.click[1]) or held(KEY.click[2])
    local D = S.drag

    if D and not down then D = nil end

    if not D and anyPressed(KEY.click) then
        local kind = handleAt(S.px, c)

        if kind then
            local at = { x = G.x, y = G.y, z = G.z - ghost.low + LIFT + lift }
            local shape = gizmoShape(at, heading, S.foot, G.z)

            D = { kind = kind, from = c, x = G.x, y = G.y, lift = lift, heading = heading, turned = 0.0 }

            if kind == "ring" then
                D.centre = S.px.centre or toScreen(shape.centre)
                D.angle = D.centre and screenAngle(c, D.centre) or nil
                D.above = GetFinalRenderedCamCoord().z > shape.ringZ
            elseif kind == "centre" then
                local p = cursorOnLevel(c, G.z)

                D.level = G.z
                D.offset = p and { x = G.x - p.x, y = G.y - p.y } or nil
            else
                local a, b = toScreen(shape[kind][1]), toScreen(shape[kind][1] + shape[kind].axis)

                D.axis = shape[kind].axis
                D.v = a and b and { x = b.x - a.x, y = b.y - a.y } or nil
            end
        end
    end

    S.drag = D

    if D then
        local mx, my = c.x - D.from.x, c.y - D.from.y

        if D.v then
            local vv = D.v.x * D.v.x + D.v.y * D.v.y

            if vv > 16.0 then
                local metres = (mx * D.v.x + my * D.v.y) / vv

                if D.kind == "z" then
                    lift = clamp(D.lift + metres, LIFT_LOW, LIFT_HIGH)
                else
                    G.x, G.y = D.x + D.axis.x * metres, D.y + D.axis.y * metres
                end
            end
        elseif D.kind == "ring" and D.angle then
            local angle = screenAngle(c, D.centre)

            D.turned = D.turned + turnTo(D.angle, angle)
            D.angle = angle
            heading = (D.heading + (D.above and D.turned or -D.turned)) % 360.0
        elseif D.kind == "centre" and D.offset then
            local p = cursorOnLevel(c, D.level)

            if p then G.x, G.y = p.x + D.offset.x, p.y + D.offset.y end
        end
    end

    local me = GetEntityCoords(ped)
    local dz = G.z - me.z
    local allowed = math.sqrt(math.max(0.0, S.reach * S.reach - dz * dz)) - 0.05
    local dx, dy = G.x - me.x, G.y - me.y
    local flat = math.sqrt(dx * dx + dy * dy)

    if flat > allowed and flat > 1e-3 then
        local k = math.max(0.0, allowed) / flat

        G.x, G.y = me.x + dx * k, me.y + dy * k
    end

    local clamped = flat >= allowed - 0.02

    local floor = floorUnder(G.x, G.y, G.z + 1.0, G.z - 3.0, ped)

    if floor then G.z = floor.z end

    local at = { x = G.x, y = G.y, z = G.z - ghost.low + LIFT + lift }

    S.px = projectShape(gizmoShape(at, heading, S.foot, G.z))

    local hot = D and D.kind or handleAt(S.px, c)

    if cursorStyle then cursorStyle(D and 4 or hot and 3 or 1) end

    sendGizmo(S.px, hot, D and D.kind or nil)

    return heading, lift, floor, clamped
end

local function endLinger()
    local was = linger

    linger = nil

    if was then clearGhost(was.ghost) end
end

local function settle(ghost, from, spot, before)
    endLinger()

    local mine = { ghost = ghost, before = before or {} }

    linger = mine

    CreateThread(function()
        local start = now()
        local P = casino.places

        while linger == mine do
            local t = now() - start

            if t > LINGER_MS then break end

            local k = math.min(1.0, t / 240.0)
            local ease = 1.0 - (1.0 - k) * (1.0 - k)
            local z = spot.z + (from.z - spot.z) * (1.0 - ease) + 0.05 * (1.0 - ease)
            local at = { x = from.x + (spot.x - from.x) * ease, y = from.y + (spot.y - from.y) * ease, z = z }

            moveGhost(ghost, at, (from.heading + turnTo(from.heading, spot.heading) * ease) % 360.0)
            setAlpha(ghost, ghost.alpha + (255 - ghost.alpha) * ease)

            local standing = false

            if t > 240 and P and P.each then
                for id, place in pairs(P.each()) do
                    if not mine.before[id] and math.abs(place.x - spot.x) < 0.3 and math.abs(place.y - spot.y) < 0.3
                        and math.abs(place.z - spot.z) < 0.6 and (P.drawn == nil or P.drawn(id)) then
                        standing = true
                    end
                end
            end

            if standing then break end

            Wait(0)
        end

        if linger == mine then endLinger() end
    end)

    return mine
end

local function session(opts)
    local ped = PlayerPedId()
    local me = GetEntityCoords(ped)
    local _, _, yaw = camera()
    local heading = finite(opts.heading, yaw) % 360.0

    send("placer:open", { card = cardOf(opts), keys = keysOf(opts), words = words(), reach = S.reach })

    local ghost = makeGhost(opts, me, heading)

    if not ghost then return nil, "that model could not be loaded" end

    S.ghost = ghost
    S.foot, S.typed, S.machine = footOfOpts(opts, ghost.bounds)

    local released = now() + 1000

    repeat
        blockControls()
        Wait(0)
    until not openingKeyDown() or now() > released

    local last = now()
    local lift = 0.0
    local shown = nil
    local target, why, with, snap = nil, nil, nil, nil
    local wasSnap = nil
    local alpha = 0.0

    S.mode = "aim"

    while true do
        local t = now()
        local dt = math.min(0.1, (t - last) / 1000.0)

        last = t
        ped = PlayerPedId()

        blockControls()

        if S.cancelled or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) or IsPauseMenuActive() then
            return nil
        end

        local fine = held(KEY.fine)
        local free = held(KEY.free)

        if IsDisabledControlJustPressed(0, KEY.wheelUp) then heading = (heading + (fine and TURN_FINE or TURN)) % 360.0 end
        if IsDisabledControlJustPressed(0, KEY.wheelDown) then heading = (heading - (fine and TURN_FINE or TURN)) % 360.0 end
        if held(KEY.left) then heading = (heading + (fine and SPIN_FINE or SPIN) * dt) % 360.0 end
        if held(KEY.right) then heading = (heading - (fine and SPIN_FINE or SPIN) * dt) % 360.0 end
        if held(KEY.up) then lift = clamp(lift + (fine and RAISE_FINE or RAISE) * dt, LIFT_LOW, LIFT_HIGH) end
        if held(KEY.down) then lift = clamp(lift - (fine and RAISE_FINE or RAISE) * dt, LIFT_LOW, LIFT_HIGH) end

        repaint(opts, ghost)

        if anyPressed({ KEY.gizmo }) then
            if S.mode == "gizmo" then
                gizmoOff()
                sound("NAV_LEFT_RIGHT")
            elseif target then
                gizmoOn(target, ghost, lift)
                heading = target.heading
                sound("NAV_LEFT_RIGHT")
            else
                sound("ERROR")
            end
        end

        local floor, clamped = nil, false

        snap, with = nil, nil

        if S.mode == "gizmo" then
            heading, lift, floor, clamped = gizmoStep(ghost, heading, lift)
            target = {
                x = S.giz.x, y = S.giz.y, z = (floor and floor.z or S.giz.z) - ghost.low + LIFT + lift, heading = heading % 360.0,
            }
        end

        if S.mode == "aim" then
            local hit, ray = aimHit(ghost.parts[1].entity)

            floor = hit or nil

            if not floor and ray then
                local me2 = GetEntityCoords(ped)

                floor = floorUnder(ray.x, ray.y, math.min(ray.z, me2.z + 1.5), me2.z - S.reach, ped)
            end

            if floor and floor.normal and finite(floor.normal.z, 1.0) < STEEP and S.rayDir then
                local d = S.rayDir
                local bx, by = floor.x - d.x * 0.35, floor.y - d.y * 0.35
                local under = floorUnder(bx, by, floor.z + 0.2, floor.z - 6.0, ped)

                if under and finite(under.normal and under.normal.z, 1.0) >= STEEP then floor = under end
            end

            if floor then floor, clamped = withinReach(floor, S.reach, ped) end
        end

        local face = heading

        if S.mode == "aim" and floor then
            target = { x = floor.x, y = floor.y, z = floor.z - ghost.low + LIFT + lift }

            if not free and S.machine then
                local snapped, n = snapBeside(S.foot, floor)

                if snapped then
                    local me2 = GetEntityCoords(ped)
                    local d = #(vector3(snapped.x, snapped.y, snapped.z) - me2)

                    if d <= S.reach then
                        target = { x = snapped.x, y = snapped.y, z = snapped.z + lift }
                        face, snap, with = snapped.heading, "beside", n
                    end
                end
            end

            if not snap and not free then
                local square, n = squareWith(heading, target)

                if square then face, snap, with = square, "square", n end
            end

            target.heading = face % 360.0
        end

        local snapKey = snap and (snap .. tostring(with and with.place.id)) or nil

        if snapKey and snapKey ~= wasSnap then sound("NAV_LEFT_RIGHT") end

        wasSnap = snapKey

        local blockedBy

        if target then
            why, blockedBy = blocked(target, floor)
        else
            why = "place_why_aim"
        end

        if target then
            if not shown or S.mode == "gizmo"
                or math.abs(shown.x - target.x) + math.abs(shown.y - target.y) + math.abs(shown.z - target.z) > JUMP then
                shown = { x = target.x, y = target.y, z = target.z, heading = target.heading }
            else
                local k = 1.0 - math.exp(-FOLLOW * dt)
                local kh = 1.0 - math.exp(-TURN_FOLLOW * dt)

                shown.x = shown.x + (target.x - shown.x) * k
                shown.y = shown.y + (target.y - shown.y) * k
                shown.z = shown.z + (target.z - shown.z) * k
                shown.heading = (shown.heading + turnTo(shown.heading, target.heading) * kh) % 360.0
            end

            moveGhost(ghost, shown, shown.heading)
        end

        local want = (not target) and 0.0 or (why and ALPHA_BAD or ALPHA)

        alpha = alpha + (want - alpha) * (1.0 - math.exp(-12.0 * dt))

        if math.abs(alpha - ghost.alpha) >= 2 then setAlpha(ghost, alpha) end

        local me2 = GetEntityCoords(ped)
        local _, _, camYaw = camera()
        local state = {
            ok = why == nil,
            why = why and lang:get(why, blockedBy and blockedBy.name or nil) or nil,
            snap = snap,
            with = with and with.name or nil,
            free = free,
            fine = fine,
            mode = S.mode,
            heading = target and math.floor(target.heading + 0.5) % 360 or math.floor(heading + 0.5) % 360,
            facing = math.floor(((camYaw - (target and target.heading or heading) - 180.0) % 360.0) + 0.5),
            lift = math.floor(lift * 100 + 0.5) / 100,
            dist = target and math.floor(#(vector3(target.x, target.y, target.z) - me2) * 10 + 0.5) / 10 or nil,
            reach = S.reach,
            edge = clamped or nil,
        }

        sendState(state)

        if anyPressed(KEY.cancel) then
            sound("BACK")

            return nil
        end

        if anyPressed(KEY.place) then
            if target and not why then
                sound("SELECT")
                send("placer:done", { ok = true })

                local spot = { x = target.x, y = target.y, z = target.z, heading = target.heading }

                S.ghost = nil
                settle(ghost, shown or spot, spot, S.before)

                return spot
            end

            sound("ERROR")
            send("placer:refuse", { why = state.why })
        end

        Wait(0)
    end
end

local function swallowCancel()
    CreateThread(function()
        local stop = now() + 600

        while now() < stop do
            DisableControlAction(0, 199, true)
            DisableControlAction(0, 200, true)
            DisableControlAction(0, 202, true)
            DisableControlAction(0, 194, true)
            DisableControlAction(0, 177, true)

            if not (IsDisabledControlPressed(0, 200) or IsDisabledControlPressed(0, 202) or IsDisabledControlPressed(0, 194)) and now() > stop - 400 then break end

            Wait(0)
        end
    end)
end

function PL.run(opts)
    if S then return nil, "another placement is already open" end
    if type(opts) ~= "table" or opts.model == nil then return nil, "nothing to place" end

    endLinger()

    local before = {}
    local P = casino.places

    for id in pairs(P and P.each and P.each() or {}) do before[id] = true end

    S = {
        reach = clamp(finite(opts.reach, REACH), 0.5, 25.0),
        check = type(opts.check) == "function" and opts.check or nil,
        before = before,
    }

    local ok, spot, why = pcall(session, opts)
    local ghost = S and S.ghost

    S = nil

    if ghost then clearGhost(ghost) end

    if not ok then
        gg.print.error(("Placer: %s"):format(tostring(spot)))
        send("placer:done", { ok = false })
        swallowCancel()

        return nil, tostring(spot)
    end

    if not spot then
        send("placer:done", { ok = false })
        swallowCancel()

        return nil, why
    end

    return spot
end

function PL.cancel()
    if S then S.cancelled = true end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    if S and S.ghost then clearGhost(S.ghost) end

    endLinger()
end)
