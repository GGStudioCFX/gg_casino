casino = casino or {}

casino.washing = casino.washing or {}

local WA = casino.washing

local RESOURCE = GetCurrentResourceName()
local TRIES = 5
local COVER = 10
local NEAR = 40.0
local KEEP_DAYS = 7
local ACCOUNT = "black"
local DEFAULT_ITEM = "black_money"

local WORTH = { markedbills = true }

local SQL = {
    hand = [[
        UPDATE gg_studio_casino
        SET dirty = IF(dirty_day = ?, dirty, 0) + ?, dirty_day = ?, washing = washing + ?
        WHERE identifier = ? AND (? = 0 OR IF(dirty_day = ?, dirty, 0) + ? <= ?)
    ]],
    wash = "UPDATE gg_studio_casino SET held = held + ?, washing = washing - ? WHERE identifier = ? AND washing = ?",
    back = "UPDATE gg_studio_casino SET washing = 0 WHERE identifier = ? AND washing = ?",
    unback = "UPDATE gg_studio_casino SET washing = washing + ? WHERE identifier = ?",
    front = "SELECT bets, washed FROM gg_studio_casino_fronts WHERE casino = ? AND day = ?",
    bet = [[
        INSERT INTO gg_studio_casino_fronts (casino, day, bets, washed) VALUES (?, ?, ?, 0)
        ON DUPLICATE KEY UPDATE bets = bets + ?
    ]],
    cover = [[
        UPDATE gg_studio_casino_fronts SET washed = washed + ?
        WHERE casino = ? AND day = ? AND washed + ? <= FLOOR(bets * ? / 100)
    ]],
    uncover = "UPDATE gg_studio_casino_fronts SET washed = GREATEST(0, washed - ?) WHERE casino = ? AND day = ?",
    prune = "DELETE FROM gg_studio_casino_fronts WHERE day < ?",
}

local clean = {}
local seen = {}
local sources = {}
local holding = {}

local function whole(value)
    value = tonumber(value)

    if not value or value ~= value or value == math.huge or value == -math.huge then return 0 end

    return math.max(0, math.floor(value))
end

local function changed(result)
    return (tonumber(result) or 0) > 0
end

local function free()
    return casino.chips ~= nil and casino.chips.free ~= nil and casino.chips.free() == true
end

local function cage()
    return cfg and cfg.settings and cfg.settings.cage or {}
end

local function today()
    return casino.limits.today()
end

local function chipValue()
    return casino.slips and casino.slips.chipValue and casino.slips.chipValue() or 1
end

local function touch(identifier)
    seen[identifier] = (seen[identifier] or 0) + 1
    clean[identifier] = nil
end

function WA.on()
    return cage().dirty == true and not free()
end

function WA.cut()
    local cut = tonumber(cage().dirty_cut)

    if cut == nil then cut = 20 end

    return math.min(90, whole(cut))
end

function WA.limit()
    local limit = cage().dirty_daily

    if limit == nil then return 25000 end

    return whole(limit)
end

local function netOf(gross)
    return gross - gross * WA.cut() // 100
end

local function dirtyOn(row, day)
    return row and whole(row.dirty_day) == day and whole(row.dirty) or 0
end

local function tabOf(identifier)
    return whole((casino.payouts.read(identifier) or {}).washing)
end

local function itemOf()
    local name = cage().dirty_item

    if type(name) ~= "string" or name == "" then name = DEFAULT_ITEM end

    local inv = gg.inventory

    if not (inv and inv.getItemTable) then return nil end

    local function known(item)
        local ok, def = pcall(inv.getItemTable, item)

        return ok and def ~= nil
    end

    if known(name) then return name end

    if name == DEFAULT_ITEM and known("markedbills") then return "markedbills" end

    return nil
end

local function worthOf(metadata)
    if type(metadata) ~= "table" then return nil end

    local worth = whole(metadata.worth)

    if worth < 1 and type(metadata.info) == "table" then worth = whole(metadata.info.worth) end

    return worth > 0 and worth or nil
end

