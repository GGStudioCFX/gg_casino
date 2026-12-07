casino = casino or {}

local P = casino.places
local H = casino.hands
local Scene = casino.scene
local MS = casino.machines

local Play = {}

casino.machinePlay = Play

local DICTS = { male = "anim_casino_a@amb@casino@games@slots@male", female = "anim_casino_a@amb@casino@games@slots@female" }
local ENTER = { "enter_left", "enter_right", "enter_left_short", "enter_right_short" }

local IDLE = { "base_idle_a", "base_idle_b", "base_idle_c", "base_idle_d", "base_idle_e" }
local IDLE_BET = { "betidle_idle_a", "betidle_idle_b", "betidle_idle_c" }
local SPINNING = { "spinning_a", "spinning_b", "spinning_c" }

local HOLD_KEYS = { 157, 158, 160, 164, 165 }

local BET_UP, BET_DOWN = 172, 173

local HELP_KEY, PAGE_BACK, PAGE_ON = 74, 174, 175

local INSERT_KEY = 38

local REACT = {
    small   = { "win_a", "win_b", "win_c", "win_d" },
    nice    = { "win_a", "win_b", "win_c", "win_d" },
    big     = { "win_e", "win_f", "win_g" },
    mega    = { "win_big_a", "win_big_b", "win_big_c" },
    epic    = { "win_big_a", "win_big_b", "win_big_c" },
    jackpot = { "win_big_a", "win_big_b", "win_big_c" },
    lose    = { "lose_a", "lose_b", "lose_c" },
}

local PULL = 0.07

local PULL_HAND = {
    [DICTS.male] = {
        betidle_pull_spin_a = { grab = 598, bottom = 1202 },
        betidle_pull_spin_b = { grab = 833, bottom = 1294 },
        pull_spin_a = { grab = 764, bottom = 1269 },
        pull_spin_b = { grab = 930, bottom = 1233 },
    },
    [DICTS.female] = {
        betidle_pull_spin_a = { grab = 469, bottom = 736 },
        betidle_pull_spin_b = { grab = 532, bottom = 1165 },
        pull_spin_a = { grab = 399, bottom = 831 },
        pull_spin_b = { grab = 366, bottom = 732 },
    },
}

local LEVER_PULL = { [DICTS.male] = "betidle_pull_spin_a", [DICTS.female] = "betidle_pull_spin_a" }
local PULL_FRESH = 2500
local ANSWER_MS = 6000
local SHIFT = 21
local REFUSED_MS = 6000
local PRESS_RATE = 1.4
local SIT_RATE, SIT_VIEW, SIT_DOWN = 1.35, 0.45, 0.97
local STAND_RATE, STAND_VIEW, STAND_OFF = 1.5, 0.3, 0.7
local LOSE_REACT = 0.2
local INSERT_KVP = "gg_casino_insert"
local FRONTEND = "dlc_vw_table_games_frontend_sounds"

local function uiSound(own, gta, set)
    local A = casino.machineAudio

    if A and A.ui and A.ui(own) then return end

    casino.tableSound.front(gta, set or FRONTEND)
end

local HELD_MS = casino.starfall.DROP_EVERY
local REPRESS_MS = 600

local PRESSES = {
    { arm = 3, hand = 18905, tip = 4170, touch = vector3(-0.202, -0.278, 0.976), plain = { "press_betone_a" }, betting = { "betidle_press_betone_a", "betidle_press_betone_b", "betidle_press_betone_c" } },
    { arm = 3, hand = 18905, tip = 4170, touch = vector3(-0.114, -0.294, 0.958), plain = { "press_betmax_a" }, betting = { "betidle_press_betmax_a", "betidle_press_betmax_b", "betidle_press_betmax_c" } },
    { arm = 4, hand = 57005, tip = 64097, touch = vector3(0.212, -0.272, 0.965), plain = { "press_spin_a", "press_spin_b" }, betting = { "betidle_press_spin_a", "betidle_press_spin_b", "betidle_press_spin_c" } },
}

local TOUCH = {
    press_betmax_a         = vector3(-0.163, -0.270, 0.983),
    betidle_press_betmax_a = vector3(-0.152, -0.290, 0.975),
    betidle_press_betmax_b = vector3(-0.115, -0.288, 0.958),
    betidle_press_betmax_c = vector3(-0.119, -0.282, 0.971),
    press_spin_a           = vector3(0.205, -0.300, 0.965),
    press_spin_b           = vector3(0.199, -0.257, 0.966),
    betidle_press_spin_a   = vector3(0.212, -0.271, 0.965),
    betidle_press_spin_b   = vector3(0.200, -0.261, 0.961),
    betidle_press_spin_c   = vector3(0.195, -0.261, 0.956),
}

local GUIDE = { ON_KEY = { [3] = vector3(0.0, -0.030, 0.012), [4] = vector3(-0.010, -0.030, 0.012) }, NEAR = 0.015, REACH = 0.10, IN_MS = 100, OUT_MS = 200 }

local CAP = vector3(0.0, 0.0, 0.014)

local playing = nil
local endMove

function Play.busy()
    return playing ~= nil
end

function Play.pullOf(placeId)
    local s = playing

    if not (s and s.id == placeId and s.pull) then return nil end

    local pull = s.pull

    s.pull = nil

    if GetGameTimer() - pull.at > PULL_FRESH then return nil end

    return pull
end

function Play.at()
    return playing and playing.id or nil
end

function Play.seatAt(placeId)
    return playing and playing.id == placeId and playing.seat or nil
end

local function alive(s)
    return function() return playing == s and not s.abort and not IsEntityDead(PlayerPedId()) end
end

