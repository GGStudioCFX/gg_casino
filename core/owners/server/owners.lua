casino = casino or {}

local O = casino.owners
local P = casino.places
local MS = casino.machines

local casinos = {}
local owned = {}
local pending = {}
local short = {}
local busy = {}
local ious = {}
local iouDirty = {}
local loaded = false

local SAVE_MS = 5000
local SHORT_CODE = 40
local CODES = { short = SHORT_CODE, off = 41 }

local function tell(source, key, status, ...)
    functions.Notify(source, key, status or "error", ...)
end

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

local function decode(text)
    if type(text) ~= "string" or text == "" then return {} end

    local ok, value = pcall(json.decode, text)

    return ok and type(value) == "table" and value or {}
end

local function gameName(game)
    return lang:get(O.gameKey(game))
end

local SOFTWARE_REASON = "casino-software"
local REPAINT_REASON = "casino-repaint"

function O.money(value)
    return lang.money(whole(value))
end

function O.bankOf(source)
    local ok, amount = pcall(gg.framework.GetMoney, source, "bank")

    return ok and whole(amount) or 0
end

function O.charge(source, dollars, reason)
    local ok, paid = pcall(gg.framework.RemoveMoney, source, "bank", dollars, reason or SOFTWARE_REASON)

    return ok and paid ~= false
end

function O.refund(source, dollars, reason)
    local ok, paid = pcall(gg.framework.AddMoney, source, "bank", dollars, reason or SOFTWARE_REASON)

    if not ok or paid == false then
        gg.print.error(("Player casinos: could not pay $%d back to %s's bank"):format(dollars, tostring(source)))
    end
end

gg.rpc.handle("owners:bank", function(source)
    return O.bankOf(source)
end)

function O.get(id)
    return casinos[tonumber(id)]
end

