casino = casino or {}

local O = casino.owners
local P = casino.places

local U = {}

O.upkeep = U

local DAY = 86400
local TICK_MS = 60000
local CHUNK = 200
local EPS = 1e-6

local due = {}
local houseOf = {}
local since = {}
local stored = {}
local funded = {}
local cutOf = {}
local loaded = false

local function mine(place)
    return type(place) == "table" and O.houseOf(place) ~= nil and O.typeOf(place.kind) ~= nil
end

function U.switchedOn(place)
    return O.on() and not O.closed(place)
end

function U.running(place)
    return U.switchedOn(place)
end

function U.rateOf(place)
    return O.upkeepOf(place.kind)
end

function U.count(place, now)
    if not loaded or not mine(place) then return end

    now = now or os.time()

    local from = since[place.id]

    houseOf[place.id] = O.houseOf(place)

    if from and now <= from then return end

    since[place.id] = now

    if not from or not U.running(place) then return end

    local rate = U.rateOf(place)

    if rate > 0 then due[place.id] = (due[place.id] or 0) + rate * (now - from) / DAY end
end

function U.dayOf(id)
    local total = 0

    for _, place in ipairs(O.placesOf(id)) do
        if O.typeOf(place.kind) and U.switchedOn(place) then total = total + U.rateOf(place) end
    end

    return total
end

function U.owedOf(placeId)
    return due[tonumber(placeId)] or 0
end

local function bill(placeId, all)
    local owed = due[placeId] or 0
    local dollars = all and math.ceil(owed - EPS) or math.floor(owed + EPS)

    if dollars < 1 then
        if all then due[placeId] = 0 end

        return 0
    end

    local id = houseOf[placeId]

    if not id or not O.get(id) then
        due[placeId] = 0

        return 0
    end

    due[placeId] = math.max(0, owed - dollars)

    O.bill(id, dollars, placeId, true)

    return dollars
end

local UPSERT = "INSERT INTO gg_studio_casino_upkeep (place, house, due, updated_at) VALUES %s ON DUPLICATE KEY UPDATE house = VALUES(house), due = VALUES(due), updated_at = VALUES(updated_at)"

