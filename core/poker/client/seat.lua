casino = casino or {}

casino.poker = casino.poker or {}
casino.cardProps = casino.cardProps or {}
casino.cardDealer = casino.cardDealer or {}
casino.feltSeat = casino.feltSeat or {}

local PK = casino.poker
local B = PK.board
local HAND = PK.hand
local Props = casino.cardProps
local Dealer = casino.cardDealer
local Deck = casino.seatDeck
local Spots = casino.cardSpots
local P = casino.places
local T = casino.tables
local H = casino.hands
local Pile = casino.pile
local Seats = casino.seats
local Scene = casino.scene
local FS = casino.feltSeat

local UP = vector3(0.0, 0.0, 1.0)

local TS = casino.tableSound

local LIFT = 0.012
local TAP = 0.02
local PUSH = 0.06
local LOOK = 100.0
local LOOK_MS = 220
local REACH = 0.1

local SHARED = "anim_casino_b@amb@casino@games@shared@player@"
local IDLE = { male = "idle_cardgames", female = "female_idle_cardgames_var_03" }
local BJ_PLAYER = "anim_casino_b@amb@casino@games@blackjack@player"
local POKER_PLAYER = "anim_casino_b@amb@casino@games@threecardpoker@player"

local GESTURES = {
    check = { BJ_PLAYER, "request_card", 0.582 },
    bet   = { POKER_PLAYER, "bet_ante", 0.85, 0.24 },
    allin = { BJ_PLAYER, "place_bet_large", 0.85, 0.32 },
    fold  = { POKER_PLAYER, "cards_fold", 0.85 },
    show  = { POKER_PLAYER, "cards_bet", 0.85 },
}

local function gesture(s, name, with)
    local def = GESTURES[name]

    if not def then
        if with then with(nil) end

        return
    end

    CreateThread(function()
        local dict, clip = def[1], def[2]

        if not Scene.load(dict) or Seats.at() ~= s.id or s.abort or s.leave then
            if with then with(nil) end

            return
        end

        local ped = PlayerPedId()
        local at, h = GetEntityCoords(ped), GetEntityHeading(ped)
        local turn = GetAnimInitialOffsetRotation(dict, clip, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2)
        local r = h - turn.z
        local start = GetAnimInitialOffsetPosition(dict, clip, 0.0, 0.0, 0.0, 0.0, 0.0, r, 0.0, 2)
        local token = {}
        local len = GetAnimDuration(dict, clip) * 1000.0

        s.gesture = token
        s.scene = Scene.play(at - start, vector3(0.0, 0.0, r), dict, clip, { hold = true })

        if with then with(len) end

        Wait(math.floor(len * def[3]))

        if s.gesture ~= token or Seats.at() ~= s.id or s.abort or s.leave then return end

        s.gesture = nil
        s.scene = Scene.play(s.pos, s.rot, SHARED, IsPedMale(ped) and IDLE.male or IDLE.female, { loop = true })
    end)
end

local function felt(ps, x, y)
    return PK.onFelt(ps, x, y)
end

local function chipSound(at, what)
    TS.chips(at, what)
end

local function walletOf(s)
    local who = Seats.who(s.id)[s.seat]

    return who and who.chips or 0
end

local function seatOf(ps, seat)
    return ps.board.seats[seat] or { stack = 0 }
end

local function bbOf(ps)
    local blinds = ps.board.blinds

    return blinds and blinds[2] or ps.board.bb or 2
end

local HEAD_GAP = 0.10
local LOOK_DOWN, LOOK_UP = { 18.0, 6.0 }, 30.0

local function feltView(ps, s)
    local box = B.boxOf(ps.felt, s.seat)
    local forward = B.axes(ps.felt, s.seat)
    local x, y = box.x + forward.x * 0.15, box.y + forward.y * 0.15
    local mx, my = B.boardSpot(ps.felt, 1, 3)

    x, y = x + (mx - x) * 0.35, y + (my - y) * 0.35

    local aim = felt(ps, x, y)
    local back = H.norm(vector3(s.pos.x - aim.x, s.pos.y - aim.y, 0.0))
    local eye = aim + back * B.backOf(aim.x, aim.y, s.pos.x, s.pos.y) + UP * B.VIEW.up
    local worked, seen = B.worked(ps.felt, s.seat), B.seen(ps.felt, s.seat)
    local function at(px, py) return felt(ps, px, py) end
    local turn = B.evenTurn(seen, eye, aim, at)
    local dx, dy, c, sn = aim.x - eye.x, aim.y - eye.y, math.cos(turn), math.sin(turn)
    local ahead = H.norm(vector3(dx * c + dy * sn, -dx * sn + dy * c, 0.0))
    local reach, fov = B.frame(seen, eye, vector3(eye.x + ahead.x, eye.y + ahead.y, aim.z), at)
    local look = vector3(eye.x + ahead.x * reach, eye.y + ahead.y * reach, aim.z)
    local along, nearest = H.norm(look - eye), math.huge
    local function pitchTo(p) local d = p - eye return math.deg(math.atan(d.z, math.sqrt(d.x * d.x + d.y * d.y))) end
    local lowest = pitchTo(look)

    for _, p in ipairs(worked) do
        local at = felt(ps, p.x, p.y)

        nearest = math.min(nearest, H.dot(at - eye, along))
        lowest = math.min(lowest, pitchTo(at))
    end

    local down = math.max(LOOK_DOWN[1], pitchTo(look) - lowest + LOOK_DOWN[2])

    return eye, look, fov, nearest < math.huge and math.max(0.05, nearest - HEAD_GAP) or nil, { down, LOOK_UP }
end

local function myTurn(ps, seat)
    local turn = ps.turn

    if turn and turn.seat == seat and turn.endsAt and GetGameTimer() < turn.endsAt + 250 and ps.answered ~= turn then return turn end

    return nil
end

local function send(ps, s, what, to)
    local name = (what == "call" or what == "bet" or what == "raise") and "bet" or what
    local def = GESTURES[name]

    local reach = def and def[4] and not ps.pending and PK.reach and PK.reach(ps) or nil

    ps.answered = ps.turn
    TriggerServerEvent("gg_casino:poker:act", ps.id, what, to)
    gesture(s, name, reach and function(len) reach.go(len and math.floor(len * def[4]) or 0) end)
end

