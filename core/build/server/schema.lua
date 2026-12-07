functions = functions or {}

local CHARSET = "COLLATE='utf8mb4_general_ci' ENGINE=InnoDB ROW_FORMAT=DYNAMIC"

local TABLES = {
    ["gg_studio_casino"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE,
                UNIQUE KEY `unique_identifier` (`identifier`)
            )
        ]],
        columns = {
            { name = "name",       definition = "VARCHAR(100) NULL DEFAULT NULL" },
            { name = "chips",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "points",     definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "wagered",    definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "won",        definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "rounds",     definition = "INT NOT NULL DEFAULT 0" },
            { name = "best_win",   definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "bought_day", definition = "INT NOT NULL DEFAULT 0" },
            { name = "bought",     definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "cashed_day", definition = "INT NOT NULL DEFAULT 0" },
            { name = "cashed",     definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "last_at",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "held",       definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "washing",    definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "dirty_day",  definition = "INT NOT NULL DEFAULT 0" },
            { name = "dirty",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "license",    definition = "VARCHAR(100) NULL DEFAULT NULL" },
            { name = "ids",        definition = "TEXT NULL DEFAULT NULL" },
        },
    },

    ["gg_studio_casino_log"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_log` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "game",       definition = "VARCHAR(32) NOT NULL DEFAULT ''" },
            { name = "place",      definition = "INT NOT NULL DEFAULT 0" },
            { name = "round",      definition = "VARCHAR(40) NOT NULL DEFAULT ''" },
            { name = "stake",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "payout",     definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "detail",     definition = "TEXT NULL DEFAULT NULL" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "idx_identifier", columns = "`identifier`" },
            { name = "unique_round",   columns = "`round`, `identifier`", unique = true },
            { name = "idx_identifier_game", columns = "`identifier`, `game`, `id`" },
        },
    },

    ["gg_studio_casino_places"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_places` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "game",       definition = "VARCHAR(32) NOT NULL DEFAULT ''" },
            { name = "model",      definition = "VARCHAR(64) NOT NULL DEFAULT ''" },
            { name = "x",          definition = "FLOAT NOT NULL DEFAULT 0" },
            { name = "y",          definition = "FLOAT NOT NULL DEFAULT 0" },
            { name = "z",          definition = "FLOAT NOT NULL DEFAULT 0" },
            { name = "heading",    definition = "FLOAT NOT NULL DEFAULT 0" },
            { name = "bucket",     definition = "INT NOT NULL DEFAULT 0" },
            { name = "owner",      definition = "VARCHAR(100) NULL DEFAULT NULL" },
            { name = "data",       definition = "TEXT NULL DEFAULT NULL" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "idx_owner", columns = "`owner`" },
        },
    },

    ["gg_studio_casino_owned"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_owned` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `owner` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "name",       definition = "VARCHAR(64) NULL DEFAULT NULL" },
            { name = "money",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "staff",      definition = "TEXT NULL DEFAULT NULL" },
            { name = "taken",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "paid",       definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
            { name = "updated_at", definition = "INT NOT NULL DEFAULT 0" },
            { name = "dock",       definition = "TEXT NULL DEFAULT NULL" },
            { name = "upkeep",     definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "door",       definition = "VARCHAR(8) NOT NULL DEFAULT 'open'" },
        },
        indexes = {
            { name = "idx_owner", columns = "`owner`" },
        },
    },

    ["gg_studio_casino_owned_people"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_owned_people` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `house` INT(11) NOT NULL,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE,
                UNIQUE KEY `unique_person` (`house`, `identifier`)
            )
        ]],
        columns = {
            { name = "kind",    definition = "VARCHAR(8) NOT NULL DEFAULT 'guest'" },
            { name = "name",    definition = "VARCHAR(64) NOT NULL DEFAULT ''" },
            { name = "by_name", definition = "VARCHAR(64) NOT NULL DEFAULT ''" },
            { name = "at",      definition = "INT NOT NULL DEFAULT 0" },
            { name = "ends_at", definition = "INT NOT NULL DEFAULT 0" },
            { name = "ids",     definition = "TEXT NULL DEFAULT NULL" },
        },
    },

    ["gg_studio_casino_owned_log"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_owned_log` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `house` INT(11) NOT NULL,
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "at",      definition = "INT NOT NULL DEFAULT 0" },
            { name = "kind",    definition = "VARCHAR(24) NOT NULL DEFAULT ''" },
            { name = "by_id",   definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "by_name", definition = "VARCHAR(64) NOT NULL DEFAULT ''" },
            { name = "amount",  definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "detail",  definition = "VARCHAR(128) NOT NULL DEFAULT ''" },
        },
        indexes = {
            { name = "idx_house_id", columns = "`house`, `id`" },
            { name = "idx_at",       columns = "`at`" },
        },
    },

    ["gg_studio_casino_upkeep"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_upkeep` (
                `place` INT(11) NOT NULL,
                PRIMARY KEY (`place`) USING BTREE
            )
        ]],
        columns = {
            { name = "house",      definition = "INT(11) NOT NULL DEFAULT 0" },
            { name = "due",        definition = "DOUBLE NOT NULL DEFAULT 0" },
            { name = "updated_at", definition = "INT NOT NULL DEFAULT 0" },
        },
    },

    ["gg_studio_casino_orders"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_orders` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `house` INT(11) NOT NULL,
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "what",     definition = "VARCHAR(16) NOT NULL DEFAULT 'machine'" },
            { name = "price",    definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "by_id",    definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "by_name",  definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "at",       definition = "INT NOT NULL DEFAULT 0" },
            { name = "ready",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "taken",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "taken_by", definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
        },
        indexes = {
            { name = "idx_house_taken", columns = "`house`, `taken`" },
        },
    },

    ["gg_studio_casino_bans"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_bans` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `casino` VARCHAR(40) NOT NULL COLLATE 'utf8mb4_general_ci',
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE,
                UNIQUE KEY `unique_ban` (`casino`, `identifier`)
            )
        ]],
        columns = {
            { name = "name",       definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "reason",     definition = "VARCHAR(200) NOT NULL DEFAULT ''" },
            { name = "by_name",    definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "ends_at",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
            { name = "ids",        definition = "TEXT NULL DEFAULT NULL" },
        },
    },

    ["gg_studio_casino_lockouts"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_lockouts` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE,
                UNIQUE KEY `unique_lockout` (`identifier`)
            )
        ]],
        columns = {
            { name = "name",       definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "reason",     definition = "VARCHAR(200) NOT NULL DEFAULT ''" },
            { name = "by_name",    definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "ends_at",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
            { name = "ids",        definition = "TEXT NULL DEFAULT NULL" },
            { name = "by_self",    definition = "TINYINT(1) NOT NULL DEFAULT 0" },
        },
    },

    ["gg_studio_casino_staff_log"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_staff_log` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "kind",       definition = "VARCHAR(16) NOT NULL DEFAULT ''" },
            { name = "by_name",    definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "place",      definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "reason",     definition = "VARCHAR(200) NOT NULL DEFAULT ''" },
            { name = "minutes",    definition = "INT NOT NULL DEFAULT -1" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "idx_identifier", columns = "`identifier`, `id`" },
        },
    },

    ["gg_studio_casino_gamblers"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_gamblers` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                `casino` VARCHAR(64) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE,
                UNIQUE KEY `unique_gambler` (`identifier`, `casino`)
            )
        ]],
        columns = {
            { name = "name",      definition = "VARCHAR(100) NULL DEFAULT NULL" },
            { name = "deposited", definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "withdrawn", definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "wagered",   definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "won",       definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "rounds",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "best_win",  definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "seconds",   definition = "INT NOT NULL DEFAULT 0" },
            { name = "first_at",  definition = "INT NOT NULL DEFAULT 0" },
            { name = "last_at",   definition = "INT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "idx_gambler_casino", columns = "`casino`, `last_at`" },
            { name = "idx_gambler_last",   columns = "`last_at`" },
        },
    },

    ["gg_studio_casino_ledger"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_ledger` (
                `place` INT(11) NOT NULL,
                `hour` INT(11) NOT NULL,
                PRIMARY KEY (`place`, `hour`) USING BTREE
            )
        ]],
        columns = {
            { name = "house",    definition = "INT(11) NOT NULL DEFAULT 0" },
            { name = "coin_in",  definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "coin_out", definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "bets",     definition = "INT(11) NOT NULL DEFAULT 0" },
            { name = "upkeep",   definition = "BIGINT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "idx_house_hour", columns = "`house`, `hour`" },
        },
    },

    ["gg_studio_casino_owned_wins"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_owned_wins` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `house` INT(11) NOT NULL,
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "place", definition = "INT(11) NOT NULL DEFAULT 0" },
            { name = "game",  definition = "VARCHAR(64) NULL DEFAULT NULL" },
            { name = "name",  definition = "VARCHAR(64) NULL DEFAULT NULL" },
            { name = "bet",   definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "pay",   definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "at",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "identifier", definition = "VARCHAR(100) NULL DEFAULT NULL" },
        },
        indexes = {
            { name = "idx_house_at", columns = "`house`, `at`" },
        },
    },

    ["gg_studio_casino_wheels"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_wheels` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "owner",      definition = "VARCHAR(100) NULL DEFAULT NULL" },
            { name = "label",      definition = "VARCHAR(64) NOT NULL DEFAULT ''" },
            { name = "price",      definition = "INT NOT NULL DEFAULT 0" },
            { name = "segments",   definition = "TEXT NULL DEFAULT NULL" },
            { name = "look",       definition = "TEXT NULL DEFAULT NULL" },
            { name = "spins",      definition = "INT NOT NULL DEFAULT 0" },
            { name = "taken",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "paid",       definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
            { name = "updated_at", definition = "INT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "idx_owner", columns = "`owner`" },
        },
    },

    ["gg_studio_casino_meters"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_meters` (
                `meter` VARCHAR(96) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`meter`) USING BTREE
            )
        ]],
        columns = {
            { name = "value",      definition = "DOUBLE NOT NULL DEFAULT 0" },
            { name = "data",       definition = "TEXT NULL DEFAULT NULL" },
            { name = "hits",       definition = "INT NOT NULL DEFAULT 0" },
            { name = "updated_at", definition = "INT NOT NULL DEFAULT 0" },
        },
    },

    ["gg_studio_casino_saves"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_saves` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "save",       definition = "VARCHAR(96) NOT NULL DEFAULT ''" },
            { name = "data",       definition = "TEXT NULL DEFAULT NULL" },
            { name = "updated_at", definition = "INT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "unique_save", columns = "`identifier`, `save`", unique = true },
            { name = "idx_save", columns = "`save`" },
        },
    },

    ["gg_studio_casino_tickets"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_tickets` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `ticket` VARCHAR(40) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE,
                UNIQUE KEY `unique_ticket` (`ticket`)
            )
        ]],
        columns = {
            { name = "credits",     definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "game",        definition = "VARCHAR(32) NOT NULL DEFAULT ''" },
            { name = "place",       definition = "INT NOT NULL DEFAULT 0" },
            { name = "printed_by",  definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "created_at",  definition = "INT NOT NULL DEFAULT 0" },
            { name = "spent_by",    definition = "VARCHAR(100) NOT NULL DEFAULT ''" },
            { name = "spent_at",    definition = "INT NOT NULL DEFAULT 0" },
            { name = "amount",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "casino",      definition = "VARCHAR(64) NOT NULL DEFAULT ''" },
            { name = "state",       definition = "VARCHAR(12) NOT NULL DEFAULT 'printed'" },
            { name = "expires_at",  definition = "INT NOT NULL DEFAULT 0" },
            { name = "spent_where", definition = "VARCHAR(40) NOT NULL DEFAULT ''" },
            { name = "paid_as",     definition = "VARCHAR(12) NOT NULL DEFAULT ''" },
        },
        indexes = {
            { name = "idx_printed_by", columns = "`printed_by`" },
            { name = "idx_state", columns = "`state`, `spent_at`" },
        },
    },

    ["gg_studio_casino_fronts"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_fronts` (
                `casino` VARCHAR(48) NOT NULL,
                `day` INT(11) NOT NULL,
                PRIMARY KEY (`casino`, `day`) USING BTREE
            )
        ]],
        columns = {
            { name = "bets",   definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "washed", definition = "BIGINT NOT NULL DEFAULT 0" },
        },
    },

    ["gg_studio_casino_cage"] = {
        create = [[
            CREATE TABLE IF NOT EXISTS `gg_studio_casino_cage` (
                `id` INT(11) NOT NULL AUTO_INCREMENT,
                `identifier` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
                PRIMARY KEY (`id`) USING BTREE
            )
        ]],
        columns = {
            { name = "place",      definition = "INT NOT NULL DEFAULT 0" },
            { name = "kind",       definition = "VARCHAR(12) NOT NULL DEFAULT ''" },
            { name = "act",        definition = "VARCHAR(16) NOT NULL DEFAULT ''" },
            { name = "account",    definition = "VARCHAR(8) NOT NULL DEFAULT ''" },
            { name = "cash",       definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "chips",      definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "fee",        definition = "BIGINT NOT NULL DEFAULT 0" },
            { name = "slip",       definition = "VARCHAR(40) NOT NULL DEFAULT ''" },
            { name = "created_at", definition = "INT NOT NULL DEFAULT 0" },
        },
        indexes = {
            { name = "idx_cage_identifier", columns = "`identifier`" },
        },
    },
}

