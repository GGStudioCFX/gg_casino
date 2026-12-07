casino = casino or {}

casino.purse = casino.purse or {}

local M = casino.purse
local C = casino.chips
local K = casino.chipKinds
local CASH = casino.cashTables

local OWED = "owed_cash"
local REASON = "casino-table"

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

local function account()
    local tables = cfg.settings.tables

    return tables ~= nil and tables.cash_from == "bank" and "bank" or "cash"
end

local function worthOf(parts)
    local total = 0

    for units, count in pairs(type(parts) == "table" and parts or {}) do total = total + whole(units) * whole(count) end

    return total
end

local busy = {}
local LOCK_STEP, LOCK_TRIES = 10, 500

local function locked(source, fn)
    for _ = 1, LOCK_TRIES do
        if not busy[source] then break end

        Wait(LOCK_STEP)
    end

    if busy[source] then
        gg.print.error(("Cash table: player %s still busy after %d ms, change refused"):format(tostring(source), LOCK_STEP * LOCK_TRIES))

        return false
    end

    busy[source] = true

    local ok, result = pcall(fn)

    busy[source] = nil

    if not ok then
        gg.print.error(("Cash table: %s"):format(result))

        return false
    end

    return result
end

local function touched(source)
    if casino.seats and casino.seats.touched then casino.seats.touched(source) end
end

local Cash = { cash = true }

M.cash = Cash

function Cash.free()
    return C.free()
end

function Cash.held()
    return nil
end

function Cash.balance(source)
    if C.free() then return C.FREE end

    local ok, money = pcall(gg.framework.GetMoney, source, account())

    return ok and whole(whole(money) / K.unit()) or 0
end

function Cash.take(source, amount)
    amount = whole(amount)

    if amount < 1 or C.free() then return true end

    local done = locked(source, function()
        local from = account()
        local dollars = amount * K.unit()
        local ok, money = pcall(gg.framework.GetMoney, source, from)

        if not ok or whole(money) < dollars then return false end

        local okPay, paid = pcall(gg.framework.RemoveMoney, source, from, dollars, REASON)

        return okPay and paid ~= false
    end)

    if done then touched(source) end

    return done == true
end

function Cash.takeParts(source, parts)
    return Cash.take(source, worthOf(parts))
end

function Cash.add(source, amount)
    amount = whole(amount)

    if amount < 1 or C.free() then return true end

    local ok, added = pcall(casino.payouts.table, source, account(), amount * K.unit(), REASON)
    local done = ok and added ~= false

    if done then touched(source) end

    return done
end

function Cash.addParts(source, parts)
    return Cash.add(source, worthOf(parts))
end

function Cash.change(source, identifier, dollars)
    dollars = whole(dollars)

    if dollars < 1 or C.free() then return true end

    if source and functions.Online(source) and functions.Identifier(source) == identifier then
        local ok, added = pcall(casino.payouts.table, source, account(), dollars, REASON)

        if ok and added ~= false then
            touched(source)

            return true
        end
    end

    if identifier then
        local owed = casino.saves.get(identifier, OWED)

        casino.saves.set(identifier, OWED, { dollars = whole(owed.dollars) + dollars })
    end

    return false
end

function M.owe(identifier, amount)
    local dollars = whole(amount) * K.unit()

    if not identifier or dollars < 1 or C.free() then return end

    local owed = casino.saves.get(identifier, OWED)

    casino.saves.set(identifier, OWED, { dollars = whole(owed.dollars) + dollars })
end

function Cash.addNow(source, identifier, amount)
    amount = whole(amount)

    if amount < 1 or not identifier or C.free() then return end

    local dollars = amount * K.unit()

    if source and functions.Online(source) and functions.Identifier(source) == identifier then
        local ok, added = pcall(casino.payouts.table, source, account(), dollars, REASON)

        if ok and added ~= false then return end
    end

    MySQL.update([[
        INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE data = JSON_OBJECT('dollars', CAST(COALESCE(JSON_EXTRACT(data, '$.dollars'), 0) AS UNSIGNED) + ?), updated_at = VALUES(updated_at)
    ]], { identifier, OWED, json.encode({ dollars = dollars }), os.time(), dollars })
end

function M.of(cash)
    return cash and Cash or C
end

function M.at(place)
    return M.of(CASH.at(place))
end

function M.payOwed(source, identifier)
    local MM = casino.machineMoney

    if MM and MM.payOwed then MM.payOwed(source, identifier) end
end

for kind in pairs(CASH.KINDS) do
    local P = casino.places
    local hook = P.hooks[kind] or {}
    local before = hook.public

    P.hooks[kind] = hook

    hook.public = function(place)
        local out = before and before(place) or nil
        local own = CASH.own(place)

        if own ~= nil then
            out = type(out) == "table" and out or {}
            out.cash = own
        end

        return out
    end
end
