functions = functions or {}

local PAGE = 500
local BET_DAYS = 30
local SETTINGS_WAIT_MS = 60000
local DAY_S = 86400

local KENO = "gg_studio_casino_keno_tickets"
local BETS = "gg_studio_casino_bets"
local BELLLAP = "gg_studio_casino_belllap"
local BIGSIX = "gg_studio_casino_bigsix"

local ITEMS = {
    gg_casino_keno_ticket = "keno_retired_ticket",
    gg_casino_bet_ticket = "racebook_retired_ticket",
}

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

local function changed(count)
    return (tonumber(count) or 0) > 0
end

local function commas(value)
    local text = tostring(whole(value))

    while true do
        local done

        text, done = text:gsub("^(%d+)(%d%d%d)", "%1,%2")

        if done == 0 then return text end
    end
end

local function plural(count, one, many)
    return ("%d %s"):format(count, count == 1 and one or many)
end

local function marks(count)
    return ("?, "):rep(count):sub(1, -3)
end

local function present()
    local names = { KENO, BETS, BELLLAP, BIGSIX }
    local ok, rows = pcall(MySQL.query.await,
        ("SELECT TABLE_NAME AS name FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN (%s)"):format(marks(#names)),
        names)

    if not ok or type(rows) ~= "table" then return nil end

    local out = {}

    for _, row in ipairs(rows) do
        local name = row.name or row.TABLE_NAME or row.table_name

        if type(name) == "string" then out[name:lower()] = true end
    end

    return out
end

local function settingsRead()
    if type(settings) ~= "table" or type(settings.store) ~= "table" or type(settings.store.isReady) ~= "function" then return true end

    return settings.store.isReady() == true
end

local function eachRow(sql, fn)
    local after = 0

    while true do
        local rows = MySQL.query.await(sql, { after, PAGE })

        if type(rows) ~= "table" then return end

        for _, row in ipairs(rows) do
            fn(row)
            after = math.max(after, whole(row.id))
        end

        if #rows < PAGE then return end
    end
end

local function kenoOwed(row, now)
    local won = whole(row.won)
    local left = math.max(0, whole(row.last_draw) - whole(row.settled_draw))

    if left > 0 then return won + math.min(whole(row.price), math.max(1, whole(row.ways)) * whole(row.bet) * left) end

    local expires = whole(row.expires_at)

    if expires > 0 and expires <= now then return 0 end

    return won
end

local function keno(now, worth, owe)
    local count, dollars = 0, 0

    eachRow([[
        SELECT id, identifier, ways, bet, last_draw, settled_draw, price, won, expires_at FROM gg_studio_casino_keno_tickets
        WHERE state = 'open' AND paid_at = 0 AND (settled_draw < last_draw OR won > 0) AND id > ? ORDER BY id LIMIT ?
    ]], function(row)
        local chips = kenoOwed(row, now)

        if chips < 1 or type(row.identifier) ~= "string" or row.identifier == "" then return end

        local claimed = MySQL.update.await([[
            UPDATE gg_studio_casino_keno_tickets SET state = 'refunded', paid_at = ?, paid_where = 'retired'
            WHERE id = ? AND state = 'open' AND paid_at = 0 AND settled_draw = ? AND won = ?
        ]], { now, row.id, whole(row.settled_draw), whole(row.won) })

        if not changed(claimed) then return end

        owe(row.identifier, chips * worth)
        count, dollars = count + 1, dollars + chips * worth
    end)

    return { { label = "Keno", count = count, dollars = dollars, one = "ticket", many = "tickets" } }
end

local function betOwed(row, now)
    if row.state == "open" then return whole(row.stake) end

    local settled = whole(row.settled_at)

    if settled > 0 and settled + BET_DAYS * DAY_S < now then return 0 end

    return whole(row.payout)
end

local function bets(now, worth, owe)
    local race = { label = "The Race Book", count = 0, dollars = 0, one = "bet", many = "bets" }
    local sport = { label = "The Sports Book", count = 0, dollars = 0, one = "bet", many = "bets" }

    eachRow([[
        SELECT id, book, owner, stake, payout, state, settled_at FROM gg_studio_casino_bets
        WHERE state IN ('open', 'won', 'refund') AND paid_at = 0 AND id > ? ORDER BY id LIMIT ?
    ]], function(row)
        local chips = betOwed(row, now)

        if chips < 1 or type(row.owner) ~= "string" or row.owner == "" then return end

        local claimed = MySQL.update.await([[
            UPDATE gg_studio_casino_bets SET state = 'refunded', paid_at = ?, paid_by = 'retired', paid_where = 'retired'
            WHERE id = ? AND state = ? AND paid_at = 0
        ]], { now, row.id, row.state })

        if not changed(claimed) then return end

        local kind = row.book == "sport" and sport or race

        owe(row.owner, chips * worth)
        kind.count, kind.dollars = kind.count + 1, kind.dollars + chips * worth
    end)

    return { race, sport }
end

local function logged(round, identifier)
    local ok, hit = pcall(MySQL.scalar.await, "SELECT 1 FROM gg_studio_casino_log WHERE round = ? AND identifier = ? LIMIT 1", { round, identifier })

    if not ok then return nil end

    return hit ~= nil
end

local function roundOwed(row)
    local ok, data = pcall(json.decode, row.data or "")
    local players = ok and type(data) == "table" and type(data.players) == "table" and data.players or {}
    local owed, people, checked = {}, 0, {}

    for _, p in ipairs(players) do
        local identifier = type(p) == "table" and p.identifier
        local chips = type(p) == "table" and whole(p.paid) or 0

        if type(identifier) == "string" and identifier ~= "" and chips > 0 then
            if checked[identifier] == nil then
                local settled = logged(row.round, identifier)

                if settled == nil then return nil, 0 end

                checked[identifier] = not settled
            end

            if checked[identifier] then
                if not owed[identifier] then people = people + 1 end

                owed[identifier] = (owed[identifier] or 0) + chips
            end
        end
    end

    return owed, people
end

local function rounds(tableName, label, now, worth, owe)
    local out = { label = label, count = 0, dollars = 0, rounds = 0 }

    eachRow(("SELECT id, round, data FROM `%s` WHERE state = 'decided' AND id > ? ORDER BY id LIMIT ?"):format(tableName), function(row)
        local owed, people = roundOwed(row)

        if not owed or people == 0 then return end

        local claimed = MySQL.update.await(("UPDATE `%s` SET state = 'refunded', settled_at = ? WHERE id = ? AND state = 'decided'"):format(tableName), { now, row.id })

        if not changed(claimed) then return end

        for identifier, chips in pairs(owed) do
            owe(identifier, chips * worth)
            out.dollars = out.dollars + chips * worth
        end

        out.count, out.rounds = out.count + people, out.rounds + 1
    end)

    return { out }
end

local function tell(kind)
    if kind.dollars < 1 then return end

    if kind.rounds then
        gg.print.log(("%s is gone: paid back $%s to %s from %s."):format(kind.label, commas(kind.dollars), plural(kind.count, "player", "players"),
            plural(kind.rounds, "unfinished round", "unfinished rounds")))
    else
        gg.print.log(("%s is gone: paid back $%s for %s."):format(kind.label, commas(kind.dollars), plural(kind.count, kind.one, kind.many)))
    end
end

function functions.PayRetiredGames()
    local found = present()

    if not found then
        gg.print.warn("Removed games: could not check for their old tables; any money left in them is paid at the next start.")

        return 0
    end

    if not next(found) then return 0 end

    local waited = 0

    while not settingsRead() and waited < SETTINGS_WAIT_MS do
        Wait(1000)
        waited = waited + 1000
    end

    if not settingsRead() then
        gg.print.warn("Removed games: the settings were not read yet, so any money left in their old tables is paid at the next start.")

        return 0
    end

    if functions.SettleBlocked and functions.SettleBlocked() then return 0 end
    if casino.chips.free() then return 0 end

    local MM = casino.machineMoney
    local worth = casino.slips.chipValue()
    local now = os.time()
    local owedTo = {}
    local total = 0

    local function owe(identifier, dollars)
        MM.owe(identifier, dollars)
        owedTo[identifier] = true
    end

    local passes = {
        { KENO, "Keno", function() return keno(now, worth, owe) end },
        { BETS, "the race and sports book", function() return bets(now, worth, owe) end },
        { BELLLAP, "Bell Lap", function() return rounds(BELLLAP, "Bell Lap", now, worth, owe) end },
        { BIGSIX, "Big Six", function() return rounds(BIGSIX, "Big Six", now, worth, owe) end },
    }

    for _, pass in ipairs(passes) do
        if found[pass[1]] then
            local ok, kinds = pcall(pass[3])

            if ok then
                for _, kind in ipairs(kinds) do
                    tell(kind)
                    total = total + kind.dollars
                end
            else
                gg.print.error(("Removed games (%s): %s"):format(pass[2], tostring(kinds)))
            end
        end
    end

    if next(owedTo) then
        for _, id in ipairs(GetPlayers()) do
            local source = tonumber(id)
            local identifier = source and functions.Identifier(source)

            if identifier and owedTo[identifier] then pcall(MM.payOwed, source, identifier) end
        end
    end

    return total
end

CreateThread(function()
    local waited = 0

    while not (casino and casino.machineMoney and casino.slips and casino.chips and functions.WaitForSchema) and waited < 30000 do
        Wait(100)
        waited = waited + 100
    end

    if not (casino and casino.machineMoney and functions.WaitForSchema) or not functions.WaitForSchema(60000) then return end

    local ok, err = pcall(functions.PayRetiredGames)

    if not ok then gg.print.error(("Removed games: %s"):format(tostring(err))) end
end)

local function use(source, item, row)
    local data = type(row) == "table" and (type(row.metadata) == "table" and row.metadata or (type(row.info) == "table" and row.info)) or nil
    local id = data and data.id
    local ok, removed = pcall(gg.inventory.removeItem, source, {
        item = item, count = 1, metadata = id ~= nil and { id = id } or nil, slot = type(row) == "table" and tonumber(row.slot) or nil,
    })

    if not ok or removed == false then return end

    functions.Notify(source, ITEMS[item], "info")
end

CreateThread(function()
    local left = {}

    for item in pairs(ITEMS) do left[item] = true end

    for _ = 1, 12 do
        for item in pairs(left) do
            local known, def = pcall(gg.inventory.getItemTable, item)

            if known and def then
                local ok, done = pcall(gg.inventory.registerUsable, item, function(source, row) use(source, item, row) end)
                if ok and done ~= false then left[item] = nil end
            end
        end

        if not next(left) then return end

        Wait(5000)
    end
end)
