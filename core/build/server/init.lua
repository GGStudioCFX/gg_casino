functions = functions or {}

local PAGE = 500
local MOST_GONE = 20

local function charactersTable()
    if GetResourceState("es_extended") == "started" then return "users", "identifier" end
    if GetResourceState("qbx_core") == "started" or GetResourceState("qb-core") == "started" then return "players", "citizenid" end

    return nil
end

local function marks(count)
    return ("?, "):rep(count):sub(1, -3)
end

local function slice(list, first)
    return { table.unpack(list, first, math.min(#list, first + PAGE - 1)) }
end

local function identifiersIn(sql)
    local out, after = {}, ""

    while true do
        local ok, rows = pcall(MySQL.query.await, sql, { after, PAGE })

        if not ok or type(rows) ~= "table" then return nil end

        for _, row in ipairs(rows) do
            if type(row.identifier) == "string" then out[#out + 1] = row.identifier end
        end

        if #rows < PAGE then return out end

        after = rows[#rows].identifier
    end
end

function functions.CleanupDeletedCharacters()
    local playerTable, idColumn = charactersTable()

    if not playerTable then return 0 end

    local seen, ids = {}, {}

    for _, sql in ipairs({
        "SELECT identifier FROM gg_studio_casino WHERE identifier > ? ORDER BY identifier LIMIT ?",
        "SELECT DISTINCT identifier FROM gg_studio_casino_log WHERE identifier > ? ORDER BY identifier LIMIT ?",
        "SELECT DISTINCT identifier FROM gg_studio_casino_saves WHERE identifier > ? ORDER BY identifier LIMIT ?",
    }) do
        local found = identifiersIn(sql)

        if not found then return 0 end

        for _, id in ipairs(found) do
            if not seen[id:lower()] then
                seen[id:lower()] = true
                ids[#ids + 1] = id
            end
        end
    end

    local gone = {}

    for first = 1, #ids, PAGE do
        local page = slice(ids, first)
        local sql = ("SELECT `%s` AS id FROM `%s` WHERE `%s` IN (%s)"):format(idColumn, playerTable, idColumn, marks(#page))
        local ok, rows = pcall(MySQL.query.await, sql, page)

        if not ok or type(rows) ~= "table" then return 0 end

        local kept = {}

        for _, row in ipairs(rows) do
            if row.id ~= nil then kept[tostring(row.id):lower()] = true end
        end

        for _, id in ipairs(page) do
            if not kept[id:lower()] then gone[#gone + 1] = id end
        end
    end

    if #gone == 0 then return 0 end

    if #gone > MOST_GONE and #gone * 2 > #ids then
        gg.print.warn(("Casino records: %d of %d characters are not in %s, so none were removed. If those characters really are gone, delete their gg_studio_casino, gg_studio_casino_log and gg_studio_casino_saves rows by hand."):format(#gone, #ids, playerTable))

        return 0
    end

    for first = 1, #gone, PAGE do
        local page = slice(gone, first)

        for _, tableName in ipairs({ "gg_studio_casino", "gg_studio_casino_log", "gg_studio_casino_saves" }) do
            pcall(MySQL.update.await, ("DELETE FROM `%s` WHERE identifier IN (%s)"):format(tableName, marks(#page)), page)
        end
    end

    gg.print.log(("Casino records: removed %d deleted characters"):format(#gone))

    return #gone
end

local KEEP_DAYS = 30
local KEEP_LEAST = 7
local KEEP_MOST = 365
local BATCH = 5000
local DAY_MS = 24 * 60 * 60 * 1000

local function settingsRead()
    if type(settings) ~= "table" or type(settings.store) ~= "table" or type(settings.store.isReady) ~= "function" then return true end

    return settings.store.isReady() == true
end

function functions.KeepDays()
    local s = cfg and cfg.settings and cfg.settings.casino
    local days = tonumber(type(s) == "table" and s.keep_days or nil) or KEEP_DAYS

    return math.max(KEEP_LEAST, math.min(KEEP_MOST, math.floor(days)))
end

functions.KEEP_DAYS = settingsRead() and functions.KeepDays() or KEEP_MOST

AddEventHandler("gg_settings:ready", function()
    functions.KEEP_DAYS = functions.KeepDays()
end)

if type(settings) == "table" and type(settings.onChange) == "function" then
    settings.onChange(function(changed)
        for _, path in ipairs(type(changed) == "table" and changed or {}) do
            if path == "settings.casino.keep_days" then functions.KEEP_DAYS = functions.KeepDays() return end
        end
    end)
end

functions.prunes = functions.prunes or {}

local function prune(tableName, before, column)
    column = column or "created_at"

    local ok, row = pcall(MySQL.single.await, ("SELECT id FROM `%s` WHERE `%s` >= ? ORDER BY id LIMIT 1"):format(tableName, column), { before })

    if not ok then return 0 end

    local stop = row and tonumber(row.id)

    if not stop then
        local okLast, last = pcall(MySQL.scalar.await, ("SELECT MAX(id) FROM `%s`"):format(tableName))

        if not okLast or tonumber(last) == nil then return 0 end

        stop = tonumber(last) + 1
    end

    local gone = 0

    while true do
        local okDrop, count = pcall(MySQL.update.await, ("DELETE FROM `%s` WHERE id < ? ORDER BY id LIMIT %d"):format(tableName, BATCH), { stop })

        count = okDrop and tonumber(count) or 0
        gone = gone + count

        if count < BATCH then return gone end

        Wait(250)
    end
end

function functions.PruneTable(tableName, before, column)
    return prune(tableName, before, column)
end

local function pruneCashier(before)
    local gone = 0

    while true do
        local ok, count = pcall(MySQL.update.await, ("DELETE FROM gg_studio_casino_cashier WHERE created_at < ? AND state <> 'processing' LIMIT %d"):format(BATCH), { before })

        count = ok and tonumber(count) or 0
        gone = gone + count

        if count < BATCH then return gone end

        Wait(250)
    end
end

local SETTINGS_WAIT_MS = 60000

function functions.PruneLogs(now)
    local waited = 0

    while not settingsRead() and waited < SETTINGS_WAIT_MS do
        Wait(1000)
        waited = waited + 1000
    end

    if not settingsRead() then
        gg.print.warn("Casino records: the settings were not read yet, so no old rows were removed this time (tried again tomorrow or at the next start).")

        return 0
    end

    now = now or os.time()

    local keep = functions.KeepDays()

    functions.KEEP_DAYS = keep

    local before = now - keep * 86400
    local gone = 0

    for _, tableName in ipairs({ "gg_studio_casino_log", "gg_studio_casino_cage" }) do
        gone = gone + prune(tableName, before)
    end

    gone = gone + pruneCashier(before)

    for _, each in ipairs(functions.prunes) do
        local ok, count = pcall(each, before, now)

        if ok then
            gone = gone + (tonumber(count) or 0)
        else
            gg.print.error(("Casino records: %s"):format(tostring(count)))
        end
    end

    if gone > 0 then gg.print.log(("Casino records: removed %d rows older than %d days"):format(gone, keep)) end

    return gone
end

AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end

    MySQL.query.await([=[
    CREATE TABLE IF NOT EXISTS `gg_studio_global` (
        `id` INT(11) NOT NULL AUTO_INCREMENT,
        `script_id` VARCHAR(100) NOT NULL COLLATE 'utf8mb4_general_ci',
        `daily_time` INT(11) DEFAULT 0,
        PRIMARY KEY (`id`) USING BTREE
    )
    COLLATE='utf8mb4_general_ci'
    ENGINE=InnoDB
    ROW_FORMAT=DYNAMIC;
    ]=])

    local function safeQuery(sql, retries, delay)
        retries = retries or 5
        delay = delay or 1000

        for _ = 1, retries do
            local ok, result = pcall(function()
                return MySQL.query.await(sql)
            end)

            if ok and result then
                return result
            end

            Wait(delay)
        end

        return {}
    end

    local exists = safeQuery("SELECT script_id FROM gg_studio_global WHERE script_id = 'gg_casino'", 10, 3000)

    if not exists or #exists == 0 then
        MySQL.insert.await(
            "INSERT INTO gg_studio_global (script_id) VALUES (?)",
            { "gg_casino" }
        )
    end

    functions.EnsureSchema()

    CreateThread(function()
        local ok, err = pcall(functions.CleanupDeletedCharacters)

        if not ok then gg.print.error(("Casino records: %s"):format(tostring(err))) end

        while true do
            local pruned, why = pcall(functions.PruneLogs)

            if not pruned then gg.print.error(("Casino records: %s"):format(tostring(why))) end

            Wait(DAY_MS)
        end
    end)
end)
