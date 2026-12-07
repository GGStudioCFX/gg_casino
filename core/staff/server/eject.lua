casino = casino or {}

casino.eject = casino.eject or {}

local EJ = casino.eject
local BD = casino.bounds
local P = casino.places

EJ.SUITES = "settings.casinos.suites"
EJ.EVERY = 15000
EJ.SETTLE = 1500
EJ.STAFF_NEAR = 500.0
EJ.DESK = 4.0
EJ.ADD_NEAR = 8.0
EJ.MOST = 64
EJ.KVP = "gg_casino_suite_list:"

EJ.BD = "bd"
EJ.BD_CASINO = "belladonna"

local zones = nil
local dirtyAt = nil
local settling = false
local last = 0
local latest = nil
local told = {}
local sent = {}
local lists = {}

local function num(value)
    value = tonumber(value)

    if value == nil or value ~= value or value == math.huge or value == -math.huge then return nil end

    return value
end

local function coordsOf(value)
    if type(value) ~= "table" then return nil end

    local x, y, z = num(value.x), num(value.y), num(value.z)

    if not (x and y and z) then return nil end

    return { x = x, y = y, z = z, h = num(value.heading or value.w or value.h) or 0.0 }
end

local function middleOf(zone)
    local box = zone.box

    return (box[1] + box[3]) * 0.5, (box[2] + box[4]) * 0.5
end

