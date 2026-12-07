local R = {}

casino.giftReceipts = R

local W = casino.wheel
local S = casino.wheels

R.ITEM = "gg_casino_receipt"
R.SHOWN = 30
R.SHOW_MS = 1000

local ready = false
local lastShown = {}

local SQL = {
    make = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_wheel_receipts` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `serial` VARCHAR(12) NOT NULL,
        `wheel` INT UNSIGNED NOT NULL DEFAULT 0,
        `wheel_name` VARCHAR(64) NOT NULL DEFAULT '',
        `kind` VARCHAR(8) NOT NULL DEFAULT 'main',
        `house` INT UNSIGNED NULL DEFAULT NULL,
        `owner` VARCHAR(64) NULL DEFAULT NULL,
        `business` VARCHAR(64) NOT NULL DEFAULT '',
        `ref` VARCHAR(16) NULL DEFAULT NULL,
        `prize` TEXT NOT NULL,
        `winner` VARCHAR(64) NOT NULL,
        `winner_name` VARCHAR(64) NOT NULL DEFAULT '',
        `won_at` INT UNSIGNED NOT NULL,
        `issued` TINYINT UNSIGNED NOT NULL DEFAULT 0,
        `redeemed_at` INT UNSIGNED NOT NULL DEFAULT 0,
        `redeemed_by` VARCHAR(64) NULL DEFAULT NULL,
        `redeemed_name` VARCHAR(64) NULL DEFAULT NULL,
        PRIMARY KEY (`id`),
        UNIQUE KEY `serial` (`serial`),
        KEY `wheel` (`wheel`),
        KEY `house` (`house`),
        KEY `owner` (`owner`)
    ) COLLATE utf8mb4_general_ci ENGINE=InnoDB]],
    insert = "INSERT INTO gg_studio_casino_wheel_receipts (serial, wheel, wheel_name, kind, house, owner, business, ref, prize, winner, winner_name, won_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
    get = "SELECT * FROM gg_studio_casino_wheel_receipts WHERE serial = ?",
    issue = "UPDATE gg_studio_casino_wheel_receipts SET issued = 1 WHERE serial = ? AND issued = 0",
    unissue = "UPDATE gg_studio_casino_wheel_receipts SET issued = 0 WHERE serial = ?",
    redeem = "UPDATE gg_studio_casino_wheel_receipts SET redeemed_at = ?, redeemed_by = ?, redeemed_name = ? WHERE serial = ? AND redeemed_at = 0",
}

local function decode(text)
    if type(text) ~= "string" or text == "" then return nil end

    local ok, out = pcall(json.decode, text)

    return ok and type(out) == "table" and out or nil
end

local function clip(value, most)
    return type(value) == "string" and value:sub(1, most) or ""
end

local LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

local function newSerial()
    local ok, hex = pcall(function() return exports[GetCurrentResourceName()]:randomHex(8) end)
    local out = {}

    for index = 1, 8 do
        local byte = ok and type(hex) == "string" and tonumber(hex:sub(index * 2 - 1, index * 2), 16) or math.random(0, 255)
        local at = byte % #LETTERS + 1

        out[index] = LETTERS:sub(at, at)
    end

    return table.concat(out)
end

function R.serialOf(value)
    if type(value) ~= "string" then return nil end

    value = value:upper():gsub("[%s%-]", "")

    if #value ~= 8 or value:find("[^" .. LETTERS .. "]") then return nil end

    return value
end

function R.pretty(serial)
    serial = tostring(serial or "")

    return #serial == 8 and (serial:sub(1, 4) .. "-" .. serial:sub(5, 8)) or serial
end

function R.stamp(place, wheel, prize)
    local out = {}

    for key, value in pairs(prize) do out[key] = value end

    local data = type(place) == "table" and type(place.data) == "table" and place.data or {}
    local from = { wheel = wheel and wheel.id or 0, wheel_name = W.nameOf(wheel and wheel.label), kind = "main", business = "", at = os.time() }

    if data.biz then
        local B = casino.bizWheels
        local row = B and B.rowOf and B.rowOf(wheel and wheel.id) or nil

        from.kind = "biz"
        from.owner = row and row.owner or nil
        from.business = row and row.owner_name or ""
    else
        local id, name = nil, nil

        if casino.slips and casino.slips.standsIn then id, name = casino.slips.standsIn(place) end

        if type(id) == "string" and id:sub(1, 1) == "p" then from.kind, from.house = "house", tonumber(id:sub(2)) end
        if type(id) == "string" and id:sub(1, 1) == "c" then from.house = tonumber(id:sub(2)) end

        from.business = name or ""
    end

    out.from = from

    return out
end

local function make(prize, identifier, winner)
    local from = type(prize.from) == "table" and prize.from or {}
    local snapshot = json.encode({ name = prize.name, desc = prize.desc, redeem = prize.redeem, image = prize.image })

    for _ = 1, 5 do
        local serial = newSerial()
        local ok, id = pcall(MySQL.insert.await, SQL.insert, {
            serial, tonumber(from.wheel) or 0, clip(from.wheel_name, 64), from.kind == "biz" and "biz" or from.kind == "house" and "house" or "main",
            tonumber(from.house), from.owner, clip(from.business, 64), prize.ref, snapshot, identifier, clip(winner, 64),
            tonumber(from.at) or os.time(),
        })

        if ok and id then return serial end
    end

    gg.print.error(("A gift receipt for %s was not written"):format(tostring(identifier)))

    return nil
end

local function metadataOf(serial, prize, winner)
    local from = type(prize.from) == "table" and prize.from or {}
    local at = tonumber(from.at) or os.time()

    return {
        serial = serial,
        wheel = tonumber(from.wheel),
        wheel_name = from.wheel_name,
        business = from.business,
        prize = prize.name,
        won_at = at,
        winner = winner,
        label = lang:get("receipt_label"),
        description = lang:get("receipt_description", prize.name or "?", from.wheel_name or "", R.pretty(serial), os.date("%Y-%m-%d", at)),
    }
end

function R.give(source, prize)
    if not ready or type(prize) ~= "table" or prize.kind ~= "service" then return false end

    local identifier = functions.Identifier(source)

    if not identifier then return false end

    local winner = functions.PlayerName(source) or ""

    if not R.serialOf(prize.serial) then
        local serial = make(prize, identifier, winner)

        if not serial then return false end

        prize.serial = serial
    end

    local ok, claimed = pcall(MySQL.update.await, SQL.issue, { prize.serial })

    if not ok then return false end
    if (tonumber(claimed) or 0) < 1 then return true end

    local metadata = metadataOf(prize.serial, prize, winner)
    local fits = true
    local okCarry, yes = pcall(gg.inventory.canCarryitem, source, { item = R.ITEM, count = 1, metadata = metadata })

    if okCarry and yes == false then fits = false end

    if fits then
        local okAdd, added = pcall(gg.inventory.addItem, source, { item = R.ITEM, count = 1, metadata = metadata })

        if okAdd and added ~= false and added ~= nil then return true end
    end

    MySQL.update.await(SQL.unissue, { prize.serial })

    return false
end

local function liveOf(row)
    local wheel = S.get and S.get(tonumber(row.wheel))

    if not wheel or type(row.ref) ~= "string" or row.ref == "" then return nil end

    local function find(prize)
        if type(prize) ~= "table" then return nil end
        if prize.kind == "service" and prize.ref == row.ref then return prize end

        if prize.kind == "mystery" and type(prize.box) == "table" then
            for _, entry in ipairs(prize.box) do
                local found = type(entry) == "table" and find(entry.prize)

                if found then return found end
            end
        end

        return nil
    end

    for _, segment in ipairs(wheel.segments or {}) do
        local found = type(segment) == "table" and find(segment.prize)

        if found then return found end
    end

    return nil
end

local function pictureOf(image, biz)
    image = W.serviceImage(image)

    if not image or not biz then return image end

    local B = casino.bizWheels
    local kept = B and B.cleanLogo and B.cleanLogo(image) or nil

    return kept ~= "" and kept or nil
end

function R.noteOf(serial, data)
    local ok, list = pcall(MySQL.query.await, SQL.get, { serial })
    local row = ok and type(list) == "table" and list[1] or nil

    data = type(data) == "table" and data or {}

    if not row then
        return {
            serial = R.pretty(serial), name = W.words(data.prize, 40) or "?", wheel = W.words(data.wheel_name, 64),
            business = W.words(data.business, 64), at = tonumber(data.won_at), winner = W.words(data.winner, 64), missing = true,
        }
    end

    local live = liveOf(row)
    local prize = live or decode(row.prize) or {}
    local biz = row.kind == "biz"

    return {
        serial = R.pretty(row.serial),
        name = W.words(prize.name, 40) or "?",
        desc = W.words(prize.desc, 200),
        redeem = W.words(prize.redeem, 200),
        image = pictureOf(prize.image, biz),
        wheel = W.words(row.wheel_name, 64),
        business = W.words(row.business, 64),
        at = tonumber(row.won_at),
        winner = W.words(row.winner_name, 64),
        redeemed = (tonumber(row.redeemed_at) or 0) > 0 and tonumber(row.redeemed_at) or nil,
        was = live == nil or nil,
    }
end

local function carries(source, serial)
    local ok, items = pcall(gg.inventory.getItems, source)

    if not ok or type(items) ~= "table" then return false end

    for _, entry in pairs(items) do
        if type(entry) == "table" and entry.name == R.ITEM then
            local data = type(entry.metadata) == "table" and entry.metadata or (type(entry.info) == "table" and entry.info) or nil

            if data and R.serialOf(data.serial) == serial then return true end
        end
    end

    return false
end

local function use(source, item)
    if type(item) ~= "table" or (item.name ~= nil and item.name ~= R.ITEM) then return end

    local data = type(item.metadata) == "table" and item.metadata or (type(item.info) == "table" and item.info) or {}
    local serial = R.serialOf(data.serial)

    if not serial or not ready then return end

    local now = GetGameTimer()

    if now - (lastShown[source] or 0) < R.SHOW_MS then return end

    lastShown[source] = now

    if not carries(source, serial) then return end

    TriggerClientEvent("gg_casino:receipt:show", source, R.noteOf(serial, data))
end

CreateThread(function()
    while true do
        local ok, done = pcall(gg.inventory.registerUsable, R.ITEM, use)

        if ok and done ~= false then return end

        Wait(5000)
    end
end)

AddEventHandler("playerDropped", function()
    lastShown[source] = nil
end)

local function workCasinoOf(row)
    local BZ = casino.business
    local id = tonumber(row.house)

    return id and BZ and BZ.rowById and BZ.rowById(id) or nil
end

function R.mayRedeem(source, identifier, row)
    if row.kind == "biz" then
        local B = casino.bizWheels
        local wheel = B and B.rowOf and B.rowOf(tonumber(row.wheel)) or nil

        if wheel and not wheel.gone then return B.roleOf(wheel, identifier) ~= nil end

        return row.owner == identifier
    end

    if row.kind == "house" then
        local O = casino.owners

        return row.house ~= nil and O and O.roleOf and O.roleOf(row.house, identifier) ~= nil or false
    end

    if S.staff(source) == true then return true end

    local c = workCasinoOf(row)

    return c ~= nil and casino.business.roleIn(source, c) ~= nil
end

local function viewOf(row, may)
    local prize = decode(row.prize) or {}

    return {
        serial = R.pretty(row.serial), prize = W.words(prize.name, 40) or "?", wheel = W.words(row.wheel_name, 64) or "",
        business = W.words(row.business, 64) or "", winner = W.words(row.winner_name, 64) or "", at = tonumber(row.won_at),
        redeemed = (tonumber(row.redeemed_at) or 0) > 0 and tonumber(row.redeemed_at) or nil,
        by = W.words(row.redeemed_name, 64), may = may or nil,
    }
end

local listWhere

function R.listFor(source, identifier, find)
    if not ready or type(identifier) ~= "string" then return nil end

    local B = casino.bizWheels
    local O = casino.owners
    local staff = S.staff(source) == true
    local wheels, houses = {}, {}

    for _, row in ipairs(B and B.mineOf and B.mineOf(identifier) or {}) do wheels[#wheels + 1] = row.wheel end
    for _, house in ipairs(O and O.housesOf and O.housesOf(identifier) or {}) do houses[#houses + 1] = house.id end

    local where, args = {}, {}

    if staff then
        where[1] = "1 = 1"
    else
        where[#where + 1] = "(kind = 'biz' AND owner = ?)"
        args[#args + 1] = identifier

        if #wheels > 0 then
            where[#where + 1] = ("(kind = 'biz' AND wheel IN (%s))"):format(("?,"):rep(#wheels):sub(1, -2))

            for _, id in ipairs(wheels) do args[#args + 1] = id end
        end

        if #houses > 0 then
            where[#where + 1] = ("(kind = 'house' AND house IN (%s))"):format(("?,"):rep(#houses):sub(1, -2))

            for _, id in ipairs(houses) do args[#args + 1] = id end
        end

        if #wheels == 0 and #houses == 0 then
            local ok, any = pcall(MySQL.scalar.await, "SELECT 1 FROM gg_studio_casino_wheel_receipts WHERE kind = 'biz' AND owner = ? LIMIT 1", { identifier })

            if not ok or not any then return nil end
        end
    end

    return listWhere(source, identifier, table.concat(where, " OR "), args, find)
end

function R.waitingFor(identifier)
    if not ready or type(identifier) ~= "string" or identifier == "" then return false end

    local ok, any = pcall(MySQL.scalar.await, "SELECT 1 FROM gg_studio_casino_wheel_receipts WHERE kind = 'biz' AND owner = ? AND redeemed_at = 0 LIMIT 1", { identifier })

    return ok and any ~= nil
end

local function casinoWhere(source, identifier, house, admin)
    house = tonumber(house)

    if not house or house == 0 then return nil end

    if house > 0 then
        local O = casino.owners
        local runs = O and O.roleOf and O.roleOf(house, identifier) ~= nil

        if not runs and S.staff(source) ~= true then return nil end

        return "kind = 'house' AND house = ?", house
    end

    local BZ = casino.business
    local c = BZ and BZ.pick and BZ.pick(source, house, admin) or nil

    if not c then return nil end

    return "kind = 'main' AND house = ?", c.id
end

function R.anyAt(source, identifier, house, admin)
    if not ready or type(identifier) ~= "string" then return false end

    local where, id = casinoWhere(source, identifier, house, admin)

    if not where then return false end

    local ok, any = pcall(MySQL.scalar.await, ("SELECT 1 FROM gg_studio_casino_wheel_receipts WHERE %s LIMIT 1"):format(where), { id })

    return ok and any ~= nil or false
end

function R.listAt(source, identifier, house, find, admin)
    if not ready or type(identifier) ~= "string" then return nil end

    local where, id = casinoWhere(source, identifier, house, admin)

    if not where then return nil end

    return listWhere(source, identifier, where, { id }, find)
end

function listWhere(source, identifier, where, args, find)
    local sql = ("SELECT * FROM gg_studio_casino_wheel_receipts WHERE (%s)"):format(where)
    local prefix = type(find) == "string" and find:upper():gsub("[%s%-]", "") or ""

    if prefix ~= "" then
        if #prefix > 8 or prefix:find("[^" .. LETTERS .. "]") then return {} end

        sql = sql .. " AND serial LIKE ?"
        args[#args + 1] = prefix .. "%"
    end

    sql = sql .. " ORDER BY id DESC LIMIT " .. R.SHOWN

    local ok, list = pcall(MySQL.query.await, sql, args)
    local out = {}

    if not ok or type(list) ~= "table" then return out end

    for _, row in ipairs(list) do out[#out + 1] = viewOf(row, R.mayRedeem(source, identifier, row)) end

    return out
end

function R.redeem(source, identifier, name, value)
    if not ready then return false, "gift_not_found" end

    local serial = R.serialOf(value)

    if not serial then return false, "gift_not_found" end

    local ok, list = pcall(MySQL.query.await, SQL.get, { serial })
    local row = ok and type(list) == "table" and list[1] or nil

    if not row then return false, "gift_not_found" end
    if not R.mayRedeem(source, identifier, row) then return false, "gift_not_yours" end
    if (tonumber(row.redeemed_at) or 0) > 0 then return false, "gift_already", os.date("%Y-%m-%d %H:%M", tonumber(row.redeemed_at)) end

    local okSet, changed = pcall(MySQL.update.await, SQL.redeem, { os.time(), identifier, clip(name, 64), serial })

    if not okSet or (tonumber(changed) or 0) < 1 then return false, "gift_already", os.date("%Y-%m-%d %H:%M") end

    if casino.log then
        local work = workCasinoOf(row)

        casino.log.add("casino.receipt", source, {
            identifier = identifier, receipt = R.pretty(serial), prize = clip((decode(row.prize) or {}).name, 120),
            winner = ("%s (%s)"):format(tostring(row.winner_name or ""), tostring(row.winner or "")),
            casino = work and work.name or (row.business ~= "" and row.business) or casino.log.casinoAt(source),
        })
    end

    return true, "gift_redeemed", R.pretty(serial)
end

CreateThread(function()
    while not casino.bizWheels or not casino.bizWheels.ACT do Wait(500) end

    local B = casino.bizWheels

    B.ACT.gifts = function(source, args, me)
        return { ok = true, gifts = R.listFor(source, me.identifier, args.find) or {} }
    end

    B.ACT.gift_redeem = function(source, args, me)
        local done, key, said = R.redeem(source, me.identifier, me.name, args.serial)

        return { ok = done, why = not done and key or nil, text = lang:get(key, said), gifts = R.listFor(source, me.identifier, args.find) or {} }
    end
end)

CreateThread(function()
    while not MySQL do Wait(100) end

    local ok, err = pcall(MySQL.query.await, SQL.make)

    if not ok then return gg.print.error(("Gift receipts: the table was not made: %s"):format(tostring(err))) end

    ready = true
end)
