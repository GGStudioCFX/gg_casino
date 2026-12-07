casino = casino or {}

local P = casino.places

local CRATE = "ex_prop_crate_closed_bc"

local DRAW = 120.0
local KEEP = 150.0
local REACH = 2.5
local STAND = 0.6
local MOVED = 0.6
local REST_MS = 700
local GAP_MS = 1600
local ANSWER_MS = 8000

local WORK = { dict = "mini@repair", clip = "fixing_a_ped" }

local GRABS = {
    { dict = "anim@scripted@player@freemode@gen_grab@male@", clip = "med_rh", take = 0.55, length = 1.45 },
    { dict = "mp_common", clip = "givetake1_b", take = 0.45, length = 1.5 },
}

local pickup = nil
local crates = nil
local site = nil
local busy = false
local lastStart = 0

local function notify(key, status)
    gg.display.notify({ msg = lang:get(key), status = status or "error" })
end

local function loadAnim(dict)
    if HasAnimDictLoaded(dict) then return true end

    RequestAnimDict(dict)

    local stop = GetGameTimer() + 3000

    while not HasAnimDictLoaded(dict) and GetGameTimer() < stop do Wait(0) end

    return HasAnimDictLoaded(dict)
end

local function count()
    return pickup and pickup.count or 0
end

local function axes(heading)
    local r = math.rad(heading)

    return vector3(math.cos(r), math.sin(r), 0.0), vector3(-math.sin(r), math.cos(r), 0.0)
end

local function standOn(entity, x, y, floor, heading)
    local lo, hi = GetModelDimensions(GetEntityModel(entity))
    local right, forward = axes(heading)
    local cx, cy = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2
    local at = vector3(x, y, floor - lo.z) - right * cx - forward * cy

    SetEntityHeading(entity, heading)
    SetEntityCoordsNoOffset(entity, at.x, at.y, at.z, false, false, false)
end

local function groundAt(x, y, z)
    for _, from in ipairs({ z + 1.0, z + 3.0 }) do
        local found, ground = GetGroundZFor_3dCoord(x, y, from, false)

        if found and ground > z - 4.0 and ground < z + 2.0 then return ground end
    end

    return nil
end

local collect

local function target(entity)
    gg.target.addEntity(entity, {
        distance = REACH,
        options = {
            {
                name        = "gg_casino_pickup",
                label       = lang:get("owners_pickup_collect"),
                icon        = "fa-solid fa-box-open",
                canInteract = function() return not busy and count() > 0 end,
                onSelect    = function() CreateThread(collect) end,
            },
        },
    })
end

local function drop()
    if not site then return end

    if site.crate and DoesEntityExist(site.crate) then gg.target.removeEntity(site.crate, "gg_casino_pickup") end

    P.delete(site.crate)

    site = nil
end

local function arrange()
    if not site then return end

    local _, forward = axes(site.h)
    local lo, hi = GetModelDimensions(GetEntityModel(site.crate))
    local front = vector3(site.x, site.y, site.floor) + forward * ((hi.y - lo.y) / 2)

    standOn(site.crate, site.x, site.y, site.floor, site.h)

    site.front = front + vector3(0.0, 0.0, 0.9)
    site.stand = front + forward * STAND
end

local function build()
    local ground = groundAt(pickup.x, pickup.y, pickup.z)
    local crate = P.object(CRATE, vector3(pickup.x, pickup.y, pickup.z), pickup.h or 0.0)

    if not crate then return end

    site = {
        crate = crate, floor = ground or (pickup.z - 1.0), seated = ground ~= nil,
        x = pickup.x, y = pickup.y, z = pickup.z, h = pickup.h or 0.0,
    }

    target(crate)
    arrange()
end

local function movedFrom(at)
    return at.x ~= pickup.x or at.y ~= pickup.y or at.z ~= pickup.z or at.h ~= (pickup.h or 0.0)
end

RegisterNetEvent("gg_casino:owners:pickup", function(data)
    if type(data) ~= "table" then return end

    local x, y, z = tonumber(data.x), tonumber(data.y), tonumber(data.z)

    if not x or not y or not z then return end

    pickup = { x = x, y = y, z = z, h = tonumber(data.h) or 0.0, count = math.max(0, math.floor(tonumber(data.count) or 0)) }

    if site and not busy and movedFrom(site) then drop() end
    if crates then crates.wake() end
end)

