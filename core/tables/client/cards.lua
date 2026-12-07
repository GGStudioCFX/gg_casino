casino = casino or {}

casino.cardSpots = casino.cardSpots or {}

local Spots = casino.cardSpots

Spots.GEOMETRY = { blackjack = "blackjack", three_card_poker = "three_card_poker", baccarat = "blackjack" }

function Spots.layoutOf(kind)
    return casino.layout and casino.layout[Spots.GEOMETRY[kind] or kind] or nil
end

function Spots.family(kind)
    return casino.cards.variants.family(kind)
end

Spots.FELT = 0.9478

local GAP, STEP = 0.0003, 0.00075

Spots.CARD_W, Spots.CARD_L = 0.0670, 0.0949

local UNDER_UP, UNDER_DOWN = 0.000204, 0.000557

function Spots.cardZ(up, layer)
    return Spots.FELT + GAP + (layer or 0) * STEP + (up and UNDER_UP or UNDER_DOWN)
end

Spots.CHAIRS = {
    { x = -1.109131, y = 0.047684, h = -70.0 },
    { x = -0.448517, y = -0.624573, h = -20.0 },
    { x = 0.450253, y = -0.625888, h = 20.0 },
    { x = 1.109131, y = 0.03299, h = 70.0 },
}

function Spots.axes(seat)
    local h = math.rad(Spots.CHAIRS[seat].h)

    return { x = -math.sin(h), y = math.cos(h) }, { x = math.cos(h), y = math.sin(h) }
end

Spots.BOX = {
    { x = -0.6888, y = 0.1753 },
    { x = -0.2797, y = -0.2220 },
    { x = 0.2795, y = -0.2219 },
    { x = 0.6884, y = 0.1943 },
}

Spots.TRAY = { x = 0.0, y = 0.345 }

Spots.CLEAR = 0.042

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

local EDGE = 0.0355

Spots.CHIP_R = 0.02

function Spots.onFelt(kind, x, y, edge)
    local layout = Spots.layoutOf(kind)

    if not layout then return false end

    for k = 0, 7 do
        local a = k * math.pi / 4

        if not inside(layout.outline, x + math.cos(a) * (edge or EDGE), y + math.sin(a) * (edge or EDGE)) then return false end
    end

    return true
end

function Spots.cardOnFelt(kind, x, y, yaw)
    local layout = Spots.layoutOf(kind)
    local h = math.rad(yaw)
    local fx, fy = -math.sin(h), math.cos(h)
    local rx, ry = math.cos(h), math.sin(h)

    for _, c in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
        local px = x + rx * c[1] * Spots.CARD_W / 2 + fx * c[2] * Spots.CARD_L / 2
        local py = y + ry * c[1] * Spots.CARD_W / 2 + fy * c[2] * Spots.CARD_L / 2

        if not layout or not inside(layout.outline, px, py) then return false end
    end

    return true
end

local function clearOfBank(kind, seat, x, y)
    local layout = Spots.layoutOf(kind)

    for _, spot in ipairs(layout and layout.seats[seat] and layout.seats[seat].bank or {}) do
        if math.sqrt((spot[1] - x) ^ 2 + (spot[2] - y) ^ 2) < Spots.CLEAR then return false end
    end

    return true
end

Spots.KEYS = {
    blackjack        = { "main", "double", "main2", "double2", "main3", "double3", "main4", "double4", "ember", "pairs", "plus3", "buster" },
    three_card_poker = { "ante", "plus", "play", "six" },
    baccarat         = { "player", "banker", "tie", "pairs" },
}

local ON_SPOT = {
    three_card_poker = { ante = 1, plus = 2, play = 3 },
    baccarat         = { player = 1, banker = 2, tie = 3, pairs = 4 },
}

Spots.ON_SPOT = ON_SPOT

local EMBER_LEFT, EMBER_ON = 0.045, 0.03
local SIX_LEFT = 0.08

local function handStep(seat)
    local bets = Spots.layoutOf("blackjack").seats[seat].bets

    return bets[3][1] - bets[1][1], bets[3][2] - bets[1][2]
end

local thirdOf, fourthOf = {}, {}

local function handFits(seat, along)
    local bets = Spots.layoutOf("blackjack").seats[seat].bets
    local dx, dy = handStep(seat)
    local x, y = bets[1][1] + along * dx, bets[1][2] + along * dy
    local cx, cy = Spots.handCard(seat, 1, 1)

    return Spots.onFelt("blackjack", x, y) and clearOfBank("blackjack", seat, x, y) and Spots.cardOnFelt("blackjack", cx + along * dx, cy + along * dy, Spots.CHAIRS[seat].h)
end

function Spots.handAlong(seat, hand)
    if hand < 3 then return hand - 1 end

    if thirdOf[seat] == nil then thirdOf[seat] = handFits(seat, 2) and 2 or -1 end
    if hand == 3 then return thirdOf[seat] end

    if fourthOf[seat] == nil then Spots.fourths() end

    return fourthOf[seat]