local function existingColumns(name)
    local rows = MySQL.query.await(
        "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?",
        { name }
    ) or {}

    local present = {}

    for _, row in ipairs(rows) do
        present[string.lower(row.COLUMN_NAME or row.column_name or "")] = true
    end

    return present
end

local function existingIndexes(name)
    local rows = MySQL.query.await(
        "SELECT DISTINCT INDEX_NAME FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?",
        { name }
    ) or {}

    local present = {}

    for _, row in ipairs(rows) do
        present[string.lower(row.INDEX_NAME or row.index_name or "")] = true
    end

    return present
end

local function reconcile(name, spec)
    local changes = 0

    MySQL.query.await(spec.create .. " " .. CHARSET)

    local present = existingColumns(name)

    for _, column in ipairs(spec.columns or {}) do
        if not present[string.lower(column.name)] then
            local ok, err = pcall(function()
                MySQL.query.await(("ALTER TABLE `%s` ADD COLUMN `%s` %s"):format(name, column.name, column.definition))
            end)

            if ok then
                changes = changes + 1
            else
                gg.print.error(("Schema: could not add %s.%s: %s"):format(name, column.name, tostring(err)))
            end
        end
    end

    if spec.indexes then
        local indexed = existingIndexes(name)

        for _, index in ipairs(spec.indexes) do
            if not indexed[string.lower(index.name)] then
                local ok, err = pcall(function()
                    MySQL.query.await(("ALTER TABLE `%s` ADD %sINDEX `%s` (%s)"):format(name, index.unique and "UNIQUE " or "", index.name, index.columns))
                end)

                if ok then
                    changes = changes + 1
                else
                    gg.print.error(("Schema: could not add the %sindex %s.%s (%s): %s"):format(index.unique and "unique " or "", name, index.name, index.columns, tostring(err)))
                end
            end
        end
    end

    return changes