-- The order crate pile: parked (no thread) until this player has a pickup spot; away from it the check sleeps by
-- driving time to DRAW (up to FAR_MS) instead of every second.
local FAR_SPEED, FAR_MS = 70.0, 3000

crates = P.loop("Owner order crates", function()
    if not pickup then return nil end

    local wait = 1000
    local at = GetEntityCoords(PlayerPedId())
    local away = #(vector2(at.x, at.y) - vector2(pickup.x, pickup.y))

    if site and not busy and movedFrom(site) then drop() end

    if not site and away <= DRAW then build() end

    if site and not site.seated then
        local ground = groundAt(site.x, site.y, site.z)

        if ground then
            site.floor, site.seated = ground, true
            arrange()
        end
    end

    if site and not busy and away > KEEP then drop() end

    if away < 40.0 then
        wait = 500
    elseif not site and away > DRAW then
        wait = math.max(1000, math.min(FAR_MS, math.floor((away - DRAW) / FAR_SPEED * 1000.0)))
    end

    return wait
end)

local function headingGap(a, b)
    return math.abs(((a - b + 180.0) % 360.0) - 180.0)
end

local function unable(ped)
    return PlayerPedId() ~= ped or IsEntityDead(ped) or IsPedDeadOrDying(ped, true) or IsPedRagdoll(ped) or IsPedInAnyVehicle(ped, false)
end

local function flat(a, b)
    return #(vector2(a.x, a.y) - vector2(b.x, b.y))
end

local function faceTowards(ped, target)
    local here = GetEntityCoords(ped)
    local heading = GetHeadingFromVector_2d(target.x - here.x, target.y - here.y)

    if headingGap(GetEntityHeading(ped), heading) > 8.0 then
        TaskAchieveHeading(ped, heading, 500)

        local deadline = GetGameTimer() + 700

        while GetGameTimer() < deadline and headingGap(GetEntityHeading(ped), heading) > 8.0 do Wait(0) end
    end

    SetEntityHeading(ped, heading)
end

local function walkUp(ped)
    local spot, face = site and site.stand, site and site.front

    if not spot or not face then return false end

    if flat(GetEntityCoords(ped), spot) > 0.3 then
        TaskGoStraightToCoord(ped, spot.x, spot.y, spot.z + 1.0, 1.0, 4000, GetHeadingFromVector_2d(face.x - spot.x, face.y - spot.y), 0.1)

        local deadline = GetGameTimer() + 4000

        while GetGameTimer() < deadline do
            Wait(0)

            if unable(ped) then return false end
            if flat(GetEntityCoords(ped), spot) <= 0.25 then break end
        end

        ClearPedTasks(ped)
    end

    faceTowards(ped, face)

    return not unable(ped)
end

local function underBar(ped, ms, label)
    local from, health = GetEntityCoords(ped), GetEntityHealth(ped)
    local result = nil

    CreateThread(function()
        result = gg.display.ProgressBar({ label = label, duration = ms }) == true
    end)

    while result == nil do
        Wait(0)

        if unable(ped) or GetEntityHealth(ped) < health or #(GetEntityCoords(ped) - from) > MOVED then
            if gg.display.progressActive() then gg.display.cancelProgress() end

            return false
        end

        if HasAnimDictLoaded(WORK.dict) and not IsEntityPlayingAnim(ped, WORK.dict, WORK.clip, 3) then
            TaskPlayAnim(ped, WORK.dict, WORK.clip, 4.0, -4.0, -1, 1, 0.0, false, false, false)
        end
    end

    return result == true
end

local function grabClip()
    for _, grab in ipairs(GRABS) do
        if DoesAnimDictExist(grab.dict) and loadAnim(grab.dict) then return grab end
    end
end

