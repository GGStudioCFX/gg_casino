casino = casino or {}

casino.cardProps = casino.cardProps or {}

local Props = casino.cardProps
local Spots = casino.cardSpots
local C = casino.cards
local P = casino.places
local H = casino.hands

local HAND = 28422
local UP, DOWN = vector3(0.0, 0.0, 1.0), vector3(0.0, 0.0, -1.0)
local LOOK = 15.0
local REACH = 0.3
local RIDE = 0.03
local FRESH = 150

local TS = casino.tableSound

local function crossed(last, t, at)
    return last < at and t >= at
end

local function ahead(h)
    local r = math.rad(h)

    return vector3(-math.sin(r), math.cos(r), 0.0)
end

local function rightOf(h)
    local r = math.rad(h)

    return vector3(math.cos(r), math.sin(r), 0.0)
end

local function lying(cs, yaw, v)
    local h = cs.place.h + yaw

    return rightOf(h) * v.x + ahead(h) * v.y + UP * v.z
end

function Props.flat(cs, entry)
    return P.toWorld(cs.place, entry.x, entry.y, entry.z), ahead(cs.place.h + entry.yaw), entry.up and UP or DOWN
end

function Props.lifted(cs, entry, tilt)
    local at = P.toWorld(cs.place, entry.x, entry.y, entry.z) + lying(cs, entry.yaw, tilt.middle)

    return at, lying(cs, entry.yaw, tilt.y), lying(cs, entry.yaw, tilt.z)
end

local function turn(v, axis, angle)
    local r = math.rad(angle)
    local c, s = math.cos(r), math.sin(r)

    return v * c + H.cross(axis, v) * s + axis * (H.dot(axis, v) * (1.0 - c))
end

local function over(at, y, angle)
    return at + UP * (Spots.CARD_W * 0.5 * math.abs(math.sin(math.rad(angle)))), turn(DOWN, y, angle)
end

local function pose(entity, at, y, z)
    if entity and DoesEntityExist(entity) then H.pose(entity, at, y, z) end
end

local function ease(u)
    u = math.max(0.0, math.min(1.0, u))

    return u * u * (3.0 - 2.0 * u)
end

local function modelOf(entry)
    return entry.card ~= "XX" and C.model(entry.card) or C.BACK
end

Props.modelOf = modelOf

local function make(cs, key, model, at)
    local have = cs.cardProps[key]

    if have and have.model == model and DoesEntityExist(have.entity) then return have.entity end

    local entity = P.object(model, at, cs.place.h)

    if not entity then return have and have.entity or nil end

    if not cs.alive then
        P.delete(entity)

        return nil
    end

    SetEntityCollision(entity, false, false)

    if have then P.delete(have.entity) end

    cs.cardProps[key] = { entity = entity, model = model }

    return entity
end

local function drop(cs, key)
    local have = cs.cardProps[key]

    if have then P.delete(have.entity) end

    cs.cardProps[key] = nil
end

function Props.preload()
    RequestModel(joaat(C.BACK))

    for _, card in ipairs(C.deck(1)) do RequestModel(joaat(C.model(card))) end
end

function Props.lay(cs)
    for key, entry in pairs(cs.board.cards) do
        if not cs.busy[key] and not cs.hold[key] then
            local at, y, z = Props.flat(cs, entry)
            local entity = make(cs, key, modelOf(entry), at)

            if entity and not cs.busy[key] and not cs.hold[key] then
                SetEntityVisible(entity, true, false)
                pose(entity, at, y, z)
            end
        end
    end

    for key in pairs(cs.cardProps) do
        if not cs.board.cards[key] and not cs.busy[key] then drop(cs, key) end
    end
end

function Props.clear(cs)
    for key in pairs(cs.cardProps) do drop(cs, key) end

    cs.busy, cs.hold = {}, {}
end

function Props.entity(cs, key)
    local have = cs.cardProps[key]

    return have and DoesEntityExist(have.entity) and have.entity or nil
end

local function handAt(cs)
    local d = cs.dealer

    if not d or not DoesEntityExist(d.ped) then return nil end

    return GetPedBoneCoords(d.ped, HAND, 0.0, 0.0, 0.0)
end

local function phaseOf(started, len)
    return (GetGameTimer() - started) / (len * 1000.0)
