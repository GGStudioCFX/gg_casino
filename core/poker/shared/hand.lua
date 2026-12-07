casino = casino or {}

casino.poker = casino.poker or {}

local PK = casino.poker
local H = {}

PK.hand = H

H.HIGH, H.PAIR, H.TWO_PAIR, H.TRIPS, H.STRAIGHT = 1, 2, 3, 4, 5
H.FLUSH, H.FULL_HOUSE, H.QUADS, H.STRAIGHT_FLUSH = 6, 7, 8, 9

H.NAMES = { "high", "pair", "two_pair", "trips", "straight", "flush", "full_house", "quads", "straight_flush" }

local RANK = { ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7, ["8"] = 8, ["9"] = 9, T = 10, J = 11, Q = 12, K = 13, A = 14 }
local SUIT = { C = 1, D = 2, H = 3, S = 4 }

H.RANK, H.SUIT = RANK, SUIT

local function score(cat, a, b, c, d, e)
    return ((((cat * 16 + (a or 0)) * 16 + (b or 0)) * 16 + (c or 0)) * 16 + (d or 0)) * 16 + (e or 0)
end

H.score = score

local WHEEL = (1 << 14) | (1 << 2) | (1 << 3) | (1 << 4) | (1 << 5)
local SHORT_WHEEL = (1 << 14) | (1 << 6) | (1 << 7) | (1 << 8) | (1 << 9)

local function straightTop(mask, short)
    for top = 14, 6, -1 do
        local need = 0x1F << (top - 4)

        if mask & need == need then return top end
    end

    if short then
        if mask & SHORT_WHEEL == SHORT_WHEEL then return 9 end
    elseif mask & WHEEL == WHEEL then
        return 5
    end

    return 0
end

local SHORT_ORDER = { 1, 2, 3, 4, 5, 7, 6, 8, 9 }

local function scoreAs(short, cat, a, b, c, d, e)
    return score(short and SHORT_ORDER[cat] or cat, a, b, c, d, e)
end

local function topOf(mask, n, skip, out)
    out = out or {}

    local got = 0

    for r = 14, 2, -1 do
        if got >= n then break end

        if mask & (1 << r) ~= 0 and (not skip or skip & (1 << r) == 0) then
            got = got + 1
            out[got] = r
        end
    end

    for i = got + 1, n do out[i] = 0 end

    return out
end

local counts, suitN, suitMask, top = {}, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, {}

function H.rate(ranks, suits, n, short)
    for r = 2, 14 do counts[r] = 0 end
    for s = 1, 4 do suitN[s], suitMask[s] = 0, 0 end

    local mask = 0

    for i = 1, n do
        local r, s = ranks[i], suits[i]

        counts[r] = counts[r] + 1
        suitN[s] = suitN[s] + 1
        suitMask[s] = suitMask[s] | (1 << r)
        mask = mask | (1 << r)
    end

    local flush = nil

    for s = 1, 4 do
        if suitN[s] >= 5 then flush = suitMask[s] end
    end

    if flush then
        local sf = straightTop(flush, short)

        if sf > 0 then return score(H.STRAIGHT_FLUSH, sf), H.STRAIGHT_FLUSH end
    end

    local quad, trip, trip2, pair, pair2 = 0, 0, 0, 0, 0

    for r = 14, 2, -1 do
        local c = counts[r]

        if c == 4 and quad == 0 then
            quad = r
        elseif c == 3 then
            if trip == 0 then trip = r elseif trip2 == 0 then trip2 = r end
        elseif c == 2 then
            if pair == 0 then pair = r elseif pair2 == 0 then pair2 = r end
        end
    end

    if quad > 0 then
        topOf(mask, 1, 1 << quad, top)

        return score(H.QUADS, quad, top[1]), H.QUADS
    end

    if flush and short then
        topOf(flush, 5, nil, top)

        return scoreAs(true, H.FLUSH, top[1], top[2], top[3], top[4], top[5]), H.FLUSH
    end

    if trip > 0 and (trip2 > 0 or pair > 0) then
        return scoreAs(short, H.FULL_HOUSE, trip, math.max(trip2, pair)), H.FULL_HOUSE
    end

    if flush then
        topOf(flush, 5, nil, top)

        return score(H.FLUSH, top[1], top[2], top[3], top[4], top[5]), H.FLUSH
    end

    local st = straightTop(mask, short)

    if st > 0 then return score(H.STRAIGHT, st), H.STRAIGHT end

    if trip > 0 then
        topOf(mask, 2, 1 << trip, top)

        return score(H.TRIPS, trip, top[1], top[2]), H.TRIPS
    end

    if pair > 0 and pair2 > 0 then
        topOf(mask, 1, (1 << pair) | (1 << pair2), top)

        return score(H.TWO_PAIR, pair, pair2, top[1]), H.TWO_PAIR
    end

    if pair > 0 then
        topOf(mask, 3, 1 << pair, top)

        return score(H.PAIR, pair, top[1], top[2], top[3]), H.PAIR
    end

    topOf(mask, 5, nil, top)

    return score(H.HIGH, top[1], top[2], top[3], top[4], top[5]), H.HIGH
