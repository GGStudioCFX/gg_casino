casino = casino or {}

casino.machines = casino.machines or {}

local MS = casino.machines
local P = casino.places

local failedAt = {}

function MS.fail(name, err)
    local now = GetGameTimer()

    if failedAt[name] and now - failedAt[name] < 60000 then return end

    failedAt[name] = now
    gg.print.error(("%s: %s"):format(tostring(name), tostring(err)))
end

MS.PULL_LEAD = 1250
MS.PULL_DOWN = 500

MS.BUTTONS = {
    help    = { model = "gg_cas_btn_help",    at = vector3(-0.185, -0.2652, 0.935) },
    cashout = { model = "gg_cas_btn_cashout", at = vector3(-0.1185, -0.2652, 0.935) },
    betdown = { model = "gg_cas_btn_betdown", at = vector3(-0.020, -0.2652, 0.935) },
    betup   = { model = "gg_cas_btn_betup",   at = vector3(0.040, -0.2652, 0.935) },
    max     = { model = "gg_cas_btn_max",     at = vector3(0.122, -0.2652, 0.935) },
    spin    = { model = "gg_cas_btn_spin",    at = vector3(0.2231, -0.2652, 0.935) },
    auto    = { model = "gg_cas_btn_auto",    at = vector3(0.2231, -0.334, 0.9354), cap = 0.0098 },
}

MS.DECK_BUTTONS = { cashout = true, help = true, auto = true }

MS.DECK_TILT = 8.0
MS.PRESS = 0.004

MS.PLAY_SLOTS = 12
MS.ATLAS = { 768, 1536 }
MS.SIGN_ATLAS = { 1024, 512 }
MS.TXD = "gg_cas_dui"

MS.CABINETS = {
    crest = {
        panel = "gg_cas_scr_crest_",
        h     = 1344,
        view  = { eye = vector3(0.0, -0.86, 1.30), look = vector3(0.0, 0.05, 1.42), fov = 56.0 },
        top   = { eye = vector3(0.0, -1.55, 1.55), look = vector3(0.0, 0.10, 1.90), fov = 52.0 },
    },
    vault = {
        body  = "gg_cas_vault",
        panel = "gg_cas_scr_vault_",
        h     = 1280,
        view  = { eye = vector3(0.0, -0.86, 1.30), look = vector3(0.0, 0.0, 1.44), fov = 56.0 },
        top   = { eye = vector3(0.0, -1.70, 1.62), look = vector3(0.0, 0.0, 2.20), fov = 50.0 },
    },
    drop = {
        body  = "gg_cas_drop",
        panel = "gg_cas_scr_drop_",
        h     = 1152,
        view  = { eye = vector3(0.0, -0.92, 1.38), look = vector3(0.0, -0.07, 1.42), fov = 56.0 },
        top   = { eye = vector3(0.0, -1.60, 1.75), look = vector3(0.0, -0.06, 2.52), fov = 54.0 },
    },
    f7 = {
        body  = "gg_cas_f7",
        panel = "gg_cas_scr_f7_",
        h     = 256,
        noAuto = true,
        view  = { eye = vector3(0.0, -0.84, 1.28), look = vector3(0.0, 0.02, 1.26), fov = 54.0 },
        top   = { eye = vector3(0.0, -1.20, 1.40), look = vector3(0.0, 0.05, 1.45), fov = 52.0 },
    },
    s3k = {
        body  = "gg_cas_s3k_fuego",
        panel = "gg_cas_scr_s3k_",
        h     = 480,
        noAuto = true,
        view  = { eye = vector3(0.0, -0.86, 1.32), look = vector3(0.0, 0.0, 1.42), fov = 56.0 },
        top   = { eye = vector3(0.0, -1.50, 1.55), look = vector3(0.0, 0.0, 1.70), fov = 52.0 },
    },
    fall = {
        body   = "gg_cas_fall",
        panel  = "gg_cas_scr_fall_",
        h      = 768,
        stream = true,
        view   = { eye = vector3(0.0, -0.86, 1.32), look = vector3(0.0, 0.02, 1.45), fov = 56.0 },
        top    = { eye = vector3(0.0, -1.40, 1.60), look = vector3(0.0, 0.02, 2.00), fov = 52.0 },
    },
    hz = {
        body  = "gg_cas_hz_titan",
        panel = "gg_cas_scr_hz_",
        h     = 1344,
        view  = { eye = vector3(0.0, -0.86, 1.30), look = vector3(0.0, 0.0, 1.45), fov = 56.0 },
        top   = { eye = vector3(0.0, -1.70, 1.62), look = vector3(0.0, 0.0, 2.25), fov = 54.0 },
    },
}

