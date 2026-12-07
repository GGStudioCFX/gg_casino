casino = casino or {}

local P = casino.phone

local A = {}
P.accounts = A

local CHARSET = "COLLATE='utf8mb4_general_ci' ENGINE=InnoDB ROW_FORMAT=DYNAMIC"

local TABLE = [[
    CREATE TABLE IF NOT EXISTS `gg_studio_casino_accounts` (
        `identifier` VARCHAR(100) NOT NULL,
        `username` VARCHAR(16) NULL DEFAULT NULL,
        `name_key` VARCHAR(16) NULL DEFAULT NULL,
        `hidden` TINYINT NOT NULL DEFAULT 0,
        `renamed_at` INT NOT NULL DEFAULT 0,
        `wagered` BIGINT NOT NULL DEFAULT 0,
        `won` BIGINT NOT NULL DEFAULT 0,
        `biggest` BIGINT NOT NULL DEFAULT 0,
        `rounds` INT NOT NULL DEFAULT 0,
        `created_at` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`identifier`) USING BTREE,
        UNIQUE KEY `unique_name` (`name_key`)
    )
]]

A.LEAST, A.MOST = 3, 16
A.RENAME_S = 7 * 24 * 3600
local HIDDEN_GAP_MS = 1000

local RESERVED = {
    hidden = true, house = true, casino = true, admin = true, staff = true, support = true, system = true,
    server = true, owner = true, moderator = true, dealer = true, cashier = true, anonymous = true,
}

local held = {}
local owners = {}
local claiming = {}

local ready = false

local function free()
    return casino.chips.free()
end

function A.clean(text)
    if type(text) ~= "string" or #text < A.LEAST or #text > A.MOST then return nil end
    if text:find("[^%w_]") then return nil end

    return text
end

local function ownerOf(key)
    local ok, owner = pcall(MySQL.scalar.await, "SELECT identifier FROM gg_studio_casino_accounts WHERE name_key = ?", { key })

    return ok and owner or nil
end

local function taken(key, identifier)
    if RESERVED[key] then return true end
    if claiming[key] and claiming[key] ~= identifier then return true end

    local owner = ownerOf(key)

    return owner ~= nil and owner ~= identifier
end

function A.suggest(source, identifier)
    local base = tostring(functions.PlayerName(source, "") or ""):gsub("[^%w_]", ""):sub(1, A.MOST - 2)

    if #base < A.LEAST then base = "Player" end

    if not taken(base:lower(), identifier) then return base end

    for _ = 1, 6 do
        local name = base .. tostring(math.random(10, 99))

        if not taken(name:lower(), identifier) then return name end
    end

    return nil
end

function A.of(identifier)
    local record = held[identifier]

    if record then return record end

    local row

    if ready then
        local ok, found = pcall(MySQL.single.await, [[
            SELECT username, hidden, renamed_at, wagered, won, biggest, rounds FROM gg_studio_casino_accounts WHERE identifier = ?
        ]], { identifier })

        row = ok and type(found) == "table" and found or nil
    end

    if held[identifier] then return held[identifier] end

    row = row or {}
    record = {
        identifier = identifier, name = row.username, hidden = tonumber(row.hidden) == 1,
        renamed = math.floor(tonumber(row.renamed_at) or 0),
        wagered = math.floor(tonumber(row.wagered) or 0), won = math.floor(tonumber(row.won) or 0),
        biggest = math.floor(tonumber(row.biggest) or 0), rounds = math.floor(tonumber(row.rounds) or 0),
    }

    if ready then held[identifier] = record end

    return record
end

function A.whose(source)
    return owners[source]
end

function A.publicName(identifier)
    local record = held[identifier]

    if not record or record.hidden then return nil end

    return record.name
end

local function waitOf(record)
    if not record.name or record.renamed <= 0 then return 0 end

    return math.max(0, record.renamed + A.RENAME_S - os.time())
end

function A.view(identifier, source)
    local record = A.of(identifier)

    if source then owners[source] = identifier end

    local view = {
        name = record.name, hidden = record.hidden, wait = waitOf(record),
        stats = { wagered = record.wagered, won = record.won, biggest = record.biggest, rounds = record.rounds },
    }

    if not record.name and source then
        if record.suggest == nil then record.suggest = A.suggest(source, identifier) or false end

        view.suggest = record.suggest or nil
    end

    return view
