casino = casino or {}

local PD = casino.podium
local P = casino.places

local NEAR = 45.0
local LIT_NEAR = 25.0
local SEEN_R = 6.0
local IDLE_MS = 250
local SIGN_NEAR = 40.0
local LOOK_MS = 1000
local SIGN_MS = 500
local PAGE_WAIT = 500
-- Frames a second for the prize sign and wall pages: full speed within LIT_NEAR, fewer farther, one a second for a sign
-- out of view (it still holds its picture); the pages only draw that often (they used to wake every display frame).
local SIGN_FPS, SIGN_FAR_FPS, SIGN_HIDDEN_FPS = 20, 10, 1
local WALL_FPS, WALL_FAR_FPS = 24, 15
local RUNTIME = "gg_casino_podium"

local live = {}
local runtime = nil
local made = 0
local looping, signing = false, false

local slots = {}

local wall = { dui = nil, ready = false, txn = nil, sent = nil, on = nil, onKey = nil }

local function angleNow()
    return (GetNetworkTime() / 1000.0 * PD.TURN) % 360.0
end

local function headingOf(place)
    return (place.h or 0.0) + (place.spin and angleNow() or 0.0)
end

local function custom()
    return IsModelInCdimage(joaat(PD.PLINTH:format(0))) and IsModelInCdimage(joaat(PD.HEAP))
end

local function modelsOf(size)
    local sized = PD.SIZE_OF[size] or PD.SIZE_OF[PD.SIZE]

    if sized.id ~= PD.SIZE and not (IsModelInCdimage(joaat(sized.plinth:format(0))) and IsModelInCdimage(joaat(sized.heap))) then
        sized = PD.SIZE_OF[PD.SIZE]
    end

    return sized
end

function PD.displayParts(size)
    if custom() then
        local sized = modelsOf(size)

        return { sized.plinth:format(0), sized.heap }
    end

    return { PD.STAND_IN.case }
end

function PD.carName(model)
    local hash = type(model) == "number" and model or joaat(tostring(model))
    local display = GetDisplayNameFromVehicleModel(hash)
    local label = display and GetLabelText(display)

    if label and label ~= "" and label ~= "NULL" then return label end
    if display and display ~= "" and display ~= "CARNOTFOUND" then return display end

    return tostring(model):upper()
end

local function how()
    local K = casino.chipKinds

    return { money = casino.lucky.money, unit = K and K.unit and K.unit() or 1, carName = PD.carName }
end

local function roots(s)
    s.stand = s.turntable or s.plinth
    s.base = s.turntable and s.plinth or nil
    s.prop = s.heap
end

local function dropCar(s)
    if s.car and DoesEntityExist(s.car) then
        SetEntityAsMissionEntity(s.car, true, true)
        DeleteVehicle(s.car)
    end

    s.car, s.carKey = nil, nil
end

local function carKeyOf(place)
    return ("%s:%s"):format(PD.cleanCar(place.car) or PD.CAR, tostring(place.paint))
end

local function spawnCar(s)
    local place = s.place
    local hash = P.load(PD.cleanCar(place.car) or PD.CAR)

    if hash and not IsModelAVehicle(hash) then
        SetModelAsNoLongerNeeded(hash)
        hash = nil
    end

    if not hash then hash = P.load(PD.CAR) end
    if not hash then return end

    if s.gone then
        SetModelAsNoLongerNeeded(hash)

        return
    end

    local low = GetModelDimensions(hash)
    local z = place.z + s.lift - low.z
    local car = CreateVehicle(hash, place.x, place.y, z, headingOf(place), false, false)

    SetModelAsNoLongerNeeded(hash)

    if not car or car == 0 then return end

    SetEntityCoordsNoOffset(car, place.x, place.y, z, false, false, false)

    local paint = tonumber(place.paint) or PD.PAINT_OF[PD.PAINT]

    SetEntityAsMissionEntity(car, true, true)
    FreezeEntityPosition(car, true)
    SetEntityInvincible(car, true)
    SetVehicleCanBeVisiblyDamaged(car, false)
    SetVehicleDoorsLocked(car, 2)
    SetVehicleDirtLevel(car, 0.0)
    SetVehicleModKit(car, 0)
    SetVehicleColours(car, paint, paint)
    SetVehicleExtraColours(car, 0, 0)
    SetVehicleNumberPlateText(car, "JACKPOT")
    SetEntityLodDist(car, 120)

    s.car, s.carKey = car, carKeyOf(place)
    s.carName = PD.carName(hash)
