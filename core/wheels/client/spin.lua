casino = casino or {}

local W = casino.wheel
local P = casino.places
local LK = casino.lucky

casino.luckyWheel = casino.luckyWheel or {}

local LW = casino.luckyWheel

local Spin = {}

casino.wheelSpin = Spin

local CLAIM_WAIT_MS = 5000
local SPUN_WAIT_MS = 4000
local LAND_SLACK_MS = 6000

local turn = nil

function Spin.busy()
    return turn ~= nil
end

local function me()
    return GetPlayerServerId(PlayerId())
end

local BACK = 177
local DICT_MS = 3000
local WALK_MS = 6000
local WALK_NEAR = 0.2
local FACE_MS = 600
local FACE_WAIT_MS = 500
local ENTER_MS = 4000
local LEAVE_MS = 4000
local ENTER_END = 0.95
local PULL_END = 0.97
local HAND_OFF_MS = 250
local REACT_BEAT_MS = 600
local STAYED_M = 1.5
local UPPER = 48

local CONTROLS = { 21, 22, 23, 24, 25, 30, 31, 32, 33, 34, 35, 36, 37, 44, 45, 140, 141, 142, 143, 257, 263, 264 }
local ARMS = { 24, 25, 37, 44, 45, 140, 141, 142, 143, 257, 263, 264 }

local function holdStill()
    for index = 1, #CONTROLS do DisableControlAction(0, CONTROLS[index], true) end
end

local function holdArms()
    for index = 1, #ARMS do DisableControlAction(0, ARMS[index], true) end
end

local function moving()
    return math.abs(GetDisabledControlNormal(0, 30)) > 0.25 or math.abs(GetDisabledControlNormal(0, 31)) > 0.25
        or IsDisabledControlJustPressed(0, 22)
end

local function canPlay(ped)
    return DoesEntityExist(ped) and IsPedHuman(ped) and not IsPedInAnyVehicle(ped, false) and not IsEntityDead(ped)
        and not IsPedFalling(ped) and not IsPedRagdoll(ped) and not IsPedSwimming(ped) and not LocalPlayer.state.ggTool
end

local function loadDict(dict)
    if HasAnimDictLoaded(dict) then return true end

    RequestAnimDict(dict)

    local till = GetGameTimer() + DICT_MS

    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > till then return false end

        Wait(0)
    end

    return true
end

local VIEW_HOLD_MS = 2600
local VIEW_EASE_MS = 900
local VIEW_LEFT_MS = 450
local FIRST_PERSON = 4
local VIEW_SETTLE = 3

local function firstPerson()
    return GetFollowPedCamViewMode() == FIRST_PERSON
end

local function viewOf()
    local rot = GetGameplayCamRot(2)

    return { heading = rot.z + 0.0, pitch = GetGameplayCamRelativePitch() + 0.0 }
end

local function takeView(t)
    if t.cam then return end

    local at, rot = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)

    t.cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", at.x, at.y, at.z, rot.x, rot.y, rot.z, GetFinalRenderedCamFov(), true, 2)
    t.camFirst = firstPerson()
    RenderScriptCams(true, false, 0, true, false)
end

local function turnBack(view)
    if not view then return end

    SetGameplayCamRelativeHeading((view.heading - GetEntityHeading(PlayerPedId()) + 540.0) % 360.0 - 180.0)
    SetGameplayCamRelativePitch(view.pitch, 1.0)
end

local function giveView(t, ms)
    local cam = t.cam

    if not cam then return end

    t.cam = nil

    local view, first = t.view, t.camFirst

    turnBack(view)
    RenderScriptCams(false, true, ms, true, false)

    CreateThread(function()
        local till, frames = GetGameTimer() + ms, 0

        while GetGameTimer() < till do
            frames = frames + 1

            if frames <= VIEW_SETTLE then turnBack(view) end
            if first then SetEntityLocallyInvisible(PlayerPedId()) end

            Wait(0)
        end

        DestroyCam(cam, false)
    end)
end

local function mark(sc)
    local stand = sc.stand
    local h = stand.heading + 0.0

    sc.foot = vector3(stand.x, stand.y, stand.z)
    sc.start = GetAnimInitialOffsetPosition(sc.dict, LK.CLIP.enter, stand.x, stand.y, stand.z, 0.0, 0.0, h, 0.0, 2)
    sc.heading = GetAnimInitialOffsetRotation(sc.dict, LK.CLIP.enter, stand.x, stand.y, stand.z, 0.0, 0.0, h, 0.0, 2).z

    return #(vector2(sc.start.x, sc.start.y) - vector2(stand.x, stand.y)) > 0.1
end

local function play(sc, clip, loop, blendIn)
    local a = sc.anchor
    local id = NetworkCreateSynchronisedScene(a.x, a.y, a.z, 0.0, 0.0, sc.stand.heading + 0.0, 2, not loop, loop == true, 1.0, 0.0, 1.0)

    NetworkAddPedToSynchronisedScene(PlayerPedId(), id, sc.dict, clip, blendIn or 4.0, -4.0, loop and 69 or 5, 0, 1000.0, 0)
    NetworkStartSynchronisedScene(id)

    sc.sync, sc.clip = id, clip