end

local function renamed(identifier)
    local name = A.publicName(identifier)

    if P.feed then pcall(P.feed.rename, identifier, name) end
    if P.duels then pcall(P.duels.rename, identifier, name) end
    if P.crash then pcall(P.crash.rename, identifier, name) end
end

function A.record(identifier, stake, payout)
    local record = held[identifier]

    if record then
        record.wagered, record.won = record.wagered + stake, record.won + payout
        record.rounds = record.rounds + 1
        record.biggest = math.max(record.biggest, payout)
    end

    if free() or not ready then return end

    pcall(MySQL.update, [[
        INSERT INTO gg_studio_casino_accounts (identifier, wagered, won, biggest, rounds, created_at) VALUES (?, ?, ?, ?, 1, ?)
        ON DUPLICATE KEY UPDATE wagered = wagered + VALUES(wagered), won = won + VALUES(won),
            biggest = GREATEST(biggest, VALUES(biggest)), rounds = rounds + 1
    ]], { identifier, stake, payout, payout, os.time() })
end

P.on("account", "read", function(source)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end

    return { ok = true, account = A.view(identifier, source) }
end)

P.on("account_name", "account", function(source, args)
    local identifier = functions.Identifier(source)

    if not identifier then return P.no("phone_err_refused") end
    if not ready then return P.no("phone_err_refused") end

    local name = A.clean(args.name)

    if not name then return P.no("phone_err_name") end

    local key = name:lower()
    local record = A.of(identifier)

    if record.name == name then return { ok = true, account = A.view(identifier, source) } end

    local change = record.name ~= nil and record.name:lower() ~= key

    if change and waitOf(record) > 0 then
        local refused = P.no("phone_err_name_wait")

        refused.wait = waitOf(record)

        return refused
    end

    if taken(key, identifier) then return P.no("phone_err_name_taken") end

    claiming[key] = identifier

    local stamp = change and os.time() or record.renamed

    pcall(MySQL.insert.await, "INSERT IGNORE INTO gg_studio_casino_accounts (identifier, created_at) VALUES (?, ?)", { identifier, os.time() })

    local ok, changed = pcall(MySQL.update.await,
        "UPDATE gg_studio_casino_accounts SET username = ?, name_key = ?, renamed_at = ? WHERE identifier = ?",
        { name, key, stamp, identifier })

    if claiming[key] == identifier then claiming[key] = nil end

    if not ok or (tonumber(changed) or 0) < 1 then return P.no("phone_err_name_taken") end

    record.name, record.renamed, record.suggest = name, stamp, nil

    renamed(identifier)

    return { ok = true, account = A.view(identifier, source) }
end)

P.on("account_hidden", "account", function(source, args)
    local identifier = functions.Identifier(source)

    if not identifier or type(args.hidden) ~= "boolean" then return P.no("phone_err_choice") end
    if not ready then return P.no("phone_err_refused") end
    if not P.gap(source, "hidden", HIDDEN_GAP_MS) then return P.no("phone_err_slow") end

    local record = A.of(identifier)

    local ok = pcall(MySQL.update.await, [[
        INSERT INTO gg_studio_casino_accounts (identifier, hidden, created_at) VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE hidden = VALUES(hidden)
    ]], { identifier, args.hidden and 1 or 0, os.time() })

    if not ok then return P.no("phone_err_refused") end

    record.hidden = args.hidden

    renamed(identifier)

    return { ok = true, account = A.view(identifier, source) }
end)

function A.dropped(source)
    local identifier = owners[source]

    owners[source] = nil

    if not identifier then return end

    for _, other in pairs(owners) do
        if other == identifier then return end
    end

    held[identifier] = nil
end

CreateThread(function()
    functions.WaitForSchema(30000)

    local ok, err = pcall(MySQL.query.await, (TABLE:gsub("%)%s*$", ") " .. CHARSET)))

    if not ok then
        gg.print.error(("Phone accounts table: %s"):format(tostring(err)))

        return
    end

    ready = true
end)