end

local done = {}
local ready = false

local GUARDS = {
    { table = "gg_studio_casino_log", index = "unique_round", fix = "remove the rows that repeat a (round, identifier) pair" },
    { table = "gg_studio_casino_saves", index = "unique_save", fix = "remove the rows that repeat an (identifier, save) pair" },
}
local blocked = nil

local function checkGuards()
    blocked = nil

    for _, guard in ipairs(GUARDS) do
        local ok, indexed = pcall(existingIndexes, guard.table)

        if ok and not indexed[guard.index] then
            blocked = ("%s has no %s key"):format(guard.table, guard.index)

            gg.print.error(("Schema: %s. Casino rounds are NOT settled or paid until it is there: %s, then restart gg_casino."):format(blocked, guard.fix))
        end
    end
end

functions.EnsureSchema = function()
    local changes = 0

    for name, spec in pairs(TABLES) do
        if not done[name] and (not spec.when or spec.when()) then
            changes = changes + reconcile(name, spec)

            done[name] = true
        end
    end

    if changes > 0 then gg.print.log(("Database: %d columns and indexes added"):format(changes)) end

    checkGuards()

    ready = true

    return changes
end

functions.SettleBlocked = function()
    return blocked
end

functions.SchemaReady = function()
    return ready
end

functions.WaitForSchema = function(timeout)
    local waited = 0
    timeout = timeout or 30000

    while not ready and waited < timeout do
        Wait(100)
        waited = waited + 100
    end

    return ready
end
