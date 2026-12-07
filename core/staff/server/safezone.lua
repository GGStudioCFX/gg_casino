casino = casino or {}

casino.safezone = casino.safezone or {}

local SZ = casino.safezone

SZ.EVERY = 15000

local sent = {}

local function on()
    return (cfg.settings.casino or {}).safe_zone == true
end

function SZ.zonesFor(source)
    local out = {}
    local B, EJ = casino.builder, casino.eject

    if not on() or not (B and EJ and EJ.casinoZone) or B.allowed(source) then return out end

    local bucket = GetPlayerRoutingBucket(source) or 0

    for _, c in ipairs((B.casinos())) do
        local zone = (c.bucket or 0) == bucket and not B.isAway(c.id) and EJ.casinoZone(c.id)

        if zone then out[#out + 1] = zone end
    end

    return out
end

local function push(source, force)
    local list = SZ.zonesFor(source)
    local keys = {}

    for i, zone in ipairs(list) do keys[i] = zone.sig or zone.key end

    local sig = table.concat(keys, "|")

    if force or sent[source] ~= sig then
        sent[source] = sig
        TriggerClientEvent("gg_casino:safe:zones", source, list)
    end
end

local WANT_GAP = 1000
local wantAt = {}

RegisterNetEvent("gg_casino:safe:want", function()
    local source = source
    local now = GetGameTimer()

    if wantAt[source] and now - wantAt[source] < WANT_GAP then return end

    wantAt[source] = now

    local ok, err = pcall(push, source, true)

    if not ok then gg.print.error(("No fighting inside for %s: %s"):format(tostring(source), tostring(err))) end
end)

AddEventHandler("playerDropped", function()
    wantAt[source] = nil
    sent[source] = nil
end)

CreateThread(function()
    while true do
        Wait(SZ.EVERY)

        for i, id in ipairs(GetPlayers()) do
            if i > 1 then Wait(0) end

            if GetPlayerName(id) then
                local ok, err = pcall(push, tonumber(id), false)

                if not ok then gg.print.error(("No fighting inside for %s: %s"):format(tostring(id), tostring(err))) end
            end
        end
    end
end)
