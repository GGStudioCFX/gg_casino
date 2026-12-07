casino = casino or {}
casino.owners = casino.owners or {}

local O = casino.owners
local P = casino.places
local MS = casino.machines

O.cashout = O.cashout or {}

local CO = O.cashout

CO.MOST = 1000000000000
CO.SET_GAP_MS = 1500
CO.WITHDRAW_GAP_S = 10
CO.WITHDRAW_WINDOW_S = 600
CO.WITHDRAW_MOST = 6
CO.BURST_WINDOW_S = 60
CO.BURST_COUNT = 8
CO.BIG_WINDOW_S = 600
CO.BIG_DOLLARS = 1000000
CO.FLAG_AGAIN_S = 600
CO.FLUSH_MS = 5000

local CREATE = {
    [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_cashout` (
        `casino` VARCHAR(40) NOT NULL,
        `dollars` BIGINT NOT NULL DEFAULT 0,
        `by_name` VARCHAR(64) NULL DEFAULT NULL,
        `at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`casino`) USING BTREE
    ) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]],
    [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_cashout_room` (
        `casino` VARCHAR(40) NOT NULL,
        `identifier` VARCHAR(100) NOT NULL,
        `day` INT NOT NULL DEFAULT 0,
        `net` BIGINT NOT NULL DEFAULT 0,
        PRIMARY KEY (`casino`, `identifier`) USING BTREE,
        KEY `idx_day` (`day`)
    ) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]],
    [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_withdrawals` (
        `id` INT(11) NOT NULL AUTO_INCREMENT,
        `kind` VARCHAR(16) NOT NULL,
        `casino` VARCHAR(40) NULL DEFAULT NULL,
        `identifier` VARCHAR(100) NULL DEFAULT NULL,
        `name` VARCHAR(64) NULL DEFAULT NULL,
        `amount` BIGINT NOT NULL DEFAULT 0,
        `paid` BIGINT NOT NULL DEFAULT 0,
        `held` BIGINT NOT NULL DEFAULT 0,
        `account` VARCHAR(32) NULL DEFAULT NULL,
        `flag` VARCHAR(16) NULL DEFAULT NULL,
        `day` INT NOT NULL DEFAULT 0,
        `at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`) USING BTREE,
        KEY `idx_identifier_at` (`identifier`, `at`),
        KEY `idx_casino_day` (`casino`, `day`),
        KEY `idx_at` (`at`)
    ) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]],
}

local own = {}
local room = {}
local drawn = {}
local drawnAt = {}
local payAt = {}
local flagged = {}
local setAt = {}
local queue = {}
local loaded = false

local function whole(value)
    value = tonumber(value)

    if not value or value ~= value or value == math.huge or value == -math.huge then return 0 end

    return math.max(0, math.floor(value))
end

local function free()
    return casino.chips ~= nil and casino.chips.free ~= nil and casino.chips.free() == true
end

local function chipValue()
    return casino.slips and casino.slips.chipValue and casino.slips.chipValue() or 1
end

local function today()
    return casino.limits and casino.limits.today and casino.limits.today() or math.floor(os.time() / 86400)
end

local function setting(group, key)
    local s = cfg and cfg.settings and cfg.settings[group]

    return s and s[key]
end

function CO.keyOf(place)
    if type(place) ~= "table" then place = P.get(place) end
    if not place then return nil end

    local house = O.houseOf and O.houseOf(place)

    if house then return "p:" .. tostring(house) end

    local BZ = casino.business
    local c = BZ and BZ.of and BZ.of(place)

    if c then return "w:" .. tostring(c.id) end

    return nil
end

function CO.serverMost()
    local PO = casino.payouts

    if PO and PO.limit then return whole(PO.limit()) end
    if free() then return 0 end

    return whole(setting("cage", "daily_cashout"))
end

function CO.ownOf(key)
    return whole(key and own[key])
end

function CO.limitOf(key)
    if not key or free() then return 0 end

    local server, mine = CO.serverMost(), CO.ownOf(key)

    if server > 0 and mine > 0 then return math.min(server, mine) end

    return server > 0 and server or mine
end

function CO.timesOf(place)
    local W = O.warnings

    if W and W.timesOf then return whole(W.timesOf(place)) end

    return 0
end

local function stepsOf(place)
    return O.capSteps and O.capSteps(place) or nil
end

