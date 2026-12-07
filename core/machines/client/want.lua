casino = casino or {}

local W = {}
casino.machineWant = W

W.BATCH = 64
W.GATHER_MS = 100
W.REASK_MS = 2000
W.REACH = 290.0

local wanted, gathering = {}, false
local open = {}
local looping = false

local function send()
    local list = wanted

    wanted, gathering = {}, false

    for from = 1, #list, W.BATCH do
        TriggerServerEvent("gg_casino:machines:wantMany", { table.unpack(list, from, math.min(#list, from + W.BATCH - 1)) })
    end
end

local function queue(id)
    wanted[#wanted + 1] = id

    if gathering then return end

    gathering = true
    SetTimeout(W.GATHER_MS, send)
end

local function watch()
    if looping then return end

    looping = true

    CreateThread(function()
        while next(open) do
            Wait(W.REASK_MS)

            local now = GetGameTimer()
            local me = GetEntityCoords(PlayerPedId())

            for id, ask in pairs(open) do
                local dx, dy, dz = ask.x - me.x, ask.y - me.y, ask.z - me.z

                if now - ask.at >= W.REASK_MS and dx * dx + dy * dy + dz * dz <= W.REACH * W.REACH then
                    ask.at = now
                    queue(id)
                end
            end
        end

        looping = false
    end)
end

function W.ask(place)
    local id = tonumber(place and place.id)

    if not id then return end

    open[id] = { at = GetGameTimer(), x = tonumber(place.x) or 0.0, y = tonumber(place.y) or 0.0, z = tonumber(place.z) or 0.0 }
    queue(id)
    watch()
end

function W.answered(placeId)
    local id = tonumber(placeId)

    if id then open[id] = nil end
end

function W.drop(placeId)
    local id = tonumber(placeId)

    if id then open[id] = nil end
end

function W.waiting()
    local n = 0

    for _ in pairs(open) do n = n + 1 end

    return n
end
