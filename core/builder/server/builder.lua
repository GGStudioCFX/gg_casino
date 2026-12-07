casino = casino or {}

local P = casino.places
local MS = casino.machines
local B = casino.builder

B.PATH = "settings.casinos.list"

local CLEAR = 0.3
local NEAR = 4.0

local HEIGHT = 80.0

local ACTOR = "Casino builder"

local TRASH = 80

local GROUP = 24

function B.venues()
    local found = {}

    for index = 0, GetNumResources() - 1 do
        local resource = GetResourceByFindIndex(index)
        local path = resource and GetResourceState(resource) == "started" and GetResourceMetadata(resource, "gg_casino_venue", 0)

        if path and path ~= "" then
            local ok, venue = pcall(json.decode, LoadResourceFile(resource, path) or "")

            if ok and type(venue) == "table" and type(venue.centre) == "table" then
                found[resource] = {
                    name = type(venue.name) == "string" and venue.name ~= "" and venue.name or resource,
                    x = tonumber(venue.centre[1]) or 0.0, y = tonumber(venue.centre[2]) or 0.0, z = tonumber(venue.centre[3]) or 0.0,
                    near = tonumber(venue.near) or 45.0,
                }
            end
        end
    end

    return found
end

B.ALLOWED_FOR = 5000
B.libAnswers = {}

function B.allowed(source)
    if source == 0 then return true end
    if IsPlayerAceAllowed(source, "command") or IsPlayerAceAllowed(source, "gg_casino.staff") then return true end

    local player = tonumber(source)
    local now = GetGameTimer()
    local answers = B.libAnswers or {}
    local kept = player and answers[player]

    if kept and kept.till > now then return kept.can end

    local ok, can = pcall(function() return exports.gg_lib:ggCanEdit(source, GetCurrentResourceName()) end)
    can = ok and can == true

    if player then
        answers[player] = { can = can, till = now + (B.ALLOWED_FOR or 5000) }
        B.libAnswers = answers
    end

    return can
end

local function num(value, fallback)
    value = tonumber(value)

    if value == nil or value ~= value or value == math.huge or value == -math.huge then return fallback end

    return value
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function boundsMiddle(corners)
    local n, sx, sy, low = 0, 0.0, 0.0, math.huge

    for _, q in ipairs(type(corners) == "table" and corners or {}) do
        local x, y, z = num(type(q) == "table" and q.x), num(type(q) == "table" and q.y), num(type(q) == "table" and q.z)

        if x and y and z then n, sx, sy, low = n + 1, sx + x, sy + y, math.min(low, z) end
    end

    if n < 3 then return nil end

    return { x = sx / n, y = sy / n, z = low, heading = 0.0 }
end

local function boundsReach(corners, x, y)
    local far = 0.0

    for _, q in ipairs(type(corners) == "table" and corners or {}) do
        local qx, qy = num(type(q) == "table" and q.x), num(type(q) == "table" and q.y)

        if qx and qy then far = math.max(far, math.sqrt((qx - x) ^ 2 + (qy - y) ^ 2)) end
    end

    return far > 0 and math.ceil(far + 2.0) or 0
end

local function placedReach(id, x, y, bucket)
    local far = 0.0

    for _, p in pairs(P.all()) do
        local data = type(p.data) == "table" and p.data or nil

        if data and data.casino ~= nil and tostring(data.casino) == id and (p.bucket or 0) == bucket then
            far = math.max(far, math.sqrt((p.x - x) ^ 2 + (p.y - y) ^ 2))
        end
    end

    return math.max(B.REACH.auto, math.ceil(far + B.REACH.margin))
end

function B.clean(row)
    if type(row) ~= "table" then return nil end

    local id = tostring(row.id or ""):sub(1, 32)
    local own = B.ownBounds(row)
    local centre = type(row.centre) == "table" and num(row.centre.x) and row.centre or boundsMiddle(own)

    if id == "" or not centre or not num(centre.x) or not num(centre.y) or not num(centre.z) then return nil end

    local name = type(row.name) == "string" and row.name:match("^%s*(.-)%s*$") or ""
    local BZ = casino.business
    local boss = clamp(math.floor(num(row.boss, BZ.BOSS_GRADE)), 0, 100)
    local job = BZ.cleanJob(row.job)
    local building = type(row.building) == "string" and row.building:match("^%s*(.-)%s*$") or ""
    local bucket = clamp(math.floor(num(row.bucket, 0)), 0, 65535)
    local cx, cy = num(centre.x), num(centre.y)
    local drawn = boundsReach(own, cx, cy)
    local reach = math.floor(num(row.reach, B.REACH.default))

    local auto = drawn == 0 and reach == B.REACH.default and not (B.SHIPPED_BY_ID and B.SHIPPED_BY_ID[id])

    if auto then reach = placedReach(id, cx, cy, bucket) end

    return {
        id      = id,
        name    = name ~= "" and name:sub(1, 64) or lang:get("builder_default_name", id),
        present  = row.present == "hand" and (row.world == false and "off" or "on")
            or (row.present == "on" or row.present == "off") and row.present or "auto",
        building = building ~= "" and building:sub(1, 64) or nil,
        enabled = row.enabled ~= false,
        hours   = B.hoursOf(row),
        clock   = B.clockOf(row),
        x       = num(centre.x), y = num(centre.y), z = num(centre.z),
        heading = num(centre.heading or centre.w, 0.0),
        reach   = clamp(math.max(reach, drawn), B.REACH.least, B.REACH.most),
        auto    = auto or nil,
        bucket  = bucket,
        prize   = casino.podium.STAND_OF[row.prize] and row.prize or casino.podium.PRIZE,
        car     = casino.podium.cleanCar(row.car),
        paint   = casino.podium.PAINT_OF[row.paint] and row.paint or nil,
        job     = job,
        boss    = boss,
        work    = job ~= nil,
        hireJob = job ~= nil,
    }
