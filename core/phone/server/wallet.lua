casino = casino or {}

local P = casino.phone

local W = {}
P.wallet = W

local CHARSET = "COLLATE='utf8mb4_general_ci' ENGINE=InnoDB ROW_FORMAT=DYNAMIC"

local WALLET = [[
    CREATE TABLE IF NOT EXISTS `gg_studio_casino_wallet` (
        `identifier` VARCHAR(100) NOT NULL,
        `balance` BIGINT NOT NULL DEFAULT 0,
        `updated_at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`identifier`) USING BTREE
    )
]]

local OPEN = [[
    CREATE TABLE IF NOT EXISTS `gg_studio_casino_wallet_open` (
        `round` VARCHAR(48) NOT NULL,
        `identifier` VARCHAR(100) NOT NULL,
        `game` VARCHAR(20) NOT NULL,
        `stake` BIGINT NOT NULL DEFAULT 0,
        `payout` BIGINT NULL DEFAULT NULL,
        `played` TINYINT NOT NULL DEFAULT 0,
        `created_at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`round`) USING BTREE
    )
]]

local REASON = "casino-phone"

local ready = false

function W.ready()
    return ready
end

local function free()
    return casino.chips.free()
end

function W.read(identifier)
    if free() then return casino.chips.FREE end

    local ok, value = pcall(MySQL.scalar.await, "SELECT balance FROM gg_studio_casino_wallet WHERE identifier = ?", { identifier })

    if not ok then
        gg.print.error(("Phone wallet read: %s"):format(tostring(value)))

        return nil
    end

    return math.floor(tonumber(value) or 0)
end

function W.take(identifier, amount)
    if free() then return true end

    local ok, changed = pcall(MySQL.update.await,
        "UPDATE gg_studio_casino_wallet SET balance = balance - ?, updated_at = ? WHERE identifier = ? AND balance >= ?",
        { amount, os.time(), identifier, amount })

    return ok and (tonumber(changed) or 0) > 0
end

local GIVE = [[
    INSERT INTO gg_studio_casino_wallet (identifier, balance, updated_at) VALUES (?, ?, ?)
    ON DUPLICATE KEY UPDATE balance = balance + VALUES(balance), updated_at = VALUES(updated_at)
]]

function W.give(identifier, amount)
    if amount < 1 or free() then return true end

    local ok, changed = pcall(MySQL.update.await, GIVE, { identifier, amount, os.time() })

    return ok and (tonumber(changed) or 0) > 0
end

W.ACCOUNTS = { "bank", "cash" }

function W.moneyOf(source, account)
    local ok, amount = pcall(gg.framework.GetMoney, source, account)

    return ok and math.floor(tonumber(amount) or 0) or 0
end

function W.bankOf(source)
    return W.moneyOf(source, "bank")
end

function W.cashOf(source)
    return W.moneyOf(source, "cash")
end

function W.fromAccount(source, account, dollars)
    local ok, paid = pcall(gg.framework.RemoveMoney, source, account, dollars, REASON)

    return ok and paid ~= false
end

function W.toAccount(source, account, dollars)
    local ok, paid = pcall(gg.framework.AddMoney, source, account, dollars, REASON)

    return ok and paid ~= false
end

function W.hold(round, identifier, game, stake)
    if free() then return end

    pcall(MySQL.insert.await,
        "INSERT IGNORE INTO gg_studio_casino_wallet_open (round, identifier, game, stake, created_at) VALUES (?, ?, ?, ?, ?)",
        { round, identifier, game, stake, os.time() })
end

function W.restake(round, stake)
    if free() then return end

    pcall(MySQL.update.await, "UPDATE gg_studio_casino_wallet_open SET stake = ? WHERE round = ?", { stake, round })
end

function W.drop(round)
    if free() then return end

    pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_wallet_open WHERE round = ?", { round })
end

function W.settle(identifier, amount, round)
    if free() then return true end

    if amount < 1 then
        W.drop(round)

        return true
    end

    local ok, done = pcall(MySQL.transaction.await, {
        { query = GIVE, values = { identifier, amount, os.time() } },
        { query = "DELETE FROM gg_studio_casino_wallet_open WHERE round = ?", values = { round } },
    })

    return ok and done == true
end

local MARK = [[
    INSERT INTO gg_studio_casino_wallet_open (round, identifier, game, stake, payout, played, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)
    ON DUPLICATE KEY UPDATE payout = VALUES(payout), played = VALUES(played)
]]

function W.owe(round, identifier, game, stake, payout, played)
    if free() then return end

    pcall(MySQL.update.await, MARK, { round, identifier, game, stake, payout, played and 1 or 0, os.time() })
end

function W.oweNow(round, identifier, game, stake, payout, played)
    if free() then return end

    pcall(MySQL.update, MARK, { round, identifier, game, stake, payout, played and 1 or 0, os.time() })
end

function W.markNow(round, payout, played)
    if free() then return end

    pcall(MySQL.update, "UPDATE gg_studio_casino_wallet_open SET payout = ?, played = ? WHERE round = ?", { payout, played and 1 or 0, round })
end

function W.left()
    local ok, rows = pcall(MySQL.query.await, "SELECT round, identifier, game, stake, payout, played FROM gg_studio_casino_wallet_open")

    return ok and type(rows) == "table" and rows or {}
end

CreateThread(function()
    functions.WaitForSchema(30000)

    for _, create in ipairs({ WALLET, OPEN }) do
        local ok, err = pcall(MySQL.query.await, (create:gsub("%)%s*$", ") " .. CHARSET)))

        if not ok then
            gg.print.error(("Phone wallet table: %s"):format(tostring(err)))

            return
        end
    end

    if P.rounds then
        local ok, err = pcall(P.rounds.recover)

        if not ok then gg.print.error(("Phone recovery: %s"):format(tostring(err))) end
    end

    ready = true
end)
