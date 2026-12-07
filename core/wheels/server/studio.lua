casino = casino or {}

local W = casino.wheel
local S = casino.wheels
local P = casino.places
local LK = casino.lucky

local ST = {}

casino.wheelStudio = ST

ST.PATH = "settings.wheels.list"

local ACTOR = "Prize wheels"

local stored = nil
local own = nil
local waiting = false

local function ready()
    return P.ready() and settings.store and settings.store.isReady and settings.store.isReady() == true
end

local function shown(place)
    return place.kind == "prize_wheel" and type(place.data) == "table" and place.data.wheel ~= nil
        and place.data.biz ~= true
end

local function vehicleName(model)
    local ok, label = pcall(function() return gg.vehicles.label(model) end)
    return ok and type(label) == "string" and label ~= "" and label or model
end

local function stable(value)
    local kind = type(value)

    if kind == "number" then
        if value == math.floor(value) and math.abs(value) < 1e15 then return ("%d"):format(value) end

        return ("%.4f"):format(value)
    end

    if kind ~= "table" then return tostring(value) end

    local keys = {}

    for key in pairs(value) do keys[#keys + 1] = key end

    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}

    for index, key in ipairs(keys) do parts[index] = tostring(key) .. "=" .. stable(value[key]) end

    return "{" .. table.concat(parts, ",") .. "}"
end

local function signature(rows)
    return stable(type(rows) == "table" and rows or {})
end

local DEF_FIELDS = { "label", "price", "pay", "pay_item", "limit", "garage", "daily", "every", "boost", "off", "blip", "segments" }

local function defSignature(wheel)
    local out = {}

    for _, field in ipairs(DEF_FIELDS) do out[field] = wheel[field] end
    for _, field in ipairs(W.LOOK_FIELDS) do out[field] = wheel[field] end

    return stable(out)
end

function ST.casinoOf(place)
    local ok, name = pcall(function()
        local O, BZ = casino.owners, casino.business
        local house = O and O.houseOf and O.houseOf(place)

        if house then return O.get(house) and O.get(house).name end

        local row = BZ and BZ.rowOf and BZ.rowOf(place)

        return type(row) == "table" and row.name or nil
    end)

    return ok and type(name) == "string" and name ~= "" and name or nil
end

local function groupOf(place)
    return ST.casinoOf(place) or lang:get("wheelpanel_standalone")
end

local function named(group, label)
    local out = lang:get("wheelpanel_named", group, label)

    return #out <= 96 and out or label
end

function ST.plainLabel(label, place)
    if type(label) ~= "string" then return label end

    local groups = { lang:get("wheelpanel_standalone") }

    if place then table.insert(groups, 1, groupOf(place)) end

    for _, group in ipairs(groups) do
        local prefix = named(group, "")

        if #label > #prefix and label:sub(1, #prefix) == prefix then return label:sub(#prefix + 1) end
    end

    return label
end

