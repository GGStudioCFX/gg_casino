casino = casino or {}

local M = {}
casino.meters = M

local defs, values, points, hits, dirty, stamps = {}, {}, {}, {}, {}, {}
local fresh = {}
local loaded, loading = false, false
local changes = 0

local POINT_V = 2
local redrawn, redrawTold = 0, false

local PAGE = 500
local BATCH = 100

local function readAll()
    local after = ""

    repeat
        local rows = MySQL.query.await("SELECT meter, value, data, hits, updated_at FROM gg_studio_casino_meters WHERE meter > ? ORDER BY meter LIMIT ?", { after, PAGE }) or {}

        for _, row in ipairs(rows) do
            values[row.meter] = tonumber(row.value) or 0
            hits[row.meter] = tonumber(row.hits) or 0
            stamps[row.meter] = tonumber(row.updated_at) or 0

            local data = row.data and json.decode(row.data) or nil

            if type(data) == "table" and tonumber(data.at) then
                points[row.meter] = tonumber(data.at)
                fresh[row.meter] = tonumber(data.v) == POINT_V or nil
            end

            after = row.meter
        end
    until #rows < PAGE
end

local function load()
    if loaded then return end

    if loading then
        while loading do Wait(0) end

        if loaded then return end
    end

    loading = true

    functions.WaitForSchema()

    local ok, err = pcall(readAll)

    loading = false

    if not ok then error(err, 0) end

    loaded = true
end

local function drawPoint(def, key, from)
    if not def.cap or def.cap <= def.seed then
        fresh[key] = nil

        return nil
    end

    local F = casino.fair
    local share = (F and F.stream(F.seed(), "meter:" .. tostring(key), 0)()) or math.random()
    local low = math.min(def.cap, math.max(def.seed, tonumber(from) or def.seed))

    fresh[key] = true

    return low + share * (def.cap - low)
end

local function tellRedrawn()
    if redrawTold then return end

    redrawTold = true

    CreateThread(function()
        Wait(10000)

        gg.print.log(("Must-hit meters: %d hidden points drawn again from a fresh server seed, above each meter's value."):format(redrawn))

        redrawn, redrawTold = 0, false
    end)
end

function M.define(key, def)
    load()

    def = { seed = math.max(0, tonumber(def.seed) or 0), rate = math.max(0, tonumber(def.rate) or 0), cap = tonumber(def.cap) }
    defs[key] = def

    if values[key] == nil or values[key] < def.seed then
        values[key] = def.seed
        dirty[key] = true
        changes = changes + 1
    end

    if def.cap and (not points[key] or points[key] > def.cap or points[key] < def.seed) then
        points[key] = drawPoint(def, key)
        dirty[key] = true
        changes = changes + 1
    elseif def.cap and not fresh[key] then
        points[key] = drawPoint(def, key, values[key])
        dirty[key] = true
        changes = changes + 1
        redrawn = redrawn + 1
        tellRedrawn()
    end

    return values[key]
end

function M.get(key)
    load()

    return math.floor(values[key] or (defs[key] and defs[key].seed) or 0)
end

