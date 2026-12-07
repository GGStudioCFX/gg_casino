casino = casino or {}

casino.machines = casino.machines or {}

local MS = casino.machines
local P = casino.places

local vec = vector3 or function(x, y, z) return { x = x, y = y, z = z } end

MS.VEGAS_ATLAS = { 768, 2048 }
MS.VEGAS_TXD = "gg_cas_vdui"
MS.ATTRACT_SLOTS = 6
MS.BANK_SLOTS = 4
MS.BANK_ATLAS = { 1024, 512 }

MS.PLAY_RANGE = 25.0
MS.ATTRACT_RANGE = 24.0

MS.FAMILIES = {
    halo = {
        pitch  = 0.80,
        back   = 0.32,
        candle = vec(0.0, -0.006, 2.504),
        topper = vec(0.0, -0.030, 2.290),
        view   = { eye = vec(0.0, -1.15, 1.40), look = vec(0.0, -0.08, 1.42), fov = 64.0 },
        top    = { eye = vec(0.0, -1.35, 1.85), look = vec(0.0, -0.03, 2.29), fov = 46.0 },
        spacer = "gg_cas_bank_spacer",
    },
    twin = {
        pitch  = 0.80,
        back   = 0.235,
        candle = vec(0.0, 0.050, 2.310),
        topper = vec(0.0, -0.020, 2.120),
        view   = { eye = vec(0.0, -1.00, 1.42), look = vec(0.0, -0.08, 1.22), fov = 58.0 },
        top    = { eye = vec(0.0, -1.30, 1.80), look = vec(0.0, -0.02, 2.12), fov = 44.0 },
        spacer = "gg_cas_bank_spacer",
    },
    pillar = {
        pitch  = 1.04,
        back   = 0.21,
        candle = vec(0.0, 0.040, 2.740),
        topper = vec(0.0, -0.0445, 2.440),
        view   = { eye = vec(0.0, -1.20, 1.45), look = vec(0.0, -0.07, 1.50), fov = 64.0 },
        top    = { eye = vec(0.0, -1.40, 1.95), look = vec(0.0, -0.0445, 2.44), fov = 46.0 },
        spacer = "gg_cas_bank_spacer",
    },
    grand = {
        pitch   = 1.15,
        back    = 0.305,
        candle  = vec(0.400, 0.040, 2.980),
        topper  = vec(0.0, -0.020, 2.800),
        view    = { eye = vec(0.0, -1.45, 1.55), look = vec(0.0, -0.05, 1.62), fov = 66.0 },
        top     = { eye = vec(0.0, -1.50, 2.80), look = vec(0.0, -0.02, 2.78), fov = 42.0 },
        spacer  = "gg_cas_bank_spacer_xl",
    },
}

local SPIN_X = { grand = 0.244 }

for _, family in ipairs({ "halo", "twin", "pillar", "grand" }) do
    local x = SPIN_X[family] or 0.2231

    MS.FAMILIES[family].buttons = {
        spin = { model = "gg_cas_btn_spin_xl", at = vec(x, -0.2652, 0.935) },
        auto = { model = "gg_cas_btn_auto", at = vec(x, -0.341, 0.9318), cap = 0.0098 },
    }
end

MS.FAMILY_ORDER = { "halo", "twin", "pillar", "grand" }

for _, family in ipairs(MS.FAMILY_ORDER) do
    local fam = MS.FAMILIES[family]

    MS.CABINETS[family] = MS.CABINETS[family] or {
        panel = ("gg_cas_v%s_"):format(family),
        h     = family == "twin" and 512 or 1360,
        view  = fam.view,
        top   = fam.top,
        vegas = true,
    }
end
MS.TRIMS = { "onyx", "ember", "royal", "rose", "neon", "jade" }

MS.TRIM_HEX = { onyx = "#0e0f12", ember = "#e8622a", royal = "#3e5bd8", rose = "#e0567e", neon = "#b44dff", jade = "#2fbf8f" }
MS.STOOLS = { "tuft_red", "tuft_black", "chrome_black", "chrome_white", "velvet_gold", "velvet_purple" }

MS.TRIM = "onyx"
MS.STOOL = "chrome_black"
MS.TOPPERS = { "title", "meters", "both" }

MS.DECK_VIEW = { eye = vec(0.0, -0.80, 1.24), look = vec(0.02, -0.30, 0.90), fov = 50.0 }
MS.STOOL_AT = vec(0.002, -0.752, 0.0)

