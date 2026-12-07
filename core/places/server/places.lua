casino = casino or {}

local P = casino.places

P.hooks = P.hooks or {}

P.watchers = P.watchers or {}

local function told(place, what)
    for _, fn in ipairs(P.watchers) do
        local ok, err = pcall(fn, place, what)

        if not ok then gg.print.error(("Place %s watcher: %s"):format(tostring(place and place.id), tostring(err))) end
    end
end

function P.watch(fn)
    P.watchers[#P.watchers + 1] = fn
end

local list = {}
local loaded = false

local function decode(text)
    if type(text) ~= "string" or text == "" then return {} end

    local ok, value = pcall(json.decode, text)

    return ok and type(value) == "table" and value or {}
end

local function round(n, places)
    local m = 10 ^ (places or 3)

    return math.floor((tonumber(n) or 0) * m + 0.5) / m
end

function P.public(place)
    local out = {
        id    = place.id,
        kind  = place.kind,
        model = place.model,
        x     = place.x,
        y     = place.y,
        z     = place.z,
        h     = place.heading,
    }

    if type(place.data) == "table" and type(place.data.dealer) == "table" then out.dealer = place.data.dealer end

    if type(place.data) == "table" and tonumber(place.data.house) then out.house = tonumber(place.data.house) end

    if type(place.data) == "table" and place.data.casino ~= nil then out.casino = tostring(place.data.casino) end

    if type(place.data) == "table" and type(place.data.least) == "string" and place.data.least ~= "" then out.least = place.data.least end

    if type(place.data) == "table" and type(place.data.zone) == "table" then out.zone = place.data.zone end

    if type(place.data) == "table" and casino.looks then out.colors = casino.looks.clean(place.data.colors) end

    if type(place.data) == "table" and type(place.data.off) == "table" then out.off = true end

    local hook = P.hooks[place.kind]

    if hook and hook.public then
        local ok, extra = pcall(hook.public, place)

        if ok and type(extra) == "table" then
            for key, value in pairs(extra) do out[key] = value end
        end
    end

    return out
end

local buckets = {}

local function bucketOf(source)
    return GetPlayerRoutingBucket(source) or 0
end

P.hides = P.hides or {}

local function hiddenFrom(place, source)
    for _, hide in ipairs(P.hides) do
        local ok, yes = pcall(hide, place, source)

        if ok and yes then return true end
    end

    return false
end

function P.shownTo(place, source)
    return bucketOf(source) == (place.bucket or 0) and not hiddenFrom(place, source)
end

function P.send(place, target)
    if target then
        if hiddenFrom(place, target) then return end

        return TriggerClientEvent("gg_casino:places:set", target, P.public(place))
    end

    local public = P.public(place)

    for _, player in ipairs(GetPlayers()) do
        local source = tonumber(player)

        if P.shownTo(place, source) then TriggerClientEvent("gg_casino:places:set", source, public) end
    end
end

function P.get(id)
    return list[tonumber(id)]
end

function P.all()
    return list
end

local function rowToPlace(row)
    return {
        id      = row.id,
        kind    = row.game,
        model   = row.model,
        x       = round(row.x),
        y       = round(row.y),
        z       = round(row.z),
        heading = round(row.heading, 2),
        bucket  = row.bucket or 0,
        owner   = row.owner,
        data    = decode(row.data),
    }
end

-- Whole-floor lists go out a few players at a time (FLOOR_AT_ONCE every FLOOR_GAP ms), never to everyone in one tick:
-- a big floor is tens of kilobytes for each player.
local FLOOR_AT_ONCE, FLOOR_GAP = 8, 100

local function sendFloorsPaced(ids)
    CreateThread(function()
        for i, source in ipairs(ids) do
            if functions.Online(source) then P.sendFloor(source) end
            if i % FLOOR_AT_ONCE == 0 and ids[i + 1] then Wait(FLOOR_GAP) end
        end
    end)
end

function P.load()
    functions.WaitForSchema(30000)

    MySQL.update.await("DELETE FROM gg_studio_casino_places WHERE game IN ('bank_halo', 'crown_sign')")

    local rows = MySQL.query.await("SELECT * FROM gg_studio_casino_places") or {}

    local retire = P.retire

    for _, row in ipairs(rows) do
        if retire and (not P.KINDS[row.game] or P.retireKept(row.game)) then row = retire(row) end
        if row and P.KINDS[row.game] then list[row.id] = rowToPlace(row) end
    end

    if P.retireDone then P.retireDone() end

    loaded = true

    for _, place in pairs(list) do
        local hook = P.hooks[place.kind]

        if hook and hook.loaded then pcall(hook.loaded, place) end
    end

    told(nil, "loaded")

    local ids = {}

    for _, player in ipairs(GetPlayers()) do ids[#ids + 1] = tonumber(player) end

    sendFloorsPaced(ids)
end

function P.ready()
    return loaded
end

function P.publicList(bucket, source)
    local out = {}

    for _, place in pairs(list) do
        if (bucket == nil or (place.bucket or 0) == bucket) and not (source and hiddenFrom(place, source)) then
            out[#out + 1] = P.public(place)
        end
    end

    return out
end

function P.sendFloor(source)
    local bucket = bucketOf(source)

    buckets[source] = bucket
    TriggerClientEvent("gg_casino:places:all", source, P.publicList(bucket, source))
end

function P.sendFloors()
    local ids = {}

    for source in pairs(buckets) do ids[#ids + 1] = source end

    sendFloorsPaced(ids)
end

function P.add(kind, at, opts)
    opts = opts or {}

    local def = P.KINDS[kind]

    if not def then return nil, "no such kind" end

    local model = opts.model or def.model

    if not P.fits(kind, model) then return nil, "that model is not one of this kind's" end

    local x, y, z, heading = round(at.x), round(at.y), round(at.z), round(at.heading or at.w or 0.0, 2)
    local data = opts.data or {}

    local id = MySQL.insert.await(
        "INSERT INTO gg_studio_casino_places (game, model, x, y, z, heading, bucket, owner, data, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        { kind, model, x, y, z, heading, opts.bucket or 0, opts.owner, json.encode(data), os.time() }
    )

    if not id then return nil, "the database did not take it" end

    local place = { id = id, kind = kind, model = model, x = x, y = y, z = z, heading = heading, bucket = opts.bucket or 0, owner = opts.owner, data = data }

    list[id] = place

    local hook = P.hooks[kind]

    if hook and hook.added then
        local ok, err = pcall(hook.added, place)

        if not ok then gg.print.error(("Place %d (%s): %s"):format(id, kind, tostring(err))) end
    end

    P.send(place)
    told(place, "added")

    return place
end

function P.save(place)
    MySQL.update.await("UPDATE gg_studio_casino_places SET data = ? WHERE id = ?", { json.encode(place.data or {}), place.id })
    P.send(place)
    told(place, "changed")
end

local retyping = {}

function P.retype(id, change)
    local place = list[tonumber(type(id) == "table" and id.id or id)]

    if not place then return nil, "no such place" end
    if retyping[place.id] then return nil, "it is being changed already" end

    change = change or {}

    local kind = change.kind or place.kind
    local def = P.KINDS[kind]

    if not def then return nil, "no such kind" end

    local model = change.model or (kind == place.kind and place.model) or def.model

    if not P.fits(kind, model) then return nil, "that model is not one of this kind's" end

    local after = {
        id = place.id, kind = kind, model = model,
        x = round(change.x or place.x), y = round(change.y or place.y), z = round(change.z or place.z),
        heading = round(change.heading or place.heading, 2),
        bucket = place.bucket or 0, owner = place.owner, data = change.data or place.data or {},
    }

    retyping[place.id] = true

    local okDb, done = pcall(MySQL.update.await,
        "UPDATE gg_studio_casino_places SET game = ?, model = ?, x = ?, y = ?, z = ?, heading = ?, data = ? WHERE id = ?",
        { kind, model, after.x, after.y, after.z, after.heading, json.encode(after.data), place.id }
    )

    retyping[place.id] = nil

    if not okDb then return nil, "the database did not take it: " .. tostring(done) end
    if not done or done < 1 then return nil, "the database did not take it" end

    if list[place.id] ~= place then return nil, "it was taken away while it changed" end

    local hook = P.hooks[place.kind]
    local moving = change.moved == true and kind == place.kind and model == place.model and hook and hook.moved

    if moving then
        list[place.id] = after

        local ok, err = pcall(hook.moved, after, place)

        if not ok then gg.print.error(("Place %d (%s) moved: %s"):format(place.id, kind, tostring(err))) end

        hook = nil
    elseif hook and hook.removed then
        pcall(hook.removed, place)
    end

    if not moving then
        list[place.id] = after
        hook = P.hooks[kind]
    end

    if hook and hook.added then
        local ok, err = pcall(hook.added, after)

        if not ok then gg.print.error(("Place %d (%s): %s"):format(place.id, kind, tostring(err))) end
    end

    local public = P.public(after)

    for _, player in ipairs(GetPlayers()) do
        local source = tonumber(player)

        if P.shownTo(after, source) then TriggerClientEvent("gg_casino:places:swap", source, public) end
    end

    told(after, "swapped")

    return after
end

function P.remove(id)
    local place = list[tonumber(id)]

    if not place then return false end

    list[place.id] = nil

    local hook = P.hooks[place.kind]

    if hook and hook.removed then pcall(hook.removed, place) end

    MySQL.update.await("DELETE FROM gg_studio_casino_places WHERE id = ?", { place.id })
    TriggerClientEvent("gg_casino:places:gone", -1, place.id)
    told(place, "removed")

    return true
end

function P.nearest(coords, within, test)
    local best, bestDistance = nil, within or 5.0

    for _, place in pairs(list) do
        if not test or test(place) then
            local distance = functions.Distance(coords, place)

            if distance <= bestDistance then best, bestDistance = place, distance end
        end
    end

    return best, bestDistance
end

local WANT_MS = 5000
local wantAt = {}

function P.wantAnswered(source)
    local last = wantAt[tonumber(source)]

    return last == nil or last.ok == true
end

AddEventHandler("playerDropped", function()
    wantAt[source] = nil
end)

RegisterNetEvent("gg_casino:places:want", function()
    local source = source
    local now = GetGameTimer()
    local last = wantAt[source]

    if last and now - last.at < WANT_MS then
        last.ok = false

        return
    end

    wantAt[source] = { at = now, ok = true }

    TriggerClientEvent("gg_casino:me", source, { staff = casino.wheels and casino.wheels.staff(source) or false })

    if not loaded then return end

    P.sendFloor(source)
end)

CreateThread(function()
    while true do
        Wait(2000)

        if loaded then
            for source, bucket in pairs(buckets) do
                if not functions.Online(source) then
                    buckets[source] = nil
                elseif bucketOf(source) ~= bucket then
                    P.sendFloor(source)
                end
            end
        end
    end
end)

AddEventHandler("playerDropped", function()
    buckets[source] = nil
end)

CreateThread(P.load)
