casino = casino or {}

local Scene = casino.scene

local D = {}

casino.down = D

local WATCH_MS = 500
local CACHE_MS = 250
local BROKEN_MS = 60000
local META_MS = 5000
local UP_WAIT_MS = 4000
local AGAIN_MS = 3000
local WAY_OUT = 2.5
local LAST_FREE = 4.0
local FREE_KEEP = 600000

local RING = { { 0.0, -1.1 }, { 0.0, -1.5 }, { -1.0, -0.5 }, { 1.0, -0.5 }, { -1.3, 0.2 }, { 1.3, 0.2 }, { 0.0, -2.0 } }

local CLEAR_R = 0.32
local MAP, OBJECTS, VEHICLES = 1, 16, 2

local AT = {
    { name = "seats", stop = function(m) m.stand(true) end },
    { name = "machinePlay", stop = function(m) m.stop(true) end },
    { name = "wheelSpin", stop = function(m) m.stop() end },
}

local broken = {}

local function try(name, fn, ...)
    local again = broken[name]

    if again and GetGameTimer() < again then return nil end

    local ok, result = pcall(fn, ...)

    if not ok then
        broken[name] = GetGameTimer() + BROKEN_MS

        return nil
    end

    return result
end

local function started(resource)
    return GetResourceState(resource) == "started"
end

local BAG_FLAGS = { "isDead", "dead", "isdead", "down", "laststand", "lastStand", "inLastStand", "isLastStand" }
local DEATH_STATE = "qbx_medical:deathState"

local function bagDown()
    local bag = LocalPlayer and LocalPlayer.state

    if not bag then return false end

    for _, key in ipairs(BAG_FLAGS) do
        if bag[key] == true then return true end
    end

    local death = tonumber(bag[DEATH_STATE])

    return death ~= nil and death > 1
end

local meta = nil
local metaAt = -META_MS

local function metaOf(data)
    return type(data) == "table" and type(data.metadata) == "table" and data.metadata or nil
end

RegisterNetEvent("QBCore:Player:SetPlayerData", function(data)
    meta = metaOf(data) or meta
    metaAt = GetGameTimer()
end)

RegisterNetEvent("QBCore:Client:OnPlayerUnload", function()
    meta = nil
end)

local function readMeta()
    if started("qbx_core") then
        return metaOf(exports.qbx_core:GetPlayerData())
    end

    if started("qb-core") then
        local core = exports["qb-core"]:GetCoreObject()

        return metaOf(core and core.Functions and core.Functions.GetPlayerData())
    end

    return nil
end

local function metaDown()
    local now = GetGameTimer()

    if now - metaAt >= META_MS then
        metaAt = now

        local fresh = try("player data", readMeta)

        if fresh then meta = fresh end
    end

    return meta ~= nil and (meta.isdead == true or meta.inlaststand == true)
end

local esxDead = false

AddEventHandler("esx:onPlayerDeath", function() esxDead = true end)
AddEventHandler("esx:onPlayerSpawn", function() esxDead = false end)
AddEventHandler("playerSpawned", function() esxDead = false end)
local EXPORTS = {
    { resource = "qbx_medical", name = "qbx_medical dead", read = function() return exports.qbx_medical:IsDead() end },
    { resource = "qbx_medical", name = "qbx_medical last stand", read = function() return exports.qbx_medical:IsLaststand() end },
    { resource = "wasabi_ambulance", name = "wasabi_ambulance", read = function() return exports.wasabi_ambulance:isPlayerDead() end },
}

local function check()
    if open and open.isDown then
        local said = try("open.isDown", open.isDown)

        if said == true or said == false then return said end
    end

    local ped = PlayerPedId()

    if IsEntityDead(ped) or IsPedDeadOrDying(ped, true) or IsPedFatallyInjured(ped) then return true end
    if try("state bag", bagDown) == true then return true end
    if metaDown() then return true end
    if esxDead then return true end

    for _, source in ipairs(EXPORTS) do
        if started(source.resource) and try(source.name, source.read) == true then return true end
    end

    return false
end

local answer, answeredAt = false, nil