MS.LOOKS = {
    ember_crown   = { family = "grand",  trim = "ember", stool = "tuft_red",      topper = "both" },
    prism_falls   = { family = "grand",  trim = "rose",  stool = "chrome_white",  topper = "title" },
    chiliad_storm = { family = "grand",  trim = "royal", stool = "velvet_purple", topper = "title" },
    pier_pressure = { family = "grand",  trim = "onyx",  stool = "chrome_black",  topper = "title" },
    jade_lantern  = { family = "grand",  trim = "jade",  stool = "velvet_gold",   topper = "meters" },
    video_poker   = { family = "twin",   trim = "royal", stool = "tuft_black",    topper = "title" },
    vinewood_sevens = { family = "twin",   trim = "ember", stool = "tuft_red",      topper = "both" },
    multi_poker     = { family = "halo",   trim = "onyx",  stool = "chrome_black",  topper = "title" },
    video_keno      = { family = "pillar", trim = "neon",  stool = "velvet_purple", topper = "both" },
    dead_draw       = { family = "grand",  trim = "onyx",  stool = "tuft_red",      topper = "title" },
    titan_isle      = { family = "grand",  trim = "ember", stool = "tuft_red",      topper = "both" },
    solar_scarab    = { family = "grand",  trim = "royal", stool = "velvet_gold",   topper = "both" },
    neon_overdrive  = { family = "grand",  trim = "neon",  stool = "chrome_black",  topper = "both" },
    leviathan_deep  = { family = "grand",  trim = "onyx",  stool = "chrome_white",  topper = "both" },
    aurora_howl     = { family = "grand",  trim = "jade",  stool = "tuft_black",    topper = "both" },
    event_horizon   = { family = "grand",  trim = "neon",  stool = "velvet_purple", topper = "both" },
    hop_city        = { family = "grand",  trim = "ember",  stool = "tuft_red",      topper = "both",  only = true },
    penthouse_express  = { family = "grand",  trim = "royal",  stool = "velvet_gold",   topper = "both",  only = true },
    vespucci_fireworks  = { family = "grand",  trim = "neon",  stool = "chrome_white",  topper = "title",  only = true },
    la_mesa_murals  = { family = "grand",  trim = "rose",  stool = "chrome_black",  topper = "both",  only = true },
    four_corners    = { family = "grand",  trim = "onyx",  stool = "velvet_purple",  topper = "both",  only = true },
    blaine_legends  = { family = "grand",  trim = "jade",  stool = "tuft_black",    topper = "both",  only = true },
    mirror_park     = { family = "grand",  trim = "rose",  stool = "chrome_white",  topper = "title",  only = true },
    twelve_moons    = { family = "grand",  trim = "jade",  stool = "velvet_gold",   topper = "both",  only = true },
    hot_plate       = { family = "grand",  trim = "ember",  stool = "tuft_red",      topper = "both",  only = true },
    dock_stack      = { family = "grand",  trim = "onyx",  stool = "chrome_black",  topper = "both",  only = true },
    rockford_flip   = { family = "grand",  trim = "royal",  stool = "tuft_black",    topper = "both",  only = true },
    chumash_swell   = { family = "grand",  trim = "jade",  stool = "chrome_white",  topper = "both",  only = true },
    sandy_saucers   = { family = "grand",  trim = "neon",  stool = "velvet_purple",  topper = "both",  only = true },
}

local function listed(list, value)
    for _, entry in ipairs(list) do
        if entry == value then return true end
    end

    return false
end

function MS.isVegas(family)
    return MS.FAMILIES[family] ~= nil
end

function MS.trimHex(value)
    if type(value) ~= "string" then return nil end
    if MS.TRIM_HEX[value] then return MS.TRIM_HEX[value] end

    local digits = value:match("^#?(%x%x%x%x%x%x)$")

    return digits and ("#" .. digits:lower()) or nil
end

function MS.trimOf(value)
    local hex = MS.trimHex(value)

    if not hex then return nil end

    for _, id in ipairs(MS.TRIMS) do
        if MS.TRIM_HEX[id] == hex then return id end
    end

    return hex
end

function MS.nearestTrim(value)
    if type(value) == "string" and MS.TRIM_HEX[value] then return value end

    local hex = MS.trimHex(value)

    if not hex then return MS.TRIM end

    local r, g, b = tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
    local best, bestId = math.huge, MS.TRIM

    for _, id in ipairs(MS.TRIMS) do
        local p = MS.TRIM_HEX[id]
        local pr, pg, pb = tonumber(p:sub(2, 3), 16), tonumber(p:sub(4, 5), 16), tonumber(p:sub(6, 7), 16)
        local d = 2 * (r - pr) ^ 2 + 4 * (g - pg) ^ 2 + 3 * (b - pb) ^ 2

        if d < best then best, bestId = d, id end
    end

    return bestId
end

