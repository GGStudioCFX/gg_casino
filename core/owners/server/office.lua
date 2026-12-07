casino = casino or {}

local BZ = casino.business
local OF = casino.office
local P = casino.places

local VENUE_KEY = "gg_casino_venue"
local ASK_WINDOW_MS, ASK_MOST = 2000, 12
local PUSH_MS = 1000
local USING_MS = 60000

local ACTIONS = { who = true, open = true, place = true, power = true, leave = true }

P.hooks = P.hooks or {}
P.hooks[BZ.DESK] = P.hooks[BZ.DESK] or {}
P.hooks[BZ.DESK].public = function(place)
    local own = type(place.data) == "table" and place.data.own

    if type(own) ~= "table" then return nil end

    local function num(value, low, high, default)
        value = tonumber(value)

        if not value then return default end

        return math.max(low, math.min(high, value))
    end

    local model

    for _, name in ipairs(BZ.CHAIRS) do
        if own.model == name then model = name end
    end

    if own.auto then
        return { own = { auto = true, seat = own.seat ~= nil and num(own.seat, 0.3, 0.8, nil) or nil, model = model } }
    end

    return { own = {
        top    = num(own.top, 0.3, 1.5, BZ.OWN.top),
        chair  = num(own.chair, 0.3, 2.0, BZ.OWN.chair),
        screen = num(own.screen, -0.6, 0.6, BZ.OWN.screen),
        seat   = own.seat ~= nil and num(own.seat, 0.3, 0.8, nil) or nil,
        model  = model,
    } }
end

local venues = {}
local asks = {}
local using = {}

local function no(why, extra)
    local out = { ok = false, why = why, text = lang:get(why) }

    for key, value in pairs(extra or {}) do out[key] = value end

    return out
end

local function readVenue(resource)
    local path = GetResourceMetadata(resource, VENUE_KEY, 0)

    if not path or path == "" then return nil end

    local ok, venue = pcall(json.decode, LoadResourceFile(resource, path) or "")

    if not ok or type(venue) ~= "table" or type(venue.p0) ~= "table" then return nil end

    local a = math.rad(tonumber(venue.ang) or 0.0)
    local x0, y0, floor = tonumber(venue.p0[1]) or 0.0, tonumber(venue.p0[2]) or 0.0, tonumber(venue.ffl) or 0.0
    local out = {}

    for _, seat in ipairs(type(venue.seats) == "table" and venue.seats or {}) do
        local at = type(seat) == "table" and seat.computer

        if type(at) == "table" and type(seat.name) == "string" then
            local u, v = tonumber(at.u) or 0.0, tonumber(at.v) or 0.0

            out[OF.venueId(resource, seat.name)] = {
                x = x0 + u * math.cos(a) - v * math.sin(a), y = y0 + u * math.sin(a) + v * math.cos(a), z = floor + (tonumber(at.z) or 0.0),
            }
        end
    end

    return next(out) and out or nil
end

local function scan()
    for index = 0, GetNumResources() - 1 do
        local resource = GetResourceByFindIndex(index)

        if resource and GetResourceState(resource) == "started" then venues[resource] = readVenue(resource) end
    end
end

local function computerOf(id)
    if type(id) ~= "string" or #id > 160 then return nil end

    local desk = tonumber(id:match("^desk:(%d+)$"))

    if desk then
        local place = P.get(desk)

        if not place or place.kind ~= BZ.DESK then return nil end

        return { x = place.x, y = place.y, z = place.z, bucket = place.bucket or 0, row = BZ.rowOf(place) }
    end

    for _, list in pairs(venues) do
        local at = list[id]

        if at then return { x = at.x, y = at.y, z = at.z, bucket = 0, row = BZ.rowAt(at.x, at.y, at.z, 0) } end
    end

    return nil
end

local function roleAt(source, c)
    if casino.builder.allowed(source) then return "admin" end

    return c.work and BZ.roleIn(source, c) or nil
end

local function tooMany(source)
    local now = GetGameTimer()
    local mine = asks[source]

    if not mine or now - mine.from >= ASK_WINDOW_MS then
        asks[source] = { from = now, n = 1 }

        return false
    end

    mine.n = mine.n + 1

    return mine.n > ASK_MOST
end

gg.rpc.handle("office", { busy = false }, function(source, id, action, placeId, on)
    if type(action) ~= "string" or not ACTIONS[action] then return no("phone_err_refused") end

    if action == "leave" then
        using[source] = nil

        return { ok = true }
    end

    if tooMany(source) then return no("phone_err_slow") end

    local pc = computerOf(id)

    if not pc or not pc.row then return no("office_none") end
    if (GetPlayerRoutingBucket(source) or 0) ~= pc.bucket or not functions.Near(source, pc, action == "who" and OF.SEE or OF.REACH) then
        return no("seat_too_far")
    end

    local c = pc.row
    local role = roleAt(source, c)

    if action == "who" then return { ok = true, name = c.name, role = role } end
    if not role then return no("office_locked", { name = c.name }) end

    using[source] = { casino = c.id, at = GetGameTimer() }

    if action == "open" then
        local out, why = BZ.office(source, c, role)

        return out or no(why)
    end

    local place = P.get(tonumber(placeId) or 0)
    local mine = place and BZ.rowOf(place)

    if not mine or mine.id ~= c.id then return no("phone_owner_gone") end

    if action == "place" then
        local out, why = BZ.place(source, place, role)

        return out or no(why)
    end

    local out, why = BZ.power(source, place, on ~= false, role)

    return out or no(why)
end)

local due = {}

P.watch(function(place)
    if not place then return end

    local c = BZ.rowOf(place)

    if not c or due[c.id] then return end

    due[c.id] = true

    SetTimeout(PUSH_MS, function()
        due[c.id] = nil

        local now = GetGameTimer()

        for source, use in pairs(using) do
            if use.casino == c.id and now - use.at <= USING_MS then TriggerClientEvent("gg_casino:office:floor", source) end
        end
    end)
end)

AddEventHandler("playerDropped", function()
    using[source], asks[source] = nil, nil
end)

AddEventHandler("onResourceStart", function(resource)
    if resource ~= GetCurrentResourceName() then venues[resource] = readVenue(resource) end
end)

AddEventHandler("onResourceStop", function(resource)
    venues[resource] = nil
end)

CreateThread(scan)
