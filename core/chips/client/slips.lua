casino = casino or {}

local P = casino.places

local S = casino.slips or {}

casino.slips = S

local TUNE = {
    grip = { bone = 28422, x = 0.05, y = 0.0, z = 0.0, rx = 0.0, ry = -90.0, rz = -90.0 },

    clip = { dict = "cellphone@", name = "cellphone_photo_idle", flag = 49, blendIn = 3.0, blendOut = -3.0 },

    read = {
        fill = 0.70, fov = 30.0, closest = 0.15, glideIn = 800, glideOut = 700, hideAt = 0.6, clear = 0.45,
        fade = 300, eye = 0.14, nearClip = 0.02,
        bones = { 31086, 39317, 24818, 40269, 45509, 28252, 61163, 57005, 18905 },
    },

    print = { near = 12.0, lift = 0.0006, flip = 0.15 },
}

S.TUNE = TUNE

local MODELS = { "gg_cas_ticket", "prop_cs_business_card" }
local RUNTIME = "gg_casino_slips"
local PAGE = { 1024, 1024 }
local CELLS = 8
local PRINT_H = 216 / 1024
local SLIP_LONG = 0.155

local READ_KEY = "casinoslip_read"
local CHAT, TALK = 245, 249
local PAUSE, PAUSE_ALT, BACK, BACK_ALT = 199, 200, 177, 194

local shown = {}
local page = { dui = nil, ready = false, sent = nil, made = 0, txn = nil }
local watching, drawing = nil, nil

local function modelOf()
    for _, model in ipairs(MODELS) do
        if IsModelInCdimage(joaat(model)) then return model end
    end
end

local function me() return GetPlayerServerId(PlayerId()) end

local function words()
    return {
        title = lang:get("slip_print_title"),
        validation = lang:get("slip_print_validation"),
        void = lang:get("slip_print_void", "{date}"),
        never = lang:get("slip_print_never"),
    }
end

local function contents()
    local slips = {}

    for _, held in pairs(shown) do
        if held.cell then
            slips[#slips + 1] = {
                cell = held.cell, id = held.slip.id, amount = held.slip.amount, casino = held.slip.casino,
                at = held.slip.at, expires = held.slip.expires,
            }
        end
    end

    table.sort(slips, function(a, b) return a.cell < b.cell end)
    return slips
end

local function send()
    local slips = contents()
    local text = json.encode({ t = "draw", words = words(), slips = slips, money = lang.moneyFormat() })

    if text == page.sent then return end

    page.sent = text
    SendDuiMessage(page.dui, text)
end

local function closePage()
    if page.dui then DestroyDui(page.dui) end

    page.dui, page.ready, page.sent, page.txn = nil, false, nil, nil
end

local function openPage()
    if page.dui then return end

    local dui = CreateDui(("nui://%s/web/stage/slips.html"):format(GetCurrentResourceName()), PAGE[1], PAGE[2])

    page.dui, page.ready, page.sent = dui, false, nil

    CreateThread(function()
        local waited = 0

        while page.dui == dui and not IsDuiAvailable(dui) and waited < 5000 do
            Wait(50)
            waited = waited + 50
        end

        if page.dui ~= dui then return end
        if not page.runtime then page.runtime = CreateRuntimeTxd(RUNTIME) end

        page.made = page.made + 1

        local name = ("slips_%d"):format(page.made)

        CreateRuntimeTextureFromDuiHandle(page.runtime, name, GetDuiHandle(dui))

        Wait(400)

        if page.dui ~= dui then return end

        page.txn, page.ready = name, true
        send()
    end)
end

local function drop(held)
    if held.prop then P.delete(held.prop) end

    held.prop, held.ped, held.cell, held.flipped = nil, nil, nil, nil
end

local function freeCell()
    local used = {}

    for _, held in pairs(shown) do
        if held.cell then used[held.cell] = true end
    end

    for cell = 1, CELLS do
        if not used[cell] then return cell end
    end
