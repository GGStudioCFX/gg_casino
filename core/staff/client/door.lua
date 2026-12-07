casino = casino or {}

casino.staff = casino.staff or {}
casino.counter = casino.counter or {}

local BN = casino.bouncer
local P = casino.places
local ST = casino.staff

local VOICE = BN.VOICE
local STOCK = BN.STOCK
local ASK_EVERY = 30000
local SAY_EVERY = 4000

local doors = {}
local passes = {}
local asking = {}
local watch = nil

local function loadDict(dict)
    RequestAnimDict(dict)

    local waited = 0

    while not HasAnimDictLoaded(dict) and waited < 3000 do
        Wait(20)
        waited = waited + 20
    end

    return HasAnimDictLoaded(dict)
end

local function stand(state)
    local ped = state.ped

    if not ped or not DoesEntityExist(ped) or not HasAnimDictLoaded(BN.CLIPS.dict) then return end

    TaskPlayAnim(ped, BN.CLIPS.dict, BN.CLIPS.stand, 2.0, -2.0, -1, 1, 0.0, false, false, false)
end

local function localOf(place, at)
    local right, forward = P.frame(place)
    local dx, dy = at.x - place.x, at.y - place.y

    return dx * right.x + dy * right.y, dx * forward.x + dy * forward.y
end

local CT = casino.counter
local KEY = "casino_bans"

local can = false

local function leftOf(seconds)
    seconds = math.floor(tonumber(seconds) or 0)

    if seconds <= 0 then return lang:get("ban_left_forever") end
    if seconds >= 86400 then return lang:get("ban_left_days", math.ceil(seconds / 86400)) end
    if seconds >= 3600 then return lang:get("ban_left_hours", math.ceil(seconds / 3600)) end

    return lang:get("ban_left_minutes", math.max(1, math.ceil(seconds / 60)))
end

