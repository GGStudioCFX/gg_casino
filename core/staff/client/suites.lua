casino = casino or {}

casino.staff = casino.staff or {}

local SU = casino.suites
local BN = casino.bouncer
local ST = casino.staff

local me = GetPlayerServerId(PlayerId())
local holds = {}
local locks = {}
local guards = {}
local sides = {}
local up = false
local turning = false
local again = 0

local KEEP = { 1, 2, 199, 200, 245, 249 }

local function loadDict(dict)
    RequestAnimDict(dict)

    local waited = 0

    while not HasAnimDictLoaded(dict) and waited < 3000 do
        Wait(20)
        waited = waited + 20
    end

    return HasAnimDictLoaded(dict)
end

local function heldFor(key)
    return holds[key]
end

local function keptOut(key)
    local party = heldFor(key)

    return party ~= nil and party[me] ~= true
end

local function headingTo(from, to)
    return math.deg(math.atan(-(to.x - from.x), to.y - from.y)) % 360.0
end

local function turnTo(ped, heading, ms)
    local from = GetEntityHeading(ped)
    local diff = ((heading - from + 540.0) % 360.0) - 180.0
    local steps = math.max(1, math.floor(ms / 16))

    for i = 1, steps do
        if not DoesEntityExist(ped) then return end

        SetEntityHeading(ped, from + diff * i / steps)
        Wait(0)
    end
end

local function stand(g)
    if g.ped and DoesEntityExist(g.ped) and HasAnimDictLoaded(BN.CLIPS.dict) then
        TaskPlayAnim(g.ped, BN.CLIPS.dict, BN.CLIPS.stand, 2.0, -2.0, -1, 1, 0.0, false, false, false)
    end
end

local function spawnGuard(suite)
    local spot = suite.guard
    local place = { id = 900000 + suite.number, x = spot.at.x, y = spot.at.y, z = spot.at.z, h = spot.heading, casino = "belladonna" }
    local ped = ST.spawn(place, { role = "security", female = false, at = spot.at, heading = spot.heading, seed = suite.number, stock = BN.STOCK })

    if not ped then return nil end

    SetAmbientVoiceName(ped, BN.VOICE.male)
    SetEntityHeading(ped, spot.heading)
    FreezeEntityPosition(ped, true)

    local g = { ped = ped, heading = spot.heading }

    if loadDict(BN.CLIPS.dict) then stand(g) end

    return g
end

local function clearGuards()
    for _, g in pairs(guards) do
        if g.ped and DoesEntityExist(g.ped) then DeletePed(g.ped) end

        g.ped = nil
    end

    guards, sides, up = {}, {}, false
end

local function gesture(key, target)
    local g = guards[key]

    if not g or g.busy or not g.ped or not DoesEntityExist(g.ped) or not DoesEntityExist(target) then return end

    g.busy = true

    CreateThread(function()
        local ped = g.ped

        turnTo(ped, headingTo(GetEntityCoords(ped), GetEntityCoords(target)), 200)

        local TS = casino.tableSound
        if TS then TS.speak(ped, "GENERIC_NO", "SPEECH_PARAMS_FORCE_NORMAL") end

        local clip = math.random(2) == 1 and BN.CLIPS.stop or BN.CLIPS.away
        local length = HasAnimDictLoaded(BN.CLIPS.dict) and GetAnimDuration(BN.CLIPS.dict, clip) or 0.0

        if length > 0.0 then
            TaskPlayAnim(ped, BN.CLIPS.dict, clip, 4.0, -2.0, -1, 0, 0.0, false, false, false)
            Wait(math.floor(length * 1000))
        else
            Wait(1500)
        end

        if g.ped == ped and DoesEntityExist(ped) then
            turnTo(ped, g.heading, 300)
            stand(g)
        end

        g.busy = false
    end)
end

local away = GlobalState.gg_casino_away or {}

AddStateBagChangeHandler("gg_casino_away", "global", function(_, _, value)
    away = type(value) == "table" and value or {}
end)

CreateThread(function()
    while true do
        local s = not (type(away) == "table" and away[SU.BUILDING]) and SU.data() or nil
        local wait = 1500

        if s then
            local near = #(casino.here() - s.middle) <= SU.SPAWN

            if near and not up then
                up = true

                TriggerServerEvent("gg_casino:suites:want")
                TriggerServerEvent(SU.BUILDING .. ":suitesSync")

                RequestAnimDict(SU.SHOVED.dict)

                for _, suite in ipairs(s.suites) do
                    local ok, g = pcall(spawnGuard, suite)

                    if not ok then gg.print.error(("Suite %d guard: %s"):format(suite.number, tostring(g))) end

                    if ok and g then
                        if up and SU.data() == s then guards[suite.key] = g else DeletePed(g.ped) end
                    end
                end
            elseif not near and up then
                clearGuards()
            end

            wait = near and 500 or 1500
        elseif up then
            clearGuards()
        end

        Wait(wait)
    end
end)