end

local function attach(prop, ped)
    local g = TUNE.grip

    AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, g.bone), g.x + 0.0, g.y + 0.0, g.z + 0.0, g.rx + 0.0, g.ry + 0.0, g.rz + 0.0, true, true, false, false, 2, true)
end

local function grip(held, ped)
    local model = modelOf()
    local hash = model and P.load(model)

    if not hash then return end

    local at = GetEntityCoords(ped)
    local prop = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)

    SetEntityCollision(prop, false, false)
    attach(prop, ped)
    SetModelAsNoLongerNeeded(hash)

    held.prop, held.ped = prop, ped
    held.low, held.high = GetModelDimensions(hash)
end

-- Who holds a slip up near this player, every 500 ms while anyone does or the page is still open; parked otherwise
-- (woken by gg_casino:slips:shown).
watching = P.loop("Slip prints", function()
    if not next(shown) and not page.dui then return nil end

    local here = casino.here()
    local any = false

    for src, held in pairs(shown) do
        local player = GetPlayerFromServerId(src)
        local ped = player ~= -1 and GetPlayerPed(player) or 0
        local near = ped ~= 0 and DoesEntityExist(ped) and #(GetEntityCoords(ped) - here) <= TUNE.print.near

        if near then
            if held.ped ~= ped or not (held.prop and DoesEntityExist(held.prop)) then
                drop(held)
                grip(held, ped)
            end

            if held.prop and not held.cell then held.cell = freeCell() end

            any = any or held.cell ~= nil
        elseif held.prop then
            drop(held)
        end
    end

    if any then
        openPage()

        if page.ready then send() end

        drawing.wake()
    elseif page.dui then
        closePage()
    end

    return 500
end)

local function quad(a, b, c, d, uv)
    local txd, txn = RUNTIME, page.txn

    DrawSpritePoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, 255, 255, 255, 255, txd, txn, uv[1], uv[2], 1.0, uv[3], uv[4], 1.0, uv[5], uv[6], 1.0)
    DrawSpritePoly(a.x, a.y, a.z, c.x, c.y, c.z, d.x, d.y, d.z, 255, 255, 255, 255, txd, txn, uv[1], uv[2], 1.0, uv[5], uv[6], 1.0, uv[7], uv[8], 1.0)
    DrawSpritePoly(a.x, a.y, a.z, c.x, c.y, c.z, b.x, b.y, b.z, 255, 255, 255, 255, txd, txn, uv[1], uv[2], 1.0, uv[5], uv[6], 1.0, uv[3], uv[4], 1.0)
    DrawSpritePoly(a.x, a.y, a.z, d.x, d.y, d.z, c.x, c.y, c.z, 255, 255, 255, 255, txd, txn, uv[1], uv[2], 1.0, uv[7], uv[8], 1.0, uv[5], uv[6], 1.0)
end

local function flippedOf(held)
    local _, right = GetEntityMatrix(held.prop)
    local margin = TUNE.print.flip

    if held.flipped then
        if right.z > margin then held.flipped = false end
    elseif right.z < -margin then
        held.flipped = true
    end

    return held.flipped == true
end

local function drawPrint(held)
    local prop, low, high = held.prop, held.low, held.high
    local col, row = (held.cell - 1) % 2, (held.cell - 1) // 2
    local u0, v0 = col * 0.5, row * 0.25
    local u1, v1 = u0 + 0.5, v0 + PRINT_H

    local function at(x, y, z) return GetOffsetFromEntityInWorldCoords(prop, x, y, z) end

    local eye = GetFinalRenderedCamCoord()
    local side = GetOffsetFromEntityGivenWorldCoords(prop, eye.x, eye.y, eye.z)
    local uv = flippedOf(held) and { u1, v1, u0, v1, u0, v0, u1, v0 } or { u0, v0, u1, v0, u1, v1, u0, v1 }
    local lift = TUNE.print.lift

    if side.z >= 0.0 then
        local z = high.z + lift

        quad(at(high.x, high.y, z), at(high.x, low.y, z), at(low.x, low.y, z), at(low.x, high.y, z), uv)
    else
        local z = low.z - lift

        quad(at(high.x, low.y, z), at(high.x, high.y, z), at(low.x, high.y, z), at(low.x, low.y, z), uv)
    end
