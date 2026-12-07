casino = casino or {}

local O = casino.owners
local L = {}

O.ledger = L

local HOUR = 3600
local KEEP_DAYS = 31
local PRUNE_DAYS = 90
local FLUSH_MS = 30000
local CHUNK = 200
local WINS_KEPT = 10
local WINS_PER_HOUSE = 20

L.BIG = { times = 25, least = 250, any = 5000 }

local hours = {}
local life = {}
local houseOf = {}
local placesOf = {}
local dirty = {}
local wins = {}
local houseWins = {}
local loaded = false

local function hourNow()
    return os.time() // HOUR
end

local function cell(list, key)
    local row = list[key]

    if not row then
        row = { i = 0, o = 0, n = 0, u = 0 }
        list[key] = row
    end

    return row
end

local function own(placeId, house)
    houseOf[placeId] = house
    placesOf[house] = placesOf[house] or {}
    placesOf[house][placeId] = true
end

local function owe(placeId, hour, house, i, o, n, u)
    local key = placeId .. ":" .. hour
    local row = dirty[key]

    if not row then
        row = { place = placeId, hour = hour, house = house, i = 0, o = 0, n = 0, u = 0 }
        dirty[key] = row
    end

    row.i, row.o, row.n, row.u = row.i + i, row.o + o, row.n + n, row.u + (u or 0)
end

local UPSERT_HEAD = "INSERT INTO gg_studio_casino_ledger (place, hour, house, coin_in, coin_out, bets, upkeep) VALUES "
local UPSERT_TAIL = " ON DUPLICATE KEY UPDATE coin_in = coin_in + VALUES(coin_in), coin_out = coin_out + VALUES(coin_out), bets = bets + VALUES(bets), upkeep = upkeep + VALUES(upkeep), house = VALUES(house)"