end

local function phase(sc)
    local id = sc.sync and NetworkGetLocalSceneFromNetworkId(sc.sync) or -1

    if id == -1 then return nil end
    if not IsSynchronizedSceneRunning(id) then return 1.0 end

    return GetSynchronizedScenePhase(id)
end

local function stopScene(sc)
    if not sc then return end
    if sc.sync then NetworkStopSynchronisedScene(sc.sync) end

    sc.sync, sc.clip = nil, nil
end

local function untilPhase(t, sc, upto, ms, free)
    local till = GetGameTimer() + ms

    while GetGameTimer() < till and turn == t and not t.abort do
        if free then
            holdArms()

            if moving() then
                stopScene(sc)

                return false
            end
        else
            holdStill()
        end

        local at = phase(sc)

        if at and at >= upto then return true end

        Wait(0)
    end

    return turn == t and not t.abort
end

local function walkUp(t, sc)
    local ped = PlayerPedId()
    local to = sc.start

    TaskGoStraightToCoord(ped, to.x, to.y, to.z, 1.0, WALK_MS, sc.heading, 0.05)

    local till = GetGameTimer() + WALK_MS

    while GetGameTimer() < till do
        Wait(0)
        holdStill()

        if turn ~= t or t.abort or IsControlJustPressed(0, BACK) then
            ClearPedTasks(ped)

            return false
        end

        local at = GetEntityCoords(ped)

        if #(vector2(at.x, at.y) - vector2(to.x, to.y)) < WALK_NEAR then break end
    end

    TaskAchieveHeading(ped, sc.heading, FACE_MS)

    local wait = GetGameTimer() + FACE_WAIT_MS

    while GetGameTimer() < wait do
        holdStill()
        Wait(0)
    end

    sc.anchor = vector3(sc.foot.x, sc.foot.y, GetEntityCoords(ped).z - (sc.start.z - sc.foot.z))
    sc.from = GetEntityCoords(ped)

    return turn == t and not t.abort
end

local function frame(t, sc)
    if sc.clip ~= LK.CLIP.pull or GetGameTimer() < (sc.handOff or math.huge) then return holdStill() end

    holdArms()

    if moving() or IsControlJustPressed(0, BACK) or (phase(sc) or 0.0) >= PULL_END then stopScene(sc) end
end

local function handOnRim(t)
    local ped = PlayerPedId()

    if not canPlay(ped) then
        return nil
    end

    local place = t.place
    local sc = {
        dict = IsPedMale(ped) and LK.ANIM.male or LK.ANIM.female,
        stand = { x = place.x, y = place.y, z = place.z, heading = place.h or 0.0 },
    }

    if not loadDict(sc.dict) then
        return nil
    end

    sc.loaded = true
    t.sc = sc
    sc.pressedAt = GetGameTimer()

    if not mark(sc) then
        return nil
    end

    if not walkUp(t, sc) then return false end

    play(sc, LK.CLIP.enter, false)
    sc.enterAt = GetGameTimer()

    if not untilPhase(t, sc, ENTER_END, ENTER_MS) then return false end

    play(sc, LK.CLIP.ready, true)
    sc.onRimAt = GetGameTimer()
    sc.ready = true

    local pullAt = GetGameTimer() + LK.AUTO_PULL_MS

    while GetGameTimer() < pullAt do
        holdStill()

        if turn ~= t or t.abort or IsControlJustPressed(0, BACK) then
            sc.ready = false

            return false
        end

        Wait(0)
    end

    return sc
end

local function pull(t, sc)
    sc.ready = false
    play(sc, LK.CLIP.pull, false, 8.0)
    sc.pulledAt = GetGameTimer()
    sc.handOff = sc.pulledAt + LK.GRAB_MS + HAND_OFF_MS
end

local function stepAway(t, sc)
    if not sc then return end

    if sc.clip and sc.anchor then
        sc.ready = false
        play(sc, LK.CLIP.leave, false)
        untilPhase(t, sc, 0.9, LEAVE_MS, true)
    end

    stopScene(sc)
end

