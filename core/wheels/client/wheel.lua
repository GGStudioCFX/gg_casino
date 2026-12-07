casino = casino or {}

local W = casino.wheel
local P = casino.places
local LK = casino.lucky

casino.wheels = casino.wheels or {}
casino.luckyWheel = casino.luckyWheel or {}

local C = casino.wheels
local LW = casino.luckyWheel

local live = {}

function C.state(placeId)
    return live[tonumber(placeId)]
end

local function shownOf(state)
    return state.preview or state.place.wheel
end

local function planOf()
    return { type = "lucky", size = "floor", base = LK.STAND:format(0) }
end

local function keyOf(plan)
    return table.concat({ plan.base, plan.lucky or "" }, "|")
end

local function prepare(state)
    local plan = planOf()

    plan.lucky = LW.keyOf(state)
    plan.A = W.anchorsOf(plan)

    return plan
end

function C.pose(state, angle)
    state.angle = angle

    local part = state.wheel

    if not part or not DoesEntityExist(part) then return end

    return LW.pose(state, angle)
end

local function spinOption(id, label)
    return {
        name     = "gg_casino_wheel_spin",
        label    = label,
        icon     = "fa-solid fa-dharmachakra",
        distance = 3.0,
        canInteract = function() return not casino.wheelSpin.busy() end,
        onSelect = function() casino.wheelSpin.start(id) end,
    }
end

local function untarget(state)
    for _, entity in ipairs(state.targeted or {}) do
        if DoesEntityExist(entity) then gg.target.removeEntity(entity) end
    end

    state.targeted = {}
end

