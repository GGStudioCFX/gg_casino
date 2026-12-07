casino = casino or {}

casino.machines = casino.machines or {}

local MS = casino.machines

local vec = vector3 or function(x, y, z) return { x = x, y = y, z = z } end

MS.PIECE_TOPS = { halo = 2.495, twin = 2.30, pillar = 2.72, grand = 2.97 }

MS.PIECE_KICK_MS = 420
MS.PIECE_KEEP = 2.0

MS.PIECES = {
    dead_draw = {
        family = "grand", at = vec(-0.06, 0.03, 2.97), mover = vec(-0.285, 0.028, 0.068),
        motion = "duel", dist = 0.32, rungs = 8, climb = 700, kick = 0.006,
        base = "gg_cas_dd_base", moving = "gg_cas_dd_badge", stream = "dead_draw",
        parts = {
            { key = "lamps", model = "gg_cas_dd_lamps", at = vec(-0.33, 0.0335, 0.088) },
            { key = "deputy", model = "gg_cas_dd_deputy_arm", at = vec(-0.227, -0.0294, 0.27), aim = -90.0, sky = -60.0 },
            { key = "outlaw", model = "gg_cas_dd_outlaw", at = vec(0.143, -0.06, 0.022), tip = 58.0 },
            { key = "outlawArm", model = "gg_cas_dd_outlaw_arm", at = vec(0.004, -0.0294, 0.248), aim = 90.0 },
        },
        muzzle = vec(0.0, 0.0, -0.152),
    },
}

for _, def in pairs(MS.PIECES) do
    def.part = {}

    for _, part in ipairs(def.parts or {}) do def.part[part.key] = part end
end

local function clamp(v)
    return math.max(0.0, math.min(1.0, v))
end

function MS.pieceMount(def, family)
    local top = MS.PIECE_TOPS[family] or MS.PIECE_TOPS[def.family]

    return vec(def.at.x, def.at.y, def.at.z + top - MS.PIECE_TOPS[def.family])
end

function MS.piecePose(rec, now)
    local move = rec.move

    if not move then return rec.pose, false end

    local u = (now - move.start) / move.ms

    if u >= 1.0 then
        rec.pose, rec.move = move.to, nil

        return rec.pose, false
    end

    u = clamp(u)

    return move.from + (move.to - move.from) * (1.0 - (1.0 - u) ^ 2.6), true
end

function MS.pieceShake(start, now)
    local u = (now - start) / MS.PIECE_KICK_MS

    if u >= 1.0 then return 0.0, false end
    if u < 0.0 then return 0.0, true end

    return math.sin(u * math.pi * 6.0) * (1.0 - u) ^ 2, true
end

MS.PIECE_DUEL = { draw = 260, shot = 560, up = 1500, ms = 2500 }
MS.PIECE_SKY_X = 5
MS.PIECE_LAST_UP = 3600

local function outCubic(u) return 1.0 - (1.0 - u) ^ 3 end
local function inOutCubic(u) return u < 0.5 and 4.0 * u ^ 3 or 1.0 - (-2.0 * u + 2.0) ^ 3 / 2.0 end

function MS.pieceDuel(kind, t)
    if not kind or not t or t < 0.0 then return 0.0, 0.0, 0.0, 0.0, 0.0, kind ~= nil and t ~= nil end

    local D = MS.PIECE_DUEL
    local function flash(at) return (t >= at and t < at + 140) and 1.0 - (t - at) / 140 or 0.0 end

    if kind == "duel" then
        if t >= D.ms then return 0.0, 0.0, 0.0, 0.0, 0.0, false end

        local dep = clamp((t - D.draw) / (D.shot - D.draw - 30))
        local fall, rise = clamp((t - D.shot) / 360), clamp((t - D.up - 120) / 480)

        if t > D.up then dep = 1.0 - clamp((t - D.up) / 420) end

        return dep, 0.0, clamp((t - D.draw - 80) / 460) * 0.75 * (1.0 - fall), outCubic(fall) * (1.0 - inOutCubic(rise)), flash(D.shot), true
    elseif kind == "sky" then
        if t >= 1500 then return 0.0, 0.0, 0.0, 0.0, 0.0, false end

        return t < 260 and t / 260 or t > 1050 and 1.0 - clamp((t - 1050) / 400) or 1.0, 1.0, 0.0, 0.0, flash(300), true
    elseif kind == "last" then
        local up = inOutCubic(clamp((t - MS.PIECE_LAST_UP) / 700))

        if t >= MS.PIECE_LAST_UP + 700 then return 0.0, 0.0, 0.0, 0.0, 0.0, false end

        return t < 200 and t / 200 or 1.0 - clamp((t - 1300) / 400), 0.0, 0.0, outCubic(clamp((t - 240) / 380)) * (1.0 - up), flash(240), true
    end

    return 0.0, 0.0, 0.0, 0.0, 0.0, false
end

function MS.pieceNear(list, budget, near, far)
    local ranked, keep = {}, {}

    for _, entry in ipairs(list) do
        if entry.d <= (entry.alive and far or near) then
            ranked[#ranked + 1] = { key = entry.key, rank = entry.alive and entry.d - MS.PIECE_KEEP or entry.d }
        end
    end

    table.sort(ranked, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end

        return a.key < b.key
    end)

    for i = 1, math.min(budget, #ranked) do keep[ranked[i].key] = true end

    return keep
end