function O.list()
    local out = {}

    for id, house in pairs(casinos) do out[#out + 1] = { id = id, name = house.name, money = house.money } end

    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

function O.ready()
    return loaded
end

function O.roleOf(id, identifier)
    local house = casinos[tonumber(id)]

    if not house or not identifier then return nil end
    if house.owner == identifier then return "owner" end

    local role = house.staff[identifier]

    return (role == "manager" or role == "attendant") and role or nil
end

function O.housesOf(identifier)
    local out = {}

    if not identifier then return out end

    for id in pairs(casinos) do
        local role = O.roleOf(id, identifier)

        if role then out[#out + 1] = { id = id, role = role } end
    end

    return out
end

function O.open(identifier, name)
    local now = os.time()
    local id = MySQL.insert.await(
        "INSERT INTO gg_studio_casino_owned (owner, name, money, staff, taken, paid, created_at, updated_at) VALUES (?, ?, 0, '{}', 0, 0, ?, ?)",
        { identifier, name, now, now }
    )

    if not id then return nil end

    casinos[id] = { id = id, owner = identifier, name = name, money = 0, staff = {}, taken = 0, paid = 0, upkeep = 0 }
    owned[identifier] = owned[identifier] or id

    if O.orders and O.orders.adopt and owned[identifier] == id then O.orders.adopt(identifier, id) end

    return casinos[id]
end

function O.homeIdOf(identifier)
    local id = identifier and owned[identifier]

    if id and casinos[id] then return id end
    if not identifier then return nil end

    for _, house in pairs(casinos) do
        if house.staff[identifier] == "manager" then return house.id end
    end

    return nil
end

local function homeOf(source, identifier)
    local id = O.homeIdOf(identifier)

    if id then return casinos[id] end

    return O.open(identifier, functions.PlayerName(source))
end

function O.home(source)
    local identifier = functions.Identifier(source)

    return identifier and loaded and homeOf(source, identifier) or nil
end

function O.placesOf(id)
    local tag, out = O.PREFIX .. tostring(id), {}

    for _, place in pairs(P.all()) do
        if place.owner == tag then out[#out + 1] = place end
    end

    return out
end

CreateThread(function()
    functions.WaitForSchema(30000)

    local rows = MySQL.query.await("SELECT * FROM gg_studio_casino_owned") or {}

    for _, row in ipairs(rows) do
        casinos[row.id] = {
            id = row.id, owner = row.owner, name = row.name, money = tonumber(row.money) or 0, staff = decode(row.staff),
            taken = tonumber(row.taken) or 0, paid = tonumber(row.paid) or 0, upkeep = tonumber(row.upkeep) or 0,
        }

        if not owned[row.owner] or row.id < owned[row.owner] then owned[row.owner] = row.id end
    end

    loaded = true

    while not P.ready() do Wait(500) end

    for id in pairs(casinos) do O.check(id) end
end)

local function save(id, final)
    local due = pending[id]

    if not due then return end

    pending[id] = nil

    local query = "UPDATE gg_studio_casino_owned SET money = money + ?, taken = taken + ?, paid = paid + ?, upkeep = upkeep + ?, updated_at = ? WHERE id = ?"
    local args = { due.money, due.taken, due.paid, due.upkeep, os.time(), id }

    if final or GetResourceState(GetCurrentResourceName()) == "stopping" then return MySQL.update(query, args) end

    local ok, changed = pcall(MySQL.update.await, query, args)

    if ok and changed ~= nil then return end

    local again = pending[id] or { money = 0, taken = 0, paid = 0, upkeep = 0 }

    again.money, again.taken, again.paid, again.upkeep = again.money + due.money, again.taken + due.taken, again.paid + due.paid, again.upkeep + due.upkeep
    pending[id] = again
end

local payIous

local function moved(house, money, taken, paid, upkeep)
    upkeep = upkeep or 0

    house.money = house.money + money
    house.taken = house.taken + taken
    house.paid = house.paid + paid
    house.upkeep = (house.upkeep or 0) + upkeep

    local due = pending[house.id] or { money = 0, taken = 0, paid = 0, upkeep = 0 }

    due.money, due.taken, due.paid, due.upkeep = due.money + money, due.taken + taken, due.paid + paid, due.upkeep + upkeep
    pending[house.id] = due

    if GetResourceState(GetCurrentResourceName()) == "stopping" then return save(house.id) end

    if money > 0 and ious[house.id] and ious[house.id][1] then payIous(house) end
end

local function leastBet(kind)
    local bets = MS.betsOf(kind, 1, nil, nil, true)
    local E = casino.slotEngine
    local def = E and E.games and E.games[kind]

    return (bets[1] and bets[1].bet or 1) * math.max(1, math.floor(tonumber(def and def.UNITS) or 1))
end

local function chipValue()
    return casino.slips and casino.slips.chipValue and tonumber(casino.slips.chipValue()) or 1
end

local function free()
    return casino.chips ~= nil and casino.chips.free ~= nil and casino.chips.free() == true
end

function O.needOf(id, with, places)
    local rates = O.bankRates()
    local machines, tables = 0, 0
    local withId = type(with) == "table" and with.id or nil

    local function count(kind)
        if O.isTable(kind) then
            tables = tables + 1
        elseif MS.isMachine(kind) then
            machines = machines + 1
        end
    end

    for _, place in ipairs(places or O.placesOf(id)) do
        if place.id ~= withId and not O.closed(place) then count(place.kind) end
    end

    if type(with) == "table" then count(with.kind) elseif type(with) == "string" then count(with) end

    return machines * rates.machine + tables * rates.table, machines, tables
end

function O.funded(id, with, places)
    local house = casinos[tonumber(id)]

    if not house then return false end
    if free() then return true end
    if ious[house.id] and ious[house.id][1] then return false end

    return house.money >= 0 and house.money >= O.needOf(house.id, with, places)
end

function O.running(id)
    return O.needOf(id) > 0 and O.funded(id)
end

function O.blocks(id, with)
    return O.running(id) and not O.funded(id, with)
end

function O.covers(id, _bet)
    return casinos[tonumber(id)] ~= nil
end

local function leastTable(kind)
    local row = cfg.games and cfg.games[kind]
    local def = casino.games and casino.games.get and casino.games.get(kind)
    local chips = tonumber(row and row.minBet) or (def and def.limits and tonumber(def.limits.min)) or 1

    return math.max(1, math.floor(math.max(1, chips) * chipValue()))
end

function O.leastOf(kind, id)
    local least = O.isTable(kind) and leastTable(kind) or leastBet(kind)
    local needs = id and O.needOf(id) or O.bankNeedOf(kind)

    return least, needs
end

function O.closed(place)
    if type(place) ~= "table" then place = P.get(place) end

    return place ~= nil and type(place.data) == "table" and type(place.data.off) == "table"
end

function O.reasonOf(place, _funded)
    local id = O.houseOf(place)

    if not id then return casino.business and casino.business.reasonOf and casino.business.reasonOf(place) or nil end
    if O.closed(place) then return "off" end

    return nil
end

function O.short(place, funded)
    local reason = O.reasonOf(place, funded)

    short[place.id] = reason

    return reason ~= nil
end

function O.oosPage(on, place)
    local id = type(place) == "table" and place.id or tonumber(place)

    return { t = "oos", on = on == true, code = CODES[id and short[id]] or SHORT_CODE }
end

function O.check(id)
    id = tonumber(id)

    if not id or not casinos[id] then return end

    local places = O.placesOf(id)
    local funded = O.funded(id, nil, places)

    for _, place in ipairs(places) do
        local was = short[place.id]

        O.short(place, funded)

        local now = short[place.id]

        if now ~= was and MS.isMachine(place.kind) then
            for seat = 1, (P.KINDS[place.kind].seats or 1) do MS.page(place.id, seat, O.oosPage(now ~= nil, place)) end
        end
    end

    if O.upkeep and O.upkeep.checked then O.upkeep.checked(id, funded) end
    if O.warnings and O.warnings.checked then O.warnings.checked(id) end
end

function O.take(id, amount, placeId)
    local house = casinos[tonumber(id)]

    amount = whole(amount)

    if not house or amount < 1 then return end

    moved(house, amount, amount, 0)

    if placeId and O.ledger then O.ledger.note(placeId, house.id, amount, 0) end

    O.check(house.id)
end

function O.pay(id, amount, placeId, identifier, bank)
    local house = casinos[tonumber(id)]

    amount = whole(amount)

    if not house or amount < 1 then return amount end

    local now = math.min(amount, math.max(0, math.floor(house.money)))

    moved(house, -now, 0, amount)

    if placeId and O.ledger then O.ledger.note(placeId, house.id, 0, amount) end
    if now < amount then O.owe(house, identifier, amount - now, bank) end

    O.check(house.id)

    return now
end

local IOU_SAVE = "casino_iou"
local iousLoaded = false

local function onlineAs(identifier)
    for _, player in ipairs(GetPlayers()) do
        local target = tonumber(player)

        if target and functions.Identifier(target) == identifier then return target end
    end

    return nil
end

local function stopping()
    return GetResourceState(GetCurrentResourceName()) == "stopping"
end

local function writeIous(identifier)
    local list = {}

    for id, entries in pairs(ious) do
        for _, entry in ipairs(entries) do
            if entry.identifier == identifier then
                list[#list + 1] = { house = id, dollars = entry.dollars, bank = entry.bank, at = entry.at }
            end
        end
    end

    if #list == 0 then
        return pcall(MySQL.update, "DELETE FROM gg_studio_casino_saves WHERE identifier = ? AND save = ?", { identifier, IOU_SAVE })
    end

    pcall(MySQL.update, [[
        INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE data = VALUES(data), updated_at = VALUES(updated_at)
    ]], { identifier, IOU_SAVE, json.encode({ list = list }), os.time() })
end

local function flushIous()
    if not iousLoaded or not next(iouDirty) then return end

    local due = {}

    for identifier in pairs(iouDirty) do due[#due + 1] = identifier end

    iouDirty = {}

    for _, identifier in ipairs(due) do writeIous(identifier) end
end

function O.owes(id)
    local total = 0

    for _, entry in ipairs(ious[tonumber(id)] or {}) do total = total + entry.dollars end

    return total
end

function O.owe(house, identifier, dollars, bank)
    if type(house) ~= "table" then house = casinos[tonumber(house)] end

    dollars = whole(dollars)

    if not house or type(identifier) ~= "string" or dollars < 1 then return end

    local list = ious[house.id] or {}
    local entry = nil

    ious[house.id] = list
    bank = bank == true or nil

    for _, each in ipairs(list) do
        if each.identifier == identifier and each.bank == bank then entry = each break end
    end

    if entry then
        entry.dollars = entry.dollars + dollars
    else
        list[#list + 1] = { identifier = identifier, dollars = dollars, bank = bank, at = os.time() }
    end

    iouDirty[identifier] = true

    if stopping() then return flushIous() end

    gg.print.log(("Player casinos: casino %d could not cover $%d of a win; it owes it to %s"):format(house.id, dollars, identifier))

    local winner = onlineAs(identifier)
    local owner = onlineAs(house.owner)

    if winner then tell(winner, "owners_iou_owed", "info", house.name, O.money(dollars)) end
    if owner and owner ~= winner and O.alerts and O.alerts.on(house.owner) then tell(owner, "owners_iou_owner", "error", O.money(O.owes(house.id))) end

    local name = winner and functions.PlayerName(winner) or nil

    if name then (entry or list[#list]).name = name end
    if O.activity then O.activity.note(house.id, nil, "iou", dollars, name or "") end

    if casino.log then
        local after = (entry or list[#list]).dollars

        casino.log.money("casino.iou", winner, { identifier = identifier, name = name, kind = "owed", amount = dollars, owed = casino.log.change(after - dollars, after), casino = house.name })
    end
end

payIous = function(house)
    local list = ious[house.id]
    local MM = casino.machineMoney
    local paid = {}

    if not MM or not MM.owe then return end

    while list and list[1] and house.money >= 1 do
        local entry = list[1]
        local part = math.min(entry.dollars, math.floor(house.money))

        entry.dollars = entry.dollars - part

        if entry.dollars < 1 then table.remove(list, 1) end

        iouDirty[entry.identifier] = true
        paid[#paid + 1] = { identifier = entry.identifier, dollars = part, bank = entry.bank, name = entry.name, left = math.max(0, entry.dollars) }

        moved(house, -part, 0, 0)
    end

    if list and not list[1] then ious[house.id] = nil end
    if not paid[1] then return end

    CreateThread(function()
        for _, each in ipairs(paid) do
            MM.owe(each.identifier, each.dollars, each.bank and MM.OWED_BANK or nil)

            local winner = onlineAs(each.identifier)

            if O.activity then
                O.activity.note(house.id, nil, "iou_paid", each.dollars, winner and functions.PlayerName(winner) or each.name or "")
            end

            if casino.log then
                casino.log.money("casino.iou", winner, {
                    identifier = each.identifier, name = not winner and each.name or nil, kind = "paid", amount = each.dollars,
                    owed = casino.log.change(each.left + each.dollars, each.left), casino = house.name,
                })
            end

            if winner then
                tell(winner, "owners_iou_paid", "success", house.name, O.money(each.dollars))
                MM.payOwed(winner, each.identifier)
            end
        end

        flushIous()
    end)

    O.check(house.id)
end

CreateThread(function()
    while not loaded do Wait(500) end

    local rows = MySQL.query.await("SELECT identifier, data FROM gg_studio_casino_saves WHERE save = ?", { IOU_SAVE }) or {}
    local touched = {}

    for _, row in ipairs(rows) do
        local data = decode(row.data)

        for _, item in ipairs(type(data.list) == "table" and data.list or {}) do
            local id, dollars = tonumber(type(item) == "table" and item.house), whole(type(item) == "table" and item.dollars)

            if id and casinos[id] and dollars > 0 then
                ious[id] = ious[id] or {}
                table.insert(ious[id], { identifier = row.identifier, dollars = dollars, bank = item.bank == true or nil, at = tonumber(item.at) or 0 })
                touched[id] = true
            end
        end
    end

    iousLoaded = true

    for id in pairs(touched) do
        table.sort(ious[id], function(a, b) return a.at < b.at end)
        O.check(id)
    end

    flushIous()
end)

casino.seats.guards = casino.seats.guards or {}

function O.blockOwnPlay()
    return (cfg.settings.casino or {}).block_own_play == true
end

table.insert(casino.seats.guards, function(source, place)
    if not O.blockOwnPlay() or free() or place.kind == "holdem" then return nil end
    if not MS.isMachine(place.kind) and not O.isTable(place.kind) then return nil end

    local identifier = functions.Identifier(source)

    if not identifier then return nil end

    local house = O.houseOf(place)

    if house then return O.roleOf(house, identifier) and "owners_own_floor" or nil end

    local BZ = casino.business
    local c = BZ and BZ.of and BZ.of(place)

    if c and BZ.roleIn and BZ.roleIn(source, c) then return "owners_own_floor" end

    return nil
end)

function O.settleTable(id, place, source, stake, payout, owed)
    local house = casinos[tonumber(id)]

    stake, payout = whole(stake), whole(payout)

    if not house or type(place) ~= "table" or (stake == 0 and payout == 0) then return end

    moved(house, stake - payout + math.min(whole(owed), payout), stake, payout)

    if O.ledger then
        O.ledger.note(place.id, house.id, stake, payout)

        if payout > 0 and source then O.ledger.win(source, place, stake, payout, house.id) end
    end

    O.check(house.id)
end

function O.refuseTable(place, _stake)
    local id = O.houseOf(place)

    if not id then return nil end
    if not O.on() then return "owners_off" end
    if O.closed(place) then return "business_place_off" end

    return nil
end

function O.deposit(id, amount)
    local house = casinos[tonumber(id)]

    amount = math.floor(tonumber(amount) or 0)

    if not house or amount == 0 then return false end

    moved(house, amount, 0, 0)
    O.check(house.id)

    return true
end

function O.bill(id, dollars, placeId, quiet)
    local house = casinos[tonumber(id)]

    dollars = whole(dollars)

    if not house or dollars < 1 then return false end

    moved(house, -dollars, 0, 0, dollars)

    if placeId and O.ledger then O.ledger.note(placeId, house.id, 0, 0, dollars) end
    if not quiet then O.check(house.id) end

    return true
end

function O.keepData(place)
    local ok, changed = pcall(MySQL.update.await, "UPDATE gg_studio_casino_places SET data = ? WHERE id = ?", { json.encode(place.data), place.id })

    return ok and (tonumber(changed) or 0) > 0
end

local CAP_MS = 1500
local capAt = {}

local function workPlace(place)
    local BZ = casino.business

    return BZ ~= nil and BZ.runs ~= nil and BZ.runs(place) == true
end

local function hardOf(place)
    return O.houseOf(place) and O.hardCap(place.kind) or nil
end

function O.capOf(place)
    if type(place) ~= "table" or not (O.houseOf(place) or workPlace(place)) then return nil end

    local hard = hardOf(place)
    local own = type(place.data) == "table" and tonumber(place.data.cap) or nil

    own = own and own >= 1 and math.floor(own) or nil

    local CO = O.cashout
    local limit = CO and CO.capOf and CO.capOf(place) or nil
    local out = nil

    for _, value in ipairs({ hard or false, own or false, limit or false }) do
        if value and (out == nil or value < out) then out = value end
    end

    return out
end

O.BUFFER_DEFAULT = 10000

function O.betBuffer()
    local s = cfg and cfg.settings and cfg.settings.owners or {}
    local value = tonumber(s.bet_buffer)

    return math.max(0, math.floor(value or O.BUFFER_DEFAULT))
end

function O.moneyOf(place)
    if type(place) ~= "table" or free() then return nil end

    local money = nil
    local id = O.houseOf(place)

    if id then
        local house = casinos[tonumber(id)]

        if not house then return nil end

        money = house.money
    elseif workPlace(place) then
        local BZ = casino.business
        local c = BZ.of and BZ.of(place)
        local account = c and BZ.accountOf and BZ.accountOf(c)

        money = account and account.money or 0
    else
        return nil
    end

    return math.max(0, O.betBuffer(), math.floor(tonumber(money) or 0))
end

function O.moneyCapOf(place)
    local money = O.moneyOf(place)

    if not money then return nil end

    local W = O.warnings
    local times = W and W.timesOf and math.floor(tonumber(W.timesOf(place)) or 0) or 0

    if times < 1 then return nil end

    return math.floor(money / times)
end

function O.betCapOf(place)
    local cap, money = O.capOf(place), O.moneyCapOf(place)

    if cap and money then return math.min(cap, money) end

    return cap or money
end

function O.mostAt(place, least, most, chips)
    local cap = O.betCapOf(place)

    if not cap or not most then return most end
    if chips then cap = math.floor(cap / math.max(1, chipValue())) end

    return math.max(least or 1, math.min(most, cap))
end

local function ladder(least, most)
    local out, seen = {}, {}

    local function add(value)
        value = math.floor(value)

        if value >= least and value <= most and not seen[value] then
            seen[value] = true
            out[#out + 1] = value
        end
    end

    add(least)

    local base = 1

    while base <= most do
        for _, step in ipairs({ 1, 2, 5 }) do add(base * step) end

        base = base * 10
    end

    add(most)
    table.sort(out)

    return out
end

function O.capSteps(place)
    local kind = type(place) == "table" and O.typeOf(place.kind) or nil
    local hard = type(place) == "table" and hardOf(place) or nil

    if kind == "machine" then
        local steps, seen = {}, {}

        local E = casino.slotEngine
        local def = E and E.games and E.games[place.kind]
        local units = math.max(1, math.floor(tonumber(def and def.UNITS) or 1))

        for _, entry in ipairs(MS.betsOf(place.kind, 1, hard, nil, true)) do
            local step = entry.bet * units

            if not seen[step] then
                seen[step] = true
                steps[#steps + 1] = step
            end
        end

        table.sort(steps)

        if not steps[1] then return nil end

        return { least = steps[1], most = steps[#steps], steps = steps }
    end

    if kind ~= "table" then return nil end

    local def = casino.games and casino.games.get and casino.games.get(place.kind)
    local tuned = cfg.games and cfg.games[place.kind]
    local least = math.max(1, math.floor(tonumber(tuned and tuned.minBet) or (def and def.limits and tonumber(def.limits.min)) or 1))
    local most = math.max(least, math.floor(tonumber(tuned and tuned.maxBet) or (def and def.limits and tonumber(def.limits.max)) or least))
    local value = math.max(1, chipValue())

    if hard then most = math.max(least, math.min(most, math.floor(hard / value))) end
    local steps = {}

    for index, chips in ipairs(ladder(least, most)) do steps[index] = chips * value end

    return { least = least * value, most = most * value, steps = steps }
end

function O.setCap(place, cap)
    local limits = O.capSteps(place)

    if not limits then return nil, "phone_owner_failed" end

    local value = nil

    cap = math.floor(tonumber(cap) or 0)

    if cap > 0 and cap < limits.most then
        for _, step in ipairs(limits.steps) do
            if step == cap then value = cap end
        end

        if not value then return nil, "phone_owner_cap_bad" end
    end

    if (type(place.data) == "table" and tonumber(place.data.cap) or nil) == value then return true, value end

    local now = GetGameTimer()

    if capAt[place.id] and now - capAt[place.id] < CAP_MS then return nil, "phone_err_slow" end

    capAt[place.id] = now

    if type(place.data) ~= "table" then place.data = {} end

    local was = place.data.cap

    place.data.cap = value

    if not O.keepData(place) then
        place.data.cap = was

        return nil, "phone_owner_failed"
    end

    if MS.capChanged then MS.capChanged(place.id) end

    return true, value
end

CreateThread(function()
    while true do
        Wait(SAVE_MS)

        local ids = {}

        for id in pairs(pending) do ids[#ids + 1] = id end

        for _, id in ipairs(ids) do save(id) end

        flushIous()
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    local ids = {}

    for id in pairs(pending) do ids[#ids + 1] = id end

    for _, id in ipairs(ids) do save(id, true) end

    flushIous()
end)

function O.crateOf(game, look)
    look = MS.lookOf(game, look)

    local name = gameName(game)

    return {
        game = game, family = look.family, trim = look.trim, stool = look.stool, topper = look.topper,
        label = lang:get("owners_crate_label", name),
        description = lang:get("owners_crate_text", name),
    }
end

function O.giveItem(source, item, metadata)
    local ok, added = pcall(gg.inventory.addItem, source, { item = item, count = 1, metadata = metadata })

    return ok and added == true
end

function O.setupOf(place)
    local data = type(place) == "table" and type(place.data) == "table" and place.data or {}
    local kind = type(place) == "table" and O.typeOf(place.kind) or nil
    local out = {}

    if kind == "machine" and MS.LOOKS[place.kind] then out.trim = MS.lookOf(place.kind, data, place.model).trim end
    if kind == "table" and O.paintable(place.kind, place.model) then out.colors = casino.looks.clean(data.colors) end

    local cap = tonumber(data.cap)

    if cap and cap >= 1 then out.cap = math.floor(cap) end

    local off = data.off

    if type(off) == "table" and not off.unpaid and not off.bank and off.by ~= "upkeep" and off.by ~= "bank" then out.off = true end

    return out
end

function O.setupText(kind, setup)
    if type(setup) ~= "table" then return nil end

    local parts = {}

    local trim = type(setup.trim) == "string" and MS.trimOf(setup.trim) or nil
    local names = casino.builder and casino.builder.TRIM_NAMES

    if trim then
        parts[#parts + 1] = lang:get("owners_item_trim", names and names[trim] or trim:upper())
    end

    local colors = casino.looks and casino.looks.clean(setup.colors)

    if colors and colors.felt and colors.body and colors.chairs then
        local function named(part)
            local preset = casino.looks.preset(part, colors[part])

            return preset and lang:get("builder_ui_colour_" .. preset.id) or colors[part]:upper()
        end

        parts[#parts + 1] = lang:get("owners_item_colours", named("felt"), named("body"), named("chairs"))
    end

    if tonumber(setup.cap) and tonumber(setup.cap) >= 1 then parts[#parts + 1] = lang:get("owners_item_cap", O.money(setup.cap)) end
    if setup.off == true then parts[#parts + 1] = lang:get("owners_item_off") end

    return parts[1] and table.concat(parts, ", ") or nil
end

function O.itemOf(place)
    local kind = O.typeOf(place.kind)

    if kind ~= "machine" and kind ~= "table" then return nil end

    local name = gameName(place.kind)
    local setup = O.setupOf(place)
    local said = O.setupText(place.kind, setup)
    local meta = {
        game = place.kind, trim = setup.trim, colors = setup.colors, cap = setup.cap, off = setup.off,
        label = lang:get(kind == "machine" and "owners_item_label_machine" or "owners_item_label_table", name),
        description = lang:get("owners_item_last", name) .. (said and (" " .. lang:get("owners_item_setup", said)) or ""),
    }

    return O.ITEMS[kind], meta
end

local function sendMine(source)
    TriggerClientEvent("gg_casino:owners:mine", source, O.housesOf(functions.Identifier(source)))
end

function O.installedOf(kind, metadata)
    if type(metadata) ~= "table" or type(metadata.game) ~= "string" then return nil end
    if O.typeOf(metadata.game) == kind then return metadata.game end

    local game, was = nil, nil

    if P.retiredAs then game, was = P.retiredAs(metadata.game) end

    return was == kind and game or nil
end

function O.heldBy(metadata)
    local id = type(metadata) == "table" and math.tointeger(tonumber(metadata.seized)) or nil

    return id and casinos[id] and id or nil
end

local function startOf(kind, metadata)
    local game = O.installedOf(kind, metadata)

    if not game then return nil end

    local want = { kind = game, trim = metadata.trim, colors = casino.looks and casino.looks.clean(metadata.colors) or nil }

    if not O.choiceOf(kind, want, game) then want = { kind = game } end
    if not O.choiceOf(kind, want, game) then return nil end

    return want
end

local function use(source, row)
    local kind = type(row) == "table" and O.typeOfItem(row.name) or nil

    if not kind then return end
    if not O.on() then return tell(source, "owners_off") end

    local may, notListed = true, nil

    if O.mayOwn then may, notListed = O.mayOwn(source) end
    if not may then return tell(source, notListed or "owners_not_listed") end

    local data = type(row.metadata) == "table" and row.metadata or {}

    if row.name == O.ITEM and O.crateable(data.game) and O.forPlayers(data.game) then
        local look = MS.lookOf(data.game, data)

        return TriggerClientEvent("gg_casino:owners:place", source, {
            slot = row.slot, game = data.game, model = O.modelOf(data.game, look) or P.KINDS[data.game].model,
            label = type(data.label) == "string" and data.label or lang:get("owners_crate_label", gameName(data.game)),
        })
    end

    local identifier = functions.Identifier(source)
    local held = O.heldBy(data)

    if held and not O.canMove(O.roleOf(held, identifier)) then return tell(source, "owners_item_held") end

    local banks, upkeeps = O.bankRates(), O.upkeepRates()

    TriggerClientEvent("gg_casino:owners:pick", source, {
        slot = row.slot, type = kind, start = startOf(kind, data), installed = O.installedOf(kind, data), bank = O.bankOf(source),
        setups = O.setups and O.setups.forPicker(identifier, kind, held) or nil,
        costs = { bank = banks[kind] or 0, upkeep = upkeeps[kind] or 0 },
    })
end

for _, item in ipairs({ O.ITEM, O.ITEMS.machine, O.ITEMS.table }) do
    CreateThread(function()
        while true do
            local ok, done = pcall(gg.inventory.registerUsable, item, use)

            if ok and done ~= false then return end

            Wait(5000)
        end
    end)
end

O.OVERLAP = 0.15
local NEAR = 6.0

function O.blocked(at, bucket, kind, data, model, except, before)
    local near = P.nearest(at, O.APART, function(other) return (other.bucket or 0) == bucket and other.id ~= except end)
    if near then return "owners_too_close" end

    local foot = O.footOf(kind, data, model)

    if not foot then return nil end

    local mine = MS.footCorners(at, foot)
    local old = before and before.foot and MS.footCorners(before.at, before.foot) or nil

    for id, other in pairs(P.all()) do
        if id ~= except and (other.bucket or 0) == bucket and math.abs((other.z or 0) - (at.z or 0)) < 2.0 then
            local dx, dy = other.x - at.x, other.y - at.y

            if dx * dx + dy * dy <= NEAR * NEAR then
                local theirs = O.footOf(other.kind, other.data, other.model)

                if theirs then
                    local box = MS.footCorners(other, theirs)
                    local depth = MS.footOverlap(mine, box)
                    local was = old and MS.footOverlap(old, box) or 0

                    if depth > O.OVERLAP and depth > was + MS.FOOT_TOUCH then return "owners_too_close" end
                end
            end
        end
    end

    return nil
end

local reserved, RESERVE_MS = {}, 30000

local function reservedOf(houseId)
    local count, now = 0, GetGameTimer()

    for token, since in pairs(reserved[houseId] or {}) do
        if now - since < RESERVE_MS then count = count + 1 else reserved[houseId][token] = nil end
    end

    return count
end

local function reserve(houseId)
    local token = {}

    reserved[houseId] = reserved[houseId] or {}
    reserved[houseId][token] = GetGameTimer()

    return function()
        if reserved[houseId] then reserved[houseId][token] = nil end
    end
end

local function setDown(source, slot, at, want)
    if not O.on() then return tell(source, "owners_off") end
    if not loaded or not P.ready() then return tell(source, "owners_failed") end

    local may, notListed = true, nil

    if O.mayOwn then may, notListed = O.mayOwn(source) end
    if not may then return tell(source, notListed or "owners_not_listed") end

    at = schema.toCoords(at)

    local identifier = functions.Identifier(source)

    if not at or not identifier then return tell(source, "owners_failed") end

    local item = gg.inventory.getSlot(source, slot)
    local kind = item and O.typeOfItem(item.name)

    if not kind then return tell(source, "owners_crate_gone") end

    local meta = type(item.metadata) == "table" and item.metadata or {}
    local installed = O.installedOf(kind, meta)
    local choice, why, restore, into

    local held = O.heldBy(meta)

    if held and not O.canMove(O.roleOf(held, identifier)) then return tell(source, "owners_item_held") end

    into = held

    if item.name == O.ITEM and O.crateable(meta.game) and O.forPlayers(meta.game) then
        local look = MS.lookOf(meta.game, meta)

        choice = { kind = meta.game, model = O.modelOf(meta.game, look), data = { family = look.family, trim = look.trim, stool = look.stool, topper = look.topper } }
    else
        local saved = type(want) == "table" and want.setup ~= nil and O.setups and O.setups.forPlace(identifier, kind, want.setup) or nil

        if type(want) == "table" and want.setup ~= nil and not saved then return tell(source, "owners_setup_gone") end
        if saved and held and saved.house ~= held then return tell(source, "owners_setup_gone") end

        if saved then
            want = { kind = saved.game, trim = saved.data.trim, colors = saved.data.colors }
            into = into or saved.house
        end

        choice, why = O.choiceOf(kind, want, installed)

        if not choice then return tell(source, why or "owners_pick_none") end

        if saved then
            restore = saved.data
        elseif choice.kind == installed then
            restore = meta
        end
    end

    if not functions.Near(source, at, O.REACH + 1.0) then return tell(source, "owners_too_far") end

    local cost = O.costOf(choice.kind, installed)

    if cost > 0 and O.bankOf(source) < cost then return tell(source, "owners_software_funds", "error", O.money(cost)) end

    local bucket = GetPlayerRoutingBucket(source)
    local blocked = O.blocked(at, bucket, choice.kind, choice.data, choice.model)

    if blocked then return tell(source, blocked) end

    local B = casino.business

    local floor = B and B.rowAt and B.rowAt(at.x, at.y, at.z, bucket)

    if floor then
        if type(floor.name) == "string" and floor.name ~= "" then return tell(source, "owners_in_casino_named", "error", floor.name) end

        return tell(source, "owners_in_casino")
    end

    local house

    if into then
        house = casinos[into]

        if house and not O.canMove(O.roleOf(house.id, identifier)) then house = nil end
    else
        house = homeOf(source, identifier)
    end

    if not house then return tell(source, "owners_failed") end
    if #O.placesOf(house.id) + reservedOf(house.id) >= O.limit() then return tell(source, "owners_full_places", "error", O.limit()) end

    local letGo = reserve(house.id)
    local removed = gg.inventory.removeItem(source, { item = item.name, count = 1, slot = item.slot, metadata = functions.MatchMeta(item.metadata) })

    if not removed then
        letGo()

        return tell(source, "owners_crate_gone")
    end

    if cost > 0 and not O.charge(source, cost) then
        letGo()
        O.giveItem(source, item.name, item.metadata)

        return tell(source, "owners_software_failed")
    end

    local data = O.cleanData(choice.data)

    data.house, data.by = house.id, identifier

    if house.money < 0 then
        data.off = { by = "upkeep", unpaid = true, at = os.time() }
    elseif O.blocks(house.id, choice.kind) then
        data.off = { by = "bank", bank = true, at = os.time() }
    end

    if type(restore) == "table" then
        local cap = math.floor(tonumber(restore.cap) or 0)
        local limits = cap >= 1 and O.capSteps({ kind = choice.kind, model = choice.model, data = data }) or nil

        if limits and cap < limits.most then
            local step = limits.steps[1]

            for _, each in ipairs(limits.steps) do
                if each <= cap then step = each end
            end

            if step and step < limits.most then data.cap = step end
        end

        if restore.off == true then data.off = { by = identifier, name = functions.PlayerName(source), at = os.time() } end
    end

    local place = P.add(choice.kind, at, { model = choice.model, owner = O.PREFIX .. house.id, bucket = bucket, data = data })

    letGo()

    if not place then
        O.giveItem(source, item.name, item.metadata)

        if cost > 0 then O.refund(source, cost) end

        return tell(source, "owners_failed")
    end

    if cost > 0 then
        tell(source, "owners_placed_paid", "success", gameName(choice.kind), O.money(cost))
    else
        tell(source, "owners_placed", "success", gameName(choice.kind))
    end

    if data.off and data.off.bank then tell(source, "owners_placed_off_bank", "info", O.money(O.needOf(house.id, place))) end
    if data.off and data.off.by == identifier then tell(source, "owners_placed_off_kept", "info") end
    if O.activity then O.activity.note(house.id, source, "placed", cost, gameName(choice.kind)) end

    if casino.log then
        local what = cost > 0 and ("%s (software %s)"):format(gameName(choice.kind), casino.log.dollars(cost)) or gameName(choice.kind)

        casino.log.add("casino.floor", source, { identifier = identifier, kind = "placed", casino = house.name, what = what, place = ("#%d"):format(place.id) })
    end

    sendMine(source)
    O.check(house.id)
end

RegisterNetEvent("gg_casino:owners:place", function(slot, at, want)
    local source = source

    if busy[source] then return end

    busy[source] = true

    local ok, err = pcall(setDown, source, slot, at, want)

    busy[source] = nil

    if not ok then
        gg.print.error(("Setting a casino item down for %s: %s"):format(tostring(source), tostring(err)))
        tell(source, "owners_failed")
    end
end)

local function change(source, placeId, want)
    if not O.on() then return tell(source, "owners_off") end

    local place = P.get(placeId)
    local id = place and O.houseOf(place)
    local kind = place and O.typeOf(place.kind)

    if not place or not id or not kind then return tell(source, "place_gone") end
    if (place.bucket or 0) ~= GetPlayerRoutingBucket(source) or not functions.Near(source, place, O.REACH) then return tell(source, "seat_too_far") end
    if not O.canMove(O.roleOf(id, functions.Identifier(source))) then return tell(source, "owners_not_yours_change") end
    if next(casino.seats.at(place.id)) ~= nil then return tell(source, "owners_in_use") end

    local choice, why = O.choiceOf(kind, want, place.kind)

    if not choice then return tell(source, why or "owners_pick_none") end

    local cost = O.costOf(choice.kind, place.kind)
    local same, model, colors, repaint = false, choice.model, nil, 0

    if kind == "table" then
        local was = type(place.data) == "table" and casino.looks and casino.looks.clean(place.data.colors) or nil

        same = choice.kind == place.kind
        model = same and place.model or choice.model

        if O.paintable(choice.kind, model) then
            colors = choice.data and choice.data.colors or nil

            if colors == nil and not (type(want) == "table" and type(want.colors) == "table") then colors = was end
        end

        local recolour = colors ~= nil and O.recoloured(model, was, colors, place.model)

        if recolour then repaint = O.repaintPrice() end
        if same and not recolour then return tell(source, colors and "owners_change_same_colours" or "owners_change_same") end
    end

    local paid = cost + repaint

    if paid > 0 and O.bankOf(source) < paid then
        if repaint == 0 then return tell(source, "owners_software_funds", "error", O.money(cost)) end

        return tell(source, "owners_change_funds", "error", O.money(paid))
    end

    local bucket = place.bucket or 0
    local before = { at = place, foot = O.footOf(place.kind, place.data, place.model) }
    local done

    if kind == "machine" then
        local look = MS.LOOKS[choice.kind] and choice.data or {}
        local plan = MS.swapPlan(place.id, choice.kind, look)

        if not plan then return tell(source, "owners_change_failed") end
        if plan.kind == place.kind and plan.model == place.model then return tell(source, "owners_change_same") end

        local blocked = O.blocked(plan.at, bucket, plan.kind, plan.data, plan.model, place.id, before)

        if blocked then return tell(source, "owners_change_blocked") end
        if cost > 0 and not O.charge(source, cost) then return tell(source, "owners_software_failed") end

        local err

        done, err = MS.swap(place.id, choice.kind, look, { force = true })

        if not done then
            if cost > 0 then O.refund(source, cost) end

            return tell(source, err == "someone is playing it" and "owners_in_use" or "owners_change_failed")
        end
    elseif same then
        if paid > 0 and not O.charge(source, paid, REPAINT_REASON) then return tell(source, "owners_repaint_failed") end
        if type(place.data) ~= "table" then place.data = {} end

        local was = place.data.colors

        place.data.colors = colors

        if not O.keepData(place) then
            place.data.colors = was

            if paid > 0 then O.refund(source, paid, REPAINT_REASON) end

            return tell(source, "owners_change_failed")
        end

        P.send(place)
        done = place
    else
        local blocked = O.blocked({ x = place.x, y = place.y, z = place.z, heading = place.heading }, bucket, choice.kind, {}, model, place.id, before)

        if blocked then return tell(source, "owners_change_blocked") end
        if paid > 0 and not O.charge(source, paid) then return tell(source, "owners_software_failed") end

        local data = O.cleanData(place.data)

        data.colors = colors
        data.strike = nil

        if choice.data and choice.data.strike == false then data.strike = false end
        done = P.retype(place.id, { kind = choice.kind, model = model, data = data })

        if not done then
            if paid > 0 then O.refund(source, paid) end

            return tell(source, "owners_change_failed")
        end
    end

    if done.kind ~= place.kind and type(done.data) == "table" and done.data.cap ~= nil then
        done.data.cap = nil

        O.keepData(done)
    end

    if O.dirtyData(done.data) then
        done.data = O.cleanData(done.data)
        P.save(done)
    end

    local name = gameName(choice.kind)

    if same then
        tell(source, repaint > 0 and "owners_repainted_paid" or "owners_repainted", "success", name, O.money(repaint))
    elseif repaint > 0 then
        tell(source, "owners_changed_repaint_paid", "success", name, O.money(paid))
    elseif cost > 0 then
        tell(source, "owners_changed_paid", "success", name, O.money(cost))
    else
        tell(source, "owners_changed", "success", name)
    end

    if O.activity then O.activity.note(id, source, same and "repainted" or "changed", paid, name) end

    O.check(id)
end

RegisterNetEvent("gg_casino:owners:change", function(placeId, want)
    local source = source

    if busy[source] then return end

    busy[source] = true

    local ok, err = pcall(change, source, tonumber(placeId), want)

    busy[source] = nil

    if not ok then gg.print.error(("Changing place %s's game for %s: %s"):format(tostring(placeId), tostring(source), tostring(err))) end
end)

local function seizer(source)
    local ok, job = pcall(gg.framework.GetPlayerJobInfo, source)

    return ok and type(job) == "table" and O.seizes(job.name)
end

local function staff(source)
    return casino.wheels ~= nil and casino.wheels.staff(source) == true
end

local function tellOwner(id, key, ...)
    local house = casinos[tonumber(id)]

    if not house then return end

    for _, player in ipairs(GetPlayers()) do
        local target = tonumber(player)

        if functions.Identifier(target) == house.owner then tell(target, key, "info", ...) end
    end
end

local function takeAway(source, placeId, how)
    local place = P.get(placeId)
    local id = place and O.houseOf(place)

    if not place or not O.typeOf(place.kind) then return tell(source, "place_gone") end
    if not id and not (how == "pickup" and staff(source)) then return tell(source, "place_gone") end
    if (place.bucket or 0) ~= GetPlayerRoutingBucket(source) or not functions.Near(source, place, O.REACH) then return tell(source, "seat_too_far") end

    local identifier = functions.Identifier(source)

    if how == "pickup" then
        if id and not O.canMove(O.roleOf(id, identifier)) then return tell(source, "owners_not_yours") end

        for _, who in pairs(casino.seats.at(place.id)) do
            if who.by ~= source then return tell(source, "owners_in_use") end
        end

        local where = casino.seats.of(source)

        if where and where.id == place.id then casino.seats.leave(source) end
    elseif how == "seize" then
        if not seizer(source) then return end
    elseif how == "remove" then
        if not staff(source) then return end
    else
        return
    end

    local function inPlay()
        local where = casino.seats.of(source)
        local hook = P.hooks[place.kind]

        return (how ~= "pickup" and where ~= nil and where.id == place.id) or (hook ~= nil and hook.live ~= nil and hook.live(place) == true)
    end

    if inPlay() then return tell(source, "owners_in_use") end

    local item, metadata = O.itemOf(place)
    local setup = O.setupOf(place)
    local kept = { kind = place.kind, at = { x = place.x, y = place.y, z = place.z, heading = place.heading }, model = place.model, owner = place.owner, bucket = place.bucket, data = place.data }

    if not item then return tell(source, "place_gone") end

    if how ~= "pickup" then
        metadata.seized = id
        metadata.description = metadata.description .. " " .. lang:get(how == "seize" and "owners_item_seized" or "owners_item_removed", casinos[id] and casinos[id].name or "")
    end

    local okCarry, carry = pcall(gg.inventory.canCarryitem, source, { item = item, count = 1, metadata = metadata })

    if okCarry and carry == false then return tell(source, "owners_no_room_item") end
    if inPlay() then return tell(source, "owners_in_use") end
    if not P.remove(place.id) then return tell(source, "place_gone") end

    short[place.id] = nil

    if not O.giveItem(source, item, metadata) then
        P.add(kept.kind, kept.at, { model = kept.model, owner = kept.owner, bucket = kept.bucket, data = kept.data })

        return tell(source, "owners_no_room_item")
    end

    local name = gameName(place.kind)

    if O.setups and id and (how ~= "pickup" or O.roleOf(id, identifier) ~= "owner") then
        O.setups.keep(id, place.kind, setup, how == "pickup" and "picked" or how, how == "pickup" and functions.PlayerName(source) or nil)
    end

    if how == "pickup" then
        tell(source, "owners_picked_item", "success", name)
    else
        tell(source, how == "seize" and "owners_seized_item" or "owners_removed_item", "success", name)
        tellOwner(id, how == "seize" and "owners_seized_owner_place" or "owners_removed_owner_place", name)
    end

    if O.activity and id then
        O.activity.note(id, how == "pickup" and source or nil, how == "pickup" and "pickup" or how == "seize" and "seized" or "removed", 0, name)
    end

    if casino.log then
        casino.log.add("casino.floor", source, {
            identifier = identifier, kind = how == "pickup" and "picked up" or how == "seize" and "seized" or "removed",
            casino = id and casinos[id] and casinos[id].name or nil, what = name, place = ("#%d"):format(place.id),
        })
    end
end

RegisterNetEvent("gg_casino:owners:take", function(placeId, how)
    local source = source

    if busy[source] then return end

    busy[source] = true

    local ok, err = pcall(takeAway, source, tonumber(placeId), how)

    busy[source] = nil

    if not ok then gg.print.error(("Taking place %s away (%s): %s"):format(tostring(placeId), tostring(how), tostring(err))) end
end)

local function scrub(place)
    if not O.houseOf(place) or not O.dirtyData(place.data) then return end

    place.data = O.cleanData(place.data)

    CreateThread(function()
        if P.get(place.id) == place then P.save(place) end
    end)
end

P.watch(function(place, what)
    if what ~= "removed" then scrub(place) end

    if place and (what == "added" or what == "removed") then
        local id = O.houseOf(place)

        if what == "removed" then short[place.id] = nil end
        if id and casinos[id] then O.check(id) end
    end
end)

CreateThread(function()
    while not P.ready() do Wait(500) end

    for _, place in pairs(P.all()) do scrub(place) end
end)

AddEventHandler("gg_casino:places:want", function()
    local source = source

    if P.wantAnswered and not P.wantAnswered(source) then return end

    CreateThread(function()
        while not loaded do Wait(500) end

        sendMine(source)
    end)
end)

AddEventHandler(GetCurrentResourceName() .. ":server:OnPlayerLoaded", function(playerSource)
    local target = tonumber(playerSource)

    if not target then return end

    CreateThread(function()
        while not loaded do Wait(500) end

        sendMine(target)
    end)
end)

AddEventHandler("playerDropped", function()
    busy[source] = nil
end)
