casino = casino or {}

casino.cardSqueeze = casino.cardSqueeze or {}
casino.cardProps = casino.cardProps or {}

local Squeeze = casino.cardSqueeze
local Spots = casino.cardSpots
local Props = casino.cardProps
local P = casino.places
local H = casino.hands

local UP = vector3(0.0, 0.0, 1.0)

local SEND_MS = 100
local TURNS = 0.85
local DRAW = 0.22
local OTHERS = 10.0
local EASE_MS = 120
local CORNER_R = 0.018

local TS = casino.tableSound

local function keyOf(cs)
    local squeeze = cs.board.squeeze

    return squeeze and squeeze.side .. ":2" or nil
end

local function cornerAt(cs, entry, corner)
    local cx, cy = Spots.corner(corner)
    local r = math.rad(entry.yaw)
    local x = entry.x + cx * math.cos(r) - cy * math.sin(r)
    local y = entry.y + cx * math.sin(r) + cy * math.cos(r)

    return P.toWorld(cs.place, x, y, entry.z)
end

local function follow(shown, want)
    local step = math.min(1.0, GetFrameTime() * 1000.0 / EASE_MS)

    return shown + (want - shown) * step
end

local function pose(cs, key, entry, corner, lift)
    local entity = Props.entity(cs, key)

    if not entity then return end

    if lift <= 0.001 then
        H.pose(entity, Props.flat(cs, entry))
    else
        H.pose(entity, Props.lifted(cs, entry, Spots.peel(corner, lift)))
    end
end

function Squeeze.watch(cs)
    local squeeze = cs.board.squeeze

    if not squeeze or cs.watching == squeeze then return end

    cs.watching = squeeze
    cs.peel, cs.myPeel, cs.grip, cs.sentPeel, cs.flipped = nil, nil, nil, nil, false

    CreateThread(function()
        local key = squeeze.side .. ":2"
        local shown = { corner = 1, lift = 0.0 }

        while cs.alive and cs.board.squeeze == squeeze do
            local entry = cs.board.cards[key]

            if entry and not cs.busy[key] then
                local mine = cs.me == squeeze.seat and cs.myPeel
                local told = mine or cs.peel
                local corner = told and told.corner or shown.corner
                local most = mine and 1.0 or OTHERS / Spots.PEEL_MAX
                local want = told and math.min(most, told.lift) or 0.0

                if corner ~= shown.corner then
                    shown.lift = follow(shown.lift, 0.0)

                    if shown.lift < 0.01 then shown.corner, shown.lift = corner, 0.0 end
                else
                    shown.lift = mine and want or follow(shown.lift, want)
                end

                cs.hold[key] = true
                pose(cs, key, entry, shown.corner, shown.lift)
            end

            Wait(0)
        end

        cs.hold[key] = nil
        cs.myPeel = nil

        if cs.watching == squeeze then cs.watching = nil end
    end)
end

function Squeeze.mine(cs, seat)
    local squeeze = cs.board.squeeze

    return squeeze ~= nil and squeeze.seat == seat and cs.board.cards[squeeze.side .. ":2"] ~= nil and not cs.flipped
end

function Squeeze.view(cs, s)
    local key = keyOf(cs)
    local entry = key and cs.board.cards[key]

    if not entry then return nil end

    local at = P.toWorld(cs.place, entry.x, entry.y, entry.z)
    local h = math.rad(s.facing)
    local forward = vector3(-math.sin(h), math.cos(h), 0.0)

    return at - forward * 0.18 + UP * 0.26, at + forward * 0.03, 38.0
end

local function send(cs, corner, lift, now)
    cs.sentPeel = { corner = corner, lift = lift, at = now }
    TriggerServerEvent("gg_casino:cards:peel", cs.id, corner, lift)
end

function Squeeze.work(cs, s, input)
    local key = keyOf(cs)
    local entry = key and cs.board.cards[key]

    if not entry then return end

    local now = GetGameTimer()
    local grip = cs.grip

    if not grip then
        local parts = {}

        for corner = 1, 4 do parts[corner] = { at = cornerAt(cs, entry, corner), radius = CORNER_R, corner = corner } end

        local over = H.under(input, parts)

        H.outline(nil)
        H.cursor(over and "grab" or nil)

        if over and input.pressed then
            cs.grip = { corner = over.corner, from = input.y }
            cs.myPeel = { corner = over.corner, lift = 0.0 }
            TS.front("DLC_VW_BET_HIGHLIGHT")
        elseif cs.myPeel and cs.myPeel.lift > 0.0 then
            cs.myPeel.lift = math.max(0.0, cs.myPeel.lift - GetFrameTime() * 4.0)

            if cs.myPeel.lift == 0.0 then send(cs, cs.myPeel.corner, 0.0, now) end
        end

        return
    end

    H.cursor("hold")

    local lift = math.max(0.0, math.min(1.0, (grip.from - input.y) / DRAW))

    cs.myPeel = { corner = grip.corner, lift = lift }

    local sent = cs.sentPeel

    if not sent or (now - sent.at >= SEND_MS and (sent.corner ~= grip.corner or math.abs(sent.lift - lift) > 0.01)) then
        send(cs, grip.corner, lift, now)
    end

    if input.released or not input.down then
        cs.grip = nil

        if lift >= TURNS then
            cs.flipped = true
            send(cs, grip.corner, lift, now)
            TriggerServerEvent("gg_casino:cards:flip", cs.id)
            TS.front("DLC_VW_BET_DOWN")
        end
    end
end

function Squeeze.turn(cs)
    if cs.flipped or not keyOf(cs) then return end

    local corner = (cs.grip and cs.grip.corner) or (cs.myPeel and cs.myPeel.corner) or 1

    cs.grip = nil
    cs.myPeel = { corner = corner, lift = 1.0 }
    cs.flipped = true
    send(cs, corner, 1.0, GetGameTimer())
    TriggerServerEvent("gg_casino:cards:flip", cs.id)
    TS.front("DLC_VW_BET_DOWN")
end

function Squeeze.letGo(cs)
    cs.grip = nil
end