end

function Spots.fourths()
    local layout = Spots.layoutOf("blackjack")
    local options = {}

    for seat = 1, 4 do
        local bets = layout.seats[seat].bets
        local dx, dy = handStep(seat)

        if thirdOf[seat] == nil then thirdOf[seat] = handFits(seat, 2) and 2 or -1 end

        options[seat] = {}

        for _, along in ipairs({ 2, 3, -1, -2, -3 }) do
            local ok = along ~= thirdOf[seat]

            for _, key in ipairs({ 1, 2 }) do
                local x, y = bets[key][1] + along * dx, bets[key][2] + along * dy

                ok = ok and Spots.onFelt("blackjack", x, y) and clearOfBank("blackjack", seat, x, y)
            end

            if ok then options[seat][#options[seat] + 1] = along end
        end

        if #options[seat] == 0 then options[seat][1] = thirdOf[seat] == 2 and -1 or 3 end
    end

    local function clear(a, alongA, b, alongB)
        local ba, bb = layout.seats[a].bets, layout.seats[b].bets
        local ax, ay = handStep(a)
        local bx, by = handStep(b)

        for _, i in ipairs({ 1, 2 }) do
            for _, j in ipairs({ 1, 2 }) do
                local dxs, dys = ba[i][1] + alongA * ax - bb[j][1] - alongB * bx, ba[i][2] + alongA * ay - bb[j][2] - alongB * by

                if math.sqrt(dxs * dxs + dys * dys) < 0.05 then return false end
            end
        end

        return true
    end

    local chosen = {}

    local function pick(seat)
        if seat > 4 then return true end

        for _, along in ipairs(options[seat]) do
            local ok = true

            for other = 1, 4 do
                if other ~= seat and not clear(seat, along, other, thirdOf[other]) then ok = false end
                if other < seat and not clear(seat, along, other, chosen[other]) then ok = false end
            end

            if ok then
                chosen[seat] = along

                if pick(seat + 1) then return true end
            end
        end

        return false
    end

    local solved = pick(1)

    for seat = 1, 4 do fourthOf[seat] = solved and chosen[seat] or options[seat][1] end
end

local function inFrom(kind, bets, x, y)
    local tx, ty = bets[1][1] - x, bets[1][2] - y
    local length = math.sqrt(tx * tx + ty * ty)

    if length < 1e-6 then return x, y end

    for step = 0, 25 do
        local f = step * 0.002 / length

        if Spots.onFelt(kind, x + tx * f, y + ty * f, Spots.CHIP_R) then return x + tx * f, y + ty * f end
    end

    return x, y
end

function Spots.printed(kind, key)
    if Spots.family(kind) == "blackjack" then return key == "main" or key == "double" or key == "main2" or key == "double2" end

    return ON_SPOT[kind] ~= nil and ON_SPOT[kind][key] ~= nil
end

function Spots.bet(kind, seat, key)
    local layout = Spots.layoutOf(kind)
    local bets = layout and layout.seats[seat] and layout.seats[seat].bets

    if not bets then return nil end

    local extra = Spots.extra and Spots.extra(kind, seat, key)

    if extra then return extra[1], extra[2] end

    if Spots.family(kind) == "blackjack" then
        if key == "insurance" then key = "double" end

        if key == "ember" then
            local forward, right = Spots.axes(seat)

            return bets[1][1] - right.x * EMBER_LEFT + forward.x * EMBER_ON, bets[1][2] - right.y * EMBER_LEFT + forward.y * EMBER_ON
        end

        local what, hand = key:match("^(%a+)(%d?)$")
        local spot = what == "main" and bets[1] or what == "double" and bets[2] or nil

        if not spot then return nil end

        local along = Spots.handAlong(seat, tonumber(hand) or 1)
        local dx, dy = handStep(seat)

        return spot[1] + dx * along, spot[2] + dy * along
    end

    if kind == "three_card_poker" and key == "six" then
        local _, right = Spots.axes(seat)

        return bets[1][1] - right.x * SIX_LEFT, bets[1][2] - right.y * SIX_LEFT
    end

    local index = ON_SPOT[kind] and ON_SPOT[kind][key]

    if not index then return nil end

    return inFrom(kind, bets, bets[index][1], bets[index][2])
end

Spots.POT = { { 0.0, 0.0 }, { 0.0275, 0.036 }, { -0.0275, 0.036 }, { 0.0275, -0.036 }, { -0.0275, -0.036 } }

local CASH_BOX = { across = 0.088, deep = 0.043, tall = 0.095, gap = 0.01 }
local CASH_KEYS = { "main", "main2", "main3", "main4", "insurance", "player", "banker", "tie" }
local CASH_REACH = { least = -0.10, most = 0.16, back = -0.14, ahead = 0.04, step = 0.01 }

local cashOf = {}

local function rectOf(x, y, forward, right, across, deep)
    return { x = x, y = y, f = forward, r = right, a = across, d = deep }
end

local function reachAlong(s, ax, ay)
    return math.abs(s.r.x * ax + s.r.y * ay) * s.a + math.abs(s.f.x * ax + s.f.y * ay) * s.d
end

local function nearer(p, q, gap)
    for _, axis in ipairs({ p.r, p.f, q.r, q.f }) do
        if math.abs((q.x - p.x) * axis.x + (q.y - p.y) * axis.y) >= reachAlong(p, axis.x, axis.y) + reachAlong(q, axis.x, axis.y) + gap then
            return false
        end
    end

    return true
end

local function slab(o, d, lo, hi, t0, t1)
    if math.abs(d) < 1e-9 then
        if o < lo or o > hi then return nil end

        return t0, t1
    end

    local a, b = (lo - o) / d, (hi - o) / d

    if a > b then a, b = b, a end

    t0, t1 = math.max(t0, a), math.min(t1, b)

    if t0 > t1 then return nil end

    return t0, t1
end

local function hides(eye, pu, pv, box)
    local t0, t1 = slab(eye[1], pu - eye[1], box[1], box[2], 0.0, 1.0)

    if t0 then t0, t1 = slab(eye[2], pv - eye[2], box[3], box[4], t0, t1) end
    if t0 then t0 = slab(eye[3], -eye[3], 0.0, box[5], t0, t1) end

    return t0 ~= nil
end

function Spots.cashKeepClear(kind, seat, hands)
    local forward, right = Spots.axes(seat)
    local Deck = casino.seatDeck
    local out = {}

    local function card(x, y)
        out[#out + 1] = rectOf(x, y, forward, right, Spots.CARD_W / 2, Spots.CARD_L / 2)
    end

    if Spots.family(kind) == "blackjack" then
        for hand = 1, hands or 2 do
            for slot = 1, 3 do card(Spots.handCard(seat, hand, slot)) end
        end
    elseif kind == "baccarat" then
        card(Spots.squeezeAt(seat))
    end

    local screen = Deck and Deck.SPOTS and Deck.SPOTS[kind] and Deck.SPOTS[kind][seat]

    if screen then out[#out + 1] = rectOf(screen[1], screen[2], forward, right, Deck.SIZE[1] / 2, Deck.SIZE[2] / 2) end

    return out
end

local CASH_PASSES = {
    { turn = 0.0, across = CASH_BOX.across, deep = CASH_BOX.deep, see = true },
    { turn = 90.0, across = CASH_BOX.deep, deep = CASH_BOX.across, see = true },
    { turn = 0.0, across = CASH_BOX.across, deep = CASH_BOX.deep, see = false },
}

local function cashSpots(kind, seat, present)
    local keys, hands = {}, 1

    for _, key in ipairs(CASH_KEYS) do
        if present[key] then
            keys[#keys + 1] = key
            hands = math.max(hands, tonumber(key:match("^main(%d)$") or 1))
        end
    end

    local id = kind .. ":" .. seat .. ":" .. table.concat(keys, ",")

    if cashOf[id] then return cashOf[id] end

    local layout, chair = Spots.layoutOf(kind), Spots.CHAIRS[seat]

    if not layout or not chair or not casino.seatDeck then return {} end

    local forward, right = Spots.axes(seat)
    local view = Spots.seatView(kind, seat, { (Spots.KEYS[kind] or {})[1] }, false)
    local spots, taken, solid, points = {}, {}, {}, {}
    local eye = nil

    local function toSeat(x, y)
        local dx, dy = x - chair.x, y - chair.y

        return dx * right.x + dy * right.y, dx * forward.x + dy * forward.y
    end

    for other in ipairs(Spots.CHAIRS) do
        for _, r in ipairs(Spots.cashKeepClear(kind, other, other == seat and hands or 2)) do
            solid[#solid + 1] = r

            if other == seat then
                for i = 0, 8 do
                    for j = 0, 8 do
                        local a, d = (i / 4 - 1) * (r.a - 0.001), (j / 4 - 1) * (r.d - 0.001)
                        local u, v = toSeat(r.x + r.r.x * a + r.f.x * d, r.y + r.r.y * a + r.f.y * d)

                        points[#points + 1] = { u, v }
                    end
                end
            end
        end
    end

    if view then
        local u, v = toSeat(view.eye.x, view.eye.y)

        eye = { u, v, view.eye.z - layout.felt }
    end

    local tries = {}

    for du = CASH_REACH.least, CASH_REACH.most + 1e-6, CASH_REACH.step do
        for dv = CASH_REACH.back, CASH_REACH.ahead + 1e-6, CASH_REACH.step do
            tries[#tries + 1] = { du, dv, du * du + dv * dv }
        end
    end

    table.sort(tries, function(p, q) return p[3] < q[3] end)
    local function fits(x, y, pass)
        local me = rectOf(x, y, forward, right, pass.across, pass.deep)

        for _, other in ipairs(taken) do
            if nearer(me, other, CASH_BOX.gap) then return nil end
        end

        for _, other in ipairs(solid) do
            if nearer(me, other, 0.0) then return nil end
        end

        for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
            if not inside(layout.outline, x + right.x * c[1] * me.a + forward.x * c[2] * me.d, y + right.y * c[1] * me.a + forward.y * c[2] * me.d) then return nil end
        end

        if pass.see and eye then
            local u, v = toSeat(x, y)
            local box = { u - me.a, u + me.a, v - me.d, v + me.d, CASH_BOX.tall }

            for _, p in ipairs(points) do
                if hides(eye, p[1], p[2], box) then return nil end
            end
        end

        return me
    end

    for _, key in ipairs(keys) do
        local px, py = Spots.pot(kind, seat, key)
        local found, turn = nil, 0.0

        for _, pass in ipairs(px and CASH_PASSES or {}) do
            for _, try in ipairs(tries) do
                found = fits(px + right.x * try[1] + forward.x * try[2], py + right.y * try[1] + forward.y * try[2], pass)

                if found then break end
            end

            if found then
                turn = pass.turn
                break
            end
        end

        if found then
            taken[#taken + 1] = found
            spots[key] = { found.x, found.y, turn }
        end
    end

    cashOf[id] = spots

    return spots
end

function Spots.cashAt(kind, seat, key, present)
    local with = { [key] = true }

    for k in pairs(present or {}) do with[k] = true end

    local at = cashSpots(kind, seat, with)[key]

    if at then return at[1], at[2], at[3] end

    return nil
end

function Spots.pot(kind, seat, key, cash)
    if cash then
        local cx, cy, turn = Spots.cashAt(kind, seat, key, cash)

        if cx then return cx, cy, nil, turn end
    end

    local x, y = Spots.bet(kind, seat, key)

    if not x or kind ~= "blackjack" or not key:match("^main%d?$") then return x, y, nil end

    local first = Spots.layoutOf(kind).seats[seat].bets[1]
    local box = Spots.BOX[seat]

    return x + box.x - first[1], y + box.y - first[2], Spots.POT
end

local VIEW_BACK = 0.20
local VIEW_UP = 0.52
local VIEW_CLEAR = 0.25

local VIEW_FOV = { least = 40.0, most = 50.0, fill = 0.88, aspect = 16 / 9 }

function Spots.worked(kind, seat, keys, wide)
    local layout, Deck, chair = Spots.layoutOf(kind), casino.seatDeck, Spots.CHAIRS[seat]
    local screens = Deck and ((wide and Deck.WIDE[kind]) or Deck.SPOTS[kind])
    local screen = screens and screens[seat]
    local stacks = layout and layout.stacks and layout.stacks[seat]

    if not chair or not screen or not stacks then return nil end

    local forward, right = Spots.axes(seat)
    local out = {}

    local function add(x, y, what)
        local dx, dy = x - chair.x, y - chair.y

        out[#out + 1] = { dx * right.x + dy * right.y, dx * forward.x + dy * forward.y, what }
    end

    local hw, hd = Deck.SIZE[1] / 2, Deck.SIZE[2] / 2

    for _, c in ipairs({ { -1, 1 }, { 1, 1 }, { 1, -1 }, { -1, -1 } }) do
        add(screen[1] + right.x * c[1] * hw + forward.x * c[2] * hd, screen[2] + right.y * c[1] * hw + forward.y * c[2] * hd, "screen")
    end

    for _, at in ipairs(stacks) do
        add(at[1] - right.x * Spots.CHIP_R, at[2] - right.y * Spots.CHIP_R, "stack")
        add(at[1] + right.x * Spots.CHIP_R, at[2] + right.y * Spots.CHIP_R, "stack")
    end

    for _, key in ipairs(keys or {}) do
        local x, y = Spots.bet(kind, seat, key)

        if x then add(x, y, key) end
    end

    return out
end

function Spots.turnsOf(points, u, v)
    local left, right = math.huge, -math.huge

    for _, p in ipairs(points) do
        local turn = math.deg(math.atan(p[1] - u, p[2] - v))

        left, right = math.min(left, turn), math.max(right, turn)
    end

    return left, right
end

function Spots.seatView(kind, seat, keys, wide)
    local points = Spots.worked(kind, seat, keys, wide)
    local layout = Spots.layoutOf(kind)

    if not points or #points == 0 then return nil end

    local near, far, low, high = math.huge, -math.huge, math.huge, -math.huge

    for _, p in ipairs(points) do
        near, far = math.min(near, p[2]), math.max(far, p[2])
        low, high = math.min(low, p[1]), math.max(high, p[1])
    end

    local v = math.max(near - VIEW_BACK, VIEW_CLEAR - (layout.sit and layout.sit.back or 0.0))

    low, high = low - 1.0, high + 1.0

    for _ = 1, 40 do
        local mid = (low + high) * 0.5
        local left, right = Spots.turnsOf(points, mid, v)

        if left + right > 0.0 then low = mid else high = mid end
    end

    local u = (low + high) * 0.5
    local left, right = Spots.turnsOf(points, u, v)
    local chair, forward, side = Spots.CHAIRS[seat], Spots.axes(seat)
    local mid = (near + far) * 0.5

    local function at(across, ahead, z)
        return { x = chair.x + side.x * across + forward.x * ahead, y = chair.y + side.y * across + forward.y * ahead, z = z }
    end

    local length = math.sqrt((mid - v) ^ 2 + VIEW_UP ^ 2)
    local fy, fz = (mid - v) / length, -VIEW_UP / length
    local need = 0.0

    for _, p in ipairs(points) do
        local dx, dy, dz = p[1] - u, p[2] - v, (p[3] == "stack" and 0.03 or 0.0) - VIEW_UP
        local depth = dy * fy + dz * fz

        if depth <= 0.0 then need = math.huge break end

        need = math.max(need, math.abs(dx) / (depth * VIEW_FOV.aspect * VIEW_FOV.fill), math.abs(dy * -fz + dz * fy) / (depth * VIEW_FOV.fill))
    end

    local fov = math.max(VIEW_FOV.least, math.min(VIEW_FOV.most, math.deg(2.0 * math.atan(need))))

    return { eye = at(u, v, layout.felt + VIEW_UP), aim = at(u, mid, layout.felt), left = left, right = right, fov = fov }
end

local PAID_BESIDE = 0.045
local SIDES = { { 0, -1 }, { 1, 0 }, { -1, 0 }, { 0.71, -0.71 }, { -0.71, -0.71 }, { 0.71, 0.71 }, { -0.71, 0.71 }, { 0, 1 } }

local paidOf = {}

local function clearOfSpots(kind, seat, key, x, y)
    for _, other in ipairs(Spots.KEYS[kind] or {}) do
        if other ~= key then
            local ox, oy = Spots.bet(kind, seat, other)

            if ox and math.sqrt((ox - x) ^ 2 + (oy - y) ^ 2) < Spots.CLEAR then return false end
        end
    end

    return true
end

function Spots.paidAt(kind, seat, key)
    local id = ("%s:%d:%s"):format(kind, seat, key)

    if paidOf[id] then return paidOf[id][1], paidOf[id][2] end

    local bx, by = Spots.bet(kind, seat, key)

    if not bx then return nil end

    local forward, right = Spots.axes(seat)
    local first = nil

    for _, side in ipairs(SIDES) do
        local x = bx + (right.x * side[1] + forward.x * side[2]) * PAID_BESIDE
        local y = by + (right.y * side[1] + forward.y * side[2]) * PAID_BESIDE

        if Spots.onFelt(kind, x, y, Spots.CHIP_R) then
            first = first or { x, y }

            if clearOfBank(kind, seat, x, y) and clearOfSpots(kind, seat, key, x, y) then
                paidOf[id] = { x, y }

                return x, y
            end
        end
    end

    paidOf[id] = first or { bx, by }

    return paidOf[id][1], paidOf[id][2]
end

function Spots.betAt(kind, seat, x, y, reach, open)
    local best, bestD = nil, reach or 0.045

    for _, key in ipairs(Spots.KEYS[kind] or {}) do
        if not open or open[key] then
            local bx, by = Spots.bet(kind, seat, key)
            local d = bx and math.sqrt((bx - x) ^ 2 + (by - y) ^ 2)

            if d and d <= bestD then best, bestD = key, d end
        end
    end

    return best
end

local CARD_ON = 0.1226
local NEXT_ON, NEXT_LEFT = 0.024, 0.006

function Spots.handCard(seat, hand, slot)
    local forward, right = Spots.axes(seat)
    local box = Spots.BOX[seat]
    local dx, dy = 0.0, 0.0

    if hand > 1 then
        local sx, sy = handStep(seat)
        local along = Spots.handAlong(seat, hand)

        dx, dy = sx * along, sy * along
    end

    local k = slot - 1
    local x = box.x + forward.x * (CARD_ON + k * NEXT_ON) - right.x * k * NEXT_LEFT + dx
    local y = box.y + forward.y * (CARD_ON + k * NEXT_ON) - right.y * k * NEXT_LEFT + dy

    return x, y, Spots.CHAIRS[seat].h, k
end

local DEALER_UP, DEALER_HOLE, DEALER_Y, DEALER_STEP = -0.044, 0.036, 0.21, 0.04

function Spots.dealerCard(slot, up)
    if slot == 2 then return DEALER_HOLE, DEALER_Y, up == false and 180.0 or 0.0, 0 end

    local k = slot == 1 and 0 or slot - 2

    return DEALER_UP - k * DEALER_STEP, DEALER_Y, 0.0, k
end

local BACCARAT = { player = -0.16, banker = 0.16 }
local PAIR_GAP, THIRD_Y, HAND_Y = 0.074, 0.13, 0.22

function Spots.baccaratCard(side, slot)
    local mid = BACCARAT[side]

    if slot == 3 then return mid, THIRD_Y, 90.0, 0 end

    return mid + (slot == 1 and -0.5 or 0.5) * PAIR_GAP, HAND_Y, 0.0, 0
end

local SQUEEZE_ON = 0.12

function Spots.squeezeAt(seat)
    local forward = Spots.axes(seat)
    local box = Spots.BOX[seat]

    return box.x + forward.x * SQUEEZE_ON, box.y + forward.y * SQUEEZE_ON, Spots.CHAIRS[seat].h, 0
end

local POKER = {
    deal = {
        p01  = { { 0.6689, 0.1321, 0.9552, -138.0 }, { 0.6983, 0.1673, 0.9523, -110.0 }, { 0.7001, 0.2086, 0.9518, -93.3 } },
        p02  = { { 0.2433, -0.2249, 0.9552, 172.0 }, { 0.2896, -0.2244, 0.9520, -160.0 }, { 0.3218, -0.1997, 0.9516, -143.3 } },
        p03  = { { -0.3494, -0.1843, 0.9552, 132.0 }, { -0.3135, -0.2138, 0.9520, 160.0 }, { -0.2730, -0.2156, 0.9516, 176.7 } },
        p04  = { { -0.7082, 0.2547, 0.9552, 82.0 }, { -0.7081, 0.2088, 0.9523, 110.0 }, { -0.6830, 0.1761, 0.9516, 126.7 } },
        self = { { -0.1372, 0.1360, 0.9518, -20.2 }, { 0.0031, 0.1130, 0.9504, 0.4 }, { 0.1434, 0.1401, 0.9493, 23.1 } },
    },
    reveal = {
        p01  = { { 0.6193, 0.2949, 0.9521, 77.0 }, { 0.5793, 0.3546, 0.9507, 71.4 }, { 0.5458, 0.4139, 0.9491, 66.8 } },
        p02  = { { 0.3362, -0.0831, 0.9519, 27.1 }, { 0.3559, -0.0138, 0.9510, 21.4 }, { 0.3793, 0.0505, 0.9492, 16.8 } },
        p03  = { { -0.1865, -0.1351, 0.9519, -13.0 }, { -0.1275, -0.0952, 0.9509, -18.6 }, { -0.0678, -0.0612, 0.9490, -23.2 } },
        p04  = { { -0.5643, 0.1622, 0.9520, -63.1 }, { -0.4965, 0.1419, 0.9507, -68.6 }, { -0.4327, 0.1187, 0.9492, -73.2 } },
        self = { { -0.1357, 0.1357, 0.9521, -20.1 }, { 0.0032, 0.1131, 0.9505, 0.4 }, { 0.1430, 0.1401, 0.9494, 23.1 } },
    },
}

Spots.LETTERS = { "a", "b", "c" }

function Spots.letterOf(stage, who, i)
    if stage ~= "deal" and who ~= "self" then return 4 - i end

    return i
end

function Spots.poker(stage, who, i)
    local letter = Spots.letterOf(stage, who, i)
    local row = POKER[stage][who][letter]
    local up = stage == "reveal"

    local layer = 3 - letter
    local z = Spots.cardZ(up, layer)

    return { x = row[1], y = row[2], z = z, yaw = up and row[4] or row[4] + 180.0, up = up, layer = layer, trim = z - row[3] }
end

local function turned(v, a, c, s)
    local d = a.x * v.x + a.y * v.y + a.z * v.z
    local cx, cy, cz = a.y * v.z - a.z * v.y, a.z * v.x - a.x * v.z, a.x * v.y - a.y * v.x

    return {
        x = v.x * c + cx * s + a.x * d * (1 - c),
        y = v.y * c + cy * s + a.y * d * (1 - c),
        z = v.z * c + cz * s + a.z * d * (1 - c),
    }
end

function Spots.tilt(px, py, dx, dy, angle)
    local length = math.sqrt(dx * dx + dy * dy)
    local a = { x = dy / length, y = -dx / length, z = 0.0 }
    local r = math.rad(angle)
    local c, s = math.cos(r), math.sin(r)
    local back = turned({ x = -px, y = -py, z = 0.0 }, a, c, s)

    return {
        middle = { x = px + back.x, y = py + back.y, z = back.z },
        y = turned({ x = 0.0, y = 1.0, z = 0.0 }, a, c, s),
        z = turned({ x = 0.0, y = 0.0, z = -1.0 }, a, c, s),
    }
end

function Spots.tiltToward(dx, dy, angle)
    local length = math.sqrt(dx * dx + dy * dy)
    local ux, uy = dx / length, dy / length
    local reach = math.abs(ux) * Spots.CARD_W / 2 + math.abs(uy) * Spots.CARD_L / 2

    return Spots.tilt(-ux * reach, -uy * reach, ux, uy, angle)
end

Spots.PEEL_MAX = 70.0

local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }

function Spots.corner(corner)
    local c = CORNERS[corner]

    return c[1] * Spots.CARD_W / 2, c[2] * Spots.CARD_L / 2
end

function Spots.peel(corner, lift)
    local kx, ky = Spots.corner(corner)
    local ox, oy = Spots.corner((corner + 1) % 4 + 1)

    return Spots.tilt(ox, oy, kx - ox, ky - oy, math.max(0.0, math.min(1.0, lift)) * Spots.PEEL_MAX)
end

function Spots.handKey(what, hand)
    return hand > 1 and what .. hand or what
end

local function cardKey(seat, hand, slot)
    if seat == 0 then return "d:" .. slot end

    return hand and ("s%d:%d:%d"):format(seat, hand, slot) or ("s%d:%d"):format(seat, slot)
end

Spots.cardKey = cardKey

local function lay(board, key, card, up, x, y, yaw, z, layer, extra)
    local entry = { key = key, card = card, up = up, x = x, y = y, yaw = yaw, z = z, layer = layer }

    for name, value in pairs(extra) do entry[name] = value end

    board.cards[key] = entry

    return entry
end

local function flat(board, key, card, up, x, y, yaw, layer, extra)
    return lay(board, key, card, up, x, y, yaw, Spots.cardZ(up, layer), layer, extra)
end

local function chipsOf(board, seat)
    board.chips[seat] = board.chips[seat] or {}

    return board.chips[seat]
end

local function addChips(board, seat, spot, amount)
    local spots = chipsOf(board, seat)
    local entry = spots[spot] or { amount = 0, profit = 0 }

    entry.amount = entry.amount + (tonumber(amount) or 0)
    spots[spot] = entry
end

local function settleChips(board, seat, spot, stake, back)
    local entry = chipsOf(board, seat)[spot]

    if not entry then return end

    back = tonumber(back) or 0

    if back <= 0 then
        entry.lost = true
    elseif back < stake then
        entry.amount = back
    else
        entry.profit = entry.profit + (back - stake)
    end
end

local function waitForDealer(board, seat, spot)
    local entry = chipsOf(board, seat)[spot]

    if entry and entry.lost then entry.waits = true end
end

local function profitChips(board, seat, spot, back)
    local entry = chipsOf(board, seat)[spot]

    if entry then entry.profit = entry.profit + (tonumber(back) or 0) end
end

local function collect(board, seat)
    for key, entry in pairs(board.cards) do
        if entry.seat == seat then board.cards[key] = nil end
    end
end

local function whoOf(seat)
    return seat == 0 and "self" or "p" .. casino.cards.player(seat)
end

local APPLY = { blackjack = {}, three_card_poker = {}, baccarat = {} }

Spots.APPLY = APPLY
Spots.kit = { flat = flat, addChips = addChips, settleChips = settleChips, chipsOf = chipsOf, whoOf = whoOf, waitForDealer = waitForDealer }

function APPLY.blackjack.card(board, act)
    local up = act.card ~= "XX"

    if act.seat == 0 then
        local x, y, yaw, layer = Spots.dealerCard(act.slot, up)

        flat(board, cardKey(0, nil, act.slot), act.card, up, x, y, yaw, layer, { seat = 0, slot = act.slot })
    else
        local x, y, yaw, layer = Spots.handCard(act.seat, act.hand, act.slot)

        flat(board, cardKey(act.seat, act.hand, act.slot), act.card, up, x, y, yaw, layer, { seat = act.seat, hand = act.hand, slot = act.slot })
    end
end

function APPLY.blackjack.reveal(board, act)
    local x, y, yaw, layer = Spots.dealerCard(act.slot, true)

    flat(board, cardKey(0, nil, act.slot), act.card, true, x, y, yaw, layer, { seat = 0, slot = act.slot })
end

function APPLY.blackjack.side(board, act)
    settleChips(board, act.seat, act.spot, act.stake, act.back)
    waitForDealer(board, act.seat, act.spot)
end

function APPLY.blackjack.envy(board, act)
    profitChips(board, act.seat, "ember", act.back)
end

function APPLY.blackjack.insurance(board, act)
    addChips(board, act.seat, "insurance", act.amount)
end

function APPLY.blackjack.double(board, act)
    addChips(board, act.seat, Spots.handKey("double", act.hand), act.amount)
end

function APPLY.blackjack.split(board, act)
    local key = cardKey(act.seat, act.hand, 2)
    local moved = board.cards[key]

    board.cards[key] = nil

    if moved then
        local x, y, yaw, layer = Spots.handCard(act.seat, act.into, 1)

        flat(board, cardKey(act.seat, act.into, 1), moved.card, true, x, y, yaw, layer, { seat = act.seat, hand = act.into, slot = 1 })
    end

    addChips(board, act.seat, Spots.handKey("main", act.into), act.amount)
end

function APPLY.blackjack.result(board, act)
    for h, hand in pairs(act.hands or {}) do
        h = tonumber(h)

        local main, double = Spots.handKey("main", h), Spots.handKey("double", h)

        if (tonumber(hand.back) or 0) <= 0 then
            settleChips(board, act.seat, main, 1, 0)
            settleChips(board, act.seat, double, 1, 0)
            waitForDealer(board, act.seat, main)
            waitForDealer(board, act.seat, double)
        else
            settleChips(board, act.seat, main, hand.stake, hand.back)
        end
    end
end

function APPLY.three_card_poker.deal(board, act, mine)
    local own = mine and mine.seat == act.seat and type(mine.cards) == "table" and mine.cards or nil

    for i = 1, 3 do
        local at = Spots.poker("deal", whoOf(act.seat), i)

        lay(board, cardKey(act.seat, nil, i), own and own[i] or "XX", false, at.x, at.y, at.yaw, at.z, at.layer, { seat = act.seat, slot = i, trim = at.trim })
    end
end

function APPLY.three_card_poker.play(board, act)
    addChips(board, act.seat, "play", act.amount)
end

function APPLY.three_card_poker.fold(board, act)
    board.folded[act.seat] = true
end

function APPLY.three_card_poker.reveal(board, act)
    for i = 1, 3 do
        local at = Spots.poker("reveal", whoOf(act.seat), i)

        lay(board, cardKey(act.seat, nil, i), act.cards[i], true, at.x, at.y, at.yaw, at.z, at.layer, { seat = act.seat, slot = i, trim = at.trim })
    end
end

function APPLY.three_card_poker.result(board, act)
    for spot, bet in pairs(act.spots or {}) do settleChips(board, act.seat, spot, bet.stake, bet.back) end
end

function APPLY.three_card_poker.envy(board, act)
    profitChips(board, act.seat, "six", act.back)
end

function APPLY.baccarat.card(board, act)
    local x, y, yaw, layer = Spots.baccaratCard(act.side, act.slot)

    flat(board, act.side .. ":" .. act.slot, act.card, act.card ~= "XX", x, y, yaw, layer, { seat = 0, side = act.side, slot = act.slot })
end

function APPLY.baccarat.squeeze(board, act, mine)
    local x, y, yaw, layer = Spots.squeezeAt(act.seat)
    local card = mine and mine.side == act.side and mine.card or "XX"

    flat(board, act.side .. ":2", card, false, x, y, yaw, layer, { seat = 0, side = act.side, slot = 2, squeezer = act.seat })
    board.squeeze = { side = act.side, seat = act.seat }
end

function APPLY.baccarat.flip(board, act)
    local x, y, yaw, layer = Spots.baccaratCard(act.side, 2)

    flat(board, act.side .. ":2", act.card, true, x, y, yaw, layer, { seat = 0, side = act.side, slot = 2 })
    board.squeeze = nil
end

function APPLY.baccarat.result(board, act)
    for spot, bet in pairs(act.spots or {}) do
        settleChips(board, act.seat, spot, bet.stake, bet.back)
        waitForDealer(board, act.seat, spot)
    end
end

for _, game in pairs(APPLY) do
    game.collect = function(board, act) collect(board, act.seat) end
    game.paid = function(board) board.paid = true end
end

function Spots.apply(board, act, mine)
    local run = type(act) == "table" and APPLY[board.kind] and APPLY[board.kind][act.what]

    if run then run(board, act, mine) end

    if run and act.what == "result" and act.seat and board.settled then board.settled[act.seat] = true end

    if run and act.what == "result" and act.seat and tonumber(act.change) then
        board.change = board.change or {}
        board.change[act.seat] = tonumber(act.change)
    end
end

function Spots.boardOf(kind, bets, acts, mine)
    local board = { kind = kind, cards = {}, chips = {}, folded = {}, settled = {} }

    for seat, spots in pairs(bets or {}) do
        for spot, amount in pairs(spots) do addChips(board, tonumber(seat), spot, amount) end
    end

    for _, act in ipairs(acts or {}) do Spots.apply(board, act, mine) end

    return board
end

function Spots.betsDown(board, seat, spots)
    board.chips[seat] = nil

    for spot, amount in pairs(spots or {}) do addChips(board, seat, spot, amount) end
end

function Spots.know(board, mine)
    if type(mine) ~= "table" then return end

    if mine.seat and type(mine.cards) == "table" then
        for i = 1, #mine.cards do
            local entry = board.cards[cardKey(mine.seat, nil, i)]

            if entry and not entry.up then entry.card = mine.cards[i] end
        end
    elseif mine.side then
        local entry = board.cards[mine.side .. ":2"]

        if entry and not entry.up then entry.card = mine.card end
    end
end