local function inside(s, suite)
    local ped = PlayerPedId()
    local room = GetRoomKeyFromEntity(ped)

    if room ~= 0 then
        for _, name in ipairs(suite.rooms) do
            if joaat(name) == room then return true end
        end
    end

    local u, v, z = SU.plan(s, GetEntityCoords(ped))
    local d = suite.door

    return v < d.v and v > d.v - 3.0 and u >= d.u0 - 0.5 and u <= d.u1 + 0.5 and z >= d.z0 - 0.5 and z <= d.z1
end

RegisterNetEvent(SU.BUILDING .. ":suites", function(state)
    local now = type(state) == "table" and type(state.locks) == "table" and state.locks or {}
    local s = SU.data()

    if s then
        for _, suite in ipairs(s.suites) do
            local key = suite.key
            local was, is = tonumber(locks[key]), tonumber(now[key])

            if is ~= was then
                if is == me then
                    TriggerServerEvent("gg_casino:suites:lock", key, true)
                elseif was == me then
                    TriggerServerEvent("gg_casino:suites:lock", key, false)
                end

                if is and is ~= me and not was and inside(s, suite) then TriggerServerEvent("gg_casino:suites:inside", key) end
            end
        end
    end

    locks = now
end)

RegisterNetEvent("gg_casino:suites:holds", function(list)
    local out = {}

    for key, guests in pairs(type(list) == "table" and list or {}) do
        local party = {}

        for _, source in ipairs(type(guests) == "table" and guests or {}) do party[tonumber(source)] = true end

        out[tostring(key)] = party
    end

    holds = out
end)

RegisterNetEvent("gg_casino:suites:turned", function(key, source)
    source = tonumber(source)

    if not source or source == me then return end

    local player = GetPlayerFromServerId(source)
    local ped = player and player ~= -1 and GetPlayerPed(player) or 0

    if ped ~= 0 then gesture(tostring(key), ped) end
end)

local function free(ped)
    return DoesEntityExist(ped) and not IsEntityDead(ped) and not IsPedDeadOrDying(ped, true) and not IsPedInAnyVehicle(ped, true)
        and not IsPedRagdoll(ped) and not IsPedFalling(ped)
end

local function noControl()
    DisableAllControlActions(0)

    for _, control in ipairs(KEEP) do EnableControlAction(0, control, true) end
end

local function turnAway(s, suite)
    turning = true

    local ped = PlayerPedId()
    local started = GetGameTimer()
    local d = suite.door

    TriggerServerEvent("gg_casino:suites:turned", suite.key)

    local EJ = casino.eject

    if SU.TURN == "throw" and EJ and EJ.play and not EJ.busy() then
        local g = guards[suite.key]
        local land = SU.world(s, (d.u0 + d.u1) * 0.5, d.v + EJ.SUITE_OUT, d.z0)
        local name = lang:get("suite_name", suite.number)
        local zone = { key = "suite:belladonna:" .. suite.key, kind = "suite", name = name, casino = "belladonna", parts = {} }
        local ok = EJ.play(zone, {
            land = { x = land.x, y = land.y, z = land.z, h = SU.heading(s, 0.0) },
            hide = g and g.ped and { g.ped } or nil,
            card = { icon = "lock", kicker = lang:get("thrown_suite_kicker"), title = name, line = lang:get("thrown_held_line") },
        })

        if ok then
            turning = false
            again = GetGameTimer() + SU.AGAIN_MS

            return
        end
    end

    if started >= again then gg.display.notify({ msg = lang:get("suite_guard_no", suite.number), status = "error" }) end

    gesture(suite.key, ped)

    local function going()
        return ped == PlayerPedId() and free(ped) and GetGameTimer() - started < SU.MAX_MS
    end

    local function hold(ms, done)
        local stop = GetGameTimer() + ms

        while GetGameTimer() < stop and going() and not (done and done()) do
            noControl()
            Wait(0)
        end
    end

    local function outBy()
        local _, v = SU.plan(s, GetEntityCoords(ped))

        return v - d.v
    end

    local clip = SU.SHOVED

    if SU.TURN ~= "walk" and not HasAnimDictLoaded(clip.dict) then
        RequestAnimDict(clip.dict)
        hold(300, function() return HasAnimDictLoaded(clip.dict) end)
    end

    if SU.TURN ~= "walk" and HasAnimDictLoaded(clip.dict) and GetAnimDuration(clip.dict, clip.clip) > 0.0 then
        local want = SU.heading(s, 180.0)
        local from = GetEntityHeading(ped)
        local diff = ((want - from + 540.0) % 360.0) - 180.0

        for i = 1, 6 do
            if not going() then break end

            noControl()
            SetEntityHeading(ped, from + diff * i / 6)
            Wait(0)
        end

        if going() then
            TaskPlayAnim(ped, clip.dict, clip.clip, 8.0, -4.0, -1, 0, 0.0, false, false, false)
            hold(math.floor(GetAnimDuration(clip.dict, clip.clip) * 1000), function()
                return GetGameTimer() - started > 400 and not IsEntityPlayingAnim(ped, clip.dict, clip.clip, 3)
            end)
        end
    end

    if going() and outBy() < 0.9 then
        local u = SU.plan(s, GetEntityCoords(ped))
        local to = SU.world(s, math.max(d.u0 + 0.45, math.min(d.u1 - 0.45, u)), d.v + SU.OUT, d.z0)

        TaskGoStraightToCoord(ped, to.x, to.y, to.z, 1.0, 3000, SU.heading(s, 0.0), 0.25)
        hold(3200, function() return outBy() >= SU.OUT - 0.3 end)
    end

    if ped == PlayerPedId() and free(ped) then ClearPedTasks(ped) end

    turning = false
    again = GetGameTimer() + SU.AGAIN_MS