end

-- Draws the held slips' print every frame; parked once no slip is shown here.
drawing = P.loop("Slip print draw", function()
    if not next(shown) then return nil end

    local drew = false

    if page.ready and page.txn then
        for _, held in pairs(shown) do
            if held.cell and held.prop and DoesEntityExist(held.prop) then
                drawPrint(held)
                drew = true
            end
        end
    end

    return drew and 0 or 250
end)

local keyLine = nil
local keyKind = nil
local showKeys

local read = nil
local readCam = nil
local came = nil

local function mine()
    local held = shown[me()]

    if held and held.prop and DoesEntityExist(held.prop) then return held end
end

local function firstPerson() return GetCamViewModeForContext(GetCamActiveViewModeContext()) == 4 end

local function inSlip(prop, p)
    local l = GetOffsetFromEntityGivenWorldCoords(prop, p.x, p.y, p.z)

    return { x = l.x, y = l.y, z = l.z }
end

local function unit(v)
    local n = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)

    if n < 0.0001 then return { x = 0.0, y = 1.0, z = 0.0 } end

    return { x = v.x / n, y = v.y / n, z = v.z / n }
end

local function towards(a, b) return unit({ x = b.x - a.x, y = b.y - a.y, z = b.z - a.z }) end

local function curve(a, b, c, u)
    local p, q, r = (1 - u) * (1 - u), 2 * u * (1 - u), u * u

    return { x = a.x * p + b.x * q + c.x * r, y = a.y * p + b.y * q + c.y * r, z = a.z * p + b.z * q + c.z * r }
end

local function ease(t) return t * t * (3.0 - 2.0 * t) end

local function lookFrom(at, from, to, w)
    local d = unit({ x = from.x + (to.x - from.x) * w, y = from.y + (to.y - from.y) * w, z = from.z + (to.z - from.z) * w })

    return { x = at.x + d.x, y = at.y + d.y, z = at.z + d.z }
end

local function viewNow(prop)
    local at = GetFinalRenderedCamCoord()
    local rot = GetFinalRenderedCamRot(2)
    local pitch, yaw = math.rad(rot.x), math.rad(rot.z)
    local f = { x = -math.sin(yaw) * math.cos(pitch), y = math.cos(yaw) * math.cos(pitch), z = math.sin(pitch) }
    local aim = { x = at.x + f.x, y = at.y + f.y, z = at.z + f.z }

    return inSlip(prop, at), inSlip(prop, aim), GetFinalRenderedCamFov()
end

local function eyeOf(prop, ped)
    local head = inSlip(prop, GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0))
    local n = math.sqrt(head.x * head.x + head.y * head.y + head.z * head.z)

    if n < 0.25 then return head end

    local k = (n - TUNE.read.eye) / n

    return { x = head.x * k, y = head.y * k, z = head.z * k }
end

local function readPose(prop, ped)
    local R = TUNE.read
    local held = shown[me()]
    local long = held and held.low and held.high and (held.high.y - held.low.y) or SLIP_LONG
    local aspect = GetAspectRatio(false)
    local half = math.tan(math.rad(R.fov) / 2) * (aspect > 0.1 and aspect or 16 / 9)
    local distance = math.max(R.closest, long / R.fill / 2 / half)
    local head = inSlip(prop, GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0))
    local side = head.z >= 0.0 and 1.0 or -1.0

    return { x = 0.0, y = 0.0, z = side * distance }, { x = 0.0, y = 0.0, z = -side }, R.fov