MS.GAMES = {
    ember_crown = { cabinet = "crest", body = "gg_cas_crest_ember", colour = { 255, 120, 30 },  sounds = "ds" },
    prism_falls = { cabinet = "crest", body = "gg_cas_crest_prism", colour = { 120, 200, 255 }, sounds = "td" },
    vault_row   = { cabinet = "vault", body = "gg_cas_vault",       colour = { 255, 40, 40 },   sounds = "hz" },
    drop_zone   = { cabinet = "drop",  body = "gg_cas_drop",        colour = { 120, 60, 255 },  sounds = "rsr" },
    furnace7    = { cabinet = "f7",    body = "gg_cas_f7",          colour = { 255, 70, 20 } },
    fuego7s     = { cabinet = "s3k",   body = "gg_cas_s3k_fuego",   colour = { 255, 60, 20 } },
    ice_carat   = { cabinet = "s3k",   body = "gg_cas_s3k_ice",     colour = { 90, 190, 255 } },
    titan_isle  = { cabinet = "hz",    body = "gg_cas_hz_titan",    colour = { 255, 110, 30 },  sounds = "hz" },
    solar_scarab = { cabinet = "hz",   body = "gg_cas_hz_scarab",   colour = { 255, 185, 40 },  sounds = "hz" },
    neon_overdrive = { cabinet = "hz", body = "gg_cas_hz_neon",     colour = { 255, 40, 200 },  sounds = "hz" },
    leviathan_deep = { cabinet = "hz", body = "gg_cas_hz_leviathan", colour = { 40, 200, 255 }, sounds = "hz" },
    aurora_howl = { cabinet = "hz",    body = "gg_cas_hz_aurora",   colour = { 80, 255, 190 },  sounds = "hz" },
    event_horizon = { cabinet = "hz",  body = "gg_cas_hz_horizon",  colour = { 150, 90, 255 },  sounds = "hz" },
    starfall    = { cabinet = "fall",  body = "gg_cas_fall",        colour = { 150, 175, 255 }, sounds = "rsr" },
}

MS.ORDER = { "ember_crown", "prism_falls", "vault_row", "drop_zone", "furnace7", "fuego7s", "ice_carat", "titan_isle", "solar_scarab", "neon_overdrive", "leviathan_deep", "aurora_howl", "event_horizon", "starfall" }

function MS.cabinetOf(game)
    local def = MS.GAMES[game]

    return def and MS.CABINETS[def.cabinet] or nil
end

function MS.panelModel(game, slot)
    local cabinet = MS.cabinetOf(game)

    if not cabinet then return nil end
    if slot then return ("%sp%02d"):format(cabinet.panel, slot) end

    return cabinet.panel .. game
end

function MS.seatOffset(game, seat)
    local cabinet = MS.cabinetOf(game)

    return cabinet and cabinet.seats and cabinet.seats[seat or 1] or 0.0
end

function MS.soundsOf(game, npc)
    local def = MS.GAMES[game]
    local own = def and def.sounds

    if own then return ("dlc_vw_casino_slot_machine_%s_%s_sounds"):format(own, npc and "npc" or "player") end

    return npc and "dlc_vw_casino_slot_machine_npc_sounds" or "dlc_vw_casino_slot_machine_player_sounds"
end

function MS.tierOf(times, jackpot)
    if jackpot then return "jackpot" end
    if times >= 100 then return "epic" end
    if times >= 25 then return "mega" end
    if times >= 10 then return "big" end
    if times >= 5 then return "nice" end
    if times >= 1 then return "small" end

    return nil
end

for _, game in ipairs(MS.ORDER) do
    local def = MS.GAMES[game]
    local cabinet = MS.CABINETS[def.cabinet]

    P.KINDS[game] = {
        game    = game,
        model   = def.body,
        seats   = cabinet.seats and #cabinet.seats or 1,
        machine = true,
        front   = cabinet.seats and 2.4 or 1.6,
    }
end

function MS.isMachine(kind)
    return MS.GAMES[kind] ~= nil
end

MS.ROUND_BAG = "ggCasinoRound"

function MS.roundGrow(kept, value)
    if type(kept) ~= "table" or type(value) ~= "table" or kept.rid ~= value.rid or type(kept.round) ~= "table" then return nil end

    local list = type(kept.released) == "table" and kept.released or {}
    local from = math.max(0, math.floor(tonumber(value.from) or 0))

    kept.released = list

    for index = #list + 1, from do list[index] = false end

    for index, entry in ipairs(type(value.released) == "table" and value.released or {}) do list[from + index] = entry end

    return kept
end

function MS.bagSteps(had, value, offset)
    local steps = {}

    if type(value) ~= "table" or value.rid == nil then return steps, had end

    if type(value.round) ~= "table" then
        if value.void and had and had.rid == value.rid and not had.void then
            had.void = true
            steps[1] = { t = "void" }
        elseif value.skip and had and had.rid == value.rid and not had.skip then
            had.skip = true
            steps[1] = { t = "skip" }
        end

        return steps, had
    end

    local fresh = not had or had.rid ~= value.rid

    if fresh then
        offset = math.max(0, math.floor(tonumber(offset) or 0))
        had = { rid = value.rid, released = 0, skip = false }
        steps[1] = { t = "play", offset = offset }
    end

    local released = type(value.released) == "table" and value.released or {}

    for index = had.released + 1, #released do
        local gone = released[index]

        if type(gone) == "table" and (not fresh or (tonumber(gone.at) or 0) + (tonumber(gone.land) or 0) >= offset) then
            local step = {}

            for key, value in pairs(gone) do step[key] = value end

            step.t = "release"
            steps[#steps + 1] = step
        end
    end

    had.released = math.max(had.released, #released)

    return steps, had
end
