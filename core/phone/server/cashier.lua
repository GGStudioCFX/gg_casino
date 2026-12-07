casino = casino or {}

local P = casino.phone
local W = P.wallet
local F = casino.fair

local CH = {}
P.cashier = CH

local CHARSET = "COLLATE='utf8mb4_general_ci' ENGINE=InnoDB ROW_FORMAT=DYNAMIC"

local TABLE = [[
    CREATE TABLE IF NOT EXISTS `gg_studio_casino_cashier` (
        `ref` VARCHAR(16) NOT NULL,
        `identifier` VARCHAR(100) NOT NULL,
        `kind` VARCHAR(10) NOT NULL,
        `account` VARCHAR(10) NOT NULL,
        `amount` BIGINT NOT NULL DEFAULT 0,
        `held` BIGINT NOT NULL DEFAULT 0,
        `state` VARCHAR(12) NOT NULL DEFAULT 'done',
        `created_at` INT NOT NULL DEFAULT 0,
        `done_at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`ref`) USING BTREE,
        KEY `idx_identifier` (`identifier`, `created_at`),
        KEY `idx_created` (`created_at`),
        KEY `idx_state` (`state`)
    )
]]

local KEYS = { idx_created = "`created_at`", idx_state = "`state`" }

CH.HOLD_MS = 5000
CH.QUICK = { 100, 500, 1000, 5000, 10000 }

local GAP_MS = 1200
local LIST = 20
local MOST = 1000000000

local lists = {}
local owners = {}
local processing = {}
local landing = {}
local ready = false

local BANK_ONLY = { "bank" }

function CH.accounts()
    return BANK_ONLY
end

function CH.cap()
    local phone = cfg.settings.phone
    local cap = type(phone) == "table" and math.floor(tonumber(phone.deposit_cap) or 0) or 0

    return cap > 0 and cap or 0
end

local function dollarsText(amount)
    return gg.util.formatMoney(amount)
end

local function free()
    return casino.chips.free()
end

local function newRef()
    return "TX" .. F.seed():sub(1, 10):upper()
end

local function view(tx)
    return { ref = tx.ref, kind = tx.kind, account = tx.account, amount = tx.amount, held = tx.held or 0, state = tx.state, at = tx.at, done = tx.done }
end

local function listOf(identifier)
    local list = lists[identifier]

    if list then return list end

    local rows = {}

    if ready and not free() then
        local ok, found = pcall(MySQL.query.await, [[
            SELECT ref, kind, account, amount, held, state, created_at, done_at FROM gg_studio_casino_cashier
            WHERE identifier = ? ORDER BY created_at DESC LIMIT ?
        ]], { identifier, LIST })

        rows = ok and type(found) == "table" and found or {}
    end

    if lists[identifier] then return lists[identifier] end

    list = {}

    for _, row in ipairs(rows) do
        list[#list + 1] = {
            ref = row.ref, kind = row.kind, account = row.account, amount = math.floor(tonumber(row.amount) or 0),
            held = math.floor(tonumber(row.held) or 0), state = row.state, at = math.floor(tonumber(row.created_at) or 0), done = math.floor(tonumber(row.done_at) or 0),
        }
    end

    lists[identifier] = list

    return list
end

local function views(identifier)
    local out = {}

    for index, tx in ipairs(listOf(identifier)) do out[index] = view(tx) end

    return out
end

local function write(identifier, kind, account, amount, state, ref)
    local tx = { ref = ref or newRef(), kind = kind, account = account, amount = amount, state = state, at = os.time(), done = 0 }

    if state ~= "processing" then tx.done = tx.at end

    local list = listOf(identifier)

    table.insert(list, 1, tx)

    while #list > LIST do table.remove(list) end

    pcall(MySQL.insert.await, [[
        INSERT IGNORE INTO gg_studio_casino_cashier (ref, identifier, kind, account, amount, state, created_at, done_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    ]], { tx.ref, identifier, kind, account, amount, state, tx.at, tx.done })

    return tx
end

local function sums(source, identifier, reply)
    reply.ok = true
    reply.balance, reply.bank, reply.cash = W.read(identifier), W.bankOf(source), W.cashOf(source)
    reply.cap = CH.cap()

    return reply
end

local function short(account)
    return P.no(account == "cash" and "phone_err_cash_funds" or "phone_err_bank_funds")
end

local function refused(account)
    return P.no(account == "cash" and "phone_err_cash" or "phone_err_bank")
end

local function overBuyin(source)
    local left = casino.limits.left("bought", functions.ProfileOf(source))

    if not left or left < 1 then return P.no("cage_buyin_limit") end

    local money = gg.util.formatMoney(left)

    return { ok = false, why = "cage_buyin_left", text = lang:get("cage_buyin_left", money) }
end

function CH.fit(identifier, dollars)
    local cap = CH.cap()

    if cap < 1 then return dollars, false end

    local balance = W.read(identifier)

    if balance == nil then return nil, P.no("phone_err_wallet") end

    local room = cap - balance

    if room < 1 then
        return nil, { ok = false, why = "phone_deposit_cap", text = lang:get("phone_deposit_cap", dollarsText(cap)) }
    end

    if dollars > room then return room, true end

    return dollars, false
end

function CH.deposit(source, identifier, account, dollars)
    if casino.lockout and casino.lockout.refuses(source) then return P.no("gambling_locked_out") end

    local fitted, trimmed = CH.fit(identifier, dollars)

    if not fitted then return trimmed end

    dollars = fitted

    if W.moneyOf(source, account) < dollars then return short(account) end

    local L = casino.limits
    local day

    if L then
        local counted

        pcall(functions.ProfileOf, source)
        counted, day = L.count("bought", identifier, dollars)

        if not counted then
            if L.limit("bought") > 0 then return overBuyin(source) end

            day = nil
        end
    end

    if not W.fromAccount(source, account, dollars) then
        if L then L.undo("bought", identifier, dollars, day) end

        return refused(account)
    end

    if not W.give(identifier, dollars) then
        W.toAccount(source, account, dollars)

        if L then L.undo("bought", identifier, dollars, day) end

        return P.no("phone_err_wallet")
    end

    if casino.gamblers and casino.gamblers.money then pcall(casino.gamblers.money, identifier, 0, dollars, 0) end

    if casino.log then casino.log.money("casino.buyin", source, { identifier = identifier, amount = dollars, method = "phone-" .. tostring(account) }) end

    local reply = sums(source, identifier, { tx = view(write(identifier, "deposit", account, dollars, "done")) })

    if trimmed then reply.note = lang:get("phone_deposit_capped", dollarsText(dollars), dollarsText(CH.cap())) end

    return reply
end

local function land(source, identifier, tx)
    local here = functions.Identifier(source) == identifier

    local paid, kept = false, 0

    if here then
        local now

        paid, now, kept = casino.payouts.give(source, tx.account, tx.amount, "casino-phone")
        kept = paid and math.max(0, math.floor(tonumber(kept) or 0)) or 0
    end

    if paid then
        if casino.gamblers and casino.gamblers.money then pcall(casino.gamblers.money, identifier, 0, 0, tx.amount - kept) end

        tx.state = "done"
        tx.held = kept
        landing[tx.ref] = true

        W.drop(tx.ref)

        landing[tx.ref] = nil
    else
        if not W.settle(identifier, tx.amount, tx.ref) then W.owe(tx.ref, identifier, "withdraw", tx.amount, tx.amount, false) end

        tx.state = "returned"
    end

    tx.done = os.time()

    if processing[identifier] == tx then processing[identifier] = nil end

    pcall(MySQL.update.await, "UPDATE gg_studio_casino_cashier SET state = ?, done_at = ?, held = ? WHERE ref = ?", { tx.state, tx.done, tx.held or 0, tx.ref })

    if here then P.push(source, "cashier_tx", sums(source, identifier, { tx = view(tx) })) end
end

function CH.withdraw(source, identifier, account, dollars)
    if processing[identifier] then return P.no("phone_err_processing") end

    processing[identifier] = true

    if not W.take(identifier, dollars) then
        processing[identifier] = nil

        return P.no("phone_err_funds")
    end

    local ref = newRef()

    W.hold(ref, identifier, "withdraw", dollars)

    local tx = write(identifier, "withdraw", account, dollars, "processing", ref)

    processing[identifier] = tx

    SetTimeout(CH.HOLD_MS, function() land(source, identifier, tx) end)
    return sums(source, identifier, { tx = view(tx), lands = CH.HOLD_MS })
end

P.on("cashier_open", "read", function(source)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    owners[source] = identifier

    return sums(source, identifier, {
        free = free(), quick = CH.QUICK, hold = CH.HOLD_MS, accounts = CH.accounts(), txs = views(identifier),
        processing = processing[identifier] ~= nil,
    })
end)

local function move(run)
    return function(source, args)
        local identifier = functions.Identifier(source)
        local dollars = P.whole(args.amount, 1, MOST)
        local account = args.account == nil and "bank" or P.oneOf(args.account, W.ACCOUNTS)

        if not identifier or not dollars then return P.no("phone_err_amount") end
        if not account then return P.no("phone_err_choice") end
        if not P.oneOf(account, CH.accounts()) then return P.no("phone_owner_bank_only") end
        if free() then return P.no("phone_err_free_play") end
        if not P.gap(source, "wallet", GAP_MS) then return P.no("phone_err_slow") end

        owners[source] = identifier

        return run(source, identifier, account, dollars)
    end
end

P.on("deposit", "wallet", move(CH.deposit))
P.on("withdraw", "wallet", move(CH.withdraw))

function CH.held(identifier)
    local tx = processing[identifier]

    return type(tx) == "table" and tx.state == "processing" and tx or nil
end

function CH.stopped()
    for ref in pairs(landing) do W.markNow(ref, 0, false) end
end

function CH.dropped(source)
    local identifier = owners[source]

    owners[source] = nil

    if not identifier then return end

    for _, other in pairs(owners) do
        if other == identifier then return end
    end

    lists[identifier] = nil
end

CreateThread(function()
    functions.WaitForSchema(30000)

    local ok, err = pcall(MySQL.query.await, (TABLE:gsub("%)%s*$", ") " .. CHARSET)))

    if not ok then
        gg.print.error(("Phone cashier table: %s"):format(tostring(err)))

        return
    end

    local looked, has = pcall(MySQL.scalar.await, [[
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'gg_studio_casino_cashier' AND COLUMN_NAME = 'held'
    ]])

    if looked and (tonumber(has) or 0) == 0 then
        local added, why = pcall(MySQL.query.await, "ALTER TABLE `gg_studio_casino_cashier` ADD COLUMN `held` BIGINT NOT NULL DEFAULT 0 AFTER `amount`")

        if not added then gg.print.error(("Phone cashier table: %s"):format(tostring(why))) end
    end

    for name, columns in pairs(KEYS) do
        local seen, keyed = pcall(MySQL.scalar.await, [[
            SELECT COUNT(*) FROM INFORMATION_SCHEMA.STATISTICS
            WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'gg_studio_casino_cashier' AND INDEX_NAME = ?
        ]], { name })

        if seen and (tonumber(keyed) or 0) == 0 then
            local added, why = pcall(MySQL.query.await, ("ALTER TABLE `gg_studio_casino_cashier` ADD INDEX `%s` (%s)"):format(name, columns))

            if not added then gg.print.error(("Phone cashier table: %s"):format(tostring(why))) end
        end
    end

    pcall(MySQL.update.await, "UPDATE gg_studio_casino_cashier SET state = 'returned', done_at = ? WHERE state = 'processing'", { os.time() })

    local before = os.time() - (functions.KEEP_DAYS or 90) * 86400

    while true do
        local dropped, count = pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_cashier WHERE created_at < ? LIMIT 5000", { before })

        if not dropped or (tonumber(count) or 0) < 5000 then break end

        Wait(250)
    end

    ready = true
end)
