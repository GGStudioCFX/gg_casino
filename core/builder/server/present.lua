casino = casino or {}

local P = casino.places
local B = casino.builder

local KVP_LINKS = "gg_casino:casinos:buildings"
local SETTLE_MS = 500
local BOOT_MS = 5000
local MOVED = 5.0
local PAD = 5.0

local away, awayList, byIdNow = {}, {}, {}
local gone = {}
local sentGone = nil
local links = nil
local booted = false
local pending = false

local function started(resource)
    return type(resource) == "string" and resource ~= "" and GetResourceState(resource) == "started"
end

local function linksOf()
    if links then return links end

    local ok, value = pcall(json.decode, GetResourceKvpString(KVP_LINKS) or "{}")

    links = ok and type(value) == "table" and value or {}

    return links
end

local function remember(c, resource)
    local all = linksOf()
    local was = all[c.id]

    if was and was.res == resource and math.abs((was.x or 0) - c.x) < 0.01 and math.abs((was.y or 0) - c.y) < 0.01 then return end

    all[c.id] = { res = resource, x = c.x, y = c.y, z = c.z }
    SetResourceKvp(KVP_LINKS, json.encode(all))
end

local function remembered(c)
    local was = linksOf()[c.id]

    if type(was) ~= "table" or type(was.res) ~= "string" then return nil end

    local dx, dy = (tonumber(was.x) or 0.0) - c.x, (tonumber(was.y) or 0.0) - c.y

    if dx * dx + dy * dy > MOVED * MOVED then return nil end

    return was.res
end

local function venueAt(c, venues)
    if c.bucket ~= 0 then return nil end

    local best, bestD = nil, nil

    for resource, v in pairs(venues or {}) do
        local dx, dy, reach = v.x - c.x, v.y - c.y, (v.near or 45.0) + PAD
        local d = dx * dx + dy * dy

        if d <= reach * reach and math.abs(v.z - c.z) <= 30.0 and (not bestD or d < bestD) then best, bestD = resource, d end
    end

    return best
end

function B.buildingOf(c, venues)
    if not c then return nil end
    if c.building then return c.building end

    local s = B.SHIPPED_BY_ID[c.id]

    if s and started(s.building) then return s.building end

    local found = venueAt(c, venues or B.venues())

    if found then
        remember(c, found)

        return found
    end

    return remembered(c) or (s and s.building) or nil
end

function B.presentOf(c, venues)
    if not c then return false, nil end
    if c.present == "on" then return true, "on" end
    if c.present == "off" then return false, "off" end

    local resource = B.buildingOf(c, venues)

    if not resource then return true, "none" end

    return started(resource), resource
end

function B.isPresent(id)
    local _, byId = B.casinos()
    local c = byId[tostring(id or "")]

    if not c then return true end

    return (B.presentOf(c))
end

function B.isAway(id)
    return away[tostring(id or "")] == true
end

local function inAway(place)
    for _, c in ipairs(awayList) do
        if (place.bucket or 0) == c.bucket then
            local data = type(place.data) == "table" and place.data or {}
            local tag = data.casino ~= nil and tostring(data.casino) or nil

            if tag and (byIdNow[tag] or (B.isOpen and B.isOpen(tag))) then
                if tag == c.id then return true end
            else
                local dx, dy = place.x - c.x, place.y - c.y

                if dx * dx + dy * dy <= c.reach * c.reach and math.abs(place.z - c.z) <= 80.0 then return true end
            end
        end
    end

    return false
end

P.hides = P.hides or {}

table.insert(P.hides, function(place)
    return awayList[1] ~= nil and inAway(place)
end)

function B.placeAway(place)
    return awayList[1] ~= nil and type(place) == "table" and inAway(place)
end

local function because(c, here, why)
    if why == "on" then return "In The World On" end
    if why == "off" then return "In The World Off" end
    if why == "none" then return "no building" end

    return here and ("%s running"):format(why) or ("%s not running"):format(tostring(why))
end

local KVP_LAID = "gg_casino:casinos:laid"
local laidBefore = {}
local toldTakeover = {}

do
    local ok, list = pcall(json.decode, GetResourceKvpString(KVP_LAID) or "[]")

    for _, id in ipairs(ok and type(list) == "table" and list or {}) do laidBefore[tostring(id)] = true end
end

