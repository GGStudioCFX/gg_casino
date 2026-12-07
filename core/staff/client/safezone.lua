casino = casino or {}

local BD = casino.bounds

local LOOK_MS = 250
local STOPPED = { 24, 47, 58, 69, 70, 92, 140, 141, 142, 143, 257, 263, 264 }

local zones = {}
local inside = false
local look, hold = nil, nil

RegisterNetEvent("gg_casino:safe:zones", function(list)
    local out = {}

    for _, zone in ipairs(type(list) == "table" and list or {}) do
        zone = BD.finish(zone)

        if zone then out[#out + 1] = zone end
    end

    zones = out

    if #out == 0 then inside = false end

    if look then look.wake() end
end)

TriggerServerEvent("gg_casino:safe:want")

-- With No Fighting Inside on: whether this player is inside a casino, every LOOK_MS; parked (no thread) while the
-- server sends no zones (the setting off).
look = casino.places.loop("Safe zones", function()
    if #zones == 0 then
        inside = false

        return nil
    end

    local p = GetEntityCoords(PlayerPedId())
    local found = false

    for _, zone in ipairs(zones) do
        if BD.contains(zone, p) then found = true break end
    end

    inside = found

    if inside and hold then hold.wake() end

    return LOOK_MS
end)

-- Every frame only while inside one.
hold = casino.places.loop("Safe zone controls", function()
    if not inside then return nil end

    DisablePlayerFiring(PlayerId(), true)

    for _, control in ipairs(STOPPED) do DisableControlAction(0, control, true) end

    return 0
end)