function M.all(prefix)
    load()

    local out = {}

    for key, value in pairs(values) do
        if not prefix or key:sub(1, #prefix) == prefix then out[key] = math.floor(value) end
    end

    return out
end

function M.feed(key, bet)
    load()

    local def = defs[key]

    if not def then return 0, false end

    values[key] = (values[key] or def.seed) + math.max(0, tonumber(bet) or 0) * def.rate
    dirty[key] = true
    changes = changes + 1

    if def.cap and values[key] > def.cap then values[key] = def.cap end

    local due = points[key] ~= nil and values[key] >= points[key]

    return math.floor(values[key]), due
end

local function saveRows(keys, now)
    for first = 1, #keys, BATCH do
        local part, marks, args = {}, {}, {}
        local at = os.time()

        for i = first, math.min(#keys, first + BATCH - 1) do
            local key = keys[i]

            dirty[key], stamps[key] = nil, at
            part[#part + 1] = key
            marks[#marks + 1] = "(?, ?, ?, ?, ?)"

            local base = #args

            args[base + 1], args[base + 2] = key, values[key] or 0
            args[base + 3] = points[key] and json.encode({ at = points[key], v = fresh[key] and POINT_V or nil }) or "{}"
            args[base + 4], args[base + 5] = hits[key] or 0, at
        end

        local query = "INSERT INTO gg_studio_casino_meters (meter, value, data, hits, updated_at) VALUES " .. table.concat(marks, ", ")
            .. " ON DUPLICATE KEY UPDATE value = VALUES(value), data = VALUES(data), hits = VALUES(hits), updated_at = VALUES(updated_at)"

        local ok, err

        if now then ok, err = pcall(MySQL.update, query, args) else ok, err = pcall(MySQL.update.await, query, args) end

        if not ok then
            for _, key in ipairs(part) do dirty[key] = true end

            gg.print.error(("Meters not saved: %s"):format(tostring(err)))
        end
    end
end

local function save(key, now)
    saveRows({ key }, now)
end

function M.hit(key)
    load()

    local def = defs[key] or { seed = 0 }
    local paid = math.floor(values[key] or def.seed)

    values[key] = def.seed
    points[key] = drawPoint(def, key)
    hits[key] = (hits[key] or 0) + 1
    changes = changes + 1

    save(key)

    return paid
end

function M.changes()
    return changes
end

function M.add(key, amount)
    load()

    values[key] = math.max(0, (values[key] or 0) + (tonumber(amount) or 0))
    dirty[key] = true
    changes = changes + 1

    return math.floor(values[key])
end

local function flush(now)
    local keys = {}

    for key in pairs(dirty) do keys[#keys + 1] = key end

    saveRows(keys, now)
end

M.flush = flush

function M.prune(keep, days)
    load()

    local before = os.time() - math.floor((tonumber(days) or 0) * 86400)
    local gone = {}

    for key in pairs(values) do
        if not defs[key] and not dirty[key] and (stamps[key] or 0) < before and not keep(key) then gone[#gone + 1] = key end
    end

    local count = 0

    for first = 1, #gone, BATCH do
        local part = {}

        for i = first, math.min(#gone, first + BATCH - 1) do part[#part + 1] = gone[i] end

        local ok, err = pcall(MySQL.update.await, "DELETE FROM gg_studio_casino_meters WHERE meter IN (" .. string.rep("?", #part, ", ") .. ")", part)

        if not ok then
            gg.print.error(("Old meters not cleared: %s"):format(tostring(err)))

            break
        end

        for _, key in ipairs(part) do
            if defs[key] then dirty[key] = true else values[key], points[key], hits[key], stamps[key] = nil, nil, nil, nil end
        end

        count = count + #part
    end

    return count
end

CreateThread(function()
    while true do
        Wait(5000)

        if loaded and next(dirty) then
            local ok, err = pcall(flush)

            if not ok then gg.print.error(("Meters not saved: %s"):format(tostring(err))) end
        end
    end
end)

local S = {}
casino.saves = S

local saved, changed = {}, {}
local writing = {}

local function slot(identifier)
    saved[identifier] = saved[identifier] or {}

    return saved[identifier]
end

function S.get(identifier, key)
    if type(identifier) ~= "string" then return {} end

    local mine = slot(identifier)

    if mine[key] == nil then
        functions.WaitForSchema()

        local row = MySQL.single.await("SELECT data FROM gg_studio_casino_saves WHERE identifier = ? AND save = ?", { identifier, key })
        local data = row and row.data and json.decode(row.data) or nil

        if mine[key] == nil then mine[key] = type(data) == "table" and data or {} end
    end

    return mine[key]
end

function S.set(identifier, key, data)
    if type(identifier) ~= "string" then return end

    slot(identifier)[key] = data or {}
    changed[identifier .. "\0" .. key] = { identifier, key }
end

local function write(identifier, key, data, now)
    local query = [[
        INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE data = VALUES(data), updated_at = VALUES(updated_at)
    ]]
    local args = { identifier, key, json.encode(data or {}), os.time() }

    if now then return pcall(MySQL.update, query, args) end

    MySQL.update.await(query, args)
end

local function writeSave(identifier, key, data, now)
    local id = identifier .. "\0" .. key

    if now then
        changed[id] = nil

        return write(identifier, key, saved[identifier] and saved[identifier][key] or data, true)
    end

    while writing[id] do Wait(10) end

    writing[id] = true
    changed[id] = nil

    local ok, err = pcall(write, identifier, key, saved[identifier] and saved[identifier][key] or data)

    writing[id] = nil

    if not ok then
        changed[id] = changed[id] or { identifier, key }
        gg.print.error(("Save %s not written: %s"):format(tostring(key), tostring(err)))
    end

    return ok
end

local function flushSaves(only, now)
    local due = {}

    for id, pair in pairs(changed) do
        if not only or pair[1] == only then due[#due + 1] = { id, pair[1], pair[2], saved[pair[1]] and saved[pair[1]][pair[2]] } end
    end

    for _, row in ipairs(due) do
        if changed[row[1]] then writeSave(row[2], row[3], row[4], now) end
    end
end

function S.add(identifier, key, field, amount, now)
    amount = tonumber(amount) or 0

    if type(identifier) ~= "string" or amount == 0 then return false end

    local mine = slot(identifier)

    if now and mine[key] == nil then
        local path = "$." .. field

        return pcall(MySQL.update, [[
            INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE data = JSON_SET(IF(JSON_TYPE(COALESCE(data, '{}')) = 'OBJECT', data, '{}'), ?, CAST(COALESCE(JSON_EXTRACT(data, ?), 0) AS SIGNED) + ?), updated_at = VALUES(updated_at)
        ]], { identifier, key, json.encode({ [field] = amount }), os.time(), path, path, amount })
    end

    local data = mine[key] or S.get(identifier, key)

    data[field] = (tonumber(data[field]) or 0) + amount
    mine[key] = data
    changed[identifier .. "\0" .. key] = { identifier, key }

    if now then return writeSave(identifier, key, data, true) end

    CreateThread(function() writeSave(identifier, key, data) end)
    return true
end

function S.push(identifier, key, field, value, now)
    if type(identifier) ~= "string" or value == nil then return false end

    local mine = slot(identifier)

    if now and mine[key] == nil then
        local path = "$." .. field

        return pcall(MySQL.update, [[
            INSERT INTO gg_studio_casino_saves (identifier, save, data, updated_at) VALUES (?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE data = JSON_SET(IF(JSON_TYPE(COALESCE(data, '{}')) = 'OBJECT', COALESCE(data, '{}'), '{}'), ?, JSON_ARRAY_APPEND(COALESCE(JSON_EXTRACT(data, ?), JSON_ARRAY()), '$', JSON_EXTRACT(?, '$'))), updated_at = VALUES(updated_at)
        ]], { identifier, key, json.encode({ [field] = { value } }), os.time(), path, path, json.encode(value) })
    end

    local data = mine[key] or S.get(identifier, key)
    local list = {}

    for _, kept in ipairs(type(data[field]) == "table" and data[field] or {}) do list[#list + 1] = kept end

    list[#list + 1] = value
    data[field] = list
    mine[key] = data
    changed[identifier .. "\0" .. key] = { identifier, key }

    if now then return writeSave(identifier, key, data, true) end

    CreateThread(function() writeSave(identifier, key, data) end)
    return true
end

function S.clear(identifier, key)
    if type(identifier) ~= "string" then return false end

    local mine = slot(identifier)
    local old, empty = mine[key], {}

    mine[key] = empty

    local ok = writeSave(identifier, key, empty)

    if not ok and type(old) == "table" then
        local now = mine[key] or empty

        for field, value in pairs(old) do
            if type(value) == "number" then now[field] = (tonumber(now[field]) or 0) + value elseif now[field] == nil then now[field] = value end
        end

        mine[key] = now
        changed[identifier .. "\0" .. key] = { identifier, key }
    end

    return ok
end

CreateThread(function()
    while true do
        Wait(4000)

        if next(changed) then
            local ok, err = pcall(flushSaves)

            if not ok then gg.print.error(("Saves not written: %s"):format(tostring(err))) end
        end
    end
end)

AddEventHandler("playerDropped", function()
    local identifier = functions.Identifier(source)

    if not identifier then return end

    flushSaves(identifier)

    for _, pair in pairs(changed) do
        if pair[1] == identifier then return end
    end

    saved[identifier] = nil
end)

CreateThread(function()
    AddEventHandler("onResourceStop", function(resource)
        if resource ~= GetCurrentResourceName() then return end

        if loaded then flush(true) end

        flushSaves(nil, true)
    end)
end)