local function mathsBets(place)
    local E = casino.slotEngine
    local def = E and E.games and E.games[place.kind]
    local tuned = cfg.games and cfg.games[place.kind]
    local most = tuned and tonumber(tuned.maxBet) or math.huge
    local out = {}

    for _, entry in ipairs(def and E.levels and E.levels(def) or {}) do
        if entry.bet <= most then out[#out + 1] = entry.bet end
    end

    table.sort(out)

    return out
end

function CO.smallestOf(place)
    local steps = stepsOf(place)

    if not steps then return nil end

    if O.typeOf and O.typeOf(place.kind) == "machine" then
        local bets = mathsBets(place)

        if bets[1] then return math.min(whole(steps.least), bets[1]) end
    end

    return whole(steps.least)
end

function CO.lowestOf(place, cap)
    local steps = stepsOf(place)

    if not steps or not cap or cap >= whole(steps.least) then return nil end
    if not (O.typeOf and O.typeOf(place.kind) == "machine") then return nil end

    local best = nil

    for _, bet in ipairs(mathsBets(place)) do
        if bet <= cap then best = bet end
    end

    return best
end

function CO.capOf(place)
    if type(place) ~= "table" then return nil end

    local key = CO.keyOf(place)
    local limit = CO.limitOf(key)

    if limit < 1 then return nil end

    local times = CO.timesOf(place)

    if times < 1 then return nil end

    return math.floor(limit / times)
end

function CO.betInfo(place, most)
    local cap = CO.capOf(place)

    if not cap then return nil end

    local steps = stepsOf(place)

    most = most or (steps and steps.most) or 0

    if cap >= most then return nil end

    local smallest = CO.smallestOf(place)
    local over = smallest ~= nil and cap < smallest
    local least = nil

    if over then
        cap = smallest
        least = steps and smallest < whole(steps.least) and smallest or nil
    else
        least = CO.lowestOf(place, cap)
    end

    return { limit = CO.limitOf(CO.keyOf(place)), times = CO.timesOf(place), cap = cap, least = least, over = over or nil }
end

function CO.view(key, places, can)
    local held = 0

    for _, place in ipairs(places or {}) do
        if CO.betInfo(place) then held = held + 1 end
    end

    return {
        server = CO.serverMost(), own = CO.ownOf(key), limit = CO.limitOf(key), held = held,
        daily = whole(setting("owners", "withdraw_daily")), can = can == true or nil,
    }
end

function CO.set(source, key, dollars)
    if not loaded then return false, "phone_err_refused" end
    if type(key) ~= "string" or not key:match("^[pw]:.+") or #key > 40 then return false, "phone_err_choice" end

    dollars = whole(dollars)

    if dollars > CO.MOST then return false, "phone_err_amount" end

    local now = GetGameTimer()

    if setAt[key] and now - setAt[key] < CO.SET_GAP_MS then return false, "phone_err_slow" end

    setAt[key] = now

    if CO.ownOf(key) == dollars then return true end

    local name = source and functions.PlayerName(source) or nil
    local ok = pcall(MySQL.update.await, [[
        INSERT INTO gg_studio_casino_cashout (casino, dollars, by_name, at) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE dollars = VALUES(dollars), by_name = VALUES(by_name), at = VALUES(at)
    ]], { key, dollars, name, os.time() })

    if not ok then return false, "phone_owner_failed" end

    own[key] = dollars > 0 and dollars or nil

    CO.recheck(key)

    return true
end

function CO.recheck(key)
    if type(key) ~= "string" then return end

    local kind, id = key:match("^([pw]):(.+)$")

    if kind == "p" and O.check then
        pcall(O.check, tonumber(id))
    elseif kind == "w" then
        local BZ = casino.business

        if BZ and BZ.check and BZ.rowById then
            local c = BZ.rowById(id)

            if c then pcall(BZ.check, c) end
        end
    end
end

local function roomOf(key, identifier)
    local list = room[key]
    local entry = list and list[identifier]

    if entry and entry.day ~= today() then entry = nil end

    return entry
end

function CO.netOf(key, identifier)
    local entry = roomOf(key, identifier)

    return entry and entry.net or 0
end

function CO.full(identifier, place)
    if type(identifier) ~= "string" then return nil end

    local key = CO.keyOf(place)
    local limit = CO.limitOf(key)

    if limit < 1 then return nil end
    if CO.netOf(key, identifier) >= limit then return "cashout_room_spent" end

    return nil
end

function CO.settled(identifier, place, stake, payout)
    if type(identifier) ~= "string" or free() then return end
    if type(place) ~= "table" then place = P.get(place) end
    if not place then return end

    local key = CO.keyOf(place)

    if not key or CO.limitOf(key) < 1 or CO.timesOf(place) < 1 then return end

    local worth = (key:sub(1, 2) == "p:" and MS.isMachine(place.kind)) and 1 or chipValue()
    local change = (whole(payout) - whole(stake)) * worth

    if change == 0 then return end

    local day = today()
    local list = room[key] or {}

    room[key] = list

    local entry = list[identifier]

    if not entry or entry.day ~= day then entry = { day = day, net = 0 } end

    entry.net = entry.net + change
    list[identifier] = entry

    MySQL.update([[
        INSERT INTO gg_studio_casino_cashout_room (casino, identifier, day, net) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE day = VALUES(day), net = VALUES(net)
    ]], { key, identifier, day, entry.net })
end

function CO.refuses(source)
    local S = casino.seats
    local where = S and S.of and S.of(source)
    local place = where and P.get(where.id)

    if not place then return nil end

    return CO.full(functions.Identifier(source), place)
end

local function drawnOf(key, identifier)
    local list = drawn[key]
    local entry = list and list[identifier]

    return entry and entry.day == today() and entry.dollars or 0
end

function CO.mayWithdraw(source, key, dollars, exempt)
    local identifier = functions.Identifier(source)

    if not identifier then return "phone_err_refused" end

    local now = os.time()
    local times = drawnAt[identifier] or {}
    local kept = {}

    for _, at in ipairs(times) do
        if now - at < CO.WITHDRAW_WINDOW_S then kept[#kept + 1] = at end
    end

    drawnAt[identifier] = kept

    if kept[#kept] and now - kept[#kept] < CO.WITHDRAW_GAP_S then return "phone_owner_withdraw_slow" end
    if #kept >= CO.WITHDRAW_MOST then return "phone_owner_withdraw_slow" end

    local daily = whole(setting("owners", "withdraw_daily"))

    if daily > 0 and not exempt and drawnOf(key, identifier) + whole(dollars) > daily then
        return "phone_owner_withdraw_daily"
    end

    return nil
end

local function push(row)
    queue[#queue + 1] = row
end

function CO.withdrew(source, key, dollars, account)
    local identifier = functions.Identifier(source)

    if not identifier then return end

    local day = today()
    local list = drawn[key] or {}

    drawn[key] = list

    local entry = list[identifier]

    if not entry or entry.day ~= day then entry = { day = day, dollars = 0 } end

    entry.dollars = entry.dollars + whole(dollars)
    list[identifier] = entry

    local times = drawnAt[identifier] or {}

    times[#times + 1] = os.time()
    drawnAt[identifier] = times

    push({ "withdraw", key, identifier, functions.PlayerName(source), whole(dollars), whole(dollars), 0, account, nil, day, os.time() })
end

function CO.withdrawLeft(source, key, exempt)
    local daily = whole(setting("owners", "withdraw_daily"))
    local identifier = functions.Identifier(source)

    if daily < 1 or exempt or not identifier then return nil end

    return math.max(0, daily - drawnOf(key, identifier))
end

local function flag(identifier, kind, count, dollars)
    local now = os.time()

    if flagged[identifier] and now - flagged[identifier] < CO.FLAG_AGAIN_S then return nil end

    flagged[identifier] = now

    local text = ("Casino payouts: %s took %d payouts worth $%d in %s (%s). Look at gg_studio_casino_withdrawals."):format(
        identifier, count, dollars, kind == "rapid" and "a minute" or "ten minutes", kind == "rapid" and "rapid" or "big"
    )

    gg.print.warn(text)
    if casino.log then pcall(casino.log.flag, nil, "payout_" .. kind, text, { identifier = identifier }) end

    return kind
end

function CO.paidOut(source, identifier, dollars, now, kept, account, reason)
    dollars = whole(dollars)

    if dollars < 1 or free() then return end

    local stamp = os.time()
    local mark = nil

    if type(identifier) == "string" then
        local list = payAt[identifier] or {}
        local keptList, count, inMinute, inWindow = {}, 0, 0, 0

        list[#list + 1] = { at = stamp, dollars = dollars }

        for _, entry in ipairs(list) do
            if stamp - entry.at < CO.BIG_WINDOW_S then
                keptList[#keptList + 1] = entry
                inWindow = inWindow + entry.dollars

                if stamp - entry.at < CO.BURST_WINDOW_S then
                    count = count + 1
                    inMinute = inMinute + entry.dollars
                end
            end
        end

        payAt[identifier] = keptList

        local big = math.max(CO.BIG_DOLLARS, CO.serverMost() * 2)

        if count >= CO.BURST_COUNT then
            mark = flag(identifier, "rapid", count, inMinute)
        elseif inWindow >= big then
            mark = flag(identifier, "big", #keptList, inWindow)
        end
    end

    push({
        "payout", nil, type(identifier) == "string" and identifier or nil, source and functions.Online and functions.Online(source) and functions.PlayerName(source) or nil,
        dollars, whole(now), whole(kept), tostring(account or ""):sub(1, 32), mark, today(), stamp,
        reason = reason,
    })
end

local function flush()
    if #queue == 0 then return end

    local rows = queue

    queue = {}

    local parts, args, n = {}, {}, 0

    local TEXT = { [2] = true, [3] = true, [4] = true, [8] = true, [9] = true }

    for _, row in ipairs(rows) do
        parts[#parts + 1] = "(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"

        for index = 1, 11 do
            local value = row[index]

            if value == nil then value = TEXT[index] and "" or 0 end

            n = n + 1
            args[n] = value
        end
    end

    local sql = "INSERT INTO gg_studio_casino_withdrawals (kind, casino, identifier, name, amount, paid, held, account, flag, day, at) VALUES "
        .. table.concat(parts, ", ")

    MySQL.insert(sql, args)
end

CreateThread(function()
    while true do
        Wait(CO.FLUSH_MS)

        local ok, err = pcall(flush)

        if not ok then gg.print.error(("Casino withdrawals log: %s"):format(tostring(err))) end
    end
end)

AddEventHandler("onResourceStop", function(name)
    if name == GetCurrentResourceName() then pcall(flush) end
end)

functions.prunes = functions.prunes or {}
table.insert(functions.prunes, function(before)
    return functions.PruneTable and functions.PruneTable("gg_studio_casino_withdrawals", before, "at") or 0
end)

casino.seats.guards = casino.seats.guards or {}

table.insert(casino.seats.guards, function(source, place)
    if not place or not CO.keyOf(place) then return nil end

    return CO.full(functions.Identifier(source), place)
end)

local function load()
    if functions.WaitForSchema then functions.WaitForSchema(30000) end

    for _, sql in ipairs(CREATE) do MySQL.query.await(sql) end

    local day = today()

    for _, row in ipairs(MySQL.query.await("SELECT casino, dollars FROM gg_studio_casino_cashout") or {}) do
        local dollars = whole(row.dollars)

        if dollars > 0 then own[tostring(row.casino)] = dollars end
    end

    MySQL.update.await("DELETE FROM gg_studio_casino_cashout_room WHERE day < ?", { day })

    for _, row in ipairs(MySQL.query.await("SELECT casino, identifier, net FROM gg_studio_casino_cashout_room WHERE day = ?", { day }) or {}) do
        local key = tostring(row.casino)

        room[key] = room[key] or {}
        room[key][row.identifier] = { day = day, net = math.floor(tonumber(row.net) or 0) }
    end

    for _, row in ipairs(MySQL.query.await(
        "SELECT casino, identifier, SUM(amount) AS dollars FROM gg_studio_casino_withdrawals WHERE kind = 'withdraw' AND day = ? GROUP BY casino, identifier", { day }
    ) or {}) do
        local key = tostring(row.casino)

        drawn[key] = drawn[key] or {}
        drawn[key][row.identifier] = { day = day, dollars = whole(row.dollars) }
    end

    loaded = true
end

CreateThread(function()
    local ok, err = pcall(load)

    if not ok then gg.print.error(("Casino cash-out limits: %s"):format(tostring(err))) end
end)

CreateThread(function()
    local base = functions.CanPlay

    if base and not CO.wrapped then
        CO.wrapped = true

        functions.CanPlay = function(source, game)
            local ok2, why = base(source, game)

            if not ok2 then return ok2, why end

            local refused = CO.refuses(source)

            if refused then return false, refused end

            return ok2, why
        end
    end
end)

function CO.ready()
    return loaded
end
