casino = casino or {}

local P = casino.places
local H = casino.hands
local MS = casino.machines

local Piece = {}

casino.machinePiece = Piece

local NEAR, FAR = 14.0, 18.0
local BUDGET = 6
local NEAR_MS = 500
local FAR_MS = 1500
local RETRY_MS = 10000
local HOLD_MS = 2500
local HOME_MS = 900
local FLASH = { 255, 214, 150 }

local tracked = {}
local alive = {}
local loop = nil

local function Parts() return casino.machineParts end

local function pose(entity, frame, scale)
    if entity and DoesEntityExist(entity) then H.pose(entity, frame.o, frame.y, frame.z, scale) end
end

local function tall(entity, frame, k)
    if not entity or not DoesEntityExist(entity) then return end

    local y, z, o = frame.y, frame.z, frame.o

    SetEntityMatrix(entity, y.x, y.y, y.z, y.y * z.z - y.z * z.y, y.z * z.x - y.x * z.z, y.x * z.y - y.y * z.x, z.x * k, z.y * k, z.z * k, o.x, o.y, o.z)
end

local function moveTo(rec, to, ms, start)
    rec.pose = MS.piecePose(rec, start)
    rec.homeAt = nil
    rec.move = { from = rec.pose, to = to, start = start, ms = ms }
end

local MOTION = {}

function MOTION.duel(rec, at, shake, now)
    local def, part, parts = rec.def, rec.def.part, rec.parts or {}
    local act = rec.act
    local dep, sky, out, tip, flash, acting = MS.pieceDuel(act and act.kind, act and now - act.start)
    local arm = Parts().child(rec.frame, part.deputy.at, "y", dep * (part.deputy.aim + part.deputy.sky * sky))
    local outlaw = Parts().child(rec.frame, part.outlaw.at, "y", part.outlaw.tip * tip)

    tall(parts.lamps, Parts().child(rec.frame, part.lamps.at), math.max(at, 0.002))
    pose(parts.deputy, arm)
    pose(parts.outlaw, outlaw)
    pose(parts.outlawArm, Parts().child(outlaw, part.outlawArm.at, "y", part.outlawArm.aim * out))

    if flash > 0.0 then H.glow(Parts().child(arm, def.muzzle).o, FLASH, 1.6, 9.0 * flash) end
    if not acting then rec.act = nil end

    return Parts().child(rec.frame, def.mover + vector3(0.0, 0.0, def.dist * at + shake)), nil, acting
end

local function tick(rec, now)
    local def = rec.def

    if rec.homeAt and now >= rec.homeAt then moveTo(rec, 0.0, HOME_MS, now) end

    local at, moving = MS.piecePose(rec, now)
    local shake = 0.0

    if rec.kick then
        local going

        shake, going = MS.pieceShake(rec.kick, now)
        shake = shake * def.kick
        moving = moving or going

        if not going then rec.kick = nil end
    end

    local frame, scale, turning = MOTION[def.motion](rec, at, shake, now)

    pose(rec.mover, frame, scale)

    return moving or turning
end

local function clear(rec)
    alive[rec] = nil
    rec.wanted = false

    P.delete(rec.base)
    P.delete(rec.mover)

    for _, entity in pairs(rec.parts or {}) do P.delete(entity) end

    rec.base, rec.mover, rec.parts = nil, nil, nil
end

local function stand(rec, now)
    local s, def = rec.s, rec.def

    rec.loading = true

    CreateThread(function()
        local made, whole = {}, true

        for i, model in ipairs(rec.models) do
            local entity = whole and P.object(model, rec.frame.o, s.place.h)

            if entity then made[i] = entity else whole = false end
        end

        rec.loading = false

        if not whole or s.gone or not rec.wanted then
            for _, entity in pairs(made) do P.delete(entity) end

            if not whole then rec.retryAt = now + RETRY_MS end

            return
        end

        for _, entity in pairs(made) do SetEntityCollision(entity, false, false) end

        pose(made[1], rec.frame)

        rec.base, rec.mover, rec.parts = made[1], made[2], {}

        for i, part in ipairs(def.parts or {}) do rec.parts[part.key] = made[i + 2] end

        alive[rec] = true
        rec.busy = tick(rec, GetGameTimer()) or rec.homeAt ~= nil

        if rec.busy then loop.wake() end
    end)
end

