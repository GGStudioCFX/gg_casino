casino = casino or {}

local Scene = {}

casino.scene = Scene

function Scene.load(dict)
    RequestAnimDict(dict)

    local waited = 0

    while not HasAnimDictLoaded(dict) and waited < 5000 do
        Wait(20)
        waited = waited + 20
    end

    return HasAnimDictLoaded(dict)
end

function Scene.play(at, rot, dict, clip, opts)
    opts = opts or {}

    local scene = NetworkCreateSynchronisedScene(at.x, at.y, at.z, rot.x, rot.y, rot.z, 2, opts.hold == true, opts.loop == true, 1.0, 0.0, opts.rate or 1.0)

    NetworkAddPedToSynchronisedScene(PlayerPedId(), scene, dict, clip, opts.blendIn or 2.0, opts.blendOut or -1.5, 13, 16, opts.mover or 1000.0, 0)
    NetworkStartSynchronisedScene(scene)

    return scene
end

function Scene.here(scene, timeout)
    local waited = 0

    while waited < (timeout or 500) do
        local id = NetworkGetLocalSceneFromNetworkId(scene)

        if id ~= -1 then return id end

        Wait(0)
        waited = waited + 16
    end

    return nil
end

function Scene.wait(scene, upto, timeout, keep)
    local id = Scene.here(scene)

    if not id then return end

    local started = GetGameTimer()

    while GetGameTimer() - started < (timeout or 6000) and (not keep or keep()) do
        if not IsSynchronizedSceneRunning(id) or GetSynchronizedScenePhase(id) >= (upto or 0.98) then return end

        Wait(0)
    end
end

local wayOut = nil

function Scene.wayOut()
    return wayOut
end

function Scene.walkTo(dict, clip, at, rot, keep, speed)
    local ped = PlayerPedId()
    local spot = GetAnimInitialOffsetPosition(dict, clip, at.x, at.y, at.z, rot.x, rot.y, rot.z, 0.01, 2)
    local turn = GetAnimInitialOffsetRotation(dict, clip, at.x, at.y, at.z, rot.x, rot.y, rot.z, 0.01, 2)

    wayOut = { at = spot, heading = turn.z, time = GetGameTimer() }

    TaskGoStraightToCoord(ped, spot.x, spot.y, spot.z, speed or 1.0, 6000, turn.z, 0.05)

    local started = GetGameTimer()

    while GetGameTimer() - started < 6000 and (not keep or keep()) do
        local now = GetEntityCoords(ped)

        if #(vector2(now.x, now.y) - vector2(spot.x, spot.y)) < 0.35 then return true end

        Wait(50)
    end

    return false
end

function Scene.startOf(dict, clip, at, rot)
    return GetAnimInitialOffsetPosition(dict, clip, at.x, at.y, at.z, rot.x, rot.y, rot.z, 0.01, 2)
end