local function ladderOf(ps, seat, turn)
    local can, steps = turn.can or {}, {}
    local stack = seatOf(ps, seat).stack
    local bet = ps.board.bets[seat] or 0
    local bb = bbOf(ps)

    if can.call and turn.call and turn.call > 0 then steps[1] = { add = turn.call, what = "call" } end

    if (can.bet or can.raise) and turn.min and turn.max then
        local what = can.bet and "bet" or "raise"
        local to = turn.min

        while to < turn.max do
            steps[#steps + 1] = { add = to - bet, what = what, to = to }

            local over = to - turn.min

            to = to + bb * (over < bb * 10 and 1 or over < bb * 50 and 5 or 25)
        end

        if turn.max >= turn.min and turn.max < bet + stack then steps[#steps + 1] = { add = turn.max - bet, what = what, to = turn.max, pot = (ps.board.game or {}).pot == true } end
    end

    if can.allin and stack > 0 and (not steps[#steps] or steps[#steps].add < stack) then steps[#steps + 1] = { add = stack, what = "allin" } end

    return steps
end

PK.ladderOf = ladderOf

local function buyLadder(ps, s)
    local sng = ps.board.sng

    if sng then
        local price = (sng.buyin or 0) + (sng.fee or 0)

        if sng.phase ~= "register" or (sng.entries or {})[s.seat] or price <= 0 or walletOf(s) < price then return {} end

        return { { add = price, what = "register" } }
    end

    local buyin = ps.board.buyin or {}
    local least, most = buyin[1] or 0, math.min(buyin[2] or 0, walletOf(s))
    local bb, steps = bbOf(ps), {}

    if least <= 0 or most < least then return steps end

    local amount = least

    while amount < most do
        steps[#steps + 1] = { add = amount, what = "buyin" }
        amount = amount + bb * (amount < bb * 50 and 5 or 25)
    end

    steps[#steps + 1] = { add = most, what = "buyin" }

    return steps
end

local function holdAt(held, at)
    for _, tower in ipairs(held.pile.towers or {}) do Pile.move(tower, at) end
end

local function dropHeld(ps, held)
    if held and held.pile then Pile.clear(held.pile) end

    ps.holding = 0
    PK.chipsOnFelt(ps)
end

local function heldAt(ps, s, held, at)
    local step = held.steps[held.index]

    if held.pile then Pile.clear(held.pile) end

    held.pile = Pile.build({ at }, s.facing, step.add)
    ps.holding = step.add
    PK.chipsOnFelt(ps)
end

local function stackPart(ps, s, parts, tag)
    local pile = PK.pileOf(ps.id, s.seat)

    for _, tower in ipairs(pile and pile.towers or {}) do
        for _, part in ipairs(tower.props) do parts[#parts + 1] = { entity = part.entity, pad = 0.012, tower = tower, choice = tag } end
    end
end

local function carry(ps, s, input, held)
    local origin, dir = H.rayFrom(input)
    local top = felt(ps, 0.0, 0.0)
    local at = H.onPlane(origin, dir, top, UP)
    local foot = at and PK.fits(ps, at) and vector3(at.x, at.y, top.z) or held.foot

    held.foot = foot
    holdAt(held, foot + UP * LIFT)
    H.outline(Pile.top(held.pile.towers[1]))
    H.cursor("hold")

    if input.drop then
        dropHeld(ps, held)

        return nil
    end

    if not input.released then return held end

    local chosen = held.steps[held.index]
    local pushed = input.y - held.y <= -PUSH
    local buying = chosen.what == "buyin" or chosen.what == "register"

    chipSound(foot, held.pile)
    dropHeld(ps, held)

    if not pushed or not buying then return nil end

    TriggerServerEvent("gg_casino:poker:buyin", ps.id, chosen.add)
    gesture(s, "bet")

    return nil
end

local function ownCards(ps, s)
    local out = {}

    for i = 1, ps.board.holes or 2 do
        local key = B.holeKey(s.seat, i)
        local entry = ps.board.cards[key]
        local entity = Props.entity(ps, key)

        if entry and entity and not entry.up and entry.card ~= "XX" and not ps.busy[key] then
            out[#out + 1] = { key = key, entry = entry, entity = entity }
        end
    end

    return out
end

local function layBack(ps, s, lifted)
    for i = 1, math.max(4, ps.board.holes or 2) do
        local key = B.holeKey(s.seat, i)

        if ps.hold[key] and not lifted[key] then
            local entry, entity = ps.board.cards[key], Props.entity(ps, key)

            ps.hold[key] = nil

            if entry and entity and not ps.busy[key] then H.pose(entity, Props.flat(ps, entry)) end
        end
    end
end

local function look(ps, s, on)
    local step = GetFrameTime() * 1000.0 / LOOK_MS
    local forward = B.axes(ps.felt, s.seat)
    local lifted = {}

    ps.looking = math.max(0.0, math.min(1.0, (ps.looking or 0.0) + (on and step or -step)))

    if ps.looking > 0.0 then
        for _, card in ipairs(ownCards(ps, s)) do
            local entry = card.entry
            local r = math.rad(entry.yaw)
            local tx, ty = -forward.x, -forward.y
            local lx, ly = tx * math.cos(r) + ty * math.sin(r), -tx * math.sin(r) + ty * math.cos(r)

            lifted[card.key] = true
            ps.hold[card.key] = true
            H.pose(card.entity, Props.lifted(ps, entry, Spots.tiltToward(lx, ly, LOOK * ps.looking)))
        end
    end

    layBack(ps, s, lifted)
end

local function stopLooking(ps, s)
    ps.looking = 0.0
    layBack(ps, s, {})
end

local function holeOf(ps, seat)
    local cards = {}

    for i = 1, ps.board.holes or 2 do
        local entry = ps.board.cards[B.holeKey(seat, i)]

        if not entry or entry.card == "XX" then return nil end

        cards[i] = entry.card
    end

    return cards
end

local function handName(ps, seat, row)
    local hole = holeOf(ps, seat)
    local cards = ps.board.boards and ps.board.boards[row or 1] or (row or 1) == 1 and ps.board.board or nil

    if not hole or not cards or ((row or 1) > 1 and #cards == 0) then return nil end

    local best = HAND.play(ps.board.game, hole, cards)
    local words = best and HAND.words(best)

    if not words then return nil end

    local args = {}

    for i, key in ipairs(words.args) do args[i] = lang:get(key) end

    return lang:get(words.key, table.unpack(args))
end

local CARD_LOW = vector3(-Spots.CARD_W / 2, -Spots.CARD_L / 2, -0.004)
local CARD_HIGH = vector3(Spots.CARD_W / 2, Spots.CARD_L / 2, 0.004)

PK.CARD_BOX = { low = CARD_LOW, high = CARD_HIGH }

local function partsOf(ps, s, turn)
    local parts = {}
    local me = seatOf(ps, s.seat)
    local dealt = ps.board.dealt and ps.board.dealt[s.seat] and not ps.board.over

    for i = 1, ps.board.holes or 2 do
        local key = B.holeKey(s.seat, i)
        local entity = ps.board.cards[key] and Props.entity(ps, key)

        if entity and not ps.busy[key] then
            parts[#parts + 1] = { entity = entity, pad = 0.01, low = CARD_LOW, high = CARD_HIGH, choice = "cards" }
        end
    end

    local betting = turn and not (turn.can and turn.can.show) and #ladderOf(ps, s.seat, turn) > 0

    if betting then
        return parts
    elseif me.stack == 0 and not dealt and ps.board.sng and #buyLadder(ps, s) > 0 then
        stackPart(ps, s, parts, "buyin")
    elseif me.stack > 0 then
        stackPart(ps, s, parts, "sitout")
    end

    return parts
end

local function onFelt(ps, input)
    local origin, dir = H.rayFrom(input)
    local top = felt(ps, 0.0, 0.0)
    local at = H.onPlane(origin, dir, top, UP)

    return at ~= nil and PK.fits(ps, at)
end

local function asked(ps, seat)
    local board = ps.board
    local ask = board.ask

    if not ask or board.over or ps.twiceFor == board.no then return nil end
    if not ask.seats[seat] or ask.yes[seat] ~= nil then return nil end

    return ask
end

local function answerTwice(ps, s, yes)
    ps.twiceFor = ps.board.no
    TriggerServerEvent("gg_casino:poker:twice", ps.id, yes == true)
    TS.front(yes and "DLC_VW_BET_UP" or "DLC_VW_BET_DOWN")

    if yes then gesture(s, "check") end
end

local function canStraddle(ps, me)
    local rules = ps.board.rules

    return rules and rules.straddle and rules.straddle ~= false and not ps.board.sng and me.stack > 0 and not me.out and not me.wait or false
end

local function canPost(me)
    return me.wait and not me.out and not me.post and (me.stack or 0) > 0 or false
end

local function postBlind(ps)
    TriggerServerEvent("gg_casino:poker:post", ps.id)
    TS.front("DLC_VW_BET_DOWN")
end

local function setStraddle(ps, on)
    TriggerServerEvent("gg_casino:poker:straddle", ps.id, on == true)
    TS.front("DLC_VW_BET_HIGHLIGHT")
end

local function sitOut(ps, on)
    TriggerServerEvent("gg_casino:poker:sitout", ps.id, on == true)
    TS.front("DLC_VW_BET_HIGHLIGHT")
end

local function showCards(ps, s, yes)
    ps.answered = ps.turn
    TriggerServerEvent("gg_casino:poker:show", ps.id, yes == true)
    gesture(s, yes and "show" or "fold")
end

local function tapFelt(ps, s, turn)
    local me = seatOf(ps, s.seat)

    if turn and turn.can and turn.can.check then
        send(ps, s, "check")
    elseif not turn and asked(ps, s.seat) then
        answerTwice(ps, s, true)
    elseif not turn and canPost(me) then
        postBlind(ps)
    elseif not turn and canStraddle(ps, me) then
        setStraddle(ps, not me.straddle)
    end
end

local function tapCards(ps, s, turn)
    if turn and turn.can and turn.can.show then showCards(ps, s, true) end
end

local function pushCards(ps, s, turn)
    if not turn and asked(ps, s.seat) then return answerTwice(ps, s, false) end
    if not turn or not turn.can then return end

    if turn.can.show then
        showCards(ps, s, false)
    elseif turn.can.fold then
        send(ps, s, "fold")
    end
end

local function tapStack(ps, s)
    sitOut(ps, not seatOf(ps, s.seat).out)
end

local function pressWork(ps, s, input, press, turn)
    if not press then
        local origin, dir = H.rayFrom(input)
        local kept, frames = s.overKept, s.frames or 0
        local parts = partsOf(ps, s, turn)
        local over
        local same = kept ~= nil and kept.ps == ps and kept.turn == turn and #parts == #kept.parts and frames >= kept.at
            and frames - kept.at < 6 and not (input.pressed or input.released or input.drop)
            and math.abs(origin.x - kept.ox) + math.abs(origin.y - kept.oy) + math.abs(origin.z - kept.oz) < 1e-4
            and math.abs(dir.x - kept.dx) + math.abs(dir.y - kept.dy) + math.abs(dir.z - kept.dz) < 1e-4

        if same then
            for i, part in ipairs(parts) do
                local was = kept.parts[i]

                if part.entity ~= was.entity or part.choice ~= was.choice or part.tower ~= was.tower then
                    same = false

                    break
                end
            end
        end

        if same then
            over = kept.over
        else
            over = H.under(input, parts)
            s.overKept = {
                ps = ps, turn = turn, at = frames, over = over, parts = parts,
                ox = origin.x, oy = origin.y, oz = origin.z, dx = dir.x, dy = dir.y, dz = dir.z,
            }
        end

        H.outline(over and (over.tower and Pile.top(over.tower) or over.entity) or nil)
        H.cursor(over and (over.choice == "sitout" and "press" or "grab") or nil)

        if not input.pressed then return nil end

        if over and over.choice == "buyin" then
            local held = { steps = buyLadder(ps, s), index = 1, y = input.y, foot = over.tower.base }

            TS.at("DLC_VW_CHIP_PICKUP", over.tower.base)
            heldAt(ps, s, held, over.tower.base + UP * LIFT)

            return nil, held
        end

        if over then return { x = input.x, y = input.y, choice = over.choice } end
        if onFelt(ps, input) then return { x = input.x, y = input.y, choice = "felt" } end

        return nil
    end

    local dx, dy = input.x - press.x, input.y - press.y

    if press.choice == "cards" then
        H.cursor("hold")

        if input.released then
            if dy <= -PUSH then
                pushCards(ps, s, turn)
            elseif math.abs(dx) < TAP and math.abs(dy) < TAP then
                tapCards(ps, s, turn)
            end

            return nil
        end

        return press
    end

    if not input.released then return press end

    if math.abs(dx) < TAP and math.abs(dy) < TAP then
        if press.choice == "felt" then tapFelt(ps, s, turn) elseif press.choice == "sitout" then tapStack(ps, s) end
    end

    return nil
end

local cashSeat = false

local function cashOf(ps)
    return casino.cashTables ~= nil and ps.state ~= nil and ps.state.place ~= nil and casino.cashTables.at(ps.state.place) == true
end

local function whole(n)
    return math.floor(tonumber(n) or 0)
end

local function commas(n)
    local text, k = tostring(whole(n)), 0

    if cashSeat then
        return gg.util.formatMoney(whole(n) * casino.chipKinds.unit())
    end

    repeat text, k = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0

    return cashSeat and "$" .. text or text
end

local function stepWord(n)
    n = whole(n)

    if n < 10000 then return commas(n) end

    local worth = n

    if cashSeat and casino.chipKinds and casino.chipKinds.unit then worth = whole(n * casino.chipKinds.unit()) end

    local function cut(size, tag)
        return (("%.1f"):format(worth / size):gsub("%.0$", "")) .. tag
    end

    local short = worth >= 1000000 and cut(1000000, "M") or cut(1000, "K")

    return cashSeat and "$" .. short or short
end

local function haveLabel()
    return lang:get(cashSeat and "deck_your_cash" or "deck_your_chips")
end

local function potOf(ps)
    local total = ps.board.pot or 0

    for _, amount in pairs(ps.board.bets) do total = total + amount end

    return total
end

local function placeWord(place)
    return lang:get("poker_place_" .. math.max(1, math.min(9, whole(place))))
end

local function nameOf(ps, seat, name)
    local s = ps.board.seats[seat]

    name = name or (s and s.name)

    if type(name) ~= "string" or name == "" then return lang:get("poker_felt_seat", whole(seat)) end

    return #name > 16 and name:sub(1, 15) .. "." or name
end

local function kickOf(ps)
    local board = ps.board
    local blinds, game, sng = board.blinds or {}, board.game or {}, board.sng

    if sng and sng.phase == "play" then
        local b = sng.blinds or blinds

        return lang:get("poker_sng_felt_kick", whole(sng.level or 1), commas(b[1]), commas(b[2]))
    end

    local key = game.omaha and "poker_felt_kick_omaha" or game.short and "poker_felt_kick_short" or "poker_felt_blinds"

    return lang:get(key, commas(blinds[1]), commas(blinds[2]))
end

local function heldTitle(held)
    local step = held.steps[held.index]

    if step.what == "call" then return lang:get("poker_felt_held_call", commas(step.add)) end
    if step.pot then return lang:get(step.what == "bet" and "poker_felt_held_pot_bet" or "poker_felt_held_pot_raise", commas(step.to)) end
    if step.what == "bet" then return lang:get("poker_felt_held_bet", commas(step.to)) end
    if step.what == "raise" then return lang:get("poker_felt_held_raise", commas(step.to)) end
    if step.what == "allin" then return lang:get("poker_felt_held_allin", commas(step.add)) end
    if step.what == "register" then return lang:get("poker_sng_felt_held_register", commas(step.add)) end

    return lang:get("poker_felt_held_buyin", commas(step.add))
end

local function playersIn(ps)
    local n = 0

    for _, p in pairs(ps.board.seats or {}) do
        if (p.stack or 0) > 0 and not p.out and not p.away then n = n + 1 end
    end

    return n
end

local function playersText(ps)
    local place = ps.state and ps.state.place
    local seats = place and PK.seatsOf and tonumber(PK.seatsOf(place)) or nil
    local n = playersIn(ps)

    return seats and ("%d / %d"):format(n, seats) or tostring(n)
end

local FAIR = 12

local function fairPart(key, hex)
    return type(hex) == "string" and hex ~= "" and (lang:get(key) .. " " .. hex:sub(1, FAIR)) or nil
end

local function commitLine(ps)
    return fairPart("poker_felt_commit", ps.board.commit)
end

local function seedLine(ps)
    local last = ps.last

    if not ps.board.over or not last or last.no ~= ps.board.no then return nil end

    local seed, commit = fairPart("poker_felt_seed", last.seed), fairPart("poker_felt_commit", last.commit)

    return seed and commit and (seed .. " · " .. commit) or nil
end

local function momentOf(ps, s)
    local board = ps.board

    if board.over then return nil end

    local second = not board.folded[s.seat] and handName(ps, s.seat, 2)

    if second then return lang:get("poker_felt_board2") .. " · " .. second end
    if board.runs == 2 then return lang:get("poker_felt_runs") .. " · " .. lang:get("poker_felt_runs_twice") end

    if board.bomb then
        return lang:get("poker_felt_bomb") .. " · " .. lang:get(board.double and "poker_felt_bomb_double" or "poker_felt_bomb_ante", commas(board.ante))
    end

    if board.straddle and board.dealt and #(board.board or {}) == 0 then
        return lang:get("poker_felt_straddle") .. " · "
            .. lang:get("poker_felt_straddle_by", nameOf(ps, board.straddle.seat), commas(board.straddle.amount))
    end

    return nil
end

local WHY_MS = 2500
local SENT_MS = 2000

local function clockOf(t)
    return { endsAt = t.endsAt, total = t.total or math.max(1, t.endsAt - GetGameTimer()) }
end

local function amountsOf(ps, seat, turn)
    local out, call = {}, nil

    for _, step in ipairs(ladderOf(ps, seat, turn)) do
        if step.what == "call" then call = step else out[#out + 1] = step end
    end

    return out, call
end

local function stepLabel(step)
    if step.what == "allin" then return lang:get("deck_poker_allin") end

    return lang:get(step.what == "bet" and "deck_poker_bet" or "deck_poker_raise")
end

local function stepAmount(step)
    return commas(step.to or step.add)
end

local function customStep(ps, seat, turn, pick)
    local to, steps = pick.custom, pick.steps

    if not to then return nil end

    for i, step in ipairs(steps) do
        if step.to == to then return i end
    end

    local bet = ps.board.bets[seat] or 0
    local at = #steps + 1

    for i, step in ipairs(steps) do
        if (step.to or bet + step.add) > to then at = i break end
    end

    table.insert(steps, at, { add = to - bet, what = (turn.can or {}).bet and "bet" or "raise", to = to })

    return at
end

local function typedText(t)
    return t.text == "" and "" or commas(tonumber(t.text) or 0)
end

local function potStep(ps, s, turn, steps)
    local pot, best = potOf(ps), nil
    local call = (turn.can or {}).call and turn.call or 0
    local want = (ps.board.bets[s.seat] or 0) + call + pot + call

    for index, step in ipairs(steps) do
        if step.what ~= "allin" and (step.to or 0) <= want then best = index end
    end

    return best
end

local function showView(ps, s, turn)
    local me = seatOf(ps, s.seat)

    return {
        mode = "wait",
        youLabel = haveLabel(), you = commas(me.stack or 0),
        dealerLabel = lang:get("poker_felt_pot"), dealer = commas(potOf(ps)),
        kick = handName(ps, s.seat, 1) or kickOf(ps),
        title = lang:get("poker_felt_show_title"), foot = lang:get("poker_screen_show_foot"),
        clock = clockOf(turn),
        acts = {
            { id = "show", label = lang:get("poker_screen_show"), ring = true },
            { id = "muck", label = lang:get("poker_screen_muck") },
        },
    }
end

local function deckView(ps, s, turn)
    local can = turn.can or {}

    if can.show then return showView(ps, s, turn) end

    local steps, call = amountsOf(ps, s.seat, turn)
    local pick = ps.deckPick

    if not pick or pick.turn ~= turn then
        pick = { turn = turn, index = 1 }
        ps.deckPick = pick
    end

    pick.steps = steps
    customStep(ps, s.seat, turn, pick)
    pick.index = math.max(1, math.min(pick.index, #steps))
    pick.pot = potStep(ps, s, turn, steps)

    local typing = ps.typing and ps.typing.what == "raise" and ps.typing.turn == turn and ps.typing or nil

    local view = {
        mode = "poker",
        youLabel = lang:get("deck_poker_to_call"), you = commas(can.call and turn.call or 0),
        dealerLabel = lang:get("poker_felt_pot"), dealer = commas(potOf(ps)),
        kick = handName(ps, s.seat, 1) or kickOf(ps),
        clock = clockOf(turn),
        choices = {},
    }
    local choices = view.choices

    if can.fold then choices[#choices + 1] = { id = "fold", label = lang:get("table_choice_fold") } end

    if can.check then
        choices[#choices + 1] = { id = "check", label = lang:get("table_choice_check") }
    elseif call then
        choices[#choices + 1] = { id = "call", label = lang:get("deck_poker_call"), sub = commas(call.add) }
    end

    local step = steps[pick.index]

    if not step then return view end

    if #steps > 1 then
        local last = steps[#steps]

        view.amount = {
            label = stepLabel(step), text = typing and typedText(typing) or stepAmount(step), typing = typing ~= nil,
            typeHelp = lang:get(typing and "deck_cash_typing" or "deck_help_type"),
            minusOff = pick.index <= 1, plusOff = pick.index >= #steps,
        }
        view.presets = { { id = "min", label = lang:get("deck_min"), off = pick.index == 1 } }

        if pick.pot and pick.pot > 1 and pick.pot < #steps then
            view.presets[#view.presets + 1] = { id = "pot", label = lang:get("poker_felt_pot"), off = pick.index == pick.pot }
        end

        view.presets[#view.presets + 1] = {
            id = "max", label = lang:get(last.what == "allin" and "deck_poker_allin" or "deck_max"), off = pick.index == #steps,
        }
    end

    local typed = typing and typing.text ~= "" and typedText(typing) or nil

    choices[#choices + 1] = {
        id = "raise", label = typed and lang:get(can.bet and "deck_poker_bet" or "deck_poker_raise") or stepLabel(step),
        sub = typed or stepAmount(step), ring = true,
    }

    return view
end

PK.deckView = deckView

local function waitView(ps, s)
    local board, seat = ps.board, s.seat

    if not (board.dealt and board.dealt[seat]) or board.over or (board.sng and board.sng.phase ~= "play") then return nil end
    if myTurn(ps, seat) or asked(ps, seat) then return nil end

    local me, turn = seatOf(ps, seat), ps.turn
    local other = turn and turn.seat and turn.seat ~= seat and turn or nil
    local title

    if board.folded[seat] then
        title = lang:get("felt_folded")
    elseif me.allin then
        title = lang:get(board.ask and board.ask.seats[seat] and "poker_felt_twice_wait" or "poker_felt_allin")
    elseif other then
        title = lang:get("poker_deck_to_act", nameOf(ps, other.seat))
    else
        title = lang:get("felt_dealing")
    end

    local view = {
        mode = "wait",
        youLabel = haveLabel(), you = commas(me.stack or 0),
        dealerLabel = lang:get("poker_felt_pot"), dealer = commas(potOf(ps)),
        kick = handName(ps, seat, 1) or kickOf(ps),
        title = title,
        foot = not board.folded[seat] and #ownCards(ps, s) > 0 and lang:get("poker_deck_look") or lang:get("felt_foot"),
        foot2 = momentOf(ps, s) or commitLine(ps),
    }

    if other and other.endsAt then view.clock = clockOf(other) end

    return view
end

PK.waitView = waitView

local function buyRange(ps, s)
    local buyin = ps.board.buyin or {}
    local least, most, have = whole(buyin[1]), whole(buyin[2]), whole(walletOf(s))

    return least, most, have, math.min(most, have)
end

local function buyPick(ps, s)
    local least, most, have, top = buyRange(ps, s)
    local pick = ps.buyPick

    if not pick then
        pick = { amount = least }
        ps.buyPick = pick
    end

    pick.least, pick.most, pick.have, pick.top = least, most, have, top
    pick.amount = math.max(least, math.min(top, whole(pick.amount)))
    pick.sizes = casino.cashTables.nudges(least, top)

    return pick
end

PK.buyPick = buyPick

local function stepBuy(pick, delta)
    local want = pick.amount + delta
    local to = math.max(pick.least, math.min(pick.top, want))
    local why = nil

    if want < pick.least then
        why = { "poker_screen_least", pick.least }
    elseif want > pick.top then
        why = pick.top < pick.most and { "poker_screen_have", pick.have } or { "poker_screen_most", pick.most }
    end

    pick.why, pick.whyTill = why, why and GetGameTimer() + WHY_MS or nil

    if to ~= pick.amount then
        TS.front(to > pick.amount and "DLC_VW_BET_UP" or "DLC_VW_BET_DOWN")
        pick.amount = to
    else
        TS.error()
    end
end

local function buyView(ps, s)
    local pick = buyPick(ps, s)
    local now = GetGameTimer()
    local view = {
        youLabel = haveLabel(), you = commas(pick.have),
        dealerLabel = lang:get("poker_screen_players"), dealer = playersText(ps),
        kick = kickOf(ps),
    }

    if pick.least <= 0 then
        view.mode, view.title = "wait", lang:get("felt_waiting")

        return view
    end

    if pick.top < pick.least then
        view.mode = "wait"
        view.title = lang:get(cashSeat and "deck_cash_short" or "poker_screen_short_chips")
        view.foot = lang:get("poker_screen_least", commas(pick.least))
        view.foot2 = not cashSeat and lang:get("felt_no_chips_kick") or nil

        return view
    end

    local typing = ps.typing and ps.typing.what == "buyin" and ps.typing or nil
    local typed = typing and typing.text ~= "" and typedText(typing) or nil

    view.mode = "stepper"
    view.label = lang:get("poker_screen_amount")
    view.amount = typing and typedText(typing) or commas(pick.amount)
    view.typing = typing ~= nil
    view.amountHelp = lang:get(typing and "deck_cash_typing" or "deck_help_type")
    view.limit = lang:get("poker_screen_range", commas(pick.least), commas(pick.most))

    if pick.why and now < (pick.whyTill or 0) then
        view.off, view.why = true, pick.why[1] == "poker_screen_have" and "cash" or "limit"
        view.whyText = lang:get(pick.why[1], commas(pick.why[2]))
    end

    local less, more, sizes = {}, {}, pick.sizes

    for i = #sizes, 1, -1 do less[#less + 1] = { id = "less" .. i, label = "−" .. stepWord(sizes[i]), off = pick.amount <= pick.least } end
    for i = 1, #sizes do more[#more + 1] = { id = "more" .. i, label = "+" .. stepWord(sizes[i]), off = pick.amount >= pick.top } end

    view.less, view.more = less, more
    view.max = { label = lang:get("deck_max"), off = pick.amount >= pick.top }
    view.place = {
        label = lang:get("poker_felt_held_buyin", typed or commas(pick.amount)),
        off = pick.sentAt ~= nil and now - pick.sentAt < SENT_MS,
    }

    return view
end

local function betweenView(ps, s)
    local board, me = ps.board, seatOf(ps, s.seat)
    local dealt = board.dealt and board.dealt[s.seat]
    local alone = playersIn(ps) < 2
    local pot = potOf(ps)
    local acts = {}
    local view = {
        mode = "wait",
        youLabel = haveLabel(), you = commas(me.stack or 0),
        dealerLabel = lang:get(pot > 0 and "poker_felt_pot" or "poker_screen_players"),
        dealer = pot > 0 and commas(pot) or playersText(ps),
        kick = handName(ps, s.seat, 1) or kickOf(ps),
        acts = acts,
    }

    if me.out or me.away then
        view.title = lang:get("poker_felt_sitting_out")
        view.foot = lang:get("poker_screen_out_foot")
        acts[1] = { id = "sitin", label = lang:get("poker_screen_sitin"), ring = true }

        return view
    end

    if board.over and (board.won or {})[s.seat] then
        view.title, view.tone = lang:get("felt_won", commas(board.won[s.seat])), "win"
    elseif dealt and board.folded[s.seat] then
        view.title = lang:get("felt_folded")
    elseif alone then
        view.title = lang:get("poker_screen_wait_title")
        view.foot, view.foot2 = lang:get("poker_screen_wait_foot"), lang:get("poker_screen_wait_foot2")
    elseif me.wait and me.post then
        view.title = lang:get("poker_felt_posted", commas(bbOf(ps)))
    elseif me.wait then
        view.title = lang:get("poker_felt_wait_bb")
        view.foot = lang:get("poker_screen_post_foot", commas(bbOf(ps)))
    else
        view.title = lang:get("poker_screen_next")
    end

    if alone and not view.foot then view.foot = lang:get("poker_screen_wait_title") end

    local fair = seedLine(ps)

    if fair and not view.foot then view.foot = fair elseif fair and not view.foot2 then view.foot2 = fair end

    if canPost(me) then
        acts[#acts + 1] = { id = "post", label = lang:get("poker_screen_post"), sub = commas(bbOf(ps)), ring = true }
    end

    if canStraddle(ps, me) then
        acts[#acts + 1] = {
            id = "straddle", label = lang:get("poker_screen_straddle"),
            sub = lang:get(me.straddle and "poker_screen_on" or "poker_screen_off"), ring = me.straddle == true,
        }
    end

    acts[#acts + 1] = { id = "sitout", label = lang:get("poker_screen_sitout") }

    return view
end

local function twiceView(ps, s, ask)
    local me = seatOf(ps, s.seat)
    local view = {
        mode = "wait",
        youLabel = haveLabel(), you = commas(me.stack or 0),
        dealerLabel = lang:get("poker_felt_pot"), dealer = commas(potOf(ps)),
        kick = handName(ps, s.seat, 1) or kickOf(ps),
        title = lang:get("poker_felt_twice_title"), foot = lang:get("poker_felt_runs_twice"),
        acts = {
            { id = "twice", label = lang:get("poker_screen_twice"), ring = true },
            { id = "once", label = lang:get("poker_screen_once") },
        },
    }

    if ask.endsAt then view.clock = { endsAt = ask.endsAt, total = ask.total or math.max(1, ask.endsAt - GetGameTimer()) } end

    return view
end

local function heldView(ps, s, held)
    local me = seatOf(ps, s.seat)
    local step = held.steps[held.index]
    local buying = step.what == "buyin" or step.what == "register"
    local pot = potOf(ps)

    return {
        mode = "wait",
        youLabel = haveLabel(), you = commas(buying and walletOf(s) or me.stack or 0),
        dealerLabel = lang:get(pot > 0 and "poker_felt_pot" or "poker_screen_players"),
        dealer = pot > 0 and commas(pot) or playersText(ps),
        kick = handName(ps, s.seat, 1) or kickOf(ps),
        title = heldTitle(held),
        foot = lang:get(cashSeat and "poker_screen_held_push_cash" or "poker_screen_held_push"),
        foot2 = lang:get(cashSeat and "poker_screen_held_more_cash" or "poker_screen_held_more"),
        clock = held.turn and held.turn.endsAt and clockOf(held.turn) or nil,
    }
end

local function sngView(ps, s)
    local sng = ps.board.sng
    local entry = (sng.entries or {})[s.seat]
    local view = { mode = "wait", youLabel = haveLabel(), you = commas(walletOf(s)), kick = kickOf(ps) }

    if sng.phase == "register" then
        view.title = entry and lang:get("poker_sng_felt_registered", whole(sng.count), whole(sng.size))
            or lang:get(sng.lottery and "poker_sng_felt_lottery" or "poker_sng_felt_register", commas(sng.buyin), commas(sng.fee))
    elseif sng.phase == "draw" then
        view.title, view.foot = lang:get("poker_sng_felt_pool_title", commas(sng.pool)), lang:get("poker_sng_felt_mult", whole(sng.mult))
    elseif sng.phase == "play" then
        view.title = entry and entry.out and lang:get("poker_sng_felt_out", placeWord(entry.place)) or lang:get("poker_sng_felt_running")
    else
        view.title = lang:get("poker_sng_felt_over")
    end

    return view
end

local function withHelp(ps, s, view)
    local TH = casino.tableHelp

    if not view or not TH or not TH.GAMES or not TH.GAMES.holdem then return view end

    ps.helpPick = ps.helpPick or {}

    return TH.over("holdem", ps.helpPick, view, { ps = ps, seat = s.seat })
end

local function screenOf(ps, s, turn, held)
    local board, me = ps.board, seatOf(ps, s.seat)
    local inHand = board.dealt and board.dealt[s.seat] and not board.over
    local view

    cashSeat = cashOf(ps)

    if held then
        view = heldView(ps, s, held)
    elseif turn then
        view = deckView(ps, s, turn)
    else
        local ask = asked(ps, s.seat)

        if ask then
            view = twiceView(ps, s, ask)
        elseif board.sng and (board.sng.phase ~= "play" or ((me.stack or 0) == 0 and not inHand)) then
            view = sngView(ps, s)
        elseif (me.stack or 0) == 0 and not inHand then
            view = buyView(ps, s)
        else
            view = inHand and waitView(ps, s) or betweenView(ps, s)
        end
    end

    if (me.stack or 0) > 0 then ps.buyPick = nil end

    return withHelp(ps, s, view)
end

PK.screenOf = screenOf

local function actPress(ps, s, turn, what)
    local me = seatOf(ps, s.seat)
    local pick = ps.buyPick

    if what == "max" and pick then
        if pick.amount < pick.top then
            pick.amount, pick.why = pick.top, nil
            TS.front("DLC_VW_BET_UP")
        else
            TS.error()
        end
    elseif what == "place" and pick then
        if pick.sentAt and GetGameTimer() - pick.sentAt < SENT_MS then return end

        pick.sentAt = GetGameTimer()
        TriggerServerEvent("gg_casino:poker:buyin", ps.id, pick.amount)
        TS.front("DLC_VW_BET_DOWN")
        gesture(s, "bet")
    elseif what == "sitout" or what == "sitin" then
        sitOut(ps, what == "sitout")
    elseif what == "post" and canPost(me) then
        postBlind(ps)
    elseif what == "straddle" and canStraddle(ps, me) then
        setStraddle(ps, not me.straddle)
    elseif (what == "twice" or what == "once") and asked(ps, s.seat) then
        answerTwice(ps, s, what == "twice")
    elseif (what == "show" or what == "muck") and turn and turn.can and turn.can.show then
        showCards(ps, s, what == "show")
    end
end

local function deckPress(ps, s, turn, id)
    local kind, what = id:match("^(%a+):(.+)$")

    if kind == "help" then
        local TH = casino.tableHelp

        if TH and TH.press then
            ps.helpPick = ps.helpPick or {}
            TH.press("holdem", ps.helpPick, what)
        end

        return
    end

    if kind == "act" then
        local side, nth = what:match("^(%a+)(%d)$")
        local pick = ps.buyPick and buyPick(ps, s) or nil
        local size = pick and (side == "less" or side == "more") and pick.sizes and pick.sizes[tonumber(nth)]

        if size then return stepBuy(pick, side == "more" and size or -size) end
        if what == "amount" then return pick and PK.typeStart(ps, "buyin") end

        return actPress(ps, s, turn, what)
    end

    local pick = ps.deckPick
    local steps = pick and pick.turn == turn and pick.steps or {}

    if kind == "amt" and what == "type" then
        if turn and #steps > 1 then PK.typeStart(ps, "raise", turn) end

        return
    end

    if kind == "amt" then
        local index = pick and pick.index or 1
        local to = what == "minus" and index - 1 or what == "plus" and index + 1 or what == "min" and 1
            or what == "pot" and pick and pick.pot or what == "max" and #steps or index

        if pick and steps[to] and to ~= index then
            pick.index = to
            TS.front(to > index and "DLC_VW_BET_UP" or "DLC_VW_BET_DOWN")
        end

        return
    end

    if not turn then return end

    local can = turn.can or {}

    if what == "fold" and can.fold then
        send(ps, s, "fold")
    elseif what == "check" and can.check then
        send(ps, s, "check")
    elseif what == "call" and can.call then
        send(ps, s, "call")
    elseif what == "raise" and pick and steps[pick.index] then
        local step = steps[pick.index]

        send(ps, s, step.what, step.to)
    end
end

PK.deckPress = deckPress

function PK.typeStart(ps, what, turn)
    local lock = casino.seatLock

    if ps.typing or not (lock and lock.typing and lock.typing(true)) then return end

    ps.typing = { what = what, turn = turn, text = "" }
    TS.front("DLC_VW_BET_HIGHLIGHT")
end

function PK.typeEnd(ps, s, take)
    local t = ps.typing

    if not t then return true end

    ps.typing = nil
    casino.seatLock.typing(false)

    if not take or t.text == "" then return true end

    local want = tonumber(t.text) or 0

    if t.what == "buyin" then
        local pick = ps.buyPick and buyPick(ps, s)

        if not pick then return false end
        if want ~= pick.amount then stepBuy(pick, want - pick.amount) end

        return pick.amount == want
    end

    local pick, turn = ps.deckPick, t.turn

    if not pick or pick.turn ~= turn or not pick.steps then return false end

    local bet = ps.board.bets[s.seat] or 0
    local all = bet + (seatOf(ps, s.seat).stack or 0)
    local last = pick.steps[#pick.steps]

    if want >= all and last and last.what == "allin" then
        pick.index = #pick.steps
        if want ~= all then TS.error() end

        return want == all
    end

    pick.custom = math.max(turn.min or want, math.min(turn.max or want, want))
    pick.index = customStep(ps, s.seat, turn, pick) or pick.index

    if pick.custom ~= want then TS.error() else TS.front("DLC_VW_BET_UP") end

    return pick.custom == want
end

local function typeWork(ps, s, turn)
    local t = ps.typing

    if not t then return nil end

    if (t.what == "raise" and (t.turn ~= turn or not ps.deckPick or ps.deckPick.turn ~= turn))
        or (t.what == "buyin" and not ps.buyPick) then
        PK.typeEnd(ps, s, false)

        return nil
    end

    local was = t.text
    local key = casino.seatLock.amount(t)

    if key == "enter" then
        if not PK.typeEnd(ps, s, true) then return false end

        deckPress(ps, s, turn, t.what == "buyin" and "act:place" or "do:raise")
    elseif key == "cancel" or key == "lost" then
        PK.typeEnd(ps, s, false)
        TS.front("DLC_VW_BET_UP")
    elseif t.text ~= was then
        TS.front("DLC_VW_BET_HIGHLIGHT")
    end

    return nil
end

PK.typeWork = typeWork

local function deckWork(ps, s, input, turn)
    if not ps.deckShown then
        if ps.typing then PK.typeEnd(ps, s, false) end

        return false
    end

    local stood = typeWork(ps, s, turn)
    local origin, dir = H.rayFrom(input)
    local want, items

    if Deck.shown then want, items = Deck.shown() end

    local kept, frames = s.deckKept, s.frames or 0
    local item, onScreen

    if kept and kept.want == want and kept.items == items and frames >= kept.at and frames - kept.at < 6
        and not (input.pressed or input.released or input.drop)
        and math.abs(origin.x - kept.ox) + math.abs(origin.y - kept.oy) + math.abs(origin.z - kept.oz) < 1e-4
        and math.abs(dir.x - kept.dx) + math.abs(dir.y - kept.dy) + math.abs(dir.z - kept.dz) < 1e-4 then
        item, onScreen = kept.item, kept.onScreen
    else
        item = Deck.under(origin, dir)
        onScreen = item ~= nil or Deck.pixel(origin, dir) ~= nil
        s.deckKept = {
            want = want, items = items, at = frames, item = item, onScreen = onScreen,
            ox = origin.x, oy = origin.y, oz = origin.z, dx = dir.x, dy = dir.y, dz = dir.z,
        }
    end

    local amountHit = item and (item.id == "amt:type" or item.id == "act:amount")

    if ps.typing and (input.pressed or input.drop) and not amountHit then stood = PK.typeEnd(ps, s, true) end

    if not item then return onScreen end

    H.outline(nil)
    H.cursor(item.off and nil or "press")

    if input.pressed and stood == false and (item.id == "do:raise" or item.id == "act:place") then
        TS.error()

        return true
    end

    if input.pressed then
        local step = item.id:match("^act:less%d$") or item.id:match("^act:more%d$")

        if not item.off or step then
            Deck.press(item.id)
            deckPress(ps, s, turn, item.id)
        else
            TS.error()
        end
    end

    return true
end

local function ringInput(s, hand)
    local input = FS.input(s)

    if input.pressed then hand.x, hand.y = 0.0, 0.0 end

    if input.down and not input.pressed then
        hand.x = hand.x + GetDisabledControlNormal(0, 1) * REACH
        hand.y = hand.y + GetDisabledControlNormal(0, 2) * REACH
    end

    if input.down or input.released then
        input.x, input.y = 0.5 + hand.x, 0.5 + hand.y
    else
        input.x, input.y = 0.5, 0.5
    end

    return input
end

PK.ringInput = ringInput

local GLANCE_IN = 0.9
local GLANCE_H = math.atan(math.tan(math.rad(25.0)) * 16.0 / 9.0) * GLANCE_IN
local GLANCE_V = math.rad(25.0) * GLANCE_IN

local function wrapAngle(a)
    return (a + 3.0 * math.pi) % (2.0 * math.pi) - math.pi
end

local function glanceAt(ps, s, eye, look)
    local board = ps.board

    if not eye or board.over or not board.shown then return nil end

    local points = {}

    for seat in pairs(board.shown) do
        if seat ~= s.seat then
            local a, b = B.holeSpot(seat, 1, board.holes, ps.felt), B.holeSpot(seat, board.holes or 2, board.holes, ps.felt)

            points[#points + 1] = felt(ps, (a.x + b.x) / 2, (a.y + b.y) / 2)
        end
    end

    if #points == 0 then return nil end

    points[#points + 1] = felt(ps, B.boardSpot(ps.felt, 1, 1))
    points[#points + 1] = felt(ps, B.boardSpot(ps.felt, 1, 5))

    local ahead = look - eye
    local base = math.atan(ahead.x, ahead.y)
    local basePitch = math.atan(ahead.z, math.sqrt(ahead.x * ahead.x + ahead.y * ahead.y))
    local hLo, hHi, vLo, vHi, outside = math.huge, -math.huge, math.huge, -math.huge, false

    for _, p in ipairs(points) do
        local d = p - eye
        local h = wrapAngle(math.atan(d.x, d.y) - base)
        local v = math.atan(d.z, math.sqrt(d.x * d.x + d.y * d.y))

        hLo, hHi, vLo, vHi = math.min(hLo, h), math.max(hHi, h), math.min(vLo, v), math.max(vHi, v)
        outside = outside or math.abs(h) > GLANCE_H or math.abs(v - basePitch) > GLANCE_V
    end

    local h, v = base + (hLo + hHi) / 2, (vLo + vHi) / 2

    return eye + vector3(math.sin(h) * math.cos(v), math.cos(h) * math.cos(v), math.sin(v)), outside
end

local function handInPlay(ps, s)
    local board = ps and ps.board

    if not board or board.over or board.sng or not s.seat then return false end
    if not (board.dealt and board.dealt[s.seat]) or board.folded[s.seat] then return false end
    if board.seats and board.seats[s.seat] and board.seats[s.seat].allin then return false end
    if next(board.won or {}) or next(board.shown or {}) then return false end

    local live = 0

    for seat in pairs(board.dealt) do
        if not board.folded[seat] then live = live + 1 end
    end

    return live > 1
end

local function work(s)
    local ps, viewing = nil, false
    local held, press = nil, nil
    local ring = FS.can and FS.can() or false
    local hand = { x = 0.0, y = 0.0 }
    local glanced, openEye, openLook = nil, nil, nil
    local shown = { at = 0, turn = nil, ps = nil }

    H.reset(0.5, 0.62)

    while Seats.at() == s.id and not s.abort do
        s.frames = (s.frames or 0) + 1

        local input = s.cam and ringInput(s, hand) or H.input()
        local state = P.drawn(s.id)
        local now = state and state.poker

        local esc = casino.escape.step(s, input.cancel, handInPlay(now, s), "hand")

        if esc == "forfeit" or esc == "stand" or s.leave then break end

        if now ~= ps then
            if ps then
                dropHeld(ps, held)
                stopLooking(ps, s)
                ps.me = nil
            end

            if glanced and s.cam and casino.seatView.show then casino.seatView.show(s, false) end

            held, press, ps, viewing, glanced = nil, nil, now, false, nil

            if ps then Dealer.say(ps, "MINIGAME_DEALER_GREET") end
        end

        if ps then
            ps.me = s.seat
            cashSeat = cashOf(ps)

            if not viewing then
                local eye, aim, fov, head, pitch = feltView(ps, s)

                openEye, openLook = eye, aim

                if not (ring and FS.open(s, eye, aim, fov, { head = head, pitch = pitch })) then
                    if s.cam then FS.leave(s) end

                    H.view.open(eye, aim, fov, 900)
                end

                viewing = true
            end

            if s.cam then FS.frame(s) end

            local turn = myTurn(ps, s.seat)

            TS.clock("poker", turn and tostring(turn), turn and turn.endsAt, { from = 5, first = "clock_low" })

            if s.cam and casino.seatView.show then
                local at, outside = nil, false

                if not turn and not asked(ps, s.seat) then at, outside = glanceAt(ps, s, openEye, openLook) end

                if at and (glanced or outside) then
                    if not glanced or #(at - glanced) > 0.01 then casino.seatView.show(s, true, at) end

                    glanced = at
                elseif glanced then
                    casino.seatView.show(s, false)
                    glanced = nil
                end
            end

            local buying = held and (held.steps[held.index].what == "buyin" or held.steps[held.index].what == "register")

            if held and not buying and held.turn ~= turn then
                dropHeld(ps, held)
                held = nil
            end

            if held then
                held = carry(ps, s, input, held)
            elseif press or not deckWork(ps, s, input, turn) then
                local picked

                press, picked = pressWork(ps, s, input, press, turn)
                held = picked
            end

            look(ps, s, press ~= nil and press.choice == "cards")

            if s.cam then casino.seatView.takeWheel(s, false) end

            if held or press or ps.typing or input.pressed or input.released or input.drop or (input.wheel or 0) ~= 0
                or turn ~= shown.turn or ps ~= shown.ps or s.frames - shown.at >= 6 then
                shown.at, shown.turn, shown.ps = s.frames, turn, ps

                local view = screenOf(ps, s, turn, held)

                ps.deckShown = view ~= nil
                Deck.show(view and PK.cardAt(ps) or nil, s.seat, view)
            end
        else
            Deck.show(nil)
        end

        if casino.dealerCards then casino.dealerCards.board(ps) end

        Wait(0)
    end

    Deck.hide()

    if casino.dealerCards then casino.dealerCards.show(nil) end

    if ps then
        ps.deckShown, ps.deckPick, ps.buyPick, ps.helpPick = nil, nil, nil, nil
        dropHeld(ps, held)
        stopLooking(ps, s)
        ps.me = nil

        if not s.abort then Dealer.say(ps, "MINIGAME_DEALER_LEAVE_NEUTRAL_GAME") end

        PK.chipsOnFelt(ps)
    end

    cashSeat = false
    H.outline(nil)
    H.cursor(nil)
end

Seats.games = Seats.games or {}

for kind in pairs(PK.KINDS) do Seats.games[kind] = work end
