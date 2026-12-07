casino = casino or {}

casino.gamblers = casino.gamblers or {}

local GS = casino.gamblers

local FLUSH_MS = 30000
local CHUNK = 200
local GAP_S = 300
local PAGE = 50
local ROUNDS_SHOWN = 30
local MOVES_SHOWN = 20
local SEARCH_MOST = 64

GS.PAGE = PAGE

local dirty = {}
local lastRound = {}
local idsWritten = {}

local function whole(value)
    value = tonumber(value)

    if not value or value ~= value or value == math.huge or value == -math.huge then return 0 end

    return math.max(0, math.floor(value))
end

local function chipValue()
    return casino.slips and casino.slips.chipValue and casino.slips.chipValue() or 1
end

local function sourceOf(identifier)
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if source and functions.Identifier(source) == identifier then return source end
    end

    return nil
end

function GS.keyOf(placeId)
    placeId = tonumber(placeId)

    if not placeId or placeId < 1 then return "phone" end

    local place = casino.places and casino.places.get(placeId)

    if not place then return "floor" end

    local O = casino.owners
    local house = O and O.houseOf and O.houseOf(place)

    if house then return "own:" .. house end

    local BZ = casino.business
    local c = BZ and BZ.rowOf and BZ.rowOf(place)

    return c and tostring(c.id) or "floor"
end

local function worthAt(placeId, key)
    if key == "phone" then return 1 end

    if key:sub(1, 4) == "own:" then
        local place = casino.places and casino.places.get(tonumber(placeId))
        local O = casino.owners

        if not (place and O and O.isTable and O.isTable(place.kind)) then return 1 end
    end

    return chipValue()
end

function GS.labelOf(key)
    if key == "phone" then return lang:get("gamblers_phone") end
    if key == "floor" then return lang:get("gamblers_floor") end

    local house = key:match("^own:(%-?%d+)$")

    if house then
        local O = casino.owners
        local row = O and O.get and O.get(tonumber(house))

        return row and row.name or lang:get("gamblers_own_gone")
    end

    local B = casino.builder

    if B and B.casinos then
        local _, byId = B.casinos()
        local c = byId and (byId[key] or byId[tonumber(key)])

        if c then return c.name or c.label or key end
    end

    return key
end

local function cell(identifier, key)
    local slot = identifier .. "|" .. key
    local row = dirty[slot]

    if not row then
        row = { identifier = identifier, casino = key, i = 0, o = 0, w = 0, p = 0, n = 0, best = 0, secs = 0, first = os.time(), last = 0 }
        dirty[slot] = row
    end

    return row, slot
end

local function stopping()
    return GetResourceState(GetCurrentResourceName()) == "stopping"
end

function GS.round(identifier, placeId, stake, payout)
    if type(identifier) ~= "string" or identifier == "" then return end

    local key = GS.keyOf(placeId)
    local worth = worthAt(placeId, key)
    local bet, paid = whole(stake) * worth, whole(payout) * worth
    local row, slot = cell(identifier, key)
    local now = os.time()
    local before = lastRound[slot]

    row.w, row.p, row.n = row.w + bet, row.p + paid, row.n + 1
    row.best = math.max(row.best, paid)
    row.last = now

    if before and now - before <= GAP_S then row.secs = row.secs + (now - before) end

    lastRound[slot] = now

    if stopping() then GS.flush(true) end
end

function GS.money(identifier, placeId, dollarsIn, dollarsOut)
    if type(identifier) ~= "string" or identifier == "" then return end

    dollarsIn, dollarsOut = whole(dollarsIn), whole(dollarsOut)

    if dollarsIn == 0 and dollarsOut == 0 then return end

    if casino.chips and casino.chips.free and casino.chips.free() then return end

    local row = cell(identifier, GS.keyOf(placeId))

    row.i, row.o = row.i + dollarsIn, row.o + dollarsOut
    row.last = os.time()

    if stopping() then GS.flush(true) end
end

local CAGE_IN = { chips_buy = true, slip_buy = true, dirty_in = true }
local CAGE_OUT = { chips_sell = true, held_collect = true, dirty_back = true }

function GS.cage(identifier, placeId, act, account, cash)
    if CAGE_IN[act] then return GS.money(identifier, placeId, cash, 0) end

    if CAGE_OUT[act] or (act == "slip_redeem" and account ~= "chips") then return GS.money(identifier, placeId, 0, cash) end
end