local function viewOf(answer)
    local tabs = {}
    local who = answer.target

    if who then
        local rows = {}

        if not who.barred then
            for _, minutes in ipairs(answer.durations or {}) do
                local label = lang:get(("ban_for_%d"):format(minutes))

                rows[#rows + 1] = {
                    id = ("m%d"):format(minutes), icon = minutes == 0 and "ban" or "clock", title = label,
                    go = { icon = "ban", label = lang:get("ban_go", who.name), total = label },
                }
            end
        end

        tabs[#tabs + 1] = { id = "bar", label = lang:get("ban_tab_bar"), icon = "ban", rows = rows, note = who.barred and lang:get("ban_already", who.name) or nil }
    end

    local barred = {}

    for _, entry in ipairs(answer.barred or {}) do
        local name = entry.name ~= "" and entry.name or "?"

        barred[#barred + 1] = {
            id = ("b%d"):format(entry.id), icon = "ban", title = name, price = leftOf(entry.left),
            sub = entry.by ~= "" and lang:get("ban_by", entry.by) or nil,
            go = { icon = "door", label = lang:get("ban_lift_go", name), total = "" },
        }
    end

    tabs[#tabs + 1] = { id = "list", label = lang:get("ban_tab_list", #barred), icon = "door", rows = barred, note = lang:get("ban_none") }

    return {
        key = KEY, icon = "ban", title = lang:get("ban_title", answer.casino or ""),
        money = who and { { id = "who", icon = "user", label = lang:get("ban_player"), value = who.name } } or {},
        tabs = tabs,
    }
end

local function openPanel(target)
    if CT.is() then return end

    local ok, answer = pcall(gg.rpc.call, "bans:panel", target)

    if not ok or type(answer) ~= "table" then return end
    if not answer.ok then return gg.display.notify({ msg = answer.why or "", status = "error" }) end

    local from = GetEntityCoords(PlayerPedId())
    local working = false

    CT.open(viewOf(answer), {
        act = function(data)
            if working then return end

            local tab, row = tostring(data.tab or ""), tostring(data.row or "")

            working = true

            CreateThread(function()
                local reply

                if tab == "bar" and target then
                    reply = gg.rpc.call("bans:add", target, tonumber(row:match("^m(%d+)$")))
                elseif tab == "list" then
                    reply = gg.rpc.call("bans:lift", tonumber(row:match("^b(%d+)$")), target)
                end

                working = false

                if type(reply) ~= "table" then return CT.result(KEY, false, lang:get("ban_failed")) end
                if not reply.ok then return CT.result(KEY, false, reply.why or "") end

                CT.view(viewOf(reply))
                CT.result(KEY, true, reply.text or "")
            end)
        end,
    })

    CreateThread(function()
        while CT.is(KEY) do
            Wait(500)

            if #(GetEntityCoords(PlayerPedId()) - from) > 8.0 then CT.close(KEY) end
        end
    end)
end

gg.target.addGlobalPlayer({
    options = {
        {
            name = "gg_casino_bar_player",
            label = lang:get("ban_target"),
            icon = "fa-solid fa-ban",
            distance = 3.0,
            canInteract = function() return can and not CT.is() end,
            onSelect = function(data)
                local entity = type(data) == "table" and data.entity or data
                local player = entity and NetworkGetPlayerIndexFromPed(entity)

                if player and player ~= -1 then openPanel(GetPlayerServerId(player)) end
            end,
        },
    },
})

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    pcall(gg.target.removeGlobalPlayer, { "gg_casino_bar_player" })

    if CT.is(KEY) then CT.close(KEY) end
end)

local function onAFloor()
    if next(doors) ~= nil then return true end

    local me = GetEntityCoords(PlayerPedId())

    for _, place in pairs(P.each()) do
        local dx, dy = place.x - me.x, place.y - me.y

        if dx * dx + dy * dy <= 150.0 * 150.0 then return true end
    end

    return false
end

local FLOOR_EVERY = 3000

local onFloor = false

RegisterNetEvent("gg_casino:bans:can", function(value)
    can = onFloor and value == true
end)

CreateThread(function()
    while true do
        local near = onAFloor()

        if near and not onFloor then
            local ok, answer = pcall(gg.rpc.call, "bans:can")

            if ok then
                onFloor = true
                can = answer == true
            end
        elseif not near and onFloor then
            onFloor, can = false, false

            TriggerServerEvent("gg_casino:bans:away")
        end

        Wait(FLOOR_EVERY)
    end
end)

local function spawnBouncer(place, state)
    local L = BN.layoutOf(place.model)
    local female = place.id % 4 == 3
    local at = place.alone and P.toWorld(place, 0.0, 0.0, 0.0) or P.toWorld(place, L.guard.x, L.guard.y, 0.0)
    local heading = (place.h or 0.0) + 180.0
    local row = place.alone and ST.casinoOf and ST.casinoOf(place)
    local moved = row and casino.bounds.doorman(row.id, at)

    if moved then at, heading = vector3(moved.x, moved.y, moved.z), moved.h end

    local ped = ST.spawn(place, { role = "security", female = female, at = at, heading = heading, stock = STOCK })

    if not ped then return end
    if state.gone then return DeletePed(ped) end

    SetAmbientVoiceName(ped, IsPedMale(ped) and VOICE.male or VOICE.female)
    FreezeEntityPosition(ped, true)

    state.ped = ped

    if loadDict(BN.CLIPS.dict) then stand(state) end
end

local function turnAway(state, why)
    local now = GetGameTimer()

    if now - (state.said or 0) < SAY_EVERY then return end

    state.said = now

    gg.display.notify({ msg = why or lang:get("bouncer_no"), status = "error" })

    local ped = state.ped

    if not ped or not DoesEntityExist(ped) then return end

    local clip = math.random(2) == 1 and BN.CLIPS.stop or BN.CLIPS.away

    local TS = casino.tableSound
    if TS then TS.speak(ped, "GENERIC_NO", "SPEECH_PARAMS_FORCE_NORMAL") end

    if not HasAnimDictLoaded(BN.CLIPS.dict) or GetAnimDuration(BN.CLIPS.dict, clip) <= 0.0 then return end

    TaskPlayAnim(ped, BN.CLIPS.dict, clip, 4.0, -2.0, -1, 0, 0.0, false, false, false)

    local length = math.floor(GetAnimDuration(BN.CLIPS.dict, clip) * 1000)

    SetTimeout(length, function()
        if not state.gone then stand(state) end
    end)
end

local function ask(place)
    if asking[place.id] then return end

    asking[place.id] = true

    CreateThread(function()
        local ok, answer = pcall(gg.rpc.call, "bouncer:pass", place.id)

        asking[place.id] = nil

        if ok and type(answer) == "table" then
            passes[place.id] = { ok = answer.ok ~= false, why = answer.why, at = GetGameTimer() }
        end
    end)
end

-- Every frame while a barred player is at a rope, every 400 ms near one, and further off once they could have run to
-- the nearest (RUN_SPEED), up to AWAY_MS; parked (no thread) while no rope is drawn here.
local RUN_SPEED = 7.0
local AWAY_MS = 1500

watch = P.loop("Bouncer doors", function()
    if not next(doors) then return nil end

    local close = false
    local ped = PlayerPedId()
    local me = GetEntityCoords(ped)
    local now = GetGameTimer()
    local nearest = math.huge

    for id, state in pairs(doors) do
        local place = state.place
        local L = BN.layoutOf(place.model)
        local mid = P.toWorld(place, (L.from + L.to) * 0.5, 0.0, 0.0)
        local far = #(me - mid)

        if far < nearest then nearest = far end

        if far <= BN.REACH then
            local pass = passes[id]

            if not pass or now - pass.at >= ASK_EVERY then ask(place) end

            local x, y = localOf(place, me)

            if y <= -BN.BAND then state.side = "out" elseif y >= BN.BAND then state.side = "in" end

            if pass and pass.ok == false and far <= BN.NEAR and not IsPedInAnyVehicle(ped, false) then
                close = true

                if state.side == "out" and y > -BN.BAND and x >= L.from and x <= L.to then
                    local back = P.toWorld(place, x, -BN.BAND - 0.35, 0.0)

                    SetEntityCoordsNoOffset(ped, back.x, back.y, me.z, false, false, false)
                    turnAway(state, pass.why)
                end
            end
        else
            state.side = nil
        end
    end

    if close then return 0 end
    if nearest <= BN.REACH then return 400 end

    return math.max(400, math.min(AWAY_MS, math.floor((nearest - BN.REACH) / RUN_SPEED * 1000.0)))
end)

RegisterNetEvent("gg_casino:door:forget", function()
    passes = {}
end)

local handler = {}

function handler.spawn(place)
    local model = place.model

    if model ~= BN.ROPE and model ~= BN.POST then model = BN.ROPE end

    if place.alone then
        local state = { place = place, alone = true }
        local ok, err = pcall(spawnBouncer, place, state)

        if not ok then gg.print.error(("Bouncer at place %d: %s"):format(place.id, tostring(err))) end

        return state
    end

    local state = { place = place, rope = P.object(model, P.toWorld(place, 0.0, 0.0, 0.0), place.h) }

    doors[place.id] = state
    watch.wake()

    local ok, err = pcall(spawnBouncer, place, state)

    if not ok then gg.print.error(("Bouncer at place %d: %s"):format(place.id, tostring(err))) end

    return state
end

function handler.changed(place, state)
    state.place = place
    passes[place.id] = nil
end

function handler.despawn(place, state)
    state.gone = true
    doors[place.id], passes[place.id] = nil, nil

    if state.ped and DoesEntityExist(state.ped) then
        gg.target.removeEntity(state.ped)
        DeletePed(state.ped)
    end

    if state.rope then P.delete(state.rope) end

    state.ped, state.rope = nil, nil
end

P.handlers.bouncer = handler
