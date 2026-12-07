casino = casino or {}

local P = casino.places
local MS = casino.machines

local D = {}

casino.machineDressing = D

local TICK = 1000

local made = {}

local function clear(s)
    for _, entity in ipairs(made[s] or {}) do P.delete(entity) end

    made[s] = nil
end

local function dress(s)
    local place = s.place
    local list = {}

    made[s] = list

    for _, item in ipairs(MS.dressOf(s.family, place.id)) do
        local at = P.toWorld(place, item.x, item.y, item.z)
        local entity = casino.machineCabinet.object(item.model, at, place.h)

        if s.gone or made[s] ~= list then
            P.delete(entity)

            return
        end

        if entity then
            SetEntityCollision(entity, false, false)
            SetEntityRotation(entity, item.pitch, item.roll, (place.h or 0.0) + item.yaw, 2, false)
            list[#list + 1] = entity
        end
    end
end

function D.of(placeId)
    local s = casino.machineCabinet and casino.machineCabinet.get(placeId)

    return s and made[s] or nil
end

local function visitDressing()
    local cabinets = casino.machineCabinet

    if cabinets then
        local here = casino.here()
        local drawn = cabinets.all()
        local near, far = MS.DRESS.range, MS.DRESS.range + MS.DRESS.slack

        for s in pairs(made) do
            local place = s.place

            if s.gone or drawn[place.id] ~= s or #(here - vector3(place.x, place.y, place.z)) > far then clear(s) end
        end

        for _, s in pairs(drawn) do
            if not made[s] and s.vegas and not s.gone and MS.DRESS.spots[s.family] then
                local place = s.place

                if #(here - vector3(place.x, place.y, place.z)) <= near then dress(s) end
            end
        end
    end
end

-- Parked (no thread) while no machine is drawn here and nothing is dressed.
P.loop("Machine dressing", function()
    if not next(made) and not (casino.machineCabinet and next(casino.machineCabinet.all())) then return nil end

    local ok, err = pcall(visitDressing)

    if not ok then casino.machines.fail("Machine dressing", err) end

    return TICK
end, true)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for s in pairs(made) do clear(s) end
end)