end

local IDLE_WAIT = 1500

CreateThread(function()
    while true do
        local EJ = casino.eject
        local held = turning or (EJ and EJ.busy and EJ.busy())
        local s = up and not held and SU.data() or nil
        -- No suites to keep anyone out of here: look again in IDLE_WAIT. During a turn-away or an eject throw it looks
        -- again in 500 ms as before, so a sprint straight back in is still caught.
        local wait = (s or held) and 500 or IDLE_WAIT

        if s then
            local ped = PlayerPedId()
            local p = GetEntityCoords(ped)

            for _, suite in ipairs(s.suites) do
                local key, d = suite.key, suite.door

                if #(p - suite.centre) > SU.WATCH then
                    sides[key] = nil
                else
                    local out = keptOut(key)
                    local u, v, z = SU.plan(s, p)

                    wait = math.min(wait, out and 0 or 150)

                    if z < d.z0 - 0.5 or z > d.z1 then
                        sides[key] = nil
                    elseif v >= d.v + SU.BAND then
                        sides[key] = "out"
                    elseif v < d.v then
                        local through = sides[key] == "out" and out and v > d.v - SU.DEPTH and u >= d.u0 - 0.25 and u <= d.u1 + 0.25

                        if through and free(ped) then
                            local ok, err = pcall(turnAway, s, suite)

                            if not ok then
                                turning = false
                                gg.print.error(("Suite %d turn-away: %s"):format(suite.number, tostring(err)))
                            end

                            break
                        elseif not through and v <= d.v - SU.BAND then
                            sides[key] = "in"
                        end
                    end
                end
            end
        end

        Wait(wait)
    end
end)

local function serverIdOf(entity)
    local player = entity and entity ~= 0 and NetworkGetPlayerIndexFromPed(entity)

    return player and player ~= -1 and GetPlayerServerId(player) or nil
end

local function canLetIn(key, entity)
    local party = heldFor(key)
    local s = party and party[me] and SU.data()
    local suite = s and s.byKey[key]
    local id = suite and serverIdOf(entity)

    return id ~= nil and not party[id] and #(GetEntityCoords(entity) - suite.centre) <= SU.LET_IN
end

local options, names = {}, {}

for key, n in pairs(SU.NUMBER) do
    local name = ("gg_casino_suite_let_in_%d"):format(n)

    names[#names + 1] = name
    options[#options + 1] = {
        name = name,
        label = lang:get("suite_let_in", n),
        icon = "fa-solid fa-door-open",
        distance = 3.0,
        canInteract = function(entity) return canLetIn(key, entity) end,
        onSelect = function(data)
            local id = serverIdOf(type(data) == "table" and data.entity or data)

            if id then TriggerServerEvent("gg_casino:suites:letIn", key, id) end
        end,
    }
end

gg.target.addGlobalPlayer({ options = options })

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    pcall(gg.target.removeGlobalPlayer, names)
    clearGuards()
end)