function MS.lookOf(game, data, model)
    local base = MS.LOOKS[game]
    local def = MS.GAMES[game]

    data = type(data) == "table" and data or {}

    if not base then return { family = def and def.cabinet or "crest", vegas = false } end

    local family = data.family
    local crest = def and def.cabinet == "crest"

    if family == nil and crest and model and model == def.body then family = "crest" end
    if base.only or not (MS.isVegas(family) or (family == "crest" and crest)) then family = base.family end

    local trim = MS.trimOf(data.trim) or MS.TRIM
    local custom = MS.TRIM_HEX[trim] == nil

    return {
        family = family,
        trim   = trim,
        color  = MS.trimHex(trim),
        preset = custom and MS.nearestTrim(trim) or trim,
        custom = custom or nil,
        stool  = listed(MS.STOOLS, data.stool) and data.stool or MS.STOOL,
        topper = listed(MS.TOPPERS, data.topper) and data.topper or base.topper,
        vegas  = MS.isVegas(family),
    }
end

function MS.bodiesOf(look)
    local preset = look.preset or MS.nearestTrim(look.trim)

    return { ("gg_cas_v%s_%s"):format(look.family, preset) }
end

function MS.stoolModel(stool)
    return "gg_cas_stool_" .. stool
end

function MS.vegasPanel(family, slot)
    return ("gg_cas_v%s_%s"):format(family, slot)
end

function MS.vegasIdle(family, game)
    return ("gg_cas_v%s_i_%s"):format(family, game)
end

local NEW = {
    { id = "chiliad_storm", colour = { 150, 110, 255 }, sounds = "td" },
    { id = "pier_pressure", colour = { 40, 200, 255 },  sounds = "fs" },
    { id = "jade_lantern",  colour = { 255, 70, 90 },   sounds = "ds" },
    { id = "video_poker",   colour = { 70, 140, 255 },  sounds = "ak" },
    { id = "vinewood_sevens", colour = { 255, 60, 60 }, sounds = "rsr" },
    { id = "multi_poker",     colour = { 255, 190, 60 }, sounds = "kd" },
    { id = "video_keno",      colour = { 90, 220, 255 }, sounds = "hz" },
    { id = "dead_draw",       colour = { 235, 160, 60 },  sounds = "td" },
    { id = "hop_city",           colour = { 255, 80, 180 }, sounds = "ir" },
    { id = "penthouse_express",  colour = { 230, 180, 90 }, sounds = "ak" },
    { id = "vespucci_fireworks",  colour = { 255, 200, 80 }, sounds = "fs" },
    { id = "la_mesa_murals",     colour = { 255, 90, 60 }, sounds = "fs" },
    { id = "four_corners",       colour = { 90, 200, 255 }, sounds = "hz" },
    { id = "blaine_legends",     colour = { 120, 220, 140 }, sounds = "ds" },
    { id = "mirror_park",        colour = { 200, 140, 255 }, sounds = "fs" },
    { id = "twelve_moons",       colour = { 255, 120, 90 }, sounds = "ds" },
    { id = "hot_plate",          colour = { 255, 90, 40 }, sounds = "rsr" },
    { id = "dock_stack",         colour = { 255, 170, 40 }, sounds = "td" },
    { id = "rockford_flip",      colour = { 90, 220, 200 }, sounds = "ak" },
    { id = "chumash_swell",      colour = { 80, 220, 255 }, sounds = "hz" },
    { id = "sandy_saucers",      colour = { 120, 255, 120 }, sounds = "rsr" },
}

