casino = casino or {}

local P = casino.places

P.handlers = P.handlers or {}

P.eye = nil

function casino.here()
    return P.eye or GetEntityCoords(PlayerPedId())
end

-- Loops with work only near a casino, or only while something is going on, run through P.loop: fn returns the ms to
-- wait before it runs again, or nil when nothing is left to do. A loop that returned nil has no thread at all (nothing
-- in resmon) until it is woken: by its own wake() when its work comes back, or by P.wake() whenever a place is drawn
-- here (loops made with near = true). wake() is immediate: a parked loop starts, a sleeping one runs now (a fresh run
-- takes over and the old sleep ends without running fn), one inside fn runs again right after. P.wake() only starts
-- parked loops; a loop that is already going sees the new place on its next pass.
local loops = {}
local WAKE_SLACK = 20

local function run(l, gen)
    CreateThread(function()
        while l.gen == gen do
            l.again = false

            local ok, wait = pcall(l.fn)

            if l.gen ~= gen then return end

            if not ok then
                gg.print.error(("%s: %s"):format(l.name, tostring(wait)))
                wait = 1000
            end

            if l.again then wait = 0 end

            if not wait then
                l.running = false

                return
            end

            l.sleeping, l.wakeAt = true, GetGameTimer() + wait
            Wait(wait)

            -- A wake() during the sleep started a newer run: this one stops here.
            if l.gen ~= gen then return end

            l.sleeping = false
        end
    end)
end

local function start(l, now)
    if l.running then
        if not l.sleeping then
            l.again = true
        elseif now and l.wakeAt - GetGameTimer() > WAKE_SLACK then
            l.gen = l.gen + 1
            l.sleeping = false
            run(l, l.gen)
        end

        return
    end

    l.running, l.sleeping = true, false
    l.gen = (l.gen or 0) + 1
    run(l, l.gen)
end