end

local function part(s, hash, z, solid)
    local place = s.place
    local object = CreateObjectNoOffset(hash, place.x, place.y, place.z + s.lift + z, false, false, false)

    if not object or object == 0 then return nil end

    if not solid then SetEntityCollision(object, false, false) end

    if s.turntable then
        AttachEntityToEntity(object, s.turntable, 0, 0.0, 0.0, s.lift + z, 0.0, 0.0, 0.0, false, false, solid == true, false, 2, true)
    else
        SetEntityHeading(object, headingOf(place))
        FreezeEntityPosition(object, true)
    end

    SetEntityLodDist(object, 120)

    return object
end

local function standIn(s)
    local SI = PD.STAND_IN
    local hash = P.load(SI.case)

    if not hash then return end

    s.plinth = part(s, hash, 0.0, true)
    s.standIn = true
    SetModelAsNoLongerNeeded(hash)

    local _, top = GetModelDimensions(hash)

    s.high = top.z

    for _, model in ipairs(SI.money) do
        local money = P.load(model)

        if money then
            local low, high = GetModelDimensions(money)

            if high.x - low.x <= SI.side - 0.06 and high.y - low.y <= SI.side - 0.06 and high.z - low.z <= s.high - SI.plinth - 0.04 then
                s.heap = part(s, money, SI.plinth - low.z, false)
                SetModelAsNoLongerNeeded(money)

                return
            end

            SetModelAsNoLongerNeeded(money)
        end
    end
end

local function spawnDisplay(s)
    s.display = true
    s.want = PD.sizeOf(s.place.kind, s.place.size)

    if not custom() then return standIn(s) end

    local sized = modelsOf(s.want)
    local plinth, heap = P.load(sized.plinth:format(0)), P.load(sized.heap)

    if plinth and not s.gone then s.plinth = part(s, plinth, 0.0, true) end
    if heap and not s.gone then s.heap = part(s, heap, 0.0, false) end

    s.sized, s.slotModel, s.high = sized, 0, PD.HIGH * sized.k

    if plinth then SetModelAsNoLongerNeeded(plinth) end
    if heap then SetModelAsNoLongerNeeded(heap) end
end

local function swapPlinth(s, n)
    if s.standIn or s.gone or s.slotModel == n or not s.sized then return end

    local hash = P.load(s.sized.plinth:format(n))

    if not hash or s.gone then return end

    local new = part(s, hash, 0.0, true)

    SetModelAsNoLongerNeeded(hash)

    if not new then return end

    local old = s.plinth

    s.plinth, s.slotModel = new, n
    roots(s)
    P.delete(old)
end

local function closeSlot(slot)
    if slot.replaced then RemoveReplaceTexture(PD.TXD, PD.SIGN:format(slot.n)) end
    if slot.dui then DestroyDui(slot.dui) end

    slot.dui, slot.txn, slot.sent, slot.place, slot.replaced, slot.closed, slot.fps = nil, nil, nil, nil, nil, true, nil
end

local function closeSlots()
    for _, slot in pairs(slots) do closeSlot(slot) end

    slots = {}

    if custom() then SetStreamedTextureDictAsNoLongerNeeded(PD.TXD) end
end

