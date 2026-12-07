local TB = casino.tablet

local TIMEOUT_MS = 8000
local LOAD_MS = 5000
local WATCH_MS = 250

local DESK_LEAVE = 5.5

local out = false
local deskAt = nil
local prop = nil
local waitingFor = {}
local nextSeq = 0

local function refused(why)
    return { ok = false, why = why, text = lang:get(why) }
end

local function loadModel(model)
    local hash = joaat(model)

    if not IsModelInCdimage(hash) then return nil end

    RequestModel(hash)

    local stop = GetGameTimer() + LOAD_MS

    while not HasModelLoaded(hash) and GetGameTimer() < stop do Wait(20) end

    return HasModelLoaded(hash) and hash or nil
end

local function loadDict(dict)
    RequestAnimDict(dict)

    local stop = GetGameTimer() + LOAD_MS

    while not HasAnimDictLoaded(dict) and GetGameTimer() < stop do Wait(20) end

    return HasAnimDictLoaded(dict)
end

local function pose(ped)
    TaskPlayAnim(ped, TB.ANIM.dict, TB.ANIM.clip, 3.0, -3.0, -1, 49, 0.0, false, false, false)
end

local held = 0
local turns = 0

local function hold(turn)
    local ped = PlayerPedId()
    local hash = loadModel(TB.PROP)

    if held ~= turn then
        if hash then SetModelAsNoLongerNeeded(hash) end

        return
    end

    if hash then
        local at = GetEntityCoords(ped)
        local g = TB.GRIP

        prop = CreateObject(hash, at.x, at.y, at.z + 0.2, false, false, false)
        SetModelAsNoLongerNeeded(hash)
        SetEntityCollision(prop, false, false)
        AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, TB.BONE), g.x, g.y, g.z, g.rx, g.ry, g.rz, true, true, false, false, 2, true)
    end

    if loadDict(TB.ANIM.dict) and held == turn then pose(ped) end
end

local function letGo()
    local ped = PlayerPedId()

    if IsEntityPlayingAnim(ped, TB.ANIM.dict, TB.ANIM.clip, 3) then StopAnimTask(ped, TB.ANIM.dict, TB.ANIM.clip, 2.0) end

    RemoveAnimDict(TB.ANIM.dict)

    if prop and DoesEntityExist(prop) then
        DetachEntity(prop, true, false)
        DeleteObject(prop)
    end

    prop = nil
end

function TB.takeOut()
    if held ~= 0 then return end

    turns = turns + 1
    held = turns

    local turn = held

    CreateThread(function() hold(turn) end)
end

function TB.putAway()
    if held == 0 then return end

    held = 0
    letGo()
end

local function close(tell)
    if not out then return end

    out = false
    deskAt = nil

    SetNuiFocus(false, false)
    SendNUIMessage({ action = "tablet:close" })
    TB.putAway()

    for seq, cb in pairs(waitingFor) do
        waitingFor[seq] = nil
        cb(refused("tablet_put_away"))
    end

    if tell ~= false then TriggerServerEvent("gg_casino:tablet:closed") end
end

local function unable(ped)
    return IsEntityDead(ped) or IsPedDeadOrDying(ped, true) or IsPedRagdoll(ped) or IsPedSwimming(ped)
end

local function watch()
    local ped = PlayerPedId()

    while out do
        Wait(WATCH_MS)

        local now = PlayerPedId()

        if now ~= ped or unable(now) then return close() end
        if deskAt and #(GetEntityCoords(now) - deskAt) > DESK_LEAVE then return close() end

        if held ~= 0 and HasAnimDictLoaded(TB.ANIM.dict) and not IsEntityPlayingAnim(now, TB.ANIM.dict, TB.ANIM.clip, 3) then pose(now) end
    end
end

function TB.isOut()
    return out
end

RegisterNetEvent("gg_casino:tablet:open", function(how)
    if out then return end

    if unable(PlayerPedId()) or IsPauseMenuActive() then
        TriggerServerEvent("gg_casino:tablet:closed")

        return gg.display.notify({ msg = lang:get("tablet_cannot_now"), status = "error" })
    end

    local desk = type(how) == "table" and (how.desk == true or how.computer == true)

    local at = desk and type(how.at) == "table" and tonumber(how.at.x) and tonumber(how.at.y) and tonumber(how.at.z) and how.at

    out = true
    deskAt = desk and (at and vector3(at.x + 0.0, at.y + 0.0, at.z + 0.0) or GetEntityCoords(PlayerPedId())) or nil

    local wheels = not desk and type(how) == "table" and type(how.wheels) == "table" and how.wheels or nil

    SendNUIMessage({ action = "tablet:open", data = desk and how.desk == true and { desk = true, house = how.house } or wheels and { wheels = wheels, only = how.only == true, me = how.me } or nil })
    SetNuiFocus(true, true)

    if not desk then TB.takeOut() end

    CreateThread(watch)
end)

function TB.openDesk(placeId)
    if out then return end

    TriggerServerEvent("gg_casino:tablet:desk", placeId)
end

RegisterNUICallback("tablet_casino_act", function(data, cb)
    if not out then return cb(refused("tablet_put_away")) end

    nextSeq = nextSeq + 1

    local seq = nextSeq

    waitingFor[seq] = cb

    TriggerServerEvent("gg_casino:tablet:act", seq, type(data) == "table" and data.action or nil, type(data) == "table" and data.args or nil)

    SetTimeout(TIMEOUT_MS, function()
        local late = waitingFor[seq]

        if not late then return end

        waitingFor[seq] = nil

        late(refused("phone_err_timeout"))
    end)
end)

RegisterNetEvent("gg_casino:tablet:reply", function(seq, reply)
    local cb = waitingFor[seq]

    if not cb then return end

    waitingFor[seq] = nil

    cb(reply)
end)

RegisterNUICallback("tablet_casino_close", function(_, cb)
    cb({ ok = true })
    close()
end)

local function push(action, data)
    if out then SendNUIMessage({ action = "tablet:push", data = { action = action, data = data } }) end
end

RegisterNetEvent("gg_casino:tablet:push", push)
RegisterNetEvent("gg_casino:phone:push", push)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not out then return end

    out = false

    SetNuiFocus(false, false)
    TB.putAway()
end)
