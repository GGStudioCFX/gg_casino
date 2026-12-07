casino = casino or {}

local O = casino.owners

local S = {}

O.setups = S

S.MOST = 30
S.NAME_MOST = 32

local WHY = { seize = true, remove = true, picked = true, saved = true }

local CREATE = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_setups` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `house` INT UNSIGNED NOT NULL,
    `game` VARCHAR(64) NOT NULL,
    `name` VARCHAR(128) NULL DEFAULT NULL,
    `data` TEXT NOT NULL,
    `sig` VARCHAR(255) NOT NULL,
    `why` VARCHAR(16) NOT NULL,
    `who` VARCHAR(64) NULL DEFAULT NULL,
    `at` INT UNSIGNED NOT NULL,
    PRIMARY KEY (`id`),
    KEY `house` (`house`)
) COLLATE utf8mb4_general_ci ENGINE=InnoDB]]

local lists = {}
local loaded = false

local function decode(text)
    if type(text) ~= "string" or text == "" then return nil end

    local ok, value = pcall(json.decode, text)

    return ok and type(value) == "table" and value or nil
end

local function gameName(game)
    return lang:get(O.gameKey(game))
end

local function clean(game, setup)
    local kind = O.typeOf(game)

    if not kind then return nil end

    setup = type(setup) == "table" and setup or {}

    local out = {}
    local MS = casino.machines

    if kind == "machine" and type(setup.trim) == "string" and MS and MS.trimOf(setup.trim) then out.trim = MS.trimOf(setup.trim) end
    if kind == "table" and casino.looks then out.colors = casino.looks.clean(setup.colors) end

    local cap = math.floor(tonumber(setup.cap) or 0)

    if cap >= 1 then out.cap = cap end
    if setup.off == true then out.off = true end

    return out
end

local function sigOf(game, data)
    local parts = { game, data.trim or "-" }

    for _, part in ipairs(casino.looks and casino.looks.EVERY or {}) do
        parts[#parts + 1] = data.colors and data.colors[part] or "-"
    end

    parts[#parts + 1] = tostring(data.cap or 0)
    parts[#parts + 1] = data.off and "off" or "on"

    return table.concat(parts, "|"):sub(1, 255)
end

local function sort(list)
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at > b.at end

        return a.id > b.id
    end)
end

local function listOf(house)
    house = tonumber(house)

    if not house then return {} end

    lists[house] = lists[house] or {}

    return lists[house]
end

local function nameOf(text)
    if type(text) ~= "string" then return nil end

    text = text:gsub("[%c]", " "):gsub("[<>]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")

    if not utf8.len(text) then return nil end
    if utf8.len(text) > S.NAME_MOST then text = text:sub(1, utf8.offset(text, S.NAME_MOST + 1) - 1):gsub(" $", "") end

    return text ~= "" and text or nil
end

local function trim(list)
    while #list > S.MOST do
        local at = #list

        for index = #list, 2, -1 do
            if not list[index].name then
                at = index

                break
            end
        end

        local gone = table.remove(list, at)

        MySQL.query("DELETE FROM gg_studio_casino_setups WHERE id = ?", { gone.id })
    end
end

function S.keep(house, game, setup, why, who)
    house = tonumber(house)

    if not loaded or not house or not O.get(house) or not WHY[why] then return nil end

    local data = clean(game, setup)

    if not data then return nil end

    local list = listOf(house)
    local sig = sigOf(game, data)
    local now = os.time()

    who = type(who) == "string" and who ~= "" and who:sub(1, 64) or nil

    for _, row in ipairs(list) do
        if row.sig == sig then
            row.at, row.why, row.who = now, why, who

            MySQL.update("UPDATE gg_studio_casino_setups SET why = ?, who = ?, at = ? WHERE id = ?", { why, who or "", now, row.id })
            sort(list)

            return row
        end
    end

    local id = MySQL.insert.await(
        "INSERT INTO gg_studio_casino_setups (house, game, name, data, sig, why, who, at) VALUES (?, ?, NULL, ?, ?, ?, ?, ?)",
        { house, game, json.encode(data), sig, why, who or "", now }
    )

    if not id then return nil end

    local row = { id = id, house = house, game = game, data = data, sig = sig, why = why, who = who, at = now }

    table.insert(list, 1, row)
    sort(list)
    trim(list)

    return row
end

local function shown(row)
    return {
        id = row.id, game = row.game, type = O.typeOf(row.game), name = row.name, title = gameName(row.game),
        look = O.setupText(row.game, row.data), why = row.why, who = row.who, at = row.at,
        trim = row.data.trim, colors = row.data.colors, cap = row.data.cap, off = row.data.off == true,
    }
end

function S.listFor(house)
    local out = {}

    for _, row in ipairs(listOf(house)) do
        if O.typeOf(row.game) then out[#out + 1] = shown(row) end
    end

    return out
end

local function placesFor(identifier, only)
    local out = {}

    if not identifier then return out end

    if only ~= nil then
        only = tonumber(only)

        if only and O.canMove(O.roleOf(only, identifier)) then out[1] = only end

        return out
    end

    local home = O.homeIdOf(identifier)

    for _, each in ipairs(O.housesOf(identifier)) do
        if O.canMove(each.role) then out[#out + 1] = each.id end
    end

    table.sort(out, function(a, b)
        if (a == home) ~= (b == home) then return a == home end

        return a < b
    end)

    return out
end

function S.forPicker(identifier, kind, only)
    local houses = placesFor(identifier, only)
    local out = {}

    for _, house in ipairs(houses) do
        local row0 = O.get(house)

        for _, row in ipairs(listOf(house)) do
            if O.typeOf(row.game) == kind and O.forPlayers(row.game) and O.placeable(row.game) then
                local each = shown(row)

                each.house = house
                each.casino = #houses > 1 and row0 and row0.name or nil
                out[#out + 1] = each
            end
        end
    end

    return out
end

function S.forPlace(identifier, kind, id)
    id = math.tointeger(tonumber(id))

    if not id then return nil end

    for _, house in ipairs(placesFor(identifier)) do
        for _, row in ipairs(listOf(house)) do
            if row.id == id then
                if O.typeOf(row.game) ~= kind then return nil end

                return { game = row.game, data = row.data, house = house }
            end
        end
    end

    return nil
end

local function mayIn(source, house)
    local identifier = functions.Identifier(source)

    house = tonumber(house)

    if not identifier or not house or not O.get(house) then return nil, "phone_owner_not_yours" end
    if not O.canMove(O.roleOf(house, identifier)) then return nil, "phone_owner_not_yours" end

    return house
end

local function answerFor(house, extra)
    local out = { ok = true, house = house, setups = S.listFor(house) }

    for key, value in pairs(extra or {}) do out[key] = value end

    return out
end

function S.save(source, placeId)
    if not loaded then return nil, "phone_err_refused" end

    local place = casino.places.get(tonumber(placeId))
    local id = place and O.houseOf(place)

    if not place or not id then return nil, "phone_owner_gone" end

    local house, why = mayIn(source, id)

    if not house then return nil, why end

    local row = S.keep(house, place.kind, O.setupOf(place), "saved", functions.PlayerName(source))

    if not row then return nil, "phone_owner_failed" end
    if O.activity then O.activity.note(house, source, "setup_saved", 0, gameName(row.game)) end

    return answerFor(house, { saved = row.id })
end

local function rowIn(house, id)
    id = math.tointeger(tonumber(id))

    for index, row in ipairs(listOf(house)) do
        if row.id == id then return row, index end
    end

    return nil
end

function S.rename(source, house, id, name)
    if not loaded then return nil, "phone_err_refused" end

    local why

    house, why = mayIn(source, house)

    if not house then return nil, why end

    local row = rowIn(house, id)

    if not row then return nil, "phone_menu_setup_gone" end

    local named = nameOf(name)

    if named ~= row.name then
        row.name = named

        if named then
            MySQL.update("UPDATE gg_studio_casino_setups SET name = ? WHERE id = ?", { named, row.id })
        else
            MySQL.update("UPDATE gg_studio_casino_setups SET name = NULL WHERE id = ?", { row.id })
        end

        if O.activity then O.activity.note(house, source, "setup_renamed", 0, named or gameName(row.game)) end
    end

    return answerFor(house)
end

function S.drop(source, house, id)
    if not loaded then return nil, "phone_err_refused" end

    local why

    house, why = mayIn(source, house)

    if not house then return nil, why end

    local row, index = rowIn(house, id)

    if not row then return nil, "phone_menu_setup_gone" end

    table.remove(listOf(house), index)
    MySQL.query("DELETE FROM gg_studio_casino_setups WHERE id = ?", { row.id })

    if O.activity then O.activity.note(house, source, "setup_deleted", 0, row.name or gameName(row.game)) end

    return answerFor(house)
end

CreateThread(function()
    functions.WaitForSchema(30000)

    local ok, err = pcall(MySQL.query.await, CREATE)

    if not ok then gg.print.error(("Saved casino setups: the table was not made: %s"):format(tostring(err))) end

    local rows = MySQL.query.await("SELECT * FROM gg_studio_casino_setups ORDER BY at DESC, id DESC") or {}

    for _, row in ipairs(rows) do
        local data = decode(row.data)
        local house = tonumber(row.house)

        if data and house and type(row.game) == "string" then
            local list = listOf(house)
            local cleaned = clean(row.game, data)

            list[#list + 1] = {
                id = tonumber(row.id), house = house, game = row.game, name = nameOf(row.name), data = cleaned or data,
                sig = cleaned and sigOf(row.game, cleaned) or row.sig, why = WHY[row.why] and row.why or "saved", who = type(row.who) == "string" and row.who ~= "" and row.who or nil,
                at = tonumber(row.at) or 0,
            }
        end
    end

    for _, list in pairs(lists) do sort(list) end

    loaded = true
end)