for _, game in ipairs(NEW) do
    if not MS.GAMES[game.id] then
        MS.GAMES[game.id] = { cabinet = MS.LOOKS[game.id].family, colour = game.colour, sounds = game.sounds }
        MS.ORDER[#MS.ORDER + 1] = game.id
    end
end

for game, look in pairs(MS.LOOKS) do
    local kind = P.KINDS[game] or { game = game, seats = 1, machine = true, front = 1.6 }
    local models = {}

    for _, family in ipairs(MS.FAMILY_ORDER) do
        for _, trim in ipairs(MS.TRIMS) do models[#models + 1] = ("gg_cas_v%s_%s"):format(family, trim) end
    end

    local default = ("gg_cas_v%s_%s"):format(look.family, MS.TRIM)

    for i, model in ipairs(models) do
        if model == default then table.remove(models, i) break end
    end

    table.insert(models, 1, default)

    if MS.GAMES[game].body then models[#models + 1] = MS.GAMES[game].body end

    kind.model, kind.models = default, models
    P.KINDS[game] = kind
end

P.KINDS.bank_pod = {
    model  = "gg_cas_bank_pod_halo",
    models = {},
    front  = 3.0,
}

for _, family in ipairs(MS.FAMILY_ORDER) do P.KINDS.bank_pod.models[#P.KINDS.bank_pod.models + 1] = "gg_cas_bank_pod_" .. family end

MS.PODS = MS.PODS or {}

for _, pod in pairs(MS.PODS) do P.KINDS.bank_pod.models[#P.KINDS.bank_pod.models + 1] = pod.model end

P.hooks = P.hooks or {}
P.hooks.bank_pod = P.hooks.bank_pod or {}
P.hooks.bank_pod.public = function(place)
    local data = place.data or {}

    return { bank = tonumber(data.bank), game = data.game, family = data.family }
end

MS.PANELS = {
    deck  = { x = 0.052, y = -0.262, z = 0.93595, w = 0.260, d = 0.100, pw = 624, ph = 240 },
    strip = { x = 0.0486, y = -0.2657, z = 0.93856, w = 0.210, d = 0.04375, pw = 384, ph = 80 },
}

MS.KEYS = {
    deck = {
        { "cashout", 8, 72, 112, 76 }, { "help", 128, 72, 88, 76 }, { "auto", 224, 72, 88, 76 },
        { "turbo", 320, 72, 88, 76 }, { "denom", 512, 72, 104, 76 },
    },
    strip = { { "cashout", 0, 0, 128, 80 }, { "help", 128, 0, 128, 80 }, { "auto", 256, 0, 128, 80 } },
}

for k = 0, 4 do
    MS.KEYS.deck[#MS.KEYS.deck + 1] = { "bet" .. (k + 1), 8 + 122 * k, 156, 114, 76 }
end

function MS.panelPixel(layout, x, y, z)
    local panel = MS.PANELS[layout]
    local tilt = math.rad(MS.DECK_TILT or 8.0)
    local u = (x - panel.x) / panel.w + 0.5
    local s = (y - panel.y) * math.cos(tilt) + (z - panel.z) * math.sin(tilt)
    local v = 0.5 - s / panel.d

    if u < 0 or u > 1 or v < 0 or v > 1 then return nil end

    return u * panel.pw, v * panel.ph
end

function MS.keyAt(layout, px, py)
    for _, key in ipairs(MS.KEYS[layout] or {}) do
        if px >= key[2] and px < key[2] + key[4] and py >= key[3] and py < key[3] + key[5] then return key[1] end
    end

    return nil
end

MS.SCREENS = {
    halo   = { arc = true, w = 0.61, r = 2.6, cy = -2.6068, cz = 1.82154, from = math.rad(-18.4197), len = 1.08, h = 1360 },
    grand  = { arc = true, w = 0.93, r = 3.2, cy = -3.22839, cz = 1.8, from = math.rad(-14.47751), len = 1.65, h = 1360 },
    twin   = { tl = { -0.3, -0.01319, 1.39588 }, tr = { 0.3, -0.01319, 1.39588 }, bl = { -0.3, -0.15, 1.02 }, h = 512 },
    pillar = { tl = { -0.34, -0.04559, 2.21705 }, tr = { 0.34, -0.04559, 2.21705 }, bl = { -0.34, -0.13, 1.01 }, h = 1360 },
    fall   = { tl = { -0.38, 0.040, 1.830 }, tr = { 0.38, 0.040, 1.830 }, bl = { -0.38, 0.040, 1.070 }, h = 768 },
}

MS.BET_BAR = { halo = 88, twin = 64, pillar = 88, grand = 88 }

function MS.screenHit(family, ox, oy, oz, dx, dy, dz)
    local sc = MS.SCREENS[family]

    if not sc then return nil end

    local hx, hy, hz

    if sc.arc then
        local py, pz = oy - sc.cy, oz - sc.cz
        local a = dy * dy + dz * dz
        local b = 2 * (py * dy + pz * dz)
        local c = py * py + pz * pz - sc.r * sc.r
        local disc = b * b - 4 * a * c

        if a < 1e-9 or disc < 0 then return nil end

        local t = (-b + math.sqrt(disc)) / (2 * a)

        if t <= 0 then return nil end

        hx, hy, hz = ox + dx * t, oy + dy * t, oz + dz * t

        local theta = math.atan(hz - sc.cz, hy - sc.cy)
        local s = (theta - sc.from) * sc.r
        local u = (hx + sc.w / 2) / sc.w
        local v = 1 - s / sc.len

        if u < 0 or u > 1 or v < 0 or v > 1 then return nil end

        return u * 768, v * sc.h
    end

    local tl, tr, bl = sc.tl, sc.tr, sc.bl
    local ax, ay, az = tr[1] - tl[1], tr[2] - tl[2], tr[3] - tl[3]
    local bx, by, bz = bl[1] - tl[1], bl[2] - tl[2], bl[3] - tl[3]
    local nx, ny, nz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
    local d = dx * nx + dy * ny + dz * nz

    if math.abs(d) < 1e-9 then return nil end

    local t = ((tl[1] - ox) * nx + (tl[2] - oy) * ny + (tl[3] - oz) * nz) / d

    if t <= 0 then return nil end

    hx, hy, hz = ox + dx * t - tl[1], oy + dy * t - tl[2], oz + dz * t - tl[3]

    local u = (hx * ax + hy * ay + hz * az) / (ax * ax + ay * ay + az * az)
    local v = (hx * bx + hy * by + hz * bz) / (bx * bx + by * by + bz * bz)

    if u < 0 or u > 1 or v < 0 or v > 1 then return nil end

    return u * 768, v * sc.h
end

function MS.screenPoint(family, px, py, game)
    local sc = MS.SCREENS[family]

    if not sc then return nil end

    local bar = game and MS.BET_BAR[family]

    if bar then
        local k = (sc.h - bar) / sc.h

        px, py = px * k + math.floor(768 * (1 - k) / 2 + 0.5), py * k
    end

    local u, v = px / 768, py / sc.h

    if sc.arc then
        local theta = sc.from + (1 - v) * sc.len / sc.r

        return vec(sc.w * (u - 0.5), sc.cy + sc.r * math.cos(theta), sc.cz + sc.r * math.sin(theta))
    end

    local tl, tr, bl = sc.tl, sc.tr, sc.bl

    return vec(
        tl[1] + (tr[1] - tl[1]) * u + (bl[1] - tl[1]) * v,
        tl[2] + (tr[2] - tl[2]) * u + (bl[2] - tl[2]) * v,
        tl[3] + (tr[3] - tl[3]) * u + (bl[3] - tl[3]) * v)
end

MS.TOUCH = {
    vinewood_sevens = {
        tall  = { rects = { { "lines1", 40, 1188, 320, 112 }, { "lines5", 408, 1188, 320, 112 } } },
        short = { rects = { { "lines1", 12, 446, 196, 58 }, { "lines5", 560, 446, 196, 58 } } },
    },
    video_poker = {
        tall = {
            rects = {
                { "hold1", 14, 958, 140, 266 }, { "hold2", 164, 958, 140, 266 }, { "hold3", 314, 958, 140, 266 },
                { "hold4", 464, 958, 140, 266 }, { "hold5", 614, 958, 140, 266 },
            },
        },
        short = {
            rects = {
                { "hold1", 14, 4, 140, 256 }, { "hold2", 164, 4, 140, 256 }, { "hold3", 314, 4, 140, 256 },
                { "hold4", 464, 4, 140, 256 }, { "hold5", 614, 4, 140, 256 },
            },
        },
    },
    multi_poker = {
        tall = {
            rects = {
                { "hold1", 14, 1004, 140, 244 }, { "hold2", 164, 1004, 140, 244 }, { "hold3", 314, 1004, 140, 244 },
                { "hold4", 464, 1004, 140, 244 }, { "hold5", 614, 1004, 140, 244 },
                { "hands3", 12, 1252, 177, 92 }, { "hands5", 201, 1252, 177, 92 }, { "hands10", 390, 1252, 177, 92 },
                { "stack", 579, 1252, 177, 92 },
            },
        },
        short = {
            rects = {
                { "hold1", 12, 312, 102, 194 }, { "hold2", 122, 312, 102, 194 }, { "hold3", 232, 312, 102, 194 },
                { "hold4", 342, 312, 102, 194 }, { "hold5", 452, 312, 102, 194 },
                { "hands3", 566, 312, 190, 44 }, { "hands5", 566, 362, 190, 44 }, { "hands10", 566, 412, 190, 44 },
                { "stack", 566, 462, 190, 44 },
            },
        },
    },
    video_keno = {
        tall = {
            rects = {
                { "cardA", 24, 198, 172, 70 }, { "cardB", 208, 198, 172, 70 }, { "cardC", 392, 198, 172, 70 },
                { "cardD", 576, 198, 172, 70 },
                { "quick", 12, 1254, 240, 90 }, { "erase", 264, 1254, 240, 90 }, { "cards1", 516, 1254, 114, 90 },
                { "cards4", 642, 1254, 114, 90 },
            },
            grids = { { prefix = "n", x = 26, y = 286, cols = 10, rows = 8, w = 68, h = 68, dx = 72, dy = 72 } },
        },
        short = {
            rects = {
                { "cardA", 500, 8, 60, 40 }, { "cardB", 566, 8, 60, 40 }, { "cardC", 632, 8, 60, 40 },
                { "cardD", 698, 8, 60, 40 },
                { "quick", 8, 452, 150, 52 }, { "erase", 166, 452, 150, 52 }, { "cards1", 324, 452, 80, 52 },
                { "cards4", 412, 452, 80, 52 },
            },
            grids = { { prefix = "n", x = 8, y = 56, cols = 10, rows = 8, w = 46, h = 46, dx = 48, dy = 48 } },
        },
    },
    starfall = {
        tall = { rects = { { "low", 16, 16, 180, 60 }, { "medium", 16, 86, 180, 60 }, { "high", 16, 156, 180, 60 } } },
    },
}

function MS.touchAt(game, family, px, py)
    local layouts = MS.TOUCH[game]
    local layout = layouts and layouts[family == "twin" and "short" or "tall"]

    if not (layout and px and py) then return nil end

    for _, r in ipairs(layout.rects or {}) do
        if px >= r[2] and px < r[2] + r[4] and py >= r[3] and py < r[3] + r[5] then return r[1] end
    end

    for _, g in ipairs(layout.grids or {}) do
        local col, row = math.floor((px - g.x) / g.dx), math.floor((py - g.y) / g.dy)

        if col >= 0 and col < g.cols and row >= 0 and row < g.rows
            and px - g.x - col * g.dx < g.w and py - g.y - row * g.dy < g.h then
            return g.prefix .. (row * g.cols + col + 1)
        end
    end

    return nil
end

function MS.screenTarget(game, family, ox, oy, oz, dx, dy, dz)
    if not MS.TOUCH[game] then return nil end

    local px, py = MS.screenHit(family, ox, oy, oz, dx, dy, dz)

    if not px then return nil end

    local bar = MS.BET_BAR[family]

    if bar then
        local h = MS.SCREENS[family].h
        local k = (h - bar) / h

        if py >= h - bar then return nil, px, py end

        px, py = (px - math.floor(768 * (1 - k) / 2 + 0.5)) / k, py / k
    end

    return MS.touchAt(game, family, px, py), px, py
end

local CHOICES = {
    card = { deck = { "all", 100, 1000, 10000, false }, strip = { "all", 1000, false } },
}

function MS.menuOf(menu, layout, denoms)
    if menu == "denom" then
        local out, most = {}, layout == "strip" and 2 or 4

        for _, denom in ipairs(denoms or {}) do
            if #out < most then out[#out + 1] = denom end
        end

        out[#out + 1] = false

        return out
    end

    local list = CHOICES[menu]

    return list and list[layout == "strip" and "strip" or "deck"] or {}
end

local STRIP_CHOICE = { cashout = 1, help = 2 }

function MS.deckAction(layout, state, key)
    local menu, count = state.menu, #(state.choices or {})
    local running = (tonumber(state.auto) or 0) > 0

    if type(key) ~= "string" then return "none" end

    if key == "prev" or key == "next" then
        if menu ~= "help" then return "none" end

        return key == "next" and "help_next" or "help_prev"
    end

    if key == "help" and menu == "help" then return "help_close" end
    if key == "auto" then return running and "auto_stop" or "auto_start" end
    if key == "cashout" and (not menu or menu == "help") then return "cashout" end

    if layout == "strip" then
        if menu == "help" then
            if key == "cashout" then return "help_close" end

            return "none"
        elseif menu then
            local n = STRIP_CHOICE[key]

            if n and n <= count then return "choice", n end

            return "none"
        end

        if key == "cashout" then return "cashout" end
        if key == "help" then return "help_open" end

        return "none"
    end

    local bet = tonumber(key:match("^bet([1-5])$"))

    if menu == "help" then
        if bet == 1 then return "help_prev" end
        if bet == 4 then return "help_next" end
        if bet == 5 or key == "help" then return "help_close" end
        if bet then return "none" end
    elseif menu then
        if bet then
            if bet <= count then return "choice", bet end

            return "none"
        end

        if key == menu then return "menu_close" end
    elseif bet then
        return "bet", bet
    end

    if key == "cashout" then return "cashout" end
    if key == "help" then return "help_open" end
    if key == "turbo" then return "turbo" end
    if key == "denom" then return "denom_open" end

    return "none"
end

MS.HELP_FIRST = 841

MS.MOUTHS = {
    vegas = { bill = vec(0.175, -0.368, 0.790), ticket = vec(0.175, -0.368, 0.850), card = vec(-0.175, -0.368, 0.850) },
    riser = { ticket = vec(-0.235, -0.143, 0.985), bill = vec(-0.100, -0.143, 0.985), card = vec(0.245, -0.143, 0.985) },
}

MS.MOUTH_RADIUS = { bill = 0.045, ticket = 0.050, card = 0.035 }

MS.INSERTS = { 20, 100, 500, 2000, 10000 }
MS.INSERT_ALL = 0
MS.INSERT_FIRST = 2

function MS.insertSteps()
    local out = {}

    for _, n in ipairs(MS.INSERTS) do out[#out + 1] = n end

    table.sort(out)
    out[#out + 1] = MS.INSERT_ALL

    return out
end

function MS.insertCredits(step, cash, chipValue)
    local most = math.floor((tonumber(cash) or 0) / math.max(1, tonumber(chipValue) or 1))

    step = math.floor(tonumber(step) or 0)

    if step <= MS.INSERT_ALL then return math.max(0, most) end

    return math.max(0, math.min(step, most))
end

function MS.realistic()
    local machines = cfg and cfg.settings and cfg.settings.machines

    return type(machines) == "table" and machines.realistic == true
end

MS.AUTO = { spins = 100, bigWin = 50, gap = 700 }
MS.TURBO = { stops = 0.6, rollup = 0.5 }
MS.HANDPAY_MS = 8000

function MS.autoStop(round, bet, credits)
    if round.feature or round.bonus or round.jackpot then return "feature" end
    if bet > 0 and (tonumber(round.win) or 0) >= MS.AUTO.bigWin * bet then return "win" end
    if (credits or 0) < bet then return "credits" end

    return nil
end

function MS.isHandpay(win, meterJackpot, threshold)
    if (tonumber(win) or 0) <= 0 then return false end
    if meterJackpot then return true end

    threshold = tonumber(threshold) or 0

    return threshold > 0 and win >= threshold
end

function MS.turbo(round)
    local list = round.timeline

    for i, ev in ipairs(list) do ev.order = i end

    table.sort(list, function(a, b)
        local x, y = tonumber(a.at) or 0, tonumber(b.at) or 0

        if x ~= y then return x < y end

        return a.order < b.order
    end)

    local oldPrev, newPrev, cut = 0, 0, 0
    local moved = {}

    for _, ev in ipairs(list) do
        local old = tonumber(ev.at) or 0
        local gap = old - oldPrev

        if ev.t == "stop" then gap = math.floor(gap * MS.TURBO.stops + 0.5) end

        if cut > 0 and gap > 0 then
            local take = math.min(cut, gap)

            gap, cut = gap - take, 0
        end

        ev.at, ev.order = newPrev + gap, nil
        moved[old] = moved[old] or ev.at
        oldPrev, newPrev = old, ev.at

        if ev.t == "win" and (ev.tier == "small" or ev.tier == "nice") and (tonumber(ev.dur) or 0) > 0 then
            local half = math.floor(ev.dur * MS.TURBO.rollup + 0.5)

            ev.dur = ev.dur - half
            cut = cut + half
        end
    end

    local tail = math.max(0, (tonumber(round.dur) or oldPrev) - oldPrev - cut)

    round.dur = newPrev + tail

    if round.skipFrom then round.skipFrom = math.min(moved[round.skipFrom] or round.skipFrom, round.dur) end

    round.turbo = true

    return round
end

MS.NEAR = { enter = 1.6, leave = 2.2, front = 50.0, look = 60.0, switch = 0.15, free = 3000 }

function MS.nearPick(candidates, current)
    local best, keep = nil, nil

    for _, c in ipairs(candidates) do
        if c.key == current and c.d <= MS.NEAR.leave then keep = c end

        if c.d <= MS.NEAR.enter and c.front <= MS.NEAR.front and c.look <= MS.NEAR.look and (not best or c.d < best.d) then best = c end
    end

    if best and (not keep or best.d < keep.d - MS.NEAR.switch) then return best.key end

    return keep and keep.key or nil
end

function MS.attractPairs(machines, size)
    local best = {}

    for _, m in ipairs(machines) do
        if m.d <= MS.ATTRACT_RANGE and (not best[m.pair] or m.d < best[m.pair]) then best[m.pair] = m.d end
    end

    local list = {}

    for pair, d in pairs(best) do list[#list + 1] = { pair = pair, d = d } end

    table.sort(list, function(a, b)
        if a.d ~= b.d then return a.d < b.d end

        return a.pair < b.pair
    end)

    local out = {}

    for i = 1, math.min(size, #list) do out[i] = list[i].pair end

    return out
end

MS.BANK = {
    least = 2, most = 8, arc = 4.0, front = 0.4525, signGap = 0.95, gap = 0.02, signClear = 0.61,
    arrangements = { "row", "b2b", "arc", "pod" },
}

local SIGN_HALF = 0.705

MS.POD_ROOM = {
    halo   = { side = 0.354, roof = 2.704 },
    twin   = { side = 0.354, roof = 2.510 },
    pillar = { side = 0.476, roof = 2.940 },
    grand  = { side = 0.509, roof = 3.180 },
}

local ARC_STEP = 0.80 / (4.0 - 0.4525)

local POD_SIDES = { { 0.0, -1.0 }, { 1.0, 0.0 }, { 0.0, 1.0 }, { -1.0, 0.0 } }

function MS.podRadius(family)
    local fam = MS.FAMILIES[family] or MS.PODS[family]

    if fam then return fam.pitch / 2 + fam.back end

    local foot = MS.FOOT and MS.FOOT[family]

    if foot then return math.min(foot.r, -foot.l) + foot.back end

    return MS.FAMILIES.halo.pitch / 2 + MS.FAMILIES.halo.back
end

function MS.podModel(family)
    if MS.PODS[family] then return MS.PODS[family].model end
    if MS.FAMILIES[family] then return "gg_cas_bank_pod_" .. family end
    if MS.FOOT and MS.FOOT[family] then return nil end

    return "gg_cas_bank_pod_halo"
end

function MS.podSpots(family)
    local radius = MS.podRadius(family)
    local out = {}

    for i, side in ipairs(POD_SIDES) do
        out[#out + 1] = { x = radius * side[1], y = radius * side[2], h = (i - 1) * 90.0, index = i, row = i, spacer = false }
    end

    return out
end

function MS.bankLayout(n, arrange, family)
    local fam = MS.FAMILIES[family]
    local foot = not fam and MS.FOOT and MS.FOOT[family] or nil

    if not fam and not foot then fam = MS.PODS[family] or MS.FAMILIES.halo end

    local pitch = foot and (foot.r - foot.l) + MS.BANK.gap or fam.pitch
    local back = foot and foot.back or fam.back
    local spacers = foot == nil
    local signPast = foot and (foot.r + MS.BANK.signClear + SIGN_HALF) or (pitch + MS.BANK.signGap)
    local out, sign = {}, nil

    n = math.max(MS.BANK.least, math.min(MS.BANK.most, math.floor(tonumber(n) or 2)))

    if arrange == "pod" then
        out = MS.podSpots(family)
        sign = { x = 0.0, y = 0.0, h = 0.0, pod = true }
    elseif arrange == "b2b" then
        local front = math.ceil(n / 2)
        local rear = n - front
        local depth = 2 * back + MS.BANK.gap

        for i = 1, front do out[#out + 1] = { x = (i - (front + 1) / 2) * pitch, y = 0.0, h = 0.0, row = 1, spacer = spacers and i < front } end

        for i = 1, rear do out[#out + 1] = { x = ((rear + 1) / 2 - i) * pitch, y = depth, h = 180.0, row = 2, spacer = spacers and i < rear } end

        if foot then
            local reach = math.max(((front - 1) / 2) * pitch + foot.r, ((rear - 1) / 2) * pitch - foot.l)

            sign = { x = reach + MS.BANK.signClear + SIGN_HALF, y = depth / 2, h = 0.0 }
        else
            sign = { x = ((front + 1) / 2) * pitch + MS.BANK.signGap, y = depth / 2, h = 0.0 }
        end
    elseif arrange == "arc" then
        local deck = foot and foot.front or MS.BANK.front
        local radius = foot and math.max(MS.BANK.arc, deck + pitch / ARC_STEP) or MS.BANK.arc
        local step = pitch / (radius - deck)

        for i = 1, n do
            local a = (i - (n + 1) / 2) * step

            out[#out + 1] = { x = radius * math.sin(a), y = -radius * (1 - math.cos(a)), h = -math.deg(a), row = 1, spacer = spacers and i < n }
        end

        local a = foot and (((n - 1) / 2) * step + signPast / radius) or (((n + 1) / 2) * step + MS.BANK.signGap / radius)

        sign = { x = radius * math.sin(a), y = -radius * (1 - math.cos(a)), h = -math.deg(a) }
    else
        for i = 1, n do out[#out + 1] = { x = (i - (n + 1) / 2) * pitch, y = 0.0, h = 0.0, row = 1, spacer = spacers and i < n } end

        if foot then
            sign = { x = ((n - 1) / 2) * pitch + signPast, y = 0.0, h = 0.0 }
        else
            sign = { x = ((n + 1) / 2) * pitch + MS.BANK.signGap, y = 0.0, h = 0.0 }
        end
    end

    for i, spot in ipairs(out) do spot.index = i end

    return out, sign
end
