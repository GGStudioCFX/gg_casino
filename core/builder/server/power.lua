casino = casino or {}

local P = casino.places
local B = casino.builder
local S = casino.seats
local H = casino.hours

local ACTOR = "Casino builder"
local CLOCK_MS = 5000

local list, saved = {}, {}
local sent = nil
local shut = {}

local function zone()
    local s = cfg.settings and cfg.settings.casino

    return s and s.time_zone or H.SERVER
end

function B.whyClosed(c, now)
    if not c then return nil end
    if B.isAway and B.isAway(c.id) then return "away" end

    return H.why(c.enabled, c.hours, zone(), now, c.clock)
end

function B.isClosed(id)
    return B.whyClosed(saved[tostring(id or "")]) ~= nil
end

function B.closedOf(place)
    if type(place) ~= "table" or not next(saved) then return nil end

    local now = os.time()

    for _, c in ipairs(list) do
        local why, opens = B.whyClosed(c, now)

        if why and B.member(place, c, saved) then return c.id, why, opens end
    end

    return nil
end

function B.closedText(place)
    local id, _, opens = B.closedOf(place)

    if not id then return nil end
    if opens then return "casino_closed_opens", opens end

    return "casino_closed"
end

S.guards = S.guards or {}

table.insert(S.guards, function(_, place)
    return B.closedText(place)
end)

local function standUp(closed)
    for id, place in pairs(P.all()) do
        local c = nil

        for _, entry in ipairs(closed) do
            if B.member(place, saved[entry.id], saved) then c = entry break end
        end

        if c then
            for _, who in pairs(S.at(id)) do
                local source = tonumber(who.by)

                if source then
                    TriggerClientEvent("gg_casino:seats:taken", source, id, false)
                    S.leave(source)

                    if c.opens then
                        functions.Notify(source, "casino_closed_now_opens", "info", c.opens)
                    else
                        functions.Notify(source, "casino_closed_now", "info")
                    end
                end
            end
        end
    end
end

function B.refreshPower(force)
    if not P.ready() then return end

    local fresh, byId = B.casinos()
    local now = os.time()
    local out, keys, was = {}, {}, shut
    local public = {}

    list, saved = fresh, byId

    for _, c in ipairs(list) do
        local why, opens = B.whyClosed(c, now)

        if why then
            local entry = { id = c.id, x = c.x, y = c.y, z = c.z, reach = c.reach, bucket = c.bucket, opens = opens }

            out[#out + 1] = entry
            keys[#keys + 1] = table.concat({ c.id, c.x, c.y, c.z, c.reach, c.bucket, opens or "", why }, "|")

            if why ~= "away" then public[#public + 1] = entry end
        end
    end

    local body = table.concat(keys, ";")

    if not force and body == sent then return end

    sent = body

    local closing = {}

    for _, entry in ipairs(out) do
        if not was[entry.id] then closing[#closing + 1] = entry end
    end

    if force then closing = out end

    standUp(closing)

    GlobalState.gg_casino_closed = public

    TriggerClientEvent("gg_casino:door:forget", -1)

    shut = {}

    for _, entry in ipairs(out) do
        shut[entry.id] = true
    end
end

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == B.PATH or path == "settings.casino.time_zone" then return B.refreshPower() end
    end
end)

P.watch(function(_, what)
    if what == "loaded" then B.refreshPower(true) end
end)

CreateThread(function()
    GlobalState.gg_casino_closed = {}

    while not P.ready() do Wait(1000) end

    B.refreshPower(true)

    while true do
        local toMinute = (60 - (os.time() % 60)) * 1000 + 250

        Wait(math.min(CLOCK_MS, toMinute))
        pcall(B.refreshPower)
    end
end)

function B.setEnabled(id, on)
    id = tostring(id or "")

    local rows = settings.read(B.PATH)
    local found = nil

    rows = type(rows) == "table" and rows or {}

    for _, row in ipairs(rows) do
        if tostring(row.id) == id then found = row break end
    end

    if not found then return false, "casino_power_unsaved" end

    if (found.enabled ~= false) == (on == true) then
        B.refreshPower()

        return true
    end

    found.enabled = on == true

    local ok, result = settings.store.save({ [B.PATH] = rows }, ACTOR)

    if not ok then
        gg.print.error(("Casinos: %s was not stored: %s"):format(id, json.encode(result)))

        return false, "casino_power_failed"
    end

    settings.write(B.PATH, rows)
    B.refreshPower()

    return true
end

function B.enabledOf(id)
    local c = saved[tostring(id or "")]

    return c == nil or c.enabled ~= false
end

exports("IsCasinoOpen", function(id)
    return not B.isClosed(id)
end)

exports("SetCasinoOpen", function(id, on)
    return B.setEnabled(id, on ~= false)
end)
