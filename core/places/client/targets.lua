casino = casino or {}

local P = casino.places
local H = casino.hands

local T = {}

casino.targets = T

T.DISTANCE = 2.0

local entities = {}
local zones = {}
local dims = {}

local function optionsOf(parameters)
    if type(parameters) ~= "table" then return {}, nil end

    local options, distance = parameters, parameters.distance

    if type(parameters.options) == "table" then options = parameters.options end
    if options[1] == nil and (options.label or options.name) then options = { options } end

    return options, distance
end

local function nameOf(option)
    return option.name or option.label
end

local function add(list, parameters)
    local options, distance = optionsOf(parameters)

    for _, option in ipairs(options) do
        if type(option) == "table" then
            local name = nameOf(option)

            if name ~= nil then
                for index = #list, 1, -1 do
                    if nameOf(list[index].option) == name then table.remove(list, index) end
                end
            end

            list[#list + 1] = { option = option, distance = tonumber(option.distance) or tonumber(distance) }
        end
    end
end

local function remove(list, names)
    local gone = {}

    if type(names) == "table" then
        for _, value in ipairs((optionsOf(names))) do
            local name = type(value) == "table" and nameOf(value) or value

            if name ~= nil then gone[name] = true end
        end
    elseif names ~= nil then
        gone[names] = true
    end

    for index = #list, 1, -1 do
        if gone[nameOf(list[index].option)] then table.remove(list, index) end
    end
end

local function noteEntity(entity, parameters)
    if type(entity) ~= "number" or not DoesEntityExist(entity) then return end

    local model = GetEntityModel(entity)
    local note = entities[entity]

    if not note or note.model ~= model then
        note = { model = model, options = {} }
        entities[entity] = note
    end

    add(note.options, parameters)
end

local function forgetEntity(entity, names)
    local note = entities[entity]

    if not note then return end

    if names == nil then
        entities[entity] = nil

        return
    end

    remove(note.options, names)

    if not note.options[1] then entities[entity] = nil end
end

local function noteZone(name, data)
    if name == nil or type(data) ~= "table" or not data.coords then return end

    local note = { coords = vector3(data.coords.x, data.coords.y, data.coords.z), radius = tonumber(data.radius) or 1.0, options = {} }

    add(note.options, data)
    zones[name] = note
end

local function quietly(fn, ...)
    local ok, err = pcall(fn, ...)

    if not ok then gg.print.error(("Press E note: %s"):format(tostring(err))) end
end

local WRAPS = {}

function WRAPS.addEntity(fn)
    return function(entity, parameters, ...)
        quietly(noteEntity, entity, parameters)

        return fn(entity, parameters, ...)
    end
end

function WRAPS.removeEntity(fn)
    return function(entity, names, ...)
        quietly(forgetEntity, entity, names)

        return fn(entity, names, ...)
    end
end

function WRAPS.addSphereZone(fn)
    return function(data, ...)
        local result = fn(data, ...)
        local name = (type(result) == "string" or type(result) == "number") and result or (type(data) == "table" and data.name or nil)

        quietly(noteZone, name, data)

        return result
    end
end

WRAPS.addBoxZone = WRAPS.addSphereZone

function WRAPS.removeZone(fn)
    return function(name, ...)
        if name ~= nil then zones[name] = nil end

        return fn(name, ...)
    end
end

local mine = {}

local function wrap()
    local ok, api = pcall(function() return gg.target end)
    if not ok or type(api) ~= "table" then return end

    for name, make in pairs(WRAPS) do
        local fn = rawget(api, name)

        if type(fn) == "function" and not mine[fn] then
            local wrapped = make(fn)

            mine[wrapped] = true
            api[name] = wrapped
        end
    end
end

T.wrap = wrap

wrap()

AddEventHandler("onClientResourceStart", function()
    wrap()
    SetTimeout(0, wrap)
end)

local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

local function boxOf(entity)
    local model = GetEntityModel(entity)

    if not dims[model] then
        local low, high = GetModelDimensions(model)

        dims[model] = { low, high }
    end

    return dims[model][1], dims[model][2]
end

local function toBox(entity, at)
    local low, high = boxOf(entity)
    local ax, ay, az, o = H.frame(entity)
    local rel = at - o
    local x, y, z = dot(rel, ax), dot(rel, ay), dot(rel, az)
    local dx = math.max(low.x - x, 0.0, x - high.x)
    local dy = math.max(low.y - y, 0.0, y - high.y)
    local dz = math.max(low.z - z, 0.0, z - high.z)

    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

T.toBox = toBox

local function usable(entry, entity, distance, coords)
    local option = entry.option

    if not (option.onSelect or option.action or option.event or option.serverEvent or option.command) then return false end
    if option.items or option.item or option.anyItem or option.groups or option.job or option.gang then return false end
    if distance > (entry.distance or T.DISTANCE) then return false end
    if type(option.canInteract) ~= "function" then return true end

    local ok, yes = pcall(option.canInteract, entity, distance, coords, option.name)

    return ok and yes and true or false
end

local function found(entry, entity, distance, coords, zone)
    local option = entry.option

    return { label = option.label or option.name, option = option, entity = entity, distance = distance, coords = coords, zone = zone }
end

function T.at(id)
    wrap()

    local state = P.drawn(id)

    if type(state) ~= "table" then return nil end

    local me = GetEntityCoords(PlayerPedId())

    for _, entity in ipairs(P.roots(id)) do
        local note = entities[entity]

        if note and note.model == GetEntityModel(entity) then
            local distance = toBox(entity, me)

            for _, entry in ipairs(note.options) do
                if usable(entry, entity, distance, me) then return found(entry, entity, distance, me) end
            end
        end
    end

    for _, value in pairs(state) do
        local zone = type(value) == "string" and zones[value]

        if zone then
            local distance = math.max(0.0, #(me - zone.coords) - zone.radius)

            for _, entry in ipairs(zone.options) do
                if usable(entry, nil, distance, zone.coords) then return found(entry, nil, distance, zone.coords, value) end
            end
        end
    end

    return nil
end

function T.run(act)
    local option = act and act.option

    if not option then return end

    local data = { entity = act.entity, coords = act.coords, distance = act.distance, zone = act.zone, name = option.name, label = option.label }

    local ok, err = pcall(function()
        if option.onSelect then
            option.onSelect(data)
        elseif option.action then
            option.action(act.entity)
        elseif option.event then
            TriggerEvent(option.event, data)
        elseif option.serverEvent then
            TriggerServerEvent(option.serverEvent, data)
        elseif option.command then
            ExecuteCommand(option.command)
        end
    end)

    if not ok then gg.print.error(("Press E: %s"):format(tostring(err))) end
end
