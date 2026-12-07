casino = casino or {}

local P = casino.phone
local A = P.accounts
local R = P.rounds

local FD = {}
P.feed = FD

local RING = 50
local TOP = 10
local FLUSH_MS = 1000
local LEASE_MS = 40000

FD.LUCKY = 10

local rings = { all = {}, high = {}, lucky = {} }
local top = { day = nil, pay = {}, x = {} }
local subs = {}
local pending = {}
local flushing = false
local topMoved = false
local count = 0

local function today()
    return os.date("%Y-%m-%d")
end

local function rollDay()
    local day = today()

    if top.day == day then return end

    top.day, top.pay, top.x = day, {}, {}
end

local function push(list, row)
    table.insert(list, 1, row)

    while #list > RING do table.remove(list) end
end

local function rank(list, row, better)
    local at = #list + 1

    for index, other in ipairs(list) do
        if better(row, other) then
            at = index

            break
        end
    end

    if at > TOP then return false end

    table.insert(list, at, row)

    while #list > TOP do table.remove(list) end

    return true
end

local function byPay(a, b)
    if a.out.pay ~= b.out.pay then return a.out.pay > b.out.pay end

    return a.out.n < b.out.n
end

local function byX(a, b)
    if a.out.x ~= b.out.x then return a.out.x > b.out.x end

    return byPay(a, b)
end

local function outs(list)
    local out = {}

    for index, row in ipairs(list) do out[index] = row.out end

    return out
end

local function topView()
    rollDay()

    return { day = top.day, pay = outs(top.pay), x = outs(top.x) }
end

local function looking()
    local now = GetGameTimer()

    for source, sub in pairs(subs) do
        if now - sub.at > LEASE_MS then subs[source] = nil end
    end

    return next(subs) ~= nil
end

local function flush()
    flushing = false

    local lot = pending

    pending = {}

    if #lot == 0 or not looking() then
        topMoved = false

        return
    end

    local rows = {}

    for index = #lot, 1, -1 do rows[#rows + 1] = lot[index].out end

    local board = topMoved and topView() or nil

    topMoved = false

    for source, sub in pairs(subs) do
        local mine

        for _, row in ipairs(lot) do
            if row.who == sub.who or (row.vsWho and row.vsWho == sub.who) then
                mine = mine or {}
                mine[#mine + 1] = row.out.n
            end
        end

        P.push(source, "feed_rows", { rows = rows, top = board, mine = mine })
    end
end

function FD.add(entry)
    rollDay()

    count = count + 1

    local name = entry.name

    if not entry.named and not entry.house then name = A.publicName(entry.who) end

    local row = {
        who = entry.who, vsWho = entry.vsWho,
        out = {
            n = count, game = entry.game, name = name, house = entry.house or nil, vs = entry.vs,
            vsHouse = entry.vsHouse or nil, players = entry.players, at = os.time(), bet = entry.bet, x = entry.x,
            pay = entry.pay,
        },
    }

    row.out.high = entry.bet >= P.highRoller() or nil
    row.out.lucky = (entry.pay > 0 and entry.x >= FD.LUCKY) or nil

    push(rings.all, row)

    if row.out.high then push(rings.high, row) end
    if row.out.lucky then push(rings.lucky, row) end

    if entry.pay > entry.bet then
        local moved = rank(top.pay, row, byPay)

        moved = rank(top.x, row, byX) or moved
        topMoved = topMoved or moved
    end

    if not looking() then return row.out end

    pending[#pending + 1] = row

    while #pending > RING do table.remove(pending, 1) end

    if not flushing then
        flushing = true

        SetTimeout(FLUSH_MS, flush)
    end

    return row.out
end

function P.played(identifier, game, stake, payout, x)
    A.record(identifier, stake, payout)
    FD.add({ who = identifier, game = game, bet = stake, pay = payout, x = x })
end

function FD.rename(identifier, name)
    local function fix(list)
        for _, row in ipairs(list) do
            if row.who == identifier and not row.out.house then row.out.name = name end
            if row.vsWho == identifier then row.out.vs = name end
        end
    end

    fix(rings.all)
    fix(rings.high)
    fix(rings.lucky)
    fix(top.pay)
    fix(top.x)
end

function FD.view(identifier)
    local mine = {}

    for index, row in ipairs(R.history(identifier)) do
        mine[index] = { id = row.id, game = row.game, bet = row.stake, x = row.x, pay = row.payout, at = row.at }
    end

    return {
        all = outs(rings.all), high = outs(rings.high), lucky = outs(rings.lucky), top = topView(), mine = mine,
        highLine = P.highRoller(), luckyLine = FD.LUCKY, lease = 15000,
    }
end

P.on("feed_open", "feed", function(source)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    subs[source] = { at = GetGameTimer(), who = identifier }

    local view = FD.view(identifier)

    view.ok = true

    return view
end)

P.on("feed_close", "feed", function(source)
    subs[source] = nil

    return { ok = true }
end)

function FD.dropped(source)
    subs[source] = nil
end

function FD.watchers()
    local total = 0

    for _ in pairs(subs) do total = total + 1 end

    return total
end