local function sortNear(now)
    local here = casino.here()
    local list, closest = {}, math.huge

    for s, rec in pairs(tracked) do
        local dx, dy, dz = s.place.x - here.x, s.place.y - here.y, s.place.z - here.z
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)

        list[#list + 1] = { key = s.place.id, d = d, alive = rec.base ~= nil or rec.loading == true, rec = rec }
        closest = math.min(closest, d)
    end

    local keep = MS.pieceNear(list, BUDGET, NEAR, FAR)

    for _, entry in ipairs(list) do
        entry.rec.wanted = keep[entry.key] == true

        if entry.rec.base and not entry.rec.wanted then clear(entry.rec) end
    end

    for _, entry in ipairs(list) do
        if entry.rec.wanted and not entry.alive and now >= (entry.rec.retryAt or 0) then stand(entry.rec, now) end
    end

    return closest
end

-- Moving pieces step every frame, held ones every 50 ms; with none busy the loop only re-sorts which pieces stand
-- (NEAR_MS near, FAR_MS far), and with no piece machine drawn it parks (no thread) until one is added.
local nearAt = 0

loop = P.loop("Machine pieces", function()
    if not next(tracked) and not next(alive) then
        nearAt = 0

        return nil
    end

    local now = GetGameTimer()

    if next(tracked) and now >= nearAt then
        local ok, far = pcall(sortNear, now)

        if not ok then casino.machines.fail("Machine pieces", far) far = 0 end

        nearAt = now + (far > FAR + 6.0 and FAR_MS or NEAR_MS)
    end

    local moving, busy = false, false

    for rec in pairs(alive) do
        if rec.busy then
            local ok, moved = pcall(tick, rec, now)

            if not ok then
                casino.machines.fail("Machine pieces", moved)
                rec.busy, moved = false, false
            else
                rec.busy = moved or rec.homeAt ~= nil
            end

            moving = moving or moved
            busy = busy or rec.busy
        end
    end

    if moving then return 0 end
    if busy then return 50 end

    return math.max(50, nearAt - now)
end)

local function behind(run, ev)
    if run.skipping then return math.huge end

    return math.max(0, (run.now or run.clock or 0) - (tonumber(ev.at) or 0))
end

local ON = {}

local function act(rec, run, ev, now, kind)
    rec.act = { kind = kind, start = now - behind(run, ev) }
end

function ON.wild(rec, run, ev, now)
    if rec.def.motion == "duel" then act(rec, run, ev, now, "duel") end
end

function ON.rung(rec, run, ev, now)
    local def = rec.def

    if def.motion ~= "duel" then return end

    local start = now - behind(run, ev)

    moveTo(rec, math.max(0.0, math.min(1.0, (tonumber(ev.rung) or 0) / def.rungs)), def.climb, start)
    rec.kick = not run.fast and start + def.climb or nil
end

function ON.fs_start(rec, run, ev, now)
    if rec.def.motion ~= "duel" then return end

    rec.fs = true
    moveTo(rec, 0.0, rec.def.climb, now - behind(run, ev))
end

function ON.fs_end(rec, run, ev, now)
    if rec.def.motion ~= "duel" then return end

    rec.fs = nil
    act(rec, run, ev, now, "last")
end

function ON.win(rec, run, ev, now)
    if rec.def.motion ~= "duel" or rec.fs then return end

    local bet = tonumber(run.round and run.round.bet)

    if bet and bet > 0 and (tonumber(ev.amount) or 0) >= MS.PIECE_SKY_X * bet then act(rec, run, ev, now, "sky") end
end

ON["end"] = function(rec, run, _, now)
    if run.round.deal then return end

    rec.fs = nil

    rec.pose = MS.piecePose(rec, now)

    if rec.pose ~= 0.0 or rec.move then rec.homeAt = now + HOLD_MS end
end

function Piece.event(run, ev)
    local rec = run.s.piece
    local on = ON[ev.t]

    if not rec or not on then return end

    local ok, err = pcall(on, rec, run, ev, GetGameTimer())

    if not ok then gg.print.error(("Machine piece %s: %s"):format(tostring(ev.t), tostring(err))) end

    rec.busy = true
    loop.wake()
end

function Piece.add(s)
    local def = s.vegas and MS.PIECES[s.game]
    local C = casino.machineCabinet

    if not def then return end

    local models = { def.base, def.moving }

    for _, part in ipairs(def.parts or {}) do models[#models + 1] = part.model end

    for _, model in ipairs(models) do
        if not C.has(model) then return end
    end

    local frame = Parts().child(Parts().frameOf(s.place), MS.pieceMount(def, s.family))
    local rec = { s = s, def = def, pose = 0.0, frame = frame, models = models }

    s.piece = rec
    tracked[s] = rec
    loop.wake()
end

function Piece.remove(s)
    local rec = s.piece

    if not rec then return end

    tracked[s], s.piece = nil, nil
    clear(rec)
end

AddEventHandler("gg_casino:client:seats", function(placeId)
    local s = casino.machineCabinet.get(placeId)
    local rec = s and s.piece

    if not rec or next(casino.seats.who(placeId)) then return end

    local now = GetGameTimer()

    rec.pose = MS.piecePose(rec, now)
    rec.homeAt = now + HOLD_MS
    rec.busy = true
    loop.wake()
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for s, rec in pairs(tracked) do
        tracked[s] = nil
        clear(rec)
    end
end)