end

function B.casinos()
    local rows = settings.read(B.PATH)
    local list, byId = {}, {}

    for _, row in ipairs(type(rows) == "table" and rows or {}) do
        local c = B.clean(row)

        if c and not byId[c.id] then
            list[#list + 1] = c
            byId[c.id] = c
        end
    end

    return list, byId
end

function B.rowStatus(row)
    local c = B.clean(row)
    local on = type(row) == "table" and row.world ~= false

    if c and B.presentOf then on = (B.presentOf(c)) == true end

    local count = 0

    if c then
        local _, byId = B.casinos()

        byId[c.id] = byId[c.id] or c

        for _, place in pairs(P.all()) do
            if MS.isMachine(place.kind) and B.member(place, c, byId) then count = count + 1 end
        end
    end

    return { on = on, text = lang:get(count == 1 and "builder_row_machine" or "builder_row_machines", count) }
end

local sessions = {}

function B.buildingOf(source)
    local s = sessions[source]

    return s and s.casino.id or nil
end

function B.isOpen(id)
    id = tostring(id or "")

    for _, s in pairs(sessions) do
        if s.casino.id == id then return true end
    end

    return false
end

local function known()
    local _, byId = B.casinos()

    for _, s in pairs(sessions) do byId[s.casino.id] = byId[s.casino.id] or s.casino end

    return byId
end

function B.member(place, c, byId)
    if (place.bucket or 0) ~= c.bucket then return false end

    local data = type(place.data) == "table" and place.data or {}

    if data.house or place.owner then return false end

    local tag = data.casino ~= nil and tostring(data.casino) or nil

    if tag and (byId or known())[tag] then return tag == c.id end

    local dx, dy = place.x - c.x, place.y - c.y

    return dx * dx + dy * dy <= c.reach * c.reach and math.abs(place.z - c.z) <= HEIGHT
end

local function inside(c, spot)
    local dx, dy = spot.x - c.x, spot.y - c.y

    local reach = c.auto and math.max(c.reach, B.REACH.default) or c.reach

    return dx * dx + dy * dy <= (reach + 1.0) * (reach + 1.0) and math.abs(spot.z - c.z) <= HEIGHT
end

local function spotOf(at)
    if type(at) ~= "table" then return nil end

    local x, y, z = num(at.x), num(at.y), num(at.z)

    if not (x and y and z) then return nil end

    return { x = x, y = y, z = z, heading = (num(at.heading, 0.0)) % 360.0 }
end

local function copy(t)
    local out = {}

    for k, v in pairs(type(t) == "table" and t or {}) do out[k] = v end

    return out
end

local function seated(id)
    local at = casino.seats and casino.seats.at and casino.seats.at(id) or {}

    return next(at) ~= nil
end

local function blocked(spot, bucket, foot, except, data)
    local mine = foot and MS.footCorners(spot, foot) or nil

    for id, p in pairs(P.all()) do
        if not (except and except[id]) and (p.bucket or 0) == bucket and not (B.placeAway and B.placeAway(p)) then
            local dx, dy, dz = p.x - spot.x, p.y - spot.y, p.z - spot.z

            if math.abs(dz) < 2.0 then
                local d2 = dx * dx + dy * dy

                if d2 < CLEAR * CLEAR then return lang:get("builder_hit_on_there", B.nameOf(p.kind, p)) end

                if mine and d2 < NEAR * NEAR then
                    local other = MS.footOf(p.kind, p.data, p.model)

                    if other then
                        local depth = MS.footOverlap(mine, MS.footCorners(p, other))

                        if depth > MS.touchOf(data, p.data) then
                            return lang:get("builder_hit_into", depth, B.nameOf(p.kind, p))
                        end
                    end
                end
            end
        end
    end

    return nil
end

local function no(why)
    return { ok = false, why = tostring(why) }
end

local function failed(key, err)
    gg.print.error(("Casino builder: %s (%s)"):format(key, tostring(err)))

    return no(lang:get(key))
end

local function sessionOf(source)
    local s = sessions[source]

    if not s then return nil, lang:get("builder_not_open") end
    if not B.allowed(source) then return nil, lang:get("builder_not_allowed") end

    return s
end

function B.session(source)
    return sessionOf(source)
end

function B.onFloor(c, spot)
    return inside(c, spot)
end

function B.spotOf(at)
    return spotOf(at)
end

local function placeOf(s, id)
    local place = P.get(tonumber(id))

    if not place then return nil, lang:get("builder_gone") end
    if not B.member(place, s.casino) then return nil, lang:get("builder_not_member", s.casino.name) end

    return place
end

local function tagged(place, s)
    local data = copy(place.data)

    data.casino = s.casino.id

    return data
end

local function put(tile, spot, args, data, bucket)
    local kind = tile.kind

    if kind == "prize_wheel" then
        if type(args.wheel) == "table" then
            return casino.wheels.place(spot, { def = args.wheel, data = data, staff = true, bucket = bucket })
        end

        local template, over = B.wheelFor(data.casino)

        if type(template) ~= "string" then template, over = nil, nil end

        return casino.wheels.place(spot, { data = data, staff = true, bucket = bucket, template = template, row = over })
    end

    if tile.vegas then
        local look, model, crest = B.lookFor(kind, args.look)

        if not crest then data.family, data.trim, data.stool, data.topper = look.family, look.trim, look.stool, look.topper end

        return P.add(kind, spot, { model = P.fits(kind, model) and model or nil, data = data, bucket = bucket })
    end

    local styles = B.stylesOf(kind)
    local pick = math.floor(num(args.style, 1))

    return P.add(kind, spot, { model = styles[pick] or P.modelOf(kind, 1), data = data, bucket = bucket })
end

local function bankLook(tile, want)
    if not MS.isMachine(tile.kind) then return nil end

    if tile.vegas then
        local look, _, crest = B.lookFor(tile.kind, want)

        if crest then return "crest", { family = "crest" } end

        return look.family, { family = look.family, trim = look.trim, stool = look.stool, topper = look.topper }
    end

    return MS.lookOf(tile.kind).family, nil
end

local function bankSpots(tile, spot, count, arrange, want)
    local key, look = bankLook(tile, want)

    if not (key and MS.FOOT[key]) then return nil end

    local spots = MS.bankLayout(count, arrange, key)
    local h = math.rad(spot.heading)
    local cos, sin = math.cos(h), math.sin(h)
    local out = {}

    for _, at in ipairs(spots) do
        out[#out + 1] = {
            x = spot.x + at.x * cos - at.y * sin, y = spot.y + at.x * sin + at.y * cos, z = spot.z,
            heading = (spot.heading + at.h) % 360.0,
        }
    end

    return out, MS.FOOT[key], key, look
end

local function freeBank()
    local top = 0

    for _, place in pairs(P.all()) do
        local id = type(place.data) == "table" and tonumber(place.data.bank)

        if id and id > top then top = math.floor(id) end
    end

    return top + 1
end

local function summary(place)
    return { id = place.id, kind = place.kind }
end

local function grandInto(data, grand, kind)
    if type(grand) ~= "table" then return data end

    for key, value in pairs(casino.podium.clean(kind, grand)) do
        if (key == "car" and value == "") or (key == "amount" and value == 0) then value = nil end

        data[key] = value
    end

    return data
end

local given = {}

local function round(value)
    return math.floor(value * 100 + 0.5) / 100
end

local function hasWhere(row)
    return type(row) == "table" and type(row.centre) == "table" and num(row.centre.x) ~= nil and num(row.centre.y) ~= nil
        and num(row.centre.z) ~= nil
end

function B.keptWhere(id)
    id = tostring(id or "")

    if id == "" then return nil end

    local rows = settings.read(B.PATH)

    for _, row in ipairs(type(rows) == "table" and rows or {}) do
        if tostring(row.id) == id and hasWhere(row) then
            local c = row.centre

            return { x = num(c.x), y = num(c.y), z = num(c.z), heading = num(c.heading or c.w, 0.0) }
        end
    end

    local kept = given[id]

    return kept and { x = kept.x, y = kept.y, z = kept.z, heading = kept.heading } or nil
end

function B.whereHere(source, row)
    if type(row) ~= "table" or hasWhere(row) then return nil end

    local id = tostring(row.id or ""):sub(1, 32)

    if id == "" then return nil end

    local kept = B.keptWhere(id)

    if not kept then
        local ped = GetPlayerPed(source)

        if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end

        local at = GetEntityCoords(ped)

        kept = { x = round(at.x), y = round(at.y), z = round(at.z - 1.0), heading = round(GetEntityHeading(ped) % 360.0) }
    end

    given[id] = kept

    local rows = settings.read(B.PATH)
    local stored = false

    rows = type(rows) == "table" and rows or {}

    for _, saved in ipairs(rows) do
        if tostring(saved.id) == id and not hasWhere(saved) then
            saved.centre = { x = kept.x, y = kept.y, z = kept.z, heading = kept.heading }
            B.fitBuilding(saved)
            stored = true
        end
    end

    if stored then
        local ok, result = settings.store.save({ [B.PATH] = rows }, ACTOR)

        if ok then
            settings.write(B.PATH, rows)
        else
            gg.print.error(("Casinos: the Where of %s was not stored: %s"):format(id, json.encode(result)))
        end
    end

    local out = {}

    for key, value in pairs(row) do out[key] = value end

    out.centre = { x = kept.x, y = kept.y, z = kept.z, heading = kept.heading }

    return out
end

gg.rpc.handle("builder:open", { size = 262144, timeout = 120000 }, function(source, row)
    if not B.allowed(source) then return no(lang:get("builder_not_allowed")) end
    if not P.ready() then return no(lang:get("builder_loading")) end

    local c = B.clean(row) or B.clean(B.whereHere(source, row))

    if not c then return no(lang:get("builder_need_where")) end

    if B.isAway and B.isAway(c.id) then return no(lang:get("builder_casino_away")) end

    local s = { casino = c, trash = {}, order = {} }
    local now = GetPlayerRoutingBucket(source) or 0

    sessions[source] = s

    if now ~= c.bucket then
        s.was = now
        SetPlayerRoutingBucket(source, c.bucket)
        P.sendFloor(source)
    end

    local ids = {}

    for id in pairs(known()) do ids[#ids + 1] = id end

    local view = c

    if c.auto then view = copy(c) view.reach = math.max(c.reach, B.REACH.default) end

    return { ok = true, casino = view, known = ids, ped = s.was ~= nil, suites = B.suitesOf and B.suitesOf(c) or {} }
end)

local function close(source)
    local s = sessions[source]

    sessions[source] = nil

    if s and s.was ~= nil and GetPlayerName(source) then
        SetPlayerRoutingBucket(source, s.was)
        P.sendFloor(source)
    end
end

gg.rpc.handle("builder:close", function(source)
    close(source)

    return { ok = true }
end)

AddEventHandler("playerDropped", function()
    sessions[source] = nil
    B.libAnswers[tonumber(source) or -1] = nil
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for source, s in pairs(sessions) do
        if s.was ~= nil and GetPlayerName(source) then pcall(SetPlayerRoutingBucket, source, s.was) end
    end

    sessions = {}
end)

local function registerEdit(name, fn)
    gg.rpc.handle(name, { size = 262144, timeout = 120000 }, function(source, ...)
        local out = fn(source, ...)
        local s = sessions[source]

        if type(out) == "table" and out.ok and s and s.casino and B.ownerEdited then pcall(B.ownerEdited, s.casino.id) end
        if type(out) == "table" and out.ok and s and s.casino and casino.log then pcall(casino.log.floor, source, s.casino.name, name, out.placed or out.gone) end

        return out
    end)
end

registerEdit("builder:add", function(source, args)
    local s, why = sessionOf(source)

    if not s then return no(why) end

    args = type(args) == "table" and args or {}

    local tile = B.tile(args.tile)
    local spot = spotOf(args.at)

    if not tile then return no(lang:get("builder_not_in_toolbox")) end
    if not spot then return no(lang:get("builder_point_floor")) end
    if not inside(s.casino, spot) then return no(lang:get("builder_outside_size", s.casino.name, s.casino.auto and math.max(s.casino.reach, B.REACH.default) or s.casino.reach)) end

    local bucket = s.casino.bucket
    local data = { casino = s.casino.id }

    for key, value in pairs(tile.data or {}) do data[key] = type(value) == "table" and copy(value) or value end

    if type(args.door) == "table" then
        local least = casino.bouncer.cleanLeast(args.door.least)

        if least ~= "" then data.least = least end
    end

    if B.ZONE[tile.kind] and type(args.zone) == "table" then data.zone = B.zoneOf(tile.kind, args.zone) end

    local bank = type(args.bank) == "table" and tile.swap == "machine" and math.floor(num(args.bank.count, 1)) or 1
    local arrange = type(args.bank) == "table" and tostring(args.bank.arrange or "row") or "row"

    if arrange == "pod" then bank = 4 end

    if bank >= 2 then
        local spots, foot, _, look = bankSpots(tile, spot, bank, arrange, args.look)

        if not spots then return no(lang:get("builder_bank_machines")) end

        for _, at in ipairs(spots) do
            if not inside(s.casino, at) then return no(lang:get("builder_bank_outside", s.casino.name)) end

            local hit = blocked(at, bucket, foot)

            if hit then return no(lang:get("builder_bank_no_fit", hit)) end
        end

        local opts = { data = data, bucket = bucket }

        local _, placed = MS.placeBank(tile.kind, spot, bank, arrange, look, opts)
        local out = {}

        for _, place in ipairs(placed or {}) do out[#out + 1] = summary(place) end

        if #out == 0 then return no(lang:get("builder_bank_failed")) end

        return { ok = true, placed = out }
    end

    local foot = nil

    if tile.vegas then
        local look, model, crest = B.lookFor(tile.kind, args.look)

        foot = MS.footOf(tile.kind, not crest and look or nil, model)
    elseif MS.isMachine(tile.kind) then
        foot = MS.footOf(tile.kind)
    end

    local hit = blocked(spot, bucket, foot)

    if hit then return no(lang:get("builder_no_fit_that", hit)) end

    if casino.podium.KINDS[tile.kind] then grandInto(data, args.grand, tile.kind) end

    if casino.looks.kindHas(tile.kind) then data.colors = casino.looks.clean(args.colors) end

    local place, err = put(tile, spot, args, data, bucket)

    if not place then return failed("builder_place_failed", err) end

    return { ok = true, placed = { summary(place) } }
end)

registerEdit("builder:move", function(source, args)
    local s, why = sessionOf(source)

    if not s then return no(why) end

    args = type(args) == "table" and args or {}

    local place, err = placeOf(s, args.id)

    if not place then return no(err) end

    local spot = spotOf(args.at)

    if not spot then return no(lang:get("builder_point_floor")) end
    if not inside(s.casino, spot) then return no(lang:get("builder_outside", s.casino.name)) end
    if seated(place.id) then return no(lang:get("builder_seated", B.nameOf(place.kind, place))) end

    local hit = blocked(spot, place.bucket or 0, MS.footOf(place.kind, place.data, place.model), { [place.id] = true }, place.data)

    if hit then return no(lang:get("builder_no_fit_there", hit)) end

    local data = tagged(place, s)

    data.spot = nil

    local done, e = P.retype(place.id, { x = spot.x, y = spot.y, z = spot.z, heading = spot.heading, data = data, moved = true })

    if not done then return failed("builder_move_failed", e) end

    return { ok = true, placed = { summary(done) } }
end)

local RIGID = 0.02

registerEdit("builder:moves", function(source, args)
    local s, why = sessionOf(source)

    if not s then return no(why) end

    args = type(args) == "table" and args or {}

    local list = type(args.moves) == "table" and args.moves or {}

    if #list == 0 or #list > GROUP then return no(lang:get("builder_bank_apart")) end

    local plan, moving = {}, {}

    for _, step in ipairs(list) do
        local place, err = placeOf(s, type(step) == "table" and step.id)

        if not place then return no(err) end
        if moving[place.id] then return no(lang:get("builder_bank_apart")) end

        local spot = spotOf(step.at)

        if not spot then return no(lang:get("builder_point_floor")) end
        if not inside(s.casino, spot) then return no(lang:get("builder_outside", s.casino.name)) end
        if seated(place.id) then return no(lang:get("builder_seated", B.nameOf(place.kind, place))) end

        moving[place.id] = true
        plan[#plan + 1] = { place = place, spot = spot }
    end

    for i = 1, #plan do
        for j = i + 1, #plan do
            local a, b = plan[i], plan[j]
            local was = math.sqrt((a.place.x - b.place.x) ^ 2 + (a.place.y - b.place.y) ^ 2 + (a.place.z - b.place.z) ^ 2)
            local now = math.sqrt((a.spot.x - b.spot.x) ^ 2 + (a.spot.y - b.spot.y) ^ 2 + (a.spot.z - b.spot.z) ^ 2)

            if math.abs(was - now) > RIGID then return no(lang:get("builder_bank_apart")) end
        end
    end

    for _, step in ipairs(plan) do
        local place = step.place
        local hit = blocked(step.spot, place.bucket or 0, MS.footOf(place.kind, place.data, place.model), moving, place.data)

        if hit then return no(lang:get("builder_no_fit_there", hit)) end
    end

    local out = {}

    for _, step in ipairs(plan) do
        local data = tagged(step.place, s)

        data.spot = nil

        local done, e = P.retype(step.place.id, {
            x = step.spot.x, y = step.spot.y, z = step.spot.z, heading = step.spot.heading, data = data, moved = true,
        })

        if not done then return failed("builder_move_failed", e) end

        out[#out + 1] = summary(done)
    end

    return { ok = true, placed = out }
end)

registerEdit("builder:change", function(source, args)
    local s, why = sessionOf(source)

    if not s then return no(why) end

    args = type(args) == "table" and args or {}

    local place, err = placeOf(s, args.id)

    if not place then return no(err) end

    if type(args.door) == "table" then
        local data = tagged(place, s)
        local least = casino.bouncer.cleanLeast(args.door.least)

        data.least = least ~= "" and least or nil
        place.data = data
        P.save(place)

        return { ok = true, placed = { summary(place) } }
    end

    if type(args.zone) == "table" then
        if not B.ZONE[place.kind] then return no(lang:get("builder_cannot_swap")) end

        local data = tagged(place, s)

        data.zone = B.zoneOf(place.kind, args.zone)
        place.data = data
        P.save(place)

        return { ok = true, placed = { summary(place) } }
    end

    if type(args.colors) == "table" then
        if not casino.looks.of(place.model) then return no(lang:get("builder_cannot_swap")) end

        local data = tagged(place, s)

        data.colors = casino.looks.merge(data.colors, args.colors)
        place.data = data
        P.save(place)

        return { ok = true, placed = { summary(place) } }
    end

    if args.off ~= nil then
        if B.doorOf(place.kind) ~= "play" then return no(lang:get("builder_cannot_swap")) end
        if MS.isMachine(place.kind) and seated(place.id) then return no(lang:get("builder_seated", B.nameOf(place.kind, place))) end

        local data = tagged(place, s)

        data.off = args.off == true and { by = functions.Identifier(source), name = functions.PlayerName(source), at = os.time() } or nil
        place.data = data
        P.save(place)

        if B.offChanged then B.offChanged(place) end

        return { ok = true, placed = { summary(place) } }
    end

    if seated(place.id) then return no(lang:get("builder_seated", B.nameOf(place.kind, place))) end

    if casino.podium.KINDS[place.kind] and type(args.grand) == "table" then
        place.data = grandInto(tagged(place, s), args.grand, place.kind)
        P.save(place)

        return { ok = true, placed = { summary(place) } }
    end

    local from = B.tileOf(place.kind, place.model, place)
    local tile = from

    if args.tile then
        tile = B.tile(args.tile)

        if not tile and (args.force or (from and tostring(args.tile) == from.id)) then tile = B.tileAny(args.tile) end
        if not tile then return no(lang:get("builder_not_in_toolbox")) end
    end

    if not tile or not from then return no(lang:get("builder_cannot_swap")) end

    if MS.footOf(place.kind, place.data, place.model) and tile.swap == "machine" then
        local look = {}

        if tile.vegas then
            local current = MS.lookOf(place.kind, place.data, place.model)
            local want = type(args.look) == "table" and args.look or {}

            local family = want.family

            if family == nil and tile.kind ~= place.kind and current.family then
                for _, cab in ipairs(B.cabinetsOf(tile.kind)) do
                    if cab == current.family then family = cab end
                end
            end

            look = { family = family, trim = want.trim or (current.vegas and current.trim or nil), stool = want.stool or current.stool, topper = want.topper or current.topper }
        end

        if tile.kind == place.kind and not tile.vegas then return { ok = true, placed = { summary(place) } } end

        local pod = type(place.data) == "table" and place.data.pod == true and tonumber(place.data.bank) ~= nil
        local done, plan = MS.swap(place.id, tile.kind, look, { force = args.force == true and not pod })

        if not done then
            local why = tostring(plan)
            local depth, into = why:match("would stand ([%d.]+) m into place %d+ %(([^)]+)%)")

            if depth and pod then
                return { ok = false, why = lang:get("builder_pod_too_wide", B.nameOf(tile.kind), tonumber(depth) or 0, B.nameOf(into)), overlap = false }
            end

            if depth then
                return { ok = false, why = lang:get("builder_not_swapped", lang:get("builder_hit_into", tonumber(depth) or 0, B.nameOf(into))), overlap = true }
            end

            if why == "someone is playing it" then return no(lang:get("builder_seated", B.nameOf(place.kind, place))) end

            if why == MS.SWAP_SHROUD then
                return { ok = false, why = lang:get("builder_pod_shroud", B.nameOf(tile.kind)), overlap = false }
            end

            return failed("builder_swap_failed", why)
        end

        local data = tagged(done, s)

        if data.casino ~= (done.data and done.data.casino) then
            done.data = data
            P.save(done)
        end

        return { ok = true, placed = { summary(done) } }
    end

    local kind, model = place.kind, place.model

    if tile.kind ~= place.kind then
        if not (from.swap == "table" and tile.swap == "table") then
            return no(lang:get("builder_styles_only", B.nameOf(place.kind, place)))
        end

        kind = tile.kind
        model = P.modelOf(kind, 1)
    end

    local styles = B.stylesOf(kind)

    if args.style ~= nil then
        local pick = math.floor(num(args.style, 1))

        if not styles[pick] then return no(lang:get("builder_style_not_own")) end

        model = styles[pick]
    end

    local retiled = tile.id ~= from.id

    if kind == place.kind and model == place.model and not retiled then return { ok = true, placed = { summary(place) } } end

    local data = tagged(place, s)

    if retiled then
        for key in pairs(from.data or {}) do data[key] = nil end
        for key, value in pairs(tile.data or {}) do data[key] = type(value) == "table" and copy(value) or value end
    end

    local done, e = P.retype(place.id, { kind = kind, model = model, data = data })

    if not done then return failed("builder_swap_failed", e) end

    return { ok = true, placed = { summary(done) } }
end)

local function idsOf(args)
    local out, seen = {}, {}
    local list = type(args.ids) == "table" and args.ids or { args.id }

    for _, value in ipairs(list) do
        local id = math.floor(num(value, 0))

        if id > 0 and not seen[id] then
            seen[id] = true
            out[#out + 1] = id
        end
    end

    return out
end

registerEdit("builder:remove", function(source, args)
    local s, why = sessionOf(source)

    if not s then return no(why) end

    args = type(args) == "table" and args or {}

    local ids = idsOf(args)

    if #ids == 0 or #ids > GROUP then return no(lang:get("builder_gone")) end

    local places = {}

    for _, id in ipairs(ids) do
        local place, err = placeOf(s, id)

        if not place then return no(err) end
        if seated(place.id) then return no(lang:get("builder_seated", B.nameOf(place.kind, place))) end

        places[#places + 1] = place
    end

    local gone = {}

    for _, place in ipairs(places) do
        local kept = {
            kind = place.kind, model = place.model, bucket = place.bucket or 0, owner = place.owner, data = copy(place.data),
            at = { x = place.x, y = place.y, z = place.z, heading = place.heading },
            group = #places > 1 or nil,
        }

        if place.kind == "prize_wheel" and place.data and place.data.wheel then
            local wheel = casino.wheels.get(place.data.wheel)

            kept.wheel = wheel and copy(wheel) or nil
        end

        if not P.remove(place.id) then return failed("builder_remove_failed", place.id) end

        s.trash[place.id] = kept
        s.order[#s.order + 1] = place.id
        gone[#gone + 1] = summary(place)
    end

    while #s.order > TRASH do
        s.trash[table.remove(s.order, 1)] = nil
    end

    return { ok = true, gone = gone }
end)

registerEdit("builder:restore", function(source, args)
    local s, why = sessionOf(source)

    if not s then return no(why) end

    args = type(args) == "table" and args or {}

    local ids = idsOf(args)

    if #ids == 0 or #ids > GROUP then return no(lang:get("builder_cannot_restore")) end

    for _, id in ipairs(ids) do
        if not s.trash[id] then return no(lang:get("builder_cannot_restore")) end
    end

    for _, id in ipairs(ids) do
        local kept = s.trash[id]
        local hit = blocked(kept.at, kept.bucket, MS.footOf(kept.kind, kept.data, kept.model), nil, not kept.group and kept.data or nil)

        if hit then return no(lang:get("builder_cannot_go_back", hit)) end
    end

    local fresh, top = {}, nil

    for _, id in ipairs(ids) do
        local kept = s.trash[id]
        local bank = kept.group and type(kept.data) == "table" and tonumber(kept.data.bank)

        if bank and fresh[bank] == nil then
            fresh[bank] = false

            for _, place in pairs(P.all()) do
                if type(place.data) == "table" and tonumber(place.data.bank) == bank then
                    top = top and top + 1 or freeBank()
                    fresh[bank] = top
                    break
                end
            end
        end
    end

    local out = {}

    for _, id in ipairs(ids) do
        local kept = s.trash[id]
        local data = copy(kept.data)
        local bank = tonumber(data.bank)

        if bank and fresh[bank] then data.bank = fresh[bank] end

        local place, err

        if kept.kind == "prize_wheel" then
            data.wheel = nil
            place, err = casino.wheels.place(kept.at, { def = kept.wheel, data = data, staff = true, bucket = kept.bucket })
        else
            place, err = P.add(kept.kind, kept.at, { model = kept.model, data = data, bucket = kept.bucket, owner = kept.owner })
        end

        if not place then return failed("builder_restore_failed", err) end

        s.trash[id] = nil

        local entry = summary(place)

        entry.was = id
        out[#out + 1] = entry
    end

    return { ok = true, placed = out }
end)

local KVP_VENUES = "gg_casino:casinos:venues"
local KVP_FLOORS = "gg_casino:casinos:floors"
local KVP_UNNAMED = "gg_casino:casinos:unnamed"
local SEED_NAME = "^Casino Floor ?%d*$"

local function seedName(name)
    if type(name) ~= "string" then return false end
    if name:match(SEED_NAME) then return true end

    local own = lang:get("builder_seed_floor"):gsub("%p", "%%%0")

    return name:match(("^%s ?%%d*$"):format(own)) ~= nil
end

local FLOOR_GAP = 150.0

local function nextId(rows)
    local top = 0

    for _, row in ipairs(rows) do
        local n = tonumber(row.id)

        if n and n > top then top = math.floor(n) end
    end

    return tostring(top + 1)
end

local function rowAt(rows, x, y, within)
    for _, row in ipairs(rows) do
        local c = B.clean(row)

        if c and (c.x - x) ^ 2 + (c.y - y) ^ 2 <= within * within then return c end
    end

    return nil
end

local function seed()
    local rows = settings.read(B.PATH)

    rows = type(rows) == "table" and rows or {}

    local added = {}
    local given = json.decode(GetResourceKvpString(KVP_VENUES) or "[]") or {}
    local had = {}

    for _, name in ipairs(given) do had[name] = true end

    local venues = B.venues()
    local names = {}

    for resource in pairs(venues) do names[#names + 1] = resource end

    table.sort(names)

    for _, resource in ipairs(names) do
        local venue = venues[resource]

        if not had[resource] then
            had[resource] = true
            given[#given + 1] = resource

            if not rowAt(rows, venue.x, venue.y, 30.0) then
                local row = {
                    id = nextId(rows), name = venue.name, centre = { x = venue.x, y = venue.y, z = venue.z, heading = 0.0 },
                    reach = clamp(math.floor(venue.near + 0.5), B.REACH.least, B.REACH.most), bucket = 0,
                }

                rows[#rows + 1] = row
                added[#added + 1] = row.name
            end
        end
    end

    local fresh = {}

    if GetResourceKvpInt(KVP_FLOORS) ~= 1 then
        local _, byId = B.casinos()
        local floors = {}

        for _, place in pairs(P.all()) do
            local data = type(place.data) == "table" and place.data or {}
            local tag = data.casino ~= nil and tostring(data.casino) or nil

            if not (data.house or place.owner) and not (tag and byId[tag]) then
                local bucket = place.bucket or 0
                local home = nil

                for _, floor in ipairs(floors) do
                    if floor.bucket == bucket and (floor.x - place.x) ^ 2 + (floor.y - place.y) ^ 2 <= FLOOR_GAP * FLOOR_GAP then home = floor break end
                end

                if not home then
                    home = { bucket = bucket, x = place.x, y = place.y, places = {} }
                    floors[#floors + 1] = home
                end

                home.places[#home.places + 1] = place
            end
        end

        local n = 0

        for _, floor in ipairs(floors) do
            local sx, sy, sz = 0.0, 0.0, 0.0

            for _, place in ipairs(floor.places) do sx, sy, sz = sx + place.x, sy + place.y, sz + place.z end

            local count = #floor.places
            local x, y, z = sx / count, sy / count, sz / count
            local far = 0.0

            for _, place in ipairs(floor.places) do far = math.max(far, math.sqrt((place.x - x) ^ 2 + (place.y - y) ^ 2)) end

            local covered = rowAt(rows, x, y, far + 30.0)

            if not covered or covered.bucket ~= floor.bucket then
                n = n + 1

                local row = {
                    id = nextId(rows), name = n == 1 and lang:get("builder_seed_floor") or lang:get("builder_seed_floor_n", n),
                    centre = { x = math.floor(x * 100 + 0.5) / 100, y = math.floor(y * 100 + 0.5) / 100, z = math.floor(z * 100 + 0.5) / 100, heading = 0.0 },
                    reach = clamp(math.ceil(far + 15.0), B.REACH.least, B.REACH.most), bucket = floor.bucket,
                }

                rows[#rows + 1] = row
                added[#added + 1] = row.name
                fresh[#fresh + 1] = row.id
            end
        end

        SetResourceKvpInt(KVP_FLOORS, 1)
        SetResourceKvp(KVP_UNNAMED, json.encode(fresh))
    end

    SetResourceKvp(KVP_VENUES, json.encode(given))

    if #added == 0 then return end

    local ok, result = settings.store.save({ [B.PATH] = rows }, ACTOR)

    if ok then
        settings.write(B.PATH, rows)
        gg.print.log(("Casinos: added %s"):format(table.concat(added, ", ")))
    else
        gg.print.error(("Casinos: the rows were not stored: %s"):format(json.encode(result)))
    end
end

CreateThread(function()
    local limit = GetGameTimer() + 120000

    while not (P.ready() and settings.store and settings.store.isReady and settings.store.isReady() == true) do
        if GetGameTimer() > limit then return end

        Wait(1000)
    end

    Wait(5000)

    if B.adopt then
        local done, why = pcall(B.adopt)

        if not done then gg.print.error(("Casinos: %s"):format(tostring(why))) end
    end

    local ok, err = pcall(seed)

    if not ok then gg.print.error(("Casinos: %s"):format(tostring(err))) end

    if B.layOut then
        local done, why = pcall(B.layOut)

        if not done then gg.print.error(("Casinos: %s"):format(tostring(why))) end
    end

    while true do
        local asked, more = pcall(B.askNames)

        if not asked then gg.print.error(("Casinos: %s"):format(tostring(more))) break end
        if not more then break end

        Wait(30000)
    end
end)

local asking = nil
local ZONE_MOST = 40

local function unnamed()
    local raw = GetResourceKvpString(KVP_UNNAMED)

    if raw then return json.decode(raw) or {} end

    local out = {}

    if GetResourceKvpInt(KVP_FLOORS) == 1 then
        local rows = settings.read(B.PATH)

        for _, row in ipairs(type(rows) == "table" and rows or {}) do
            if seedName(row.name) then out[#out + 1] = tostring(row.id) end
        end
    end

    SetResourceKvp(KVP_UNNAMED, json.encode(out))

    return out
end

function B.askNames()
    local ids = unnamed()

    if #ids == 0 then return false end

    local _, byId = B.casinos()
    local spots = {}

    for _, id in ipairs(ids) do
        local c = byId[tostring(id)]

        if c then spots[#spots + 1] = { id = c.id, x = c.x, y = c.y, z = c.z } end
    end

    if #spots == 0 then
        SetResourceKvp(KVP_UNNAMED, "[]")

        return false
    end

    asking = nil

    for _, player in ipairs(GetPlayers()) do
        if B.allowed(tonumber(player)) then
            asking = tonumber(player)

            break
        end
    end

    if not asking then return true end

    TriggerClientEvent("gg_casino:builder:zones", asking, spots)

    return true
end

RegisterNetEvent("gg_casino:builder:zones", function(names)
    local from = source

    if from ~= asking or type(names) ~= "table" then return end

    asking = nil

    local ids = unnamed()
    local rows = settings.read(B.PATH)

    rows = type(rows) == "table" and rows or {}

    local taken = {}

    for _, row in ipairs(rows) do
        if type(row.name) == "string" then taken[row.name:lower()] = true end
    end

    local renamed = {}

    for _, id in ipairs(ids) do
        local zone = names[tostring(id)]

        zone = type(zone) == "string" and zone:gsub("[%c<>]", ""):match("^%s*(.-)%s*$") or ""

        if #zone > ZONE_MOST then zone = "" end

        for _, row in ipairs(rows) do
            if tostring(row.id) == tostring(id) and zone ~= "" and seedName(row.name) then
                local base = lang:get("builder_seed_zone", zone):sub(1, 60)
                local name, n = base, 1

                while taken[name:lower()] do
                    n = n + 1
                    name = ("%s %d"):format(base, n)
                end

                taken[row.name:lower()] = nil
                taken[name:lower()] = true
                renamed[#renamed + 1] = ("%s is now %s"):format(row.name, name)
                row.name = name
            end
        end
    end

    SetResourceKvp(KVP_UNNAMED, "[]")

    if #renamed == 0 then return end

    local ok, result = settings.store.save({ [B.PATH] = rows }, ACTOR)

    if ok then
        settings.write(B.PATH, rows)
        gg.print.log(("Casinos: %s"):format(table.concat(renamed, ", ")))
    else
        gg.print.error(("Casinos: the names were not stored: %s"):format(json.encode(result)))
    end
end)