end

local function place(r, u)
    local at, aim, fov = r.path(u)

    AttachCamToEntity(readCam, r.prop, at.x + 0.0, at.y + 0.0, at.z + 0.0, true)
    PointCamAtEntity(readCam, r.prop, aim.x + 0.0, aim.y + 0.0, aim.z + 0.0, true)
    SetCamFov(readCam, fov + 0.0)
end

local function othersOn(ped, keep)
    local list = {}
    local ok, pool = pcall(GetGamePool, "CObject")

    if not ok or type(pool) ~= "table" then return list end

    for _, object in ipairs(pool) do
        if object ~= keep and IsEntityAttachedToEntity(object, ped) then list[#list + 1] = object end
    end

    return list
end

local function nearBones(r)
    local eye = GetFinalRenderedCamCoord()

    for _, bone in ipairs(TUNE.read.bones) do
        if #(GetPedBoneCoords(r.ped, bone, 0.0, 0.0, 0.0) - eye) < TUNE.read.clear then return true end
    end

    return false
end

local function hideNow(r)
    SetEntityLocallyInvisible(r.ped)

    for _, object in ipairs(r.others) do
        if DoesEntityExist(object) then SetEntityLocallyInvisible(object) end
    end
end

local function reveal(r, now)
    if not r.hidden then return end

    if nearBones(r) then
        hideNow(r)
        r.shownAt = nil

        return
    end

    r.shownAt = r.shownAt or now

    local t = (now - r.shownAt) / TUNE.read.fade

    if t < 1.0 then
        SetEntityAlpha(r.ped, math.floor(255 * t), false)
    else
        ResetEntityAlpha(r.ped)
        r.hidden = false
    end
end

local function finish(r, cut)
    if read ~= r then return end

    read = nil

    local back = came

    came = nil

    if not cut and back and back.first then
        SetGameplayCamRelativeHeading(back.heading + 0.0)
        SetGameplayCamRelativePitch(back.pitch + 0.0, 1.0)
    end

    RenderScriptCams(false, false, 0, true, false)

    if readCam then
        DestroyCam(readCam, false)
        readCam = nil
    end

    if DoesEntityExist(r.ped) then ResetEntityAlpha(r.ped) end

    if r.after then r.after() end

    showKeys()
end

local function readOut(after)
    local r = read

    if not r then
        if after then after() end

        return
    end

    if after then
        local before = r.after

        r.after = function()
            if before then before() end

            after()
        end
    end

    if r.phase == "out" then return end

    local from, _, fov = viewNow(r.prop)
    local eye = eyeOf(r.prop, r.ped)
    local back = came
    local first = back and back.first
    local slipLook = towards(from, { x = 0.0, y = 0.0, z = 0.0 })
    local target

    if first then
        target = function() return back.at, back.look, back.fov end
    else
        target = function()
            local world, rot = GetGameplayCamCoord(), GetGameplayCamRot(2)
            local pitch, yaw = math.rad(rot.x), math.rad(rot.z)
            local ahead = {
                x = world.x - math.sin(yaw) * math.cos(pitch), y = world.y + math.cos(yaw) * math.cos(pitch), z = world.z + math.sin(pitch),
            }
            local at = inSlip(r.prop, world)

            return at, towards(at, inSlip(r.prop, ahead)), GetGameplayCamFov()
        end
    end

    r.phase, r.started, r.ms = "out", GetGameTimer(), TUNE.read.glideOut
    r.path = function(u)
        local to, look, toFov = target()
        local at = curve(from, eye, to, u)

        return at, lookFrom(at, slipLook, look, u * u), fov + (toFov - fov) * u
    end

    showKeys()
end

local function readIn()
    local held = mine()

    if not held then return end

    local ped = PlayerPedId()
    local prop = held.prop
    local from, aim, fov = viewNow(prop)
    local startLook = towards(from, aim)

    if not came then
        came = {
            at = from, look = startLook, fov = fov, first = firstPerson(),
            heading = GetGameplayCamRelativeHeading(), pitch = GetGameplayCamRelativePitch(),
        }
    end

    if not readCam then
        readCam = CreateCam("DEFAULT_SCRIPTED_CAMERA", false)
        SetCamNearClip(readCam, TUNE.read.nearClip + 0.0)
    end

    local eye = eyeOf(prop, ped)
    local was = read
    local r = {
        phase = "in", prop = prop, ped = ped, started = GetGameTimer(), ms = TUNE.read.glideIn,
        hidden = was ~= nil and was.hidden, others = was and was.others or othersOn(ped, prop), after = was and was.after,
    }

    r.path = function(u)
        local stop, endLook, toFov = readPose(prop, ped)
        local at = curve(from, eye, stop, u)

        return at, lookFrom(at, startLook, endLook, 1 - (1 - u) * (1 - u)), fov + (toFov - fov) * u
    end

    read = r
    place(r, 0.0)
    SetCamActive(readCam, true)
    RenderScriptCams(true, false, 0, true, false)
    showKeys()

    CreateThread(function()
        while read == r do
            local now = GetGameTimer()

            if not DoesEntityExist(r.prop) or not DoesEntityExist(r.ped) or IsPedRagdoll(r.ped) or IsEntityDead(r.ped) then
                finish(r, true)
                break
            end

            local t = math.min(1.0, (now - r.started) / r.ms)

            place(r, r.phase == "on" and 1.0 or ease(t))

            DisableAllControlActions(0)
            EnableControlAction(0, CHAT, true)
            EnableControlAction(0, TALK, true)
            DisableControlAction(0, PAUSE, true)
            DisableControlAction(0, PAUSE_ALT, true)
            SetPauseMenuActive(false)
            HideHudAndRadarThisFrame()

            if r.phase ~= "out" then
                if not r.hidden and (t >= TUNE.read.hideAt or nearBones(r)) then r.hidden = true end
                if r.hidden then hideNow(r) end

                if IsDisabledControlJustReleased(0, PAUSE_ALT) or IsDisabledControlJustReleased(0, BACK)
                    or IsDisabledControlJustReleased(0, BACK_ALT) then
                    readOut()
                elseif r.phase == "in" and t >= 1.0 then
                    r.phase = "on"
                end
            else
                reveal(r, now)

                if t >= 1.0 then
                    finish(r, false)
                    break
                end
            end

            Wait(0)
        end
    end)
end

function S.busy() return read ~= nil end

function S.reading() return read and read.phase or nil end

local holding = false
local holdToken = 0
local UNARMED = joaat("WEAPON_UNARMED")

local function keyCap()
    local K = casino.keys

    return K and K.cap and K.cap(joaat(READ_KEY) | 0x80000000, "H") or "H"
end

showKeys = function()
    local K = casino.keys

    if not K or not K.show then return end

    local kind = nil

    if holding and mine() then
        if read then
            if read.phase ~= "out" then kind = "read" end
        elseif not (casino.engaged and casino.engaged()) then
            kind = "hold"
        end
    end

    if not kind then
        if keyLine then K.hide(keyLine) end

        keyLine, keyKind = nil, nil

        return
    end

    local ours = keyLine ~= nil and K.owns and K.owns(keyLine)

    if ours and keyKind == kind then return end
    if not ours and not (K.free and K.free()) then return end

    local rows

    if kind == "read" then
        rows = { { keys = { keyCap(), lang:get("key_esc") }, text = lang:get("slip_key_back") } }
    else
        rows = { { keys = { keyCap() }, text = lang:get("slip_key_read") } }
    end

    keyLine, keyKind = K.show(rows, nil, nil, nil, true), kind
end

function S.away(ped, heldFor)
    return IsPedInAnyVehicle(ped, true) or IsPedRagdoll(ped) or IsEntityDead(ped) or IsPedSprinting(ped)
        or IsPedSwimming(ped) or GetSelectedPedWeapon(ped) ~= UNARMED
        or (heldFor > 1500 and not IsEntityPlayingAnim(ped, TUNE.clip.dict, TUNE.clip.name, 3))
end

local function armDown()
    local ped = PlayerPedId()
    local clip = TUNE.clip

    if IsEntityPlayingAnim(ped, clip.dict, clip.name, 3) then StopAnimTask(ped, clip.dict, clip.name, 1.5) end
end

local function playHold(ped)
    local clip = TUNE.clip

    TaskPlayAnim(ped, clip.dict, clip.name, clip.blendIn + 0.0, clip.blendOut + 0.0, -1, clip.flag, 0.0, false, false, false)
end

local function lower()
    if read then readOut(armDown) else armDown() end
end

local function hold()
    if holding then return end

    holding = true
    holdToken = holdToken + 1

    local token = holdToken

    CreateThread(function()
        local ped = PlayerPedId()
        local dict = TUNE.clip.dict

        RequestAnimDict(dict)

        local waited = 0

        while not HasAnimDictLoaded(dict) and waited < 3000 do
            Wait(20)
            waited = waited + 20
        end

        if HasAnimDictLoaded(dict) and holdToken == token and holding then playHold(ped) end

        local since = GetGameTimer()

        while holding and holdToken == token do
            ped = PlayerPedId()

            if S.away(ped, GetGameTimer() - since) then
                TriggerServerEvent("gg_casino:slips:away")
                break
            end

            showKeys()
            Wait(250)
        end

        if holdToken ~= token then return end

        holding = false
        lower()
        RemoveAnimDict(dict)
        showKeys()
    end)
end

function S.replay()
    if not holding then return end

    local ped = PlayerPedId()
    local dict = TUNE.clip.dict

    RequestAnimDict(dict)

    CreateThread(function()
        local waited = 0

        while not HasAnimDictLoaded(dict) and waited < 3000 do
            Wait(20)
            waited = waited + 20
        end

        if holding and HasAnimDictLoaded(dict) then playHold(ped) end
    end)
end

RegisterCommand(READ_KEY, function()
    if read and read.phase ~= "out" then
        readOut()

        return
    end

    if not holding or not mine() then return end
    if LocalPlayer and LocalPlayer.state and LocalPlayer.state.ggTool then return end
    if not read and casino.engaged and casino.engaged() then return end

    readIn()
end, false)

RegisterKeyMapping(READ_KEY, lang:get("slip_key_mapping"), "keyboard", "H")

RegisterNetEvent("gg_casino:slips:shown", function(src, slip)
    src = tonumber(src)

    if not src then return end

    local held = shown[src]
    local self = src == me()

    if type(slip) == "table" and slip.id then
        if held then
            held.slip, held.leaving = slip, nil
        else
            shown[src] = { slip = slip }
        end

        watching.wake()
        drawing.wake()
    elseif held then
        if self and read then
            held.leaving = true
            readOut(function()
                if shown[src] == held and held.leaving then
                    drop(held)
                    shown[src] = nil
                end
            end)
        else
            drop(held)
            shown[src] = nil
        end
    end

    if self then
        if shown[src] and not shown[src].leaving then
            hold()
        elseif holding then
            holding = false
            holdToken = holdToken + 1
            lower()
        end

        showKeys()
    end
end)

CreateThread(function()
    TriggerServerEvent("gg_casino:slips:who")
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    local wasHolding = holding

    holding = false
    holdToken = holdToken + 1

    if read then
        read.after = nil
        finish(read, true)
    end

    if keyLine and casino.keys then casino.keys.hide(keyLine) end

    keyLine, keyKind = nil, nil

    for src, held in pairs(shown) do
        drop(held)
        shown[src] = nil
    end

    closePage()

    if wasHolding then armDown() end
end)