local function openSlot(slot)
    if slot.dui then return true end

    if custom() then
        local hash = P.load(PD.PLINTH:format(slot.n))

        if hash then SetModelAsNoLongerNeeded(hash) end

        RequestStreamedTextureDict(PD.TXD, false)
    end

    local dui = CreateDui(("nui://%s/web/stage/prize_sign.html"):format(GetCurrentResourceName()), PD.SIGN_PAGE[1], PD.SIGN_PAGE[2])

    if not dui then return false end

    local waited = 0

    while not IsDuiAvailable(dui) and waited < 5000 do
        Wait(50)
        waited = waited + 50
    end

    if slot.closed then
        DestroyDui(dui)

        return false
    end

    if not runtime then runtime = CreateRuntimeTxd(RUNTIME) end

    made = made + 1

    local name = ("prize_sign_%d"):format(made)

    CreateRuntimeTextureFromDuiHandle(runtime, name, GetDuiHandle(dui))

    if custom() then
        AddReplaceTexture(PD.TXD, PD.SIGN:format(slot.n), RUNTIME, name)
        slot.replaced = true
    end

    slot.dui, slot.txn, slot.sent, slot.readyAt, slot.fps = dui, name, nil, GetGameTimer() + PAGE_WAIT, nil

    return true
end

local function tell(slot, s)
    if not (slot.dui and GetGameTimer() >= (slot.readyAt or 0)) then return false end

    local text = s and s.text or lang:get("podium_jackpot")
    local led = s and type(s.place.led) == "table" and s.place.led or PD.LED_OF[PD.LED]
    local key = ("%s|%s|%s"):format(text, table.concat(led, ","), tostring(lang.code))

    if key ~= slot.sent then
        slot.sent = key
        SendDuiMessage(slot.dui, json.encode({ t = "sign", text = text, led = led }))
    end

    return true
end

local function pace(slot, s)
    local fps = SIGN_HIDDEN_FPS

    if s and s.signD then
        local p = s.place

        if not IsSphereVisible or IsSphereVisible(p.x, p.y, p.z + 1.0, SEEN_R) then
            fps = s.signD <= LIT_NEAR and SIGN_FPS or SIGN_FAR_FPS
        end
    end

    if fps ~= slot.fps then
        slot.fps = fps
        SendDuiMessage(slot.dui, json.encode({ t = "rate", fps = fps }))
    end
end

local function letGo(slot)
    local s = slot.place and live[slot.place]

    slot.place = nil

    if s then
        s.slot = nil
        swapPlinth(s, 0)
    end
end