local function tellTakeover(c, here, why)
    local s = B.SHIPPED_BY_ID and B.SHIPPED_BY_ID[c.id]

    if not (here and s and s.takeover) or laidBefore[c.id] or toldTakeover[c.id] then return end

    if why == "on" or why == "off" or why == "none" or not started(why) then return end

    toldTakeover[c.id] = true

    gg.print.warn(("Casinos: %s took over %s on its first start with the casino: the map's own machines, tables and wheel are hidden, and the casino's are put down, while it is in the world. If another casino script runs there, turn %s's Enabled off (/ggsettings > Casino Creator > Casinos) to keep the map's own."):format(
        c.name, why, c.name))
end

function B.refreshPresent(boot)
    if not P.ready() then return end

    local list, byId = B.casinos()
    local venues = B.venues()
    local now, nowList, lines, changed = {}, {}, {}, false
    local goneNow, back = {}, {}

    for _, c in ipairs(list) do
        local here, why = B.presentOf(c, venues)

        if not here then
            now[c.id] = true
            nowList[#nowList + 1] = c

            local resource = B.buildingOf(c, venues)

            if started(resource) then goneNow[resource] = true end
        end

        if boot then
            lines[#lines + 1] = ("%s %s (%s)"):format(c.name, here and "in" or "OUT", because(c, here, why))
            tellTakeover(c, here, why)
        elseif (now[c.id] == true) ~= (away[c.id] == true) then
            changed = true
            if booted then gg.print.log(("Casino %s is %s the world (%s)"):format(c.name, here and "back in" or "out of", because(c, here, why))) end
            TriggerEvent("gg_casino:casinoPresent", c.id, here)

            if here then
                back[#back + 1] = c.id
                tellTakeover(c, here, why)
            end
        end
    end

    for id in pairs(away) do
        if not now[id] and not byId[id] then changed = true end
    end

    if boot then
        gg.print.log(("Casinos in the world: %s"):format(#lines > 0 and table.concat(lines, ", ") or "none on the list"))

        for _, c in ipairs(list) do
            if (now[c.id] == true) ~= (away[c.id] == true) then changed = true end
        end
    end

    away, awayList, byIdNow = now, nowList, byId

    local names = {}

    for resource in pairs(goneNow) do names[#names + 1] = resource end

    table.sort(names)

    local key = table.concat(names, ",")

    if key ~= sentGone then
        sentGone = key
        gone = goneNow
        GlobalState.gg_casino_away = goneNow
    end

    if changed then
        P.sendFloors()

        if B.refreshPower then B.refreshPower() end
    end

    if B.sendBlips then
        local ok, err = pcall(B.sendBlips)

        if not ok then gg.print.error(("Casinos: map blips: %s"):format(tostring(err))) end
    end

    for _, id in ipairs(back) do
        if B.layOut and B.SHIPPED_BY_ID[id] then pcall(B.layOut, id) end
    end
end

local function later(ms, boot)
    if pending and not boot then return end

    pending = pending or not boot

    SetTimeout(ms, function()
        if not boot then pending = false end

        local ok, err = pcall(B.refreshPresent, boot)

        if not ok then gg.print.error(("Casinos: In The World: %s"):format(tostring(err))) end
    end)
end

function B.presentSoon()
    later(SETTLE_MS)
end

AddEventHandler("onResourceStart", function(resource)
    if resource ~= GetCurrentResourceName() and booted then later(SETTLE_MS) end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() and booted then later(SETTLE_MS) end
end)

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == B.PATH then return later(SETTLE_MS) end
    end
end)

P.watch(function(_, what)
    if what == "loaded" then pcall(B.refreshPresent) end
end)

CreateThread(function()
    GlobalState.gg_casino_away = {}

    while not P.ready() do Wait(500) end

    pcall(B.refreshPresent)
    if B.markRows then pcall(B.markRows) end
    booted = true
    later(BOOT_MS, true)
end)

local KVP_HANDED = "gg_casino:casinos:handed"

local handed = nil
local marks = nil
local shippedMarks = nil

local AS_EMPTY = {
    staffed = false, hire_job = false, slip_on_sit = true, bucket = 0, hours = "", hours_from = "always", hours_clock = "real",
}

local SKIP = { present = true, world = true, enabled = true, id = true, blip = true }

local function handedList()
    if handed then return handed end

    local ok, list = pcall(json.decode, GetResourceKvpString(KVP_HANDED) or "[]")

    handed = {}

    for _, id in ipairs(ok and type(list) == "table" and list or {}) do handed[tostring(id)] = true end

    return handed
end

local function hand(id)
    local all = handedList()

    all[id] = true

    local list = {}

    for key in pairs(all) do list[#list + 1] = key end

    table.sort(list)
    SetResourceKvp(KVP_HANDED, json.encode(list))
end

local function canon(value)
    local kind = type(value)

    if kind == "number" then return ("%.3f"):format(value) end
    if kind == "string" then return value ~= "" and ("%q"):format(value) or nil end
    if kind == "boolean" then return tostring(value) end
    if kind ~= "table" then return nil end

    if value[1] ~= nil then
        local parts = {}

        for i = 1, #value do parts[#parts + 1] = canon(value[i]) or "-" end

        return "[" .. table.concat(parts, ",") .. "]"
    end

    local keys = {}

    for key in pairs(value) do keys[#keys + 1] = tostring(key) end

    table.sort(keys)

    local parts = {}

    for _, key in ipairs(keys) do
        local line = canon(value[key])

        if line then parts[#parts + 1] = key .. "=" .. line end
    end

    return #parts > 0 and ("{" .. table.concat(parts, ",") .. "}") or nil
end

function B.markOf(row)
    if type(row) ~= "table" then return "" end

    local keep = {}

    for key, value in pairs(row) do
        if not SKIP[key] and AS_EMPTY[key] ~= value then
            if key == "boss" and value == casino.business.BOSS_GRADE then value = nil end
            if key == "manager" and value == casino.business.MANAGER_GRADE then value = nil end
            if key == "prize" and value == casino.podium.PRIZE then value = nil end
            if key == "paint" and value == casino.podium.PAINT then value = nil end
            if key == "reach" and value == B.REACH.default then value = nil end
            if key == "bounds_height" and value == (casino.bounds and casino.bounds.HEIGHT or 6) then value = nil end
            if key == "hours_to" and row.hours_from == "always" then value = nil end

            keep[key] = value
        end
    end

    return canon(keep) or ""
end

local function shippedMarkOf(id)
    if not shippedMarks then
        shippedMarks = {}

        for _, row in ipairs(B.shippedRows()) do shippedMarks[row.id] = B.markOf(row) end
    end

    return shippedMarks[id]
end

local function rowsNow()
    local rows = settings.read(B.PATH)

    return type(rows) == "table" and rows or {}
end

function B.ownerEdited(id)
    id = tostring(id or "")

    if not B.SHIPPED_BY_ID[id] or handedList()[id] then return nil end

    local rows = rowsNow()
    local found = nil

    for _, row in ipairs(rows) do
        if tostring(row.id) == id then found = row break end
    end

    if not found then return nil end

    if found.present == "hand" or found.present == "on" or found.present == "off" then
        hand(id)

        return nil
    end

    local c = B.clean(found)
    local here = c and (B.presentOf(c)) or false
    local value = here and "on" or "off"

    found.present, found.world = "hand", here

    local ok, result = settings.store.save({ [B.PATH] = rows }, "Casino builder")

    if not ok then
        gg.print.error(("Casinos: In The World of %s was not stored: %s"):format(id, json.encode(result)))

        return nil
    end

    settings.write(B.PATH, rows)
    hand(id)

    if marks then marks[id] = B.markOf(found) end

    gg.print.log(("Casinos: %s was changed by its owner, so In The World no longer follows its building: %s"):format(
        c and c.name or id, value == "on" and "On" or "Off"))

    later(SETTLE_MS)

    return value
end

local function markAll()
    local out = {}

    for _, row in ipairs(rowsNow()) do
        local id = tostring(row.id or "")

        if B.SHIPPED_BY_ID[id] then out[id] = B.markOf(row) end
    end

    return out
end

function B.checkRowEdits()
    local now = markAll()
    local was = marks

    marks = now

    if not was then return end

    for id, mark in pairs(now) do
        if was[id] ~= nil and was[id] ~= mark and mark ~= shippedMarkOf(id) and not handedList()[id] then
            B.ownerEdited(id)
        end
    end
end

settings.onChange(function(changed)
    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == B.PATH then
            local ok, err = pcall(B.checkRowEdits)

            if not ok then gg.print.error(("Casinos: owner's edit check: %s"):format(tostring(err))) end

            return
        end
    end
end)

function B.markRows()
    if not marks then marks = markAll() end
end

exports("IsCasinoPresent", function(id)
    return B.isPresent(id)
end)

exports("GetCasinoBuilding", function(id)
    local _, byId = B.casinos()

    return B.buildingOf(byId[tostring(id or "")])
end)