local UPSERT_HEAD = "INSERT INTO gg_studio_casino_gamblers (identifier, casino, name, deposited, withdrawn, wagered, won, rounds, best_win, seconds, first_at, last_at) VALUES "
local UPSERT_TAIL = " ON DUPLICATE KEY UPDATE name = COALESCE(NULLIF(VALUES(name), ''), name), deposited = deposited + VALUES(deposited),"
    .. " withdrawn = withdrawn + VALUES(withdrawn), wagered = wagered + VALUES(wagered), won = won + VALUES(won),"
    .. " rounds = rounds + VALUES(rounds), best_win = GREATEST(best_win, VALUES(best_win)), seconds = seconds + VALUES(seconds),"
    .. " last_at = GREATEST(last_at, VALUES(last_at))"

local function statement(rows, from, to)
    local marks, args = {}, {}

    for index = from, to do
        local row = rows[index]

        marks[#marks + 1] = "(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"

        for _, value in ipairs({ row.identifier, row.casino, row.name or "", row.i, row.o, row.w, row.p, row.n, row.best, row.secs, row.first, row.last }) do
            args[#args + 1] = value
        end
    end

    return UPSERT_HEAD .. table.concat(marks, ", ") .. UPSERT_TAIL, args
end

local function putBack(row)
    local mine = cell(row.identifier, row.casino)

    mine.i, mine.o, mine.w, mine.p, mine.n = mine.i + row.i, mine.o + row.o, mine.w + row.w, mine.p + row.p, mine.n + row.n
    mine.best, mine.secs = math.max(mine.best, row.best), mine.secs + row.secs
    mine.first, mine.last = math.min(mine.first, row.first), math.max(mine.last, row.last)
    mine.name = mine.name or row.name
end

local function identifiersOf(source)
    local out, license = {}, nil

    for _, id in ipairs(GetPlayerIdentifiers(source) or {}) do
        local kind, value = tostring(id):match("^([%w_]+):(.+)$")

        if kind and kind ~= "ip" then
            out[kind] = value

            if kind == "license" then license = id end
        end
    end

    return license, json.encode(out)
end

local function namesAndIds(rows, now)
    local online = {}

    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)
        local identifier = source and functions.Identifier(source)

        if identifier then online[identifier] = source end
    end

    for _, row in ipairs(rows) do
        local source = online[row.identifier]

        if source then
            row.name = row.name or functions.PlayerName(source)

            if not idsWritten[row.identifier] then
                idsWritten[row.identifier] = true

                local license, ids = identifiersOf(source)
                local query = "INSERT INTO gg_studio_casino (identifier, name, license, ids) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE license = VALUES(license), ids = VALUES(ids)"
                local args = { row.identifier, row.name, license, ids }

                if now then MySQL.query(query, args) else pcall(MySQL.query.await, query, args) end
            end
        end
    end
end

function GS.flush(now)
    local rows = {}

    for slot, row in pairs(dirty) do
        rows[#rows + 1] = row
        dirty[slot] = nil
    end

    if #rows == 0 then return end

    namesAndIds(rows, now)

    for from = 1, #rows, CHUNK do
        local to = math.min(#rows, from + CHUNK - 1)
        local query, args = statement(rows, from, to)

        if now then
            MySQL.query(query, args)
        else
            local ok, result = pcall(MySQL.query.await, query, args)

            if not ok or result == nil then
                for index = from, to do putBack(rows[index]) end
            end
        end
    end

    local clock = os.time()

    for slot, at in pairs(lastRound) do
        if clock - at > GAP_S then lastRound[slot] = nil end
    end
end

local SORTS = {
    name = "name", last = "last_at", deposited = "deposited", withdrawn = "withdrawn", wagered = "wagered", won = "won",
    rounds = "rounds", seconds = "seconds", best = "best_win", net = "net", casinos = "casinos",
}

local function likeOf(text)
    return "%" .. text:gsub("[\\%%_]", "\\%0") .. "%"
end

local function lockOf(identifier, ids)
    local LO = casino.lockout
    local entry, via = LO and LO.of and LO.of(identifier), nil

    if not entry and ids and LO and LO.tiedTo then entry, via = LO.tiedTo(ids) end
    if not entry then return nil end

    return {
        left = entry.ends > 0 and math.max(0, entry.ends - os.time()) or 0, reason = entry.reason, by = entry.by, at = entry.at,
        ids = entry.ids, via = via, viaName = via and entry.name or nil,
    }
end

local function tiedIds(server, profile)
    local LO = casino.lockout

    if server and LO and LO.idsOf then return LO.idsOf(server) end
    if not profile then return nil end

    local found = { profile.license }
    local okJ, decoded = pcall(json.decode, type(profile.ids) == "string" and profile.ids or "")

    for kind, value in pairs(okJ and type(decoded) == "table" and decoded or {}) do
        if type(kind) == "string" and (type(value) == "string" or type(value) == "number") then found[#found + 1] = kind .. ":" .. tostring(value) end
    end

    return found
end

local function numbers(row)
    local wagered, won = whole(row.wagered), whole(row.won)

    return {
        deposited = whole(row.deposited), withdrawn = whole(row.withdrawn), wagered = wagered, won = won, net = won - wagered,
        rounds = whole(row.rounds), best = whole(row.best_win), seconds = whole(row.seconds), first = whole(row.first_at), last = whole(row.last_at),
    }
end

function GS.list(query, sort, desc, page)
    GS.flush(false)

    query = type(query) == "string" and query:sub(1, SEARCH_MOST):gsub("^%s+", ""):gsub("%s+$", "") or ""
    page = math.max(1, math.floor(tonumber(page) or 1))

    local column = SORTS[sort] or "last_at"
    local order = desc == false and "ASC" or "DESC"
    local like = likeOf(query)
    local online = query ~= "" and tonumber(query) and functions.Online(tonumber(query)) and functions.Identifier(tonumber(query)) or ""
    local where = "WHERE (? = '' OR name LIKE ? OR identifier LIKE ? OR identifier = ?)"
    local args = { query, like, like, online }

    local okCount, counted = pcall(MySQL.single.await, "SELECT COUNT(DISTINCT identifier) AS total FROM gg_studio_casino_gamblers " .. where, args)
    local total = okCount and counted and whole(counted.total) or 0
    local pages = math.max(1, math.ceil(total / PAGE))

    page = math.min(page, pages)

    local ok, rows = pcall(MySQL.query.await, ([[
        SELECT identifier, MAX(name) AS name, SUM(deposited) AS deposited, SUM(withdrawn) AS withdrawn, SUM(wagered) AS wagered,
            SUM(won) AS won, SUM(won) - SUM(wagered) AS net, SUM(rounds) AS rounds, MAX(best_win) AS best_win,
            SUM(seconds) AS seconds, MIN(first_at) AS first_at, MAX(last_at) AS last_at, COUNT(*) AS casinos
        FROM gg_studio_casino_gamblers %s
        GROUP BY identifier ORDER BY (identifier = ?) DESC, %s %s, identifier ASC LIMIT ? OFFSET ?
    ]]):format(where, column, order), { query, like, like, online, online, PAGE, (page - 1) * PAGE })

    local out = {}

    for _, row in ipairs(ok and rows or {}) do
        local entry = numbers(row)

        entry.identifier, entry.name, entry.casinos = row.identifier, row.name or "", whole(row.casinos)
        entry.server = sourceOf(row.identifier)
        entry.locked = lockOf(row.identifier, tiedIds(entry.server, nil))
        out[#out + 1] = entry
    end

    return { total = total, page = page, pages = pages, rows = out, sort = SORTS[sort] and sort or "last", desc = order == "DESC" }
end

local function stakeWorth(placeId)
    return worthAt(placeId, GS.keyOf(placeId))
end

local function strikeAt(game, placeId)
    if game ~= "roulette" then return nil end

    local P, R = casino.places, casino.roulette
    local place = P and P.get and P.get(placeId)

    return place ~= nil and R ~= nil and R.plainAt ~= nil and not R.plainAt(place) or nil
end

function GS.player(identifier)
    if type(identifier) ~= "string" or identifier == "" or #identifier > 100 then return nil end

    GS.flush(false)

    local ok, rows = pcall(MySQL.query.await, "SELECT * FROM gg_studio_casino_gamblers WHERE identifier = ? ORDER BY last_at DESC", { identifier })

    rows = ok and rows or {}

    local okP, profile = pcall(MySQL.single.await, "SELECT name, license, ids, held, points FROM gg_studio_casino WHERE identifier = ?", { identifier })

    profile = okP and profile or nil

    if #rows == 0 and not profile then return nil end

    local total = { deposited = 0, withdrawn = 0, wagered = 0, won = 0, net = 0, rounds = 0, best = 0, seconds = 0, first = 0, last = 0 }
    local casinos, name = {}, profile and profile.name or ""

    for _, row in ipairs(rows) do
        local entry = numbers(row)

        entry.key, entry.label = row.casino, GS.labelOf(row.casino)
        casinos[#casinos + 1] = entry

        for _, field in ipairs({ "deposited", "withdrawn", "wagered", "won", "net", "rounds", "seconds" }) do total[field] = total[field] + entry[field] end

        total.best = math.max(total.best, entry.best)
        total.last = math.max(total.last, entry.last)
        total.first = (total.first == 0 or (entry.first > 0 and entry.first < total.first)) and entry.first or total.first

        if name == "" and row.name then name = row.name end
    end

    local okR, logged = pcall(MySQL.query.await,
        "SELECT game, place, stake, payout, created_at FROM gg_studio_casino_log WHERE identifier = ? ORDER BY id DESC LIMIT ?", { identifier, ROUNDS_SHOWN })
    local recent = {}

    for _, row in ipairs(okR and logged or {}) do
        local place = math.floor(tonumber(row.place) or 0)
        local worth = stakeWorth(place)

        recent[#recent + 1] = {
            game = row.game, strike = strikeAt(row.game, place), casino = GS.labelOf(GS.keyOf(place)), stake = whole(row.stake) * worth, payout = whole(row.payout) * worth,
            at = whole(row.created_at),
        }
    end

    local okM, moved = pcall(MySQL.query.await,
        "SELECT place, act, account, cash, created_at FROM gg_studio_casino_cage WHERE identifier = ? ORDER BY id DESC LIMIT ?", { identifier, MOVES_SHOWN })
    local moves = {}

    for _, row in ipairs(okM and moved or {}) do
        moves[#moves + 1] = {
            act = row.act, account = row.account, cash = whole(row.cash), casino = GS.labelOf(GS.keyOf(row.place)), at = whole(row.created_at),
        }
    end

    local ids = {}

    if profile and type(profile.ids) == "string" then
        local okJ, decoded = pcall(json.decode, profile.ids)

        if okJ and type(decoded) == "table" then
            for kind, value in pairs(decoded) do ids[#ids + 1] = { kind = tostring(kind), value = tostring(value) } end

            table.sort(ids, function(a, b) return a.kind < b.kind end)
        end
    end

    local server = sourceOf(identifier)

    return {
        identifier = identifier, name = name, server = server, license = profile and profile.license or nil, ids = ids,
        held = profile and whole(profile.held) or 0, locked = lockOf(identifier, tiedIds(server, profile)), total = total, casinos = casinos,
        rounds = recent, moves = moves,
    }
end

local OWN_SORTS = { last = "last_at", wagered = "wagered", net = "net", best = "best_win", rounds = "rounds" }

function GS.ofCasino(key, sort, barredFn)
    if type(key) ~= "string" or key == "" then return {} end

    GS.flush(false)

    local column = OWN_SORTS[sort] or "last_at"
    local ok, rows = pcall(MySQL.query.await, ([[
        SELECT id, identifier, name, deposited, withdrawn, wagered, won, won - wagered AS net, rounds, best_win, seconds, first_at, last_at
        FROM gg_studio_casino_gamblers WHERE casino = ? ORDER BY %s DESC, id DESC LIMIT ?
    ]]):format(column), { key, PAGE })

    local out = {}

    for _, row in ipairs(ok and rows or {}) do
        local entry = numbers(row)
        local server = sourceOf(row.identifier)

        entry.id, entry.name, entry.on, entry.server = whole(row.id), row.name or "", server ~= nil, server
        entry.barred = barredFn and barredFn(row.identifier) == true or nil
        out[#out + 1] = entry
    end

    return out
end

GS.TABLET_SORTS = { "last", "wagered", "net", "best", "rounds" }

function GS.tabletView(source, house, admin, sort)
    local identifier = functions.Identifier(source)

    if not identifier or type(house) ~= "number" or house == 0 then return nil, "phone_owner_not_yours" end

    sort = OWN_SORTS[sort] and sort or "last"

    if house > 0 then
        local O = casino.owners
        local row = O and O.get and O.get(house)

        if not row then return nil, "phone_owner_gone" end

        local role = O.roleOf(row.id, identifier)

        if not role then return nil, "phone_owner_not_yours" end
        if not O.canMove(role) then return nil, "owners_people_manager_only" end

        local PE = O.people
        local players = GS.ofCasino("own:" .. row.id, sort, function(who) return PE ~= nil and PE.barred(row.id, who) ~= nil end)
        return { ok = true, house = row.id, name = row.name, players = players, sort = sort }
    end

    local BZ = casino.business

    if not (BZ and BZ.pick) then return nil, "phone_owner_not_yours" end

    local c, account, role = BZ.pick(source, house, admin)

    if not c or not account or not (BZ.DOOR or BZ.MONEY)[role or ""] then return nil, "phone_owner_not_yours" end

    local BAN = casino.bans
    local players = GS.ofCasino(tostring(c.id), sort, function(who) return BAN ~= nil and BAN.of(who, c.id) ~= nil end)
    return { ok = true, house = -account.id, name = c.name, players = players, sort = sort }
end

function GS.at(id, key)
    id = whole(id)

    if id < 1 or type(key) ~= "string" then return nil end

    GS.flush(false)

    local ok, row = pcall(MySQL.single.await, "SELECT identifier, name FROM gg_studio_casino_gamblers WHERE id = ? AND casino = ?", { id, key })

    if not ok or not row then return nil end

    return row.identifier, row.name or "?"
end

CreateThread(function()
    while true do
        Wait(FLUSH_MS)

        GS.flush(false)
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    GS.flush(true)
end)
