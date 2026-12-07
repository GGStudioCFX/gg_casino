casino = casino or {}

local BR = casino.bar
local P = casino.places

local last = {}
local own = {}
local loaded = false

BR.MOST_PRICE = 100000

local CREATE = [[CREATE TABLE IF NOT EXISTS `gg_studio_casino_bar_menu` (
    `casino` VARCHAR(32) NOT NULL,
    `item` VARCHAR(32) NOT NULL,
    `price` INT NOT NULL DEFAULT 0,
    `enabled` TINYINT(1) NOT NULL DEFAULT 1,
    `updated_at` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`casino`, `item`) USING BTREE
) COLLATE='utf8mb4_general_ci' ENGINE=InnoDB]]

local function money(source, account)
    local ok, amount = pcall(gg.framework.GetMoney, source, account)

    return ok and math.floor(tonumber(amount) or 0) or 0
end

local function take(source, account, dollars)
    local ok, paid = pcall(gg.framework.RemoveMoney, source, account, dollars, "casino-bar")

    return ok and paid ~= false
end

local function workOf(place)
    local BZ = casino.business

    return BZ and BZ.of and BZ.of(place) or nil
end

function BR.casinoMenu(c)
    local mine = c and own[tostring(c.id)] or nil
    local items = {}

    for _, item in ipairs(BR.menu()) do
        local set = mine and mine[item.id]

        items[#items + 1] = {
            id = item.id, kind = item.kind, price = set and set.price or item.price, on = not set or set.on,
            base = item.price, food = item.food, water = item.water,
        }
    end

    return { items = items, own = mine ~= nil and next(mine) ~= nil }
end

function BR.setCasinoMenu(c, rows, source)
    if not c or not c.id then return false, "bar_menu_bad" end
    if not loaded then return false, "cage_failed" end

    local id = tostring(c.id)
    local now = os.time()

    if type(rows) ~= "table" or #rows == 0 then
        local ok = pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_bar_menu WHERE casino = ?", { id })

        if not ok then return false, "cage_failed" end

        own[id] = nil

        return true
    end

    local sold, fresh = {}, {}

    for _, item in ipairs(BR.menu()) do sold[item.id] = true end

    for _, row in ipairs(rows) do
        local item = type(row) == "table" and tostring(row.id or "") or ""
        local price = tonumber(type(row) == "table" and row.price)

        if not sold[item] or not price or price ~= math.floor(price) or price < 0 or price > BR.MOST_PRICE then
            return false, "bar_menu_bad"
        end

        fresh[item] = { price = math.floor(price), on = row.on ~= false }
    end

    local ok, done = pcall(MySQL.transaction.await, (function()
        local queries = { { query = "DELETE FROM gg_studio_casino_bar_menu WHERE casino = ?", values = { id } } }

        for item, set in pairs(fresh) do
            queries[#queries + 1] = {
                query = "INSERT INTO gg_studio_casino_bar_menu (casino, item, price, enabled, updated_at) VALUES (?, ?, ?, ?, ?)",
                values = { id, item, set.price, set.on and 1 or 0, now },
            }
        end

        return queries
    end)())

    if not ok or done == false then return false, "cage_failed" end

    own[id] = fresh

    return true
end

function BR.hasBar(c)
    if not c or not c.id then return false end

    local BZ = casino.business

    for _, place in pairs(P.all()) do
        if place.kind == "bar" then
            local row = BZ and BZ.rowOf and BZ.rowOf(place)

            if row and row.id == c.id then return true end
        end
    end

    return false
end

function BR.menuAt(place)
    local c = workOf(place)
    local mine = c and own[tostring(c.id)] or nil
    local out = {}

    for _, item in ipairs(BR.menu()) do
        local set = mine and mine[item.id]

        if not set or set.on then
            local copy = {}

            for k, value in pairs(item) do copy[k] = value end

            if set then copy.price = set.price end

            out[#out + 1] = copy
        end
    end

    return out
end

local function soldAt(place, id)
    for _, item in ipairs(BR.menuAt(place)) do
        if item.id == id then return item end
    end

    return nil
end

local function refused(source, place)
    if not place or place.kind ~= "bar" then return "bar_gone" end
    if (place.bucket or 0) ~= (GetPlayerRoutingBucket(source) or 0) then return "bar_too_far" end
    if not functions.Near(source, place, BR.REACH + 1.0) then return "bar_too_far" end
    local shut, opens = casino.builder.closedText(place)

    if shut then return shut, opens end

    local BZ = casino.business

    if BZ and BZ.reasonOf and BZ.reasonOf(place) == "off" then return "bar_closed" end

    local barred, named = casino.bans.refuses(source, place)

    if barred then return barred, named end

    return nil
end

gg.rpc.handle("bar:menu", function(source, placeId)
    local place = P.get(tonumber(placeId))
    local why, named = refused(source, place)

    if why then return { ok = false, why = lang:get(why, named) } end

    local SL = casino.slips
    local found, name = pcall(function() return SL and SL.casinoName and SL.casinoName(place.id) end)
    name = found and type(name) == "string" and name ~= "" and name or nil

    return { ok = true, drinks = BR.menuAt(place), cash = money(source, "cash"), bank = money(source, "bank"), casino = name }
end)

gg.rpc.handle("bar:buy", function(source, placeId, itemId)
    local place = P.get(tonumber(placeId))
    local why, named = refused(source, place)

    if why then return { ok = false, why = lang:get(why, named) } end

    local now = os.time()

    if last[source] and now - last[source] < BR.WAIT then return { ok = false, why = lang:get("bar_wait") } end

    local item = soldAt(place, tostring(itemId or ""))

    if not item then return { ok = false, why = lang:get("bar_not_sold") } end

    local price = item.price

    if price > 0 then
        local account = money(source, "cash") >= price and "cash" or money(source, "bank") >= price and "bank" or nil

        if not account then return { ok = false, why = lang:get("bar_short", lang.money(price)) } end
        if not take(source, account, price) then return { ok = false, why = lang:get("bar_short", lang.money(price)) } end

        local BZ = casino.business

        if BZ and BZ.fee then pcall(BZ.fee, place, price) end
    end

    last[source] = now

    pcall(BR.feed, source, item.food, item.water)

    return { ok = true, drink = item, text = lang:get("bar_served", lang:get(("bar_item_%s"):format(item.id)), lang.money(price)) }
end)

AddEventHandler("playerDropped", function()
    last[source] = nil
end)

CreateThread(function()
    functions.WaitForSchema(30000)

    local ok, err = pcall(MySQL.query.await, CREATE)

    if not ok then
        gg.print.error(("Casino bar menu table: %s"):format(tostring(err)))

        return
    end

    for _, row in ipairs(MySQL.query.await("SELECT casino, item, price, enabled FROM gg_studio_casino_bar_menu") or {}) do
        local id = tostring(row.casino)

        if BR.ITEM[row.item] then
            own[id] = own[id] or {}
            own[id][row.item] = { price = math.floor(tonumber(row.price) or 0), on = tonumber(row.enabled) ~= 0 }
        end
    end

    loaded = true
end)
