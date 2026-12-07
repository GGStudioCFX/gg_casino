casino = casino or {}

local TS = casino.tableSpin
local P = casino.places
local H = casino.hands
local Sound = casino.tableSound

local MODEL = "gg_cas_tablespin"
local RING = "gg_cas_tablespin_%s"
local TXD, TEXTURE = "gg_cas_tablespin", "gg_cas_tablespin_slot"
local RUNTIME = "gg_casino_tablespin"
local PAGE = { 1024, 256 }

local SOUNDS = "dlc_vw_casino_lucky_wheel_sounds"
local EASE = 2.6
local TICK_GAP = 45
local TICK_HOLD = 700
local GOLD = { 255, 190, 70 }

local live = {}
local progressive = 0

local header = { dui = nil, ready = false, queue = {}, made = 0 }
local paceLoop = nil

-- How fast the shared header page draws: its own speed while a table spins or celebrates, its idle twinkle speed
-- within HEADER_NEAR of a table in view, fewer frames farther and one a second when no table is in view (the page
-- used to draw 15 a second wherever the player was).
local HEADER_NEAR, HEADER_SEEN = 15.0, 2.5
local HEADER_BUSY_MS = 6500
local HEADER_PACE_MS = 500
local HEADER_FPS, HEADER_IDLE_FPS, HEADER_FAR_FPS, HEADER_HIDDEN_FPS = 30, 15, 5, 1

