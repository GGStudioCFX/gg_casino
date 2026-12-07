casino = casino or {}

local O = casino.owners

local R = {}

O.orders = R

R.REACH = 6.0
R.SHOWN = 12
R.PICK_MS = 3500
R.HOLD_MS = 20000
R.GAP_MS = 1500
R.START = 0

R.DEFAULT = { x = 1187.05, y = -2997.95, z = 4.9, h = 265.37 }

local WATCH_MS = 2000
local SWEEP_TURNS = 5
local NOTE = "pickup:"

local open = {}
local done = {}
local landed = {}
local holds = {}
local holding = {}
local asked = {}
local sent = {}
local startAt = {}
local stuck = {}
local loaded = false

local function whole(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

local function decode(text)
    if type(text) ~= "string" or text == "" then return nil end

    local ok, value = pcall(json.decode, text)

    return ok and type(value) == "table" and value or nil
end

local function tell(source, key, status, ...)
    functions.Notify(source, key, status or "error", ...)
end

local function settingsOf()
    return cfg and cfg.settings and cfg.settings.owners or {}
end

function R.delay()
    return whole(tonumber(settingsOf().delivery_minutes) or 3) * 60
end

function R.pickup()
    local at = settingsOf().pickup
    local x, y, z

    if type(at) == "table" then x, y, z = tonumber(at.x), tonumber(at.y), tonumber(at.z) end

    if not x or not y or not z then
        local d = R.DEFAULT

        return { x = d.x, y = d.y, z = d.z, h = d.h }
    end

    return { x = x, y = y, z = z, h = (tonumber(at.heading) or tonumber(at.w) or tonumber(at.h) or 0.0) % 360 }
end

local function collects(house, identifier)
    local role = O.roleOf(house, identifier)

    return role == "owner" or role == "manager"
end

local function takes(order, identifier)
    if order.house == R.START then return identifier ~= nil and order.by == identifier end

    return collects(order.house, identifier)
end

function R.openOf(house)
    local out = {}

    house = tonumber(house)

    for _, order in pairs(open) do
        if order.house == house then out[#out + 1] = order end
    end

    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

function R.openBy(identifier)
    local out = {}

    if not identifier then return out end

    for _, order in pairs(open) do
        if order.house == R.START and order.by == identifier then out[#out + 1] = order end
    end

    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

function R.pending(house)
    return #R.openOf(house)
end

function R.waiting(house, now)
    local out, total = { machine = 0, table = 0 }, 0

    now = now or os.time()

    for _, order in ipairs(R.openOf(house)) do
        if order.ready <= now then
            out[order.what] = (out[order.what] or 0) + 1
            total = total + 1
        end
    end

    return out, total
end

local function viewOf(opens, taken)
    local now = os.time()
    local list = {}

    for _, order in ipairs(opens) do
        list[#list + 1] = {
            id = order.id, what = order.what, price = order.price, name = order.name, at = order.at, ready = order.ready,
            state = order.ready <= now and "crate" or "road",
        }
    end

    for _, order in ipairs(taken) do
        if #list >= R.SHOWN then break end

        list[#list + 1] = {
            id = order.id, what = order.what, price = order.price, name = order.name, at = order.at, ready = order.ready,
            taken = order.taken, takenBy = order.takenBy, state = "taken",
        }
    end

    local at = R.pickup()

    return { pickup = { x = at.x, y = at.y, z = at.z }, list = list, delay = R.delay(), now = now }
end

function R.view(house)
    return viewOf(R.openOf(house), done[tonumber(house)] or {})
end

function R.viewFor(identifier)
    local taken = {}

    for _, order in ipairs(done[R.START] or {}) do
        if identifier and order.by == identifier then taken[#taken + 1] = order end
    end

    return viewOf(R.openBy(identifier), taken)
end

local function release(source)
    local id = holding[source]

    holding[source] = nil

    if id and holds[id] and holds[id].source == source then
        holds[id] = nil

        return true
    end

    return false
end

local function heldBy(id)
    local hold = holds[id]

    if hold and GetGameTimer() - hold.at > R.HOLD_MS then
        release(hold.source)

        return nil
    end

    return hold
end

function R.waitingFor(source, now)
    local identifier = functions.Identifier(source)
    local out, may = {}, {}

    if not identifier then return out end

    now = now or os.time()

    for id, order in pairs(open) do
        if order.ready <= now then
            local hold = heldBy(id)

            if not hold or hold.source == source then
                if order.house == R.START then
                    if order.by == identifier then out[#out + 1] = order end
                else
                    if may[order.house] == nil then may[order.house] = collects(order.house, identifier) end
                    if may[order.house] then out[#out + 1] = order end
                end
            end
        end
    end

    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

local function sendTo(source, force)
    local count = #R.waitingFor(source)

    if not force and sent[source] == count then return end

    local at = R.pickup()

    sent[source] = count
    TriggerClientEvent("gg_casino:owners:pickup", source, { x = at.x, y = at.y, z = at.z, h = at.h, count = count })
end

function R.sync(force)
    for source in pairs(asked) do
        if functions.Online(source) then
            sendTo(source, force)
        else
            asked[source], sent[source] = nil, nil
            release(source)
        end
    end
end

local function floorChanged(house)
    if O.tablet and O.tablet.floorChanged then O.tablet.floorChanged(house) end
end

local function keptOf(house)
    return house == R.START and R.SHOWN * 20 or R.SHOWN
end

local function ownedBy(identifier)
    local id = identifier and identifier ~= "" and O.homeIdOf(identifier)
    local house = id and O.get(id)

    return house and house.owner == identifier and house.id or nil
end

local writing = {}

local function writingOf(key)
    return writing[key] or 0
end

local ACCOUNTS = { bank = true, casino = true }

local function heldOf(house)
    return casino.tableCover and casino.tableCover.held and casino.tableCover.held(house.id) or 0
end

local function charge(source, house, price, purse, account)
    if price <= 0 then return true end

    if account == "casino" then
        if not house then return nil, "phone_err_choice" end
        if (tonumber(house.money) or 0) - heldOf(house) < price then return nil, "phone_owner_float_low" end
        if not O.deposit(house.id, -price) then return nil, "phone_err_refused" end

        return true
    end

    if purse.moneyOf(source, "bank") < price then return nil, "phone_err_bank_funds" end
    if not purse.fromAccount(source, "bank", price) then return nil, "phone_err_bank" end

    return true
end

local function refund(source, house, price, purse, account)
    if price <= 0 then return end

    if account == "casino" then O.deposit(house.id, price) else purse.toAccount(source, "bank", price) end
end

function R.order(source, house, what, price, purse, account)
    account = account or "bank"

    if not loaded then return nil, "phone_err_refused" end
    if what ~= "machine" and what ~= "table" then return nil, "phone_err_choice" end
    if not ACCOUNTS[account] or (account == "casino" and not house) then return nil, "phone_err_choice" end

    local identifier = functions.Identifier(source)

    if not house and not identifier then return nil, "phone_err_refused" end

    local houseKey, ownKey = house and ("house:" .. house.id) or nil, "buyer:" .. tostring(identifier)
    local used = house and (#O.placesOf(house.id) + R.pending(house.id) + writingOf(houseKey)) or 0

    if not house or house.owner == identifier then used = used + #R.openBy(identifier) + writingOf(ownKey) end
    if used >= O.limit() then return nil, "phone_owner_full" end

    local houseId = house and house.id or R.START
    local key = houseKey or ownKey

    writing[key] = writingOf(key) + 1

    local function letGo()
        writing[key] = writingOf(key) > 1 and writing[key] - 1 or nil
    end

    local floatBefore = house and house.money
    local paid, short = charge(source, house, price, purse, account)

    if not paid then
        letGo()

        return nil, short
    end

    local now = os.time()
    local ready = now + R.delay()
    local name = functions.PlayerName(source)
    local written, id = pcall(MySQL.insert.await,
        "INSERT INTO gg_studio_casino_orders (house, what, price, by_id, by_name, at, ready, taken, taken_by) VALUES (?, ?, ?, ?, ?, ?, ?, 0, '')",
        { houseId, what, price, identifier or "", name, now, ready }
    )

    letGo()

    if not written then
        gg.print.error(("My Casino: an order could not be written: %s"):format(tostring(id)))
        id = nil
    end

    if not id then
        refund(source, house, price, purse, account)

        return nil, "phone_owner_failed"
    end

    open[id] = { id = id, house = houseId, what = what, price = price, by = identifier or "", name = name, at = now, ready = ready }

    if house and O.activity then O.activity.note(house.id, source, account == "casino" and "order_casino" or "order_bank", price, what) end

    if casino.log then
        casino.log.add("casino.owner", source, {
            kind = "order", amount = price, casino = house and house.name or nil, account = account, order = id, item = what,
            float = account == "casino" and casino.log.change and casino.log.change(floatBefore, house.money) or nil,
        })
    end

    if ready <= now then
        landed[id] = true
        R.sync()
    end

    return true
end

local function moveRows(identifier, house)
    local ok, err = pcall(MySQL.update.await, "UPDATE gg_studio_casino_orders SET house = ? WHERE house = 0 AND by_id = ?", { house, identifier })

    if not ok then gg.print.error(("My Casino: could not move %s's first orders into casino %d: %s"):format(identifier, house, tostring(err))) end
end

function R.adopt(identifier, house)
    house = tonumber(house)

    if not identifier or identifier == "" or not house or house == R.START then return end

    local any = false

    for _, order in pairs(open) do
        if order.house == R.START and order.by == identifier then
            order.house = house
            any = true
        end
    end

    local kept = done[R.START]

    if kept then
        local moved = {}

        for index = #kept, 1, -1 do
            if kept[index].by == identifier then
                local order = table.remove(kept, index)

                order.house = house
                moved[#moved + 1] = order
            end
        end

        if #moved > 0 then
            any = true
            done[house] = done[house] or {}

            for _, order in ipairs(moved) do done[house][#done[house] + 1] = order end

            table.sort(done[house], function(a, b) return (a.taken or 0) > (b.taken or 0) end)
            while #done[house] > R.SHOWN do table.remove(done[house]) end
        end
    end

    if not any then return end

    moveRows(identifier, house)
    R.sync()
end

local function refuse(source, key)
    tell(source, key)

    return { ok = false, why = key }
end

local function putBack(note, order)
    local id = tonumber(note.order)

    if not id then return true end

    local ok, changed = pcall(MySQL.update.await, "UPDATE gg_studio_casino_orders SET taken = 0, taken_by = '' WHERE id = ? AND taken = ?", { id, whole(note.taken) })

    if not ok or changed == nil then
        stuck[id] = note

        return false
    end

    stuck[id] = nil
    DeleteResourceKvp(NOTE .. id)

    if loaded and not open[id] then
        local house = tonumber(note.house)
        local by = type(note.by_id) == "string" and note.by_id or ""

        if house == R.START then house = ownedBy(by) or house end

        order = order or ((O.get(house) or (house == R.START and by ~= "")) and (note.what == "machine" or note.what == "table") and {
            id = id, house = house, what = note.what, price = whole(note.price), by = by,
            name = note.name, at = whole(note.at), ready = whole(note.ready),
        })

        if order then
            open[id] = order
            landed[id] = true
            R.sync()
        end
    end

    return true
end

local function noRoom(what)
    return what == "table" and "owners_pickup_no_room_table" or "owners_pickup_no_room_machine"
end

local function start(source)
    if not loaded then return refuse(source, "phone_err_refused") end

    local now = GetGameTimer()

    if startAt[source] and now - startAt[source] < R.GAP_MS then return { ok = false, why = "phone_err_slow" } end

    startAt[source] = now

    if release(source) then R.sync() end

    if not functions.Near(source, R.pickup(), R.REACH) then return refuse(source, "owners_pickup_far") end

    local waiting = R.waitingFor(source)
    local order = waiting[1]

    if not order then
        sendTo(source, true)

        return refuse(source, "owners_pickup_empty")
    end

    local okCarry, carry = pcall(gg.inventory.canCarryitem, source, { item = O.ITEMS[order.what], count = 1 })

    if okCarry and carry == false then return refuse(source, noRoom(order.what)) end

    holds[order.id] = { source = source, at = now }
    holding[source] = order.id

    R.sync()

    return { ok = true, ms = R.PICK_MS, what = order.what, left = #waiting }
end

local function finish(source)
    local id = holding[source]
    local hold = id and heldBy(id)

    if not hold or hold.source ~= source then
        release(source)
        sendTo(source, true)

        return refuse(source, "owners_pickup_empty")
    end

    if GetGameTimer() - hold.at < R.PICK_MS * 0.9 then
        release(source)
        R.sync()

        return refuse(source, "phone_err_refused")
    end

    release(source)

    local order = open[id]
    local identifier = functions.Identifier(source)

    if not order then
        R.sync()

        return refuse(source, "owners_pickup_empty")
    end

    if not takes(order, identifier) then
        R.sync()

        return refuse(source, "owners_pickup_not_yours")
    end

    if not functions.Near(source, R.pickup(), R.REACH) then
        R.sync()

        return refuse(source, "owners_pickup_far")
    end

    open[id] = nil

    local stamp = os.time()
    local note = {
        order = id, taken = stamp, by = identifier, house = order.house, what = order.what, price = order.price,
        by_id = order.by, name = order.name, at = order.at, ready = order.ready,
    }

    SetResourceKvp(NOTE .. id, json.encode(note))

    local ok, changed = pcall(MySQL.update.await, "UPDATE gg_studio_casino_orders SET taken = ?, taken_by = ? WHERE id = ? AND taken = 0", { stamp, identifier, id })

    if not ok or changed == nil then
        putBack(note, order)
        R.sync()

        return refuse(source, "phone_owner_failed")
    end

    if (tonumber(changed) or 0) < 1 then
        DeleteResourceKvp(NOTE .. id)
        R.sync()

        return refuse(source, "phone_owner_failed")
    end

    if not O.giveItem(source, O.ITEMS[order.what], nil) then
        putBack(note, order)
        R.sync()

        return refuse(source, noRoom(order.what))
    end

    DeleteResourceKvp(NOTE .. id)

    order.taken, order.takenBy = stamp, functions.PlayerName(source)
    done[order.house] = done[order.house] or {}
    table.insert(done[order.house], 1, order)

    while #done[order.house] > keptOf(order.house) do table.remove(done[order.house]) end

    tell(source, order.what == "machine" and "owners_pickup_took_machine" or "owners_pickup_took_table", "success")
    R.sync()

    if order.house ~= R.START then floorChanged(order.house) end

    return { ok = true, what = order.what, left = #R.waitingFor(source) }
end

local function guarded(name, fn)
    return function(source)
        local ok, out = pcall(fn, source)

        if ok then return out end

        release(source)
        gg.print.error(("%s for %s: %s"):format(name, tostring(source), tostring(out)))

        return { ok = false, why = "phone_err_refused" }
    end
end

gg.rpc.handle("owners:pickup_start", guarded("Starting an order at the Machine Pickup", start))
gg.rpc.handle("owners:pickup_done", guarded("Taking an order at the Machine Pickup", finish))

RegisterNetEvent("gg_casino:owners:pickup_cancel", function()
    if release(source) then R.sync() end
end)

local function arrivals()
    local now, any, buyers = os.time(), {}, {}

    for id, order in pairs(open) do
        if not landed[id] and order.ready <= now then
            landed[id] = true

            if order.house == R.START then
                buyers[order.by] = true
            else
                any[order.house] = true
            end
        end
    end

    if not next(any) and not next(buyers) then return end

    R.sync()

    for house in pairs(any) do
        floorChanged(house)

        for _, player in ipairs(GetPlayers()) do
            local source = tonumber(player)

            if source and collects(house, functions.Identifier(source)) then tell(source, "owners_order_at_pickup", "success") end
        end
    end

    if not next(buyers) then return end

    for _, player in ipairs(GetPlayers()) do
        local source = tonumber(player)
        local identifier = source and functions.Identifier(source)

        if identifier and buyers[identifier] then tell(source, "owners_order_at_pickup", "success") end
    end
end

local function settleNotes()
    local keys = {}
    local handle = StartFindKvp(NOTE)

    if handle and handle ~= -1 then
        while true do
            local key = FindKvp(handle)

            if not key then break end

            keys[#keys + 1] = key
        end

        EndFindKvp(handle)
    end

    for _, key in ipairs(keys) do
        local note = decode(GetResourceKvpString(key))
        local id = note and tonumber(note.order)

        if id then
            if putBack(note) then
                gg.print.log(("My Casino: order %d was being handed over when the server stopped; it waits at the Machine Pickup again"):format(id))
            end
        else
            DeleteResourceKvp(key)
        end
    end
end

CreateThread(function()
    functions.WaitForSchema(30000)

    while not O.ready() do Wait(500) end

    settleNotes()

    local now = os.time()
    local late = {}

    for _, row in ipairs(MySQL.query.await("SELECT * FROM gg_studio_casino_orders WHERE taken = 0") or {}) do
        local order = {
            id = row.id, house = tonumber(row.house), what = row.what, price = whole(row.price), by = row.by_id, name = row.by_name,
            at = whole(row.at), ready = whole(row.ready),
        }
        local theirs = order.house == R.START and type(order.by) == "string" and order.by ~= ""

        if theirs and ownedBy(order.by) then
            order.house = ownedBy(order.by)
            late[order.by] = order.house
        end

        if (O.get(order.house) or (theirs and order.house == R.START)) and (order.what == "machine" or order.what == "table") then
            open[order.id] = order

            if order.ready <= now then landed[order.id] = true end
        end
    end

    for _, row in ipairs(MySQL.query.await("SELECT * FROM gg_studio_casino_orders WHERE taken > 0 ORDER BY taken DESC LIMIT 500") or {}) do
        local house = tonumber(row.house)

        if house == R.START and type(row.by_id) == "string" and row.by_id ~= "" and ownedBy(row.by_id) then
            house = ownedBy(row.by_id)
            late[row.by_id] = house
        end

        done[house] = done[house] or {}

        if #done[house] < keptOf(house) then
            done[house][#done[house] + 1] = {
                id = row.id, house = house, what = row.what, price = whole(row.price), by = row.by_id, name = row.by_name,
                at = whole(row.at), ready = whole(row.ready), taken = whole(row.taken), takenBy = "",
            }
        end
    end

    for identifier, house in pairs(late) do moveRows(identifier, house) end

    loaded = true

    R.sync(true)

    local turn = 0

    while true do
        Wait(WATCH_MS)

        turn = turn + 1

        arrivals()

        for _, note in pairs(stuck) do putBack(note) end

        local expired = false

        for id, hold in pairs(holds) do
            if GetGameTimer() - hold.at > R.HOLD_MS then
                release(hold.source)
                expired = true
            end
        end

        if expired or turn % SWEEP_TURNS == 0 then R.sync() end
    end
end)

function R.ready()
    return loaded
end

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == "settings.owners.pickup" then
            if loaded then R.sync(true) end

            return
        end
    end
end)

AddEventHandler("gg_casino:places:want", function()
    local source = source
    local places = casino.places

    if places and places.wantAnswered and not places.wantAnswered(source) then return end

    CreateThread(function()
        while not loaded do Wait(500) end

        if not functions.Online(source) then return end

        asked[source] = true
        sendTo(source, true)
    end)
end)

AddEventHandler("playerDropped", function()
    local source = source
    local had = release(source)

    asked[source], sent[source], startAt[source] = nil, nil, nil

    if had then R.sync() end
end)