function P.loop(name, fn, near)
    local l = { name = name, fn = fn, near = near == true }

    l.wake = function() start(l, true) end
    loops[#loops + 1] = l
    start(l, true)

    return l
end

function P.wake()
    for i = 1, #loops do
        if loops[i].near then start(loops[i], false) end
    end
end

P.listeners = P.listeners or {}

local function told(id)
    P.stamp = (P.stamp or 0) + 1

    for _, fn in ipairs(P.listeners) do
        local ok, err = pcall(fn, id)

        if not ok then gg.print.error(("Place listener: %s"):format(tostring(err))) end
    end
end

function P.listen(fn)
    P.listeners[#P.listeners + 1] = fn
end

local places = {}
local drawn = {}
local making = {}

function P.get(id)
    return places[tonumber(id)]
end

function P.each()
    return places
end

function P.drawn(id)
    return drawn[tonumber(id)]
end

function P.anyDrawn()
    return next(drawn) ~= nil
end

local ROOTS = { "table", "body", "cabinet", "stand", "prop", "base", "chair", "wheel" }

function P.roots(id)
    local state, list = drawn[tonumber(id)], {}

    if type(state) ~= "table" then return list end

    for _, field in ipairs(ROOTS) do
        local entity = state[field]

        if type(entity) == "number" and entity ~= 0 and DoesEntityExist(entity) and GetEntityType(entity) == 3 then
            list[#list + 1] = entity
        end
    end

    return list
end

function P.root(id)
    return P.roots(id)[1]
end

function P.load(model, timeout)
    local hash = type(model) == "number" and model or joaat(model)

    if not IsModelInCdimage(hash) then return nil end

    RequestModel(hash)

    local waited = 0

    while not HasModelLoaded(hash) and waited < (timeout or 5000) do
        if casino.hands then casino.hands.stay() end
        Wait(20)
        waited = waited + 20
    end

    return HasModelLoaded(hash) and hash or nil
end

local lods = {}

local function lodOf(hash)
    if not lods[hash] then
        local low, high = GetModelDimensions(hash)
        local size = #(high - low)

        lods[hash] = size < 0.6 and 35 or size < 1.6 and 60 or 120
    end

    return lods[hash]
end

local unknown = {}

function P.object(model, at, heading)
    local hash = P.load(P.real and P.real(model) or model)

    if not hash then
        if not unknown[model] then
            unknown[model] = true
            gg.print.warn(("Model %s is not in the game"):format(tostring(model)))
        end

        return nil
    end

    local object = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)

    SetEntityHeading(object, heading or 0.0)
    FreezeEntityPosition(object, true)
    SetEntityLodDist(object, lodOf(hash))
    SetModelAsNoLongerNeeded(hash)

    return object
end

function P.delete(entity)
    if entity and DoesEntityExist(entity) then
        SetEntityAsMissionEntity(entity, false, true)
        DeleteObject(entity)
    end
end

function P.frame(place)
    local h = math.rad(place.h or 0.0)
    local right = vector3(math.cos(h), math.sin(h), 0.0)
    local forward = vector3(-math.sin(h), math.cos(h), 0.0)

    return right, forward
end

function P.toWorld(place, x, y, z)
    local right, forward = P.frame(place)

    return vector3(place.x, place.y, place.z) + right * x + forward * y + vector3(0.0, 0.0, z or 0.0)
end

local failed = {}
local inFlight = 0

local function spawn(place)
    local handler = P.handlers[place.kind]

    if not handler or making[place.id] or drawn[place.id] then return end
    if failed[place.id] and GetGameTimer() < failed[place.id].at then return end

    making[place.id] = true
    inFlight = inFlight + 1

    CreateThread(function()
        local ok, state = pcall(handler.spawn, place)

        if ok and type(state) == "table" and P.dress then
            local dressed, err = pcall(P.dress, place, state)

            if not dressed then gg.print.error(("Place %d could not be dressed: %s"):format(place.id, tostring(err))) end
        end

        making[place.id] = nil
        inFlight = inFlight - 1

        if not ok then
            local n = (failed[place.id] and failed[place.id].n or 0) + 1

            failed[place.id] = { n = n, at = GetGameTimer() + math.min(60000, 750 * 2 ^ n) }
            gg.print.error(("Place %d (%s) could not be drawn: %s"):format(place.id, place.kind, tostring(state)))

            return
        end

        failed[place.id] = nil

        if places[place.id] ~= place then
            if state and P.undress then pcall(P.undress, state) end
            if state and handler.despawn then pcall(handler.despawn, place, state) end

            return
        end

        drawn[place.id] = state

        P.wake()
    end)
end

local function despawn(id)
    local state = drawn[id]

    drawn[id] = nil

    if not state then return end

    local place = state.place or places[id]
    local handler = place and P.handlers[place.kind]

    if P.undress then pcall(P.undress, state) end

    if handler and handler.despawn then
        local ok, err = pcall(handler.despawn, place, state)

        if not ok then gg.print.error(("Place %d could not be cleared: %s"):format(id, tostring(err))) end
    end
end

P.despawn = despawn

-- Walking into a casino draws its nearest pieces first, at most SPAWN_AT_ONCE being made at a time, so a floor of 150
-- machines comes in over a few frames each rather than all in the same ones (a hitch on a slow PC).
local SPAWN_AT_ONCE = 6
local SPAWN_GAP = 50

-- Far from every place the loop looks again once the player could have covered half the way to the nearest one at
-- FAR_SPEED (a fast car), never sooner than FAR_STEP or later than FAR_WAIT. A place added near the player is drawn
-- at once (set, below), not by this loop.
local FAR_WAIT = 3000
local FAR_STEP = 250
local FAR_SPEED = 70.0

CreateThread(function()
    local near2, far2 = P.NEAR * P.NEAR, P.FAR * P.FAR

    while true do
        local me = casino.here()
        local todo
        local closest = math.huge

        for id, place in pairs(places) do
            local dx, dy, dz = place.x - me.x, place.y - me.y, place.z - me.z
            local distance = dx * dx + dy * dy + dz * dz

            if distance < closest then closest = distance end

            if distance < near2 then
                if not drawn[id] and not making[id] then
                    todo = todo or {}
                    todo[#todo + 1] = { place = place, d = distance }
                end
            elseif distance > far2 and drawn[id] then
                despawn(id)
            end
        end

        if todo then
            if #todo > 1 then table.sort(todo, function(a, b) return a.d < b.d end) end

            for i = 1, #todo do
                while inFlight >= SPAWN_AT_ONCE do Wait(SPAWN_GAP) end

                if places[todo[i].place.id] == todo[i].place then spawn(todo[i].place) end
            end
        end

        if closest > near2 and not next(drawn) and not next(making) then
            local half = (math.sqrt(closest) - P.NEAR) * 0.5
            local step = math.max(FAR_STEP, math.min(FAR_WAIT, math.floor(half / FAR_SPEED * 1000.0)))
            local x, y, z = me.x, me.y, me.z
            local stamp = P.stamp

            for _ = 1, math.max(1, math.floor(FAR_WAIT / step)) do
                Wait(step)

                if P.stamp ~= stamp then break end

                local now = casino.here()
                local dx, dy, dz = now.x - x, now.y - y, now.z - z

                if dx * dx + dy * dy + dz * dz >= half * half then break end
            end
        else
            Wait(750)
        end
    end
end)

local function set(place)
    if type(place) ~= "table" or not place.id then return end

    local old = places[place.id]

    places[place.id] = place
    told(place.id)

    local state = drawn[place.id]

    if not state then return end

    local handler = P.handlers[place.kind]

    local same = old and old.x == place.x and old.y == place.y and old.z == place.z and old.h == place.h and old.model == place.model

    if same and handler and handler.changed then
        state.place = place

        local ok, err = pcall(handler.changed, place, state, old)

        if ok and P.dress then CreateThread(function() if drawn[place.id] == state then pcall(P.dress, place, state) end end) end

        if ok then return end

        gg.print.error(("Place %d did not take its change: %s"):format(place.id, tostring(err)))
    end

    despawn(place.id)
end

RegisterNetEvent("gg_casino:places:all", function(list)
    local seen = {}

    for _, place in ipairs(list or {}) do
        seen[place.id] = true
        set(place)
    end

    for id in pairs(places) do
        if not seen[id] then
            places[id] = nil
            despawn(id)
            told(id)
        end
    end
end)

-- A place put down or moved near this player is drawn now, not at the draw loop's next look (which can be FAR_WAIT
-- away when it was the only place near).
RegisterNetEvent("gg_casino:places:set", function(place)
    set(place)

    if type(place) ~= "table" or not place.id or places[place.id] ~= place or drawn[place.id] or making[place.id] then return end

    local me = casino.here()
    local dx, dy, dz = place.x - me.x, place.y - me.y, place.z - me.z

    if dx * dx + dy * dy + dz * dz < P.NEAR * P.NEAR then spawn(place) end
end)

RegisterNetEvent("gg_casino:places:gone", function(id)
    places[id] = nil
    despawn(id)
    told(id)
end)

local SWAP_WAIT = 3000

RegisterNetEvent("gg_casino:places:swap", function(place)
    if type(place) ~= "table" or not place.id then return end

    local id, state = place.id, drawn[place.id]

    if state and not state.place then state.place = places[id] end

    places[id] = place
    told(id)

    if not state then return end

    CreateThread(function()
        local hash = type(place.model) == "string" and joaat(place.model) or tonumber(place.model)

        if hash and IsModelInCdimage(hash) then
            RequestModel(hash)

            local stop = GetGameTimer() + SWAP_WAIT

            while not HasModelLoaded(hash) and GetGameTimer() < stop do Wait(0) end
        end

        if drawn[id] ~= state then return end

        state.swappedTo = place

        despawn(id)

        if places[id] == place then spawn(place) end
    end)
end)

CreateThread(function()
    while not NetworkIsPlayerActive(PlayerId()) do Wait(500) end

    TriggerServerEvent("gg_casino:places:want")
    TriggerServerEvent("gg_casino:chips:want")
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for id in pairs(drawn) do despawn(id) end
end)
