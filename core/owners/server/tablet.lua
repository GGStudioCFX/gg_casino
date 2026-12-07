casino = casino or {}

local O = casino.owners
local P = casino.places
local MS = casino.machines
local L = O.ledger

local T = {}

O.tablet = T

local HOURS, DAYS = 24, 30
local HOUR = 3600
local POWER_MS = 3000

local MONEY = { owner = true, manager = true }
local SWITCH = { owner = true, manager = true, attendant = true }

local powerAt = {}

local function periodsOf(house, placeId)
    local now = os.time() // HOUR
    local out = {
        today = L.since(L.dayStart(), house, placeId),
        week = L.since(now - 7 * 24 + 1, house, placeId),
        month = L.since(now - 30 * 24 + 1, house, placeId),
    }

    out.life = placeId and L.life(placeId) or nil

    return out
end

function T.nameOf(house)
    local BZ = casino.business

    if house.named or not (BZ and BZ.rowAt) then return house.name end

    local count, best, most = {}, nil, 0

    for _, place in ipairs(O.placesOf(house.id)) do
        local c = BZ.rowAt(place.x, place.y, place.z, place.bucket or 0)

        if c then
            count[c.id] = (count[c.id] or 0) + 1

            if count[c.id] > most then best, most = c, count[c.id] end
        end
    end

    return best and best.name or house.name
end