function ST.rows()
    local list = {}
    local standalone = lang:get("wheelpanel_standalone")

    for _, place in pairs(P.all()) do
        if shown(place) and S.get(place.data.wheel) then
            local row = ST.rowOf(place)
            local group = ST.casinoOf(place)

            list[#list + 1] = { row = row, group = group or standalone, map = group == nil, id = place.id }
        end
    end

    table.sort(list, function(a, b)
        if a.map ~= b.map then return b.map end
        if a.group ~= b.group then return a.group:lower() < b.group:lower() end

        local la, lb = tostring(a.row.label or ""):lower(), tostring(b.row.label or ""):lower()

        if la ~= lb then return la < lb end

        return a.id < b.id
    end)

    local rows = {}

    for index, entry in ipairs(list) do
        entry.row.label = named(entry.group, tostring(entry.row.label or ""))
        rows[index] = entry.row
    end

    return rows
end

function ST.rowOf(place)
    if not place or not shown(place) then return nil end

    local wheel = S.get(place.data.wheel)

    if not wheel then return nil end

    local row = LK.rowOf(wheel)

    row.id = tostring(place.id)
    row.wheel = wheel.id
    row.coords = { x = place.x, y = place.y, z = place.z, heading = place.heading or 0.0 }

    return row
end

function ST.refresh()
    if waiting then return end

    waiting = true

    SetTimeout(500, function()
        waiting = false

        if not ready() then return end

        local rows = ST.rows()
        local now = signature(rows)

        if stored == nil then stored = signature(settings.read(ST.PATH)) end

        own = now

        settings.write(ST.PATH, rows)

        if now ~= stored then
            local ok, result = settings.store.save({ [ST.PATH] = rows }, ACTOR)

            if ok then
                stored = now
            else
                gg.print.error(("Prize Wheels: the rows were not stored: %s"):format(json.encode(result)))
            end
        end
    end)
end

local function busy(place)
    local stand = S.stands[place.id]

    return stand ~= nil and (stand.spin ~= nil or stand.paying == true)
end

local function moved(place, at)
    local function off(a, b) return math.abs((tonumber(a) or 0.0) - (tonumber(b) or 0.0)) > 0.01 end

    return off(place.x, at.x) or off(place.y, at.y) or off(place.z, at.z) or off(place.heading, at.heading)
end

local function warn(row, why)
    gg.print.warn(("Prize Wheels: %s was not saved: %s"):format(tostring(row.label or row.id), tostring(why)))
end

local function placeOf(row)
    local place = P.get(tonumber(row.id))

    if not place or not shown(place) then return nil end
    if row.wheel ~= nil and tonumber(row.wheel) ~= tonumber(place.data.wheel) then return nil end

    return place
end

local function ownWheel(place, wheel, clean)
    for _, other in pairs(P.all()) do
        if other.id ~= place.id and other.kind == "prize_wheel" and type(other.data) == "table"
            and tonumber(other.data.wheel) == tonumber(wheel.id) then
            local copy = S.create(clean, wheel.owner, wheel.staff)

            if not copy then return nil end

            place.data.wheel = copy.id
            P.save(place)
            gg.print.log(("Prize Wheels: place %s shared wheel %s with place %s; it has wheel %s of its own now"):format(
                tostring(place.id), tostring(wheel.id), tostring(other.id), tostring(copy.id)))

            return copy, true
        end
    end

    return wheel, false
end

local function put(place, wheel, clean)
    if defSignature(clean) == defSignature(wheel) then return true end
    if busy(place) then return false, "wheel_busy" end

    local target, fresh = ownWheel(place, wheel, clean)

    if not target then return false, "wheel_gone" end

    if not fresh then
        S.update(target, clean)
        P.send(place)
    end

    return true
end

local function update(row, place)
    local wheel = S.get(place.data.wheel)

    if not wheel then return end

    local plain = {}

    for key, value in pairs(row) do plain[key] = value end

    plain.label = ST.plainLabel(row.label, place)

    local clean, why = W.clean(LK.defOf(plain, wheel, vehicleName), true)

    if not clean then return warn(row, lang:get(why)) end

    local missing = S.unknownItem(clean.segments)

    if missing then gg.print.warn(("Prize Wheels: %s gives %s, which is not an item on this server"):format(tostring(clean.label), missing)) end

    local ok, err = put(place, wheel, clean)

    if not ok then return warn(row, err == "wheel_busy" and "it is being spun; save again once it has stopped" or lang:get(err)) end

    local at = type(row.coords) == "table" and tonumber(row.coords.x) and row.coords

    if at and moved(place, at) and not busy(place) then
        P.retype(place.id, { x = at.x, y = at.y, z = at.z, heading = tonumber(at.heading) or place.heading, moved = true })
    end
end

local function staffOnly(prize)
    if type(prize) ~= "table" then return false end

    local kind = W.KIND[prize.kind]

    if kind and kind.staff then return true end

    for _, entry in ipairs(type(prize.box) == "table" and prize.box or {}) do
        if type(entry) == "table" and staffOnly(entry.prize) then return true end
    end

    return false
end

local function ownerClean(def, wheel)
    local clean, why = W.clean(def, true)

    if not clean then return nil, why end

    local had, never = {}, {}

    for _, segment in ipairs(type(wheel.segments) == "table" and wheel.segments or {}) do
        if type(segment) == "table" then
            local key = stable(segment.prize)

            had[key] = true

            if (tonumber(segment.weight) or 0) < 1 then never[key] = true end
        end
    end

    for _, segment in ipairs(clean.segments) do
        local key = stable(segment.prize)

        if staffOnly(segment.prize) and not had[key] then return nil, "wheel_staff_prize" end
        if (tonumber(segment.weight) or 0) < 1 and not never[key] then return nil, "wheel_bad_weight" end
    end

    clean.label, clean.price, clean.every, clean.boost = wheel.label, wheel.price, wheel.every, wheel.boost == true

    for _, field in ipairs(S.KEPT) do clean[field] = wheel[field] end

    return clean
end

function ST.save(row, place, staff)
    if type(row) ~= "table" or not place or not shown(place) then return false, "wheel_gone" end

    local wheel = S.get(place.data.wheel)

    if not wheel then return false, "wheel_gone" end

    local def = LK.defOf(row, wheel, vehicleName)
    local clean, why

    if staff == false then
        clean, why = ownerClean(def, wheel)
    else
        clean, why = W.clean(def, true)
    end

    if not clean then return false, why end

    local ok, err = put(place, wheel, clean)

    if not ok then return false, err end

    return true, nil, S.unknownItem(clean.segments)
end

local function add(row)
    local at = type(row.coords) == "table" and tonumber(row.coords.x) and row.coords

    if not at then return warn(row, "it has no position; place it with Add Wheel") end

    local plain = {}

    for key, value in pairs(row) do plain[key] = value end

    plain.label = ST.plainLabel(row.label, nil)

    local def = LK.defOf(plain, nil, vehicleName)
    local clean, why = W.clean(def, true)

    if not clean then return warn(row, lang:get(why)) end

    local place, err = S.place({ x = at.x, y = at.y, z = at.z, heading = tonumber(at.heading) or 0.0 }, { def = def, staff = true })

    if not place then return warn(row, err) end

    return place
end

function ST.apply(list)
    list = type(list) == "table" and list or {}

    local kept = {}

    for _, row in ipairs(list) do
        if type(row) == "table" then
            local place = placeOf(row)

            if place then
                kept[place.id] = true

                local ok, err = pcall(update, row, place)

                if not ok then gg.print.error(("Prize Wheels: %s: %s"):format(tostring(row.label), tostring(err))) end
            else
                local ok, err = pcall(add, row)

                if ok and err then kept[err.id] = true end

                if not ok then gg.print.error(("Prize Wheels: %s: %s"):format(tostring(row.label), tostring(err))) end
            end
        end
    end

    if #list > 0 then
        for _, place in pairs(P.all()) do
            if shown(place) and not kept[place.id] then
                if busy(place) then
                    warn({ id = place.id }, "it is being spun; remove it again once it has stopped")
                else
                    P.remove(place.id)
                end
            end
        end
    end

    ST.refresh()
end

settings.onChange(function(changed)
    if not ready() then return end

    for _, path in ipairs(type(changed) == "table" and changed or {}) do
        if path == ST.PATH then
            local list = settings.read(ST.PATH)
            local sig = signature(list)

            if sig == own or sig == stored then
                stored = sig

                return
            end

            stored = sig

            CreateThread(function() ST.apply(list) end)
            return
        end
    end
end)

local saveWheel = S.update

function S.update(...)
    saveWheel(...)
    ST.refresh()
end

P.watch(function()
    ST.refresh()
end)

AddEventHandler("gg_settings:ready", function()
    ST.refresh()
end)

AddEventHandler("onResourceStart", function(resource)
    if resource == GetCurrentResourceName() then ST.refresh() end
end)