local function pick(list)
    return list[math.random(1, #list)]
end

local function cab(s)
    return casino.machineCabinet.get(s.id)
end

local function viewOf(s)
    local c = cab(s)

    return c and c.seats[s.seat] or nil
end

local function hasLever(s)
    local c = cab(s)
    local def = c and MS.CABINETS[c.cabinet]

    return def ~= nil and def.lever == true
end

local function spinsBy(s, name)
    if name == "spin" then return true end

    local c = cab(s)
    local def = c and MS.CABINETS[c.cabinet]
    local own = def and def.buttons and def.buttons[name]

    return own ~= nil and own.spin == true
end

local function spinButtonAt(s, name)
    local c = cab(s)

    if not name or name == "spin" or not c then return nil end

    local at, top = casino.machineCabinet.buttonAt(c, name)

    return at and at + vector3(0.0, 0.0, top or 0.014) or nil, at
end

local function streams(s)
    local c = cab(s)
    local def = c and MS.CABINETS[c.cabinet]

    return def ~= nil and def.stream == true
end

local function heldOf(s)
    local c = cab(s)
    local def = c and MS.CABINETS[c.cabinet]

    return def and def.held or HELD_MS
end

local function blendsOf(name)
    if name:find("^press_bet") then return 4.0, -8.0 end
    if name:find("^betidle_press_bet") then return 8.0, -8.0 end
    if name:find("press_spin") then return 8.0, -4.0 end

    return 2.0, -1.5
end

local function rateOf(name)
    return name:find("press_") and PRESS_RATE or 1.0
end

local function clip(s, name, loop)
    local blendIn, blendOut = blendsOf(name)

    if s.move and (name:find("press") or name:find("pull") or name:find("^win") or name:find("^lose")) then endMove(s) end

    s.scene = Scene.play(s.at, s.rot, s.dict, name, { hold = not loop, loop = loop == true, blendIn = blendIn, blendOut = blendOut, rate = rateOf(name) })
    s.clip = name
    s.clipAt = GetGameTimer()

    return s.scene
end

local function phase(s)
    local id = s.scene and NetworkGetLocalSceneFromNetworkId(s.scene) or -1

    if id == -1 then return nil end
    if not IsSynchronizedSceneRunning(id) then return 1.0 end

    return GetSynchronizedScenePhase(id)
end

local function done(s, upto)
    local now = phase(s)

    if now then return now >= (upto or 0.97) end

    return GetGameTimer() - (s.clipAt or 0) > 4000
end

local function idle(s)
    clip(s, pick(s.betting and IDLE_BET or IDLE))
    s.action = nil
end

local function rigOf(s)
    local c = cab(s)
    local def = c and MS.CABINETS[c.cabinet]
    local panel = c and MS.PANELS[c.layout]

    return {
        look = def and def.view and def.view.look,
        deck = panel and vector3(0.0, panel.y - 0.01, panel.z) or nil,
        dot = true,
        lock = true,
        yaw = 100.0,
        settling = function() return s.settling == true end,
        still = function() return s.clip ~= nil and (s.clip:find("press", 1, true) ~= nil or s.clip:find("pull", 1, true) ~= nil) end,
        out = STAND_VIEW,

        point = function(at)
            local now = cab(s)

            return now and casino.machineCabinet.seatPoint(now, s.seat, at.x, at.y, at.z) or nil
        end,

        top = function()
            local now = cab(s)
            local top = now and MS.CABINETS[now.cabinet] and MS.CABINETS[now.cabinet].top

            if not top then return nil end

            return P.toWorld(now.place, top.eye.x, top.eye.y, top.eye.z), P.toWorld(now.place, top.look.x, top.look.y, top.look.z), top.fov
        end,

        screen = function(px, py)
            local now = cab(s)
            local at = now and MS.screenPoint(now.family or now.cabinet, px, py, true)

            return at and casino.machineCabinet.seatPoint(now, s.seat, at.x, at.y, at.z) or nil
        end,
    }
end

local FEATURE_AT = {
    titan_isle = { roar = { 384, 480 }, wheel_start = { 384, 480 } },
}

local function look(s, where, at)
    local V = casino.seatView

    if not V then return end
    if where ~= "screen" then return V.show(s, where == "top") end

    local point = s.cam and s.cam.rig.screen and s.cam.rig.screen(at[1], at[2])

    if point then V.show(s, true, point) end
end

local function lookBack(s, ms)
    local token = {}

    s.lookToken = token

    SetTimeout(ms, function()
        if playing == s and s.lookToken == token then look(s, "seat") end
    end)
end

local function bets(s)
    local view = viewOf(s)

    return view and view.bets or {}
end

local function betAt(s, level)
    for _, entry in ipairs(bets(s)) do
        if entry.level == level then return entry.bet end
    end

    return nil
end

local function levelIndex(s)
    for i, entry in ipairs(bets(s)) do
        if entry.level == s.level then return i end
    end

    return 1
end

local function setLevel(s, level, max)
    if level == s.level or not betAt(s, level) then return end

    local c = cab(s)
    local was = tonumber(betAt(s, s.level)) or 0

    s.level = level
    s.betting = true

    if c then
        local view = c.seats[s.seat]
        local own = max and "max_bet" or (tonumber(betAt(s, level)) or 0) < was and "bet_down" or "bet_up"

        view.level = level
        casino.machineCabinet.page(c, s.seat, { t = "bet", value = betAt(s, level), level = level })
        casino.machineCabinet.ui(c, s.seat, own, max and "place_max_bet" or "place_bet")
        CreateThread(function() casino.machineCabinet.buttons(c, s.seat) end)
    end

    TriggerServerEvent("gg_casino:machines:level", s.id, level)
end

local guided

local function bet(s, name)
    local list = bets(s)
    local i = levelIndex(s)
    local c = cab(s)
    local to

    if name == "betdown" and i > 1 then
        to = list[i - 1].level
    elseif name == "betup" and i < #list then
        to = list[i + 1].level
    elseif name == "max" and #list > 0 then
        to = list[#list].level
    else
        if name ~= "max" then uiSound("error", "DLC_VW_ERROR_MAX") end

        return
    end

    local button = MS.BUTTONS[name]

    guided(s, button.at.x, button.at + CAP)

    if c then casino.machineCabinet.press(c, s.seat, name) end

    setLevel(s, to, name == "max")
    s.action = "bet"
    s.spinAfter = name == "max" and not hasLever(s)
end

local function spin(s, pulled, name)
    s.run, s.refused, s.spinAt, s.pressedAt = nil, nil, GetGameTimer(), GetGameTimer()

    if pulled then
        local name = s.betting and (LEVER_PULL[s.dict] or LEVER_PULL[DICTS.male]) or pick({ "pull_spin_a", "pull_spin_b" })
        local hands = PULL_HAND[s.dict] or PULL_HAND[DICTS.male]
        local hand, now, c = hands[name] or hands.betidle_pull_spin_a, GetGameTimer(), cab(s)

        clip(s, name)
        s.pull = { at = now, bottomAt = now + hand.bottom, clip = name }

        if c then casino.machineParts.pull(c, now + hand.grab, hand.bottom - hand.grab) end

        local part = c and MS.PARTS[c.cabinet]
        local lever = part and part.lever

        s.leverHand = lever and lever.ball and { clip = name, at = now, grab = hand.grab, bottom = hand.bottom, ball = lever.ball, r = lever.r or 0.035 } or nil

        TriggerServerEvent("gg_casino:machines:spin", s.id, s.level, true, hand.bottom, hand.bottom - hand.grab)
        s.sent = true
    else
        local onto, at = spinButtonAt(s, name)

        if onto then
            guided(s, at.x, onto)
        else
            clip(s, s.betting and pick({ "betidle_press_spin_a", "betidle_press_spin_b", "betidle_press_spin_c" }) or pick({ "press_spin_a", "press_spin_b" }))
        end

        s.sent = false
    end

    s.spinButton = not pulled and name or nil
    s.action = "spin"
end

local function press(s, name)
    local c = cab(s)
    local now = GetGameTimer()
    local onto, at = spinButtonAt(s, name)

    if onto then
        if now - (s.pressedAt or 0) >= REPRESS_MS then guided(s, at.x, onto) end

        casino.machineCabinet.press(c, s.seat, name)
    elseif not hasLever(s) then
        if not (s.clip and s.clip:find("press_spin") and now - (s.clipAt or 0) < REPRESS_MS) then
            clip(s, s.betting and pick({ "betidle_press_spin_a", "betidle_press_spin_b", "betidle_press_spin_c" }) or pick({ "press_spin_a", "press_spin_b" }))
        end

        if c then casino.machineCabinet.press(c, s.seat, "spin") end
    end

    s.pressedAt = now

    TriggerServerEvent("gg_casino:machines:press", s.id)
end

local function react(s, round)
    local tier = round.tier

    if (tonumber(round.win) or 0) <= 0 or not REACT[tier] then
        if math.random() > LOSE_REACT then return idle(s) end

        tier = "lose"
    end

    clip(s, pick(REACT[tier]))
    s.action = "react"
end

local function settle(s)
    if s.action then
        if not done(s, s.action == "react" and 0.95 or 0.9) then return end

        if s.spinAfter then
            s.spinAfter = nil

            return spin(s, false)
        end

        return idle(s)
    end

    if s.clip and done(s, 0.98) then idle(s) end
end

local function spinning(s)
    local ped = PlayerPedId()

    if not s.sent and (HasAnimEventFired(ped, joaat("start_spin")) or done(s, 0.42)) then
        s.sent = true

        local c = cab(s)

        if c then casino.machineCabinet.press(c, s.seat, s.spinButton or "spin") end

        TriggerServerEvent("gg_casino:machines:spin", s.id, s.level, false)
    end

    if s.refused or GetGameTimer() - s.spinAt > ANSWER_MS then return idle(s) end

    if s.clip and not s.clip:find("^spinning") and done(s, 0.95) then clip(s, pick(SPINNING), true) end
end

local PARTS_MS = 150
local UNDER_MS = 100

local function gatherParts(s)
    local c = cab(s)

    if not c then return {} end

    local parts = casino.machineCabinet.buttonParts(c, s.seat)

    local reels = c.f7 or c.s3k

    if reels and reels.leverEntity then parts[#parts + 1] = { entity = reels.leverEntity, pad = 0.02, name = "lever" } end

    for _, part in ipairs(casino.machineCabinet.mouthParts(c, s.seat)) do parts[#parts + 1] = part end

    return parts
end

local function partsOf(s)
    local now = GetGameTimer()

    if s.parts and now < s.partsAt then return s.parts end

    s.parts, s.partsAt = gatherParts(s), now + PARTS_MS

    return s.parts
end

local function screenUnder(s, input)
    local c = cab(s)
    local family = c and (c.vegas and c.family or c.cabinet)

    if not (family and MS.SCREENS[family] and MS.TOUCH[s.game]) then return nil end

    local origin, dir = H.rayFrom(input)
    local ox, oy, oz = casino.machineCabinet.toSeat(c, s.seat, origin)
    local tx, ty, tz = casino.machineCabinet.toSeat(c, s.seat, origin + dir)

    return (MS.screenTarget(s.game, family, ox, oy, oz, tx - ox, ty - oy, tz - oz))
end

local function underStands(s, input, parts, now)
    local u = s.under

    if not u or u.parts ~= parts or now >= u.till or input.pressed or input.released then return false end
    if u.x ~= input.x or u.y ~= input.y then return false end

    local cam, rot = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)

    return u.cx == cam.x and u.cy == cam.y and u.cz == cam.z and u.rx == rot.x and u.ry == rot.y and u.rz == rot.z
end

local function underOf(s, input)
    local parts = partsOf(s)
    local now = GetGameTimer()

    if underStands(s, input, parts, now) then return s.under.over end

    local u = s.under or {}
    local cam, rot = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)

    s.under = u
    u.parts, u.till, u.x, u.y = parts, now + UNDER_MS, input.x, input.y
    u.cx, u.cy, u.cz, u.rx, u.ry, u.rz = cam.x, cam.y, cam.z, rot.x, rot.y, rot.z
    u.over, u.screen = H.under(input, parts), false

    return u.over
end

local function screenOf(s, input)
    local u = s.under

    if not u or u.screen == false then
        local target = screenUnder(s, input)

        if u then u.screen = target or nil end

        return target
    end

    return u.screen
end

local function aim(s, target)
    target = target or false

    if s.aimed == target then return end

    s.aimed = target

    local c = cab(s)

    if c then casino.machineCabinet.page(c, s.seat, { t = "aim", target = target }) end
end

local function insertStep(s)
    local steps = MS.insertSteps()

    s.insertAt = math.max(1, math.min(#steps, s.insertAt or MS.INSERT_FIRST))

    return steps[s.insertAt], #steps
end

local function turnInsert(s, by)
    local _, count = insertStep(s)
    local at = math.max(1, math.min(count, s.insertAt + by))

    if at == s.insertAt then return uiSound("error", "DLC_VW_ERROR_MAX") end

    s.insertAt = at
    SetResourceKvpInt(INSERT_KVP, at)
    uiSound(by > 0 and "bet_up" or "bet_down", by > 0 and "DLC_VW_BET_UP" or "DLC_VW_BET_DOWN")
end

local function showInsert(s, on)
    local step = on and insertStep(s) or false

    if s.insertShown == step then return end

    local c = cab(s)

    if not c then return end

    s.insertShown = step
    casino.machineCabinet.page(c, s.seat, { t = "insert", credits = step or nil, all = step == MS.INSERT_ALL, card = s.overCard == true })
end

local function feed(s, name)
    local c = cab(s)

    if not c then return nil end

    if name == "bill" and IsDisabledControlPressed(0, SHIFT) then name = "ticket" end

    TriggerServerEvent("gg_casino:machines:money", s.id, name, c.layout, (name == "bill" or name == "card") and (insertStep(s)) or nil)

    return name
end

local function mouthX(s, name)
    local c = cab(s)
    local mouth = c and (c.vegas and MS.MOUTHS.vegas or MS.MOUTHS.riser)[name]

    return mouth and mouth.x or nil
end

function guided(s, x, onto)
    local best = PRESSES[1]

    for _, press in ipairs(PRESSES) do
        if math.abs(press.touch.x - (x or 0.0)) < math.abs(best.touch.x - (x or 0.0)) then best = press end
    end

    local name = pick(s.betting and best.betting or best.plain)
    local c = cab(s)

    clip(s, name)
    s.guide = nil

    if onto and c then
        local point = casino.machineCabinet.seatPoint
        local to = onto + GUIDE.ON_KEY[best.arm]
        local touch = TOUCH[name] or best.touch

        s.guide = {
            clip = name, arm = best.arm, hand = best.hand, tip = best.tip, touch = touch, at = GetGameTimer(),
            by = point(c, s.seat, to.x, to.y, to.z) - point(c, s.seat, touch.x, touch.y, touch.z),
        }
    end
end

local function reach(s, x, onto)
    if s.run or s.action == "spin" then return end

    guided(s, x, onto)
    s.action = "press"
end

local function smooth(t)
    t = math.max(0.0, math.min(1.0, t))

    return t * t * (3.0 - 2.0 * t)
end

local function guide(s)
    local g = s.guide

    if not g then return end

    local c = cab(s)

    if not c or s.clip ~= g.clip then
        s.guide = nil

        return
    end

    local ped = PlayerPedId()
    local x, y, z = casino.machineCabinet.toSeat(c, s.seat, GetPedBoneCoords(ped, g.tip, 0.0, 0.0, 0.0))
    local near = 1.0 - smooth((#(vector3(x, y, z) - g.touch) - GUIDE.NEAR) / GUIDE.REACH)
    local to = GetPedBoneCoords(ped, g.hand, 0.0, 0.0, 0.0) + g.by * (near * smooth((GetGameTimer() - g.at) / GUIDE.IN_MS))

    SetIkTarget(ped, g.arm, 0, 0, to.x, to.y, to.z, 0, 0, GUIDE.OUT_MS)
end

local LEVER_IK = {
    arm = 4, shoulder = 40269, elbow = 28252, hand = 57005, middle = 58868, index = 58867, little = 58870,
    PALM = 0.022, MID = 0.055, PASSES = 3, LEAD = 300, HOLD = 120, OUT = 300,
}

local function armTo(sh, el, wr, to)
    local upper, fore = #(el - sh), #(wr - el)
    local dir = H.norm(to - sh)
    local reach = math.max(0.05, math.min(#(to - sh), (upper + fore) * 0.999))
    local plane = H.norm(H.cross(H.norm(wr - sh), el - sh))
    local bend = H.norm(plane - dir * H.dot(plane, dir))
    local out = (upper * upper - fore * fore + reach * reach) / (2.0 * reach)
    local elbow = sh + dir * out + H.norm(H.cross(bend, dir)) * math.sqrt(math.max(0.0, upper * upper - out * out))

    return elbow, sh + dir * reach, plane, bend
end

local function turned(v, from, plane, to, plane2)
    local x1, x2 = H.norm(from), H.norm(to)
    local z1, z2 = H.norm(H.cross(x1, plane)), H.norm(H.cross(x2, plane2))
    local y1, y2 = H.cross(z1, x1), H.cross(z2, x2)

    return x2 * H.dot(v, x1) + y2 * H.dot(v, y1) + z2 * H.dot(v, z1)
end

local function palmOn(ped, ball, r)
    local function bone(tag) return GetPedBoneCoords(ped, tag, 0.0, 0.0, 0.0) end

    local sh, el, wr = bone(LEVER_IK.shoulder), bone(LEVER_IK.elbow), bone(LEVER_IK.hand)
    local along = H.norm(bone(LEVER_IK.middle) - wr)
    local palm = H.norm(H.cross(H.norm(bone(LEVER_IK.index) - bone(LEVER_IK.little)), along))
    local to = ball - palm * (r + LEVER_IK.PALM) - along * LEVER_IK.MID

    for _ = 1, LEVER_IK.PASSES do
        local elbow, wrist, plane, bend = armTo(sh, el, wr, to)

        to = ball - turned(palm, wr - el, plane, wrist - elbow, bend) * (r + LEVER_IK.PALM) - turned(along, wr - el, plane, wrist - elbow, bend) * LEVER_IK.MID
    end

    return to
end

local function leverHand(s)
    local h = s.leverHand

    if not h then return end

    local c = cab(s)
    local parts = c and (c.s3k or c.f7)
    local lever = parts and parts.leverEntity
    local t = GetGameTimer() - h.at
    local held = h.bottom + LEVER_IK.HOLD

    if s.clip ~= h.clip or not (lever and DoesEntityExist(lever)) or t > held + LEVER_IK.OUT then
        s.leverHand = nil

        return
    end

    local w = t < held and smooth((t - h.grab + LEVER_IK.LEAD) / LEVER_IK.LEAD) or 1.0 - smooth((t - held) / LEVER_IK.OUT)

    if w <= 0.0 then return end

    local ped = PlayerPedId()
    local hand = GetPedBoneCoords(ped, LEVER_IK.hand, 0.0, 0.0, 0.0)

    if t <= h.bottom or not h.to then h.to = palmOn(ped, GetOffsetFromEntityInWorldCoords(lever, 0.0, 0.0, h.ball), h.r) end

    local to = hand + (h.to - hand) * w

    SetIkTarget(ped, LEVER_IK.arm, 0, 0, to.x, to.y, to.z, 0, 0, 100)
end

local ARMS = {
    left  = { arm = 3, hand = 18905, tip = 4170, hip = 58271, knee = 63931, side = -1.0 },
    right = { arm = 4, hand = 57005, tip = 64097, hip = 51826, knee = 36864, side = 1.0 },
}

local HAND = {
    PINCH = 0.045, LINE = 0.04, PUSH = 0.05, LIFT = vector3(0.0, -0.10, 0.03),
    POCKET = { along = 0.65, up = 0.09, out = 0.07 }, POCKET_AT = vector3(0.17, -0.45, 0.80),
    BODY = { bone = 24817, front = 0.16, female = 0.20, across = 0.13 },
    GRIP = vector3(0.0, 0.085, -0.02), GRIP_LEAST = 0.04, GRIP_MOST = 0.16,
    UNDER = 0.90, OUT_MS = 250,
    MS = {
        pocket = 380, pick = 110, line = 420, meet = 160, push = 300, answer = 700, off = 200, back = 420,
        grab = 160, pinch = 100, pull = 260, away = 380, refused = 260,
    },
}

local PRINTED_MS = 1300
local TAKE_WAIT_MS = 10000

local function seatAt(s, at)
    local c = cab(s)

    if not c or not at then return nil end

    local x, y, z = casino.machineCabinet.toSeat(c, s.seat, at)

    return vector3(x, y, z)
end

local function worldAt(s, p)
    local c = cab(s)

    return c and casino.machineCabinet.seatPoint(c, s.seat, p.x, p.y, p.z) or nil
end

local function boneAt(s, bone)
    return seatAt(s, GetPedBoneCoords(PlayerPedId(), bone, 0.0, 0.0, 0.0))
end

local function gripOf(s, arm)
    local hand, tip = boneAt(s, arm.hand), boneAt(s, arm.tip)
    local grip = hand and tip and tip - hand

    if not grip or #grip < HAND.GRIP_LEAST or #grip > HAND.GRIP_MOST then return HAND.GRIP end

    return grip
end

local function pocketOf(s, arm)
    local fallback = vector3(HAND.POCKET_AT.x * arm.side, HAND.POCKET_AT.y, HAND.POCKET_AT.z)
    local hip, knee = boneAt(s, arm.hip), boneAt(s, arm.knee)

    if not hip or not knee or #(knee - hip) < 0.25 or #(knee - hip) > 0.7 then return fallback end

    local at = hip + (knee - hip) * HAND.POCKET.along + vector3(HAND.POCKET.out * arm.side, 0.0, HAND.POCKET.up)

    return #(at - fallback) < 0.35 and at or fallback
end

local function bellyOf(s)
    local spine = boneAt(s, HAND.BODY.bone)

    if not spine or spine.y < -1.2 or spine.y > -0.3 or spine.z < 0.4 or spine.z > 1.3 then return nil end

    return { x = spine.x, y = spine.y + (IsPedMale(PlayerPedId()) and HAND.BODY.front or HAND.BODY.female) }
end

local function along(a, via, b, u)
    if not via then return a + (b - a) * u end

    local c, k = via * 2.0 - (a + b) * 0.5, 1.0 - u

    return a * (k * k) + c * (2.0 * u * k) + b * (u * u)
end

local function overDeck(a, b)
    return vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, math.max(a.z, b.z) + 0.05)
end

local function moveOf(s, kind, mouth, money)
    local arm = mouth.x >= 0.0 and ARMS.right or ARMS.left
    local tip = boneAt(s, arm.tip)

    if not tip then return nil end

    return {
        kind = kind, money = money, arm = arm, grip = gripOf(s, arm), belly = bellyOf(s), pocket = pocketOf(s, arm),
        lift = tip + HAND.LIFT, under = mouth.z < HAND.UNDER, rest = tip, from = tip, now = tip, at = GetGameTimer(), i = 1,
    }
end

local function holdMoney(s, m)
    local money = m.as or m.money
    local held = casino.machineCabinet.HELD[money]
    local token = {}

    m.making = token

    CreateThread(function()
        local c = cab(s)
        local at = c and held and worldAt(s, m.now)
        local entity = at and casino.machineCabinet.object(held.model, at, c.place.h)

        if not entity then return end

        SetEntityCollision(entity, false, false)

        if s.move ~= m or m.making ~= token or m.dropped then return P.delete(entity) end

        if (m.as or m.money) ~= money then
            P.delete(entity)

            return holdMoney(s, m)
        end

        m.prop, m.propKind, m.held = entity, money, true
    end)
end

local function dropMoney(m)
    m.making, m.held = nil, false

    if m.prop then P.delete(m.prop) end

    m.prop = nil
end

local function placeHeld(s, m)
    local entity = m.prop

    if not m.held or not entity or not DoesEntityExist(entity) then return end

    local held = casino.machineCabinet.HELD[m.propKind or m.money]
    local at = held and worldAt(s, m.now + vector3(0.0, held.back - HAND.PINCH, 0.0))

    if at then SetEntityCoordsNoOffset(entity, at.x, at.y, at.z, false, false, false) end
end

local function append(m, strokes)
    for _, stroke in ipairs(strokes) do m.strokes[#m.strokes + 1] = stroke end
end

local function feedMove(s, money)
    local c = cab(s)
    local mouth = c and casino.machineCabinet.mouth(c, "bill")
    local held = casino.machineCabinet.HELD[money]
    local m = mouth and held and moveOf(s, "feed", mouth, money)

    if not m then return nil end

    local ms = HAND.MS
    local at = mouth - vector3(0.0, held.long - HAND.PINCH, 0.0)
    local line = at + vector3(0.0, -HAND.LINE, 0.015)
    local pushed = at + vector3(0.0, HAND.PUSH, 0.0)
    local up = not m.under and vector3((m.pocket.x + line.x) * 0.5, line.y - 0.12, math.max(m.pocket.z, line.z) + 0.05) or nil
    local home = m.under and m.lift or nil

    m.strokes = {
        { ms = ms.pocket, to = m.pocket, via = m.lift, done = function() holdMoney(s, m) end },
        { ms = ms.pick, to = m.pocket },
        { ms = ms.line, to = line, via = up },
        { ms = ms.meet, to = at },
        { ms = ms.push, to = pushed },
        {
            ms = ms.answer, to = pushed,
            wait = function() return m.answer ~= nil end,
            done = function()
                local now = cab(s)

                if m.answer == "in" and now then
                    m.swallowed = true
                    m.held = false
                    casino.machineCabinet.swallow(now, s.seat, m.propKind or money, m.prop)
                    m.prop, m.making = nil, nil

                    return append(m, {
                        { ms = ms.off, to = pushed + vector3(0.0, -0.07, 0.03) },
                        { ms = ms.back, to = "rest", via = home },
                    })
                end

                m.answer = m.answer or "out"

                append(m, {
                    { ms = ms.refused, to = line },
                    { ms = ms.line, to = m.pocket, via = up, done = function() dropMoney(m) end },
                    { ms = ms.back, to = "rest", via = m.lift },
                })
            end,
        },
    }

    return m
end

local function takeMove(s)
    local c = cab(s)
    local ticket = c and c.seats[s.seat] and c.seats[s.seat].ticket
    local mouth = c and casino.machineCabinet.mouth(c, "ticket")
    local held = casino.machineCabinet.HELD.ticket

    if not ticket or not mouth or not DoesEntityExist(ticket.entity) then return nil end

    local m = moveOf(s, "take", mouth, "ticket")

    if not m then return nil end

    local ms = HAND.MS
    local grab = mouth - vector3(0.0, held.long - HAND.PINCH, 0.0)
    local line = grab + vector3(0.0, -HAND.LINE, 0.02)
    local pulled = grab + vector3(0.06 * m.arm.side, -0.05, 0.04)

    m.ticket = ticket
    m.strokes = {
        { ms = ms.line, to = line, via = m.under and m.lift or overDeck(m.from, line) },
        { ms = ms.grab, to = grab },
        {
            ms = ms.pinch, to = grab,
            done = function()
                local now = cab(s)

                if not now or now.seats[s.seat].ticket ~= ticket or not DoesEntityExist(ticket.entity) then return end

                m.prop, m.propKind, m.held = ticket.entity, "ticket", true
            end,
        },
        { ms = ms.pull, to = pulled },
        {
            ms = ms.away, to = m.pocket, via = not m.under and vector3(pulled.x, pulled.y - 0.08, pulled.z) or nil,
            done = function()
                local now = cab(s)

                m.prop, m.held, m.pocketed = nil, false, true

                if now and now.seats[s.seat].ticket == ticket then
                    casino.machineCabinet.takeTicket(now, s.seat)
                    casino.machineCabinet.ui(now, s.seat, "card_1", "place_bet", 6)
                end
            end,
        },
        { ms = ms.back, to = "rest", via = m.lift },
    }

    return m
end

endMove = function(s)
    local m = s.move

    if not m then return end

    s.move = nil
    m.dropped = true

    local c = cab(s)

    if m.kind == "feed" then
        dropMoney(m)

        if m.answer == "in" and not m.swallowed and c then casino.machineCabinet.feed(c, s.seat, m.as or m.money) end
    elseif m.kind == "take" and not m.pocketed then
        if m.held and c and c.seats[s.seat].ticket == m.ticket then
            casino.machineCabinet.takeTicket(c, s.seat)
            casino.machineCabinet.ui(c, s.seat, "card_1", "place_bet", 6)
        elseif not m.held then
            s.takeDue = GetGameTimer() + 600
            s.takeUntil = s.takeUntil or (GetGameTimer() + TAKE_WAIT_MS)
        end
    end
end

local function startMove(s, m)
    if not m then return false end

    s.move = m
    s.guide = nil

    return true
end

local function feedByHand(s, money)
    if s.move or s.run or s.action ~= nil then return end

    startMove(s, feedMove(s, money))
end

local function insertCash(s)
    local money = feed(s, "bill")

    if money == "bill" or money == "ticket" then feedByHand(s, money) end
end

local function takeByHand(s)
    local c = cab(s)

    if s.move and s.move.kind == "take" then return end

    if not s.move and not s.run and s.action == "press" then
        local now = GetGameTimer()

        s.takeDue, s.takeUntil = now, now + TAKE_WAIT_MS

        return
    end

    s.takeDue, s.takeUntil = nil, nil

    if not s.move and not s.run and s.action == nil and startMove(s, takeMove(s)) then return end
    if not c then return end

    casino.machineCabinet.takeTicket(c, s.seat)
    casino.machineCabinet.ui(c, s.seat, "card_1", "place_bet", 6)
end

local function autoTake(s, roundOn)
    local now = GetGameTimer()

    if not s.takeDue or now < s.takeDue then return end

    local c = cab(s)
    local ticket = c and c.seats[s.seat] and c.seats[s.seat].ticket

    if now > (s.takeUntil or 0) then
        s.takeDue, s.takeUntil = nil, nil

        return
    end

    if not ticket or s.move or roundOn or s.action ~= nil or s.spinAfter then return end

    s.takeDue, s.takeUntil = nil, nil
    startMove(s, takeMove(s))
end

local function moveFrame(s)
    local m = s.move

    if not m then return end

    if not cab(s) then return endMove(s) end

    local now = GetGameTimer()
    local stroke = m.strokes[m.i]

    while stroke do
        local over = now - m.at >= stroke.ms

        if stroke.wait and stroke.wait(m) then over = true end
        if not over then break end

        m.from = stroke.to == "rest" and m.rest or stroke.to
        m.at, m.i = now, m.i + 1

        if stroke.done then stroke.done(m) end
        if s.move ~= m then return end

        stroke = m.strokes[m.i]
    end

    if not stroke then
        s.move = nil
        m.dropped = true

        if m.kind == "feed" then dropMoney(m) end

        return
    end

    local to = stroke.to == "rest" and m.rest or stroke.to
    local wrist = along(m.from, stroke.via, to, smooth((now - m.at) / stroke.ms)) - m.grip
    local belly = m.belly

    if belly and math.abs(wrist.x - belly.x) < HAND.BODY.across and wrist.y < belly.y then wrist = vector3(wrist.x, belly.y, wrist.z) end

    m.now = wrist + m.grip

    local target = worldAt(s, wrist)

    if target then SetIkTarget(PlayerPedId(), m.arm.arm, 0, 0, target.x, target.y, target.z, 0, 0, HAND.OUT_MS) end

    placeHeld(s, m)
end

function Play.fed(placeId, seat, from)
    local s = playing
    local m = s and s.move

    if not m or m.kind ~= "feed" or m.answer or s.id ~= placeId or s.seat ~= seat then return false end

    m.answer = "in"

    if from ~= (m.as or m.money) then
        m.as = from

        if m.held then
            dropMoney(m)
            holdMoney(s, m)
        end
    end

    return true
end

function Play.noticed(placeId, seat)
    local s = playing
    local m = s and s.move

    if m and m.kind == "feed" and not m.answer and s.id == placeId and s.seat == seat then m.answer = "out" end
end

function Play.printed(placeId, seat)
    local s = playing

    if not s or s.id ~= placeId or s.seat ~= seat then return end

    local now = GetGameTimer()

    s.takeDue, s.takeUntil = now + PRINTED_MS, now + PRINTED_MS + TAKE_WAIT_MS
end

local function reading(s)
    local view = viewOf(s)
    local help = view and view.floor and view.floor.help

    return help ~= nil and (tonumber(help.page) or 0) > 0
end

local function deckButton(s, name)
    local c = cab(s)
    local at, cap = nil, nil

    if c then at, cap = casino.machineCabinet.buttonAt(c, name) end
    if not at then return end

    TriggerServerEvent("gg_casino:machines:deck", s.id, name, c.layout)
    casino.machineCabinet.press(c, s.seat, name)
    reach(s, at.x, at + (cap and vector3(0.0, 0.0, cap) or CAP))
end

local function bankCard(s)
    local wallet = casino.machineNear and casino.machineNear.wallet(s.id) or {}

    return wallet.bank == true
end

local function handsFree(s, over, input, target)
    if target and not over then
        if input.pressed then
            TriggerServerEvent("gg_casino:machines:touch", s.id, target)
            reach(s)
        end

        return true
    end

    if over and (over.name == "bill" or over.name == "card") then
        if over.name == "bill" or bankCard(s) then
            s.overBill, s.overCard = true, over.name == "card"

            if (input.wheel or 0) ~= 0 then turnInsert(s, input.wheel) end
        end

        if input.pressed then
            local money = feed(s, over.name)

            if money == "bill" or money == "ticket" then feedByHand(s, money) else reach(s, mouthX(s, over.name)) end
        end

        return true
    end

    if over and over.name == "ticket" then
        if input.pressed then takeByHand(s) end

        return true
    end

    return false
end

local function meterShort(s, roundOn, dealt)
    if roundOn or dealt then return false end

    local c = cab(s)
    local view = c and c.seats[s.seat]
    local meter = view and view.floor and view.floor.credits
    local bet = betAt(s, s.level)

    return meter ~= nil and bet ~= nil and (tonumber(meter.value) or 0) < bet
end

local HINTS_MS = 100

local function hints(s, roundOn, dealt, spinKey)
    local K = casino.keys

    if not K then return end

    local now = GetGameTimer()

    if now < (s.hintsAt or 0) then return end

    s.hintsAt = now + HINTS_MS

    local refused = s.refusedAt and GetGameTimer() - s.refusedAt < REFUSED_MS
    local wallet = s.overBill and not s.overCard and casino.machineNear and casino.machineNear.wallet(s.id) or nil
    local slipRow = wallet ~= nil and (tonumber(wallet.slips) or 0) > 0
    local insert = MS.realistic() and meterShort(s, roundOn, dealt)
    local realistic = MS.realistic()
    local moved = casino.seatLock and casino.seatLock.version and casino.seatLock.version() or 0
    local sig = ("%s|%s|%s|%s|%s|%s|%s|%s|%s"):format(tostring(roundOn), tostring(dealt), tostring(spinKey), tostring(s.action == "spin"), tostring(refused and s.refusedAt), tostring(slipRow), tostring(insert), tostring(realistic), tostring(moved))

    if sig == s.hintSig then return end

    s.hintSig = sig

    local spinText = streams(s) and "seat_key_drop" or (roundOn and "seat_key_skip" or (dealt and (spinKey or "seat_key_draw") or (hasLever(s) and "seat_key_pull" or "seat_key_spin")))
    local rows = {
        { keys = { K.cap(22, lang:get("key_space")) }, text = lang:get(spinText), off = s.action == "spin" or insert },
        { keys = { K.cap(BET_UP, lang:get("key_up")), K.cap(BET_DOWN, lang:get("key_down")) }, text = lang:get("seat_key_bet"), off = roundOn or dealt },
        { keys = { lang:get("key_esc") }, text = lang:get("seat_key_stand") },
    }

    local c = cab(s)
    if c and casino.machineCabinet.buttonAt(c, "help") then
        table.insert(rows, #rows, { keys = { K.cap(HELP_KEY, "H") }, text = lang:get("seat_key_help") })
    end

    if realistic then
        table.insert(rows, #rows, { keys = { K.cap(INSERT_KEY, "E") }, text = lang:get("seat_key_insert"), off = s.action == "spin" })
    end

    if slipRow then table.insert(rows, #rows, { keys = { K.cap(SHIFT, lang:get("key_shift")), lang:get("key_click") }, text = lang:get("seat_key_slip") }) end

    local line, tone = nil, nil

    if refused then
        line, tone = lang:get(s.refusedKey or "machine_closed"), "error"
    elseif insert then
        local c = cab(s)

        line = lang:get(c and c.place and c.place.house and "seat_line_insert_bill" or "seat_line_insert")
    end

    K.show(rows, line, tone)
end

local SLOT_FLASH = { rgb = { 61, 255, 124 }, range = 0.16, low = 0.6, high = 8.0, ms = 900, out = 0.035 }

local function flashSlot(s, roundOn, dealt)
    if s.action == "spin" or not meterShort(s, roundOn, dealt) then return end

    local c = cab(s)
    local m = (c.vegas and MS.MOUTHS.vegas or MS.MOUTHS.riser).bill
    local at = c.vegas and casino.machineCabinet.seatPoint(c, s.seat, m.x, m.y - SLOT_FLASH.out, m.z)
        or casino.machineCabinet.seatPoint(c, s.seat, m.x, m.y, m.z + SLOT_FLASH.out)
    local k = 0.5 + 0.5 * math.sin(GetGameTimer() / SLOT_FLASH.ms * 2.0 * math.pi)
    local rgb = SLOT_FLASH.rgb

    DrawLightWithRange(at.x, at.y, at.z, rgb[1], rgb[2], rgb[3], SLOT_FLASH.range, SLOT_FLASH.low + (SLOT_FLASH.high - SLOT_FLASH.low) * k * k)
end

local REEL_GLOW = {
    range = 0.15, power = 2.2, y = -0.095,
    { x = -0.258, rgb = { 255, 110, 30 } },
    { x = -0.086, rgb = { 255, 70, 25 } },
    { x = 0.086, rgb = { 130, 170, 255 } },
    { x = 0.258, rgb = { 30, 255, 190 } },
}

local function reelGlow(s)
    local c = cab(s)
    local game = c and MS.GAMES[c.game]

    if not game or game.cabinet ~= "s3k" then return end

    if s.glowFor ~= c then
        local z = MS.PARTS.s3k.reels[1].z

        s.glowFor, s.glowAt = c, {}

        for i, l in ipairs(REEL_GLOW) do s.glowAt[i] = casino.machineCabinet.seatPoint(c, s.seat, l.x, REEL_GLOW.y, z) end
    end

    for i, l in ipairs(REEL_GLOW) do
        local at = s.glowAt[i]

        DrawLightWithRange(at.x, at.y, at.z, l.rgb[1], l.rgb[2], l.rgb[3], REEL_GLOW.range, REEL_GLOW.power)
    end
end

local function work(s)
    local V = casino.seatView

    if not s.cam then V.open(s, rigOf(s)) end

    H.reset(0.5, 0.5)

    local grab = nil

    while playing == s and not s.abort do
        local ped = PlayerPedId()

        if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then
            if IsEntityDead(ped) and casino.down then casino.down.hit() end

            s.abort = true

            break
        end

        V.takeWheel(s, s.overBill)

        local input = V.input(s)
        local roundOn = s.run ~= nil and not s.run.done

        s.overBill, s.overCard = false, false

        local inPlay = roundOn and not (type(s.run.round) == "table" and s.run.round.deal)
        local bankAsk = casino.machinePay
        local esc = casino.escape.step(s, input.cancel and not (bankAsk and bankAsk.holds()), inPlay, s.run and s.run.featured and "bonus" or "spin")

        if esc == "forfeit" then
            s.leave, s.forfeit = true, true
        elseif esc == "stand" then
            s.leave = true
        end

        if s.forfeit or (s.leave and not roundOn and s.action ~= "spin") then break end

        V.frame(s)

        local asking = casino.escape.open() or (bankAsk ~= nil and bankAsk.open())
        local space = not asking and IsDisabledControlJustPressed(0, 22)
        local arrow = not asking and ((IsDisabledControlJustPressed(0, BET_UP) and "betup") or (IsDisabledControlJustPressed(0, BET_DOWN) and "betdown")) or nil
        local helpKey = not asking and IsDisabledControlJustPressed(0, HELP_KEY)
        local insertKey = not asking and IsDisabledControlJustPressed(0, INSERT_KEY)
        local devKey = casino.devKey
        if devKey then
            casino.devKey = nil
            space = space or devKey == "space"
            arrow = arrow or ((devKey == "betup" or devKey == "betdown") and devKey or nil)
            helpKey = helpKey or devKey == "help"
            insertKey = insertKey or devKey == "insert"
            if devKey == "stand" then s.leave = true end
            if devKey == "click" and not asking then input.pressed, input.down = true, true end
            if (devKey == "deck" or devKey == "screen") and s.cam then
                s.cam.mode = devKey
                s.cam.goal = { at = s.cam.aim[devKey] }
            end
            local aimAt = devKey:match("^aim:(.+)$")
            local c = aimAt and s.cam and cab(s)
            local button = c and c.seats[s.seat] and c.seats[s.seat].buttons[aimAt]
            if button and button.entity and DoesEntityExist(button.entity) then
                s.cam.goal = { at = GetEntityCoords(button.entity) }
            end
        end
        local stream = streams(s)
        local due = stream and GetGameTimer() - (s.pressedAt or 0) >= heldOf(s)
            and not (s.refusedAt and GetGameTimer() - s.refusedAt < REFUSED_MS)
        local view = viewOf(s)
        local dealt = view ~= nil and type(view.state) == "table" and view.state.dealt == true

        flashSlot(s, roundOn, dealt)
        reelGlow(s)

        if not roundOn and dealt then
            for n, control in ipairs(HOLD_KEYS) do
                if IsDisabledControlJustPressed(0, control) then TriggerServerEvent("gg_casino:machines:hold", s.id, n) end
            end
        end

        local paging = not roundOn and reading(s)

        V.takeArrows(s, paging)

        if paging then
            local turn = (IsDisabledControlJustPressed(0, PAGE_BACK) and "prev") or (IsDisabledControlJustPressed(0, PAGE_ON) and "next") or nil
            local c = turn and cab(s)

            if c then TriggerServerEvent("gg_casino:machines:deck", s.id, turn, c.layout) end
        end

        if insertKey and s.action ~= "spin" and not grab then insertCash(s) end

        if s.over then
            H.outline(nil)
            H.cursor(nil)
            react(s, s.over)
            s.over = nil
        elseif roundOn then
            if s.clip and not s.clip:find("^spinning") and done(s, 0.95) then clip(s, pick(SPINNING), true) end

            local over = underOf(s, input)
            local live = over and over.lit and spinsBy(s, over.name)
            local button = over and over.lit and MS.DECK_BUTTONS[over.name] and over or nil
            local free = over and not live and (over.name == "bill" or over.name == "card" or over.name == "ticket") and over or nil

            aim(s, nil)
            H.outline((live or button or free) and over.entity or nil)
            H.cursor((live or button or free) and "press" or nil)

            local held = due and (IsDisabledControlPressed(0, 22) or (live and input.down))

            if (live and input.pressed) or space or held then
                press(s, live and over.name or nil)
            elseif button then
                if input.pressed then deckButton(s, button.name) end
            elseif free then
                handsFree(s, free, input)
            end
        elseif s.action == "spin" then
            aim(s, nil)
            H.outline(nil)
            H.cursor(nil)
            spinning(s)
        elseif grab then
            H.outline(nil)
            H.cursor("hold")

            if input.y - grab >= PULL or not input.down then
                grab = nil
                spin(s, true)
            end
        else
            local over = underOf(s, input)
            local live = over and (over.name == "lever" or over.lit)
            local target = not over and screenOf(s, input) or nil

            aim(s, target)
            H.outline(live and over.name ~= "lever" and over.entity or nil)
            H.cursor(live and (over.name == "lever" and "grab" or "press") or (target and "press") or nil)

            if arrow then
                if dealt then uiSound("error", "DLC_VW_ERROR_MAX") else bet(s, arrow) end
            elseif helpKey then
                deckButton(s, "help")
            elseif (live or target) and handsFree(s, live and over or nil, input, target) then
                settle(s)
            elseif live and input.pressed then
                if over.name == "lever" then
                    grab = input.y
                elseif spinsBy(s, over.name) then
                    s.spinAfter = nil
                    spin(s, false, over.name)
                elseif MS.DECK_BUTTONS[over.name] then
                    deckButton(s, over.name)
                else
                    bet(s, over.name)
                end
            elseif space or (due and IsDisabledControlPressed(0, 22)) then
                s.spinAfter = nil
                spin(s, hasLever(s))
            else
                settle(s)
            end
        end

        hints(s, roundOn, dealt, dealt and view.state.spinKey or nil)
        showInsert(s, s.overBill)
        guide(s)
        leverHand(s)
        autoTake(s, roundOn)
        moveFrame(s)

        Wait(0)
    end

    endMove(s)
    s.overBill, s.overCard = false, false
    V.takeArrows(s, false)
    showInsert(s, false)
    aim(s, nil)
    H.outline(nil)
    H.cursor(nil)
end

function Play.started(run)
    local s = playing

    if not s then return end

    s.run = run
    s.action = nil
end

function Play.finished(run)
    local s = playing

    if not s or s.run ~= run then return end

    s.lookToken = nil
    look(s, "seat")

    s.run = nil

    if not run.round.bonus and not run.round.deal then s.over = run.round end
end

function Play.cue(run, ev)
    local s = playing

    if not s or run.fast then return end

    local game = run.s.game
    local high = FEATURE_AT[game] and FEATURE_AT[game][ev.t]

    if high then
        s.lookToken = nil
        look(s, "screen", high)
    elseif ev.t == "wheel_start" then
        s.lookToken = nil
        look(s, "top")
    elseif ev.t == "wheel_stop" then
        lookBack(s, 2600)
    elseif ev.t == "drops" and game == "drop_zone" then
        s.lookToken = nil
        look(s, "top")
    elseif (ev.t == "crack" or ev.t == "vault_run") and game == "vault_row" then
        look(s, "top")
        lookBack(s, 3400)
    end
end

local function run(s)
    s.seat = casino.seats.claim(s.id, { s.seat })

    if not s.seat or s.abort then return end

    s.claimed = true

    local c = cab(s)

    if not c or not Scene.load(s.dict) then return end

    for _, held in pairs(casino.machineCabinet.HELD) do P.load(held.model) end

    s.at = casino.machineCabinet.seatOrigin(c, s.seat)
    s.rot = vector3(0.0, 0.0, c.place.h or 0.0)

    local me = GetEntityCoords(PlayerPedId())
    local best, nearest = ENTER[1], math.huge

    for _, name in ipairs(ENTER) do
        local d = #(Scene.startOf(s.dict, name, s.at, s.rot) - me)

        if d < nearest then best, nearest = name, d end
    end

    s.side = best:find("right") and "right" or "left"

    Scene.walkTo(s.dict, best, s.at, s.rot, alive(s))

    if not alive(s)() then return end

    s.scene = Scene.play(s.at, s.rot, s.dict, best, { hold = true, blendIn = 2.0, blendOut = -1.5, mover = 2.0, rate = SIT_RATE })
    s.clipAt = GetGameTimer()
    Scene.wait(s.scene, SIT_VIEW, 6000, alive(s))

    if not alive(s)() then return end

    local V = casino.seatView

    s.settling = true
    V.open(s, rigOf(s))

    local downBy = GetGameTimer() + 6000

    while s.cam and alive(s)() and not done(s, SIT_DOWN) and GetGameTimer() < downBy do
        if V.input(s).cancel then s.leave = true end

        V.frame(s)
        Wait(0)
    end

    s.settling = nil

    if not alive(s)() then return end

    StartAudioScene("dlc_vw_casino_slot_machines_playing")
    s.audio = true

    idle(s)
    work(s)
end

local function finish(s)
    if IsEntityDead(PlayerPedId()) then s.abort = true end

    casino.escape.close()

    endMove(s)
    H.outline(nil)
    H.cursor(nil)

    if casino.keys then casino.keys.hide() end

    s.settling = nil
    casino.seatView.close(s, 900)

    if s.scene and not s.abort then
        s.scene = Scene.play(s.at, s.rot, s.dict, (s.betting and "betidle_exit_" or "exit_") .. (s.side or "left"), { blendIn = 4.0, blendOut = -1.5, rate = STAND_RATE })
        Scene.wait(s.scene, STAND_OFF, 6000)
    end

    if s.scene then NetworkStopSynchronisedScene(s.scene) end
    if s.abort and not IsEntityDead(PlayerPedId()) and not (casino.down and casino.down.now()) then ClearPedTasks(PlayerPedId()) end
    if s.audio then StopAudioScene("dlc_vw_casino_slot_machines_playing") end
    if s.claimed then casino.seats.release() end
    if playing == s then playing = nil end
end

function Play.start(placeId, seat)
    if playing or casino.seats.busy() then return end
    if casino.wheelSpin and casino.wheelSpin.busy() then return end

    local place = P.get(placeId)
    local c = casino.machineCabinet.get(placeId)

    if not place or not MS.isMachine(place.kind) or not c then return end

    local kept = GetResourceKvpInt(INSERT_KVP)
    local s = {
        id = place.id, seat = seat or 1, level = c.seats[seat or 1].level or 1, betting = true,
        dict = IsPedMale(PlayerPedId()) and DICTS.male or DICTS.female, insertAt = kept > 0 and kept or nil,
    }

    playing = s

    CreateThread(function()
        local ok, err = pcall(run, s)

        if not ok then gg.print.error(("Machine: %s"):format(tostring(err))) end

        finish(s)
    end)
end

function Play.stop(now)
    if not playing then return end

    if now == false then playing.leave = true else playing.abort = true end
end

RegisterNetEvent("gg_casino:machines:seated", function(placeId, seat, info)
    local s = playing

    if not s or s.id ~= placeId or type(info) ~= "table" then return end

    s.seat = tonumber(seat) or s.seat
    s.level = tonumber(info.level) or s.level

    local c = cab(s)

    if not c then return end

    local view = c.seats[s.seat]

    view.bets = type(info.bets) == "table" and info.bets or view.bets
    view.level = s.level
    view.state = type(info.state) == "table" and info.state or view.state
    view.denoms = type(info.denoms) == "table" and info.denoms or view.denoms
    view.denom = tonumber(info.denom) or view.denom
    view.handpay = tonumber(info.handpay) or view.handpay
    view.autoOk = info.auto == true

    if tonumber(info.credits) then view.floor.credits = { t = "credits", value = tonumber(info.credits) } end

    casino.machineCabinet.reinit(c, s.seat)
    CreateThread(function() casino.machineCabinet.buttons(c, s.seat) end)
end)

RegisterNetEvent("gg_casino:machines:refused", function(placeId, key)
    local s = playing

    if not s or s.id ~= placeId then return end

    s.refused = true

    if type(key) == "string" and key ~= "machine_no_credits" then
        s.refusedKey, s.refusedAt = key, GetGameTimer()
    end
end)

RegisterNetEvent("gg_casino:machines:bets", function(placeId, info)
    local s = playing
    local c = s and s.id == placeId and cab(s)

    if not c or type(info) ~= "table" or type(info.bets) ~= "table" then return end

    local view = c.seats[s.seat]

    view.bets, view.denom = info.bets, tonumber(info.denom) or view.denom
    s.level = tonumber(info.level) or s.level
    view.level = s.level

    casino.machineCabinet.reinit(c, s.seat)
    CreateThread(function() casino.machineCabinet.buttons(c, s.seat) end)
end)

RegisterNetEvent("gg_casino:machines:deckBet", function(placeId, level)
    local s = playing

    if not s or s.id ~= placeId or s.run or s.action == "spin" then return end

    level = tonumber(level)

    for _, entry in ipairs(bets(s)) do
        if entry.level == level and level ~= s.level then
            if s.action ~= "press" then
                clip(s, s.betting and pick({ "betidle_press_betone_a", "betidle_press_betone_b", "betidle_press_betone_c" }) or "press_betone_a")
                s.action = "bet"
            end

            setLevel(s, level)

            return
        end
    end
end)

AddEventHandler("gg_casino:client:unseated", function(placeId)
    if playing and playing.id == placeId then
        playing.claimed = false
        playing.abort = true
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    if playing and playing.scene then NetworkStopSynchronisedScene(playing.scene) end
    if playing and playing.audio then StopAudioScene("dlc_vw_casino_slot_machines_playing") end
    if playing and playing.move and playing.move.kind == "feed" then P.delete(playing.move.prop) end
end)