local function cheer(t)
    local result = t.result or {}
    local kind = type(result.inner) == "table" and result.inner.kind or result.kind
    local list = LK.REACT[(result.failed or kind == "nothing") and "lose" or kind == "respin" and "again" or "win"]
    local pick = list and list[math.random(#list)]
    local ped = PlayerPedId()

    if not pick or not canPlay(ped) then return nil end

    local dict = IsPedMale(ped) and pick.dict or pick.female

    if not loadDict(dict) then return nil end

    TaskPlayAnim(ped, dict, pick.clip, 4.0, -4.0, pick.ms or -1, UPPER, 0.0, false, false, false)

    local ms = (pick.ms and pick.ms > 0) and pick.ms or math.floor((GetAnimDuration(dict, pick.clip) or 0) * 1000)

    RemoveAnimDict(dict)

    return ms > 0 and ms or nil
end

local function react(t, sc)
    if not sc or not sc.from then return end

    stopScene(sc)

    if moving() or #(GetEntityCoords(PlayerPedId()) - sc.from) > STAYED_M then return end

    takeView(t)

    local beat = GetGameTimer() + REACT_BEAT_MS

    while GetGameTimer() < beat and turn == t and not t.abort do
        if t.camFirst then SetEntityLocallyInvisible(PlayerPedId()) end

        if moving() then return giveView(t, VIEW_LEFT_MS) end

        Wait(0)
    end

    local till = GetGameTimer() + (cheer(t) or VIEW_HOLD_MS)
    local left = false

    while GetGameTimer() < till and turn == t and not t.abort do
        if t.camFirst then SetEntityLocallyInvisible(PlayerPedId()) end

        if moving() then
            left = true

            break
        end

        Wait(0)
    end

    giveView(t, left and VIEW_LEFT_MS or VIEW_EASE_MS)
end

local function claim(t)
    t.answered, t.claimed = false, false

    TriggerServerEvent("gg_casino:wheel:claim", t.id)

    local waited = 0

    while not t.answered and waited < CLAIM_WAIT_MS and not t.abort do
        Wait(50)
        waited = waited + 50
    end

    return t.claimed
end

RegisterNetEvent("gg_casino:wheel:claimed", function(placeId, ok, commit, deal)
    local t = turn

    if not t or t.id ~= placeId then return end

    t.answered, t.claimed, t.commit = true, ok == true, commit
    t.deal = type(deal) == "table" and deal or nil
end)

RegisterNetEvent("gg_casino:wheel:released", function(placeId)
    local t = turn

    if t and t.id == placeId and not t.spun then t.refused = true end
end)

AddEventHandler("gg_casino:client:wheelSpun", function(placeId, spin)
    local t = turn

    if not (t and t.id == placeId and type(spin) == "table" and spin.by == me()) then return end

    t.spun, t.ms, t.spin = true, spin.ms, spin

    local sc = t.sc

    if sc and sc.ready and sc.clip then pull(t, sc) end
end)

AddEventHandler("gg_casino:client:wheelLanded", function(placeId, result)
    local t = turn

    if t and t.id == placeId and type(result) == "table" and result.by == me() then t.result = result end
end)

local function waitFor(t, ms, done)
    local till = GetGameTimer() + ms

    while turn == t and not t.abort and not done() do
        if GetGameTimer() > till then return false end

        local sc = t.sc

        if sc and sc.clip then
            frame(t, sc)
            Wait(0)
        else
            Wait(50)
        end
    end

    return turn == t and not t.abort
end

local function runPress(t)
    local ped = PlayerPedId()

    if canPlay(ped) then
        t.warmed = IsPedMale(ped) and LK.ANIM.male or LK.ANIM.female
        RequestAnimDict(t.warmed)
    end

    if not claim(t) or t.abort then return end

    t.spun, t.result, t.refused = false, nil, false

    LW.say(t.id, nil)

    local sc = handOnRim(t)

    if sc == false or t.abort or turn ~= t then return stepAway(t, t.sc) end

    TriggerServerEvent("gg_casino:wheel:spin", t.id, "med")

    if not waitFor(t, SPUN_WAIT_MS, function() return t.spun or t.refused end) or not t.spun then return stepAway(t, t.sc) end

    if not waitFor(t, (tonumber(t.ms) or 10000) + LAND_SLACK_MS, function() return t.result ~= nil end) then return end

    if t.result.inner then waitFor(t, W.REVEAL_MS, function() return false end) end

    react(t, t.sc)
end

local function finish(t)
    t.done = true

    local sc = t.sc

    stopScene(sc)
    giveView(t, VIEW_LEFT_MS)

    if sc and sc.loaded then
        RemoveAnimDict(sc.dict)
    elseif t.warmed then
        RemoveAnimDict(t.warmed)
    end

    t.sc = nil

    LW.say(t.id, nil)

    if LW.clearPress then LW.clearPress() end

    TriggerServerEvent("gg_casino:wheel:release", t.id)

    if turn == t then turn = nil end
end

function Spin.start(placeId)
    if turn or (casino.down and casino.down.now()) then return end

    local place = P.get(placeId)

    if not place or place.kind ~= "prize_wheel" then return end

    if not casino.wheels.plan(place.id) then return end

    if not casino.wheels.ensureFace(place.id) then
        gg.display.notify({ msg = lang:get("wheel_no_face"), status = "error" })

        return
    end

    local t = { id = place.id, place = place, view = viewOf() }

    if LW.clearPress then LW.clearPress() end

    turn = t

    CreateThread(function()
        local ok, err = pcall(runPress, t)

        if not ok then gg.print.error(("Wheel turn: %s"):format(tostring(err))) end

        finish(t)
    end)
end

function Spin.stop()
    if turn then turn.abort = true end
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not turn then return end

    if turn.cam then
        RenderScriptCams(false, false, 0, true, false)
        DestroyCam(turn.cam, false)
    end

    if turn.sc and turn.sc.sync then NetworkStopSynchronisedScene(turn.sc.sync) end
end)
