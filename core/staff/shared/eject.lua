casino = casino or {}

casino.eject = casino.eject or {}

local EJ = casino.eject

EJ.SCENE = {
    dict = "mini@strip_club@throwout_d@",
    victim = "throwout_d_victim",
    bouncers = { "throwout_d_bouncer_a", "throwout_d_bouncer_b" },
    cam = "throwout_d_cam",
}

EJ.HOW = "throw"
EJ.SHOVED = { dict = "reaction@shove", clip = "shoved_front", back = 1.43 }

EJ.CAM = "porch"
EJ.CAM_BACK = 4.6
EJ.CAM_SIDE = 1.8
EJ.CAM_UP = 1.5

EJ.RUN = 2.6
EJ.TO = 1.0
EJ.SAMPLES = 40
EJ.MAX_MS = 9000
EJ.FADE_MS = 400
EJ.AGAIN_MS = 8000
EJ.WATCH_MS = 250
EJ.NEAR_LAST = 25.0
EJ.LAND_OUT = 1.0
EJ.EDGE_OUT = 2.0
EJ.SUITE_OUT = 2.0
EJ.ROOT = 1.0

function EJ.watch()
    return { armed = {}, last = {}, at = nil }
end

function EJ.step(state, zones, p, now, free)
    local BD = casino.bounds
    local hit = nil

    for _, zone in ipairs(zones) do
        local key = zone.key

        if BD.contains(zone, p) then
            if state.armed[key] ~= false and not hit then hit = zone end
        else
            state.armed[key] = true

            if BD.near(zone, p, EJ.NEAR_LAST) then state.last[key] = { x = p.x, y = p.y, z = p.z } end
        end
    end

    if not hit or not free then return nil end
    if state.at and now - state.at < EJ.AGAIN_MS then return nil end

    return hit
end

function EJ.thrown(state, zone, now)
    state.armed[zone.key] = false
    state.at = now
end

function EJ.landing(zone, p, last)
    local BD = casino.bounds

    if zone.porch then return zone.porch end

    if last then
        local dx, dy = last.x - p.x, last.y - p.y
        local d = math.sqrt(dx * dx + dy * dy)

        if d > 0.05 then
            local h = BD.headingOf(dx, dy)
            local x, y = last.x + dx / d * EJ.LAND_OUT, last.y + dy / d * EJ.LAND_OUT

            if not BD.contains(zone, { x = x, y = y, z = last.z }) then return { x = x, y = y, z = last.z - 1.0, h = h } end

            return { x = last.x, y = last.y, z = last.z - 1.0, h = h }
        end
    end

    return BD.edgeOut(zone, p, EJ.EDGE_OUT)
end

local function turned(x, y, h)
    local r = math.rad(h)
    local c, s = math.cos(r), math.sin(r)

    return x * c - y * s, x * s + y * c
end

function EJ.solve(path, land, to, from, run)
    to = math.max(0.05, math.min(1.0, tonumber(to) or EJ.TO))
    run = tonumber(run) or EJ.RUN

    local function at(phase)
        local a, b = path[1], path[#path]

        for i = 1, #path - 1 do
            if path[i].phase <= phase and path[i + 1].phase >= phase then a, b = path[i], path[i + 1] break end
        end

        local span = b.phase - a.phase
        local t = span > 0 and (phase - a.phase) / span or 0.0

        return { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t }
    end

    local stop = at(to)

    if not tonumber(from) then
        from = 0.0

        local walked, prev = 0.0, stop

        for i = #path, 1, -1 do
            local q = path[i]

            if q.phase < to then
                walked = walked + math.sqrt((q.x - prev.x) ^ 2 + (q.y - prev.y) ^ 2)
                prev = q

                if walked >= run then from = q.phase break end
            end
        end
    end

    from = math.max(0.0, math.min(to - 0.01, tonumber(from)))

    local start = at(from)
    local dx, dy = stop.x - start.x, stop.y - start.y
    local turn = land.h

    if dx * dx + dy * dy > 0.04 then turn = land.h - casino.bounds.headingOf(dx, dy) end

    turn = turn % 360.0

    local ox, oy = turned(stop.x, stop.y, turn)

    return { x = land.x - ox, y = land.y - oy, z = land.z + EJ.ROOT - stop.z, h = turn, from = from, to = to }
end