local function carried(source)
    local item = itemOf()

    if not item then
        local ok, amount = pcall(gg.framework.GetMoney, source, ACCOUNT)

        return { total = ok and whole(amount) or 0 }
    end

    local out = { item = item, rows = {}, total = 0, bags = false }
    local ok, items = pcall(gg.inventory.getItems, source)

    for _, row in pairs(ok and type(items) == "table" and items or {}) do
        if type(row) == "table" and row.name == item then
            local count = whole(row.count or row.amount)
            local metadata = row.metadata or row.info
            local worth = worthOf(metadata)

            if count > 0 then
                out.rows[#out.rows + 1] = { slot = row.slot, count = count, metadata = metadata, worth = worth }
                out.total = out.total + count * (worth or 1)

                if worth then out.bags = true end
            end
        end
    end

    return out
end

local function planOf(have, most)
    if most < 1 then return {}, 0 end

    if not have.item then
        local n = math.min(have.total, most)

        return n > 0 and { { count = n } } or {}, n
    end

    local rows = {}

    for _, row in ipairs(have.rows) do rows[#rows + 1] = row end

    table.sort(rows, function(a, b) return (a.worth or 0) > (b.worth or 0) end)
    local parts, left = {}, most

    for _, row in ipairs(rows) do
        local each = row.worth or 1
        local n = math.min(row.count, left // each)

        if n > 0 then
            parts[#parts + 1] = { row = row, count = n }
            left = left - n * each
        end
    end

    return parts, most - left
end

local function giveParts(source, item, parts)
    for _, part in ipairs(parts) do
        if item then
            local row = part.row

            pcall(gg.inventory.addItem, source, { item = item, count = part.count, metadata = row.worth and row.metadata or nil })
        else
            pcall(gg.framework.AddMoney, source, ACCOUNT, part.count, "casino-dirty")
        end
    end
end

local function takeParts(source, item, parts)
    local taken = {}

    for _, part in ipairs(parts) do
        local ok, done

        if item then
            local row = part.row

            ok, done = pcall(gg.inventory.removeItem, source, { item = item, count = part.count, slot = row.slot, metadata = row.worth and functions.MatchMeta(row.metadata) or nil })
        else
            ok, done = pcall(gg.framework.RemoveMoney, source, ACCOUNT, part.count, "casino-dirty")
        end

        if not ok or not done then
            giveParts(source, item, taken)

            return false
        end

        taken[#taken + 1] = part
    end

    return true
end

local function giveDirty(source, dollars)
    local item = itemOf()

    if not item then
        local ok, paid = pcall(gg.framework.AddMoney, source, ACCOUNT, dollars, "casino-dirty")

        return ok and paid ~= false
    end

    local data = { item = item, count = dollars }

    if WORTH[item] or carried(source).bags then data = { item = item, count = 1, metadata = { worth = dollars } } end

    local ok, given = pcall(gg.inventory.addItem, source, data)

    return ok and given ~= false
end

local function hold(source, item, parts)
    local token = function() giveParts(source, item, parts) end

    holding[token] = true

    return token
end

local function let(token)
    holding[token] = nil
end

function WA.handIn(source, identifier, dollars)
    if not WA.on() then return nil, "cage_dirty_off" end

    local have = carried(source)

    if have.total < 1 then return nil, "cage_dirty_none" end

    local limit, day = WA.limit(), today()
    local room = limit == 0 and have.total or math.max(0, limit - dirtyOn(casino.payouts.read(identifier), day))

    if room < 1 then return nil, "cage_dirty_day", lang.money(limit) end

    local parts, gross = planOf(have, math.min(whole(dollars), have.total, room))

    if gross < 1 then return nil, whole(dollars) > 0 and have.bags and "cage_dirty_bags" or "cage_dirty_none" end
    if not takeParts(source, have.item, parts) then return nil, "cage_failed" end

    local token = hold(source, have.item, parts)
    local net = netOf(gross)

    if not changed(MySQL.update.await(SQL.hand, { day, gross, day, net, identifier, limit, day, gross, limit })) then
        let(token)
        giveParts(source, have.item, parts)

        return nil, "cage_dirty_day", lang.money(limit)
    end

    let(token)
    touch(identifier)
    sources[identifier] = source

    return gross, net
end

function WA.takeBack(source, identifier)
    for _ = 1, TRIES do
        local tab = tabOf(identifier)

        if tab < 1 then return nil, "cage_dirty_nothing" end

        if changed(MySQL.update.await(SQL.back, { identifier, tab })) then
            touch(identifier)

            if not giveDirty(source, tab) then
                MySQL.update.await(SQL.unback, { tab, identifier })
                touch(identifier)

                return nil, "cage_no_room"
            end

            return tab
        end
    end

    return nil, "cage_busy"
end

function WA.walletOf(source, row)
    local washing = whole(row and row.washing)

    if not WA.on() then
        if washing < 1 then return nil end

        return { off = true, have = 0, washing = washing, cut = WA.cut() }
    end

    local have = carried(source)
    local limit = WA.limit()

    return {
        have = have.total, washing = washing, cut = WA.cut(), bags = have.bags or nil,
        room = limit > 0 and math.max(0, limit - dirtyOn(row, today())) or nil,
    }
end

function WA.carries(source)
    if not WA.on() then return 0 end

    return carried(source).total
end

local function sourceOf(identifier)
    local known = sources[identifier]

    if known and functions.Online(known) and functions.Identifier(known) == identifier then return known end

    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if source and functions.Identifier(source) == identifier then
            sources[identifier] = source

            return source
        end
    end

    sources[identifier] = nil

    return nil
end

local BETS_MS = 5000

local betsDue = {}

local function noteBets(front, day, dollars)
    if GetResourceState(RESOURCE) == "stopping" then return MySQL.update(SQL.bet, { front, day, dollars, dollars }) end

    local days = betsDue[front] or {}

    days[day] = (days[day] or 0) + dollars
    betsDue[front] = days
end

local function writeBets(only, final)
    local rows = {}

    for front, days in pairs(betsDue) do
        if only == nil or front == only then
            for day, dollars in pairs(days) do rows[#rows + 1] = { front, day, dollars } end
        end
    end

    for _, row in ipairs(rows) do
        local days = betsDue[row[1]]

        days[row[2]] = nil

        if not next(days) then betsDue[row[1]] = nil end
    end

    for _, row in ipairs(rows) do
        local args = { row[1], row[2], row[3], row[3] }

        if final then
            MySQL.update(SQL.bet, args)
        else
            local ok, changed = pcall(MySQL.update.await, SQL.bet, args)

            if not ok or changed == nil then
                local days = betsDue[row[1]] or {}

                days[row[2]] = (days[row[2]] or 0) + row[3]
                betsDue[row[1]] = days
            end
        end
    end
end

function WA.writeBets()
    writeBets()
end

local function frontOf(place, identifier)
    local O = casino.owners
    local house = O and O.houseOf and O.houseOf(place)

    if house then return "p:" .. house, O.roleOf ~= nil and O.roleOf(house, identifier) ~= nil end

    local B = casino.business
    local c = B and B.of and B.of(place)

    if not c then return nil, false end

    local source = sourceOf(identifier)

    if not source then return "w:" .. tostring(c.id), true end

    return "w:" .. tostring(c.id), B.roleIn(source, c) ~= nil
end

local function washBet(identifier, dollars)
    if clean[identifier] then return 0 end

    for _ = 1, TRIES do
        local mark = seen[identifier]
        local tab = tabOf(identifier)

        if tab < 1 then
            if seen[identifier] == mark then clean[identifier] = true end

            return 0
        end

        local n = math.min(tab, dollars)

        if changed(MySQL.update.await(SQL.wash, { n, n, identifier, tab })) then
            if n == tab then
                if seen[identifier] == mark then clean[identifier] = true end

                local source = sourceOf(identifier)

                if source then functions.Notify(source, "dirty_clean", "success") end
            end

            return n
        end
    end

    return 0
end

function WA.settled(identifier, entry)
    if not WA.on() or type(identifier) ~= "string" or type(entry) ~= "table" then return 0 end

    local placeId = tonumber(entry.place)

    if not placeId or placeId < 1 then return 0 end

    local place = casino.places.get(placeId)

    if not place then return 0 end

    local PK = casino.poker

    if PK and ((PK.isPoker and PK.isPoker(place.kind)) or (PK.KINDS and PK.KINDS[entry.game])) then return 0 end

    local O = casino.owners
    local dollars = whole(entry.dollars)

    if dollars < 1 then
        local stake = whole(entry.stake)
        local machine = O and O.houseOf and O.houseOf(place) and O.typeOf and O.typeOf(place.kind) == "machine"

        dollars = machine and stake or stake * chipValue()
    end

    if dollars < 1 then return 0 end

    local front, own = frontOf(place, identifier)

    if own then return 0 end

    if front then noteBets(front, today(), dollars) end

    return washBet(identifier, dollars)
end

local function atFront(source, front)
    local kind, id = tostring(front):match("^(%a):(.+)$")
    local ped = functions.PedCoords(source)

    if not ped then return false end

    local bucket = GetPlayerRoutingBucket(source) or 0

    if kind == "w" then
        local B = casino.business
        local row = B and B.rowAt and B.rowAt(ped.x, ped.y, ped.z, bucket)

        return row ~= nil and tostring(row.id) == id
    end

    if kind == "p" then
        for _, place in ipairs(casino.owners.placesOf(tonumber(id))) do
            if whole(place.bucket) == bucket and functions.Distance(ped, place) <= NEAR then return true end
        end
    end

    return false
end

local function coverOf(front, day)
    if betsDue[front] then writeBets(front) end

    local row = MySQL.single.await(SQL.front, { front, day })

    if not row then return 0 end

    return math.max(0, whole(row.bets) * COVER // 100 - whole(row.washed))
end

function WA.frontView(source, front)
    if not WA.on() then return nil end

    return { room = coverOf(front, today()), have = carried(source).total, cut = WA.cut(), here = atFront(source, front) }
end

function WA.front(source, front, dollars, credit)
    if not WA.on() then return nil, "phone_owner_wash_off" end
    if not atFront(source, front) then return nil, "phone_owner_wash_there" end

    local day = today()
    local room = coverOf(front, day)

    if room < 1 then return nil, "phone_owner_wash_cover" end

    local have = carried(source)

    if have.total < 1 then return nil, "phone_owner_wash_none" end

    local parts, gross = planOf(have, math.min(whole(dollars), room, have.total))

    if gross < 1 then return nil, have.bags and "phone_owner_wash_bags" or "phone_owner_wash_none" end
    if not takeParts(source, have.item, parts) then return nil, "phone_owner_wash_none" end

    local token = hold(source, have.item, parts)

    if not changed(MySQL.update.await(SQL.cover, { gross, front, day, gross, COVER })) then
        let(token)
        giveParts(source, have.item, parts)

        return nil, "phone_owner_wash_cover"
    end

    local net = netOf(gross)
    local ok, put = pcall(credit, net)

    if not ok or put == false then
        MySQL.update.await(SQL.uncover, { gross, front, day })
        let(token)
        giveParts(source, have.item, parts)

        return nil, "phone_err_refused"
    end

    let(token)

    return gross, net
end

function WA.adminOf(row)
    return { washing = whole(row and row.washing), dirty = dirtyOn(row, today()), on = WA.on() }
end

function WA.clear(identifier)
    for _ = 1, TRIES do
        local tab = tabOf(identifier)

        if tab < 1 then return 0 end

        if changed(MySQL.update.await(SQL.back, { identifier, tab })) then
            touch(identifier)
            clean[identifier] = true

            return tab
        end
    end

    return 0
end

CreateThread(function()
    if functions.WaitForSchema and functions.WaitForSchema(30000) then
        MySQL.update(SQL.prune, { today() - KEEP_DAYS })
    end
end)

CreateThread(function()
    while true do
        Wait(BETS_MS)

        if next(betsDue) then
            local ok, err = pcall(writeBets)

            if not ok then gg.print.error(("Fronts' bets not saved: %s"):format(tostring(err))) end
        end
    end
end)

CreateThread(function()
    AddEventHandler("onResourceStop", function(resource)
        if resource ~= RESOURCE then return end

        writeBets(nil, true)
    end)
end)

AddEventHandler("playerDropped", function()
    local identifier = functions.Identifier(source)

    if identifier and sources[identifier] == source then sources[identifier] = nil end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= RESOURCE then return end

    for token in pairs(holding) do pcall(token) end

    holding = {}
end)
