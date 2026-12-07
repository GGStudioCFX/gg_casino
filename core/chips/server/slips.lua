casino = casino or {}

casino.slips = casino.slips or {}

local SL = casino.slips

local locks = {}
local paying = {}

local INSERT = [[
    INSERT IGNORE INTO gg_studio_casino_tickets (ticket, credits, amount, casino, game, place, printed_by, created_at, expires_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
]]

local REDEEM = [[
    UPDATE gg_studio_casino_tickets SET state = 'redeemed', spent_at = ?, spent_by = ?, spent_where = ?, paid_as = ?
    WHERE ticket = ? AND state = 'printed' AND spent_at = 0 AND (expires_at = 0 OR expires_at > ?)
]]

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

SL.ITEM = "gg_casino_ticket"
SL.DAYS = 0
SL.UNKNOWN = false

function SL.chipValue()
    return math.max(1, math.floor(tonumber((cfg.settings.cage or {}).chip_value) or 1))
end

function SL.item()
    local name = SL.ITEM

    if type(name) ~= "string" or name == "" then return nil end

    local ok, def = pcall(gg.inventory.getItemTable, name)

    if ok and def then return name end

    return nil
end

local function standsIn(placeId)
    local P = casino.places
    local place = type(placeId) == "table" and placeId or (tonumber(placeId) and P and P.get and P.get(tonumber(placeId)))

    if type(place) ~= "table" then return nil end

    local O = casino.owners or {}
    local B = casino.builder or {}
    local house = O.houseOf and O.houseOf(place)

    if house then
        local own = O.get and O.get(house)

        return "p" .. tostring(house), own and type(own.name) == "string" and own.name ~= "" and own.name or nil
    end

    if B.casinos and B.member then
        local list, byId = B.casinos()

        for _, c in ipairs(list) do
            if B.member(place, c, byId) then return "c" .. tostring(c.id), c.name end
        end
    end

    return nil
end

function SL.casinoName(placeId)
    local _, name = standsIn(placeId)

    return name or SL.anyCasino()
end

function SL.anyCasino()
    return lang and lang.strings and lang.strings.slip_casino_name or "Casino"
end

SL.standsIn = standsIn

function SL.venue(placeId, kept)
    local id, name = standsIn(placeId)

    if not id and type(kept) == "table" then id, name = kept.id, kept.name end

    name = name or SL.anyCasino()

    if casino.chips.free() then return "free", lang:get("slip_free_play", name) end

    return id or "main", name
end

function SL.paysAt(printed, venue)
    if printed == nil or printed == "" or printed == venue then return true end

    return printed == "main" and venue ~= "free"
end

function SL.commas(value)
    local text = tostring(whole(value))

    return (text:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

function SL.pretty(number)
    number = tostring(number or "")

    if #number ~= 18 then return number end

    return ("%s-%s-%s-%s-%s"):format(number:sub(1, 2), number:sub(3, 6), number:sub(7, 10), number:sub(11, 14), number:sub(15, 18))
end

function SL.number()
    local ok, hex = pcall(function() return exports[GetCurrentResourceName()]:randomHex(8) end)
    local value

    if ok and type(hex) == "string" and #hex >= 15 then
        value = tonumber(hex:sub(1, 15), 16)
    else
        value = math.random(0, 0x3fffffff) * 0x40000000 + math.random(0, 0x3fffffff)
    end

    return ("%018d"):format(value % 1000000000000000000)
end

local function expiry(now)
    local days = whole(SL.DAYS)

    return days > 0 and now + days * 86400 or 0
end

local function metadataOf(number, dollars, credits, from, at, name)
    return {
        id = number, casino = name, amount = dollars, credits = credits, game = from.game, machine = from.place, at = at,
        label = lang:get("slip_label"),
        description = lang:get("slip_description", name, lang.money(dollars), number:sub(-4), os.date("%Y-%m-%d", at)),
    }
end

function SL.print(source, identifier, dollars, credits, from)
    dollars, credits, from = whole(dollars), whole(credits), from or {}

    local item = SL.item()

    if not item or dollars < 1 then return nil end

    local now = os.time()
    local venue, name = SL.venue(from.place, from.kept)
    local number

    for _ = 1, 3 do
        local candidate = SL.number()
        local id = MySQL.insert.await(INSERT, { candidate, credits, dollars, venue, from.game or from.kind or "", whole(from.place), identifier or "", now, expiry(now) })

        if (tonumber(id) or 0) > 0 then number = candidate break end
    end

    if not number then return nil end

    local ok, added = pcall(gg.inventory.addItem, source, { item = item, count = 1, metadata = metadataOf(number, dollars, credits, from, now, name) })

    if ok and added ~= false then return number end

    MySQL.update.await("UPDATE gg_studio_casino_tickets SET state = 'void', spent_at = ?, spent_by = 'void' WHERE ticket = ?", { now, number })

    return nil
end

function SL.printNow(source, identifier, dollars, credits, from)
    dollars, credits, from = whole(dollars), whole(credits), from or {}

    local item = SL.item()

    if not item or dollars < 1 or not functions.Online(source) then return false end

    local now = os.time()
    local venue, name = SL.venue(from.place, from.kept)
    local number = SL.number()
    local ok, added = pcall(gg.inventory.addItem, source, { item = item, count = 1, metadata = metadataOf(number, dollars, credits, from, now, name) })

    if not ok or added == false then return false end

    MySQL.insert(INSERT, { number, credits, dollars, venue, from.game or from.kind or "", whole(from.place), identifier or "", now, expiry(now) })

    return true
end

local function slipOf(data, slot)
    local amount = whole(data.amount)

    if amount < 1 then amount = whole(data.credits) * SL.chipValue() end

    return { id = tostring(data.id), amount = amount, credits = whole(data.credits), at = tonumber(data.at) or 0, metadata = data, slot = tonumber(slot) }
end

function SL.carried(source)
    local item = SL.item()
    local out = {}

    if not item then return out end

    local ok, items = pcall(gg.inventory.getItems, source)

    if not ok or type(items) ~= "table" then return out end

    for _, entry in pairs(items) do
        if type(entry) == "table" and entry.name == item then
            local data = type(entry.metadata) == "table" and entry.metadata or (type(entry.info) == "table" and entry.info) or nil

            if data and data.id then out[#out + 1] = slipOf(data, entry.slot) end
        end
    end

    table.sort(out, function(a, b)
        if a.at ~= b.at then return a.at < b.at end

        return a.id < b.id
    end)

    return out
end

function SL.total(source)
    local sum = 0

    for _, slip in ipairs(SL.carried(source)) do sum = sum + slip.amount end

    return sum
end

function SL.peek(number)
    local row = MySQL.single.await("SELECT credits, amount FROM gg_studio_casino_tickets WHERE ticket = ?", { tostring(number) })

    if not row then return nil end

    local dollars = whole(row.amount)

    if dollars < 1 then dollars = whole(row.credits) * SL.chipValue() end

    return dollars
end

local function take(source, item, slip)
    local ok, removed = pcall(gg.inventory.removeItem, source, { item = item, count = 1, metadata = { id = slip.id }, slot = slip.slot })

    if ok and removed ~= false then
        SL.unshow(source, slip.id)

        return true
    end

    return false
end

local function rollback(number, at)
    MySQL.update.await(
        "UPDATE gg_studio_casino_tickets SET state = 'printed', spent_at = 0, spent_by = '', spent_where = '', paid_as = '' WHERE ticket = ? AND spent_at = ?",
        { number, at }
    )
end

local function redeem(source, item, number, where, as, pay)
    local carried

    for _, slip in ipairs(SL.carried(source)) do
        if slip.id == number then carried = slip break end
    end

    if not carried then return nil, "gone" end

    local identifier = functions.Identifier(source) or ""
    local now = os.time()
    local spot = ("%s:%d"):format(tostring(where.kind or ""), whole(where.place))
    local row = MySQL.single.await("SELECT credits, amount, casino, state, expires_at, spent_by, spent_at FROM gg_studio_casino_tickets WHERE ticket = ?", { number })

    if not row then
        if SL.UNKNOWN ~= true or carried.amount < 1 then
            take(source, item, carried)

            return nil, "unknown"
        end

        local id = MySQL.insert.await([[
            INSERT IGNORE INTO gg_studio_casino_tickets (ticket, credits, amount, state, printed_by, created_at, spent_by, spent_at, spent_where, paid_as)
            VALUES (?, ?, ?, 'redeemed', 'unknown', ?, ?, ?, ?, ?)
        ]], { number, carried.credits, carried.amount, now, identifier, now, spot, as })

        if (tonumber(id) or 0) < 1 then
            take(source, item, carried)

            return nil, "spent"
        end

        row = { amount = carried.amount }
    else
        if row.state == "void" or row.spent_by == "void" then
            take(source, item, carried)

            return nil, "void"
        end

        if (row.state or "printed") ~= "printed" or whole(row.spent_at) > 0 then
            take(source, item, carried)

            return nil, "spent"
        end

        if whole(row.expires_at) > 0 and whole(row.expires_at) <= now then return nil, "expired" end

        if not SL.paysAt(row.casino, (SL.venue(where.place))) then return nil, "elsewhere" end

        if (tonumber(MySQL.update.await(REDEEM, { now, identifier, spot, as, number, now })) or 0) < 1 then
            take(source, item, carried)

            return nil, "spent"
        end
    end

    local dollars = whole(row.amount)

    if dollars < 1 then dollars = whole(row.credits) * SL.chipValue() end

    if not take(source, item, carried) then
        rollback(number, now)

        return nil, "gone"
    end

    local token = { source = source, dollars = dollars }

    paying[token] = true

    local ok, paid = pcall(pay, dollars, token)

    paying[token] = nil

    if not ok or paid == false then
        if not ok then gg.print.error(("Slip %s could not be paid: %s"):format(number, tostring(paid))) end

        pcall(gg.inventory.addItem, source, { item = item, count = 1, metadata = carried.metadata })
        rollback(number, now)

        return nil, "unpaid"
    end

    return dollars
end

function SL.redeem(source, number, where, as, pay)
    local item = SL.item()

    number = tostring(number or "")

    if not item or number == "" then return nil, "gone" end
    if locks[number] then return nil, "busy" end

    locks[number] = true

    local ok, dollars, why = pcall(redeem, source, item, number, where or {}, as or "cash", pay)

    locks[number] = nil

    if not ok then
        gg.print.error(("Slip %s: %s"):format(number, tostring(dollars)))

        return nil, "unpaid"
    end

    return dollars, why
end

local SHOW_MS = 60000

local SHOW_NEAR = 100.0

local showing = {}

local function sendTo(players, source, slip)
    for target in pairs(players) do TriggerClientEvent("gg_casino:slips:shown", target, source, slip) end
end

local function newNear(source, held)
    local at = functions.PedCoords(source)
    local out = {}

    if not held.sent[source] then out[source] = true end

    if at then
        for _, player in ipairs(GetPlayers()) do
            local target = tonumber(player)

            if target and not held.sent[target] and functions.Distance(functions.PedCoords(target), at) <= SHOW_NEAR then out[target] = true end
        end
    end

    for target in pairs(out) do held.sent[target] = true end

    return out
end

function SL.unshow(source, number)
    local held = showing[source]

    if not held or (number and held.slip.id ~= tostring(number)) then return end

    showing[source] = nil
    sendTo(held.sent, source, nil)
end

local function printedOf(data)
    local slip = slipOf(data)
    local days = whole(SL.DAYS)

    return {
        id = slip.id,
        amount = slip.amount,
        casino = type(data.casino) == "string" and data.casino or "",
        at = slip.at,
        expires = days > 0 and slip.at > 0 and slip.at + days * 86400 or 0,
    }
end

local function use(source, row)
    local item = SL.item()

    if not item or type(row) ~= "table" or row.name ~= item then return end

    local data = type(row.metadata) == "table" and row.metadata or (type(row.info) == "table" and row.info) or {}

    if not data.id then return end

    local held = showing[source]

    if held and held.slip.id == tostring(data.id) then return SL.unshow(source) end

    for _, slip in ipairs(SL.carried(source)) do
        if slip.id == tostring(data.id) then
            local printed = printedOf(slip.metadata)
            local held = { slip = printed, ends = GetGameTimer() + SHOW_MS, sent = showing[source] and showing[source].sent or {} }

            showing[source] = held
            sendTo(held.sent, source, printed)
            sendTo(newNear(source, held), source, printed)

            return
        end
    end
end

local usable = {}

CreateThread(function()
    while true do
        local item = SL.item()

        if item and not usable[item] then
            local ok, done = pcall(gg.inventory.registerUsable, item, use)

            usable[item] = ok and done ~= false or nil
        end

        local now = GetGameTimer()
        local gone, near = {}, {}

        for source, held in pairs(showing) do
            if now >= held.ends or not functions.Online(source) then gone[#gone + 1] = source else near[#near + 1] = source end
        end

        for _, source in ipairs(gone) do SL.unshow(source) end

        for _, source in ipairs(near) do
            local held = showing[source]

            if held then sendTo(newNear(source, held), source, held.slip) end
        end

        Wait(5000)
    end
end)

local WHO_GAP = 10000
local askedAt = {}

RegisterNetEvent("gg_casino:slips:who", function()
    local source = source
    local now = GetGameTimer()

    if askedAt[source] and now - askedAt[source] < WHO_GAP then return end

    askedAt[source] = now

    for holder, held in pairs(showing) do
        held.sent[source] = true
        TriggerClientEvent("gg_casino:slips:shown", source, holder, held.slip)
    end
end)

RegisterNetEvent("gg_casino:slips:away", function()
    SL.unshow(source)
end)

AddEventHandler("playerDropped", function()
    askedAt[source] = nil
    SL.unshow(source)
end)

local SPENT_BATCH = 5000

function SL.pruneSpent(before)
    if SL.UNKNOWN then return 0 end

    local gone = 0

    while true do
        local ok, count = pcall(MySQL.update.await, ("DELETE FROM gg_studio_casino_tickets WHERE state IN ('redeemed', 'void') AND spent_at > 0 AND spent_at < ? LIMIT %d"):format(SPENT_BATCH), { before })

        count = ok and tonumber(count) or 0
        gone = gone + count

        if count < SPENT_BATCH then return gone end

        Wait(250)
    end
end

functions.prunes = functions.prunes or {}

table.insert(functions.prunes, SL.pruneSpent)

CreateThread(function()
    functions.WaitForSchema()

    MySQL.update.await("UPDATE gg_studio_casino_tickets SET state = IF(spent_by = 'void', 'void', 'redeemed') WHERE state = 'printed' AND spent_at > 0")
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for token in pairs(paying) do
        if not token.paid and functions.Online(token.source) then
            local account = token.account == "bank" and "bank" or "cash"

            if token.due then
                if token.due > 0 then pcall(gg.framework.AddMoney, token.source, account, token.due, "casino-slip") end
            else
                pcall(casino.payouts.give, token.source, account, token.dollars, "casino-slip")
            end
        end
    end

    paying = {}
end)