local function statement(rows, from, to)
    local marks, args = {}, {}

    for index = from, to do
        local row = rows[index]

        marks[#marks + 1] = "(?, ?, ?, ?, ?, ?, ?)"
        args[#args + 1] = row.place
        args[#args + 1] = row.hour
        args[#args + 1] = row.house
        args[#args + 1] = row.i
        args[#args + 1] = row.o
        args[#args + 1] = row.n
        args[#args + 1] = row.u
    end

    return UPSERT_HEAD .. table.concat(marks, ", ") .. UPSERT_TAIL, args
end

function L.flush(now)
    local rows = {}

    for key, row in pairs(dirty) do
        rows[#rows + 1] = row
        dirty[key] = nil
    end

    for from = 1, #rows, CHUNK do
        local to = math.min(#rows, from + CHUNK - 1)
        local query, args = statement(rows, from, to)

        if now then
            MySQL.query(query, args)
        else
            local ok, result = pcall(MySQL.query.await, query, args)

            if not ok or result == nil then
                for index = from, to do
                    local row = rows[index]

                    owe(row.place, row.hour, row.house, row.i, row.o, row.n, row.u)
                end
            end
        end
    end
end

function L.note(placeId, house, coinIn, coinOut, upkeep)
    placeId, house = tonumber(placeId), tonumber(house)

    if not placeId or not house then return end

    coinIn = math.max(0, math.floor(tonumber(coinIn) or 0))
    coinOut = math.max(0, math.floor(tonumber(coinOut) or 0))
    upkeep = math.max(0, math.floor(tonumber(upkeep) or 0))

    if coinIn == 0 and coinOut == 0 and upkeep == 0 then return end

    local bets = coinIn > 0 and 1 or 0
    local hour = hourNow()

    own(placeId, house)

    hours[placeId] = hours[placeId] or {}

    for _, row in ipairs({ cell(hours[placeId], hour), cell(life, placeId) }) do
        row.i, row.o, row.n, row.u = row.i + coinIn, row.o + coinOut, row.n + bets, row.u + upkeep
    end

    owe(placeId, hour, house, coinIn, coinOut, bets, upkeep)
    owe(placeId, 0, house, coinIn, coinOut, bets, upkeep)

    if GetResourceState(GetCurrentResourceName()) == "stopping" then L.flush(true) end
end

function L.win(source, place, bet, pay, house)
    house = tonumber(house) or O.houseOf(place)

    bet, pay = math.max(0, math.floor(tonumber(bet) or 0)), math.max(0, math.floor(tonumber(pay) or 0))

    if not house or pay < 1 or pay <= bet then return false end
    if not (pay >= L.BIG.any or (bet > 0 and pay >= bet * L.BIG.times and pay >= L.BIG.least)) then return false end

    local entry = {
        place = place.id, house = house, game = place.kind, name = functions.PlayerName(source), bet = bet, pay = pay, at = os.time(),
        identifier = functions.Identifier(source),
    }

    for _, list in ipairs({ wins, houseWins }) do
        local key = list == wins and place.id or house
        local kept = list[key] or {}

        table.insert(kept, 1, entry)

        for index = #kept, (list == wins and WINS_KEPT or WINS_PER_HOUSE) + 1, -1 do kept[index] = nil end

        list[key] = kept
    end

    MySQL.insert(
        "INSERT INTO gg_studio_casino_owned_wins (house, place, game, name, bet, pay, at, identifier) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        { house, place.id, place.kind, entry.name, bet, pay, entry.at, entry.identifier }
    )

    return true
end

O.noteWin = L.win

function L.ready()
    return loaded
end

local function sum(rows, list)
    for _, row in ipairs(rows) do
        list.i, list.o, list.n, list.u = list.i + row.i, list.o + row.o, list.n + row.n, list.u + (row.u or 0)
    end

    return list
end

local function idsOf(house, placeId)
    if placeId then return { tonumber(placeId) } end

    local out = {}

    for id in pairs(placesOf[tonumber(house)] or {}) do out[#out + 1] = id end

    return out
end

function L.life(placeId)
    local row = life[tonumber(placeId)]

    return { i = row and row.i or 0, o = row and row.o or 0, n = row and row.n or 0, u = row and row.u or 0 }
end

function L.lifeOf(house)
    local list = { i = 0, o = 0, n = 0, u = 0 }

    for _, id in ipairs(idsOf(house)) do
        local row = life[id]

        if row then sum({ row }, list) end
    end

    return list
end

function L.since(from, house, placeId)
    local list = { i = 0, o = 0, n = 0, u = 0 }
    local now = hourNow()

    for _, id in ipairs(idsOf(house, placeId)) do
        local mine = hours[id]

        if mine then
            for hour = math.max(from, now - KEEP_DAYS * 24), now do
                local row = mine[hour]

                if row then sum({ row }, list) end
            end
        end
    end

    return list
end

function L.dayStart()
    local today = os.date("*t")

    return os.time({ year = today.year, month = today.month, day = today.day, hour = 0, min = 0, sec = 0 }) // HOUR
end

function L.byHour(count, house, placeId)
    local now = hourNow()
    local first = now - count + 1
    local out = { from = first * HOUR, i = {}, o = {}, u = {} }

    for index = 1, count do out.i[index], out.o[index], out.u[index] = 0, 0, 0 end

    for _, id in ipairs(idsOf(house, placeId)) do
        local mine = hours[id]

        if mine then
            for index = 1, count do
                local row = mine[first + index - 1]

                if row then
                    out.i[index], out.o[index], out.u[index] = out.i[index] + row.i, out.o[index] + row.o, out.u[index] + (row.u or 0)
                end
            end
        end
    end

    return out
end

function L.byDay(count, house, placeId)
    local today = os.date("*t")
    local out = { days = {}, i = {}, o = {}, u = {} }
    local index = {}

    for back = count - 1, 0, -1 do
        local day = os.date("%Y-%m-%d", os.time({ year = today.year, month = today.month, day = today.day - back, hour = 12 }))

        out.days[#out.days + 1] = day
        out.i[#out.days], out.o[#out.days], out.u[#out.days] = 0, 0, 0
        index[day] = #out.days
    end

    local now = hourNow()
    local ids = idsOf(house, placeId)

    for hour = now - count * 24 - 24, now do
        local at = index[os.date("%Y-%m-%d", hour * HOUR)]

        if at then
            for _, id in ipairs(ids) do
                local row = hours[id] and hours[id][hour]

                if row then out.i[at], out.o[at], out.u[at] = out.i[at] + row.i, out.o[at] + row.o, out.u[at] + (row.u or 0) end
            end
        end
    end

    return out
end

function L.wins(house, placeId)
    local list = placeId and wins[tonumber(placeId)] or houseWins[tonumber(house)] or {}
    local out = {}

    for index, entry in ipairs(list) do out[index] = entry end

    return out
end

function L.winner(house, at, placeId)
    at, placeId, house = tonumber(at), tonumber(placeId), tonumber(house)

    for _, list in ipairs({ houseWins[house] or {}, wins[placeId] or {} }) do
        for _, entry in ipairs(list) do
            if entry.at == at and entry.place == placeId and entry.house == house and entry.identifier then return entry.identifier, entry.name end
        end
    end

    return nil
end

local PRUNE_BATCH = 5000

local function prune(now)
    local gone = 0

    for _, step in ipairs({
        { "DELETE FROM gg_studio_casino_ledger WHERE hour > 0 AND hour < ? LIMIT " .. PRUNE_BATCH, now // HOUR - PRUNE_DAYS * 24 },
        { "DELETE FROM gg_studio_casino_owned_wins WHERE at < ? ORDER BY id LIMIT " .. PRUNE_BATCH, now - PRUNE_DAYS * 86400 },
    }) do
        while true do
            local ok, count = pcall(MySQL.update.await, step[1], { step[2] })

            count = ok and tonumber(count) or 0
            gone = gone + count

            if count < PRUNE_BATCH then break end

            Wait(250)
        end
    end

    return gone
end

functions.prunes = functions.prunes or {}
table.insert(functions.prunes, function(_, now) return prune(now) end)
CreateThread(function()
    functions.WaitForSchema(30000)

    local now = os.time()

    prune(now)

    local rows = MySQL.query.await(
        "SELECT place, hour, house, coin_in, coin_out, bets, upkeep FROM gg_studio_casino_ledger WHERE hour = 0 OR hour >= ?",
        { now // HOUR - KEEP_DAYS * 24 }
    ) or {}

    for _, row in ipairs(rows) do
        local placeId, hour, house = tonumber(row.place), tonumber(row.hour), tonumber(row.house)

        if placeId and hour and house then
            own(placeId, house)

            local into

            if hour == 0 then
                into = cell(life, placeId)
            else
                hours[placeId] = hours[placeId] or {}
                into = cell(hours[placeId], hour)
            end

            into.i = into.i + (tonumber(row.coin_in) or 0)
            into.o = into.o + (tonumber(row.coin_out) or 0)
            into.n = into.n + (tonumber(row.bets) or 0)
            into.u = into.u + (tonumber(row.upkeep) or 0)
        end
    end

    local kept = MySQL.query.await(
        "SELECT house, place, game, name, bet, pay, at, identifier FROM gg_studio_casino_owned_wins ORDER BY id DESC LIMIT 3000"
    ) or {}

    for index = #kept, 1, -1 do
        local row = kept[index]
        local entry = {
            place = tonumber(row.place), house = tonumber(row.house), game = row.game, name = row.name,
            bet = tonumber(row.bet) or 0, pay = tonumber(row.pay) or 0, at = tonumber(row.at) or 0,
            identifier = type(row.identifier) == "string" and row.identifier ~= "" and row.identifier or nil,
        }

        if entry.place and entry.house then
            for _, list in ipairs({ wins, houseWins }) do
                local key = list == wins and entry.place or entry.house
                local mine = list[key] or {}

                table.insert(mine, 1, entry)

                for drop = #mine, (list == wins and WINS_KEPT or WINS_PER_HOUSE) + 1, -1 do mine[drop] = nil end

                list[key] = mine
            end
        end
    end

    loaded = true

    local swept = os.time()

    while true do
        Wait(FLUSH_MS)

        L.flush(false)

        if os.time() - swept >= 86400 then
            swept = os.time()

            local oldest = hourNow() - KEEP_DAYS * 24

            for _, mine in pairs(hours) do
                for hour in pairs(mine) do
                    if hour < oldest then mine[hour] = nil end
                end
            end
        end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    L.flush(true)
end)
