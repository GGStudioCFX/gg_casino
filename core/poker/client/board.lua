casino = casino or {}

casino.poker = casino.poker or {}

local PK = casino.poker
local Spots = casino.cardSpots
local C = casino.cards

local B = {}

PK.board = B

B.ROW = { y = 0.16, x = { -0.152, -0.076, 0.0, 0.076, 0.152 } }
B.ROW2 = { y = 0.26, x = B.ROW.x }
B.ROWS = { B.ROW, B.ROW2 }
B.POT = { x = 0.0, y = -0.14 }
B.DECK = { x = 0.0, y = 0.0 }

B.SCREEN = { { -0.749, 0.455, s = 1.36 }, { -0.430, 0.048, s = 1.72 }, { 0.490, 0.012, s = 1.62 }, { 0.518, -0.016, s = 1.44 } }

local function holeKey(seat, i) return ("s%d:%d"):format(seat, i) end
local function boardKey(i, row) return (row or 1) > 1 and "c:" .. i or "b:" .. i end

B.holeKey, B.boardKey = holeKey, boardKey

function B.feltOf(place)
    local p8 = PK.POKER8

    return p8 and place and place.model == p8.model and p8 or nil
end

function B.boardSpot(felt, row, i)
    if felt then
        local at = (row or 1) > 1 and felt.board.row2[i] or felt.board.row[i]

        return at[1], at[2]
    end

    local at = B.ROWS[row or 1] or B.ROW

    return at.x[i], at.y
end

function B.potOf(felt)
    return felt and { x = felt.pot[1], y = felt.pot[2] } or B.POT
end

function B.deckOf(felt)
    return felt and { x = felt.deck[1], y = felt.deck[2] } or B.DECK
end

function B.axes(felt, seat)
    local at = felt and felt.seat_spots[seat]

    if not at then return Spots.axes(seat) end

    return { x = at.fwd[1], y = at.fwd[2] }, { x = at.right[1], y = at.right[2] }
end

function B.boxOf(felt, seat)
    local at = felt and felt.seat_spots[seat]

    if not at then return Spots.BOX[seat] end

    return { x = (at.hole[1][1] + at.hole[2][1]) / 2, y = (at.hole[1][2] + at.hole[2][2]) / 2 }
end

function B.seatSpots(felt, seat)
    if felt then return felt.seat_spots[seat] end

    local layout = casino.layout and casino.layout.three_card_poker

    return layout and layout.seats[seat]
end

local SCREEN_HALF = { 0.095, 0.07125 }
local POT_HALF = 0.074

B.VIEW = { back = 0.8, up = 0.70, clear = 0.30, fov = 40.0, most = 50.0, open = 1.2, fill = 0.95, aspect = 16 / 9 }

function B.backOf(x, y, cx, cy)
    return math.max(0.0, math.min(B.VIEW.back, math.sqrt((cx - x) ^ 2 + (cy - y) ^ 2) - B.VIEW.clear))
end

