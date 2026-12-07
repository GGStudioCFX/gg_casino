casino = casino or {}

local O = casino.owners

local houses = {}
local placing = false

function O.roleHere(id)
    return id and houses[tonumber(id)] or nil
end

function O.seizer()
    local ok, job = pcall(gg.framework.GetPlayerGroupInfo, true)

    return ok and type(job) == "table" and O.seizes(job.name)
end

RegisterNetEvent("gg_casino:owners:mine", function(list)
    houses = {}

    for _, entry in ipairs(type(list) == "table" and list or {}) do
        if tonumber(entry.id) and type(entry.role) == "string" then houses[tonumber(entry.id)] = entry.role end
    end
end)

local function notify(key, status)
    gg.display.notify({ msg = lang:get(key), status = status or "error" })
end

function O.placing()
    return placing or (casino.placer ~= nil and casino.placer.busy())
end

local function paintGhost(paint, live)
    CreateThread(function()
        local left, done, untill = 0, {}, GetGameTimer() + 4000

        for _ in pairs(paint) do left = left + 1 end

        while live.on and left > 0 and GetGameTimer() < untill do
            for _, object in ipairs(GetGamePool("CObject")) do
                local row = paint[GetEntityModel(object)]

                if row and not done[object] and not IsEntityAttached(object) and GetEntityAlpha(object) < 255 then
                    SetObjectTextureVariation(object, row)
                    done[object] = true
                    left = left - 1
                end
            end

            Wait(50)
        end
    end)
end

local function onRoad(at)
    if IsPointOnRoad(at.x, at.y, at.z, 0) then return "owners_on_road" end

    return nil
end

local function pickWithLib(crate)
    local live = { on = true }

    if type(crate.paint) == "table" then paintGhost(crate.paint, live) end

    local ok, spot = pcall(gg.placement.placeObject, {
        model       = crate.model,
        title       = crate.label,
        placeLabel  = crate.placeLabel or lang:get("owners_place_label"),
        maxDistance = crate.reach or O.REACH,
        tint        = crate.tint,
        with        = crate.with,
    })

    live.on = false

    if not ok or type(spot) == "string" then return nil, tostring(spot) end

    return type(spot) == "table" and spot or nil
end

local function gameOf(crate)
    if type(crate.game) == "string" then return crate.game end
    if crate.kind == "machine" or crate.kind == "table" then return nil end

    return type(crate.kind) == "string" and crate.kind or nil
end

local function pickOnce(crate)
    local PL = casino.placer

    if PL and PL.busy and PL.busy() then return nil end

    if PL and PL.run then
        local ok, spot, why = pcall(PL.run, {
            model      = crate.model,
            label      = crate.label,
            kicker     = crate.kicker,
            placeLabel = crate.placeLabel or lang:get("owners_place_label"),
            reach      = crate.reach or O.REACH,
            kind       = gameOf(crate),
            type       = (crate.kind == "machine" or crate.kind == "table") and crate.kind or nil,
            family     = crate.family,
            color      = crate.color,
            look       = crate.look,
            tint       = crate.tint,
            with       = crate.with,
            paint      = crate.paint,
            check      = onRoad,
        })

        if ok and spot then return spot end
        if ok and not why then return nil end

        gg.print.error(("Casino placer could not open, using gg_lib's: %s"):format(tostring(ok and why or spot)))
    end

    return pickWithLib(crate)
end

function O.pickSpot(crate)
    while true do
        local spot, why = pickOnce(crate)

        if why then
            gg.print.error(("Casino crate placing could not open: %s"):format(tostring(why)))
            notify("owners_failed")

            return nil
        end

        if type(spot) ~= "table" then return nil end

        if not onRoad(spot) then return { x = spot.x, y = spot.y, z = spot.z, heading = spot.heading } end

        notify("owners_on_road")
    end
end

RegisterNetEvent("gg_casino:owners:place", function(crate)
    if O.placing() or type(crate) ~= "table" or type(crate.model) ~= "string" then return end
    if casino.machinePlay and casino.machinePlay.busy() then return notify("owners_place_seated") end

    placing = true

    local spot = O.pickSpot(crate)

    placing = false

    if spot then TriggerServerEvent("gg_casino:owners:place", crate.slot, spot) end
end)