function T.housesOf(identifier)
    local out = {}

    for _, entry in ipairs(O.housesOf(identifier)) do
        local house = O.get(entry.id)

        if house then out[#out + 1] = { id = house.id, name = T.nameOf(house), role = entry.role } end
    end

    table.sort(out, function(a, b)
        if (a.role == "owner") ~= (b.role == "owner") then return a.role == "owner" end

        return a.id < b.id
    end)

    return out
end

local function pick(identifier, wanted)
    local list = T.housesOf(identifier)

    for _, entry in ipairs(list) do
        if entry.id == tonumber(wanted) then return O.get(entry.id), entry.role, list end
    end

    if list[1] then return O.get(list[1].id), list[1].role, list end

    return nil, nil, list
end

local function seatedAt(place)
    local count = 0

    for _ in pairs(casino.seats.at(place.id)) do count = count + 1 end

    return count
end

local function stateOf(place, seated, funded)
    local reason = O.reasonOf(place, funded)

    if reason then return reason end

    return seated > 0 and "playing" or "open"
end

local function machineRow(place, money, need, funded)
    local house = O.houseOf(place)

    if need == nil then need = O.needOf(house) end
    if funded == nil then funded = O.funded(house) end

    local least = O.leastOf(place.kind)
    local seated = seatedAt(place)
    local off = O.closed(place) and place.data.off or nil
    local U = O.upkeep
    local limits = O.capSteps(place)
    local row = {
        id = place.id, game = place.kind, state = stateOf(place, seated, funded),
        name = lang:get(O.gameKey(place.kind)),
        machine = MS.isMachine(place.kind),
        x = place.x, y = place.y, z = place.z, bucket = place.bucket or 0, seats = (P.KINDS[place.kind] or {}).seats or 1,
        seated = seated, least = least, needs = need, share = O.bankNeedOf(place.kind),
        off = off and {
            at = tonumber(off.at) or 0, name = type(off.name) == "string" and off.name or nil,
            unpaid = off.unpaid == true or nil, bank = off.bank == true or nil,
        } or nil,
        upkeep = { day = O.upkeepOf(place.kind), on = U ~= nil and U.running(place) or false },
    }

    if limits then
        local cap = O.capOf(place)

        row.bet = { least = limits.least, most = limits.most, steps = limits.steps, cap = cap and cap < limits.most and math.max(cap, limits.least) or nil }

        if O.cashout then row.bet.limit = O.cashout.betInfo(place, limits.most) end
    end

    if money then
        local periods = periodsOf(nil, place.id)

        row.today, row.week, row.month, row.life = periods.today, periods.week, periods.month, periods.life
    end

    return row
end

local function winsOf(house, placeId)
    local out = {}

    for index, win in ipairs(L.wins(house, placeId)) do
        out[index] = {
            place = win.place, game = win.game, title = lang:get(O.gameKey(win.game)), name = win.name, bet = win.bet, pay = win.pay, at = win.at,
            known = win.identifier ~= nil or nil,
        }
    end

    return out
end

local function machinesOf(house, money)
    local out = {}
    local need, funded = O.needOf(house.id), O.funded(house.id)

    for _, place in ipairs(O.placesOf(house.id)) do
        if O.typeOf(place.kind) then out[#out + 1] = machineRow(place, money, need, funded) end
    end

    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

function T.start(source)
    local identifier = functions.Identifier(source)

    if not identifier or not O.ready() or not O.orders or not O.orders.ready() then return nil, "phone_owner_none" end
    if O.homeIdOf(identifier) then return nil, "phone_owner_none" end
    if not O.shopOn() then return nil, "phone_owner_none" end

    if O.mayOwn then
        local may = O.mayOwn(source)

        if not may then return nil, "phone_owner_none" end
    end

    return {
        ok = true, start = true, name = lang:get("phone_owner_start_title"), role = "owner", houses = {}, machines = {},
        here = GetPlayerRoutingBucket(source) or 0, limit = O.limit(), now = os.time(),
        can = { power = false, money = false, buy = true },
        shop = { machine = O.priceOf("machine"), table = O.priceOf("table") },
        orders = O.orders.viewFor(identifier),
    }
end

function T.view(source, wanted)
    local identifier = functions.Identifier(source)

    if not identifier or not O.ready() then return nil, "phone_err_refused" end

    local house, role, list = pick(identifier, wanted)

    if not house then return nil, "phone_owner_none" end

    local money = MONEY[role] == true
    local out = {
        ok = true, house = house.id, name = T.nameOf(house), role = role, houses = list, machines = machinesOf(house, money),
        here = GetPlayerRoutingBucket(source) or 0, limit = O.limit(), cover = O.COVER, now = os.time(),
        can = { power = SWITCH[role] == true, money = money, buy = money },
    }

    out.can.people = O.people ~= nil
    out.can.staff = money and O.people ~= nil
    out.can.log = money and O.activity ~= nil

    local rates = O.upkeepRates()

    out.upkeep = { day = O.upkeep and O.upkeep.dayOf(house.id) or 0, machine = rates.machine, table = rates.table }

    local need, machinesOn, tablesOn = O.needOf(house.id)
    local banks = O.bankRates()

    out.need = { dollars = need, machines = machinesOn, tables = tablesOn, machine = banks.machine, table = banks.table, funded = O.funded(house.id) }

    if money then
        local periods = periodsOf(house.id)

        if O.shopOn() then out.shop = { machine = O.priceOf("machine"), table = O.priceOf("table") } end

        out.float = house.money
        out.alerts = O.alerts ~= nil and O.alerts.on(identifier) or false
        out.life = { i = house.taken, o = house.paid, u = house.upkeep or 0, n = L.lifeOf(house.id).n }
        out.today, out.week, out.month = periods.today, periods.week, periods.month
        out.hours = L.byHour(HOURS, house.id)
        out.days = L.byDay(DAYS, house.id)
        out.wins = winsOf(house.id)

        if O.orders then out.orders = O.orders.view(house.id) end

        if casino.washing then out.wash = casino.washing.frontView(source, "p:" .. house.id) end

        if O.setups then out.setups, out.setups_most = O.setups.listFor(house.id), O.setups.MOST end

        if O.warnings then out.warnings = O.warnings.of(house.id) end

        if O.cashout then
            local key = "p:" .. house.id

            out.cashout = O.cashout.view(key, O.placesOf(house.id), true)
            out.cashout.left = O.cashout.withdrawLeft(source, key, role == "owner")
        end
    end

    return out
end

function T.machine(source, placeId)
    local identifier = functions.Identifier(source)
    local place = P.get(placeId)
    local house = place and O.houseOf(place)

    if not identifier or not house or not O.typeOf(place.kind) then return nil, "phone_owner_gone" end

    local role = O.roleOf(house, identifier)

    if not role then return nil, "phone_owner_not_yours" end

    local money = MONEY[role] == true
    local out = {
        ok = true, house = house, role = role, machine = machineRow(place, money), here = GetPlayerRoutingBucket(source) or 0,
        can = { power = SWITCH[role] == true, money = money }, now = os.time(),
    }

    if money then
        out.float = O.get(house).money
        out.hours = L.byHour(HOURS, nil, place.id)
        out.days = L.byDay(DAYS, nil, place.id)
        out.wins = winsOf(nil, place.id)
    end

    return out
end

function T.power(source, placeId, on)
    local identifier = functions.Identifier(source)
    local place = P.get(placeId)
    local house = place and O.houseOf(place)

    if not identifier or not house or not O.typeOf(place.kind) then return nil, "phone_owner_gone" end
    if not SWITCH[O.roleOf(house, identifier)] then return nil, "phone_owner_not_yours" end
    if O.closed(place) == (on == false) then return T.machine(source, place.id) end
    if on ~= false and (O.get(house).money or 0) < 0 then return nil, "phone_owner_power_debt" end
    if on ~= false and O.blocks(house, place) then return nil, "phone_owner_power_bank" end

    local now = GetGameTimer()

    if powerAt[place.id] and now - powerAt[place.id] < POWER_MS then return nil, "phone_err_slow" end

    powerAt[place.id] = now

    if type(place.data) ~= "table" then place.data = {} end

    if O.upkeep then O.upkeep.count(place) end

    local was = place.data.off

    place.data.off = on == false and { by = identifier, name = functions.PlayerName(source), at = os.time() } or nil

    if not O.keepData(place) then
        place.data.off = was

        return nil, "phone_owner_failed"
    end

    O.check(house)

    if O.activity then O.activity.note(house, source, on == false and "power_off" or "power_on", 0, lang:get(O.gameKey(place.kind))) end

    return T.machine(source, place.id)
end

local POWER_ALL_MS = 5000
local powerAllAt = {}

function T.powerAll(source, wanted, on)
    local identifier = functions.Identifier(source)

    if not identifier or not O.ready() then return nil, "phone_err_refused" end

    local house, role = pick(identifier, wanted)

    if not house then return nil, "phone_owner_none" end
    if wanted ~= nil and house.id ~= tonumber(wanted) then return nil, "phone_owner_not_yours" end
    if not SWITCH[role] then return nil, "phone_owner_not_yours" end

    on = on ~= false

    if on and (house.money or 0) < 0 then return nil, "phone_owner_power_debt" end

    local now = GetGameTimer()

    if powerAllAt[house.id] and now - powerAllAt[house.id] < POWER_ALL_MS then return nil, "phone_err_slow" end

    powerAllAt[house.id] = now

    local list = {}

    for _, place in ipairs(O.placesOf(house.id)) do
        if O.typeOf(place.kind) and O.closed(place) == on then list[#list + 1] = place end
    end

    table.sort(list, function(a, b) return a.id < b.id end)
    local done, kept = 0, 0
    local name, at = functions.PlayerName(source), os.time()

    for _, place in ipairs(list) do
        if on and O.blocks(house.id, place) then
            kept = kept + 1
        else
            if type(place.data) ~= "table" then place.data = {} end
            if O.upkeep then O.upkeep.count(place) end

            local was = place.data.off

            place.data.off = not on and { by = identifier, name = name, at = at, all = true } or nil

            if O.keepData(place) then
                done = done + 1
                powerAt[place.id] = now
            else
                place.data.off = was
                kept = kept + 1
            end
        end
    end

    if done > 0 then
        O.check(house.id)

        if O.activity then O.activity.note(house.id, source, on and "power_all_on" or "power_all_off", 0, tostring(done)) end
    end

    local out = T.view(source, house.id)

    if out then out.switched = { on = on, done = done, kept = kept } end

    return out
end

function T.log(source, wanted)
    local identifier = functions.Identifier(source)

    if not identifier or not O.ready() or not O.activity then return nil, "phone_err_refused" end

    local house, role = pick(identifier, wanted)

    if not house then return nil, "phone_owner_none" end
    if wanted ~= nil and house.id ~= tonumber(wanted) then return nil, "phone_owner_not_yours" end
    if not MONEY[role] then return nil, "phone_owner_not_yours" end

    local log = O.activity.list(house.id)

    return { ok = true, house = house.id, lines = log.lines, people = log.people, now = os.time() }
end

function T.cap(source, placeId, cap)
    local identifier = functions.Identifier(source)
    local place = P.get(placeId)
    local house = place and O.houseOf(place)

    if not identifier or not house or not O.typeOf(place.kind) then return nil, "phone_owner_gone" end
    if not MONEY[O.roleOf(house, identifier)] then return nil, "phone_owner_not_yours" end

    local was = type(place.data) == "table" and place.data.cap or nil
    local ok, value = O.setCap(place, cap)

    if not ok then return nil, value end
    if was == value then return T.machine(source, place.id) end

    if O.activity then O.activity.note(house, source, "cap", value or 0, lang:get(O.gameKey(place.kind))) end

    return T.machine(source, place.id)
end

casino.seats.guards = casino.seats.guards or {}

table.insert(casino.seats.guards, function(_, place)
    if not O.houseOf(place) then return nil end

    if O.isTable(place.kind) then
        if not O.on() then return "owners_off" end
        if O.closed(place) then return "business_place_off" end
        if O.reasonOf(place) == "short" then return "owners_table_short" end

        return nil
    end

    if O.closed(place) then return "owners_machine_off" end
end)

function T.float(source, wanted, kind, account, dollars, purse)
    local identifier = functions.Identifier(source)

    if not identifier or not O.ready() then return nil, "phone_err_refused" end

    local house, role = pick(identifier, wanted)

    if not house then return nil, "phone_owner_none" end
    if wanted ~= nil and house.id ~= tonumber(wanted) then return nil, "phone_owner_not_yours" end
    if not MONEY[role] then return nil, "phone_owner_not_yours" end

    local floatBefore = house.money

    if kind == "wash" then
        if not casino.washing then return nil, "phone_owner_not_yours" end

        local gross, net = casino.washing.front(source, "p:" .. house.id, dollars, function(clean) return O.deposit(house.id, clean) end)
        if not gross then return nil, net end

        if O.activity then O.activity.note(house.id, source, "wash", net, O.money(gross)) end

        if casino.log then
            casino.log.add("casino.owner", source, { kind = "wash", amount = net, casino = house.name, float = casino.log.change(floatBefore, house.money), account = "dirty" })
        end

        local out = T.view(source, house.id)

        if out then
            out.washed = { took = gross, net = net }
            out.bank, out.cash = purse.moneyOf(source, "bank"), purse.moneyOf(source, "cash")
        end

        return out
    end

    if account ~= "bank" then return nil, "phone_owner_bank_only" end

    if kind == "deposit" then
        if purse.moneyOf(source, account) < dollars then return nil, account == "cash" and "phone_err_cash_funds" or "phone_err_bank_funds" end
        if not purse.fromAccount(source, account, dollars) then return nil, account == "cash" and "phone_err_cash" or "phone_err_bank" end

        O.deposit(house.id, dollars)
    elseif kind == "withdraw" then
        local held = casino.tableCover and casino.tableCover.held and casino.tableCover.held(house.id) or 0

        if house.money - held < dollars then return nil, "phone_owner_float_low" end

        local CO = O.cashout
        local key = "p:" .. house.id

        if CO then
            local why = CO.mayWithdraw(source, key, dollars, role == "owner")

            if why then return nil, why end
        end

        O.deposit(house.id, -dollars)

        if not purse.toAccount(source, account, dollars) then
            O.deposit(house.id, dollars)

            return nil, account == "cash" and "phone_err_cash" or "phone_err_bank"
        end

        if CO then CO.withdrew(source, key, dollars, account) end
    else
        return nil, "phone_err_choice"
    end

    if O.activity then O.activity.note(house.id, source, kind, dollars, "") end

    if casino.log then
        casino.log.add("casino.owner", source, { kind = kind, amount = dollars, casino = house.name, float = casino.log.change(floatBefore, house.money), account = account })
    end

    local out = T.view(source, house.id)

    if out then out.bank, out.cash = purse.moneyOf(source, "bank"), purse.moneyOf(source, "cash") end

    return out
end

function T.cashout(source, wanted, dollars)
    local identifier = functions.Identifier(source)

    if not identifier or not O.ready() or not O.cashout then return nil, "phone_err_refused" end

    local house, role = pick(identifier, wanted)

    if not house or (wanted ~= nil and house.id ~= tonumber(wanted)) then return nil, "phone_owner_not_yours" end
    if not MONEY[role] then return nil, "phone_owner_not_yours" end

    local ok, why = O.cashout.set(source, "p:" .. house.id, dollars)

    if not ok then return nil, why end

    if O.activity then O.activity.note(house.id, source, "limit", dollars, "") end

    return T.view(source, house.id)
end

function T.buy(source, wanted, what, purse, account)
    local identifier = functions.Identifier(source)

    account = account or "bank"

    if not identifier or not O.ready() then return nil, "phone_err_refused" end
    if not O.shopOn() then return nil, "owners_shop_off" end

    local may, notListed = true, nil

    if O.mayOwn then may, notListed = O.mayOwn(source) end
    if not may then return nil, notListed or "owners_not_listed" end

    local house, role = pick(identifier, wanted)
    local price = O.priceOf(what)

    if not price then return nil, "phone_err_choice" end

    if not house then
        if wanted ~= nil then return nil, "phone_owner_not_yours" end
        if not T.start(source) then return nil, "phone_owner_none" end
        if account ~= "bank" then return nil, "phone_err_choice" end

        local ok, why = O.orders.order(source, nil, what, price, purse, "bank")

        if not ok then return nil, why end

        local out = T.start(source)

        if out then
            out.bought = what
            out.bank, out.cash = purse.moneyOf(source, "bank"), purse.moneyOf(source, "cash")
        end

        return out
    end

    if wanted ~= nil and house.id ~= tonumber(wanted) then return nil, "phone_owner_not_yours" end
    if not MONEY[role] then return nil, "phone_owner_not_yours" end

    local ok, why = O.orders.order(source, house, what, price, purse, account)

    if not ok then return nil, why end

    local out = T.view(source, house.id)

    if out then
        out.bought = what
        out.bank, out.cash = purse.moneyOf(source, "bank"), purse.moneyOf(source, "cash")
    end

    return out
end

local FLOOR_MS = 1000
local due = {}

function T.floorChanged(id)
    id = tonumber(id)

    if not id or due[id] then return end

    due[id] = true

    SetTimeout(FLOOR_MS, function()
        due[id] = nil

        local push = casino.phone and casino.phone.push

        if not push then return end

        for _, player in ipairs(GetPlayers()) do
            local source = tonumber(player)
            local identifier = source and functions.Identifier(source)

            if identifier and O.roleOf(id, identifier) then push(source, "owner_floor", { house = id }) end
        end
    end)
end

P.watch(function(place)
    local id = O.houseOf(place)

    if id and O.typeOf(place.kind) then T.floorChanged(id) end
end)