local function headerSend(message)
    if not header.dui then return end

    if not header.ready then
        header.queue[#header.queue + 1] = message

        return
    end

    SendDuiMessage(header.dui, json.encode(message))
end

local function headerUrl()
    local parts = {}

    if lang and lang.moneyFormat then
        local money = lang.moneyFormat()
        local query = { lang = lang.code or "en", mpre = money.pre, mgrp = money.group, mpost = money.post, mdec = money.dec }

        for key, value in pairs(query) do
            local text = tostring(value or ""):gsub("[^%w%-_%.~]", function(c) return ("%%%02X"):format(c:byte()) end)
            parts[#parts + 1] = ("%s=%s"):format(key, text)
        end

        table.sort(parts)
    end

    return ("nui://%s/web/stage/tablespin.html%s"):format(GetCurrentResourceName(), #parts > 0 and "?" .. table.concat(parts, "&") or "")
end

local function headerOpen()
    if header.dui then return end

    local url = headerUrl()
    local dui = CreateDui(url, PAGE[1], PAGE[2])

    header.dui, header.url, header.ready, header.queue, header.fps = dui, url, false, { { t = "state", progressive = progressive } }, nil

    P.load(MODEL)

    local waited = 0

    while header.dui == dui and not IsDuiAvailable(dui) and waited < 5000 do
        Wait(50)
        waited = waited + 50
    end

    if header.dui ~= dui then return end
    if not header.runtime then header.runtime = CreateRuntimeTxd(RUNTIME) end

    header.made = header.made + 1

    local name = ("header_%d"):format(header.made)

    CreateRuntimeTextureFromDuiHandle(header.runtime, name, GetDuiHandle(dui))
    AddReplaceTexture(TXD, TEXTURE, RUNTIME, name)
    header.replaced = true

    SetTimeout(400, function()
        if header.dui ~= dui then return end

        header.ready = true

        for _, message in ipairs(header.queue) do SendDuiMessage(dui, json.encode(message)) end

        header.queue = {}

        if paceLoop then paceLoop.wake() end
    end)
end

local function headerClose()
    if not header.dui then return end
    if header.replaced then RemoveReplaceTexture(TXD, TEXTURE) end

    DestroyDui(header.dui)
    header.dui, header.url, header.ready, header.queue, header.replaced, header.fps = nil, nil, false, {}, false, nil
end

local function headerPace()
    if not (header.dui and header.ready) then return end

    local fps = HEADER_HIDDEN_FPS

    if GetGameTimer() < (header.busyUntil or 0) then
        fps = HEADER_FPS
    else
        local here = P.eye or GetEntityCoords(PlayerPedId())

        for _, state in pairs(live) do
            if state.token then
                fps = HEADER_FPS

                break
            end

            local hub = state.hub

            if hub and (not IsSphereVisible or IsSphereVisible(hub.x, hub.y, hub.z, HEADER_SEEN)) then
                local f = #(here - hub) <= HEADER_NEAR and HEADER_IDLE_FPS or HEADER_FAR_FPS

                if f > fps then fps = f end
            end
        end
    end

    if fps ~= header.fps then
        header.fps = fps
        SendDuiMessage(header.dui, json.encode({ t = "rate", fps = fps }))
    end
end

paceLoop = P.loop("Table spin header", function()
    if not header.dui then return nil end

    headerPace()

    return HEADER_PACE_MS
end)

if settings and settings.generic and settings.generic.onChange then
    settings.generic.onChange(function()
        SetTimeout(0, function()
            if not header.dui or header.url == headerUrl() then return end

            headerClose()
            headerOpen()
        end)
    end)
end

local function hubOf(place)
    return P.toWorld(place, TS.HUB[1], TS.HUB[2], TS.HUB[3])
end

local function pose(state, ring, angle)
    state.angle[ring] = angle

    local disc = state.rings[ring]

    if not disc or not DoesEntityExist(disc) then return end

    local right, forward = P.frame(state.place)
    local a = math.rad(angle)

    H.pose(disc, state.hub, forward, vector3(0.0, 0.0, 1.0) * math.cos(a) - right * math.sin(a))
end

local function rest(state, last)
    for _, ring in ipairs(TS.ORDER) do
        pose(state, ring, last and TS.angleOf(ring, last[ring]) or 0.0)
    end
end

local function tickStop(state)
    if state.tickId then Sound.stop(state.tickId) end

    state.tickId, state.tickMark = nil, nil
end

local function tick(state, speed)
    if not Sound.on() then return tickStop(state) end

    if state.tickId then
        StopSound(state.tickId)
    else
        local id = GetSoundId()

        if not id or id == -1 then return end

        state.tickId = id
    end

    local id, at, mark = state.tickId, state.hub, {}

    state.tickMark = mark
    PlaySoundFromCoord(id, "Spin_Single_Ticks", at.x, at.y, at.z, SOUNDS, false, 20, false)
    SetVariableOnSound(id, "spinSpeed", speed)

    SetTimeout(TICK_HOLD, function()
        if state.tickMark == mark then tickStop(state) end
    end)
end

local function play(state, show, elapsed)
    local token = {}
    local startedAt = GetGameTimer() - elapsed
    local plan = {}

    state.token = token

    for _, ring in ipairs(TS.ORDER) do
        local window = TS.SHOW[ring]
        local target = TS.angleOf(ring, show[ring])
        local from = (state.angle[ring] or 0.0) % 360.0
        local to = target + 360.0 * math.ceil((from + TS.TURNS[ring] * 360.0 - target) / 360.0)

        plan[ring] = { from = from, to = to, step = 360.0 / #TS.RINGS[ring], window = window }
    end

    local lastTick = 0

    while state.token == token and live[state.place.id] == state do
        local t = GetGameTimer() - startedAt
        local spinning = false

        for _, ring in ipairs(TS.ORDER) do
            local p = plan[ring]

            if not p.done and t >= p.window.from then
                local span = p.window.to - p.window.from
                local u = math.min(1.0, (t - p.window.from) / span)

                if not p.started then
                    p.started = true

                    if u < 1.0 then
                        Sound.at("Spin_Start", state.hub, SOUNDS, 25)
                        headerSend({ t = "spin", ring = ring, ms = math.floor(span * (1.0 - u)), wedge = tonumber(show[ring]) })
                        headerPace()
                    end
                end

                local angle = p.from + (p.to - p.from) * (1.0 - (1.0 - u) ^ EASE)
                local edge = math.floor((angle + p.step * 0.5) / p.step)

                pose(state, ring, angle)

                if p.edge and edge ~= p.edge and GetGameTimer() - lastTick >= TICK_GAP then
                    lastTick = GetGameTimer()
                    tick(state, (1.0 - u) ^ 1.6)
                end

                p.edge = edge
                spinning = spinning or u < 1.0

                if u >= 1.0 then
                    p.done = true
                    pose(state, ring, p.to % 360.0)
                end
            end
        end

        if spinning then H.glow(state.hub, GOLD, 2.2, 3.0) end
        if t >= TS.SHOW.ends then break end

        Wait(0)
    end

    if state.token == token then
        state.token = nil
        headerSend({ t = "idle" })
        headerSend({ t = "state", progressive = progressive })
    end
end

local handler = {}

function handler.spawn(place)
    local base = P.object(MODEL, vector3(place.x, place.y, place.z), place.h)

    if not base then return nil end

    Sound.bank()

    local state = { place = place, base = base, rings = {}, angle = {}, hub = hubOf(place) }

    for _, ring in ipairs(TS.ORDER) do
        local disc = P.object(RING:format(ring), state.hub, place.h)

        if disc then SetEntityCollision(disc, false, false) end

        state.rings[ring] = disc
    end

    rest(state, nil)
    live[place.id] = state
    headerOpen()
    TriggerServerEvent("gg_casino:tablespin:want", place.id)

    return state
end

function handler.changed(place, state)
    state.hub = hubOf(place)
end

function handler.despawn(place, state)
    state.token = nil
    live[place.id] = nil
    tickStop(state)

    P.delete(state.base)

    for _, disc in pairs(state.rings) do P.delete(disc) end

    if not next(live) then headerClose() end
end

P.handlers.table_spin = handler

RegisterNetEvent("gg_casino:tablespin:spin", function(placeId, show)
    local place = P.get(placeId)

    if not place or type(show) ~= "table" then return end

    local elapsed = math.max(0, tonumber(show.elapsed) or 0)
    local hub = hubOf(place)

    local face = P.toWorld(place, TS.HUB[1], TS.HUB[2] - 1.0, TS.HUB[3]) - hub

    TriggerEvent("gg_casino:client:tablespin", tonumber(show.table), hub, TS.SHOW.ends - elapsed, face)

    local state = live[place.id]

    if not state then return end

    state.shown = show
    CreateThread(function() play(state, show, elapsed) end)
end)

RegisterNetEvent("gg_casino:tablespin:result", function(placeId, result)
    local state = live[tonumber(placeId)]

    if type(result) ~= "table" then return end

    progressive = math.floor(tonumber(result.progressive) or progressive)

    if not state then return end

    local inner, middle, outer = state.shown and state.shown.inner, state.shown and state.shown.middle, state.shown and state.shown.outer
    local amounts = {}

    for seat, amount in pairs(result.amounts or {}) do amounts[tostring(seat)] = amount end

    headerSend({
        t = "result",
        inner = inner and TS.RINGS.inner[inner].label or "",
        seat = middle and TS.RINGS.middle[middle].seat or 0,
        outer = outer and TS.RINGS.outer[outer].label or "",
        amounts = amounts,
    })

    header.busyUntil = GetGameTimer() + HEADER_BUSY_MS
    headerPace()

    Sound.at("Win", state.hub, SOUNDS, 25)
end)

RegisterNetEvent("gg_casino:tablespin:state", function(placeId, info)
    local state = live[tonumber(placeId)]

    if not state or type(info) ~= "table" then return end

    progressive = math.floor(tonumber(info.progressive) or progressive)

    if info.last then rest(state, info.last) end

    headerSend({ t = "state", progressive = progressive })

    if info.show then
        state.shown = info.show
        CreateThread(function() play(state, info.show, math.max(0, tonumber(info.show.elapsed) or 0)) end)
    end
end)

RegisterNetEvent("gg_casino:tablespin:meter", function(value)
    progressive = math.floor(tonumber(value) or progressive)

    if not next(live) then return end

    for _, state in pairs(live) do
        if state.token then return end
    end

    headerSend({ t = "state", progressive = progressive })
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() then headerClose() end
end)
