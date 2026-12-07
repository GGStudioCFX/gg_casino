casino = casino or {}

local R = casino.roulette
local P = casino.places
local H = casino.hands
local Pile = casino.pile
local Seats = casino.seats
local Scene = casino.scene
local K = casino.keys
local Rack = casino.rack
local FS = casino.feltSeat

local T

local TABLE_DICT = "anim_casino_b@amb@casino@games@roulette@table"

local BALL = "vw_prop_roulette_ball"
local DOLLY = "vw_prop_roulette_marker"
local NUMBER_MARK = "vw_prop_vw_marker_02a"
local ZERO_MARK = "vw_prop_vw_marker_01a"
local STRIKE_MARK = "gg_cas_strike_%d"

local TS = casino.tableSound
local EXIT_SOUNDS = "dlc_vw_table_games_roulette_exit_sounds"
local STING = { name = "Win", set = "dlc_vw_casino_lucky_wheel_sounds" }

local BOLT = { asset = "scr_bike_adversary", name = "scr_adversary_wheel_lightning", ms = 350, rungs = 4, rise = 0.4 }
local SPARKS = { asset = "core", name = "ent_dst_elec_fire_sp" }
local FLASH = { 190, 215, 255 }

local GLOW = {
    [50] = { 90, 170, 255 }, [100] = { 120, 255, 150 }, [200] = { 255, 205, 70 }, [300] = { 255, 130, 50 }, [500] = { 255, 70, 200 },
}

local TRAY = { 0.0, 0.34 }
local LAYOUT_MID = R.LAYOUT_MID
local SPREAD = 0.043
local PAID_BESIDE = 0.045

local GLIDE = 700
local SWEEP = 0.7
local SLIDE = 450
local UP = vector3(0.0, 0.0, 1.0)

local HAND_BONE = 28422
local UNDER_HAND = 0.04
local FLY_SPEED = 2.0
local FLY_MS = { 120, 400 }

local PAY_ZONES = { { -0.09, "clear_chips_zone1" }, { 0.19, "clear_chips_zone2" }, { math.huge, "clear_chips_zone3" } }
local PAY_OUT = 0.5
local PAY_GATHER = 250
local PAY_SLOT = 0.04
local PAY_PAST = 0.01
local PAY_REACH = 0.05
local LINE_MS = 2500

local BOARD = false
local RING = false

local DEALERS = {
    male = {
        model = "S_M_Y_Casino_01",
        dict = "anim_casino_b@amb@casino@games@roulette@dealer",
        voices = { "S_M_Y_Casino_01_WHITE_01", "S_M_Y_Casino_01_WHITE_02", "S_M_Y_Casino_01_ASIAN_01", "S_M_Y_Casino_01_ASIAN_02" },
        look = {
            [0] = { 3, 0 }, [1] = { 1, 0 }, [2] = { 3, 0 }, [3] = { 1, 0 }, [4] = { 0, 0 }, [6] = { 1, 0 }, [7] = { 2, 0 },
            [8] = { 3, 0 }, [10] = { 1, 0 }, [11] = { 1, 0 },
        },
    },
    female = {
        model = "S_F_Y_Casino_01",
        dict = "anim_casino_b@amb@casino@games@roulette@dealer_female",
        voices = { "S_F_Y_Casino_01_ASIAN_01", "S_F_Y_Casino_01_ASIAN_02", "S_F_Y_Casino_01_LATINA_01", "S_F_Y_Casino_01_LATINA_02" },
        look = {
            [0] = { 1, 1 }, [1] = { 0, 0 }, [2] = { 1, 0 }, [3] = { 0, 3 }, [4] = { 0, 0 }, [6] = { 0, 0 }, [7] = { 0, 0 },
            [8] = { 0, 0 }, [10] = { 0, 0 }, [11] = { 0, 0 },
        },
    },
}

local DEALER_AT = { -0.68, 0.97 }

local CLIPS = {
    idle = 9167, idle_var01 = 5533, idle_var02 = 4333, idle_var03 = 2633, idle_var04 = 5067, idle_var05 = 7200,
    no_more_bets = 4933, spin_wheel = 8700,
    clear_chips_intro = 1100, clear_chips_zone1 = 2100, clear_chips_zone2 = 2133, clear_chips_zone3 = 2700, clear_chips_outro = 3133,
    empty_table_idle_var01 = 10167, empty_table_idle_var02 = 4233,
}

local IDLES = { "idle", "idle_var01", "idle_var02", "idle_var03", "idle_var04", "idle_var05" }
local EMPTY = { "empty_table_idle_var01", "empty_table_idle_var02" }

local live = {}

local function dealerPlay(rs, clip, from)
    local d = rs.dealer

    if not d or not DoesEntityExist(d.ped) then return end

    local place = rs.state.place
    local phase = math.max(0.0, math.min(0.99, from or 0.0))
    local scene = CreateSynchronizedScene(place.x, place.y, place.z, 0.0, 0.0, place.h, 2)

    SetSynchronizedSceneHoldLastFrame(scene, true)
    TaskSynchronizedScene(d.ped, scene, d.dict, clip, 2.0, -2.0, 13, 16, 1000.0, 0)
    SetSynchronizedScenePhase(scene, phase)
    PlayFacialAnim(d.ped, clip .. "_facial", d.dict)

    d.clip = clip
    d.busyUntil = GetGameTimer() + math.floor(CLIPS[clip] * (1.0 - phase))
end

local function say(rs, line)
    local d = rs.dealer

    if d then TS.speak(d.ped, line, "SPEECH_PARAMS_STANDARD") end
end

local function ownDealer(place)
    local own = type(place.dealer) == "table" and place.dealer or nil

    if not own or type(own.model) ~= "string" or own.model == "" then return nil end

    local look = {}

    for component, v in pairs(type(own.look) == "table" and own.look or {}) do
        local c = tonumber(component)

        if c and type(v) == "table" then look[c] = { tonumber(v[1]) or 0, tonumber(v[2]) or 0 } end
    end

    return own, look
end