local function stopAnims(ped)
    if not ped or not DoesEntityExist(ped) then return end

    if IsEntityPlayingAnim(ped, WORK.dict, WORK.clip, 3) then StopAnimTask(ped, WORK.dict, WORK.clip, 2.0) end

    for _, grab in ipairs(GRABS) do
        if IsEntityPlayingAnim(ped, grab.dict, grab.clip, 3) then StopAnimTask(ped, grab.dict, grab.clip, 2.0) end
    end
end

local function barLabel(what)
    if what == "machine" then return lang:get("owners_pickup_bar_machine") end
    if what == "table" then return lang:get("owners_pickup_bar_table") end

    return lang:get("owners_pickup_bar")
end

local function collectOne(ped)
    local gap = lastStart + GAP_MS - GetGameTimer()

    if gap > 0 then Wait(gap) end

    lastStart = GetGameTimer()

    if unable(ped) then return "stopped" end

    local reply = gg.rpc.call("owners:pickup_start")

    if type(reply) == "table" and reply.why == "phone_err_slow" then
        Wait(500)

        if unable(ped) then return "stopped" end

        lastStart = GetGameTimer()
        reply = gg.rpc.call("owners:pickup_start")
    end

    if type(reply) ~= "table" or not reply.ok then return "done" end

    local ms = math.min(15000, math.max(500, math.floor(tonumber(reply.ms) or 3500)))

    if loadAnim(WORK.dict) and not IsEntityPlayingAnim(ped, WORK.dict, WORK.clip, 3) then
        TaskPlayAnim(ped, WORK.dict, WORK.clip, 4.0, -4.0, -1, 1, 0.0, false, false, false)
    end

    if not underBar(ped, ms, barLabel(reply.what)) then return "stopped" end

    local grab = grabClip()
    local reached = GetGameTimer()
    local answer = nil

    if IsEntityPlayingAnim(ped, WORK.dict, WORK.clip, 3) then StopAnimTask(ped, WORK.dict, WORK.clip, 1.5) end
    if grab then TaskPlayAnim(ped, grab.dict, grab.clip, 4.0, -4.0, -1, 0, 0.0, false, false, false) end

    local take = reached + math.floor((grab and grab.take or 0.3) * 1000)

    while GetGameTimer() < take and not unable(ped) do Wait(0) end

    CreateThread(function()
        answer = gg.rpc.call("owners:pickup_done") or { ok = false }
    end)

    local free = reached + math.floor((grab and grab.length or 1.0) * 1000)
    local deadline = GetGameTimer() + ANSWER_MS

    while (answer == nil or GetGameTimer() < free) and GetGameTimer() < deadline do
        if unable(ped) and answer ~= nil then break end

        Wait(0)
    end

    if answer == nil then
        TriggerServerEvent("gg_casino:owners:pickup_cancel")

        return "done"
    end

    if answer.ok ~= true then return "done" end

    return (tonumber(answer.left) or 0) > 0 and "next" or "done"
end

local function rest(ped, spot)
    local stop = GetGameTimer() + REST_MS

    while GetGameTimer() < stop do
        Wait(0)

        if unable(ped) or flat(GetEntityCoords(ped), spot) > MOVED then return false end
    end

    return true
end

local function collectAll()
    local ped = PlayerPedId()

    if unable(ped) or not site then return end

    if not walkUp(ped) then
        ClearPedTasks(ped)

        return
    end

    local spot = GetEntityCoords(ped)

    while true do
        local result = collectOne(ped)

        if result == "stopped" then TriggerServerEvent("gg_casino:owners:pickup_cancel") end

        if result == "next" and not rest(ped, spot) then result = "stopped" end

        if result == "stopped" then
            stopAnims(ped)

            if not IsEntityDead(ped) then notify("owners_pickup_stopped", "info") end

            return
        end

        if result ~= "next" then return end
    end
end

collect = function()
    if busy or count() < 1 or not site then return end

    busy = true

    local ok, err = pcall(collectAll)

    if not ok then
        gg.print.error(("Collecting an order: %s"):format(tostring(err)))
        TriggerServerEvent("gg_casino:owners:pickup_cancel")
    end

    stopAnims(PlayerPedId())

    busy = false
end

AddEventHandler("onResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end

    if busy then stopAnims(PlayerPedId()) end

    drop()
end)
