casino = casino or {}

casino.cardBets = casino.cardBets or {}
casino.cardProps = casino.cardProps or {}
casino.cardSqueeze = casino.cardSqueeze or {}
casino.cardDealer = casino.cardDealer or {}

local Bets = casino.cardBets
local Props = casino.cardProps
local Squeeze = casino.cardSqueeze
local Dealer = casino.cardDealer
local Spots = casino.cardSpots
local C = casino.cards
local P = casino.places
local H = casino.hands
local Pile = casino.pile
local V = casino.seatView
local K = casino.keys
local Rack = casino.rack

casino.seatDeck = casino.seatDeck or {}

local Deck = casino.seatDeck

casino.cardCarnival = casino.cardCarnival or {}

local Carn = casino.cardCarnival
local Seats = casino.seats
local Scene = casino.scene

local UP = vector3(0.0, 0.0, 1.0)
local WHITE = { 255, 255, 255 }
local GREEN = { 74, 222, 128 }
local RED = { 216, 53, 44 }

local TS = casino.tableSound

local GHOST = 150
local LOOK = 100.0
local LOOK_OVER = 125.0
local LOOK_MS = 220
local HINT_MS = 100

local HEAD = 31086
local EYE, EYE_UP = 0.70, 1.30
local LOOK_DOWN, TABLE_FOV = 0.4, 66.0
local SEAT_LOOK = { yaw = 100.0, zoom = { 0.50, 1.50 }, pitch = { 18.0, 30.0 } }

local VIEW_KVP = "gg_casino:table_view"
local OVER = { back = 0.45, up = 1.35, toward = 0.55, fov = 58.0 }
local CLOSE = { back = 0.38, up = 0.68, toward = 0.30, fov = 50.0 }
local BET = { back = 0.14, up = 0.56, ahead = 0.13, left = 0.04, fov = 46.0 }
local PLAY = { back = 0.32, up = 0.68, toward = 0.18, left = 0.09, fov = 52.0 }
local HEAD_CLEAR = 0.25
local SWAP_MS = 650
local LINGER = { hit = 3000, split = 3000, double = 2200 }
local LINGER_MS = 1200

local SET_MS = 140
local SLIDE_MS = 450
local DROP_UP = 0.05
local DROP_MS = 160

local KEY = {
    place = 22,
    left = 174, right = 175,
    up = 172, down = 173,
    again = 45,
    back = 26,
    stand = 33,
    fold = 23,
    pull = 45,
}

local CHOICES = {
    { choice = "insure",    control = 38,  cap = "E" },
    { choice = "hit",       control = 74,  cap = "H" },
    { choice = "stand",     control = 33,  cap = "S" },
    { choice = "double",    control = 35,  cap = "D" },
    { choice = "split",     control = 47,  cap = "G" },
    { choice = "switch",    control = 22 },
    { choice = "war",       control = 22 },
    { choice = "play",      control = 22 },
    { choice = "surrender", control = 45,  cap = "R" },
    { choice = "rescue",    control = 45,  cap = "R" },
    { choice = "fold",      control = 23,  cap = "F" },
}

local function capOf(control, fallback)
    if control == KEY.place then return K.cap(control, lang:get("key_space")) end

    return K.cap(control, fallback)
end

local function keyOf(choice, control, text, fallback)
    return { choice = choice, control = control, keys = { capOf(control, fallback) }, text = text }
end

local function scroll()
    if casino.escape.open() then return 0 end
    if IsDisabledControlJustPressed(0, KEY.up) then return 1 end
    if IsDisabledControlJustPressed(0, KEY.down) then return -1 end

    return 0
end

local function pressed(control)
    return not casino.escape.open() and IsDisabledControlJustPressed(0, control)
end

local SHARED = "anim_casino_b@amb@casino@games@shared@player@"
local IDLE = { male = "idle_cardgames", female = "female_idle_cardgames_var_03" }
local BJ_PLAYER = "anim_casino_b@amb@casino@games@blackjack@player"
local POKER_PLAYER = "anim_casino_b@amb@casino@games@threecardpoker@player"

local GESTURES = {
    hit       = { BJ_PLAYER, "request_card", 0.582 },
    stand     = { BJ_PLAYER, "decline_card_001", 0.615 },
    double    = { BJ_PLAYER, "place_bet_double_down", 0.688, 0.33 },
    split     = { BJ_PLAYER, "place_bet_small_split", 0.85, 0.40 },
    bet       = { BJ_PLAYER, "place_bet_small", 0.507, 0.23 },
    betLarge  = { BJ_PLAYER, "place_bet_large", 0.70, 0.32 },
    ante      = { POKER_PLAYER, "bet_ante", 0.45, 0.24 },
    plus      = { POKER_PLAYER, "bet_plus", 0.47, 0.25 },
    play      = { POKER_PLAYER, "cards_bet", 0.85, 0.40 },
    fold      = { POKER_PLAYER, "cards_fold", 0.85 },
}

GESTURES.surrender = GESTURES.stand
GESTURES.rescue = GESTURES.stand
GESTURES.switch = GESTURES.split
GESTURES.war = GESTURES.double

GESTURES.insure = GESTURES.bet

local function gesture(s, name, with)
    local def = GESTURES[name]

    if not def then return false end

    CreateThread(function()
        local dict, clip = def[1], def[2]
        local waited = 0

        while s.settling and waited < 5000 do
            Wait(50)
            waited = waited + 50
        end

        if not Scene.load(dict) or Seats.at() ~= s.id or s.abort or s.leave then
            if with then with(nil, def) end

            return
        end

        local ped = PlayerPedId()
        local at, h = GetEntityCoords(ped), GetEntityHeading(ped)
        local turn = GetAnimInitialOffsetRotation(dict, clip, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2)
        local r = h - turn.z
        local start = GetAnimInitialOffsetPosition(dict, clip, 0.0, 0.0, 0.0, 0.0, 0.0, r, 0.0, 2)
        local token = {}

        s.gesture = token
        s.scene = Scene.play(at - start, vector3(0.0, 0.0, r), dict, clip, { hold = true })

        local scene = s.scene

        if with then with(scene, def) end

        Scene.wait(scene, def[3], 6000, function() return s.gesture == token end)
        if s.gesture ~= token or Seats.at() ~= s.id or s.abort or s.leave then return end

        s.gesture = nil
        s.scene = Scene.play(s.pos, s.rot, SHARED, IsPedMale(ped) and IDLE.male or IDLE.female, { loop = true })
    end)

    return true
end

local function felt(cs, x, y)
    return casino.tables.onFelt(cs.state, x, y)
end

local function spotAt(cs, seat, key)
    local frame, kept = cs.frame, cs.spotAtKept

    if frame and kept and kept.seat == seat and frame >= kept.frame and frame - kept.frame < 6 then
        local at = kept.at[key]

        if at ~= nil then return at or nil end
    elseif frame then
        kept = { seat = seat, frame = frame, at = {} }
        cs.spotAtKept = kept
    else
        kept = nil
    end

    local x, y = Spots.bet(cs.kind, seat, key)
    local at = x and felt(cs, x, y) or nil

    if kept then kept.at[key] = at or false end

    return at
end

local function potAt(cs, seat, key)
    local x, y, around = Spots.pot(cs.kind, seat, key, casino.cardBets.cashSet(cs, seat, key))

    return x and felt(cs, x, y) or nil, around
end

local function chipSound(at, what)
    TS.chips(at, what)
end

local function chipsOf(s)
    local who = Seats.who(s.id)[s.seat]

    return who and who.chips or 0
end

local Cash = {}

function Cash.here(cs)
    local frame = cs and cs.frame

    if frame and cs.cashFrame == frame then return cs.cashHere end

    local CASH = casino.cashTables
    local place = cs and (cs.place or (cs.state and cs.state.place))
    local here = CASH ~= nil and place ~= nil and CASH.at(place) == true

    if frame then cs.cashFrame, cs.cashHere = frame, here end

    return here
end

local function handsOf(cs, seat)
    local spots = cs.board.chips[seat] or {}
    local count = 0

    while spots[Spots.handKey("main", count + 1)] do count = count + 1 end

    return math.max(1, count)
end

