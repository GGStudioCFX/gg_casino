local blips = {}

local function clear()
    for id, handle in pairs(blips) do
        if DoesBlipExist(handle) then RemoveBlip(handle) end

        blips[id] = nil
    end
end

local function draw(list)
    clear()

    for _, b in ipairs(type(list) == "table" and list or {}) do
        local x, y, z = tonumber(b.x), tonumber(b.y), tonumber(b.z)

        if x and y and z then
            local handle = AddBlipForCoord(x + 0.0, y + 0.0, z + 0.0)

            SetBlipSprite(handle, math.floor(tonumber(b.sprite) or 679))
            SetBlipColour(handle, math.floor(tonumber(b.colour) or 27))
            SetBlipScale(handle, (tonumber(b.scale) or 0.9) + 0.0)
            SetBlipAsShortRange(handle, true)
            BeginTextCommandSetBlipName("STRING")
            AddTextComponentSubstringPlayerName(tostring(b.label or "Casino"))
            EndTextCommandSetBlipName(handle)

            blips[tostring(b.id)] = handle
        end
    end
end

AddStateBagChangeHandler("gg_casino_blips", "global", function(_, _, value)
    draw(value)
end)

CreateThread(function()
    draw(GlobalState.gg_casino_blips)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() then clear() end
end)