end

local TOUCH = 0.08
local NEAR = 0.30
local PAST = 0.02
local GATHER = 250

local function handFrame(cs)
    local d = cs.dealer

    if not d or not DoesEntityExist(d.ped) then return nil end

    local at = GetPedBoneCoords(d.ped, HAND, 0.0, 0.0, 0.0)

    if not at then return nil end

    local x = GetPedBoneCoords(d.ped, HAND, 1.0, 0.0, 0.0) - at
    local y = GetPedBoneCoords(d.ped, HAND, 0.0, 1.0, 0.0) - at

    if math.abs(#x - 1.0) > 0.1 or math.abs(#y - 1.0) > 0.1 or math.abs(H.dot(x, y)) > 0.1 then return { at = at } end

    x = H.norm(x)

    local z = H.norm(H.cross(x, y))

    return { at = at, x = x, y = H.cross(z, x), z = z }
end

local function inHand(f, v)
    return vector3(H.dot(v, f.x), H.dot(v, f.y), H.dot(v, f.z))
end

local function outOfHand(f, v)
    return f.x * v.x + f.y * v.y + f.z * v.z
end

local function reached(r, d, t)
    if t >= r.from then r.nearest = math.min(r.nearest, d) end

    return d <= TOUCH or (r.nearest <= NEAR and d >= r.nearest + PAST) or t >= r.by
end

local function gathered(took)
    return took.late and 1.0 or ease((GetGameTimer() - took.at) / GATHER)
end

local function windows(cs, clip)
    return C.clip(clip, cs.dealer and cs.dealer.female)
end

local function hold(cs, entity)
    local ped = cs.dealer and cs.dealer.ped

    if not ped or not DoesEntityExist(ped) then return false end

    AttachEntityToEntity(entity, ped, GetPedBoneIndex(ped, HAND), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)

    return true
end

local function letGo(entity)
    local y, _, z, at = GetEntityMatrix(entity)

    if IsEntityAttached(entity) then DetachEntity(entity, false, false) end

    return { at = at, y = y, z = z }
end

local function settle(entity, from, at, y, z, u)
    if H.dot(from.z, z) <= 0.0 or H.dot(from.y, y) <= -0.5 then return pose(entity, at, y, z) end

    local fy = H.norm(from.y + (y - from.y) * u)
    local fz = from.z + (z - from.z) * u

    pose(entity, from.at + (at - from.at) * u, fy, H.norm(fz - fy * H.dot(fz, fy)))
end

function Props.deal(cs, key, clip, started)
    local entry = cs.board.cards[key]
    local w = windows(cs, clip)

    if not entry or not w then return end

    local at, y, z = Props.flat(cs, entry)
    local entity = make(cs, key, modelOf(entry), at)

    if not entity then return end

    cs.busy[key] = true
    SetEntityVisible(entity, false, false)

    local held = handAt(cs) or at
    local ride = (entry.up and not C.LAYS_DOWN[clip]) or (not entry.up and C.LAYS_DOWN[clip] and entry.yaw == 180.0)
    local riding, let = false, nil
    local last = phaseOf(started, w.len)
    local heard = last < w.place[2]

    while cs.alive do
        local t = phaseOf(started, w.len)

        if t >= w.place[2] then break end

        if crossed(last, t, w.grab[1]) then TS.at("DLC_VW_CARD_SLIDE_FROM_DECK", held) end

        last = t

        if ride and not riding and t >= w.place[1] then ride = false end

        if t >= w.grab[1] then
            SetEntityVisible(entity, true, false)

            if ride and t < w.place[1] then
                riding = riding or hold(cs, entity)
                ride = riding
            elseif ride then
                let = let or letGo(entity)
                settle(entity, let, at, y, z, ease((t - w.place[1]) / (w.place[2] - w.place[1])))
            elseif t < w.place[1] then
                held = handAt(cs) or held
                pose(entity, held, y, DOWN)
            else
                local u = ease((t - w.place[1]) / (w.place[2] - w.place[1]))
                local lift, face = over(held + (at - held) * u, y, entry.up and 180.0 * u or 0.0)

                pose(entity, lift, y, face)
            end
        end

        Wait(0)
    end

    if IsEntityAttached(entity) then DetachEntity(entity, false, false) end

    cs.busy[key] = nil

    SetEntityVisible(entity, true, false)
    pose(entity, at, y, z)

    if heard and cs.alive then TS.at("DLC_VW_CARD_PLACED_DOWN", at) end
end

function Props.turnOver(cs, key, before, clip, started)
    local entry = cs.board.cards[key]
    local w = windows(cs, clip)

    if not entry or not before or not w then return end

    local from, y0 = Props.flat(cs, before)
    local at, y, z = Props.flat(cs, entry)

    local entity = make(cs, key, modelOf(entry), from)

    if not entity then return end

    cs.busy[key] = true
    pose(entity, from, y0, DOWN)

    local held, ride, let = from, nil, nil
    local heard = phaseOf(started, w.len) < w.place[2]

    while cs.alive do
        local t = phaseOf(started, w.len)

        if t >= w.place[2] then break end

        if ride == nil and t >= w.grab[1] then
            local hand = handAt(cs)

            ride = t < w.place[1] and before.yaw == 180.0 and hand ~= nil and #(hand - from) < RIDE and hold(cs, entity)
        end

        if ride and t >= w.place[1] then
            let = let or letGo(entity)
            settle(entity, let, at, y, z, ease((t - w.place[1]) / (w.place[2] - w.place[1])))
        elseif ride then
        elseif t >= w.grab[1] and t < w.place[1] then
            local hand = handAt(cs) or held
            local u = ease((t - w.grab[1]) / ((w.place[1] - w.grab[1]) * REACH))

            held = from + (hand - from) * u
            pose(entity, held, y0, DOWN)
        elseif t >= w.place[1] then
            local u = ease((t - w.place[1]) / (w.place[2] - w.place[1]))
            local lift, face = over(held + (at - held) * u, y, 180.0 * u)

            pose(entity, lift, y, face)
        end

        Wait(0)
    end

    if IsEntityAttached(entity) then DetachEntity(entity, false, false) end

    cs.busy[key] = nil
    pose(entity, at, y, z)

    if heard and cs.alive then TS.at("DLC_VW_CARD_PLACED_DOWN", at) end
end

function Props.look(cs, key, clip, started)
    local entry = cs.board.cards[key]
    local entity = Props.entity(cs, key)
    local w = windows(cs, clip)

    if not entry or not entity or not w then return end

    cs.busy[key] = true

    local last = phaseOf(started, w.len)
    local spot = GetEntityCoords(entity)

    while cs.alive do
        local t = phaseOf(started, w.len)

        if t >= w.place[2] then break end

        if crossed(last, t, w.grab[1]) then TS.at("DLC_VW_CARD_PEEK_ENTER", spot) end
        if crossed(last, t, w.place[1]) then TS.at("DLC_VW_CARD_PEEK_EXIT", spot) end

        last = t

        local angle = 0.0

        if t >= w.grab[1] and t < w.place[1] then
            angle = LOOK * ease((t - w.grab[1]) / (w.grab[2] - w.grab[1]))
        elseif t >= w.place[1] then
            angle = LOOK * (1.0 - ease((t - w.place[1]) / (w.place[2] - w.place[1])))
        end

        local far = math.cos(math.rad(entry.yaw or 0.0))

        pose(entity, Props.lifted(cs, entry, Spots.tilt(0.0, -far * Spots.CARD_L / 2, 0.0, far, angle)))
        Wait(0)
    end

    cs.busy[key] = nil
    pose(entity, Props.flat(cs, entry))
end

function Props.collect(cs, cards, clip, started, piles)
    local w = windows(cs, clip)
    local list = {}

    for key, entry in pairs(cards) do
        local entity = Props.entity(cs, key)

        if entity then
            local at, y, z = Props.flat(cs, entry)

            cs.busy[key] = true
            list[#list + 1] = { key = key, entity = entity, at = at, y = y, z = z }
        end
    end

    local Pile = casino.pile
    local chips, swept = {}, 0

    for _, pile in ipairs(piles or {}) do
        swept = swept + TS.size(pile).count

        for _, tower in ipairs(pile.towers) do chips[#chips + 1] = { tower = tower, at = tower.base } end
    end

    for _, chip in ipairs(chips) do
        local off = chip.at - chips[1].at

        chip.beside = vector3(off.x, off.y, 0.0)
    end

    if not w and #chips > 0 then
        for _, pile in ipairs(piles) do casino.cardBets.glide(pile, casino.cardBets.tray(cs), 700, function() Pile.clear(pile) end) end

        if cs.alive then TS.drag(casino.cardBets.tray(cs), swept) end

        chips, piles = {}, nil
    end

    local spot, count = vector3(0.0, 0.0, 0.0), #list + #chips

    for _, card in ipairs(list) do spot = spot + card.at end
    for _, chip in ipairs(chips) do spot = spot + chip.at end

    spot = count > 0 and spot * (1.0 / count) or nil

    local last = w and phaseOf(started, w.len) or 1.0
    local heard = w ~= nil and #list > 0 and last < w.place[2]
    local reach = w and { from = w.grab[1], by = w.place[1], nearest = math.huge }
    local took, axes = nil, nil

    while w and spot and cs.alive do
        local t = phaseOf(started, w.len)

        if t >= w.place[2] then break end

        local f = handFrame(cs)

        if f and not f.x and axes then f.x, f.y, f.z = axes.x, axes.y, axes.z end
        if f and f.x then axes = f end

        if f and not took and reached(reach, #(f.at - spot), t) then
            took = { at = GetGameTimer(), turns = f.x ~= nil }

            for k, card in ipairs(list) do
                if took.turns then
                    card.lat, card.ly, card.lz = inHand(f, card.at - f.at), inHand(f, card.y), inHand(f, card.z)
                    card.goal = card.lz * (k * 0.0008)
                else
                    card.off, card.goal = card.at - f.at, UP * (k * 0.0008)
                end
            end

            local tallest = 0.0

            for _, chip in ipairs(chips) do tallest = math.max(tallest, chip.tower.height or 0.0) end

            local lower = #chips > 0 and math.max(0.0, math.min(tallest, f.at.z - chips[1].at.z)) or 0.0

            for _, chip in ipairs(chips) do chip.off, chip.goal = chip.at - f.at, chip.beside - UP * lower end

            if t < w.place[1] then
                if #list > 0 then TS.at("DLC_VW_CARD_SLIDE_SHORT", list[1].at) end
                if #chips > 0 then TS.drag(chips[1].at, swept) end
            end
        end

        if f and took then
            local g = gathered(took)

            for _, card in ipairs(list) do
                if took.turns and f.x then
                    local at = card.lat + (card.goal - card.lat) * g

                    pose(card.entity, f.at + outOfHand(f, at), outOfHand(f, card.ly), outOfHand(f, card.lz))
                elseif not took.turns then
                    pose(card.entity, f.at + card.off + (card.goal - card.off) * g, card.y, card.z)
                end
            end

            for _, chip in ipairs(chips) do Pile.move(chip.tower, f.at + chip.off + (chip.goal - chip.off) * g) end
        end

        Wait(0)
    end

    if heard and cs.alive then TS.at("DLC_VW_CARD_DOWN_CHUTE", handAt(cs) or list[1].at) end

    for _, card in ipairs(list) do
        cs.busy[card.key] = nil

        if not cs.board.cards[card.key] then drop(cs, card.key) end
    end

    for _, pile in ipairs(piles or {}) do Pile.clear(pile) end
end

function Props.carry(cs, clip, started, list)
    local w = windows(cs, clip)
    local Bets = casino.cardBets

    if not w or not handAt(cs) then
        for _, c in ipairs(list) do Bets.glide(c.pile, c.to, 700, c.after) end

        return
    end

    local Pile = casino.pile
    local first = list[1].to

    for _, c in ipairs(list) do
        local base = c.pile.towers[1] and c.pile.towers[1].base or c.to

        c.from, c.beside, c.off = base, {}, vector3(c.to.x - first.x, c.to.y - first.y, 0.0)

        for i, tower in ipairs(c.pile.towers) do c.beside[i] = tower.base - base end
    end

    local take = w.grab[1] + (w.place[1] - w.grab[1]) * REACH
    local tray = list[1].from

    CreateThread(function()
        local hand = handAt(cs)
        local reach, took = { from = 0.0, by = take, nearest = math.huge }, nil

        while cs.alive do
            local t = phaseOf(started, w.len)

            if t >= w.place[2] then break end

            hand = handAt(cs) or hand

            if not took and reached(reach, #(hand - tray), t) then
                took = { at = GetGameTimer(), late = t >= w.place[1] }

                for _, c in ipairs(list) do c.held = c.from - hand end
            end

            for _, c in ipairs(list) do
                local tower = c.pile.towers[1]

                if took and tower and DoesEntityExist(Pile.top(tower) or 0) then
                    local held = hand + c.held + (c.off - c.held) * gathered(took)
                    local at = held

                    if t >= w.place[1] then at = held + (c.to - held) * ease((t - w.place[1]) / (w.place[2] - w.place[1])) end

                    for i, each in ipairs(c.pile.towers) do Pile.move(each, at + c.beside[i]) end
                end
            end

            Wait(0)
        end

        for _, c in ipairs(list) do
            local tower = c.pile.towers[1]

            if cs.alive and tower and DoesEntityExist(Pile.top(tower) or 0) then
                for i, each in ipairs(c.pile.towers) do Pile.move(each, c.to + c.beside[i]) end
            end

            if c.after then c.after() end
        end
    end)
end

function Props.slide(cs, key, before, started, ms, sound)
    local entry = cs.board.cards[key]

    if not entry or not before then return end

    local from, y0, z0 = Props.flat(cs, before)
    local at, y, z = Props.flat(cs, entry)
    local entity = make(cs, key, modelOf(entry), from)

    if not entity then return end

    if sound and GetGameTimer() - started < FRESH then TS.at(sound, from) end

    cs.busy[key] = true
    pose(entity, from, y0, z0)

    local h0 = cs.place.h + before.yaw
    local spin = ((entry.yaw - before.yaw + 180.0) % 360.0) - 180.0
    local flips = entry.up and not before.up

    while cs.alive do
        local u = ease((GetGameTimer() - started) / ms)
        local yu = ahead(h0 + spin * u)
        local lift, face = over(from + (at - from) * u, yu, flips and 180.0 * u or 0.0)

        pose(entity, lift, yu, flips and face or z)

        if u >= 1.0 then break end

        Wait(0)
    end

    cs.busy[key] = nil
    pose(entity, at, y, z)
end

function Props.pokerClip(cs, dict, clip, cards, started)
    local place = cs.place
    local rate = C.pokerRate(cs.kind)
    local len = (C.pokerLen(clip, cs.kind) or 3.0) * 1000.0
    local phase = math.max(0.0, math.min(0.99, (GetGameTimer() - started) / len))
    local fresh = {}

    for _, card in ipairs(cards) do
        local had = Props.entity(cs, card.key)
        local entity = make(cs, card.key, card.model, card.at)

        if entity then
            cs.busy[card.key] = true
            card.entity = entity

            if entity ~= had then
                SetEntityVisible(entity, false, false)
                fresh[#fresh + 1] = entity
            end

            FreezeEntityPosition(entity, false)

            local scene = CreateSynchronizedScene(place.x, place.y, place.z + card.trim, 0.0, 0.0, place.h, 2)

            PlaySynchronizedEntityAnim(entity, scene, ("%s_card_%s"):format(clip, Spots.LETTERS[card.letter]), dict, 1000.0, -1000.0, 0, 1000.0)
            SetSynchronizedScenePhase(scene, phase)
            SetSynchronizedSceneRate(scene, rate)
        end
    end

    Wait(0)

    for _, entity in ipairs(fresh) do
        if DoesEntityExist(entity) then SetEntityVisible(entity, true, false) end
    end

    while cs.alive and GetGameTimer() - started < len do Wait(0) end

    for _, card in ipairs(cards) do
        local entry = cs.board.cards[card.key]

        cs.busy[card.key] = nil

        if card.entity and DoesEntityExist(card.entity) then
            StopSynchronizedEntityAnim(card.entity, -1000.0, true)
            FreezeEntityPosition(card.entity, true)
        end

        if not entry then
            drop(cs, card.key)
        elseif card.entity and DoesEntityExist(card.entity) then
            local at, y, z = Props.flat(cs, entry)
            local have = cs.cardProps[card.key]

            if have then have.model = nil end

            pose(make(cs, card.key, modelOf(entry), at), at, y, z)
        end
    end
end