local function target(state)
    untarget(state)

    local id = state.place.id
    local wheel = state.place.wheel
    local price = wheel and math.floor(tonumber(wheel.price) or 0) or 0
    local label = lang:get("wheel_target_spin")

    if price > 0 and wheel and (wheel.pay == "cash" or wheel.pay == "bank") and LK then
        label = lang:get("wheel_target_cost", label, LK.money(price))
    else
        label = price == 1 and lang:get("wheel_target_price_one", label)
            or price > 0 and lang:get("wheel_target_price", label, price) or lang:get("wheel_target_free", label)
    end

    local function full()
        local options = {
            spinOption(id, label),
            {
                name     = "gg_casino_wheel_odds",
                label    = lang:get("wheel_target_odds"),
                icon     = "fa-solid fa-list-ol",
                distance = 3.0,
                canInteract = function() return live[id] ~= nil and shownOf(live[id]) ~= nil end,
                onSelect = function() if live[id] then casino.luckyWheel.odds(shownOf(live[id])) end end,
            },
            {
                name     = "gg_casino_wheel_edit",
                label    = lang:get("wheel_target_edit"),
                icon     = "fa-solid fa-pen",
                distance = 3.0,
                canInteract = function() return casino.me and casino.me.staff == true and not state.place.biz end,
                onSelect = function() TriggerServerEvent("gg_casino:wheel:edit", id) end,
            },
        }

        local biz = casino.bizWheelsClient and casino.bizWheelsClient.options and casino.bizWheelsClient.options(state.place) or {}

        for _, option in ipairs(biz) do options[#options + 1] = option end

        return options
    end

    for _, entity in ipairs({ state.base, state.wheel }) do
        if entity and DoesEntityExist(entity) then
            gg.target.addEntity(entity, { distance = 3.0, options = full() })
            state.targeted[#state.targeted + 1] = entity
        end
    end
end

local function placeParts(state)
    untarget(state)
    C.pose(state, state.angle)
    target(state)
end

local function clearParts(state)
    untarget(state)

    for _, key in ipairs({ "ring", "lwPointer", "wheel", "base" }) do
        P.delete(state[key])
        state[key] = nil
    end
end

local function build(state)
    state.key = keyOf(state.plan)

    if not LW.build(state) then return false end

    placeParts(state)

    return true
end

local function rebuild(state)
    clearParts(state)

    state.plan = prepare(state)

    build(state)
end

local BANKS = { "DLC_VINEWOOD/CASINO_GENERAL", "DLC_VINEWOOD/CASINO_SLOT_MACHINES_01" }
local BANK_WAIT_MS = 3000

local bankReady = nil

local function bank()
    if bankReady ~= nil then return bankReady end

    bankReady = false

    CreateThread(function()
        local waiting = { table.unpack(BANKS) }
        local giveUp = GetGameTimer() + BANK_WAIT_MS

        while #waiting > 0 and GetGameTimer() < giveUp do
            for i = #waiting, 1, -1 do
                if RequestScriptAudioBank(waiting[i], false) then table.remove(waiting, i) end
            end

            if #waiting > 0 then Wait(50) end
        end

        bankReady = true
    end)

    return false
end

local function stopSpinSound(state)
    LW.tickStop(state)
end

local landed

local function step(state, now, dt)
    local spin = state.spin
    local busy = false
    local speed = 0.0

    if spin then
        local elapsed = now - spin.start

        speed = W.speedAt(spin, elapsed)
        C.pose(state, W.angleAt(spin, elapsed))

        if state.whirr and bankReady then
            if not state.started then
                state.started = true
                LW.spinStart(state, elapsed)
            end

            LW.tick(state, state.angle, speed)
        end

        if elapsed >= spin.ms then
            state.spin = nil
            state.whirr, state.started = nil, nil
            C.pose(state, spin.to % 360.0)

            local result = state.landing

            state.landing = nil

            if result then landed(state.place.id, result) end
        end

        busy = true
    elseif state.nudge then
        C.pose(state, state.rest + state.nudge)
        busy = true
    end

    if LW.swing(state, dt) then busy = true end

    return busy
end

local running = false

local function run()
    if running then return end

    running = true

    CreateThread(function()
        local last = GetGameTimer()

        while true do
            local now = GetGameTimer()
            local dt = math.min(0.05, (now - last) / 1000.0)
            local busy = false

            last = now

            for _, state in pairs(live) do
                if step(state, now, dt) then busy = true end
            end

            if not busy then break end

            Wait(0)
        end

        running = false
    end)
end

C.run = run

function C.spin(placeId, spin, elapsed)
    local state = live[tonumber(placeId)]

    if not state then return end

    bank()

    local id = state.place.id
    local near = #(casino.here() - state.centre)
    local now = GetGameTimer()
    local grab = type(spin.grab) == "table" and tonumber(spin.grab.ms) and tonumber(spin.grab.deg) and spin.grab or nil
    local from = tonumber(spin.from) or state.rest or state.angle

    elapsed = math.max(0, math.floor(tonumber(elapsed) or 0))

    state.nudge, state.rest = nil, nil
    state.spin = { from = from, to = spin.to, ms = spin.ms, grab = grab, start = now - elapsed, heard = now, by = spin.by }

    stopSpinSound(state)

    state.whirr = near < 40.0 or nil
    state.started, state.tickAngle = nil, nil

    if type(spin.boost) == "table" then LW.boost(state, spin.boost) end

    if LW.face and LW.face.spin then LW.face.spin(id, spin, elapsed) end

    run()
end

function C.left(placeId)
    local state = live[tonumber(placeId)]
    local spin = state and state.spin

    if not spin then return nil end

    return math.max(0, spin.ms - (GetGameTimer() - spin.start))
end

function C.nudge(placeId, nudge)
    local state = live[tonumber(placeId)]

    if not state or state.spin then return end

    if nudge then
        state.rest = state.rest or state.angle
        state.nudge = nudge
    else
        if state.rest then C.pose(state, state.rest) end

        state.rest, state.nudge = nil, nil
    end

    run()
end

function C.plan(placeId)
    local state = live[tonumber(placeId)]

    if not state or not state.plan then return nil end

    return state.plan, state.plan.A
end

landed = function(placeId, result)
    local state = live[tonumber(placeId)]

    if type(result) == "table" and LW.landed then LW.landed(state, placeId, result) end

    TriggerEvent("gg_casino:client:wheelLanded", placeId, result)
end

local function showLanded(placeId, result)
    local state = live[tonumber(placeId)]

    if state and state.spin and type(result) == "table" then
        state.landing = result

        SetTimeout(W.HAND_WAIT_MS + 2000, function()
            if state.landing ~= result then return end

            state.landing = nil
            landed(placeId, result)
        end)

        return
    end

    landed(placeId, result)
end

RegisterNetEvent("gg_casino:wheel:landed", showLanded)

local JOIN_WAIT = 5000
local JOIN_KEEP = 20000

local bags = {}
local ownSpun, ownLanded = nil, nil

local function bagOf(by, sid)
    local value = bags[tonumber(by)]

    if type(value) == "table" and value.sid == sid then return value end

    local ok, read = pcall(function() return Player(tonumber(by)).state[W.SPIN_BAG] end)
    if ok and type(read) == "table" and read.sid == sid and type(read.spin) == "table" then return read end

    return nil
end

local function standAt(state, angle)
    C.pose(state, angle % 360.0)

    run()
end

local function take(state, value, elapsed)
    local id = state.place.id

    if state.sid ~= value.sid then
        state.sid = value.sid

        if value.landed then
            state.spin, state.whirr = nil, nil
            stopSpinSound(state)
            standAt(state, tonumber(value.spin.to) or state.angle)
        else
            C.spin(id, value.spin, elapsed)
        end
    end

    if value.landed and state.landedSid ~= value.sid then
        state.landedSid = value.sid
        showLanded(id, value.landed)
    end
end

local function join(state, answer)
    if state.joined then return end

    state.joined = true

    local now = GetGameTimer()
    local early = state.stash

    state.stash = nil
    answer = type(answer) == "table" and answer or {}

    if answer.held then state.held = true end
    if tonumber(answer.angle) and not state.spin and not state.nudge and math.abs(tonumber(answer.angle) - state.angle) > 0.01 then standAt(state, tonumber(answer.angle)) end

    if answer.sid then
        local value = early and early.value.sid == answer.sid and early.value or bagOf(answer.by, answer.sid)

        if value then
            take(state, value, tonumber(answer.elapsed) or 0)
        else
            state.pend = { sid = answer.sid, elapsed = tonumber(answer.elapsed) or 0, at = now }
        end
    end

    if early and early.value.sid ~= answer.sid then take(state, early.value, now - early.at) end
end

RegisterNetEvent("gg_casino:wheel:join", function(placeId, answer)
    local state = live[tonumber(placeId)]

    if state then join(state, answer) end
end)

AddStateBagChangeHandler(W.SPIN_BAG, nil, function(bagName, _, value)
    local by = tonumber(tostring(bagName):match("^player:(%d+)$"))

    if not by then return end
    if type(value) ~= "table" or type(value.spin) ~= "table" then value = nil end

    bags[by] = value

    if not value then return end

    local now = GetGameTimer()
    local mine = by == GetPlayerServerId(PlayerId())
    local state = live[tonumber(value.id)]

    if state and not state.joined then
        local held = state.stash

        state.stash = { value = value, at = held and held.value.sid == value.sid and held.at or now }

        if not state.waiting then
            state.waiting = true

            SetTimeout(JOIN_WAIT, function()
                if live[state.place.id] == state and not state.joined then join(state, nil) end
            end)
        end
    elseif state then
        local pend = state.pend
        local elapsed = 0

        state.pend = nil

        if pend and pend.sid == value.sid and now - pend.at < JOIN_KEEP then elapsed = pend.elapsed + (now - pend.at) end

        take(state, value, elapsed)
    end

    if mine and not value.landed and ownSpun ~= value.sid then
        ownSpun = value.sid
        TriggerEvent("gg_casino:client:wheelSpun", value.id, value.spin)
    elseif mine and value.landed and ownLanded ~= value.sid then
        ownLanded = value.sid

        if not state then landed(value.id, value.landed) end
    end
end)

RegisterNetEvent("gg_casino:wheel:ready", function(placeId)
    local state = live[tonumber(placeId)]

    if state then state.held = true end
end)

RegisterNetEvent("gg_casino:wheel:free", function(placeId)
    local state = live[tonumber(placeId)]

    if state then state.held = nil end
end)

local function refresh(state)
    local plan = prepare(state)

    if keyOf(plan) ~= state.key then
        rebuild(state)
    else
        state.plan = plan

        target(state)
    end
end

P.handlers.prize_wheel = {
    spawn = function(place)
        local state = {
            place = place,
            angle = tonumber(place.angle) or 0.0,
        }

        state.plan = prepare(state)

        LW.claim(state)
        state.plan = prepare(state)

        if not build(state) then
            clearParts(state)
            LW.release(state)

            return nil
        end

        live[place.id] = state

        bank()

        run()

        TriggerServerEvent("gg_casino:wheel:want", place.id)

        return state
    end,

    changed = function(place, state)
        state.place = place

        refresh(state)
    end,

    despawn = function(place, state)
        live[place.id] = nil

        stopSpinSound(state)

        if state.plan then LW.release(state) end

        clearParts(state)
    end,
}

function C.each()
    return live
end

function C.rebuild(placeId)
    local state = live[tonumber(placeId)]

    if not state then return end

    rebuild(state)
    run()
end

function C.ensureFace(placeId)
    local state = live[tonumber(placeId)]

    if not state or not shownOf(state) then return false end

    return LW.ensure(state)
end

function C.preview(placeId, wheel)
    local state = live[tonumber(placeId)]

    if not state then return end

    state.preview = wheel

    refresh(state)
end

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for _, state in pairs(live) do stopSpinSound(state) end
end)