function B.worked(felt, seat)
    local at = B.seatSpots(felt, seat)
    local fwd, right = B.axes(felt, seat)
    local out = {}

    local function box(c, half)
        if not c then return end

        for _, k in ipairs({ { -1, 1 }, { 1, 1 }, { 1, -1 }, { -1, -1 } }) do
            out[#out + 1] = { x = c[1] + right.x * k[1] * half[1] + fwd.x * k[2] * half[2], y = c[2] + right.y * k[1] * half[1] + fwd.y * k[2] * half[2] }
        end
    end

    for _, p in ipairs(at and at.bank or {}) do out[#out + 1] = { x = p[1] - fwd.x * 0.035, y = p[2] - fwd.y * 0.035 } end

    local bet = at and at.bets and at.bets[1]

    if bet then out[#out + 1] = { x = bet[1], y = bet[2] } end

    for i = 1, 4 do
        local c = B.holeSpot(seat, i, 4, felt)

        out[#out + 1] = { x = c.x, y = c.y }
    end

    local screen = (felt and felt.screen or B.SCREEN)[seat]
    local scale = screen and screen.s or 1.0

    box(screen, { SCREEN_HALF[1] * scale, SCREEN_HALF[2] * scale })

    return out
end

function B.seen(felt, seat)
    local out = B.worked(felt, seat)
    local hw, hl = Spots.CARD_W / 2, Spots.CARD_L / 2

    local function card(x, y, yaw)
        local r = math.rad(yaw or 0.0)
        local rx, ry, fx, fy = math.cos(r), math.sin(r), -math.sin(r), math.cos(r)

        for _, k in ipairs({ { -1, 1 }, { 1, 1 }, { 1, -1 }, { -1, -1 } }) do
            out[#out + 1] = { x = x + rx * k[1] * hw + fx * k[2] * hl, y = y + ry * k[1] * hw + fy * k[2] * hl }
        end
    end

    for i = 1, 4 do
        local c = B.holeSpot(seat, i, 4, felt)

        card(c.x, c.y, c.yaw)
    end

    for row = 1, 2 do
        for i = 1, 5 do
            local x, y = B.boardSpot(felt, row, i)

            card(x, y, 0.0)
        end
    end

    local pot = B.potOf(felt)

    out[#out + 1] = { x = pot.x - POT_HALF, y = pot.y }
    out[#out + 1] = { x = pot.x + POT_HALF, y = pot.y }
    out[#out + 1] = { x = pot.x, y = pot.y - POT_HALF }
    out[#out + 1] = { x = pot.x, y = pot.y + POT_HALF }

    return out
end

function B.evenTurn(points, eye, aim, at)
    local ahead = math.atan(aim.x - eye.x, aim.y - eye.y)
    local lo, hi

    for _, p in ipairs(points) do
        local w = at and at(p.x, p.y) or p
        local d = (math.atan(w.x - eye.x, w.y - eye.y) - ahead + math.pi) % (2 * math.pi) - math.pi

        lo, hi = math.min(lo or d, d), math.max(hi or d, d)
    end

    return lo and (lo + hi) / 2 or 0.0
end

function B.frame(points, eye, look, at)
    local V = B.VIEW
    local hx, hy = look.x - eye.x, look.y - eye.y
    local length = math.sqrt(hx * hx + hy * hy)

    if length < 1e-6 or eye.z <= look.z then return length, V.fov end

    hx, hy = hx / length, hy / length

    local world, lo, hi = {}, nil, nil

    for i, p in ipairs(points) do
        local w = at and at(p.x, p.y) or p
        local down = math.atan(eye.z - (w.z or look.z), (w.x - eye.x) * hx + (w.y - eye.y) * hy)

        world[i] = w
        lo, hi = math.min(lo or down, down), math.max(hi or down, down)
    end

    if not lo then return length, V.fov end

    local pitch = math.max(0.05, (lo + hi) / 2)
    local cp, sp = math.cos(pitch), math.sin(pitch)
    local need = 0.0

    for _, w in ipairs(world) do
        local ax, ay, az = w.x - eye.x, w.y - eye.y, (w.z or look.z) - eye.z
        local ahead = ax * hx + ay * hy
        local depth = ahead * cp - az * sp

        if depth <= 0.0 then need = math.huge break end

        need = math.max(need, math.abs(ax * hy - ay * hx) / (depth * V.aspect * V.fill), math.abs(ahead * sp + az * cp) / (depth * V.fill))
    end

    local fov = math.deg(2.0 * math.atan(need)) / V.open

    return (eye.z - look.z) / math.tan(pitch), math.max(V.fov, math.min(V.most, fov))
end

local function inside(outline, x, y)
    local hit = false
    local j = #outline

    for i = 1, #outline do
        local a, b = outline[i], outline[j]

        if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then hit = not hit end

        j = i
    end

    return hit
end

B.inside = inside

local EDGE = 0.0355

function B.chipFits(felt, x, y, edge)
    for k = 0, 7 do
        local a = k * math.pi / 4

        if not inside(felt.outline, x + math.cos(a) * (edge or EDGE), y + math.sin(a) * (edge or EDGE)) then return false end
    end

    return true
end

local MAX_TURN = 25.0
local aims = {}

local function angleTo(from, x, y)
    return math.deg(math.atan(y - from[2], x - from[1]))
end

local function wrap(a)
    return (a + 180.0) % 360.0 - 180.0
end

function B.dealerAim(felt, seat, toward)
    if not felt then return C.player(seat), 0.0 end

    local key = (toward or "cards") .. seat
    local have = aims[key]

    if have and have.felt == felt then return have.who, have.turn end

    local from = felt.dealer
    local at = felt.seat_spots[seat]
    local want

    if toward == "chair" then
        want = angleTo(from, at.pos[1], at.pos[2])
    else
        local box = B.boxOf(felt, seat)

        want = angleTo(from, box.x, box.y)
    end

    local who, turn = nil, nil

    for n = 1, 4 do
        local stock

        if toward == "chair" then
            local chair = Spots.CHAIRS[5 - n]

            stock = angleTo(from, chair.x, chair.y)
        else
            local card = Spots.poker("deal", ("p%02d"):format(n), 2)

            stock = angleTo(from, card.x, card.y)
        end

        local off = wrap(want - stock)

        if not turn or math.abs(off) < math.abs(turn) then who, turn = ("%02d"):format(n), off end
    end

    turn = math.max(-MAX_TURN, math.min(MAX_TURN, turn))
    aims[key] = { felt = felt, who = who, turn = turn }

    return who, turn
end

function B.holeSpot(seat, i, n, felt)
    n = n or 2

    if felt then
        local at = felt.seat_spots[seat]
        local row = n > #at.hole and at.hole4 or at.hole
        local xy = row[math.min(i, #row)]
        local layer = n > #at.hole and n - i or 0

        return { x = xy[1], y = xy[2], z = Spots.cardZ(false, layer), yaw = at.heading, up = false, layer = layer, trim = 0.0 }
    end

    local who = "p" .. C.player(seat)

    if n <= 3 then return Spots.poker("deal", who, i) end

    local spot

    if i <= 3 then
        spot = Spots.poker("deal", who, i)
    else
        local b, c = Spots.poker("deal", who, 2), Spots.poker("deal", who, 3)

        spot = { x = c.x * 2 - b.x, y = c.y * 2 - b.y, yaw = c.yaw * 2 - b.yaw, up = false }
    end

    spot.layer = n - i
    spot.z = Spots.cardZ(spot.up, spot.layer)

    return spot
end

local function lay(board, key, card, up, x, y, yaw, layer)
    local entry = { key = key, card = card, up = up, x = x, y = y, yaw = yaw, layer = layer or 0, z = Spots.cardZ(up, layer or 0) }

    board.cards[key] = entry

    return entry
end

function B.new(felt)
    local first = {}

    return {
        cards = {}, seats = {}, bets = {}, pot = 0, board = first, boards = { first }, folded = {}, shown = {}, shown2 = {},
        won = {}, no = false, holes = 2, game = {}, winHands = {}, sng = false, felt = felt,
    }
end

local function seatOf(board, seat)
    board.seats[seat] = board.seats[seat] or { stack = 0 }

    return board.seats[seat]
end

local function holes(board, seat, cards, up)
    local n = board.holes or 2

    for i = 1, n do
        local at = B.holeSpot(seat, i, n, board.felt)
        local card = cards and cards[i] or "XX"

        if up then
            lay(board, holeKey(seat, i), card, true, at.x, at.y, at.yaw - 180.0, at.layer)
        else
            lay(board, holeKey(seat, i), card, false, at.x, at.y, at.yaw, at.layer)
        end
    end
end

local function takeCards(board, seat)
    for i = 1, board.holes or 2 do board.cards[holeKey(seat, i)] = nil end
end

local function betOf(act)
    return act.bet and act.bet > 0 and act.bet or nil
end

local APPLY = {}

function APPLY.hand(board, act)
    local seats = board.seats

    board.cards, board.bets, board.pot, board.board = {}, {}, 0, {}
    board.boards = act.double and { board.board, {} } or { board.board }
    board.folded, board.shown, board.shown2, board.won, board.turn, board.over = {}, {}, {}, {}, nil, false
    board.no, board.button, board.sb, board.bb, board.commit = act.no, act.button, act.sb, act.bb, act.commit
    board.blinds, board.dealt, board.seed, board.ante = act.blinds, {}, nil, act.ante
    board.holes = act.holes or 2
    board.game = { omaha = act.omaha == true, pot = act.pot == true, short = act.short == true }
    board.bomb, board.double, board.straddle = act.bomb == true, act.double == true, nil
    board.ask, board.runs, board.winHands, board.rake, board.void = nil, nil, {}, nil, nil

    for _, s in ipairs(act.seats or {}) do
        seatOf(board, s.seat).stack = s.stack
        seats[s.seat].allin = false
        board.dealt[s.seat] = true
    end
end

function APPLY.post(board, act)
    local s = seatOf(board, act.seat)

    s.stack, s.allin = act.stack, act.allin

    if act.dead then board.pot = board.pot + act.amount else board.bets[act.seat] = betOf(act) end

    if act.blind == "straddle" then board.straddle = { seat = act.seat, amount = act.bet } end
end

function APPLY.deal(board, act, mine)
    local own = mine and mine.seat == act.seat and mine.no == board.no

    holes(board, act.seat, own and mine.cards or nil, false)
end

function APPLY.turn(board, act)
    board.turn = { seat = act.seat, can = act.can, call = act.call, min = act.min, max = act.max, ms = act.ms, bank = act.bank }
end

function APPLY.bank(board, act)
    if board.turn and board.turn.seat == act.seat then
        board.turn.banked, board.turn.ms = true, act.ms
    end
end

function APPLY.action(board, act)
    local s = seatOf(board, act.seat)

    s.stack, s.allin = act.stack, act.allin
    board.bets[act.seat] = betOf(act)
    board.last = { seat = act.seat, does = act.does, amount = act.amount, auto = act.auto }

    if board.turn and board.turn.seat == act.seat then board.turn = nil end

    if act.does == "fold" then
        board.folded[act.seat] = true
        takeCards(board, act.seat)
    end
end

function APPLY.collect(board, act)
    board.bets = {}
    board.pot = act.total
    board.pots = act.pots

    if act.back then
        local s = seatOf(board, act.back.seat)

        s.stack, s.allin = act.back.stack, false
    end
end

function APPLY.board(board, act)
    local row = act.row or 1

    board.boards[row] = act.board
    board.turn = nil

    if row == 1 then board.board = act.board end

    for i, card in ipairs(act.board) do
        local key = boardKey(i, row)

        if i > (act.from or 0) and not board.cards[key] then
            local x, y = B.boardSpot(board.felt, row, i)

            lay(board, key, card, true, x, y, 0.0, 0)
        end
    end
end

function APPLY.twice(board, act)
    if act.ask then
        local seats = {}

        for _, seat in ipairs(act.seats or {}) do seats[seat] = true end

        board.ask = { seats = seats, list = act.seats or {}, yes = {}, ms = act.ms }
    elseif act.runs then
        board.ask, board.runs = nil, act.runs
    elseif act.seat and board.ask then
        board.ask.yes[act.seat] = act.yes == true
    end
end

function APPLY.show(board, act)
    board.shown[act.seat] = act.hand
    board.shown2[act.seat] = act.hand2
    holes(board, act.seat, act.cards, true)

    if board.turn and board.turn.seat == act.seat then board.turn = nil end
end

function APPLY.muck(board, act)
    board.folded[act.seat] = true
    takeCards(board, act.seat)

    if board.turn and board.turn.seat == act.seat then board.turn = nil end
end

function APPLY.win(board, act)
    board.pot = math.max(0, board.pot - act.amount - (act.rake or 0))
    board.rake = (board.rake or 0) + (act.rake or 0)

    for _, w in ipairs(act.seats or {}) do
        seatOf(board, w.seat).stack = w.stack
        board.won[w.seat] = (board.won[w.seat] or 0) + w.amount
    end

    board.winHand = act.hand or board.winHand

    if act.hand then board.winHands[act.row or 1] = act.hand end
end

function APPLY.seed(board, act)
    if act.no == board.no then board.seed = act.seed end
end

function APPLY.done(board, act)
    if act.no == board.no then
        board.over, board.turn = true, nil
    end
end

function APPLY.void(board)
    local keep = {
        seats = board.seats, sng = board.sng, rules = board.rules, buyin = board.buyin, blinds = board.blinds,
        holes = board.holes, game = board.game, felt = board.felt,
    }

    for k in pairs(board) do board[k] = nil end
    for k, v in pairs(B.new()) do board[k] = v end
    for k, v in pairs(keep) do board[k] = v end

    board.void = true
end

local SNG = {}

function SNG.open(sng, act)
    for k in pairs(sng) do sng[k] = nil end

    sng.phase, sng.no, sng.size, sng.buyin, sng.fee, sng.commit = "register", act.tourney, act.size, act.buyin, act.fee, act.commit
    sng.count, sng.entries, sng.level, sng.alive, sng.stack, sng.lottery = 0, {}, 1, 0, act.stack, act.lottery == true
    sng.odds = act.odds or false
end

function SNG.register(sng, act)
    sng.count, sng.size = act.count, act.size
    sng.entries[act.seat] = { seat = act.seat, out = false }
end

function SNG.draw(sng, act)
    sng.phase, sng.mult, sng.pool, sng.revealIn = "draw", act.mult, act.pool, act.ms
end

function SNG.start(sng, act)
    sng.phase, sng.level, sng.blinds, sng.ante = "play", act.level, act.blinds, act.ante
    sng.endsIn, sng.levelMs, sng.pool, sng.prizes = act.endsIn, act.levelMs, act.pool, act.prizes
    sng.bountyPool, sng.alive, sng.stack, sng.revealIn = act.bountyPool, act.entrants, act.stack, nil
end

function SNG.level(sng, act)
    sng.level, sng.blinds, sng.ante, sng.endsIn, sng.levelMs = act.level, act.blinds, act.ante, act.endsIn, act.levelMs
end

function SNG.out(sng, act)
    sng.alive = act.alive

    for _, o in ipairs(act.seats or {}) do
        sng.entries[o.seat] = sng.entries[o.seat] or { seat = o.seat }
        sng.entries[o.seat].out, sng.entries[o.seat].place = true, o.place
    end

    sng.last = { out = act.seats }
end

function SNG.bounty(sng, act)
    sng.last = { bounty = act.amount, seat = act.seat, to = act.to }
    sng.envelopes = act.left

    for _, w in ipairs(act.to or {}) do
        local e = sng.entries[w.seat]

        if e then e.bounty = (e.bounty or 0) + w.amount end
    end
end

function SNG.away(sng, act)
    if sng.entries[act.seat] then sng.entries[act.seat].away = true end
end

function SNG.back(sng, act)
    if sng.entries[act.seat] then sng.entries[act.seat].away = false end
end

function SNG.done(sng, act)
    sng.phase, sng.results, sng.seed, sng.mult, sng.endsIn = "done", act.results, act.seed, act.mult or sng.mult, nil
end

function APPLY.sng(board, act)
    local run = SNG[act.stage]

    if not run then return end

    board.sng = board.sng or { entries = {} }
    board.sng.entries = board.sng.entries or {}
    run(board.sng, act)
end

function B.apply(board, act, mine)
    local run = type(act) == "table" and APPLY[act.what]

    if run then run(board, act, mine) end
end

function B.stamp(board, act, at)
    local sng = board.sng

    if not act then
        if sng then
            sng.endsAt = sng.endsIn and at + sng.endsIn or nil
            sng.revealAt = sng.revealIn and at + sng.revealIn or nil
            sng.revealTotal = sng.revealIn and math.max(1, sng.revealIn) or nil
        end

        if board.ask and board.ask.ms then board.ask.endsAt, board.ask.total = at + board.ask.ms, math.max(1, board.ask.ms) end

        return
    end

    if act.what == "sng" and sng then
        if act.endsIn then sng.endsAt = at + act.endsIn end
        if act.stage == "draw" then sng.revealAt, sng.revealTotal = at + (act.ms or 0), math.max(1, act.ms or 0) end
        if act.stage == "start" or act.stage == "done" or act.stage == "open" then sng.revealAt = nil end
        if act.stage == "done" or act.stage == "open" then sng.endsAt = nil end
        if act.stage == "bounty" then sng.lastAt = at end
    elseif act.what == "twice" and act.ask and board.ask then
        board.ask.endsAt, board.ask.total = at + (act.ms or 0), math.max(1, act.ms or 0)
    end
end

function B.mine(board, mine)
    if not mine or mine.no ~= board.no then return end

    for i = 1, board.holes or 2 do
        local entry = board.cards[holeKey(mine.seat, i)]

        if entry and not entry.up then entry.card = mine.cards[i] end
    end
end

function B.reveal(board, reveal)
    if type(reveal) ~= "table" or reveal.no ~= board.no then return end

    for seat, cards in pairs(reveal.seats or {}) do
        for i = 1, board.holes or 2 do
            local entry = board.cards[holeKey(seat, i)]

            if entry and not entry.up and cards[i] then
                entry.card, entry.up = cards[i], true
                entry.yaw = entry.yaw - 180.0
                entry.z = Spots.cardZ(true, entry.layer)
            end
        end
    end
end

function B.sngOf(snap)
    if type(snap) ~= "table" then return false end

    local sng = {}

    for k, v in pairs(snap) do sng[k] = v end

    sng.entries = {}

    for _, e in ipairs(snap.entries or {}) do sng.entries[e.seat] = e end

    sng.endsIn = snap.endsIn or nil
    sng.revealIn = snap.revealIn or nil

    return sng
end

function B.fromSnap(snap, mine, felt)
    local board = B.new(felt)

    if type(snap) ~= "table" then return board end

    if snap.mine then mine = { seat = snap.mine.seat, cards = snap.mine.cards, no = snap.no } end

    for _, act in ipairs(snap.acts or {}) do B.apply(board, act, mine) end

    local played = board.seats

    board.seats = {}

    for _, s in ipairs(snap.seats or {}) do
        local seat = seatOf(board, s.seat)

        seat.stack, seat.out, seat.wait, seat.post, seat.broke, seat.owes, seat.bank = s.stack, s.out, s.wait, s.post, s.broke, s.owes, s.bank
        seat.allin, seat.name, seat.straddle, seat.away = played[s.seat] and played[s.seat].allin or false, s.name, s.straddle, s.away
    end

    board.turn = snap.turn or nil
    board.buyin, board.blinds = snap.buyin, snap.blinds
    board.over = board.over or snap.over or false
    board.rules = snap.rules or {}
    board.sng = B.sngOf(snap.sng)

    if snap.ask then
        local seats = {}

        for _, seat in ipairs(snap.ask.seats or {}) do seats[seat] = true end

        board.ask = { seats = seats, list = snap.ask.seats or {}, yes = snap.ask.yes or {}, ms = snap.ask.endsIn }
    end

    if snap.game and not snap.no then
        board.holes = snap.game.holes or 2
        board.game = { omaha = snap.game.omaha == true, pot = snap.game.pot == true, short = snap.game.short == true }
    end

    return board
end