local function litSpot(cs, s, key, choice, parts)
    local at = spotAt(cs, s.seat, key)

    if not at then return end

    H.glow(at + UP * 0.05, WHITE, 0.12, 4.0)

    if parts then parts[#parts + 1] = { at = at + UP * 0.003, radius = 0.03, choice = choice } end
end

local function rigOf(cs, s, first, bet)
    local h = math.rad(s.facing)
    local forward = vector3(-math.sin(h), math.cos(h), 0.0)
    local right = vector3(math.cos(h), math.sin(h), 0.0)

    local function originOf()
        local head = GetPedBoneCoords(PlayerPedId(), HEAD, 0.0, 0.0, 0.0)

        return vector3(head.x, head.y, head.z - EYE_UP) + forward * EYE
    end

    local o = originOf()

    local function toSeat(at)
        local d = at - o

        return vector3(H.dot(d, right), H.dot(d, forward), d.z)
    end

    local mine = first and spotAt(cs, s.seat, first)
    local middle = felt(cs, 0.0, 0.2)
    local look, deck = mine and middle + (mine - middle) * LOOK_DOWN or middle, mine
    local eye, fov = nil, TABLE_FOV

    if bet then eye, look, fov = bet.eye, bet.aim, bet.fov end

    return {
        look = toSeat(look),
        fov = fov,
        deck = deck and toSeat(deck) or nil,
        eye = eye,
        keys = false,
        dot = cs.drops == true,
        swap = false,
        lock = cs.drops == true,
        zoom = cs.drops and SEAT_LOOK.zoom or nil,
        pitch = cs.drops and SEAT_LOOK.pitch or nil,
        yaw = SEAT_LOOK.yaw,
        settling = function() return s.settling == true end,
        point = function(v)
            if s.settling then o = originOf() end

            return o + right * v.x + forward * v.y + UP * v.z
        end,
        top = function()
            local now = s.cards

            return nil, now and now.spinView and now.spinView.hub
        end,
    }
end

local SIDE = {
    blackjack    = { pairs = true, plus3 = true, buster = true },
    baccarat     = { pairs = true, tie = true },
    dragon_tiger = { tie = true, suited_tie = true },
    casino_war   = { tie = true },
}

local function rulesOf(cs)
    local def = casino.games and casino.games.get and casino.games.get(cs.kind)

    return C.variants.rules(def and def.rules)
end

local function limitsOf(cs, spot)
    local least = math.max(1, math.floor(cs.min or 1))
    local most = math.max(least, math.floor(cs.max or least))
    local family = C.variants.family(cs.kind)

    if (family == "blackjack" and spot == "ember") or (cs.kind == "caribbean_stud" and spot == "prog") then return least, least end

    if (SIDE[family] and SIDE[family][spot]) or spot == "fortune" then
        local hi = math.max(least, most // 10)

        return math.min(hi, casino.chipKinds.up(math.max(1, least // 2))), hi
    end

    return least, most
end

Bets.limits = limitsOf

local function spotsOf(cs, seat)
    local frame, kept = cs.frame, cs.spotsKept

    if frame and kept and kept.seat == seat and kept.phase == cs.phase and frame - kept.frame < 6 and frame >= kept.frame then
        return kept.list
    end

    local out = {}
    local g = Carn[cs.kind]

    for _, spot in ipairs(C.BETS[cs.kind] or {}) do
        local open = not (g and g.open) or g.open(spot)

        if spot == "ember" and Cash.here(cs) then open = false end

        if open and spot ~= "main2" and C.variants.sideOn(spot, cs.kind, cs.place.model) and Spots.bet(cs.kind, seat, spot) then out[#out + 1] = spot end
    end

    if frame then cs.spotsKept = { frame = frame, seat = seat, phase = cs.phase, list = out } end

    return out
end

local function spotName(spot)
    return lang:get("felt_spot_" .. tostring(spot))
end

local function needOf(cs, spot)
    local family = C.variants.family(cs.kind)

    if family == "blackjack" and (spot == "ember" or SIDE.blackjack[spot]) then return "main" end
    if family == "casino_war" and spot == "tie" then return "ante" end
    if cs.kind == "caribbean_stud" and spot == "prog" then return "ante" end
    if spot == "fortune" then return "bet" end

    return nil
end

local function roomOf(cs, s, spot)
    local least, most = limitsOf(cs, spot)
    local mine = Bets.mine(cs)
    local down = mine[spot] or 0
    local need = needOf(cs, spot)
    local cost = (spot == "main" and rulesOf(cs).switch == true) and 2 or 1
    local free = math.max(0, chipsOf(s) - Bets.inFlight(cs)) // cost

    if need and (mine[need] or 0) < 1 then return 1, 0, down end

    return math.max(1, least - down), math.min(most - down, free), down
end

local function fixedOf(cs, spot)
    local least, most = limitsOf(cs, spot)

    return least == most
end

local function chipAmount(cs, s, spot, chip)
    if not spot or not chip then return 0 end

    local low, high = roomOf(cs, s, spot)

    if fixedOf(cs, spot) then return high >= low and low or 0 end

    return Rack.amount(chip.value, low, high)
end

local function refusalOf(cs, s, spot, chip)
    local mine = Bets.mine(cs)
    local need = needOf(cs, spot)

    if need and (mine[need] or 0) < 1 then return lang:get("table_needs", spotName(need)) end

    local least, most = limitsOf(cs, spot)
    local down = mine[spot] or 0
    local cost = (spot == "main" and rulesOf(cs).switch == true) and 2 or 1
    local free = math.max(0, chipsOf(s) - Bets.inFlight(cs))
    local want = fixedOf(cs, spot) and least - down or math.max(chip and chip.value or 0, least - down)

    if down < most and want * cost > free then return lang:get("rack_no_chips") end

    return lang:get("rack_over")
end

local function showPick(cs, s, spot, amount, chip)
    local foot = nil

    if not spot and cs.pot then
        for key, pot in pairs(cs.pot) do
            for _, lot in pairs(pot.lots) do Pile.clear(lot.pile) end

            cs.pot[key] = nil
        end
    end

    if spot and amount > 0 then
        local have = Bets.stackOf(cs, s.seat, spot)
        local under = have and not have.won and have.pile.towers[1]

        foot = under and under.base + UP * under.height or spotAt(cs, s.seat, spot)
    end

    local only = chip and amount % chip == 0 and chip or nil
    local sig = foot and ("%s|%d|%s|%.3f|%.3f|%.3f"):format(spot, amount, tostring(only), foot.x, foot.y, foot.z) or nil

    if sig == cs.pickSig then return end

    if cs.pick then Pile.clear(cs.pick) end

    cs.pick, cs.pickSig = nil, sig

    if not foot then return end

    cs.pick = only and Pile.lay({ foot }, s.facing, Pile.only(only, amount // only)) or Pile.build({ foot }, s.facing, amount)

    for _, tower in ipairs(cs.pick.towers) do
        for _, part in ipairs(tower.props) do SetEntityAlpha(part.entity, GHOST, false) end
    end
end

function Cash.fall(cs, s, spot, amount, chip, at)
    local have = Bets.stackOf(cs, s.seat, spot)
    local under = have and not have.won and have.pile.towers[1]
    local foot = under and under.base + UP * under.height or at
    local from = foot + UP * DROP_UP
    local only = type(chip) == "number" and amount % chip == 0 and chip or nil
    local top = Bets.limits and select(2, Bets.limits(cs, spot)) or nil
    local pile = type(chip) == "table" and Pile.stake(from, s.facing, chip, nil, top)
        or only and Pile.lay({ from }, s.facing, Pile.only(only, amount // only)) or Pile.build({ from }, s.facing, amount, nil, top)

    Bets.glide(pile, foot, DROP_MS, function()
        local size = TS.size(pile)

        Pile.clear(pile)

        local left = (cs.carrying and cs.carrying[spot] or 0) - amount

        if cs.carrying then cs.carrying[spot] = left > 0 and left or nil end

        if cs.alive then
            Bets.lay(cs, false)
            chipSound(at, size)
        end
    end)
end

local function drop(cs, s, spot, amount, name, chip)
    local at = potAt(cs, s.seat, spot)

    if not at then return end

    cs.carrying = cs.carrying or {}
    cs.carrying[spot] = (cs.carrying[spot] or 0) + amount

    local function fall() Cash.fall(cs, s, spot, amount, chip, at) end

    if cs.handBusy then
        if cs.letGo then
            cs.letGo[#cs.letGo + 1] = fall

            return
        end

        return fall()
    end

    cs.handBusy, cs.letGo = true, { fall }

    local function letGo()
        local all = cs.letGo or {}

        cs.handBusy, cs.letGo = nil, nil

        for _, each in ipairs(all) do each() end
    end

    local started = gesture(s, name, function(scene, def)
        CreateThread(function()
            local id = scene and Scene.here(scene)
            local began = GetGameTimer()

            while id and cs.alive and IsSynchronizedSceneRunning(id) and GetGameTimer() - began < 3000 and GetSynchronizedScenePhase(id) < (def[4] or 0.25) do
                Wait(0)
            end

            letGo()
        end)
    end)

    if not started then letGo() end
end

local function carry(cs, s, spot, amount, name, from)
    if cs.drops then return drop(cs, s, spot, amount, name, from and (from.parts or from.chip)) end

    local at = potAt(cs, s.seat, spot)
    local bank = from and from.at or casino.tables.bank(cs.state, s.seat)[1]

    if not at or not bank then return end

    cs.carrying = cs.carrying or {}
    cs.carrying[spot] = (cs.carrying[spot] or 0) + amount

    local pile = from and from.chip and Pile.lay({ bank }, s.facing, Pile.only(from.chip, amount // from.chip)) or Pile.build({ bank }, s.facing, amount)
    local tower = pile.towers[1]

    local function land()
        local size = TS.size(pile)

        Pile.clear(pile)

        local left = (cs.carrying[spot] or 0) - amount

        cs.carrying[spot] = left > 0 and left or nil

        if cs.alive then
            Bets.lay(cs, false)
            chipSound(at, size)
        end
    end

    local function slide()
        Bets.glide(pile, at, SLIDE_MS, land)
    end

    if cs.handBusy or not tower then return slide() end

    cs.handBusy = true

    local started = gesture(s, name, function(scene, def)
        CreateThread(function()
            local id = scene and Scene.here(scene)

            if not id then
                cs.handBusy = nil

                return slide()
            end

            local began = GetGameTimer()

            local lets = def[4] or 0.25

            while cs.alive and IsSynchronizedSceneRunning(id) and GetGameTimer() - began < 4000 and DoesEntityExist(Pile.top(tower) or 0) do
                local u = GetSynchronizedScenePhase(id) / lets

                if u >= 1.0 then break end

                Pile.move(tower, bank + (at - bank) * (u * u * (3.0 - 2.0 * u)))
                Wait(0)
            end

            cs.handBusy = nil
            Bets.glide(pile, at, SET_MS, land)
        end)
    end)

    if not started then
        cs.handBusy = nil
        slide()
    end
end

local function betGesture(cs, spot, amount)
    if cs.kind == "three_card_poker" or Carn[cs.kind] then return spot == "ante" and "ante" or "plus" end

    return amount >= (cs.min or 10) * 10 and "betLarge" or "bet"
end

local function bet(cs, s, spot, amount, from)
    local queue = Bets.pending(cs)
    local parts = from and from.parts or nil

    queue[#queue + 1] = { kind = "bet", spot = spot, amount = amount, at = GetGameTimer(), chip = from and from.chip or nil, parts = parts }

    if parts then
        cs.made = cs.made or {}
        cs.made[s.seat] = cs.made[s.seat] or {}
        cs.made[s.seat][spot] = parts
    end

    TriggerServerEvent("gg_casino:cards:bet", cs.id, spot, amount, parts and casino.chipKinds.partsList(parts) or (from and from.chip or nil))

    if from and from.laid then
        local key = s.seat .. ":" .. spot

        if cs.stacks[key] then Pile.clear(cs.stacks[key].pile) end

        cs.stacks[key] = { seat = s.seat, spot = spot, amount = amount, sig = Pile.sig(parts), pile = from.laid }

        return
    end

    carry(cs, s, spot, amount, betGesture(cs, spot, amount), from)
end

local function place(cs, s, pick, spot)
    local chip = pick.chips and pick.chips[pick.chip]
    local amount = chipAmount(cs, s, spot, chip)

    pick.spot = spot

    if amount <= 0 or not spotAt(cs, s.seat, spot) then
        pick.line, pick.lineTill = refusalOf(cs, s, spot, chip), GetGameTimer() + 2500
        TS.error()

        return false
    end

    pick.line = nil
    showPick(cs, s, nil, 0)
    bet(cs, s, spot, amount)
    Bets.lay(cs, false)

    return true
end

local function again(cs, s, last)
    if not last then return false end

    local mine = Bets.mine(cs)
    local free = math.max(0, chipsOf(s) - Bets.inFlight(cs))
    local any = false

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        local want = math.min((last[spot] or 0) - (mine[spot] or 0), free)

        if want > 0 then
            bet(cs, s, spot, want)
            free = free - want
            any = true
        end
    end

    if any then
        Bets.lay(cs, false)
        TS.front("DLC_VW_BET_DOWN")
    end

    return any
end

local function takeBack(cs, s, spot)
    if (Bets.mine(cs)[spot] or 0) <= 0 then return false end

    local queue = Bets.pending(cs)

    queue[#queue + 1] = { kind = "unbet", spot = spot, at = GetGameTimer() }
    TriggerServerEvent("gg_casino:cards:unbet", cs.id, spot)
    Bets.lay(cs, true)
    TS.front("DLC_VW_BET_UP")

    return true
end

local function clear(cs, s)
    local mine = Bets.mine(cs)
    local any = false

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        local need = needOf(cs, spot)

        if (mine[spot] or 0) > 0 and not (need and (mine[need] or 0) > 0) then any = takeBack(cs, s, spot) or any end
    end

    return any
end

local function double(cs, s)
    local mine = Bets.mine(cs)
    local any = false

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        local _, high = roomOf(cs, s, spot)
        local want = math.min(mine[spot] or 0, high)

        if want > 0 then
            bet(cs, s, spot, want)
            any = true
        end
    end

    if any then
        Bets.lay(cs, false)
        TS.front("DLC_VW_BET_DOWN")
    end

    return any
end

local function missingOf(cs, s, last)
    local mine = Bets.mine(cs)

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        if (last and last[spot] or 0) > (mine[spot] or 0) then return true end
    end

    return false
end

local function preview(cs, s, holding)
    local state = cs.state

    if state.refreshing or state.gone then return end

    local real = chipsOf(s)
    local show = math.max(0, real - Bets.inFlight(cs) - holding)
    local entry = state.piles[s.seat]

    if entry and entry.chips == real and (entry.shows or entry.chips) == show then return end
    if not entry and show == 0 then return end

    local _, _, facing = casino.tables.seat(state, s.seat)
    local spots = casino.tables.bank(state, s.seat)

    if not facing or #spots == 0 then return end

    local built = show > 0 and Pile.build(spots, facing, show) or { towers = {} }

    if state.piles[s.seat] ~= entry or state.refreshing then
        Pile.clear(built)

        return
    end

    if entry then Pile.clear(entry.pile) end

    state.piles[s.seat] = { chips = real, shows = show, pile = built }
end

local SPOT_R = 0.07
local SPOT_MIN = 0.025

local function feltSpot(cs, s, input, spots)
    local aspect = GetAspectRatio(false)
    local best, bestD = nil, nil

    for _, spot in ipairs(spots) do
        local at = spotAt(cs, s.seat, spot)
        local x, y

        if at then x, y = H.screen(at) end

        if x then
            local r = SPOT_MIN

            for _, d in ipairs({ vector3(SPOT_R, 0.0, 0.0), vector3(0.0, SPOT_R, 0.0) }) do
                local ex, ey = H.screen(at + d)

                if ex then r = math.max(r, math.sqrt(((ex - x) * aspect) ^ 2 + (ey - y) ^ 2)) end
            end

            local dist = math.sqrt(((input.x - x) * aspect) ^ 2 + (input.y - y) ^ 2)

            if dist <= r and (not bestD or dist < bestD) then best, bestD = spot, dist end
        end
    end

    return best
end

local function rackOf(cs, s, pick, spots, target, hover, last)
    local mine = Bets.mine(cs)
    local list, down = {}, 0

    for i, spot in ipairs(spots) do
        local need = needOf(cs, spot)

        list[i] = { id = spot, label = spotName(spot), amount = mine[spot] or 0, off = need ~= nil and (mine[need] or 0) < 1 }
        down = down + (mine[spot] or 0)
    end

    local low, high = roomOf(cs, s, target)
    local now = GetGameTimer()
    local line = pick.line and now < (pick.lineTill or 0) and pick.line or nil
    local free = math.max(0, chipsOf(s) - Bets.inFlight(cs))
    local room = high >= low and high or 0

    if room > 0 and fixedOf(cs, target) then room = nil end

    Rack.show({
        chips = Rack.face(pick.chips, room),
        pick = pick.chip,
        spots = #list > 1 and list or nil,
        spot = pick.spot,
        acts = {
            { id = "again", label = lang:get("rack_again"), key = capOf(KEY.again, "R"), off = not missingOf(cs, s, last) },
            { id = "double", label = lang:get("rack_double"), off = down <= 0 or free <= 0 },
            { id = "clear", label = lang:get("rack_clear"), key = capOf(KEY.back, "C"), off = down <= 0 },
        },
        hover = hover,
        line = line,
        tone = line and "error" or nil,
    })
end

local function betWork(cs, s, pick, last, input)
    local spots = spotsOf(cs, s.seat)

    if #spots == 0 then
        showPick(cs, s, nil, 0)
        Rack.hide()

        return 0
    end

    local at = 1

    for i, spot in ipairs(spots) do
        if spot == pick.spot then at = i end
    end

    local move = (pressed(KEY.right) and 1 or 0) - (pressed(KEY.left) and 1 or 0)

    if move ~= 0 or pick.spot ~= spots[at] then
        at = (at - 1 + move) % #spots + 1
        pick.spot = spots[at]

        if move ~= 0 then
            pick.keyed = true
            TS.front("DLC_VW_BET_HIGHLIGHT")
        end
    end

    pick.chips = Rack.chips(cs.max)
    pick.chip = math.min(pick.chip or Rack.picked(cs.kind, pick.chips, cs.min), #pick.chips)

    local key = Rack.keyPick(pick.chips, pick.chip, scroll())

    if key then
        pick.chip, pick.keyed = key, true
        Rack.pick(cs.kind, pick.chips[key])
        TS.front("DLC_VW_BET_HIGHLIGHT")
    end

    if input.dx ~= 0 or input.dy ~= 0 then pick.keyed = false end

    local over, what = Rack.hit(input)
    local onFelt = over == nil and feltSpot(cs, s, input, spots) or nil
    local aimed = (over == "spot" and what) or onFelt

    if input.pressed then
        if over == "chip" and pick.chips[what] then
            pick.chip = what
            Rack.pick(cs.kind, pick.chips[what])
            TS.front("DLC_VW_BET_HIGHLIGHT")
        elseif over == "act" then
            if what == "again" then again(cs, s, last) elseif what == "double" then double(cs, s) elseif what == "clear" then clear(cs, s) end
        elseif aimed then
            place(cs, s, pick, aimed)
        end
    elseif input.drop and aimed then
        takeBack(cs, s, aimed)
    end

    if pressed(KEY.place) then
        pick.keyed = true
        place(cs, s, pick, pick.spot)
    elseif pressed(KEY.again) then
        again(cs, s, last)
    elseif pressed(KEY.back) then
        clear(cs, s)
    end

    local target = aimed or pick.spot
    local amount = chipAmount(cs, s, target, pick.chips[pick.chip])
    local ghost = aimed or (pick.keyed and pick.spot) or nil
    local mark = spotAt(cs, s.seat, target)

    if mark and (aimed or pick.keyed) then H.glow(mark + UP * 0.05, amount > 0 and GREEN or WHITE, 0.12, 4.0) end

    showPick(cs, s, ghost, ghost and amount or 0)
    H.cursor((aimed or over == "chip" or over == "act") and "press" or nil)

    local hover = nil

    if over == "chip" or over == "act" then hover = ("%s:%s"):format(over, tostring(what)) elseif aimed then hover = "spot:" .. aimed end

    rackOf(cs, s, pick, spots, target, hover, last)
    pick.amount = amount

    return amount
end

local STACK_R = 0.026

local function byHand(cs)
    return Pile.byHand[cs.kind] == true
end

local function worthOf(parts)
    local total = 0

    for value, count in pairs(parts or {}) do total = total + value * count end

    return total
end

local function copyOf(parts)
    local out = {}

    for value, count in pairs(parts) do out[value] = count end

    return out
end

local function stakedAll(cs)
    local out = {}

    for _, parts in pairs(cs.staked or {}) do
        for value, count in pairs(parts) do out[value] = (out[value] or 0) + count end
    end

    return out
end

local function heldNow(cs, s, room, shown)
    if cs.homing then return cs.homing.counts end

    local who = Seats.who(s.id)[s.seat]
    local staked = (shown and Cash.here(cs)) and {} or stakedAll(cs)
    local counts

    for value, count in pairs(cs.returning or {}) do staked[value] = (staked[value] or 0) + count end

    room = room or #casino.tables.bank(cs.state, s.seat)

    if who and who.free then
        counts = Pile.countsOf(true, cs.max, room, cs.min)

        for spot, entry in pairs(cs.board.paid and {} or cs.board.chips[s.seat] or {}) do
            local parts = not entry.lost and Bets.madeOf(cs, s.seat, spot, entry.amount)

            if parts then
                counts = Pile.without(counts, parts)
            elseif not entry.lost then
                counts = Pile.less(counts, entry.amount or 0)
            end
        end
    elseif who and who.held then
        counts = Pile.exact(who.held)
    else
        counts = Pile.count(math.max(0, chipsOf(s) - worthOf(staked)), room, cs.max)
        staked = nil
    end

    local chips = Pile.chips()

    for _, action in ipairs(Bets.pending(cs)) do
        if action.kind == "bet" and action.parts then
            counts = Pile.without(counts, action.parts)
        elseif action.kind == "bet" and action.chip then
            for index, chip in ipairs(chips) do
                if chip.value == action.chip then counts[index] = math.max(0, counts[index] - action.amount // action.chip) end
            end
        elseif action.kind == "bet" then
            counts = Pile.less(counts, action.amount)
        end
    end

    return staked and Pile.without(counts, staked) or counts
end

local function stacksOf(cs, s)
    local entry = cs.state.piles[s.seat]

    return entry and entry.own and entry.pile.towers or {}
end

local HOME_WAIT = 9000

local function previewHand(cs, s)
    local state = cs.state

    if state.refreshing or state.gone then return end

    local board, homing = cs.board, cs.homing

    if not homing and board.settled and board.settled[s.seat] and not board.paid then
        cs.homing = { counts = heldNow(cs, s, nil, true), till = GetGameTimer() + HOME_WAIT }
    elseif homing and not homing.flying and (board.paid or GetGameTimer() > homing.till) then
        cs.homing = nil
    end

    if Cash.here(cs) then
        local was = state.piles[s.seat]

        if not (was and was.own and was.sig == "cash") then
            if was then Pile.clear(was.pile) end

            state.piles[s.seat] = { chips = chipsOf(s), own = true, sig = "cash", pile = { towers = {} } }
        end

        return
    end

    local counts = heldNow(cs, s, nil, true)
    local sig = table.concat(counts, ",")
    local entry = state.piles[s.seat]

    if entry and entry.own and entry.sig == sig then return end

    local _, _, facing = casino.tables.seat(state, s.seat)
    local spots = casino.tables.bank(state, s.seat)

    if not facing or #spots == 0 then return end

    local old = entry and entry.own and entry.pile or nil
    local built, fresh, stale = Pile.update(old, spots, facing, counts)

    if state.piles[s.seat] ~= entry or state.refreshing then
        Pile.clear({ towers = fresh })

        return
    end

    if entry and not old then Pile.clear(entry.pile) end

    Pile.after(stale)

    state.piles[s.seat] = { chips = chipsOf(s), own = true, sig = sig, pile = built }
end

local HOME = {
    MS = 230,
    PER_M = 200,
    GAP = 60,
    HOP = 0.045,
}

local function bringHome(cs, going)
    local s, homing = cs.sitter, cs.homing

    if not s or not homing then
        for _, have in ipairs(going) do Pile.clear(have.pile) end

        return
    end

    homing.flying = true

    local function go()
        local chips = Pile.chips()
        local spots = casino.tables.bank(cs.state, s.seat)
        local mid = casino.tables.spot(cs.state, s.seat)
        local own = not Cash.here(cs) and #spots >= #chips
        local indexOf, coming, flights = {}, {}, {}
        local began = GetGameTimer()

        for index, chip in ipairs(chips) do indexOf[chip.value] = index end

        for _, have in ipairs(going) do
            for _, tower in ipairs(Pile.peel(have.pile)) do
                local count = tower.count

                if not count then
                    count = 0

                    for _, part in ipairs(tower.parts or {}) do count = count + (tonumber(part.count) or 0) end
                end

                local index = tower.chip and indexOf[tower.chip.value] or nil
                local there = index and ((homing.counts[index] or 0) + (coming[index] or 0)) or 0
                local to = own and index and spots[index] and spots[index] + UP * (math.min(Pile.TALL, there) * Pile.CHIP) or mid

                if index then coming[index] = (coming[index] or 0) + count end

                flights[#flights + 1] = {
                    tower = tower, index = index, count = count, from = tower.base, to = to,
                    at = began + #flights * HOME.GAP, ms = HOME.MS + #(to - tower.base) * HOME.PER_M,
                }
            end
        end

        CreateThread(function()
            local left = #flights

            while left > 0 and cs.alive and cs.homing == homing do
                local now = GetGameTimer()

                for _, flight in ipairs(flights) do
                    if not flight.landed and now >= flight.at then
                        local u = math.min(1.0, (now - flight.at) / flight.ms)
                        local along = u * u * (3.0 - 2.0 * u)

                        Pile.move(flight.tower, flight.from + (flight.to - flight.from) * along + UP * (math.sin(u * math.pi) * HOME.HOP))

                        if u >= 1.0 then
                            flight.landed = true
                            left = left - 1

                            if flight.index then homing.counts[flight.index] = (homing.counts[flight.index] or 0) + flight.count end

                            if own then previewHand(cs, s) end

                            chipSound(flight.to, flight.tower)
                            Pile.after({ flight.tower })
                        end
                    end
                end

                Wait(0)
            end

            for _, flight in ipairs(flights) do
                if not flight.landed then Pile.clear({ towers = { flight.tower } }) end
            end

            if cs.homing == homing then cs.homing = nil end
        end)
    end

    if cs.handBusy then return go() end

    cs.handBusy = true

    local started = gesture(s, "bet", function(scene, def)
        CreateThread(function()
            local id = scene and Scene.here(scene)
            local began = GetGameTimer()

            while id and cs.alive and IsSynchronizedSceneRunning(id) and GetGameTimer() - began < 1500 and GetSynchronizedScenePhase(id) < (def[4] or 0.25) do
                Wait(0)
            end

            cs.handBusy = nil
            go()
        end)
    end)

    if not started then
        cs.handBusy = nil
        go()
    end
end

Bets.home = bringHome

local function towerAt(towers, input)
    local aspect = GetAspectRatio(false)
    local best, bestD = nil, nil

    for _, tower in ipairs(towers) do
        local fx, fy = H.screen(tower.base)
        local tx, ty = H.screen(tower.base + UP * math.max(tower.height, Pile.CHIP))

        if fx and tx then
            local r = 0.0

            local reach = tower.reach or STACK_R

            for _, d in ipairs({ vector3(reach, 0.0, 0.0), vector3(0.0, reach, 0.0) }) do
                local ex, ey = H.screen(tower.base + d)

                if ex then r = math.max(r, math.sqrt(((ex - fx) * aspect) ^ 2 + (ey - fy) ^ 2)) end
            end

            local vx, vy = (tx - fx) * aspect, ty - fy
            local px, py = (input.x - fx) * aspect, input.y - fy
            local len = vx * vx + vy * vy
            local t = len > 0 and math.max(0.0, math.min(1.0, (px * vx + py * vy) / len)) or 0.0
            local dist = math.sqrt((px - vx * t) ^ 2 + (py - vy * t) ^ 2)

            if dist <= r and (not bestD or dist < bestD) then best, bestD = tower, dist end
        end
    end

    return best
end

local function stackAt(cs, s, input)
    return towerAt(stacksOf(cs, s), input)
end

local function markStack(stack, can)
    Deck.mark(stack, can)
    H.glow(stack.base + UP * (stack.height + 0.05), can and WHITE or RED, 0.10, 1.6)
end

local function stackOf(stacks, value)
    local found = nil

    for _, tower in ipairs(stacks) do
        if tower.chip.value == value then found = tower end
    end

    return found
end

local function offStack(stacks, value, amount)
    local stack = stackOf(stacks, value)
    local count = (value and amount > 0 and amount % value == 0) and amount // value or nil

    if count and stack and count <= (stack.count or 0) then return count, stack end
end

local function placeChip(cs, s, pick, spot)
    local value = pick.value
    local amount = value and chipAmount(cs, s, spot, { value = value }) or 0
    local count, stack = offStack(stacksOf(cs, s), value, amount)
    local why = nil

    pick.spot = spot

    if amount <= 0 or not spotAt(cs, s.seat, spot) then
        why = refusalOf(cs, s, spot, { value = value or 0 })
    end

    if why then
        pick.line, pick.lineTill = why, GetGameTimer() + 2500
        TS.error()

        return false
    end

    pick.line = nil
    showPick(cs, s, nil, 0)

    local from = count and stack and { at = stack.base + UP * math.max(0.0, stack.height - count * Pile.CHIP), chip = value } or nil

    bet(cs, s, spot, amount, from)
    Bets.lay(cs, false)

    return true
end

local function handWork(cs, s, pick, last, input)
    local spots = spotsOf(cs, s.seat)
    local stacks = stacksOf(cs, s)

    Rack.hide()

    if #spots == 0 then
        showPick(cs, s, nil, 0)

        return 0
    end

    local at = 1

    for i, spot in ipairs(spots) do
        if spot == pick.spot then at = i end
    end

    local move = (pressed(KEY.right) and 1 or 0) - (pressed(KEY.left) and 1 or 0)

    if move ~= 0 or pick.spot ~= spots[at] then
        at = (at - 1 + move) % #spots + 1
        pick.spot = spots[at]

        if move ~= 0 then
            pick.keyed = true
            TS.front("DLC_VW_BET_HIGHLIGHT")
        end
    end

    local chips = {}

    for i = #stacks, 1, -1 do chips[#chips + 1] = { value = stacks[i].chip.value } end

    if #chips > 0 and not stackOf(stacks, pick.value) then pick.value = chips[Rack.picked(cs.kind, chips, cs.min)].value end

    local index = 1

    for i, chip in ipairs(chips) do
        if chip.value == pick.value then index = i end
    end

    local key = #chips > 0 and Rack.keyPick(chips, index, scroll()) or nil

    if key then
        pick.value = chips[key].value
        Rack.pick(cs.kind, chips[key])
        TS.front("DLC_VW_BET_HIGHLIGHT")
    end

    if input.dx ~= 0 or input.dy ~= 0 then pick.keyed = false end

    local stack = stackAt(cs, s, input)
    local onFelt = not stack and feltSpot(cs, s, input, spots) or nil

    if input.pressed then
        if stack then
            pick.value, pick.drag = stack.chip.value, true
            Rack.pick(cs.kind, { value = pick.value })
            TS.front("DLC_VW_BET_HIGHLIGHT")
        elseif onFelt then
            placeChip(cs, s, pick, onFelt)
        end
    elseif input.released then
        if pick.drag and onFelt then placeChip(cs, s, pick, onFelt) end

        pick.drag = nil
    elseif input.drop and onFelt then
        takeBack(cs, s, onFelt)
    end

    if not input.down then pick.drag = nil end

    if pressed(KEY.place) then
        pick.keyed = true
        placeChip(cs, s, pick, pick.spot)
    elseif pressed(KEY.again) then
        again(cs, s, last)
    elseif pressed(KEY.back) then
        clear(cs, s)
    end

    local target = onFelt or pick.spot
    local amount = pick.value and chipAmount(cs, s, target, { value = pick.value }) or 0
    local ghost = onFelt or (pick.keyed and pick.spot) or nil
    local mark = spotAt(cs, s.seat, target)

    if mark and ghost then H.glow(mark + UP * 0.05, amount > 0 and GREEN or WHITE, 0.12, 4.0) end

    showPick(cs, s, ghost, ghost and amount or 0, offStack(stacks, pick.value, amount) and pick.value or nil)

    local shown = stack or stackOf(stacks, pick.value)

    if shown then markStack(shown, true) end

    H.cursor(pick.drag and "hold" or stack and "grab" or onFelt and "press" or nil)

    pick.amount, pick.hover = amount, stack

    return amount
end

local function ownCards(cs, s)
    local out = {}

    if cs.kind ~= "three_card_poker" and not Carn[cs.kind] then return out end

    for i = 1, Carn[cs.kind] and Carn[cs.kind].hand or 3 do
        local key = Spots.cardKey(s.seat, nil, i)
        local entry = cs.board.cards[key]
        local entity = Props.entity(cs, key)

        if entry and entity and not entry.up and entry.card ~= "XX" and not cs.busy[key] then
            out[#out + 1] = { key = key, entry = entry, entity = entity }
        end
    end

    return out
end

local function layBack(cs, s, lifted)
    for i = 1, Carn[cs.kind] and Carn[cs.kind].hand or 3 do
        local key = Spots.cardKey(s.seat, nil, i)

        if cs.hold[key] and not lifted[key] then
            local entry, entity = cs.board.cards[key], Props.entity(cs, key)

            cs.hold[key] = nil

            if entry and entity and not cs.busy[key] then H.pose(entity, Props.flat(cs, entry)) end
        end
    end
end

local function look(cs, s, on, angle)
    if not on and (cs.looking or 0.0) <= 0.0 and next(cs.hold) == nil then return end

    local step = GetFrameTime() * 1000.0 / LOOK_MS
    local forward = Spots.axes(s.seat)
    local lifted = {}

    cs.looking = math.max(0.0, math.min(1.0, (cs.looking or 0.0) + (on and step or -step)))

    if cs.looking > 0.0 then
        for _, card in ipairs(ownCards(cs, s)) do
            local entry = card.entry
            local r = math.rad(entry.yaw)
            local tx, ty = -forward.x, -forward.y
            local lx, ly = tx * math.cos(r) + ty * math.sin(r), -tx * math.sin(r) + ty * math.cos(r)

            lifted[card.key] = true
            cs.hold[card.key] = true
            H.pose(card.entity, Props.lifted(cs, entry, Spots.tiltToward(lx, ly, (angle or LOOK) * cs.looking)))
        end
    end

    layBack(cs, s, lifted)
end

local function stopLooking(cs, s)
    cs.looking = 0.0
    layBack(cs, s, {})
end

local function myTurn(cs, seat)
    local turn = cs.turn

    if turn and turn.seats[seat] and not turn.answered[seat] and GetGameTimer() < turn.endsAt then return turn end

    return nil
end

function Cash.choiceSpot(cs, s, turn, choice)
    local family = C.variants.family(cs.kind)

    if family == "blackjack" then
        if choice == "double" then return Spots.handKey("double", math.floor(tonumber(turn.hand) or 1)) end
        if choice == "split" then return Spots.handKey("main", handsOf(cs, s.seat) + 1) end
        if choice == "insure" then return "insurance" end
    elseif family == "casino_war" then
        if choice == "war" then return "war" end
    elseif choice == "play" and not Carn[cs.kind] then
        return "play"
    end

    return nil
end

function Cash.release(cs, s, spot)
    if not (cs.held and cs.held[spot]) then return end

    cs.held[spot] = nil

    if not cs.alive then return end

    local amount = Bets.mine(cs)[spot] or 0
    local at = amount > 0 and potAt(cs, s.seat, spot)

    if not at then return Bets.lay(cs, false) end

    cs.carrying = cs.carrying or {}
    cs.carrying[spot] = (cs.carrying[spot] or 0) + amount
    Cash.fall(cs, s, spot, amount, Bets.madeOf(cs, s.seat, spot, amount), at)
end

local function decide(cs, s, choice)
    local spot = Cash.choiceSpot(cs, s, cs.turn, choice)

    if spot then
        cs.held = cs.held or {}
        cs.held[spot] = true
    end

    cs.turn.answered[s.seat] = choice
    TriggerServerEvent("gg_casino:cards:decide", cs.id, choice)
    TS.front("DLC_VW_BET_DOWN")

    local started = gesture(s, choice, spot and function(scene, def)
        CreateThread(function()
            local id = scene and Scene.here(scene)
            local began = GetGameTimer()

            while id and cs.alive and IsSynchronizedSceneRunning(id) and GetGameTimer() - began < 3000 and GetSynchronizedScenePhase(id) < (def[4] or 0.33) do
                Wait(0)
            end

            Cash.release(cs, s, spot)
        end)
    end or nil)

    if spot and not started then Cash.release(cs, s, spot) end

    if s.view then s.view.closeTill = GetGameTimer() + (LINGER[choice] or LINGER_MS) end
end

local function commas(n)
    local text, k = tostring(math.floor(tonumber(n) or 0)), 0

    repeat text, k = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0

    return text
end

function Cash.text(dollars)
    return gg.util.formatMoney(math.floor(dollars))
end

local function money(n)
    return Cash.text((tonumber(n) or 0) * casino.chipKinds.unit())
end

local function insuranceOf(cs, seat)
    local stake = 0

    for key, entry in pairs(cs.board.chips[seat] or {}) do
        if key:match("^main%d*$") then stake = stake + (entry.amount or 0) end
    end

    return stake // 2
end

local function choiceText(cs, s, turn, choice, rules)
    if choice == "stand" then
        if turn.insurance then return lang:get("table_choice_no_insurance") end
        if turn.switch then return lang:get("table_choice_keep") end
        if turn.can.rescue then return lang:get("table_choice_play_on") end
    end

    if choice == "insure" then return lang:get("table_choice_insure", commas(insuranceOf(cs, s.seat))) end
    if choice == "double" and rules.free_double then return lang:get("table_choice_double_free") end
    if choice == "split" and rules.free_split then return lang:get("table_choice_split_free") end

    return lang:get("table_choice_" .. choice)
end

local function keysOf(cs, s, turn)
    if Carn[cs.kind] then return Carn[cs.kind].keys(cs, s, turn) end

    local can, out = turn.can, {}
    local rules = rulesOf(cs)
    local family = C.variants.family(cs.kind)

    for _, def in ipairs(CHOICES) do
        if can[def.choice] then out[#out + 1] = keyOf(def.choice, def.control, choiceText(cs, s, turn, def.choice, rules), def.cap) end
    end

    if family == "blackjack" then
        local hand = math.floor(tonumber(turn.hand) or 1)

        if turn.switch then litSpot(cs, s, "switch") end
        if can.insure then litSpot(cs, s, "insurance") end
        if can.double then litSpot(cs, s, Spots.handKey("double", hand)) end
        if can.split then litSpot(cs, s, Spots.handKey("main", handsOf(cs, s.seat) + 1)) end
    elseif family == "casino_war" then
        if can.war then litSpot(cs, s, "war") end
    elseif can.play then
        litSpot(cs, s, "play")
    end

    return out
end

local function decideWork(cs, s, turn, keys)
    for _, key in ipairs(keys) do
        if key.control and key.choice and turn.can[key.choice] and pressed(key.control) then
            decide(cs, s, key.choice)

            return
        end
    end
end

local GAME = { blackjack = "game_blackjack", three_card_poker = "game_three_card_poker", baccarat = "game_baccarat" }

setmetatable(GAME, { __index = function(_, kind) return "game_" .. tostring(kind) end })
local function row(tag, text)
    return { lang:get(tag), lang:get(text) }
end

local function sumOf(spots)
    local total = 0

    for _, amount in pairs(spots or {}) do total = total + (tonumber(amount) or 0) end

    return total
end

local function facesOf(cs, seat, hand, slots)
    local faces = {}

    for slot = 1, slots do
        local key = Spots.cardKey(seat, hand, slot)
        local entry = cs.board.cards[key]

        if not entry or cs.busy[key] then break end
        if entry.card ~= "XX" then faces[#faces + 1] = entry.card end
    end

    return faces
end

local function played(cs)
    local board = cs.board
    local hole = board.cards[Spots.cardKey(0, nil, C.variants.family(cs.kind) == "blackjack" and 2 or 1)]

    return (hole ~= nil and hole.up == true) or board.paid ~= nil or next(board.settled or {}) ~= nil
end

local function youHave(cs, seat, hand)
    local faces = facesOf(cs, seat, hand, 11)

    if #faces == 0 then return nil, 0 end

    local total, soft = C.blackjack.total(faces)

    if soft and total < 21 and not played(cs) then return lang:get("felt_you_have_soft", total - 10, total), total end

    return lang:get("felt_you_have", total), total
end

local function dealerText(cs)
    local faces = facesOf(cs, 0, nil, 11)

    if #faces == 0 then return nil end

    local total, soft = C.blackjack.total(faces)

    if soft and total < 21 and not played(cs) then return lang:get("table_total_soft", total - 10, total) end

    return tostring(total)
end

local function netOf(cs, seat)
    local net, had = 0, false

    for _, entry in pairs(cs.board.chips[seat] or {}) do
        had = true
        net = net + (entry.lost and -(entry.amount or 0) or (entry.profit or 0))
    end

    return net, had
end

local function biggestBet(cs, seat)
    local best, most = nil, 0

    for spot, entry in pairs(cs.board.chips[seat] or {}) do
        if (entry.amount or 0) > most then best, most = spot, entry.amount end
    end

    return best and lang:get("felt_on", commas(most), spotName(best)) or nil
end

local function stat(label, value)
    return { label = lang:get(label), value = value }
end

local function stakeOf(cs, seat)
    local total = 0

    for _, entry in pairs(cs.board.chips[seat] or {}) do
        if not entry.lost then total = total + (entry.amount or 0) end
    end

    return total
end

local function statsOf(cs, s, extra)
    local out = {}

    if C.variants.family(cs.kind) == "blackjack" then
        local dealer = dealerText(cs)

        if dealer then out[#out + 1] = stat("table_stat_dealer", dealer) end
    end

    if extra then out[#out + 1] = extra end

    local down = stakeOf(cs, s.seat)

    if down > 0 then out[#out + 1] = stat("table_stat_bet", commas(down)) end

    out[#out + 1] = stat("table_stat_chips", commas(chipsOf(s)))

    return out
end

local function clockOf(cs, key, endsAt, total)
    local now = GetGameTimer()

    if not endsAt or endsAt <= now then return nil end

    if not cs.clock or cs.clock.key ~= key then
        cs.clock = { key = key, left = endsAt - now, total = math.max(total or 0, endsAt - now) }
    end

    return cs.clock
end

local function betting(cs, s, c, pick, last)
    local mine = Bets.mine(cs)
    local down = sumOf(mine)
    local free = math.max(0, chipsOf(s) - Bets.inFlight(cs))
    local now = GetGameTimer()

    if down == 0 and free <= 0 then
        c.title, c.kick = lang:get("felt_no_chips"), lang:get("felt_no_chips_kick")

        return c
    end

    c.kick = lang:get("felt_bet_kick", lang:get(GAME[cs.kind]), commas(cs.min or 0), commas(cs.max or 0))
    c.title = down > 0 and lang:get("felt_bet_down", commas(down)) or lang:get("felt_bet_title")

    if pick.spot and byHand(cs) then
        local amount = pick.amount or 0
        local stack = pick.hover
        local line = pick.line and now < (pick.lineTill or 0) and pick.line or nil

        c.stats = {
            stack and stat("table_stat_stack", ("%s × %s"):format(commas(stack.count or 0), commas(stack.chip.value))) or stat("table_stat_amount", commas(amount)),
            stat("table_stat_chips", commas(free)),
        }

        c.rows[#c.rows + 1] = { keys = { lang:get("key_click") }, text = lang:get("table_key_drag") }

        if down > 0 then c.rows[#c.rows + 1] = { keys = { lang:get("key_right_click") }, text = lang:get("table_key_take") } end

        c.rows[#c.rows + 1] = { keys = { capOf(KEY.place) }, text = lang:get("table_key_place", commas(amount), spotName(pick.spot)), off = amount <= 0 }

        if missingOf(cs, s, last) then c.rows[#c.rows + 1] = { keys = { capOf(KEY.again, "R") }, text = lang:get("rack_again") } end
        if down > 0 then c.rows[#c.rows + 1] = { keys = { capOf(KEY.back, "C") }, text = lang:get("rack_clear") } end

        local need = needOf(cs, pick.spot)

        c.foot = line or (need and (mine[need] or 0) < 1 and lang:get("table_needs", spotName(need))) or nil
    elseif pick.spot then
        local spots = spotsOf(cs, s.seat)
        local amount = pick.amount or 0

        c.stats = { stat("table_stat_on", spotName(pick.spot)), stat("table_stat_amount", commas(amount)), stat("table_stat_chips", commas(free)) }

        c.rows[#c.rows + 1] = { keys = { ("1-%d"):format(math.min(#(pick.chips or {}), #Rack.KEYS)) }, text = lang:get("table_key_chip") }
        c.rows[#c.rows + 1] = { keys = { lang:get("key_click") }, text = lang:get(#spots > 1 and "table_key_put" or "table_key_put_one") }

        if down > 0 then c.rows[#c.rows + 1] = { keys = { lang:get("key_right_click") }, text = lang:get("table_key_take") } end
        if #spots > 1 then c.rows[#c.rows + 1] = { keys = { capOf(KEY.left, lang:get("key_left")), capOf(KEY.right, lang:get("key_right")) }, text = lang:get("table_key_spot") } end

        c.rows[#c.rows + 1] = { keys = { capOf(KEY.place) }, text = lang:get("table_key_place", commas(amount), spotName(pick.spot)), off = amount <= 0 }

        local need = needOf(cs, pick.spot)

        if need and (mine[need] or 0) < 1 then c.foot = lang:get("table_needs", spotName(need)) end
    end

    if Carn[cs.kind] and Carn[cs.kind].betting then Carn[cs.kind].betting(cs, s, c, down) end

    if cs.closesAt and cs.closesAt > now then
        if cs.closesRound ~= cs.round then cs.closesRound, cs.closesTotal = cs.round, cs.closesAt - now end

        c.clock = clockOf(cs, ("bet:%s:%d"):format(tostring(cs.round), cs.closesAt), cs.closesAt, cs.closesTotal)
    end

    return c
end

local function deciding(cs, s, c, turn, keys)
    local can = turn.can
    local now = GetGameTimer()

    turn.total = turn.total or math.max(1, turn.endsAt - now)
    c.clock = clockOf(cs, ("turn:%d"):format(turn.endsAt), turn.endsAt, turn.total)

    for _, key in ipairs(keys) do c.rows[#c.rows + 1] = { keys = key.keys, text = key.text } end

    if Carn[cs.kind] then
        Carn[cs.kind].deciding(cs, s, c, turn)
        c.stats = c.stats or statsOf(cs, s)

        return c
    end

    local family = C.variants.family(cs.kind)

    if family == "blackjack" and turn.insurance then
        c.kick, c.title = lang:get("table_insurance_kick"), lang:get("table_insurance_title")
        c.stats = statsOf(cs, s, stat("table_stat_insurance", commas(insuranceOf(cs, s.seat))))

        return c
    elseif family == "blackjack" and turn.switch then
        c.kick, c.title = lang:get("felt_turn"), lang:get("felt_switch_title")
    elseif family == "blackjack" and can.rescue then
        c.kick, c.title = youHave(cs, s.seat, math.floor(tonumber(turn.hand) or 1)) or lang:get("felt_turn"), lang:get("felt_rescue_title")
    elseif family == "blackjack" then
        local hand = math.floor(tonumber(turn.hand) or 1)

        c.kick = handsOf(cs, s.seat) > 1 and lang:get("felt_turn_hand", hand) or lang:get("felt_turn")
        c.title = youHave(cs, s.seat, hand) or lang:get("felt_turn")
    elseif family == "casino_war" then
        c.kick, c.title = lang:get("felt_turn"), lang:get("felt_war_title")
    else
        local faces = facesOf(cs, s.seat, nil, 3)

        c.kick = #faces == 3 and lang:get("felt_poker_" .. C.poker.rank(faces).class) or lang:get("felt_turn")
        c.title = lang:get("felt_poker_title")
    end

    c.stats = statsOf(cs, s)

    return c
end

local function waiting(cs, s, c)
    c.stats = statsOf(cs, s)

    if Carn[cs.kind] then return Carn[cs.kind].waiting(cs, s, c) end

    local board, seat = cs.board, s.seat
    local hole = board.cards[Spots.cardKey(0, nil, C.variants.family(cs.kind) == "blackjack" and 2 or 1)]
    local other = cs.turn and cs.turn.seat and cs.turn.seat ~= seat and GetGameTimer() < cs.turn.endsAt

    c.title = lang:get(hole and hole.up and "felt_dealer_turn" or other and "felt_other_turn" or "felt_dealing")

    if C.variants.family(cs.kind) == "blackjack" then
        local have, total = youHave(cs, seat, 1)

        c.kick = have

        local dealer = hole and hole.up and (C.blackjack.total(facesOf(cs, 0, nil, 11))) or 0

        if total > 21 and handsOf(cs, seat) == 1 then
            c.title, c.tone = lang:get("felt_bust"), "bust"
        elseif dealer > 21 then
            c.title, c.tone = lang:get("felt_dealer_bust"), handsOf(cs, seat) == 1 and "win" or nil
        end
    elseif cs.kind == "three_card_poker" then
        local faces = facesOf(cs, seat, nil, 3)

        if board.folded[seat] then
            c.title = lang:get("felt_folded")
        else
            if #faces == 3 then c.kick = lang:get("felt_poker_" .. C.poker.rank(faces).class) end
            if cs.turn and not (hole and hole.up) then c.title = lang:get("felt_waiting") end
        end
    else
        c.kick = biggestBet(cs, seat)
    end

    return c
end

local function hintOf(cs, s, turn, keys, pick, last)
    local c = { rows = {} }

    if s.squeeze then
        c.title = lang:get("table_squeeze_title")
        c.rows[1] = { keys = { lang:get("key_click") }, text = lang:get("table_key_squeeze") }
        c.rows[2] = { keys = { capOf(KEY.place) }, text = lang:get("table_key_turn") }

        return c
    end

    if cs.phase == "betting" then return betting(cs, s, c, pick, last) end
    if turn then return deciding(cs, s, c, turn, keys) end

    if cs.board.paid or (cs.board.settled and cs.board.settled[s.seat]) then
        local net, had = netOf(cs, s.seat)
        local dollars = net * casino.chipKinds.unit() + (tonumber((cs.board.change or {})[s.seat]) or 0)

        c.kick = lang:get("felt_next_round")

        if not had then
            c.title = lang:get("felt_sat_out")
        elseif dollars > 0 then
            c.title, c.tone = lang:get("felt_won", Cash.text(dollars)), "win"
        elseif dollars < 0 then
            c.title, c.tone = lang:get("felt_lost", Cash.text(-dollars)), "bust"
        else
            c.title = lang:get("felt_even")
        end

        return c
    end

    if cs.phase ~= "playing" then
        c.title = lang:get("felt_idle")

        return c
    end

    if not next(cs.board.chips[s.seat] or {}) then
        c.title, c.kick = lang:get("felt_sat_out"), lang:get("felt_next_bets")

        return c
    end

    return waiting(cs, s, c)
end

local function panel(cs, s, c, view)
    local rows = c.rows or {}

    if not s.squeeze then
        if #ownCards(cs, s) > 0 and view.shown ~= "close" then rows[#rows + 1] = { keys = { lang:get("key_click") }, text = lang:get("table_key_cards") } end
        if view.shown == "eyes" then rows[#rows + 1] = { keys = { lang:get("key_mouse") }, text = lang:get("seat_key_look") } end

        local to = view.shown == "close" and view.chosen or (view.chosen == "eyes" and "table" or "eyes")

        rows[#rows + 1] = { keys = { K.cap(V.KEYS.swap, "V") }, text = lang:get(to == "table" and "table_key_view_table" or "table_key_view_eyes") }
    end

    rows[#rows + 1] = { keys = { lang:get("key_esc") }, text = lang:get("seat_key_stand") }

    K.show(rows, nil, nil, { kick = c.kick, title = c.title, tone = c.tone, stats = c.stats, clock = c.clock, foot = c.foot })
end

local function deckOn(cs)
    return byHand(cs) and Deck.SPOTS ~= nil and Deck.SPOTS[cs.kind] ~= nil
end

local function shortOf(n, count)
    local function cut(x, unit) return (("%.1f"):format(x):gsub("%.0$", "")) .. unit end

    if not count then n = n * casino.chipKinds.unit() end

    if n >= 1000000 then return cut(n / 1000000, "M") end
    if n >= 1000 then return cut(n / 1000, "K") end

    return tostring(n)
end

local function refuse(pick, why)
    pick.line, pick.lineTill = why, GetGameTimer() + 2500
    TS.error()
end

local LAST_CALL = 500

local function costOf(cs, spot)
    return (spot == "main" and rulesOf(cs).switch == true) and 2 or 1
end

local function counted(s)
    local who = Seats.who(s.id)[s.seat]

    return who ~= nil and (who.free or who.held) ~= nil
end

local function leftNow(cs, s)
    local out = {}

    if counted(s) then
        local counts = heldNow(cs, s)

        for index, chip in ipairs(Pile.chips()) do out[chip.value] = counts[index] or 0 end
    else
        local free = math.max(0, chipsOf(s) - Bets.inFlight(cs) - worthOf(stakedAll(cs)))

        for _, chip in ipairs(Pile.chips()) do out[chip.value] = free // chip.value end
    end

    return out
end

local function stakesNow(cs, s)
    local out, total, why = {}, 0, nil

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        local parts = cs.staked[spot]
        local worth = worthOf(parts)

        if worth > 0 then
            local least, most = limitsOf(cs, spot)
            local need = needOf(cs, spot)

            if need and not out[need] then
                why = why or lang:get("table_needs", spotName(need))
            elseif worth < least then
                why = why or lang:get("deck_under_min", money(least))
            elseif worth > most then
                why = why or lang:get("rack_over")
            else
                out[spot], total = parts, total + worth * costOf(cs, spot)
            end
        end
    end

    if total > math.max(0, chipsOf(s) - Bets.inFlight(cs)) then why = lang:get("rack_no_chips") end

    return out, total, why
end

local ONE_PILE = { { 0.0, 0.0 } }
local POT_HIGH = 12
local HOP_MS = 150
local HOP_UP = 0.03

local function hop(pile, to, after)
    local tower = pile and pile.towers[1]

    if not tower then
        if after then after() end

        return
    end

    local from = tower.base
    local began = GetGameTimer()

    CreateThread(function()
        while DoesEntityExist(Pile.top(tower) or 0) do
            local u = math.min(1.0, (GetGameTimer() - began) / HOP_MS)
            local along = u * u * (3.0 - 2.0 * u)

            Pile.move(tower, from + (to - from) * along + UP * (math.sin(u * math.pi) * HOP_UP))

            if u >= 1.0 then break end

            Wait(0)
        end

        if after then after() end
    end)
end

local function potOf(cs, s, spot)
    cs.pot = cs.pot or {}

    if cs.pot[spot] then return cs.pot[spot] end

    local at, around = potAt(cs, s.seat, spot)

    if not at then return nil end

    local h = math.rad(s.facing)
    local rx, ry, fx, fy = math.cos(h), math.sin(h), -math.sin(h), math.cos(h)
    local feet = {}

    for index, off in ipairs(around or ONE_PILE) do
        feet[index] = at + vector3(rx * off[1] + fx * off[2], ry * off[1] + fy * off[2], 0.0)
    end

    cs.pot[spot] = { at = at, feet = feet, facing = s.facing, lots = {}, cash = Cash.here(cs) or nil }

    return cs.pot[spot]
end

local function topOf(lot)
    local run = lot.runs[#lot.runs]

    return run and run[1] or nil
end

local function lotFor(pot, value)
    local slot = pot.cash and 1 or nil

    for index = #pot.feet, 1, -1 do
        local lot = pot.lots[index]

        if not slot and lot and topOf(lot) == value and lot.count < POT_HIGH then slot = index end
    end

    for index = 1, #pot.feet do
        if not slot and (not pot.lots[index] or pot.lots[index].count == 0) then slot = index end
    end

    if not slot then
        for index = 1, #pot.feet do
            if not slot or pot.lots[index].count < pot.lots[slot].count then slot = index end
        end
    end

    pot.lots[slot] = pot.lots[slot] or { runs = {}, count = 0, air = 0, flights = {}, hands = {} }

    return slot
end

local function lotAdd(lot, value, count)
    local top = lot.runs[#lot.runs]

    if top and top[1] == value then top[2] = top[2] + count else lot.runs[#lot.runs + 1] = { value, count } end

    lot.count = lot.count + count
end

local function lotTake(lot, value)
    local under = lot.count

    for index = #lot.runs, 1, -1 do
        local run = lot.runs[index]

        under = under - run[2]

        if run[1] == value then
            local at = under + run[2] - 1

            run[2], lot.count = run[2] - 1, lot.count - 1

            if run[2] == 0 then
                table.remove(lot.runs, index)

                local below, above = lot.runs[index - 1], lot.runs[index]

                if below and above and below[1] == above[1] then
                    below[2] = below[2] + above[2]
                    table.remove(lot.runs, index)
                end
            end

            lot.air = math.min(lot.air, lot.count)

            return at
        end
    end

    return nil
end

local function fitHands(lot)
    local sum = 0

    for _, count in ipairs(lot.hands) do sum = sum + count end

    while sum > lot.count do
        local last = #lot.hands
        local cut = math.min(lot.hands[last], sum - lot.count)

        lot.hands[last], sum = lot.hands[last] - cut, sum - cut

        if lot.hands[last] == 0 then table.remove(lot.hands) end
    end

    if sum < lot.count then lot.hands[#lot.hands + 1] = lot.count - sum end
end

local function lastOf(pot, value)
    for index = #pot.feet, 1, -1 do
        local lot = pot.lots[index]

        if lot and topOf(lot) == value then return index end
    end

    for index = #pot.feet, 1, -1 do
        for _, run in ipairs(pot.lots[index] and pot.lots[index].runs or {}) do
            if run[1] == value then return index end
        end
    end

    return nil
end

local function shownOf(lot)
    local out, left = {}, lot.count - lot.air

    for _, run in ipairs(lot.runs) do
        if left <= 0 then break end

        local count = math.min(run[2], left)

        out[#out + 1] = { run[1], count }
        left = left - count
    end

    return out
end

local function drawLot(pot, slot)
    local lot = pot.lots[slot]
    local shown, runs, left = shownOf(lot), {}, Pile.TALL

    for index = #shown, 1, -1 do
        if left <= 0 then break end

        local count = math.min(shown[index][2], left)

        table.insert(runs, 1, { shown[index][1], count })
        left = left - count
    end

    local parts = {}

    for _, run in ipairs(runs) do parts[#parts + 1] = run[2] .. "x" .. run[1] end

    local sig = table.concat(parts, ",")

    if sig == lot.sig then return end

    local token = {}

    lot.sig, lot.drawing = sig, token

    local pile = #runs > 0 and Pile.runs(pot.feet[slot], pot.facing, runs) or nil

    if lot.drawing ~= token then
        Pile.clear(pile)

        return
    end

    local old = lot.pile

    lot.pile = pile

    if old then Pile.after(old.towers) end
end

local function potTowers(cs)
    local out = {}

    for spot, pot in pairs(cs.pot or {}) do
        for slot, lot in pairs(pot.lots) do
            local tower = lot.pile and lot.pile.towers[1]

            if tower then
                tower.spot, tower.slot = spot, slot
                out[#out + 1] = tower
            end
        end
    end

    return out
end

local function homeTop(cs, s, value, more)
    local chips = Pile.chips()
    local spots = casino.tables.bank(cs.state, s.seat)

    if #chips == 1 and #spots > 0 then
        local have = (heldNow(cs, s)[1] or 0) + more
        local index = math.min(#spots, have // Pile.TALL + 1)

        return spots[index] + UP * (math.min(Pile.TALL, have - (index - 1) * Pile.TALL) * Pile.CHIP)
    end

    if #spots >= #chips then
        local counts = heldNow(cs, s)

        for index, chip in ipairs(chips) do
            if chip.value == value then return spots[index] + UP * (math.min(Pile.TALL, (counts[index] or 0) + more) * Pile.CHIP) end
        end
    end

    return casino.tables.spot(cs.state, s.seat)
end

local function goHome(cs, s, value, count, from)
    if Cash.here(cs) then return end

    cs.returning = cs.returning or {}

    local more = cs.returning[value] or 0

    cs.returning[value] = more + count

    local to = homeTop(cs, s, value, more)
    local pile = Pile.runs(from, s.facing, { { value, 0 }, { value, math.min(count, Pile.TALL) } })

    hop(pile, to, function()
        local back = cs.returning or {}
        local left = (back[value] or 0) - count

        back[value] = left > 0 and left or nil
        chipSound(to, pile)
        Pile.after(pile.towers)
    end)
end

local function pots(cs, s, staked)
    cs.pot = cs.pot or {}

    for spot, pot in pairs(cs.pot) do
        if not (staked and staked[spot]) then
            for slot, lot in pairs(pot.lots) do
                local z = 0

                for _, run in ipairs(shownOf(lot)) do
                    goHome(cs, s, run[1], run[2], pot.feet[slot] + UP * (math.min(z, Pile.TALL) * Pile.CHIP))
                    z = z + run[2]
                end

                if lot.pile then Pile.after(lot.pile.towers) end
            end

            cs.pot[spot] = nil
        end
    end

    for spot, parts in pairs(staked or {}) do
        local pot = potOf(cs, s, spot)

        if pot then
            local have = {}

            for _, lot in pairs(pot.lots) do
                for _, run in ipairs(lot.runs) do have[run[1]] = (have[run[1]] or 0) + run[2] end
            end

            for value, count in pairs(have) do
                for _ = 1, count - (parts[value] or 0) do
                    local slot = lastOf(pot, value)

                    if slot then lotTake(pot.lots[slot], value) end
                end
            end

            for _, chip in ipairs(Pile.chips()) do
                for _ = 1, (parts[chip.value] or 0) - (have[chip.value] or 0) do
                    lotAdd(pot.lots[lotFor(pot, chip.value)], chip.value, 1)
                end
            end

            for slot, lot in pairs(pot.lots) do
                fitHands(lot)
                drawLot(pot, slot)
            end
        end
    end
end

local function potLaid(cs, spot)
    local pot = cs.pot and cs.pot[spot]

    if not pot then return nil end

    cs.pot[spot] = nil

    local towers = {}

    for slot = 1, #pot.feet do
        local lot = pot.lots[slot]

        if lot then
            lot.air = 0
            drawLot(pot, slot)

            if lot.pile then towers[#towers + 1] = lot.pile.towers[1] end
        end
    end

    return #towers > 0 and { spots = pot.feet, facing = pot.facing, towers = towers } or nil
end

local function fly(cs, s, value, spot, hand)
    local pot = potOf(cs, s, spot)

    if not pot then return end

    local tower = stackOf(stacksOf(cs, s), value)
    local from = tower and tower.base + UP * tower.height
    local groups = {}

    chipSound(pot.at, { count = hand or 1, worth = value * (hand or 1) })

    for _ = 1, hand or 1 do
        local slot = lotFor(pot, value)
        local group = groups[#groups]

        if not group or group.slot ~= slot then
            group = { slot = slot, lot = pot.lots[slot], under = pot.lots[slot].count, count = 0 }
            groups[#groups + 1] = group
        end

        lotAdd(group.lot, value, 1)
        group.count = group.count + 1
    end

    for _, group in ipairs(groups) do
        local lot = group.lot

        lot.hands[#lot.hands + 1] = group.count

        if from then
            group.flight = { count = group.count }
            lot.air = lot.air + group.count
            lot.flights[#lot.flights + 1] = group.flight
        end
    end

    if not from then return end

    for _, group in ipairs(groups) do
        local lot, flight, slot = group.lot, group.flight, group.slot

        flight.pile = Pile.runs(from, s.facing, { { value, 0 }, { value, math.min(group.count, Pile.TALL) } })

        if flight.gone then
            Pile.clear(flight.pile)
        else
            local pile = flight.pile

            hop(pile, pot.feet[slot] + UP * (math.min(group.under, Pile.TALL) * Pile.CHIP), function()
                if flight.gone then return end

                for index, each in ipairs(lot.flights) do
                    if each == flight then table.remove(lot.flights, index) break end
                end

                lot.air = math.max(0, lot.air - flight.count)

                if cs.pot and cs.pot[spot] == pot then drawLot(pot, slot) end
                if pile then Pile.after(pile.towers) end
            end)
        end
    end
end

local function whyNot(cs, s, pick, value, hand)
    local spot = pick.spot
    local need = needOf(cs, spot)
    local _, most = limitsOf(cs, spot)

    hand = hand or 1

    if need and worthOf(cs.staked[need]) <= 0 then return lang:get("table_needs", spotName(need)) end

    if (leftNow(cs, s)[value] or 0) < hand then
        return hand > 1 and lang:get("rack_no_chips") or lang:get("deck_chip_none", "$" .. shortOf(value))
    end

    if worthOf(cs.staked[spot]) + value * hand > most then return lang:get("rack_over") end

    return nil
end

local function putChip(cs, s, pick, value, hand)
    local spot = pick.spot
    local why = whyNot(cs, s, pick, value, hand)

    if why then return refuse(pick, why) end

    cs.staked[spot] = cs.staked[spot] or {}
    cs.staked[spot][value] = (cs.staked[spot][value] or 0) + (hand or 1)
    pick.line, pick.redraw = nil, true

    fly(cs, s, value, spot, hand)
end

local function takeChip(cs, s, pick, value, spot, slot, hand)
    spot = spot or pick.spot

    local parts = cs.staked[spot]
    local pot = cs.pot and cs.pot[spot]
    local left = math.min(hand or 1, parts and parts[value] or 0)

    if left <= 0 then return end

    parts[value] = parts[value] > left and parts[value] - left or nil

    if not next(parts) then cs.staked[spot] = nil end

    pick.line, pick.redraw = nil, true

    while left > 0 do
        local at = slot or (pot and lastOf(pot, value))
        local lot = pot and at and pot.lots[at]
        local flight = lot and lot.air > 0 and topOf(lot) == value and lot.flights[#lot.flights] or nil
        local turned = flight ~= nil and flight.count <= left
        local from, took, under = nil, 0, nil

        slot = nil

        if turned then
            from = flight.pile and flight.pile.towers[1] and flight.pile.towers[1].base or nil
            table.remove(lot.flights)
            flight.gone = true
            lot.air = lot.air - flight.count
            Pile.clear(flight.pile)
        end

        local want = turned and flight.count or left

        while lot and took < want do
            local was = lotTake(lot, value)

            if not was then break end

            took, under = took + 1, was
        end

        if took == 0 then
            TS.front("DLC_VW_BET_HIGHLIGHT")

            return
        end

        left = left - took
        fitHands(lot)
        drawLot(pot, at)
        goHome(cs, s, value, took, from or pot.feet[at] + UP * (math.min(under, Pile.TALL) * Pile.CHIP))
    end
end

local function fill(left, want, most)
    local parts, rest = {}, want
    local chips = Pile.chips()

    for _, chip in ipairs(chips) do
        local take = math.min(left[chip.value] or 0, rest // chip.value)

        if take > 0 then parts[chip.value], rest = take, rest - take * chip.value end
    end

    for index = #chips, 1, -1 do
        local value = chips[index].value

        if rest > 0 and value >= rest and (left[value] or 0) > (parts[value] or 0) and want - rest + value <= most then
            parts[value], rest = (parts[value] or 0) + 1, 0
        end
    end

    return parts
end

function Cash.parts(amount)
    local any = {}

    for _, chip in ipairs(Pile.chips()) do any[chip.value] = math.maxinteger end

    local parts = fill(any, amount, amount)

    return amount > 0 and worthOf(parts) == amount and parts or nil
end

function Cash.range(cs, s, spot)
    local least, most = limitsOf(cs, spot)
    local others = worthOf(stakedAll(cs)) - worthOf(cs.staked[spot])
    local room = math.max(0, chipsOf(s) - Bets.inFlight(cs) - others) + (Bets.mine(cs)[spot] or 0)
    local top = math.max(least, math.min(most, room))

    while top > least and not Cash.parts(top) do top = top - 1 end

    return least, most, top, room
end

function Cash.amount(cs, s, pick, spot)
    local least, most, top, room = Cash.range(cs, s, spot)
    local want = (pick.cashAt and pick.cashAt[spot]) or (Bets.mine(cs)[spot] or 0)

    if want <= 0 then want = pick.lastParts and worthOf(pick.lastParts[spot]) or 0 end
    if want <= 0 then want = least end

    return math.max(least, math.min(top, want)), least, most, top, room
end

function Cash.to(cs, s, pick, want)
    local spot = pick.spot
    local was, least, most, top, room = Cash.amount(cs, s, pick, spot)
    local to = math.max(least, math.min(top, math.floor(want)))
    local why = nil

    if want < least then
        why = { lang:get("deck_help_min", money(least)), "limit" }
    elseif want > top then
        why = room < most and { lang:get("poker_screen_have", money(room)), "cash" } or { lang:get("deck_help_max", money(most)), "limit" }
    end

    pick.cashAt = pick.cashAt or {}
    pick.cashAt[spot] = to
    pick.cashWhy = why and { text = why[1], why = why[2], till = GetGameTimer() + 2500 } or nil
    pick.redraw = true

    if to ~= was then TS.front(to > was and "DLC_VW_BET_UP" or "DLC_VW_BET_DOWN") else TS.error() end
end

function Cash.turn(cs, s, pick, turn)
    local amount, least, most = Cash.amount(cs, s, pick, pick.spot)
    local steps = casino.cashTables.steps(least, most)
    local to = amount + turn

    if turn > 0 then
        for _, step in ipairs(steps) do
            if step > amount then to = step break end
        end
    else
        for i = #steps, 1, -1 do
            if steps[i] < amount then to = steps[i] break end
        end
    end

    Cash.to(cs, s, pick, to)
end

function Cash.place(cs, s, pick)
    local spot = pick.spot
    local amount = Cash.amount(cs, s, pick, spot)
    local mine = Bets.mine(cs)
    local need = needOf(cs, spot)

    if need and (mine[need] or 0) <= 0 then
        local why = amount == worthOf(cs.staked[spot]) and lang:get("deck_cash_rides", spotName(need)) or Cash.whyNot(cs, s, pick, amount, true)

        if why then
            pick.cashWhy, pick.redraw = { text = why, till = GetGameTimer() + 2500 }, true

            return refuse(pick, why)
        end

        cs.staked[spot] = Cash.parts(amount)
        pick.cashWhy, pick.line, pick.redraw = nil, nil, true
        TS.front("DLC_VW_BET_HIGHLIGHT")

        return
    end

    local down = mine[spot] or 0
    local add = amount - down
    local why = add <= 0 and lang:get("deck_help_clear") or Cash.whyNot(cs, s, pick, add)

    if not why and Bets.inFlight(cs) > 0 then return TS.error() end

    if why then
        pick.cashWhy, pick.redraw = { text = why, till = GetGameTimer() + 2500 }, true

        return refuse(pick, why)
    end

    if sumOf(mine) <= 0 then pick.lastParts = {} end

    pick.lastParts = pick.lastParts or {}
    pick.lastParts[spot] = Cash.parts(amount)
    pick.cashWhy, pick.line, pick.redraw = nil, nil, true
    bet(cs, s, spot, add, { parts = Cash.parts(add) })

    local free = math.max(0, chipsOf(s) - Bets.inFlight(cs))

    for _, other in ipairs(spotsOf(cs, s.seat)) do
        local parts = cs.staked[other]
        local worth = worthOf(parts)

        if parts and needOf(cs, other) == spot and worth > 0 and worth <= free then
            pick.lastParts[other] = copyOf(parts)
            bet(cs, s, other, worth, { parts = parts })
            cs.staked[other], free = nil, free - worth
        end
    end

    Bets.lay(cs, false)
    TS.front("DLC_VW_BET_DOWN")
end

function Cash.again(cs, s, pick)
    local last = pick.lastParts
    local free = math.max(0, chipsOf(s) - Bets.inFlight(cs))
    local any, total = false, 0

    for _, parts in pairs(last or {}) do total = total + worthOf(parts) end

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        local want = last and worthOf(last[spot]) or 0
        local least = limitsOf(cs, spot)
        local need = needOf(cs, spot)

        if want >= least and want <= free and (not need or any) and Cash.parts(want) then
            bet(cs, s, spot, want, { parts = Cash.parts(want) })
            free, any = free - want, true
        end
    end

    if not any then return refuse(pick, lang:get("deck_cash_none", money(total))) end

    pick.line, pick.redraw = nil, true
    Bets.lay(cs, false)
    TS.front("DLC_VW_BET_DOWN")
end

function Cash.typeStart(cs, s, pick)
    local lock = casino.seatLock

    if not (lock and lock.typing and lock.typing(true)) then return TS.error() end

    pick.typing, pick.cashWhy, pick.redraw = { spot = pick.spot, text = "" }, nil, true
    TS.front("DLC_VW_BET_HIGHLIGHT")
end

function Cash.typeEnd(cs, s, pick, take)
    local t = pick.typing

    if not t then return true end

    pick.typing, pick.redraw = nil, true
    casino.seatLock.typing(false)

    if not take or t.text == "" then return true end

    local unit = casino.chipKinds.unit()
    local dollars = tonumber(t.text) or 0
    local spot = pick.spot

    pick.spot = t.spot
    Cash.to(cs, s, pick, dollars // unit)

    local stood = Cash.amount(cs, s, pick, t.spot) * unit == dollars

    pick.spot = spot

    return stood
end

function Cash.typeWork(cs, s, pick)
    local t = pick.typing
    local was = t.text
    local key = casino.seatLock.amount(t)

    if key == "enter" then
        if not Cash.typeEnd(cs, s, pick, true) then return false end

        Cash.place(cs, s, pick)
    elseif key == "cancel" or key == "lost" then
        Cash.typeEnd(cs, s, pick, false)
        TS.front("DLC_VW_BET_UP")
    elseif t.text ~= was then
        pick.redraw = true
        TS.front("DLC_VW_BET_HIGHLIGHT")
    end

    return nil
end

function Cash.press(cs, s, pick, what)
    local side, nth = what:match("^(%a+)(%d)$")
    local amount, least, most, top = Cash.amount(cs, s, pick, pick.spot)

    if side == "less" or side == "more" then
        local size = casino.cashTables.nudges(least, most)[tonumber(nth)]

        if not size then return false end

        Cash.to(cs, s, pick, amount + (side == "more" and size or -size))
    elseif what == "max" then
        Cash.to(cs, s, pick, amount >= top and top + 1 or top)
    elseif what == "place" then
        Cash.place(cs, s, pick)
    elseif what == "amount" then
        if not pick.typing then Cash.typeStart(cs, s, pick) end
    else
        return false
    end

    return true
end

function Cash.stepWord(n)
    local worth = n * casino.chipKinds.unit()

    if worth >= 1000 then return shortOf(n) end

    return tostring(math.floor(worth + 0.5))
end

function Cash.view(cs, s, pick, view, target)
    local amount, least, most, top, room = Cash.amount(cs, s, pick, target)
    local sizes = casino.cashTables.nudges(least, most)
    local need = needOf(cs, target)
    local mine = Bets.mine(cs)
    local rides = need and (mine[need] or 0) <= 0 and lang:get("deck_cash_rides", spotName(need)) or nil
    local short = room < least
    local built = rides and worthOf(cs.staked[target]) or mine[target] or 0
    local said = money(amount)
    local name = (Deck.tabName or spotName)(target)
    local why = pick.cashWhy and GetGameTimer() < pick.cashWhy.till and pick.cashWhy or nil
    local typing = pick.typing and pick.typing.spot == target and pick.typing or nil
    local typed = typing and typing.text ~= "" and casino.seatLock.amountText(typing) or nil
    local step = {
        label = #spotsOf(cs, s.seat) > 1 and name or lang:get("table_stat_amount"),
        amount = typing and casino.seatLock.amountText(typing) or said,
        typing = typing ~= nil,
        limit = lang:get("poker_screen_range", money(least), money(most)),
        amountHelp = lang:get(typing and "deck_cash_typing" or "deck_help_amount"),
        less = {}, more = {},
        max = { label = lang:get("deck_max"), off = amount >= top, help = lang:get("deck_help_max", money(top)) },
        place = {
            label = lang:get("deck_bet", typed or said),
            off = short or (not typed and ((rides and amount == built) or (not rides and amount <= built))),
            help = (short and lang:get("deck_cash_none", money(least))) or (typed and lang:get("deck_help_place", typed, name)) or rides
                or (amount == built and lang:get("felt_bet_down", money(built))) or (amount < built and lang:get("deck_help_clear"))
                or lang:get("deck_help_place", said, name),
        },
    }

    for i = #sizes, 1, -1 do step.less[#step.less + 1] = { id = "less" .. i, label = "−" .. Cash.stepWord(sizes[i]), off = amount <= least } end
    for i = 1, #sizes do step.more[#step.more + 1] = { id = "more" .. i, label = "+" .. Cash.stepWord(sizes[i]), off = amount >= top } end

    if why then
        step.line, step.tone, step.off, step.why = why.text, "bad", why.why ~= nil, why.why
    elseif short then
        step.line, step.tone, step.off, step.why = lang:get("deck_cash_none", money(least)), "bad", true, "cash"
    elseif typing then
        step.line, step.tone = lang:get("deck_cash_typing"), "dim"
    elseif rides then
        step.line, step.tone = rides, "dim"
    elseif C.variants.family(cs.kind) == "baccarat" and (target == "player" or target == "banker") and built == 0 then
        step.line, step.tone = lang:get("deck_baccarat_how"), "dim"
    else
        step.line, step.tone = view.limit, "dim"
    end

    view.step = step
    view.label, view.amount = lang:get("deck_your_bet"), money(sumOf(mine) + worthOf(stakedAll(cs)))
end

function Cash.whyNot(cs, s, pick, amount, kept)
    local spot = pick.spot
    local need = needOf(cs, spot)
    local _, most = limitsOf(cs, spot)
    local mine = Bets.mine(cs)
    local others = kept and worthOf(stakedAll(cs)) - worthOf(cs.staked[spot]) or 0

    if not kept and need and (mine[need] or 0) <= 0 then return lang:get("table_needs", spotName(need)) end
    if math.max(0, chipsOf(s) - Bets.inFlight(cs) - others) < amount then return lang:get("deck_cash_none", money(amount)) end
    if (kept and 0 or mine[spot] or 0) + amount > most then return lang:get("rack_over") end
    if not Cash.parts(amount) then return lang:get("deck_cash_short") end

    return nil
end

local function fillTo(cs, s, pick, what)
    local spot = pick.spot
    local need = needOf(cs, spot)

    if need and worthOf(cs.staked[need]) <= 0 then return refuse(pick, lang:get("table_needs", spotName(need))) end

    local was = cs.staked[spot]

    cs.staked[spot] = nil

    local least, most = limitsOf(cs, spot)
    local parts = fill(leftNow(cs, s), what == "min" and least or most, most)

    if worthOf(parts) < least then
        cs.staked[spot] = was

        return refuse(pick, lang:get("rack_no_chips"))
    end

    cs.staked[spot] = parts
    pick.line, pick.redraw = nil, true
    TS.front("DLC_VW_BET_HIGHLIGHT")
end

local function repeatBet(cs, s, pick)
    local any = false

    cs.staked = {}

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        local was = pick.lastParts and pick.lastParts[spot]

        if was then
            local left = leftNow(cs, s)
            local least, most = limitsOf(cs, spot)
            local same = true

            for value, count in pairs(was) do same = same and (left[value] or 0) >= count end

            local parts = same and copyOf(was) or fill(left, worthOf(was), most)

            if worthOf(parts) >= least then cs.staked[spot], any = parts, true end
        end
    end

    pick.redraw = true

    if not any then return refuse(pick, lang:get("rack_no_chips")) end

    TS.front("DLC_VW_BET_HIGHLIGHT")
end

local function backOut(cs, s, pick)
    if next(cs.staked) then
        cs.staked = {}
        pick.line, pick.redraw = nil, true
        TS.front("DLC_VW_BET_UP")

        return
    end

    if Cash.here(cs) then
        if clear(cs, s) and pick.lastParts then
            pick.backAt = cs.closesAt

            for spot, parts in pairs(pick.lastParts) do
                pick.cashAt = pick.cashAt or {}
                pick.cashAt[spot] = worthOf(parts)
            end

            pick.redraw = true
        end

        return
    end

    local kept = {}

    for spot in pairs(pick.lastParts or {}) do
        local key = s.seat .. ":" .. spot

        kept[key], cs.stacks[key] = cs.stacks[key], nil
    end

    if clear(cs, s) and pick.lastParts then
        pick.backAt = cs.closesAt

        for spot, parts in pairs(pick.lastParts) do cs.staked[spot] = copyOf(parts) end

        pots(cs, s, cs.staked)

        for _, have in pairs(kept) do Pile.after(have.pile.towers) end

        pick.redraw = true
    else
        for key, have in pairs(kept) do cs.stacks[key] = have end
    end
end

local function push(cs, s, pick)
    if sumOf(Bets.mine(cs)) > 0 or Bets.inFlight(cs) > 0 then return false end

    local now, total, why = stakesNow(cs, s)

    if why or total <= 0 then
        refuse(pick, why or lang:get(Cash.here(cs) and "deck_hint_bet_cash" or "deck_hint_bet"))

        return false
    end

    local cash = Cash.here(cs)
    local laid = false

    if not cash then pots(cs, s, cs.staked) end

    pick.lastParts = {}

    for _, spot in ipairs(spotsOf(cs, s.seat)) do
        if now[spot] then
            local pile = not cash and potLaid(cs, spot) or nil

            pick.lastParts[spot] = copyOf(now[spot])
            laid = laid or pile ~= nil
            bet(cs, s, spot, worthOf(now[spot]), { parts = now[spot], laid = pile })
        end
    end

    if laid then gesture(s, "bet") end

    cs.staked = {}
    pick.line, pick.redraw = nil, true
    Bets.lay(cs, false)
    TS.front("DLC_VW_BET_DOWN")

    return true
end

local function deckTray(most, kinds)
    local own = {}

    for _, kind in ipairs(casino.chipKinds.list()) do
        own[#own + 1] = { value = kind.units, slot = kind.slot, color = kind.color }
    end

    if kinds or casino.chipKinds.single() == nil or not own[1] then return own end

    kinds = own

    local out = {}

    for _, hand in ipairs(casino.chipKinds.hands(most)) do
        out[#out + 1] = { value = kinds[1].value, slot = kinds[1].slot, color = kinds[1].color, hand = hand }
    end

    return out
end

local function partsView(parts)
    local out = {}

    for _, chip in ipairs(deckTray(nil, true)) do
        local count = parts and parts[chip.value] or 0

        if count > 0 then out[#out + 1] = { slot = chip.slot, color = chip.color, value = shortOf(chip.value), count = count } end
    end

    return out
end

local function spotHelp(cs, spot)
    local own = ("deck_help_spot_%s_%s"):format(tostring(cs.kind), tostring(spot))
    local text = lang:get(own)

    if text == own then text = lang:get("deck_help_spot_" .. tostring(spot)) end

    if (Bets.mine(cs)[spot] or 0) > 0 then text = text .. " " .. lang:get("deck_help_take") end

    return text
end

local function totalOf(cs, seat, hand)
    local faces = facesOf(cs, seat, hand, 11)

    if #faces == 0 then return nil end

    local total, soft = C.blackjack.total(faces)

    if soft and total < 21 and not played(cs) then return lang:get("table_total_soft", total - 10, total) end

    return tostring(total)
end

local function seenOf(cs, s, pick)
    local seen = pick.seen

    if not seen or seen.round ~= cs.round then
        seen = { round = cs.round }
        pick.seen = seen
    end

    local mine, theirs = facesOf(cs, s.seat, 1, 11), facesOf(cs, 0, nil, 11)

    if #mine > 0 then
        seen.you, seen.youN, seen.cards = totalOf(cs, s.seat, 1), (C.blackjack.total(mine)), #mine
        seen.split = seen.split or handsOf(cs, s.seat) > 1
    end

    if #theirs > 0 then seen.dealer, seen.dealerN = dealerText(cs), (C.blackjack.total(theirs)) end

    return seen
end

local function whyOf(seen, net)
    local you, dealer = seen.youN, seen.dealerN

    if not you or seen.split then return nil end

    local key, a, b

    if you > 21 then
        key = "deck_why_bust"
    elseif you == 21 and seen.cards == 2 and net > 0 then
        key = "deck_why_blackjack"
    elseif not dealer then
        return nil
    elseif dealer > 21 then
        key = "deck_why_dealer_bust"
    elseif you > dealer then
        key, a, b = "deck_why_higher", tostring(you), tostring(dealer)
    elseif you < dealer then
        key, a, b = "deck_why_lower", tostring(dealer), tostring(you)
    else
        key = "deck_why_push"
    end

    local lost = key == "deck_why_bust" or key == "deck_why_lower"
    local won = key == "deck_why_blackjack" or key == "deck_why_dealer_bust" or key == "deck_why_higher"

    if (net < 0 and lost) or (net > 0 and won) or (net == 0 and key == "deck_why_push") then return lang:get(key, a, b) end

    return nil
end

local function stakeOfHand(cs, seat, hand, spot)
    local entry = (cs.board.chips[seat] or {})[Spots.handKey(spot or "main", hand)]

    return entry and entry.amount or 0
end

local ALWAYS = { hit = true, stand = true, double = true, split = true }

local function deckChoices(cs, s, turn)
    local g = Carn[cs.kind]

    if g and g.deckChoices then return g.deckChoices(cs, s, turn) end

    local can, rules, out = turn.can, rulesOf(cs), {}
    local hand = math.floor(tonumber(turn.hand) or 1)
    local fixed = not turn.insurance and not turn.switch and C.variants.family(cs.kind) == "blackjack"

    for _, def in ipairs(CHOICES) do
        local choice = def.choice

        if can[choice] or (fixed and ALWAYS[choice]) then
            local label, sub, help = choiceText(cs, s, turn, choice, rules), nil, "deck_help_" .. choice

            if choice == "insure" then
                label, sub = lang:get("deck_choice_insure"), "+" .. commas(insuranceOf(cs, s.seat))
            elseif choice == "play" or choice == "war" then
                sub = "+" .. commas(stakeOfHand(cs, s.seat, 1, "ante"))
            elseif (choice == "double" and not rules.free_double) or (choice == "split" and not rules.free_split) then
                sub = "+" .. commas(stakeOfHand(cs, s.seat, hand))
            elseif choice == "stand" then
                help = turn.insurance and "deck_help_no_insurance" or turn.switch and "deck_help_keep" or can.rescue and "deck_help_play_on" or help
            end

            out[#out + 1] = { id = choice, label = label, sub = sub, off = not can[choice], help = lang:get(help) }
        end
    end

    return out
end

local function deckView(cs, s, turn, pick, last)
    local now = GetGameTimer()
    local view = { youLabel = lang:get("deck_you"), dealerLabel = lang:get("table_stat_dealer"), wide = #spotsOf(cs, s.seat) > 1 }
    local seen = seenOf(cs, s, pick)

    view.dealer = dealerText(cs)

    if cs.phase == "betting" then
        local mine = Bets.mine(cs)
        local down = sumOf(mine)
        local free = math.max(0, chipsOf(s) - Bets.inFlight(cs))

        pick.turn = nil

        if down == 0 and free <= 0 then
            view.mode, view.title, view.foot = "wait", lang:get("felt_no_chips"), lang:get("felt_no_chips_kick")
            pick.chips = {}

            return view
        end

        local target = pick.spot
        local least, most = limitsOf(cs, target)

        view.spots = {}
        view.limit = lang:get("deck_limit", money(least), money(most))

        if cs.closesAt and cs.closesAt > now then
            if cs.closesRound ~= cs.round then cs.closesRound, cs.closesTotal = cs.round, cs.closesAt - now end

            view.clock = { endsAt = cs.closesAt, total = cs.closesTotal }
        end

        local cash = Cash.here(cs)

        if down > 0 and not cash then
            local parts = {}

            for spot, amount in pairs(mine) do
                for value, count in pairs(Bets.madeOf(cs, s.seat, spot, amount) or {}) do parts[value] = (parts[value] or 0) + count end
            end

            view.mode = "placed"
            view.label, view.amount = lang:get("deck_your_bet"), money(down)
            view.haveLabel, view.have = lang:get("deck_your_chips"), money(free)
            view.foot = lang:get("deck_hint_deal")
            view.parts = partsView(parts)
            view.acts = { { id = "clear", label = lang:get("deck_take_back"), help = lang:get("deck_help_clear") } }
            pick.chips = {}

            for i, spot in ipairs(spotsOf(cs, s.seat)) do
                view.spots[i] = {
                    id = spot, label = (Deck.tabName or spotName)(spot), amount = (mine[spot] or 0) > 0 and money(mine[spot]) or nil,
                    on = spot == target, help = spotHelp(cs, spot),
                }
            end

            return view
        end

        local _, total, why = stakesNow(cs, s)
        local left = leftNow(cs, s)
        local here = cs.staked[target] or {}
        local worth = worthOf(here)
        local all = worthOf(stakedAll(cs))
        local some = next(cs.staked) ~= nil

        view.mode = "bet"
        view.label = #spotsOf(cs, s.seat) > 1 and spotName(target) or lang:get("deck_your_bet")
        view.amount = money(worth)
        view.haveLabel, view.have = lang:get("deck_your_chips"), money(math.max(0, free - all))

        for i, spot in ipairs(spotsOf(cs, s.seat)) do
            local on = (cash and (mine[spot] or 0) or 0) + worthOf(cs.staked[spot])

            view.spots[i] = { id = spot, label = (Deck.tabName or spotName)(spot), amount = on > 0 and money(on) or nil, on = spot == target, help = spotHelp(cs, spot) }
        end

        local idle = lang:get(cash and "deck_hint_bet_cash" or "deck_hint_bet")

        pick.chips = cash and {} or deckTray(most)
        view.chips = not cash and {} or nil

        for i, chip in ipairs(pick.chips) do
            local count = left[chip.value] or 0
            local short = "$" .. shortOf(chip.value)

            if chip.hand then
                local over = worth + chip.value * chip.hand > most
                local few = count < chip.hand
                local worthOfHand = money(chip.value * chip.hand)

                view.chips[i] = {
                    slot = chip.slot, color = chip.color, value = "×" .. shortOf(chip.hand, true), count = worthOfHand, off = few or over,
                    help = few and lang:get("rack_no_chips") or over and lang:get("rack_over")
                        or lang:get("deck_help_add_hand", commas(chip.hand), worthOfHand),
                }
            else
                local over = worth + chip.value > most

                view.chips[i] = {
                    slot = chip.slot, color = chip.color, value = short, count = counted(s) and count or nil, off = count <= 0 or over, on = here[chip.value],
                    help = count <= 0 and lang:get("deck_chip_none", short) or over and lang:get("rack_over")
                        or lang:get("deck_help_add", short),
                }
            end

            if chip.value == pick.over and (chip.hand or 1) == (pick.overHand or 1) then
                view.focus = {
                    slot = chip.slot, color = chip.color, worth = money(chip.value * (chip.hand or 1)), off = view.chips[i].off,
                    count = (counted(s) or chip.hand) and lang:get("deck_bet_have", commas(count)) or nil,
                }
            end
        end

        view.wipe = cash and down > 0 and { id = "clear", label = lang:get("deck_take_back"), help = lang:get("deck_help_clear") }
            or some and { id = "clear", label = lang:get("deck_clear"), help = lang:get(cash and "deck_help_clear_cash" or "deck_help_clear_stake") }
            or pick.lastParts and { id = "repeat", label = lang:get("deck_repeat"), help = lang:get("deck_help_repeat") }
            or { id = "clear", label = lang:get("deck_clear"), off = true, help = idle }
        view.min = not cash and { label = lang:get("deck_min"), help = lang:get("deck_help_min", money(least)) } or nil
        view.max = not cash and { label = lang:get("deck_max"), help = lang:get("deck_help_max", money(most)) } or nil
        view.bet = not cash and {
            label = total > 0 and lang:get("deck_bet", money(total)) or lang:get("deck_bet_none"), off = total <= 0 or why ~= nil,
            help = why or (total > 0 and lang:get("deck_help_bet", money(total))) or idle,
        } or nil

        if C.variants.family(cs.kind) == "baccarat" and (target == "player" or target == "banker") and worth == 0
            and not (cash and (mine[target] or 0) > 0) and not view.why then
            view.limit = lang:get("deck_baccarat_how")
        end

        if cash then Cash.view(cs, s, pick, view, target) end

        return view
    end

    pick.chips = {}

    if C.variants.family(cs.kind) ~= "blackjack" then
        local c = hintOf(cs, s, turn, {}, pick, last)
        local over = cs.board.paid or (cs.board.settled and cs.board.settled[s.seat])
        local sides = Deck.games and Deck.games[cs.kind]

        view.you, view.dealer = nil, nil

        local named = sides and sides(cs, s, view)
        if not view.you and c.kick ~= lang:get("felt_turn") and (turn or not over) then view.you = c.kick end

        if turn then
            pick.turn = turn
            turn.total = turn.total or math.max(1, turn.endsAt - now)
            view.mode, view.kick = "play", c.title
            view.choices = deckChoices(cs, s, turn)
            view.clock = { endsAt = turn.endsAt, total = turn.total }

            return view
        end

        if pick.turn and cs.phase == "playing" and not over and not c.tone and now < ((s.view and s.view.closeTill) or 0) then
            view.mode, view.kick = "play", c.title
            view.choices = deckChoices(cs, s, pick.turn)

            for _, choice in ipairs(view.choices) do choice.off = true end

            return view
        end

        view.mode, view.title, view.tone = "wait", c.title, c.tone == "win" and "win" or nil
        view.foot = c.kick ~= view.you and not (named and not over) and c.kick or nil

        return view
    end

    if turn then
        local hand = math.floor(tonumber(turn.hand) or 1)

        pick.turn = turn
        turn.total = turn.total or math.max(1, turn.endsAt - now)
        view.mode = "play"
        view.you = totalOf(cs, s.seat, hand)
        view.choices = deckChoices(cs, s, turn)
        view.clock = { endsAt = turn.endsAt, total = turn.total }

        if turn.insurance then
            view.kick = lang:get("table_insurance_title")
        elseif turn.switch then
            view.kick = lang:get("felt_switch_title")
        elseif turn.can.rescue then
            view.kick = lang:get("felt_rescue_title")
        else
            view.kick = handsOf(cs, s.seat) > 1 and lang:get("felt_turn_hand", hand) or lang:get("felt_turn")
        end

        return view
    end

    local c = hintOf(cs, s, nil, {}, pick, last)
    local over = cs.board.paid or (cs.board.settled and cs.board.settled[s.seat])

    if pick.turn and cs.phase == "playing" and not over and not c.tone and now < ((s.view and s.view.closeTill) or 0) then
        local was = pick.turn

        view.mode, view.kick = "play", c.title
        view.you = totalOf(cs, s.seat, math.floor(tonumber(was.hand) or 1))
        view.choices = deckChoices(cs, s, was)

        for _, choice in ipairs(view.choices) do choice.off = true end

        return view
    end

    view.mode = "wait"
    view.you = totalOf(cs, s.seat, 1)
    view.title = c.title
    view.tone = c.tone == "win" and "win" or nil
    view.foot = c.kick ~= (youHave(cs, s.seat, 1)) and c.kick or nil

    if over then
        local net, had = netOf(cs, s.seat)

        view.you, view.dealer = view.you or seen.you, view.dealer or seen.dealer

        if had then view.foot = whyOf(seen, net) or view.foot end
    elseif c.tone == "bust" then
        view.foot = lang:get("deck_why_bust")
    end

    return view
end

local function deckIdle(cs, s, turn)
    if cs.phase == "betting" then
        local down = sumOf(Bets.mine(cs))

        if down > 0 then return lang:get("deck_hint_deal") end
        if chipsOf(s) - Bets.inFlight(cs) > 0 then return lang:get(Cash.here(cs) and "deck_hint_bet_cash" or "deck_hint_bet") end

        return nil
    end

    if turn and not turn.insurance and not turn.switch and not turn.can.rescue then
        return lang:get(C.variants.family(cs.kind) == "blackjack" and "deck_hint_turn" or "deck_hint_" .. cs.kind)
    end

    return nil
end

local Point = { MS = 100, EPS = 1e-4 }

function Point.moved(a, b)
    local e = Point.EPS

    return math.abs(a.x - b.x) > e or math.abs(a.y - b.y) > e or math.abs((a.z or 0) - (b.z or 0)) > e
end

function Point.at(cs, s, pick, input, spots, building)
    local origin, dir = H.rayFrom(input)
    local p, now = pick.point, GetGameTimer()
    local pile = cs.state and cs.state.piles and cs.state.piles[s.seat]

    if p and p.cs == cs and p.building == building and p.spots == #spots and p.pile == pile and now < p.till
        and not (input.pressed or input.released or input.drop or pick.redraw)
        and not Point.moved(input, p) and not Point.moved(origin, p.origin) and not Point.moved(dir, p.dir) then
        return p.item, p.stack, p.potTower, p.onFelt
    end

    local item = Deck.under and Deck.under(origin, dir) or nil
    local stack = not item and stackAt(cs, s, input) or nil
    local potTower = not item and not stack and building and towerAt(potTowers(cs), input) or nil
    local potLot = potTower and cs.pot[potTower.spot] and cs.pot[potTower.spot].lots[potTower.slot]
    local onFelt = not item and not stack and not (potLot and potLot.count > 0) and #spots > 0 and feltSpot(cs, s, input, spots) or nil

    pick.point = {
        cs = cs, building = building, spots = #spots, pile = pile, till = now + Point.MS, x = input.x, y = input.y,
        origin = origin, dir = dir, item = item, stack = stack, potTower = potTower, onFelt = onFelt,
    }

    return item, stack, potTower, onFelt
end

local function deckWork(cs, s, pick, input, turn)
    local betting = cs.phase == "betting"
    local spots = betting and spotsOf(cs, s.seat) or {}
    local building = betting and Bets.inFlight(cs) == 0 and (Cash.here(cs) or sumOf(Bets.mine(cs)) == 0)

    if #spots > 0 then
        local still = false

        for _, spot in ipairs(spots) do
            if spot == pick.spot then still = true end
        end

        if not still then pick.spot = spots[1] end
    end

    if not betting and next(cs.staked) then
        cs.staked, pick.redraw = {}, true
    end

    local item, stack, potTower, onFelt = Point.at(cs, s, pick, input, spots, building)
    local potLot = potTower and cs.pot[potTower.spot] and cs.pot[potTower.spot].lots[potTower.slot]
    local potChip = potLot and potLot.count > 0 and topOf(potLot) or nil

    if potChip then onFelt = nil end

    local kind, what = nil, nil

    if item then kind, what = item.id:match("^(%a+):(.+)$") end

    local chip = kind == "chip" and pick.chips and pick.chips[tonumber(what)] or nil
    local cash = Cash.here(cs)
    local over = (chip and chip.value) or (not cash and ((stack and stack.chip.value) or potChip)) or nil
    local hand = (chip and chip.hand) or (potChip and casino.chipKinds.single() ~= nil and potLot.hands[#potLot.hands]) or 1

    if over ~= pick.over or hand ~= pick.overHand then pick.over, pick.overHand, pick.redraw = over, hand, true end

    local stood = nil

    if pick.typing and not (cash and building) then
        Cash.typeEnd(cs, s, pick, false)
    elseif pick.typing then
        stood = Cash.typeWork(cs, s, pick)

        local keyed = pressed(KEY.up) or pressed(KEY.down) or pressed(KEY.left) or pressed(KEY.right) or pressed(KEY.place) or pressed(KEY.again)

        if pick.typing and ((input.pressed and not (item and item.id == "act:amount")) or input.drop or keyed) then
            stood = Cash.typeEnd(cs, s, pick, true)
        end
    end

    if input.pressed and item then
        Deck.press(item.id)

        if chip and building then
            putChip(cs, s, pick, chip.value, chip.hand)
        elseif kind == "spot" and betting then
            pick.spot, pick.redraw = what, true
            TS.front("DLC_VW_BET_HIGHLIGHT")
        elseif kind == "act" and cash and building and what == "place" and stood == false then
            pick.redraw = true
        elseif kind == "act" and cash and building and Cash.press(cs, s, pick, what) then
            pick.redraw = true
        elseif kind == "act" and what == "bet" then
            push(cs, s, pick)
        elseif kind == "act" and what == "clear" and not item.off then
            backOut(cs, s, pick)
        elseif kind == "act" and what == "repeat" and building and cash then
            Cash.again(cs, s, pick)
        elseif kind == "act" and what == "repeat" and building then
            repeatBet(cs, s, pick)
        elseif kind == "act" and (what == "min" or what == "max") and building then
            fillTo(cs, s, pick, what)
        elseif kind == "do" and turn and turn.can[what] then
            decide(cs, s, what)
        elseif kind == "do" and turn and Carn[cs.kind] and Carn[cs.kind].deckPress and Carn[cs.kind].deckPress(cs, s, turn, what) then
            pick.redraw = true
        elseif kind == "help" and not item.off and casino.tableHelp and casino.tableHelp.press(cs.kind, pick, what) then
            pick.redraw = true
            TS.front("DLC_VW_BET_HIGHLIGHT")
        else
            TS.error()
        end
    elseif (input.pressed or input.drop) and potChip then
        pick.spot = potTower.spot
        takeChip(cs, s, pick, potChip, potTower.spot, potTower.slot, hand)
    elseif input.pressed and onFelt then
        pick.spot, pick.redraw = onFelt, true
        TS.front("DLC_VW_BET_HIGHLIGHT")
    elseif input.pressed and stack and building then
        putChip(cs, s, pick, stack.chip.value)
    elseif input.drop and cash and kind == "act" and what == "place" and cs.staked[pick.spot] then
        cs.staked[pick.spot], pick.redraw = nil, true
        TS.front("DLC_VW_BET_UP")
    elseif input.drop and cash and kind == "act" and what == "place" then
        takeBack(cs, s, pick.spot)
    elseif input.drop and over and building then
        takeChip(cs, s, pick, over, nil, nil, hand)
    elseif input.drop and (onFelt or kind == "spot") then
        takeBack(cs, s, onFelt or what)
    end

    if betting then
        local step = building and (cash or over) and ((pressed(KEY.up) and 1 or 0) - (pressed(KEY.down) and 1 or 0)) or 0

        if step ~= 0 and cash then
            Cash.turn(cs, s, pick, step > 0 and 1 or -1)
        elseif step > 0 then
            putChip(cs, s, pick, over, hand)
        elseif step < 0 then
            takeChip(cs, s, pick, over, potTower and potTower.spot, potTower and potTower.slot, hand)
        end

        if #spots > 1 and (pressed(KEY.left) or pressed(KEY.right)) then
            local at = 1

            for i, spot in ipairs(spots) do
                if spot == pick.spot then at = i end
            end

            pick.spot = spots[(at - 1 + (pressed(KEY.right) and 1 or -1)) % #spots + 1]
            pick.redraw = true
            TS.front("DLC_VW_BET_HIGHLIGHT")
        end

        if building and cash and pressed(KEY.place) then
            if stood ~= false then Cash.place(cs, s, pick) end
        elseif building and cash and pressed(KEY.again) and sumOf(Bets.mine(cs)) == 0 then
            Cash.again(cs, s, pick)
        elseif building and pressed(KEY.place) then
            push(cs, s, pick)
        elseif building and pressed(KEY.again) then
            repeatBet(cs, s, pick)
        elseif pressed(KEY.back) then
            backOut(cs, s, pick)
        end

        local closes = cs.closesAt and cs.closesAt - GetGameTimer() or nil

        if building and next(cs.staked) and closes and closes > 0 and closes < LAST_CALL and cs.closesAt ~= pick.backAt then
            local _, total, why = stakesNow(cs, s)

            if total > 0 and not why then push(cs, s, pick) end
        end

        local mark = pick.spot and spotAt(cs, s.seat, pick.spot)
        local aimed = onFelt or (kind == "spot" and what) or nil

        if mark then H.glow(mark + UP * 0.05, GREEN, 0.12, 4.0) end
        if aimed and aimed ~= pick.spot and spotAt(cs, s.seat, aimed) then H.glow(spotAt(cs, s.seat, aimed) + UP * 0.05, WHITE, 0.12, 3.0) end
    end

    building = betting and Bets.inFlight(cs) == 0 and (cash or sumOf(Bets.mine(cs)) == 0)
    pots(cs, s, building and not cash and #spots > 0 and cs.staked or nil)

    local why = stack and building and whyNot(cs, s, pick, stack.chip.value) or nil
    local can = stack and building and not why

    if stack then markStack(stack, can) end
    if potChip then markStack(potTower, true) end

    H.cursor(((item and not item.off) or onFelt or can or potChip) and "press" or nil)

    if stack then
        local count = stack.count or 0
        local line = lang:get("deck_help_stack", "$" .. shortOf(stack.chip.value), commas(count), money(count * stack.chip.value))

        return building and (line .. " " .. (why or lang:get("deck_help_stack_add"))) or line
    end

    if potChip and hand > 1 then return lang:get("deck_help_pot_hand", commas(hand), money(potChip * hand)) end
    if potChip then return lang:get("deck_help_pot", "$" .. shortOf(potChip)) end

    return (item and item.help) or (onFelt and spotHelp(cs, onFelt)) or deckIdle(cs, s, turn)
end

local function deckPanel(pick, help, s)
    local line, tone = help, nil

    if pick.line and GetGameTimer() < (pick.lineTill or 0) then line, tone = pick.line, "error" end

    local frame = s and s.cards and s.cards.frame
    local kept = pick.panelKept
    local cam, squeeze = s ~= nil and s.cam ~= nil, s ~= nil and s.squeeze == true

    if frame and kept and kept.line == line and kept.tone == tone and kept.coach == pick.coach and kept.cam == cam
        and kept.squeeze == squeeze and frame >= kept.frame and frame - kept.frame < 6 then
        return
    end

    pick.panelKept = frame and { line = line, tone = tone, coach = pick.coach, cam = cam, squeeze = squeeze, frame = frame } or nil

    local rows = { { keys = { lang:get("key_esc") }, text = lang:get("seat_key_stand") } }

    if s and s.cam then
        table.insert(rows, 1, { keys = { lang:get("key_scroll") }, text = lang:get("seat_key_zoom") })
        table.insert(rows, 1, { keys = { lang:get("key_mouse") }, text = lang:get("seat_key_look") })
    end

    if s and s.squeeze then
        table.insert(rows, 1, { keys = { capOf(KEY.place) }, text = lang:get("table_key_turn") })
        table.insert(rows, 1, { keys = { lang:get("key_click") }, text = lang:get("table_key_squeeze") })
    elseif s and s.cards and #ownCards(s.cards, s) > 0 then
        table.insert(rows, 1, { keys = { lang:get("key_click") }, text = lang:get("table_key_cards") })
    end

    K.show(rows, line, tone, pick.coach, true)
end

local function chosenView()
    return GetResourceKvpString(VIEW_KVP) == "table" and "table" or "eyes"
end

local function cardsMid(cs, seat)
    local own, other = { n = 0, at = vector3(0.0, 0.0, 0.0) }, { n = 0, at = vector3(0.0, 0.0, 0.0) }
    local mine = ("s%d:"):format(seat)

    for key, entry in pairs(cs.board.cards) do
        local into = key:sub(1, #mine) == mine and own or (not key:match("^s%d+:") and other) or nil

        if into then
            into.n = into.n + 1
            into.at = into.at + P.toWorld(cs.place, entry.x, entry.y, entry.z)
        end
    end

    return own.n > 0 and own.at / own.n or nil, other.n > 0 and other.at / other.n or nil
end

local function overOf(cs, s, which)
    local h = math.rad(s.facing)
    local forward = vector3(-math.sin(h), math.cos(h), 0.0)
    local middle = felt(cs, 0.0, 0.2)
    local first = spotsOf(cs, s.seat)[1]
    local base, toward = first and spotAt(cs, s.seat, first) or middle, middle
    local def = which == "close" and CLOSE or which == "play" and PLAY or OVER

    if which == "close" or which == "play" then
        local own, other = cardsMid(cs, s.seat)

        base, toward = own or base, other or middle
    end

    local eye = base - forward * def.back + UP * def.up
    local aim = base + (toward - base) * (def.toward or 0.0)

    if which == "bet" then
        local spots = spotsOf(cs, s.seat)
        local sv = Spots.seatView(cs.kind, s.seat, spots, #spots > 1)

        if sv then
            eye, aim = felt(cs, sv.eye.x, sv.eye.y) + UP * (sv.eye.z - sv.aim.z), felt(cs, sv.aim.x, sv.aim.y)
            def = { fov = sv.fov or BET.fov }
        else
            eye = base - forward * BET.back + UP * BET.up
            aim = base + forward * BET.ahead
            def = BET
        end
    end

    if def.left then
        local left = vector3(-math.cos(h), -math.sin(h), 0.0) * def.left

        eye, aim = eye + left, aim + left
    end

    if which ~= "over" then
        local seated = GetEntityCoords(PlayerPedId())
        local ahead = (eye.x - seated.x) * forward.x + (eye.y - seated.y) * forward.y

        if ahead < HEAD_CLEAR then eye = eye + forward * (HEAD_CLEAR - ahead) end
    end

    return eye, aim, def.fov
end

local function showView(cs, s, view, want)
    if view.shown == want then return end

    if want == "eyes" then
        local bet = nil

        if cs.drops then
            local eye, aim, fov = overOf(cs, s, "bet")

            bet = { eye = eye, aim = aim, fov = fov }
        end

        s.cam = nil
        V.open(s, rigOf(cs, s, spotsOf(cs, s.seat)[1], bet))
    else
        local eye, aim, fov = overOf(cs, s, want)

        s.cam = nil
        H.view.open(eye, aim, fov, view.shown and SWAP_MS or 900, true)
    end

    view.shown = want
end

local function squeezeView(cs, s, view, on)
    if on == (s.squeeze ~= nil) then return end

    if on then
        local eye, aim, fov = Squeeze.view(cs, s)

        if not eye then return end

        s.squeeze, s.cam, view.shown = true, nil, "squeeze"
        H.reset(0.5, 0.62)
        H.view.open(eye, aim, fov, 700)

        return
    end

    s.squeeze = nil
    Squeeze.letGo(cs)
    H.outline(nil)
    H.cursor(nil)
end

local function wantedView(cs, s, view, turn)
    local now = GetGameTimer()

    if cs.spinView and now < cs.spinView.till then return "eyes" end

    if cs.drops then return "eyes" end

    local close = turn ~= nil or now < view.closeTill

    if not close then view.dismissed = false end
    if close and not view.dismissed then return "close" end

    return view.chosen
end

local function work(s)
    local cs = nil
    local pick = {}
    local last, wasBetting = nil, false
    local sat = nil
    local hintAt, warmAt, pileAt = 0, 0, 0
    local view = { chosen = chosenView(), shown = nil, closeTill = 0, dismissed = false, framedAt = 0 }

    s.view = view
    H.reset(0.5, 0.62)

    while Seats.at() == s.id and not s.abort do
        local state = P.drawn(s.id)
        local now = state and state.cards

        if now ~= cs then
            if cs then
                showPick(cs, s, nil, 0)
                stopLooking(cs, s)
                squeezeView(cs, s, view, false)
                cs.me, cs.drops, cs.sitter, cs.homing, cs.frame = nil, nil, nil, nil, nil
                Deck.show(nil)
            end

            cs = now
            s.cards = cs
            view.shown = nil

            if cs then cs.drops, cs.staked = deckOn(cs) or nil, {} end
        end

        Cash.frames = (Cash.frames or 0) + 1

        if cs then cs.frame = Cash.frames end

        local clock = GetGameTimer()

        local input

        if casino.seatLock and casino.seatLock.seat then casino.seatLock.seat() end

        if s.squeeze or (cs and cs.phase == "betting" and not (cs.drops and s.cam)) or (cs and cs.drops and not s.cam) then
            input = H.input()
        elseif s.cam then
            input = V.input(s)

            if cs and cs.drops then
                local click = H.input(true)

                input.pressed, input.released, input.drop = click.pressed, click.released, click.drop
                input.cancel = input.cancel or click.cancel
            end
        else
            input = H.input(true)
        end

        local handBoard = cs and (cs.phase == "playing" or cs.phase == "paused") and s.seat and cs.board or nil
        local handBets = handBoard and cs.bets and cs.bets[s.seat]
        local inHand = handBoard ~= nil and not handBoard.paid and not (handBoard.settled and handBoard.settled[s.seat])
            and handBets ~= nil and next(handBets) ~= nil
        local esc = casino.escape.step(s, input.cancel, inHand, "hand")

        if esc == "forfeit" or esc == "stand" then s.leave = true end
        if s.leave then break end

        if cs then
            cs.me, cs.sitter = s.seat, s

            if clock >= warmAt then
                warmAt = clock + 1000
                Pile.warm()
            end

            if not sat then
                sat = chipsOf(s)
                Dealer.say(cs, "MINIGAME_DEALER_GREET")
            end

            squeezeView(cs, s, view, Squeeze.mine(cs, s.seat) and Squeeze.view(cs, s) ~= nil)

            local betOpen = cs.phase == "betting" and not s.squeeze
            local turn = not s.squeeze and myTurn(cs, s.seat) or nil
            local keys = turn and keysOf(cs, s, turn) or {}

            if not s.squeeze and not cs.drops and pressed(V.KEYS.swap) then
                if view.shown == "close" then
                    view.dismissed = true
                else
                    view.chosen = view.chosen == "eyes" and "table" or "eyes"
                    SetResourceKvp(VIEW_KVP, view.chosen)
                end

                TS.front("DLC_VW_BET_HIGHLIGHT")
            end

            if not s.squeeze then
                local want = wantedView(cs, s, view, turn)

                if want == "eyes" and view.shown == "eyes" and not s.cam then view.shown = nil end

                showView(cs, s, view, want)

                local framing = view.shown == "close" or view.shown == "play"

                if framing and GetGameTimer() >= view.framedAt then
                    local eye, aim, fov = overOf(cs, s, view.shown)

                    view.framedAt = GetGameTimer() + 250

                    if view.eye and #(eye - view.eye) > 0.05 then H.view.open(eye, aim, fov, 500, true) end

                    view.eye = eye
                elseif not framing then
                    view.eye = nil
                end
            end

            V.show(s, cs.spinView ~= nil and GetGameTimer() < cs.spinView.till)
            V.takeWheel(s, false)

            if wasBetting and cs.phase ~= "betting" then
                local mine = Bets.mine(cs)

                if next(mine) then last = mine end
            end

            wasBetting = cs.phase == "betting"

            local help = nil

            if s.squeeze then
                if pressed(KEY.place) then Squeeze.turn(cs) else Squeeze.work(cs, s, input) end

                showPick(cs, s, nil, 0)
            else
                H.outline(nil)
                H.cursor(nil)

                if cs.drops then
                    Rack.hide()

                    help = deckWork(cs, s, pick, input, turn)
                elseif betOpen and byHand(cs) then
                    handWork(cs, s, pick, last, input)
                elseif betOpen then
                    betWork(cs, s, pick, last, input)
                else
                    showPick(cs, s, nil, 0)
                    Rack.hide()
                end

                if turn then decideWork(cs, s, turn, keys) end
                if view.shown == "eyes" then V.frame(s) end
            end

            local lift = #ownCards(cs, s) > 0 and (input.down == true or view.shown == "close")

            look(cs, s, not s.squeeze and lift, view.shown == "eyes" and LOOK or LOOK_OVER)

            if pick.redraw then pick.point = nil end

            if not byHand(cs) then
                preview(cs, s, 0)
            elseif input.pressed or input.released or input.drop or pick.redraw or clock >= pileAt then
                pileAt = clock + HINT_MS
                previewHand(cs, s)
            end

            if cs.drops then
                if clock >= hintAt or pick.redraw then
                    hintAt, pick.redraw = clock + HINT_MS, nil

                    local shown, TH = deckView(cs, s, turn, pick, last), casino.tableHelp

                    if TH then
                        local least = math.max(1, math.floor(cs.min or 1))
                        local ctx = { cs = cs, seat = s.seat, turn = turn, spots = spotsOf(cs, s.seat), rules = rulesOf(cs), min = money(least), twice = money(least * 2) }

                        pick.coach = TH.coach(cs.kind, pick, shown, ctx)
                        shown = TH.over(cs.kind, pick, shown, ctx)
                    end

                    Deck.show(cs.state, s.seat, shown)
                end

                deckPanel(pick, help, s)
            elseif GetGameTimer() >= hintAt then
                hintAt = GetGameTimer() + HINT_MS
                panel(cs, s, hintOf(cs, s, turn, keys, pick, last), view)
            end
        else
            K.hide()
            Rack.hide()
        end

        if casino.dealerCards then casino.dealerCards.cardTable(cs) end

        Wait(0)
    end

    K.hide()
    Rack.hide()
    Deck.hide()

    if casino.dealerCards then casino.dealerCards.show(nil) end

    if cs then
        cs.drops = nil
        showPick(cs, s, nil, 0)
        stopLooking(cs, s)
        Squeeze.letGo(cs)
        cs.me, cs.sitter, cs.homing, cs.frame = nil, nil, nil, nil

        local entry = cs.state and cs.state.piles and cs.state.piles[s.seat]

        if entry and entry.own then entry.own, entry.sig = nil, nil end

        TriggerEvent("gg_casino:client:seats", s.id)

        if sat and not s.abort then
            local now = chipsOf(s)

            Dealer.say(cs, now > sat and "MINIGAME_DEALER_LEAVE_GOOD_GAME" or now < sat and "MINIGAME_DEALER_LEAVE_BAD_GAME" or "MINIGAME_DEALER_LEAVE_NEUTRAL_GAME")
        end
    end

    s.squeeze, s.cards = nil, nil

    H.outline(nil)
    H.cursor(nil)
end

Seats.games = Seats.games or {}
Seats.games.blackjack = work
Seats.games.three_card_poker = work
Seats.games.baccarat = work

Seats.cardWork = work
Seats.cardKit = {
    GESTURES = GESTURES, gesture = gesture, litSpot = litSpot, spotAt = spotAt, facesOf = facesOf, row = row,
    commas = commas, sumOf = sumOf, ownCards = ownCards, scroll = scroll, netOf = netOf, chipsOf = chipsOf,
    KEY = KEY, key = keyOf, stat = stat, spotName = spotName,
}