end

local ranksOf, suitsOf = {}, {}

local function result(value, cat)
    local ranks = {}

    for i = 5, 1, -1 do ranks[i] = (value >> ((5 - i) * 4)) & 15 end

    return { score = value, cat = cat, name = H.NAMES[cat], ranks = ranks }
end

local function read(cards, rs, ss)
    local n = 0

    for _, card in ipairs(cards or {}) do
        local r, s = type(card) == "string" and RANK[card:sub(1, 1)], type(card) == "string" and SUIT[card:sub(2, 2)]

        if not r or not s or #card ~= 2 then return nil end

        n = n + 1
        rs[n], ss[n] = r, s
    end

    return n
end

function H.eval(cards, short)
    local n = read(cards, ranksOf, suitsOf)

    if not n or n == 0 then return nil end

    return result(H.rate(ranksOf, suitsOf, n, short))
end

function H.best(hole, board, short)
    local all = {}

    for _, card in ipairs(hole or {}) do all[#all + 1] = card end
    for _, card in ipairs(board or {}) do all[#all + 1] = card end

    return H.eval(all, short)
end

local holeR, holeS, boardR, boardS, pickR, pickS = {}, {}, {}, {}, {}, {}

function H.omaha(hole, board, short)
    local nh, nb = read(hole, holeR, holeS), read(board, boardR, boardS)

    if not nh or not nb or nh < 2 then return nil end

    local bestValue, bestCat = nil, nil

    local function try(n)
        local value, cat = H.rate(pickR, pickS, n, short)

        if not bestValue or value > bestValue then bestValue, bestCat = value, cat end
    end

    for i = 1, nh - 1 do
        for j = i + 1, nh do
            pickR[1], pickS[1], pickR[2], pickS[2] = holeR[i], holeS[i], holeR[j], holeS[j]

            if nb < 3 then
                try(2)
            else
                for a = 1, nb - 2 do
                    for b = a + 1, nb - 1 do
                        for c = b + 1, nb do
                            pickR[3], pickS[3] = boardR[a], boardS[a]
                            pickR[4], pickS[4] = boardR[b], boardS[b]
                            pickR[5], pickS[5] = boardR[c], boardS[c]
                            try(5)
                        end
                    end
                end
            end
        end
    end

    return result(bestValue, bestCat)
end

function H.play(game, hole, board)
    if game and game.omaha then return H.omaha(hole, board, game.short) end

    return H.best(hole, board, game and game.short)
end

function H.compare(a, b)
    a = type(a) == "table" and a.score or a
    b = type(b) == "table" and b.score or b

    if a == b then return 0 end

    return a > b and 1 or -1
end

local function one(r) return "poker_rank_" .. r end
local function many(r) return "poker_ranks_" .. r end

function H.words(result)
    if type(result) ~= "table" then return nil end

    local r, cat = result.ranks, result.cat

    if cat == H.STRAIGHT_FLUSH then
        if r[1] == 14 then return { key = "poker_hand_royal", args = {} } end

        return { key = "poker_hand_straight_flush", args = { one(r[1]) } }
    end

    if cat == H.QUADS then return { key = "poker_hand_quads", args = { many(r[1]) } } end
    if cat == H.FULL_HOUSE then return { key = "poker_hand_full_house", args = { many(r[1]), many(r[2]) } } end
    if cat == H.FLUSH then return { key = "poker_hand_flush", args = { one(r[1]) } } end
    if cat == H.STRAIGHT then return { key = "poker_hand_straight", args = { one(r[1]) } } end
    if cat == H.TRIPS then return { key = "poker_hand_trips", args = { many(r[1]) } } end
    if cat == H.TWO_PAIR then return { key = "poker_hand_two_pair", args = { many(r[1]), many(r[2]) } } end
    if cat == H.PAIR then return { key = "poker_hand_pair", args = { many(r[1]) } } end

    return { key = "poker_hand_high", args = { one(r[1]) } }
end
