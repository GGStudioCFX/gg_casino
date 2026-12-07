casino = casino or {}
casino.machines = casino.machines or {}

casino.machines.WATCH = {
    range = 10.0,
    leave = 11.0,
    full = 3,
    lite = 4,
    liteFps = 2,
    keep = 2.0,
    tick = 500,
    trickle = 250,
}

local MS = casino.machines
local W = MS.WATCH

local function distance(a, b)
    if not a or not b then return math.huge end

    local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0.0) - (b.z or 0.0)

    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

MS.watchDistance = distance

function MS.watchersOf(crowd, at, before, shown)
    local out = {}

    before = before or {}

    for _, player in ipairs(crowd or {}) do
        local reach = before[player.id] and W.leave or W.range

        if distance(player.at, at) <= reach and (shown == nil or shown(player.id)) then out[player.id] = true end
    end

    return out
end

function MS.watchPick(entries, current, sizes)
    current = current or {}

    local first, watched, stood = {}, {}, {}

    for _, e in ipairs(entries) do
        local had = current[e.key]
        local at = e.at or e.d

        if e.own or (e.near and e.active) then
            first[#first + 1] = e
        elseif e.active and (at <= W.range or ((had == "play" or had == "lite") and at <= W.leave)) then
            e.rank = e.d - (had == "play" and W.keep or 0.0)
            watched[#watched + 1] = e
        elseif e.near then
            stood[#stood + 1] = e
        end
    end

    table.sort(watched, function(a, b)
        if (a.seen == true) ~= (b.seen == true) then return a.seen == true end
        if a.rank ~= b.rank then return a.rank < b.rank end

        return tostring(a.key) < tostring(b.key)
    end)

    local out, used = {}, {}

    local function add(e, mode)
        local pool = e.pool or "play"
        local cap = sizes and sizes[pool] or math.huge

        out[pool] = out[pool] or {}
        used[pool] = used[pool] or 0

        if used[pool] >= cap then return false end

        used[pool] = used[pool] + 1
        e.mode = mode
        out[pool][#out[pool] + 1] = e

        return true
    end

    for _, e in ipairs(first) do add(e, "play") end
    for _, e in ipairs(stood) do add(e, "near") end

    local full, lite = 0, 0

    for _, e in ipairs(watched) do
        if full < W.full then
            if add(e, "play") then full = full + 1 end
        elseif lite < W.lite then
            if add(e, "lite") then lite = lite + 1 end
        end
    end

    return out
end