local function handOut()
    local here = P.eye or GetEntityCoords(PlayerPedId())
    local list = {}

    for id, s in pairs(live) do
        if s.display and s.plinth and not s.gone then
            local p = s.place
            local d = #(here - vector3(p.x, p.y, p.z))

            s.signD = d

            if d < SIGN_NEAR then list[#list + 1] = { id = id, s = s, d = d } end
        end
    end

    table.sort(list, function(a, b) return a.d < b.d end)
    local want = {}

    for i = 1, math.min(#list, PD.SLOTS) do want[list[i].id] = list[i].s end

    for n = 1, PD.SLOTS do
        local slot = slots[n]

        if slot and slot.place and not want[slot.place] then letGo(slot) end
    end

    for id, s in pairs(want) do
        if not s.slot then
            local n = nil

            for i = 1, PD.SLOTS do
                if not slots[i] or not slots[i].place then n = i break end
            end

            if not n then break end

            local slot = slots[n] or { n = n }

            slots[n], slot.place, slot.closed = slot, id, nil
            s.slot = n

            if openSlot(slot) and slot.place == id then
                while not tell(slot, s) and slot.place == id do Wait(50) end

                Wait(150)

                if slot.place == id and live[id] == s then swapPlinth(s, n) end
            end
        end
    end

    for n = 1, PD.SLOTS do
        local slot = slots[n]

        if slot then
            local s = slot.place and live[slot.place] or nil

            if tell(slot, s) then pace(slot, s) end
        end
    end
end

local function quad(tl, tr, br, bl, txn, v0, v1)
    DrawSpritePoly(tr.x, tr.y, tr.z, tl.x, tl.y, tl.z, br.x, br.y, br.z, 255, 255, 255, 255, RUNTIME, txn, 1.0, v0, 1.0, 0.0, v0, 1.0, 1.0, v1, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, bl.x, bl.y, bl.z, br.x, br.y, br.z, 255, 255, 255, 255, RUNTIME, txn, 0.0, v0, 1.0, 0.0, v1, 1.0, 1.0, v1, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, tr.x, tr.y, tr.z, br.x, br.y, br.z, 255, 255, 255, 255, RUNTIME, txn, 0.0, v0, 1.0, 1.0, v0, 1.0, 1.0, v1, 1.0)
    DrawSpritePoly(tl.x, tl.y, tl.z, br.x, br.y, br.z, bl.x, bl.y, bl.z, 255, 255, 255, 255, RUNTIME, txn, 0.0, v0, 1.0, 1.0, v1, 1.0, 0.0, v1, 1.0)
end

local function drawStandIn(s, heading)
    local slot = s.slot and slots[s.slot]

    if not (slot and slot.txn and slot.place == s.place.id) then return end

    local SI, place = PD.STAND_IN, s.place
    local v1 = 320.0 / PD.SIGN_PAGE[2]

    for k = 0, 3 do
        local h = math.rad(heading + k * 90.0)
        local out = vector3(-math.sin(h), math.cos(h), 0.0)
        local mid = vector3(place.x, place.y, place.z + s.lift + SI.sign.z) + out * (SI.side * 0.5 + SI.sign.out)
        local across = vector3(-out.y, out.x, 0.0) * (SI.sign.w * 0.5)
        local high = vector3(0.0, 0.0, SI.sign.h * 0.5)

        quad(mid - across + high, mid + across + high, mid + across - high, mid - across - high, slot.txn, 0.0, v1)
    end
end

local function gainOf(s, now)
    local till = s.cheer

    if not till or now >= till then
        s.cheer = nil

        return 1.0
    end

    local C = PD.CHEER
    local rise = math.min(1.0, (now - (s.cheerFrom or now)) / 200.0)
    local fall = math.min(1.0, (till - now) / 1500.0)
    local pulse = 0.55 + 0.45 * math.sin(now / 1000.0 * C.rate)

    return 1.0 + C.flare * rise * fall * pulse
end

local function spots(s, gain)
    local L, place = PD.LIGHT, s.place
    local key = ("%.3f|%.3f|%.3f|%.2f|%.3f"):format(place.x, place.y, place.z, place.h or 0.0, s.lift or 0.0)

    if s.spotsKey ~= key then
        local aim = vector3(place.x, place.y, place.z + s.lift + L.aim)
        local list = {}

        for i = 0, 2 do
            local a = math.rad((place.h or 0.0) + i * 120.0 + 60.0)
            local from = vector3(place.x - math.sin(a) * L.r, place.y + math.cos(a) * L.r, place.z + L.z)
            local dir = aim - from

            dir = dir / #dir
            list[#list + 1] = { from.x, from.y, from.z, dir.x, dir.y, dir.z }
        end

        s.spotsKey, s.spotsAt = key, list
    end

    local power = L.power * (gain or 1.0)
    local c = L.colour

    for _, p in ipairs(s.spotsAt) do
        DrawSpotLight(p[1], p[2], p[3], p[4], p[5], p[6], c[1], c[2], c[3], L.reach, power, 0.0, L.cone, L.falloff)
    end
end

local function glow(s, gain)
    local G, place = PD.GLOW, s.place
    local top = place.z + s.lift + (s.high or PD.HIGH)
    local spot = G.spot
    local led = type(place.led) == "table" and place.led or PD.LED_OF[PD.LED]
    local k = s.sized and s.sized.k or 1.0

    gain = gain or 1.0

    if spot.power > 0.0 then
        DrawSpotLight(place.x, place.y, top + spot.z, 0.0, 0.0, -1.0, spot.colour[1], spot.colour[2], spot.colour[3], spot.reach * k, spot.power * gain, 0.0, spot.cone, spot.falloff)
    end

    if G.floor.power > 0.0 then
        DrawLightWithRange(place.x, place.y, place.z + s.lift + G.floor.z * k, led[1], led[2], led[3], G.floor.range * k, G.floor.power * gain)
    end
end

local function backOf(place)
    local wheel = PD.wheelFor(place, P.each())

    if wheel then
        local dx, dy = place.x - wheel.x, place.y - wheel.y
        local d = math.sqrt(dx * dx + dy * dy)

        if d > 0.5 then return vector3(dx / d, dy / d, 0.0) end
    end

    local h = math.rad(place.h or 0.0)

    return vector3(-math.sin(h), math.cos(h), 0.0)
end

local function wash(s, now, gain)
    local L, place, back = PD.WASH, s.place, s.back

    if not back then return end

    gain = gain or 1.0

    local G = L.glow

    if s.washFor ~= back or s.washPlace ~= place then
        local base = vector3(place.x, place.y, place.z)
        local list = {}

        for i, degrees in ipairs(L.arc) do
            local a = math.rad(degrees)
            local c, n = math.cos(a), math.sin(a)

            list[i] = base + vector3(back.x * c - back.y * n, back.x * n + back.y * c, 0.0) * L.r + vector3(0.0, 0.0, L.z)
        end

        s.washFor, s.washPlace, s.washAt = back, place, list
        s.washGlow = base + back * G.back + vector3(0.0, 0.0, G.high)
    end

    local t = now / 1000.0
    local r, g, b = L.colour[1], L.colour[2], L.colour[3]
    local rate = L.rate * (gain > 1.0 and 3.0 or 1.0)

    for i, at in ipairs(s.washAt) do
        local power = (L.power + L.pulse * math.sin(t * rate - i * L.lag)) * gain

        DrawLightWithRange(at.x, at.y, at.z, r, g, b, L.range, math.max(0.0, power))
    end

    if G.power > 0.0 then
        local at = s.washGlow

        DrawLightWithRange(at.x, at.y, at.z, r, g, b, G.range, G.power * gain)
    end
end

local function screensKey(screens)
    local parts = {}

    for _, screen in ipairs(screens) do parts[#parts + 1] = ("%s/%s"):format(screen.txd, screen.texture) end

    return table.concat(parts, ",")
end

local function wallOff()
    for _, screen in ipairs(wall.on or {}) do RemoveReplaceTexture(screen.txd, screen.texture) end

    wall.on, wall.onKey = nil, nil
end

local function closeWall()
    wallOff()

    if wall.dui then DestroyDui(wall.dui) end

    wall.dui, wall.ready, wall.txn, wall.sent, wall.fps = nil, false, nil, nil, nil
end

local function openWall()
    if wall.dui then return end

    local dui = CreateDui(("nui://%s/web/stage/podium_wall.html"):format(GetCurrentResourceName()), PD.WALL_PAGE[1], PD.WALL_PAGE[2])

    if not dui then return end

    wall.dui, wall.ready, wall.txn, wall.sent, wall.fps = dui, false, nil, nil, nil

    CreateThread(function()
        local waited = 0

        while wall.dui == dui and not IsDuiAvailable(dui) and waited < 5000 do
            Wait(50)
            waited = waited + 50
        end

        if wall.dui ~= dui then return end
        if not runtime then runtime = CreateRuntimeTxd(RUNTIME) end

        made = made + 1

        local name = ("podium_wall_%d"):format(made)

        CreateRuntimeTextureFromDuiHandle(runtime, name, GetDuiHandle(dui))
        wall.txn = name

        SetTimeout(PAGE_WAIT, function()
            if wall.dui == dui then wall.ready = true end
        end)
    end)
end

local function showWall(s, d)
    local screens = s and s.place.screens

    if type(screens) ~= "table" or not screens[1] then
        if wall.dui then closeWall() end

        return
    end

    openWall()

    if not (wall.txn and wall.ready) then return end

    local key = screensKey(screens)

    if key ~= wall.onKey then
        wallOff()

        for _, screen in ipairs(screens) do AddReplaceTexture(screen.txd, screen.texture, RUNTIME, wall.txn) end

        wall.on, wall.onKey = screens, key
    end

    local name = type(s.place.wall) == "string" and s.place.wall ~= "" and s.place.wall or nil
    local prize = name and "" or (s.display and (s.text or "") or (s.carName or ""))
    local head = name or lang:get("podium_grand_prize")
    local aspect = tonumber(screens[1].aspect) or 4.8
    local said = ("%s|%s|%s|%s"):format(head, prize, tostring(lang.code), aspect)

    if said ~= wall.sent then
        wall.sent = said
        SendDuiMessage(wall.dui, json.encode({ t = "wall", head = head, prize = prize, aspect = aspect, calm = name ~= nil }))
    end

    local fps = (d or math.huge) <= LIT_NEAR and WALL_FPS or WALL_FAR_FPS

    if fps ~= wall.fps then
        wall.fps = fps
        SendDuiMessage(wall.dui, json.encode({ t = "rate", fps = fps }))
    end
end

local function turn(entity, heading)
    if entity and DoesEntityExist(entity) then SetEntityHeading(entity, heading) end
end

local function tick(s, here, now)
    local place = s.place
    local dx, dy, dz = here.x - place.x, here.y - place.y, here.z - place.z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)

    if d > NEAR then return nil end

    if now >= (s.lookAt or 0) then
        s.lookAt = now + LOOK_MS

        if s.display then s.text = PD.textOf(place, P.each(), how()) end
        if s.turntable then s.back = backOf(place) end
    end

    if d > LIT_NEAR or (IsSphereVisible and not IsSphereVisible(place.x, place.y, place.z + 1.0, SEEN_R)) then return d, false end

    local heading = headingOf(place)

    if place.spin then
        if s.turntable then
            turn(s.turntable, heading)
        else
            turn(s.plinth, heading)
            turn(s.heap, heading)
        end

        turn(s.car, heading)
    end

    local gain = gainOf(s, now)

    if (s.turntable or s.car) and place.lights ~= false then spots(s, gain) end
    if s.turntable then wash(s, now, gain) end

    if s.display then
        glow(s, gain)

        if s.standIn then drawStandIn(s, heading) end
    end

    return d, true
end

local loop

local function signs()
    if signing then return end

    signing = true

    CreateThread(function()
        while next(live) do
            handOut()
            Wait(SIGN_MS)
        end

        closeSlots()
        signing = false

        if next(live) then loop() end
    end)
end

loop = function()
    signs()

    if looping then return end

    looping = true

    CreateThread(function()
        while next(live) do
            local here = P.eye or GetEntityCoords(PlayerPedId())
            local now = GetGameTimer()
            local shows, showsD = nil, math.huge
            local any = false

            for _, s in pairs(live) do
                local d, lit = nil, false

                if not s.gone then d, lit = tick(s, here, now) end
                if lit then any = true end
                if d and d < showsD and type(s.place.screens) == "table" and s.place.screens[1] then shows, showsD = s, d end
            end

            showWall(shows, showsD)
            Wait(any and 0 or IDLE_MS)
        end

        closeWall()
        looping = false

        if next(live) then loop() end
    end)
end

local function showsPrize(place, wheel, index)
    local segments = type(wheel.wheel) == "table" and wheel.wheel.segments
    local segment = type(segments) == "table" and segments[index]

    if type(segment) ~= "table" then return false end

    local car = place.kind == "prize_car" or (place.kind == "prize_podium" and place.prize == "vehicle")

    if car then
        return segment.kind == "vehicle" and type(segment.model) == "string" and type(place.car) == "string"
            and segment.model:lower() == place.car:lower()
    end

    return place.source ~= "fixed" and segment == PD.topOf(wheel.wheel)
end

AddEventHandler("gg_casino:client:wheelLanded", function(placeId, result)
    if type(result) ~= "table" or result.kind == "nothing" or type(result.inner) == "table" then return end

    local index = tonumber(result.segment)

    if not index or not next(live) then return end

    local C = PD.CHEER
    local here = casino.here()
    local now = GetGameTimer()
    local list = P.each()
    local nearest, nearestD, followed = nil, math.huge, nil
    local burst = false

    for _, s in pairs(live) do
        local place = s.place
        local d = not s.gone and #(here - vector3(place.x, place.y, place.z)) or math.huge
        local wheel = d <= C.near and PD.wheelFor(place, list) or nil

        if wheel and tonumber(wheel.id) == tonumber(placeId) and showsPrize(place, wheel, index) then
            s.cheerFrom, s.cheer = now, now + C.ms
            followed = wheel

            if d < nearestD then nearest, nearestD = s, d end

            if not burst and type(place.screens) == "table" and place.screens[1] and wall.dui and wall.ready then
                burst = true
                SendDuiMessage(wall.dui, json.encode({ t = "won", bursts = C.bursts }))
            end
        end
    end

    if not nearest then return end

    local LW = casino.luckyWheel
    local own = LW and LW.winSound and LW.winSound(followed.wheel, index, result.kind)

    if own == C.sound then return end

    SetTimeout(C.delay, function()
        if nearest.gone or not (LW and LW.hears and LW.hears()) then return end

        local place = nearest.place

        PlaySoundFromCoord(-1, C.sound, place.x, place.y, place.z + 1.0, casino.lucky.SOUNDS, false, C.range, false)
    end)
end)

local function clear(s)
    s.gone = true

    local slot = s.slot and slots[s.slot]

    if slot and slot.place == s.place.id then slot.place = nil end

    s.slot = nil
    dropCar(s)
    P.delete(s.heap)
    P.delete(s.plinth)
    P.delete(s.turntable)
    s.heap, s.plinth, s.turntable = nil, nil, nil
    roots(s)
end

local function resize(s)
    local slot = s.slot and slots[s.slot]

    if slot and slot.place == s.place.id then slot.place = nil end

    local plinth, heap = s.plinth, s.heap

    s.slot, s.plinth, s.heap = nil, nil, nil
    spawnDisplay(s)

    if s.gone then
        P.delete(s.plinth)
        P.delete(s.heap)
        s.plinth, s.heap = nil, nil
    end

    roots(s)
    P.delete(heap)
    P.delete(plinth)
end

local function spawn(place)
    local s = { place = place, lift = 0.0 }

    if place.kind == "prize_podium" then
        s.turntable = P.object(place.model, vector3(place.x, place.y, place.z), headingOf(place))

        if not s.turntable then return nil end

        s.lift = PD.TOP

        if place.model == PD.CASH_STAND then spawnDisplay(s) else spawnCar(s) end
    elseif place.kind == "prize_cash" then
        spawnDisplay(s)

        if not s.plinth then
            clear(s)

            return nil
        end
    else
        spawnCar(s)

        if not s.car then return nil end
    end

    roots(s)
    live[place.id] = s
    loop()

    return s
end

local handler = {
    spawn = spawn,

    changed = function(place, s)
        s.place = place

        if s.display and not s.standIn and PD.sizeOf(place.kind, place.size) ~= s.want then
            s.want = PD.sizeOf(place.kind, place.size)

            CreateThread(function()
                if not s.gone then resize(s) end
            end)
        end

        if s.car and carKeyOf(place) ~= s.carKey then
            CreateThread(function()
                if s.gone then return end

                dropCar(s)
                spawnCar(s)
            end)
        end

        if not place.spin then
            local h = place.h or 0.0

            turn(s.turntable, h)
            turn(s.car, h)

            if not s.turntable then
                turn(s.plinth, h)
                turn(s.heap, h)
            end
        end

        s.lookAt = 0
    end,

    despawn = function(place, s)
        live[place.id] = nil
        clear(s)
    end,
}

P.handlers.prize_podium = handler
P.handlers.prize_cash = handler
P.handlers.prize_car = handler

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for _, s in pairs(live) do clear(s) end

    live = {}
    closeSlots()
    closeWall()
end)