local function sigOf(zone)
    local out = { zone.key, zone.name or "" }

    for _, part in ipairs(zone.parts) do
        out[#out + 1] = ("%.1f/%.1f"):format(part.z0, part.z1)

        for _, q in ipairs(part.pts) do out[#out + 1] = ("%.1f,%.1f"):format(q.x, q.y) end
    end

    if zone.porch then out[#out + 1] = ("p%.1f,%.1f,%.1f,%.0f"):format(zone.porch.x, zone.porch.y, zone.porch.z, zone.porch.h) end

    return table.concat(out, ";")
end

local function rawRows()
    local out = {}

    for _, row in ipairs(settings.read(casino.builder.PATH) or {}) do
        if type(row) == "table" and row.id ~= nil then out[tostring(row.id)] = row end
    end

    return out
end

local function casinoZone(c, raw, byId, places)
    local parts, porch = nil, nil
    local ownBounds = casino.builder.ownBounds
    local mine = raw and (ownBounds and ownBounds(raw) or (not ownBounds and raw.bounds)) or nil
    local drawn = mine and BD.drawn(mine, raw.bounds_height)

    if drawn then
        parts = { drawn }
    else
        parts, porch = BD.shipped(c)
    end

    if not parts then
        local spots = {}

        for _, place in pairs(places) do
            if place.kind ~= "bouncer" and casino.builder.member(place, c, byId) then
                spots[#spots + 1] = { x = place.x, y = place.y, z = place.z }
            end
        end

        local part = BD.around(spots)

        parts = part and { part } or nil
    end

    if not parts then return nil end

    local zone = BD.finish({ key = "casino:" .. c.id, kind = "casino", casino = c.id, name = c.name, parts = parts, porch = porch })

    local own = zone and raw and coordsOf(raw.porch)
    local isPorch = casino.builder.isPorch

    if own and porch and isPorch and isPorch(c.id, raw.porch) then own = nil end

    if own then
        local mx, my = middleOf(zone)

        zone.porch = { x = own.x, y = own.y, z = own.z, h = BD.headingOf(own.x - mx, own.y - my) }
    end

    if zone then zone.sig = sigOf(zone) end

    return zone
end

local function casinoAt(list, x, y, z)
    local best, bestD = nil, math.huge

    for _, c in ipairs(list) do
        local d = (x - c.x) ^ 2 + (y - c.y) ^ 2

        if d <= c.reach * c.reach and math.abs(z - c.z) <= 80.0 and d < bestD then best, bestD = c, d end
    end

    return best
end

local function rowMiddle(row)
    local part = BD.drawn(row.bounds, row.height)

    if part then
        local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge

        for _, q in ipairs(part.pts) do
            x0, y0, x1, y1 = math.min(x0, q.x), math.min(y0, q.y), math.max(x1, q.x), math.max(y1, q.y)
        end

        return (x0 + x1) * 0.5, (y0 + y1) * 0.5, (part.z0 + part.z1) * 0.5
    end

    local door = coordsOf(row.door)

    if door then return door.x, door.y, door.z end

    return nil
end

function EJ.casinoOfRow(row, list, byId, nearest)
    if type(row) ~= "table" then return nil end

    local named = row.casino ~= nil and tostring(row.casino) or ""

    if named ~= "" then return byId[named], true end

    local x, y, z = rowMiddle(row)

    if not x then return nil end

    local c = casinoAt(list, x, y, z)

    if c or not nearest then return c end

    local bestD = math.huge

    for _, other in ipairs(list) do
        local d = (x - other.x) ^ 2 + (y - other.y) ^ 2

        if d < bestD then c, bestD = other, d end
    end

    return c
end

local function roomOutline(SU, s, room, doorV)
    local plan

    if room.lo then
        plan = { { room.lo, room.v0 }, { room.far, room.v0 }, { room.far, room.split }, { room.near, room.split }, { room.near, doorV }, { room.lo, doorV } }
    else
        plan = { { room.far, room.v0 }, { room.hi, room.v0 }, { room.hi, doorV }, { room.near, doorV }, { room.near, room.split }, { room.far, room.split } }
    end

    local pts = {}

    for i, q in ipairs(plan) do
        local at = SU.world(s, q[1], q[2], 0.0)

        pts[i] = { x = at.x, y = at.y }
    end

    return pts
end

local function planSpot(SU, s, spot)
    if type(spot) ~= "table" or not (num(spot.u) and num(spot.v)) then return nil end

    local at = SU.world(s, num(spot.u), num(spot.v), num(spot.z) or 0.0)

    return { x = at.x, y = at.y, z = at.z, h = SU.heading(s, num(spot.h) or 0.0) }
end

local function frontOf(SU, s, spot)
    local f = type(spot) == "table" and (type(spot.front) == "table" and spot.front or SU.LOBBY_FRONT)

    if not (f and num(spot.u) and num(spot.v) and num(f.w) and num(f.y0) and num(f.y1) and num(f.z0) and num(f.z1)) then return nil end
    if f.w <= 0 or f.y1 <= f.y0 or f.z1 <= f.z0 then return nil end

    local h = num(spot.h) or 0.0
    local r, out = math.rad(h), (f.y0 + f.y1) * 0.5
    local at = SU.world(s, spot.u - math.sin(r) * out, spot.v + math.cos(r) * out, (num(spot.z) or 0.0) + (f.z0 + f.z1) * 0.5)

    return { x = at.x, y = at.y, z = at.z, heading = SU.heading(s, h), w = f.w, d = f.y1 - f.y0, h = f.z1 - f.z0 }
end

local function bdSuites(out)
    local SU = casino.suites
    local s = SU and SU.data and SU.data()
    local c = out.byCasino[EJ.BD_CASINO]

    if not (s and c) then return end

    local desk = planSpot(SU, s, s.reception)
    local lobby = planSpot(SU, s, s.lobby)
    local shared = { id = EJ.BD, index = 900, casino = c.id, desk = desk, suites = {} }
    local order = {}

    for i, each in ipairs(s.suites) do order[i] = each end

    table.sort(order, function(x, y) return x.number < y.number end)
    for _, each in ipairs(order) do
        local room, d = SU.ROOMS[each.key], each.door
        local id = ("%s:%d"):format(EJ.BD, each.number)

        if room and not out.byId[id] then
            local name = lang:get("suite_name", each.number)
            local land = SU.world(s, (d.u0 + d.u1) * 0.5, d.v + EJ.SUITE_OUT, d.z0)
            local zone = BD.finish({
                key = "suite:" .. id, kind = "suite", name = name, casino = c.id,
                parts = { { z0 = s.z + room.z0, z1 = s.z + room.z1, pts = roomOutline(SU, s, room, d.v) } },
                porch = { x = land.x, y = land.y, z = land.z, h = SU.heading(s, 0.0) },
            })

            if zone then
                zone.sig = sigOf(zone)

                local suite = {
                    id = id, index = 900 + each.number, name = name, zone = zone, c = c, private = false, desk = desk,
                    reception = lobby, shared = true, key = each.key, number = each.number,
                }

                out.suites[#out.suites + 1] = suite
                out.byId[id] = suite
                out.byKey[each.key] = suite
                shared.suites[#shared.suites + 1] = { id = id, name = name }
            end
        end
    end

    if desk and #shared.suites > 0 then out.desks[#out.desks + 1] = shared end

    if lobby and #shared.suites > 0 then
        out.desks[#out.desks + 1] = {
            id = EJ.BD .. "_lobby", index = 899, casino = c.id, desk = lobby, suites = shared.suites, front = frontOf(SU, s, s.lobby),
        }
    end
end

EJ.SAME_DESK = 1.5

local function receptionDesks(out)
    local made = {}

    for _, suite in ipairs(out.suites) do
        local at = not suite.shared and suite.reception

        if at then
            local desk = nil

            for _, each in ipairs(made) do
                local dx, dy, dz = each.desk.x - at.x, each.desk.y - at.y, each.desk.z - at.z

                if each.casino == (suite.c and suite.c.id) and dx * dx + dy * dy + dz * dz <= EJ.SAME_DESK * EJ.SAME_DESK then
                    desk = each
                    break
                end
            end

            if not desk then
                desk = { id = "rc:" .. suite.id, index = 800 + #made, casino = suite.c and suite.c.id or nil, desk = at, suites = {} }
                made[#made + 1] = desk
                out.desks[#out.desks + 1] = desk
            end

            desk.suites[#desk.suites + 1] = { id = suite.id, name = suite.name }
        end
    end
end

local function make()
    local B = casino.builder
    local list, byId = B.casinos()
    local raw = rawRows()
    local places = P.all and P.all() or {}
    local out = { casinos = {}, suites = {}, byId = {}, byKey = {}, desks = {}, list = list, byCasino = byId }

    for _, c in ipairs(list) do
        local ok, zone = pcall(casinoZone, c, raw[c.id], byId, places)

        if not ok then gg.print.error(("Casino %s bounds: %s"):format(c.id, tostring(zone))) end

        out.casinos[c.id] = ok and zone or false
    end

    for index, row in ipairs(settings.read(EJ.SUITES) or {}) do
        local id = type(row) == "table" and tostring(row.id or "") or ""
        local door = id ~= "" and coordsOf(row.door)
        local part = door and BD.drawn(row.bounds, row.height)
        local c, named = nil, false

        if part then c, named = EJ.casinoOfRow(row, list, byId) end

        local zone = part and not out.byId[id] and not (named and not c)
            and BD.finish({ key = "suite:" .. id, kind = "suite", name = tostring(row.name or ""), parts = { part } })

        if zone then
            local mx, my = middleOf(zone)

            if zone.name == "" then zone.name = lang:get("suite_name", index) end

            zone.casino = c and c.id or nil
            if not BD.contains(zone, { x = door.x, y = door.y, z = door.z + 1.0 }) then
                zone.porch = { x = door.x, y = door.y, z = door.z, h = BD.headingOf(door.x - mx, door.y - my) }
            end
            zone.sig = sigOf(zone)

            local suite = {
                id = id, index = index, name = zone.name, zone = zone, c = c, private = row.private == true,
                guard = coordsOf(row.guard), desk = coordsOf(row.desk), reception = coordsOf(row.reception),
            }

            out.suites[#out.suites + 1] = suite
            out.byId[id] = suite
        end
    end

    local ok, err = pcall(bdSuites, out)

    if not ok then gg.print.error(("Casino suites: %s"):format(tostring(err))) end

    ok, err = pcall(receptionDesks, out)

    if not ok then gg.print.error(("The suites' reception desks: %s"):format(tostring(err))) end

    return out
end

local function current()
    if not zones then
        local ok, made = pcall(make)

        if not ok then
            gg.print.error(("Casino bounds: %s"):format(tostring(made)))
            made = { casinos = {}, suites = {}, byId = {}, byKey = {}, desks = {}, list = {}, byCasino = {} }
        end

        zones = made
    end

    return zones
end

function EJ.casinoZone(id)
    return current().casinos[tostring(id)] or nil
end

function EJ.suites()
    return current().suites
end

local function store(id, list)
    if next(list) == nil then DeleteResourceKvp(EJ.KVP .. id) else SetResourceKvp(EJ.KVP .. id, json.encode(list)) end
end

local function lapse(list)
    local now, gone, holderGone = os.time(), false, false

    for who, entry in pairs(list) do
        if entry.till and entry.till <= now then
            list[who] = nil
            gone = true
            holderGone = holderGone or entry.holder
        end
    end

    if holderGone then
        local left = false

        for _, entry in pairs(list) do
            if entry.holder then
                left = true
                break
            end
        end

        if not left then
            for who in pairs(list) do list[who] = nil end
        end
    end

    return gone
end

local function listOf(id)
    local list = lists[id]

    if not list then
        local text = GetResourceKvpString(EJ.KVP .. id)
        local ok, data = pcall(json.decode, text or "")

        list = {}

        for identifier, entry in pairs(ok and type(data) == "table" and data or {}) do
            if type(identifier) == "string" and type(entry) == "table" then
                list[identifier] = {
                    name = tostring(entry.name or ""):sub(1, 100), holder = entry.holder == true,
                    till = math.floor(tonumber(entry.till) or 0) > 0 and math.floor(tonumber(entry.till)) or nil,
                    bought = entry.bought == true or nil,
                }
            end
        end

        lists[id] = list
    end

    if lapse(list) then store(id, list) end

    return list
end

local function save(id)
    store(id, listOf(id))
end

function EJ.forget(id)
    id = tostring(id or "")
    lists[id] = nil
    DeleteResourceKvp(EJ.KVP .. id)
end

local function count(list)
    local n = 0

    for _ in pairs(list) do n = n + 1 end

    return n
end

function EJ.keptOut(source, identifier, suite)
    local list = listOf(suite.id)

    if next(list) == nil and not suite.private then return false end
    if identifier and list[identifier] then return false end

    return not casino.bans.works(source, suite.c)
end

function EJ.bdSuite(key)
    return current().byKey[tostring(key or "")]
end

function EJ.letsIn(source, key)
    local suite = EJ.bdSuite(key)

    if not suite then return false end

    local identifier = functions.Identifier(source)

    if identifier and listOf(suite.id)[identifier] then return true end

    return casino.bans.works(source, suite.c) == true
end

function EJ.mayLock(source, key)
    local suite = EJ.bdSuite(key)

    if not suite then return true end

    return not EJ.keptOut(source, functions.Identifier(source), suite)
end

if exports then
    pcall(exports, "suiteMayLock", function(source, key)
        if not EJ.bdSuite(key) then return nil end

        return EJ.mayLock(tonumber(source), key)
    end)

    pcall(exports, "suiteMayOpen", function(source, key)
        if not EJ.bdSuite(key) then return nil end

        return EJ.letsIn(tonumber(source), key)
    end)
end

function EJ.zonesFor(source)
    local out = {}
    local identifier = functions.Identifier(source)

    if not identifier then return out end

    local B, BAN = casino.builder, casino.bans
    local z = current()
    local bucket = GetPlayerRoutingBucket(source) or 0

    for _, c in ipairs(z.list) do
        local zone = z.casinos[c.id]

        if zone and c.bucket == bucket and not B.isAway(c.id) and BAN.on(source, c.id) and not BAN.works(source, c) then
            out[#out + 1] = zone
        end
    end

    for _, suite in ipairs(z.suites) do
        local c = suite.c
        local here = (c and c.bucket or 0) == bucket and not (c and B.isAway(c.id))

        if here and EJ.keptOut(source, identifier, suite) then out[#out + 1] = suite.zone end
    end

    return out
end

function EJ.keptOutAt(source, place)
    if type(place) ~= "table" or not (place.x and place.y and place.z) then return nil end

    local B = casino.builder
    local at = { x = place.x, y = place.y, z = place.z }
    local bucket = place.bucket or 0
    local identifier = nil

    for _, suite in ipairs(current().suites) do
        local c = suite.c
        local here = (c and c.bucket or 0) == bucket and not (c and B.isAway(c.id))

        if here and suite.zone and BD.contains(suite.zone, at) then
            identifier = identifier or functions.Identifier(source)

            if EJ.keptOut(source, identifier, suite) then return suite end
        end
    end

    return nil
end

casino.seats = casino.seats or {}
casino.seats.guards = casino.seats.guards or {}

table.insert(casino.seats.guards, function(source, place)
    if EJ.keptOutAt(source, place) then return "thrown_suite_line" end

    return nil
end)

local function push(source, force)
    local list = EJ.zonesFor(source)
    local keys = {}

    for i, zone in ipairs(list) do keys[i] = zone.sig or zone.key end

    local sig = table.concat(keys, "|")

    if force or sent[source] ~= sig then
        sent[source] = sig
        TriggerClientEvent("gg_casino:eject:zones", source, list)
    end
end

local function staffView()
    local out = {}
    local z = current()

    for _, suite in ipairs(z.suites) do
        if not suite.shared and (suite.guard or suite.desk) then
            out[#out + 1] = { id = suite.id, index = suite.index, name = suite.name, casino = suite.c and suite.c.id or nil, guard = suite.guard, desk = suite.desk }
        end
    end

    for _, desk in ipairs(z.desks or {}) do
        out[#out + 1] = { id = desk.id, index = desk.index, casino = desk.casino, desk = desk.desk, suites = desk.suites, front = desk.front }
    end

    return out
end

local function pushAll(force, spread)
    for i, id in ipairs(GetPlayers()) do
        local source = tonumber(id)

        if spread and i > 1 then Wait(0) end

        if not spread or GetPlayerName(id) then
            local ok, err = pcall(push, source, force)

            if not ok then gg.print.error(("Casino bounds for %s: %s"):format(tostring(source), tostring(err))) end
        end
    end
end

function EJ.refresh()
    pushAll(false)
end

local function listChanged(suite)
    EJ.refresh()

    local SU = casino.suites

    if suite and suite.shared and SU and SU.send then pcall(SU.send, -1) end
end

local function staffNow()
    local view = staffView()
    local spots = {}

    for _, s in ipairs(view) do
        if s.guard then spots[#spots + 1] = s.guard end
        if s.desk then spots[#spots + 1] = s.desk end
    end

    return { text = json.encode(view), view = view, spots = spots }
end

local function nearAny(at, spots)
    for _, q in ipairs(spots or {}) do
        local dx, dy, dz = at.x - q.x, at.y - q.y, at.z - q.z

        if dx * dx + dy * dy + dz * dz <= EJ.STAFF_NEAR * EJ.STAFF_NEAR then return true end
    end

    return false
end

local function tellStaff(source, now)
    told[source] = { text = now.text, spots = now.spots }
    TriggerClientEvent("gg_casino:eject:staff", source, now.view)
end

local function sendStaff()
    local now = staffNow()

    if latest and now.text == latest.text then now = latest else latest = now end

    for source, was in pairs(told) do
        if was.text ~= now.text then
            local at = functions.PedCoords(source)

            if at and (nearAny(at, now.spots) or nearAny(at, was.spots)) then tellStaff(source, now) end
        end
    end
end

local function flush()
    last = GetGameTimer()
    pushAll(false, true)

    local ok, err = pcall(sendStaff)

    if not ok then gg.print.error(("Casino suite people: %s"):format(tostring(err))) end
end

local function changed()
    zones = nil
    dirtyAt = GetGameTimer()

    if settling then return end

    settling = true

    CreateThread(function()
        while GetGameTimer() - dirtyAt < EJ.SETTLE do Wait(dirtyAt + EJ.SETTLE - GetGameTimer()) end

        dirtyAt, settling = nil, false
        flush()
    end)
end

local WANT_GAP = 1000
local wantAt, wantDue = {}, {}

local function answer(source)
    wantAt[source] = GetGameTimer()

    push(source, true)
    tellStaff(source, staffNow())
end

RegisterNetEvent("gg_casino:eject:want", function()
    local source = source
    local last = wantAt[source]
    local wait = last and last + WANT_GAP - GetGameTimer() or 0

    if wait <= 0 then return answer(source) end
    if wantDue[source] then return end

    wantDue[source] = true

    SetTimeout(wait, function()
        wantDue[source] = nil

        if GetPlayerName(source) then answer(source) end
    end)
end)

AddEventHandler("playerDropped", function()
    wantAt[source], wantDue[source] = nil, nil
    sent[source], told[source] = nil, nil
end)

settings.onChange(function(paths)
    for _, path in ipairs(type(paths) == "table" and paths or {}) do
        if path == casino.builder.PATH or path == EJ.SUITES then return changed() end
    end
end)

local function building(resource)
    local SU = casino.suites

    if SU and resource == SU.BUILDING then changed() end
end

AddEventHandler("onResourceStart", building)
AddEventHandler("onResourceStop", building)

if P.watch then
    P.watch(function()
        changed()
    end)
end

CreateThread(function()
    local ok, now = pcall(staffNow)

    if ok then latest = now end

    while true do
        Wait(math.max(1000, last + EJ.EVERY - GetGameTimer()))

        if GetGameTimer() - last >= EJ.EVERY then
            zones = nil
            flush()
        end
    end
end)

local function suiteAt(source, id)
    local suite = current().byId[tostring(id or "")]
    local at = suite and (suite.desk or suite.reception) and functions.PedCoords(source)

    if not at then return nil end

    for _, spot in ipairs({ suite.desk or false, suite.reception or false }) do
        if spot then
            local d = (at.x - spot.x) ^ 2 + (at.y - spot.y) ^ 2

            if d <= EJ.DESK * EJ.DESK and math.abs(at.z - spot.z) <= 4.0 then return suite end
        end
    end

    return nil
end

local function powerOf(source, suite)
    if casino.bans.manages(source, suite.c) then return "staff" end

    local identifier = functions.Identifier(source)
    local entry = identifier and listOf(suite.id)[identifier]

    return entry and entry.holder and "holder" or nil
end

local function sorted(list)
    local out = {}

    for who, entry in pairs(list) do out[#out + 1] = { key = who, name = entry.name, holder = entry.holder } end

    table.sort(out, function(a, b)
        if a.holder ~= b.holder then return a.holder end
        if a.name:lower() ~= b.name:lower() then return a.name:lower() < b.name:lower() end

        return a.key < b.key
    end)

    return out
end

EJ.DAY = 86400
EJ.WEEK = 7 * 86400
EJ.RENT_MOST = 7 * 86400
EJ.VIP_MOST = 28 * 86400
EJ.VIP_KVP = "gg_casino_vip:"
EJ.DEFAULTS = { suite_rent = 25000, suite_price = 500000, vip_price = 50000, vip_times = 5 }

function EJ.setting(key)
    local s = cfg and cfg.settings and cfg.settings.casinos or {}
    local value = tonumber(type(s) == "table" and s[key] or nil)

    return math.max(0, math.floor(value or EJ.DEFAULTS[key] or 0))
end

local function vipKey(c, identifier)
    return ("%s%s:%s"):format(EJ.VIP_KVP, tostring(c.id), identifier)
end

local function vipTill(c, identifier)
    if not (c and identifier) then return nil end

    local till = GetResourceKvpInt(vipKey(c, identifier))

    return till > os.time() and till or nil
end

function EJ.vipTimes(source, place)
    local times = EJ.setting("vip_times")

    if times <= 1 or not source or source <= 0 then return 1 end

    local BAN = casino.bans
    local c = BAN and BAN.casinoOf and BAN.casinoOf(place)

    return vipTill(c, c and functions.Identifier(source)) and times or 1
end

local function holderOf(list)
    for who, entry in pairs(list) do
        if entry.holder then return who, entry end
    end

    return nil
end

local function dateOf(t)
    return os.date("%Y-%m-%d %H:%M", t)
end

local function offerOf(list, identifier)
    local who, entry = holderOf(list)
    local rent, price = EJ.setting("suite_rent"), EJ.setting("suite_price")

    if who and who ~= identifier then return nil end

    if who then
        if entry.bought then return { holds = true, bought = true } end
        if not entry.till then return nil end

        return {
            holds = true, till = entry.till, ends = dateOf(entry.till),
            rent = rent > 0 and entry.till - os.time() + EJ.DAY <= EJ.RENT_MOST and rent or nil,
            buy = price > 0 and price or nil,
        }
    end

    if rent < 1 and price < 1 then return nil end

    return { rent = rent > 0 and rent or nil, buy = price > 0 and price or nil }
end

local function vipOf(suite, identifier)
    local price, times = EJ.setting("vip_price"), EJ.setting("vip_times")

    if price < 1 or times <= 1 or not (suite.c and identifier) then return nil end

    local till = vipTill(suite.c, identifier)

    return {
        price = (till or os.time()) + EJ.WEEK - os.time() <= EJ.VIP_MOST and price or nil, times = times,
        till = till, ends = till and dateOf(till) or nil, casino = suite.c.name or suite.name,
    }
end

local function bankOf(source)
    local fw = gg.framework
    local ok, amount = pcall(fw and fw.GetMoney, source, "bank")

    return ok and math.floor(tonumber(amount) or 0) or 0
end

local function charge(source, dollars, why)
    if bankOf(source) < dollars then return false end

    local ok, paid = pcall(gg.framework.RemoveMoney, source, "bank", dollars, why)

    return ok and paid ~= false
end

local function refund(source, dollars, why)
    local fw = gg.framework

    pcall(fw and fw.AddMoney, source, "bank", dollars, why)
end

local function takeIn(suite, dollars)
    local BZ = casino.business

    if BZ and BZ.takeIn then pcall(BZ.takeIn, suite.c, dollars) end
end

local function inUse(source, suite)
    local SU = suite.shared and casino.suites
    local hold = SU and SU.holds and SU.holds[suite.key]

    return hold ~= nil and not hold.guests[source]
end

local function viewOf(source, suite)
    local power = powerOf(source, suite)
    local identifier = functions.Identifier(source)
    local list = listOf(suite.id)
    local mine = identifier and list[identifier]
    local busy = inUse(source, suite)
    local offer = power ~= "staff" and identifier and not busy and offerOf(list, identifier) or nil
    local vip = vipOf(suite, identifier)
    local _, held = holderOf(list)
    local holder = held and (held.name ~= "" and held.name or "?") or nil

    if not power then
        return {
            ok = true, id = suite.id, name = suite.name, power = nil, listed = mine ~= nil, holder = holder, count = count(list),
            open = next(list) == nil and not suite.private and not busy,
            busy = busy or nil, offer = offer, vip = vip, bank = (offer or vip) and bankOf(source) or nil,
        }
    end

    local guests = sorted(list)

    local near = {}
    local at = functions.PedCoords(source)

    for _, sid in ipairs(GetPlayers()) do
        local other = tonumber(sid)
        local there = functions.PedCoords(other)
        local them = there and functions.Identifier(other)

        if them and not list[them] and #(vector3(there.x, there.y, there.z) - vector3(at.x, at.y, at.z)) <= EJ.ADD_NEAR then
            near[#near + 1] = { src = other, name = functions.PlayerName(other) }
        end
    end

    for i, g in ipairs(guests) do g.n, g.key = i, nil end

    return {
        ok = true, id = suite.id, name = suite.name, power = power, listed = mine ~= nil, holder = holder, count = #guests,
        private = suite.private, busy = busy or nil, guests = guests, near = near,
        offer = offer, vip = vip, bank = (offer or vip) and bankOf(source) or nil,
    }
end

local function nthOf(suite, n)
    local entry = sorted(listOf(suite.id))[tonumber(n) or 0]

    return entry and entry.key or nil
end

gg.rpc.handle("suites:desk", function(source, id)
    local suite = suiteAt(source, id)

    if not suite then return { ok = false, why = lang:get("suite_desk_far") } end

    return viewOf(source, suite)
end)

local function targetOf(source, target, byId)
    target = tonumber(target)

    if not target or target ~= math.floor(target) then
        return nil, lang:get(byId and "suite_desk_id_none" or "suite_desk_no_one")
    end

    local identifier = functions.Identifier(target)

    if not identifier then return nil, lang:get(byId and "suite_desk_id_none" or "suite_desk_no_one") end
    if byId then return identifier end

    local at, there = functions.PedCoords(source), functions.PedCoords(target)

    if not (at and there) or #(vector3(there.x, there.y, there.z) - vector3(at.x, at.y, at.z)) > EJ.ADD_NEAR then
        return nil, lang:get("suite_desk_no_one")
    end

    return identifier
end

gg.rpc.handle("suites:who", function(source, id, target)
    local suite = suiteAt(source, id)

    if not suite then return { ok = false, why = lang:get("suite_desk_far") } end
    if not powerOf(source, suite) then return { ok = false, why = lang:get("suite_desk_not_yours") } end

    local identifier, why = targetOf(source, target, true)

    if not identifier then return { ok = false, why = why } end

    return { ok = true, src = math.floor(tonumber(target)), name = functions.PlayerName(target) or "?", listed = listOf(suite.id)[identifier] ~= nil }
end)

gg.rpc.handle("suites:add", function(source, id, target, holder, byId)
    local suite = suiteAt(source, id)

    if not suite then return { ok = false, why = lang:get("suite_desk_far") } end

    local power = powerOf(source, suite)

    target = tonumber(target)
    holder = holder == true

    if not power or (holder and power ~= "staff") then return { ok = false, why = lang:get("suite_desk_not_yours") } end

    local identifier, why = targetOf(source, target, byId == true)

    if not identifier then return { ok = false, why = why } end

    local list = listOf(suite.id)
    local was = list[identifier]

    if was and was.holder and power ~= "staff" then return { ok = false, why = lang:get("suite_desk_not_yours") } end
    if not was and count(list) >= EJ.MOST then return { ok = false, why = lang:get("suite_desk_full") } end

    local name = functions.PlayerName(target) or ""

    list[identifier] = { name = tostring(name):sub(1, 100), holder = holder, till = was and was.till or nil, bought = was and was.bought or nil }
    save(suite.id)

    if target ~= source then functions.Notify(target, holder and "suite_desk_you_holder" or "suite_desk_listed", "success", suite.name) end

    listChanged(suite)

    local view = viewOf(source, suite)

    view.text = lang:get(holder and "suite_desk_added_holder" or "suite_desk_added", name, suite.name)

    return view
end)

gg.rpc.handle("suites:remove", function(source, id, n)
    local suite = suiteAt(source, id)

    if not suite then return { ok = false, why = lang:get("suite_desk_far") } end

    local power = powerOf(source, suite)
    local list = listOf(suite.id)
    local who = nthOf(suite, n)
    local entry = who and list[who]

    if not entry then return { ok = false, why = lang:get("suite_desk_gone") } end
    if not power or (entry.holder and power ~= "staff") then return { ok = false, why = lang:get("suite_desk_not_yours") } end

    list[who] = nil
    save(suite.id)
    listChanged(suite)

    local view = viewOf(source, suite)

    view.text = lang:get("suite_desk_removed", entry.name ~= "" and entry.name or "?", suite.name)

    return view
end)

local paying = {}

gg.rpc.handle("suites:rent", function(source, id, how)
    local suite = suiteAt(source, id)

    if not suite then return { ok = false, why = lang:get("suite_desk_far") } end
    if paying[source] then return { ok = false, why = lang:get("cage_busy") } end

    local identifier = functions.Identifier(source)
    local list = listOf(suite.id)
    local buy = how == "buy"
    local offer = identifier and powerOf(source, suite) ~= "staff" and not inUse(source, suite) and offerOf(list, identifier) or nil
    local dollars = offer and (buy and offer.buy or not buy and offer.rent) or nil

    if not dollars then return { ok = false, why = lang:get("suite_desk_not_free", suite.name) } end
    if not list[identifier] and count(list) >= EJ.MOST then return { ok = false, why = lang:get("suite_desk_full") } end

    paying[source] = true

    local paid = charge(source, dollars, buy and "casino-suite-buy" or "casino-suite-rent")

    paying[source] = nil

    if not paid then return { ok = false, why = lang:get("suite_desk_no_money") } end

    local who = holderOf(list)

    if (who and who ~= identifier) or inUse(source, suite) then
        refund(source, dollars, "casino-suite-refund")

        return { ok = false, why = lang:get("suite_desk_not_free", suite.name) }
    end

    takeIn(suite, dollars)

    local entry = list[identifier] or { name = tostring(functions.PlayerName(source) or ""):sub(1, 100) }

    entry.holder = true

    if buy then
        entry.till, entry.bought = nil, true
    else
        entry.till = math.max(os.time(), entry.till or 0) + EJ.DAY
    end

    list[identifier] = entry
    save(suite.id)
    listChanged(suite)

    local view = viewOf(source, suite)

    view.text = buy and lang:get("suite_desk_bought", suite.name) or lang:get("suite_desk_rented", suite.name, dateOf(entry.till))

    return view
end)

gg.rpc.handle("suites:vip", function(source, id)
    local suite = suiteAt(source, id)

    if not suite then return { ok = false, why = lang:get("suite_desk_far") } end
    if paying[source] then return { ok = false, why = lang:get("cage_busy") } end

    local identifier = functions.Identifier(source)
    local vip = vipOf(suite, identifier)

    if not (vip and vip.price) then return { ok = false, why = lang:get("vip_most") } end

    paying[source] = true

    local paid = charge(source, vip.price, "casino-vip")

    paying[source] = nil

    if not paid then return { ok = false, why = lang:get("suite_desk_no_money") } end

    takeIn(suite, vip.price)

    local till = math.max(os.time(), vipTill(suite.c, identifier) or 0) + EJ.WEEK

    SetResourceKvpInt(vipKey(suite.c, identifier), till)

    local view = viewOf(source, suite)

    view.text = lang:get("vip_done", vip.casino, dateOf(till))

    return view
end)

AddEventHandler("playerDropped", function()
    paying[source] = nil
end)