local function write(final)
    local rows = {}

    for id, owed in pairs(due) do
        if stored[id] == nil or math.abs(stored[id] - owed) > EPS then rows[#rows + 1] = { id = id, owed = owed } end
    end

    local now = os.time()

    for from = 1, #rows, CHUNK do
        local to = math.min(#rows, from + CHUNK - 1)
        local marks, args = {}, {}

        for index = from, to do
            local row = rows[index]

            marks[#marks + 1] = "(?, ?, ?, ?)"
            args[#args + 1] = row.id
            args[#args + 1] = houseOf[row.id] or 0
            args[#args + 1] = row.owed
            args[#args + 1] = now
        end

        local query = UPSERT:format(table.concat(marks, ", "))

        if final then
            MySQL.query(query, args)
        else
            local ok, result = pcall(MySQL.query.await, query, args)

            if ok and result ~= nil then
                for index = from, to do stored[rows[index].id] = rows[index].owed end
            end
        end
    end
end

local function forget(placeId)
    local had = stored[placeId] ~= nil

    due[placeId], houseOf[placeId], since[placeId], stored[placeId] = nil, nil, nil, nil

    if had then MySQL.update("DELETE FROM gg_studio_casino_upkeep WHERE place = ?", { placeId }) end
end

local function tellOwner(id, key, status, ...)
    local house = O.get(id)

    if not house or not (O.alerts and O.alerts.on(house.owner)) then return end

    for _, player in ipairs(GetPlayers()) do
        local target = tonumber(player)

        if target and functions.Identifier(target) == house.owner then functions.Notify(target, key, status, ...) end
    end
end

function U.cut(id, now)
    local house = O.get(id)

    if not house or house.money >= 0 then return 0 end

    now = now or os.time()

    local count = 0

    for _, place in ipairs(O.placesOf(id)) do
        if O.typeOf(place.kind) and not O.closed(place) then
            U.count(place, now)

            if type(place.data) ~= "table" then place.data = {} end

            place.data.off = { by = "upkeep", unpaid = true, at = now }

            if O.keepData(place) then
                count = count + 1
            else
                place.data.off = nil
            end
        end
    end

    if count > 0 then
        cutOf[house.id] = true

        O.check(house.id)
        tellOwner(house.id, "owners_upkeep_cut", "error", house.name or "")

        if O.activity then O.activity.note(house.id, nil, "power_cut", -house.money, tostring(count)) end
        if O.tablet then O.tablet.floorChanged(house.id) end
    end

    return count
end

function U.restore(id, now)
    local house = O.get(id)

    if not house or house.money < 0 then return 0 end

    cutOf[house.id] = nil
    now = now or os.time()

    local count = 0

    for _, place in ipairs(O.placesOf(house.id)) do
        local off = type(place.data) == "table" and place.data.off

        if O.typeOf(place.kind) and type(off) == "table" and off.unpaid then
            U.count(place, now)

            place.data.off = nil

            if O.keepData(place) then
                count = count + 1
            else
                place.data.off, cutOf[house.id] = off, true
            end
        end
    end

    if count > 0 then
        O.check(house.id)

        tellOwner(house.id, "owners_upkeep_back", "success", house.name or "", count)

        if O.activity then O.activity.note(house.id, nil, "power_back", house.money, tostring(count)) end
        if O.tablet then O.tablet.floorChanged(house.id) end
    end

    return count
end

function U.checked(id, isFunded)
    id = tonumber(id)

    if not id then return end

    isFunded = isFunded == true

    if loaded and funded[id] ~= nil and funded[id] ~= isFunded then
        local now = os.time()

        for _, place in ipairs(O.placesOf(id)) do U.count(place, now) end
    end

    funded[id] = isFunded

    if loaded and cutOf[id] then
        local house = O.get(id)

        if house and house.money >= 0 then U.restore(id) end
    end
end

function U.tick(now)
    if not loaded then return end

    now = now or os.time()

    local billed = {}

    for _, place in pairs(P.all()) do
        if mine(place) then
            U.count(place, now)

            if bill(place.id) > 0 then billed[houseOf[place.id]] = true end
        end
    end

    for id in pairs(billed) do
        O.check(id)
        U.cut(id, now)
    end

    write(false)
end

P.watch(function(place, what)
    if not loaded or not mine(place) then return end

    if what == "added" then
        since[place.id] = os.time()
        houseOf[place.id] = O.houseOf(place)

        if type(place.data) == "table" and type(place.data.off) == "table" and place.data.off.unpaid then cutOf[houseOf[place.id]] = true end
    elseif what == "removed" then
        U.count(place)

        local id = houseOf[place.id]

        if bill(place.id, true) > 0 and id then
            O.check(id)
            U.cut(id)
        end

        forget(place.id)
    end
end)

CreateThread(function()
    functions.WaitForSchema(30000)

    while not P.ready() or not O.ready() do Wait(500) end

    local rows = MySQL.query.await("SELECT place, house, due FROM gg_studio_casino_upkeep") or {}
    local now = os.time()

    for _, row in ipairs(rows) do
        local id = tonumber(row.place)
        local place = id and P.get(id)

        if place and mine(place) then
            due[id] = tonumber(row.due) or 0
            stored[id] = due[id]
            houseOf[id] = O.houseOf(place)
        elseif id then
            MySQL.update("DELETE FROM gg_studio_casino_upkeep WHERE place = ?", { id })
        end
    end

    for _, place in pairs(P.all()) do
        if mine(place) then
            since[place.id] = now
            houseOf[place.id] = O.houseOf(place)

            if type(place.data) == "table" and type(place.data.off) == "table" and place.data.off.unpaid then cutOf[houseOf[place.id]] = true end
        end
    end

    loaded = true

    local cut = {}

    for id in pairs(cutOf) do cut[#cut + 1] = id end

    for _, id in ipairs(cut) do
        local house = O.get(id)

        if house and house.money >= 0 then pcall(U.restore, id, now) end
    end

    while true do
        Wait(TICK_MS)

        local ok, err = pcall(U.tick)

        if not ok then gg.print.error(("Player casinos upkeep: %s"):format(tostring(err))) end
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() or not loaded then return end

    local now = os.time()

    for _, place in pairs(P.all()) do
        if mine(place) then
            U.count(place, now)
            bill(place.id)
        end
    end

    write(true)
end)
