casino = casino or {}

casino.machines = casino.machines or {}

local MS = casino.machines

MS.DRESS = {
    range = 22.0, slack = 4.0,

    chance = { holder = 0.40, deck = 0.45 },

    models = {
        prop_plastic_cup_02    = { base = 0.0859, r = 0.046 },
        prop_cs_paper_cup      = { base = 0.0306, r = 0.049 },
        prop_amb_beer_bottle   = { base = 0.1374, r = 0.037 },
        prop_drink_whisky      = { base = 0.0001, r = 0.057 },
        prop_anim_cash_note    = { base = 0.0036, r = 0.086 },
        prop_anim_cash_pile_01 = { base = 0.0099, r = 0.088 },
    },

    holds = {
        holder = { "prop_plastic_cup_02", "prop_cs_paper_cup", "prop_amb_beer_bottle" },
        deck   = { "prop_drink_whisky", "prop_anim_cash_note", "prop_anim_cash_pile_01" },
    },

    noteTurn = 12.0,

    deck = { y0 = -0.3207, z0 = 0.9272, rise = 0.1405, tilt = 8.0 },

    spots = {
        halo   = { { kind = "holder", x = 0.385, y = -0.412, z = 0.806 } },
        twin   = { { kind = "holder", x = 0.385, y = -0.412, z = 0.806 } },
        pillar = { { kind = "holder", x = 0.385, y = -0.412, z = 0.806 } },
        grand  = {
            { kind = "holder", x = 0.530,  y = -0.412, z = 0.806 },
            { kind = "holder", x = -0.530, y = -0.412, z = 0.806 },
            { kind = "deck",   x = -0.376, y = -0.240, jx = 0.012, jy = 0.018 },
        },
    },
}

local function seedOf(id)
    local s = tostring(id) .. ":dress"
    local h = 2166136261

    for i = 1, #s do
        h = (h ~ s:byte(i)) * 16777619 % 4294967296
    end

    return h % 2147483646 + 1
end

local function drawFrom(seed)
    local s = seed

    return function()
        s = s * 16807 % 2147483647

        return (s - 1) / 2147483646
    end
end

function MS.deckZ(y)
    local d = MS.DRESS.deck

    return d.z0 + (y - d.y0) * d.rise
end

function MS.dressOf(key, id)
    local spots = key and MS.DRESS.spots[key]
    local out = {}

    if not spots or id == nil then return out end

    local next = drawFrom(seedOf(id))

    for _, spot in ipairs(spots) do
        local fill, pick, a, b = next(), next(), next(), next()
        local list = MS.DRESS.holds[spot.kind]

        if fill < (MS.DRESS.chance[spot.kind] or 0) and list then
            local model = list[math.floor(pick * #list) + 1]
            local def = MS.DRESS.models[model]

            if spot.kind == "holder" then
                out[#out + 1] = { model = model, x = spot.x, y = spot.y, z = spot.z + def.base, pitch = 0.0, roll = 0.0, yaw = a * 360.0 }
            else
                local x = spot.x + (a * 2.0 - 1.0) * (spot.jx or 0.0)
                local y = spot.y + (b * 2.0 - 1.0) * (spot.jy or 0.0)
                local flat = model ~= "prop_drink_whisky"
                local yaw = flat and (90.0 + (a * 2.0 - 1.0) * MS.DRESS.noteTurn) or (b * 360.0)
                local tilt = MS.DRESS.deck.tilt
                local t = math.rad(tilt)
                local w = math.rad(yaw)
                local z = MS.deckZ(y)

                out[#out + 1] = {
                    model = model, x = x, y = y - math.sin(t) * def.base, z = z + math.cos(t) * def.base,
                    pitch = tilt * math.cos(w), roll = -tilt * math.sin(w), yaw = yaw,
                }
            end
        end
    end

    return out
end
