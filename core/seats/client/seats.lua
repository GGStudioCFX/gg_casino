casino = casino or {}

local P = casino.places
local H = casino.hands
local Scene = casino.scene
local Pile = casino.pile

local Seats = {}

casino.seats = Seats

local DICT = "anim_casino_b@amb@casino@games@shared@player@"
local ENTER = { left = "sit_enter_left", right = "sit_enter_right" }
local LEAVE = { left = "sit_exit_left", right = "sit_exit_right" }
local IDLE = { male = "idle_cardgames", female = "female_idle_cardgames_var_03" }

local WALK = 1.4
local RATE = 1.5
local OVER = 0.45
local OFF = 0.58
local MOVED_M = 6.0

local EYE_UP, EYE_BACK, LOOK_ON, FOV = 1.5, 0.25, 0.35, 52.0

local SLIDE = 0.32

local TS = casino.tableSound

local who = {}

casino.myChips = casino.myChips or 0

RegisterNetEvent("gg_casino:chips:balance", function(amount)
    casino.myChips = math.floor(tonumber(amount) or 0)
end)

RegisterNetEvent("gg_casino:seats:set", function(placeId, seats)
    local list = {}

    for seat, entry in pairs(type(seats) == "table" and seats or {}) do
        local n = tonumber(seat)

        if n and type(entry) == "table" then
            local held = nil

            if type(entry.held) == "table" then
                held = {}

                for _, kind in ipairs(entry.held) do
                    local units, count = tonumber(kind.units), tonumber(kind.count)

                    if units and count and units >= 1 and count >= 1 then held[#held + 1] = { units = math.floor(units), count = math.floor(count) } end
                end
            end

            list[n] = { by = tonumber(entry.by), chips = math.floor(tonumber(entry.chips) or 0), held = held, free = entry.free == true }
        end
    end

    who[placeId] = next(list) and list or nil

    TriggerEvent("gg_casino:client:seats", placeId)
end)

local NOBODY = {}

function Seats.who(placeId)
    return who[placeId] or NOBODY
end

local asked = nil

RegisterNetEvent("gg_casino:seats:taken", function(placeId, seat)
    if asked and asked.id == placeId then
        asked.answer = seat or false

        return
    end

    if not seat then TriggerEvent("gg_casino:client:unseated", placeId) end
end)

function Seats.claim(placeId, wanted)
    local place = casino.places and casino.places.get and casino.places.get(placeId)

    if open and open.canSit and open.canSit(place and place.kind or nil) == false then return nil end

    if casino.down and casino.down.now() then return nil end

    local mine = { id = placeId }

    asked = mine
    TriggerServerEvent("gg_casino:seats:take", placeId, wanted)

    local waited = 0

    while mine.answer == nil and waited < 5000 do
        Wait(50)
        waited = waited + 50
    end

    if asked == mine then asked = nil end

    if mine.answer == nil then TriggerServerEvent("gg_casino:seats:leave") end

    return mine.answer or nil
end

function Seats.release()
    TriggerServerEvent("gg_casino:seats:leave")
end

local sitting = nil

function Seats.busy()
    return sitting ~= nil
end

function Seats.at()
    return sitting and sitting.id or nil
end

local function alive(s)
    return function() return sitting == s and not s.abort end
end

local function wantedOf(state)
    local def = P.KINDS[state.place.kind]
    local me = GetEntityCoords(PlayerPedId())
    local taken = Seats.who(state.place.id)
    local list = {}

    for seat = 1, def.seats do
        local at = not taken[seat] and casino.tables.seat(state, seat)

        if at then list[#list + 1] = { seat = seat, d = #(at - me) } end
    end

    table.sort(list, function(a, b) return a.d < b.d end)
    for index, entry in ipairs(list) do list[index] = entry.seat end

    return list
end

local function work(s)
    local state = P.drawn(s.id)
    local spot = state and casino.tables.spot(state, s.seat) or s.pos
    local h = math.rad(s.facing)
    local forward = vector3(-math.sin(h), math.cos(h), 0.0)
    local eye = s.pos + vector3(0.0, 0.0, EYE_UP) - forward * EYE_BACK
    local aim = spot + forward * LOOK_ON

    H.view.open(eye, aim, FOV, 900)
    H.reset(0.5, 0.62)

    local held = nil

    while sitting == s and not s.abort do
        local input = H.input()

        if input.cancel or s.leave then break end

        local pile = casino.tables.pileOf(s.id, s.seat)

        if held and (not pile or not DoesEntityExist(Pile.top(held) or 0)) then held = nil end

        if not held then
            local parts = {}

            for _, tower in ipairs(pile and pile.towers or {}) do
                for _, part in ipairs(tower.props) do parts[#parts + 1] = { entity = part.entity, pad = 0.012, tower = tower } end
            end

            local over = H.under(input, parts)

            H.outline(over and Pile.top(over.tower) or nil)
            H.cursor(over and "grab" or nil)

            if over and input.pressed then
                held = over.tower
                TS.at("DLC_VW_CHIP_PICKUP", held.base)
            end
        else
            H.outline(Pile.top(held))
            H.cursor("hold")

            local origin, dir = H.rayFrom(input)
            local at = H.onPlane(origin, dir, held.base, vector3(0.0, 0.0, 1.0))

            if at then
                local off = vector3(at.x - spot.x, at.y - spot.y, 0.0)

                if #off > SLIDE then off = off * (SLIDE / #off) end

                local to = vector3(spot.x + off.x, spot.y + off.y, held.base.z)

                if state and casino.tables.fits(state, to) then Pile.move(held, to) end
            end

            if input.released then
                TS.chips(held.base, held)
                held = nil
            end
        end

        Wait(0)
    end

    H.outline(nil)
    H.cursor(nil)
end

local function run(s)
    local state = P.drawn(s.id)

    if not state or not state.table then return end

    s.seat = Seats.claim(s.id, wantedOf(state))

    if not s.seat or s.abort then return end

    s.claimed = true

    local at, rot, facing = casino.tables.seat(state, s.seat)

    if not at then return end

    s.pos, s.rot, s.facing = at, rot, facing

    if not Scene.load(DICT) then return end

    local me = GetEntityCoords(PlayerPedId())
    local left = #(Scene.startOf(DICT, ENTER.left, at, rot) - me)
    local right = #(Scene.startOf(DICT, ENTER.right, at, rot) - me)

    s.side = left <= right and "left" or "right"

    Scene.walkTo(DICT, ENTER[s.side], at, rot, alive(s), WALK)

    if not alive(s)() then return end

    local enter = Scene.play(at, rot, DICT, ENTER[s.side], { hold = true, mover = 2.0, rate = RATE })

    s.scene, s.settling = enter, true
    Scene.wait(enter, OVER, 6000, alive(s))

    if not alive(s)() then
        s.settling = nil

        return
    end

    CreateThread(function()
        Scene.wait(enter, 0.97, 6000, alive(s))

        s.settling = nil

        if alive(s)() and s.scene == enter then
            s.scene = Scene.play(at, rot, DICT, IsPedMale(PlayerPedId()) and IDLE.male or IDLE.female, { loop = true })
        end
    end)

    CreateThread(function()
        while alive(s)() do
            Wait(500)

            if alive(s)() and #(GetEntityCoords(PlayerPedId()) - s.pos) > MOVED_M then
                s.abort = true
            end
        end
    end)

    local game = Seats.games and Seats.games[s.place.kind]

    if game then game(s) else work(s) end
end

local function finish(s)
    H.outline(nil)
    H.cursor(nil)

    if s.cam and casino.seatView then casino.seatView.close(s, 900) else H.view.close(900) end

    s.settling = nil

    if s.scene and not s.abort then
        s.scene = Scene.play(s.pos, s.rot, DICT, LEAVE[s.side or "left"], { rate = RATE })
        Scene.wait(s.scene, OFF, 6000)
    end

    if s.scene then NetworkStopSynchronisedScene(s.scene) end
    if s.abort and not (casino.down and casino.down.now()) then ClearPedTasks(PlayerPedId()) end
    if s.claimed then Seats.release() end
    if sitting == s then sitting = nil end
end

function Seats.sit(placeId)
    if sitting then return end
    if casino.wheelSpin and casino.wheelSpin.busy() then return end

    local place = P.get(placeId)

    if not place or not P.drawn(placeId) then return end

    local s = { id = place.id, place = place }

    sitting = s

    CreateThread(function()
        local ok, err = pcall(run, s)

        if not ok then gg.print.error(("Seat: %s"):format(tostring(err))) end

        finish(s)
    end)
end

function Seats.stand(now)
    if not sitting then return end

    if now then sitting.abort = true else sitting.leave = true end
end

AddEventHandler("gg_casino:client:unseated", function(placeId)
    if sitting and sitting.id == placeId then
        sitting.claimed = false
        sitting.abort = true
    end
end)

CreateThread(function()
    while not NetworkIsPlayerActive(PlayerId()) do Wait(500) end

    TriggerServerEvent("gg_casino:seats:want")
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if sitting and sitting.scene then NetworkStopSynchronisedScene(sitting.scene) end
end)