local function spawnDealer(rs)
    local place = rs.state.place
    local own, ownLook = ownDealer(place)
    local female = own and own.female == true or (not own and place.id % 2 == 0)
    local def = DEALERS[female and "female" or "male"]
    if not Scene.load(def.dict) then return end

    local at = P.toWorld(place, DEALER_AT[1], DEALER_AT[2], 0.0)
    local ped = nil

    if own then
        local hash = P.load(own.model)

        if not hash then return end

        ped = CreatePed(4, hash, at.x, at.y, at.z, place.h + 180.0, false, false)
        SetModelAsNoLongerNeeded(hash)
        SetPedDefaultComponentVariation(ped)

        for component, look in pairs(ownLook) do
            if IsPedComponentVariationValid(ped, component, look[1], look[2]) then
                SetPedComponentVariation(ped, component, look[1], look[2], 0)
            end
        end

        casino.staff.calm(ped)
    else
        ped = casino.staff.spawn(place, { female = female, at = at, heading = place.h + 180.0, stock = def })
    end

    if not ped then return end

    local voices = own and type(own.voice) == "string" and { own.voice } or def.voices

    SetAmbientVoiceName(ped, voices[place.id % #voices + 1])

    rs.dealer = { ped = ped, dict = def.dict, busyUntil = 0 }
end

local SOON_MS = 1500

local function roundClipSoon(rs, now)
    local p = rs.playing

    if not (p and p.startedAt and p.times) then return false end

    for _, mark in ipairs({ p.times.spin, p.times.collect }) do
        local due = p.startedAt + (tonumber(mark) or 0)

        if now < due and due - now < SOON_MS then return true end
    end

    return false
end

local function dealerIdle(rs)
    while rs.alive do
        local d = rs.dealer
        local now = GetGameTimer()

        if d and now >= d.busyUntil and not roundClipSoon(rs, now) then
            local list = next(Seats.who(rs.id)) and IDLES or EMPTY

            dealerPlay(rs, list[math.random(#list)])
        end

        Wait(250)
    end
end

local function wheelPlay(rs, clip, loop, hold, phase)
    local table = rs.state.table

    if not DoesEntityExist(table) then return end

    PlayEntityAnim(table, clip, TABLE_DICT, 1000.0, loop, hold, false, phase or 0.0, 131072)
    ForceEntityAiAndAnimationUpdate(table)
end

local function ballPlay(rs, clip, loop, hold, phase)
    local ball, table = rs.ball, rs.state.table

    if not ball or not DoesEntityExist(ball) or not DoesEntityExist(table) then return end

    local bone = GetEntityBoneIndexByName(table, "Roulette_Wheel")

    if bone ~= -1 then
        local at = GetWorldPositionOfEntityBone(table, bone)

        rs.ballRot = rs.ballRot or GetEntityBoneRotation(table, bone)
        SetEntityCoords(ball, at.x, at.y, at.z, true, false, false, true)
        SetEntityRotation(ball, rs.ballRot.x, rs.ballRot.y, rs.ballRot.z, 2, true)
    end

    PlayEntityAnim(ball, clip, TABLE_DICT, 1000.0, loop, hold, false, phase or 0.0, 136704)
    ForceEntityAiAndAnimationUpdate(ball)
end

local function ballLoop(rs, on)
    if on and not rs.loopSound then
        rs.loopSound = TS.loop("DLC_VW_ROULETTE_BALL_LOOP", rs.state.table)
    elseif not on and rs.loopSound then
        TS.stop(rs.loopSound)
        rs.loopSound = nil
    end
end

local function ballShown(rs, on)
    if rs.ball and DoesEntityExist(rs.ball) then SetEntityVisible(rs.ball, on, false) end
end

local showBallAt = nil

local function asFloat(n)
    if math.type(n) ~= "integer" then return n end
    if n < 0 then n = n + 4294967296 end

    return (string.unpack("<f", string.pack("<I4", n)))
end

local function showBallMs()
    if showBallAt then return showBallAt end

    local found, from = Citizen.InvokeNative(0x07F1BE2BCCAA27A7, TABLE_DICT, "intro_ball", "SHOW_BALL",
        Citizen.PointerValueFloat(), Citizen.PointerValueFloat(), Citizen.ReturnResultAnyway())

    if not found then return 0 end

    from = tonumber(asFloat(from)) or 0

    if from ~= from or from < 0 or from > 1 then from = 0 end

    showBallAt = math.floor(from * R.TIME.intro)

    return showBallAt
end

local function onFelt(rs, x, y)
    return T.onFelt(rs.state, x, y)
end

local function facingOf(rs, seat)
    local _, _, facing = T.seat(rs.state, seat)

    return facing or rs.state.place.h
end

local function markAt(rs, model, x, y)
    local hash = P.load(model)

    if not hash then return nil end

    local prop = P.object(model, onFelt(rs, x, y), rs.state.place.h)

    if not prop then return nil end

    local low, high = GetModelDimensions(hash)
    local at = GetOffsetFromEntityInWorldCoords(prop, -(low.x + high.x) * 0.5, -(low.y + high.y) * 0.5, -low.z + 0.0005)

    SetEntityCollision(prop, false, false)
    SetEntityCoordsNoOffset(prop, at.x, at.y, at.z, false, false, false)

    return prop
end

local function spotXY(spot, seat, seatsOn)
    if spot == R.SIDE then return R.SIDE_SPOTS[seat][1], R.SIDE_SPOTS[seat][2] end

    local def = R.SPOTS[spot]
    local rank, count = 1, 0

    for other = 1, 4 do
        if seatsOn and seatsOn[other] then
            count = count + 1

            if other == seat then rank = count end
        end
    end

    local off = count > 1 and (rank - (count + 1) * 0.5) * SPREAD or 0.0

    if def.spread == "x" then return def.x + off, def.y end

    return def.x, def.y + off
end

local function spotsOf(raw)
    local out = {}

    for spot, amount in pairs(type(raw) == "table" and raw or {}) do
        local id, n = tonumber(spot), math.floor(tonumber(amount) or 0)

        if id and n > 0 then out[id] = n end
    end

    return out
end

local function betsOf(raw)
    local out = {}

    for seat, spots in pairs(type(raw) == "table" and raw or {}) do
        local n = tonumber(seat)

        if n then out[n] = spotsOf(spots) end
    end

    return out
end

local ANSWER_MS = 5000

local function pending(rs)
    if not rs.queue[1] then return rs.queue end

    local now = GetGameTimer()

    while rs.queue[1] and now - rs.queue[1].at > ANSWER_MS do table.remove(rs.queue, 1) end

    return rs.queue
end

local function inFlight(rs)
    local total = 0

    for _, action in ipairs(pending(rs)) do
        if action.kind == "bet" then total = total + action.amount end
    end

    return total
end

local function shownBets(rs)
    local out = {}

    for seat, spots in pairs(rs.bets) do
        out[seat] = {}

        for spot, amount in pairs(spots) do out[seat][spot] = amount end
    end

    local me = rs.me

    if not me then return out end

    local mine = out[me] or {}

    out[me] = mine

    for _, action in ipairs(pending(rs)) do
        local amount = action.kind == "bet" and action.amount or mine[action.spot]

        if action.kind ~= "bet" then mine[action.spot] = nil end
        if amount and action.to then mine[action.to] = (mine[action.to] or 0) + amount end
    end

    return out
end

local function keyOf(seat, spot)
    return seat * 1000 + spot
end

local glide

local function layBets(rs)
    if rs.laying then
        rs.again = true

        return
    end

    rs.laying = true

    repeat
        rs.again = false

        local bets = shownBets(rs)
        local seatsOn = {}

        for seat, spots in pairs(bets) do
            for spot in pairs(spots) do
                seatsOn[spot] = seatsOn[spot] or {}
                seatsOn[spot][seat] = true
            end
        end

        local keep = {}

        for seat, spots in pairs(bets) do
            for spot, total in pairs(spots) do
                local key = keyOf(seat, spot)
                local x, y = spotXY(spot, seat, seatsOn[spot])
                local have = rs.towers[key]
                local amount = total - (seat == rs.me and rs.carrying[spot] or 0)

                if amount > 0 then
                    keep[key] = true

                    if not (have and have.amount == amount and have.x == x and have.y == y) and rs.alive then
                        if have then Pile.clear(have.pile) end

                        local edge = not have and seat ~= rs.me and rs.laid and rs.phase == "betting" and T.spot(rs.state, seat) or nil
                        local foot = onFelt(rs, x, y)

                        rs.towers[key] = {
                            seat = seat, spot = spot, amount = amount, x = x, y = y,
                            pile = Pile.build({ edge or foot }, facingOf(rs, seat), amount),
                        }

                        if edge then
                            local size = TS.size(rs.towers[key].pile)

                            glide(rs.towers[key].pile, foot, SLIDE, function() if rs.alive then TS.chips(foot, size) end end, "in")
                        end
                    end
                end
            end
        end

        for key, have in pairs(rs.towers) do
            if not keep[key] then
                Pile.clear(have.pile)
                rs.towers[key] = nil
            end
        end
    until not rs.again or not rs.alive

    rs.laid = true
    rs.laying = false
end

local LIFT = 0.035

local function fadeTo(towers, a)
    local alpha = math.floor(255 * math.max(0.0, math.min(1.0, a)) + 0.5)

    for _, tower in ipairs(towers) do
        for _, part in ipairs(tower.props) do SetEntityAlpha(part.entity, alpha, false) end
    end
end

function glide(pile, to, ms, after, fade)
    local towers = pile and pile.towers or {}
    local first = towers[1]

    if not first then
        if after then after() end

        return
    end

    local from = first.base
    local offsets = {}

    for i, tower in ipairs(towers) do offsets[i] = tower.base - from end

    local d = to - from
    local lift = math.min(LIFT, 0.25 * math.sqrt(d.x * d.x + d.y * d.y))
    local started = GetGameTimer()

    if fade == "in" then fadeTo(towers, 0.0) end

    CreateThread(function()
        while true do
            local u = math.min(1.0, (GetGameTimer() - started) / math.max(1, ms))

            if not DoesEntityExist(Pile.top(first) or 0) then break end

            local at = from + d * (u * u * (3.0 - 2.0 * u)) + UP * (lift * math.sin(math.pi * u))

            for i, tower in ipairs(towers) do Pile.move(tower, at + offsets[i]) end

            if fade == "in" then
                fadeTo(towers, u * 3.0)
            elseif fade == "out" then
                fadeTo(towers, (1.0 - u) * 3.0)
            end

            if u >= 1.0 then break end

            Wait(0)
        end

        if after then after() end
    end)
end

local function clearList(list)
    for _, entry in ipairs(list) do P.delete(type(entry) == "table" and entry.prop or entry) end
end

local function hoverOff(rs)
    if not rs.hover then return end

    clearList(rs.hover.props)
    rs.hover = nil
end

local function hoverOn(rs, spot, seat)
    if rs.hover and rs.hover.spot == spot then return end

    hoverOff(rs)

    if not spot then return end

    rs.hover = { spot = spot, props = {} }
    TS.front("DLC_VW_BET_HIGHLIGHT")

    if spot == R.SIDE then
        rs.hover.glow = onFelt(rs, R.SIDE_SPOTS[seat][1], R.SIDE_SPOTS[seat][2]) + vector3(0.0, 0.0, 0.05)

        return
    end

    for _, n in ipairs(R.SPOTS[spot].numbers) do
        local x, y = R.cell(n)
        local prop = markAt(rs, (n == 0 or n == R.DOUBLE_ZERO) and ZERO_MARK or NUMBER_MARK, x, y)

        if prop then rs.hover.props[#rs.hover.props + 1] = prop end
    end
end

local function strikeMark(rs, strike)
    local x, y = R.cell(strike.n)
    local model = STRIKE_MARK:format(strike.m)

    if not IsModelInCdimage(joaat(model)) then
        model = (strike.n == 0 or strike.n == R.DOUBLE_ZERO) and ZERO_MARK or NUMBER_MARK
    end

    rs.strikes[#rs.strikes + 1] = {
        n = strike.n, prop = markAt(rs, model, x, y), colour = GLOW[strike.m] or FLASH,
        glow = onFelt(rs, x, y) + vector3(0.0, 0.0, 0.08),
    }
end

local function ptfxReady(asset)
    RequestNamedPtfxAsset(asset)

    local waited = 0

    while not HasNamedPtfxAssetLoaded(asset) and waited < 1000 do
        Wait(20)
        waited = waited + 20
    end

    return HasNamedPtfxAssetLoaded(asset)
end

local function bolt(rs, at)
    rs.flash = { at = at + vector3(0.0, 0.0, 0.4), till = GetGameTimer() + 220 }

    TS.at(STING.name, at, STING.set, 25)

    if ptfxReady(BOLT.asset) then
        for rung = BOLT.rungs, 1, -1 do
            local z = at.z + (rung - 1) * BOLT.rise

            SetTimeout((BOLT.rungs - rung) * 40, function()
                UseParticleFxAssetNextCall(BOLT.asset)

                local fx = StartParticleFxLoopedAtCoord(BOLT.name, at.x, at.y, z, 0.0, 0.0, 0.0, 1.0, false, false, false, false)

                SetTimeout(BOLT.ms, function() StopParticleFxLooped(fx, false) end)
            end)
        end
    end

    if ptfxReady(SPARKS.asset) then
        UseParticleFxAssetNextCall(SPARKS.asset)
        StartParticleFxNonLoopedAtCoord(SPARKS.name, at.x, at.y, at.z, 0.0, 0.0, 0.0, 0.6, false, false, false)
    end
end

CreateThread(function()
    while true do
        local lit = false
        local now = GetGameTimer()

        for _, rs in pairs(live) do
            for _, mark in ipairs(rs.strikes) do
                H.glow(mark.glow, mark.colour, mark.hit and 0.5 or 0.3, mark.hit and 6.0 or 2.5)
                lit = true
            end

            if rs.flash and now < rs.flash.till then
                H.glow(rs.flash.at, FLASH, 1.6, 14.0)
                lit = true
            end

            if rs.hover and rs.hover.glow then
                H.glow(rs.hover.glow, { 255, 255, 255 }, 0.12, 4.0)
                lit = true
            end

            local mine = rs.me and rs.bets and rs.bets[rs.me]

            if rs.linked and rs.me and rs.phase == "betting" and not (mine and mine[R.SIDE]) and not (rs.hover and rs.hover.glow) then
                local side = R.SIDE_SPOTS[rs.me]
                local breath = 0.5 + 0.5 * math.sin(now / 300.0)

                H.glow(onFelt(rs, side[1], side[2]) + vector3(0.0, 0.0, 0.05), GLOW[200], 0.12, 1.0 + 3.0 * breath)
                lit = true
            end
        end

        Wait(lit and 0 or 250)
    end
end)

local function clearRound(rs)
    rs.token = nil
    rs.playing = nil
    rs.outcome = nil

    ballLoop(rs, false)
    clearList(rs.strikes)
    rs.strikes = {}
    P.delete(rs.dolly)
    rs.dolly = nil

    for key, have in pairs(rs.paid) do
        Pile.clear(have.pile)
        rs.paid[key] = nil
    end
end

local function zoneOf(losers)
    local sum, count = 0.0, 0

    for _, have in ipairs(losers) do
        sum, count = sum + have.x, count + 1
    end

    local x = count > 0 and sum / count or 0.0

    return x < 0.2 and "clear_chips_zone1" or x < 0.6 and "clear_chips_zone2" or "clear_chips_zone3"
end

local function payoutsDue(rs, playing)
    for seat, spots in pairs(playing.wins or {}) do
        for spot, back in pairs(spots) do
            local have = rs.towers[keyOf(seat, spot)]

            if have and back - have.amount > 0 and have.pile.towers[1] then return true end
        end
    end

    return false
end

local function payZone(list)
    local sum = 0.0

    for _, c in ipairs(list) do sum = sum + c.x end

    local x = sum / math.max(1, #list)

    for _, zone in ipairs(PAY_ZONES) do
        if x < zone[1] then return zone[2] end
    end
end

local function payOut(rs, token, list, late)
    local d = rs.dealer
    local playing = rs.playing
    local payAt = GetGameTimer() - late

    local function glideAll(ms)
        for _, c in ipairs(list) do glide(c.pile, c.to, math.max(1, ms), c.after) end
    end

    if not (d and DoesEntityExist(d.ped) and playing) then return glideAll(GLIDE - late) end

    CreateThread(function()
        while playing.toTray == token and playing.atTray ~= token and rs.token == token and GetGameTimer() - payAt < 1000 do
            Wait(0)
        end

        if playing.atTray ~= token or rs.token ~= token or rs.dealer ~= d or not DoesEntityExist(d.ped) then
            return glideAll(math.max(200, GLIDE - (GetGameTimer() - payAt)))
        end

        local clip = payZone(list)
        local len = CLIPS[clip]
        local phase = math.min(0.99, (GetGameTimer() - payAt) / len)
        local low = onFelt(rs, TRAY[1], TRAY[2]).z
        local zero = onFelt(rs, 0.0, 0.0)
        local across = math.min(#list, 3)

        dealerPlay(rs, clip, phase)

        local began = GetGameTimer() - math.floor(phase * len)
        local rode = GetGameTimer()

        for i, c in ipairs(list) do
            local base = c.pile.towers[1] and c.pile.towers[1].base or c.to
            local col, row = (i - 1) % 3, (i - 1) // 3

            c.from, c.beside, c.nearest, c.first = base, {}, math.huge, nil
            c.slot = onFelt(rs, (col - (across - 1) * 0.5) * PAY_SLOT, row * PAY_SLOT) - zero

            for k, tower in ipairs(c.pile.towers) do c.beside[k] = tower.base - base end
        end

        local function there(c)
            local tower = c.pile.towers[1]

            return rs.paid[c.key] == c.paid and tower ~= nil and DoesEntityExist(Pile.top(tower) or 0)
        end

        local function letGo(c)
            c.gone = true

            if not there(c) then return end

            local at = c.pile.towers[1].base
            local far = math.sqrt((c.to.x - at.x) ^ 2 + (c.to.y - at.y) ^ 2)

            glide(c.pile, c.to, math.floor(math.max(FLY_MS[1], math.min(FLY_MS[2], far / FLY_SPEED * 1000))), c.after)
        end

        while rs.token == token and rs.dealer == d and DoesEntityExist(d.ped) do
            local t = (GetGameTimer() - began) / len
            local hand = GetPedBoneCoords(d.ped, HAND_BONE, 0.0, 0.0, 0.0)
            local g = math.min(1.0, (GetGameTimer() - rode) / PAY_GATHER)
            local open = 0

            g = g * g * (3.0 - 2.0 * g)

            for _, c in ipairs(list) do
                if not c.gone then
                    if not there(c) then
                        c.gone = true
                    else
                        local held = vector3(hand.x, hand.y, math.max(low, hand.z - UNDER_HAND)) + c.slot
                        local at = c.from + (held - c.from) * g
                        local near = math.sqrt((c.to.x - held.x) ^ 2 + (c.to.y - held.y) ^ 2)

                        for k, tower in ipairs(c.pile.towers) do Pile.move(tower, at + c.beside[k]) end

                        c.first = c.first or near
                        c.nearest = math.min(c.nearest, near)

                        if t >= PAY_OUT or (near > c.nearest + PAY_PAST and c.nearest < c.first - PAY_REACH) then
                            letGo(c)
                        else
                            open = open + 1
                        end
                    end
                end
            end

            if open == 0 then break end

            Wait(0)
        end

        for _, c in ipairs(list) do
            if not c.gone then letGo(c) end
        end

        local left = began + len - GetGameTimer()

        if left > 0 then Wait(left) end

        if rs.dealer == d and d.clip == clip then dealerPlay(rs, "clear_chips_outro") end
    end)
end

local function chipSound(at, what)
    TS.chips(at, what)
end

local function runRound(rs, play)
    local token = {}
    local t = play.times
    local result = math.floor(tonumber(play.result) or 0)
    local wins = betsOf(play.wins)
    local halves = betsOf(play.halves)
    local strikes = {}

    for index, strike in ipairs(play.strikes or {}) do
        strikes[index] = { n = math.floor(tonumber(strike.n) or 0), m = math.floor(tonumber(strike.m) or 0) }
    end

    local exit = R.exitOf(result)

    if not exit or type(t) ~= "table" then return end

    rs.token = token
    rs.playing = { startedAt = GetGameTimer() - math.max(0, tonumber(play.elapsed) or 0), times = t, wins = wins, halves = halves }

    local playing = rs.playing
    local startedAt = playing.startedAt
    local events = {}

    local function at(ms, run) events[#events + 1] = { at = ms, run = run } end

    at(0, function(late)
        hoverOff(rs)

        if late < CLIPS.no_more_bets then dealerPlay(rs, "no_more_bets", late / CLIPS.no_more_bets) end
        if late < 1000 then say(rs, "MINIGAME_DEALER_CLOSED_BETS") end
    end)

    for k, strike in ipairs(strikes) do
        at(R.strikeAt(k), function(late)
            strikeMark(rs, strike)

            if late < 600 then
                local x, y = R.cell(strike.n)

                bolt(rs, onFelt(rs, x, y))
            end
        end)
    end

    at(t.spin, function(late)
        if late >= R.TIME.intro then return end

        local out = late >= showBallMs()

        ballShown(rs, out)
        wheelPlay(rs, "intro_wheel", false, true, late / R.TIME.intro)
        ballPlay(rs, "intro_ball", false, true, late / R.TIME.intro)
        dealerPlay(rs, "spin_wheel", late / CLIPS.spin_wheel)

        if out then ballLoop(rs, true) end
    end)

    at(t.spin + showBallMs(), function()
        ballShown(rs, true)

        if GetGameTimer() - startedAt < t.exit then ballLoop(rs, true) end
    end)

    at(t.spin + R.TIME.intro, function(late)
        local span = R.TIME.loop * R.TIME.loops

        if late >= span then return end

        local phase = (late % R.TIME.loop) / R.TIME.loop

        ballShown(rs, true)
        wheelPlay(rs, "loop_wheel", true, false, phase)
        ballPlay(rs, "loop_ball", true, false, phase)
        ballLoop(rs, true)
    end)

    at(t.exit, function(late)
        local phase = math.min(0.999, late / R.EXIT_MS[exit])

        ballShown(rs, true)
        wheelPlay(rs, ("exit_%d_wheel"):format(exit), false, true, phase)
        ballPlay(rs, ("exit_%d_ball"):format(exit), false, true, phase)
        ballLoop(rs, false)

        if late < 500 then TS.entity(("dlc_vw_roulette_exit_%d"):format(exit), rs.state.table, EXIT_SOUNDS) end
    end)

    at(t.rest, function(late)
        local x, y = R.cell(result)

        rs.dolly = markAt(rs, DOLLY, x, y)

        local staked, back, spin, half = 0, 0, false, 0
        local mine = rs.me and rs.bets[rs.me] or {}

        for _, amount in pairs(mine) do staked = staked + amount end
        for _, amount in pairs(rs.me and playing.wins[rs.me] or {}) do back = back + amount end
        for _, amount in pairs(rs.me and playing.halves and playing.halves[rs.me] or {}) do half = half + amount end

        for _, strike in ipairs(strikes) do
            if strike.n == result and (mine[R.SIDE] or 0) > 0 and rs.linked then spin = true end
        end

        if spin then staked = staked - mine[R.SIDE] end

        rs.outcome = { n = result, staked = staked, net = back + half - staked, spin = spin, half = half }

        for _, mark in ipairs(rs.strikes) do
            if mark.n == result then mark.hit = true end
        end

        if late < 1500 then say(rs, "MINIGAME_ROULETTE_BALL_" .. R.label(result)) end
    end)

    at(t.collect, function(late)
        local losers = {}

        for key, have in pairs(rs.towers) do
            local won = playing.wins[have.seat] and playing.wins[have.seat][have.spot]
            local kept = playing.halves and playing.halves[have.seat] and playing.halves[have.seat][have.spot]

            if not won and kept and kept > 0 and kept < have.amount then
                local foot = onFelt(rs, have.x, have.y)

                losers[#losers + 1] = { x = have.x, y = have.y, pile = Pile.build({ foot }, facingOf(rs, have.seat), have.amount - kept) }
                Pile.clear(have.pile)
                have.pile, have.amount = Pile.build({ foot }, facingOf(rs, have.seat), kept), kept
            elseif not won then
                losers[#losers + 1] = have
                rs.towers[key] = nil
            end
        end

        local tray = onFelt(rs, TRAY[1], TRAY[2])
        local swept = 0

        for _, have in ipairs(losers) do swept = swept + TS.size(have.pile).count end

        local function off()
            for _, have in ipairs(losers) do Pile.clear(have.pile) end
        end

        local due = payoutsDue(rs, playing)

        if late < 500 and (#losers > 0 or due) then
            local d = rs.dealer
            local zone = #losers > 0 and zoneOf(losers) or nil

            if due and d then playing.toTray = token end

            CreateThread(function()
                dealerPlay(rs, "clear_chips_intro")
                Wait(CLIPS.clear_chips_intro)

                if rs.dealer ~= d or rs.token ~= token then
                    playing.toTray = nil
                    return off()
                end

                if zone then
                    dealerPlay(rs, zone)
                    TS.drag(tray, swept)

                    for _, have in ipairs(losers) do
                        glide(have.pile, tray, math.floor(CLIPS[zone] * SWEEP), function() Pile.clear(have.pile) end)
                    end

                    Wait(CLIPS[zone])

                    if rs.dealer ~= d or rs.token ~= token then
                        playing.toTray = nil
                        return
                    end
                end

                if due and d then
                    playing.atTray = token
                    d.busyUntil = math.max(d.busyUntil, startedAt + t.pay + 1000)
                else
                    dealerPlay(rs, "clear_chips_outro")
                end
            end)
        else
            for _, have in ipairs(losers) do
                if late < GLIDE then
                    glide(have.pile, tray, GLIDE - late, function() Pile.clear(have.pile) end)
                else
                    Pile.clear(have.pile)
                end
            end
        end
    end)

    at(t.pay, function(late)
        local tray = onFelt(rs, TRAY[1], TRAY[2])
        local pushed = 0
        local ride = {}

        for seat, spots in pairs(playing.wins) do
            for spot, back in pairs(spots) do
                local have = rs.towers[keyOf(seat, spot)]
                local profit = back - (have and have.amount or 0)

                if have and profit > 0 and have.pile.towers[1] then
                    local bet = have.pile.towers[1].base
                    local home = T.spot(rs.state, seat) or bet
                    local toward = H.norm(vector3(home.x - bet.x, home.y - bet.y, 0.0))
                    local to = bet + toward * PAID_BESIDE
                    local paid = { seat = seat, x = have.x, y = have.y }
                    local key = keyOf(seat, spot)
                    local CASH = casino.cashTables
                    local place = rs.state and rs.state.place
                    local cash = CASH ~= nil and place ~= nil and CASH.at(place) == true

                    local function join()
                        if rs.paid[key] ~= paid or rs.towers[key] ~= have or not rs.alive then return end

                        local foot = have.pile.towers[1] and have.pile.towers[1].base or bet

                        if paid.pile then Pile.clear(paid.pile) end

                        rs.paid[key] = nil
                        Pile.clear(have.pile)
                        have.pile, have.joined = Pile.build({ foot }, facingOf(rs, seat), back), back
                    end

                    if cash then to = bet + vector3(0.0, 0.0, have.pile.towers[1].height) end

                    rs.paid[key] = paid

                    if late < GLIDE then
                        paid.pile = Pile.build({ tray }, facingOf(rs, seat), profit)
                        pushed = pushed + TS.size(paid.pile).count
                        ride[#ride + 1] = { pile = paid.pile, to = to, x = have.x, key = key, paid = paid, after = cash and join or nil }
                    elseif cash then
                        join()
                    else
                        paid.pile = Pile.build({ to }, facingOf(rs, seat), profit)
                    end
                end
            end

            if seat == rs.me and late < 1000 then TS.front("DLC_VW_WIN_CHIPS") end
        end

        if pushed > 0 then TS.push(tray, pushed) end

        if #ride > 0 then
            payOut(rs, token, ride, late)
        elseif playing.atTray == token then
            dealerPlay(rs, "clear_chips_outro")
        end
    end)

    at(t.settle, function(late)
        local back = 0

        for _, list in ipairs({ rs.towers, rs.paid }) do
            for key, have in pairs(list) do
                list[key] = nil
                back = back + TS.size(have.pile).count

                local home = T.spot(rs.state, have.seat)

                if home and late < GLIDE then
                    glide(have.pile, home, GLIDE - late, function() Pile.clear(have.pile) end, "out")
                else
                    Pile.clear(have.pile)
                end
            end
        end

        if late < 500 and back > 0 then TS.push(onFelt(rs, LAYOUT_MID[1], LAYOUT_MID[2]), back) end
    end)

    table.sort(events, function(a, b) return a.at < b.at end)
    while rs.laying and rs.token == token do Wait(0) end

    for _, event in ipairs(events) do
        while rs.token == token and GetGameTimer() - startedAt < event.at do Wait(0) end

        if rs.token ~= token then return end

        local ok, err = pcall(event.run, GetGameTimer() - startedAt - event.at)

        if not ok then gg.print.error(("Roulette %d: %s"):format(rs.id, tostring(err))) end
    end
end

RegisterNetEvent("gg_casino:roulette:state", function(placeId, snap)
    local rs = live[tonumber(placeId)]

    if not rs or type(snap) ~= "table" then return end

    local fresh = snap.round ~= rs.round

    rs.phase = snap.phase
    rs.linked = snap.linked or nil
    rs.plain = snap.plain == true

    if type(snap.play) == "table" and type(snap.play.times) == "table" then
        rs.restAt = GetGameTimer() - (tonumber(snap.play.elapsed) or 0) + (tonumber(snap.play.times.rest) or 0)
    elseif snap.phase ~= "spinning" then
        rs.restAt = nil
    end
    rs.bets = betsOf(snap.bets)
    rs.min, rs.max, rs.sideMax = tonumber(snap.min), tonumber(snap.max), tonumber(snap.sideMax)
    rs.closesAt = tonumber(snap.closesIn) and GetGameTimer() + tonumber(snap.closesIn) or nil
    rs.history = type(snap.history) == "table" and snap.history or rs.history

    if type(snap.play) == "table" then
        if snap.round ~= rs.played then
            rs.played = snap.round
            rs.queue = {}
            clearRound(rs)
            layBets(rs)
            CreateThread(function() runRound(rs, snap.play) end)
        elseif rs.playing then
            rs.playing.wins = betsOf(snap.play.wins)
            rs.playing.halves = betsOf(snap.play.halves)
        end
    elseif fresh and (snap.phase == "betting" or snap.phase == "idle") then
        if rs.round and snap.phase == "betting" and rs.me then say(rs, "MINIGAME_DEALER_PLACE_BET") end

        rs.played = nil
        rs.queue = {}
        clearRound(rs)

        for key, have in pairs(rs.towers) do
            Pile.clear(have.pile)
            rs.towers[key] = nil
        end
    end

    rs.round = snap.round

    if snap.phase == "betting" or snap.phase == "idle" then layBets(rs) end
end)

local function answered(rs)
    table.remove(pending(rs), 1)
end

RegisterNetEvent("gg_casino:roulette:bets", function(placeId, seat, spots)
    local rs = live[tonumber(placeId)]

    seat = tonumber(seat)

    if not rs or not seat then return end
    if seat == rs.me then answered(rs) end

    rs.bets[seat] = spotsOf(spots)

    if rs.phase == "betting" then layBets(rs) end
end)

RegisterNetEvent("gg_casino:roulette:refused", function(placeId)
    local rs = live[tonumber(placeId)]

    if not rs then return end

    answered(rs)
    TS.front("DLC_VW_ERROR_MAX")
    TriggerServerEvent("gg_casino:roulette:want", rs.id)
end)

AddEventHandler("gg_casino:client:tablespin", function(tableId, hub, ms, face)
    local rs = live[tonumber(tableId)]

    if rs and hub then rs.spinView = { hub = hub, face = face, till = GetGameTimer() + math.max(0, tonumber(ms) or 0) } end
end)

local countsOf

local function preview(rs, s)
    local state = rs.state
    local entry = state.piles and state.piles[s.seat]

    if entry and not state.refreshing then
        Pile.clear(entry.pile)
        state.piles[s.seat] = nil
    end
end

local SPIN_BACK = 3.0

local function flatDir(from, to)
    return H.norm(vector3(to.x - from.x, to.y - from.y, 0.0))
end

local function viewFor(rs, s, ring)
    local now = GetGameTimer()

    local sv = rs.spinView

    if sv and now < sv.till then
        if sv.face then return "spin", sv.hub + H.norm(sv.face) * SPIN_BACK, sv.hub + UP * 0.2, 42.0 end

        return "spin", s.pos + UP * 1.35, sv.hub, 38.0
    end

    local p = rs.playing

    if p and rs.wheelAt and now >= p.startedAt + p.times.spin and now < p.startedAt + p.times.rest + 1500 then
        return "wheel", rs.wheelAt + flatDir(rs.wheelAt, s.pos) * 0.55 + UP * 0.6, rs.wheelAt, 45.0
    end

    if BOARD then
        local b = R.BOARD_VIEWS[s.seat] or R.BOARD_VIEWS[1]
        local focus = onFelt(rs, R.BOARD_FOCUS[1], R.BOARD_FOCUS[2])
        local eye = vector3(s.pos.x, s.pos.y, focus.z) + flatDir(s.pos, focus) * b.ahead + UP * b.up
        local d = focus - eye
        local pitch = math.atan(d.z, math.sqrt(d.x * d.x + d.y * d.y)) - math.rad(b.lift)
        local dir, turn = flatDir(eye, focus), math.rad(b.turn or 0.0)
        local c, sn = math.cos(turn), math.sin(turn)
        local ahead = vector3(dir.x * c - dir.y * sn, dir.x * sn + dir.y * c, 0.0) * math.cos(pitch) + UP * math.sin(pitch)

        return "board", eye, eye + ahead * 2.0, b.fov
    end

    if not ring then
        local t = R.TOP

        return "layout", onFelt(rs, t.aim[1], t.aim[2] - t.back) + UP * t.up, onFelt(rs, t.aim[1], t.aim[2]), t.fov
    end

    local v = R.VIEWS[s.seat] or R.VIEWS[1]
    local look = ring and v.ring or v
    local mid = onFelt(rs, LAYOUT_MID[1], LAYOUT_MID[2])
    local back = flatDir(mid, s.pos)
    local right = vector3(-back.y, back.x, 0.0)

    return "layout", mid + back * v.back + UP * v.up, mid + back * look.aim + right * look.lean, v.fov
end

local KEY = {
    again = 45,
    back = 26,
    spin = 22,
}

local PACE = { n = 15, ms = 1100 }

local DROPPED_MS = 8000

local function drain(rs)
    if rs.phase ~= "betting" then
        local lost = 0

        for _, out in ipairs(rs.outbox) do
            if out.name == "gg_casino:roulette:bet" then lost = lost + math.max(0, math.floor(tonumber(out.args[3]) or 0)) end
        end

        if lost > 0 then rs.dropped = { amount = lost, till = GetGameTimer() + DROPPED_MS } end

        rs.outbox = {}

        return true
    end

    local now = GetGameTimer()

    while rs.outbox[1] do
        if now - rs.pace.at >= PACE.ms then rs.pace.at, rs.pace.n = now, 0 end
        if rs.pace.n >= PACE.n then return false end

        local out = table.remove(rs.outbox, 1)

        rs.pace.n = rs.pace.n + 1
        TriggerServerEvent(out.name, table.unpack(out.args, 1, out.args.n))
    end

    return true
end

local function send(rs, name, ...)
    rs.outbox[#rs.outbox + 1] = { name = name, args = table.pack(...) }

    if drain(rs) or rs.draining then return end

    rs.draining = true

    CreateThread(function()
        while rs.alive and not drain(rs) do Wait(50) end

        rs.draining = false
    end)
end

local function cashHere(rs)
    local CASH = casino.cashTables
    local place = rs and rs.state and rs.state.place

    return CASH ~= nil and place ~= nil and CASH.at(place) == true
end

local function said(n)
    local dollars = math.floor(tonumber(n) or 0) * casino.chipKinds.unit()

    return gg.util.formatMoney(dollars)
end

local function chipsOf(s)
    local who = Seats.who(s.id)[s.seat]

    return who and who.chips or 0
end

local function freeOf(rs, s)
    return math.max(0, chipsOf(s) - inFlight(rs))
end

function countsOf(rs, s)
    local who = Seats.who(s.id)[s.seat]
    local flying = {}

    for _, action in ipairs(pending(rs)) do
        if action.kind == "bet" then flying[#flying + 1] = action end
    end

    return FS.counts(who, flying, rs.max or Pile.most("roulette"), #T.bank(rs.state, s.seat), rs.min), FS.counted(who)
end

local function mineOf(rs, s)
    return shownBets(rs)[s.seat] or {}
end

local function limitsOf(rs, spot)
    local least = math.max(1, math.floor(tonumber(rs.min) or 1))
    local most = tonumber(spot == R.SIDE and rs.sideMax or rs.max) or Pile.most("roulette")

    return least, most and math.max(least, math.floor(most)) or nil
end

local function roomOf(rs, s, spot)
    local least, most = limitsOf(rs, spot)
    local down = mineOf(rs, s)[spot] or 0
    local free = freeOf(rs, s)

    return math.max(1, least - down), math.min(most and most - down or free, free), down
end

local function chipAmount(rs, s, spot, chip)
    if not spot or not chip then return 0 end

    local low, high = roomOf(rs, s, spot)

    return Rack.amount(chip.value, low, high)
end

local function refusalOf(rs, s, spot, chip)
    local low = roomOf(rs, s, spot)

    if chip and math.max(low, chip.value) > freeOf(rs, s) then return lang:get(chip.cash and "cage_no_cash" or "rack_no_chips") end

    local _, most = limitsOf(rs, spot)

    if most then return lang:get("deck_help_max", cashHere(rs) and said(most) or FS.money(most)) end

    return lang:get("rack_over")
end

local function spotUnder(rs, s, input)
    local origin, dir = H.rayFrom(input)

    if not origin then return nil end

    local at = H.onPlane(origin, dir, onFelt(rs, LAYOUT_MID[1], LAYOUT_MID[2]), UP)

    if not at then return nil end

    local own = GetOffsetFromEntityGivenWorldCoords(rs.state.table, at.x, at.y, at.z)
    local spot = R.classify(own.x, own.y, s.seat)

    if spot == R.SIDE and not rs.linked then return nil end

    return spot
end

local function footOf(rs, seat, spot)
    local have = rs.towers[keyOf(seat, spot)]
    local tower = have and have.pile.towers[1]

    if tower then return tower.base + UP * tower.height end

    local seatsOn = { [seat] = true }

    for other, spots in pairs(shownBets(rs)) do
        if spots[spot] then seatsOn[other] = true end
    end

    return onFelt(rs, spotXY(spot, seat, seatsOn))
end

local function showGhost(rs)
    if not rs.ghost then return end

    Pile.clear(rs.ghost)
    rs.ghost, rs.ghostSig = nil, nil
end

local SEAT_DICT = "anim_casino_b@amb@casino@games@shared@player@"
local SEAT_IDLE = { male = "idle_cardgames", female = "female_idle_cardgames_var_03" }
local BET_CLIP = { dict = "anim_casino_b@amb@casino@games@blackjack@player", clip = "place_bet_small", out = 0.507, lets = 0.23 }

local function betClip(s, letGo)
    CreateThread(function()
        local waited = 0

        while s.settling and waited < 5000 do
            Wait(50)
            waited = waited + 50
        end

        if not Scene.load(BET_CLIP.dict) or Seats.at() ~= s.id or s.abort or s.leave then return letGo(nil) end

        local ped = PlayerPedId()
        local at, h = GetEntityCoords(ped), GetEntityHeading(ped)
        local turn = GetAnimInitialOffsetRotation(BET_CLIP.dict, BET_CLIP.clip, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2)
        local r = h - turn.z
        local start = GetAnimInitialOffsetPosition(BET_CLIP.dict, BET_CLIP.clip, 0.0, 0.0, 0.0, 0.0, 0.0, r, 0.0, 2)
        local token = {}

        s.gesture = token
        s.scene = Scene.play(at - start, vector3(0.0, 0.0, r), BET_CLIP.dict, BET_CLIP.clip, { hold = true })

        local scene = s.scene
        local id = Scene.here(scene)
        local began = GetGameTimer()

        while id and s.gesture == token and IsSynchronizedSceneRunning(id) and GetGameTimer() - began < 3000
            and GetSynchronizedScenePhase(id) < BET_CLIP.lets do
            Wait(0)
        end

        letGo(GetPedBoneCoords(ped, HAND_BONE, 0.0, 0.0, 0.0))

        Scene.wait(scene, BET_CLIP.out, 6000, function() return s.gesture == token end)
        if s.gesture ~= token or Seats.at() ~= s.id or s.abort or s.leave or not (s.pos and s.rot) then return end

        s.gesture = nil
        s.scene = Scene.play(s.pos, s.rot, SEAT_DICT, IsPedMale(ped) and SEAT_IDLE.male or SEAT_IDLE.female, { loop = true })
    end)
end

local function carry(rs, s, spot, amount, chip, parts)
    rs.carrying[spot] = (rs.carrying[spot] or 0) + amount

    local function go(hand)
        local to = footOf(rs, s.seat, spot)
        local from = hand and vector3(hand.x, hand.y, math.max(to.z, hand.z - UNDER_HAND)) or to + UP * 0.03
        local far = math.sqrt((to.x - from.x) ^ 2 + (to.y - from.y) ^ 2)
        local ms = math.floor(math.max(FLY_MS[1], math.min(FLY_MS[2], far / FLY_SPEED * 1000)))
        local flying = FS.flying(from, s.facing, amount, parts)

        glide(flying, to, ms, function()
            local size = TS.size(flying)

            Pile.clear(flying)

            local left = (rs.carrying[spot] or 0) - amount

            rs.carrying[spot] = left > 0 and left or nil

            if rs.alive then
                layBets(rs)
                chipSound(to, size)
            end
        end)
    end

    if rs.handBusy then
        rs.letGo[#rs.letGo + 1] = go

        return
    end

    rs.handBusy, rs.letGo = true, { go }

    betClip(s, function(hand)
        local all = rs.letGo or {}

        rs.handBusy, rs.letGo = nil, nil

        for _, each in ipairs(all) do each(hand) end
    end)
end

local function bet(rs, s, spot, amount, chip, parts)
    local queue = pending(rs)

    queue[#queue + 1] = { kind = "bet", to = spot, amount = amount, parts = parts, at = GetGameTimer() }
    send(rs, "gg_casino:roulette:bet", s.id, spot, amount, FS.list(parts))
    carry(rs, s, spot, amount, chip, parts)
end

local function chipsFor(want, counts, counted)
    if not counted then return want, nil end

    local parts, worth = FS.make(counts, want)

    return worth, parts
end

local function cashRange(rs, s)
    local least, most = limitsOf(rs, nil)

    most = most or least

    return least, most, math.max(least, math.min(most, freeOf(rs, s)))
end

local function pickedOf(pick)
    if pick.cash then return { value = pick.cash, cash = true, label = said(pick.cash) } end

    return pick.chips and pick.chips[pick.chip]
end

local function place(rs, s, pick, spot)
    local chip = pickedOf(pick)
    local amount = chipAmount(rs, s, spot, chip)

    if amount <= 0 then
        pick.line, pick.lineTill = refusalOf(rs, s, spot, chip), GetGameTimer() + LINE_MS
        TS.error()

        return false
    end

    local counts, counted = countsOf(rs, s)
    local parts = counted and FS.exact(counts, amount, chip and chip.value) or nil

    if counted then
        if not parts then
            pick.line, pick.lineTill = lang:get("rack_no_chips"), GetGameTimer() + LINE_MS
            TS.error()

            return false
        end
    end

    pick.line = nil
    showGhost(rs, s, nil, 0)
    bet(rs, s, spot, amount, chip, parts)
    layBets(rs)

    return true
end

local function inOrder(spots)
    local out = {}

    for spot in pairs(spots or {}) do out[#out + 1] = spot end

    table.sort(out)

    return out
end

local function repeatable(rs, spot)
    if spot == R.SIDE then return rs.linked ~= nil end

    return R.takes(spot)
end

local function again(rs, s, last)
    local any = false
    local counts, counted = countsOf(rs, s)

    for _, spot in ipairs(inOrder(last)) do
        if repeatable(rs, spot) then
            local low, high, down = roomOf(rs, s, spot)
            local want, parts = chipsFor(math.min(last[spot] - down, high), counts, counted)

            if want > 0 and want >= low then
                bet(rs, s, spot, want, nil, parts)
                any = true
            end
        end
    end

    if any then
        layBets(rs)
        TS.front("DLC_VW_BET_DOWN")
    end

    return any
end

local function double(rs, s)
    local mine = mineOf(rs, s)
    local any = false
    local counts, counted = countsOf(rs, s)

    for _, spot in ipairs(inOrder(mine)) do
        local low, high = roomOf(rs, s, spot)
        local want, parts = chipsFor(math.min(mine[spot], high), counts, counted)

        if want > 0 and want >= low then
            bet(rs, s, spot, want, nil, parts)
            any = true
        end
    end

    if any then
        layBets(rs)
        TS.front("DLC_VW_BET_DOWN")
    end

    return any
end

local function takeBack(rs, s, spot)
    if (mineOf(rs, s)[spot] or 0) <= 0 then return false end

    local queue = pending(rs)

    queue[#queue + 1] = { kind = "take", spot = spot, at = GetGameTimer() }
    send(rs, "gg_casino:roulette:take", s.id, spot, false)

    local key = keyOf(s.seat, spot)
    local have = rs.towers[key]
    local home = T.spot(rs.state, s.seat)

    if have then
        rs.towers[key] = nil

        if home then glide(have.pile, home, SLIDE, function() Pile.clear(have.pile) end, "out") else Pile.clear(have.pile) end
    end

    layBets(rs)

    return true
end

local function clear(rs, s)
    local any = false

    for _, spot in ipairs(inOrder(mineOf(rs, s))) do any = takeBack(rs, s, spot) or any end

    if any then TS.front("DLC_VW_BET_UP") end

    return any
end

local function missingOf(rs, s, last)
    local mine = mineOf(rs, s)

    for spot, amount in pairs(last or {}) do
        if repeatable(rs, spot) and amount > (mine[spot] or 0) then return true end
    end

    return false
end

local function lastNumbers(rs)
    local out = {}

    for i, h in ipairs(rs.history or {}) do
        local n = type(h) == "table" and tonumber(h.n)

        if i > 12 then break end
        if n then out[#out + 1] = { R.label(n), R.colour(n) } end
    end

    return out
end

local function rackOf(rs, s, pick, spot, hover, last)
    local free = freeOf(rs, s)
    local down = 0

    for _, amount in pairs(mineOf(rs, s)) do down = down + amount end

    local least, most = limitsOf(rs, nil)
    local room = free >= least and math.min(most or free, free) or 0

    local counts, counted = countsOf(rs, s)
    local now = GetGameTimer()
    local cash = cashHere(rs)

    if rs.closesAt and rs.closesAt > now and rs.clockRound ~= rs.round then rs.clockRound, rs.clockTotal = rs.round, rs.closesAt - now end

    local step = nil

    if cash then
        local low, high, top = cashRange(rs, s)
        local chip = pickedOf(pick)
        local sizes = casino.cashTables.nudges(low, high)
        local less, more = {}, {}

        for i = #sizes, 1, -1 do less[#less + 1] = { id = "less" .. i, label = "−" .. said(sizes[i]), off = not chip or chip.value <= low } end
        for i = 1, #sizes do more[#more + 1] = { id = "more" .. i, label = "+" .. said(sizes[i]), off = not chip or chip.value >= top } end

        step = {
            label = lang:get("table_stat_amount"),
            value = pick.typing and casino.seatLock.amountText(pick.typing) or chip and chip.label or said(0),
            typing = pick.typing ~= nil,
            limit = lang:get("deck_limit", said(low), said(high)),
            off = not chip or chip.value > room,
            why = chip and chip.value > room and "cash" or nil,
            less = less,
            more = more,
            max = { id = "max", label = lang:get("deck_max"), off = not chip or chip.value >= top },
        }
    end

    Rack.show({
        bar = true,
        wide = true,
        chips = not cash and Rack.held(pick.chips, room, counted and Rack.left(counts) or nil) or {},
        pick = not cash and pick.chip or nil,
        step = step,
        stat = { label = lang:get("deck_your_bet"), value = cash and said(down) or FS.money(down) },
        clock = Rack.clock("roulette", rs.closesAt, rs.clockTotal),
        acts = {
            { id = "clear", label = lang:get("rack_clear"), key = K.cap(KEY.back, "C"), off = down <= 0 },
            { id = "again", label = lang:get("rack_again"), key = K.cap(KEY.again, "R"), off = not missingOf(rs, s, last), small = true },
            { id = "double", label = lang:get("rack_double"), off = down <= 0 or free <= 0, small = true },
            { id = "help", label = "?", small = true },
        },
        hover = hover,
        last = lastNumbers(rs),
        lastLabel = lang:get("roulette_board_last"),
    })
end

local function canSpin(rs, s)
    if rs.phase ~= "betting" then return false end

    local down = 0

    for _, amount in pairs(mineOf(rs, s)) do down = down + amount end

    if down <= 0 then return false end

    local n = 0

    for _ in pairs(Seats.who(s.id)) do n = n + 1 end

    return n == 1
end

local function betWork(rs, s, pick, last, input)
    local cash = cashHere(rs)
    local game = cash and "roulette_cash" or "roulette"
    local low, high, top = nil, nil, nil

    local function setCash(value)
        value = math.max(low, math.min(top, math.floor(value)))

        if value ~= pick.cash then
            pick.cash = value
            Rack.pick(game, { value = value })
            TS.front("DLC_VW_BET_HIGHLIGHT")
        end
    end

    local function typeEnd(take)
        local t = pick.typing

        if not t then return true end

        pick.typing = nil
        casino.seatLock.typing(false)

        if not take or t.text == "" then return true end

        local unit = casino.chipKinds.unit()
        local dollars = tonumber(t.text) or 0
        local want = dollars // unit

        setCash(want)

        if pick.cash * unit == dollars then return true end

        TS.error()
        pick.typedWhy = {
            text = want < low and lang:get("deck_help_min", said(low)) or lang:get("deck_help_max", said(top)),
            till = GetGameTimer() + 2500,
        }

        return false
    end

    local stood = nil

    if cash then
        low, high, top = cashRange(rs, s)
        pick.chips = Rack.cash(low, high)
        pick.cash = math.max(low, math.min(top, pick.cash or Rack.kept(game) or low))

        local turn = 0

        if IsDisabledControlJustPressed(0, 172) then turn = 1 elseif IsDisabledControlJustPressed(0, 173) then turn = -1 end

        if pick.typing then
            pick.typedAt = GetFrameCount()

            local key = casino.seatLock.amount(pick.typing)

            if key == "enter" or turn ~= 0 then
                stood = typeEnd(true)
            elseif key == "cancel" or key == "lost" then
                typeEnd(false)
                TS.front("DLC_VW_BET_UP")
            end
        end

        if turn ~= 0 then
            local to = pick.cash

            if turn > 0 then
                for _, step in ipairs(pick.chips) do
                    if step.value > pick.cash then to = step.value break end
                end
            else
                for i = #pick.chips, 1, -1 do
                    if pick.chips[i].value < pick.cash then to = pick.chips[i].value break end
                end
            end

            setCash(to)
        end
    else
        pick.cash = nil
        pick.chips = Rack.chips(rs.max or Pile.most("roulette"))
        pick.chip = math.min(pick.chip or Rack.picked(game, pick.chips, rs.min), #pick.chips)

        local key = Rack.keyPick(pick.chips, pick.chip, 0)

        if key then
            pick.chip = key
            Rack.pick(game, pick.chips[key])
            TS.front("DLC_VW_BET_HIGHLIGHT")
        end
    end

    local over, what = Rack.hit(input)
    local spot = over == nil and spotUnder(rs, s, input) or nil

    if pick.typing and (input.pressed or input.drop) and not (over == "act" and what == "amount") then stood = typeEnd(true) end

    if input.pressed then
        local side, nth = tostring(what):match("^(%a+)(%d)$")

        if stood == false and spot then
            spot = nil
        elseif over == "chip" and not cash and pick.chips[what] then
            pick.chip = what
            Rack.pick(game, pick.chips[what])
            TS.front("DLC_VW_BET_HIGHLIGHT")
        elseif over == "act" then
            if cash and (side == "less" or side == "more") then
                local size = casino.cashTables.nudges(low, high)[tonumber(nth)]

                if size then setCash(pick.cash + (side == "more" and size or -size)) end
            elseif cash and what == "max" then
                setCash(top)
            elseif cash and what == "amount" and not pick.typing then
                if casino.seatLock and casino.seatLock.typing and casino.seatLock.typing(true) then
                    pick.typing, pick.typedAt, pick.typedWhy = { text = "" }, GetFrameCount(), nil
                    TS.front("DLC_VW_BET_HIGHLIGHT")
                else
                    TS.error()
                end
            elseif what == "again" then
                again(rs, s, last)
            elseif what == "double" then
                double(rs, s)
            elseif what == "clear" then
                clear(rs, s)
            elseif what == "help" then
                pick.barHelp = (pick.barHelp or 0) + 1
                TS.front("DLC_VW_BET_HIGHLIGHT")
            end
        elseif spot then
            place(rs, s, pick, spot)
        end
    elseif input.drop and spot then
        if takeBack(rs, s, spot) then TS.front("DLC_VW_BET_UP") end
    end

    if IsDisabledControlJustPressed(0, KEY.again) then
        again(rs, s, last)
    elseif IsDisabledControlJustPressed(0, KEY.back) then
        clear(rs, s)
    elseif IsDisabledControlJustPressed(0, KEY.spin) and canSpin(rs, s) then
        send(rs, "gg_casino:roulette:spin", rs.id)
        TS.front("DLC_VW_BET_HIGHLIGHT")
    end

    local amount = chipAmount(rs, s, spot, pickedOf(pick))

    pick.hint = spot and amount <= 0 and refusalOf(rs, s, spot, pickedOf(pick)) or nil

    if not pick.hint and spot and R.SPOTS[spot] and R.SPOTS[spot].even and R.surrender() then
        pick.hint = lang:get("roulette_board_half")
    end

    if not pick.hint and pick.typing then
        pick.hint = lang:get("deck_cash_typing")
    elseif not pick.hint and pick.typedWhy and GetGameTimer() < pick.typedWhy.till then
        pick.hint = pick.typedWhy.text
    end

    hoverOn(rs, spot, s.seat)
    showGhost(rs, s, spot, amount)
    H.cursor((spot or over == "chip" or over == "act") and "press" or nil)

    rackOf(rs, s, pick, spot, (over == "chip" or over == "act") and ("%s:%s"):format(over, tostring(what)) or nil, last)
end

local function ringWork(rs, s, pick, last, input)
    local counts, counted = countsOf(rs, s)
    local entry = rs.state.piles[s.seat]
    local down, now = 0, GetGameTimer()

    for _, amount in pairs(mineOf(rs, s)) do down = down + amount end

    local least, most = limitsOf(rs, nil)
    local free = freeOf(rs, s)

    FS.step(pick, {
        state = rs.state, seat = s.seat, screen = FS.spot("roulette", s.seat) ~= nil,
        counted = counted, counts = counts, towers = entry and entry.own and entry.pile.towers or nil,
        down = down, free = free, least = least, most = most or free,
        canAgain = missingOf(rs, s, last), canDouble = down > 0 and free > 0, canClear = down > 0,
        clock = rs.closesAt and rs.closesAt > now and { endsAt = rs.closesAt, total = math.max(rs.clockTotal or 0, rs.closesAt - now) } or nil,
        keys = KEY,
        under = function(at) return spotUnder(rs, s, at) end,
        room = function(spot)
            local low, high = roomOf(rs, s, spot)

            return low, high
        end,
        put = function(spot, amount, parts, value)
            bet(rs, s, spot, amount, value and { value = value } or nil, parts)
            layBets(rs)
        end,
        take = function(spot)
            if not takeBack(rs, s, spot) then return false end

            TS.front("DLC_VW_BET_UP")

            return true
        end,
        again = function() return again(rs, s, last) end,
        double = function() return double(rs, s) end,
        clear = function() return clear(rs, s) end,
        light = function(spot) hoverOn(rs, spot, s.seat) end,
        ghost = function(spot, amount) showGhost(rs, s, spot, amount or 0) end,
        help = { kind = "roulette", ctx = { least = least, linked = rs.linked ~= nil, plain = rs.plain == true } },
    }, input)
end

local function letGo(rs)
    hoverOff(rs)
    showGhost(rs, nil, nil, 0)
    Rack.hide()
    FS.hide()
end

local HINT_MS = 100

local function commas(n)
    local text, k = tostring(math.floor(tonumber(n) or 0)), 0

    repeat text, k = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0

    return text
end

local function stat(label, value)
    return { label = lang:get(label), value = value }
end

local function headOf(rs, down, free, now)
    local head = {}
    local outcome = rs.outcome
    local cash = cashHere(rs)
    local commas = cash and said or commas

    if rs.phase == "betting" or rs.phase == "idle" then
        head.kick = lang:get("felt_bet_kick", lang:get(rs.plain and "game_roulette_plain" or "game_roulette"), commas(rs.min or 0), commas(rs.max or 0))
        head.title = down > 0 and lang:get("felt_bet_down", commas(down)) or lang:get("felt_bet_title")

        if down == 0 and free <= 0 and cash then
            head.title, head.kick = lang:get("felt_no_cash"), nil
        elseif down == 0 and free <= 0 then
            head.title, head.kick = lang:get("felt_no_chips"), lang:get("felt_no_chips_kick")
        end

        if rs.closesAt and rs.closesAt > now then
            local key = ("bet:%s:%d"):format(tostring(rs.round), rs.closesAt)

            if rs.clockRound ~= rs.round then rs.clockRound, rs.clockTotal = rs.round, rs.closesAt - now end

            if not rs.clock or rs.clock.key ~= key then
                rs.clock = { key = key, left = rs.closesAt - now, total = math.max(rs.clockTotal, rs.closesAt - now) }
            end

            head.clock = rs.clock
        end
    elseif outcome then
        head.kick = lang:get("roulette_pocket_" .. R.colour(outcome.n), R.label(outcome.n))

        if outcome.spin then
            head.title, head.tone = outcome.net > 0 and lang:get("felt_won_and_spin", commas(outcome.net)) or lang:get("felt_won_spin"), "win"
        elseif outcome.staked == 0 then
            head.title = lang:get("felt_sat_out")
        elseif outcome.net > 0 then
            head.title, head.tone = lang:get("felt_won", commas(outcome.net)), "win"
        elseif outcome.net < 0 then
            head.title, head.tone = lang:get("felt_lost", commas(-outcome.net)), "bust"
        else
            head.title = lang:get("felt_even")
        end

        if (outcome.half or 0) > 0 then head.foot = lang:get("roulette_half_back", commas(outcome.half)) end
    else
        head.kick = down > 0 and lang:get("felt_bet_down", commas(down)) or lang:get("felt_sat_out")

        if rs.dropped and now < rs.dropped.till then head.foot = lang:get("roulette_dropped", commas(rs.dropped.amount)) end
        head.title = lang:get("roulette_spinning")
    end

    return head
end

local function panel(rs, s, pick)
    local now = GetGameTimer()
    local down = 0

    for _, amount in pairs(mineOf(rs, s)) do down = down + amount end

    local free = freeOf(rs, s)
    local head = headOf(rs, down, free, now)
    local rows = {}

    if cashHere(rs) then
        head.stats = { stat("table_stat_bet", said(down)), stat("table_stat_money", said(free)) }
    else
        head.stats = { stat("table_stat_bet", commas(down)), stat("table_stat_chips", commas(free)) }
    end

    if (rs.phase == "betting" or rs.phase == "idle") and not (down == 0 and free <= 0) then
        if pick.open and s.cam then
            rows[#rows + 1] = { keys = { ("1-%d"):format(math.min(#(pick.tray or {}), #Rack.KEYS)) }, text = lang:get("table_key_chip") }
            rows[#rows + 1] = { keys = { lang:get("key_click") }, text = lang:get("roulette_key_put") }

            if down > 0 then rows[#rows + 1] = { keys = { lang:get("key_right_click") }, text = lang:get("table_key_take") } end
        elseif pick.open then
            rows[#rows + 1] = { keys = { ("1-%d"):format(math.min(#(pick.chips or {}), #Rack.KEYS)) }, text = lang:get("table_key_chip") }
            rows[#rows + 1] = { keys = { lang:get("key_click") }, text = lang:get("roulette_key_put") }

            if down > 0 then rows[#rows + 1] = { keys = { lang:get("key_right_click") }, text = lang:get("table_key_take") } end
        end
    end

    rows[#rows + 1] = { keys = { lang:get("key_esc") }, text = lang:get("seat_key_stand") }

    local bar = not pick.ring and not BOARD
    local coach = (bar or FS.spot("roulette", s.seat)) and casino.tableHelp and casino.tableHelp.coach("roulette", pick, head, {
        rs = rs, down = down, free = free, open = pick.open and (bar or s.cam ~= nil), bar = bar,
    })

    if coach then
        head.foot = coach.foot

        if coach.title then head.kick, head.title, head.tone = coach.kick, coach.title, nil end
    end

    K.show(rows, nil, nil, head)
end

local function helpPage(rs, pick)
    local TH = casino.tableHelp
    local game = TH and TH.GAMES and TH.GAMES.roulette

    if not pick.barHelp or not game then return nil end

    local least = limitsOf(rs, nil)
    local pages = game.pages({ least = least, linked = rs.linked ~= nil, plain = rs.plain == true })
    local page = pages[pick.barHelp]

    if not page then
        pick.barHelp = nil

        return nil
    end

    local lines = {}

    for _, block in ipairs(page.blocks or {}) do
        local lead = block.lead

        if block.pockets then
            local numbers = {}

            for i, pocket in ipairs(block.pockets) do numbers[i] = pocket.n end

            lead = table.concat(numbers, " ")
        end

        if block.value then
            lines[#lines + 1] = { label = lead and (lead .. "  " .. block.text) or block.text, value = block.value }
        else
            lines[#lines + 1] = { label = lead or "", value = block.text }
        end
    end

    return {
        kick = ("%d / %d"):format(pick.barHelp, #pages), title = page.title, stats = lines,
        foot = ("? %s"):format(lang:get(pick.barHelp < #pages and "thelp_next" or "thelp_close")),
    }
end

local function barPanel(rs, s, pick)
    local down = 0

    for _, amount in pairs(mineOf(rs, s)) do down = down + amount end

    local first = cashHere(rs) and { keys = { K.cap(172, lang:get("key_up")), K.cap(173, lang:get("key_down")) }, text = lang:get("seat_key_amount") }
        or { keys = { ("1-%d"):format(math.min(#(pick.chips or {}), #Rack.KEYS)) }, text = lang:get("table_key_chip") }
    local rows = {
        first,
        { keys = { lang:get("key_click") }, text = lang:get("roulette_key_put") },
    }

    if down > 0 then rows[#rows + 1] = { keys = { lang:get("key_right_click") }, text = lang:get("table_key_take") } end
    if canSpin(rs, s) then rows[#rows + 1] = { keys = { K.cap(KEY.spin, "Space") }, text = lang:get("roulette_key_spin") } end

    rows[#rows + 1] = { keys = { lang:get("key_esc") }, text = lang:get("seat_key_stand") }

    local head = helpPage(rs, pick)

    if not head and casino.tableHelp then
        local coach = casino.tableHelp.coach("roulette", pick, {}, { rs = rs, down = down, free = freeOf(rs, s), open = true, bar = true })

        if coach then head = { kick = coach.kick, title = coach.title, foot = coach.foot } end
    end

    local line = pick.line and GetGameTimer() < (pick.lineTill or 0) and pick.line or nil
    local tone = line and "error" or nil

    if not line and pick.hint then line = pick.hint end

    K.show(rows, line, tone, head, nil, true)
end

local BOARD_SEND_MS = 50
local WHY_MS = 2500

local board = nil

local function chipKey(value, hand)
    return ("%d:%d"):format(math.floor(value or 0), math.floor(hand or 1))
end

local function trayChip(pick, value, hand)
    for _, chip in ipairs(pick.tray or {}) do
        if chip.value == value and (chip.hand or 1) == (hand or 1) then return chip end
    end
end

local function boardSpot(rs, spot)
    spot = tonumber(spot)
    spot = spot and math.floor(spot)

    if spot == R.SIDE then return rs.linked and spot or nil end

    return spot and R.takes(spot) and spot or nil
end

local function boardPick(rs, s, pick)
    local counts, counted = countsOf(rs, s)
    local left = {}

    for index, chip in ipairs(Pile.chips()) do left[chip.value] = counts[index] or 0 end

    local least, most = limitsOf(rs, nil)

    pick.tray = FS.tray(most or Pile.most("roulette"))

    if not trayChip(pick, pick.value, pick.hand) then
        local chip = FS.firstPick(pick, left, least)

        pick.value, pick.hand = chip and chip.value, chip and chip.hand
    end

    return left, counted
end

local function boardAmount(rs, s, spot, chip, left, counted)
    local low, high = roomOf(rs, s, spot)

    return FS.amountOf(chip, low, high, left, counted, freeOf(rs, s))
end

local function boardWhy(text)
    board.why, board.whyTill = text, GetGameTimer() + WHY_MS
    TS.error()
end

local function boardStatic(rs)
    local spots, zones, red = {}, {}, {}

    for id, spot in ipairs(R.SPOTS) do
        if not spot.off then
            spots[#spots + 1] = {
                id = id, kind = spot.kind, u = spot.u, v = spot.v, n = spot.numbers, pays = R.paysOf(spot.kind, rs.plain) or spot.pays,
                even = spot.even or nil,
            }
        end
    end

    for _, z in ipairs(R.zones()) do zones[#zones + 1] = { z.u0, z.v0, z.u1, z.v1, z.spot } end
    for n = 1, 36 do if R.colour(n) == "red" then red[#red + 1] = n end end

    return {
        grid = R.GRID, spots = spots, zones = zones, red = red, side = R.SIDE, zz = R.DOUBLE_ZERO, half = R.surrender(),
        words = {
            title = lang:get(rs.plain and "game_roulette_plain" or "game_roulette"), help = lang:get("roulette_board_help"), last = lang:get("roulette_board_last"),
            pays = lang:get("roulette_board_pays", "%s"), side = lang:get("thelp_title_strike_spin"),
            sideSub = lang:get("roulette_board_side"), bet = lang:get("deck_your_bet"), chips = lang:get("deck_your_chips"),
            again = lang:get("rack_again"), double = lang:get("rack_double"), clear = lang:get("rack_clear"),
            closed = lang:get("roulette_spinning"), waiting = lang:get("roulette_board_waiting"),
            stand = lang:get("seat_key_stand"), esc = lang:get("key_esc"),
            dozens = { lang:get("roulette_board_dozen1"), lang:get("roulette_board_dozen2"), lang:get("roulette_board_dozen3") },
            even = lang:get("roulette_board_even"), odd = lang:get("roulette_board_odd"), column = lang:get("roulette_board_column"),
            take = lang:get("roulette_board_take"), half = lang:get("roulette_board_half"),
        },
    }
end

local function boardView(rs, s, pick, last, left, counted, now)
    local open = rs.phase == "betting"
    local free = freeOf(rs, s)
    local least, most = limitsOf(rs, nil)
    local mine, down = {}, 0

    for spot, amount in pairs(mineOf(rs, s)) do
        if amount > 0 then
            down = down + amount
            mine[#mine + 1] = { spot, amount, "$" .. FS.short(amount) }
        end
    end

    local chips = {}

    for _, chip in ipairs(pick.tray) do
        local step = chip.value * (chip.hand or 1)
        local few = step > free or (counted and (left[chip.value] or 0) < (chip.hand or 1))

        chips[#chips + 1] = {
            key = chipKey(chip.value, chip.hand), value = chip.value, color = chip.color,
            face = chip.hand and ("×" .. commas(chip.hand)) or ("$" .. FS.short(chip.value)),
            count = counted and not chip.hand and commas(left[chip.value] or 0) or nil,
            off = (few or (most ~= nil and step > most)) or nil,
        }
    end

    local hover = nil
    local spot = open and board.hover or nil

    if spot then
        local amount, why = boardAmount(rs, s, spot, trayChip(pick, pick.value, pick.hand), left, counted)

        hover = { spot = spot, ok = amount > 0, text = amount > 0 and FS.money(amount) or why or lang:get("rack_over") }
    end

    local history = lastNumbers(rs)
    local head = headOf(rs, down, free, now)

    return {
        open = open, pick = pick.value and chipKey(pick.value, pick.hand) or nil, chips = chips, mine = mine,
        bet = FS.money(down), have = FS.money(free), limit = lang:get("deck_limit", FS.money(least), FS.money(most or free)),
        canAgain = open and missingOf(rs, s, last), canDouble = open and down > 0 and free > 0, canClear = open and down > 0,
        linked = rs.linked ~= nil, hover = hover, last = history,
        head = { kick = head.kick, title = head.title, tone = head.tone }, clock = open and head.clock or nil,
        waiting = open and not head.clock or nil,
        why = board.why and now < (board.whyTill or 0) and board.why or nil,
    }
end

local function boardDo(rs, s, pick, last, ask, left, counted)
    local spot = boardSpot(rs, ask.spot)

    if ask.kind == "pick" then
        local chip = trayChip(pick, tonumber(ask.value), tonumber(ask.hand))

        if chip then
            pick.value, pick.hand = chip.value, chip.hand
            TS.front("DLC_VW_BET_HIGHLIGHT")
        end
    elseif ask.kind == "put" and spot then
        local chip = trayChip(pick, tonumber(ask.value), tonumber(ask.hand)) or trayChip(pick, pick.value, pick.hand)

        if chip then pick.value, pick.hand = chip.value, chip.hand end

        local amount, why, parts = boardAmount(rs, s, spot, chip, left, counted)

        if amount > 0 then
            board.why = nil
            showGhost(rs, s, nil, 0)
            bet(rs, s, spot, amount, { value = chip.value }, parts)
            layBets(rs)
        else
            boardWhy(why or lang:get("rack_over"))
        end
    elseif ask.kind == "take" and spot then
        if takeBack(rs, s, spot) then TS.front("DLC_VW_BET_UP") end
    elseif ask.kind == "act" then
        local any = nil

        if ask.id == "again" then any = again(rs, s, last) elseif ask.id == "double" then any = double(rs, s) elseif ask.id == "clear" then any = clear(rs, s) end
        if any == false then TS.error() end
    end
end

local function boardFocus(on)
    if board.focus == on then return end

    board.focus = on
    SetNuiFocus(on, on)

    if on then SetNuiFocusKeepInput(false) end
end

local function boardClose()
    if not board then return end

    local rs = board.rs

    if board.focus then SetNuiFocus(false, false) end

    board = nil
    SendNUIMessage({ action = "roulette:close" })

    if rs then
        hoverOff(rs)
        showGhost(rs, nil, nil, 0)
    end
end

local function boardWork(rs, s, pick, last)
    if not board then
        board = { inbox = {}, sentAt = 0, focus = false, dirty = true }
        SendNUIMessage({ action = "roulette:open", data = boardStatic(rs) })
    end

    board.rs, board.s, board.pick, board.last = rs, s, pick, last

    local open = rs.phase == "betting"

    boardFocus(open)

    local left, counted = boardPick(rs, s, pick)

    while board.inbox[1] do
        local ask = table.remove(board.inbox, 1)

        if open then
            boardDo(rs, s, pick, last, ask, left, counted)
            left, counted = boardPick(rs, s, pick)
        end

        board.dirty = true
    end

    local spot = open and board.hover or nil
    local amount = spot and boardAmount(rs, s, spot, trayChip(pick, pick.value, pick.hand), left, counted) or 0

    hoverOn(rs, spot, s.seat)
    showGhost(rs, s, spot, amount)

    local now = GetGameTimer()

    if not board.dirty and now - board.sentAt < BOARD_SEND_MS then return end

    local view = boardView(rs, s, pick, last, left, counted, now)
    local body = json.encode(view)

    board.dirty, board.sentAt = false, now

    if body == board.sent then return end

    board.sent = body
    SendNUIMessage({ action = "roulette:view", data = view })
end

local function boardAsk(kind)
    return function(data, cb)
        cb({ ok = true })

        if board and type(data) == "table" then
            data.kind = kind
            board.inbox[#board.inbox + 1] = data
        end
    end
end

RegisterNUICallback("roulette_put", boardAsk("put"))
RegisterNUICallback("roulette_take", boardAsk("take"))
RegisterNUICallback("roulette_act", boardAsk("act"))
RegisterNUICallback("roulette_pick", boardAsk("pick"))

RegisterNUICallback("roulette_hover", function(data, cb)
    cb({ ok = true })

    if not board or not board.rs then return end

    local spot = type(data) == "table" and boardSpot(board.rs, data.spot) or nil

    if spot ~= board.hover then board.hover, board.dirty = spot, true end
end)

RegisterNUICallback("roulette_leave", function(_, cb)
    cb({ ok = true })

    if board then Seats.stand(false) end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() and board and board.focus then SetNuiFocus(false, false) end
end)

local function work(s)
    local view, rs = nil, nil
    local pick = {}
    local last, wasBetting = nil, false
    local lostAt = nil
    local greeted = false
    local hintAt = 0

    local ring = RING and not BOARD and FS.can()
    local keysUp = true

    pick.ring = ring
    H.reset(0.5, 0.62)

    while Seats.at() == s.id and not s.abort do
        local input

        if not BOARD and not ring and casino.seatLock then casino.seatLock.hold(0, true) end

        if BOARD then
            input = H.input(true)
        elseif s.cam and view == "layout" then
            input = FS.input(s)
        else
            local spinning = rs ~= nil and (rs.phase == "spinning" or rs.phase == "paused")

            input = H.input(view == "wheel" or view == "spin" or spinning)
        end

        local state = P.drawn(s.id)
        local now = state and state.roulette

        local mine = now and now.bets and now.bets[s.seat]
        local inPlay = now ~= nil and now.phase == "spinning" and now.restAt ~= nil and GetGameTimer() < now.restAt
            and mine ~= nil and next(mine) ~= nil
        local esc = casino.escape.step(s, input.cancel, inPlay, "round")

        if esc == "forfeit" or esc == "stand" or s.leave then break end

        if now ~= rs then
            if rs then letGo(rs) end

            boardClose()
            rs = now
        end

        if rs then
            rs.me = s.seat

            if not greeted then
                greeted = true
                say(rs, "MINIGAME_DEALER_GREET")
            end

            local want, eye, aim, fov = viewFor(rs, s, ring)

            local cam = H.view.cam()

            if view and not (cam and DoesCamExist(cam) and IsCamRendering(cam)) then
                lostAt = lostAt or GetGameTimer()

                if GetGameTimer() - lostAt > 1000 then
                    H.view.close(0)
                    view, lostAt = nil, nil
                end
            else
                lostAt = nil
            end

            if want ~= view then
                if not (want == "layout" and ring and FS.open(s, eye, aim, fov, { body = false })) then
                    FS.leave(s)
                    H.view.open(eye, aim, fov, view and 700 or 900)
                end

                view = want
            end

            FS.frame(s)

            if wasBetting and rs.phase ~= "betting" then
                local mine = rs.bets[s.seat]

                if mine and next(mine) then
                    last = {}

                    for spot, amount in pairs(mine) do last[spot] = amount end
                end
            end

            wasBetting = rs.phase == "betting"
            pick.open = rs.phase == "betting" and want == "layout"

            TS.clock("roulette", tostring(rs.round), rs.phase == "betting" and rs.closesAt or nil)

            local boarding = BOARD and want == "board" and (rs.phase == "betting" or rs.phase == "idle")

            if boarding then
                boardWork(rs, s, pick, last)
            elseif BOARD then
                boardClose()
                letGo(rs)
            elseif pick.open and s.cam then
                ringWork(rs, s, pick, last, input)
            elseif pick.open then
                betWork(rs, s, pick, last, input)
            else
                letGo(rs)
                H.cursor(nil)
            end

            if pick.typing and pick.typedAt ~= GetFrameCount() then
                pick.typing = nil
                casino.seatLock.typing(false)
            end

            preview(rs, s)

            local barUp = not BOARD and pick.open and not s.cam

            if boarding then
                if keysUp then K.hide() end

                keysUp = false
            elseif GetGameTimer() >= hintAt then
                hintAt, keysUp = GetGameTimer() + HINT_MS, true

                if barUp then
                    barPanel(rs, s, pick)
                else
                    pick.barHelp = nil
                    panel(rs, s, pick)
                end
            end
        else
            K.hide()
            Rack.hide()
            boardClose()
        end

        Wait(0)
    end

    K.hide()
    boardClose()

    if rs then
        letGo(rs)
        FS.unpile(rs.state, s.seat)
        rs.me = nil
    end

    Rack.hide()
    FS.done()
    if casino.seatLock and casino.seatLock.pointing() then casino.seatLock.off() end
    H.outline(nil)
    H.cursor(nil)
end

Seats.games = Seats.games or {}
Seats.games.roulette = work

local function attach(state)
    local place = state.place
    local rs = {
        id = place.id, state = state, alive = true, bets = {}, towers = {}, paid = {}, strikes = {}, queue = {},
        carrying = {}, outbox = {}, pace = { at = 0, n = 0 },
    }

    state.roulette = rs
    live[place.id] = rs

    Scene.load(TABLE_DICT)

    TS.bank()
    RequestNamedPtfxAsset(BOLT.asset)
    RequestNamedPtfxAsset(SPARKS.asset)

    local bone = GetEntityBoneIndexByName(state.table, "Roulette_Wheel")

    rs.wheelAt = bone ~= -1 and GetWorldPositionOfEntityBone(state.table, bone) or P.toWorld(place, -0.74, 0.45, 1.0)

    rs.ball = P.object(BALL, rs.wheelAt, place.h)

    if rs.ball then
        FreezeEntityPosition(rs.ball, false)
        SetEntityHasGravity(rs.ball, false)
        SetEntityCollision(rs.ball, false, false)
        ballShown(rs, false)
    end

    spawnDealer(rs)
    CreateThread(function() dealerIdle(rs) end)
    TriggerServerEvent("gg_casino:roulette:want", place.id)
end

local function detach(state)
    local rs = state.roulette

    if not rs then return end

    rs.alive = false
    state.roulette = nil

    if live[rs.id] == rs then live[rs.id] = nil end

    clearRound(rs)
    hoverOff(rs)
    Pile.clear(rs.ghost)
    rs.ghost, rs.ghostSig = nil, nil

    for key, have in pairs(rs.towers) do
        Pile.clear(have.pile)
        rs.towers[key] = nil
    end

    P.delete(rs.ball)

    if rs.dealer and DoesEntityExist(rs.dealer.ped) then DeletePed(rs.dealer.ped) end

    rs.dealer = nil
end

CreateThread(function()
    T = casino.tables

    local base = P.handlers.roulette

    if not base then return end

    local handler = {}

    function handler.spawn(place)
        local state = base.spawn(place)

        if state then attach(state) end

        return state
    end

    function handler.changed(place, state, old)
        base.changed(place, state, old)
    end

    function handler.despawn(place, state)
        detach(state)
        base.despawn(place, state)
    end

    P.handlers.roulette = handler

    for id, place in pairs(P.each()) do
        local state = place.kind == "roulette" and P.drawn(id)

        if state and state.table and not state.roulette then attach(state) end
    end
end)
