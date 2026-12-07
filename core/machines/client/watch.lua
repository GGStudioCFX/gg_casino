casino = casino or {}

local MS = casino.machines
local W = MS.WATCH
local SCREEN_Z = 1.40
local SEEN_RADIUS = 1.6
local SEEN_HOLD = 3000

local Watch = {}
local seenAt = {}

casino.machineWatch = Watch

function Watch.pick(entries)
    local C = casino.machineCabinet
    local D = casino.machineDui
    local here = casino.here()
    local all, current, sizes = {}, {}, {}

    for pool, list in pairs(entries) do
        sizes[pool] = D.liveCount(pool)

        for _, e in ipairs(list) do
            local view = e.s.seats[e.seat]
            local place = e.s.place

            e.pool = pool
            current[e.key] = view.slot and view.mode or nil

            if e.active and not e.own then
                e.at = #(here - vector3(place.x, place.y, place.z))

                if e.at <= W.leave then
                    local at = C.seatPoint(e.s, e.seat, 0.0, 0.0, SCREEN_Z)
                    local now = GetGameTimer()

                    if IsSphereVisible(at.x, at.y, at.z, SEEN_RADIUS) then seenAt[e.key] = now end

                    local last = seenAt[e.key]

                    e.seen = last == now or (last ~= nil and current[e.key] ~= nil and now - last < SEEN_HOLD)
                end
            end

            all[#all + 1] = e
        end
    end

    return MS.watchPick(all, current, sizes)
end