function D.now()
    local now = GetGameTimer()

    if answeredAt and now - answeredAt < CACHE_MS then return answer end

    answeredAt = now

    local ok, down = pcall(check)

    answer = ok and down == true

    return answer
end

local function atAny()
    for _, entry in ipairs(AT) do
        local mod = casino[entry.name]

        if mod and mod.busy and mod.busy() then return true end
    end

    return false
end

D.atAny = atAny

local lastFree = nil

local function groundOf(at)
    local found, z = GetGroundZFor_3dCoord(at.x, at.y, at.z + 1.0, false)

    if found and math.abs(z - at.z) < 2.0 then return vector3(at.x, at.y, z) end

    return at
end

local function hitOf(handle)
    local status, hit = GetShapeTestResult(handle)
    local tries = 0

    while status == 1 and tries < 10 do
        Wait(0)
        tries = tries + 1
        status, hit = GetShapeTestResult(handle)
    end

    return hit == true or hit == 1
end

local function clearAt(spot, from)
    local ped = PlayerPedId()
    local capsule = StartShapeTestCapsule(spot.x, spot.y, spot.z + 0.4, spot.x, spot.y, spot.z + 1.6, CLEAR_R, MAP | OBJECTS | VEHICLES, ped, 7)

    if hitOf(capsule) then return false end

    local probe = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z + 0.6, spot.x, spot.y, spot.z + 0.9, MAP, ped, 7)
    local _, wall = GetShapeTestResult(probe)

    return not (wall == true or wall == 1)
end

local function flat(a, b)
    return #(vector2(a.x, a.y) - vector2(b.x, b.y))
end

function D.spotFor(me, heading)
    local list = {}
    local out = Scene and Scene.wayOut and Scene.wayOut()

    if out and flat(out.at, me) <= WAY_OUT then list[#list + 1] = out.at end
    if lastFree and GetGameTimer() - lastFree.time < FREE_KEEP and flat(lastFree.at, me) <= LAST_FREE then list[#list + 1] = lastFree.at end

    local h = math.rad(heading)
    local right, ahead = vector3(math.cos(h), math.sin(h), 0.0), vector3(-math.sin(h), math.cos(h), 0.0)

    for _, o in ipairs(RING) do list[#list + 1] = me + right * o[1] + ahead * o[2] end

    for _, at in ipairs(list) do
        local spot = groundOf(at)

        if clearAt(spot, me) then return spot end
    end

    return nil
end

local hitting = false
local hitAt = nil

function D.hit()
    local now = GetGameTimer()

    if hitting or (hitAt and now - hitAt < AGAIN_MS) then return end

    hitting, hitAt = true, now

    local ped = PlayerPedId()
    local me, heading = GetEntityCoords(ped), GetEntityHeading(ped)

    TriggerServerEvent("gg_casino:escape:down")

    if casino.escape then casino.escape.close() end

    for _, entry in ipairs(AT) do
        local mod = casino[entry.name]

        if mod and mod.busy and mod.busy() then pcall(entry.stop, mod) end
    end

    CreateThread(function()
        local started = GetGameTimer()

        while atAny() and GetGameTimer() - started < UP_WAIT_MS do Wait(50) end

        local ok, spot = pcall(D.spotFor, me, heading)

        if ok and spot then
            local p = PlayerPedId()

            SetEntityCoords(p, spot.x, spot.y, spot.z, false, false, false, false)
            SetEntityHeading(p, (heading + 180.0) % 360.0)
        end

        hitting = false
    end)
end

function D.busy()
    return hitting
end

-- Only a player at a seat can be knocked off one, and the last free spot is only used within LAST_FREE of the seat, so
-- away from every drawn casino piece this looks every AWAY_MS instead of WATCH_MS.
local AWAY_MS = 2000

CreateThread(function()
    while true do
        Wait(casino.places.anyDrawn() and WATCH_MS or AWAY_MS)

        if atAny() then
            if not hitting and D.now() then D.hit() end
        else
            local ped = PlayerPedId()

            if not IsPedInAnyVehicle(ped, false) and not IsPedRagdoll(ped) and not D.now() then
                lastFree = { at = GetEntityCoords(ped), time = GetGameTimer() }
            end
        end
    end
end)
